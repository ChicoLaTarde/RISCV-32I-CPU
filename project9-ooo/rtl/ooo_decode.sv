`default_nettype none
import ooo_types::*;
module ooo_decode (
    input wire [31:0] i_inst, i_pc, i_predicted_next_pc,
    input wire [9:0] i_predictor_index,
    output uop_t o_uop
);
    wire [5:0] format;
    assign o_uop.inst = i_inst;
    assign o_uop.pc = i_pc;
    assign o_uop.predicted_next_pc = i_predicted_next_pc;
    assign o_uop.predictor_index = i_predictor_index;
    assign o_uop.rs1 = i_inst[19:15];
    assign o_uop.rs2 = i_inst[24:20];
    assign o_uop.rd = i_inst[11:7];
    decoder decode (
        .i_inst(i_inst), .o_opsel(o_uop.alu_op), .o_sub(o_uop.alu_sub),
        .o_unsigned(o_uop.alu_unsigned), .o_arith(o_uop.alu_arith),
        .o_op1_sel(o_uop.op1_sel), .o_op2_sel(o_uop.op2_sel),
        .o_wb_sel(o_uop.wb_sel), .o_i_format(format),
        .o_reg_wen(o_uop.reg_wen), .o_mem_ren(o_uop.mem_ren),
        .o_mem_wen(o_uop.mem_wen), .o_is_branch(o_uop.is_branch),
        .o_is_jal(o_uop.is_jal), .o_is_jalr(o_uop.is_jalr),
        .o_uses_rs1(o_uop.uses_rs1), .o_uses_rs2(o_uop.uses_rs2),
        .o_illegal(o_uop.illegal)
    );
    imm immediate (.i_inst(i_inst), .i_format(format), .o_immediate(o_uop.imm));
endmodule
`default_nettype wire
