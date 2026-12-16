`default_nettype none

// Single-demand, write-through/write-allocate cache. 64 main lines = 1 KiB.
// 2/4-way tree replacement, exclusive 11-line LRU victim buffer, two prefetch lines
// and one in-flight prefetch line. Extra payload: 176+32+16+12+4 = 240 B.
// Main/victim/prefetch hits proceed during a background fill. A demand miss
// cancels an unrelated prefetch after draining its already accepted responses.
// This controller owns only the pending demand; helpers own independent storage.
module cache_advanced #(
    parameter WAYS = 4,
    parameter PREFETCH_EN = 1,
    parameter VICTIM_EN = 1,
    parameter VICTIM_LRU_EN = 1,
    parameter READ_AHEAD = 0
) (
    input wire i_clk,
    input wire i_rst,
    input wire i_quiesce,
    output wire o_idle,
    input wire i_mem_ready,
    output wire [31:0] o_mem_addr,
    output wire o_mem_ren,
    output wire o_mem_wen,
    output wire [31:0] o_mem_wdata,
    input wire [31:0] i_mem_rdata,
    input wire i_mem_valid,
    output wire o_busy,
    input wire [31:0] i_req_addr,
    input wire [4:0] i_read_set,
    input wire i_req_ren,
    input wire i_req_wen,
    input wire [3:0] i_req_mask,
    input wire [31:0] i_req_wdata,
    output wire [31:0] o_res_rdata,
    output wire [127:0] o_res_line,
    output wire o_res_line_valid
);
    localparam [1:0] LOOKUP = 0, REFILL = 1, WAIT_STORE = 2, READ_RESPONSE = 3;
    reg [1:0] state;
    reg [31:0] saved_addr, saved_data;
    reg [3:0] saved_mask;
    reg saved_write;
    reg [5:0] saved_slot;
    reg [2:0] sent, received;

    wire lookup, request, hit, miss, promote, store_hit;
    wire main_hit, victim_found, prefetch_found, victim_hit, prefetch_hit, aux_read;
    wire [5:0] hit_slot, replace_slot, write_slot;
    wire [127:0] main_line, evict_line, victim_line, prefetch_line, source_line;
    wire [27:0] evict_key, probe_key;
    wire evict_valid, probe_hit;
    wire [31:0] main_word, source_word, byte_mask, merged_word;
    wire [3:0] write_words;
    wire [127:0] write_data;

    wire write_space, writes_empty, push_pending, push_store;
    wire [31:0] queued_addr;
    wire pf_active, pf_read, saved_prefetch_hit;
    wire [31:0] pf_addr;
    wire [127:0] saved_prefetch_line;
    wire demand_read, demand_response, finish_refill, copy_prefetch, fill_complete;
    wire [31:0] saved_byte_mask, refill_store_word, saved_prefetch_word, prefetched_store_word, pending_word;

    // LOOKUP: read a hit immediately; otherwise reserve one destination slot.
    assign lookup = state == LOOKUP;
    assign request = i_req_ren || i_req_wen;
    assign victim_hit = !main_hit && victim_found;
    assign prefetch_hit = !main_hit && !victim_hit && prefetch_found;
    assign hit = main_hit || victim_hit || prefetch_hit;
    assign miss = lookup && request && !hit;
    assign promote = lookup && request && !main_hit && hit;
    assign store_hit = lookup && i_req_wen && hit && write_space;
    assign aux_read = READ_AHEAD && lookup && i_req_ren && !main_hit && hit;
    // Select the demand word in parallel with source selection. Only
    // promotions need the full auxiliary line on the write path.
    wire [6:0] word_base = {i_req_addr[3:2], 5'b0};
    assign source_line = victim_hit ? victim_line : prefetch_line;
    assign source_word =
        ((READ_AHEAD ? main_word : main_line[word_base +: 32]) & {32{main_hit}}) |
        (victim_line[word_base +: 32] & {32{victim_hit}}) |
        (prefetch_line[word_base +: 32] & {32{prefetch_hit}});
    assign byte_mask = {{8{i_req_mask[3]}}, {8{i_req_mask[2]}}, {8{i_req_mask[1]}}, {8{i_req_mask[0]}}};
    assign merged_word = (source_word & ~byte_mask) | (i_req_wdata & byte_mask);
    // The synchronous RAM keeps reading the Execute set. A stalled load uses
    // its saved word on completion, even if the RAM now holds a different set.
    assign o_res_rdata = i_rst ? 32'b0 :
        !READ_AHEAD ? (hit ? source_word : 32'b0) :
        state == READ_RESPONSE ? saved_data : main_hit ? main_word : 32'b0;
    assign o_busy = !i_rst && (!READ_AHEAD || state != READ_RESPONSE) &&
        (!lookup || (request && !hit) || (i_req_wen && !write_space) || aux_read);
    // I-side packet read reuses the existing banked hit line; no extra data storage.
    assign o_res_line = main_hit ? main_line : victim_hit ? victim_line : prefetch_line;
    assign o_res_line_valid = !i_rst && lookup && hit && !READ_AHEAD;
    assign o_idle = lookup && !pf_active && writes_empty;
    assign write_slot = lookup ? (main_hit ? hit_slot : replace_slot) : saved_slot;

    // REFILL: pipeline four word requests; reuse a completed matching prefetch.
    assign copy_prefetch = state == REFILL && sent == 0 && !pf_active && saved_prefetch_hit;
    assign demand_read = !i_rst && !pf_active && writes_empty && i_mem_ready &&
                         (miss || (state == REFILL && sent < 4 && !copy_prefetch));
    assign demand_response = !pf_active && i_mem_valid && state == REFILL &&
                             ((received < sent) || demand_read);
    assign finish_refill = demand_response && received == 3;
    assign fill_complete = finish_refill || copy_prefetch;

    // Capture the complete store word once available; no second main-RAM port.
    assign saved_byte_mask = {{8{saved_mask[3]}}, {8{saved_mask[2]}}, {8{saved_mask[1]}}, {8{saved_mask[0]}}};
    assign refill_store_word = (i_mem_rdata & ~saved_byte_mask) | (saved_data & saved_byte_mask);
    assign saved_prefetch_word = saved_prefetch_line[{saved_addr[3:2], 5'b0} +: 32];
    assign prefetched_store_word = (saved_prefetch_word & ~saved_byte_mask) | (saved_data & saved_byte_mask);
    assign pending_word = copy_prefetch ? prefetched_store_word :
                          (finish_refill && saved_addr[3:2] == received[1:0]) ? refill_store_word : saved_data;
    assign push_pending = state == WAIT_STORE || fill_complete;
    assign push_store = (push_pending && saved_write) || (lookup && i_req_wen && hit);

    // One write command feeds every main-cache bank. Priority is explicit:
    // pending store, hit store, line promotion, copied prefetch, memory response.
    wire [3:0] hit_words, pending_words, refill_words;
    wire first_word;
    assign hit_words = {4{store_hit}} &
        {i_req_addr[3:2] == 2'd3, i_req_addr[3:2] == 2'd2, i_req_addr[3:2] == 2'd1, i_req_addr[3:2] == 2'd0};
    assign pending_words = {4{saved_write && write_space && push_pending}} &
        {saved_addr[3:2] == 2'd3, saved_addr[3:2] == 2'd2, saved_addr[3:2] == 2'd1, saved_addr[3:2] == 2'd0};
    assign refill_words = {4{demand_response}} &
        {received[1:0] == 2'd3, received[1:0] == 2'd2, received[1:0] == 2'd1, received[1:0] == 2'd0};
    assign first_word = miss && demand_read && i_mem_valid;
    assign write_words = {4{promote || copy_prefetch}} | hit_words |
                         pending_words | refill_words | {3'b0, first_word};
    assign write_data[31:0] = pending_words[0] ? pending_word :
        hit_words[0] ? merged_word : promote ? source_line[31:0] :
        copy_prefetch ? saved_prefetch_line[31:0] : i_mem_rdata;
    assign write_data[63:32] = pending_words[1] ? pending_word :
        hit_words[1] ? merged_word : promote ? source_line[63:32] :
        copy_prefetch ? saved_prefetch_line[63:32] : i_mem_rdata;
    assign write_data[95:64] = pending_words[2] ? pending_word :
        hit_words[2] ? merged_word : promote ? source_line[95:64] :
        copy_prefetch ? saved_prefetch_line[95:64] : i_mem_rdata;
    assign write_data[127:96] = pending_words[3] ? pending_word :
        hit_words[3] ? merged_word : promote ? source_line[127:96] :
        copy_prefetch ? saved_prefetch_line[127:96] : i_mem_rdata;

    cache_array #(.WAYS(WAYS), .READ_AHEAD(READ_AHEAD)) main_array (
        .i_clk(i_clk), .i_rst(i_rst), .i_addr(i_req_addr), .i_read_set(i_read_set),
        .o_hit(main_hit), .o_hit_slot(hit_slot), .o_hit_line(main_line), .o_hit_word(main_word),
        .o_replace_slot(replace_slot), .o_evict_valid(evict_valid),
        .o_evict_key(evict_key), .o_evict_line(evict_line),
        .i_probe_key(probe_key), .o_probe_hit(probe_hit),
        .i_write_slot(write_slot), .i_write_words(write_words), .i_write_data(write_data),
        .i_write_tag(lookup && request && !main_hit),
        .i_write_valid(miss || promote || fill_complete), .i_valid(!miss),
        .i_touch((lookup && request && hit) || fill_complete)
    );

    cache_victim #(.ENABLE(VICTIM_EN), .LRU_EN(VICTIM_LRU_EN)) victim_buffer (
        .i_clk(i_clk), .i_rst(i_rst), .i_key(i_req_addr[31:4]),
        .o_hit(victim_found), .o_line(victim_line),
        .i_access(lookup && request && !main_hit), .i_evict_valid(evict_valid),
        .i_evict_key(evict_key), .i_evict_line(evict_line)
    );

    cache_prefetch #(.ENABLE(PREFETCH_EN)) prefetcher (
        .i_clk(i_clk), .i_rst(i_rst), .i_quiesce(i_quiesce),
        .i_lookup(lookup), .i_observe(lookup && request), .i_store(lookup && i_req_wen),
        .i_miss(miss), .i_writes_empty(writes_empty),
        .i_key(i_req_addr[31:4]), .i_saved_key(saved_addr[31:4]),
        .o_hit(prefetch_found), .o_line(prefetch_line),
        .o_saved_hit(saved_prefetch_hit), .o_saved_line(saved_prefetch_line),
        .i_consume(promote && prefetch_hit), .i_consume_saved(copy_prefetch),
        .o_probe_key(probe_key), .i_probe_hit(probe_hit), .o_active(pf_active),
        .i_mem_ready(i_mem_ready), .i_mem_valid(i_mem_valid), .i_mem_rdata(i_mem_rdata),
        .o_mem_ren(pf_read), .o_mem_addr(pf_addr)
    );

    cache_write_queue write_queue (
        .i_clk(i_clk), .i_rst(i_rst), .i_push(push_store),
        .i_addr(push_pending ? saved_addr : i_req_addr),
        .i_data(push_pending ? pending_word : merged_word),
        .o_space(write_space), .o_empty(writes_empty),
        .i_mem_ready(i_mem_ready), .o_mem_wen(o_mem_wen),
        .o_mem_addr(queued_addr), .o_mem_data(o_mem_wdata)
    );

    // Backing-memory priority: ordered stores, active prefetch, demand refill.
    assign o_mem_ren = demand_read || pf_read;
    assign o_mem_addr = !writes_empty ? queued_addr : pf_active ? pf_addr :
                       lookup ? {i_req_addr[31:4], 4'b0} : {saved_addr[31:4], sent[1:0], 2'b0};

    always @(posedge i_clk) begin
        if (i_rst) begin
            state <= LOOKUP;
            saved_addr <= 0;
            saved_data <= 0;
            saved_mask <= 0;
            saved_write <= 0;
            saved_slot <= 0;
            sent <= 0;
            received <= 0;
        end else begin
            case (state)
                LOOKUP: begin
                    if (aux_read) begin
                        saved_data <= source_word;
                        state <= READ_RESPONSE;
                    end else if (miss || (i_req_wen && !write_space)) begin
                        saved_addr <= i_req_addr;
                        saved_mask <= i_req_mask;
                        saved_write <= i_req_wen;
                        saved_slot <= main_hit ? hit_slot : replace_slot;
                        if (hit) saved_data <= merged_word;
                        else if (demand_read && i_mem_valid && i_req_addr[3:2] == 0)
                            saved_data <= (READ_AHEAD && !i_req_wen) ? i_mem_rdata :
                                ((i_mem_rdata & ~byte_mask) | (i_req_wdata & byte_mask));
                        else saved_data <= i_req_wdata;
                        if (miss) begin
                            state <= REFILL;
                            sent <= demand_read ? 1 : 0;
                            received <= (demand_read && i_mem_valid) ? 1 : 0;
                        end else state <= WAIT_STORE;
                    end
                end
                REFILL: begin
                    if (copy_prefetch) begin
                        if (saved_write) saved_data <= pending_word;
                        else if (READ_AHEAD) saved_data <= saved_prefetch_word;
                    end else begin
                        if (demand_read) sent <= sent + 1'b1;
                        if (demand_response) begin
                            received <= received + 1'b1;
                            if (saved_addr[3:2] == received[1:0]) begin
                                if (saved_write) saved_data <= refill_store_word;
                                else if (READ_AHEAD) saved_data <= i_mem_rdata;
                            end
                        end
                    end
                    if (fill_complete) begin
                        if (READ_AHEAD && !saved_write) state <= READ_RESPONSE;
                        else state <= (saved_write && !write_space) ? WAIT_STORE : LOOKUP;
                    end
                end
                READ_RESPONSE: state <= LOOKUP;
                WAIT_STORE: begin
                    if (write_space) state <= LOOKUP;
                end
                default: state <= LOOKUP;
            endcase
        end
    end
endmodule

`default_nettype wire
