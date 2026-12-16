`default_nettype none
import ooo_types::*;

// Out-of-order research core; public memory and retirement boundary.
// Fetch predicts through the BTB/hybrid/RAS; only retired instructions train it.
// D-cache read-ahead is disabled: this backend has no fixed Execute/M stage pair.
// Backing requests issue only on ready. Memory valid acknowledges reads only.
// Retirement describes architectural instructions/accesses, never cache refills.
module hart #(
    parameter WIDE_EN = 1,
    parameter BACKEND_WIDTH = 4,
    parameter RESET_ADDR = 32'h00000000,
    parameter CACHE_EN = 1,
    parameter PREDICT_EN = 1,
    parameter VICTIM_EN = 1,
    parameter HYBRID_EN = 1,
    parameter CACHE_UPGRADE = 1,
    parameter PREFETCH_EN = 1,
    parameter ASSOC_EN = 1,
    parameter VICTIM_LRU_EN = 1,
    parameter DCACHE_READ_AHEAD = 0
) (
    input wire i_clk,
    input wire i_rst,
    // External instruction memory: request only on ready, ordered responses.
    input wire i_imem_ready,
    output wire [31:0] o_imem_raddr,
    output wire o_imem_ren,
    input wire i_imem_valid,
    input wire [31:0] i_imem_rdata,
    // External data memory. Cached accesses always use a full-word mask.
    input wire i_dmem_ready,
    output wire [31:0] o_dmem_addr,
    output wire o_dmem_ren,
    output wire o_dmem_wen,
    output wire [31:0] o_dmem_wdata,
    output wire [ 3:0] o_dmem_mask,
    input wire i_dmem_valid,
    input wire [31:0] i_dmem_rdata,
    // Architectural retirement. Payload is meaningful only when valid is high.
    output wire o_retire_valid,
    output wire [31:0] o_retire_inst,
    output wire o_retire_trap,
    output wire o_retire_halt,
    output wire [ 4:0] o_retire_rs1_raddr,
    output wire [ 4:0] o_retire_rs2_raddr,
    output wire [31:0] o_retire_rs1_rdata,
    output wire [31:0] o_retire_rs2_rdata,
    output wire [ 4:0] o_retire_rd_waddr,
    output wire [31:0] o_retire_rd_wdata,
    output wire [31:0] o_retire_dmem_addr,
    output wire [ 3:0] o_retire_dmem_mask,
    output wire o_retire_dmem_ren,
    output wire o_retire_dmem_wen,
    output wire [31:0] o_retire_dmem_rdata,
    output wire [31:0] o_retire_dmem_wdata,
    output wire [31:0] o_retire_pc,
    output wire [31:0] o_retire_next_pc,
    output wire [3:0][$bits(retire_t)-1:0] o_retire_lanes
);
    wire [31:0] core_imem_addr, core_imem_rdata;
    wire [127:0] core_imem_line;
    wire core_imem_line_valid;
    wire core_imem_ren, core_imem_ready, core_imem_valid;
    wire [31:0] core_dmem_addr, core_dmem_wdata, core_dmem_rdata;
    wire [3:0] core_dmem_mask;
    wire [4:0] core_dmem_execute_set;
    wire core_dmem_ren, core_dmem_wen, core_dmem_stall, core_dmem_drain, core_dmem_drain_busy;

    ooo_core #(.RESET_ADDR(RESET_ADDR), .PREDICT_EN(PREDICT_EN), .HYBRID_EN(HYBRID_EN), .WIDE_EN(WIDE_EN), .BACKEND_WIDTH(BACKEND_WIDTH)) core (
        .i_clk(i_clk),
        .i_rst(i_rst),
        .i_imem_ready(core_imem_ready),
        .o_imem_raddr(core_imem_addr),
        .o_imem_ren(core_imem_ren),
        .i_imem_valid(core_imem_valid),
        .i_imem_rdata(core_imem_rdata),
        .i_imem_line(core_imem_line), .i_imem_line_valid(core_imem_line_valid),
        .o_retire_lanes(o_retire_lanes),
        .o_dmem_addr(core_dmem_addr),
        .o_dmem_ren(core_dmem_ren),
        .o_dmem_wen(core_dmem_wen),
        .o_dmem_wdata(core_dmem_wdata),
        .o_dmem_mask(core_dmem_mask),
        .o_dmem_execute_set(core_dmem_execute_set),
        .i_dmem_rdata(core_dmem_rdata),
        .o_retire_valid(o_retire_valid),
        .o_retire_inst(o_retire_inst),
        .o_retire_trap(o_retire_trap),
        .o_retire_halt(o_retire_halt),
        .o_retire_rs1_raddr(o_retire_rs1_raddr),
        .o_retire_rs2_raddr(o_retire_rs2_raddr),
        .o_retire_rs1_rdata(o_retire_rs1_rdata),
        .o_retire_rs2_rdata(o_retire_rs2_rdata),
        .o_retire_rd_waddr(o_retire_rd_waddr),
        .o_retire_rd_wdata(o_retire_rd_wdata),
        .o_retire_dmem_addr(o_retire_dmem_addr),
        .o_retire_dmem_mask(o_retire_dmem_mask),
        .o_retire_dmem_ren(o_retire_dmem_ren),
        .o_retire_dmem_wen(o_retire_dmem_wen),
        .o_retire_dmem_rdata(o_retire_dmem_rdata),
        .o_retire_dmem_wdata(o_retire_dmem_wdata),
        .o_retire_pc(o_retire_pc),
        .o_retire_next_pc(o_retire_next_pc),
        .i_dmem_stall(core_dmem_stall),
        .i_dmem_drain_busy(core_dmem_drain_busy),
        .o_dmem_drain(core_dmem_drain)
    );

    instruction_memory_adapter #(
        .RESET_ADDR(RESET_ADDR), .CACHE_EN(CACHE_EN), .CACHE_UPGRADE(CACHE_UPGRADE),
        .PREFETCH_EN(PREFETCH_EN), .ASSOC_EN(ASSOC_EN)
    ) instruction_memory (
        .i_quiesce(core_dmem_drain),
        .i_clk(i_clk), .i_rst(i_rst),
        .i_req_addr(core_imem_addr), .i_req_ren(core_imem_ren),
        .o_req_ready(core_imem_ready), .o_res_valid(core_imem_valid),
        .o_res_rdata(core_imem_rdata), .o_res_line(core_imem_line),
        .o_res_line_valid(core_imem_line_valid), .i_mem_ready(i_imem_ready),
        .i_mem_valid(i_imem_valid), .i_mem_rdata(i_imem_rdata),
        .o_mem_addr(o_imem_raddr), .o_mem_ren(o_imem_ren)
    );

    data_memory_adapter #(.CACHE_EN(CACHE_EN), .VICTIM_EN(VICTIM_EN),
        .CACHE_UPGRADE(CACHE_UPGRADE), .PREFETCH_EN(PREFETCH_EN), .ASSOC_EN(ASSOC_EN),
        .VICTIM_LRU_EN(VICTIM_LRU_EN), .READ_AHEAD(0)) data_memory (
        .i_clk(i_clk), .i_rst(i_rst),
        .i_req_addr(core_dmem_addr), .i_req_ren(core_dmem_ren),
        .i_execute_set(core_dmem_execute_set),
        .i_req_wen(core_dmem_wen), .i_req_mask(core_dmem_mask),
        .i_req_wdata(core_dmem_wdata), .i_drain(core_dmem_drain),
        .o_stall(core_dmem_stall), .o_drain_busy(core_dmem_drain_busy), .o_res_rdata(core_dmem_rdata),
        .i_mem_ready(i_dmem_ready), .i_mem_valid(i_dmem_valid),
        .i_mem_rdata(i_dmem_rdata), .o_mem_addr(o_dmem_addr),
        .o_mem_ren(o_dmem_ren), .o_mem_wen(o_dmem_wen),
        .o_mem_mask(o_dmem_mask), .o_mem_wdata(o_dmem_wdata)
    );
endmodule

`default_nettype wire
