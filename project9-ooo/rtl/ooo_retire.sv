`default_nettype none
import ooo_types::*;
// Commit a ready prefix of four instructions; one control trains per cycle.
// A fault/redirect in any lane commits its older prefix and squashes successors.
module ooo_retire #(parameter WIDE_EN=1, BACKEND_WIDTH=4) (
    input wire i_rst,i_stopped,i_drain_stall,
    input wire [3:0][$bits(rob_entry_t)-1:0] i_heads,
    output wire [2:0] o_count,
    output wire [3:0] o_write,
    output wire o_flush,o_stop,o_drain,
    output wire [31:0] o_recovery_pc,
    output wire [3:0][$bits(retire_t)-1:0] o_records,
    output rob_entry_t o_trained
);
    localparam WIDTH=WIDE_EN ? BACKEND_WIDTH : 1;
    wire [3:0] valid,candidate,terminal,mismatch,control;
    rob_entry_t h0;
    assign h0=i_heads[0];
    assign terminal[0]=h0.result.trap || h0.result.halt;
    assign mismatch[0]=h0.result.next_pc!=h0.uop.predicted_next_pc;
    assign control[0]=h0.uop.is_branch || h0.uop.is_jal || h0.uop.is_jalr;
    assign candidate[0]=!i_rst && !i_stopped && h0.valid && h0.done;
    assign valid[0]=candidate[0] && !(terminal[0] && i_drain_stall);
    assign o_write[0]=valid[0] && !terminal[0] && h0.uop.reg_wen && h0.uop.rd!=0;
    rob_entry_t h1;
    assign h1=i_heads[1];
    assign terminal[1]=h1.result.trap || h1.result.halt;
    assign mismatch[1]=h1.result.next_pc!=h1.uop.predicted_next_pc;
    assign control[1]=h1.uop.is_branch || h1.uop.is_jal || h1.uop.is_jalr;
    assign candidate[1]=WIDTH>1 && valid[0] && !terminal[0] && !mismatch[0] && h1.valid && h1.done && !(control[1] && ((valid[0] && control[0])));
    assign valid[1]=candidate[1] && !(terminal[1] && i_drain_stall);
    assign o_write[1]=valid[1] && !terminal[1] && h1.uop.reg_wen && h1.uop.rd!=0;
    rob_entry_t h2;
    assign h2=i_heads[2];
    assign terminal[2]=h2.result.trap || h2.result.halt;
    assign mismatch[2]=h2.result.next_pc!=h2.uop.predicted_next_pc;
    assign control[2]=h2.uop.is_branch || h2.uop.is_jal || h2.uop.is_jalr;
    assign candidate[2]=WIDTH>2 && valid[1] && !terminal[1] && !mismatch[1] && h2.valid && h2.done && !(control[2] && ((valid[0] && control[0]) || (valid[1] && control[1])));
    assign valid[2]=candidate[2] && !(terminal[2] && i_drain_stall);
    assign o_write[2]=valid[2] && !terminal[2] && h2.uop.reg_wen && h2.uop.rd!=0;
    rob_entry_t h3;
    assign h3=i_heads[3];
    assign terminal[3]=h3.result.trap || h3.result.halt;
    assign mismatch[3]=h3.result.next_pc!=h3.uop.predicted_next_pc;
    assign control[3]=h3.uop.is_branch || h3.uop.is_jal || h3.uop.is_jalr;
    assign candidate[3]=WIDTH>3 && valid[2] && !terminal[2] && !mismatch[2] && h3.valid && h3.done && !(control[3] && ((valid[0] && control[0]) || (valid[1] && control[1]) || (valid[2] && control[2])));
    assign valid[3]=candidate[3] && !(terminal[3] && i_drain_stall);
    assign o_write[3]=valid[3] && !terminal[3] && h3.uop.reg_wen && h3.uop.rd!=0;
    assign o_count=valid[3] ? 3'd4 : valid[2] ? 3'd3 : valid[1] ? 3'd2 : valid[0] ? 3'd1 : 3'd0;
    assign o_flush=|(valid & (terminal | mismatch));
    assign o_stop=|(valid & terminal);
    assign o_drain=|(candidate & terminal);
    reg [31:0] recovery;
    rob_entry_t trained;
    always @(*) begin
        recovery=h0.result.next_pc; trained=h0;
        if (valid[1] && (terminal[1] || mismatch[1])) recovery=h1.result.next_pc;
        if (valid[1] && control[1]) trained=h1;
        if (valid[2] && (terminal[2] || mismatch[2])) recovery=h2.result.next_pc;
        if (valid[2] && control[2]) trained=h2;
        if (valid[3] && (terminal[3] || mismatch[3])) recovery=h3.result.next_pc;
        if (valid[3] && control[3]) trained=h3;
    end
    assign o_recovery_pc=recovery;
    assign o_trained=trained;
    function automatic retire_t record(input rob_entry_t entry,input logic valid,wen);
        retire_t r;
        begin
            r='0; r.valid=valid; r.inst=entry.uop.inst; r.pc=entry.uop.pc; r.next_pc=entry.result.next_pc;
            r.trap=entry.result.trap; r.halt=entry.result.halt; r.rs1=entry.uop.rs1; r.rs2=entry.uop.rs2;
            r.src1=entry.result.src1; r.src2=entry.result.src2; r.rd=wen ? entry.uop.rd : 5'b0; r.value=entry.result.value;
            r.mem_ren=entry.uop.mem_ren && !entry.result.trap && !entry.result.halt;
            r.mem_wen=entry.uop.mem_wen && !entry.result.trap && !entry.result.halt;
            r.address=entry.result.address; r.mask=entry.result.mask; r.store_data=entry.result.store_data; r.load_raw=entry.result.load_raw;
            record=r;
        end
    endfunction
    assign o_records[0]=record(h0,valid[0],o_write[0]);
    assign o_records[1]=record(h1,valid[1],o_write[1]);
    assign o_records[2]=record(h2,valid[2],o_write[2]);
    assign o_records[3]=record(h3,valid[3],o_write[3]);
endmodule
`default_nettype wire
