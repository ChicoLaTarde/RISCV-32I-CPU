`default_nettype none

// Own request lifetime, cache bypass, and buffered-store drain accounting.
// The core holds address/mask/data and request enables while o_stall is high.
// Backing memory accepts stores on ready; valid acknowledges reads only.
module data_memory_adapter #(
    parameter CACHE_EN = 1,
    parameter VICTIM_EN = 1,
    parameter CACHE_UPGRADE = 1,
    parameter PREFETCH_EN = 1,
    parameter ASSOC_EN = 1,
    parameter VICTIM_LRU_EN = 1
) (
    input wire i_clk,
    input wire i_rst,
    input wire [31:0] i_req_addr,
    input wire i_req_ren,
    input wire i_req_wen,
    input wire [3:0] i_req_mask,
    input wire [31:0] i_req_wdata,
    // Assert before retiring a terminal instruction, after older stores.
    input wire i_drain,
    output wire o_stall,
    output wire [31:0] o_res_rdata,
    input wire i_mem_ready,
    input wire i_mem_valid,
    input wire [31:0] i_mem_rdata,
    output wire [31:0] o_mem_addr,
    output wire o_mem_ren,
    output wire o_mem_wen,
    output wire [3:0] o_mem_mask,
    output wire [31:0] o_mem_wdata
);
    reg pending;
    // Three queued stores plus one cache-owned blocked/missing store.
    reg [2:0] pending_store_count;
    wire cache_busy, cache_idle;
    wire raw_read;
    wire request_start, request_complete;
    wire store_start, store_accept;
    wire drain_stores;

    assign raw_read = i_req_ren && !pending && i_mem_ready && !i_rst;
    assign request_start = CACHE_EN ?
                           ((i_req_ren || i_req_wen) && !pending && !i_rst) : raw_read;
    assign request_complete = CACHE_EN ?
                              ((i_req_ren || i_req_wen) && !cache_busy) :
                              (i_mem_valid && (pending || raw_read));
    assign store_start = CACHE_EN && request_start && i_req_wen;
    assign store_accept = CACHE_EN && o_mem_wen;
    assign drain_stores = CACHE_EN && i_drain && (pending_store_count != 3'b0);
    assign o_stall = CACHE_EN ?
                     (((i_req_ren || i_req_wen) && cache_busy) || drain_stores || (i_drain && !cache_idle)) :
                     ((i_req_ren && !request_complete) || (i_req_wen && !i_mem_ready));

    always @(posedge i_clk) begin
        if (i_rst) begin
            pending <= 1'b0;
            pending_store_count <= 3'b0;
        end else begin
            if (request_complete)
                pending <= 1'b0;
            else if (request_start)
                pending <= 1'b1;
            case ({store_start, store_accept})
                2'b10: pending_store_count <= pending_store_count + 1'b1;
                2'b01: pending_store_count <= pending_store_count - 1'b1;
                default: begin end
            endcase
        end
    end

    generate
        if (CACHE_EN) begin : cached
            if (CACHE_UPGRADE) begin : optimized
                cache_advanced #(.WAYS(ASSOC_EN ? 4 : 2), .PREFETCH_EN(PREFETCH_EN),
                                  .VICTIM_EN(VICTIM_EN), .VICTIM_LRU_EN(VICTIM_LRU_EN)) data_cache (
                .i_quiesce(i_drain), .o_idle(cache_idle),
                .i_clk(i_clk), .i_rst(i_rst),
                .i_mem_ready(i_mem_ready), .i_mem_valid(i_mem_valid),
                .i_mem_rdata(i_mem_rdata), .o_mem_addr(o_mem_addr),
                .o_mem_ren(o_mem_ren), .o_mem_wen(o_mem_wen),
                .o_mem_wdata(o_mem_wdata), .o_busy(cache_busy),
                .i_req_addr(i_req_addr), .i_req_ren(i_req_ren && !pending),
                .i_req_wen(i_req_wen && !pending), .i_req_mask(i_req_mask),
                .i_req_wdata(i_req_wdata), .o_res_rdata(o_res_rdata)
            );
            end else begin : legacy
                assign cache_idle = 1'b1;
            cache #(.VICTIM_EN(VICTIM_EN)) data_cache (
                .i_clk(i_clk), .i_rst(i_rst),
                .i_mem_ready(i_mem_ready), .i_mem_valid(i_mem_valid),
                .i_mem_rdata(i_mem_rdata), .o_mem_addr(o_mem_addr),
                .o_mem_ren(o_mem_ren), .o_mem_wen(o_mem_wen),
                .o_mem_wdata(o_mem_wdata), .o_busy(cache_busy),
                .i_req_addr(i_req_addr), .i_req_ren(i_req_ren && !pending),
                .i_req_wen(i_req_wen && !pending), .i_req_mask(i_req_mask),
                .i_req_wdata(i_req_wdata), .o_res_rdata(o_res_rdata)
            );
            end
            assign o_mem_mask = 4'b1111;
        end else begin : uncached
            assign cache_busy = 1'b0;
            assign cache_idle = 1'b1;
            assign o_res_rdata = i_mem_rdata;
            assign o_mem_addr = i_req_addr;
            assign o_mem_ren = raw_read;
            assign o_mem_wen = i_req_wen && i_mem_ready && !i_rst;
            assign o_mem_wdata = i_req_wdata;
            assign o_mem_mask = i_req_mask;
        end
    endgenerate
endmodule

`default_nettype wire
