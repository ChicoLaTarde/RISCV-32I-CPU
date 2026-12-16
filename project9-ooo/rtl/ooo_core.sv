`default_nettype none
import ooo_types::*;
// Single-dispatch/single-issue RV32I with out-of-order ALU execution and
// in-order architectural retirement. All state uses the one i_clk clock.
module ooo_core #(parameter RESET_ADDR = 32'b0, PREDICT_EN = 1, HYBRID_EN = 1) (
    input wire i_clk,
    input wire i_rst,
    // External instruction memory: request only on ready, ordered responses.
    input wire i_imem_ready,
    output wire [31:0] o_imem_raddr,
    output wire o_imem_ren,
    input wire i_imem_valid,
    input wire [31:0] i_imem_rdata,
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
    output wire [4:0] o_dmem_execute_set
);

    wire fetch_valid, allocate, full, flush, retire, commit_write, stop, memory_busy;
    wire [31:0] fetch_inst, fetch_pc, fetch_predicted_pc;
    wire [9:0] fetch_predictor_index;
    reg stopped;
    uop_t decoded;
    operand_t source1, source2;
    issue_t dispatch_entry, issued;
    wire issue_valid, issue_memory;
    result_t execute_result, memory_result;
    wakeup_t alu_wakeup, memory_wakeup;
    tag_t head_tag, tail_tag, query1_tag, query2_tag;
    rob_entry_t head, query1, query2;
    // Stable, named debug points; testbench observes events at rising edges.
    wire [3:0] rob_count;
    wire [7:0] iq_ready, iq_occupied;

    assign allocate = fetch_valid && (!full || retire) && !stopped && !flush && !i_rst;
    assign dispatch_entry.tag = tail_tag;
    assign dispatch_entry.uop = decoded;
    assign dispatch_entry.src1 = source1;
    assign dispatch_entry.src2 = source2;
    ooo_frontend #(.RESET_ADDR(RESET_ADDR), .PREDICT_EN(PREDICT_EN), .HYBRID_EN(HYBRID_EN)) frontend (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(flush), .i_stop(stopped),
        .i_redirect_pc(head.result.next_pc), .i_consume(allocate),
        .i_train(retire && !head.result.trap && !head.result.halt), .i_retired(head),
        .o_predicted_pc(fetch_predicted_pc), .o_predictor_index(fetch_predictor_index),
        .o_valid(fetch_valid), .o_inst(fetch_inst), .o_pc(fetch_pc),
        .i_mem_ready(i_imem_ready), .i_mem_valid(i_imem_valid),
        .i_mem_rdata(i_imem_rdata), .o_mem_ren(o_imem_ren), .o_mem_addr(o_imem_raddr)
    );
    ooo_decode decode (.i_inst(fetch_inst), .i_pc(fetch_pc),
        .i_predicted_next_pc(fetch_predicted_pc), .i_predictor_index(fetch_predictor_index), .o_uop(decoded));
    ooo_rename rename (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(flush), .i_allocate(allocate),
        .i_uop(decoded), .i_allocate_tag(tail_tag), .i_commit_write(commit_write),
        .i_commit_rd(head.uop.rd), .i_commit_tag(head_tag),
        .i_commit_value(head.result.value), .o_query1(query1_tag), .o_query2(query2_tag),
        .i_query1(query1), .i_query2(query2), .i_alu_wakeup(alu_wakeup),
        .i_mem_wakeup(memory_wakeup), .o_src1(source1), .o_src2(source2)
    );
    ooo_rob reorder_buffer (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(flush), .i_allocate(allocate),
        .i_retire(retire), .i_uop(decoded), .i_alu_wakeup(alu_wakeup),
        .i_mem_wakeup(memory_wakeup), .i_alu_result(execute_result),
        .i_mem_result(memory_result), .i_query1(query1_tag), .i_query2(query2_tag),
        .o_query1(query1), .o_query2(query2), .o_head(head),
        .o_head_tag(head_tag), .o_tail_tag(tail_tag), .o_count(rob_count), .o_full(full)
    );
    ooo_scheduler scheduler (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(flush), .i_allocate(allocate),
        .i_enable(!stopped), .i_memory_busy(memory_busy), .i_retire(retire), .i_entry(dispatch_entry),
        .i_head_tag(head_tag), .i_alu_wakeup(alu_wakeup), .i_mem_wakeup(memory_wakeup),
        .o_issue_valid(issue_valid), .o_issue(issued), .o_ready(iq_ready), .o_occupied(iq_occupied)
    );
    ooo_execute execution (.i_issue(issued), .o_result(execute_result));
    assign issue_memory = (issued.uop.mem_ren || issued.uop.mem_wen) &&
                           !execute_result.trap && !execute_result.halt;
    assign alu_wakeup.valid = issue_valid && !issue_memory;
    assign alu_wakeup.tag = issued.tag;
    assign alu_wakeup.value = execute_result.value;
    ooo_memory load_store (
        .i_clk(i_clk), .i_rst(i_rst), .i_issue_valid(issue_valid && issue_memory),
        .i_issue(issued), .i_address_result(execute_result), .o_busy(memory_busy),
        .i_stall(i_dmem_stall), .i_rdata(i_dmem_rdata), .o_addr(o_dmem_addr),
        .o_wdata(o_dmem_wdata), .o_mask(o_dmem_mask), .o_ren(o_dmem_ren),
        .o_wen(o_dmem_wen), .o_wakeup(memory_wakeup), .o_result(memory_result)
    );
    // Read-ahead is deliberately disabled in the wrapper for this LSU.
    assign o_dmem_execute_set = o_dmem_addr[8:4];
    ooo_retire retirement (
        .i_rst(i_rst), .i_stopped(stopped), .i_drain_stall(i_dmem_drain_busy),
        .i_head(head), .o_valid(retire), .o_write(commit_write),
        .o_flush(flush), .o_stop(stop), .o_drain(o_dmem_drain)
    );
    always @(posedge i_clk) begin
        if (i_rst) stopped <= 1'b0;
        else if (stop) stopped <= 1'b1;
    end
    assign o_retire_valid = retire;
    assign o_retire_inst = head.uop.inst;
    assign o_retire_pc = head.uop.pc;
    assign o_retire_next_pc = head.result.next_pc;
    assign o_retire_trap = head.result.trap;
    assign o_retire_halt = head.result.halt;
    assign o_retire_rs1_raddr = head.uop.rs1;
    assign o_retire_rs2_raddr = head.uop.rs2;
    assign o_retire_rs1_rdata = head.result.src1;
    assign o_retire_rs2_rdata = head.result.src2;
    assign o_retire_rd_waddr = commit_write ? head.uop.rd : 5'b0;
    assign o_retire_rd_wdata = head.result.value;
    assign o_retire_dmem_addr = head.result.address;
    assign o_retire_dmem_mask = head.result.mask;
    assign o_retire_dmem_ren = head.uop.mem_ren && !head.result.trap && !head.result.halt;
    assign o_retire_dmem_wen = head.uop.mem_wen && !head.result.trap && !head.result.halt;
    assign o_retire_dmem_wdata = head.result.store_data;
    assign o_retire_dmem_rdata = head.result.load_raw;
endmodule
`default_nettype wire
