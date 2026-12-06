// reset_sync : turns KEY0 (asynchronous, active-low) into a clean synchronous reset.
//   Also holds reset for 16 cycles after the FPGA is configured (power-on reset).
module reset_sync (
    input  logic clk,
    input  logic key_n,  // KEY0: 0 while pressed
    output logic rst,    // synchronous, active-high (mul/div IPs)
    output logic rstn    // active-low copy (matrix IP)
);
    logic [1:0] sync  = 2'b00;
    logic [3:0] por   = 4'd0;
    logic       rst_q = 1'b1;

    always_ff @(posedge clk) begin
        sync <= {sync[0], key_n};
        if (por != 4'hF) por <= por + 4'd1;
        rst_q <= ~sync[1] | (por != 4'hF);
    end

    assign rst  = rst_q;
    assign rstn = ~rst_q;
endmodule
