`default_nettype none

// 1 KiB main array: banked words, compact tags, invalid-first tree PLRU.
// One request-set read supplies both the hit line and the line being evicted.
module cache_array #(
    parameter WAYS = 4,
    parameter READ_AHEAD = 0
) (
    input wire i_clk,
    input wire i_rst,
    input wire [31:0] i_addr,
    input wire [4:0] i_read_set,
    output wire o_hit,
    output wire [5:0] o_hit_slot,
    output wire [127:0] o_hit_line,
    output wire [31:0] o_hit_word,
    output wire [5:0] o_replace_slot,
    output wire o_evict_valid,
    output wire [27:0] o_evict_key,
    output wire [127:0] o_evict_line,

    // The prefetcher only probes metadata, never the data RAM.
    input wire [27:0] i_probe_key,
    output wire o_probe_hit,

    // All mutations use one selected slot; payload has one port per word bank.
    input wire [5:0] i_write_slot,
    input wire [3:0] i_write_words,
    input wire [127:0] i_write_data,
    input wire i_write_tag,
    input wire i_write_valid,
    input wire i_valid,
    input wire i_touch
);
    localparam WAY_BITS = (WAYS == 4) ? 2 : 1;
    localparam SET_BITS = 6 - WAY_BITS;
    localparam SETS = 64 >> WAY_BITS;
    reg [63:0] valid;
    reg [2:0] plru [0:31];
    wire [SET_BITS-1:0] read_set, write_set;
    wire [WAY_BITS-1:0] write_way;
    wire [3:0] way_hit, way_valid, probe_hit;
    wire [127:0] line_data [0:3];
    wire [27:0] line_key [0:3];
    wire [5:0] slot [0:3];
    wire [5:0] probe_slot [0:3];
    wire [1:0] hit_way, replace_way;
    wire [2:0] tree;
    reg [127:0] forwarded_line;
    reg [3:0] forwarded_words;
    reg [WAY_BITS-1:0] forwarded_way;
    wire [6:0] word_base;
    wire forward_hit_word;
    wire [3:0] evict_forward;
    wire [127:0] evict_line;

    assign read_set = i_addr[SET_BITS+3:4];
    assign write_set = i_write_slot[5:WAY_BITS];
    assign write_way = i_write_slot[WAY_BITS-1:0];
    assign tree = plru[read_set];
    assign o_hit = |way_hit;
    assign o_probe_hit = |probe_hit;
    assign o_hit_slot = ({{(6-SET_BITS){1'b0}}, read_set} << WAY_BITS) | {4'b0, hit_way};
    assign o_replace_slot = ({{(6-SET_BITS){1'b0}}, read_set} << WAY_BITS) | {4'b0, replace_way};
    assign o_hit_line = line_data[hit_way];

    // Tags are unique within a set. Use the match bits to select only the
    // requested word from the synchronous bank outputs.
    assign word_base = {i_addr[3:2], 5'b0};
    assign forward_hit_word = (hit_way[WAY_BITS-1:0] == forwarded_way) &&
                              forwarded_words[i_addr[3:2]];
    assign o_hit_word = forward_hit_word ? forwarded_line[word_base +: 32] :
        ((line_data[0][word_base +: 32] & {32{way_hit[0]}}) |
         (line_data[1][word_base +: 32] & {32{way_hit[1]}}) |
         (line_data[2][word_base +: 32] & {32{way_hit[2]}}) |
         (line_data[3][word_base +: 32] & {32{way_hit[3]}}));
    assign evict_forward = forwarded_words &
        {4{READ_AHEAD && replace_way[WAY_BITS-1:0] == forwarded_way}};
    assign evict_line = line_data[replace_way];
    assign o_evict_line = {
        evict_forward[3] ? forwarded_line[127:96] : evict_line[127:96],
        evict_forward[2] ? forwarded_line[95:64] : evict_line[95:64],
        evict_forward[1] ? forwarded_line[63:32] : evict_line[63:32],
        evict_forward[0] ? forwarded_line[31:0] : evict_line[31:0]};
    assign o_evict_key = line_key[replace_way];
    assign o_evict_valid = valid[o_replace_slot];
    assign hit_way = (WAYS == 4) ?
        (way_hit[0] ? 2'd0 : way_hit[1] ? 2'd1 : way_hit[2] ? 2'd2 : 2'd3) :
        (way_hit[0] ? 2'd0 : 2'd1);
    assign replace_way = (WAYS == 4) ?
        (!way_valid[0] ? 2'd0 : !way_valid[1] ? 2'd1 :
         !way_valid[2] ? 2'd2 : !way_valid[3] ? 2'd3 :
         !tree[0] ? {1'b0, tree[1]} : {1'b1, tree[2]}) :
        (!way_valid[0] ? 2'd0 : !way_valid[1] ? 2'd1 : {1'b0, tree[0]});

    // Four explicit way instances. Constant WAYS removes the unused banks.
    assign slot[0] = ({{(6-SET_BITS){1'b0}}, read_set} << WAY_BITS) | 6'd0;
    assign probe_slot[0] = ({{(6-SET_BITS){1'b0}}, i_probe_key[SET_BITS-1:0]} << WAY_BITS) | 6'd0;
    assign way_valid[0] = (0 < WAYS) && valid[slot[0]];
    cache_way_bank #(.WAYS(WAYS), .WAY(0), .READ_AHEAD(READ_AHEAD)) way0 (
        .i_clk(i_clk), .i_rst(i_rst), .i_addr(i_addr), .i_read_set(i_read_set), .i_probe_key(i_probe_key),
        .i_valid(way_valid[0]), .i_probe_valid(valid[probe_slot[0]]),
        .o_hit(way_hit[0]), .o_probe_hit(probe_hit[0]),
        .o_line(line_data[0]), .o_key(line_key[0]),
        .i_write_slot(i_write_slot), .i_write_words(i_write_words),
        .i_write_data(i_write_data), .i_write_tag(i_write_tag)
    );
    assign slot[1] = ({{(6-SET_BITS){1'b0}}, read_set} << WAY_BITS) | 6'd1;
    assign probe_slot[1] = ({{(6-SET_BITS){1'b0}}, i_probe_key[SET_BITS-1:0]} << WAY_BITS) | 6'd1;
    assign way_valid[1] = (1 < WAYS) && valid[slot[1]];
    cache_way_bank #(.WAYS(WAYS), .WAY(1), .READ_AHEAD(READ_AHEAD)) way1 (
        .i_clk(i_clk), .i_rst(i_rst), .i_addr(i_addr), .i_read_set(i_read_set), .i_probe_key(i_probe_key),
        .i_valid(way_valid[1]), .i_probe_valid(valid[probe_slot[1]]),
        .o_hit(way_hit[1]), .o_probe_hit(probe_hit[1]),
        .o_line(line_data[1]), .o_key(line_key[1]),
        .i_write_slot(i_write_slot), .i_write_words(i_write_words),
        .i_write_data(i_write_data), .i_write_tag(i_write_tag)
    );
    assign slot[2] = ({{(6-SET_BITS){1'b0}}, read_set} << WAY_BITS) | 6'd2;
    assign probe_slot[2] = ({{(6-SET_BITS){1'b0}}, i_probe_key[SET_BITS-1:0]} << WAY_BITS) | 6'd2;
    assign way_valid[2] = (2 < WAYS) && valid[slot[2]];
    cache_way_bank #(.WAYS(WAYS), .WAY(2), .READ_AHEAD(READ_AHEAD)) way2 (
        .i_clk(i_clk), .i_rst(i_rst), .i_addr(i_addr), .i_read_set(i_read_set), .i_probe_key(i_probe_key),
        .i_valid(way_valid[2]), .i_probe_valid(valid[probe_slot[2]]),
        .o_hit(way_hit[2]), .o_probe_hit(probe_hit[2]),
        .o_line(line_data[2]), .o_key(line_key[2]),
        .i_write_slot(i_write_slot), .i_write_words(i_write_words),
        .i_write_data(i_write_data), .i_write_tag(i_write_tag)
    );
    assign slot[3] = ({{(6-SET_BITS){1'b0}}, read_set} << WAY_BITS) | 6'd3;
    assign probe_slot[3] = ({{(6-SET_BITS){1'b0}}, i_probe_key[SET_BITS-1:0]} << WAY_BITS) | 6'd3;
    assign way_valid[3] = (3 < WAYS) && valid[slot[3]];
    cache_way_bank #(.WAYS(WAYS), .WAY(3), .READ_AHEAD(READ_AHEAD)) way3 (
        .i_clk(i_clk), .i_rst(i_rst), .i_addr(i_addr), .i_read_set(i_read_set), .i_probe_key(i_probe_key),
        .i_valid(way_valid[3]), .i_probe_valid(valid[probe_slot[3]]),
        .o_hit(way_hit[3]), .o_probe_hit(probe_hit[3]),
        .o_line(line_data[3]), .o_key(line_key[3]),
        .i_write_slot(i_write_slot), .i_write_words(i_write_words),
        .i_write_data(i_write_data), .i_write_tag(i_write_tag)
    );

    // A block RAM read concurrent with a write to the same location may be
    // undefined. Forward the written words for the selected way after the edge.
    // The single write port makes one forwarding line sufficient for all ways.
    always @(posedge i_clk) begin
        if (i_rst) forwarded_words <= 4'b0;
        else if (READ_AHEAD && write_set == i_read_set[SET_BITS-1:0] && (|i_write_words)) begin
            forwarded_words <= i_write_words;
            forwarded_way <= write_way;
            forwarded_line <= i_write_data;
        end else forwarded_words <= 4'b0;
    end

    // One selected set changes on a hit/fill; reset metadata only.
    always @(posedge i_clk) begin
        if (i_rst) begin
            valid <= 0;
            plru[0] <= 0;
            plru[1] <= 0;
            plru[2] <= 0;
            plru[3] <= 0;
            plru[4] <= 0;
            plru[5] <= 0;
            plru[6] <= 0;
            plru[7] <= 0;
            plru[8] <= 0;
            plru[9] <= 0;
            plru[10] <= 0;
            plru[11] <= 0;
            plru[12] <= 0;
            plru[13] <= 0;
            plru[14] <= 0;
            plru[15] <= 0;
            plru[16] <= 0;
            plru[17] <= 0;
            plru[18] <= 0;
            plru[19] <= 0;
            plru[20] <= 0;
            plru[21] <= 0;
            plru[22] <= 0;
            plru[23] <= 0;
            plru[24] <= 0;
            plru[25] <= 0;
            plru[26] <= 0;
            plru[27] <= 0;
            plru[28] <= 0;
            plru[29] <= 0;
            plru[30] <= 0;
            plru[31] <= 0;
        end else begin
            if (i_write_valid) valid[i_write_slot] <= i_valid;
            if (i_touch) begin
                plru[write_set][0] <= !write_way[WAY_BITS-1];
                if (WAYS == 4) begin
                    if (write_way[WAY_BITS-1]) plru[write_set][2] <= !write_way[0];
                    else plru[write_set][1] <= !write_way[0];
                end
            end
        end
    end
endmodule

// One way: four single-port word banks and compact tags.
module cache_way_bank #(
    parameter WAYS = 4,
    parameter WAY = 0,
    parameter READ_AHEAD = 0
) (
    input wire i_clk,
    input wire i_rst,
    input wire [31:0] i_addr,
    input wire [4:0] i_read_set,
    input wire [27:0] i_probe_key,
    input wire i_valid,
    input wire i_probe_valid,
    output wire o_hit,
    output wire o_probe_hit,
    output wire [127:0] o_line,
    output wire [27:0] o_key,
    input wire [5:0] i_write_slot,
    input wire [3:0] i_write_words,
    input wire [127:0] i_write_data,
    input wire i_write_tag
);
    localparam WAY_BITS = (WAYS == 4) ? 2 : 1;
    localparam SET_BITS = 6 - WAY_BITS;
    localparam SETS = 64 >> WAY_BITS;
    localparam TAG_BITS = 28 - SET_BITS;
    localparam ACTIVE = WAY < WAYS;
    reg [TAG_BITS-1:0] tags [0:SETS-1];
    reg [31:0] word0 [0:SETS-1];
    reg [31:0] word1 [0:SETS-1];
    reg [31:0] word2 [0:SETS-1];
    reg [31:0] word3 [0:SETS-1];
    reg [127:0] sync_lines [0:SETS-1];
    reg [127:0] sync_line;
    wire [SET_BITS-1:0] read_set, write_set;
    wire select_write;

    assign read_set = i_addr[SET_BITS+3:4];
    assign write_set = i_write_slot[5:WAY_BITS];
    assign select_write = ACTIVE && (i_write_slot[WAY_BITS-1:0] == WAY[WAY_BITS-1:0]);
    assign o_hit = ACTIVE && i_valid && tags[read_set] == i_addr[31:SET_BITS+4];
    assign o_probe_hit = ACTIVE && i_probe_valid &&
                        tags[i_probe_key[SET_BITS-1:0]] == i_probe_key[27:SET_BITS];
    assign o_line = !ACTIVE ? 128'b0 : READ_AHEAD ? sync_line :
                    {word3[read_set], word2[read_set], word1[read_set], word0[read_set]};
    assign o_key = ACTIVE ? {tags[read_set], read_set} : 28'b0;

    always @(posedge i_clk) begin
        if (READ_AHEAD && ACTIVE) sync_line <= sync_lines[i_read_set[SET_BITS-1:0]];
        if (!i_rst && select_write) begin
            if (i_write_tag) tags[write_set] <= i_addr[31:SET_BITS+4];
            if (READ_AHEAD) begin
                if (i_write_words[0]) sync_lines[write_set][31:0] <= i_write_data[31:0];
                if (i_write_words[1]) sync_lines[write_set][63:32] <= i_write_data[63:32];
                if (i_write_words[2]) sync_lines[write_set][95:64] <= i_write_data[95:64];
                if (i_write_words[3]) sync_lines[write_set][127:96] <= i_write_data[127:96];
            end else begin
                if (i_write_words[0]) word0[write_set] <= i_write_data[31:0];
                if (i_write_words[1]) word1[write_set] <= i_write_data[63:32];
                if (i_write_words[2]) word2[write_set] <= i_write_data[95:64];
                if (i_write_words[3]) word3[write_set] <= i_write_data[127:96];
            end
        end
    end
endmodule

`default_nettype wire
