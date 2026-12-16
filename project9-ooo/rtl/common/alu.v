`default_nettype none

// 32-bit ALU.
module alu (
    // NOTE: Both 3'b010 and 3'b011 are used for set less than operations and
    // your implementation should output the same result for both codes. The
    // reason for this will become clear in project 3.
    //
    // Major operation selection.
    // 3'b000: addition/subtraction if `i_sub` asserted
    // 3'b001: shift left logical
    // 3'b010,
    // 3'b011: set less than/unsigned if `i_unsigned` asserted
    // 3'b100: exclusive or
    // 3'b101: shift right logical/arithmetic if `i_arith` asserted
    // 3'b110: or
    // 3'b111: and
    input wire [ 2:0] i_opsel,
    // When asserted, addition operations should subtract instead.
    // This is only used for `i_opsel == 3'b000` (addition/subtraction).
    input wire i_sub,
    // When asserted, comparison operations should be treated as unsigned.
    // This is used for branch comparisons and set less than unsigned. For
    // b ranch operations, the ALU result is not used, only the comparison
    // results.
    input wire i_unsigned,
    // When asserted, right shifts should be treated as arithmetic instead of
    // logical. This is only used for `i_opsel == 3'b101` (shift right).
    input wire i_arith,
    // First 32-bit input operand.
    input wire [31:0] i_op1,
    // Second 32-bit input operand.
    input wire [31:0] i_op2,
    // 32-bit output result. Any carry out should be ignored.
    output wire [31:0] o_result,
    // Equality result. This is used externally to determine if a branch
    // should be taken.
    output wire o_eq,
    // Set less than result. This is used externally to determine if a branch
    // should be taken.
    output wire o_slt
);
    // ALU operation codes. Subtract, signed comparison, and shift mode use separate controls.
    localparam [2:0] ALU_ADD_SUB = 3'b000;
    localparam [2:0] ALU_SLL = 3'b001;
    localparam [2:0] ALU_SLT = 3'b010;
    localparam [2:0] ALU_SLTU = 3'b011;
    localparam [2:0] ALU_XOR = 3'b100;
    localparam [2:0] ALU_SRL_SRA = 3'b101;
    localparam [2:0] ALU_OR = 3'b110;
    localparam [2:0] ALU_AND = 3'b111;

    reg [31:0] result;
    wire [31:0] shift_input, shift_right, shift_result;
    wire [31:0] right_1, right_2, right_4, right_8, right_16;
    wire [31:0] add_operand, add_result;
    wire shift_left, right_fill;

    // Left shifts reverse the input/output wires around the same right barrel.
    assign shift_left = i_opsel == ALU_SLL;
    assign shift_input = shift_left ? {
        i_op1[0], i_op1[1], i_op1[2], i_op1[3], i_op1[4], i_op1[5], i_op1[6], i_op1[7],
        i_op1[8], i_op1[9], i_op1[10], i_op1[11], i_op1[12], i_op1[13], i_op1[14], i_op1[15],
        i_op1[16], i_op1[17], i_op1[18], i_op1[19], i_op1[20], i_op1[21], i_op1[22], i_op1[23],
        i_op1[24], i_op1[25], i_op1[26], i_op1[27], i_op1[28], i_op1[29], i_op1[30], i_op1[31]
    } : i_op1;
    assign shift_result = shift_left ? {
        shift_right[0], shift_right[1], shift_right[2], shift_right[3], shift_right[4], shift_right[5], shift_right[6], shift_right[7],
        shift_right[8], shift_right[9], shift_right[10], shift_right[11], shift_right[12], shift_right[13], shift_right[14], shift_right[15],
        shift_right[16], shift_right[17], shift_right[18], shift_right[19], shift_right[20], shift_right[21], shift_right[22], shift_right[23],
        shift_right[24], shift_right[25], shift_right[26], shift_right[27], shift_right[28], shift_right[29], shift_right[30], shift_right[31]
    } : shift_right;
    assign right_fill = i_arith && !shift_left && i_op1[31];
    assign right_1  = i_op2[0] ? {right_fill, shift_input[31:1]} : shift_input;
    assign right_2  = i_op2[1] ? {{2{right_fill}}, right_1[31:2]} : right_1;
    assign right_4  = i_op2[2] ? {{4{right_fill}}, right_2[31:4]} : right_2;
    assign right_8  = i_op2[3] ? {{8{right_fill}}, right_4[31:8]} : right_4;
    assign right_16 = i_op2[4] ? {{16{right_fill}}, right_8[31:16]} : right_8;
    assign shift_right = right_16;
    // One add/subtract datapath with an explicit two's-complement carry-in.
    assign add_operand = i_op2 ^ {32{i_sub}};
    assign add_result = i_op1 + add_operand + {31'b0,i_sub};

    always @(*) begin
        case (i_opsel)
            ALU_ADD_SUB: result = add_result;
            ALU_SLL:     result = shift_result;
            ALU_SLT,
            ALU_SLTU:    result = {31'b0, o_slt};
            ALU_XOR:     result = i_op1 ^ i_op2;
            ALU_SRL_SRA: result = shift_result;
            ALU_OR:      result = i_op1 | i_op2;
            ALU_AND:     result = i_op1 & i_op2;
            default:     result = 32'b0;
        endcase
    end

    assign o_result = result;

    assign o_eq = (i_op1 == i_op2);
    // Unsigned ordering also works for signed operands with matching signs.
    // With different signs, the negative operand is the smaller signed value.
    assign o_slt = (~i_unsigned & (i_op1[31] ^ i_op2[31]))
        ? i_op1[31]
        : (i_op1 < i_op2);
endmodule

`default_nettype wire
