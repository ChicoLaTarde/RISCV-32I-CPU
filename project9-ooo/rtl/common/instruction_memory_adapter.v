`default_nettype none

// Translate Fetch's accepted-request/response protocol to the blocking cache.
// A miss owns its address until completion; hits may return in the request cycle.
module instruction_memory_adapter #(
    parameter RESET_ADDR = 32'h00000000,
    parameter CACHE_EN = 1,
    parameter CACHE_UPGRADE = 1,
    parameter PREFETCH_EN = 1,
    parameter ASSOC_EN = 1
) (
    input wire i_clk,
    input wire i_rst,
    input wire i_quiesce,
    input wire [31:0] i_req_addr,
    input wire i_req_ren,
    output wire o_req_ready,
    output wire o_res_valid,
    output wire [31:0] o_res_rdata,
    output wire [127:0] o_res_line,
    output wire o_res_line_valid,
    input wire i_mem_ready,
    input wire i_mem_valid,
    input wire [31:0] i_mem_rdata,
    output wire [31:0] o_mem_addr,
    output wire o_mem_ren
);
    localparam USE_ADVANCED = CACHE_EN && CACHE_UPGRADE;
    localparam USE_LEGACY = CACHE_EN && !CACHE_UPGRADE;
    reg pending;
    reg [31:0] pending_addr;
    wire [31:0] cache_addr, advanced_addr, legacy_addr;
    wire [31:0] advanced_data, legacy_data;
    wire [127:0] advanced_line;
    wire advanced_line_valid;
    wire advanced_busy, legacy_busy, advanced_ren, legacy_ren, busy;

    assign cache_addr = pending ? pending_addr : i_req_addr;
    assign busy = CACHE_UPGRADE ? advanced_busy : legacy_busy;
    assign o_req_ready = CACHE_EN ? (!i_rst && !pending) : i_mem_ready;
    assign o_res_valid = CACHE_EN ? (!i_rst && !busy && (pending || i_req_ren)) : i_mem_valid;
    assign o_res_rdata = !CACHE_EN ? i_mem_rdata : CACHE_UPGRADE ? advanced_data : legacy_data;
    assign o_res_line = advanced_line;
    assign o_res_line_valid = USE_ADVANCED && advanced_line_valid && o_res_valid;
    assign o_mem_addr = !CACHE_EN ? i_req_addr : CACHE_UPGRADE ? advanced_addr : legacy_addr;
    assign o_mem_ren = !CACHE_EN ? i_req_ren : CACHE_UPGRADE ? advanced_ren : legacy_ren;

    // Constant parameter selection lets synthesis remove the unused instance.
    cache_advanced #(.WAYS(ASSOC_EN ? 4 : 2), .PREFETCH_EN(PREFETCH_EN), .VICTIM_EN(0)) instruction_cache (
        .i_read_set(5'b0),
        .i_clk(i_clk), .i_rst(i_rst), .i_quiesce(USE_ADVANCED && i_quiesce), .o_idle(),
        .i_mem_ready(USE_ADVANCED && i_mem_ready), .i_mem_valid(USE_ADVANCED && i_mem_valid),
        .i_mem_rdata(i_mem_rdata), .o_mem_addr(advanced_addr), .o_mem_ren(advanced_ren),
        .o_mem_wen(), .o_mem_wdata(), .o_busy(advanced_busy), .o_res_rdata(advanced_data),
        .o_res_line(advanced_line), .o_res_line_valid(advanced_line_valid),
        .i_req_addr(cache_addr), .i_req_ren(USE_ADVANCED && i_req_ren),
        .i_req_wen(1'b0), .i_req_mask(4'b1111), .i_req_wdata(32'b0)
    );
    cache legacy_cache (
        .i_clk(i_clk), .i_rst(i_rst),
        .i_mem_ready(USE_LEGACY && i_mem_ready), .i_mem_valid(USE_LEGACY && i_mem_valid),
        .i_mem_rdata(i_mem_rdata), .o_mem_addr(legacy_addr), .o_mem_ren(legacy_ren),
        .o_mem_wen(), .o_mem_wdata(), .o_busy(legacy_busy), .o_res_rdata(legacy_data),
        .i_req_addr(cache_addr), .i_req_ren(USE_LEGACY && i_req_ren),
        .i_req_wen(1'b0), .i_req_mask(4'b1111), .i_req_wdata(32'b0)
    );

    always @(posedge i_clk) begin
        if (i_rst) begin
            pending <= 1'b0;
            pending_addr <= RESET_ADDR;
        end else if (CACHE_EN) begin
            if (i_req_ren) begin
                pending <= busy;
                pending_addr <= i_req_addr;
            end else if (pending && !busy) pending <= 1'b0;
        end
    end
endmodule

`default_nettype wire
