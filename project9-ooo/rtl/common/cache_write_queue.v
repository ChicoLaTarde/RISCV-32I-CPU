`default_nettype none

// Three ordered full-word writes. A ready-cycle pop also frees space for a push.
module cache_write_queue (
    input wire i_clk,
    input wire i_rst,
    input wire i_push,
    input wire [31:0] i_addr,
    input wire [31:0] i_data,
    output wire o_space,
    output wire o_empty,
    input wire i_mem_ready,
    output wire o_mem_wen,
    output wire [31:0] o_mem_addr,
    output wire [31:0] o_mem_data
);
    reg [31:0] address [0:2];
    reg [31:0] data [0:2];
    reg [1:0] head, tail, count;
    wire push, pop;

    assign o_empty = count == 0;
    assign pop = !i_rst && !o_empty && i_mem_ready;
    assign o_space = (count != 3) || pop;
    assign push = !i_rst && i_push && o_space;
    assign o_mem_wen = pop;
    assign o_mem_addr = address[head];
    assign o_mem_data = data[head];

    always @(posedge i_clk) begin
        if (i_rst) begin
            head <= 0;
            tail <= 0;
            count <= 0;
        end else begin
            if (pop) head <= (head == 2) ? 0 : head + 1'b1;
            if (push) begin
                address[tail] <= i_addr;
                data[tail] <= i_data;
                tail <= (tail == 2) ? 0 : tail + 1'b1;
            end
            case ({push, pop})
                2'b10: count <= count + 1'b1;
                2'b01: count <= count - 1'b1;
                default: begin end
            endcase
        end
    end
endmodule

`default_nettype wire
