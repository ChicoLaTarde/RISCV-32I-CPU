`timescale 1ns/1ps
module hybrid_predictor_tb;
    reg clk=0,rst=1,update=0,branch=0,control=1,taken=1,call_op=0,return_op=0;
    reg [31:0] lookup=0,pc=0,target=0;
    reg [9:0] index=0;
    wire [31:0] prediction;
    integer n;
    always #5 clk=~clk;
    branch_predictor dut (
        .i_clk(clk),.i_rst(rst),.i_lookup_pc(lookup),.o_next_pc(prediction),.o_index(),
        .i_update(update),.i_pc(pc),.i_index(index),.i_control(control),.i_branch(branch),
        .i_taken(taken),.i_call(call_op),.i_return(return_op),.i_target(target)
    );
    task train(input [31:0] address,input is_call,input is_return);
        @(negedge clk);pc=address;target=32'h800;branch=0;
        call_op=is_call;return_op=is_return;update=1;
        @(negedge clk);update=0;
    endtask
    initial begin
        repeat(2) @(negedge clk);rst=0;
        // Captured predictions disagree: reward whichever predicted the outcome.
        @(negedge clk);update=1;branch=1;pc=0;index={2'b01,8'h7a};taken=1;
        @(negedge clk);update=0;
        if ({dut.chooser_hi[0],dut.chooser_lo[0]}!==2'b10) $fatal(1,"chooser did not reward gshare");
        @(negedge clk);update=1;taken=0;
        @(negedge clk);update=0;branch=0;
        if ({dut.chooser_hi[0],dut.chooser_lo[0]}!==2'b01) $fatal(1,"chooser did not reward bimodal");
        train(32'h100,1,0);train(32'h204,1,0);train(32'h308,0,1);
        lookup=32'h308;#1;
        if (prediction!==32'h104 || dut.stack_count!==1) $fatal(1,"nested return prediction");
        train(32'h40c,1,0);lookup=32'h308;#1;
        if (prediction!==32'h410) $fatal(1,"RAS must override a stale BTB return target");
        train(32'h510,1,1);lookup=32'h308;#1;
        if (prediction!==32'h514 || dut.stack_count!==2) $fatal(1,"coroutine pop/push");
        for(n=0;n<20;n=n+1) train(32'h308,0,1);
        if(dut.stack_count!==0) $fatal(1,"RAS underflow");
        for(n=0;n<20;n=n+1) train(32'h40c,1,0);
        if(dut.stack_count!==16) $fatal(1,"RAS overflow bound");
        repeat(2) @(negedge clk);
        if(dut.stack_count!==16) $fatal(1,"RAS trained without update enable");
        rst=1;@(negedge clk);rst=0;#1;
        if(dut.stack_count!==0) $fatal(1,"RAS reset");
        $display("PASS: tournament chooser, nested RAS, dynamic return targets, coroutine, bounds and reset");
        $finish;
    end
endmodule
