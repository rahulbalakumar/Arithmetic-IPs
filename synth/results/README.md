# Synthesis results

## Setup

- **Tool:** Quartus Prime 25.1std.0 Build 1129, Lite Edition (`C:\altera_lite\25.1std`)
- **Device:** Cyclone IV E EP4CE22F17C6 (DE0-Nano): 22,320 LEs, 132 embedded 9-bit multipliers, speed grade C6
- **Constraint:** `synth/clk.sdc`, a 4 ns clock on `clk` for every run. The target is deliberately unreachable, so slack is negative everywhere; compare Fmax.
- **Pins:** data ports are virtual pins. `clk`, `rst`/`rstn`, `start`, `done`, `busy` and `div_by_zero` are real pins.
- **Fmax:** from the `Slow 1200mV 85C Model Fmax Summary`. Restricted Fmax equals Fmax in every run.
- **Critical paths:** `report_timing -setup -npaths 1` at `6_slow_1200mv_85c`.
- **Date:** 2026-12-05
- **Sources:** branch `main` at commit 2d4eedd (HEAD). Runs 5–6 use the SRT RTL at tag `v1` (c56657b).

To reproduce the runs, use `synth/scripts/run_all.ps1`, then `collect_results.ps1` to rebuild `results.csv`. Each `run*/` folder holds `flow.log`, `fit.summary` (`map.summary` for run 11), `fmax.txt`, `critical_path.rpt` and `resources_by_entity.txt`.

## Multipliers: shift-add vs Booth

| Width | Design | LEs | Registers | Fmax (MHz) | Tclk (ns) | Latency (cycles) | Time per multiply (ns) |
|---|---|---|---|---|---|---|---|
| 32 | Shift-add | 176 | 104 | 237.42 | 4.212 | 33 | 138.99 |
| 32 | Booth | 2,519 | 128 | 90.18 | 11.089 | 1 | 11.09 |
| 64 | Shift-add | 337 | 201 | 170.77 | 5.856 | 65 | 380.63 |
| 64 | Booth | 9,208 | 256 | 61.87 | 16.163 | 1 | 16.16 |
| 128 | Shift-add | 657 | 394 | 105.06 | 9.518 | 129 | 1227.87 |
| 128 | Booth (A&S only) | 35,923 | 512 | – | – | 1 | – |

Booth W=128 is an Analysis & Synthesis estimate only: it needs 35,923 LEs, 161 % of the device. Shift-add W=64 is run 15, added later so the 64-bit Booth has a same-width comparison.

## Dividers: Restoring vs SRT (HEAD) vs SRT v1

| Width | Design | LEs | Registers | Fmax (MHz) | Tclk (ns) | Latency best / worst (cycles) | Time best / worst (ns) |
|---|---|---|---|---|---|---|---|
| 32 | Restoring | 187 | 104 | 212.45 | 4.707 | 33 / 33 | 155.33 / 155.33 |
| 32 | SRT HEAD | 676 | 306 | 167.00 | 5.988 | 5 / 36 | 29.94 / 215.57 |
| 32 | SRT v1 | 760 | 273 | 133.10 | 7.513 | 4 / 35 | 30.05 / 262.96 |
| 128 | Restoring | 705 | 394 | 93.80 | 10.661 | 129 / 129 | 1375.27 / 1375.27 |
| 128 | SRT HEAD | 3,045 | 1,174 | 85.64 | 11.677 | 5 / 132 | 58.38 / 1541.34 |
| 128 | SRT v1 | 3,462 | 1,045 | 39.09 | 25.582 | 4 / 131 | 102.33 / 3351.24 |

SRT latency is s+5 cycles at HEAD and s+4 at v1, where s is the number of leading zeros of the divisor.

## SRT before/after optimisation (v1 → HEAD)

| Width | Source | LEs | LZC LEs | Registers | Fmax (MHz) | Critical path |
|---|---|---|---|---|---|---|
| 32 | v1 | 760 | 67 | 273 | 133.10 | divisor register → LZC → normalising shift → `D` |
| 32 | HEAD | 676 | 37 | 306 | 167.00 | divisor register → LZC → normalising shift → `D` |
| 128 | v1 | 3,462 | 299 | 1,045 | 39.09 | divisor register → LZC → normalising shift → `D` (25.9 ns data delay) |
| 128 | HEAD | 3,045 | 161 | 1,174 | 85.64 | partial remainder `V` top bits → digit select → V ± D add → `V` |

The LZC LE counts come from `resources_by_entity.txt`.

## Matrix multiplier scaling with N

| N | LEs | Registers | 9-bit multipliers | Virtual pins | Fmax (MHz) | Tclk (ns) | Latency (cycles) | Time per product (ns) |
|---|---|---|---|---|---|---|---|---|
| 3 | 276 | 265 | 9 | 210 | 159.13 | 6.284 | 7 | 43.99 |
| 5 | 871 | 841 | 25 | 555 | 158.53 | 6.308 | 13 | 82.00 |
| 7 | 1,728 | 1,659 | 49 | 1,043 | 159.03 | 6.288 | 19 | 119.47 |

