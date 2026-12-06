// harness_div : endless self-test of one divider.
//   SRT = 0 : restoring divider (div_top), expected latency W + 1
//   SRT = 1 : SRT divider (srt_top),       expected latency s + 5 (2 for divide by zero),
//             s = leading zeros of the divisor, found with the SRT folder's lzc
//   fault = 1 flips quotient bit 0 before the check.
module harness_div #(
    parameter int          W    = 32,
    parameter bit          SRT  = 1'b0,
    parameter logic [63:0] SEED = 64'h2
) (
    input  logic        clk,
    input  logic        rst,
    input  logic        fault,
    output logic [31:0] n_tests,
    output logic [15:0] n_errors
);
    logic                 next, start, done, cap, ok, dbz;
    logic [W-1:0]         n, d, q, r, q_chk;
    logic [$clog2(W)-1:0] lz;
    logic [15:0]          exp_lat;

    stim_gen #(.W(W), .DIV(1'b1), .SEED(SEED)) u_stim (
        .clk(clk), .rst(rst), .next(next), .a(n), .b(d));

    generate
        if (SRT) begin : g_srt
            srt_top #(.WIDTH(W)) u_dut (
                .clk(clk), .rst(rst), .start(start), .dividend(n), .divisor(d),
                .quotient(q), .remainder(r), .done(done), .busy(), .div_by_zero(dbz));
            lzc #(.WIDTH(W)) u_lzc (.x(d), .count(lz), .zero());
            assign exp_lat = (d == '0) ? 16'd2 : 16'(lz) + 16'd5;
        end else begin : g_restoring
            div_top #(.WIDTH(W)) u_dut (
                .clk(clk), .rst(rst), .start(start), .dividend(n), .divisor(d),
                .quotient(q), .remainder(r), .done(done), .busy(), .div_by_zero(dbz));
            assign lz      = '0;
            assign exp_lat = 16'(W + 1);
        end
    endgenerate

    assign q_chk = q ^ W'(fault);

    div_check #(.W(W)) u_chk (
        .clk(clk), .cap(cap), .n(n), .d(d), .q(q_chk), .r(r), .dbz(dbz), .ok(ok));

    test_ctrl u_ctrl (
        .clk(clk), .rst(rst), .dut_done(done), .exp_lat(exp_lat), .check_ok(ok),
        .dut_start(start), .cap(cap), .next(next), .n_tests(n_tests), .n_errors(n_errors));
endmodule
