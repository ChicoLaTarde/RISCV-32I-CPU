`default_nettype none

// Next-line prefetch: two completed lines and one in-flight line.
// Demand/store traffic has priority. Accepted reads drain before cancellation.
module cache_prefetch #(
    parameter ENABLE = 1
) (
    input wire i_clk,
    input wire i_rst,
    input wire i_quiesce,
    input wire i_lookup,
    input wire i_observe,
    input wire i_store,
    input wire i_miss,
    input wire i_writes_empty,
    input wire [27:0] i_key,
    input wire [27:0] i_saved_key,
    output wire o_hit,
    output wire [127:0] o_line,
    output wire o_saved_hit,
    output wire [127:0] o_saved_line,
    input wire i_consume,
    input wire i_consume_saved,

    output wire [27:0] o_probe_key,
    input wire i_probe_hit,
    output reg o_active,
    input wire i_mem_ready,
    input wire i_mem_valid,
    input wire [31:0] i_mem_rdata,
    output wire o_mem_ren,
    output wire [31:0] o_mem_addr
);
    reg [127:0] data [0:1];
    reg [27:0] tags [0:1];
    reg [1:0] valid;
    reg replace_index;
    reg discard, quiesced, candidate_valid, last_valid;
    reg [27:0] candidate, active_key, last_key;
    reg [127:0] fill;
    reg [2:0] sent, received;
    wire index, saved_index;
    wire abort_fill, response, finished, resident;

    assign index = !(valid[0] && tags[0] == i_key);
    assign saved_index = !(valid[0] && tags[0] == i_saved_key);
    assign o_hit = ENABLE && ((valid[0] && tags[0] == i_key) || (valid[1] && tags[1] == i_key));
    assign o_saved_hit = ENABLE && ((valid[0] && tags[0] == i_saved_key) ||
                                   (valid[1] && tags[1] == i_saved_key));
    assign o_line = data[index];
    assign o_saved_line = data[saved_index];
    assign o_probe_key = candidate;
    assign resident = i_probe_hit || (valid[0] && tags[0] == candidate) ||
                                   (valid[1] && tags[1] == candidate);
    assign abort_fill = quiesced || i_quiesce || discard ||
                        (i_miss && i_key != active_key) || (i_store && i_key == active_key);
    assign o_mem_ren = !i_rst && o_active && !abort_fill && sent < 4 &&
                       i_writes_empty && i_mem_ready;
    assign o_mem_addr = {active_key, sent[1:0], 2'b0};
    assign response = o_active && i_mem_valid && ((received < sent) || o_mem_ren);
    assign finished = o_active && ((response && received == 3) ||
                      (abort_fill && received + {2'b0, response} == sent));

    always @(posedge i_clk) begin
        if (i_rst) begin
            valid <= 0;
            replace_index <= 0;
            o_active <= 0;
            discard <= 0;
            quiesced <= 0;
            candidate_valid <= 0;
            last_valid <= 0;
            candidate <= 0;
            active_key <= 0;
            last_key <= 0;
            fill <= 0;
            sent <= 0;
            received <= 0;
        end else begin
            if (i_quiesce) quiesced <= 1;
            // Stay within the same 1-KiB region, including small-memory tests.
            if (i_observe) begin
                last_key <= i_key;
                last_valid <= 1;
                if (last_valid && i_key == last_key + 1'b1 && i_key[5:0] != 6'h3f) begin
                    candidate <= i_key + 1'b1;
                    candidate_valid <= 1;
                end
            end
            if (ENABLE && !quiesced && !i_quiesce && !o_active && candidate_valid &&
                i_lookup && !i_miss && !i_store && i_writes_empty) begin
                candidate_valid <= 0;
                if (!resident) begin
                    o_active <= 1;
                    discard <= 0;
                    active_key <= candidate;
                    sent <= 0;
                    received <= 0;
                end
            end
            if (o_active) begin
                if (abort_fill) discard <= 1;
                if (o_mem_ren) sent <= sent + 1'b1;
                if (response) begin
                    fill[{received[1:0], 5'b0} +: 32] <= i_mem_rdata;
                    received <= received + 1'b1;
                end
                if (finished) begin
                    o_active <= 0;
                    if (!abort_fill && received == 3 && response) begin
                        data[replace_index] <= {i_mem_rdata, fill[95:0]};
                        tags[replace_index] <= active_key;
                        valid[replace_index] <= 1;
                        replace_index <= !replace_index;
                    end
                end
            end
            if (i_consume) valid[index] <= 0;
            if (i_consume_saved) valid[saved_index] <= 0;
            if (i_store) begin
                if (valid[0] && tags[0] == i_key) valid[0] <= 0;
                if (valid[1] && tags[1] == i_key) valid[1] <= 0;
            end
        end
    end
endmodule

`default_nettype wire
