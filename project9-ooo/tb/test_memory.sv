// Verification-only ordered memory model: configurable zero/positive latency,
// initiation interval and reproducible backpressure. Stores commit on ready.
module test_memory #(parameter LATENCY=2, INTERVAL=1, RANDOM_READY=0) (
    input wire clk, rst,
    input wire [31:0] addr, wdata,
    input wire ren, wen,
    input wire [3:0] mask,
    output wire ready, valid,
    output wire [31:0] rdata
);
    reg [7:0] mem [0:65535];
    reg [31:0] address_pipe [0:LATENCY];
    reg [LATENCY:0] valid_pipe = 0;
    reg [15:0] lfsr = 16'hbaf1;
    integer wait_cycles = 0;
    integer j;
    wire [31:0] read_addr = LATENCY == 0 ? addr : address_pipe[LATENCY-1];
    assign ready = !rst && wait_cycles == 0 && (!RANDOM_READY || lfsr[0] || lfsr[3]);
    assign valid = !rst && (LATENCY == 0 ? (ren && ready) : valid_pipe[LATENCY-1]);
    assign rdata = {mem[read_addr+3], mem[read_addr+2], mem[read_addr+1], mem[read_addr]};
    always @(posedge clk) begin
        if (rst) begin
            valid_pipe <= 0;
            wait_cycles <= 0;
            lfsr <= 16'hbaf1;
        end else begin
            lfsr <= {lfsr[14:0], lfsr[15]^lfsr[13]^lfsr[12]^lfsr[10]};
            if (wait_cycles != 0) wait_cycles <= wait_cycles - 1;
            if (ren || wen) begin
                if (!ready || (ren && wen) || addr[1:0] != 0 || addr > 65532)
                    $fatal(1, "Invalid backing request: addr=%08x ready=%b", addr, ready);
                wait_cycles <= INTERVAL-1;
            end
            valid_pipe[0] <= ren && ready;
            address_pipe[0] <= addr;
            for (j = 1; j <= LATENCY; j = j + 1) begin
                valid_pipe[j] <= valid_pipe[j-1];
                address_pipe[j] <= address_pipe[j-1];
            end
            if (wen && ready) begin
                if (mask[0]) mem[addr] <= wdata[7:0];
                if (mask[1]) mem[addr+1] <= wdata[15:8];
                if (mask[2]) mem[addr+2] <= wdata[23:16];
                if (mask[3]) mem[addr+3] <= wdata[31:24];
            end
        end
    end
endmodule
