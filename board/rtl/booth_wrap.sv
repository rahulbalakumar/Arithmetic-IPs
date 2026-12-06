// booth_wrap : gives the combinational Booth multiplier a start/done handshake.
//   cycle 0: start, inputs registered | cycle 1: product registered | cycle 2: done
//   Latency = 2 cycles, the same register placement as synth/booth_mul_unsigned_reg.sv.
module booth_wrap #(
    parameter int W = 32
) (
    input  logic           clk,
    input  logic           rst,
    input  logic           start,
    input  logic [W-1:0]   a,
    input  logic [W-1:0]   b,
    output logic [2*W-1:0] product,
    output logic           done
);
    logic [W-1:0]   a_q, b_q;
    logic [2*W-1:0] p_comb;
    logic           d1;

    booth_mul_unsigned #(.WIDTH(W)) u_core (.A(a_q), .B(b_q), .product(p_comb));

    always_ff @(posedge clk) begin
        if (rst) begin
            a_q <= '0; b_q <= '0; product <= '0; d1 <= 1'b0; done <= 1'b0;
        end else begin
            if (start) begin a_q <= a; b_q <= b; end
            product <= p_comb;
            d1      <= start;
            done    <= d1;
        end
    end
endmodule
