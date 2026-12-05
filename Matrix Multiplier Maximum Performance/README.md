# Parametrized Systolic Array Matrix Multiplier (NxN)

Parametrized NxN systolic array for hardware matrix multiplication, built and verified module-by-module in SystemVerilog.

## Overview

Systolic Array architecture is used in this design, where data flows through a grid of small multiply and accumulate units with activations streaming rightward and weights streaming downward with each processing element accumulating one output element of the result matrix. This avoids the broadcast bottleneck entirely, keeps interconnect local (which maps well onto FPGA fabric), and lets a small physical array sustain high throughput once its pipeline is full.

## Architecture

**Dataflow:** Matrix A's rows enter from the left edge, matrix B's columns enter from the top edge. Each processing element sits at grid position (i, j) and computes output element C[i][j].

**Timing:** Since each value must propagate through intermediate processing elements, inputs must be skewed. This is done by delaying row i by i cycles and column j by j cycles. This way every processing element receives its correct operand pair at the correct moment. Total latency for an NxN array is `3N - 2` cycles.

### Module hierarchy

| Module | Role |
|---|---|
| `pe.sv` | Single processing element: one unsigned MAC (multiply-accumulate) per cycle, plus one-cycle pass-through registers forwarding activation and weight values to neighboring PEs. A `clear` input makes the accumulator start a new sum (`acc <= a*w` instead of `acc + a*w`), so a new product starts without a reset. |
| `array_top.sv` | Parametrized N×N grid of `pe` instances. Handles PE-to-PE interconnect and the boundary conditions for edge PEs (which read from external inputs instead of a neighbor). |
| `skew_top.sv` | Automatic input staggering. For each row/column index k, builds a k-stage shift-register chain so external data arrives at the array with the correct per-row/per-column delay. |
| `matmul_ctrl.sv` | Control FSM: IDLE → FEED (N input cycles, the first is the start cycle) → DRAIN → DONE. Drives `busy` and `done`, the PE `clear` (in the start cycle), and `in_valid`, which gates the inputs to zero outside the feeding window. |
| `systolic_matmul.sv` | Top-level module: `matmul_ctrl`, input gating, `skew_top` and `array_top`. The complete, self-contained multiplier with a `start` / `busy` / `done` handshake. |

### Key parameters

- `N` (default 3): array dimension, supports any N×N square matrix pair.
- `DATA_W` (default 8): unsigned input width (`row_in` / `col_in`).
- `ACC_W` (default `2*DATA_W + $clog2(N)`): accumulator width (`acc`). This is 18 bits at N=3 and 19 bits at N=5 and N=7.

## Interface Contract

| Item | Behaviour |
|---|---|
| Inputs | After `start`, in cycles t = 0 … N−1 (t = 0 is the `start` cycle), drive `row_in[i] = A[i][t]` (column t of A) and `col_in[j] = B[t][j]` (row t of B) |
| Outside the window | Inputs are ignored: they are gated to zero before the array |
| Latency | `done` is high `3N-2` cycles after the `start` cycle |
| Results valid | `acc[i][j]` = C[i][j], from the `done` cycle until the next accepted `start` |
| `busy` | High during FEED and DRAIN, i.e. from the cycle after `start` until `done` |
| `done` | High for exactly one cycle |
| Reset | Asynchronous, active-low `rstn` |
| `start` | Ignored while `busy` or `done` is high |

## Design decisions

- **Accumulator width `ACC_W = 2*DATA_W + $clog2(N)`:** each product is at most (2^8 − 1)² < 2^16, and N of them are added, so the sum is below N · 2^16 ≤ 2^(16 + ⌈log₂N⌉). The accumulator can never overflow.
- **`clear` instead of reset between products:** the PEs restart their sums in the `start` cycle, so matrix products can run back to back without resetting.
- **Input gating:** `matmul_ctrl` feeds zeros outside the feeding window, so the user does not have to drive zeros and the results stay unchanged after `done`.
- **Interconnect uses `assign`, not registers:** the wiring between wire arrays and PE ports is purely combinational. All actual timing/delay behavior lives inside `pe` (pass-through registers) and `skew_top` (delay chains) by design, so the interconnect layer never introduces unintended extra cycles of latency.
- **Skew chains are variable-length:** row/column k needs exactly k cycles of delay, built as a k-stage register chain rather than a fixed number of stages, so the same module scales to any N.

