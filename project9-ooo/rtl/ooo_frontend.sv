`default_nettype none
import ooo_types::*;
// Up to four instructions from one resident 16-byte line. Word-memory fallback
// returns one instruction. Consume only a prefix; a predicted taken control
// truncates the packet. Prediction snapshots belong to the accepted request.
module ooo_frontend #(parameter RESET_ADDR=0, PREDICT_EN=1, HYBRID_EN=1, WIDE_EN=1) (
    input wire i_clk, i_rst, i_flush, i_stop,
    input wire [31:0] i_redirect_pc,
    input wire [2:0] i_consume_count,
    input wire i_train,
    input rob_entry_t i_retired,
    output reg [2:0] o_count,
    output wire [3:0][$bits(fetch_t)-1:0] o_packets,
    input wire i_mem_ready, i_mem_valid, i_mem_line_valid,
    input wire [31:0] i_mem_rdata,
    input wire [127:0] i_mem_line,
    output wire o_mem_ren,
    output wire [31:0] o_mem_addr
);
    reg [31:0] fetch_pc, pending_pc;
    reg pending, discard;
    reg [3:0][31:0] pending_prediction;
    reg [3:0][9:0] pending_index;
    wire [3:0][31:0] prediction;
    wire [3:0][9:0] prediction_index;
    wire control, call_inst, return_inst, rd_link, rs1_link;
    wire [31:0] train_target;
    assign control=i_retired.uop.is_branch || i_retired.uop.is_jal || i_retired.uop.is_jalr;
    assign rd_link=i_retired.uop.rd==1 || i_retired.uop.rd==5;
    assign rs1_link=i_retired.uop.rs1==1 || i_retired.uop.rs1==5;
    assign call_inst=(i_retired.uop.is_jal || i_retired.uop.is_jalr) && rd_link;
    assign return_inst=i_retired.uop.is_jalr && rs1_link && (!rd_link || i_retired.uop.rd!=i_retired.uop.rs1);
    assign train_target=i_retired.uop.is_jalr ? i_retired.result.next_pc : i_retired.uop.pc+i_retired.uop.imm;
    // Identical update state supports four lookup PCs; synthesis may share
    // equivalent table registers while retaining the required read ports.
    branch_predictor #(.ENABLE(PREDICT_EN), .HYBRID_EN(HYBRID_EN)) predictor0 (
        .i_clk(i_clk), .i_rst(i_rst), .i_lookup_pc(fetch_pc+32'd0),
        .o_next_pc(prediction[0]), .o_index(prediction_index[0]),
        .i_update(i_train), .i_pc(i_retired.uop.pc), .i_index(i_retired.uop.predictor_index),
        .i_control(control), .i_branch(i_retired.uop.is_branch),
        .i_taken(i_retired.result.next_pc != i_retired.uop.pc+32'd4),
        .i_call(call_inst), .i_return(return_inst), .i_target(train_target)
    );
    // Identical update state supports four lookup PCs; synthesis may share
    // equivalent table registers while retaining the required read ports.
    branch_predictor #(.ENABLE(PREDICT_EN), .HYBRID_EN(HYBRID_EN)) predictor1 (
        .i_clk(i_clk), .i_rst(i_rst), .i_lookup_pc(fetch_pc+32'd4),
        .o_next_pc(prediction[1]), .o_index(prediction_index[1]),
        .i_update(i_train), .i_pc(i_retired.uop.pc), .i_index(i_retired.uop.predictor_index),
        .i_control(control), .i_branch(i_retired.uop.is_branch),
        .i_taken(i_retired.result.next_pc != i_retired.uop.pc+32'd4),
        .i_call(call_inst), .i_return(return_inst), .i_target(train_target)
    );
    // Identical update state supports four lookup PCs; synthesis may share
    // equivalent table registers while retaining the required read ports.
    branch_predictor #(.ENABLE(PREDICT_EN), .HYBRID_EN(HYBRID_EN)) predictor2 (
        .i_clk(i_clk), .i_rst(i_rst), .i_lookup_pc(fetch_pc+32'd8),
        .o_next_pc(prediction[2]), .o_index(prediction_index[2]),
        .i_update(i_train), .i_pc(i_retired.uop.pc), .i_index(i_retired.uop.predictor_index),
        .i_control(control), .i_branch(i_retired.uop.is_branch),
        .i_taken(i_retired.result.next_pc != i_retired.uop.pc+32'd4),
        .i_call(call_inst), .i_return(return_inst), .i_target(train_target)
    );
    // Identical update state supports four lookup PCs; synthesis may share
    // equivalent table registers while retaining the required read ports.
    branch_predictor #(.ENABLE(PREDICT_EN), .HYBRID_EN(HYBRID_EN)) predictor3 (
        .i_clk(i_clk), .i_rst(i_rst), .i_lookup_pc(fetch_pc+32'd12),
        .o_next_pc(prediction[3]), .o_index(prediction_index[3]),
        .i_update(i_train), .i_pc(i_retired.uop.pc), .i_index(i_retired.uop.predictor_index),
        .i_control(control), .i_branch(i_retired.uop.is_branch),
        .i_taken(i_retired.result.next_pc != i_retired.uop.pc+32'd4),
        .i_call(call_inst), .i_return(return_inst), .i_target(train_target)
    );
    wire response=i_mem_valid && (pending || o_mem_ren);
    wire [31:0] base_pc=pending ? pending_pc : fetch_pc;
    wire [3:0][31:0] predictions=pending ? pending_prediction : prediction;
    wire [3:0][9:0] indices=pending ? pending_index : prediction_index;
    reg [3:0][31:0] words;
    reg [2:0] packet_count;
    reg [31:0] next_fetch_pc;
    fetch_t packet0, packet1, packet2, packet3;
    fetch_t buffer0, buffer1, buffer2, buffer3;
    assign o_packets={buffer3,buffer2,buffer1,buffer0};
    assign o_mem_addr=fetch_pc;
    assign o_mem_ren=!i_rst && !i_flush && !i_stop && !pending &&
                      (o_count==i_consume_count) && i_mem_ready;
    always @(*) begin
        words='0;
        words[0]=i_mem_rdata;
        packet_count=3'd1;
        if (WIDE_EN && i_mem_line_valid) begin
            case (base_pc[3:2])
                0: begin words=i_mem_line; packet_count=4; end
                1: begin words={32'b0,i_mem_line[127:32]}; packet_count=3; end
                2: begin words={64'b0,i_mem_line[127:64]}; packet_count=2; end
                3: begin words={96'b0,i_mem_line[127:96]}; packet_count=1; end
            endcase
        end
        next_fetch_pc=base_pc+{27'b0,packet_count,2'b0};
        if (predictions[0]!=base_pc+32'd4) begin packet_count=1; next_fetch_pc=predictions[0]; end
        else if (packet_count>1 && predictions[1]!=base_pc+32'd8) begin packet_count=2; next_fetch_pc=predictions[1]; end
        else if (packet_count>2 && predictions[2]!=base_pc+32'd12) begin packet_count=3; next_fetch_pc=predictions[2]; end
        else if (packet_count>3 && predictions[3]!=base_pc+32'd16) begin packet_count=4; next_fetch_pc=predictions[3]; end
        packet0.inst=words[0]; packet0.pc=base_pc+32'd0;
        packet0.predicted_next_pc=predictions[0]; packet0.predictor_index=indices[0];
        packet1.inst=words[1]; packet1.pc=base_pc+32'd4;
        packet1.predicted_next_pc=predictions[1]; packet1.predictor_index=indices[1];
        packet2.inst=words[2]; packet2.pc=base_pc+32'd8;
        packet2.predicted_next_pc=predictions[2]; packet2.predictor_index=indices[2];
        packet3.inst=words[3]; packet3.pc=base_pc+32'd12;
        packet3.predicted_next_pc=predictions[3]; packet3.predictor_index=indices[3];
    end
    always @(posedge i_clk) begin
        if (i_rst) begin
            fetch_pc<=RESET_ADDR; pending_pc<=RESET_ADDR; pending<=0; discard<=0;
            pending_prediction<='0; pending_index<='0; o_count<=0;
            buffer0<='0; buffer1<='0; buffer2<='0; buffer3<='0;
        end else if (i_flush) begin
            fetch_pc<=i_redirect_pc; o_count<=0;
            pending<=pending && !i_mem_valid; discard<=pending && !i_mem_valid;
        end else begin
            o_count<=o_count-i_consume_count;
            case (i_consume_count)
                1: begin buffer0<=buffer1; buffer1<=buffer2; buffer2<=buffer3; end
                2: begin buffer0<=buffer2; buffer1<=buffer3; end
                3: buffer0<=buffer3;
                default: begin end
            endcase
            if (o_mem_ren) begin
                pending<=!i_mem_valid; pending_pc<=fetch_pc;
                pending_prediction<=prediction; pending_index<=prediction_index;
            end
            if (pending && i_mem_valid) begin pending<=0; discard<=0; end
            if (response && !discard && !i_stop) begin
                fetch_pc<=next_fetch_pc; o_count<=packet_count;
                buffer0<=packet0; buffer1<=packet1; buffer2<=packet2; buffer3<=packet3;
            end
        end
    end
endmodule
`default_nettype wire
