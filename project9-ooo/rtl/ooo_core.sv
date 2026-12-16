`default_nettype none
import ooo_types::*;
// One four-wide OOO core with a 32-entry window and precise four-lane commit.
// BACKEND_WIDTH=2/4 selects a matched execution/commit width for comparison.
module ooo_core #(parameter RESET_ADDR=0,PREDICT_EN=1,HYBRID_EN=1,WIDE_EN=1,BACKEND_WIDTH=4) (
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
    output wire [3:0][$bits(retire_t)-1:0] o_retire_lanes
);
    wire [2:0] fetch_count;
    wire [3:0][$bits(fetch_t)-1:0] packets;
    wire [3:0][$bits(uop_t)-1:0] uops;
    wire [3:0][$bits(issue_t)-1:0] dispatch_entries,issued_entries;
    wire [3:0][$bits(rob_entry_t)-1:0] heads;
    wire [4:0][$bits(wakeup_t)-1:0] wakeups;
    wire [4:0][$bits(result_t)-1:0] results;
    reg [2:0] allocate_count;
    wire [2:0] retire_count;
    wire [3:0] commit_write,issue_valids;
    wire [5:0] rob_count;
    wire full,flush,stop,memory_busy,issue_memory;
    reg stopped;
    tag_t head_tag,tail_tag;
    rob_entry_t head,second,third,fourth,trained;
    assign head=heads[0]; assign second=heads[1]; assign third=heads[2]; assign fourth=heads[3];
    wire [31:0] recovery_pc;
    wire [7:0][4:0] queries;
    wire [7:0][$bits(producer_t)-1:0] producers;
    wire [31:0] iq_ready,iq_occupied;
    wire fetch_valid=fetch_count!=0;
    wire allocate=allocate_count!=0;
    wire retire=retire_count!=0;
    wire [6:0] free_slots=7'd32-{1'b0,rob_count}+{4'b0,retire_count};
    always @(*) begin
        allocate_count=fetch_count;
        if (!WIDE_EN && allocate_count>1) allocate_count=1;
        if ({4'b0,allocate_count}>free_slots) allocate_count=free_slots[2:0];
        if (stopped || flush || i_rst) allocate_count=0;
    end
    ooo_frontend #(.RESET_ADDR(RESET_ADDR),.PREDICT_EN(PREDICT_EN),.HYBRID_EN(HYBRID_EN),.WIDE_EN(WIDE_EN)) frontend (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(flush),.i_stop(stopped),.i_redirect_pc(recovery_pc),
        .i_consume_count(allocate_count),.i_train(retire && !trained.result.trap && !trained.result.halt),
        .i_retired(trained),.o_count(fetch_count),.o_packets(packets),.i_mem_ready(i_imem_ready),
        .i_mem_valid(i_imem_valid),.i_mem_rdata(i_imem_rdata),.i_mem_line(i_imem_line),
        .i_mem_line_valid(i_imem_line_valid),.o_mem_ren(o_imem_ren),.o_mem_addr(o_imem_raddr)
    );
    fetch_t packet0; assign packet0=packets[0];
    ooo_decode decode0 (.i_inst(packet0.inst),.i_pc(packet0.pc),
        .i_predicted_next_pc(packet0.predicted_next_pc),.i_predictor_index(packet0.predictor_index),.o_uop(uops[0]));
    fetch_t packet1; assign packet1=packets[1];
    ooo_decode decode1 (.i_inst(packet1.inst),.i_pc(packet1.pc),
        .i_predicted_next_pc(packet1.predicted_next_pc),.i_predictor_index(packet1.predictor_index),.o_uop(uops[1]));
    fetch_t packet2; assign packet2=packets[2];
    ooo_decode decode2 (.i_inst(packet2.inst),.i_pc(packet2.pc),
        .i_predicted_next_pc(packet2.predicted_next_pc),.i_predictor_index(packet2.predictor_index),.o_uop(uops[2]));
    fetch_t packet3; assign packet3=packets[3];
    ooo_decode decode3 (.i_inst(packet3.inst),.i_pc(packet3.pc),
        .i_predicted_next_pc(packet3.predicted_next_pc),.i_predictor_index(packet3.predictor_index),.o_uop(uops[3]));
    wire [3:0][4:0] commit_rd;
    wire [3:0][4:0] commit_tag;
    wire [3:0][31:0] commit_value;
    assign commit_rd[0]=head.uop.rd; assign commit_tag[0]=head_tag+5'd0; assign commit_value[0]=head.result.value;
    assign commit_rd[1]=second.uop.rd; assign commit_tag[1]=head_tag+5'd1; assign commit_value[1]=second.result.value;
    assign commit_rd[2]=third.uop.rd; assign commit_tag[2]=head_tag+5'd2; assign commit_value[2]=third.result.value;
    assign commit_rd[3]=fourth.uop.rd; assign commit_tag[3]=head_tag+5'd3; assign commit_value[3]=fourth.result.value;
    ooo_rename rename (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(flush),.i_allocate_count(allocate_count),.i_uops(uops),.i_tail(tail_tag),
        .i_commit_write(commit_write),.i_commit_rd(commit_rd),.i_commit_tag(commit_tag),.i_commit_value(commit_value),
        .o_query(queries),.i_producers(producers),.i_wakeups(wakeups),.o_entries(dispatch_entries)
    );
    ooo_rob reorder_buffer (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(flush),.i_allocate_count(allocate_count),.i_retire_count(retire_count),
        .i_uops(uops),.i_wakeups(wakeups),.i_results(results),.i_query(queries),.o_producers(producers),
        .o_heads(heads),.o_head_tag(head_tag),.o_tail_tag(tail_tag),.o_count(rob_count),.o_full(full)
    );
    ooo_scheduler #(.WIDE_EN(WIDE_EN),.BACKEND_WIDTH(BACKEND_WIDTH)) scheduler (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(flush),.i_enable(!stopped),.i_memory_busy(memory_busy),
        .i_allocate_count(allocate_count),.i_retire_count(retire_count),.i_entries(dispatch_entries),
        .i_head_tag(head_tag),.i_wakeups(wakeups),.o_valid(issue_valids),.o_issues(issued_entries),
        .o_ready(iq_ready),.o_occupied(iq_occupied)
    );
    issue_t issued;
    result_t execute0_result;
    wakeup_t alu0_wakeup;
    assign issued=issued_entries[0];
    ooo_execute execution0 (.i_issue(issued),.o_result(execute0_result));
    assign alu0_wakeup.valid=issue_valids[0] && !issue_memory;
    assign alu0_wakeup.tag=issued.tag; assign alu0_wakeup.value=execute0_result.value;
    assign wakeups[0]=alu0_wakeup; assign results[0]=execute0_result;
    issue_t issued1;
    result_t execute1_result;
    wakeup_t alu1_wakeup;
    assign issued1=issued_entries[1];
    ooo_execute execution1 (.i_issue(issued1),.o_result(execute1_result));
    assign alu1_wakeup.valid=issue_valids[1];
    assign alu1_wakeup.tag=issued1.tag; assign alu1_wakeup.value=execute1_result.value;
    assign wakeups[1]=alu1_wakeup; assign results[1]=execute1_result;
    issue_t issued2;
    result_t execute2_result;
    wakeup_t alu2_wakeup;
    assign issued2=issued_entries[2];
    ooo_execute execution2 (.i_issue(issued2),.o_result(execute2_result));
    assign alu2_wakeup.valid=issue_valids[2];
    assign alu2_wakeup.tag=issued2.tag; assign alu2_wakeup.value=execute2_result.value;
    assign wakeups[2]=alu2_wakeup; assign results[2]=execute2_result;
    issue_t issued3;
    result_t execute3_result;
    wakeup_t alu3_wakeup;
    assign issued3=issued_entries[3];
    ooo_execute execution3 (.i_issue(issued3),.o_result(execute3_result));
    assign alu3_wakeup.valid=issue_valids[3];
    assign alu3_wakeup.tag=issued3.tag; assign alu3_wakeup.value=execute3_result.value;
    assign wakeups[3]=alu3_wakeup; assign results[3]=execute3_result;
    assign issue_memory=(issued.uop.mem_ren || issued.uop.mem_wen) && !execute0_result.trap && !execute0_result.halt;
    // Scalar aliases remain convenient for existing waveform/debug scripts.
    wire issue_valid=issue_valids[0],issue1_valid=issue_valids[1];
    wakeup_t alu_wakeup,memory_wakeup;
    assign alu_wakeup=alu0_wakeup;
    result_t memory_result;
    assign wakeups[4]=memory_wakeup; assign results[4]=memory_result;
    ooo_memory load_store (
        .i_clk(i_clk),.i_rst(i_rst),.i_issue_valid(issue_valids[0] && issue_memory),.i_issue(issued),
        .i_address_result(execute0_result),.o_busy(memory_busy),.i_stall(i_dmem_stall),.i_rdata(i_dmem_rdata),
        .o_addr(o_dmem_addr),.o_wdata(o_dmem_wdata),.o_mask(o_dmem_mask),.o_ren(o_dmem_ren),.o_wen(o_dmem_wen),
        .o_wakeup(memory_wakeup),.o_result(memory_result)
    );
    assign o_dmem_execute_set=o_dmem_addr[8:4];
    ooo_retire #(.WIDE_EN(WIDE_EN),.BACKEND_WIDTH(BACKEND_WIDTH)) retirement (
        .i_rst(i_rst),.i_stopped(stopped),.i_drain_stall(i_dmem_drain_busy),.i_heads(heads),
        .o_count(retire_count),.o_write(commit_write),.o_flush(flush),.o_stop(stop),.o_drain(o_dmem_drain),
        .o_recovery_pc(recovery_pc),.o_records(o_retire_lanes),.o_trained(trained)
    );
    always @(posedge i_clk) begin
        if (i_rst) stopped<=0;
        else if (stop) stopped<=1;
    end
    // Scalar trace is lane 0 only. Four-lane consumers must read all valid records.
    retire_t retired0; assign retired0=o_retire_lanes[0];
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
