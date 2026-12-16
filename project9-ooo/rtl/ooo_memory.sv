`default_nettype none
import ooo_types::*;
// Head-only LSU with fall-through cache-hit completion. A stalled request is
// captured once and held until completion; independent ALU work keeps issuing.
module ooo_memory (
    input wire i_clk, i_rst,
    input wire i_issue_valid,
    input issue_t i_issue,
    input result_t i_address_result,
    output reg o_busy,
    input wire i_stall,
    input wire [31:0] i_rdata,
    output wire [31:0] o_addr, o_wdata,
    output wire [3:0] o_mask,
    output wire o_ren, o_wen,
    output wakeup_t o_wakeup,
    output result_t o_result
);
    issue_t held_request, request;
    result_t held_address, address_result;
    wire [31:0] load_data;
    wire active = o_busy || i_issue_valid;
    assign request = o_busy ? held_request : i_issue;
    assign address_result = o_busy ? held_address : i_address_result;
    memory_stage format_data (
        .i_rst(i_rst), .i_valid(active), .i_inst(request.uop.inst),
        .i_alu_result(address_result.address), .i_rs2_rdata(request.src2.value),
        .i_mem_ren(request.uop.mem_ren), .i_mem_wen(request.uop.mem_wen),
        .i_trap(address_result.trap), .i_halt(address_result.halt),
        .i_dmem_rdata(i_rdata), .o_dmem_addr(o_addr), .o_dmem_ren(o_ren),
        .o_dmem_wen(o_wen), .o_dmem_wdata(o_wdata), .o_dmem_mask(o_mask),
        .o_load_data(load_data)
    );
    always @(*) begin
        o_result = address_result;
        o_result.value = request.uop.mem_ren ? load_data : 32'b0;
        o_result.address = o_addr;
        o_result.mask = o_mask;
        o_result.store_data = o_wdata;
        o_result.load_raw = request.uop.mem_ren ? i_rdata : 32'b0;
        o_wakeup.valid = active && !i_stall && !i_rst;
        o_wakeup.tag = request.tag;
        o_wakeup.value = o_result.value;
    end
    always @(posedge i_clk) begin
        if (i_rst) begin
            o_busy <= 1'b0;
            held_request <= '0;
            held_address <= '0;
        end else if (o_busy) begin
            if (o_wakeup.valid) o_busy <= 1'b0;
        end else if (i_issue_valid && i_stall) begin
            o_busy <= 1'b1;
            held_request <= i_issue;
            held_address <= i_address_result;
        end
    end
endmodule
`default_nettype wire
