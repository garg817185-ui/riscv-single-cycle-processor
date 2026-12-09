//=============================================================================
// Module  : single_cycle_datapath.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Integrates all 10 sub-modules into one complete datapath.
//           Every supported instruction flows through this module in one cycle.
//
// Instantiated Modules (in datapath order):
//   1. pc                — Program Counter
//   2. instruction_memory — Fetches 32-bit instruction at pc_out
//   3. control_unit      — Decodes opcode, generates all control signals
//   4. register_file     — Reads rs1/rs2, writes rd on clock edge
//   5. immediate_generator — Sign-extends instruction immediate
//   6. alu_control       — Decodes funct3/funct7 into exact ALU operation
//   7. mux (ALUSrc)      — Selects ALU operand B: register vs immediate
//   8. alu               — Computes result; produces zero_flag for BEQ
//   9. data_memory       — Reads (LW) or writes (SW) data
//  10. mux (WriteBack)   — Selects register write data: ALU result vs mem data
//  11. branch_unit       — Computes next_pc (PC+4 or branch target)
//
// Supported Instructions:
//   R-Type : ADD, SUB, AND, OR, XOR
//   I-Type : ADDI, LW
//   S-Type : SW
//   B-Type : BEQ
//=============================================================================

module single_cycle_datapath #(
    // Path to instruction memory hex file — override at instantiation
    parameter MEM_FILE = "instructions.mem"
)(
    input wire clk,   // System clock — all sequential elements use this
    input wire rst    // Active-high synchronous reset
);

    //=========================================================================
    // INTERNAL WIRES — Connections between all modules
    // Named to match the signal they carry for readability
    //=========================================================================

    // --- Stage 1: Instruction Fetch ---
    wire [31:0] pc_out;         // Current PC address ? Instruction Memory
    wire [31:0] instruction;    // 32-bit instruction word fetched

    // --- Instruction Fields (extracted from instruction bus) ---
    wire [6:0]  opcode;         // instruction[6:0]
    wire [4:0]  rs1_addr;       // instruction[19:15] — source reg 1 address
    wire [4:0]  rs2_addr;       // instruction[24:20] — source reg 2 address
    wire [4:0]  rd_addr;        // instruction[11:7]  — destination reg address
    wire [2:0]  funct3;         // instruction[14:12] — operation subtype
    wire        funct7_5;       // instruction[30]    — funct7 bit 5 (ADD/SUB)

    // --- Stage 2: Control Signals (from Control Unit) ---
    wire        reg_write;      // 1 = write result to register file
    wire        alu_src;        // 0 = use rs2, 1 = use immediate
    wire [1:0]  alu_op;         // Coarse ALU operation hint
    wire        mem_write;      // 1 = write to data memory (SW)
    wire        mem_read;       // 1 = read from data memory (LW)
    wire        mem_to_reg;     // 0 = ALU result to rd, 1 = mem data to rd
    wire        branch;         // 1 = branch instruction (BEQ)

    // --- Stage 2: Register File Outputs ---
    wire [31:0] read_data1;     // Value of rs1 from register file
    wire [31:0] read_data2;     // Value of rs2 from register file

    // --- Stage 2: Immediate Generator Output ---
    wire [31:0] imm_ext;        // Sign-extended immediate value

    // --- Stage 3: ALU Stage ---
    wire [2:0]  alu_control;    // Exact operation code for ALU
    wire [31:0] alu_operand_b;  // ALU input B (from ALUSrc MUX)
    wire [31:0] alu_result;     // ALU computed result
    wire        zero_flag;      // 1 if alu_result == 0 (used for BEQ)

    // --- Stage 4: Memory Stage ---
    wire [31:0] mem_read_data;  // Data loaded from data memory (LW)

    // --- Stage 5: Write-Back Stage ---
    wire [31:0] write_back_data; // Data written to register file

    // --- PC Control ---
    wire [31:0] next_pc;        // Next PC value ? PC module input

    //=========================================================================
    // INSTRUCTION FIELD EXTRACTION (combinational wiring, no logic needed)
    //=========================================================================
    assign opcode    = instruction[6:0];
    assign rs1_addr  = instruction[19:15];
    assign rs2_addr  = instruction[24:20];
    assign rd_addr   = instruction[11:7];
    assign funct3    = instruction[14:12];
    assign funct7_5  = instruction[30];     // Bit 5 of funct7: 0=ADD, 1=SUB

    //=========================================================================
    // MODULE 1: Program Counter
    // Holds current instruction address. Updates on every rising clock edge.
    // next_pc comes from Branch Unit (PC+4 or branch target).
    //=========================================================================
    pc u_pc (
        .clk     (clk),
        .rst     (rst),
        .next_pc (next_pc),
        .pc_out  (pc_out)
    );

    //=========================================================================
    // MODULE 2: Instruction Memory
    // Read-only ROM. Outputs the 32-bit instruction at pc_out (combinational).
    //=========================================================================
    instruction_memory #(
        .MEM_FILE (MEM_FILE)
    ) u_imem (
        .addr        (pc_out),
        .instruction (instruction)
    );

    //=========================================================================
    // MODULE 3: Control Unit
    // Decodes opcode ? generates all 7 control signals.
    // Purely combinational.
    //=========================================================================
    control_unit u_ctrl (
        .opcode     (opcode),
        .reg_write  (reg_write),
        .alu_src    (alu_src),
        .alu_op     (alu_op),
        .mem_write  (mem_write),
        .mem_read   (mem_read),
        .mem_to_reg (mem_to_reg),
        .branch     (branch)
    );

    //=========================================================================
    // MODULE 4: Register File
    // Two async read ports (rs1, rs2). One sync write port (rd).
    // write_back_data comes from WriteBack MUX (after ALU or memory).
    //=========================================================================
    register_file u_regfile (
        .clk        (clk),
        .rst        (rst),
        .rs1        (rs1_addr),
        .rs2        (rs2_addr),
        .rd         (rd_addr),
        .write_data (write_back_data),
        .reg_write  (reg_write),
        .read_data1 (read_data1),
        .read_data2 (read_data2)
    );

    //=========================================================================
    // MODULE 5: Immediate Generator
    // Extracts and sign-extends the immediate from the instruction.
    //=========================================================================
    immediate_generator u_immgen (
        .instruction (instruction),
        .imm_ext     (imm_ext)
    );

    //=========================================================================
    // MODULE 6: ALU Control Unit
    // Converts alu_op + funct3 + funct7[5] ? exact 3-bit alu_control code.
    //=========================================================================
    alu_control u_alu_ctrl (
        .alu_op     (alu_op),
        .funct3     (funct3),
        .funct7_5   (funct7_5),
        .alu_control(alu_control)
    );

    //=========================================================================
    // MODULE 7: ALUSrc MUX
    // Selects ALU operand B:
    //   alu_src = 0 ? use rs2 register value  (R-Type, BEQ)
    //   alu_src = 1 ? use sign-extended imm    (ADDI, LW, SW)
    //=========================================================================
    mux #(.WIDTH(32)) u_alu_src_mux (
        .in0 (read_data2),    // sel=0: register rs2
        .in1 (imm_ext),       // sel=1: sign-extended immediate
        .sel (alu_src),
        .out (alu_operand_b)
    );

    //=========================================================================
    // MODULE 8: ALU
    // Computes: arithmetic, logic, address calculation, comparison (BEQ).
    // operand_a = rs1 always.
    // operand_b = rs2 or immediate (from ALUSrc MUX).
    //=========================================================================
    alu u_alu (
        .operand_a   (read_data1),
        .operand_b   (alu_operand_b),
        .alu_control (alu_control),
        .alu_result  (alu_result),
        .zero_flag   (zero_flag)
    );

    //=========================================================================
    // MODULE 9: Data Memory
    // LW: combinational read from mem[alu_result / 4]
    // SW: synchronous write of read_data2 to mem[alu_result / 4]
    // alu_result = computed address (base + offset)
    //=========================================================================
    data_memory u_dmem (
        .clk        (clk),
        .mem_write  (mem_write),
        .mem_read   (mem_read),
        .addr       (alu_result),
        .write_data (read_data2),
        .read_data  (mem_read_data)
    );

    //=========================================================================
    // MODULE 10: WriteBack MUX
    // Selects what gets written back into the register file:
    //   mem_to_reg = 0 ? write ALU result  (R-Type, ADDI)
    //   mem_to_reg = 1 ? write memory data (LW)
    //=========================================================================
    mux #(.WIDTH(32)) u_wb_mux (
        .in0 (alu_result),    // sel=0: ALU computed result
        .in1 (mem_read_data), // sel=1: data loaded from memory
        .sel (mem_to_reg),
        .out (write_back_data)
    );

    //=========================================================================
    // MODULE 11: Branch Unit
    // Computes next_pc every cycle:
    //   branch=0 OR zero=0  ? next_pc = pc_out + 4
    //   branch=1 AND zero=1 ? next_pc = pc_out + imm_ext (BEQ taken)
    //=========================================================================
    branch_unit u_branch (
        .branch       (branch),
        .zero_flag    (zero_flag),
        .pc           (pc_out),
        .imm_ext      (imm_ext),
        .next_pc      (next_pc),
        .branch_taken () // unconnected — internal signal for debug waveforms
    );

endmodule
//=============================================================================
