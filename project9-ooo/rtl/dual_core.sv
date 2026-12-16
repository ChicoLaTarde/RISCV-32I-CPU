`default_nettype none
// Two independent out-of-order harts on one clock. Each has private caches,
// its own reset vector, and independent backing-memory/retirement ports.
// Port index is the hart ID. This is a private-memory compute cluster: no
// shared-memory coherence or software work distribution is implied.
module dual_core #(
    parameter RESET_ADDR0 = 32'b0,
    parameter RESET_ADDR1 = 32'b0,
    parameter CACHE_EN = 1,
    parameter PREDICT_EN = 1,
    parameter VICTIM_EN = 1,
    parameter HYBRID_EN = 1,
    parameter CACHE_UPGRADE = 1,
    parameter PREFETCH_EN = 1,
    parameter ASSOC_EN = 1,
    parameter VICTIM_LRU_EN = 1
) (
    input wire i_clk,
    input wire [1:0] i_rst,
    input wire [1:0] i_imem_ready,
    output wire [1:0][31:0] o_imem_raddr,
    output wire [1:0] o_imem_ren,
    input wire [1:0] i_imem_valid,
    input wire [1:0][31:0] i_imem_rdata,
    input wire [1:0] i_dmem_ready,
    output wire [1:0][31:0] o_dmem_addr,
    output wire [1:0] o_dmem_ren,
    output wire [1:0] o_dmem_wen,
    output wire [1:0][31:0] o_dmem_wdata,
    output wire [1:0][3:0] o_dmem_mask,
    input wire [1:0] i_dmem_valid,
    input wire [1:0][31:0] i_dmem_rdata,
    output wire [1:0] o_retire_valid,
    output wire [1:0][31:0] o_retire_inst,
    output wire [1:0] o_retire_trap,
    output wire [1:0] o_retire_halt,
    output wire [1:0][4:0] o_retire_rs1_raddr,
    output wire [1:0][4:0] o_retire_rs2_raddr,
    output wire [1:0][31:0] o_retire_rs1_rdata,
    output wire [1:0][31:0] o_retire_rs2_rdata,
    output wire [1:0][4:0] o_retire_rd_waddr,
    output wire [1:0][31:0] o_retire_rd_wdata,
    output wire [1:0][31:0] o_retire_dmem_addr,
    output wire [1:0][3:0] o_retire_dmem_mask,
    output wire [1:0] o_retire_dmem_ren,
    output wire [1:0] o_retire_dmem_wen,
    output wire [1:0][31:0] o_retire_dmem_rdata,
    output wire [1:0][31:0] o_retire_dmem_wdata,
    output wire [1:0][31:0] o_retire_pc,
    output wire [1:0][31:0] o_retire_next_pc,
    output reg [1:0] o_halted
);
    hart #(
        .RESET_ADDR(RESET_ADDR0), .CACHE_EN(CACHE_EN), .PREDICT_EN(PREDICT_EN),
        .VICTIM_EN(VICTIM_EN), .HYBRID_EN(HYBRID_EN), .CACHE_UPGRADE(CACHE_UPGRADE),
        .PREFETCH_EN(PREFETCH_EN), .ASSOC_EN(ASSOC_EN), .VICTIM_LRU_EN(VICTIM_LRU_EN)
    ) core0 (
        .i_clk(i_clk),
        .i_rst(i_rst[0]),
        .i_imem_ready(i_imem_ready[0]),
        .o_imem_raddr(o_imem_raddr[0]),
        .o_imem_ren(o_imem_ren[0]),
        .i_imem_valid(i_imem_valid[0]),
        .i_imem_rdata(i_imem_rdata[0]),
        .i_dmem_ready(i_dmem_ready[0]),
        .o_dmem_addr(o_dmem_addr[0]),
        .o_dmem_ren(o_dmem_ren[0]),
        .o_dmem_wen(o_dmem_wen[0]),
        .o_dmem_wdata(o_dmem_wdata[0]),
        .o_dmem_mask(o_dmem_mask[0]),
        .i_dmem_valid(i_dmem_valid[0]),
        .i_dmem_rdata(i_dmem_rdata[0]),
        .o_retire_valid(o_retire_valid[0]),
        .o_retire_inst(o_retire_inst[0]),
        .o_retire_trap(o_retire_trap[0]),
        .o_retire_halt(o_retire_halt[0]),
        .o_retire_rs1_raddr(o_retire_rs1_raddr[0]),
        .o_retire_rs2_raddr(o_retire_rs2_raddr[0]),
        .o_retire_rs1_rdata(o_retire_rs1_rdata[0]),
        .o_retire_rs2_rdata(o_retire_rs2_rdata[0]),
        .o_retire_rd_waddr(o_retire_rd_waddr[0]),
        .o_retire_rd_wdata(o_retire_rd_wdata[0]),
        .o_retire_dmem_addr(o_retire_dmem_addr[0]),
        .o_retire_dmem_mask(o_retire_dmem_mask[0]),
        .o_retire_dmem_ren(o_retire_dmem_ren[0]),
        .o_retire_dmem_wen(o_retire_dmem_wen[0]),
        .o_retire_dmem_rdata(o_retire_dmem_rdata[0]),
        .o_retire_dmem_wdata(o_retire_dmem_wdata[0]),
        .o_retire_pc(o_retire_pc[0]),
        .o_retire_next_pc(o_retire_next_pc[0])
    );
    always @(posedge i_clk) begin
        if (i_rst[0]) o_halted[0] <= 1'b0;
        else if (o_retire_valid[0] && (o_retire_trap[0] || o_retire_halt[0]))
            o_halted[0] <= 1'b1;
    end
    hart #(
        .RESET_ADDR(RESET_ADDR1), .CACHE_EN(CACHE_EN), .PREDICT_EN(PREDICT_EN),
        .VICTIM_EN(VICTIM_EN), .HYBRID_EN(HYBRID_EN), .CACHE_UPGRADE(CACHE_UPGRADE),
        .PREFETCH_EN(PREFETCH_EN), .ASSOC_EN(ASSOC_EN), .VICTIM_LRU_EN(VICTIM_LRU_EN)
    ) core1 (
        .i_clk(i_clk),
        .i_rst(i_rst[1]),
        .i_imem_ready(i_imem_ready[1]),
        .o_imem_raddr(o_imem_raddr[1]),
        .o_imem_ren(o_imem_ren[1]),
        .i_imem_valid(i_imem_valid[1]),
        .i_imem_rdata(i_imem_rdata[1]),
        .i_dmem_ready(i_dmem_ready[1]),
        .o_dmem_addr(o_dmem_addr[1]),
        .o_dmem_ren(o_dmem_ren[1]),
        .o_dmem_wen(o_dmem_wen[1]),
        .o_dmem_wdata(o_dmem_wdata[1]),
        .o_dmem_mask(o_dmem_mask[1]),
        .i_dmem_valid(i_dmem_valid[1]),
        .i_dmem_rdata(i_dmem_rdata[1]),
        .o_retire_valid(o_retire_valid[1]),
        .o_retire_inst(o_retire_inst[1]),
        .o_retire_trap(o_retire_trap[1]),
        .o_retire_halt(o_retire_halt[1]),
        .o_retire_rs1_raddr(o_retire_rs1_raddr[1]),
        .o_retire_rs2_raddr(o_retire_rs2_raddr[1]),
        .o_retire_rs1_rdata(o_retire_rs1_rdata[1]),
        .o_retire_rs2_rdata(o_retire_rs2_rdata[1]),
        .o_retire_rd_waddr(o_retire_rd_waddr[1]),
        .o_retire_rd_wdata(o_retire_rd_wdata[1]),
        .o_retire_dmem_addr(o_retire_dmem_addr[1]),
        .o_retire_dmem_mask(o_retire_dmem_mask[1]),
        .o_retire_dmem_ren(o_retire_dmem_ren[1]),
        .o_retire_dmem_wen(o_retire_dmem_wen[1]),
        .o_retire_dmem_rdata(o_retire_dmem_rdata[1]),
        .o_retire_dmem_wdata(o_retire_dmem_wdata[1]),
        .o_retire_pc(o_retire_pc[1]),
        .o_retire_next_pc(o_retire_next_pc[1])
    );
    always @(posedge i_clk) begin
        if (i_rst[1]) o_halted[1] <= 1'b0;
        else if (o_retire_valid[1] && (o_retire_trap[1] || o_retire_halt[1]))
            o_halted[1] <= 1'b1;
    end
endmodule
`default_nettype wire
