// mul_check : reference check for the multipliers, product == a * b.
//   The reference multiply uses Quartus' own * operator (embedded multipliers).
//   mc_ref_q is captured when cap = 1; its inputs have been stable for >= 8 cycles,
//   so board.sdc gives paths into mc_ref_q an 8-cycle multicycle constraint.
module mul_check #(
    parameter int W = 32
) (
    input  logic           clk,
    input  logic           cap,
    input  logic [W-1:0]   a,
    input  logic [W-1:0]   b,
    input  logic [2*W-1:0] product,
    output logic           ok
);
    logic [2*W-1:0] prod, mc_ref_q;

    assign prod = a * b;   // W x W -> 2W multiply

    always_ff @(posedge clk) begin
        if (cap) mc_ref_q <= prod;
        ok <= (product == mc_ref_q);
    end
endmodule
