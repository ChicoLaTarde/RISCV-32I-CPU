`default_nettype none

module cache (
    // Global clock.
    input  wire        i_clk,
    // Synchronous active-high reset.
    input  wire        i_rst,
    // External memory interface. See hart interface for details. This
    // interface is nearly identical to the phase 5 memory interface, with the
    // exception that the byte mask (`o_mem_mask`) has been removed. This is
    // no longer needed as the cache will only access the memory at word
    // granularity, and implement masking internally.
    input  wire        i_mem_ready,
    output wire [31:0] o_mem_addr,
    output wire        o_mem_ren,
    output wire        o_mem_wen,
    output wire [31:0] o_mem_wdata,
    input  wire [31:0] i_mem_rdata,
    input  wire        i_mem_valid,
    // Interface to CPU hart. This is nearly identical to the phase 5 hart memory
    // interface, but includes a stall signal (`o_busy`), and the input/output
    // polarities are swapped for obvious reasons.
    //
    // The CPU should use this as a stall signal for both instruction fetch
    // (IF) and memory (MEM) stages, from the instruction or data cache
    // respectively. If a memory request is made (`i_req_ren` for instruction
    // cache, or either `i_req_ren` or `i_req_wen` for data cache), this
    // should be asserted *combinationally* if the request results in a cache
    // miss.
    //
    // In case of a cache miss, the CPU must stall the respective pipeline
    // stage and deassert ren/wen on subsequent cycles, until the cache
    // deasserts `o_busy` to indicate it has serviced the cache miss. However,
    // the CPU must keep the other request lines constant. For example, the
    // CPU should not change the request address while stalling.
    output wire        o_busy,
    // 32-bit read/write address to access from the cache. This should be
    // 32-bit aligned (i.e. the two LSBs should be zero). See `i_req_mask` for
    // how to perform half-word and byte accesses to unaligned addresses.
    input  wire [31:0] i_req_addr,
    // When asserted, the cache should perform a read at the aligned address
    // specified by `i_req_addr` and return the 32-bit word at that address,
    // either immediately (i.e. combinationally) on a cache hit, or
    // synchronously on a cache miss. It is illegal to assert this and
    // `i_dmem_wen` on the same cycle.
    input  wire        i_req_ren,
    // When asserted, the cache should perform a write at the aligned address
    // specified by `i_req_addr` with the 32-bit word provided in
    // `o_req_wdata` (specified by the mask). This is necessarily synchronous,
    // but may either happen on the next clock edge (on a cache hit) or after
    // multiple cycles of latency (cache miss). As the cache is write-through
    // and write-allocate, writes must be applied to both the cache and
    // underlying memory.
    // It is illegal to assert this and `i_dmem_ren` on the same cycle.
    input  wire        i_req_wen,
    // The memory interface expects word (32 bit) aligned addresses. However,
    // the processor supports byte and half-word loads and stores at unaligned and
    // 16-bit aligned addresses, respectively. To support this, the access
    // mask specifies which bytes within the 32-bit word are actually read
    // from or written to memory.
    input  wire [ 3:0] i_req_mask,
    // The 32-bit word to write to memory, if the request is a write
    // (i_req_wen is asserted). Only the bytes corresponding to set bits in
    // the mask should be written into the cache (and to backing memory).
    input  wire [31:0] i_req_wdata,
    // THe 32-bit data word read from memory on a read request.
    output wire [31:0] o_res_rdata
);
    // These parameters are equivalent to those provided in the project
    // 6 specification. Feel free to use them, but hardcoding these numbers
    // rather than using the localparams is also permitted, as long as the
    // same values are used (and consistent with the project specification).
    //
    // 32 sets * 2 ways per set * 16 bytes per way = 1K cache
    localparam O = 4;            // 4 bit offset => 16 byte cache line
    localparam S = 5;            // 5 bit set index => 32 sets
    // ** and / are course-rules-banned (real hardware power/divide
    // operators synthesize poorly); O and S are fixed per the note above,
    // so these are equivalent shift-based constant expressions, not a
    // behavior change.
    localparam DEPTH = 1 << S;   // 32 sets
    localparam W = 2;            // 2 way set associative, NMRU
    localparam T = 32 - O - S;   // 23 bit tag
    localparam D = (1 << O) >> 2; // 16 bytes per line / 4 bytes per word = 4 words per line

    // The following memory arrays model the cache structure. As this is
    // an internal implementation detail, you are *free* to modify these
    // arrays as you please.

    // Backing memory, modeled as two separate ways.
    reg [   31:0] datas0 [DEPTH - 1:0][D - 1:0];
    reg [   31:0] datas1 [DEPTH - 1:0][D - 1:0];
    reg [T - 1:0] tags0  [DEPTH - 1:0];
    reg [T - 1:0] tags1  [DEPTH - 1:0];
    // Packed metadata permits a single synchronous reset without a
    // procedural loop. A valid-bit index is {set_index, way}.
    reg [(DEPTH << 1)-1:0] valid;
    reg [DEPTH-1:0] mru;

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
    reg [31:0] write_addr [0:2];
    reg [31:0] write_data [0:2];
    reg [1:0] write_head, write_tail, write_count;

    wire [S-1:0] req_set, saved_set;
    wire [T-1:0] req_tag, saved_tag;
    wire [O-3:0] req_word, saved_word;
    wire hit0, hit1, hit, hit_way, nmru_way, victim_way;
    wire request, refill_request, refill_response, first_refill_request;
    wire write_pop, write_push, write_space, push_saved;
    wire [31:0] req_old_word, saved_old_word;
    wire [31:0] req_byte_mask, saved_byte_mask;
    wire [31:0] req_merged_word, saved_merged_word;

    // Address fields: tag [31:9], set [8:4], word [3:2].
    assign req_set = i_req_addr[O+S-1:O];
    assign req_tag = i_req_addr[31:O+S];
    assign req_word = i_req_addr[O-1:2];
    assign saved_set = saved_addr[O+S-1:O];
    assign saved_tag = saved_addr[31:O+S];
    assign saved_word = saved_addr[O-1:2];
    assign request = i_req_ren || i_req_wen;

    assign hit0 = valid[{req_set, 1'b0}] && (tags0[req_set] == req_tag);
    assign hit1 = valid[{req_set, 1'b1}] && (tags1[req_set] == req_tag);
    assign hit = hit0 || hit1;
    assign hit_way = !hit0;

    // NMRU: one bit per set records the most recently used way.
    // Prefer an invalid way; otherwise replace the other way.
    // With two ways, NMRU and exact LRU choose the same victim.
    assign nmru_way = !mru[req_set];
    assign victim_way = !valid[{req_set, 1'b0}] ? 1'b0 :
                        !valid[{req_set, 1'b1}] ? 1'b1 : nmru_way;
    assign req_old_word = hit0 ? datas0[req_set][req_word] :
                                datas1[req_set][req_word];
    assign saved_old_word = selected_way ? datas1[saved_set][saved_word] :
                                           datas0[saved_set][saved_word];
    assign req_byte_mask = {{8{i_req_mask[3]}}, {8{i_req_mask[2]}},
                            {8{i_req_mask[1]}}, {8{i_req_mask[0]}}};
    assign saved_byte_mask = {{8{saved_mask[3]}}, {8{saved_mask[2]}},
                              {8{saved_mask[1]}}, {8{saved_mask[0]}}};
    assign req_merged_word = (req_old_word & ~req_byte_mask) |
                             (i_req_wdata & req_byte_mask);
    assign saved_merged_word = (saved_old_word & ~saved_byte_mask) |
                               (saved_wdata & saved_byte_mask);

    // Read hits are combinational, including the cycle after a miss when
    // the CPU has already dropped ren but still holds the request address.
    assign o_res_rdata = i_rst ? 32'b0 :
                         hit0 ? datas0[req_set][req_word] :
                         hit1 ? datas1[req_set][req_word] : 32'b0;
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
    assign write_space = (write_count != 2'd3) || write_pop;
    assign push_saved = state == WRITE_THROUGH;
    assign write_push = !i_rst && write_space &&
                        (push_saved || ((state == IDLE) && i_req_wen && hit));
    assign o_mem_ren = refill_request;
    assign o_mem_wen = write_pop;
    assign o_mem_addr = (write_count != 2'b0) ? write_addr[write_head] :
                        (state == IDLE) ? {i_req_addr[31:O], 4'b0} :
                        {saved_addr[31:O], refill_sent[1:0], 2'b00};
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
                             (saved_write ? WRITE_THROUGH : IDLE) : REFILL;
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
                write_head <= (write_head == 2'd2) ? 2'b0 : write_head + 1'b1;
            if (write_push) begin
                write_addr[write_tail] <= push_saved ? {saved_addr[31:2], 2'b00} :
                                                       {i_req_addr[31:2], 2'b00};
                write_data[write_tail] <= push_saved ? saved_merged_word : req_merged_word;
                write_tail <= (write_tail == 2'd2) ? 2'b0 : write_tail + 1'b1;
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
            valid <= {(DEPTH << 1){1'b0}};
            mru <= {DEPTH{1'b0}};
        end else begin
            case (state)
                IDLE: begin
                    if (request) begin
                        if (!hit) begin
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
                            // A write miss allocates all four words before
                            // merging its bytes and queuing the full-word store.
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
