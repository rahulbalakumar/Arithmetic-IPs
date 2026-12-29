// =============================================================================
// reset_sync : turns KEY0 into a clean reset for the whole design
// =============================================================================
// KEY0 is a push button: active-low (0 while pressed) and not synchronised to the
// clock. Feeding it straight into the design could break a flip-flop's timing
// (metastability), so it first passes through two flip-flops.
//
// It also gives a power-on reset: right after the FPGA is configured, reset is held
// for 16 clock cycles, so every register starts from a known value even if nobody
// presses KEY0.
//
// Outputs: rst  (active-high, for the multiplier/divider IPs and the calculator)
//          rstn (active-low copy, for the matrix IP)
// =============================================================================
module reset_sync (
    input  logic clk,
    input  logic key_n,  // KEY0: 0 while pressed
    output logic rst,    // 1 = in reset
    output logic rstn    // 0 = in reset
);
    // The "= value" initialisers are the values the FPGA loads at configuration.
    logic [1:0] sync  = 2'b00;  // two-flip-flop synchroniser for KEY0
    logic [3:0] por   = 4'd0;   // power-on counter: counts 0 .. 15 once
    logic       rst_q = 1'b1;   // start in reset

    always_ff @(posedge clk) begin
        sync <= {sync[0], key_n};                  // KEY0 enters at sync[0], is safe at sync[1]
        if (por != 4'hF) por <= por + 4'd1;        // count up once after configuration
        rst_q <= ~sync[1] | (por != 4'hF);         // reset while KEY0 is pressed or still powering up
    end

    assign rst  = rst_q;
    assign rstn = ~rst_q;
endmodule
