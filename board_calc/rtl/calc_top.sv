// =============================================================================
// calc_top : DE0-Nano calculator for the five Arithmetic IPs
// =============================================================================
// Type two 8-bit numbers on the switches, choose an IP, press KEY1, and read the
// result and the latency (in clock cycles) on the 8 LEDs.
//
// How to use it (KEY1 = "enter", KEY0 = reset / new numbers):
//   1. SW[3:0] = upper 4 bits of A, press KEY1      (LED[3:0] = 0001)
//   2. SW[3:0] = lower 4 bits of A, press KEY1      (LED[3:0] = 0010)
//   3. SW[3:0] = upper 4 bits of B, press KEY1      (LED[3:0] = 0100)
//   4. SW[3:0] = lower 4 bits of B, press KEY1      (LED[3:0] = 1000)
//   5. SW[2:0] = IP, press KEY1                     (LED7 blinks; LED[2:0] = IP)
//        0 shift-add  1 Booth  2 restoring  3 SRT  4 matrix (SW3 = matrix preset)
//   6. Read the result: SW chooses the page (see led_mux.sv).
//   7. KEY1 again: back to step 5 with the same A and B (compare two IPs).
//
//   A is the multiplicand / dividend, B the multiplier / divisor.
//
// Block diagram:
//
//   KEY0 -> reset_sync -> rst, rstn (everything)
//   KEY1 -> btn_pulse  -> go ----------+
//   SW   -> sync2      -> sw ----------+--> ui_ctrl --> state, A, B, ip_sel, start
//                                                         |
//              +------------------------------------------+
//              v                         v                v
//           ip_bank (4 IPs)       matrix_demo (3x3)   lat_count
//              |  res_lo, res_hi, dbz   | C entry        | latency
//              +------------------------+----------------+--> led_mux --> LED
//
// Parameters (only changed for simulation):
//   DEBOUNCE  : button debounce time in clock cycles (1,000,000 = 20 ms at 50 MHz)
//   BLINK_BIT : which bit of a free-running counter drives the "ready" blink
//               (bit 24 at 50 MHz = about 1.5 Hz)
// =============================================================================
module calc_top
    import calc_pkg::*;
#(
    parameter int DEBOUNCE  = 1_000_000,
    parameter int BLINK_BIT = 24
) (
    input  logic       CLOCK_50,   // 50 MHz on-board oscillator
    input  logic [1:0] KEY,        // push buttons, 0 while pressed
    input  logic [3:0] SW,         // slide switches
    output logic [7:0] LED         // LED7 = most significant bit
);
    localparam int W = 8;          // operand width: every result fits on 8 LEDs

    logic clk;
    assign clk = CLOCK_50;

    // ---- reset, button and switches ----------------------------------------------
    logic rst, rstn;   // active-high / active-low reset
    logic go;          // one pulse per KEY1 press
    logic [3:0] sw;    // synchronised switches

    reset_sync u_reset (.clk(clk), .key_n(KEY[0]), .rst(rst), .rstn(rstn));

    btn_pulse #(.DEBOUNCE(DEBOUNCE)) u_key1 (
        .clk(clk), .rst(rst), .key_n(KEY[1]), .press(go)
    );

    sync2 #(.WIDTH(4)) u_sw (.clk(clk), .d(SW), .q(sw));

    // ---- the calculator state machine --------------------------------------------
    calc_state_t state;
    logic [W-1:0] a, b;
    logic [2:0]   ip_sel;
    logic         mat_preset;
    logic         start;
    logic         ip_done;     // done of whichever IP was started

    ui_ctrl u_ui (
        .clk(clk), .rst(rst), .go(go), .sw(sw), .ip_done(ip_done),
        .state(state), .a(a), .b(b), .ip_sel(ip_sel), .mat_preset(mat_preset), .start(start)
    );

    // ---- the four multiplier / divider IPs ------------------------------------------
    logic         bank_done, dbz;
    logic [W-1:0] res_lo, res_hi;

    ip_bank #(.W(W)) u_bank (
        .clk(clk), .rst(rst), .ip_sel(ip_sel), .start(start), .a(a), .b(b),
        .done(bank_done), .res_lo(res_lo), .res_hi(res_hi), .dbz(dbz)
    );

    // ---- the matrix multiplier with its built-in matrices ---------------------------
    logic       mat_done;
    logic [7:0] mat_val;

    matrix_demo u_matrix (
        .clk(clk), .rstn(rstn),
        .start(start && ip_sel == IP_MATRIX),
        .preset(mat_preset), .sel(sw),
        .done(mat_done), .c_sel_val(mat_val)
    );

    // done of the IP that was actually started
    assign ip_done = (ip_sel == IP_MATRIX) ? mat_done : bank_done;

    // ---- latency measurement ---------------------------------------------------------
    logic [7:0] latency;
    lat_count u_lat (.clk(clk), .rst(rst), .start(start), .done(ip_done), .latency(latency));

    // ---- slow blink for the "ready" LED -----------------------------------------------
    logic [BLINK_BIT:0] blink_cnt = '0;   // "= '0" is its power-up value
    always_ff @(posedge clk) blink_cnt <= blink_cnt + 1'b1;

    // ---- LEDs ----------------------------------------------------------------------------
    led_mux u_led (
        .state(state), .sw(sw), .blink(blink_cnt[BLINK_BIT]),
        .a(a), .b(b), .ip_sel(ip_sel),
        .res_lo(res_lo), .res_hi(res_hi), .dbz(dbz),
        .latency(latency), .mat_val(mat_val),
        .led(LED)
    );
endmodule