## Critical path per run

1. **Restoring W=32:** partial remainder register `r_reg` → 33-bit trial subtraction and select → `r_reg`
2. **Restoring W=128:** dividend shift register MSB `shift_reg[127]` → 129-bit trial subtraction and select → `r_reg`
3. **SRT HEAD W=32:** divisor register `b_reg` → LZC → normalising shift → normalised divisor `D`
4. **SRT HEAD W=128:** partial remainder `V[128]` → quotient-digit select → 130-bit V ± D add → `V[129]`
5. **SRT v1 W=32:** divisor register `b_reg` → LZC → normalising shift → `D`
6. **SRT v1 W=128:** divisor register `b_reg` → LZC → normalising shift → `D`
7. **Shift-add W=32:** upper product half `p_hi` → add of the multiplicand (carry chain) → `p_hi`
8. **Shift-add W=128:** multiplier LSB `p_lo[0]` → select multiplicand → 129-bit add → `p_hi`
9. **Booth W=32:** input register `a_reg` → whole combinational Booth multiplier → output register `product[63]`
10. **Booth W=64:** input register `b_reg` → whole combinational Booth multiplier → output register `product[126]`
11. **Booth W=128:** no timing (Analysis & Synthesis only)
12. **Matrix N=3:** controller state register `state.IDLE` → input gating / clear → PE[0][0] multiply-accumulate → PE[0][0] `result`
13. **Matrix N=5:** controller state register `state.FEED` → input gating / clear → PE[0][0] multiply-accumulate → PE[0][0] `result`
14. **Matrix N=7:** controller state register `state.IDLE` → input gating / clear → PE[0][0] multiply-accumulate → PE[0][0] `result`
15. **Shift-add W=64:** multiplier LSB `p_lo[0]` → select multiplicand → 65-bit add → `p_hi`

## Problems and observations

- **Failures:** none. All 14 full compiles fitted and run 11 synthesised. As expected, run 11 would not fit at 35,923 LEs.
- **Parameter check:** every virtual-pin count matches. The dividers, shift-add and Booth runs have 4 × WIDTH. The matrix runs have 210 / 555 / 1043, so ACC_W follows N.
- **Embedded multipliers:** the matrix runs use exactly N² (9 / 25 / 49). Every other run uses 0.
- **October baseline:**
  - SRT v1 W=128 is very close: 3,462 LEs / 39.09 MHz, against 3,460 / 38.6 MHz.
  - SRT v1 W=32 matches on LEs (760 vs 763) but runs faster (133.1 vs 115.7 MHz).
  - Restoring W=128 is close: 93.8 vs 90.4 MHz. It has fewer LEs, 705 vs 926.
  - Restoring W=32 is clearly better than October: 187 LEs / 212.45 MHz, against 239 / 144.5 MHz. This fits the duplicate-comparator removal in bd426f1.
  - The tighter 4 ns target and the newer Quartus may also contribute to these Fmax gains. These runs don't separate those effects.
- **SRT optimisation:**
  - At W=128, HEAD reaches 2.19× v1's Fmax (85.64 vs 39.09 MHz).
  - The critical path has moved off the LZC onto the SRT iteration (V ± D).
  - At W=32, HEAD is 1.25× faster, but its critical path is still LZC → normalised divisor. The tree LZC shortened that path without removing it at this width.
  - HEAD also uses fewer LEs at both widths, with 129 more registers at W=128.
- **Booth vs shift-add:** as expected, Booth uses many more LEs (14× at W=32) and runs at a lower clock (90.18 vs 237.42 MHz at W=32). It still finishes a multiply 12.5× sooner because it needs 1 period instead of 33.
- **Matrix:** Fmax is flat at about 159 MHz for N = 3, 5 and 7. The critical path is always in PE[0][0] and starts at the controller's state register, so the control decode / input gating sits in front of the multiply-accumulate.
- **Booth virtual-pin warnings:** the Booth runs report `Warning (15752): Ignored N Virtual Pin logic option assignments`. The `A*` / `B*` / `product*` wildcards also matched internal nodes such as `product[4]~reg0`. Quartus ignored those, and the virtual-pin counts are correct.
- **Truncation warnings (10230):** the RTL produces these width-truncation warnings. I noted them but did not investigate them, because the RTL was out of scope:
  - a 32-bit value assigned to a narrower target at `div_ctrl.sv:33` (`counter <= counter + 1`) and at `srt_ctrl.sv` (line 39 at HEAD, line 38 at v1)
  - `carry = {raw_carry, 1'b0}` at `booth_compressor_3to2.sv:16`, which drops the top carry bit
- **Expected warnings:** every run also reports these:
  - no pin locations assigned (169085)
  - no clock uncertainty (332168)
  - timing requirements not met (332148), which is expected at 4 ns
