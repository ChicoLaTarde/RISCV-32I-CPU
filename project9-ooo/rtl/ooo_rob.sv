`default_nettype none
import ooo_types::*;
module ooo_rob (
    input wire i_clk, i_rst, i_flush,
    input wire [2:0] i_allocate_count, i_retire_count,
    input wire [3:0][$bits(uop_t)-1:0] i_uops,
    input wire [4:0][$bits(wakeup_t)-1:0] i_wakeups,
    input wire [4:0][$bits(result_t)-1:0] i_results,
    input wire [7:0][4:0] i_query,
    output wire [7:0][$bits(producer_t)-1:0] o_producers,
    output wire [3:0][$bits(rob_entry_t)-1:0] o_heads,
    output tag_t o_head_tag, o_tail_tag,
    output reg [5:0] o_count,
    output wire o_full
);
    tag_t head,tail;
    wire [$bits(rob_entry_t)-1:0] entries[0:31];
    wire [$bits(producer_t)-1:0] producers[0:31];
    assign o_head_tag=head; assign o_tail_tag=tail;
    assign o_full=o_count==6'd32;
    always @(posedge i_clk) begin
        if (i_rst || i_flush) begin head<=0; tail<=0; o_count<=0; end
        else begin
            head<=head+{2'b0,i_retire_count}; tail<=tail+{2'b0,i_allocate_count};
            o_count<=o_count+{3'b0,i_allocate_count}-{3'b0,i_retire_count};
        end
    end
    assign o_heads[0]=entries[(head+5'd0) & 5'h1f];
    assign o_heads[1]=entries[(head+5'd1) & 5'h1f];
    assign o_heads[2]=entries[(head+5'd2) & 5'h1f];
    assign o_heads[3]=entries[(head+5'd3) & 5'h1f];
    assign o_producers[0]=producers[i_query[0]];
    assign o_producers[1]=producers[i_query[1]];
    assign o_producers[2]=producers[i_query[2]];
    assign o_producers[3]=producers[i_query[3]];
    assign o_producers[4]=producers[i_query[4]];
    assign o_producers[5]=producers[i_query[5]];
    assign o_producers[6]=producers[i_query[6]];
    assign o_producers[7]=producers[i_query[7]];
    wire allocate0=(i_allocate_count>0 && tail+5'd0==5'd0) ||
        (i_allocate_count>1 && tail+5'd1==5'd0) ||
        (i_allocate_count>2 && tail+5'd2==5'd0) ||
        (i_allocate_count>3 && tail+5'd3==5'd0);
    uop_t uop0; rob_entry_t entry0;
    assign uop0=tail==5'd0 ? i_uops[0] : tail+5'd1==5'd0 ? i_uops[1] : tail+5'd2==5'd0 ? i_uops[2] : i_uops[3];
    assign entry0=entries[0];
    assign producers[0]={entry0.valid,entry0.done,entry0.result.value};
    ooo_rob_entry #(.SLOT(5'd0)) slot0 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate0),
        .i_retire((i_retire_count>0 && head+5'd0==5'd0) || (i_retire_count>1 && head+5'd1==5'd0) || (i_retire_count>2 && head+5'd2==5'd0) || (i_retire_count>3 && head+5'd3==5'd0)),.i_uop(uop0),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[0])
    );
    wire allocate1=(i_allocate_count>0 && tail+5'd0==5'd1) ||
        (i_allocate_count>1 && tail+5'd1==5'd1) ||
        (i_allocate_count>2 && tail+5'd2==5'd1) ||
        (i_allocate_count>3 && tail+5'd3==5'd1);
    uop_t uop1; rob_entry_t entry1;
    assign uop1=tail==5'd1 ? i_uops[0] : tail+5'd1==5'd1 ? i_uops[1] : tail+5'd2==5'd1 ? i_uops[2] : i_uops[3];
    assign entry1=entries[1];
    assign producers[1]={entry1.valid,entry1.done,entry1.result.value};
    ooo_rob_entry #(.SLOT(5'd1)) slot1 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate1),
        .i_retire((i_retire_count>0 && head+5'd0==5'd1) || (i_retire_count>1 && head+5'd1==5'd1) || (i_retire_count>2 && head+5'd2==5'd1) || (i_retire_count>3 && head+5'd3==5'd1)),.i_uop(uop1),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[1])
    );
    wire allocate2=(i_allocate_count>0 && tail+5'd0==5'd2) ||
        (i_allocate_count>1 && tail+5'd1==5'd2) ||
        (i_allocate_count>2 && tail+5'd2==5'd2) ||
        (i_allocate_count>3 && tail+5'd3==5'd2);
    uop_t uop2; rob_entry_t entry2;
    assign uop2=tail==5'd2 ? i_uops[0] : tail+5'd1==5'd2 ? i_uops[1] : tail+5'd2==5'd2 ? i_uops[2] : i_uops[3];
    assign entry2=entries[2];
    assign producers[2]={entry2.valid,entry2.done,entry2.result.value};
    ooo_rob_entry #(.SLOT(5'd2)) slot2 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate2),
        .i_retire((i_retire_count>0 && head+5'd0==5'd2) || (i_retire_count>1 && head+5'd1==5'd2) || (i_retire_count>2 && head+5'd2==5'd2) || (i_retire_count>3 && head+5'd3==5'd2)),.i_uop(uop2),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[2])
    );
    wire allocate3=(i_allocate_count>0 && tail+5'd0==5'd3) ||
        (i_allocate_count>1 && tail+5'd1==5'd3) ||
        (i_allocate_count>2 && tail+5'd2==5'd3) ||
        (i_allocate_count>3 && tail+5'd3==5'd3);
    uop_t uop3; rob_entry_t entry3;
    assign uop3=tail==5'd3 ? i_uops[0] : tail+5'd1==5'd3 ? i_uops[1] : tail+5'd2==5'd3 ? i_uops[2] : i_uops[3];
    assign entry3=entries[3];
    assign producers[3]={entry3.valid,entry3.done,entry3.result.value};
    ooo_rob_entry #(.SLOT(5'd3)) slot3 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate3),
        .i_retire((i_retire_count>0 && head+5'd0==5'd3) || (i_retire_count>1 && head+5'd1==5'd3) || (i_retire_count>2 && head+5'd2==5'd3) || (i_retire_count>3 && head+5'd3==5'd3)),.i_uop(uop3),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[3])
    );
    wire allocate4=(i_allocate_count>0 && tail+5'd0==5'd4) ||
        (i_allocate_count>1 && tail+5'd1==5'd4) ||
        (i_allocate_count>2 && tail+5'd2==5'd4) ||
        (i_allocate_count>3 && tail+5'd3==5'd4);
    uop_t uop4; rob_entry_t entry4;
    assign uop4=tail==5'd4 ? i_uops[0] : tail+5'd1==5'd4 ? i_uops[1] : tail+5'd2==5'd4 ? i_uops[2] : i_uops[3];
    assign entry4=entries[4];
    assign producers[4]={entry4.valid,entry4.done,entry4.result.value};
    ooo_rob_entry #(.SLOT(5'd4)) slot4 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate4),
        .i_retire((i_retire_count>0 && head+5'd0==5'd4) || (i_retire_count>1 && head+5'd1==5'd4) || (i_retire_count>2 && head+5'd2==5'd4) || (i_retire_count>3 && head+5'd3==5'd4)),.i_uop(uop4),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[4])
    );
    wire allocate5=(i_allocate_count>0 && tail+5'd0==5'd5) ||
        (i_allocate_count>1 && tail+5'd1==5'd5) ||
        (i_allocate_count>2 && tail+5'd2==5'd5) ||
        (i_allocate_count>3 && tail+5'd3==5'd5);
    uop_t uop5; rob_entry_t entry5;
    assign uop5=tail==5'd5 ? i_uops[0] : tail+5'd1==5'd5 ? i_uops[1] : tail+5'd2==5'd5 ? i_uops[2] : i_uops[3];
    assign entry5=entries[5];
    assign producers[5]={entry5.valid,entry5.done,entry5.result.value};
    ooo_rob_entry #(.SLOT(5'd5)) slot5 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate5),
        .i_retire((i_retire_count>0 && head+5'd0==5'd5) || (i_retire_count>1 && head+5'd1==5'd5) || (i_retire_count>2 && head+5'd2==5'd5) || (i_retire_count>3 && head+5'd3==5'd5)),.i_uop(uop5),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[5])
    );
    wire allocate6=(i_allocate_count>0 && tail+5'd0==5'd6) ||
        (i_allocate_count>1 && tail+5'd1==5'd6) ||
        (i_allocate_count>2 && tail+5'd2==5'd6) ||
        (i_allocate_count>3 && tail+5'd3==5'd6);
    uop_t uop6; rob_entry_t entry6;
    assign uop6=tail==5'd6 ? i_uops[0] : tail+5'd1==5'd6 ? i_uops[1] : tail+5'd2==5'd6 ? i_uops[2] : i_uops[3];
    assign entry6=entries[6];
    assign producers[6]={entry6.valid,entry6.done,entry6.result.value};
    ooo_rob_entry #(.SLOT(5'd6)) slot6 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate6),
        .i_retire((i_retire_count>0 && head+5'd0==5'd6) || (i_retire_count>1 && head+5'd1==5'd6) || (i_retire_count>2 && head+5'd2==5'd6) || (i_retire_count>3 && head+5'd3==5'd6)),.i_uop(uop6),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[6])
    );
    wire allocate7=(i_allocate_count>0 && tail+5'd0==5'd7) ||
        (i_allocate_count>1 && tail+5'd1==5'd7) ||
        (i_allocate_count>2 && tail+5'd2==5'd7) ||
        (i_allocate_count>3 && tail+5'd3==5'd7);
    uop_t uop7; rob_entry_t entry7;
    assign uop7=tail==5'd7 ? i_uops[0] : tail+5'd1==5'd7 ? i_uops[1] : tail+5'd2==5'd7 ? i_uops[2] : i_uops[3];
    assign entry7=entries[7];
    assign producers[7]={entry7.valid,entry7.done,entry7.result.value};
    ooo_rob_entry #(.SLOT(5'd7)) slot7 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate7),
        .i_retire((i_retire_count>0 && head+5'd0==5'd7) || (i_retire_count>1 && head+5'd1==5'd7) || (i_retire_count>2 && head+5'd2==5'd7) || (i_retire_count>3 && head+5'd3==5'd7)),.i_uop(uop7),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[7])
    );
    wire allocate8=(i_allocate_count>0 && tail+5'd0==5'd8) ||
        (i_allocate_count>1 && tail+5'd1==5'd8) ||
        (i_allocate_count>2 && tail+5'd2==5'd8) ||
        (i_allocate_count>3 && tail+5'd3==5'd8);
    uop_t uop8; rob_entry_t entry8;
    assign uop8=tail==5'd8 ? i_uops[0] : tail+5'd1==5'd8 ? i_uops[1] : tail+5'd2==5'd8 ? i_uops[2] : i_uops[3];
    assign entry8=entries[8];
    assign producers[8]={entry8.valid,entry8.done,entry8.result.value};
    ooo_rob_entry #(.SLOT(5'd8)) slot8 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate8),
        .i_retire((i_retire_count>0 && head+5'd0==5'd8) || (i_retire_count>1 && head+5'd1==5'd8) || (i_retire_count>2 && head+5'd2==5'd8) || (i_retire_count>3 && head+5'd3==5'd8)),.i_uop(uop8),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[8])
    );
    wire allocate9=(i_allocate_count>0 && tail+5'd0==5'd9) ||
        (i_allocate_count>1 && tail+5'd1==5'd9) ||
        (i_allocate_count>2 && tail+5'd2==5'd9) ||
        (i_allocate_count>3 && tail+5'd3==5'd9);
    uop_t uop9; rob_entry_t entry9;
    assign uop9=tail==5'd9 ? i_uops[0] : tail+5'd1==5'd9 ? i_uops[1] : tail+5'd2==5'd9 ? i_uops[2] : i_uops[3];
    assign entry9=entries[9];
    assign producers[9]={entry9.valid,entry9.done,entry9.result.value};
    ooo_rob_entry #(.SLOT(5'd9)) slot9 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate9),
        .i_retire((i_retire_count>0 && head+5'd0==5'd9) || (i_retire_count>1 && head+5'd1==5'd9) || (i_retire_count>2 && head+5'd2==5'd9) || (i_retire_count>3 && head+5'd3==5'd9)),.i_uop(uop9),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[9])
    );
    wire allocate10=(i_allocate_count>0 && tail+5'd0==5'd10) ||
        (i_allocate_count>1 && tail+5'd1==5'd10) ||
        (i_allocate_count>2 && tail+5'd2==5'd10) ||
        (i_allocate_count>3 && tail+5'd3==5'd10);
    uop_t uop10; rob_entry_t entry10;
    assign uop10=tail==5'd10 ? i_uops[0] : tail+5'd1==5'd10 ? i_uops[1] : tail+5'd2==5'd10 ? i_uops[2] : i_uops[3];
    assign entry10=entries[10];
    assign producers[10]={entry10.valid,entry10.done,entry10.result.value};
    ooo_rob_entry #(.SLOT(5'd10)) slot10 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate10),
        .i_retire((i_retire_count>0 && head+5'd0==5'd10) || (i_retire_count>1 && head+5'd1==5'd10) || (i_retire_count>2 && head+5'd2==5'd10) || (i_retire_count>3 && head+5'd3==5'd10)),.i_uop(uop10),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[10])
    );
    wire allocate11=(i_allocate_count>0 && tail+5'd0==5'd11) ||
        (i_allocate_count>1 && tail+5'd1==5'd11) ||
        (i_allocate_count>2 && tail+5'd2==5'd11) ||
        (i_allocate_count>3 && tail+5'd3==5'd11);
    uop_t uop11; rob_entry_t entry11;
    assign uop11=tail==5'd11 ? i_uops[0] : tail+5'd1==5'd11 ? i_uops[1] : tail+5'd2==5'd11 ? i_uops[2] : i_uops[3];
    assign entry11=entries[11];
    assign producers[11]={entry11.valid,entry11.done,entry11.result.value};
    ooo_rob_entry #(.SLOT(5'd11)) slot11 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate11),
        .i_retire((i_retire_count>0 && head+5'd0==5'd11) || (i_retire_count>1 && head+5'd1==5'd11) || (i_retire_count>2 && head+5'd2==5'd11) || (i_retire_count>3 && head+5'd3==5'd11)),.i_uop(uop11),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[11])
    );
    wire allocate12=(i_allocate_count>0 && tail+5'd0==5'd12) ||
        (i_allocate_count>1 && tail+5'd1==5'd12) ||
        (i_allocate_count>2 && tail+5'd2==5'd12) ||
        (i_allocate_count>3 && tail+5'd3==5'd12);
    uop_t uop12; rob_entry_t entry12;
    assign uop12=tail==5'd12 ? i_uops[0] : tail+5'd1==5'd12 ? i_uops[1] : tail+5'd2==5'd12 ? i_uops[2] : i_uops[3];
    assign entry12=entries[12];
    assign producers[12]={entry12.valid,entry12.done,entry12.result.value};
    ooo_rob_entry #(.SLOT(5'd12)) slot12 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate12),
        .i_retire((i_retire_count>0 && head+5'd0==5'd12) || (i_retire_count>1 && head+5'd1==5'd12) || (i_retire_count>2 && head+5'd2==5'd12) || (i_retire_count>3 && head+5'd3==5'd12)),.i_uop(uop12),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[12])
    );
    wire allocate13=(i_allocate_count>0 && tail+5'd0==5'd13) ||
        (i_allocate_count>1 && tail+5'd1==5'd13) ||
        (i_allocate_count>2 && tail+5'd2==5'd13) ||
        (i_allocate_count>3 && tail+5'd3==5'd13);
    uop_t uop13; rob_entry_t entry13;
    assign uop13=tail==5'd13 ? i_uops[0] : tail+5'd1==5'd13 ? i_uops[1] : tail+5'd2==5'd13 ? i_uops[2] : i_uops[3];
    assign entry13=entries[13];
    assign producers[13]={entry13.valid,entry13.done,entry13.result.value};
    ooo_rob_entry #(.SLOT(5'd13)) slot13 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate13),
        .i_retire((i_retire_count>0 && head+5'd0==5'd13) || (i_retire_count>1 && head+5'd1==5'd13) || (i_retire_count>2 && head+5'd2==5'd13) || (i_retire_count>3 && head+5'd3==5'd13)),.i_uop(uop13),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[13])
    );
    wire allocate14=(i_allocate_count>0 && tail+5'd0==5'd14) ||
        (i_allocate_count>1 && tail+5'd1==5'd14) ||
        (i_allocate_count>2 && tail+5'd2==5'd14) ||
        (i_allocate_count>3 && tail+5'd3==5'd14);
    uop_t uop14; rob_entry_t entry14;
    assign uop14=tail==5'd14 ? i_uops[0] : tail+5'd1==5'd14 ? i_uops[1] : tail+5'd2==5'd14 ? i_uops[2] : i_uops[3];
    assign entry14=entries[14];
    assign producers[14]={entry14.valid,entry14.done,entry14.result.value};
    ooo_rob_entry #(.SLOT(5'd14)) slot14 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate14),
        .i_retire((i_retire_count>0 && head+5'd0==5'd14) || (i_retire_count>1 && head+5'd1==5'd14) || (i_retire_count>2 && head+5'd2==5'd14) || (i_retire_count>3 && head+5'd3==5'd14)),.i_uop(uop14),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[14])
    );
    wire allocate15=(i_allocate_count>0 && tail+5'd0==5'd15) ||
        (i_allocate_count>1 && tail+5'd1==5'd15) ||
        (i_allocate_count>2 && tail+5'd2==5'd15) ||
        (i_allocate_count>3 && tail+5'd3==5'd15);
    uop_t uop15; rob_entry_t entry15;
    assign uop15=tail==5'd15 ? i_uops[0] : tail+5'd1==5'd15 ? i_uops[1] : tail+5'd2==5'd15 ? i_uops[2] : i_uops[3];
    assign entry15=entries[15];
    assign producers[15]={entry15.valid,entry15.done,entry15.result.value};
    ooo_rob_entry #(.SLOT(5'd15)) slot15 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate15),
        .i_retire((i_retire_count>0 && head+5'd0==5'd15) || (i_retire_count>1 && head+5'd1==5'd15) || (i_retire_count>2 && head+5'd2==5'd15) || (i_retire_count>3 && head+5'd3==5'd15)),.i_uop(uop15),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[15])
    );
    wire allocate16=(i_allocate_count>0 && tail+5'd0==5'd16) ||
        (i_allocate_count>1 && tail+5'd1==5'd16) ||
        (i_allocate_count>2 && tail+5'd2==5'd16) ||
        (i_allocate_count>3 && tail+5'd3==5'd16);
    uop_t uop16; rob_entry_t entry16;
    assign uop16=tail==5'd16 ? i_uops[0] : tail+5'd1==5'd16 ? i_uops[1] : tail+5'd2==5'd16 ? i_uops[2] : i_uops[3];
    assign entry16=entries[16];
    assign producers[16]={entry16.valid,entry16.done,entry16.result.value};
    ooo_rob_entry #(.SLOT(5'd16)) slot16 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate16),
        .i_retire((i_retire_count>0 && head+5'd0==5'd16) || (i_retire_count>1 && head+5'd1==5'd16) || (i_retire_count>2 && head+5'd2==5'd16) || (i_retire_count>3 && head+5'd3==5'd16)),.i_uop(uop16),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[16])
    );
    wire allocate17=(i_allocate_count>0 && tail+5'd0==5'd17) ||
        (i_allocate_count>1 && tail+5'd1==5'd17) ||
        (i_allocate_count>2 && tail+5'd2==5'd17) ||
        (i_allocate_count>3 && tail+5'd3==5'd17);
    uop_t uop17; rob_entry_t entry17;
    assign uop17=tail==5'd17 ? i_uops[0] : tail+5'd1==5'd17 ? i_uops[1] : tail+5'd2==5'd17 ? i_uops[2] : i_uops[3];
    assign entry17=entries[17];
    assign producers[17]={entry17.valid,entry17.done,entry17.result.value};
    ooo_rob_entry #(.SLOT(5'd17)) slot17 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate17),
        .i_retire((i_retire_count>0 && head+5'd0==5'd17) || (i_retire_count>1 && head+5'd1==5'd17) || (i_retire_count>2 && head+5'd2==5'd17) || (i_retire_count>3 && head+5'd3==5'd17)),.i_uop(uop17),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[17])
    );
    wire allocate18=(i_allocate_count>0 && tail+5'd0==5'd18) ||
        (i_allocate_count>1 && tail+5'd1==5'd18) ||
        (i_allocate_count>2 && tail+5'd2==5'd18) ||
        (i_allocate_count>3 && tail+5'd3==5'd18);
    uop_t uop18; rob_entry_t entry18;
    assign uop18=tail==5'd18 ? i_uops[0] : tail+5'd1==5'd18 ? i_uops[1] : tail+5'd2==5'd18 ? i_uops[2] : i_uops[3];
    assign entry18=entries[18];
    assign producers[18]={entry18.valid,entry18.done,entry18.result.value};
    ooo_rob_entry #(.SLOT(5'd18)) slot18 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate18),
        .i_retire((i_retire_count>0 && head+5'd0==5'd18) || (i_retire_count>1 && head+5'd1==5'd18) || (i_retire_count>2 && head+5'd2==5'd18) || (i_retire_count>3 && head+5'd3==5'd18)),.i_uop(uop18),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[18])
    );
    wire allocate19=(i_allocate_count>0 && tail+5'd0==5'd19) ||
        (i_allocate_count>1 && tail+5'd1==5'd19) ||
        (i_allocate_count>2 && tail+5'd2==5'd19) ||
        (i_allocate_count>3 && tail+5'd3==5'd19);
    uop_t uop19; rob_entry_t entry19;
    assign uop19=tail==5'd19 ? i_uops[0] : tail+5'd1==5'd19 ? i_uops[1] : tail+5'd2==5'd19 ? i_uops[2] : i_uops[3];
    assign entry19=entries[19];
    assign producers[19]={entry19.valid,entry19.done,entry19.result.value};
    ooo_rob_entry #(.SLOT(5'd19)) slot19 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate19),
        .i_retire((i_retire_count>0 && head+5'd0==5'd19) || (i_retire_count>1 && head+5'd1==5'd19) || (i_retire_count>2 && head+5'd2==5'd19) || (i_retire_count>3 && head+5'd3==5'd19)),.i_uop(uop19),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[19])
    );
    wire allocate20=(i_allocate_count>0 && tail+5'd0==5'd20) ||
        (i_allocate_count>1 && tail+5'd1==5'd20) ||
        (i_allocate_count>2 && tail+5'd2==5'd20) ||
        (i_allocate_count>3 && tail+5'd3==5'd20);
    uop_t uop20; rob_entry_t entry20;
    assign uop20=tail==5'd20 ? i_uops[0] : tail+5'd1==5'd20 ? i_uops[1] : tail+5'd2==5'd20 ? i_uops[2] : i_uops[3];
    assign entry20=entries[20];
    assign producers[20]={entry20.valid,entry20.done,entry20.result.value};
    ooo_rob_entry #(.SLOT(5'd20)) slot20 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate20),
        .i_retire((i_retire_count>0 && head+5'd0==5'd20) || (i_retire_count>1 && head+5'd1==5'd20) || (i_retire_count>2 && head+5'd2==5'd20) || (i_retire_count>3 && head+5'd3==5'd20)),.i_uop(uop20),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[20])
    );
    wire allocate21=(i_allocate_count>0 && tail+5'd0==5'd21) ||
        (i_allocate_count>1 && tail+5'd1==5'd21) ||
        (i_allocate_count>2 && tail+5'd2==5'd21) ||
        (i_allocate_count>3 && tail+5'd3==5'd21);
    uop_t uop21; rob_entry_t entry21;
    assign uop21=tail==5'd21 ? i_uops[0] : tail+5'd1==5'd21 ? i_uops[1] : tail+5'd2==5'd21 ? i_uops[2] : i_uops[3];
    assign entry21=entries[21];
    assign producers[21]={entry21.valid,entry21.done,entry21.result.value};
    ooo_rob_entry #(.SLOT(5'd21)) slot21 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate21),
        .i_retire((i_retire_count>0 && head+5'd0==5'd21) || (i_retire_count>1 && head+5'd1==5'd21) || (i_retire_count>2 && head+5'd2==5'd21) || (i_retire_count>3 && head+5'd3==5'd21)),.i_uop(uop21),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[21])
    );
    wire allocate22=(i_allocate_count>0 && tail+5'd0==5'd22) ||
        (i_allocate_count>1 && tail+5'd1==5'd22) ||
        (i_allocate_count>2 && tail+5'd2==5'd22) ||
        (i_allocate_count>3 && tail+5'd3==5'd22);
    uop_t uop22; rob_entry_t entry22;
    assign uop22=tail==5'd22 ? i_uops[0] : tail+5'd1==5'd22 ? i_uops[1] : tail+5'd2==5'd22 ? i_uops[2] : i_uops[3];
    assign entry22=entries[22];
    assign producers[22]={entry22.valid,entry22.done,entry22.result.value};
    ooo_rob_entry #(.SLOT(5'd22)) slot22 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate22),
        .i_retire((i_retire_count>0 && head+5'd0==5'd22) || (i_retire_count>1 && head+5'd1==5'd22) || (i_retire_count>2 && head+5'd2==5'd22) || (i_retire_count>3 && head+5'd3==5'd22)),.i_uop(uop22),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[22])
    );
    wire allocate23=(i_allocate_count>0 && tail+5'd0==5'd23) ||
        (i_allocate_count>1 && tail+5'd1==5'd23) ||
        (i_allocate_count>2 && tail+5'd2==5'd23) ||
        (i_allocate_count>3 && tail+5'd3==5'd23);
    uop_t uop23; rob_entry_t entry23;
    assign uop23=tail==5'd23 ? i_uops[0] : tail+5'd1==5'd23 ? i_uops[1] : tail+5'd2==5'd23 ? i_uops[2] : i_uops[3];
    assign entry23=entries[23];
    assign producers[23]={entry23.valid,entry23.done,entry23.result.value};
    ooo_rob_entry #(.SLOT(5'd23)) slot23 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate23),
        .i_retire((i_retire_count>0 && head+5'd0==5'd23) || (i_retire_count>1 && head+5'd1==5'd23) || (i_retire_count>2 && head+5'd2==5'd23) || (i_retire_count>3 && head+5'd3==5'd23)),.i_uop(uop23),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[23])
    );
    wire allocate24=(i_allocate_count>0 && tail+5'd0==5'd24) ||
        (i_allocate_count>1 && tail+5'd1==5'd24) ||
        (i_allocate_count>2 && tail+5'd2==5'd24) ||
        (i_allocate_count>3 && tail+5'd3==5'd24);
    uop_t uop24; rob_entry_t entry24;
    assign uop24=tail==5'd24 ? i_uops[0] : tail+5'd1==5'd24 ? i_uops[1] : tail+5'd2==5'd24 ? i_uops[2] : i_uops[3];
    assign entry24=entries[24];
    assign producers[24]={entry24.valid,entry24.done,entry24.result.value};
    ooo_rob_entry #(.SLOT(5'd24)) slot24 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate24),
        .i_retire((i_retire_count>0 && head+5'd0==5'd24) || (i_retire_count>1 && head+5'd1==5'd24) || (i_retire_count>2 && head+5'd2==5'd24) || (i_retire_count>3 && head+5'd3==5'd24)),.i_uop(uop24),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[24])
    );
    wire allocate25=(i_allocate_count>0 && tail+5'd0==5'd25) ||
        (i_allocate_count>1 && tail+5'd1==5'd25) ||
        (i_allocate_count>2 && tail+5'd2==5'd25) ||
        (i_allocate_count>3 && tail+5'd3==5'd25);
    uop_t uop25; rob_entry_t entry25;
    assign uop25=tail==5'd25 ? i_uops[0] : tail+5'd1==5'd25 ? i_uops[1] : tail+5'd2==5'd25 ? i_uops[2] : i_uops[3];
    assign entry25=entries[25];
    assign producers[25]={entry25.valid,entry25.done,entry25.result.value};
    ooo_rob_entry #(.SLOT(5'd25)) slot25 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate25),
        .i_retire((i_retire_count>0 && head+5'd0==5'd25) || (i_retire_count>1 && head+5'd1==5'd25) || (i_retire_count>2 && head+5'd2==5'd25) || (i_retire_count>3 && head+5'd3==5'd25)),.i_uop(uop25),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[25])
    );
    wire allocate26=(i_allocate_count>0 && tail+5'd0==5'd26) ||
        (i_allocate_count>1 && tail+5'd1==5'd26) ||
        (i_allocate_count>2 && tail+5'd2==5'd26) ||
        (i_allocate_count>3 && tail+5'd3==5'd26);
    uop_t uop26; rob_entry_t entry26;
    assign uop26=tail==5'd26 ? i_uops[0] : tail+5'd1==5'd26 ? i_uops[1] : tail+5'd2==5'd26 ? i_uops[2] : i_uops[3];
    assign entry26=entries[26];
    assign producers[26]={entry26.valid,entry26.done,entry26.result.value};
    ooo_rob_entry #(.SLOT(5'd26)) slot26 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate26),
        .i_retire((i_retire_count>0 && head+5'd0==5'd26) || (i_retire_count>1 && head+5'd1==5'd26) || (i_retire_count>2 && head+5'd2==5'd26) || (i_retire_count>3 && head+5'd3==5'd26)),.i_uop(uop26),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[26])
    );
    wire allocate27=(i_allocate_count>0 && tail+5'd0==5'd27) ||
        (i_allocate_count>1 && tail+5'd1==5'd27) ||
        (i_allocate_count>2 && tail+5'd2==5'd27) ||
        (i_allocate_count>3 && tail+5'd3==5'd27);
    uop_t uop27; rob_entry_t entry27;
    assign uop27=tail==5'd27 ? i_uops[0] : tail+5'd1==5'd27 ? i_uops[1] : tail+5'd2==5'd27 ? i_uops[2] : i_uops[3];
    assign entry27=entries[27];
    assign producers[27]={entry27.valid,entry27.done,entry27.result.value};
    ooo_rob_entry #(.SLOT(5'd27)) slot27 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate27),
        .i_retire((i_retire_count>0 && head+5'd0==5'd27) || (i_retire_count>1 && head+5'd1==5'd27) || (i_retire_count>2 && head+5'd2==5'd27) || (i_retire_count>3 && head+5'd3==5'd27)),.i_uop(uop27),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[27])
    );
    wire allocate28=(i_allocate_count>0 && tail+5'd0==5'd28) ||
        (i_allocate_count>1 && tail+5'd1==5'd28) ||
        (i_allocate_count>2 && tail+5'd2==5'd28) ||
        (i_allocate_count>3 && tail+5'd3==5'd28);
    uop_t uop28; rob_entry_t entry28;
    assign uop28=tail==5'd28 ? i_uops[0] : tail+5'd1==5'd28 ? i_uops[1] : tail+5'd2==5'd28 ? i_uops[2] : i_uops[3];
    assign entry28=entries[28];
    assign producers[28]={entry28.valid,entry28.done,entry28.result.value};
    ooo_rob_entry #(.SLOT(5'd28)) slot28 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate28),
        .i_retire((i_retire_count>0 && head+5'd0==5'd28) || (i_retire_count>1 && head+5'd1==5'd28) || (i_retire_count>2 && head+5'd2==5'd28) || (i_retire_count>3 && head+5'd3==5'd28)),.i_uop(uop28),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[28])
    );
    wire allocate29=(i_allocate_count>0 && tail+5'd0==5'd29) ||
        (i_allocate_count>1 && tail+5'd1==5'd29) ||
        (i_allocate_count>2 && tail+5'd2==5'd29) ||
        (i_allocate_count>3 && tail+5'd3==5'd29);
    uop_t uop29; rob_entry_t entry29;
    assign uop29=tail==5'd29 ? i_uops[0] : tail+5'd1==5'd29 ? i_uops[1] : tail+5'd2==5'd29 ? i_uops[2] : i_uops[3];
    assign entry29=entries[29];
    assign producers[29]={entry29.valid,entry29.done,entry29.result.value};
    ooo_rob_entry #(.SLOT(5'd29)) slot29 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate29),
        .i_retire((i_retire_count>0 && head+5'd0==5'd29) || (i_retire_count>1 && head+5'd1==5'd29) || (i_retire_count>2 && head+5'd2==5'd29) || (i_retire_count>3 && head+5'd3==5'd29)),.i_uop(uop29),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[29])
    );
    wire allocate30=(i_allocate_count>0 && tail+5'd0==5'd30) ||
        (i_allocate_count>1 && tail+5'd1==5'd30) ||
        (i_allocate_count>2 && tail+5'd2==5'd30) ||
        (i_allocate_count>3 && tail+5'd3==5'd30);
    uop_t uop30; rob_entry_t entry30;
    assign uop30=tail==5'd30 ? i_uops[0] : tail+5'd1==5'd30 ? i_uops[1] : tail+5'd2==5'd30 ? i_uops[2] : i_uops[3];
    assign entry30=entries[30];
    assign producers[30]={entry30.valid,entry30.done,entry30.result.value};
    ooo_rob_entry #(.SLOT(5'd30)) slot30 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate30),
        .i_retire((i_retire_count>0 && head+5'd0==5'd30) || (i_retire_count>1 && head+5'd1==5'd30) || (i_retire_count>2 && head+5'd2==5'd30) || (i_retire_count>3 && head+5'd3==5'd30)),.i_uop(uop30),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[30])
    );
    wire allocate31=(i_allocate_count>0 && tail+5'd0==5'd31) ||
        (i_allocate_count>1 && tail+5'd1==5'd31) ||
        (i_allocate_count>2 && tail+5'd2==5'd31) ||
        (i_allocate_count>3 && tail+5'd3==5'd31);
    uop_t uop31; rob_entry_t entry31;
    assign uop31=tail==5'd31 ? i_uops[0] : tail+5'd1==5'd31 ? i_uops[1] : tail+5'd2==5'd31 ? i_uops[2] : i_uops[3];
    assign entry31=entries[31];
    assign producers[31]={entry31.valid,entry31.done,entry31.result.value};
    ooo_rob_entry #(.SLOT(5'd31)) slot31 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate31),
        .i_retire((i_retire_count>0 && head+5'd0==5'd31) || (i_retire_count>1 && head+5'd1==5'd31) || (i_retire_count>2 && head+5'd2==5'd31) || (i_retire_count>3 && head+5'd3==5'd31)),.i_uop(uop31),.i_wakeups(i_wakeups),.i_results(i_results),.o_entry(entries[31])
    );
endmodule
`default_nettype wire
