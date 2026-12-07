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
    input wire i_mem_ready,
    input wire i_mem_valid,
    input wire [31:0] i_mem_rdata,
    output wire [31:0] o_mem_addr,
    output wire o_mem_ren
);
    generate
        if (CACHE_EN) begin : cached
            wire busy;
            reg pending;
            reg [31:0] pending_addr;
            wire [31:0] cache_addr;

            assign o_req_ready = !i_rst && !pending;
            assign cache_addr = pending ? pending_addr : i_req_addr;
            assign o_res_valid = !i_rst && !busy && (pending || i_req_ren);

            always @(posedge i_clk) begin
                if (i_rst) begin
                    pending <= 1'b0;
                    pending_addr <= RESET_ADDR;
                end else if (i_req_ren) begin
                    pending <= busy;
                    pending_addr <= i_req_addr;
                end else if (pending && !busy) begin
                    pending <= 1'b0;
                end
            end

            if (CACHE_UPGRADE) begin : optimized
                cache_advanced #(.WAYS(ASSOC_EN ? 4 : 2), .PREFETCH_EN(PREFETCH_EN),
                                  .VICTIM_EN(0)) instruction_cache (
                .i_quiesce(i_quiesce), .o_idle(),
                .i_clk(i_clk), .i_rst(i_rst),
                .i_mem_ready(i_mem_ready), .i_mem_valid(i_mem_valid),
                .i_mem_rdata(i_mem_rdata), .o_mem_addr(o_mem_addr),
                .o_mem_ren(o_mem_ren), .o_mem_wen(), .o_mem_wdata(),
                .i_req_addr(cache_addr), .i_req_ren(i_req_ren),
                .i_req_wen(1'b0), .i_req_mask(4'b1111), .i_req_wdata(32'b0),
                .o_busy(busy), .o_res_rdata(o_res_rdata)
            );
            end else begin : legacy
            cache instruction_cache (
                .i_clk(i_clk), .i_rst(i_rst),
                .i_mem_ready(i_mem_ready), .i_mem_valid(i_mem_valid),
                .i_mem_rdata(i_mem_rdata), .o_mem_addr(o_mem_addr),
                .o_mem_ren(o_mem_ren), .o_mem_wen(), .o_mem_wdata(),
                .i_req_addr(cache_addr), .i_req_ren(i_req_ren),
                .i_req_wen(1'b0), .i_req_mask(4'b1111), .i_req_wdata(32'b0),
                .o_busy(busy), .o_res_rdata(o_res_rdata)
            );
            end
        end else begin : uncached
            assign o_req_ready = i_mem_ready;
            assign o_res_valid = i_mem_valid;
            assign o_res_rdata = i_mem_rdata;
            assign o_mem_addr = i_req_addr;
            assign o_mem_ren = i_req_ren;
        end
    endgenerate
endmodule

`default_nettype wire
