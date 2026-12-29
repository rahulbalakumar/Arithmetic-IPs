// =============================================================================
// ip_bank : the four multiplier/divider IPs side by side, at 8 bits
// =============================================================================
// All four IPs see the same operands A and B. Only the IP chosen by ip_sel gets the
// start pulse, so only that one runs. Its done pulse and its results are then chosen
// by multiplexers, so the rest of the design never needs to know which IP ran.
//
//   ip_sel | IP              | res_lo          | res_hi           | dbz
//   -------+-----------------+-----------------+------------------+-------------
//     0    | mul_top         | product[7:0]    | product[15:8]    | 0
//     1    | booth_wrap      | product[7:0]    | product[15:8]    | 0
//     2    | div_top         | quotient        | remainder        | div_by_zero
//     3    | srt_top         | quotient        | remainder        | div_by_zero
//    4-7   | (matrix: not here, see matrix_demo)  all outputs 0
//
// The IPs are your project's RTL, unchanged; only WIDTH is set to 8 so that every
// result fits on the 8 LEDs (the 16-bit product is shown as two bytes).
// =============================================================================
module ip_bank
    import calc_pkg::*;
#(
    parameter int W = 8
) (
    input  logic         clk,
    input  logic         rst,
    input  logic [2:0]   ip_sel,  // which IP gets the start pulse
    input  logic         start,   // one-cycle start pulse
    input  logic [W-1:0] a,       // multiplicand / dividend
    input  logic [W-1:0] b,       // multiplier / divisor

    output logic         done,    // done pulse of the selected IP
    output logic [W-1:0] res_lo,  // product low byte, or quotient
    output logic [W-1:0] res_hi,  // product high byte, or remainder
    output logic         dbz      // divide by zero (dividers only)
);
    // ---- outputs of each IP ------------------------------------------------------
    logic [2*W-1:0] p_sa, p_bo;              // products
    logic [W-1:0]   q_rd, r_rd, q_srt, r_srt; // quotients and remainders
    logic           d_sa, d_bo, d_rd, d_srt;  // done pulses
    logic           z_rd, z_srt;              // divide-by-zero flags

    // ---- the four IPs, each started only when it is the selected one --------------
    mul_top #(.WIDTH(W)) u_shiftadd (
        .clk(clk), .rst(rst), .start(start && ip_sel == IP_SHIFTADD),
        .multiplicand(a), .multiplier(b),
        .product(p_sa), .done(d_sa), .busy()
    );

    booth_wrap #(.W(W)) u_booth (
        .clk(clk), .rst(rst), .start(start && ip_sel == IP_BOOTH),
        .a(a), .b(b),
        .product(p_bo), .done(d_bo)
    );

    div_top #(.WIDTH(W)) u_restoring (
        .clk(clk), .rst(rst), .start(start && ip_sel == IP_RESTORING),
        .dividend(a), .divisor(b),
        .quotient(q_rd), .remainder(r_rd), .done(d_rd), .busy(), .div_by_zero(z_rd)
    );

    srt_top #(.WIDTH(W)) u_srt (
        .clk(clk), .rst(rst), .start(start && ip_sel == IP_SRT),
        .dividend(a), .divisor(b),
        .quotient(q_srt), .remainder(r_srt), .done(d_srt), .busy(), .div_by_zero(z_srt)
    );

    // ---- pick the selected IP's done pulse and results -----------------------------
    always_comb begin
        // defaults (also used for ip_sel = 4..7)
        done   = 1'b0;
        res_lo = '0;
        res_hi = '0;
        dbz    = 1'b0;

        case (ip_sel)
            IP_SHIFTADD:  begin done = d_sa;  res_lo = p_sa[W-1:0]; res_hi = p_sa[2*W-1:W]; end
            IP_BOOTH:     begin done = d_bo;  res_lo = p_bo[W-1:0]; res_hi = p_bo[2*W-1:W]; end
            IP_RESTORING: begin done = d_rd;  res_lo = q_rd;  res_hi = r_rd;  dbz = z_rd;  end
            IP_SRT:       begin done = d_srt; res_lo = q_srt; res_hi = r_srt; dbz = z_srt; end
            default: ;
        endcase
    end
endmodule
