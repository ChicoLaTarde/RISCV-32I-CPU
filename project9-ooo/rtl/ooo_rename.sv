`default_nettype none
import ooo_types::*;
// ROB-backed renaming: architectural values live in RF; uncommitted names
// identify ROB results. Retirement clears only the mapping it still owns.
module ooo_rename (
    input wire i_clk, i_rst, i_flush, i_allocate,
    input uop_t i_uop,
    input tag_t i_allocate_tag,
    input wire i_commit_write,
    input wire [4:0] i_commit_rd,
    input tag_t i_commit_tag,
    input wire [31:0] i_commit_value,
    output tag_t o_query1, o_query2,
    input rob_entry_t i_query1, i_query2,
    input wakeup_t i_alu_wakeup, i_mem_wakeup,
    output operand_t o_src1, o_src2
);
    reg [31:0] mapped;
    tag_t map [0:31];
    wire [31:0] arch1, arch2;
    rf #(.BYPASS_EN(1)) architectural_registers (
        .i_clk(i_clk), .i_rst(i_rst), .i_rs1_raddr(i_uop.rs1),
        .i_rs2_raddr(i_uop.rs2), .o_rs1_rdata(arch1), .o_rs2_rdata(arch2),
        .i_rd_wen(i_commit_write), .i_rd_waddr(i_commit_rd), .i_rd_wdata(i_commit_value)
    );
    assign o_query1 = map[i_uop.rs1];
    assign o_query2 = map[i_uop.rs2];
    // Dispatch forwards completions in this cycle as well as saved ROB values.
    function automatic operand_t resolve (
        input logic used, input logic [4:0] regno,
        input logic [31:0] arch, input logic is_mapped,
        input tag_t tag, input rob_entry_t producer,
        input wakeup_t alu_bus, mem_bus
    );
        operand_t source;
        begin
            source.ready = 1'b1;
            source.tag = tag;
            source.value = (used && regno != 0) ? arch : 32'b0;
            if (used && regno != 0 && is_mapped) begin
                source.ready = producer.valid && producer.done;
                source.value = producer.result.value;
                if (alu_bus.valid && alu_bus.tag == tag) begin
                    source.ready = 1'b1;
                    source.value = alu_bus.value;
                end else if (mem_bus.valid && mem_bus.tag == tag) begin
                    source.ready = 1'b1;
                    source.value = mem_bus.value;
                end
            end
            resolve = source;
        end
    endfunction
    always @(*) begin
        o_src1 = resolve(i_uop.uses_rs1, i_uop.rs1, arch1, mapped[i_uop.rs1],
                         o_query1, i_query1, i_alu_wakeup, i_mem_wakeup);
        o_src2 = resolve(i_uop.uses_rs2, i_uop.rs2, arch2, mapped[i_uop.rs2],
                         o_query2, i_query2, i_alu_wakeup, i_mem_wakeup);
    end
    always @(posedge i_clk) begin
        if (i_rst || i_flush) begin
            mapped <= 32'b0;
            map[0] <= 3'b0;
            map[1] <= 3'b0;
            map[2] <= 3'b0;
            map[3] <= 3'b0;
            map[4] <= 3'b0;
            map[5] <= 3'b0;
            map[6] <= 3'b0;
            map[7] <= 3'b0;
            map[8] <= 3'b0;
            map[9] <= 3'b0;
            map[10] <= 3'b0;
            map[11] <= 3'b0;
            map[12] <= 3'b0;
            map[13] <= 3'b0;
            map[14] <= 3'b0;
            map[15] <= 3'b0;
            map[16] <= 3'b0;
            map[17] <= 3'b0;
            map[18] <= 3'b0;
            map[19] <= 3'b0;
            map[20] <= 3'b0;
            map[21] <= 3'b0;
            map[22] <= 3'b0;
            map[23] <= 3'b0;
            map[24] <= 3'b0;
            map[25] <= 3'b0;
            map[26] <= 3'b0;
            map[27] <= 3'b0;
            map[28] <= 3'b0;
            map[29] <= 3'b0;
            map[30] <= 3'b0;
            map[31] <= 3'b0;
        end else begin
            if (i_commit_write && mapped[i_commit_rd] && map[i_commit_rd] == i_commit_tag)
                mapped[i_commit_rd] <= 1'b0;
            // Allocation wins when commit and rename name the same register.
            if (i_allocate && i_uop.reg_wen && i_uop.rd != 0) begin
                mapped[i_uop.rd] <= 1'b1;
                map[i_uop.rd] <= i_allocate_tag;
            end
        end
    end
endmodule
`default_nettype wire
