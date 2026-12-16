`default_nettype none
import ooo_types::*;
// One superscalar OOO core: four decode/rename/dispatch, sixteen ROB/stations,
// two issue lanes, and two ordered commits. One-wide mode is a verified fallback.
module ooo_core #(parameter RESET_ADDR=0, PREDICT_EN=1, HYBRID_EN=1, WIDE_EN=1) (
    input wire i_clk,
    input wire i_rst,
    // External instruction memory: request only on ready, ordered responses.
    input wire i_imem_ready,
    output wire [31:0] o_imem_raddr,
    output wire o_imem_ren,
    input wire i_imem_valid,
    input wire [31:0] i_imem_rdata,
    input wire [127:0] i_imem_line,
    input wire i_imem_line_valid,
    // External data memory. Cached accesses always use a full-word mask.
    output wire [31:0] o_dmem_addr,
    output wire o_dmem_ren,
    output wire o_dmem_wen,
    output wire [31:0] o_dmem_wdata,
    output wire [ 3:0] o_dmem_mask,
    input wire [31:0] i_dmem_rdata,
    // Architectural retirement. Payload is meaningful only when valid is high.
    output wire o_retire_valid,
    output wire [31:0] o_retire_inst,
    output wire o_retire_trap,
    output wire o_retire_halt,
    output wire [ 4:0] o_retire_rs1_raddr,
    output wire [ 4:0] o_retire_rs2_raddr,
    output wire [31:0] o_retire_rs1_rdata,
    output wire [31:0] o_retire_rs2_rdata,
    output wire [ 4:0] o_retire_rd_waddr,
    output wire [31:0] o_retire_rd_wdata,
    output wire [31:0] o_retire_dmem_addr,
    output wire [ 3:0] o_retire_dmem_mask,
    output wire o_retire_dmem_ren,
    output wire o_retire_dmem_wen,
    output wire [31:0] o_retire_dmem_rdata,
    output wire [31:0] o_retire_dmem_wdata,
    output wire [31:0] o_retire_pc,
    output wire [31:0] o_retire_next_pc,
    input wire i_dmem_stall, i_dmem_drain_busy,
    output wire o_dmem_drain,
    output wire [4:0] o_dmem_execute_set,
    output wire [1:0][$bits(retire_t)-1:0] o_retire_lanes
);
    wire [2:0] fetch_count;
    wire [3:0][$bits(fetch_t)-1:0] packets;
    wire [3:0][$bits(uop_t)-1:0] uops;
    wire [3:0][$bits(issue_t)-1:0] dispatch_entries;
    reg [2:0] allocate_count;
    wire [1:0] retire_count, commit_write;
    wire [4:0] rob_count;
    wire full, flush, stop, memory_busy;
    reg stopped;
    tag_t head_tag, tail_tag;
    rob_entry_t head, second, trained;
    wire [31:0] recovery_pc;
    wire second_control=second.uop.is_branch || second.uop.is_jal || second.uop.is_jalr;
    assign trained=(retire_count==2 && second_control) ? second : head;
    wire [7:0][3:0] queries;
    wire [7:0][$bits(producer_t)-1:0] producers;
    wire issue_valid, issue1_valid, issue_memory;
    issue_t issued, issued1;
    result_t execute_result, execute1_result, memory_result;
    wakeup_t alu_wakeup, alu1_wakeup, memory_wakeup;
    wire [15:0] iq_ready, iq_occupied;
    // Named counters/events retained for tracing and backend assertions.
    wire fetch_valid=fetch_count!=0;
    wire allocate=allocate_count!=0;
    wire retire=retire_count!=0;
    wire [5:0] free_slots=6'd16-{1'b0,rob_count}+{4'b0,retire_count};
    always @(*) begin
        allocate_count=fetch_count;
        if (!WIDE_EN && allocate_count>1) allocate_count=1;
        if ({3'b0,allocate_count}>free_slots) allocate_count=free_slots[2:0];
        if (stopped || flush || i_rst) allocate_count=0;
    end
    ooo_frontend #(.RESET_ADDR(RESET_ADDR), .PREDICT_EN(PREDICT_EN), .HYBRID_EN(HYBRID_EN), .WIDE_EN(WIDE_EN)) frontend (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(flush), .i_stop(stopped),
        .i_redirect_pc(recovery_pc), .i_consume_count(allocate_count),
        .i_train(retire && !trained.result.trap && !trained.result.halt), .i_retired(trained),
        .o_count(fetch_count), .o_packets(packets), .i_mem_ready(i_imem_ready),
        .i_mem_valid(i_imem_valid), .i_mem_rdata(i_imem_rdata), .i_mem_line(i_imem_line),
        .i_mem_line_valid(i_imem_line_valid), .o_mem_ren(o_imem_ren), .o_mem_addr(o_imem_raddr)
    );
    fetch_t packet0;
    assign packet0=packets[0];
    ooo_decode decode0 (
        .i_inst(packet0.inst), .i_pc(packet0.pc), .i_predicted_next_pc(packet0.predicted_next_pc),
        .i_predictor_index(packet0.predictor_index), .o_uop(uops[0])
    );
    fetch_t packet1;
    assign packet1=packets[1];
    ooo_decode decode1 (
        .i_inst(packet1.inst), .i_pc(packet1.pc), .i_predicted_next_pc(packet1.predicted_next_pc),
        .i_predictor_index(packet1.predictor_index), .o_uop(uops[1])
    );
    fetch_t packet2;
    assign packet2=packets[2];
    ooo_decode decode2 (
        .i_inst(packet2.inst), .i_pc(packet2.pc), .i_predicted_next_pc(packet2.predicted_next_pc),
        .i_predictor_index(packet2.predictor_index), .o_uop(uops[2])
    );
    fetch_t packet3;
    assign packet3=packets[3];
    ooo_decode decode3 (
        .i_inst(packet3.inst), .i_pc(packet3.pc), .i_predicted_next_pc(packet3.predicted_next_pc),
        .i_predictor_index(packet3.predictor_index), .o_uop(uops[3])
    );
    wire [1:0][4:0] commit_rd;
    wire [1:0][3:0] commit_tag;
    wire [1:0][31:0] commit_value;
    assign commit_rd={second.uop.rd,head.uop.rd};
    assign commit_tag={head_tag+4'd1,head_tag};
    assign commit_value={second.result.value,head.result.value};
    ooo_rename rename (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(flush), .i_allocate_count(allocate_count),
        .i_uops(uops), .i_tail(tail_tag), .i_commit_write(commit_write),
        .i_commit_rd(commit_rd), .i_commit_tag(commit_tag), .i_commit_value(commit_value),
        .o_query(queries), .i_producers(producers), .i_alu_wakeup(alu_wakeup),
        .i_alu1_wakeup(alu1_wakeup), .i_mem_wakeup(memory_wakeup), .o_entries(dispatch_entries)
    );
    ooo_rob reorder_buffer (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(flush), .i_allocate_count(allocate_count),
        .i_retire_count(retire_count), .i_uops(uops), .i_alu_wakeup(alu_wakeup),
        .i_alu1_wakeup(alu1_wakeup), .i_mem_wakeup(memory_wakeup), .i_alu_result(execute_result),
        .i_alu1_result(execute1_result), .i_mem_result(memory_result), .i_query(queries),
        .o_producers(producers), .o_head(head), .o_second(second), .o_head_tag(head_tag),
        .o_tail_tag(tail_tag), .o_count(rob_count), .o_full(full)
    );
    ooo_scheduler #(.WIDE_EN(WIDE_EN)) scheduler (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(flush), .i_enable(!stopped),
        .i_allocate_count(allocate_count), .i_entries(dispatch_entries), .i_memory_busy(memory_busy),
        .i_retire_count(retire_count), .i_head_tag(head_tag), .i_alu_wakeup(alu_wakeup),
        .i_alu1_wakeup(alu1_wakeup), .i_mem_wakeup(memory_wakeup),
        .o_issue_valid(issue_valid), .o_issue1_valid(issue1_valid), .o_issue(issued), .o_issue1(issued1),
        .o_ready(iq_ready), .o_occupied(iq_occupied)
    );
    ooo_execute execution (.i_issue(issued), .o_result(execute_result));
    ooo_execute execution1 (.i_issue(issued1), .o_result(execute1_result));
    assign issue_memory=(issued.uop.mem_ren || issued.uop.mem_wen) && !execute_result.trap && !execute_result.halt;
    assign alu_wakeup.valid=issue_valid && !issue_memory;
    assign alu_wakeup.tag=issued.tag;
    assign alu_wakeup.value=execute_result.value;
    assign alu1_wakeup.valid=issue1_valid;
    assign alu1_wakeup.tag=issued1.tag;
    assign alu1_wakeup.value=execute1_result.value;
    ooo_memory load_store (
        .i_clk(i_clk), .i_rst(i_rst), .i_issue_valid(issue_valid && issue_memory),
        .i_issue(issued), .i_address_result(execute_result), .o_busy(memory_busy),
        .i_stall(i_dmem_stall), .i_rdata(i_dmem_rdata), .o_addr(o_dmem_addr),
        .o_wdata(o_dmem_wdata), .o_mask(o_dmem_mask), .o_ren(o_dmem_ren), .o_wen(o_dmem_wen),
        .o_wakeup(memory_wakeup), .o_result(memory_result)
    );
    assign o_dmem_execute_set=o_dmem_addr[8:4];
    ooo_retire #(.WIDE_EN(WIDE_EN)) retirement (
        .i_rst(i_rst), .i_stopped(stopped), .i_drain_stall(i_dmem_drain_busy),
        .i_head(head), .i_second(second), .o_count(retire_count), .o_write(commit_write),
        .o_flush(flush), .o_stop(stop), .o_drain(o_dmem_drain),
        .o_recovery_pc(recovery_pc), .o_records(o_retire_lanes)
    );
    always @(posedge i_clk) begin
        if (i_rst) stopped<=0;
        else if (stop) stopped<=1;
    end
    // Legacy scalar trace is lane 0. Wide-mode consumers must observe both
    // o_retire_lanes records; WIDE_EN=0 preserves the scalar-only contract.
    retire_t retired0;
    assign retired0=o_retire_lanes[0];
    assign o_retire_valid=retired0.valid;
    assign o_retire_inst=retired0.inst;
    assign o_retire_pc=retired0.pc;
    assign o_retire_next_pc=retired0.next_pc;
    assign o_retire_trap=retired0.trap;
    assign o_retire_halt=retired0.halt;
    assign o_retire_rs1_raddr=retired0.rs1;
    assign o_retire_rs2_raddr=retired0.rs2;
    assign o_retire_rs1_rdata=retired0.src1;
    assign o_retire_rs2_rdata=retired0.src2;
    assign o_retire_rd_waddr=retired0.rd;
    assign o_retire_rd_wdata=retired0.value;
    assign o_retire_dmem_addr=retired0.address;
    assign o_retire_dmem_mask=retired0.mask;
    assign o_retire_dmem_ren=retired0.mem_ren;
    assign o_retire_dmem_wen=retired0.mem_wen;
    assign o_retire_dmem_wdata=retired0.store_data;
    assign o_retire_dmem_rdata=retired0.load_raw;
endmodule
`default_nettype wire
