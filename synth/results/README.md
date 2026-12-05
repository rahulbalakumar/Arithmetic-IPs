# Synthesis results

## Setup

- **Tool:** Quartus Prime 25.1std.0 Build 1129, Lite Edition 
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
