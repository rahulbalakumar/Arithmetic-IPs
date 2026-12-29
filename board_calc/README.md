# DE0-Nano calculator for the Arithmetic IPs

Type two 8-bit numbers on the switches, choose one of the five IPs, press a button,
and read the result **and the latency in clock cycles** on the 8 LEDs. Runs at 50 MHz
on the DE0-Nano (Cyclone IV E EP4CE22F17C6). The IPs are the project RTL, unchanged,
at WIDTH = 8 (matrix N = 3) so every result fits on the LEDs.

## Using it

KEY1 = enter, KEY0 = reset (new numbers). LED7 is the most significant bit.

| Step | Set | Press | LEDs |
|---|---|---|---|
| 1 | SW[3:0] = upper 4 bits of A | KEY1 | LED[7:4] = switches, LED[3:0] = `0001` |
| 2 | SW[3:0] = lower 4 bits of A | KEY1 | LED[3:0] = `0010` |
| 3 | SW[3:0] = upper 4 bits of B | KEY1 | LED[3:0] = `0100` |
| 4 | SW[3:0] = lower 4 bits of B | KEY1 | LED[3:0] = `1000` |
| 5 | SW[2:0] = IP (0 shift-add, 1 Booth, 2 restoring, 3 SRT, 4 matrix); SW3 = matrix preset | KEY1 | LED7 blinks, LED[2:0] = IP |
| 6 | SW = result page (below) | – | result |
| 7 | – | KEY1 | back to step 5 with the same A and B |

A is the multiplicand / dividend, B the multiplier / divisor.

**Result pages, IPs 0–3 (SW[2:0])**

| SW | Multipliers | Dividers |
|---|---|---|
| 0 | product[7:0] | quotient |
| 1 | product[15:8] | remainder |
| 2 | latency (cycles) | latency (cycles) |
| 3 | LED[2:0] = IP | LED7 = divide by zero, LED[2:0] = IP |
| 4 | A | A |
| 5 | B | B |

**Matrix (IP 4).** Built-in matrices, chosen by SW3 in step 5: preset 0 is
A = [1 2 3; 4 5 6; 7 8 9] × B = [9 8 7; 6 5 4; 3 2 1]; preset 1 is A × identity.
On the result screen SW[3:0] = 0–8 shows C00, C01, … C22 (row order), 15 shows the latency.

## Expected results

| Inputs | IP | Page 0 | Page 1 | Latency |
|---|---|---|---|---|
| 13 × 11 | shift-add | `10001111` (143) | `00000000` | 9 (W + 1) |
| 13 × 11 | Booth | `10001111` | `00000000` | 2 |
| 255 × 255 | Booth / shift-add | `00000001` | `11111110` (65,025) | 2 / 9 |
| 200 ÷ 7 | restoring | `00011100` (28) | `00000100` (4) | 9 |
| 200 ÷ 7 | SRT | `00011100` | `00000100` | 10 (s + 5, s = 5) |
| 200 ÷ 100 | SRT | `00000010` | `00000000` | 6 (s = 1) |
| 100 ÷ 200 | SRT | `00000000` | `01100100` (100) | 5 (s = 0) |
| 13 ÷ 0 | restoring / SRT | `11111111` | `00001101` (13) | 9 / 2, page 3 LED7 on |
| preset 0 | matrix | C00 = `00011110` (30) … C22 = `01011010` (90) | | 7 (3N − 2) |

## Files

| File | Job |
|---|---|
| `rtl/calc_pkg.sv` | state names and IP numbers |
| `rtl/reset_sync.sv` | KEY0 → clean reset, plus power-on reset |
| `rtl/sync2.sv` | two-flip-flop synchroniser for the switches |
| `rtl/btn_pulse.sv` | KEY1 → debounced, one-cycle press pulse |
| `rtl/ui_ctrl.sv` | calculator state machine: operand entry, IP choice, start |
| `rtl/ip_bank.sv` | shift-add, Booth, restoring and SRT at 8 bits; result multiplexers |
| `rtl/booth_wrap.sv` | start/done handshake for the combinational Booth multiplier |
| `rtl/matrix_demo.sv` | 3 × 3 systolic multiplier with the built-in matrices |
| `rtl/lat_count.sv` | measures the latency (start cycle = 0) |
| `rtl/led_mux.sv` | what the LEDs show in each step |
| `rtl/calc_top.sv` | top level (DE0-Nano pins) |
| `sim/tb_calc_top.sv` | presses the buttons in simulation and checks every LED page |
| `quartus/build.tcl`, `calc.sdc`, `program.bat` | build and program |

## Build and program

```
cd board_calc\quartus
quartus_sh -t build.tcl
program.bat
```

## Simulation

`sim/tb_calc_top.sv` drives KEY and SW like a user and checks 64 LED values
(every row of the table above, both matrix presets, a bouncing KEY1, and an invalid
IP number). It runs `calc_top` with `DEBOUNCE = 4` and `BLINK_BIT = 3`; everything else is
the board build. Verilator: PASS.
