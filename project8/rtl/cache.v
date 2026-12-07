`default_nettype none

// Blocking 1 KiB, two-way cache: 32 sets, 16-byte lines, NMRU replacement.
// Write-through/write-allocate. Backing transfers are ordered full words.
// A miss asserts busy combinationally. The requester drops ren/wen after
// capture and holds address/mask/data until busy clears. Read hits are
// combinational; hit stores complete when accepted into the write queue.
// Memory requests issue only on ready; valid acknowledges reads only.
module cache #(parameter VICTIM_EN = 0) (
    input wire i_clk,
    input wire i_rst,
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
    input wire [ 3:0] i_req_mask,
    input wire [31:0] i_req_wdata,
    output wire [31:0] o_res_rdata
);

    // Fixed assignment geometry. Ways and replacement state are deliberately
    // two-way; changing an array dimension alone cannot generalize the policy.
    localparam OFFSET_BITS = 4;
    localparam INDEX_BITS = 5;
    localparam SET_COUNT = 1 << INDEX_BITS;
    localparam TAG_BITS = 32 - OFFSET_BITS - INDEX_BITS;
    localparam WORDS_PER_LINE = (1 << OFFSET_BITS) >> 2;
    localparam [1:0] WRITE_QUEUE_DEPTH = 2'd3;
    localparam [1:0] WRITE_QUEUE_LAST = 2'd2;

    // Backing memory, modeled as two separate ways.
    reg [   31:0] datas0 [SET_COUNT - 1:0][WORDS_PER_LINE - 1:0];
    reg [   31:0] datas1 [SET_COUNT - 1:0][WORDS_PER_LINE - 1:0];
    reg [TAG_BITS - 1:0] tags0  [SET_COUNT - 1:0];
    reg [TAG_BITS - 1:0] tags1  [SET_COUNT - 1:0];
    // Packed metadata permits a single synchronous reset without a
    // procedural loop. A valid-bit index is {set_index, way}.
    reg [(SET_COUNT << 1)-1:0] valid;
    reg [SET_COUNT-1:0] mru;

    localparam [1:0] IDLE = 2'b00;
    localparam [1:0] REFILL = 2'b01;
    localparam [1:0] WRITE_THROUGH = 2'b10;

    reg [1:0] state, next_state;
    reg [31:0] saved_addr, saved_wdata;
    reg [3:0] saved_mask;
    reg saved_write, selected_way;
    reg [2:0] refill_sent;
    reg [1:0] refill_received;

    // A small ordered write-through queue absorbs hit stores while the
    // backing port is between ready cycles. A full queue applies backpressure.
    reg [31:0] write_addr [0:WRITE_QUEUE_LAST];
    reg [31:0] write_data [0:WRITE_QUEUE_LAST];
    reg [1:0] write_head, write_tail, write_count;

    wire [INDEX_BITS-1:0] req_set, saved_set;
    wire [TAG_BITS-1:0] req_tag, saved_tag;
    wire [OFFSET_BITS-3:0] req_word, saved_word;
    wire hit0, hit1, hit, hit_way, nmru_way, victim_way;
    // Exclusive victim buffer: eight complete 16-byte lines (128 B).
    // Full block tags include the main-cache index. All stores write through.
    reg [127:0] victim_data [0:7];
    reg [27:0] victim_tags [0:7];
    reg [7:0] victim_valid;
    reg [2:0] victim_replace;
    wire [7:0] victim_matches;
    wire [2:0] victim_index, victim_insert;
    wire victim_hit, main_hit, evicted_valid;
    wire [127:0] evicted_line, promoted_line;
    wire [27:0] evicted_tag;
    wire [31:0] victim_word;
    assign victim_matches[0] = VICTIM_EN && victim_valid[0] &&
        (victim_tags[0] == i_req_addr[31:4]);
    assign victim_matches[1] = VICTIM_EN && victim_valid[1] &&
        (victim_tags[1] == i_req_addr[31:4]);
    assign victim_matches[2] = VICTIM_EN && victim_valid[2] &&
        (victim_tags[2] == i_req_addr[31:4]);
    assign victim_matches[3] = VICTIM_EN && victim_valid[3] &&
        (victim_tags[3] == i_req_addr[31:4]);
    assign victim_matches[4] = VICTIM_EN && victim_valid[4] &&
        (victim_tags[4] == i_req_addr[31:4]);
    assign victim_matches[5] = VICTIM_EN && victim_valid[5] &&
        (victim_tags[5] == i_req_addr[31:4]);
    assign victim_matches[6] = VICTIM_EN && victim_valid[6] &&
        (victim_tags[6] == i_req_addr[31:4]);
    assign victim_matches[7] = VICTIM_EN && victim_valid[7] &&
        (victim_tags[7] == i_req_addr[31:4]);
    assign main_hit = hit0 || hit1;
    assign victim_hit = !main_hit && (|victim_matches) && (state == IDLE);
    assign victim_index = victim_matches[0] ? 3'd0 : victim_matches[1] ? 3'd1 :
                          victim_matches[2] ? 3'd2 : victim_matches[3] ? 3'd3 :
                          victim_matches[4] ? 3'd4 : victim_matches[5] ? 3'd5 :
                          victim_matches[6] ? 3'd6 : 3'd7;
    assign victim_insert = !victim_valid[0] ? 3'd0 : !victim_valid[1] ? 3'd1 :
                           !victim_valid[2] ? 3'd2 : !victim_valid[3] ? 3'd3 :
                           !victim_valid[4] ? 3'd4 : !victim_valid[5] ? 3'd5 :
                           !victim_valid[6] ? 3'd6 : !victim_valid[7] ? 3'd7 : victim_replace;
    assign evicted_valid = valid[{req_set, victim_way}];
    assign evicted_tag = {victim_way ? tags1[req_set] : tags0[req_set], req_set};
    assign evicted_line = victim_way ?
        {datas1[req_set][3], datas1[req_set][2], datas1[req_set][1], datas1[req_set][0]} :
        {datas0[req_set][3], datas0[req_set][2], datas0[req_set][1], datas0[req_set][0]};
    assign promoted_line = victim_data[victim_index];
    assign victim_word = promoted_line[{req_word, 5'b0} +: 32];
    wire request, refill_request, refill_response, first_refill_request;
    wire write_pop, write_push, write_space, push_saved, refill_store;
    wire [31:0] req_old_word, saved_old_word;
    wire [31:0] req_byte_mask, saved_byte_mask;
    wire [31:0] req_merged_word, saved_merged_word, saved_merge_source;

    // Address fields: tag [31:9], set [8:4], word [3:2].
    assign req_set = i_req_addr[OFFSET_BITS+INDEX_BITS-1:OFFSET_BITS];
    assign req_tag = i_req_addr[31:OFFSET_BITS+INDEX_BITS];
    assign req_word = i_req_addr[OFFSET_BITS-1:2];
    assign saved_set = saved_addr[OFFSET_BITS+INDEX_BITS-1:OFFSET_BITS];
    assign saved_tag = saved_addr[31:OFFSET_BITS+INDEX_BITS];
    assign saved_word = saved_addr[OFFSET_BITS-1:2];
    assign request = i_req_ren || i_req_wen;

    assign hit0 = valid[{req_set, 1'b0}] && (tags0[req_set] == req_tag);
    assign hit1 = valid[{req_set, 1'b1}] && (tags1[req_set] == req_tag);
    assign hit = main_hit || victim_hit;
    assign hit_way = main_hit ? !hit0 : victim_way;

    // NMRU: one bit per set records the most recently used way.
    // Prefer an invalid way; otherwise replace the other way.
    // With two ways, NMRU and exact LRU choose the same victim.
    assign nmru_way = !mru[req_set];
    assign victim_way = !valid[{req_set, 1'b0}] ? 1'b0 :
                        !valid[{req_set, 1'b1}] ? 1'b1 : nmru_way;
    assign req_old_word = hit0 ? datas0[req_set][req_word] :
                                hit1 ? datas1[req_set][req_word] : victim_word;
    assign saved_old_word = selected_way ? datas1[saved_set][saved_word] :
                                           datas0[saved_set][saved_word];
    assign req_byte_mask = {{8{i_req_mask[3]}}, {8{i_req_mask[2]}},
                            {8{i_req_mask[1]}}, {8{i_req_mask[0]}}};
    assign saved_byte_mask = {{8{saved_mask[3]}}, {8{saved_mask[2]}},
                              {8{saved_mask[1]}}, {8{saved_mask[0]}}};
    assign req_merged_word = (req_old_word & ~req_byte_mask) |
                             (i_req_wdata & req_byte_mask);
    // A store to the final refill word must use the arriving response,
    // because that word has not yet reached the registered data array.
    assign saved_merge_source = (refill_store && (saved_word == refill_received)) ?
                                 i_mem_rdata : saved_old_word;
    assign saved_merged_word = (saved_merge_source & ~saved_byte_mask) |
                               (saved_wdata & saved_byte_mask);

    // Read hits are combinational, including the cycle after a miss when
    // the CPU has already dropped ren but still holds the request address.
    assign o_res_rdata = i_rst ? 32'b0 :
                         hit0 ? datas0[req_set][req_word] :
                         hit1 ? datas1[req_set][req_word] : victim_hit ? victim_word : 32'b0;
    assign o_busy = !i_rst && ((state != IDLE) ||
                              (request && !hit) ||
                              (i_req_wen && hit && !write_space));

    // Issue each of the four words once, whenever memory is ready. Responses
    // are ordered, so separate send/receive counters identify their words.
    // Older buffered stores drain first to preserve read-after-write ordering.
    // Launch word zero during miss detection if the backing port is free.
    assign first_refill_request = !i_rst && (state == IDLE) && request && !hit &&
                                  (write_count == 2'b0) && i_mem_ready;
    assign refill_request = first_refill_request ||
                            (!i_rst && (state == REFILL) && (refill_sent < 3'd4) &&
                             (write_count == 2'b0) && i_mem_ready);
    assign refill_response = (state == REFILL) && i_mem_valid &&
                             (({1'b0, refill_received} < refill_sent) || refill_request);
    assign write_pop = !i_rst && (write_count != 2'b0) && i_mem_ready;
    assign write_space = (write_count != WRITE_QUEUE_DEPTH) || write_pop;
    assign refill_store = refill_response && (refill_received == 2'b11) &&
                           saved_write && write_space;
    assign push_saved = (state == WRITE_THROUGH) || refill_store;
    assign write_push = !i_rst && write_space &&
                        (push_saved || ((state == IDLE) && i_req_wen && hit));
    assign o_mem_ren = refill_request;
    assign o_mem_wen = write_pop;
    assign o_mem_addr = (write_count != 2'b0) ? write_addr[write_head] :
                        (state == IDLE) ? {i_req_addr[31:OFFSET_BITS], 4'b0} :
                        {saved_addr[31:OFFSET_BITS], refill_sent[1:0], 2'b00};
    assign o_mem_wdata = write_data[write_head];

    // Combinational next-state logic, separate from registered cache data.
    always @(*) begin
        next_state = state;
        case (state)
            IDLE: begin
                next_state = (request && !hit) ? REFILL :
                             (request && i_req_wen && !write_space) ? WRITE_THROUGH : IDLE;
            end
            REFILL: begin
                next_state = (refill_response && (refill_received == 2'b11)) ?
                             ((saved_write && !write_space) ? WRITE_THROUGH : IDLE) : REFILL;
            end
            WRITE_THROUGH: begin
                next_state = write_space ? IDLE : WRITE_THROUGH;
            end
            default: next_state = IDLE;
        endcase
    end

    always @(posedge i_clk) begin
        if (i_rst)
            state <= IDLE;
        else
            state <= next_state;
    end

    // Ordered write-through buffer registers.
    always @(posedge i_clk) begin
        if (i_rst) begin
            write_head <= 2'b0;
            write_tail <= 2'b0;
            write_count <= 2'b0;
        end else begin
            if (write_pop)
                write_head <= (write_head == WRITE_QUEUE_LAST) ? 2'b0 : write_head + 1'b1;
            if (write_push) begin
                write_addr[write_tail] <= push_saved ? {saved_addr[31:2], 2'b00} :
                                                       {i_req_addr[31:2], 2'b00};
                write_data[write_tail] <= push_saved ? saved_merged_word : req_merged_word;
                write_tail <= (write_tail == WRITE_QUEUE_LAST) ? 2'b0 : write_tail + 1'b1;
            end
            case ({write_push, write_pop})
                2'b10: write_count <= write_count + 1'b1;
                2'b01: write_count <= write_count - 1'b1;
                default: begin end
            endcase
        end
    end

    // Cache data, miss registers, refill counters, and NMRU metadata.
    always @(posedge i_clk) begin
        if (i_rst) begin
            saved_addr <= 32'b0;
            saved_wdata <= 32'b0;
            saved_mask <= 4'b0;
            saved_write <= 1'b0;
            selected_way <= 1'b0;
            refill_sent <= 3'b0;
            refill_received <= 2'b0;
            // Invalid lines do not require their tags or data to be reset.
            valid <= {(SET_COUNT << 1){1'b0}};
            mru <= {SET_COUNT{1'b0}};
            victim_valid <= 8'b0;
            victim_replace <= 3'b0;
        end else begin
            case (state)
                IDLE: begin
                    if (request) begin
                        if (victim_hit) begin
                            // Swap entire lines. A hit-store assignment below
                            // overrides its selected word at the same edge.
                            victim_data[victim_index] <= evicted_line;
                            victim_tags[victim_index] <= evicted_tag;
                            victim_valid[victim_index] <= evicted_valid;
                            valid[{req_set, victim_way}] <= 1'b1;
                            if (victim_way) begin
                                tags1[req_set] <= req_tag;
                                datas1[req_set][0] <= promoted_line[31:0];
                                datas1[req_set][1] <= promoted_line[63:32];
                                datas1[req_set][2] <= promoted_line[95:64];
                                datas1[req_set][3] <= promoted_line[127:96];
                            end else begin
                                tags0[req_set] <= req_tag;
                                datas0[req_set][0] <= promoted_line[31:0];
                                datas0[req_set][1] <= promoted_line[63:32];
                                datas0[req_set][2] <= promoted_line[95:64];
                                datas0[req_set][3] <= promoted_line[127:96];
                            end
                        end
                        if (!hit) begin
                            if (VICTIM_EN && evicted_valid) begin
                                victim_data[victim_insert] <= evicted_line;
                                victim_tags[victim_insert] <= evicted_tag;
                                victim_valid[victim_insert] <= 1'b1;
                                victim_replace <= victim_insert + 1'b1;
                            end
                            saved_addr <= i_req_addr;
                            saved_wdata <= i_req_wdata;
                            saved_mask <= i_req_mask;
                            saved_write <= i_req_wen;
                            selected_way <= victim_way;
                            valid[{req_set, victim_way}] <= 1'b0;
                            // Account for the first read already accepted in
                            // IDLE, including an immediate zero-cycle response.
                            refill_sent <= first_refill_request ? 3'd1 : 3'd0;
                            refill_received <= (first_refill_request && i_mem_valid) ? 2'd1 : 2'd0;
                            if (first_refill_request && i_mem_valid) begin
                                if (victim_way)
                                    datas1[req_set][0] <= i_mem_rdata;
                                else
                                    datas0[req_set][0] <= i_mem_rdata;
                            end
                        end else if (i_req_wen) begin
                            if (write_space) begin
                                // A hit completes when its full word is queued.
                                if (hit_way)
                                    datas1[req_set][req_word] <= req_merged_word;
                                else
                                    datas0[req_set][req_word] <= req_merged_word;
                                mru[req_set] <= hit_way;
                            end else begin
                                // A full queue must not lose a one-cycle wen.
                                saved_addr <= i_req_addr;
                                saved_wdata <= i_req_wdata;
                                saved_mask <= i_req_mask;
                                saved_write <= 1'b1;
                                selected_way <= hit_way;
                            end
                        end else begin
                            mru[req_set] <= hit_way;
                        end
                    end
                end
                REFILL: begin
                    if (refill_request)
                        refill_sent <= refill_sent + 1'b1;
                    if (refill_response) begin
                        if (selected_way)
                            datas1[saved_set][refill_received] <= i_mem_rdata;
                        else
                            datas0[saved_set][refill_received] <= i_mem_rdata;
                        if (refill_received == 2'b11) begin
                            if (selected_way)
                                tags1[saved_set] <= saved_tag;
                            else
                                tags0[saved_set] <= saved_tag;
                            valid[{saved_set, selected_way}] <= 1'b1;
                            mru[saved_set] <= selected_way;
                            // Complete the pending store with line installation.
                            // This assignment also overrides the raw response
                            // above when the requested store is to word three.
                            if (refill_store) begin
                                if (selected_way)
                                    datas1[saved_set][saved_word] <= saved_merged_word;
                                else
                                    datas0[saved_set][saved_word] <= saved_merged_word;
                            end
                        end else begin
                            refill_received <= refill_received + 1'b1;
                        end
                    end
                end
                WRITE_THROUGH: begin
                    if (write_space) begin
                        if (selected_way)
                            datas1[saved_set][saved_word] <= saved_merged_word;
                        else
                            datas0[saved_set][saved_word] <= saved_merged_word;
                        mru[saved_set] <= selected_way;
                        // The supplied memory acknowledges reads only.
                        // Writes drain from the ordered queue whenever ready.
                    end
                end
                default: begin
                    refill_sent <= 3'b0;
                    refill_received <= 2'b0;
                end
            endcase
        end
    end
endmodule

`default_nettype wire
