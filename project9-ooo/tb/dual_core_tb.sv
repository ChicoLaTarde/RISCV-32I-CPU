`timescale 1ns/1ps
module dual_core_tb #(
    parameter CACHE_EN=1, I0=2, I1=4, D0=9, D1=17, INTERVAL=1, RANDOM_READY=0,
    parameter RESET_ADDR0=0, RESET_ADDR1=256
);
    reg i_clk=0;
    reg [1:0] i_rst=2'b11;
    always #5 i_clk = !i_clk;
    wire [1:0] i_imem_ready;
    wire [1:0] [31:0] o_imem_raddr;
    wire [1:0] o_imem_ren;
    wire [1:0] i_imem_valid;
    wire [1:0] [31:0] i_imem_rdata;
    wire [1:0] i_dmem_ready;
    wire [1:0] [31:0] o_dmem_addr;
    wire [1:0] o_dmem_ren;
    wire [1:0] o_dmem_wen;
    wire [1:0] [31:0] o_dmem_wdata;
    wire [1:0] [3:0] o_dmem_mask;
    wire [1:0] i_dmem_valid;
    wire [1:0] [31:0] i_dmem_rdata;
    wire [1:0] o_retire_valid;
    wire [1:0] [31:0] o_retire_inst;
    wire [1:0] o_retire_trap;
    wire [1:0] o_retire_halt;
    wire [1:0] [4:0] o_retire_rs1_raddr;
    wire [1:0] [4:0] o_retire_rs2_raddr;
    wire [1:0] [31:0] o_retire_rs1_rdata;
    wire [1:0] [31:0] o_retire_rs2_rdata;
    wire [1:0] [4:0] o_retire_rd_waddr;
    wire [1:0] [31:0] o_retire_rd_wdata;
    wire [1:0] [31:0] o_retire_dmem_addr;
    wire [1:0] [3:0] o_retire_dmem_mask;
    wire [1:0] o_retire_dmem_ren;
    wire [1:0] o_retire_dmem_wen;
    wire [1:0] [31:0] o_retire_dmem_rdata;
    wire [1:0] [31:0] o_retire_dmem_wdata;
    wire [1:0] [31:0] o_retire_pc;
    wire [1:0] [31:0] o_retire_next_pc;
    wire [1:0] o_halted;
    dual_core #(.CACHE_EN(CACHE_EN), .RESET_ADDR0(RESET_ADDR0), .RESET_ADDR1(RESET_ADDR1)) dut (
        .i_clk(i_clk),
        .i_rst(i_rst),
        .i_imem_ready(i_imem_ready),
        .o_imem_raddr(o_imem_raddr),
        .o_imem_ren(o_imem_ren),
        .i_imem_valid(i_imem_valid),
        .i_imem_rdata(i_imem_rdata),
        .i_dmem_ready(i_dmem_ready),
        .o_dmem_addr(o_dmem_addr),
        .o_dmem_ren(o_dmem_ren),
        .o_dmem_wen(o_dmem_wen),
        .o_dmem_wdata(o_dmem_wdata),
        .o_dmem_mask(o_dmem_mask),
        .i_dmem_valid(i_dmem_valid),
        .i_dmem_rdata(i_dmem_rdata),
        .o_retire_valid(o_retire_valid),
        .o_retire_inst(o_retire_inst),
        .o_retire_trap(o_retire_trap),
        .o_retire_halt(o_retire_halt),
        .o_retire_rs1_raddr(o_retire_rs1_raddr),
        .o_retire_rs2_raddr(o_retire_rs2_raddr),
        .o_retire_rs1_rdata(o_retire_rs1_rdata),
        .o_retire_rs2_rdata(o_retire_rs2_rdata),
        .o_retire_rd_waddr(o_retire_rd_waddr),
        .o_retire_rd_wdata(o_retire_rd_wdata),
        .o_retire_dmem_addr(o_retire_dmem_addr),
        .o_retire_dmem_mask(o_retire_dmem_mask),
        .o_retire_dmem_ren(o_retire_dmem_ren),
        .o_retire_dmem_wen(o_retire_dmem_wen),
        .o_retire_dmem_rdata(o_retire_dmem_rdata),
        .o_retire_dmem_wdata(o_retire_dmem_wdata),
        .o_retire_pc(o_retire_pc),
        .o_retire_next_pc(o_retire_next_pc),
        .o_halted(o_halted)
    );
    test_memory #(.LATENCY(I0), .INTERVAL(INTERVAL), .RANDOM_READY(RANDOM_READY)) imem0 (
        .clk(i_clk), .rst(i_rst[0]), .addr(o_imem_raddr[0]),
        .ren(o_imem_ren[0]), .wen(1'b0),
        .mask(4'b1111),
        .wdata(32'b0),
        .ready(i_imem_ready[0]), .valid(i_imem_valid[0]), .rdata(i_imem_rdata[0])
    );
    test_memory #(.LATENCY(D0), .INTERVAL(INTERVAL), .RANDOM_READY(RANDOM_READY)) dmem0 (
        .clk(i_clk), .rst(i_rst[0]), .addr(o_dmem_addr[0]),
        .ren(o_dmem_ren[0]), .wen(o_dmem_wen[0]),
        .mask(o_dmem_mask[0]),
        .wdata(o_dmem_wdata[0]),
        .ready(i_dmem_ready[0]), .valid(i_dmem_valid[0]), .rdata(i_dmem_rdata[0])
    );
    test_memory #(.LATENCY(I1), .INTERVAL(INTERVAL), .RANDOM_READY(RANDOM_READY)) imem1 (
        .clk(i_clk), .rst(i_rst[1]), .addr(o_imem_raddr[1]),
        .ren(o_imem_ren[1]), .wen(1'b0),
        .mask(4'b1111),
        .wdata(32'b0),
        .ready(i_imem_ready[1]), .valid(i_imem_valid[1]), .rdata(i_imem_rdata[1])
    );
    test_memory #(.LATENCY(D1), .INTERVAL(INTERVAL), .RANDOM_READY(RANDOM_READY)) dmem1 (
        .clk(i_clk), .rst(i_rst[1]), .addr(o_dmem_addr[1]),
        .ren(o_dmem_ren[1]), .wen(o_dmem_wen[1]),
        .mask(o_dmem_mask[1]),
        .wdata(o_dmem_wdata[1]),
        .ready(i_dmem_ready[1]), .valid(i_dmem_valid[1]), .rdata(i_dmem_rdata[1])
    );
    reg [2047:0] program0, program1, final0, final1;
    integer index, ignored, start_delay, reset_at;
    integer global_cycles=0, settle=0, concurrent_retire=0;
    initial begin
        for (index=0; index<65536; index=index+1) begin
            imem0.mem[index]=0; imem1.mem[index]=0;
            dmem0.mem[index]=0; dmem1.mem[index]=0;
        end
        if (!$value$plusargs("PROGRAM0=%s",program0)) $fatal(1,"Missing program0");
        if (!$value$plusargs("PROGRAM1=%s",program1)) $fatal(1,"Missing program1");
        ignored=$value$plusargs("FINAL0=%s",final0);
        ignored=$value$plusargs("FINAL1=%s",final1);
        start_delay=0; reset_at=0;
        ignored=$value$plusargs("START_DELAY=%d",start_delay);
        ignored=$value$plusargs("RESET_AT=%d",reset_at);
        $readmemh(program0,imem0.mem); $readmemh(program1,imem1.mem);
        repeat (3) @(negedge i_clk);
        i_rst[0]=0;
        repeat (start_delay) @(negedge i_clk);
        i_rst[1]=0;
        if (reset_at != 0) begin
            repeat (reset_at) @(negedge i_clk);
            $display("C1 RESTART");
            i_rst[1]=1;
            repeat (3) @(negedge i_clk);
            i_rst[1]=0;
        end
    end
    integer cycles0=0, retired0=0;
    reg terminal0=0;
    always @(posedge i_clk) begin
        if (i_rst[0]) begin
            cycles0=0; retired0=0; terminal0=0;
        end else begin
            if (!terminal0) cycles0=cycles0+1;
            if (o_retire_valid[0]) begin
                if (terminal0) $fatal(1,"Core 0 retired after terminal");
                retired0=retired0+1;
                $display("C0 RET %08x %08x %x %x %x %08x %x %08x %x %08x %08x",
                    o_retire_pc[0],o_retire_inst[0],o_retire_trap[0],o_retire_halt[0],
                    o_retire_rs1_raddr[0],o_retire_rs1_rdata[0],o_retire_rs2_raddr[0],
                    o_retire_rs2_rdata[0],o_retire_rd_waddr[0],o_retire_rd_wdata[0],o_retire_next_pc[0]);
                $display("C0 MEM %08x %x %x %08x %x %08x %08x",o_retire_pc[0],
                    o_retire_dmem_ren[0],o_retire_dmem_wen[0],o_retire_dmem_addr[0],
                    o_retire_dmem_mask[0],o_retire_dmem_wdata[0],o_retire_dmem_rdata[0]);
                if (o_retire_trap[0] || o_retire_halt[0]) begin
                    terminal0=1;
                    $display("C0 DONE %0d %0d",cycles0,retired0);
                end
            end
            if (terminal0 && o_dmem_wen[0]) $fatal(1,"Core 0 wrote after halt");
            if (dut.core0.core.rob_count > 8) $fatal(1,"Core 0 ROB overflow");
        end
    end
    integer cycles1=0, retired1=0;
    reg terminal1=0;
    always @(posedge i_clk) begin
        if (i_rst[1]) begin
            cycles1=0; retired1=0; terminal1=0;
        end else begin
            if (!terminal1) cycles1=cycles1+1;
            if (o_retire_valid[1]) begin
                if (terminal1) $fatal(1,"Core 1 retired after terminal");
                retired1=retired1+1;
                $display("C1 RET %08x %08x %x %x %x %08x %x %08x %x %08x %08x",
                    o_retire_pc[1],o_retire_inst[1],o_retire_trap[1],o_retire_halt[1],
                    o_retire_rs1_raddr[1],o_retire_rs1_rdata[1],o_retire_rs2_raddr[1],
                    o_retire_rs2_rdata[1],o_retire_rd_waddr[1],o_retire_rd_wdata[1],o_retire_next_pc[1]);
                $display("C1 MEM %08x %x %x %08x %x %08x %08x",o_retire_pc[1],
                    o_retire_dmem_ren[1],o_retire_dmem_wen[1],o_retire_dmem_addr[1],
                    o_retire_dmem_mask[1],o_retire_dmem_wdata[1],o_retire_dmem_rdata[1]);
                if (o_retire_trap[1] || o_retire_halt[1]) begin
                    terminal1=1;
                    $display("C1 DONE %0d %0d",cycles1,retired1);
                end
            end
            if (terminal1 && o_dmem_wen[1]) $fatal(1,"Core 1 wrote after halt");
            if (dut.core1.core.rob_count > 8) $fatal(1,"Core 1 ROB overflow");
        end
    end
    always @(posedge i_clk) begin
        if (i_rst != 2'b11) global_cycles=global_cycles+1;
        if (global_cycles>150000) $fatal(1,"Cluster deadlock");
        if (&o_retire_valid) concurrent_retire=concurrent_retire+1;
        if (&o_halted) begin
            settle=settle+1;
            if (settle==20) begin
                $writememh(final0,dmem0.mem); $writememh(final1,dmem1.mem);
                $display("CLUSTER_DONE %0d %0d",global_cycles-20,concurrent_retire);
                $finish;
            end
        end else settle=0;
    end
endmodule
