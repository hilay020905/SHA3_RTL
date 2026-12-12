# SHA3_HASH multicycle single instruction architecture

This document covers the second design variant (`RTL-SHA3-MULTICYCLE`), which adds a new **`SHA3_HASH`** instruction on top of the original per-operation SHA-3 ISE. Where the original design required software to issue `INIT` → `ABSORB` → `PAD` → `PERMUTE` → `SQUEEZE` as five-plus separate custom instructions, `SHA3_HASH` runs that entire sequence in hardware behind a single instruction, stalling the Ibex pipeline until the digest is ready. This document only covers what's new here — the FSM and the pipeline stall integration — see the earlier architecture writeup for the shared `sha3_core` / Keccak-f[1600] internals, which are unchanged.

![Result](IMAGES/FIG4.png)


## 1. What changed vs. the per-operation design

| | Per-op design | `SHA3_HASH` design |
|---|---|---|
| Instructions per hash | 1 `INIT` + N×(`ABSORB`+`PERMUTE`) + `PAD` + `PERMUTE` + 8×`SQUEEZE` | 1 `SHA3_HASH` (+ up to 8×`SQUEEZE` to read the full digest) |
| Sequencing | Done by software, polling `SHA3_STATUS`/busy between steps | Done by hardware (`hash_fsm_e`) |
| Pipeline behavior | Each instruction retires in 1 cycle; software loop handles waiting | Single instruction **stalls the ID stage** for the full operation |
| `funct3` used | `000`–`110` (7 ops) | adds `111` (`SHA3_HASH`) — 8th value, still fits in 3 bits |

Both instruction styles coexist: legacy per-op instructions are gated to only issue while the hash FSM is idle, so a `SHA3_HASH` in flight can't be interleaved with a manual `ABSORB`/`PERMUTE`.

## 2. Instruction interface

| Field | Value |
|---|---|
| `opcode` | `0x0b` (`CUSTOM_0`, unchanged) |
| `funct3` | `3'b111` → `SHA3_HASH` |
| `rs1` | 32-bit message word (single word, latched into `hash_word_q`) |
| `rs2[7:0]` | message length in bytes, latched into `hash_len_q` |
| `rd` | digest word 0 once the instruction completes (additional words via `SHA3_SQUEEZE`, `rs1 = 0..7`) |

**Current limitation:** because only one 32-bit `rs1` word is latched at instruction issue, `SHA3_HASH` in this version hashes a single word (≤4 bytes) of input per invocation — it does not internally loop over multiple absorb blocks. Hashing longer messages still requires the manual `ABSORB`/`PERMUTE` sequence per 136-byte block, with `SHA3_HASH`-style automation reserved for the final short block. This is a property of the current RTL, not a Keccak limitation — the state machine has the structure to extend to multi-word absorb in a future revision.

## 3. The `hash_fsm_e` state machine

Implemented in `sha3_ise_wrapper.sv`, driving the same `sha3_core` used by the manual instructions:

```
IDLE → INIT → ABSORB → PAD → PERMUTE → WAIT → DONE → (back to IDLE)
```

| State | Cycles | Behavior |
|---|---|---|
| `HASH_IDLE` | 1 | Detects `SHA3_HASH` (`hash_start`), latches `rs1`→`hash_word_q` and `rs2[7:0]`→`hash_len_q` |
| `HASH_INIT` | 1 | Drives `core_init` — zeroes the 1600-bit state register |
| `HASH_ABSORB` | 1 | Drives `core_absorb` with the latched word at rate index 0 |
| `HASH_PAD` | 1 | Drives `core_pad` with the latched length — applies `pad10*1` |
| `HASH_PERMUTE` | 1 | Drives `core_permute` — issues `start_i` to `keccak_f1600` |
| `HASH_WAIT` | 24 | Holds while the Keccak-f[1600] permutation runs its 24 rounds (`core_busy`); advances to `DONE` on `core_done` |
| `HASH_DONE` | ≥1 | Holds `sha3_done_o`/result valid until the stalled instruction retires (`sha3_instr_i` deasserts), then returns to `IDLE` |

End-to-end, one `SHA3_HASH` takes roughly **1 (idle/latch) + 4 (init/absorb/pad/permute-issue) + 24 (permutation) + 1 (done) ≈ 30 clock cycles**, entirely inside one instruction, versus the same 30-ish cycles being spread across 4+ separately-fetched and separately-retired instructions (plus any software polling overhead) in the original design.

## 4. Pipeline stall integration

This is the significant new piece of RTL outside the SHA-3 core itself — `SHA3_HASH` is wired into Ibex's existing multicycle-instruction machinery (`ibex_id_stage.sv`, `ibex_core.sv`), the same mechanism used for multiply/divide and load/store:

- **`ibex_core.sv`** instantiates `sha3_ise_wrapper` and computes:
  ```systemverilog
  sha3_stall_ex = sha3_instr_ex && (sha3_op_ex == SHA3_HASH) && sha3_busy && !sha3_done;
  ```
- **`ibex_id_stage.sv`** feeds this into `sha3_stall_i`. The ID/EX stage's `id_fsm_q` (`FIRST_CYCLE` / `MULTI_CYCLE`) moves `SHA3_HASH` into `MULTI_CYCLE` state alongside the existing MUL/DIV and LSU cases, and asserts `stall_sha3` — which folds into the shared `stall_id` signal — for every cycle `sha3_stall_i` is high.
- The instruction only retires (`id_fsm_d = FIRST_CYCLE`, register file write enabled) once `sha3_stall_i` drops and `ready_wb_i` is set.

Net effect: fetch and decode of subsequent instructions genuinely stall for the ~30-cycle duration of the hash, rather than software spin-polling a status register — the same hardware guarantee Ibex already gives for a multi-cycle multiply or a memory access that misses.

`sha3_busy_o` is asserted combinationally the instant `SHA3_HASH` is seen in `HASH_IDLE` (`hash_start`), so the stall begins on the very first cycle the instruction is in EX, before the FSM has even moved off `IDLE` — there's no bubble where the pipeline could incorrectly treat the instruction as single-cycle.

## 5. Result semantics

| `funct3` | `rd` value |
|---|---|
| `SHA3_HASH` | Digest word 0 (per implementation comment; remaining words read via `SHA3_SQUEEZE`) |
| `SHA3_INIT` / `SHA3_CONFIG` / `SHA3_ABSORB` / `SHA3_PAD` | Unchanged from the per-op design |
| `SHA3_PERMUTE` / `SHA3_STATUS` | `{30'b0, hash_done_q, core_busy}` — now reflects the shared `hash_done_q`, so status queries are consistent whether a manual `PERMUTE` or an in-flight `SHA3_HASH` is being tracked |


## Build Commands

```bash
cd ~/ibex-sha3-ise
source ~/.venv/bin/activate
cd ~/ibex-sha3-ise/build/lowrisc_ibex_demo_system_0/synth_cw305-vivado

cat > run_full_build.tcl <<'EOF'
source lowrisc_ibex_demo_system_0.tcl
source lowrisc_ibex_demo_system_0_run.tcl
EOF

vivado -mode batch -source run_full_build.tcl -log vivado_full.log -journal vivado_full.jou
```
