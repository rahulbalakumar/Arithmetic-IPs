// tb_board : simulates board_top as the board would run it.
//   Phase 1: fault injection off -> every enabled IP must have tests > 0 and 0 errors.
//   Phase 2: fault injection on  -> every enabled IP must report errors.
module tb_board;
    parameter int W      = 32;
    parameter int N      = 3;
    parameter int EN     = 31;
    parameter int CYCLES = 200000;

    logic       CLOCK_50 = 1'b0;
    logic [1:0] KEY      = 2'b11;   // not pressed
    logic [3:0] SW       = 4'b0101; // show all IPs, no fault
    logic [7:0] LED;

    board_top #(.W(W), .N(N), .EN(EN)) dut (.*);

    always #10 CLOCK_50 = ~CLOCK_50; // 50 MHz

    string names [5] = '{"shift-add", "Booth", "restoring", "SRT", "matrix"};
    int    fails = 0;

    task automatic report(input bit expect_errors);
        for (int k = 0; k < 5; k++) begin
            if (!((EN >> k) & 1)) continue;
            $display("  %-10s tests = %8d  errors = %6d", names[k], dut.n_tests[k], dut.n_errors[k]);
            if (dut.n_tests[k] == 0) fails++;
            if (!expect_errors && dut.n_errors[k] != 0) fails++;
            if ( expect_errors && dut.n_errors[k] == 0) fails++;
        end
    endtask

    initial begin
        $display("tb_board: W = %0d, N = %0d, EN = %0d", W, N, EN);
        repeat (CYCLES) @(posedge CLOCK_50);
        $display("Fault injection OFF (LED = %b):", LED);
        report(0);

        KEY[0] = 1'b0; repeat (5) @(posedge CLOCK_50); KEY[0] = 1'b1;   // press KEY0
        SW[3]  = 1'b1;                                                    // fault on
        repeat (CYCLES / 4) @(posedge CLOCK_50);
        $display("Fault injection ON (LED = %b):", LED);
        report(1);

        if (fails == 0) $display("PASS");
        else            $display("FAIL (%0d problems)", fails);
        $finish;
    end
endmodule
