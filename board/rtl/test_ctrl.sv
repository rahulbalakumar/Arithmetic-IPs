// test_ctrl : runs one test after another on a start/done IP and counts the results.
//   SETTLE  (8 cycles)  new operands settle
//   START   (1 cycle)   dut_start = 1  (this is cycle 0 for the latency count)
//   WAIT                wait for dut_done, counting cycles (timeout = error)
//   HOLD    (8 cycles)  results settle; lets the checker use an 8-cycle multicycle path
//   CAPTURE (1 cycle)   cap = 1: checker registers its reference
//   CMP     (1 cycle)   checker registers ok
//   RESULT  (1 cycle)   count the test; error if !check_ok, timeout or wrong latency;
//                       next = 1 asks stim_gen for the next operands
module test_ctrl #(
    parameter int TIMEOUT = 4000
) (
    input  logic        clk,
    input  logic        rst,
    input  logic        dut_done,
    input  logic [15:0] exp_lat,   // expected cycles from start to done
    input  logic        check_ok,
    output logic        dut_start,
    output logic        cap,
    output logic        next,
    output logic [31:0] n_tests,
    output logic [15:0] n_errors
);
    typedef enum logic [2:0] {SETTLE, START, WAIT, HOLD, CAPTURE, CMP, RESULT} state_t;
    state_t      st;
    logic [3:0]  wcnt;
    logic [15:0] cnt, lat;
    logic        timed_out;

    always_ff @(posedge clk) begin
        if (rst) begin
            st <= SETTLE; wcnt <= '0; cnt <= '0; lat <= '0; timed_out <= 1'b0;
            n_tests <= '0; n_errors <= '0;
        end else begin
            case (st)
                SETTLE:  if (wcnt == 4'd7) begin wcnt <= '0; st <= START; end
                         else wcnt <= wcnt + 4'd1;
                START:   begin cnt <= 16'd1; timed_out <= 1'b0; st <= WAIT; end
                WAIT:    if (dut_done) begin
                             lat <= cnt; st <= HOLD;
                         end else if (cnt == 16'(TIMEOUT)) begin
                             lat <= cnt; timed_out <= 1'b1; st <= HOLD;
                         end else begin
                             cnt <= cnt + 16'd1;
                         end
                HOLD:    if (wcnt == 4'd7) begin wcnt <= '0; st <= CAPTURE; end
                         else wcnt <= wcnt + 4'd1;
                CAPTURE: st <= CMP;
                CMP:     st <= RESULT;
                RESULT:  begin
                             if (n_tests != 32'hFFFF_FFFF) n_tests <= n_tests + 32'd1;
                             if ((!check_ok || timed_out || lat != exp_lat) && n_errors != 16'hFFFF)
                                 n_errors <= n_errors + 16'd1;
                             st <= SETTLE;
                         end
                default: st <= SETTLE;
            endcase
        end
    end

    assign dut_start = (st == START);
    assign cap       = (st == CAPTURE);
    assign next      = (st == RESULT);
endmodule
