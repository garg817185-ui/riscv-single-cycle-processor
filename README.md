# 32-Bit Single-Cycle RISC-V Processor (RV32I)

A modular, synthesizable **32-bit Single-Cycle RISC-V Processor** implemented from scratch in **Verilog-2001 HDL** and verified in **Xilinx Vivado XSIM**.

Every instruction completes Fetch, Decode, Execute, Memory Access, and Write-Back within a single clock cycle (`CPI = 1`).

---

## Highlights

- **Pure Verilog-2001 RTL:** Clean combinational and synchronous hardware design with zero latch inference, no multi-driver conflicts, and no SystemVerilog dependencies.
- **RV32I Instruction Subset:** Implements 9 core integer instructions across **R-Type**, **I-Type**, **S-Type**, and **B-Type** formats (`ADD`, `SUB`, `AND`, `OR`, `XOR`, `ADDI`, `LW`, `SW`, `BEQ`).
- **32 × 32-bit Register File:** Dual asynchronous read ports (`rs1`, `rs2`), single synchronous write port (`rd`), and hardwired zero protection on `x0`.
- **Modular Hierarchy:** 12 dedicated RTL modules separated into fetch, decode/control, execute, memory, branch, datapath integration, and top-level wrapper (`riscv_top`).
- **Self-Checking Verification:** Unit testbenches for individual modules plus a full-system testbench (`riscv_top_tb.v`) running an 18-instruction machine-code program (`instructions.mem`) — **15/15 checks verified passing in Vivado XSIM**.

---

## Supported Instructions

| Instruction | Type | Opcode (`[6:0]`) | `funct3` (`[14:12]`) | `funct7` (`[31:25]`) | Operation |
|---|---|---|---|---|---|
| `ADD` | R-Type | `0110011` | `000` | `0000000` | `rd = rs1 + rs2` |
| `SUB` | R-Type | `0110011` | `000` | `0100000` | `rd = rs1 - rs2` |
| `AND` | R-Type | `0110011` | `111` | `0000000` | `rd = rs1 & rs2` |
| `OR` | R-Type | `0110011` | `110` | `0000000` | `rd = rs1 \| rs2` |
| `XOR` | R-Type | `0110011` | `100` | `0000000` | `rd = rs1 ^ rs2` |
| `ADDI` | I-Type | `0010011` | `000` | — | `rd = rs1 + sext(imm)` |
| `LW` | I-Type | `0000011` | `010` | — | `rd = Mem[rs1 + sext(imm)]` |
| `SW` | S-Type | `0100011` | `010` | — | `Mem[rs1 + sext(imm)] = rs2` |
| `BEQ` | B-Type | `1100011` | `000` | — | `if (rs1 == rs2) PC += sext(imm)` |

---

## Processor Architecture

```text
         +------------------------------------------------------------------+
         |                                                                  |
         v                                                                  |
      +------+     +--------+     +--------------+     +---------+     +-----------+
      |  PC  |---->|  IMEM  |---->| Control Unit |     | Imm Gen |     |  Branch   |
      +------+     +--------+     +--------------+     +---------+     |   Unit    |
         ^             |                 |                  |          +-----------+
         |             v                 v                  v                ^
         |        +---------+       +---------+        +----------+          |
         |        | RegFile |------>|  ALU    |------->| Data Mem |          |
         |        | (32x32) |       | Control |        | (64x32)  |          |
         |        +---------+       +---------+        +----------+          |
         |             ^                 |                  |                |
         |             |                 v                  v                |
         |             +-----------[ Write-Back MUX ]<------+                |
         |                                                                   |
         +-------------------------------------------------------------------+
```

The processor connects 11 functional blocks inside [`single_cycle_datapath.v`](rtl/single_cycle_datapath.v) and wraps them in [`riscv_top.v`](rtl/riscv_top.v):

1. **Fetch:** `pc` holds the byte address; `instruction_memory` asynchronously fetches the 32-bit word (`addr[7:2]`, 64-word ROM initialized via `$readmemh`).
2. **Decode & Register Read:** `control_unit` generates `reg_write`, `alu_src`, `alu_op`, `mem_write`, `mem_read`, `mem_to_reg`, and `branch`; `register_file` outputs `rs1`/`rs2` while `immediate_generator` sign-extends I/S/B-type immediates.
3. **Execute:** `alu_control` decodes `alu_op`, `funct3`, and `funct7[5]`; the `ALUSrc` `mux` chooses between `rs2` and `imm_ext`; `alu` produces `alu_result` and `zero_flag`.
4. **Memory & Write-Back:** `data_memory` (64 × 32-bit words) performs combinational reads (`LW`) and synchronous writes (`SW`); the `WriteBack` `mux` routes either `alu_result` or `read_data` back to `rd`.
5. **Next PC:** `branch_unit` computes `PC + 4` and `PC + imm_ext` in parallel and selects the branch target when `branch & zero_flag` is asserted.

