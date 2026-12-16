`default_nettype none
import ooo_types::*;
// Precise architectural boundary. A branch changes the fetch stream only
// after every older instruction has committed. Stores have already completed
// at head; terminal retirement additionally drains the shared cache adapters.
module ooo_retire (
    input wire i_rst, i_stopped, i_drain_stall,
    input rob_entry_t i_head,
    output wire o_valid, o_write, o_flush, o_stop, o_drain
);
    assign o_drain = i_head.valid && i_head.done &&
                     (i_head.result.trap || i_head.result.halt) && !i_stopped;
    assign o_valid = !i_rst && !i_stopped && i_head.valid && i_head.done &&
                     !(o_drain && i_drain_stall);
    assign o_stop = o_valid && (i_head.result.trap || i_head.result.halt);
    assign o_write = o_valid && i_head.uop.reg_wen &&
                     i_head.uop.rd != 5'b0 && !i_head.result.trap && !i_head.result.halt;
    assign o_flush = o_valid && (o_stop ||
                     i_head.result.next_pc != i_head.uop.predicted_next_pc);
endmodule
`default_nettype wire
