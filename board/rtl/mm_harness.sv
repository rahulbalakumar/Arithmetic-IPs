// mm_harness : endless self-test of the systolic matrix multiplier (8-bit unsigned inputs).
//   Test 0: all 255 (accumulator overflow check)   Test 1: all zero (clear check)
//   Test 2: random A x identity                     Test 3+: random A x random B
//   FILL   (N*N cycles)  load A and B
//   START  (1 cycle)     start = 1, feed A[i][0] / B[0][j]      (latency cycle 0)
//   WAIT                 feed A[i][t] / B[t][j] for t < N, wait for done, count cycles
//   CHECK  (N^3 cycles)  reference C[i][j] = sum_k A[i][k] * B[k][j], one MAC per cycle,
//                        compared with the IP's held acc[i][j]
//   RESULT (1 cycle)     error if any mismatch, timeout or latency != 3N - 2
//   fault = 1 flips bit 0 of acc[0][0] before the check.
module mm_harness #(
    parameter int          N    = 3,
    parameter logic [63:0] SEED = 64'h5
) (
    input  logic        clk,
    input  logic        rst,
    input  logic        fault,
    output logic [31:0] n_tests,
    output logic [15:0] n_errors
);
    localparam int DW      = 8;
    localparam int AW      = 2*DW + $clog2(N);
    localparam int IW      = (N > 1) ? $clog2(N) : 1;  // index width (0 .. N-1)
    localparam int TW      = $clog2(N + 1);             // feed counter width (0 .. N)
    localparam int EXP_LAT = 3*N - 2;
    localparam int TIMEOUT = 16*N + 16;

    logic [DW-1:0] A [N][N];
    logic [DW-1:0] B [N][N];

    logic [N-1:0][DW-1:0]        row_in, col_in;
    logic [N-1:0][N-1:0][AW-1:0] acc;
    logic                        start, done;

    systolic_matmul #(.N(N), .DATA_W(DW)) u_dut (
        .clk(clk), .rstn(~rst), .start(start), .row_in(row_in), .col_in(col_in),
        .acc(acc), .busy(), .done(done));

    logic [63:0] rnd;
    logic        rnd_next;
    xorshift64 #(.SEED(SEED ^ 64'h3C3C_A5A5_0F0F_F0F0)) u_rng (
        .clk(clk), .rst(rst), .next(rnd_next), .out(rnd));

    typedef enum logic [2:0] {FILL, START, WAIT, CHECK, RESULT} state_t;
    state_t        st;
    logic [1:0]    kind;            // 0 all-255, 1 zero, 2 identity, 3 random
    logic [IW-1:0] fi, fj, ci, cj, ck;
    logic [TW-1:0] t;
    logic [15:0]   cnt, lat;
    logic          timed_out, bad;
    logic [AW-1:0] sum;

    assign rnd_next = (st == FILL);
    assign start    = (st == START);

    // ---- operand feed: A[i][t] into row i, B[t][j] into column j, for t = 0 .. N-1 ----
    logic feed_on;
    assign feed_on = (st == START) || (st == WAIT && t < TW'(N));
    always_comb begin
        for (int x = 0; x < N; x++) begin
            row_in[x] = feed_on ? A[x][t[IW-1:0]] : '0;
            col_in[x] = feed_on ? B[t[IW-1:0]][x] : '0;
        end
    end

    // ---- reference MAC for the CHECK phase ----
    logic [AW-1:0] sum_next, dut_val;
    assign sum_next = ((ck == '0) ? '0 : sum) + AW'(A[ci][ck] * B[ck][cj]);
    assign dut_val  = acc[ci][cj] ^ AW'((ci == '0) && (cj == '0) && fault);

    always_ff @(posedge clk) begin
        if (rst) begin
            st <= FILL; kind <= 2'd0; fi <= '0; fj <= '0; ci <= '0; cj <= '0; ck <= '0;
            t <= '0; cnt <= '0; lat <= '0; timed_out <= 1'b0; bad <= 1'b0; sum <= '0;
            n_tests <= '0; n_errors <= '0;
        end else begin
            case (st)
                FILL: begin
                    case (kind)
                        2'd0:    begin A[fi][fj] <= 8'hFF; B[fi][fj] <= 8'hFF; end
                        2'd1:    begin A[fi][fj] <= 8'h00; B[fi][fj] <= 8'h00; end
                        2'd2:    begin A[fi][fj] <= rnd[7:0]; B[fi][fj] <= (fi == fj) ? 8'd1 : 8'd0; end
                        default: begin A[fi][fj] <= rnd[7:0]; B[fi][fj] <= rnd[15:8]; end
                    endcase
                    if (fj == IW'(N-1)) begin
                        fj <= '0;
                        if (fi == IW'(N-1)) begin fi <= '0; st <= START; end
                        else fi <= fi + 1'b1;
                    end else begin
                        fj <= fj + 1'b1;
                    end
                    t <= '0;
                end
                START: begin
                    t <= TW'(1); cnt <= 16'd1; timed_out <= 1'b0; bad <= 1'b0; st <= WAIT;
                end
                WAIT: begin
                    if (t < TW'(N)) t <= t + 1'b1;
                    if (done) begin
                        lat <= cnt; ci <= '0; cj <= '0; ck <= '0; st <= CHECK;
                    end else if (cnt == 16'(TIMEOUT)) begin
                        lat <= cnt; timed_out <= 1'b1; ci <= '0; cj <= '0; ck <= '0; st <= CHECK;
                    end else begin
                        cnt <= cnt + 16'd1;
                    end
                end
                CHECK: begin
                    if (ck == IW'(N-1)) begin
                        if (sum_next != dut_val) bad <= 1'b1;
                        ck <= '0;
                        if (cj == IW'(N-1)) begin
                            cj <= '0;
                            if (ci == IW'(N-1)) st <= RESULT;
                            else ci <= ci + 1'b1;
                        end else begin
                            cj <= cj + 1'b1;
                        end
                    end else begin
                        sum <= sum_next;
                        ck  <= ck + 1'b1;
                    end
                end
                RESULT: begin
                    if (n_tests != 32'hFFFF_FFFF) n_tests <= n_tests + 32'd1;
                    if ((bad || timed_out || lat != 16'(EXP_LAT)) && n_errors != 16'hFFFF)
                        n_errors <= n_errors + 16'd1;
                    if (kind != 2'd3) kind <= kind + 2'd1;
                    st <= FILL;
                end
                default: st <= FILL;
            endcase
        end
    end
endmodule
