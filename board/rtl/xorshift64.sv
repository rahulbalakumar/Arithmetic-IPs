// xorshift64 : 64-bit pseudo-random number generator (Marsaglia xorshift, shifts 13/7/17).
//   Period 2^64 - 1. SEED must be non-zero. Advances one step when next = 1.
module xorshift64 #(
    parameter logic [63:0] SEED = 64'h9E37_79B9_7F4A_7C15
) (
    input  logic        clk,
    input  logic        rst,
    input  logic        next,
    output logic [63:0] out
);
    logic [63:0] x, t1, t2, t3;

    always_comb begin
        t1 = x  ^ (x  << 13);
        t2 = t1 ^ (t1 >> 7);
        t3 = t2 ^ (t2 << 17);
    end

    always_ff @(posedge clk)
        if (rst)       x <= SEED;
        else if (next) x <= t3;

    assign out = x;
endmodule
