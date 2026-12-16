`default_nettype none
import ooo_types::*;
module ooo_rob (
    input wire i_clk, i_rst, i_flush,
    input wire [2:0] i_allocate_count,
    input wire [1:0] i_retire_count,
    input wire [3:0][$bits(uop_t)-1:0] i_uops,
    input wakeup_t i_alu_wakeup, i_alu1_wakeup, i_mem_wakeup,
    input result_t i_alu_result, i_alu1_result, i_mem_result,
    input wire [7:0][3:0] i_query,
    output wire [7:0][$bits(producer_t)-1:0] o_producers,
    output rob_entry_t o_head, o_second,
    output tag_t o_head_tag, o_tail_tag,
    output reg [4:0] o_count,
    output wire o_full
);
    tag_t head, tail;
    wire [$bits(rob_entry_t)-1:0] entries [0:15];
    wire [$bits(producer_t)-1:0] producers [0:15];
    assign o_head = entries[head];
    assign o_second = entries[(head+4'd1) & 4'hf];
    assign o_head_tag = head;
    assign o_tail_tag = tail;
    assign o_full = o_count == 5'd16;
    always @(posedge i_clk) begin
        if (i_rst || i_flush) begin
            head <= 0; tail <= 0; o_count <= 0;
        end else begin
            tail <= tail + {1'b0,i_allocate_count};
            head <= head + {2'b0,i_retire_count};
            o_count <= o_count + {2'b0,i_allocate_count} - {3'b0,i_retire_count};
        end
    end
    assign o_producers[0] = producers[i_query[0]];
    assign o_producers[1] = producers[i_query[1]];
    assign o_producers[2] = producers[i_query[2]];
    assign o_producers[3] = producers[i_query[3]];
    assign o_producers[4] = producers[i_query[4]];
    assign o_producers[5] = producers[i_query[5]];
    assign o_producers[6] = producers[i_query[6]];
    assign o_producers[7] = producers[i_query[7]];
    wire alloc0 =
        (i_allocate_count > 0 && tail == 4'd0) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd0) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd0) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd0);
    uop_t alloc_uop0;
    rob_entry_t entry0;
    assign entry0 = entries[0];
    assign producers[0] = {entry0.valid, entry0.done, entry0.result.value};
    assign alloc_uop0 = tail == 4'd0 ? i_uops[0] : tail+4'd1 == 4'd0 ? i_uops[1] :
                          tail+4'd2 == 4'd0 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd0)) slot0 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc0),
        .i_retire((i_retire_count>0 && head==4'd0) || (i_retire_count>1 && head+4'd1==4'd0)),
        .i_uop(alloc_uop0), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[0])
    );
    wire alloc1 =
        (i_allocate_count > 0 && tail == 4'd1) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd1) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd1) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd1);
    uop_t alloc_uop1;
    rob_entry_t entry1;
    assign entry1 = entries[1];
    assign producers[1] = {entry1.valid, entry1.done, entry1.result.value};
    assign alloc_uop1 = tail == 4'd1 ? i_uops[0] : tail+4'd1 == 4'd1 ? i_uops[1] :
                          tail+4'd2 == 4'd1 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd1)) slot1 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc1),
        .i_retire((i_retire_count>0 && head==4'd1) || (i_retire_count>1 && head+4'd1==4'd1)),
        .i_uop(alloc_uop1), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[1])
    );
    wire alloc2 =
        (i_allocate_count > 0 && tail == 4'd2) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd2) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd2) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd2);
    uop_t alloc_uop2;
    rob_entry_t entry2;
    assign entry2 = entries[2];
    assign producers[2] = {entry2.valid, entry2.done, entry2.result.value};
    assign alloc_uop2 = tail == 4'd2 ? i_uops[0] : tail+4'd1 == 4'd2 ? i_uops[1] :
                          tail+4'd2 == 4'd2 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd2)) slot2 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc2),
        .i_retire((i_retire_count>0 && head==4'd2) || (i_retire_count>1 && head+4'd1==4'd2)),
        .i_uop(alloc_uop2), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[2])
    );
    wire alloc3 =
        (i_allocate_count > 0 && tail == 4'd3) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd3) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd3) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd3);
    uop_t alloc_uop3;
    rob_entry_t entry3;
    assign entry3 = entries[3];
    assign producers[3] = {entry3.valid, entry3.done, entry3.result.value};
    assign alloc_uop3 = tail == 4'd3 ? i_uops[0] : tail+4'd1 == 4'd3 ? i_uops[1] :
                          tail+4'd2 == 4'd3 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd3)) slot3 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc3),
        .i_retire((i_retire_count>0 && head==4'd3) || (i_retire_count>1 && head+4'd1==4'd3)),
        .i_uop(alloc_uop3), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[3])
    );
    wire alloc4 =
        (i_allocate_count > 0 && tail == 4'd4) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd4) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd4) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd4);
    uop_t alloc_uop4;
    rob_entry_t entry4;
    assign entry4 = entries[4];
    assign producers[4] = {entry4.valid, entry4.done, entry4.result.value};
    assign alloc_uop4 = tail == 4'd4 ? i_uops[0] : tail+4'd1 == 4'd4 ? i_uops[1] :
                          tail+4'd2 == 4'd4 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd4)) slot4 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc4),
        .i_retire((i_retire_count>0 && head==4'd4) || (i_retire_count>1 && head+4'd1==4'd4)),
        .i_uop(alloc_uop4), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[4])
    );
    wire alloc5 =
        (i_allocate_count > 0 && tail == 4'd5) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd5) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd5) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd5);
    uop_t alloc_uop5;
    rob_entry_t entry5;
    assign entry5 = entries[5];
    assign producers[5] = {entry5.valid, entry5.done, entry5.result.value};
    assign alloc_uop5 = tail == 4'd5 ? i_uops[0] : tail+4'd1 == 4'd5 ? i_uops[1] :
                          tail+4'd2 == 4'd5 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd5)) slot5 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc5),
        .i_retire((i_retire_count>0 && head==4'd5) || (i_retire_count>1 && head+4'd1==4'd5)),
        .i_uop(alloc_uop5), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[5])
    );
    wire alloc6 =
        (i_allocate_count > 0 && tail == 4'd6) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd6) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd6) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd6);
    uop_t alloc_uop6;
    rob_entry_t entry6;
    assign entry6 = entries[6];
    assign producers[6] = {entry6.valid, entry6.done, entry6.result.value};
    assign alloc_uop6 = tail == 4'd6 ? i_uops[0] : tail+4'd1 == 4'd6 ? i_uops[1] :
                          tail+4'd2 == 4'd6 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd6)) slot6 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc6),
        .i_retire((i_retire_count>0 && head==4'd6) || (i_retire_count>1 && head+4'd1==4'd6)),
        .i_uop(alloc_uop6), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[6])
    );
    wire alloc7 =
        (i_allocate_count > 0 && tail == 4'd7) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd7) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd7) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd7);
    uop_t alloc_uop7;
    rob_entry_t entry7;
    assign entry7 = entries[7];
    assign producers[7] = {entry7.valid, entry7.done, entry7.result.value};
    assign alloc_uop7 = tail == 4'd7 ? i_uops[0] : tail+4'd1 == 4'd7 ? i_uops[1] :
                          tail+4'd2 == 4'd7 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd7)) slot7 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc7),
        .i_retire((i_retire_count>0 && head==4'd7) || (i_retire_count>1 && head+4'd1==4'd7)),
        .i_uop(alloc_uop7), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[7])
    );
    wire alloc8 =
        (i_allocate_count > 0 && tail == 4'd8) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd8) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd8) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd8);
    uop_t alloc_uop8;
    rob_entry_t entry8;
    assign entry8 = entries[8];
    assign producers[8] = {entry8.valid, entry8.done, entry8.result.value};
    assign alloc_uop8 = tail == 4'd8 ? i_uops[0] : tail+4'd1 == 4'd8 ? i_uops[1] :
                          tail+4'd2 == 4'd8 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd8)) slot8 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc8),
        .i_retire((i_retire_count>0 && head==4'd8) || (i_retire_count>1 && head+4'd1==4'd8)),
        .i_uop(alloc_uop8), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[8])
    );
    wire alloc9 =
        (i_allocate_count > 0 && tail == 4'd9) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd9) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd9) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd9);
    uop_t alloc_uop9;
    rob_entry_t entry9;
    assign entry9 = entries[9];
    assign producers[9] = {entry9.valid, entry9.done, entry9.result.value};
    assign alloc_uop9 = tail == 4'd9 ? i_uops[0] : tail+4'd1 == 4'd9 ? i_uops[1] :
                          tail+4'd2 == 4'd9 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd9)) slot9 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc9),
        .i_retire((i_retire_count>0 && head==4'd9) || (i_retire_count>1 && head+4'd1==4'd9)),
        .i_uop(alloc_uop9), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[9])
    );
    wire alloc10 =
        (i_allocate_count > 0 && tail == 4'd10) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd10) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd10) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd10);
    uop_t alloc_uop10;
    rob_entry_t entry10;
    assign entry10 = entries[10];
    assign producers[10] = {entry10.valid, entry10.done, entry10.result.value};
    assign alloc_uop10 = tail == 4'd10 ? i_uops[0] : tail+4'd1 == 4'd10 ? i_uops[1] :
                          tail+4'd2 == 4'd10 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd10)) slot10 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc10),
        .i_retire((i_retire_count>0 && head==4'd10) || (i_retire_count>1 && head+4'd1==4'd10)),
        .i_uop(alloc_uop10), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[10])
    );
    wire alloc11 =
        (i_allocate_count > 0 && tail == 4'd11) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd11) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd11) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd11);
    uop_t alloc_uop11;
    rob_entry_t entry11;
    assign entry11 = entries[11];
    assign producers[11] = {entry11.valid, entry11.done, entry11.result.value};
    assign alloc_uop11 = tail == 4'd11 ? i_uops[0] : tail+4'd1 == 4'd11 ? i_uops[1] :
                          tail+4'd2 == 4'd11 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd11)) slot11 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc11),
        .i_retire((i_retire_count>0 && head==4'd11) || (i_retire_count>1 && head+4'd1==4'd11)),
        .i_uop(alloc_uop11), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[11])
    );
    wire alloc12 =
        (i_allocate_count > 0 && tail == 4'd12) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd12) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd12) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd12);
    uop_t alloc_uop12;
    rob_entry_t entry12;
    assign entry12 = entries[12];
    assign producers[12] = {entry12.valid, entry12.done, entry12.result.value};
    assign alloc_uop12 = tail == 4'd12 ? i_uops[0] : tail+4'd1 == 4'd12 ? i_uops[1] :
                          tail+4'd2 == 4'd12 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd12)) slot12 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc12),
        .i_retire((i_retire_count>0 && head==4'd12) || (i_retire_count>1 && head+4'd1==4'd12)),
        .i_uop(alloc_uop12), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[12])
    );
    wire alloc13 =
        (i_allocate_count > 0 && tail == 4'd13) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd13) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd13) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd13);
    uop_t alloc_uop13;
    rob_entry_t entry13;
    assign entry13 = entries[13];
    assign producers[13] = {entry13.valid, entry13.done, entry13.result.value};
    assign alloc_uop13 = tail == 4'd13 ? i_uops[0] : tail+4'd1 == 4'd13 ? i_uops[1] :
                          tail+4'd2 == 4'd13 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd13)) slot13 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc13),
        .i_retire((i_retire_count>0 && head==4'd13) || (i_retire_count>1 && head+4'd1==4'd13)),
        .i_uop(alloc_uop13), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[13])
    );
    wire alloc14 =
        (i_allocate_count > 0 && tail == 4'd14) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd14) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd14) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd14);
    uop_t alloc_uop14;
    rob_entry_t entry14;
    assign entry14 = entries[14];
    assign producers[14] = {entry14.valid, entry14.done, entry14.result.value};
    assign alloc_uop14 = tail == 4'd14 ? i_uops[0] : tail+4'd1 == 4'd14 ? i_uops[1] :
                          tail+4'd2 == 4'd14 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd14)) slot14 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc14),
        .i_retire((i_retire_count>0 && head==4'd14) || (i_retire_count>1 && head+4'd1==4'd14)),
        .i_uop(alloc_uop14), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[14])
    );
    wire alloc15 =
        (i_allocate_count > 0 && tail == 4'd15) ||
        (i_allocate_count > 1 && tail+4'd1 == 4'd15) ||
        (i_allocate_count > 2 && tail+4'd2 == 4'd15) ||
        (i_allocate_count > 3 && tail+4'd3 == 4'd15);
    uop_t alloc_uop15;
    rob_entry_t entry15;
    assign entry15 = entries[15];
    assign producers[15] = {entry15.valid, entry15.done, entry15.result.value};
    assign alloc_uop15 = tail == 4'd15 ? i_uops[0] : tail+4'd1 == 4'd15 ? i_uops[1] :
                          tail+4'd2 == 4'd15 ? i_uops[2] : i_uops[3];
    ooo_rob_entry #(.SLOT(4'd15)) slot15 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(alloc15),
        .i_retire((i_retire_count>0 && head==4'd15) || (i_retire_count>1 && head+4'd1==4'd15)),
        .i_uop(alloc_uop15), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .i_alu_result(i_alu_result), .i_alu1_result(i_alu1_result),
        .i_mem_result(i_mem_result), .o_entry(entries[15])
    );
endmodule
`default_nettype wire
