// =============================================================================
// booth_wrap : gives the combinational Booth multiplier a start/done handshake
// =============================================================================
// booth_mul_unsigned has no clock: its product changes as soon as its inputs change.
// To use it like the other IPs, this wrapper registers the inputs and the product:
//
//   cycle 0 : start = 1, A and B are captured into a_q, b_q
//   cycle 1 : the product of a_q x b_q is captured into product
//   cycle 2 : done = 1, product is valid (and stays valid)
//
// Latency = 2 cycles. The register placement is the same as the synthesis wrapper
// synth/booth_mul_unsigned_reg.sv, where the whole multiply is one clock period.
// =============================================================================
module booth_wrap #(
    parameter int W = 8
) (
    input  logic           clk,
    input  logic           rst,
    input  logic           start,
    input  logic [W-1:0]   a,
    input  logic [W-1:0]   b,
    output logic [2*W-1:0] product,
    output logic           done
);
    logic [W-1:0]   a_q, b_q;   // registered operands
    logic [2*W-1:0] p_comb;     // product straight out of the combinational multiplier
    logic           d1;         // start delayed by one cycle

    booth_mul_unsigned #(.WIDTH(W)) u_core (.A(a_q), .B(b_q), .product(p_comb));

    always_ff @(posedge clk) begin
        if (rst) begin
            a_q <= '0; b_q <= '0; product <= '0; d1 <= 1'b0; done <= 1'b0;
        end else begin
            if (start) begin        // capture the operands only when asked
                a_q <= a;
                b_q <= b;
            end
            product <= p_comb;      // product of the stored operands, one cycle later
            d1      <= start;       // start delayed by 1 cycle ...
            done    <= d1;          // ... and by 2 cycles = done
        end
    end
endmodule
