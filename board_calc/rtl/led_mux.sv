// =============================================================================
// led_mux : decides what the 8 LEDs show
// =============================================================================
// LED7 is the most significant bit of every number shown.
//
//   State                LEDs [7:4]            LEDs [3:0]
//   -------------------  --------------------  ------------------------------------
//   ENTER_A_HI           live SW[3:0]          0001   (step marker: A, upper half)
//   ENTER_A_LO           live SW[3:0]          0010   (A, lower half)
//   ENTER_B_HI           live SW[3:0]          0100   (B, upper half)
//   ENTER_B_LO           live SW[3:0]          1000   (B, lower half)
//   PICK                 LED7 blinks (ready),  LED[2:0] = IP chosen on SW[2:0]
//                        LED[6:3] off
//   RUN                  all off (lasts only a few clock cycles)
//
//   SHOW, IPs 0-3 (SW[2:0] chooses the page):
//     0 : product[7:0]  or quotient           4 : A (to check what was entered)
//     1 : product[15:8] or remainder          5 : B
//     2 : latency in clock cycles             6, 7 : all off
//     3 : status: LED7 = divide by zero, LED[2:0] = IP number
//
//   SHOW, matrix (SW[3:0] chooses the entry):
//     0..8 : C entries in row order (0 = C00, 1 = C01, ... 8 = C22)
//     15   : latency in clock cycles
//     other: all off
// =============================================================================
module led_mux
    import calc_pkg::*;
(
    input  calc_state_t state,
    input  logic [3:0]  sw,          // synchronised switches
    input  logic        blink,       // slow square wave (about 1.5 Hz) for "ready"
    input  logic [7:0]  a,
    input  logic [7:0]  b,
    input  logic [2:0]  ip_sel,
    input  logic [7:0]  res_lo,      // from ip_bank
    input  logic [7:0]  res_hi,
    input  logic        dbz,
    input  logic [7:0]  latency,     // from lat_count
    input  logic [7:0]  mat_val,     // the matrix entry chosen by SW[3:0]
    output logic [7:0]  led
);
    always_comb begin
        led = 8'h00;   // default: all off

        case (state)
            // ---- operand entry: switches on the left, step marker on the right ----
            ENTER_A_HI: led = {sw, 4'b0001};
            ENTER_A_LO: led = {sw, 4'b0010};
            ENTER_B_HI: led = {sw, 4'b0100};
            ENTER_B_LO: led = {sw, 4'b1000};

            // ---- choosing the IP --------------------------------------------------
            PICK: led = {blink, 4'b0000, sw[2:0]};

            // ---- results ----------------------------------------------------------
            SHOW: begin
                if (ip_sel == IP_MATRIX) begin
                    if (sw == 4'd15)     led = latency;
                    else if (sw <= 4'd8) led = mat_val;
                end else begin
                    case (sw[2:0])
                        3'd0: led = res_lo;
                        3'd1: led = res_hi;
                        3'd2: led = latency;
                        3'd3: led = {dbz, 4'b0000, ip_sel};
                        3'd4: led = a;
                        3'd5: led = b;
                        default: led = 8'h00;
                    endcase
                end
            end

            default: led = 8'h00;   // RUN
        endcase
    end
endmodule
