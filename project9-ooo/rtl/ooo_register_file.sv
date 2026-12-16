`default_nettype none
module ooo_register_file (
    input wire i_clk, i_rst,
    input wire [7:0][4:0] i_read_addr,
    output wire [7:0][31:0] o_read_data,
    input wire [3:0] i_write,
    input wire [3:0][4:0] i_write_addr,
    input wire [3:0][31:0] i_write_data
);
    reg [31:0] registers [0:31];
    always @(posedge i_clk) begin
        if (i_rst) begin
            registers[0] <= 32'b0;
            registers[1] <= 32'b0;
            registers[2] <= 32'b0;
            registers[3] <= 32'b0;
            registers[4] <= 32'b0;
            registers[5] <= 32'b0;
            registers[6] <= 32'b0;
            registers[7] <= 32'b0;
            registers[8] <= 32'b0;
            registers[9] <= 32'b0;
            registers[10] <= 32'b0;
            registers[11] <= 32'b0;
            registers[12] <= 32'b0;
            registers[13] <= 32'b0;
            registers[14] <= 32'b0;
            registers[15] <= 32'b0;
            registers[16] <= 32'b0;
            registers[17] <= 32'b0;
            registers[18] <= 32'b0;
            registers[19] <= 32'b0;
            registers[20] <= 32'b0;
            registers[21] <= 32'b0;
            registers[22] <= 32'b0;
            registers[23] <= 32'b0;
            registers[24] <= 32'b0;
            registers[25] <= 32'b0;
            registers[26] <= 32'b0;
            registers[27] <= 32'b0;
            registers[28] <= 32'b0;
            registers[29] <= 32'b0;
            registers[30] <= 32'b0;
            registers[31] <= 32'b0;
        end else begin
            if (i_write[0] && i_write_addr[0] != 0) registers[i_write_addr[0]] <= i_write_data[0];
            if (i_write[1] && i_write_addr[1] != 0) registers[i_write_addr[1]] <= i_write_data[1];
            if (i_write[2] && i_write_addr[2] != 0) registers[i_write_addr[2]] <= i_write_data[2];
            if (i_write[3] && i_write_addr[3] != 0) registers[i_write_addr[3]] <= i_write_data[3];
        end
    end
    assign o_read_data[0] = i_read_addr[0] == 0 ? 32'b0 :
        (i_write[3] && i_write_addr[3] == i_read_addr[0]) ? i_write_data[3] :
        (i_write[2] && i_write_addr[2] == i_read_addr[0]) ? i_write_data[2] :
        (i_write[1] && i_write_addr[1] == i_read_addr[0]) ? i_write_data[1] :
        (i_write[0] && i_write_addr[0] == i_read_addr[0]) ? i_write_data[0] : registers[i_read_addr[0]];
    assign o_read_data[1] = i_read_addr[1] == 0 ? 32'b0 :
        (i_write[3] && i_write_addr[3] == i_read_addr[1]) ? i_write_data[3] :
        (i_write[2] && i_write_addr[2] == i_read_addr[1]) ? i_write_data[2] :
        (i_write[1] && i_write_addr[1] == i_read_addr[1]) ? i_write_data[1] :
        (i_write[0] && i_write_addr[0] == i_read_addr[1]) ? i_write_data[0] : registers[i_read_addr[1]];
    assign o_read_data[2] = i_read_addr[2] == 0 ? 32'b0 :
        (i_write[3] && i_write_addr[3] == i_read_addr[2]) ? i_write_data[3] :
        (i_write[2] && i_write_addr[2] == i_read_addr[2]) ? i_write_data[2] :
        (i_write[1] && i_write_addr[1] == i_read_addr[2]) ? i_write_data[1] :
        (i_write[0] && i_write_addr[0] == i_read_addr[2]) ? i_write_data[0] : registers[i_read_addr[2]];
    assign o_read_data[3] = i_read_addr[3] == 0 ? 32'b0 :
        (i_write[3] && i_write_addr[3] == i_read_addr[3]) ? i_write_data[3] :
        (i_write[2] && i_write_addr[2] == i_read_addr[3]) ? i_write_data[2] :
        (i_write[1] && i_write_addr[1] == i_read_addr[3]) ? i_write_data[1] :
        (i_write[0] && i_write_addr[0] == i_read_addr[3]) ? i_write_data[0] : registers[i_read_addr[3]];
    assign o_read_data[4] = i_read_addr[4] == 0 ? 32'b0 :
        (i_write[3] && i_write_addr[3] == i_read_addr[4]) ? i_write_data[3] :
        (i_write[2] && i_write_addr[2] == i_read_addr[4]) ? i_write_data[2] :
        (i_write[1] && i_write_addr[1] == i_read_addr[4]) ? i_write_data[1] :
        (i_write[0] && i_write_addr[0] == i_read_addr[4]) ? i_write_data[0] : registers[i_read_addr[4]];
    assign o_read_data[5] = i_read_addr[5] == 0 ? 32'b0 :
        (i_write[3] && i_write_addr[3] == i_read_addr[5]) ? i_write_data[3] :
        (i_write[2] && i_write_addr[2] == i_read_addr[5]) ? i_write_data[2] :
        (i_write[1] && i_write_addr[1] == i_read_addr[5]) ? i_write_data[1] :
        (i_write[0] && i_write_addr[0] == i_read_addr[5]) ? i_write_data[0] : registers[i_read_addr[5]];
    assign o_read_data[6] = i_read_addr[6] == 0 ? 32'b0 :
        (i_write[3] && i_write_addr[3] == i_read_addr[6]) ? i_write_data[3] :
        (i_write[2] && i_write_addr[2] == i_read_addr[6]) ? i_write_data[2] :
        (i_write[1] && i_write_addr[1] == i_read_addr[6]) ? i_write_data[1] :
        (i_write[0] && i_write_addr[0] == i_read_addr[6]) ? i_write_data[0] : registers[i_read_addr[6]];
    assign o_read_data[7] = i_read_addr[7] == 0 ? 32'b0 :
        (i_write[3] && i_write_addr[3] == i_read_addr[7]) ? i_write_data[3] :
        (i_write[2] && i_write_addr[2] == i_read_addr[7]) ? i_write_data[2] :
        (i_write[1] && i_write_addr[1] == i_read_addr[7]) ? i_write_data[1] :
        (i_write[0] && i_write_addr[0] == i_read_addr[7]) ? i_write_data[0] : registers[i_read_addr[7]];
endmodule
`default_nettype wire
