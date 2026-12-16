`default_nettype none
import ooo_types::*;
module ooo_issue_entry (
    input wire i_clk, i_rst, i_flush, i_allocate, i_issue,
    input issue_t i_entry,
    input wire [4:0][$bits(wakeup_t)-1:0] i_wakeups,
    output reg o_valid,
    output issue_t o_entry
);
    issue_t entry;
    wakeup_t w0,w1,w2,w3,w4;
    assign w0=i_wakeups[0]; assign w1=i_wakeups[1]; assign w2=i_wakeups[2];
    assign w3=i_wakeups[3]; assign w4=i_wakeups[4];
    assign o_entry=entry;
    function automatic operand_t wake(input operand_t src, input wakeup_t a,b,c,d,m);
        operand_t value;
        begin
            value=src;
            if (a.valid && a.tag==src.tag) begin value.ready=1'b1; value.value=a.value; end
            else if (b.valid && b.tag==src.tag) begin value.ready=1'b1; value.value=b.value; end
            else if (c.valid && c.tag==src.tag) begin value.ready=1'b1; value.value=c.value; end
            else if (d.valid && d.tag==src.tag) begin value.ready=1'b1; value.value=d.value; end
            else if (m.valid && m.tag==src.tag) begin value.ready=1'b1; value.value=m.value; end
            wake=value;
        end
    endfunction
    always @(posedge i_clk) begin
        if (i_rst || i_flush) begin o_valid<=0; entry<='0; end
        else if (i_allocate) begin o_valid<=1; entry<=i_entry; end
        else begin
            if (i_issue) o_valid<=0;
            if (o_valid && !entry.src1.ready) entry.src1<=wake(entry.src1,w0,w1,w2,w3,w4);
            if (o_valid && !entry.src2.ready) entry.src2<=wake(entry.src2,w0,w1,w2,w3,w4);
        end
    end
endmodule
`default_nettype wire