## Verification approach

Every module was built and verified in isolation before integration, from the bottom up:

1. **`pe`** — verified against hand-computed MAC sequences via waveform inspection.
2. **Fixed 2×2 `array`** — verified with manually-timed testbench stimulus against a hand-computed 2×2 matrix product.
3. **Fixed 2×2 `skew`** — verified that row/column 1 outputs show exactly one cycle of delay relative to row/column 0.
4. **Fixed `systolic_top`** verified that raw, unstaggered input values produce the correct matrix product automatically, with no manual timing needed in the testbench.
5. **Parametrized `array_top`** — verified against the known-good fixed 2×2 reference at N=2, then debugged and re-verified for larger N.
6. **Parametrized `skew_top`** — verified the k-cycle-delay staircase property at N=3 (row/col k delayed by exactly k cycles).
7. **Parametrized `systolic_matmul`** — verified end-to-end at N=3, including an identity-matrix sanity check (A × I = A).
8. **Self-checking `tb_systolic_matmul`** — drives the multiplier through `start` / `done` and compares every output element with a reference model (C[i][j] = Σ A[i][k]·B[k][j]):
   - A × I = A.
   - All entries 255: the largest possible result, N · 255², to check that the accumulator does not overflow.
   - A zero matrix straight after that largest result, to check that `clear` restarts the accumulators.
   - 500 random matrix pairs, back to back without reset.
   - On every test: the values, the latency (`3N-2`), and that the results still hold 3 cycles after `done`. The inputs are driven with garbage after the feeding window to prove they are ignored.

| Simulator | N | Result |
|---|---|---|
| Verilator | 2, 3, 5, 7 | PASS |
| Cadence Xcelium | 3, 5, 7 | PASS |

The testbench was checked by deliberately breaking the design; it caught the fault.

## Synthesis Results

Cyclone IV E EP4CE22F17C6 (DE0-Nano), Quartus Prime 25.1std Lite, 4 ns target, Fmax from the Slow 1200mV 85C model. See [synth/results/README.md](../synth/results/README.md) for the full setup.

| N | LEs | Registers | 9-bit multipliers | Fmax (MHz) | Latency (cycles) | Time per product (ns) |
|---|---|---|---|---|---|---|
| 3 | 276 | 265 | 9 | 159.13 | 7 | 43.99 |
| 5 | 871 | 841 | 25 | 158.53 | 13 | 82.00 |
| 7 | 1,728 | 1,659 | 49 | 159.03 | 19 | 119.47 |

- Fmax stays at about 159 MHz for every N, while LEs and multipliers grow roughly as N². Each PE uses exactly one embedded 9-bit multiplier.
- The critical path runs from the controller's state register, through the input gating, into PE[0][0]'s multiply-accumulate. Row 0 and column 0 have no skew registers, so the gating sits directly in front of that PE.

## Folder Structure

```
parametrized/rtl/       pe, array_top, skew_top, matmul_ctrl, systolic_matmul
parametrized/tb/        tb_systolic_matmul (self-checking, end-to-end)
non_parametrized/rtl/   fixed 2x2 design: pe, array, skew, systolic_top
non_parametrized/tb/    tb_pe, tb_array, tb_skew, tb_systolic_top
archive/tb/             older testbenches: tb_pe (for the old PE without clear), tb_array_top, tb_skew_top
```

## Status

Core architecture complete, verified at N = 2, 3, 5 and 7, and synthesised. Not yet deployed to hardware.

## Future work

- **FPGA deployment** — build a board-level wrapper (hardcoded test stimulus, push-button reset, LED pass/fail indicator) for the DE0-Nano, assign pins, and confirm hardware results match simulation.
- **Tiling** — support matrices larger than N×N by streaming tile pairs through the array and accumulating partial sums across passes.
- **Memory-fed operands** — replace testbench-driven inputs with BRAM storage and address generators, so matrices are read from memory rather than driven externally.
- **Output readout strategy** — decide between parallel and serialized result readout for integration into a larger system.
