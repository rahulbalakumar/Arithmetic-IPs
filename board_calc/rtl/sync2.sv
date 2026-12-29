// =============================================================================
// sync2 : two-flip-flop synchroniser for slow asynchronous inputs (the switches)
// =============================================================================
// The slide switches can change at any moment relative to the clock. If a flip-flop
// samples a signal exactly while it changes, its output can hover between 0 and 1
// for a short time (metastability). Passing the signal through two flip-flops gives
// the first one a full clock period to settle, so the rest of the design only ever
// sees a clean 0 or 1. Cost: the switch value arrives 2 clock cycles (40 ns) late,
// which nobody can notice.
// =============================================================================
module sync2 #(
    parameter int WIDTH = 4
) (
    input  logic             clk,
    input  logic [WIDTH-1:0] d,  // raw input from the pins
    output logic [WIDTH-1:0] q   // synchronised copy, safe to use
);
    logic [WIDTH-1:0] stage1;

    always_ff @(posedge clk) begin
        stage1 <= d;       // may go metastable for a moment
        q      <= stage1;  // has had a whole clock period to settle
    end
endmodule
