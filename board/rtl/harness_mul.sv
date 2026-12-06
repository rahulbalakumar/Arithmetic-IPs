// harness_mul : endless self-test of one multiplier.
//   BOOTH = 0 : shift-add multiplier (mul_top),            expected latency W + 1
//   BOOTH = 1 : Booth multiplier (booth_wrap),              expected latency 2
//   fault = 1 flips product bit 0 before the check (proves the checker catches errors).
module harness_mul #(
    parameter int          W     = 32,
    parameter bit          BOOTH = 1'b0,
    parameter logic [63:0] SEED  = 64'h1
) (
    input  logic        clk,
    input  logic        rst,
    input  logic        fault,
    output logic [31:0] n_tests,
    output logic [15:0] n_errors
);
    logic           next, start, done, cap, ok;
    logic [W-1:0]   a, b;
    logic [2*W-1:0] p, p_chk;

    stim_gen #(.W(W), .DIV(1'b0), .SEED(SEED)) u_stim (
        .clk(clk), .rst(rst), .next(next), .a(a), .b(b));

    generate
        if (BOOTH) begin : g_booth
            booth_wrap #(.W(W)) u_dut (
                .clk(clk), .rst(rst), .start(start), .a(a), .b(b), .product(p), .done(done));
        end else begin : g_shiftadd
            mul_top #(.WIDTH(W)) u_dut (
                .clk(clk), .rst(rst), .start(start), .multiplicand(a), .multiplier(b),
                .product(p), .done(done), .busy());
        end
    endgenerate

    assign p_chk = p ^ (2*W)'(fault);

    mul_check #(.W(W)) u_chk (
        .clk(clk), .cap(cap), .a(a), .b(b), .product(p_chk), .ok(ok));

    localparam logic [15:0] EXP_LAT = BOOTH ? 16'd2 : 16'(W + 1);

    test_ctrl u_ctrl (
        .clk(clk), .rst(rst), .dut_done(done), .exp_lat(EXP_LAT), .check_ok(ok),
        .dut_start(start), .cap(cap), .next(next), .n_tests(n_tests), .n_errors(n_errors));
endmodule
