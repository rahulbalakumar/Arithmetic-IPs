// =============================================================================
// calc_pkg : names shared by the board calculator modules
// =============================================================================
// The calculator walks through these steps (one state each):
//
//   ENTER_A_HI -> ENTER_A_LO -> ENTER_B_HI -> ENTER_B_LO -> PICK -> RUN -> SHOW
//        ^                                                   ^              |
//        |                                                   +---- KEY1 ----+  (same A and B, another IP)
//        +---------------------------- KEY0 (reset) ---------------------------
//
// ui_ctrl moves between the states; led_mux uses the state to decide what the
// LEDs show. Keeping the names in one package means both modules agree on them.
// =============================================================================
package calc_pkg;

    // One state per step of the calculator
    typedef enum logic [2:0] {
        ENTER_A_HI, // waiting for the upper 4 bits of A on SW[3:0]
        ENTER_A_LO, // waiting for the lower 4 bits of A
        ENTER_B_HI, // waiting for the upper 4 bits of B
        ENTER_B_LO, // waiting for the lower 4 bits of B
        PICK,       // waiting for the IP choice on SW[2:0]
        RUN,        // the chosen IP is working (a few clock cycles)
        SHOW        // result on the LEDs, SW chooses the page
    } calc_state_t;

    // IP numbers, as typed on SW[2:0] in the PICK step
    localparam logic [2:0] IP_SHIFTADD  = 3'd0;
    localparam logic [2:0] IP_BOOTH     = 3'd1;
    localparam logic [2:0] IP_RESTORING = 3'd2;
    localparam logic [2:0] IP_SRT       = 3'd3;
    localparam logic [2:0] IP_MATRIX    = 3'd4;

endpackage
