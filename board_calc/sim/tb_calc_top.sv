// =============================================================================
// tb_calc_top : simulates the whole board calculator by "pressing the buttons"
// =============================================================================
// The testbench drives KEY and SW exactly as you would on the board, then reads the
// LEDs on each result page and compares them with the expected values. It covers
// every row of the demo table (multipliers, dividers, divide by zero, matrix).
//
// DEBOUNCE is set to 4 cycles and BLINK_BIT to 3 so the test runs in microseconds
// instead of seconds; the logic is otherwise identical to the board build.
// Prints PASS if every check matches, FAIL otherwise.
// =============================================================================
`timescale 1ns/1ps
module tb_calc_top;

    logic       CLOCK_50 = 0;
    logic [1:0] KEY = 2'b11;    // buttons released (active-low)
    logic [3:0] SW  = 4'h0;
    logic [7:0] LED;

    calc_top #(.DEBOUNCE(4), .BLINK_BIT(3)) dut (.*);

    always #10 CLOCK_50 = ~CLOCK_50;    // 50 MHz

    int n_checks = 0, n_errors = 0;

    // expected C for matrix preset 0 (a.txt x b.txt), row by row
    int exp0 [9] = '{30, 24, 18, 84, 69, 54, 138, 114, 90};

    // ---- helpers -------------------------------------------------------------------
    task automatic wait_cycles(input int n);
        repeat (n) @(posedge CLOCK_50);
    endtask

    // Press and release KEY1 (held long enough for the debouncer to accept it)
    task automatic press_key1();
        KEY[1] = 1'b0; wait_cycles(20);
        KEY[1] = 1'b1; wait_cycles(20);
    endtask

    // Reset with KEY0, as on the board
    task automatic press_key0();
        KEY[0] = 1'b0; wait_cycles(10);
        KEY[0] = 1'b1; wait_cycles(30);
    endtask

    // Enter one 8-bit number as two nibbles (upper half first)
    task automatic enter_byte(input logic [7:0] v);
        SW = v[7:4]; wait_cycles(4); press_key1();
        SW = v[3:0]; wait_cycles(4); press_key1();
    endtask

    // Choose an IP (and the matrix preset on SW3) and start it
    task automatic run_ip(input logic [2:0] ip, input logic preset = 1'b0);
        SW = {preset, ip}; wait_cycles(4); press_key1();
        wait_cycles(10);                       // every IP finishes well within this
    endtask

    // Set the page switches and compare the LEDs with the expected value
    task automatic check_page(input logic [3:0] page, input logic [7:0] exp, input string what);
        SW = page; wait_cycles(4);
        n_checks++;
        if (LED !== exp) begin
            n_errors++;
            $display("  ERROR %-28s LED = %b (%0d), expected %b (%0d)", what, LED, LED, exp, exp);
        end else
            $display("  ok    %-28s LED = %b (%0d)", what, LED, LED);
    endtask

    // Full check of one multiply or divide on the IP just run
    task automatic check_result(input string name, input logic [7:0] lo, input logic [7:0] hi,
                                input logic [7:0] lat, input logic dbz, input logic [2:0] ip);
        $display("%s", name);
        check_page(4'd0, lo,  "page 0 (low / quotient)");
        check_page(4'd1, hi,  "page 1 (high / remainder)");
        check_page(4'd2, lat, "page 2 (latency)");
        check_page(4'd3, {dbz, 4'b0000, ip}, "page 3 (status)");
    endtask

    // Return to PICK from SHOW (same A and B)
    task automatic again();
        press_key1();
    endtask

    // ---- the tests -----------------------------------------------------------------
    initial begin
        wait_cycles(30);                       // power-on reset finishes
        $display("\n==== Entry screen ====");
        SW = 4'hA; wait_cycles(4);
        n_checks++;
        if (LED !== 8'b1010_0001) begin n_errors++; $display("  ERROR entry screen LED = %b", LED); end
        else $display("  ok    entry screen shows SW and step 0001");

        // A bouncing button: KEY1 chatters faster than the debounce time, then is held.
        // The calculator must move exactly one step (A upper half -> A lower half).
        SW = 4'h0;
        repeat (5) begin KEY[1] = 1'b0; wait_cycles(2); KEY[1] = 1'b1; wait_cycles(2); end
        KEY[1] = 1'b0; wait_cycles(20);
        repeat (5) begin KEY[1] = 1'b1; wait_cycles(2); KEY[1] = 1'b0; wait_cycles(2); end
        KEY[1] = 1'b1; wait_cycles(20);
        n_checks++;
        if (dut.state !== calc_pkg::ENTER_A_LO) begin
            n_errors++; $display("  ERROR bouncing KEY1 moved to state %s", dut.state.name());
        end else $display("  ok    bouncing KEY1 press counted once");
        press_key0();

        // ---------------- 13 x 11 on both multipliers ----------------
        $display("\n==== A = 13, B = 11 ====");
        enter_byte(8'd13); enter_byte(8'd11);
        run_ip(3'd0);
        check_result("shift-add 13 x 11", 8'd143, 8'd0, 8'd9, 1'b0, 3'd0);
        check_page(4'd4, 8'd13, "page 4 (A)");
        check_page(4'd5, 8'd11, "page 5 (B)");
        again(); run_ip(3'd1);
        check_result("Booth 13 x 11", 8'd143, 8'd0, 8'd2, 1'b0, 3'd1);

        // ---------------- 255 x 255 ----------------
        press_key0();
        $display("\n==== A = 255, B = 255 ====");
        enter_byte(8'd255); enter_byte(8'd255);
        run_ip(3'd1);
        check_result("Booth 255 x 255 = 65025", 8'h01, 8'hFE, 8'd2, 1'b0, 3'd1);
        again(); run_ip(3'd0);
        check_result("shift-add 255 x 255", 8'h01, 8'hFE, 8'd9, 1'b0, 3'd0);

        // ---------------- 200 / 7 on both dividers ----------------
        press_key0();
        $display("\n==== A = 200, B = 7 ====");
        enter_byte(8'd200); enter_byte(8'd7);
        run_ip(3'd2);
        check_result("restoring 200 / 7", 8'd28, 8'd4, 8'd9, 1'b0, 3'd2);
        again(); run_ip(3'd3);
        check_result("SRT 200 / 7 (s = 5)", 8'd28, 8'd4, 8'd10, 1'b0, 3'd3);

        // ---------------- SRT latency depends on the divisor ----------------
        press_key0();
        $display("\n==== A = 200, B = 100 ====");
        enter_byte(8'd200); enter_byte(8'd100);
        run_ip(3'd3);
        check_result("SRT 200 / 100 (s = 1)", 8'd2, 8'd0, 8'd6, 1'b0, 3'd3);

        press_key0();
        $display("\n==== A = 100, B = 200 ====");
        enter_byte(8'd100); enter_byte(8'd200);
        run_ip(3'd3);
        check_result("SRT 100 / 200 (s = 0)", 8'd0, 8'd100, 8'd5, 1'b0, 3'd3);

        // ---------------- divide by zero ----------------
        press_key0();
        $display("\n==== A = 13, B = 0 ====");
        enter_byte(8'd13); enter_byte(8'd0);
        run_ip(3'd2);
        check_result("restoring 13 / 0", 8'hFF, 8'd13, 8'd9, 1'b1, 3'd2);
        again(); run_ip(3'd3);
        check_result("SRT 13 / 0", 8'hFF, 8'd13, 8'd2, 1'b1, 3'd3);

        // ---------------- an invalid IP number is ignored ----------------
        again();
        SW = 4'd6; wait_cycles(4); press_key1();
        n_checks++;
        if (dut.state !== calc_pkg::PICK) begin n_errors++; $display("  ERROR IP 6 was accepted"); end
        else $display("  ok    IP 6 ignored, still choosing");

        // ---------------- matrix, preset 0: a.txt x b.txt ----------------
        $display("\n==== Matrix, preset 0 ====");
        run_ip(3'd4, 1'b0);
        for (int k = 0; k < 9; k++)
            check_page(4'(k), 8'(exp0[k]), $sformatf("C%0d%0d", k / 3, k % 3));
        check_page(4'd15, 8'd7, "latency (3N-2)");

        // ---------------- matrix, preset 1: A x identity ----------------
        $display("\n==== Matrix, preset 1 (A x I) ====");
        again(); run_ip(3'd4, 1'b1);
        for (int k = 0; k < 9; k++)
            check_page(4'(k), 8'(k + 1), $sformatf("C%0d%0d", k / 3, k % 3));

        // ---------------- summary ----------------
        $display("\n%0d checks, %0d errors", n_checks, n_errors);
        if (n_errors == 0) $display("PASS"); else $display("FAIL");
        $finish;
    end
endmodule
