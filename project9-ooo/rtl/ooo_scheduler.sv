`default_nettype none
import ooo_types::*;
// Slot 0 accepts ordered memory or general execution; slots 1..3 select
// distinct ready non-memory instructions. All four use balanced age selection.
module ooo_scheduler #(parameter WIDE_EN=1, BACKEND_WIDTH=4) (
    input wire i_clk, i_rst, i_flush, i_enable, i_memory_busy,
    input wire [2:0] i_allocate_count, i_retire_count,
    input wire [3:0][$bits(issue_t)-1:0] i_entries,
    input tag_t i_head_tag,
    input wire [4:0][$bits(wakeup_t)-1:0] i_wakeups,
    output wire [3:0] o_valid,
    output wire [3:0][$bits(issue_t)-1:0] o_issues,
    output wire [31:0] o_ready, o_occupied
);
    localparam WIDTH=WIDE_EN ? BACKEND_WIDTH : 1;
    wire [$bits(issue_t)-1:0] entries[0:31];
    wire [3:0][4:0] selected;
    wire [3:0] found;
    wire [31:0] ready, nonmemory, candidates1,candidates2,candidates3;
    issue_t incoming0,incoming1,incoming2,incoming3;
    assign incoming0=i_entries[0]; assign incoming1=i_entries[1];
    assign incoming2=i_entries[2]; assign incoming3=i_entries[3];
    issue_t entry0,allocated0;
    wire mem0,allocate0;
    wire [4:0] age0=5'd0-i_head_tag;
    assign entry0=entries[0];
    assign mem0=entry0.uop.mem_ren || entry0.uop.mem_wen;
    assign ready[0]=o_occupied[0] && entry0.src1.ready && entry0.src2.ready &&
        (!mem0 || (!i_memory_busy && age0<={2'b0,i_retire_count}));
    assign nonmemory[0]=ready[0] && !mem0;
    assign candidates1[0]=nonmemory[0] && selected[0]!=5'd0;
    assign candidates2[0]=candidates1[0] && selected[1]!=5'd0;
    assign candidates3[0]=candidates2[0] && selected[2]!=5'd0;
    assign allocate0=(i_allocate_count>0 && incoming0.tag==5'd0) ||
        (i_allocate_count>1 && incoming1.tag==5'd0) ||
        (i_allocate_count>2 && incoming2.tag==5'd0) ||
        (i_allocate_count>3 && incoming3.tag==5'd0);
    assign allocated0=incoming0.tag==5'd0 ? i_entries[0] : incoming1.tag==5'd0 ? i_entries[1] :
        incoming2.tag==5'd0 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station0 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate0),
        .i_issue((o_valid[0] && selected[0]==5'd0) || (o_valid[1] && selected[1]==5'd0) ||
                 (o_valid[2] && selected[2]==5'd0) || (o_valid[3] && selected[3]==5'd0)),
        .i_entry(allocated0),.i_wakeups(i_wakeups),.o_valid(o_occupied[0]),.o_entry(entries[0])
    );
    issue_t entry1,allocated1;
    wire mem1,allocate1;
    wire [4:0] age1=5'd1-i_head_tag;
    assign entry1=entries[1];
    assign mem1=entry1.uop.mem_ren || entry1.uop.mem_wen;
    assign ready[1]=o_occupied[1] && entry1.src1.ready && entry1.src2.ready &&
        (!mem1 || (!i_memory_busy && age1<={2'b0,i_retire_count}));
    assign nonmemory[1]=ready[1] && !mem1;
    assign candidates1[1]=nonmemory[1] && selected[0]!=5'd1;
    assign candidates2[1]=candidates1[1] && selected[1]!=5'd1;
    assign candidates3[1]=candidates2[1] && selected[2]!=5'd1;
    assign allocate1=(i_allocate_count>0 && incoming0.tag==5'd1) ||
        (i_allocate_count>1 && incoming1.tag==5'd1) ||
        (i_allocate_count>2 && incoming2.tag==5'd1) ||
        (i_allocate_count>3 && incoming3.tag==5'd1);
    assign allocated1=incoming0.tag==5'd1 ? i_entries[0] : incoming1.tag==5'd1 ? i_entries[1] :
        incoming2.tag==5'd1 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station1 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate1),
        .i_issue((o_valid[0] && selected[0]==5'd1) || (o_valid[1] && selected[1]==5'd1) ||
                 (o_valid[2] && selected[2]==5'd1) || (o_valid[3] && selected[3]==5'd1)),
        .i_entry(allocated1),.i_wakeups(i_wakeups),.o_valid(o_occupied[1]),.o_entry(entries[1])
    );
    issue_t entry2,allocated2;
    wire mem2,allocate2;
    wire [4:0] age2=5'd2-i_head_tag;
    assign entry2=entries[2];
    assign mem2=entry2.uop.mem_ren || entry2.uop.mem_wen;
    assign ready[2]=o_occupied[2] && entry2.src1.ready && entry2.src2.ready &&
        (!mem2 || (!i_memory_busy && age2<={2'b0,i_retire_count}));
    assign nonmemory[2]=ready[2] && !mem2;
    assign candidates1[2]=nonmemory[2] && selected[0]!=5'd2;
    assign candidates2[2]=candidates1[2] && selected[1]!=5'd2;
    assign candidates3[2]=candidates2[2] && selected[2]!=5'd2;
    assign allocate2=(i_allocate_count>0 && incoming0.tag==5'd2) ||
        (i_allocate_count>1 && incoming1.tag==5'd2) ||
        (i_allocate_count>2 && incoming2.tag==5'd2) ||
        (i_allocate_count>3 && incoming3.tag==5'd2);
    assign allocated2=incoming0.tag==5'd2 ? i_entries[0] : incoming1.tag==5'd2 ? i_entries[1] :
        incoming2.tag==5'd2 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station2 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate2),
        .i_issue((o_valid[0] && selected[0]==5'd2) || (o_valid[1] && selected[1]==5'd2) ||
                 (o_valid[2] && selected[2]==5'd2) || (o_valid[3] && selected[3]==5'd2)),
        .i_entry(allocated2),.i_wakeups(i_wakeups),.o_valid(o_occupied[2]),.o_entry(entries[2])
    );
    issue_t entry3,allocated3;
    wire mem3,allocate3;
    wire [4:0] age3=5'd3-i_head_tag;
    assign entry3=entries[3];
    assign mem3=entry3.uop.mem_ren || entry3.uop.mem_wen;
    assign ready[3]=o_occupied[3] && entry3.src1.ready && entry3.src2.ready &&
        (!mem3 || (!i_memory_busy && age3<={2'b0,i_retire_count}));
    assign nonmemory[3]=ready[3] && !mem3;
    assign candidates1[3]=nonmemory[3] && selected[0]!=5'd3;
    assign candidates2[3]=candidates1[3] && selected[1]!=5'd3;
    assign candidates3[3]=candidates2[3] && selected[2]!=5'd3;
    assign allocate3=(i_allocate_count>0 && incoming0.tag==5'd3) ||
        (i_allocate_count>1 && incoming1.tag==5'd3) ||
        (i_allocate_count>2 && incoming2.tag==5'd3) ||
        (i_allocate_count>3 && incoming3.tag==5'd3);
    assign allocated3=incoming0.tag==5'd3 ? i_entries[0] : incoming1.tag==5'd3 ? i_entries[1] :
        incoming2.tag==5'd3 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station3 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate3),
        .i_issue((o_valid[0] && selected[0]==5'd3) || (o_valid[1] && selected[1]==5'd3) ||
                 (o_valid[2] && selected[2]==5'd3) || (o_valid[3] && selected[3]==5'd3)),
        .i_entry(allocated3),.i_wakeups(i_wakeups),.o_valid(o_occupied[3]),.o_entry(entries[3])
    );
    issue_t entry4,allocated4;
    wire mem4,allocate4;
    wire [4:0] age4=5'd4-i_head_tag;
    assign entry4=entries[4];
    assign mem4=entry4.uop.mem_ren || entry4.uop.mem_wen;
    assign ready[4]=o_occupied[4] && entry4.src1.ready && entry4.src2.ready &&
        (!mem4 || (!i_memory_busy && age4<={2'b0,i_retire_count}));
    assign nonmemory[4]=ready[4] && !mem4;
    assign candidates1[4]=nonmemory[4] && selected[0]!=5'd4;
    assign candidates2[4]=candidates1[4] && selected[1]!=5'd4;
    assign candidates3[4]=candidates2[4] && selected[2]!=5'd4;
    assign allocate4=(i_allocate_count>0 && incoming0.tag==5'd4) ||
        (i_allocate_count>1 && incoming1.tag==5'd4) ||
        (i_allocate_count>2 && incoming2.tag==5'd4) ||
        (i_allocate_count>3 && incoming3.tag==5'd4);
    assign allocated4=incoming0.tag==5'd4 ? i_entries[0] : incoming1.tag==5'd4 ? i_entries[1] :
        incoming2.tag==5'd4 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station4 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate4),
        .i_issue((o_valid[0] && selected[0]==5'd4) || (o_valid[1] && selected[1]==5'd4) ||
                 (o_valid[2] && selected[2]==5'd4) || (o_valid[3] && selected[3]==5'd4)),
        .i_entry(allocated4),.i_wakeups(i_wakeups),.o_valid(o_occupied[4]),.o_entry(entries[4])
    );
    issue_t entry5,allocated5;
    wire mem5,allocate5;
    wire [4:0] age5=5'd5-i_head_tag;
    assign entry5=entries[5];
    assign mem5=entry5.uop.mem_ren || entry5.uop.mem_wen;
    assign ready[5]=o_occupied[5] && entry5.src1.ready && entry5.src2.ready &&
        (!mem5 || (!i_memory_busy && age5<={2'b0,i_retire_count}));
    assign nonmemory[5]=ready[5] && !mem5;
    assign candidates1[5]=nonmemory[5] && selected[0]!=5'd5;
    assign candidates2[5]=candidates1[5] && selected[1]!=5'd5;
    assign candidates3[5]=candidates2[5] && selected[2]!=5'd5;
    assign allocate5=(i_allocate_count>0 && incoming0.tag==5'd5) ||
        (i_allocate_count>1 && incoming1.tag==5'd5) ||
        (i_allocate_count>2 && incoming2.tag==5'd5) ||
        (i_allocate_count>3 && incoming3.tag==5'd5);
    assign allocated5=incoming0.tag==5'd5 ? i_entries[0] : incoming1.tag==5'd5 ? i_entries[1] :
        incoming2.tag==5'd5 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station5 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate5),
        .i_issue((o_valid[0] && selected[0]==5'd5) || (o_valid[1] && selected[1]==5'd5) ||
                 (o_valid[2] && selected[2]==5'd5) || (o_valid[3] && selected[3]==5'd5)),
        .i_entry(allocated5),.i_wakeups(i_wakeups),.o_valid(o_occupied[5]),.o_entry(entries[5])
    );
    issue_t entry6,allocated6;
    wire mem6,allocate6;
    wire [4:0] age6=5'd6-i_head_tag;
    assign entry6=entries[6];
    assign mem6=entry6.uop.mem_ren || entry6.uop.mem_wen;
    assign ready[6]=o_occupied[6] && entry6.src1.ready && entry6.src2.ready &&
        (!mem6 || (!i_memory_busy && age6<={2'b0,i_retire_count}));
    assign nonmemory[6]=ready[6] && !mem6;
    assign candidates1[6]=nonmemory[6] && selected[0]!=5'd6;
    assign candidates2[6]=candidates1[6] && selected[1]!=5'd6;
    assign candidates3[6]=candidates2[6] && selected[2]!=5'd6;
    assign allocate6=(i_allocate_count>0 && incoming0.tag==5'd6) ||
        (i_allocate_count>1 && incoming1.tag==5'd6) ||
        (i_allocate_count>2 && incoming2.tag==5'd6) ||
        (i_allocate_count>3 && incoming3.tag==5'd6);
    assign allocated6=incoming0.tag==5'd6 ? i_entries[0] : incoming1.tag==5'd6 ? i_entries[1] :
        incoming2.tag==5'd6 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station6 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate6),
        .i_issue((o_valid[0] && selected[0]==5'd6) || (o_valid[1] && selected[1]==5'd6) ||
                 (o_valid[2] && selected[2]==5'd6) || (o_valid[3] && selected[3]==5'd6)),
        .i_entry(allocated6),.i_wakeups(i_wakeups),.o_valid(o_occupied[6]),.o_entry(entries[6])
    );
    issue_t entry7,allocated7;
    wire mem7,allocate7;
    wire [4:0] age7=5'd7-i_head_tag;
    assign entry7=entries[7];
    assign mem7=entry7.uop.mem_ren || entry7.uop.mem_wen;
    assign ready[7]=o_occupied[7] && entry7.src1.ready && entry7.src2.ready &&
        (!mem7 || (!i_memory_busy && age7<={2'b0,i_retire_count}));
    assign nonmemory[7]=ready[7] && !mem7;
    assign candidates1[7]=nonmemory[7] && selected[0]!=5'd7;
    assign candidates2[7]=candidates1[7] && selected[1]!=5'd7;
    assign candidates3[7]=candidates2[7] && selected[2]!=5'd7;
    assign allocate7=(i_allocate_count>0 && incoming0.tag==5'd7) ||
        (i_allocate_count>1 && incoming1.tag==5'd7) ||
        (i_allocate_count>2 && incoming2.tag==5'd7) ||
        (i_allocate_count>3 && incoming3.tag==5'd7);
    assign allocated7=incoming0.tag==5'd7 ? i_entries[0] : incoming1.tag==5'd7 ? i_entries[1] :
        incoming2.tag==5'd7 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station7 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate7),
        .i_issue((o_valid[0] && selected[0]==5'd7) || (o_valid[1] && selected[1]==5'd7) ||
                 (o_valid[2] && selected[2]==5'd7) || (o_valid[3] && selected[3]==5'd7)),
        .i_entry(allocated7),.i_wakeups(i_wakeups),.o_valid(o_occupied[7]),.o_entry(entries[7])
    );
    issue_t entry8,allocated8;
    wire mem8,allocate8;
    wire [4:0] age8=5'd8-i_head_tag;
    assign entry8=entries[8];
    assign mem8=entry8.uop.mem_ren || entry8.uop.mem_wen;
    assign ready[8]=o_occupied[8] && entry8.src1.ready && entry8.src2.ready &&
        (!mem8 || (!i_memory_busy && age8<={2'b0,i_retire_count}));
    assign nonmemory[8]=ready[8] && !mem8;
    assign candidates1[8]=nonmemory[8] && selected[0]!=5'd8;
    assign candidates2[8]=candidates1[8] && selected[1]!=5'd8;
    assign candidates3[8]=candidates2[8] && selected[2]!=5'd8;
    assign allocate8=(i_allocate_count>0 && incoming0.tag==5'd8) ||
        (i_allocate_count>1 && incoming1.tag==5'd8) ||
        (i_allocate_count>2 && incoming2.tag==5'd8) ||
        (i_allocate_count>3 && incoming3.tag==5'd8);
    assign allocated8=incoming0.tag==5'd8 ? i_entries[0] : incoming1.tag==5'd8 ? i_entries[1] :
        incoming2.tag==5'd8 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station8 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate8),
        .i_issue((o_valid[0] && selected[0]==5'd8) || (o_valid[1] && selected[1]==5'd8) ||
                 (o_valid[2] && selected[2]==5'd8) || (o_valid[3] && selected[3]==5'd8)),
        .i_entry(allocated8),.i_wakeups(i_wakeups),.o_valid(o_occupied[8]),.o_entry(entries[8])
    );
    issue_t entry9,allocated9;
    wire mem9,allocate9;
    wire [4:0] age9=5'd9-i_head_tag;
    assign entry9=entries[9];
    assign mem9=entry9.uop.mem_ren || entry9.uop.mem_wen;
    assign ready[9]=o_occupied[9] && entry9.src1.ready && entry9.src2.ready &&
        (!mem9 || (!i_memory_busy && age9<={2'b0,i_retire_count}));
    assign nonmemory[9]=ready[9] && !mem9;
    assign candidates1[9]=nonmemory[9] && selected[0]!=5'd9;
    assign candidates2[9]=candidates1[9] && selected[1]!=5'd9;
    assign candidates3[9]=candidates2[9] && selected[2]!=5'd9;
    assign allocate9=(i_allocate_count>0 && incoming0.tag==5'd9) ||
        (i_allocate_count>1 && incoming1.tag==5'd9) ||
        (i_allocate_count>2 && incoming2.tag==5'd9) ||
        (i_allocate_count>3 && incoming3.tag==5'd9);
    assign allocated9=incoming0.tag==5'd9 ? i_entries[0] : incoming1.tag==5'd9 ? i_entries[1] :
        incoming2.tag==5'd9 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station9 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate9),
        .i_issue((o_valid[0] && selected[0]==5'd9) || (o_valid[1] && selected[1]==5'd9) ||
                 (o_valid[2] && selected[2]==5'd9) || (o_valid[3] && selected[3]==5'd9)),
        .i_entry(allocated9),.i_wakeups(i_wakeups),.o_valid(o_occupied[9]),.o_entry(entries[9])
    );
    issue_t entry10,allocated10;
    wire mem10,allocate10;
    wire [4:0] age10=5'd10-i_head_tag;
    assign entry10=entries[10];
    assign mem10=entry10.uop.mem_ren || entry10.uop.mem_wen;
    assign ready[10]=o_occupied[10] && entry10.src1.ready && entry10.src2.ready &&
        (!mem10 || (!i_memory_busy && age10<={2'b0,i_retire_count}));
    assign nonmemory[10]=ready[10] && !mem10;
    assign candidates1[10]=nonmemory[10] && selected[0]!=5'd10;
    assign candidates2[10]=candidates1[10] && selected[1]!=5'd10;
    assign candidates3[10]=candidates2[10] && selected[2]!=5'd10;
    assign allocate10=(i_allocate_count>0 && incoming0.tag==5'd10) ||
        (i_allocate_count>1 && incoming1.tag==5'd10) ||
        (i_allocate_count>2 && incoming2.tag==5'd10) ||
        (i_allocate_count>3 && incoming3.tag==5'd10);
    assign allocated10=incoming0.tag==5'd10 ? i_entries[0] : incoming1.tag==5'd10 ? i_entries[1] :
        incoming2.tag==5'd10 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station10 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate10),
        .i_issue((o_valid[0] && selected[0]==5'd10) || (o_valid[1] && selected[1]==5'd10) ||
                 (o_valid[2] && selected[2]==5'd10) || (o_valid[3] && selected[3]==5'd10)),
        .i_entry(allocated10),.i_wakeups(i_wakeups),.o_valid(o_occupied[10]),.o_entry(entries[10])
    );
    issue_t entry11,allocated11;
    wire mem11,allocate11;
    wire [4:0] age11=5'd11-i_head_tag;
    assign entry11=entries[11];
    assign mem11=entry11.uop.mem_ren || entry11.uop.mem_wen;
    assign ready[11]=o_occupied[11] && entry11.src1.ready && entry11.src2.ready &&
        (!mem11 || (!i_memory_busy && age11<={2'b0,i_retire_count}));
    assign nonmemory[11]=ready[11] && !mem11;
    assign candidates1[11]=nonmemory[11] && selected[0]!=5'd11;
    assign candidates2[11]=candidates1[11] && selected[1]!=5'd11;
    assign candidates3[11]=candidates2[11] && selected[2]!=5'd11;
    assign allocate11=(i_allocate_count>0 && incoming0.tag==5'd11) ||
        (i_allocate_count>1 && incoming1.tag==5'd11) ||
        (i_allocate_count>2 && incoming2.tag==5'd11) ||
        (i_allocate_count>3 && incoming3.tag==5'd11);
    assign allocated11=incoming0.tag==5'd11 ? i_entries[0] : incoming1.tag==5'd11 ? i_entries[1] :
        incoming2.tag==5'd11 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station11 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate11),
        .i_issue((o_valid[0] && selected[0]==5'd11) || (o_valid[1] && selected[1]==5'd11) ||
                 (o_valid[2] && selected[2]==5'd11) || (o_valid[3] && selected[3]==5'd11)),
        .i_entry(allocated11),.i_wakeups(i_wakeups),.o_valid(o_occupied[11]),.o_entry(entries[11])
    );
    issue_t entry12,allocated12;
    wire mem12,allocate12;
    wire [4:0] age12=5'd12-i_head_tag;
    assign entry12=entries[12];
    assign mem12=entry12.uop.mem_ren || entry12.uop.mem_wen;
    assign ready[12]=o_occupied[12] && entry12.src1.ready && entry12.src2.ready &&
        (!mem12 || (!i_memory_busy && age12<={2'b0,i_retire_count}));
    assign nonmemory[12]=ready[12] && !mem12;
    assign candidates1[12]=nonmemory[12] && selected[0]!=5'd12;
    assign candidates2[12]=candidates1[12] && selected[1]!=5'd12;
    assign candidates3[12]=candidates2[12] && selected[2]!=5'd12;
    assign allocate12=(i_allocate_count>0 && incoming0.tag==5'd12) ||
        (i_allocate_count>1 && incoming1.tag==5'd12) ||
        (i_allocate_count>2 && incoming2.tag==5'd12) ||
        (i_allocate_count>3 && incoming3.tag==5'd12);
    assign allocated12=incoming0.tag==5'd12 ? i_entries[0] : incoming1.tag==5'd12 ? i_entries[1] :
        incoming2.tag==5'd12 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station12 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate12),
        .i_issue((o_valid[0] && selected[0]==5'd12) || (o_valid[1] && selected[1]==5'd12) ||
                 (o_valid[2] && selected[2]==5'd12) || (o_valid[3] && selected[3]==5'd12)),
        .i_entry(allocated12),.i_wakeups(i_wakeups),.o_valid(o_occupied[12]),.o_entry(entries[12])
    );
    issue_t entry13,allocated13;
    wire mem13,allocate13;
    wire [4:0] age13=5'd13-i_head_tag;
    assign entry13=entries[13];
    assign mem13=entry13.uop.mem_ren || entry13.uop.mem_wen;
    assign ready[13]=o_occupied[13] && entry13.src1.ready && entry13.src2.ready &&
        (!mem13 || (!i_memory_busy && age13<={2'b0,i_retire_count}));
    assign nonmemory[13]=ready[13] && !mem13;
    assign candidates1[13]=nonmemory[13] && selected[0]!=5'd13;
    assign candidates2[13]=candidates1[13] && selected[1]!=5'd13;
    assign candidates3[13]=candidates2[13] && selected[2]!=5'd13;
    assign allocate13=(i_allocate_count>0 && incoming0.tag==5'd13) ||
        (i_allocate_count>1 && incoming1.tag==5'd13) ||
        (i_allocate_count>2 && incoming2.tag==5'd13) ||
        (i_allocate_count>3 && incoming3.tag==5'd13);
    assign allocated13=incoming0.tag==5'd13 ? i_entries[0] : incoming1.tag==5'd13 ? i_entries[1] :
        incoming2.tag==5'd13 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station13 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate13),
        .i_issue((o_valid[0] && selected[0]==5'd13) || (o_valid[1] && selected[1]==5'd13) ||
                 (o_valid[2] && selected[2]==5'd13) || (o_valid[3] && selected[3]==5'd13)),
        .i_entry(allocated13),.i_wakeups(i_wakeups),.o_valid(o_occupied[13]),.o_entry(entries[13])
    );
    issue_t entry14,allocated14;
    wire mem14,allocate14;
    wire [4:0] age14=5'd14-i_head_tag;
    assign entry14=entries[14];
    assign mem14=entry14.uop.mem_ren || entry14.uop.mem_wen;
    assign ready[14]=o_occupied[14] && entry14.src1.ready && entry14.src2.ready &&
        (!mem14 || (!i_memory_busy && age14<={2'b0,i_retire_count}));
    assign nonmemory[14]=ready[14] && !mem14;
    assign candidates1[14]=nonmemory[14] && selected[0]!=5'd14;
    assign candidates2[14]=candidates1[14] && selected[1]!=5'd14;
    assign candidates3[14]=candidates2[14] && selected[2]!=5'd14;
    assign allocate14=(i_allocate_count>0 && incoming0.tag==5'd14) ||
        (i_allocate_count>1 && incoming1.tag==5'd14) ||
        (i_allocate_count>2 && incoming2.tag==5'd14) ||
        (i_allocate_count>3 && incoming3.tag==5'd14);
    assign allocated14=incoming0.tag==5'd14 ? i_entries[0] : incoming1.tag==5'd14 ? i_entries[1] :
        incoming2.tag==5'd14 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station14 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate14),
        .i_issue((o_valid[0] && selected[0]==5'd14) || (o_valid[1] && selected[1]==5'd14) ||
                 (o_valid[2] && selected[2]==5'd14) || (o_valid[3] && selected[3]==5'd14)),
        .i_entry(allocated14),.i_wakeups(i_wakeups),.o_valid(o_occupied[14]),.o_entry(entries[14])
    );
    issue_t entry15,allocated15;
    wire mem15,allocate15;
    wire [4:0] age15=5'd15-i_head_tag;
    assign entry15=entries[15];
    assign mem15=entry15.uop.mem_ren || entry15.uop.mem_wen;
    assign ready[15]=o_occupied[15] && entry15.src1.ready && entry15.src2.ready &&
        (!mem15 || (!i_memory_busy && age15<={2'b0,i_retire_count}));
    assign nonmemory[15]=ready[15] && !mem15;
    assign candidates1[15]=nonmemory[15] && selected[0]!=5'd15;
    assign candidates2[15]=candidates1[15] && selected[1]!=5'd15;
    assign candidates3[15]=candidates2[15] && selected[2]!=5'd15;
    assign allocate15=(i_allocate_count>0 && incoming0.tag==5'd15) ||
        (i_allocate_count>1 && incoming1.tag==5'd15) ||
        (i_allocate_count>2 && incoming2.tag==5'd15) ||
        (i_allocate_count>3 && incoming3.tag==5'd15);
    assign allocated15=incoming0.tag==5'd15 ? i_entries[0] : incoming1.tag==5'd15 ? i_entries[1] :
        incoming2.tag==5'd15 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station15 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate15),
        .i_issue((o_valid[0] && selected[0]==5'd15) || (o_valid[1] && selected[1]==5'd15) ||
                 (o_valid[2] && selected[2]==5'd15) || (o_valid[3] && selected[3]==5'd15)),
        .i_entry(allocated15),.i_wakeups(i_wakeups),.o_valid(o_occupied[15]),.o_entry(entries[15])
    );
    issue_t entry16,allocated16;
    wire mem16,allocate16;
    wire [4:0] age16=5'd16-i_head_tag;
    assign entry16=entries[16];
    assign mem16=entry16.uop.mem_ren || entry16.uop.mem_wen;
    assign ready[16]=o_occupied[16] && entry16.src1.ready && entry16.src2.ready &&
        (!mem16 || (!i_memory_busy && age16<={2'b0,i_retire_count}));
    assign nonmemory[16]=ready[16] && !mem16;
    assign candidates1[16]=nonmemory[16] && selected[0]!=5'd16;
    assign candidates2[16]=candidates1[16] && selected[1]!=5'd16;
    assign candidates3[16]=candidates2[16] && selected[2]!=5'd16;
    assign allocate16=(i_allocate_count>0 && incoming0.tag==5'd16) ||
        (i_allocate_count>1 && incoming1.tag==5'd16) ||
        (i_allocate_count>2 && incoming2.tag==5'd16) ||
        (i_allocate_count>3 && incoming3.tag==5'd16);
    assign allocated16=incoming0.tag==5'd16 ? i_entries[0] : incoming1.tag==5'd16 ? i_entries[1] :
        incoming2.tag==5'd16 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station16 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate16),
        .i_issue((o_valid[0] && selected[0]==5'd16) || (o_valid[1] && selected[1]==5'd16) ||
                 (o_valid[2] && selected[2]==5'd16) || (o_valid[3] && selected[3]==5'd16)),
        .i_entry(allocated16),.i_wakeups(i_wakeups),.o_valid(o_occupied[16]),.o_entry(entries[16])
    );
    issue_t entry17,allocated17;
    wire mem17,allocate17;
    wire [4:0] age17=5'd17-i_head_tag;
    assign entry17=entries[17];
    assign mem17=entry17.uop.mem_ren || entry17.uop.mem_wen;
    assign ready[17]=o_occupied[17] && entry17.src1.ready && entry17.src2.ready &&
        (!mem17 || (!i_memory_busy && age17<={2'b0,i_retire_count}));
    assign nonmemory[17]=ready[17] && !mem17;
    assign candidates1[17]=nonmemory[17] && selected[0]!=5'd17;
    assign candidates2[17]=candidates1[17] && selected[1]!=5'd17;
    assign candidates3[17]=candidates2[17] && selected[2]!=5'd17;
    assign allocate17=(i_allocate_count>0 && incoming0.tag==5'd17) ||
        (i_allocate_count>1 && incoming1.tag==5'd17) ||
        (i_allocate_count>2 && incoming2.tag==5'd17) ||
        (i_allocate_count>3 && incoming3.tag==5'd17);
    assign allocated17=incoming0.tag==5'd17 ? i_entries[0] : incoming1.tag==5'd17 ? i_entries[1] :
        incoming2.tag==5'd17 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station17 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate17),
        .i_issue((o_valid[0] && selected[0]==5'd17) || (o_valid[1] && selected[1]==5'd17) ||
                 (o_valid[2] && selected[2]==5'd17) || (o_valid[3] && selected[3]==5'd17)),
        .i_entry(allocated17),.i_wakeups(i_wakeups),.o_valid(o_occupied[17]),.o_entry(entries[17])
    );
    issue_t entry18,allocated18;
    wire mem18,allocate18;
    wire [4:0] age18=5'd18-i_head_tag;
    assign entry18=entries[18];
    assign mem18=entry18.uop.mem_ren || entry18.uop.mem_wen;
    assign ready[18]=o_occupied[18] && entry18.src1.ready && entry18.src2.ready &&
        (!mem18 || (!i_memory_busy && age18<={2'b0,i_retire_count}));
    assign nonmemory[18]=ready[18] && !mem18;
    assign candidates1[18]=nonmemory[18] && selected[0]!=5'd18;
    assign candidates2[18]=candidates1[18] && selected[1]!=5'd18;
    assign candidates3[18]=candidates2[18] && selected[2]!=5'd18;
    assign allocate18=(i_allocate_count>0 && incoming0.tag==5'd18) ||
        (i_allocate_count>1 && incoming1.tag==5'd18) ||
        (i_allocate_count>2 && incoming2.tag==5'd18) ||
        (i_allocate_count>3 && incoming3.tag==5'd18);
    assign allocated18=incoming0.tag==5'd18 ? i_entries[0] : incoming1.tag==5'd18 ? i_entries[1] :
        incoming2.tag==5'd18 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station18 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate18),
        .i_issue((o_valid[0] && selected[0]==5'd18) || (o_valid[1] && selected[1]==5'd18) ||
                 (o_valid[2] && selected[2]==5'd18) || (o_valid[3] && selected[3]==5'd18)),
        .i_entry(allocated18),.i_wakeups(i_wakeups),.o_valid(o_occupied[18]),.o_entry(entries[18])
    );
    issue_t entry19,allocated19;
    wire mem19,allocate19;
    wire [4:0] age19=5'd19-i_head_tag;
    assign entry19=entries[19];
    assign mem19=entry19.uop.mem_ren || entry19.uop.mem_wen;
    assign ready[19]=o_occupied[19] && entry19.src1.ready && entry19.src2.ready &&
        (!mem19 || (!i_memory_busy && age19<={2'b0,i_retire_count}));
    assign nonmemory[19]=ready[19] && !mem19;
    assign candidates1[19]=nonmemory[19] && selected[0]!=5'd19;
    assign candidates2[19]=candidates1[19] && selected[1]!=5'd19;
    assign candidates3[19]=candidates2[19] && selected[2]!=5'd19;
    assign allocate19=(i_allocate_count>0 && incoming0.tag==5'd19) ||
        (i_allocate_count>1 && incoming1.tag==5'd19) ||
        (i_allocate_count>2 && incoming2.tag==5'd19) ||
        (i_allocate_count>3 && incoming3.tag==5'd19);
    assign allocated19=incoming0.tag==5'd19 ? i_entries[0] : incoming1.tag==5'd19 ? i_entries[1] :
        incoming2.tag==5'd19 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station19 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate19),
        .i_issue((o_valid[0] && selected[0]==5'd19) || (o_valid[1] && selected[1]==5'd19) ||
                 (o_valid[2] && selected[2]==5'd19) || (o_valid[3] && selected[3]==5'd19)),
        .i_entry(allocated19),.i_wakeups(i_wakeups),.o_valid(o_occupied[19]),.o_entry(entries[19])
    );
    issue_t entry20,allocated20;
    wire mem20,allocate20;
    wire [4:0] age20=5'd20-i_head_tag;
    assign entry20=entries[20];
    assign mem20=entry20.uop.mem_ren || entry20.uop.mem_wen;
    assign ready[20]=o_occupied[20] && entry20.src1.ready && entry20.src2.ready &&
        (!mem20 || (!i_memory_busy && age20<={2'b0,i_retire_count}));
    assign nonmemory[20]=ready[20] && !mem20;
    assign candidates1[20]=nonmemory[20] && selected[0]!=5'd20;
    assign candidates2[20]=candidates1[20] && selected[1]!=5'd20;
    assign candidates3[20]=candidates2[20] && selected[2]!=5'd20;
    assign allocate20=(i_allocate_count>0 && incoming0.tag==5'd20) ||
        (i_allocate_count>1 && incoming1.tag==5'd20) ||
        (i_allocate_count>2 && incoming2.tag==5'd20) ||
        (i_allocate_count>3 && incoming3.tag==5'd20);
    assign allocated20=incoming0.tag==5'd20 ? i_entries[0] : incoming1.tag==5'd20 ? i_entries[1] :
        incoming2.tag==5'd20 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station20 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate20),
        .i_issue((o_valid[0] && selected[0]==5'd20) || (o_valid[1] && selected[1]==5'd20) ||
                 (o_valid[2] && selected[2]==5'd20) || (o_valid[3] && selected[3]==5'd20)),
        .i_entry(allocated20),.i_wakeups(i_wakeups),.o_valid(o_occupied[20]),.o_entry(entries[20])
    );
    issue_t entry21,allocated21;
    wire mem21,allocate21;
    wire [4:0] age21=5'd21-i_head_tag;
    assign entry21=entries[21];
    assign mem21=entry21.uop.mem_ren || entry21.uop.mem_wen;
    assign ready[21]=o_occupied[21] && entry21.src1.ready && entry21.src2.ready &&
        (!mem21 || (!i_memory_busy && age21<={2'b0,i_retire_count}));
    assign nonmemory[21]=ready[21] && !mem21;
    assign candidates1[21]=nonmemory[21] && selected[0]!=5'd21;
    assign candidates2[21]=candidates1[21] && selected[1]!=5'd21;
    assign candidates3[21]=candidates2[21] && selected[2]!=5'd21;
    assign allocate21=(i_allocate_count>0 && incoming0.tag==5'd21) ||
        (i_allocate_count>1 && incoming1.tag==5'd21) ||
        (i_allocate_count>2 && incoming2.tag==5'd21) ||
        (i_allocate_count>3 && incoming3.tag==5'd21);
    assign allocated21=incoming0.tag==5'd21 ? i_entries[0] : incoming1.tag==5'd21 ? i_entries[1] :
        incoming2.tag==5'd21 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station21 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate21),
        .i_issue((o_valid[0] && selected[0]==5'd21) || (o_valid[1] && selected[1]==5'd21) ||
                 (o_valid[2] && selected[2]==5'd21) || (o_valid[3] && selected[3]==5'd21)),
        .i_entry(allocated21),.i_wakeups(i_wakeups),.o_valid(o_occupied[21]),.o_entry(entries[21])
    );
    issue_t entry22,allocated22;
    wire mem22,allocate22;
    wire [4:0] age22=5'd22-i_head_tag;
    assign entry22=entries[22];
    assign mem22=entry22.uop.mem_ren || entry22.uop.mem_wen;
    assign ready[22]=o_occupied[22] && entry22.src1.ready && entry22.src2.ready &&
        (!mem22 || (!i_memory_busy && age22<={2'b0,i_retire_count}));
    assign nonmemory[22]=ready[22] && !mem22;
    assign candidates1[22]=nonmemory[22] && selected[0]!=5'd22;
    assign candidates2[22]=candidates1[22] && selected[1]!=5'd22;
    assign candidates3[22]=candidates2[22] && selected[2]!=5'd22;
    assign allocate22=(i_allocate_count>0 && incoming0.tag==5'd22) ||
        (i_allocate_count>1 && incoming1.tag==5'd22) ||
        (i_allocate_count>2 && incoming2.tag==5'd22) ||
        (i_allocate_count>3 && incoming3.tag==5'd22);
    assign allocated22=incoming0.tag==5'd22 ? i_entries[0] : incoming1.tag==5'd22 ? i_entries[1] :
        incoming2.tag==5'd22 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station22 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate22),
        .i_issue((o_valid[0] && selected[0]==5'd22) || (o_valid[1] && selected[1]==5'd22) ||
                 (o_valid[2] && selected[2]==5'd22) || (o_valid[3] && selected[3]==5'd22)),
        .i_entry(allocated22),.i_wakeups(i_wakeups),.o_valid(o_occupied[22]),.o_entry(entries[22])
    );
    issue_t entry23,allocated23;
    wire mem23,allocate23;
    wire [4:0] age23=5'd23-i_head_tag;
    assign entry23=entries[23];
    assign mem23=entry23.uop.mem_ren || entry23.uop.mem_wen;
    assign ready[23]=o_occupied[23] && entry23.src1.ready && entry23.src2.ready &&
        (!mem23 || (!i_memory_busy && age23<={2'b0,i_retire_count}));
    assign nonmemory[23]=ready[23] && !mem23;
    assign candidates1[23]=nonmemory[23] && selected[0]!=5'd23;
    assign candidates2[23]=candidates1[23] && selected[1]!=5'd23;
    assign candidates3[23]=candidates2[23] && selected[2]!=5'd23;
    assign allocate23=(i_allocate_count>0 && incoming0.tag==5'd23) ||
        (i_allocate_count>1 && incoming1.tag==5'd23) ||
        (i_allocate_count>2 && incoming2.tag==5'd23) ||
        (i_allocate_count>3 && incoming3.tag==5'd23);
    assign allocated23=incoming0.tag==5'd23 ? i_entries[0] : incoming1.tag==5'd23 ? i_entries[1] :
        incoming2.tag==5'd23 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station23 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate23),
        .i_issue((o_valid[0] && selected[0]==5'd23) || (o_valid[1] && selected[1]==5'd23) ||
                 (o_valid[2] && selected[2]==5'd23) || (o_valid[3] && selected[3]==5'd23)),
        .i_entry(allocated23),.i_wakeups(i_wakeups),.o_valid(o_occupied[23]),.o_entry(entries[23])
    );
    issue_t entry24,allocated24;
    wire mem24,allocate24;
    wire [4:0] age24=5'd24-i_head_tag;
    assign entry24=entries[24];
    assign mem24=entry24.uop.mem_ren || entry24.uop.mem_wen;
    assign ready[24]=o_occupied[24] && entry24.src1.ready && entry24.src2.ready &&
        (!mem24 || (!i_memory_busy && age24<={2'b0,i_retire_count}));
    assign nonmemory[24]=ready[24] && !mem24;
    assign candidates1[24]=nonmemory[24] && selected[0]!=5'd24;
    assign candidates2[24]=candidates1[24] && selected[1]!=5'd24;
    assign candidates3[24]=candidates2[24] && selected[2]!=5'd24;
    assign allocate24=(i_allocate_count>0 && incoming0.tag==5'd24) ||
        (i_allocate_count>1 && incoming1.tag==5'd24) ||
        (i_allocate_count>2 && incoming2.tag==5'd24) ||
        (i_allocate_count>3 && incoming3.tag==5'd24);
    assign allocated24=incoming0.tag==5'd24 ? i_entries[0] : incoming1.tag==5'd24 ? i_entries[1] :
        incoming2.tag==5'd24 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station24 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate24),
        .i_issue((o_valid[0] && selected[0]==5'd24) || (o_valid[1] && selected[1]==5'd24) ||
                 (o_valid[2] && selected[2]==5'd24) || (o_valid[3] && selected[3]==5'd24)),
        .i_entry(allocated24),.i_wakeups(i_wakeups),.o_valid(o_occupied[24]),.o_entry(entries[24])
    );
    issue_t entry25,allocated25;
    wire mem25,allocate25;
    wire [4:0] age25=5'd25-i_head_tag;
    assign entry25=entries[25];
    assign mem25=entry25.uop.mem_ren || entry25.uop.mem_wen;
    assign ready[25]=o_occupied[25] && entry25.src1.ready && entry25.src2.ready &&
        (!mem25 || (!i_memory_busy && age25<={2'b0,i_retire_count}));
    assign nonmemory[25]=ready[25] && !mem25;
    assign candidates1[25]=nonmemory[25] && selected[0]!=5'd25;
    assign candidates2[25]=candidates1[25] && selected[1]!=5'd25;
    assign candidates3[25]=candidates2[25] && selected[2]!=5'd25;
    assign allocate25=(i_allocate_count>0 && incoming0.tag==5'd25) ||
        (i_allocate_count>1 && incoming1.tag==5'd25) ||
        (i_allocate_count>2 && incoming2.tag==5'd25) ||
        (i_allocate_count>3 && incoming3.tag==5'd25);
    assign allocated25=incoming0.tag==5'd25 ? i_entries[0] : incoming1.tag==5'd25 ? i_entries[1] :
        incoming2.tag==5'd25 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station25 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate25),
        .i_issue((o_valid[0] && selected[0]==5'd25) || (o_valid[1] && selected[1]==5'd25) ||
                 (o_valid[2] && selected[2]==5'd25) || (o_valid[3] && selected[3]==5'd25)),
        .i_entry(allocated25),.i_wakeups(i_wakeups),.o_valid(o_occupied[25]),.o_entry(entries[25])
    );
    issue_t entry26,allocated26;
    wire mem26,allocate26;
    wire [4:0] age26=5'd26-i_head_tag;
    assign entry26=entries[26];
    assign mem26=entry26.uop.mem_ren || entry26.uop.mem_wen;
    assign ready[26]=o_occupied[26] && entry26.src1.ready && entry26.src2.ready &&
        (!mem26 || (!i_memory_busy && age26<={2'b0,i_retire_count}));
    assign nonmemory[26]=ready[26] && !mem26;
    assign candidates1[26]=nonmemory[26] && selected[0]!=5'd26;
    assign candidates2[26]=candidates1[26] && selected[1]!=5'd26;
    assign candidates3[26]=candidates2[26] && selected[2]!=5'd26;
    assign allocate26=(i_allocate_count>0 && incoming0.tag==5'd26) ||
        (i_allocate_count>1 && incoming1.tag==5'd26) ||
        (i_allocate_count>2 && incoming2.tag==5'd26) ||
        (i_allocate_count>3 && incoming3.tag==5'd26);
    assign allocated26=incoming0.tag==5'd26 ? i_entries[0] : incoming1.tag==5'd26 ? i_entries[1] :
        incoming2.tag==5'd26 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station26 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate26),
        .i_issue((o_valid[0] && selected[0]==5'd26) || (o_valid[1] && selected[1]==5'd26) ||
                 (o_valid[2] && selected[2]==5'd26) || (o_valid[3] && selected[3]==5'd26)),
        .i_entry(allocated26),.i_wakeups(i_wakeups),.o_valid(o_occupied[26]),.o_entry(entries[26])
    );
    issue_t entry27,allocated27;
    wire mem27,allocate27;
    wire [4:0] age27=5'd27-i_head_tag;
    assign entry27=entries[27];
    assign mem27=entry27.uop.mem_ren || entry27.uop.mem_wen;
    assign ready[27]=o_occupied[27] && entry27.src1.ready && entry27.src2.ready &&
        (!mem27 || (!i_memory_busy && age27<={2'b0,i_retire_count}));
    assign nonmemory[27]=ready[27] && !mem27;
    assign candidates1[27]=nonmemory[27] && selected[0]!=5'd27;
    assign candidates2[27]=candidates1[27] && selected[1]!=5'd27;
    assign candidates3[27]=candidates2[27] && selected[2]!=5'd27;
    assign allocate27=(i_allocate_count>0 && incoming0.tag==5'd27) ||
        (i_allocate_count>1 && incoming1.tag==5'd27) ||
        (i_allocate_count>2 && incoming2.tag==5'd27) ||
        (i_allocate_count>3 && incoming3.tag==5'd27);
    assign allocated27=incoming0.tag==5'd27 ? i_entries[0] : incoming1.tag==5'd27 ? i_entries[1] :
        incoming2.tag==5'd27 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station27 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate27),
        .i_issue((o_valid[0] && selected[0]==5'd27) || (o_valid[1] && selected[1]==5'd27) ||
                 (o_valid[2] && selected[2]==5'd27) || (o_valid[3] && selected[3]==5'd27)),
        .i_entry(allocated27),.i_wakeups(i_wakeups),.o_valid(o_occupied[27]),.o_entry(entries[27])
    );
    issue_t entry28,allocated28;
    wire mem28,allocate28;
    wire [4:0] age28=5'd28-i_head_tag;
    assign entry28=entries[28];
    assign mem28=entry28.uop.mem_ren || entry28.uop.mem_wen;
    assign ready[28]=o_occupied[28] && entry28.src1.ready && entry28.src2.ready &&
        (!mem28 || (!i_memory_busy && age28<={2'b0,i_retire_count}));
    assign nonmemory[28]=ready[28] && !mem28;
    assign candidates1[28]=nonmemory[28] && selected[0]!=5'd28;
    assign candidates2[28]=candidates1[28] && selected[1]!=5'd28;
    assign candidates3[28]=candidates2[28] && selected[2]!=5'd28;
    assign allocate28=(i_allocate_count>0 && incoming0.tag==5'd28) ||
        (i_allocate_count>1 && incoming1.tag==5'd28) ||
        (i_allocate_count>2 && incoming2.tag==5'd28) ||
        (i_allocate_count>3 && incoming3.tag==5'd28);
    assign allocated28=incoming0.tag==5'd28 ? i_entries[0] : incoming1.tag==5'd28 ? i_entries[1] :
        incoming2.tag==5'd28 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station28 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate28),
        .i_issue((o_valid[0] && selected[0]==5'd28) || (o_valid[1] && selected[1]==5'd28) ||
                 (o_valid[2] && selected[2]==5'd28) || (o_valid[3] && selected[3]==5'd28)),
        .i_entry(allocated28),.i_wakeups(i_wakeups),.o_valid(o_occupied[28]),.o_entry(entries[28])
    );
    issue_t entry29,allocated29;
    wire mem29,allocate29;
    wire [4:0] age29=5'd29-i_head_tag;
    assign entry29=entries[29];
    assign mem29=entry29.uop.mem_ren || entry29.uop.mem_wen;
    assign ready[29]=o_occupied[29] && entry29.src1.ready && entry29.src2.ready &&
        (!mem29 || (!i_memory_busy && age29<={2'b0,i_retire_count}));
    assign nonmemory[29]=ready[29] && !mem29;
    assign candidates1[29]=nonmemory[29] && selected[0]!=5'd29;
    assign candidates2[29]=candidates1[29] && selected[1]!=5'd29;
    assign candidates3[29]=candidates2[29] && selected[2]!=5'd29;
    assign allocate29=(i_allocate_count>0 && incoming0.tag==5'd29) ||
        (i_allocate_count>1 && incoming1.tag==5'd29) ||
        (i_allocate_count>2 && incoming2.tag==5'd29) ||
        (i_allocate_count>3 && incoming3.tag==5'd29);
    assign allocated29=incoming0.tag==5'd29 ? i_entries[0] : incoming1.tag==5'd29 ? i_entries[1] :
        incoming2.tag==5'd29 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station29 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate29),
        .i_issue((o_valid[0] && selected[0]==5'd29) || (o_valid[1] && selected[1]==5'd29) ||
                 (o_valid[2] && selected[2]==5'd29) || (o_valid[3] && selected[3]==5'd29)),
        .i_entry(allocated29),.i_wakeups(i_wakeups),.o_valid(o_occupied[29]),.o_entry(entries[29])
    );
    issue_t entry30,allocated30;
    wire mem30,allocate30;
    wire [4:0] age30=5'd30-i_head_tag;
    assign entry30=entries[30];
    assign mem30=entry30.uop.mem_ren || entry30.uop.mem_wen;
    assign ready[30]=o_occupied[30] && entry30.src1.ready && entry30.src2.ready &&
        (!mem30 || (!i_memory_busy && age30<={2'b0,i_retire_count}));
    assign nonmemory[30]=ready[30] && !mem30;
    assign candidates1[30]=nonmemory[30] && selected[0]!=5'd30;
    assign candidates2[30]=candidates1[30] && selected[1]!=5'd30;
    assign candidates3[30]=candidates2[30] && selected[2]!=5'd30;
    assign allocate30=(i_allocate_count>0 && incoming0.tag==5'd30) ||
        (i_allocate_count>1 && incoming1.tag==5'd30) ||
        (i_allocate_count>2 && incoming2.tag==5'd30) ||
        (i_allocate_count>3 && incoming3.tag==5'd30);
    assign allocated30=incoming0.tag==5'd30 ? i_entries[0] : incoming1.tag==5'd30 ? i_entries[1] :
        incoming2.tag==5'd30 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station30 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate30),
        .i_issue((o_valid[0] && selected[0]==5'd30) || (o_valid[1] && selected[1]==5'd30) ||
                 (o_valid[2] && selected[2]==5'd30) || (o_valid[3] && selected[3]==5'd30)),
        .i_entry(allocated30),.i_wakeups(i_wakeups),.o_valid(o_occupied[30]),.o_entry(entries[30])
    );
    issue_t entry31,allocated31;
    wire mem31,allocate31;
    wire [4:0] age31=5'd31-i_head_tag;
    assign entry31=entries[31];
    assign mem31=entry31.uop.mem_ren || entry31.uop.mem_wen;
    assign ready[31]=o_occupied[31] && entry31.src1.ready && entry31.src2.ready &&
        (!mem31 || (!i_memory_busy && age31<={2'b0,i_retire_count}));
    assign nonmemory[31]=ready[31] && !mem31;
    assign candidates1[31]=nonmemory[31] && selected[0]!=5'd31;
    assign candidates2[31]=candidates1[31] && selected[1]!=5'd31;
    assign candidates3[31]=candidates2[31] && selected[2]!=5'd31;
    assign allocate31=(i_allocate_count>0 && incoming0.tag==5'd31) ||
        (i_allocate_count>1 && incoming1.tag==5'd31) ||
        (i_allocate_count>2 && incoming2.tag==5'd31) ||
        (i_allocate_count>3 && incoming3.tag==5'd31);
    assign allocated31=incoming0.tag==5'd31 ? i_entries[0] : incoming1.tag==5'd31 ? i_entries[1] :
        incoming2.tag==5'd31 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station31 (
        .i_clk(i_clk),.i_rst(i_rst),.i_flush(i_flush),.i_allocate(allocate31),
        .i_issue((o_valid[0] && selected[0]==5'd31) || (o_valid[1] && selected[1]==5'd31) ||
                 (o_valid[2] && selected[2]==5'd31) || (o_valid[3] && selected[3]==5'd31)),
        .i_entry(allocated31),.i_wakeups(i_wakeups),.o_valid(o_occupied[31]),.o_entry(entries[31])
    );
    ooo_oldest_select pick0 (.i_ready(ready),.i_head(i_head_tag),.o_valid(found[0]),.o_tag(selected[0]));
    assign o_valid[0]=WIDTH>0 && i_enable && !i_rst && !i_flush && found[0];
    assign o_issues[0]=entries[selected[0]];
    ooo_oldest_select pick1 (.i_ready(candidates1),.i_head(i_head_tag),.o_valid(found[1]),.o_tag(selected[1]));
    assign o_valid[1]=WIDTH>1 && i_enable && !i_rst && !i_flush && found[1];
    assign o_issues[1]=entries[selected[1]];
    ooo_oldest_select pick2 (.i_ready(candidates2),.i_head(i_head_tag),.o_valid(found[2]),.o_tag(selected[2]));
    assign o_valid[2]=WIDTH>2 && i_enable && !i_rst && !i_flush && found[2];
    assign o_issues[2]=entries[selected[2]];
    ooo_oldest_select pick3 (.i_ready(candidates3),.i_head(i_head_tag),.o_valid(found[3]),.o_tag(selected[3]));
    assign o_valid[3]=WIDTH>3 && i_enable && !i_rst && !i_flush && found[3];
    assign o_issues[3]=entries[selected[3]];
    assign o_ready=ready;
endmodule
`default_nettype wire
