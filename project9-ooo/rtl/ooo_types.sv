`default_nettype none
package ooo_types;
    // Thirty-two-entry window: a producer's physical name is its ROB slot.
    // Packed records keep module boundaries explicit and waveforms readable.
    typedef logic [4:0] tag_t;
    typedef struct packed {
        logic [31:0] inst, pc, imm;
        logic [31:0] predicted_next_pc;
        logic [9:0] predictor_index;
        logic [4:0] rs1, rs2, rd;
        logic [2:0] alu_op;
        logic alu_sub, alu_unsigned, alu_arith;
        logic [1:0] op1_sel, op2_sel, wb_sel;
        logic reg_wen, mem_ren, mem_wen;
        logic is_branch, is_jal, is_jalr, illegal;
        logic uses_rs1, uses_rs2;
    } uop_t;
    typedef struct packed {
        logic [31:0] inst, pc, predicted_next_pc;
        logic [9:0] predictor_index;
    } fetch_t;
    typedef struct packed {
        logic valid, ready;
        logic [31:0] value;
    } producer_t;
    typedef struct packed {
        logic valid, trap, halt;
        logic [31:0] inst, pc, next_pc;
        logic [4:0] rs1, rs2, rd;
        logic [31:0] src1, src2, value;
        logic mem_ren, mem_wen;
        logic [31:0] address, store_data, load_raw;
        logic [3:0] mask;
    } retire_t;
    typedef struct packed {
        logic ready;
        tag_t tag;
        logic [31:0] value;
    } operand_t;
    typedef struct packed {
        tag_t tag;
        uop_t uop;
        operand_t src1, src2;
    } issue_t;
    typedef struct packed {
        logic [31:0] value, next_pc, src1, src2;
        logic [31:0] address, store_data, load_raw;
        logic [3:0] mask;
        logic trap, halt;
    } result_t;
    typedef struct packed {
        logic valid;
        tag_t tag;
        logic [31:0] value;
    } wakeup_t;
    typedef struct packed {
        logic valid, done;
        uop_t uop;
        result_t result;
    } rob_entry_t;
endpackage
`default_nettype wire
