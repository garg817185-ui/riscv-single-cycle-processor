# RISC-V Single-Cycle Processor — Architecture Documentation

## 1. What is a Single-Cycle Processor?

A Single-Cycle Processor executes every instruction in exactly one clock cycle.
The entire instruction pipeline — Fetch, Decode, Execute, Memory, WriteBack —
happens within a single clock period.

Advantages:
- Simple design, easy to understand
- No pipeline hazards

Disadvantages:
- Clock period limited by slowest instruction (usually LW)
- Poor performance vs. pipelined designs

## 2. What is RISC-V?

RISC-V is an open-source Instruction Set Architecture (ISA).
RV32I is the base integer ISA for 32-bit implementations.

Key properties:
- 32 general-purpose registers (x0 to x31), each 32 bits wide
- x0 is hardwired to zero
- Fixed 32-bit instruction width
- Load/Store architecture (only LW/SW access memory)

## 3. Instruction Formats

R-Type: [funct7|rs2|rs1|funct3|rd|opcode]
I-Type: [imm[11:0]|rs1|funct3|rd|opcode]
S-Type: [imm[11:5]|rs2|rs1|funct3|imm[4:0]|opcode]
B-Type: [imm[12|10:5]|rs2|rs1|funct3|imm[4:1|11]|opcode]

## 4. Module Descriptions

### pc.v — Program Counter
- Holds address of current instruction
- Increments by 4 each cycle
- Loads branch target when BEQ is taken

### instruction_memory.v — Instruction Memory
- Read-only memory (ROM)
- Loaded from instructions.mem at simulation start
- Outputs 32-bit instruction given a byte address

### register_file.v — Register File
- 32 registers, each 32 bits
- Two asynchronous read ports
- One synchronous write port (rising edge)
- x0 always reads 0, writes to x0 are ignored

### control_unit.v — Control Unit
- Decodes opcode[6:0]
- Generates: RegWrite, ALUSrc, MemWrite, MemRead, MemToReg, Branch, ALUOp[1:0]

### immediate_generator.v — Immediate Generator
- Extracts and sign-extends immediate from instruction
- Handles I-Type, S-Type, B-Type formats

### alu.v — ALU
- Performs: ADD, SUB, AND, OR, XOR
- Outputs: 32-bit result + zero flag

### alu_control.v — ALU Control
- Takes ALUOp[1:0] + funct3 + funct7[5]
- Outputs 3-bit ALU operation code

### data_memory.v — Data Memory
- Synchronous write (SW), asynchronous read (LW)
- 32-bit word-addressable

### mux.v — 2-to-1 Multiplexer
- Used for ALUSrc selection (reg vs imm)
- Used for WriteBack selection (ALU result vs mem data)

### branch_unit.v — Branch Logic
- Computes: branch_taken = Branch AND Zero
- Selects next PC: branch_target or PC+4

### single_cycle_datapath.v — Datapath
- Instantiates and connects all modules
- Implements complete instruction datapath

### riscv_top.v — Top Level
- Wraps the datapath with clock and reset
- Entry point for synthesis and simulation

## 5. Control Signal Table

| Instruction | RegWrite | ALUSrc | MemWrite | MemRead | MemToReg | Branch | ALUOp |
|-------------|----------|--------|----------|---------|----------|--------|-------|
| R-Type      |    1     |   0    |    0     |    0    |    0     |   0    |  10   |
| ADDI        |    1     |   1    |    0     |    0    |    0     |   0    |  10   |
| LW          |    1     |   1    |    0     |    1    |    1     |   0    |  00   |
| SW          |    0     |   1    |    1     |    0    |    X     |   0    |  00   |
| BEQ         |    0     |   0    |    0     |    0    |    X     |   1    |  01   |

## 6. Instruction Execution Walkthroughs

### ADD x3, x1, x2
1. PC outputs current address to Instruction Memory
2. Instruction Memory returns ADD encoding
3. Control Unit decodes opcode=0110011 (R-Type)
   -> RegWrite=1, ALUSrc=0, MemWrite=0, MemToReg=0, ALUOp=10
4. Register File reads x1, x2
5. ALU Control: funct3=000, funct7=0 -> ADD operation
6. ALU: result = x1 + x2, zero flag computed
7. WriteBack MUX (MemToReg=0): selects ALU result
8. Register File writes result to x3
9. PC = PC + 4

### LW x5, 8(x1)
1. PC -> Instruction Memory -> LW encoding
2. Control: RegWrite=1, ALUSrc=1, MemRead=1, MemToReg=1, ALUOp=00
3. Register File reads x1
4. Imm Gen: sign-extends 8 to 32 bits
5. ALUSrc MUX: selects immediate (8)
6. ALU: result = x1 + 8 (memory address), ALUOp=00 -> always ADD
7. Data Memory reads word at address (x1+8)
8. WriteBack MUX (MemToReg=1): selects memory data
9. Memory data written to x5
10. PC = PC + 4

### SW x6, 12(x2)
1. Control: RegWrite=0, ALUSrc=1, MemWrite=1, ALUOp=00
2. Imm Gen: sign-extends 12
3. ALU: address = x2 + 12
4. Data Memory writes x6 to that address
5. PC = PC + 4

### BEQ x1, x2, offset
1. Control: Branch=1, ALUSrc=0, RegWrite=0, ALUOp=01
2. Register File reads x1, x2
3. ALU: result = x1 - x2 (ALUOp=01 -> SUB)
4. If zero_flag=1: next_PC = PC + sign_extend(offset<<1)
   If zero_flag=0: next_PC = PC + 4

## 7. Datapath Signal Flow

PC_out -> instr_addr -> instruction[31:0]
instruction[19:15] -> rs1 -> read_data1 -> ALU operand A
instruction[24:20] -> rs2 -> read_data2 -> ALUSrc MUX input 0
instruction[11:7]  -> rd  -> write register address
instruction[6:0]   -> opcode -> Control Unit
instruction[14:12] -> funct3 -> ALU Control
instruction[31:25] -> funct7 -> ALU Control
imm_ext -> ALUSrc MUX input 1
ALUSrc MUX output -> ALU operand B
ALU result -> Data Memory address (for LW/SW)
ALU result -> WriteBack MUX input 0
Data Memory output -> WriteBack MUX input 1
WriteBack MUX output -> Register File write data
