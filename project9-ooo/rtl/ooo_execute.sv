`default_nettype none
import ooo_types::*;
// Combinational ALU/branch/address unit. A memory operation transfers its
// calculated result to the LSU; ordinary results broadcast on the ALU lane.
module ooo_execute (
    input issue_t i_issue,
    output result_t o_result
);
    wire [31:0] alu_result, plus4, next_pc;
    wire trap, halt;
    execute_stage execute (
        .i_valid(1'b1), .i_inst(i_issue.uop.inst), .i_pc(i_issue.uop.pc),
        .i_predicted_next_pc(i_issue.uop.predicted_next_pc),
        .i_rs1_rdata(i_issue.src1.value), .i_rs2_rdata(i_issue.src2.value),
        .i_imm_value(i_issue.uop.imm), .i_alu_opsel(i_issue.uop.alu_op),
        .i_alu_sub(i_issue.uop.alu_sub), .i_alu_unsigned(i_issue.uop.alu_unsigned),
        .i_alu_arith(i_issue.uop.alu_arith), .i_op1_sel(i_issue.uop.op1_sel),
        .i_op2_sel(i_issue.uop.op2_sel), .i_is_branch(i_issue.uop.is_branch),
        .i_is_jal(i_issue.uop.is_jal), .i_is_jalr(i_issue.uop.is_jalr),
        .i_illegal_inst(i_issue.uop.illegal), .i_mem_ren(i_issue.uop.mem_ren),
        .i_mem_wen(i_issue.uop.mem_wen), .o_alu_result(alu_result),
        .o_pc_plus4(plus4), .o_next_pc(next_pc), .o_trap(trap),
        .o_halt(halt), .o_prediction_wrong(), .o_stop(), .o_redirect()
    );
    always @(*) begin
        o_result = '0;
        o_result.value = (i_issue.uop.wb_sel == 2'b10) ? plus4 : alu_result;
        o_result.next_pc = next_pc;
        o_result.src1 = i_issue.src1.value;
        o_result.src2 = i_issue.src2.value;
        o_result.address = alu_result;
        o_result.trap = trap;
        o_result.halt = halt;
    end
endmodule
`default_nettype wire
