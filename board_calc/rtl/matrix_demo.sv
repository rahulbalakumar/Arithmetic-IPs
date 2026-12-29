// =============================================================================
// matrix_demo : runs the 3 x 3 systolic matrix multiplier on two built-in matrices
// =============================================================================
// Typing 18 numbers on 4 switches would take too long, so the matrices are built in.
// SW3 in the PICK step chooses which pair (preset):
//
//   preset 0 : A = | 1 2 3 |   B = | 9 8 7 |   C = |  30  24  18 |
//                  | 4 5 6 |       | 6 5 4 |       |  84  69  54 |
//                  | 7 8 9 |       | 3 2 1 |       | 138 114  90 |   (the a.txt x b.txt demo)
//
//   preset 1 : the same A times the identity matrix, so C = A.
//
// Every entry of both results is at most 138, so each fits on the 8 LEDs.
//
// Feeding (the same as the testbenches): in cycle t = 0, 1, 2 after start, put
// column t of A on row_in and row t of B on col_in. Cycle 0 is the start cycle
// itself. The systolic array skews the inputs internally; done comes 3N-2 = 7 cycles
// after start.
//
// After done, c_sel_val shows entry C[sel / 3][sel % 3]: sel = 0..8 in row order
// (0 = C00, 1 = C01, 2 = C02, 3 = C10, ... 8 = C22). Other sel values show 0.
// =============================================================================
module matrix_demo #(
    parameter int N      = 3,
    parameter int DATA_W = 8
) (
    input  logic       clk,
    input  logic       rstn,       // the matrix IP uses an active-low reset
    input  logic       start,      // one-cycle start pulse
    input  logic       preset,     // 0: A x B example, 1: A x identity
    input  logic [3:0] sel,        // which entry of C to show (0..8)
    output logic       done,
    output logic [7:0] c_sel_val   // low 8 bits of the chosen entry
);
    localparam int ACC_W = 2*DATA_W + $clog2(N);

    // ---- the built-in matrices, as functions of the row and column -----------------
    // A[i][k] = 3i + k + 1                 -> 1..9 row by row
    function automatic logic [DATA_W-1:0] mat_a(input int i, input int k);
        return DATA_W'(N*i + k + 1);
    endfunction

    // preset 0: B[k][j] = 9 - 3k - j       -> 9 8 7 / 6 5 4 / 3 2 1
    // preset 1: B[k][j] = 1 if k == j     -> identity
    function automatic logic [DATA_W-1:0] mat_b(input logic p, input int k, input int j);
        if (p) return (k == j) ? DATA_W'(1) : DATA_W'(0);
        else   return DATA_W'(N*N - N*k - j);
    endfunction

    // ---- feeding counter: which column / row (t) to send this cycle ----------------
    logic [1:0] t;          // 1, 2 during the feeding cycles after start
    logic       feeding;    // 1 in the cycles after start that still send data

    always_ff @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            t       <= '0;
            feeding <= 1'b0;
        end else if (start) begin
            t       <= 2'd1;              // cycle 0 sent t = 0, next is t = 1
            feeding <= 1'b1;
        end else if (feeding) begin
            if (t == 2'(N - 1)) feeding <= 1'b0;  // t = N-1 was the last column/row
            else                t <= t + 2'd1;
        end
    end

    // ---- the data sent into the array this cycle ------------------------------------
    logic [N-1:0][DATA_W-1:0] row_in, col_in;
    always_comb begin
        for (int x = 0; x < N; x++) begin
            if (start) begin                       // cycle 0: column 0 of A, row 0 of B
                row_in[x] = mat_a(x, 0);
                col_in[x] = mat_b(preset, 0, x);
            end else if (feeding) begin            // cycles 1 .. N-1: column t, row t
                row_in[x] = mat_a(x, int'(t));
                col_in[x] = mat_b(preset, int'(t), x);
            end else begin                         // otherwise send zeros
                row_in[x] = '0;
                col_in[x] = '0;
            end
        end
    end

    // ---- the systolic matrix multiplier (your RTL, unchanged) -----------------------
    logic [N-1:0][N-1:0][ACC_W-1:0] acc;

    systolic_matmul #(.N(N), .DATA_W(DATA_W)) u_mm (
        .clk(clk), .rstn(rstn), .start(start),
        .row_in(row_in), .col_in(col_in),
        .acc(acc), .busy(), .done(done)
    );

    // ---- choose one entry of C for the LEDs -----------------------------------------
    always_comb begin
        c_sel_val = 8'h00;
        for (int i = 0; i < N; i++)
            for (int j = 0; j < N; j++)
                if (sel == 4'(N*i + j)) c_sel_val = acc[i][j][7:0];
    end
endmodule
