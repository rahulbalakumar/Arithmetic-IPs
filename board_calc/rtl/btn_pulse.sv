// =============================================================================
// btn_pulse : turns one press of a push button into exactly one clock-cycle pulse
// =============================================================================
// Why this is needed: a mechanical button "bounces". For a few milliseconds after
// it is pressed or released, its contact opens and closes many times. At 50 MHz the
// design would see dozens of presses and skip several calculator steps at once.
//
// What it does, in three stages:
//   1. Synchronise : two flip-flops, as in sync2 (the button is asynchronous).
//   2. Debounce    : accept a new button level only after the raw signal has stayed
//                    at that level for DEBOUNCE clock cycles in a row
//                    (1,000,000 cycles = 20 ms at 50 MHz, longer than any bounce).
//   3. Edge detect : output press = 1 for one cycle when the accepted level changes
//                    from "released" to "pressed". Holding the button down gives
//                    only one pulse; releasing it gives none.
//
// For simulation, set DEBOUNCE to a small number (e.g. 4) so tests run quickly.
// =============================================================================
module btn_pulse #(
    parameter int DEBOUNCE = 1_000_000   // cycles the button must be stable
) (
    input  logic clk,
    input  logic rst,
    input  logic key_n,   // push button: 0 while pressed (DE0-Nano keys are active-low)
    output logic press    // 1 for exactly one cycle per press
);
    localparam int CW = $clog2(DEBOUNCE + 1);   // counter width, enough to count to DEBOUNCE

    // ---- 1. synchronise --------------------------------------------------------
    logic [1:0] sync;
    logic       raw;                 // 1 = button is pressed (inverted, synchronised)
    always_ff @(posedge clk) sync <= {sync[0], ~key_n};
    assign raw = sync[1];

    // ---- 2. debounce and 3. edge detect ----------------------------------------
    logic          level;            // the accepted (debounced) button state
    logic [CW-1:0] count;            // how long raw has disagreed with level

    always_ff @(posedge clk) begin
        if (rst) begin
            level <= 1'b0;
            count <= '0;
            press <= 1'b0;
        end else begin
            press <= 1'b0;                        // default: no pulse this cycle

            if (raw == level) begin
                count <= '0;                      // no change (or a bounce ended): start again
            end else if (count == CW'(DEBOUNCE - 1)) begin
                count <= '0;                      // raw has been different for DEBOUNCE cycles:
                level <= raw;                     //   accept the new level
                if (raw) press <= 1'b1;           //   released -> pressed: one pulse
            end else begin
                count <= count + 1'b1;            // still waiting to be sure
            end
        end
    end
endmodule
