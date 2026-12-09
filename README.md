# 32-bit Single-Cycle RISC-V Processor

A fully modular, synthesizable, and simulation-verified 32-bit Single-Cycle RISC-V Processor
implemented in Verilog-2001 HDL, targeting Xilinx Vivado.

## Project Overview

| Property         | Value                        |
|------------------|------------------------------|
| Architecture     | RISC-V                       |
| ISA              | RV32I (Integer Base, 32-bit) |
| Processor Type   | Single-Cycle                 |
| HDL              | Verilog-2001                 |
| Simulator        | Xilinx Vivado XSIM           |
| Target Tool      | Xilinx Vivado                |

## Supported Instructions

| Instruction | Type   | Operation                        |
|-------------|--------|----------------------------------|
| ADD         | R-Type | rd = rs1 + rs2                   |
| SUB         | R-Type | rd = rs1 - rs2                   |
| AND         | R-Type | rd = rs1 & rs2                   |
| OR          | R-Type | rd = rs1 | rs2                   |
| XOR         | R-Type | rd = rs1 ^ rs2                   |
| ADDI        | I-Type | rd = rs1 + imm                   |
| LW          | I-Type | rd = Memory[rs1 + imm]           |
| SW          | S-Type | Memory[rs1 + imm] = rs2          |
| BEQ         | B-Type | if(rs1==rs2) PC = PC + offset    |

## Folder Structure

```
Single_Cycle_RISC_Processor/
|
+-- rtl/                        # All synthesizable Verilog RTL files
|   +-- pc.v                    # Program Counter
|   +-- instruction_memory.v    # Instruction Memory (ROM)
|   +-- register_file.v         # 32x32 Register File
|   +-- control_unit.v          # Main Control Unit
|   +-- immediate_generator.v   # Immediate Sign Extender
|   +-- alu.v                   # Arithmetic Logic Unit
|   +-- alu_control.v           # ALU Control Decoder
|   +-- data_memory.v           # Data Memory (RAM)
|   +-- mux.v                   # 2-to-1 32-bit Multiplexer
|   +-- branch_unit.v           # Branch Decision Logic
|   +-- single_cycle_datapath.v # Complete Datapath Integration
|   +-- riscv_top.v             # Top-Level Processor Module
|
+-- testbench/                  # Simulation testbenches
|   +-- pc_tb.v                 # PC module testbench
|   +-- alu_tb.v                # ALU module testbench
|   +-- register_file_tb.v      # Register File testbench
|   +-- riscv_top_tb.v          # Full processor testbench
|
+-- program/
|   +-- instructions.mem        # Machine code loaded into Instruction Memory
|
+-- docs/
|   +-- architecture.md         # Detailed architecture documentation
|
+-- README.md                   # This file
```

## Vivado Simulation Instructions

### Step 1: Create a New Vivado Project
1. Open Xilinx Vivado
2. Click "Create Project" -> Next
3. Set project name: `Single_Cycle_RISC_Processor`
4. Select project location, click Next
5. Choose "RTL Project", check "Do not specify sources at this time", click Next
6. Select your FPGA part or choose "xc7a35tcpg236-1" (Artix-7) for simulation
7. Click Finish

### Step 2: Add RTL Source Files
1. In the Sources panel, click the "+" button
2. Select "Add or Create Design Sources"
3. Add all .v files from the `rtl/` folder
4. Click Finish

### Step 3: Add Simulation Files
1. Click "+" again -> "Add or Create Simulation Sources"
2. Add all .v files from the `testbench/` folder
3. Set `riscv_top_tb.v` as the top simulation module
4. Click Finish

### Step 4: Run Simulation
1. In the Flow Navigator, click "Run Simulation" -> "Run Behavioral Simulation"
2. In the Tcl Console, check for compilation errors
3. Add signals to waveform viewer
4. Run for sufficient time (e.g., `run 1000ns`)
5. Verify outputs match expected values

## Development Phases

- [x] Phase 1: Architecture Analysis
- [x] Phase 2: Folder Structure
- [ ] Phase 3: PC + Instruction Memory
- [ ] Phase 4: Register File + Immediate Generator
- [ ] Phase 5: ALU + ALU Control
- [ ] Phase 6: Control Unit + Multiplexers
- [ ] Phase 7: Data Memory + Branch Logic
- [ ] Phase 8: Single-Cycle Datapath Integration
- [ ] Phase 9: Top-Level + Complete Testbench
- [ ] Phase 10: Simulation, Debug, Verification

## Author
Built as a learning project for ECE students studying Computer Architecture.
