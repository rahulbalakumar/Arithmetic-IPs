// board_top : DE0-Nano self-test of all five Arithmetic IPs.
//
//   All enabled IPs are tested continuously and in parallel. The switches only
//   choose which IP's status the LEDs show.
//
//   SW[2:0] : 0 shift-add | 1 Booth | 2 restoring | 3 SRT | 4 matrix | 5-7 all IPs
//   SW[3]   : fault injection (flips one result bit of every IP -> FAIL must light)
//   KEY0    : reset, restarts all tests
//   KEY1    : hold to show the test count on the LEDs, in units of 2^20 (~1.05 million)
//
//   LED0 : heartbeat (clock running)      LED1 : PASS (tests > 0 and no errors)
//   LED2 : FAIL (at least one error)      LED3 : activity (toggles every 2^18 tests)
//   LED[6:4] : selected IP (SW[2:0])      LED7 : fault injection on
//
//   Parameters: W = operand width of the four mul/div IPs, N = matrix size,
//   EN = which IPs are built (bit 0 shift-add, 1 Booth, 2 restoring, 3 SRT, 4 matrix).
module board_top #(
    parameter int W  = 32,
    parameter int N  = 3,
    parameter int EN = 31
) (
    input  logic       CLOCK_50,
    input  logic [1:0] KEY,
    input  logic [3:0] SW,
    output logic [7:0] LED
);
    logic clk, rst, rstn;
    assign clk = CLOCK_50;

    reset_sync u_rst (.clk(clk), .key_n(KEY[0]), .rst(rst), .rstn(rstn));

    // ---- synchronise the switches and KEY1 ----
    logic [3:0] sw_s1, sw_s2;
    logic [1:0] key1_s;
    always_ff @(posedge clk) begin
        sw_s1  <= SW;
        sw_s2  <= sw_s1;
        key1_s <= {key1_s[0], KEY[1]};
    end
    logic [2:0] sel;
    logic       fault, show_count;
    assign sel        = sw_s2[2:0];
    assign fault      = sw_s2[3];
    assign show_count = ~key1_s[1];

    // ---- the five harnesses ----
    wire [31:0] n_tests  [5];
    wire [15:0] n_errors [5];

    generate
        if (((EN >> 0) & 1) != 0) begin : g_shiftadd
            harness_mul #(.W(W), .BOOTH(1'b0), .SEED(64'h0000_0000_0000_1111)) u_h (
                .clk(clk), .rst(rst), .fault(fault), .n_tests(n_tests[0]), .n_errors(n_errors[0]));
        end else begin : g_no_shiftadd
            assign n_tests[0] = '0; assign n_errors[0] = '0;
        end

        if (((EN >> 1) & 1) != 0) begin : g_booth
            harness_mul #(.W(W), .BOOTH(1'b1), .SEED(64'h0000_0000_0000_2222)) u_h (
                .clk(clk), .rst(rst), .fault(fault), .n_tests(n_tests[1]), .n_errors(n_errors[1]));
        end else begin : g_no_booth
            assign n_tests[1] = '0; assign n_errors[1] = '0;
        end

        if (((EN >> 2) & 1) != 0) begin : g_restoring
            harness_div #(.W(W), .SRT(1'b0), .SEED(64'h0000_0000_0000_3333)) u_h (
                .clk(clk), .rst(rst), .fault(fault), .n_tests(n_tests[2]), .n_errors(n_errors[2]));
        end else begin : g_no_restoring
            assign n_tests[2] = '0; assign n_errors[2] = '0;
        end

        if (((EN >> 3) & 1) != 0) begin : g_srt
            harness_div #(.W(W), .SRT(1'b1), .SEED(64'h0000_0000_0000_4444)) u_h (
                .clk(clk), .rst(rst), .fault(fault), .n_tests(n_tests[3]), .n_errors(n_errors[3]));
        end else begin : g_no_srt
            assign n_tests[3] = '0; assign n_errors[3] = '0;
        end

        if (((EN >> 4) & 1) != 0) begin : g_matrix
            mm_harness #(.N(N), .SEED(64'h0000_0000_0000_5555)) u_h (
                .clk(clk), .rst(rst), .fault(fault), .n_tests(n_tests[4]), .n_errors(n_errors[4]));
        end else begin : g_no_matrix
            assign n_tests[4] = '0; assign n_errors[4] = '0;
        end
    endgenerate

    // ---- status of the selected IP, or of all enabled IPs (sel = 5..7) ----
    logic        pass, fail;
    logic [31:0] tests_sel;
    always_comb begin
        pass      = 1'b1;
        fail      = 1'b0;
        tests_sel = '0;
        if (sel < 3'd5) begin
            tests_sel = n_tests[sel];
            pass      = (n_tests[sel] != '0) && (n_errors[sel] == '0);
            fail      = (n_errors[sel] != '0);
        end else begin
            for (int k = 0; k < 5; k++) begin
                if (((EN >> k) & 1) != 0) begin
                    if (n_tests[k] == '0 || n_errors[k] != '0) pass = 1'b0;
                    if (n_errors[k] != '0)                     fail = 1'b1;
                    if (n_tests[k] > tests_sel)                tests_sel = n_tests[k];
                end
            end
        end
    end

    logic [24:0] hb;
    always_ff @(posedge clk) hb <= hb + 25'd1;

    logic [7:0] count_led;
    assign count_led = (tests_sel[31:28] != '0) ? 8'hFF : tests_sel[27:20];

    always_ff @(posedge clk) begin
        if (show_count) LED <= count_led;
        else            LED <= {fault, sel, tests_sel[18], fail, pass, hb[24]};
    end
endmodule
