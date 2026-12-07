`default_nettype none

// Single-demand, write-through/write-allocate cache. 64 main lines = 1 KiB.
// 2/4-way tree replacement, exclusive 11-line LRU victim buffer, two prefetch lines
// and one in-flight prefetch line. Extra payload: 176+32+16+12+4 = 240 B.
// Main/victim/prefetch hits proceed during a background fill. A demand miss
// cancels an unrelated prefetch after draining its already accepted responses.
module cache_advanced #(
    parameter WAYS = 4,
    parameter PREFETCH_EN = 1,
    parameter VICTIM_EN = 1,
    parameter VICTIM_LRU_EN = 1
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
    input wire i_req_ren,
    input wire i_req_wen,
    input wire [3:0] i_req_mask,
    input wire [31:0] i_req_wdata,
    output wire [31:0] o_res_rdata
);
    localparam VICTIM_LINES = VICTIM_LRU_EN ? 11 : 8;
    localparam [3:0] VICTIM_LAST = VICTIM_LRU_EN ? 4'd10 : 4'd7;
    localparam SET_BITS = (WAYS == 4) ? 4 : 5;
    localparam WAY_BITS = (WAYS == 4) ? 2 : 1;
    localparam SETS = 64 >> WAY_BITS;
    localparam [1:0] IDLE = 0, REFILL = 1, STORE = 2;
    reg [1:0] state;
    reg [127:0] data [0:63];
    reg [27:0] tags [0:63];
    reg [63:0] valid;
    reg [3*SETS-1:0] replacement;
    reg [31:0] saved_addr, saved_data;
    reg [3:0] saved_mask;
    reg saved_write;
    reg [5:0] saved_slot;
    reg [2:0] sent, received;

    reg [127:0] victim_data [0:VICTIM_LINES-1];
    reg [27:0] victim_tags [0:VICTIM_LINES-1];
    reg [VICTIM_LINES-1:0] victim_valid;
    reg [3:0] victim_age [0:VICTIM_LINES-1];
    reg [3:0] victim_round_robin;
    wire [VICTIM_LINES-1:0] victim_match;
    wire [3:0] oldest [0:VICTIM_LINES];
    wire [3:0] victim_index, victim_insert, victim_touch_index;
    wire victim_touch, victim_new_valid;

    reg [127:0] prefetch_data [0:1];
    reg [27:0] prefetch_tags [0:1];
    reg [1:0] prefetch_valid;
    reg prefetch_replace;
    reg pf_active, pf_discard, pf_candidate_valid, quiesced;
    reg [27:0] pf_line, pf_candidate, last_line;
    reg last_valid;
    reg [127:0] pf_fill;
    reg [2:0] pf_sent, pf_received;
    wire pf_read, pf_response, pf_abort, pf_finished;
    wire candidate_resident;
    wire [WAYS-1:0] candidate_match;

    reg [31:0] write_addr [0:2];
    reg [31:0] write_data [0:2];
    reg [1:0] write_head, write_tail, write_count;
    wire write_pop, write_push, write_space, push_saved;

    wire request, main_hit, victim_hit, prefetch_hit, hit;
    wire [WAYS-1:0] way_hit, way_valid;
    wire [SET_BITS-1:0] req_set, saved_set;
    wire [1:0] hit_way, replace_way;
    wire [5:0] hit_slot, replace_slot;
    wire [2:0] tree;
    wire [6:0] req_replacement_base, touch_replacement_base, req_set_ext, touch_set_ext;
    wire prefetch_index, saved_prefetch_index, saved_prefetch_hit;
    wire [127:0] source_line, merged_line, saved_prefetch_line;
    wire [31:0] source_word, byte_mask, merged_word;
    wire [31:0] saved_byte_mask, saved_old_word, saved_merged_word;
    wire miss, demand_read, demand_response, finish_refill, copy_prefetch;
    wire accepted_store, promote;
    wire [SET_BITS-1:0] touch_set;
    wire [1:0] touch_way;
    wire touch_main;

    assign req_set = i_req_addr[SET_BITS+3:4];
    assign saved_set = saved_addr[SET_BITS+3:4];
    assign request = i_req_ren || i_req_wen;
    genvar w;
    generate
        for (w=0; w<WAYS; w=w+1) begin : main_lookup
            wire [5:0] slot, candidate_slot;
            assign slot = (req_set << WAY_BITS) | w;
            assign candidate_slot = (pf_candidate[SET_BITS-1:0] << WAY_BITS) | w;
            assign way_valid[w] = valid[slot];
            assign way_hit[w] = valid[slot] && (tags[slot] == i_req_addr[31:4]);
            assign candidate_match[w] = valid[candidate_slot] && (tags[candidate_slot] == pf_candidate);
        end
    endgenerate
    assign main_hit = |way_hit;
    generate
        if (WAYS == 4) begin : four_way
            assign hit_way = way_hit[0] ? 2'd0 : way_hit[1] ? 2'd1 : way_hit[2] ? 2'd2 : 2'd3;
            assign replace_way = !way_valid[0] ? 2'd0 : !way_valid[1] ? 2'd1 :
                                 !way_valid[2] ? 2'd2 : !way_valid[3] ? 2'd3 :
                                 !tree[0] ? {1'b0,tree[1]} : {1'b1,tree[2]};
        end else begin : two_way
            assign hit_way = way_hit[0] ? 2'd0 : 2'd1;
            assign replace_way = !way_valid[0] ? 2'd0 : !way_valid[1] ? 2'd1 : {1'b0,tree[0]};
        end
    endgenerate
    assign req_set_ext = {{(7-SET_BITS){1'b0}},req_set};
    assign touch_set_ext = {{(7-SET_BITS){1'b0}},touch_set};
    assign req_replacement_base = (req_set_ext << 1) + req_set_ext;
    assign touch_replacement_base = (touch_set_ext << 1) + touch_set_ext;
    assign tree = replacement[req_replacement_base +: 3];
    assign hit_slot = ({{(6-SET_BITS){1'b0}},req_set} << WAY_BITS) | {4'b0,hit_way};
    assign replace_slot = ({{(6-SET_BITS){1'b0}},req_set} << WAY_BITS) | {4'b0,replace_way};

    genvar v;
    assign oldest[0] = 0;
    generate
        for (v=0; v<VICTIM_LINES; v=v+1) begin : victim_lookup
            assign victim_match[v] = VICTIM_EN && victim_valid[v] && (victim_tags[v] == i_req_addr[31:4]);
            assign oldest[v+1] = (victim_age[v] > victim_age[oldest[v]]) ? v : oldest[v];
            always @(posedge i_clk) begin
                if (i_rst)
                    victim_age[v] <= 0;
                else if (victim_touch) begin
                    if (victim_touch_index == v)
                        victim_age[v] <= 0;
                    else if (victim_valid[v]) begin
                        if (!victim_valid[victim_touch_index] && victim_new_valid)
                            victim_age[v] <= victim_age[v] + 1'b1;
                        else if (victim_valid[victim_touch_index] && victim_new_valid &&
                                 (victim_age[v] < victim_age[victim_touch_index]))
                            victim_age[v] <= victim_age[v] + 1'b1;
                        else if (victim_valid[victim_touch_index] && !victim_new_valid &&
                                 (victim_age[v] > victim_age[victim_touch_index]))
                            victim_age[v] <= victim_age[v] - 1'b1;
                    end
                end
            end
        end
    endgenerate
    wire [3:0] victim_first_hit [0:VICTIM_LINES];
    wire [3:0] first_invalid [0:VICTIM_LINES];
    assign victim_first_hit[VICTIM_LINES] = 0;
    assign first_invalid[VICTIM_LINES] = VICTIM_LRU_EN ? oldest[VICTIM_LINES] : victim_round_robin;
    genvar pick;
    generate
        for (pick=0; pick<VICTIM_LINES; pick=pick+1) begin : victim_select
            assign victim_first_hit[pick] = victim_match[pick] ? pick : victim_first_hit[pick+1];
            assign first_invalid[pick] = !victim_valid[pick] ? pick : first_invalid[pick+1];
        end
    endgenerate
    assign victim_index = victim_first_hit[0];
    assign victim_insert = first_invalid[0];
    assign victim_hit = !main_hit && (|victim_match);
    assign prefetch_index = !(prefetch_valid[0] && (prefetch_tags[0] == i_req_addr[31:4]));
    assign prefetch_hit = PREFETCH_EN && !main_hit && !victim_hit &&
                          ((prefetch_valid[0] && prefetch_tags[0] == i_req_addr[31:4]) ||
                           (prefetch_valid[1] && prefetch_tags[1] == i_req_addr[31:4]));
    assign hit = main_hit || victim_hit || prefetch_hit;
    assign source_line = main_hit ? data[hit_slot] : victim_hit ? victim_data[victim_index] : prefetch_data[prefetch_index];
    assign source_word = source_line[{i_req_addr[3:2],5'b0} +: 32];
    assign byte_mask = {{8{i_req_mask[3]}},{8{i_req_mask[2]}},{8{i_req_mask[1]}},{8{i_req_mask[0]}}};
    assign merged_word = (source_word & ~byte_mask) | (i_req_wdata & byte_mask);
    genvar b;
    generate
        for (b=0; b<4; b=b+1) begin : merge_line
            assign merged_line[(b<<5) +: 32] = (i_req_addr[3:2] == b) ? merged_word : source_line[(b<<5) +: 32];
        end
    endgenerate
    assign o_res_rdata = !i_rst && hit ? source_word : 0;
    assign miss = (state == IDLE) && request && !hit;
    assign o_busy = !i_rst && ((state != IDLE) || (request && !hit) || (i_req_wen && !write_space));
    assign promote = (state == IDLE) && request && !main_hit && hit;
    assign victim_touch = VICTIM_EN && (state == IDLE) && request && !main_hit &&
                          (victim_hit || valid[replace_slot]);
    assign victim_touch_index = victim_hit ? victim_index : victim_insert;
    assign victim_new_valid = valid[replace_slot];

    assign write_pop = !i_rst && (write_count != 0) && i_mem_ready;
    assign write_space = (write_count != 3) || write_pop;
    assign push_saved = (state == STORE) || finish_refill || copy_prefetch;
    assign write_push = !i_rst && write_space &&
                        ((push_saved && saved_write) || ((state == IDLE) && i_req_wen && hit));
    assign accepted_store = (state == IDLE) && i_req_wen && hit && write_space;
    assign saved_byte_mask = {{8{saved_mask[3]}},{8{saved_mask[2]}},{8{saved_mask[1]}},{8{saved_mask[0]}}};
    assign saved_old_word = copy_prefetch ? saved_prefetch_line[{saved_addr[3:2],5'b0} +: 32] :
                            (finish_refill && saved_addr[3:2] == received[1:0]) ? i_mem_rdata :
                            data[saved_slot][{saved_addr[3:2],5'b0} +: 32];
    assign saved_merged_word = (saved_old_word & ~saved_byte_mask) | (saved_data & saved_byte_mask);

    assign saved_prefetch_index = !(prefetch_valid[0] && prefetch_tags[0] == saved_addr[31:4]);
    assign saved_prefetch_hit = PREFETCH_EN &&
        ((prefetch_valid[0] && prefetch_tags[0] == saved_addr[31:4]) ||
         (prefetch_valid[1] && prefetch_tags[1] == saved_addr[31:4]));
    assign saved_prefetch_line = prefetch_data[saved_prefetch_index];
    assign copy_prefetch = (state == REFILL) && (sent == 0) && !pf_active && saved_prefetch_hit;
    assign demand_read = !i_rst && !pf_active && (write_count == 0) && i_mem_ready &&
                         (miss || ((state == REFILL) && (sent < 4) && !copy_prefetch));
    assign demand_response = !pf_active && i_mem_valid && (state == REFILL) &&
                             ((received < sent) || demand_read);
    assign finish_refill = demand_response && (received == 3);

    // Page-bound prefetching avoids crossing a mapped-memory boundary.
    // Coherence: cancel an in-flight line on any store to that line; invalidate
    // completed matching lines even when the CPU store must wait for queue space.
    assign o_idle = !pf_active && (state == IDLE) && (write_count == 0);
    assign pf_abort = quiesced || i_quiesce || pf_discard || (miss && i_req_addr[31:4] != pf_line) ||
                      ((state == IDLE) && i_req_wen && i_req_addr[31:4] == pf_line);
    assign pf_read = !i_rst && pf_active && !pf_abort && (pf_sent < 4) &&
                     (write_count == 0) && i_mem_ready;
    assign pf_response = pf_active && i_mem_valid && ((pf_received < pf_sent) || pf_read);
    assign pf_finished = pf_active && ((pf_response && pf_received == 3) ||
                          (pf_abort && (pf_received + {2'b0,pf_response} == pf_sent)));
    assign candidate_resident = (|candidate_match) ||
        (prefetch_valid[0] && prefetch_tags[0] == pf_candidate) ||
        (prefetch_valid[1] && prefetch_tags[1] == pf_candidate);
    assign o_mem_ren = demand_read || pf_read;
    assign o_mem_wen = write_pop;
    assign o_mem_addr = write_count != 0 ? write_addr[write_head] :
                        pf_active ? {pf_line,pf_sent[1:0],2'b0} :
                        state == IDLE ? {i_req_addr[31:4],4'b0} : {saved_addr[31:4],sent[1:0],2'b0};
    assign o_mem_wdata = write_data[write_head];

    assign touch_main = ((state == IDLE) && request && hit) || finish_refill || copy_prefetch;
    assign touch_set = state == IDLE ? req_set : saved_set;
    assign touch_way = state == IDLE ? (main_hit ? hit_way : replace_way) : saved_slot[WAY_BITS-1:0];

    always @(posedge i_clk) begin
        if (i_rst) begin
            state <= IDLE; valid <= 0; replacement <= 0;
            saved_addr <= 0; saved_data <= 0; saved_mask <= 0;
            saved_write <= 0; saved_slot <= 0; sent <= 0; received <= 0;
            victim_valid <= 0; victim_round_robin <= 0;
            write_head <= 0; write_tail <= 0; write_count <= 0;
        end else begin
            if (write_pop) write_head <= write_head == 2 ? 0 : write_head + 1'b1;
            if (write_push) begin
                write_addr[write_tail] <= push_saved ? saved_addr : i_req_addr;
                write_data[write_tail] <= push_saved ? saved_merged_word : merged_word;
                write_tail <= write_tail == 2 ? 0 : write_tail + 1'b1;
            end
            case ({write_push,write_pop})
                2'b10: write_count <= write_count + 1'b1;
                2'b01: write_count <= write_count - 1'b1;
                default: begin end
            endcase
            if (touch_main) begin
                if (WAYS == 4) begin
                    replacement[touch_replacement_base] <= !touch_way[1];
                    if (touch_way[1]) replacement[touch_replacement_base+2] <= !touch_way[0];
                    else replacement[touch_replacement_base+1] <= !touch_way[0];
                end else replacement[touch_replacement_base] <= !touch_way[0];
            end
            if (victim_touch) begin
                victim_data[victim_touch_index] <= data[replace_slot];
                victim_tags[victim_touch_index] <= tags[replace_slot];
                victim_valid[victim_touch_index] <= victim_new_valid;
                if (!victim_hit) victim_round_robin <= (victim_insert == VICTIM_LAST) ? 0 : victim_insert + 1'b1;
            end
            case (state)
                IDLE: begin
                    if (promote) begin
                        data[replace_slot] <= accepted_store ? merged_line : source_line;
                        tags[replace_slot] <= i_req_addr[31:4];
                        valid[replace_slot] <= 1'b1;
                    end
                    if (accepted_store && main_hit)
                        data[hit_slot][{i_req_addr[3:2],5'b0} +: 32] <= merged_word;
                    if (miss || (i_req_wen && !write_space)) begin
                        saved_addr <= i_req_addr; saved_data <= i_req_wdata;
                        saved_mask <= i_req_mask; saved_write <= i_req_wen;
                        saved_slot <= main_hit ? hit_slot : replace_slot;
                        if (miss) begin
                            valid[replace_slot] <= 0;
                            tags[replace_slot] <= i_req_addr[31:4];
                            state <= REFILL;
                            sent <= demand_read ? 1 : 0;
                            received <= (demand_read && i_mem_valid) ? 1 : 0;
                            if (demand_read && i_mem_valid) data[replace_slot][31:0] <= i_mem_rdata;
                        end else state <= STORE;
                    end
                end
                REFILL: begin
                    if (copy_prefetch) begin
                        data[saved_slot] <= saved_prefetch_line;
                        valid[saved_slot] <= 1;
                        state <= (saved_write && !write_space) ? STORE : IDLE;
                        if (saved_write && write_space)
                            data[saved_slot][{saved_addr[3:2],5'b0} +: 32] <= saved_merged_word;
                    end else begin
                        if (demand_read) sent <= sent + 1'b1;
                        if (demand_response) begin
                            data[saved_slot][{received[1:0],5'b0} +: 32] <= i_mem_rdata;
                            received <= received + 1'b1;
                            if (finish_refill) begin
                                valid[saved_slot] <= 1;
                                state <= (saved_write && !write_space) ? STORE : IDLE;
                                if (saved_write && write_space)
                                    data[saved_slot][{saved_addr[3:2],5'b0} +: 32] <= saved_merged_word;
                            end
                        end
                    end
                end
                STORE: begin
                    if (write_space) begin
                        data[saved_slot][{saved_addr[3:2],5'b0} +: 32] <= saved_merged_word;
                        state <= IDLE;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end

    always @(posedge i_clk) begin
        if (i_rst) begin
            prefetch_valid <= 0; prefetch_replace <= 0;
            pf_active <= 0; pf_discard <= 0; pf_sent <= 0; pf_received <= 0;
            pf_candidate_valid <= 0; pf_candidate <= 0; pf_line <= 0;
            last_line <= 0; last_valid <= 0; pf_fill <= 0; quiesced <= 0;
        end else begin
            if (i_quiesce) quiesced <= 1;
            if ((state == IDLE) && request) begin
                last_line <= i_req_addr[31:4]; last_valid <= 1;
                if (last_valid && i_req_addr[31:4] == last_line + 1'b1 && i_req_addr[9:4] != 6'h3f) begin
                    pf_candidate <= i_req_addr[31:4] + 1'b1;
                    pf_candidate_valid <= 1;
                end
            end
            if (PREFETCH_EN && !quiesced && !i_quiesce && !pf_active && pf_candidate_valid && (state == IDLE) &&
                !miss && !i_req_wen && write_count == 0) begin
                pf_candidate_valid <= 0;
                if (!candidate_resident) begin
                    pf_active <= 1; pf_discard <= 0; pf_line <= pf_candidate;
                    pf_sent <= 0; pf_received <= 0;
                end
            end
            if (pf_active) begin
                if (pf_abort) pf_discard <= 1;
                if (pf_read) pf_sent <= pf_sent + 1'b1;
                if (pf_response) begin
                    pf_fill[{pf_received[1:0],5'b0} +: 32] <= i_mem_rdata;
                    pf_received <= pf_received + 1'b1;
                end
                if (pf_finished) begin
                    pf_active <= 0;
                    if (!pf_abort && pf_received == 3 && pf_response) begin
                        prefetch_data[prefetch_replace] <= {i_mem_rdata,pf_fill[95:0]};
                        prefetch_tags[prefetch_replace] <= pf_line;
                        prefetch_valid[prefetch_replace] <= 1;
                        prefetch_replace <= !prefetch_replace;
                    end
                end
            end
            if (promote && prefetch_hit) prefetch_valid[prefetch_index] <= 0;
            if (copy_prefetch) prefetch_valid[saved_prefetch_index] <= 0;
            if ((state == IDLE) && i_req_wen) begin
                if (prefetch_valid[0] && prefetch_tags[0] == i_req_addr[31:4]) prefetch_valid[0] <= 0;
                if (prefetch_valid[1] && prefetch_tags[1] == i_req_addr[31:4]) prefetch_valid[1] <= 0;
            end
        end
    end
endmodule

`default_nettype wire
