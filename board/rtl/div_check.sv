// div_check : reference check for the dividers without a reference divider.
//   d != 0 : q * d + r == n  and  r < d  and  div_by_zero == 0
//   d == 0 : q == all ones, r == n, div_by_zero == 1   (RISC-V convention)
//   mc_ref_q_* are captured when cap = 1 (8-cycle multicycle path, see board.sdc).
module div_check #(
    parameter int W = 32
) (
    input  logic         clk,
    input  logic         cap,
    input  logic [W-1:0] n,
    input  logic [W-1:0] d,
    input  logic [W-1:0] q,
    input  logic [W-1:0] r,
    input  logic         dbz,
    output logic         ok
);
    logic [2*W-1:0] prod, mc_ref_q_sum;
    logic           mc_ref_q_lt;

    assign prod = q * d;   // W x W -> 2W multiply

    always_ff @(posedge clk) begin
        if (cap) begin
            mc_ref_q_sum <= prod + (2*W)'(r);
            mc_ref_q_lt  <= (r < d);
        end
        if (d == '0) ok <= (q == {W{1'b1}}) && (r == n) && dbz;
        else         ok <= (mc_ref_q_sum == (2*W)'(n)) && mc_ref_q_lt && !dbz;
    end
endmodule
