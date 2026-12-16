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
    parameter VICTIM_LRU_EN = 1,
    parameter READ_AHEAD = 0
) (
    input wire i_clk,
    input wire i_rst,
    input wire [31:0] i_req_addr,
    input wire [4:0] i_execute_set,
    input wire i_req_ren,
    input wire i_req_wen,
    input wire [3:0] i_req_mask,
    input wire [31:0] i_req_wdata,
    // Assert before retiring a terminal instruction, after older stores.
    input wire i_drain,
    output wire o_stall,
    // State-only drain status, independent of the current request. Keep the
    // retirement decision off the combinational request/stall path.
    output wire o_drain_busy,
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

    assign o_drain_busy = CACHE_EN && ((pending_store_count != 3'b0) || !cache_idle);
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

    localparam USE_ADVANCED = CACHE_EN && CACHE_UPGRADE;
    localparam USE_LEGACY = CACHE_EN && !CACHE_UPGRADE;
    wire advanced_busy, advanced_idle, legacy_busy;
    wire advanced_ren, advanced_wen, legacy_ren, legacy_wen;
    wire [31:0] advanced_addr, advanced_wdata, advanced_rdata;
    wire [31:0] legacy_addr, legacy_wdata, legacy_rdata;

    assign cache_busy = CACHE_EN && (CACHE_UPGRADE ? advanced_busy : legacy_busy);
    assign cache_idle = !USE_ADVANCED || advanced_idle;
    assign o_res_rdata = !CACHE_EN ? i_mem_rdata : CACHE_UPGRADE ? advanced_rdata : legacy_rdata;
    assign o_mem_addr = !CACHE_EN ? i_req_addr : CACHE_UPGRADE ? advanced_addr : legacy_addr;
    assign o_mem_ren = !CACHE_EN ? raw_read : CACHE_UPGRADE ? advanced_ren : legacy_ren;
    assign o_mem_wen = !CACHE_EN ? (i_req_wen && i_mem_ready && !i_rst) :
                      CACHE_UPGRADE ? advanced_wen : legacy_wen;
    assign o_mem_wdata = !CACHE_EN ? i_req_wdata : CACHE_UPGRADE ? advanced_wdata : legacy_wdata;
    assign o_mem_mask = CACHE_EN ? 4'b1111 : i_req_mask;

    // Select outputs with constants; unused cache hardware is removed by synthesis.
    cache_advanced #(.WAYS(ASSOC_EN ? 4 : 2), .PREFETCH_EN(PREFETCH_EN),
                     .VICTIM_EN(VICTIM_EN), .VICTIM_LRU_EN(VICTIM_LRU_EN), .READ_AHEAD(READ_AHEAD)) data_cache (
        .i_clk(i_clk), .i_rst(i_rst), .i_quiesce(USE_ADVANCED && i_drain), .o_idle(advanced_idle),
        .i_mem_ready(USE_ADVANCED && i_mem_ready), .i_mem_valid(USE_ADVANCED && i_mem_valid),
        .i_mem_rdata(i_mem_rdata), .o_mem_addr(advanced_addr),
        .o_mem_ren(advanced_ren), .o_mem_wen(advanced_wen), .o_mem_wdata(advanced_wdata),
        .o_busy(advanced_busy), .o_res_rdata(advanced_rdata),
        .o_res_line(), .o_res_line_valid(), .i_req_addr(i_req_addr),
        .i_read_set(i_execute_set),
        .i_req_ren(USE_ADVANCED && i_req_ren && !pending),
        .i_req_wen(USE_ADVANCED && i_req_wen && !pending),
        .i_req_mask(i_req_mask), .i_req_wdata(i_req_wdata)
    );
    cache #(.VICTIM_EN(VICTIM_EN)) legacy_cache (
        .i_clk(i_clk), .i_rst(i_rst),
        .i_mem_ready(USE_LEGACY && i_mem_ready), .i_mem_valid(USE_LEGACY && i_mem_valid),
        .i_mem_rdata(i_mem_rdata), .o_mem_addr(legacy_addr),
        .o_mem_ren(legacy_ren), .o_mem_wen(legacy_wen), .o_mem_wdata(legacy_wdata),
        .o_busy(legacy_busy), .o_res_rdata(legacy_rdata), .i_req_addr(i_req_addr),
        .i_req_ren(USE_LEGACY && i_req_ren && !pending),
        .i_req_wen(USE_LEGACY && i_req_wen && !pending),
        .i_req_mask(i_req_mask), .i_req_wdata(i_req_wdata)
    );
endmodule

`default_nettype wire
