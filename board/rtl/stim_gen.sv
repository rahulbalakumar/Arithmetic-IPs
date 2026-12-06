// stim_gen : operand generator for the multiplier and divider harnesses.
//   Phase 1: the 9 x 9 corner pairs used by the simulation testbenches
//            (0, 1, 2, 3, MSB-1, MSB, MSB+1, all ones - 1, all ones).
//   Phase 2: random pairs forever. For dividers (DIV = 1) the divisor is shifted
//            right by a random amount so that every leading-zero count s is tested.
//   a and b stay constant until next = 1.
module stim_gen #(
    parameter int          W    = 32,
    parameter bit          DIV  = 1'b0,
    parameter logic [63:0] SEED = 64'h0000_0000_0000_0001
) (
    input  logic         clk,
    input  logic         rst,
    input  logic         next,
    output logic [W-1:0] a,
    output logic [W-1:0] b
);
    localparam int NW  = (W + 63) / 64;  // 64-bit random words per operand
    localparam int SHW = $clog2(W);      // bits of the random shift amount

    logic [NW*64-1:0] ra, rb;
    logic [63:0]      rs;

    genvar g;
    generate
        for (g = 0; g < NW; g++) begin : g_rng
            xorshift64 #(.SEED(SEED ^ 64'h0123_4567_89AB_CDEF ^ (64'(g + 1) << 40))) u_ra (
                .clk(clk), .rst(rst), .next(next), .out(ra[g*64 +: 64]));
            xorshift64 #(.SEED(SEED ^ 64'hFEDC_BA98_7654_3210 ^ (64'(g + 1) << 48))) u_rb (
                .clk(clk), .rst(rst), .next(next), .out(rb[g*64 +: 64]));
        end
    endgenerate

    xorshift64 #(.SEED(SEED ^ 64'hA5A5_5A5A_C3C3_3C3C)) u_rs (
        .clk(clk), .rst(rst), .next(next), .out(rs));

    // ---- corner values ----
    localparam logic [W-1:0] MSB  = {1'b1, {(W-1){1'b0}}};
    localparam logic [W-1:0] ONES = {W{1'b1}};

    function automatic logic [W-1:0] corner(input logic [3:0] k);
        case (k)
            4'd0:    corner = '0;
            4'd1:    corner = W'(1);
            4'd2:    corner = W'(2);
            4'd3:    corner = W'(3);
            4'd4:    corner = MSB - W'(1);
            4'd5:    corner = MSB;
            4'd6:    corner = MSB + W'(1);
            4'd7:    corner = ONES - W'(1);
            default: corner = ONES;
        endcase
    endfunction

    logic [3:0] i, j;      // corner pair index
    logic       rand_phase;

    always_ff @(posedge clk) begin
        if (rst) begin
            i <= '0; j <= '0; rand_phase <= 1'b0;
        end else if (next && !rand_phase) begin
            if (j == 4'd8) begin
                j <= '0;
                if (i == 4'd8) rand_phase <= 1'b1;
                else           i <= i + 4'd1;
            end else begin
                j <= j + 4'd1;
            end
        end
    end

    logic [W-1:0] ra_w, rb_w;
    assign ra_w = ra[W-1:0];
    assign rb_w = DIV ? (rb[W-1:0] >> rs[SHW-1:0]) : rb[W-1:0];

    assign a = rand_phase ? ra_w : corner(i);
    assign b = rand_phase ? rb_w : corner(j);
endmodule
