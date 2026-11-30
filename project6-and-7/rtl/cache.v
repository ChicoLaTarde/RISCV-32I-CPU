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
    reg [DEPTH-1:0] lru;

    localparam [1:0] IDLE = 2'b00;
    localparam [1:0] REFILL = 2'b01;
    localparam [1:0] WRITE_THROUGH = 2'b10;

    reg [1:0] state;
    reg [31:0] saved_addr, saved_wdata;
    reg [3:0] saved_mask;
    reg saved_write, selected_way;
    reg [1:0] refill_counter;
    reg refill_pending;

    wire [S-1:0] req_set, saved_set;
    wire [T-1:0] req_tag, saved_tag;
    wire [O-3:0] req_word, saved_word;
    wire hit0, hit1, hit, hit_way, victim_way;
    wire request, refill_request, refill_response, direct_write;
    wire [31:0] req_old_word, saved_old_word;
    wire [31:0] req_byte_mask, saved_byte_mask;
    wire [31:0] req_merged_word, saved_merged_word;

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

    // The starter's lru bit records the most recently used way. With two
    // ways, replacing its inverse implements both NMRU and exact LRU.
    assign victim_way = !valid[{req_set, 1'b0}] ? 1'b0 :
                        !valid[{req_set, 1'b1}] ? 1'b1 : !lru[req_set];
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
                              (i_req_wen && hit && !i_mem_ready));

    // The pending flag prevents repeating a read while awaiting its data.
    // Also accept a zero-cycle response if ready and valid coincide.
    assign refill_request = !i_rst && (state == REFILL) &&
                            !refill_pending && i_mem_ready;
    assign refill_response = i_mem_valid &&
                             (refill_pending || refill_request);
    assign direct_write = (state == IDLE) && i_req_wen && hit;
    assign o_mem_ren = refill_request;
    assign o_mem_wen = !i_rst && i_mem_ready &&
                       ((state == WRITE_THROUGH) || direct_write);
    assign o_mem_addr = (state == REFILL) ?
                         {saved_addr[31:O], refill_counter, 2'b00} :
                        (state == WRITE_THROUGH) ?
                         {saved_addr[31:2], 2'b00} :
                         {i_req_addr[31:2], 2'b00};
    assign o_mem_wdata = (state == WRITE_THROUGH) ? saved_merged_word :
                                                                  req_merged_word;

    always @(posedge i_clk) begin
        if (i_rst) begin
            state <= IDLE;
            saved_addr <= 32'b0;
            saved_wdata <= 32'b0;
            saved_mask <= 4'b0;
            saved_write <= 1'b0;
            selected_way <= 1'b0;
            refill_counter <= 2'b0;
            refill_pending <= 1'b0;
            // Invalid lines do not require their tags or data to be reset.
            valid <= {(DEPTH << 1){1'b0}};
            lru <= {DEPTH{1'b0}};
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
                            refill_counter <= 2'b0;
                            refill_pending <= 1'b0;
                            state <= REFILL;
                        end else if (i_req_wen) begin
                            if (i_mem_ready) begin
                                // A ready write hit finishes at this edge.
                                if (hit_way)
                                    datas1[req_set][req_word] <= req_merged_word;
                                else
                                    datas0[req_set][req_word] <= req_merged_word;
                                lru[req_set] <= hit_way;
                            end else begin
                                // Backpressure must not lose a one-cycle wen.
                                saved_addr <= i_req_addr;
                                saved_wdata <= i_req_wdata;
                                saved_mask <= i_req_mask;
                                saved_write <= 1'b1;
                                selected_way <= hit_way;
                                state <= WRITE_THROUGH;
                            end
                        end else begin
                            lru[req_set] <= hit_way;
                        end
                    end
                end
                REFILL: begin
                    if (refill_response) begin
                        if (selected_way)
                            datas1[saved_set][refill_counter] <= i_mem_rdata;
                        else
                            datas0[saved_set][refill_counter] <= i_mem_rdata;
                        refill_pending <= 1'b0;
                        if (refill_counter == 2'b11) begin
                            if (selected_way)
                                tags1[saved_set] <= saved_tag;
                            else
                                tags0[saved_set] <= saved_tag;
                            valid[{saved_set, selected_way}] <= 1'b1;
                            lru[saved_set] <= selected_way;
                            // A write miss allocates all four words before
                            // merging its bytes and issuing the full-word store.
                            state <= saved_write ? WRITE_THROUGH : IDLE;
                        end else begin
                            refill_counter <= refill_counter + 1'b1;
                        end
                    end else if (refill_request) begin
                        refill_pending <= 1'b1;
                    end
                end
                WRITE_THROUGH: begin
                    if (i_mem_ready) begin
                        if (selected_way)
                            datas1[saved_set][saved_word] <= saved_merged_word;
                        else
                            datas0[saved_set][saved_word] <= saved_merged_word;
                        lru[saved_set] <= selected_way;
                        state <= IDLE;
                        // The supplied memory acknowledges reads only.
                        // A store completes when ready accepts its request.
                    end
                end
                default: begin
                    state <= IDLE;
                    refill_pending <= 1'b0;
                end
            endcase
        end
    end
endmodule

`default_nettype wire
