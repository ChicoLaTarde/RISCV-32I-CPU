`default_nettype none
import ooo_types::*;
module ooo_rob (
    input wire i_clk, i_rst, i_flush, i_allocate, i_retire,
    input uop_t i_uop,
    input wakeup_t i_alu_wakeup, i_mem_wakeup,
    input result_t i_alu_result, i_mem_result,
    input tag_t i_query1, i_query2,
    output rob_entry_t o_query1, o_query2, o_head,
    output tag_t o_head_tag, o_tail_tag,
    output reg [3:0] o_count,
    output wire o_full
);
    reg [2:0] head, tail;
    wire [$bits(rob_entry_t)-1:0] entries [0:7];
    assign o_head = entries[head];
    assign o_query1 = entries[i_query1];
    assign o_query2 = entries[i_query2];
    assign o_head_tag = head;
    assign o_tail_tag = tail;
    assign o_full = o_count == 4'd8;
    always @(posedge i_clk) begin
        if (i_rst || i_flush) begin
            head <= 3'b0;
            tail <= 3'b0;
            o_count <= 4'b0;
        end else begin
            if (i_allocate) tail <= tail + 3'd1;
            if (i_retire) head <= head + 3'd1;
            case ({i_allocate, i_retire})
                2'b10: o_count <= o_count + 4'd1;
                2'b01: o_count <= o_count - 4'd1;
                default: begin end
            endcase
        end
    end
    ooo_rob_entry #(.SLOT(3'd0)) slot0 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && tail == 3'd0), .i_retire(i_retire && head == 3'd0),
        .i_uop(i_uop), .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .i_alu_result(i_alu_result), .i_mem_result(i_mem_result), .o_entry(entries[0])
    );
    ooo_rob_entry #(.SLOT(3'd1)) slot1 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && tail == 3'd1), .i_retire(i_retire && head == 3'd1),
        .i_uop(i_uop), .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .i_alu_result(i_alu_result), .i_mem_result(i_mem_result), .o_entry(entries[1])
    );
    ooo_rob_entry #(.SLOT(3'd2)) slot2 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && tail == 3'd2), .i_retire(i_retire && head == 3'd2),
        .i_uop(i_uop), .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .i_alu_result(i_alu_result), .i_mem_result(i_mem_result), .o_entry(entries[2])
    );
    ooo_rob_entry #(.SLOT(3'd3)) slot3 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && tail == 3'd3), .i_retire(i_retire && head == 3'd3),
        .i_uop(i_uop), .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .i_alu_result(i_alu_result), .i_mem_result(i_mem_result), .o_entry(entries[3])
    );
    ooo_rob_entry #(.SLOT(3'd4)) slot4 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && tail == 3'd4), .i_retire(i_retire && head == 3'd4),
        .i_uop(i_uop), .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .i_alu_result(i_alu_result), .i_mem_result(i_mem_result), .o_entry(entries[4])
    );
    ooo_rob_entry #(.SLOT(3'd5)) slot5 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && tail == 3'd5), .i_retire(i_retire && head == 3'd5),
        .i_uop(i_uop), .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .i_alu_result(i_alu_result), .i_mem_result(i_mem_result), .o_entry(entries[5])
    );
    ooo_rob_entry #(.SLOT(3'd6)) slot6 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && tail == 3'd6), .i_retire(i_retire && head == 3'd6),
        .i_uop(i_uop), .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .i_alu_result(i_alu_result), .i_mem_result(i_mem_result), .o_entry(entries[6])
    );
    ooo_rob_entry #(.SLOT(3'd7)) slot7 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && tail == 3'd7), .i_retire(i_retire && head == 3'd7),
        .i_uop(i_uop), .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .i_alu_result(i_alu_result), .i_mem_result(i_mem_result), .o_entry(entries[7])
    );
endmodule
`default_nettype wire
