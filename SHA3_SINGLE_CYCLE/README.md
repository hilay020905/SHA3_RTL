# SHA-3 instruction-set extension architecture

This document describes the SHA-3 / Keccak hardware accelerator integrated into the Ibex RISC-V pipeline as a custom instruction-set extension (ISE), and the FPGA implementation results from the CW305 (Artix-7 `xc7a100tftg256-2`) Vivado 2024.2 build.

![Result](SHA3_SINGLE_CYCLE/IMAGES/FIG1.png)

The RISC-V core itself is unmodified Ibex apart from the decode hooks needed to route `CUSTOM_0` instructions to the accelerator.

## 1. Instruction interface

The accelerator is exposed to software as a single custom RISC-V instruction using the reserved **`CUSTOM_0`** major opcode:

| Field | Value |
|---|---|
| `opcode` | `7'b0001011` (`0x0b`, `OPCODE_SHA3`) |
| `funct3` | selects one of 7 sub-operations (`sha3_op_e`) |
| `rs1`, `rs2` | operation-dependent operands (data word, index, length) |
| `rd` | receives `sha3_result_o` |

`funct3` is decoded into the operation enum:

| `funct3` | Operation | Purpose |
|---|---|---|
| `000` | `SHA3_INIT` | Zero the 1600-bit Keccak state |
| `001` | `SHA3_CONFIG` | Report configured mode (SHA3-256 only in this version) |
| `010` | `SHA3_ABSORB` | XOR a 32-bit message word into the state at the rate offset given by `rs2[5:0]` |
| `011` | `SHA3_PAD` | Apply the SHA-3 `pad10*1` padding rule at byte offset `rs1[7:0]` |
| `100` | `SHA3_PERMUTE` | Run the full 24-round Keccak-f[1600] permutation |
| `101` | `SHA3_SQUEEZE` | Read a 32-bit digest word at index `rs1[2:0]` |
| `110` | `SHA3_STATUS` | Poll core busy/done status |

A software SHA3-256 hash is therefore a sequence of custom instructions: `INIT` → repeated `ABSORB`/`PERMUTE` for each 136-byte block → `PAD` → final `PERMUTE` → 8× `SQUEEZE` to read the 256-bit digest.

## 2. Datapath and bit widths

| Signal / structure | Width | Notes |
|---|---|---|
| Keccak state (`state_q`) | **1600 bits** | 25 lanes × 64 bits — the full Keccak-f[1600] state |
| Absorb / squeeze word | **32 bits** | Matches the RV32 register width; state is accessed 32 bits at a time |
| `absorb_word_idx_i` | 6 bits | Indexes up to 34 rate words (`0..33`) |
| `msg_len_bytes_i` | 8 bits | Byte offset for padding, up to 255 |
| `squeeze_word_idx_i` | 3 bits | Indexes 8 digest words (`0..7` → 256-bit output) |
| `round_q` (round counter) | 5 bits | Counts 0–23 across the 24 Keccak rounds |
| Rate (SHA3-256) | 1088 bits | 136 bytes = 34 × 32-bit words |
| Capacity | 512 bits | `1600 − 1088` |
| Digest | 256 bits | SHA3-256 only — 8 × 32-bit squeeze words |

All arithmetic in the round function operates on **64-bit lanes**, consistent with the Keccak-f[1600] specification, while the RISC-V-facing interface is 32 bits wide, so each lane is written/read as two absorb/squeeze operations.

### 2.1 State register

`sha3_state_reg` is a single 1600-bit flop bank (`state_q`), write-enabled (`state_we_i`) once per cycle. It is the single source of truth for the Keccak state and is shared — read and conditionally overwritten — by every operation unit.

### 2.2 Absorb

`sha3_absorb` XORs a 32-bit input word into the state at bit offset `word_idx × 32`, guarded so only the 34 rate words (`word_idx_i < 34`) are writable — the capacity portion of the state is never touched by absorb, preserving the security margin.

### 2.3 Padding

`sha3_padding` implements the SHA-3 `pad10*1` rule directly on the state bits: it XORs `0x06` at the byte offset following the last message byte (domain-separation + first pad bit), and unconditionally XORs `0x80` at byte 135 (the last byte of the 136-byte rate), setting the final pad bit — both in a single combinational pass.

