`default_nettype none
import ooo_types::*;
// One reservation station. Sources capture values or wait on physical tags.
// Three completion lanes permit two ALUs and an older load to finish together.
module ooo_issue_entry (
    input wire i_clk, i_rst, i_flush, i_allocate, i_issue,
    input issue_t i_entry,
    input wakeup_t i_alu_wakeup, i_alu1_wakeup, i_mem_wakeup,
    output reg o_valid,
    output issue_t o_entry
);
    issue_t entry;
    assign o_entry = entry;
    always @(posedge i_clk) begin
        if (i_rst || i_flush) begin
            o_valid <= 1'b0;
            entry <= '0;
        end else if (i_allocate) begin
            o_valid <= 1'b1;
            entry <= i_entry;
        end else begin
            if (i_issue) o_valid <= 1'b0;
            if (o_valid && !entry.src1.ready) begin
                if (i_alu_wakeup.valid && i_alu_wakeup.tag == entry.src1.tag) begin
                    entry.src1.ready <= 1'b1;
                    entry.src1.value <= i_alu_wakeup.value;
                end else if (i_alu1_wakeup.valid && i_alu1_wakeup.tag == entry.src1.tag) begin
                    entry.src1.ready <= 1'b1;
                    entry.src1.value <= i_alu1_wakeup.value;
                end else if (i_mem_wakeup.valid && i_mem_wakeup.tag == entry.src1.tag) begin
                    entry.src1.ready <= 1'b1;
                    entry.src1.value <= i_mem_wakeup.value;
                end
            end
            if (o_valid && !entry.src2.ready) begin
                if (i_alu_wakeup.valid && i_alu_wakeup.tag == entry.src2.tag) begin
                    entry.src2.ready <= 1'b1;
                    entry.src2.value <= i_alu_wakeup.value;
                end else if (i_alu1_wakeup.valid && i_alu1_wakeup.tag == entry.src2.tag) begin
                    entry.src2.ready <= 1'b1;
                    entry.src2.value <= i_alu1_wakeup.value;
                end else if (i_mem_wakeup.valid && i_mem_wakeup.tag == entry.src2.tag) begin
                    entry.src2.ready <= 1'b1;
                    entry.src2.value <= i_mem_wakeup.value;
                end
            end
        end
    end
endmodule
`default_nettype wire