For detailed port definitions, control signal truth tables, and instruction-by-instruction walkthroughs, see **[docs/architecture.md](docs/architecture.md)**.

---

## Repository Structure

```text
Single_Cycle_RISC_Processor/
├── rtl/
│   ├── pc.v                      # Program Counter (synchronous reset)
│   ├── instruction_memory.v      # 64x32-bit Instruction ROM ($readmemh)
│   ├── register_file.v           # 32x32-bit Register File (x0 hardwired to 0)
│   ├── control_unit.v            # Main Opcode Decoder
│   ├── immediate_generator.v     # I-Type, S-Type, and B-Type Sign Extender
│   ├── alu.v                     # 32-bit ALU (ADD, SUB, AND, OR, XOR + zero_flag)
│   ├── alu_control.v             # Secondary ALU Operation Decoder
│   ├── data_memory.v             # 64x32-bit Data RAM (LW async read, SW sync write)
│   ├── mux.v                     # Parameterized 2:1 Multiplexer
│   ├── branch_unit.v             # PC+4 / Branch Target Selection
│   ├── single_cycle_datapath.v   # Complete 11-module Datapath Integration
│   └── riscv_top.v               # Top-Level Processor Wrapper (clk, rst)
├── testbench/
│   ├── pc_tb.v                   # PC & Instruction Memory unit testbench
│   ├── register_file_tb.v        # Register File unit testbench
│   ├── imm_gen_tb.v              # Immediate Generator unit testbench
│   ├── alu_tb.v                  # ALU & ALU Control unit testbench
│   ├── control_unit_tb.v         # Control Unit & MUX unit testbench
│   ├── data_mem_branch_tb.v      # Data Memory & Branch Unit testbench
│   └── riscv_top_tb.v            # Full-processor self-checking testbench
├── program/
│   └── instructions.mem          # 64-word hex program (18 test instructions + NOPs)
├── docs/
│   └── architecture.md           # Architecture & module-level reference
└── README.md
```

---

## Verification & Simulation (Vivado XSIM)

### Full-System Test (`riscv_top_tb.v`)

The test program in [`program/instructions.mem`](program/instructions.mem) validates all 9 instructions and edge cases in one run:

- **Arithmetic & Logic:** `ADDI`, `ADD`, `SUB`, `AND`, `OR`, `XOR` (`x1`–`x8`, `x12`)
- **Memory Round-Trip:** `SW` stores `x3` (`8`) and `x4` (`2`) to `mem[0]` and `mem[1]`; `LW` loads them back into `x9` and `x10`
- **Branch Not-Taken:** `BEQ x1, x2, +8` (`5 != 3`) falls through to `ADDI x11, x0, 42` (`x11 = 42`)
- **Branch Taken:** `BEQ x1, x12, +8` (`5 == 5`) skips `ADDI x13, x0, 99` and lands on `ADDI x13, x0, 100` (`x13 = 100`)
- **`x0` Protection:** Verifies `x0` remains `0`

### Running via Vivado XSIM CLI

> **Note:** If you clone this repository to a different location, update the `MEM_FILE` path in `rtl/riscv_top.v` and `testbench/riscv_top_tb.v` to your local `program/instructions.mem` path using forward slashes (`/`).

```bash
xvlog rtl/*.v testbench/riscv_top_tb.v
xelab riscv_top_tb -debug typical -s riscv_sim
xsim riscv_sim -runall
```

In the **Vivado GUI**, add `rtl/*.v` as Design Sources, `testbench/riscv_top_tb.v` as Simulation Source (set as top), and run **Behavioral Simulation** (`restart; run 350ns` in the Tcl Console).

### Sample Verification Output

```text
=============================================================
   FINAL SUMMARY
=============================================================
   Total Checks  : 15
   PASSED        : 15
   FAILED        : 0

   *** ALL TESTS PASSED! RISC-V PROCESSOR IS VERIFIED! ***
=============================================================
```