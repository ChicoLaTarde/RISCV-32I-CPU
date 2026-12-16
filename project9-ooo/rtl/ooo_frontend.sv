`default_nettype none
import ooo_types::*;
// Elastic fetch response and one outstanding request. Prediction metadata is
// captured at request acceptance, never reconstructed using newer history.
module ooo_frontend #(parameter RESET_ADDR = 32'b0, PREDICT_EN = 1, HYBRID_EN = 1) (
    input wire i_clk, i_rst, i_flush, i_stop,
    input wire [31:0] i_redirect_pc,
    input wire i_consume, i_train,
    input rob_entry_t i_retired,
    output reg o_valid,
    output reg [31:0] o_inst, o_pc, o_predicted_pc,
    output reg [9:0] o_predictor_index,
    input wire i_mem_ready, i_mem_valid,
    input wire [31:0] i_mem_rdata,
    output wire o_mem_ren,
    output wire [31:0] o_mem_addr
);
    reg [31:0] fetch_pc, pending_pc, pending_prediction;
    reg [9:0] pending_index;
    reg pending, discard;
    wire [31:0] prediction, train_target;
    wire [9:0] prediction_index;
    wire control, call_inst, return_inst, rd_link, rs1_link;
    assign control = i_retired.uop.is_branch || i_retired.uop.is_jal || i_retired.uop.is_jalr;
    assign rd_link = i_retired.uop.rd == 5'd1 || i_retired.uop.rd == 5'd5;
    assign rs1_link = i_retired.uop.rs1 == 5'd1 || i_retired.uop.rs1 == 5'd5;
    assign call_inst = (i_retired.uop.is_jal || i_retired.uop.is_jalr) && rd_link;
    assign return_inst = i_retired.uop.is_jalr && rs1_link &&
                         (!rd_link || i_retired.uop.rd != i_retired.uop.rs1);
    assign train_target = i_retired.uop.is_jalr ? i_retired.result.next_pc :
                           i_retired.uop.pc + i_retired.uop.imm;
    branch_predictor #(.ENABLE(PREDICT_EN), .HYBRID_EN(HYBRID_EN)) predictor (
        .i_clk(i_clk), .i_rst(i_rst), .i_lookup_pc(fetch_pc), .o_next_pc(prediction),
        .o_index(prediction_index), .i_update(i_train), .i_pc(i_retired.uop.pc),
        .i_index(i_retired.uop.predictor_index), .i_control(control),
        .i_branch(i_retired.uop.is_branch),
        .i_taken(i_retired.result.next_pc != i_retired.uop.pc + 32'd4),
        .i_call(call_inst), .i_return(return_inst), .i_target(train_target)
    );
    assign o_mem_addr = fetch_pc;
    assign o_mem_ren = !i_rst && !i_flush && !i_stop && !pending &&
                       (!o_valid || i_consume) && i_mem_ready;
    always @(posedge i_clk) begin
        if (i_rst) begin
            fetch_pc <= RESET_ADDR;
            pending_pc <= RESET_ADDR;
            pending_prediction <= RESET_ADDR;
            pending_index <= 10'b0;
            pending <= 1'b0;
            discard <= 1'b0;
            o_valid <= 1'b0;
            o_inst <= 32'b0;
            o_pc <= RESET_ADDR;
            o_predicted_pc <= RESET_ADDR;
            o_predictor_index <= 10'b0;
        end else if (i_flush) begin
            fetch_pc <= i_redirect_pc;
            o_valid <= 1'b0;
            pending <= pending && !i_mem_valid;
            discard <= pending && !i_mem_valid;
        end else begin
            if (i_consume) o_valid <= 1'b0;
            if (pending && i_mem_valid) begin
                pending <= 1'b0;
                discard <= 1'b0;
                if (!discard && !i_stop) begin
                    o_valid <= 1'b1;
                    o_inst <= i_mem_rdata;
                    o_pc <= pending_pc;
                    o_predicted_pc <= pending_prediction;
                    o_predictor_index <= pending_index;
                end
            end
            if (o_mem_ren) begin
                fetch_pc <= prediction;
                pending_pc <= fetch_pc;
                pending_prediction <= prediction;
                pending_index <= prediction_index;
                pending <= !i_mem_valid;
                if (i_mem_valid) begin
                    o_valid <= 1'b1;
                    o_inst <= i_mem_rdata;
                    o_pc <= fetch_pc;
                    o_predicted_pc <= prediction;
                    o_predictor_index <= prediction_index;
                end
            end
        end
    end
endmodule
`default_nettype wire
