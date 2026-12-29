# Arithmetic IPs

Parametrized arithmetic IP cores in SystemVerilog, built for the Digital System Design individual project.

No need for gate level optimization.

## Project Brief

| Part | Requirement |
|---|---|
| (A) | Configurable 8/16/32/64/128-bit integer multiplier |
| (B) | Configurable 8/16/32/64/128-bit integer divider |
| (A), (B) | Investigate hardware structures and choose one for (i) performance (latency) and (ii) logic resources (cost) |
| (C) | Configurable 3x3, 5x5, 7x7 matrix multiplication for performance |

## IPs

| Folder | IP | Structure | Status |
|---|---|---|---|
| `Shift Add Multiplier/` | Multiplier, cost | Shift-add, one adder reused per bit; latency WIDTH+1 | Verified at WIDTH = 8 to 128; synthesised |
| `Booth Multiplier/` | Multiplier, performance | Radix-4 Booth + recursive Wallace (3:2) tree; unsigned wrapper `booth_mul_unsigned` | Verified at WIDTH = 8 to 128; synthesised (WIDTH = 128 does not fit the EP4CE22) |
| `Restoring Divider/` | Divider, cost | Restoring division, one subtractor reused per bit; latency WIDTH+1 | Verified at WIDTH = 8 to 128; synthesised |
| `SRT Divider/` | Divider, performance | Normalised radix-2 SRT, digits {-1, 0, +1}; latency s+5 | Verified at WIDTH = 8 to 128; synthesised |
| `Matrix Multiplier Maximum Performance/` | Matrix multiply | NxN output-stationary systolic array; latency 3N-2 | Verified at N = 2, 3, 5, 7; synthesised |
| `synth/` | Synthesis setup | Shared 4 ns clock constraint, registered Booth wrapper, Quartus scripts and results | 15 runs done |
| `board_calc/` | DE0-Nano demo | 8-bit calculator that runs all five IPs from the switches and shows results on the LEDs | Working on the board |
| `archive/` | Earlier versions | Kept for reference | Superseded |

Each folder has its own README with the design, interface and verification results.

## Results

All designs were synthesised for the DE0-Nano's Cyclone IV E EP4CE22F17C6 with Quartus Prime 25.1std Lite, a 4 ns target and Fmax from the Slow 1200mV 85C model. See [synth/results/README.md](synth/results/README.md) for the full method and every run.

### (A) Multiplier: performance vs cost

| Width | Design | LEs | Fmax (MHz) | Time per multiply (ns) |
|---|---|---|---|---|
| 32 | Shift-add (cost) | 176 | 237.42 | 138.99 |
| 32 | Booth (performance) | 2,519 | 90.18 | 11.09 |
| 64 | Shift-add (cost) | 337 | 170.77 | 380.63 |
| 64 | Booth (performance) | 9,208 | 61.87 | 16.16 |
| 128 | Shift-add (cost) | 657 | 105.06 | 1227.87 |
| 128 | Booth (performance) | 35,923 (synthesis only) | – | does not fit |

- At W=32, Booth uses about 14× the LEs of shift-add and finishes a multiply about 12.5× sooner. At W=64 it is about 27× the LEs and 23.6× sooner.
- At W=128, Booth doesn't fit the EP4CE22 (35,923 LEs, 161 % of the device), while shift-add needs only 657 LEs.

Choice: shift-add for cost, Booth + Wallace tree for performance.

### (B) Divider: performance vs cost

| Width | Design | LEs | Fmax (MHz) | Time per divide, best / average / worst (ns) |
|---|---|---|---|---|
| 32 | Restoring (cost) | 187 | 212.45 | 155.33 (fixed) |
| 32 | SRT (performance) | 676 | 167.00 | 29.94 / 35.93 / 215.57 |
| 128 | Restoring (cost) | 705 | 93.80 | 1375.27 (fixed) |
| 128 | SRT (performance) | 3,045 | 85.64 | 58.38 / 70.06 / 1541.34 |

SRT average is for a uniformly random divisor (6 cycles).

- SRT uses about 3.6× (W=32) and 4.3× (W=128) the LEs of restoring.
- SRT is much faster in the best and average cases, and slower in the worst case (a tiny divisor).

Choice: restoring for cost, SRT for performance.

### (C) Matrix multiplier

| N | LEs | 9-bit multipliers | Fmax (MHz) | Latency (cycles) | Time per product (ns) |
|---|---|---|---|---|---|
| 3 | 276 | 9 | 159.13 | 7 | 43.99 |
| 5 | 871 | 25 | 158.53 | 13 | 82.00 |
| 7 | 1,728 | 49 | 159.03 | 19 | 119.47 |

Fmax stays at about 159 MHz for every N, so time per product grows only with the 3N−2 latency, while LEs and multipliers grow roughly as N².

## Board demo (DE0-Nano)

`board_calc/` runs all five IPs on the DE0-Nano at 50 MHz. Two 8-bit numbers are entered on the switches, an IP is chosen, and the LEDs show the result and the measured latency in clock cycles. The IP code is unchanged; only WIDTH is set to 8 (N = 3 for the matrix multiplier, with built-in matrices).

| IP | Operation | Result on the LEDs | Cycles |
|---|---|---|---|
| Shift-add | 13 × 11 | 143 | 9 |
| Booth | 13 × 11 | 143 | 2 (registered inputs and output) |
| Restoring | 13 ÷ 11 | 1 remainder 2 | 9 |
| SRT | 13 ÷ 11 | 1 remainder 2 | 9 |
| Matrix multiplier | 3 × 3 | 9 entries | 7 |

The whole demo uses 1,140 LEs (5 %) and meets timing at 50 MHz with +11.352 ns setup slack (Slow 1200mV 85C) and +0.186 ns hold slack (Fast 1200mV 0C).

To build it, open `board_calc/quartus/calc_gui/calc.qpf` in Quartus and compile. See [board_calc/README.md](board_calc/README.md) for the controls.
