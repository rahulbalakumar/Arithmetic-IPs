// =============================================================================
// ui_ctrl : the calculator's main state machine
// =============================================================================
// It collects the two 8-bit operands from the switches 4 bits at a time, lets the
// user choose an IP, starts that IP, waits for it to finish and then shows the
// result. Every step advances when KEY1 is pressed (the one-cycle pulse "go").
//
//   State        On "go" (KEY1) it ...                         then goes to
//   ----------   --------------------------------------------  ------------
//   ENTER_A_HI   stores SW[3:0] as A[7:4]                       ENTER_A_LO
//   ENTER_A_LO   stores SW[3:0] as A[3:0]                       ENTER_B_HI
//   ENTER_B_HI   stores SW[3:0] as B[7:4]                       ENTER_B_LO
//   ENTER_B_LO   stores SW[3:0] as B[3:0]                       PICK
//   PICK         stores SW[2:0] as the IP (0-4; 5-7 ignored),   RUN
//                SW[3] as the matrix preset, and starts the IP
//   RUN          (no button) waits for the IP's done pulse      SHOW
//   SHOW         keeps A and B                                  PICK
//
// KEY0 (reset) returns to ENTER_A_HI and clears A and B.
//
// The start pulse is registered: it is high in the first cycle of RUN. A, B and the
// IP number were stored on the same clock edge, so they are already valid in that
// cycle, which is exactly what every IP's handshake requires (operands valid while
// start is high).
// =============================================================================
module ui_ctrl
    import calc_pkg::*;
(
    input  logic        clk,
    input  logic        rst,
    input  logic        go,          // KEY1 press, one cycle long (from btn_pulse)
    input  logic [3:0]  sw,          // synchronised switches
    input  logic        ip_done,     // done pulse of the selected IP

    output calc_state_t state,       // current step, for the LED display
    output logic [7:0]  a,           // operand A (multiplicand / dividend)
    output logic [7:0]  b,           // operand B (multiplier / divisor)
    output logic [2:0]  ip_sel,      // chosen IP: 0 shift-add, 1 Booth, 2 restoring, 3 SRT, 4 matrix
    output logic        mat_preset,  // matrix inputs: 0 = a.txt x b.txt, 1 = A x identity
    output logic        start        // one-cycle start pulse for the chosen IP
);

    always_ff @(posedge clk) begin
        if (rst) begin
            state      <= ENTER_A_HI;
            a          <= '0;
            b          <= '0;
            ip_sel     <= IP_SHIFTADD;
            mat_preset <= 1'b0;
            start      <= 1'b0;
        end else begin
            start <= 1'b0;                         // default: start is a single-cycle pulse

            case (state)
                // ---- operand entry: one nibble per KEY1 press --------------------
                ENTER_A_HI: if (go) begin a[7:4] <= sw; state <= ENTER_A_LO; end
                ENTER_A_LO: if (go) begin a[3:0] <= sw; state <= ENTER_B_HI; end
                ENTER_B_HI: if (go) begin b[7:4] <= sw; state <= ENTER_B_LO; end
                ENTER_B_LO: if (go) begin b[3:0] <= sw; state <= PICK;       end

                // ---- choose the IP and start it ----------------------------------
                PICK: begin
                    if (go && sw[2:0] <= IP_MATRIX) begin   // 5, 6, 7 are not IPs: ignored
                        ip_sel     <= sw[2:0];
                        mat_preset <= sw[3];
                        start      <= 1'b1;                 // high in the next cycle (RUN)
                        state      <= RUN;
                    end
                end

                // ---- wait for the chosen IP to finish -----------------------------
                // Done is checked only after the start cycle (start is 0 again), so a
                // done pulse can never be confused with the cycle in which we started.
                RUN: if (!start && ip_done) state <= SHOW;

                // ---- show results; KEY1 runs another IP on the same A and B -------
                SHOW: if (go) state <= PICK;

                default: state <= ENTER_A_HI;
            endcase
        end
    end
endmodule