### 2.4 Permutation — Keccak-f[1600]

`keccak_f1600` is the core compute engine. It is **not combinational for all 24 rounds** — it is a small sequential FSM that runs **one round per clock cycle**:

- On `start_i`, the state is latched and `round_q` resets to 0.
- Each cycle, `keccak_round` computes one full round (θ → ρ → π → χ → ι) combinationally and the result is registered back into `state_q`.
- `round_q` increments each cycle; when it reaches 23, `busy_o` deasserts and `done_o` pulses for one cycle.

A full permutation therefore takes **24 clock cycles**. Each round chains five step functions:

| Step | Function |
|---|---|
| θ (theta) | Column parity mixing across all 5 columns |
| ρ (rho) | Per-lane bit rotation (lookup-table offsets, 0–63 bits) |
| π (pi) | Lane permutation (fixed relabeling of the 5×5 lane grid) |
| χ (chi) | Row-wise nonlinear mixing (the only nonlinear step) |
| ι (iota) | XOR of a round constant into lane (0,0), breaking round symmetry |

Round constants and rotation offsets are precomputed in `sha3_constants_pkg` (`keccak_rc`, `rho_offset`) rather than derived at runtime.

### 2.5 Control

`sha3_core` is a small priority mux, not a general FSM: on any given cycle it either (a) commits a completed permutation round result back to the state register, or (b) if the permutation isn't busy applies whichever of init/absorb/pad the instruction requested, or kicks off a permutation. `busy_o`/`done_o` pass through directly from the permutation engine, so software polls `SHA3_STATUS` (or checks `rd`) between `PERMUTE` issues.

## 3. FPGA implementation results (Vivado 2024.2)

Build: `link_design → opt_design → place_design → phys_opt_design → route_design → write_bitstream`, targeting `top_cw305` on the CW305 board.

### 3.1 Timing

| Metric | Value | Meaning |
|---|---|---|
| Worst Negative Slack (WNS) | **+2.609 ns** | Positive — the design meets timing with margin |
| Total Negative Slack (TNS) | 0.000 | No accumulated setup violations |
| Worst Hold Slack (WHS) | +0.043 ns | Hold timing met, small margin |
| Total Hold Slack (THS) | 0.000 | No hold violations after the post-hold-fix pass |

Timing improved through the routing flow: the router's estimated WNS moved from an intermediate +2.505 ns (after global routing) to +2.535 ns, then +2.609 ns after delay/skew optimization and hold fixing — i.e. the accelerator's critical path (most likely inside the combinational θ/ρ/π/χ/ι chain of one Keccak round) was not the limiting factor for the target clock.

### 3.2 Routing

| Metric | Value |
|---|---|
| Global vertical routing utilization | 9.21% |
| Global horizontal routing utilization | 11.41% |
| Failed / unrouted nets | 0 |
| Node overlaps after rip-up & reroute | 0 |

Routing converged cleanly: an initial 7,495 node overlaps in the first global iteration were fully resolved within one rip-up-and-reroute pass.

### 3.3 Synthesis / netlist transformation

- 16 primitive instances were re-mapped during synthesis, including 10× `RAM32M` and 4× `RAM32X1D` — these are distributed-RAM (LUTRAM) primitives, consistent with the register-file and/or state-storage elements in the design being mapped into LUTRAM rather than pure flip-flops.
- One critical warning: a redundant `IBUF` on `clkgen/io_clk_ibuf` was removed because it wasn't driven by a top-level port — a clocking/constraints artifact, not a functional issue, and it did not block timing closure.
- Physical synthesis during placement combined 117 LUTs (LUT combining pass); no setup violations were found, so no DSP/BRAM/shift-register retiming was needed.
- 3 BUFG insertion candidates (including nets inside `u_sha3_core/u_keccak_f1600`) were skipped due to placement/routing conflicts.

### 3.4 Bitstream

- DRC: 0 errors at every checkpoint (post-opt, post-route, pre-bitstream).
- Bitstream compression saved 15,108,960 bits.
- Outputs: `lowrisc_ibex_demo_system_0.bit`, `top_cw305.bin`.

![Result](IMAGES/FIG2.png)
