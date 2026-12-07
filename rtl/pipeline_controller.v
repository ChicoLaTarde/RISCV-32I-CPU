`default_nettype none

// Central pipeline arbitration. Memory backpressure holds DX/XM; a load-use
// hazard holds FD and inserts a DX bubble. Redirect/stop flushes take priority.
module pipeline_controller (
    input wire i_clk,
    input wire i_rst,
    input wire i_memory_stall,
    input wire i_d_valid,
    input wire i_d_uses_rs1,
    input wire i_d_uses_rs2,
    input wire [4:0] i_d_rs1_raddr,
    input wire [4:0] i_d_rs2_raddr,
    input wire i_x_valid,
    input wire i_x_reg_wen,
    input wire i_x_mem_ren,
    input wire [4:0] i_x_rd_waddr,
    input wire i_x_stop,
    input wire i_x_redirect,
    output wire o_stall_decode,
    output wire o_stall_front,
    output wire o_stop_fetch,
    output reg o_redirect_fetch,
    output wire o_flush_fd,
    output wire o_flush_dx
);
    reg execution_stopped;
    wire x_writes_rd;
    wire stop_execute, redirect_execute;

    // A faulting load is flushed by stop_execute. The dependency check need
    // not wait for Execute's address calculation and exception logic.
    assign x_writes_rd = i_x_valid && i_x_reg_wen && (i_x_rd_waddr != 5'd0);
    assign o_stall_decode = i_d_valid && x_writes_rd && i_x_mem_ren &&
        ((i_d_uses_rs1 && (i_d_rs1_raddr == i_x_rd_waddr)) ||
         (i_d_uses_rs2 && (i_d_rs2_raddr == i_x_rd_waddr)));
    assign o_stall_front = o_stall_decode || i_memory_stall;

    // Execute cannot redirect or stop until the older Memory instruction moves.
    assign stop_execute = i_x_stop && !i_memory_stall;
    assign redirect_execute = i_x_redirect && !i_memory_stall;
    assign o_stop_fetch = execution_stopped;
    assign o_flush_fd = execution_stopped || stop_execute || redirect_execute;
    assign o_flush_dx = o_flush_fd || (o_stall_decode && !i_memory_stall);

    // Flush the younger stages on the resolving edge. Drive Fetch and its
    // cache from registered control on the following cycle.
    always @(posedge i_clk) begin
        if (i_rst) begin
            execution_stopped <= 1'b0;
            o_redirect_fetch <= 1'b0;
        end else begin
            if (stop_execute) execution_stopped <= 1'b1;
            o_redirect_fetch <= redirect_execute;
        end
    end
endmodule

`default_nettype wire
