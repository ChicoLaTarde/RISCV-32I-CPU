`default_nettype none

// Tagged BTB with bimodal/gshare tournament direction and a resolved return
// stack. Capture both direction predictions and the history-table index with
// each instruction; train only once when a nonfaulting Execute instruction moves.
module branch_predictor #(
    parameter ENABLE = 1,
    parameter HYBRID_EN = 1,
    parameter RAS_EN = 1
) (
    input wire i_clk,
    input wire i_rst,
    input wire [31:0] i_lookup_pc,
    output wire [31:0] o_next_pc,
    output wire [9:0] o_index,
    input wire i_update,
    input wire [31:0] i_pc,
    input wire [9:0] i_index,
    input wire i_control,
    input wire i_branch,
    input wire i_taken,
    input wire i_call,
    input wire i_return,
    input wire [31:0] i_target
);
    reg [63:0] valid, conditional, returns;
    reg [511:0] bimodal, chooser;
    reg [31:0] return_stack [0:15];
    reg [3:0] stack_pointer;
    reg [4:0] stack_count;
    wire [3:0] stack_top;
    wire [7:0] global_index, local_index;
    wire [1:0] local_prediction, local_update, choice, choice_update;
    wire direction;
    reg [23:0] tags [0:63];
    reg [31:0] targets [0:63];
    reg [511:0] counters;
    reg [7:0] history;
    wire [5:0] lookup_slot, update_slot;
    wire [1:0] prediction, update_counter;
    wire hit;

    assign lookup_slot = i_lookup_pc[7:2];
    assign update_slot = i_pc[7:2];
    assign global_index = i_lookup_pc[9:2] ^ history;
    assign local_index = i_lookup_pc[9:2];
    assign local_prediction = bimodal[{local_index,1'b0} +: 2];
    assign local_update = bimodal[{i_pc[9:2],1'b0} +: 2];
    assign choice = chooser[{local_index,1'b0} +: 2];
    assign choice_update = chooser[{i_pc[9:2],1'b0} +: 2];
    assign direction = HYBRID_EN ? (choice[1] ? prediction[1] : local_prediction[1]) : prediction[1];
    assign stack_top = stack_pointer - 1'b1;
    assign o_index = {local_prediction[1],prediction[1],global_index};
    assign prediction = counters[{global_index, 1'b0} +: 2];
    assign update_counter = counters[{i_index[7:0], 1'b0} +: 2];
    assign hit = valid[lookup_slot] && (tags[lookup_slot] == i_lookup_pc[31:8]);
    assign o_next_pc = (ENABLE && !i_rst && hit &&
                        (!conditional[lookup_slot] || direction)) ?
                       ((RAS_EN && returns[lookup_slot] && stack_count != 0) ? return_stack[stack_top] : targets[lookup_slot]) : i_lookup_pc + 32'd4;

    always @(posedge i_clk) begin
        if (i_rst) begin
            valid <= 64'b0;
            conditional <= 64'b0;
            counters <= {256{2'b01}};
            history <= 8'b0;
            returns <= 0; bimodal <= {256{2'b01}}; chooser <= {256{2'b01}};
            stack_pointer <= 0; stack_count <= 0;
        end else if (ENABLE && i_update) begin
            if (i_control) begin
                valid[update_slot] <= 1'b1;
                tags[update_slot] <= i_pc[31:8];
                targets[update_slot] <= i_target;
                conditional[update_slot] <= i_branch;
                returns[update_slot] <= i_return;
            end else if (valid[update_slot] && (tags[update_slot] == i_pc[31:8])) begin
                // A changed instruction at the same PC must not keep a stale BTB entry.
                valid[update_slot] <= 1'b0;
            end
            if (RAS_EN) begin
                if (i_call) begin
                    if (i_return && stack_count != 0)
                        return_stack[stack_top] <= i_pc + 32'd4;
                    else begin
                        return_stack[stack_pointer] <= i_pc + 32'd4;
                        stack_pointer <= stack_pointer + 1'b1;
                        stack_count <= (stack_count == 16) ? 16 : stack_count + 1'b1;
                    end
                end else if (i_return && stack_count != 0) begin
                    stack_pointer <= stack_pointer - 1'b1;
                    stack_count <= stack_count - 1'b1;
                end
            end
            if (i_branch) begin
                if (HYBRID_EN) begin
                    bimodal[{i_pc[9:2],1'b0} +: 2] <= i_taken ?
                        ((local_update == 3) ? 3 : local_update + 1'b1) :
                        ((local_update == 0) ? 0 : local_update - 1'b1);
                    if (i_index[9] != i_index[8])
                        chooser[{i_pc[9:2],1'b0} +: 2] <= (i_index[8] == i_taken) ?
                            ((choice_update == 3) ? 3 : choice_update + 1'b1) :
                            ((choice_update == 0) ? 0 : choice_update - 1'b1);
                end
                history <= {history[6:0], i_taken};
                counters[{i_index[7:0], 1'b0} +: 2] <= i_taken ?
                    ((update_counter == 2'b11) ? 2'b11 : update_counter + 1'b1) :
                    ((update_counter == 2'b00) ? 2'b00 : update_counter - 1'b1);
            end
        end
    end
endmodule

`default_nettype wire
