`default_nettype none
import ooo_types::*;
// Two ordered commits. At most one control instruction trains per cycle;
// either lane can stop or redirect, with the older instruction committing first.
module ooo_retire #(parameter WIDE_EN=1) (
    input wire i_rst, i_stopped, i_drain_stall,
    input rob_entry_t i_head, i_second,
    output wire [1:0] o_count, o_write,
    output wire o_flush, o_stop, o_drain,
    output wire [31:0] o_recovery_pc,
    output wire [1:0][$bits(retire_t)-1:0] o_records
);
    wire valid0, valid1, mismatch0, mismatch1, terminal0, terminal1;
    wire control0, control1, candidate1;
    assign terminal0=i_head.result.trap || i_head.result.halt;
    assign terminal1=i_second.result.trap || i_second.result.halt;
    assign control0=i_head.uop.is_branch || i_head.uop.is_jal || i_head.uop.is_jalr;
    assign control1=i_second.uop.is_branch || i_second.uop.is_jal || i_second.uop.is_jalr;
    assign mismatch0=i_head.result.next_pc!=i_head.uop.predicted_next_pc;
    assign mismatch1=i_second.result.next_pc!=i_second.uop.predicted_next_pc;
    assign valid0=!i_rst && !i_stopped && i_head.valid && i_head.done && !(terminal0 && i_drain_stall);
    assign candidate1=WIDE_EN && valid0 && !terminal0 && !mismatch0 &&
        i_second.valid && i_second.done && !(control0 && control1);
    assign o_drain=!i_stopped && ((i_head.valid && i_head.done && terminal0) || (candidate1 && terminal1));
    assign valid1=candidate1 && !(terminal1 && i_drain_stall);
    assign o_count=valid1 ? 2'd2 : valid0 ? 2'd1 : 2'd0;
    assign o_stop=(valid0 && terminal0) || (valid1 && terminal1);
    assign o_flush=(valid0 && (terminal0 || mismatch0)) || (valid1 && (terminal1 || mismatch1));
    assign o_recovery_pc=(valid1 && (terminal1 || mismatch1)) ? i_second.result.next_pc : i_head.result.next_pc;
    assign o_write[0]=valid0 && i_head.uop.reg_wen && i_head.uop.rd!=0 && !terminal0;
    assign o_write[1]=valid1 && i_second.uop.reg_wen && i_second.uop.rd!=0 && !terminal1;
    function automatic retire_t record(input rob_entry_t entry, input logic valid, wen);
        retire_t r;
        begin
            r='0;
            r.valid=valid; r.inst=entry.uop.inst; r.pc=entry.uop.pc; r.next_pc=entry.result.next_pc;
            r.trap=entry.result.trap; r.halt=entry.result.halt;
            r.rs1=entry.uop.rs1; r.rs2=entry.uop.rs2;
            r.src1=entry.result.src1; r.src2=entry.result.src2;
            r.rd=wen ? entry.uop.rd : 5'b0; r.value=entry.result.value;
            r.mem_ren=entry.uop.mem_ren && !entry.result.trap && !entry.result.halt;
            r.mem_wen=entry.uop.mem_wen && !entry.result.trap && !entry.result.halt;
            r.address=entry.result.address; r.mask=entry.result.mask;
            r.store_data=entry.result.store_data; r.load_raw=entry.result.load_raw;
            record=r;
        end
    endfunction
    assign o_records[0]=record(i_head,valid0,o_write[0]);
    assign o_records[1]=record(i_second,valid1,o_write[1]);
endmodule
`default_nettype wire
