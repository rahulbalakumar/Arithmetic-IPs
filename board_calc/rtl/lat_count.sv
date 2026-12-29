// =============================================================================
// lat_count : measures the latency of one operation in clock cycles
// =============================================================================
// Counts the same way as the IP specifications: the cycle in which start is high is
// cycle 0, so "latency = L" means done was high in cycle L.
//
//   cycle      : 0 (start)   1     2    ...   L (done)
//   count      :     -       1     2    ...   L    -> copied into latency
//
// The result stays on the latency output until the next start, so it can be read on
// the LEDs at leisure. Expected values at 8 bits: shift-add 9, Booth 2, restoring 9,
// SRT s+5 (s = leading zeros of the divisor), matrix 7.
// =============================================================================
module lat_count (
    input  logic       clk,
    input  logic       rst,
    input  logic       start,     // the start pulse sent to the IP (cycle 0)
    input  logic       done,      // the IP's done pulse (cycle L)
    output logic [7:0] latency    // L, held until the next start
);
    logic [7:0] count;     // cycles since start
    logic       counting;  // 1 between start and done

    always_ff @(posedge clk) begin
        if (rst) begin
            count    <= '0;
            counting <= 1'b0;
            latency  <= '0;
        end else if (start) begin
            count    <= 8'd1;           // the next cycle is cycle 1
            counting <= 1'b1;
        end else if (counting) begin
            if (done) begin
                latency  <= count;      // done seen in cycle "count"
                counting <= 1'b0;
            end else if (count != 8'hFF) begin
                count <= count + 8'd1;  // saturate at 255 instead of wrapping
            end
        end
    end
endmodule
