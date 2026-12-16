`default_nettype none
import ooo_types::*;
// One station per ROB slot. Priority starts at head, so a ready younger
// operation bypasses a blocked older one without starving old ready work.
// A memory operation may enter on the edge retiring its immediate predecessor;
// issue is suppressed on recovery, so no wrong-path store can escape.
module ooo_scheduler (
    input wire i_clk, i_rst, i_flush, i_allocate, i_enable, i_memory_busy, i_retire,
    input issue_t i_entry,
    input tag_t i_head_tag,
    input wakeup_t i_alu_wakeup, i_mem_wakeup,
    output wire o_issue_valid,
    output issue_t o_issue,
    output wire [7:0] o_ready, o_occupied
);
    wire [$bits(issue_t)-1:0] entries [0:7];
    tag_t selected;
    wire [7:0] ready;
    issue_t entry0;
    assign entry0 = entries[0];
    assign ready[0] = o_occupied[0] && entry0.src1.ready && entry0.src2.ready &&
        (!(entry0.uop.mem_ren || entry0.uop.mem_wen) ||
         ((i_head_tag == 3'd0 || (i_retire && i_head_tag + 3'd1 == 3'd0)) && !i_memory_busy));
    ooo_issue_entry station0 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && i_entry.tag == 3'd0),
        .i_issue(o_issue_valid && selected == 3'd0), .i_entry(i_entry),
        .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .o_valid(o_occupied[0]), .o_entry(entries[0])
    );
    issue_t entry1;
    assign entry1 = entries[1];
    assign ready[1] = o_occupied[1] && entry1.src1.ready && entry1.src2.ready &&
        (!(entry1.uop.mem_ren || entry1.uop.mem_wen) ||
         ((i_head_tag == 3'd1 || (i_retire && i_head_tag + 3'd1 == 3'd1)) && !i_memory_busy));
    ooo_issue_entry station1 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && i_entry.tag == 3'd1),
        .i_issue(o_issue_valid && selected == 3'd1), .i_entry(i_entry),
        .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .o_valid(o_occupied[1]), .o_entry(entries[1])
    );
    issue_t entry2;
    assign entry2 = entries[2];
    assign ready[2] = o_occupied[2] && entry2.src1.ready && entry2.src2.ready &&
        (!(entry2.uop.mem_ren || entry2.uop.mem_wen) ||
         ((i_head_tag == 3'd2 || (i_retire && i_head_tag + 3'd1 == 3'd2)) && !i_memory_busy));
    ooo_issue_entry station2 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && i_entry.tag == 3'd2),
        .i_issue(o_issue_valid && selected == 3'd2), .i_entry(i_entry),
        .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .o_valid(o_occupied[2]), .o_entry(entries[2])
    );
    issue_t entry3;
    assign entry3 = entries[3];
    assign ready[3] = o_occupied[3] && entry3.src1.ready && entry3.src2.ready &&
        (!(entry3.uop.mem_ren || entry3.uop.mem_wen) ||
         ((i_head_tag == 3'd3 || (i_retire && i_head_tag + 3'd1 == 3'd3)) && !i_memory_busy));
    ooo_issue_entry station3 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && i_entry.tag == 3'd3),
        .i_issue(o_issue_valid && selected == 3'd3), .i_entry(i_entry),
        .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .o_valid(o_occupied[3]), .o_entry(entries[3])
    );
    issue_t entry4;
    assign entry4 = entries[4];
    assign ready[4] = o_occupied[4] && entry4.src1.ready && entry4.src2.ready &&
        (!(entry4.uop.mem_ren || entry4.uop.mem_wen) ||
         ((i_head_tag == 3'd4 || (i_retire && i_head_tag + 3'd1 == 3'd4)) && !i_memory_busy));
    ooo_issue_entry station4 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && i_entry.tag == 3'd4),
        .i_issue(o_issue_valid && selected == 3'd4), .i_entry(i_entry),
        .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .o_valid(o_occupied[4]), .o_entry(entries[4])
    );
    issue_t entry5;
    assign entry5 = entries[5];
    assign ready[5] = o_occupied[5] && entry5.src1.ready && entry5.src2.ready &&
        (!(entry5.uop.mem_ren || entry5.uop.mem_wen) ||
         ((i_head_tag == 3'd5 || (i_retire && i_head_tag + 3'd1 == 3'd5)) && !i_memory_busy));
    ooo_issue_entry station5 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && i_entry.tag == 3'd5),
        .i_issue(o_issue_valid && selected == 3'd5), .i_entry(i_entry),
        .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .o_valid(o_occupied[5]), .o_entry(entries[5])
    );
    issue_t entry6;
    assign entry6 = entries[6];
    assign ready[6] = o_occupied[6] && entry6.src1.ready && entry6.src2.ready &&
        (!(entry6.uop.mem_ren || entry6.uop.mem_wen) ||
         ((i_head_tag == 3'd6 || (i_retire && i_head_tag + 3'd1 == 3'd6)) && !i_memory_busy));
    ooo_issue_entry station6 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && i_entry.tag == 3'd6),
        .i_issue(o_issue_valid && selected == 3'd6), .i_entry(i_entry),
        .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .o_valid(o_occupied[6]), .o_entry(entries[6])
    );
    issue_t entry7;
    assign entry7 = entries[7];
    assign ready[7] = o_occupied[7] && entry7.src1.ready && entry7.src2.ready &&
        (!(entry7.uop.mem_ren || entry7.uop.mem_wen) ||
         ((i_head_tag == 3'd7 || (i_retire && i_head_tag + 3'd1 == 3'd7)) && !i_memory_busy));
    ooo_issue_entry station7 (
        .i_clk(i_clk), .i_rst(i_rst), .i_flush(i_flush),
        .i_allocate(i_allocate && i_entry.tag == 3'd7),
        .i_issue(o_issue_valid && selected == 3'd7), .i_entry(i_entry),
        .i_alu_wakeup(i_alu_wakeup), .i_mem_wakeup(i_mem_wakeup),
        .o_valid(o_occupied[7]), .o_entry(entries[7])
    );
    always @(*) begin
        selected = i_head_tag;
        if (ready[(i_head_tag + 3'd0) & 3'd7]) selected = i_head_tag + 3'd0;
        else if (ready[(i_head_tag + 3'd1) & 3'd7]) selected = i_head_tag + 3'd1;
        else if (ready[(i_head_tag + 3'd2) & 3'd7]) selected = i_head_tag + 3'd2;
        else if (ready[(i_head_tag + 3'd3) & 3'd7]) selected = i_head_tag + 3'd3;
        else if (ready[(i_head_tag + 3'd4) & 3'd7]) selected = i_head_tag + 3'd4;
        else if (ready[(i_head_tag + 3'd5) & 3'd7]) selected = i_head_tag + 3'd5;
        else if (ready[(i_head_tag + 3'd6) & 3'd7]) selected = i_head_tag + 3'd6;
        else if (ready[(i_head_tag + 3'd7) & 3'd7]) selected = i_head_tag + 3'd7;
    end
    assign o_ready = ready;
    assign o_issue_valid = i_enable && !i_rst && !i_flush && (|ready);
    assign o_issue = entries[selected];
endmodule
`default_nettype wire
