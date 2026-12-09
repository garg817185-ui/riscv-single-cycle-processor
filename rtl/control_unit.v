//=============================================================================
// Module  : control_unit.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Main Control Unit — decodes the 7-bit opcode and generates
//           all datapath control signals for the current instruction.
//
// Purely combinational (no clock). Outputs change whenever opcode changes.
//
// Control Signal Summary:
//   reg_write  : 1 = write result to register file (rd)
//   alu_src    : 0 = ALU operand B from rs2
//                1 = ALU operand B from sign-extended immediate
//   mem_write  : 1 = write rs2 to data memory (SW)
//   mem_read   : 1 = read data memory output (LW)
//   mem_to_reg : 0 = write ALU result to rd
//                1 = write memory read data to rd
//   branch     : 1 = this is a conditional branch (BEQ)
//   alu_op     : 2'b00 = force ADD  (LW, SW address)
//                2'b01 = force SUB  (BEQ comparison)
//                2'b10 = decode R-type from funct3/funct7
//                2'b11 = force ADD  (ADDI, avoids funct7 ambiguity)
//
// RV32I Opcodes:
//   0110011 = R-Type (ADD, SUB, AND, OR, XOR)
//   0010011 = I-Type arithmetic (ADDI)
//   0000011 = I-Type load (LW)
//   0100011 = S-Type store (SW)
//   1100011 = B-Type branch (BEQ)
//=============================================================================

module control_unit (
    input  wire [6:0] opcode,       // instruction[6:0] — identifies instruction type
    // Register File control
    output reg        reg_write,    // 1 = write to destination register rd
    // ALU control
    output reg        alu_src,      // 0 = use rs2, 1 = use immediate as operand B
    output reg  [1:0] alu_op,       // Coarse ALU operation hint for ALU Control Unit
    // Memory control
    output reg        mem_write,    // 1 = write to data memory (SW)
    output reg        mem_read,     // 1 = read from data memory (LW)
    // Write-back control
    output reg        mem_to_reg,   // 0 = ALU result to reg, 1 = memory data to reg
    // Branch control
    output reg        branch        // 1 = branch instruction (BEQ)
);

    // -------------------------------------------------------------------------
    // Opcode constants (RV32I encoding)
    // -------------------------------------------------------------------------
    localparam OPCODE_RTYPE = 7'b0110011; // ADD, SUB, AND, OR, XOR
    localparam OPCODE_ADDI  = 7'b0010011; // ADDI (I-type arithmetic)
    localparam OPCODE_LOAD  = 7'b0000011; // LW   (I-type load)
    localparam OPCODE_STORE = 7'b0100011; // SW   (S-type store)
    localparam OPCODE_BRANCH= 7'b1100011; // BEQ  (B-type branch)

    // -------------------------------------------------------------------------
    // Combinational control signal generation
    // All signals assigned in every branch to avoid latches
    // -------------------------------------------------------------------------
    always @(*) begin
        // Safe defaults — prevents latch inference
        reg_write  = 1'b0;
        alu_src    = 1'b0;
        alu_op     = 2'b00;
        mem_write  = 1'b0;
        mem_read   = 1'b0;
        mem_to_reg = 1'b0;
        branch     = 1'b0;

        case (opcode)

            // -----------------------------------------------------------------
            // R-Type: ADD, SUB, AND, OR, XOR
            // - Read rs1, rs2 from register file
            // - ALU performs operation (determined by funct3/funct7)
            // - Write ALU result to rd
            // -----------------------------------------------------------------
            OPCODE_RTYPE: begin
                reg_write  = 1'b1; // Write result to rd
                alu_src    = 1'b0; // ALU operand B = rs2 (register, not immediate)
                alu_op     = 2'b10;// R-type: ALU Control decodes funct3/funct7
                mem_write  = 1'b0;
                mem_read   = 1'b0;
                mem_to_reg = 1'b0; // Write ALU result (not memory) to rd
                branch     = 1'b0;
            end

            // -----------------------------------------------------------------
            // ADDI: rd = rs1 + sign_extend(imm[11:0])
            // - Read rs1 from register file
            // - ALU adds rs1 + immediate
            // - Write ALU result to rd
            // - alu_op=11: forces ALU Control to output ADD
            //   (avoids misreading imm[10] as funct7[5])
            // -----------------------------------------------------------------
            OPCODE_ADDI: begin
                reg_write  = 1'b1; // Write result to rd
                alu_src    = 1'b1; // ALU operand B = immediate (not rs2)
                alu_op     = 2'b11;// ADDI: force ADD in ALU Control
                mem_write  = 1'b0;
                mem_read   = 1'b0;
                mem_to_reg = 1'b0; // Write ALU result to rd
                branch     = 1'b0;
            end

            // -----------------------------------------------------------------
            // LW: rd = Memory[rs1 + sign_extend(imm[11:0])]
            // - Read rs1 from register file (base address)
            // - ALU computes address: rs1 + imm
            // - Read 32-bit word from data memory at that address
            // - Write memory data to rd
            // -----------------------------------------------------------------
            OPCODE_LOAD: begin
                reg_write  = 1'b1; // Write loaded data to rd
                alu_src    = 1'b1; // ALU operand B = immediate (address offset)
                alu_op     = 2'b00;// LW: force ADD (compute base + offset)
                mem_write  = 1'b0;
                mem_read   = 1'b1; // READ from data memory
                mem_to_reg = 1'b1; // Write MEMORY DATA (not ALU result) to rd
                branch     = 1'b0;
            end

            // -----------------------------------------------------------------
            // SW: Memory[rs1 + sign_extend(imm[11:0])] = rs2
            // - Read rs1 (base address) and rs2 (data to store) from reg file
            // - ALU computes address: rs1 + imm
            // - Write rs2 to data memory at computed address
            // - No register write (store does not modify registers)
            // -----------------------------------------------------------------
            OPCODE_STORE: begin
                reg_write  = 1'b0; // No register write for store
                alu_src    = 1'b1; // ALU operand B = immediate (address offset)
                alu_op     = 2'b00;// SW: force ADD (compute base + offset)
                mem_write  = 1'b1; // WRITE to data memory
                mem_read   = 1'b0;
                mem_to_reg = 1'b0; // Don't care (reg_write=0 anyway)
                branch     = 1'b0;
            end

            // -----------------------------------------------------------------
            // BEQ: if (rs1 == rs2) PC = PC + sign_extend(imm << 1)
            // - Read rs1, rs2 from register file
            // - ALU subtracts: rs1 - rs2 (check zero flag)
            // - If zero_flag=1: branch taken, PC = PC + offset
            // - No register or memory write
            // -----------------------------------------------------------------
            OPCODE_BRANCH: begin
                reg_write  = 1'b0; // No register write for branch
                alu_src    = 1'b0; // ALU operand B = rs2 (compare registers)
                alu_op     = 2'b01;// BEQ: force SUB (rs1-rs2, check zero)
                mem_write  = 1'b0;
                mem_read   = 1'b0;
                mem_to_reg = 1'b0; // Don't care (reg_write=0 anyway)
                branch     = 1'b1; // THIS IS A BRANCH
            end

            // -----------------------------------------------------------------
            // Default: Unknown opcode — disable all writes (safe state)
            // All signals already set to 0 above (default assignments)
            // -----------------------------------------------------------------
            default: begin
                reg_write  = 1'b0;
                alu_src    = 1'b0;
                alu_op     = 2'b00;
                mem_write  = 1'b0;
                mem_read   = 1'b0;
                mem_to_reg = 1'b0;
                branch     = 1'b0;
            end

        endcase
    end

endmodule
//=============================================================================
