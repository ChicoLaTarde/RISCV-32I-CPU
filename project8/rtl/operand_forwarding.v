`default_nettype none

// Select the newest producer and retain forwarded operands while XM is held.
// WB continues draining during a memory stall, so register-file values alone
// cannot preserve a transient WB forwarding source across that stall.
module operand_forwarding (
    input wire i_clk,
    input wire i_rst,
    input wire i_stall,
    input wire [4:0] i_rs1_raddr,
    input wire [4:0] i_rs2_raddr,
    input wire [31:0] i_rs1_rdata,
    input wire [31:0] i_rs2_rdata,
    input wire i_m_writes_rd,
    input wire [4:0] i_m_rd_waddr,
    input wire [31:0] i_m_rd_wdata,
    input wire i_w_writes_rd,
    input wire [4:0] i_w_rd_waddr,
    input wire [31:0] i_w_rd_wdata,
    output wire [31:0] o_rs1_rdata,
    output wire [31:0] o_rs2_rdata
);
    localparam [1:0] FROM_WRITEBACK = 2'b01;
    localparam [1:0] FROM_MEMORY = 2'b10;
    wire [1:0] rs1_source, rs2_source;
    reg held;
    reg [31:0] held_rs1, held_rs2;

    forwarding_unit select_source (
        .i_x_rs1_raddr(i_rs1_raddr), .i_x_rs2_raddr(i_rs2_raddr),
        .i_m_writes_rd(i_m_writes_rd), .i_m_rd_waddr(i_m_rd_waddr),
        .i_w_writes_rd(i_w_writes_rd), .i_w_rd_waddr(i_w_rd_waddr),
        .o_rs1_source(rs1_source), .o_rs2_source(rs2_source)
    );

    assign o_rs1_rdata = (rs1_source == FROM_MEMORY) ? i_m_rd_wdata :
                         (rs1_source == FROM_WRITEBACK) ? i_w_rd_wdata :
                         held ? held_rs1 : i_rs1_rdata;
    assign o_rs2_rdata = (rs2_source == FROM_MEMORY) ? i_m_rd_wdata :
                         (rs2_source == FROM_WRITEBACK) ? i_w_rd_wdata :
                         held ? held_rs2 : i_rs2_rdata;

    always @(posedge i_clk) begin
        if (i_rst) begin
            held <= 1'b0;
            held_rs1 <= 32'b0;
            held_rs2 <= 32'b0;
        end else begin
            held <= i_stall;
            if (i_stall) begin
                held_rs1 <= o_rs1_rdata;
                held_rs2 <= o_rs2_rdata;
            end
        end
    end
endmodule

`default_nettype wire
