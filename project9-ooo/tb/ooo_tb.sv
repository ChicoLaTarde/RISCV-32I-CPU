`timescale 1ns/1ps
module ooo_tb #(
    parameter PREDICT_EN = 1,
    parameter CACHE_EN = 1, I_LATENCY = 2, D_LATENCY = 9,
    parameter INTERVAL = 1, RANDOM_READY = 0, RESET_ADDR = 0
);
    reg clk = 0;
    reg rst = 1;
    always #5 clk = !clk;

    wire [31:0] imem_raddr, dmem_addr, dmem_wdata, imem_rdata, dmem_rdata;
    wire imem_ren, imem_ready, imem_valid, dmem_ren, dmem_wen, dmem_ready, dmem_valid;
    wire [3:0] dmem_mask;
    wire retire_valid, retire_trap, retire_halt;
    wire [31:0] retire_inst, retire_pc, retire_next_pc;
    wire [4:0] retire_rs1_raddr, retire_rs2_raddr, retire_rd_waddr;
    wire [31:0] retire_rs1_rdata, retire_rs2_rdata, retire_rd_wdata;
    wire [31:0] retire_dmem_addr, retire_dmem_wdata, retire_dmem_rdata;
    wire [3:0] retire_dmem_mask;
    wire retire_dmem_ren, retire_dmem_wen;

    hart #(.RESET_ADDR(RESET_ADDR), .CACHE_EN(CACHE_EN), .PREDICT_EN(PREDICT_EN)) dut (
        .i_clk(clk), .i_rst(rst),
        .i_imem_ready(imem_ready),
        .i_imem_valid(imem_valid),
        .i_imem_rdata(imem_rdata),
        .i_dmem_ready(dmem_ready),
        .i_dmem_valid(dmem_valid),
        .i_dmem_rdata(dmem_rdata),
        .o_imem_raddr(imem_raddr),
        .o_imem_ren(imem_ren),
        .o_dmem_addr(dmem_addr),
        .o_dmem_ren(dmem_ren),
        .o_dmem_wen(dmem_wen),
        .o_dmem_wdata(dmem_wdata),
        .o_dmem_mask(dmem_mask),
        .o_retire_valid(retire_valid),
        .o_retire_inst(retire_inst),
        .o_retire_pc(retire_pc),
        .o_retire_next_pc(retire_next_pc),
        .o_retire_trap(retire_trap),
        .o_retire_halt(retire_halt),
        .o_retire_rs1_raddr(retire_rs1_raddr),
        .o_retire_rs2_raddr(retire_rs2_raddr),
        .o_retire_rs1_rdata(retire_rs1_rdata),
        .o_retire_rs2_rdata(retire_rs2_rdata),
        .o_retire_rd_waddr(retire_rd_waddr),
        .o_retire_rd_wdata(retire_rd_wdata),
        .o_retire_dmem_addr(retire_dmem_addr),
        .o_retire_dmem_mask(retire_dmem_mask),
        .o_retire_dmem_ren(retire_dmem_ren),
        .o_retire_dmem_wen(retire_dmem_wen),
        .o_retire_dmem_wdata(retire_dmem_wdata),
        .o_retire_dmem_rdata(retire_dmem_rdata)
    );
    test_memory #(.LATENCY(I_LATENCY), .INTERVAL(INTERVAL), .RANDOM_READY(RANDOM_READY)) imem (
        .clk(clk), .rst(rst), .addr(imem_raddr),
        .ren(imem_ren), .wen(1'b0),
        .mask(4'b1111),
        .wdata(32'b0),
        .ready(imem_ready), .valid(imem_valid), .rdata(imem_rdata)
    );
    test_memory #(.LATENCY(D_LATENCY), .INTERVAL(INTERVAL), .RANDOM_READY(RANDOM_READY)) dmem (
        .clk(clk), .rst(rst), .addr(dmem_addr),
        .ren(dmem_ren), .wen(dmem_wen),
        .mask(dmem_mask),
        .wdata(dmem_wdata),
        .ready(dmem_ready), .valid(dmem_valid), .rdata(dmem_rdata)
    );
    integer cycle = 0, retired = 0, index, reset_after, ignored;
    integer fetch_empty = 0, rob_full = 0, memory_busy = 0, head_wait = 0, redirects = 0, issues = 0;
    reg counting = 0;
    reg terminal = 0;
    integer finish_count = 0;
    reg [2047:0] program_path, final_path, wave_path;
    initial begin
        for (index = 0; index < 65536; index = index + 1) begin
            imem.mem[index] = 0;
            dmem.mem[index] = 0;
        end
        if (!$value$plusargs("PROGRAM=%s", program_path)) $fatal(1, "Missing PROGRAM");
        ignored = $value$plusargs("FINAL=%s", final_path);
        if ($value$plusargs("WAVE=%s", wave_path)) begin
            $dumpfile(wave_path);
            $dumpvars(0, ooo_tb);
        end
        $readmemh(program_path, imem.mem);
        repeat (3) @(negedge clk);
        rst = 0;
        reset_after = 0;
        ignored = $value$plusargs("RESET_AFTER=%d", reset_after);
        if (reset_after != 0) begin
            repeat (reset_after) @(negedge clk);
            rst = 1;
            repeat (3) @(negedge clk);
            rst = 0;
        end
        counting = 1;
    end
    always @(posedge clk) begin
        if (!rst && counting) begin
            cycle = cycle + 1;
            if (!terminal) begin
                if (!dut.core.fetch_valid) fetch_empty = fetch_empty + 1;
                if (dut.core.full) rob_full = rob_full + 1;
                if (dut.core.memory_busy) memory_busy = memory_busy + 1;
                if (dut.core.head.valid && !dut.core.head.done) head_wait = head_wait + 1;
                if (dut.core.flush && !dut.core.stop) redirects = redirects + 1;
                if (dut.core.issue_valid) issues = issues + 1;
            end
            if (cycle > 150000) $fatal(1, "Deadlock");
            if (dut.core.rob_count > 8) $fatal(1, "ROB overflow");
            if (dut.core.issue_valid) begin
                if (!dut.core.issued.src1.ready || !dut.core.issued.src2.ready)
                    $fatal(1, "Issued an unresolved operand");
                if (dut.core.issue_memory && dut.core.issued.tag != dut.core.head_tag &&
                    !(dut.core.retire && dut.core.issued.tag == ((dut.core.head_tag + 3'd1) & 3'd7)))
                    $fatal(1, "Speculative memory side effect");
                $display("ISSUE %0d %08x %x %x", cycle, dut.core.issued.uop.pc,
                         dut.core.issued.tag, dut.core.head_tag);
            end
            if (dut.core.alu_wakeup.valid && dut.core.memory_wakeup.valid)
                $display("DUAL_COMPLETE %0d", cycle);
            if (dut.core.rob_count == 8) $display("FULL %0d", cycle);
            if (dut.core.flush && dut.core.memory_busy) $fatal(1, "Flush with memory outstanding");
            if (retire_valid) begin
                if (terminal) $fatal(1, "Retired after terminal instruction");
                retired = retired + 1;
                $display("RET %08x %08x %x %x %x %08x %x %08x %x %08x %08x",
                    retire_pc, retire_inst, retire_trap, retire_halt,
                    retire_rs1_raddr, retire_rs1_rdata, retire_rs2_raddr,
                    retire_rs2_rdata, retire_rd_waddr, retire_rd_wdata, retire_next_pc);
                $display("MEM %08x %x %x %08x %x %08x %08x", retire_pc,
                    retire_dmem_ren, retire_dmem_wen, retire_dmem_addr,
                    retire_dmem_mask, retire_dmem_wdata, retire_dmem_rdata);
                if (retire_trap || retire_halt) terminal = 1;
            end
            if (terminal) begin
                if (dmem_wen) $fatal(1, "Store after terminal retirement");
                finish_count = finish_count + 1;
                if (finish_count == 20) begin
                    $display("DONE %0d %0d", cycle - 19, retired);
                    $display("PROFILE %0d %0d %0d %0d %0d %0d", fetch_empty, rob_full, memory_busy, head_wait, redirects, issues);
                    if (final_path != 0) $writememh(final_path, dmem.mem);
                    $finish;
                end
            end
        end
    end
endmodule
