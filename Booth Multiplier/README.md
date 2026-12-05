# Booth Radix-4 Signed Parametrized Multiplier

A parametrized signed multiplier built from scratch with Radix-4 Booth algorithm, with two interchangeable summing backends: sequential adder and recursive Wallace compressor tree.

## Overview

Given two 'WIDTH'-bit signed two's complement operands, the design produces '2*WIDTH'-bit signed product.
Radix-4 Booth algorithm groups the multiplier into overlapping 3-bit windows, halving the number of partial products.
Each partial product is computed without any multiplication hardware, instead only uses shifts and inversions.

Two designs exist side by side:
**Sequential Adder** ('booth multiplier') : 
Sums up all partial-product rows with a plain chain of addition operators. This design is simple but scales poorly with higher width multiplications.

**Compressor-Tree Design** ('booth_multiplier_tree_recursive') : 
Summation is done via recursive 3:2 carry-save reduction tree, turning linear chain of additions down to 'O(log N)' levels of parallel compression. This can be scaled toward wider operands.

## Module Hierarchy

```
booth_multiplier_tree_recursive.sv          (Top Level)
                |
                +- booth_group_encoder.sv   (Groups into overlapping 3-bit windows)
                +- booth_encoder.sv         (Encodes each group)
                |
                +- booth_pp_gen.sv          (Computes each group's partial product magnitude)
                |
                |
                +- booth_pp_align.sv        (Sign extends and shifts partial product into correct position)
                |
                |
                +- booth_neg_align.sv       (Produces '+1' correction bit for correct inversion)
                |
                |
                +- booth_reduce_tree.sv     
                +- booth_compressor_3to2.sv (Recursively reduces rows + correction bits down to 2 rows)

final product = (tree's 2 output rows) added with simple addition
```

## Things to read before to understand RTL better

'booth_pp_gen' 's negate output is simply one's complement, and the "+1" needed to complete the true negation is added separately by 'booth_pp_align' as a single bit at the correct position. This design decision is made to avoid building a small incrementer per partial product.

Compressor's per-stage overflow bit is dropped since the true final product will anyhow be contained within '2*WIDTH'-bits.

'booth_reduce_tree' is fully recursive. It groups and compresses down to 2 rows, otherwise instantiating a smaller copy of itself and stop exactly at 2 rows.(base case)

## Unsigned wrapper (`booth_mul_unsigned`)

The project uses unsigned integers. `booth_mul_unsigned` turns the signed core into an unsigned `WIDTH` × `WIDTH` multiplier:

- Both operands are zero-extended by 2 bits, and the signed core runs at `WIDTH+2` bits.
- Zero-extended operands are always non-negative, so the signed product equals the unsigned product. The low `2*WIDTH` bits are the result; the top 4 bits of the core output are always 0.
- 2 bits, not 1, keep the core's width even, because radix-4 Booth groups the bits in pairs. The cost is one extra partial-product row compared with the signed `WIDTH`-bit core.

This is the **performance (latency)** multiplier for part (A). It is fully combinational, so a multiply takes one clock period.

## Verification Status

**Signed core.** Fully verified end-to-end at 'WIDTH = 8', both sequential and compressor adding methods against hand-derived products covering (+,+), (+,-) and (-,-) cases.

Every individual module has its own self-checking testbench, with hand derived edge cases and randomized testing for compressor based modules.

**Unsigned wrapper.** `tb_booth_mul_unsigned` is a self-checking testbench for `booth_mul_unsigned`:

- Compares every product against a reference model (`a * b` at `2*WIDTH` bits).
- 81 corner-value pairs (0, 1, 2, 3, values around the MSB, all ones minus one, all ones).
- At `WIDTH = 8`, all 65,536 operand pairs (exhaustive).
- 10,000 random pairs at every width.

| Simulator | WIDTH | Tests | Result |
|---|---|---|---|
| Verilator | 8–128 | – | PASS |
| Cadence Xcelium | 8 | 75,617 (all 65,536 pairs + corners + 10,000 random) | PASS |

The testbench was checked by deliberately breaking the design; it caught the fault.

## Synthesis Results

Cyclone IV E EP4CE22F17C6 (DE0-Nano), Quartus Prime 25.1std Lite, 4 ns target, Fmax from the Slow 1200mV 85C model. See [synth/results/README.md](../synth/results/README.md) for the full setup.

Quartus only measures Fmax between registers, so [`synth/booth_mul_unsigned_reg.sv`](../synth/booth_mul_unsigned_reg.sv) adds input and output registers around `booth_mul_unsigned`. The register-to-register path is the multiplier itself; the wrapper's registers are only there for the measurement.

| Width | LEs | Registers | Fmax (MHz) | Latency (cycles) | Time per multiply (ns) | Critical path | Fits EP4CE22? |
|---|---|---|---|---|---|---|---|
| 32 | 2,519 | 128 | 90.18 | 1 | 11.09 | input register → Booth core → output register | Yes |
| 64 | 9,208 | 256 | 61.87 | 1 | 16.16 | input register → Booth core → output register | Yes |
| 128 | 35,923 | 512 | – | 1 | – | – | No |

W=128 was run as Analysis & Synthesis only: it needs 35,923 LEs, 161 % of the device's 22,320.

## Simulation Notes

Cadence Xcelium via edaplayground is extensively used to verify this IP. The unsigned wrapper was also run in Verilator at 'WIDTH' 8–128.

## Folder Structure

```
rtl/                            compressor based adder design, plus booth_mul_unsigned (unsigned wrapper)
rtl/top                         DE0-Nano top level wrapper (still in progress)
tb/                             testbenches for compressor based adder design, plus tb_booth_mul_unsigned
archive/rtl                     sequential based adder design
archive/tb                      testbenches for sequential based adder design
```

The synthesis-only register wrapper is in [`synth/booth_mul_unsigned_reg.sv`](../synth/booth_mul_unsigned_reg.sv).

## Next steps

Area optimization by utilizing a shortened-sign-extension optimization in 'booth_pp_align'. This is the route to fitting the 128-bit multiplier on the EP4CE22.

DE0-Nano top level wrapper in 'rtl/top' (still in progress).