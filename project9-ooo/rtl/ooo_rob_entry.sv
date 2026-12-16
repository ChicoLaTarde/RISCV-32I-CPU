`default_nettype none
import ooo_types::*;
module ooo_rob_entry #(parameter [3:0] SLOT = 4'd0) (
    input wire i_clk, i_rst, i_flush, i_allocate, i_retire,
    input uop_t i_uop,
    input wakeup_t i_alu_wakeup, i_alu1_wakeup, i_mem_wakeup,
    input result_t i_alu_result, i_alu1_result, i_mem_result,
    output rob_entry_t o_entry
);
    rob_entry_t entry;
    assign o_entry = entry;
    always @(posedge i_clk) begin
        if (i_rst || i_flush) entry <= '0;
        else if (i_allocate) begin
            entry.valid <= 1'b1;
            entry.done <= 1'b0;
            entry.uop <= i_uop;
            entry.result <= '0;
        end else if (i_retire) begin
            entry.valid <= 1'b0;
            entry.done <= 1'b0;
        end else if (entry.valid) begin
            if (i_alu_wakeup.valid && i_alu_wakeup.tag == SLOT) begin
                entry.done <= 1'b1;
                entry.result <= i_alu_result;
            end else if (i_alu1_wakeup.valid && i_alu1_wakeup.tag == SLOT) begin
                entry.done <= 1'b1;
                entry.result <= i_alu1_result;
            end else if (i_mem_wakeup.valid && i_mem_wakeup.tag == SLOT) begin
                entry.done <= 1'b1;
                entry.result <= i_mem_result;
            end
        end
    end
endmodule
`default_nettype wire
