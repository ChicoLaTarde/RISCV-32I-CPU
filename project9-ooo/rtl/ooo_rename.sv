`default_nettype none
import ooo_types::*;
module ooo_rename (
    input wire i_clk, i_rst, i_flush,
    input wire [2:0] i_allocate_count,
    input wire [3:0][$bits(uop_t)-1:0] i_uops,
    input tag_t i_tail,
    input wire [1:0] i_commit_write,
    input wire [1:0][4:0] i_commit_rd,
    input wire [1:0][3:0] i_commit_tag,
    input wire [1:0][31:0] i_commit_value,
    output wire [7:0][3:0] o_query,
    input wire [7:0][$bits(producer_t)-1:0] i_producers,
    input wakeup_t i_alu_wakeup, i_alu1_wakeup, i_mem_wakeup,
    output wire [3:0][$bits(issue_t)-1:0] o_entries
);
    reg [31:0] mapped;
    tag_t map [0:31];
    wire [7:0][4:0] read_addr;
    wire [7:0][31:0] arch;
    ooo_register_file architectural_registers (
        .i_clk(i_clk), .i_rst(i_rst), .i_read_addr(read_addr), .o_read_data(arch),
        .i_write(i_commit_write), .i_write_addr(i_commit_rd), .i_write_data(i_commit_value)
    );
    function automatic operand_t resolve (
        input logic used, input logic [4:0] regno, input logic [31:0] value,
        input logic renamed, input tag_t tag, input producer_t producer,
        input wakeup_t a, b, m
    );
        operand_t source;
        begin
            source = '0; source.ready = 1'b1; source.tag = tag;
            source.value = used && regno != 0 ? value : 32'b0;
            if (used && regno != 0 && renamed) begin
                source.ready = producer.valid && producer.ready;
                source.value = producer.value;
                if (a.valid && a.tag == tag) begin source.ready=1'b1; source.value=a.value; end
                else if (b.valid && b.tag == tag) begin source.ready=1'b1; source.value=b.value; end
                else if (m.valid && m.tag == tag) begin source.ready=1'b1; source.value=m.value; end
            end
            resolve=source;
        end
    endfunction
    uop_t uop0;
    issue_t entry0;
    assign uop0 = i_uops[0];
    assign o_entries[0] = entry0;
    assign read_addr[0] = uop0.rs1;
    assign read_addr[1] = uop0.rs2;
    assign o_query[0] = map[uop0.rs1];
    assign o_query[1] = map[uop0.rs2];
    always @(*) begin
        entry0 = '0;
        entry0.tag = i_tail + 4'd0;
        entry0.uop = uop0;
        entry0.src1 = resolve(uop0.uses_rs1, uop0.rs1, arch[0], mapped[uop0.rs1], o_query[0], i_producers[0], i_alu_wakeup, i_alu1_wakeup, i_mem_wakeup);
        entry0.src2 = resolve(uop0.uses_rs2, uop0.rs2, arch[1], mapped[uop0.rs2], o_query[1], i_producers[1], i_alu_wakeup, i_alu1_wakeup, i_mem_wakeup);
    end
    uop_t uop1;
    issue_t entry1;
    assign uop1 = i_uops[1];
    assign o_entries[1] = entry1;
    assign read_addr[2] = uop1.rs1;
    assign read_addr[3] = uop1.rs2;
    assign o_query[2] = map[uop1.rs1];
    assign o_query[3] = map[uop1.rs2];
    always @(*) begin
        entry1 = '0;
        entry1.tag = i_tail + 4'd1;
        entry1.uop = uop1;
        entry1.src1 = resolve(uop1.uses_rs1, uop1.rs1, arch[2], mapped[uop1.rs1], o_query[2], i_producers[2], i_alu_wakeup, i_alu1_wakeup, i_mem_wakeup);
        if (uop1.uses_rs1 && uop1.rs1 != 0 && uop0.reg_wen && uop0.rd == uop1.rs1) begin
            entry1.src1.ready = 1'b0;
            entry1.src1.tag = i_tail + 4'd0;
        end
        entry1.src2 = resolve(uop1.uses_rs2, uop1.rs2, arch[3], mapped[uop1.rs2], o_query[3], i_producers[3], i_alu_wakeup, i_alu1_wakeup, i_mem_wakeup);
        if (uop1.uses_rs2 && uop1.rs2 != 0 && uop0.reg_wen && uop0.rd == uop1.rs2) begin
            entry1.src2.ready = 1'b0;
            entry1.src2.tag = i_tail + 4'd0;
        end
    end
    uop_t uop2;
    issue_t entry2;
    assign uop2 = i_uops[2];
    assign o_entries[2] = entry2;
    assign read_addr[4] = uop2.rs1;
    assign read_addr[5] = uop2.rs2;
    assign o_query[4] = map[uop2.rs1];
    assign o_query[5] = map[uop2.rs2];
    always @(*) begin
        entry2 = '0;
        entry2.tag = i_tail + 4'd2;
        entry2.uop = uop2;
        entry2.src1 = resolve(uop2.uses_rs1, uop2.rs1, arch[4], mapped[uop2.rs1], o_query[4], i_producers[4], i_alu_wakeup, i_alu1_wakeup, i_mem_wakeup);
        if (uop2.uses_rs1 && uop2.rs1 != 0 && uop1.reg_wen && uop1.rd == uop2.rs1) begin
            entry2.src1.ready = 1'b0;
            entry2.src1.tag = i_tail + 4'd1;
        end
        else if (uop2.uses_rs1 && uop2.rs1 != 0 && uop0.reg_wen && uop0.rd == uop2.rs1) begin
            entry2.src1.ready = 1'b0;
            entry2.src1.tag = i_tail + 4'd0;
        end
        entry2.src2 = resolve(uop2.uses_rs2, uop2.rs2, arch[5], mapped[uop2.rs2], o_query[5], i_producers[5], i_alu_wakeup, i_alu1_wakeup, i_mem_wakeup);
        if (uop2.uses_rs2 && uop2.rs2 != 0 && uop1.reg_wen && uop1.rd == uop2.rs2) begin
            entry2.src2.ready = 1'b0;
            entry2.src2.tag = i_tail + 4'd1;
        end
        else if (uop2.uses_rs2 && uop2.rs2 != 0 && uop0.reg_wen && uop0.rd == uop2.rs2) begin
            entry2.src2.ready = 1'b0;
            entry2.src2.tag = i_tail + 4'd0;
        end
    end
    uop_t uop3;
    issue_t entry3;
    assign uop3 = i_uops[3];
    assign o_entries[3] = entry3;
    assign read_addr[6] = uop3.rs1;
    assign read_addr[7] = uop3.rs2;
    assign o_query[6] = map[uop3.rs1];
    assign o_query[7] = map[uop3.rs2];
    always @(*) begin
        entry3 = '0;
        entry3.tag = i_tail + 4'd3;
        entry3.uop = uop3;
        entry3.src1 = resolve(uop3.uses_rs1, uop3.rs1, arch[6], mapped[uop3.rs1], o_query[6], i_producers[6], i_alu_wakeup, i_alu1_wakeup, i_mem_wakeup);
        if (uop3.uses_rs1 && uop3.rs1 != 0 && uop2.reg_wen && uop2.rd == uop3.rs1) begin
            entry3.src1.ready = 1'b0;
            entry3.src1.tag = i_tail + 4'd2;
        end
        else if (uop3.uses_rs1 && uop3.rs1 != 0 && uop1.reg_wen && uop1.rd == uop3.rs1) begin
            entry3.src1.ready = 1'b0;
            entry3.src1.tag = i_tail + 4'd1;
        end
        else if (uop3.uses_rs1 && uop3.rs1 != 0 && uop0.reg_wen && uop0.rd == uop3.rs1) begin
            entry3.src1.ready = 1'b0;
            entry3.src1.tag = i_tail + 4'd0;
        end
        entry3.src2 = resolve(uop3.uses_rs2, uop3.rs2, arch[7], mapped[uop3.rs2], o_query[7], i_producers[7], i_alu_wakeup, i_alu1_wakeup, i_mem_wakeup);
        if (uop3.uses_rs2 && uop3.rs2 != 0 && uop2.reg_wen && uop2.rd == uop3.rs2) begin
            entry3.src2.ready = 1'b0;
            entry3.src2.tag = i_tail + 4'd2;
        end
        else if (uop3.uses_rs2 && uop3.rs2 != 0 && uop1.reg_wen && uop1.rd == uop3.rs2) begin
            entry3.src2.ready = 1'b0;
            entry3.src2.tag = i_tail + 4'd1;
        end
        else if (uop3.uses_rs2 && uop3.rs2 != 0 && uop0.reg_wen && uop0.rd == uop3.rs2) begin
            entry3.src2.ready = 1'b0;
            entry3.src2.tag = i_tail + 4'd0;
        end
    end
    always @(posedge i_clk) begin
        if (i_rst || i_flush) begin
            mapped <= 32'b0;
            map[0] <= 4'b0;
            map[1] <= 4'b0;
            map[2] <= 4'b0;
            map[3] <= 4'b0;
            map[4] <= 4'b0;
            map[5] <= 4'b0;
            map[6] <= 4'b0;
            map[7] <= 4'b0;
            map[8] <= 4'b0;
            map[9] <= 4'b0;
            map[10] <= 4'b0;
            map[11] <= 4'b0;
            map[12] <= 4'b0;
            map[13] <= 4'b0;
            map[14] <= 4'b0;
            map[15] <= 4'b0;
            map[16] <= 4'b0;
            map[17] <= 4'b0;
            map[18] <= 4'b0;
            map[19] <= 4'b0;
            map[20] <= 4'b0;
            map[21] <= 4'b0;
            map[22] <= 4'b0;
            map[23] <= 4'b0;
            map[24] <= 4'b0;
            map[25] <= 4'b0;
            map[26] <= 4'b0;
            map[27] <= 4'b0;
            map[28] <= 4'b0;
            map[29] <= 4'b0;
            map[30] <= 4'b0;
            map[31] <= 4'b0;
        end else begin
            if (i_commit_write[0] && mapped[i_commit_rd[0]] && map[i_commit_rd[0]] == i_commit_tag[0])
                mapped[i_commit_rd[0]] <= 1'b0;
            if (i_commit_write[1] && mapped[i_commit_rd[1]] && map[i_commit_rd[1]] == i_commit_tag[1])
                mapped[i_commit_rd[1]] <= 1'b0;
            if (i_allocate_count > 0 && uop0.reg_wen && uop0.rd != 0) begin
                mapped[uop0.rd] <= 1'b1;
                map[uop0.rd] <= i_tail + 4'd0;
            end
            if (i_allocate_count > 1 && uop1.reg_wen && uop1.rd != 0) begin
                mapped[uop1.rd] <= 1'b1;
                map[uop1.rd] <= i_tail + 4'd1;
            end
            if (i_allocate_count > 2 && uop2.reg_wen && uop2.rd != 0) begin
                mapped[uop2.rd] <= 1'b1;
                map[uop2.rd] <= i_tail + 4'd2;
            end
            if (i_allocate_count > 3 && uop3.reg_wen && uop3.rd != 0) begin
                mapped[uop3.rd] <= 1'b1;
                map[uop3.rd] <= i_tail + 4'd3;
            end
        end
    end
endmodule
`default_nettype wire
