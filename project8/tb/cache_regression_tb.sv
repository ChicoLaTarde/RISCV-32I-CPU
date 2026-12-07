`timescale 1ns/1ps

// Test-only protocol checks and a byte-addressed backing-memory scoreboard.
module cache_regression_tb #(
    parameter LATENCY = 4,
    parameter INTERVAL = 2,
    parameter RANDOM_READY = 0,
    parameter VICTIM_EN = 0,
    parameter ADVANCED_EN = 0,
    parameter WAYS = 4,
    parameter PREFETCH_EN = 1,
    parameter VICTIM_LRU_EN = 1
);
    localparam SIZE = 65536;
    reg clk = 0;
    reg rst = 1;
    always #5 clk = ~clk;

    reg [31:0] req_addr = 0, req_wdata = 0;
    reg [3:0] req_mask = 0;
    reg req_ren = 0, req_wen = 0;
    wire busy;
    wire [31:0] res_rdata;
    wire [31:0] mem_addr, mem_wdata, mem_rdata, model_rdata;
    wire mem_ren, mem_wen, mem_ready, mem_valid, model_ready, model_valid;
    reg [31:0] lfsr = 32'h55212345;
    wire allow_request = !RANDOM_READY || (lfsr[2:0] > 2);
    reg [7:0] fast_mem [0:SIZE-1];
    reg [7:0] expected_mem [0:SIZE-1];

    always @(posedge clk) begin
        if (rst)
            lfsr <= 32'h55212345;
        else
            lfsr <= {lfsr[30:0], lfsr[31] ^ lfsr[21] ^ lfsr[1] ^ lfsr[0]};
        if (LATENCY == 0 && !rst && mem_wen) begin
            fast_mem[mem_addr] <= mem_wdata[7:0];
            fast_mem[mem_addr+1] <= mem_wdata[15:8];
            fast_mem[mem_addr+2] <= mem_wdata[23:16];
            fast_mem[mem_addr+3] <= mem_wdata[31:24];
        end
    end

    // Preserve and use the supplied multi-cycle model unchanged. The fast
    // path separately tests simultaneous request/response handling.
    memory #(.SIZE(SIZE), .LATENCY(LATENCY < 2 ? 2 : LATENCY), .INTERVAL(INTERVAL)) backend (
        .i_clk(clk), .i_rst(rst), .o_ready(model_ready), .i_addr(mem_addr),
        .i_ren(LATENCY == 0 ? 1'b0 : mem_ren),
        .i_wen(LATENCY == 0 ? 1'b0 : mem_wen),
        .i_mask(4'b1111), .i_wdata(mem_wdata),
        .o_valid(model_valid), .o_rdata(model_rdata), .o_addr(), .o_wdone()
    );
    assign mem_ready = !rst && allow_request && (LATENCY == 0 || model_ready);
    assign mem_valid = !rst && (LATENCY == 0 ? mem_ren : model_valid);
    assign mem_rdata = !mem_valid ? 32'hxxxxxxxx : LATENCY == 0 ?
                      {fast_mem[mem_addr+3], fast_mem[mem_addr+2],
                       fast_mem[mem_addr+1], fast_mem[mem_addr]} : model_rdata;

    wire background_active;
    generate
        if (ADVANCED_EN) begin : optimized
            cache_advanced #(.WAYS(WAYS), .VICTIM_EN(VICTIM_EN), .PREFETCH_EN(PREFETCH_EN),
                             .VICTIM_LRU_EN(VICTIM_LRU_EN)) dut (
        .i_quiesce(1'b0), .o_idle(),
        .i_clk(clk), .i_rst(rst), .i_mem_ready(mem_ready),
        .o_mem_addr(mem_addr), .o_mem_ren(mem_ren), .o_mem_wen(mem_wen),
        .o_mem_wdata(mem_wdata), .i_mem_rdata(mem_rdata), .i_mem_valid(mem_valid),
        .o_busy(busy), .i_req_addr(req_addr), .i_req_ren(req_ren), .i_req_wen(req_wen),
        .i_read_set(5'b0),
        .i_req_mask(req_mask), .i_req_wdata(req_wdata), .o_res_rdata(res_rdata)
    );
            assign background_active = dut.pf_active;
        end else begin : legacy
    cache #(.VICTIM_EN(VICTIM_EN)) dut (
        .i_clk(clk), .i_rst(rst), .i_mem_ready(mem_ready),
        .o_mem_addr(mem_addr), .o_mem_ren(mem_ren), .o_mem_wen(mem_wen),
        .o_mem_wdata(mem_wdata), .i_mem_rdata(mem_rdata), .i_mem_valid(mem_valid),
        .o_busy(busy), .i_req_addr(req_addr), .i_req_ren(req_ren), .i_req_wen(req_wen),
        .i_req_mask(req_mask), .i_req_wdata(req_wdata), .o_res_rdata(res_rdata)
    );
            assign background_active = 0;
        end
    endgenerate


    reg [159:0] vectors [0:8191];
    reg [31:0] control, expected_word;
    integer command, expected_reads, read_count = 0, write_count = 0;
    integer first_read, first_write, outstanding = 0, active = 0;
    reg [31:0] expected_write_addr [0:8191];
    reg [31:0] expected_write_data [0:8191];
    integer expected_write_count = 0;
    integer cycles = 0, index, count, waits, byte_index;
    integer delayed_writes = 0, immediate_writes = 0;
    reg [4095:0] input_path, final_path, vector_path;

    // Check the memory bus independently of the cache's internal FSM.
    always @(posedge clk) begin
        cycles = cycles + 1;
        if (cycles > 1000000)
            $fatal(1, "global timeout");
        if (rst) begin
            if (mem_ren || mem_wen)
                $fatal(1, "request during reset");
            outstanding = 0;
        end else begin
            if ((mem_ren || mem_wen) && !mem_ready)
                $fatal(1, "request without ready");
            if (mem_ren && mem_wen)
                $fatal(1, "simultaneous memory read/write");
            if ((mem_ren || mem_wen) && (mem_addr[1:0] != 0 || mem_addr >= SIZE))
                $fatal(1, "invalid memory address %h", mem_addr);
            if (mem_ren) begin
                if (!ADVANCED_EN && (!active || expected_reads != 4 || read_count - first_read >= 4))
                    $fatal(1, "unexpected or duplicate refill at vector %0d", index);
                if (!ADVANCED_EN && mem_addr !== ((req_addr & 32'hfffffff0) + ((read_count-first_read) << 2)))
                    $fatal(1, "incorrect refill word/address at vector %0d", index);
                read_count = read_count + 1;
                outstanding = outstanding + 1;
                if (outstanding > 4)
                    $fatal(1, "more than four outstanding refill reads");
            end
            if (mem_valid) begin
                if (outstanding < 1)
                    $fatal(1, "unexpected read response");
                outstanding = outstanding - 1;
            end
            if (mem_wen) begin
                if (write_count >= expected_write_count)
                    $fatal(1, "unexpected or repeated write at vector %0d", index);
                if (mem_addr !== expected_write_addr[write_count] ||
                    mem_wdata !== expected_write_data[write_count])
                    $fatal(1, "bad full-word write at vector %0d: %h got %h expected %h",
                           index, mem_addr, mem_wdata, expected_write_data[write_count]);
                write_count = write_count + 1;
            end
        end
    end

    task automatic drain_writes;
        integer drain_cycles;
        begin
            req_ren = 0;
            req_wen = 0;
            active = 0;
            drain_cycles = 0;
            repeat (2) @(negedge clk);
            while (write_count < expected_write_count || background_active || outstanding != 0) begin
                @(negedge clk);
                #1;
                drain_cycles = drain_cycles + 1;
                if (drain_cycles > 2000)
                    $fatal(1, "buffered stores did not drain");
            end
            repeat (LATENCY + INTERVAL + 4) @(negedge clk);
        end
    endtask

    task automatic reset_cache;
        begin
            req_ren = 0;
            req_wen = 0;
            rst = 1;
            #1;
            if (mem_ren || mem_wen)
                $fatal(1, "reset did not suppress requests");
            repeat (2) @(negedge clk);
            rst = 0;
            #1;
            if (busy)
                $fatal(1, "reset did not release busy");
        end
    endtask

    initial begin
        if (!$value$plusargs("INITIAL=%s", input_path) ||
            !$value$plusargs("FINAL=%s", final_path) ||
            !$value$plusargs("VECTORS=%s", vector_path) ||
            !$value$plusargs("COUNT=%d", count))
            $fatal(1, "missing test inputs");
        $readmemh(input_path, backend.mem);
        $readmemh(input_path, fast_mem);
        $readmemh(final_path, expected_mem);
        $readmemh(vector_path, vectors, 0, count-1);
        repeat (3) @(negedge clk);
        rst = 0;
        #1;

        for (index = 0; index < count; index = index + 1) begin
            control = vectors[index][159:128];
            command = control[1:0];
            // Drain committed writes before resetting the memory's pipeline.
            if (command >= 2) begin
                drain_writes();
            end
            req_addr = vectors[index][127:96];
            req_mask = control[7:4];
            req_wdata = vectors[index][95:64];
            expected_word = vectors[index][63:32];
            expected_reads = vectors[index][31:0];
            first_read = read_count;
            first_write = write_count;
            active = command != 2;
            if (command == 1) begin
                expected_write_addr[expected_write_count] = req_addr;
                expected_write_data[expected_write_count] = expected_word;
                expected_write_count = expected_write_count + 1;
            end

            if (command == 2) begin
                reset_cache();
            end else begin
                req_ren = command != 1;
                req_wen = command == 1;
                #1;
                if (!ADVANCED_EN && expected_reads == 4 && !busy)
                    $fatal(1, "miss did not assert busy immediately at vector %0d", index);
                if (!ADVANCED_EN && command == 0 && expected_reads == 0 && (busy || res_rdata !== expected_word))
                    $fatal(1, "read hit was not combinational at vector %0d", index);
                if (!ADVANCED_EN && command == 1 && expected_reads == 0) begin
                    if (mem_ready && busy)
                        $fatal(1, "ready write hit stalled");
                    if (busy) delayed_writes = delayed_writes + 1;
                    else immediate_writes = immediate_writes + 1;
                end
                @(negedge clk);
                req_ren = 0;
                req_wen = 0;
                #1;
                if (command == 3) begin
                    repeat (req_wdata) @(negedge clk);
                    reset_cache();
                end else begin
                    waits = 0;
                    while (busy) begin
                        @(negedge clk);
                        #1;
                        waits = waits + 1;
                        if (waits > 2000)
                            $fatal(1, "transaction timeout at vector %0d", index);
                    end
                    if (res_rdata !== expected_word)
                        $fatal(1, "read/cache update mismatch at vector %0d addr=%h got=%h expected=%h",
                               index, req_addr, res_rdata, expected_word);
                    if (!ADVANCED_EN && read_count - first_read != expected_reads)
                        $fatal(1, "wrong request count at vector %0d: reads %0d expected %0d, writes %0d",
                               index, read_count-first_read, expected_reads, write_count-first_write);
                    if (!ADVANCED_EN && outstanding != 0)
                        $fatal(1, "busy released with a read still outstanding");
                end
            end
            active = 0;
        end

        drain_writes();
        if (write_count != expected_write_count)
            $fatal(1, "missing write-through stores");
        for (byte_index = 0; byte_index < SIZE; byte_index = byte_index + 1) begin
            if ((LATENCY == 0 ? fast_mem[byte_index] : backend.mem[byte_index]) !== expected_mem[byte_index])
                $fatal(1, "backing memory mismatch at byte %0d", byte_index);
        end
        $display("PASS: %0d cache operations; %0d reads, %0d writes; fast/blocked write hits %0d/%0d",
                 count, read_count, write_count, immediate_writes, delayed_writes);
        $finish;
    end
endmodule
