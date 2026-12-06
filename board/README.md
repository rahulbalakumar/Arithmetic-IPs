# DE0-Nano hardware self-test

Runs all five Arithmetic IPs on the DE0-Nano (Cyclone IV E EP4CE22F17C6) at 50 MHz.
Each IP has its own on-chip test harness that generates operands, checks every result
and the latency, and counts tests and errors. The switches choose which IP the LEDs show.

| IP | Reference on chip | Expected latency |
|---|---|---|
| Shift-add | `a * b` (embedded multipliers) | W + 1 |
| Booth | `a * b` | 2 (registered inputs and product) |
| Restoring | q·d + r = n and r < d; d = 0 → q = all ones, r = n | W + 1 |
| SRT | same as restoring | s + 5 (2 for d = 0) |
| Matrix | sequential multiply-accumulate | 3N − 2 |

Stimulus: the 81 corner pairs from the testbenches, then xorshift64 random operands
(divisors shifted right by a random amount so every leading-zero count is tested).
Matrix: all-255, all-zero, A × I, then random.

## Controls

| Control | Function |
|---|---|
| SW[2:0] | 0 shift-add, 1 Booth, 2 restoring, 3 SRT, 4 matrix, 5–7 all IPs |
| SW[3] | Fault injection: flips one result bit, FAIL must light |
| KEY0 | Reset / restart all tests |
| KEY1 (hold) | LEDs show the test count in units of 2^20 (≈ 1.05 million) |
| LED0 | Heartbeat |
| LED1 / LED2 | PASS / FAIL |
| LED3 | Activity (toggles every 2^18 tests) |
| LED[6:4] / LED7 | Selected IP / fault injection on |

## Build and program

```
cd board\quartus
quartus_sh -t build.tcl              (W = 32, N = 3, all IPs)
quartus_sh -t build.tcl W N EN       (EN: 1 shift-add + 2 Booth + 4 restoring + 8 SRT + 16 matrix)
program.bat board_w32_n3_en31
```

## Simulation

`sim/tb_board.sv` runs `board_top` with fault injection off (expects 0 errors) and on
(expects errors in every IP). Verified in Verilator for W = 8, 16, 32, 64, 128 and
N = 2, 3, 5, 7.
