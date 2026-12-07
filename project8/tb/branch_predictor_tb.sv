`timescale 1ns/1ps
module branch_predictor_tb;
    reg clk=0, rst=1;
    always #5 clk=~clk;
    reg [31:0] lookup_pc=0, update_pc=0, target=0;
    reg [9:0] index=0;
    reg update=0, control=0, branch=0, taken=0;
    wire [31:0] next_pc, disabled_next_pc;
    wire [9:0] lookup_index;
    branch_predictor dut (
        .i_clk(clk), .i_rst(rst), .i_lookup_pc(lookup_pc),
        .o_next_pc(next_pc), .o_index(lookup_index),
        .i_update(update), .i_pc(update_pc), .i_index(index),
        .i_control(control), .i_branch(branch), .i_taken(taken), .i_call(1'b0), .i_return(1'b0), .i_target(target)
    );
    branch_predictor #(.ENABLE(0)) disabled (
        .i_clk(clk), .i_rst(rst), .i_lookup_pc(lookup_pc),
        .o_next_pc(disabled_next_pc), .o_index(),
        .i_update(update), .i_pc(update_pc), .i_index(index),
        .i_control(control), .i_branch(branch), .i_taken(taken), .i_call(1'b0), .i_return(1'b0), .i_target(target)
    );
    task train(input [31:0] pc, input [7:0] saved_index,
               input is_branch, input is_taken, input [31:0] dest);
        @(negedge clk);
        update=1; update_pc=pc; index=saved_index;
        control=1; branch=is_branch; taken=is_taken; target=dest;
        @(negedge clk); update=0;
    endtask
    initial begin
        repeat(2) @(negedge clk);
        rst=0;
        #1;
        if (next_pc!==4) $fatal(1,"cold BTB prediction");
        // Unconditional targets work independently of the direction counters.
        train(0,0,0,1,32'h80);
        #1;
        if (next_pc!==32'h80) $fatal(1,"unconditional target");
        // Same direct-map slot, different full PC tag must not produce a hit.
        lookup_pc=32'h100;
        #1;
        if (next_pc!==32'h104) $fatal(1,"BTB tag alias");
        train(32'h100,8'd9,1,1,32'h200);
        // Update the captured table index rather than the current gshare lookup.
        if ({dut.global_hi[9],dut.global_lo[9]}!==2'b10) $fatal(1,"saved index update");
        train(32'h100,8'd9,1,1,32'h200);
        train(32'h100,8'd9,1,1,32'h200);
        if ({dut.global_hi[9],dut.global_lo[9]}!==2'b11) $fatal(1,"taken saturation");
        train(32'h100,8'd9,1,0,32'h200);
        train(32'h100,8'd9,1,0,32'h200);
        train(32'h100,8'd9,1,0,32'h200);
        train(32'h100,8'd9,1,0,32'h200);
        if ({dut.global_hi[9],dut.global_lo[9]}!==2'b00) $fatal(1,"not-taken saturation");
        // Recover a stale target when a non-control instruction resolves at its PC.
        train(0,0,0,1,32'h80);
        @(negedge clk); update=1; update_pc=0; control=0;
        @(negedge clk); update=0; lookup_pc=0;
        #1;
        if (next_pc!==4) $fatal(1,"stale BTB invalidation");
        if (disabled_next_pc!==4) $fatal(1,"disabled predictor");
        rst=1;
        @(negedge clk); rst=0;
        #1;
        if (dut.history!==0 || dut.valid!==0 || (dut.global_hi!==256'b0 || dut.global_lo!=={256{1'b1}}))
            $fatal(1,"reset metadata");
        $display("PASS: BTB tags, counter saturation, saved-index training, invalidation, disable/reset");
        $finish;
    end
endmodule
