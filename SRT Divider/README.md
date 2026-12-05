# Radix-2 SRT Integer Divider (Max Performance)

Parametrized unsigned divider (`WIDTH` = 8/16/32/64/128) using normalised radix-2 SRT division. This is the **performance (latency)** design for part (B). It has the same ports as the restoring divider.

## How It Is Faster

- **Normalisation:** the divisor is shifted left by its leading-zero count `s`, so only `s+1` iterations are needed instead of `WIDTH`.
- **Digits {-1, 0, +1}:** each digit is chosen from only the **top 3 bits** of the partial remainder, so the selection logic is the same size at every width.

## Interface

| Item | Behaviour |
|---|---|
| Inputs | Valid only in the cycle `start` is high |
| Latency | `s+5` cycles from `start` to `done` (`s` = divisor leading zeros); 2 for divide by zero |
| Results | Held from `done` until the next accepted `start` |
| Divide by zero | `quotient` = all ones, `remainder` = `dividend`, `div_by_zero` = 1 |
| Reset | Synchronous, active-high |

## Modules

```
srt_top            top level (wiring only)
 ├─ srt_ctrl       FSM (IDLE -> NORM -> RUN x (s+1) -> FIX -> SHIFT -> DONE)
 └─ srt_datapath   registers, SRT step, final quotient/remainder fix-up (FIX), remainder shift (SHIFT)
     ├─ lzc        leading-zero counter, recursive tree (shift amount + zero flag)
     └─ srt_qsel   digit selection (3 bits in, +1 / 0 / -1 out)
srt_pkg            LOAD / NORM / RUN / FIX / SHIFT / HOLD commands
```

## Latency vs Restoring (cycles)

| WIDTH | Restoring | SRT best / worst | SRT average (random divisor) |
|---|---|---|---|
| 8 | 9 | 5 / 12 | 6 |
| 32 | 33 | 5 / 36 | 6 |
| 128 | 129 | 5 / 132 | 6 |

## Verification

| Testbench | Result |
|---|---|
| `tb_lzc` (directed, one-hot, exhaustive ≤ 16 bits, random) | PASS at WIDTH = 8, 16 and 128 |
| `tb_srt_top` (values + latency on every division) | PASS: WIDTH = 8 (10,081 tests), WIDTH = 128 (2,081 tests) |

## Synthesis Results

Cyclone IV E EP4CE22F17C6 (DE0-Nano), Quartus Prime 25.1std Lite, 4 ns target, Fmax from the Slow 1200mV 85C model. See [synth/results/README.md](../synth/results/README.md) for the full setup.

| Width | LEs | Registers | Fmax (MHz) | Latency best / worst (cycles) | Time best / worst (ns) | Average, uniformly random divisor (6 cycles, ns) | Critical path |
|---|---|---|---|---|---|---|---|
| 32 | 676 | 306 | 167.00 | 5 / 36 | 29.94 / 215.57 | 35.93 | `b_reg` → LZC → normalising shift → `D` |
| 128 | 3,045 | 1,174 | 85.64 | 5 / 132 | 58.38 / 1541.34 | 70.06 | `V` top bits → digit select → V ± D add → `V` |

The average column is 6 × Tclk, using the average latency from the table above.

**Worst case.** When the divisor is very small (`s` close to `WIDTH-1`), SRT needs more cycles than the restoring divider and runs at a lower Fmax, so its worst-case time is slower:

| Width | SRT worst (ns) | Restoring (ns) |
|---|---|---|
| 32 | 215.57 | 155.33 |
| 128 | 1,541.34 | 1,375.27 |

SRT's advantage is in the best and typical cases.

## Optimisations (after first synthesis)

| Change | Why |
|---|---|
| Tree leading-zero counter (log2(WIDTH) levels) | The loop-based counter was a ~45-level chain and limited Fmax to 38.6 MHz at 128 bits |
| FIX split into FIX + SHIFT (latency +1) | The final add and the remainder shift were in one cycle and set the clock at 32 bits |

Before (tag `v1`) and after (HEAD), same synthesis setup:

| Width | Version | LEs | LZC LEs | Registers | Fmax (MHz) | Critical path |
|---|---|---|---|---|---|---|
| 32 | v1 | 760 | 67 | 273 | 133.10 | divisor register → LZC → normalising shift → `D` |
| 32 | HEAD | 676 | 37 | 306 | 167.00 | divisor register → LZC → normalising shift → `D` |
| 128 | v1 | 3,462 | 299 | 1,045 | 39.09 | divisor register → LZC → normalising shift → `D` |
| 128 | HEAD | 3,045 | 161 | 1,174 | 85.64 | `V` top bits → digit select → V ± D add → `V` |

- At W=128, Fmax rose 2.19× (39.09 → 85.64 MHz), and the critical path moved from the LZC to the V ± D iteration.
- At W=32, the path is still LZC → normalised divisor, but shorter. Fmax rose 1.25× (133.10 → 167.00 MHz).

## Next Steps

- Carry-save partial remainder. Synthesis shows the RUN adder (V ± D) is the critical path at W=128, so this is the next optimisation.