`default_nettype none
import ooo_types::*;
module ooo_scheduler #(parameter WIDE_EN=1) (
    input wire i_clk, i_rst, i_flush, i_enable, i_memory_busy,
    input wire [2:0] i_allocate_count,
    input wire [1:0] i_retire_count,
    input wire [3:0][$bits(issue_t)-1:0] i_entries,
    input tag_t i_head_tag,
    input wakeup_t i_alu_wakeup, i_alu1_wakeup, i_mem_wakeup,
    output wire o_issue_valid, o_issue1_valid,
    output issue_t o_issue, o_issue1,
    output wire [15:0] o_ready, o_occupied
);
    wire [$bits(issue_t)-1:0] entries [0:15];
    issue_t incoming0, incoming1, incoming2, incoming3;
    assign incoming0=i_entries[0]; assign incoming1=i_entries[1];
    assign incoming2=i_entries[2]; assign incoming3=i_entries[3];
    wire [15:0] ready, alu_ready;
    tag_t selected, selected1;
    function automatic tag_t oldest(input logic [15:0] candidates, input tag_t head);
        begin
            oldest=head;
            if (candidates[(head+4'd0) & 4'hf]) oldest=head+4'd0;
            else if (candidates[(head+4'd1) & 4'hf]) oldest=head+4'd1;
            else if (candidates[(head+4'd2) & 4'hf]) oldest=head+4'd2;
            else if (candidates[(head+4'd3) & 4'hf]) oldest=head+4'd3;
            else if (candidates[(head+4'd4) & 4'hf]) oldest=head+4'd4;
            else if (candidates[(head+4'd5) & 4'hf]) oldest=head+4'd5;
            else if (candidates[(head+4'd6) & 4'hf]) oldest=head+4'd6;
            else if (candidates[(head+4'd7) & 4'hf]) oldest=head+4'd7;
            else if (candidates[(head+4'd8) & 4'hf]) oldest=head+4'd8;
            else if (candidates[(head+4'd9) & 4'hf]) oldest=head+4'd9;
            else if (candidates[(head+4'd10) & 4'hf]) oldest=head+4'd10;
            else if (candidates[(head+4'd11) & 4'hf]) oldest=head+4'd11;
            else if (candidates[(head+4'd12) & 4'hf]) oldest=head+4'd12;
            else if (candidates[(head+4'd13) & 4'hf]) oldest=head+4'd13;
            else if (candidates[(head+4'd14) & 4'hf]) oldest=head+4'd14;
            else if (candidates[(head+4'd15) & 4'hf]) oldest=head+4'd15;
        end
    endfunction
    issue_t entry0, allocated0;
    wire memory0, eligible0, allocate0;
    assign entry0=entries[0];
    assign memory0=entry0.uop.mem_ren || entry0.uop.mem_wen;
    assign eligible0=i_head_tag==4'd0 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd0) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd0);
    assign ready[0]=o_occupied[0] && entry0.src1.ready && entry0.src2.ready &&
        (!memory0 || (eligible0 && !i_memory_busy));
    assign alu_ready[0]=ready[0] && !memory0 && selected!=4'd0;
    assign allocate0=(i_allocate_count>0 && incoming0.tag==4'd0) ||
        (i_allocate_count>1 && incoming1.tag==4'd0) ||
        (i_allocate_count>2 && incoming2.tag==4'd0) ||
        (i_allocate_count>3 && incoming3.tag==4'd0);
    assign allocated0=incoming0.tag==4'd0 ? i_entries[0] :
        incoming1.tag==4'd0 ? i_entries[1] : incoming2.tag==4'd0 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station0 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate0),
        .i_issue((o_issue_valid && selected==4'd0) || (o_issue1_valid && selected1==4'd0)),
        .i_entry(allocated0), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[0]), .o_entry(entries[0])
    );
    issue_t entry1, allocated1;
    wire memory1, eligible1, allocate1;
    assign entry1=entries[1];
    assign memory1=entry1.uop.mem_ren || entry1.uop.mem_wen;
    assign eligible1=i_head_tag==4'd1 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd1) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd1);
    assign ready[1]=o_occupied[1] && entry1.src1.ready && entry1.src2.ready &&
        (!memory1 || (eligible1 && !i_memory_busy));
    assign alu_ready[1]=ready[1] && !memory1 && selected!=4'd1;
    assign allocate1=(i_allocate_count>0 && incoming0.tag==4'd1) ||
        (i_allocate_count>1 && incoming1.tag==4'd1) ||
        (i_allocate_count>2 && incoming2.tag==4'd1) ||
        (i_allocate_count>3 && incoming3.tag==4'd1);
    assign allocated1=incoming0.tag==4'd1 ? i_entries[0] :
        incoming1.tag==4'd1 ? i_entries[1] : incoming2.tag==4'd1 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station1 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate1),
        .i_issue((o_issue_valid && selected==4'd1) || (o_issue1_valid && selected1==4'd1)),
        .i_entry(allocated1), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[1]), .o_entry(entries[1])
    );
    issue_t entry2, allocated2;
    wire memory2, eligible2, allocate2;
    assign entry2=entries[2];
    assign memory2=entry2.uop.mem_ren || entry2.uop.mem_wen;
    assign eligible2=i_head_tag==4'd2 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd2) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd2);
    assign ready[2]=o_occupied[2] && entry2.src1.ready && entry2.src2.ready &&
        (!memory2 || (eligible2 && !i_memory_busy));
    assign alu_ready[2]=ready[2] && !memory2 && selected!=4'd2;
    assign allocate2=(i_allocate_count>0 && incoming0.tag==4'd2) ||
        (i_allocate_count>1 && incoming1.tag==4'd2) ||
        (i_allocate_count>2 && incoming2.tag==4'd2) ||
        (i_allocate_count>3 && incoming3.tag==4'd2);
    assign allocated2=incoming0.tag==4'd2 ? i_entries[0] :
        incoming1.tag==4'd2 ? i_entries[1] : incoming2.tag==4'd2 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station2 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate2),
        .i_issue((o_issue_valid && selected==4'd2) || (o_issue1_valid && selected1==4'd2)),
        .i_entry(allocated2), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[2]), .o_entry(entries[2])
    );
    issue_t entry3, allocated3;
    wire memory3, eligible3, allocate3;
    assign entry3=entries[3];
    assign memory3=entry3.uop.mem_ren || entry3.uop.mem_wen;
    assign eligible3=i_head_tag==4'd3 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd3) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd3);
    assign ready[3]=o_occupied[3] && entry3.src1.ready && entry3.src2.ready &&
        (!memory3 || (eligible3 && !i_memory_busy));
    assign alu_ready[3]=ready[3] && !memory3 && selected!=4'd3;
    assign allocate3=(i_allocate_count>0 && incoming0.tag==4'd3) ||
        (i_allocate_count>1 && incoming1.tag==4'd3) ||
        (i_allocate_count>2 && incoming2.tag==4'd3) ||
        (i_allocate_count>3 && incoming3.tag==4'd3);
    assign allocated3=incoming0.tag==4'd3 ? i_entries[0] :
        incoming1.tag==4'd3 ? i_entries[1] : incoming2.tag==4'd3 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station3 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate3),
        .i_issue((o_issue_valid && selected==4'd3) || (o_issue1_valid && selected1==4'd3)),
        .i_entry(allocated3), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[3]), .o_entry(entries[3])
    );
    issue_t entry4, incoming4;
    wire memory4, eligible4, allocate4;
    assign entry4=entries[4];
    assign memory4=entry4.uop.mem_ren || entry4.uop.mem_wen;
    assign eligible4=i_head_tag==4'd4 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd4) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd4);
    assign ready[4]=o_occupied[4] && entry4.src1.ready && entry4.src2.ready &&
        (!memory4 || (eligible4 && !i_memory_busy));
    assign alu_ready[4]=ready[4] && !memory4 && selected!=4'd4;
    assign allocate4=(i_allocate_count>0 && incoming0.tag==4'd4) ||
        (i_allocate_count>1 && incoming1.tag==4'd4) ||
        (i_allocate_count>2 && incoming2.tag==4'd4) ||
        (i_allocate_count>3 && incoming3.tag==4'd4);
    assign incoming4=incoming0.tag==4'd4 ? i_entries[0] :
        incoming1.tag==4'd4 ? i_entries[1] : incoming2.tag==4'd4 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station4 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate4),
        .i_issue((o_issue_valid && selected==4'd4) || (o_issue1_valid && selected1==4'd4)),
        .i_entry(incoming4), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[4]), .o_entry(entries[4])
    );
    issue_t entry5, incoming5;
    wire memory5, eligible5, allocate5;
    assign entry5=entries[5];
    assign memory5=entry5.uop.mem_ren || entry5.uop.mem_wen;
    assign eligible5=i_head_tag==4'd5 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd5) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd5);
    assign ready[5]=o_occupied[5] && entry5.src1.ready && entry5.src2.ready &&
        (!memory5 || (eligible5 && !i_memory_busy));
    assign alu_ready[5]=ready[5] && !memory5 && selected!=4'd5;
    assign allocate5=(i_allocate_count>0 && incoming0.tag==4'd5) ||
        (i_allocate_count>1 && incoming1.tag==4'd5) ||
        (i_allocate_count>2 && incoming2.tag==4'd5) ||
        (i_allocate_count>3 && incoming3.tag==4'd5);
    assign incoming5=incoming0.tag==4'd5 ? i_entries[0] :
        incoming1.tag==4'd5 ? i_entries[1] : incoming2.tag==4'd5 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station5 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate5),
        .i_issue((o_issue_valid && selected==4'd5) || (o_issue1_valid && selected1==4'd5)),
        .i_entry(incoming5), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[5]), .o_entry(entries[5])
    );
    issue_t entry6, incoming6;
    wire memory6, eligible6, allocate6;
    assign entry6=entries[6];
    assign memory6=entry6.uop.mem_ren || entry6.uop.mem_wen;
    assign eligible6=i_head_tag==4'd6 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd6) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd6);
    assign ready[6]=o_occupied[6] && entry6.src1.ready && entry6.src2.ready &&
        (!memory6 || (eligible6 && !i_memory_busy));
    assign alu_ready[6]=ready[6] && !memory6 && selected!=4'd6;
    assign allocate6=(i_allocate_count>0 && incoming0.tag==4'd6) ||
        (i_allocate_count>1 && incoming1.tag==4'd6) ||
        (i_allocate_count>2 && incoming2.tag==4'd6) ||
        (i_allocate_count>3 && incoming3.tag==4'd6);
    assign incoming6=incoming0.tag==4'd6 ? i_entries[0] :
        incoming1.tag==4'd6 ? i_entries[1] : incoming2.tag==4'd6 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station6 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate6),
        .i_issue((o_issue_valid && selected==4'd6) || (o_issue1_valid && selected1==4'd6)),
        .i_entry(incoming6), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[6]), .o_entry(entries[6])
    );
    issue_t entry7, incoming7;
    wire memory7, eligible7, allocate7;
    assign entry7=entries[7];
    assign memory7=entry7.uop.mem_ren || entry7.uop.mem_wen;
    assign eligible7=i_head_tag==4'd7 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd7) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd7);
    assign ready[7]=o_occupied[7] && entry7.src1.ready && entry7.src2.ready &&
        (!memory7 || (eligible7 && !i_memory_busy));
    assign alu_ready[7]=ready[7] && !memory7 && selected!=4'd7;
    assign allocate7=(i_allocate_count>0 && incoming0.tag==4'd7) ||
        (i_allocate_count>1 && incoming1.tag==4'd7) ||
        (i_allocate_count>2 && incoming2.tag==4'd7) ||
        (i_allocate_count>3 && incoming3.tag==4'd7);
    assign incoming7=incoming0.tag==4'd7 ? i_entries[0] :
        incoming1.tag==4'd7 ? i_entries[1] : incoming2.tag==4'd7 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station7 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate7),
        .i_issue((o_issue_valid && selected==4'd7) || (o_issue1_valid && selected1==4'd7)),
        .i_entry(incoming7), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[7]), .o_entry(entries[7])
    );
    issue_t entry8, incoming8;
    wire memory8, eligible8, allocate8;
    assign entry8=entries[8];
    assign memory8=entry8.uop.mem_ren || entry8.uop.mem_wen;
    assign eligible8=i_head_tag==4'd8 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd8) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd8);
    assign ready[8]=o_occupied[8] && entry8.src1.ready && entry8.src2.ready &&
        (!memory8 || (eligible8 && !i_memory_busy));
    assign alu_ready[8]=ready[8] && !memory8 && selected!=4'd8;
    assign allocate8=(i_allocate_count>0 && incoming0.tag==4'd8) ||
        (i_allocate_count>1 && incoming1.tag==4'd8) ||
        (i_allocate_count>2 && incoming2.tag==4'd8) ||
        (i_allocate_count>3 && incoming3.tag==4'd8);
    assign incoming8=incoming0.tag==4'd8 ? i_entries[0] :
        incoming1.tag==4'd8 ? i_entries[1] : incoming2.tag==4'd8 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station8 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate8),
        .i_issue((o_issue_valid && selected==4'd8) || (o_issue1_valid && selected1==4'd8)),
        .i_entry(incoming8), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[8]), .o_entry(entries[8])
    );
    issue_t entry9, incoming9;
    wire memory9, eligible9, allocate9;
    assign entry9=entries[9];
    assign memory9=entry9.uop.mem_ren || entry9.uop.mem_wen;
    assign eligible9=i_head_tag==4'd9 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd9) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd9);
    assign ready[9]=o_occupied[9] && entry9.src1.ready && entry9.src2.ready &&
        (!memory9 || (eligible9 && !i_memory_busy));
    assign alu_ready[9]=ready[9] && !memory9 && selected!=4'd9;
    assign allocate9=(i_allocate_count>0 && incoming0.tag==4'd9) ||
        (i_allocate_count>1 && incoming1.tag==4'd9) ||
        (i_allocate_count>2 && incoming2.tag==4'd9) ||
        (i_allocate_count>3 && incoming3.tag==4'd9);
    assign incoming9=incoming0.tag==4'd9 ? i_entries[0] :
        incoming1.tag==4'd9 ? i_entries[1] : incoming2.tag==4'd9 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station9 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate9),
        .i_issue((o_issue_valid && selected==4'd9) || (o_issue1_valid && selected1==4'd9)),
        .i_entry(incoming9), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[9]), .o_entry(entries[9])
    );
    issue_t entry10, incoming10;
    wire memory10, eligible10, allocate10;
    assign entry10=entries[10];
    assign memory10=entry10.uop.mem_ren || entry10.uop.mem_wen;
    assign eligible10=i_head_tag==4'd10 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd10) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd10);
    assign ready[10]=o_occupied[10] && entry10.src1.ready && entry10.src2.ready &&
        (!memory10 || (eligible10 && !i_memory_busy));
    assign alu_ready[10]=ready[10] && !memory10 && selected!=4'd10;
    assign allocate10=(i_allocate_count>0 && incoming0.tag==4'd10) ||
        (i_allocate_count>1 && incoming1.tag==4'd10) ||
        (i_allocate_count>2 && incoming2.tag==4'd10) ||
        (i_allocate_count>3 && incoming3.tag==4'd10);
    assign incoming10=incoming0.tag==4'd10 ? i_entries[0] :
        incoming1.tag==4'd10 ? i_entries[1] : incoming2.tag==4'd10 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station10 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate10),
        .i_issue((o_issue_valid && selected==4'd10) || (o_issue1_valid && selected1==4'd10)),
        .i_entry(incoming10), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[10]), .o_entry(entries[10])
    );
    issue_t entry11, incoming11;
    wire memory11, eligible11, allocate11;
    assign entry11=entries[11];
    assign memory11=entry11.uop.mem_ren || entry11.uop.mem_wen;
    assign eligible11=i_head_tag==4'd11 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd11) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd11);
    assign ready[11]=o_occupied[11] && entry11.src1.ready && entry11.src2.ready &&
        (!memory11 || (eligible11 && !i_memory_busy));
    assign alu_ready[11]=ready[11] && !memory11 && selected!=4'd11;
    assign allocate11=(i_allocate_count>0 && incoming0.tag==4'd11) ||
        (i_allocate_count>1 && incoming1.tag==4'd11) ||
        (i_allocate_count>2 && incoming2.tag==4'd11) ||
        (i_allocate_count>3 && incoming3.tag==4'd11);
    assign incoming11=incoming0.tag==4'd11 ? i_entries[0] :
        incoming1.tag==4'd11 ? i_entries[1] : incoming2.tag==4'd11 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station11 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate11),
        .i_issue((o_issue_valid && selected==4'd11) || (o_issue1_valid && selected1==4'd11)),
        .i_entry(incoming11), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[11]), .o_entry(entries[11])
    );
    issue_t entry12, incoming12;
    wire memory12, eligible12, allocate12;
    assign entry12=entries[12];
    assign memory12=entry12.uop.mem_ren || entry12.uop.mem_wen;
    assign eligible12=i_head_tag==4'd12 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd12) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd12);
    assign ready[12]=o_occupied[12] && entry12.src1.ready && entry12.src2.ready &&
        (!memory12 || (eligible12 && !i_memory_busy));
    assign alu_ready[12]=ready[12] && !memory12 && selected!=4'd12;
    assign allocate12=(i_allocate_count>0 && incoming0.tag==4'd12) ||
        (i_allocate_count>1 && incoming1.tag==4'd12) ||
        (i_allocate_count>2 && incoming2.tag==4'd12) ||
        (i_allocate_count>3 && incoming3.tag==4'd12);
    assign incoming12=incoming0.tag==4'd12 ? i_entries[0] :
        incoming1.tag==4'd12 ? i_entries[1] : incoming2.tag==4'd12 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station12 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate12),
        .i_issue((o_issue_valid && selected==4'd12) || (o_issue1_valid && selected1==4'd12)),
        .i_entry(incoming12), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[12]), .o_entry(entries[12])
    );
    issue_t entry13, incoming13;
    wire memory13, eligible13, allocate13;
    assign entry13=entries[13];
    assign memory13=entry13.uop.mem_ren || entry13.uop.mem_wen;
    assign eligible13=i_head_tag==4'd13 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd13) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd13);
    assign ready[13]=o_occupied[13] && entry13.src1.ready && entry13.src2.ready &&
        (!memory13 || (eligible13 && !i_memory_busy));
    assign alu_ready[13]=ready[13] && !memory13 && selected!=4'd13;
    assign allocate13=(i_allocate_count>0 && incoming0.tag==4'd13) ||
        (i_allocate_count>1 && incoming1.tag==4'd13) ||
        (i_allocate_count>2 && incoming2.tag==4'd13) ||
        (i_allocate_count>3 && incoming3.tag==4'd13);
    assign incoming13=incoming0.tag==4'd13 ? i_entries[0] :
        incoming1.tag==4'd13 ? i_entries[1] : incoming2.tag==4'd13 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station13 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate13),
        .i_issue((o_issue_valid && selected==4'd13) || (o_issue1_valid && selected1==4'd13)),
        .i_entry(incoming13), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[13]), .o_entry(entries[13])
    );
    issue_t entry14, incoming14;
    wire memory14, eligible14, allocate14;
    assign entry14=entries[14];
    assign memory14=entry14.uop.mem_ren || entry14.uop.mem_wen;
    assign eligible14=i_head_tag==4'd14 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd14) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd14);
    assign ready[14]=o_occupied[14] && entry14.src1.ready && entry14.src2.ready &&
        (!memory14 || (eligible14 && !i_memory_busy));
    assign alu_ready[14]=ready[14] && !memory14 && selected!=4'd14;
    assign allocate14=(i_allocate_count>0 && incoming0.tag==4'd14) ||
        (i_allocate_count>1 && incoming1.tag==4'd14) ||
        (i_allocate_count>2 && incoming2.tag==4'd14) ||
        (i_allocate_count>3 && incoming3.tag==4'd14);
    assign incoming14=incoming0.tag==4'd14 ? i_entries[0] :
        incoming1.tag==4'd14 ? i_entries[1] : incoming2.tag==4'd14 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station14 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate14),
        .i_issue((o_issue_valid && selected==4'd14) || (o_issue1_valid && selected1==4'd14)),
        .i_entry(incoming14), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[14]), .o_entry(entries[14])
    );
    issue_t entry15, incoming15;
    wire memory15, eligible15, allocate15;
    assign entry15=entries[15];
    assign memory15=entry15.uop.mem_ren || entry15.uop.mem_wen;
    assign eligible15=i_head_tag==4'd15 ||
        (i_retire_count>0 && i_head_tag+4'd1==4'd15) ||
        (i_retire_count>1 && i_head_tag+4'd2==4'd15);
    assign ready[15]=o_occupied[15] && entry15.src1.ready && entry15.src2.ready &&
        (!memory15 || (eligible15 && !i_memory_busy));
    assign alu_ready[15]=ready[15] && !memory15 && selected!=4'd15;
    assign allocate15=(i_allocate_count>0 && incoming0.tag==4'd15) ||
        (i_allocate_count>1 && incoming1.tag==4'd15) ||
        (i_allocate_count>2 && incoming2.tag==4'd15) ||
        (i_allocate_count>3 && incoming3.tag==4'd15);
    assign incoming15=incoming0.tag==4'd15 ? i_entries[0] :
        incoming1.tag==4'd15 ? i_entries[1] : incoming2.tag==4'd15 ? i_entries[2] : i_entries[3];
    ooo_issue_entry station15 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush), .i_allocate(allocate15),
        .i_issue((o_issue_valid && selected==4'd15) || (o_issue1_valid && selected1==4'd15)),
        .i_entry(incoming15), .i_alu_wakeup(i_alu_wakeup), .i_alu1_wakeup(i_alu1_wakeup),
        .i_mem_wakeup(i_mem_wakeup), .o_valid(o_occupied[15]), .o_entry(entries[15])
    );
    always @(*) begin
        selected=oldest(ready,i_head_tag);
        selected1=oldest(alu_ready,i_head_tag);
    end
    assign o_ready=ready;
    assign o_issue_valid=i_enable && !i_rst && !i_flush && (|ready);
    assign o_issue1_valid=WIDE_EN && o_issue_valid && (|alu_ready);
    assign o_issue=entries[selected];
    assign o_issue1=entries[selected1];
endmodule
`default_nettype wire
