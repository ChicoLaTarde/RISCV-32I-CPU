`default_nettype none
import ooo_types::*;
module ooo_rob_entry #(parameter [4:0] SLOT=5'd0) (
    input wire i_clk, i_rst, i_flush, i_allocate, i_retire,
    input uop_t i_uop,
    input wire [4:0][$bits(wakeup_t)-1:0] i_wakeups,
    input wire [4:0][$bits(result_t)-1:0] i_results,
    output rob_entry_t o_entry
);
    rob_entry_t entry;
    wakeup_t w0,w1,w2,w3,w4;
    assign w0=i_wakeups[0]; assign w1=i_wakeups[1]; assign w2=i_wakeups[2];
    assign w3=i_wakeups[3]; assign w4=i_wakeups[4];
    assign o_entry=entry;
    always @(posedge i_clk) begin
        if (i_rst || i_flush) entry<='0;
        else if (i_allocate) begin entry.valid<=1; entry.done<=0; entry.uop<=i_uop; entry.result<='0; end
        else if (i_retire) begin entry.valid<=0; entry.done<=0; end
        else if (entry.valid) begin
            if (w0.valid && w0.tag==SLOT) begin entry.done<=1; entry.result<=i_results[0]; end
            else if (w1.valid && w1.tag==SLOT) begin entry.done<=1; entry.result<=i_results[1]; end
            else if (w2.valid && w2.tag==SLOT) begin entry.done<=1; entry.result<=i_results[2]; end
            else if (w3.valid && w3.tag==SLOT) begin entry.done<=1; entry.result<=i_results[3]; end
            else if (w4.valid && w4.tag==SLOT) begin entry.done<=1; entry.result<=i_results[4]; end
        end
    end
endmodule
`default_nettype wire
