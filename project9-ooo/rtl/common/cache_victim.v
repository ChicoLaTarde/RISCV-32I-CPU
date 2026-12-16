`default_nettype none

// Exclusive victim lines. A hit swaps with the selected main-cache line.
// LRU mode uses 11 ranked entries; comparison mode uses eight round-robin entries.
module cache_victim #(
    parameter ENABLE = 1,
    parameter LRU_EN = 1
) (
    input wire i_clk,
    input wire i_rst,
    input wire [27:0] i_key,
    output wire o_hit,
    output wire [127:0] o_line,
    input wire i_access,
    input wire i_evict_valid,
    input wire [27:0] i_evict_key,
    input wire [127:0] i_evict_line
);
    localparam LINES = LRU_EN ? 11 : 8;
    localparam [3:0] LAST = LRU_EN ? 4'd10 : 4'd7;
    reg [10:0] valid;
    reg [127:0] data [0:LINES-1];
    reg [27:0] tags [0:10];
    wire [3:0] age [0:10];
    reg [3:0] round_robin;
    wire [10:0] match_bits, invalid_bits;
    wire [3:0] hit_index, insert_index, oldest_index, selected;
    wire touch;

    assign o_hit = ENABLE && (|match_bits);
    assign o_line = data[hit_index];
    assign selected = o_hit ? hit_index : insert_index;
    assign touch = ENABLE && i_access && (o_hit || i_evict_valid);
    assign match_bits[0] = (0 < LINES) && valid[0] && tags[0] == i_key;
    assign invalid_bits[0] = (0 < LINES) && !valid[0];
    assign match_bits[1] = (1 < LINES) && valid[1] && tags[1] == i_key;
    assign invalid_bits[1] = (1 < LINES) && !valid[1];
    assign match_bits[2] = (2 < LINES) && valid[2] && tags[2] == i_key;
    assign invalid_bits[2] = (2 < LINES) && !valid[2];
    assign match_bits[3] = (3 < LINES) && valid[3] && tags[3] == i_key;
    assign invalid_bits[3] = (3 < LINES) && !valid[3];
    assign match_bits[4] = (4 < LINES) && valid[4] && tags[4] == i_key;
    assign invalid_bits[4] = (4 < LINES) && !valid[4];
    assign match_bits[5] = (5 < LINES) && valid[5] && tags[5] == i_key;
    assign invalid_bits[5] = (5 < LINES) && !valid[5];
    assign match_bits[6] = (6 < LINES) && valid[6] && tags[6] == i_key;
    assign invalid_bits[6] = (6 < LINES) && !valid[6];
    assign match_bits[7] = (7 < LINES) && valid[7] && tags[7] == i_key;
    assign invalid_bits[7] = (7 < LINES) && !valid[7];
    assign match_bits[8] = (8 < LINES) && valid[8] && tags[8] == i_key;
    assign invalid_bits[8] = (8 < LINES) && !valid[8];
    assign match_bits[9] = (9 < LINES) && valid[9] && tags[9] == i_key;
    assign invalid_bits[9] = (9 < LINES) && !valid[9];
    assign match_bits[10] = (10 < LINES) && valid[10] && tags[10] == i_key;
    assign invalid_bits[10] = (10 < LINES) && !valid[10];

    // Lowest matching/invalid entry wins; full LRU ranks contain LAST.
    assign hit_index =
        match_bits[0] ? 4'd0 :
        match_bits[1] ? 4'd1 :
        match_bits[2] ? 4'd2 :
        match_bits[3] ? 4'd3 :
        match_bits[4] ? 4'd4 :
        match_bits[5] ? 4'd5 :
        match_bits[6] ? 4'd6 :
        match_bits[7] ? 4'd7 :
        match_bits[8] ? 4'd8 :
        match_bits[9] ? 4'd9 :
        match_bits[10] ? 4'd10 : 4'd0;
    assign oldest_index =
        (valid[10] && age[10] == LAST) ? 4'd10 :
        (valid[9] && age[9] == LAST) ? 4'd9 :
        (valid[8] && age[8] == LAST) ? 4'd8 :
        (valid[7] && age[7] == LAST) ? 4'd7 :
        (valid[6] && age[6] == LAST) ? 4'd6 :
        (valid[5] && age[5] == LAST) ? 4'd5 :
        (valid[4] && age[4] == LAST) ? 4'd4 :
        (valid[3] && age[3] == LAST) ? 4'd3 :
        (valid[2] && age[2] == LAST) ? 4'd2 :
        (valid[1] && age[1] == LAST) ? 4'd1 :
        (valid[0] && age[0] == LAST) ? 4'd0 : 4'd0;
    assign insert_index =
        invalid_bits[0] ? 4'd0 :
        invalid_bits[1] ? 4'd1 :
        invalid_bits[2] ? 4'd2 :
        invalid_bits[3] ? 4'd3 :
        invalid_bits[4] ? 4'd4 :
        invalid_bits[5] ? 4'd5 :
        invalid_bits[6] ? 4'd6 :
        invalid_bits[7] ? 4'd7 :
        invalid_bits[8] ? 4'd8 :
        invalid_bits[9] ? 4'd9 :
        invalid_bits[10] ? 4'd10 :
        LRU_EN ? oldest_index : round_robin;

    cache_victim_rank #(.ENTRY(4'd0)) rank0 (
        .i_clk(i_clk), .i_rst(i_rst), .i_touch(touch),
        .i_valid(valid[0]), .i_selected(selected), .i_selected_valid(valid[selected]),
        .i_selected_age(age[selected]), .i_new_valid(i_evict_valid), .o_age(age[0])
    );
    cache_victim_rank #(.ENTRY(4'd1)) rank1 (
        .i_clk(i_clk), .i_rst(i_rst), .i_touch(touch),
        .i_valid(valid[1]), .i_selected(selected), .i_selected_valid(valid[selected]),
        .i_selected_age(age[selected]), .i_new_valid(i_evict_valid), .o_age(age[1])
    );
    cache_victim_rank #(.ENTRY(4'd2)) rank2 (
        .i_clk(i_clk), .i_rst(i_rst), .i_touch(touch),
        .i_valid(valid[2]), .i_selected(selected), .i_selected_valid(valid[selected]),
        .i_selected_age(age[selected]), .i_new_valid(i_evict_valid), .o_age(age[2])
    );
    cache_victim_rank #(.ENTRY(4'd3)) rank3 (
        .i_clk(i_clk), .i_rst(i_rst), .i_touch(touch),
        .i_valid(valid[3]), .i_selected(selected), .i_selected_valid(valid[selected]),
        .i_selected_age(age[selected]), .i_new_valid(i_evict_valid), .o_age(age[3])
    );
    cache_victim_rank #(.ENTRY(4'd4)) rank4 (
        .i_clk(i_clk), .i_rst(i_rst), .i_touch(touch),
        .i_valid(valid[4]), .i_selected(selected), .i_selected_valid(valid[selected]),
        .i_selected_age(age[selected]), .i_new_valid(i_evict_valid), .o_age(age[4])
    );
    cache_victim_rank #(.ENTRY(4'd5)) rank5 (
        .i_clk(i_clk), .i_rst(i_rst), .i_touch(touch),
        .i_valid(valid[5]), .i_selected(selected), .i_selected_valid(valid[selected]),
        .i_selected_age(age[selected]), .i_new_valid(i_evict_valid), .o_age(age[5])
    );
    cache_victim_rank #(.ENTRY(4'd6)) rank6 (
        .i_clk(i_clk), .i_rst(i_rst), .i_touch(touch),
        .i_valid(valid[6]), .i_selected(selected), .i_selected_valid(valid[selected]),
        .i_selected_age(age[selected]), .i_new_valid(i_evict_valid), .o_age(age[6])
    );
    cache_victim_rank #(.ENTRY(4'd7)) rank7 (
        .i_clk(i_clk), .i_rst(i_rst), .i_touch(touch),
        .i_valid(valid[7]), .i_selected(selected), .i_selected_valid(valid[selected]),
        .i_selected_age(age[selected]), .i_new_valid(i_evict_valid), .o_age(age[7])
    );
    cache_victim_rank #(.ENTRY(4'd8)) rank8 (
        .i_clk(i_clk), .i_rst(i_rst), .i_touch(touch),
        .i_valid(valid[8]), .i_selected(selected), .i_selected_valid(valid[selected]),
        .i_selected_age(age[selected]), .i_new_valid(i_evict_valid), .o_age(age[8])
    );
    cache_victim_rank #(.ENTRY(4'd9)) rank9 (
        .i_clk(i_clk), .i_rst(i_rst), .i_touch(touch),
        .i_valid(valid[9]), .i_selected(selected), .i_selected_valid(valid[selected]),
        .i_selected_age(age[selected]), .i_new_valid(i_evict_valid), .o_age(age[9])
    );
    cache_victim_rank #(.ENTRY(4'd10)) rank10 (
        .i_clk(i_clk), .i_rst(i_rst), .i_touch(touch),
        .i_valid(valid[10]), .i_selected(selected), .i_selected_valid(valid[selected]),
        .i_selected_age(age[selected]), .i_new_valid(i_evict_valid), .o_age(age[10])
    );

    always @(posedge i_clk) begin
        if (i_rst) begin
            valid <= 0;
            round_robin <= 0;
        end else if (touch) begin
            data[selected] <= i_evict_line;
            tags[selected] <= i_evict_key;
            valid[selected] <= i_evict_valid;
            if (!o_hit) round_robin <= (selected == LAST) ? 0 : selected + 1'b1;
        end
    end
endmodule

// One exact-LRU rank. All ranks update together on a victim swap/insertion.
module cache_victim_rank #(
    parameter [3:0] ENTRY = 0
) (
    input wire i_clk,
    input wire i_rst,
    input wire i_touch,
    input wire i_valid,
    input wire [3:0] i_selected,
    input wire i_selected_valid,
    input wire [3:0] i_selected_age,
    input wire i_new_valid,
    output reg [3:0] o_age
);
    always @(posedge i_clk) begin
        if (i_rst) o_age <= 0;
        else if (i_touch) begin
            if (i_selected == ENTRY) o_age <= 0;
            else if (i_valid) begin
                if (!i_selected_valid && i_new_valid)
                    o_age <= o_age + 1'b1;
                else if (i_selected_valid && i_new_valid && o_age < i_selected_age)
                    o_age <= o_age + 1'b1;
                else if (i_selected_valid && !i_new_valid && o_age > i_selected_age)
                    o_age <= o_age - 1'b1;
            end
        end
    end
endmodule

`default_nettype wire
