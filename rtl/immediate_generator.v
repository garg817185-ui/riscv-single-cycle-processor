//=============================================================================
// Module  : immediate_generator.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Extracts and sign-extends the immediate value from the instruction.
//
// Supported formats:
//   I-Type : ADDI, LW     ? imm = sign_extend(inst[31:20])
//   S-Type : SW           ? imm = sign_extend({inst[31:25], inst[11:7]})
//   B-Type : BEQ          ? imm = sign_extend({inst[31], inst[7],
//                                 inst[30:25], inst[11:8], 1'b0})
//   R-Type : ADD etc.     ? imm = 0 (not used, but output is well-defined)
//
// The sign bit is always instruction[31] in RISC-V.
// Sign extension copies bit[31] into all upper bits to fill 32 bits.
//=============================================================================

module immediate_generator (
    input  wire [31:0] instruction,  // Full 32-bit instruction word
    output reg  [31:0] imm_ext       // Sign-extended 32-bit immediate
);

    // Extract the opcode to determine instruction format
    wire [6:0] opcode;
    assign opcode = instruction[6:0];

    // -------------------------------------------------------------------------
    // Combinational immediate extraction and sign extension
    // The always block is purely combinational (no clock, uses *)
    // -------------------------------------------------------------------------
    always @(*) begin
        case (opcode)

            // -----------------------------------------------------------------
            // I-Type: ADDI (opcode = 0010011)
            //         LW   (opcode = 0000011)
            // imm = inst[31:20] sign-extended to 32 bits
            // Example: ADDI x1, x0, 5  ? imm = 0x00000005
            //          ADDI x1, x0, -1 ? imm = 0xFFFFFFFF
            // -----------------------------------------------------------------
            7'b0010011,   // ADDI and other I-type arithmetic
            7'b0000011:   // LW (Load Word)
                imm_ext = {{20{instruction[31]}}, instruction[31:20]};
                //          ^^^^^^^^^^^^^^^^^^^   ^^^^^^^^^^^^^^^^^^
                //          20 copies of sign bit  12-bit immediate

            // -----------------------------------------------------------------
            // S-Type: SW (opcode = 0100011)
            // imm[11:5] = inst[31:25], imm[4:0] = inst[11:7]
            // The two halves are separated in the instruction encoding
            // to keep rs1 and rs2 at fixed positions.
            // Example: SW x2, 8(x1) ? imm = 0x00000008
            // -----------------------------------------------------------------
            7'b0100011:   // SW (Store Word)
                imm_ext = {{20{instruction[31]}},
                           instruction[31:25],   // imm[11:5]
                           instruction[11:7]};   // imm[4:0]

            // -----------------------------------------------------------------
            // B-Type: BEQ (opcode = 1100011)
            // The bits are scrambled to keep rd at the same position as other
            // formats (even though B-type has no rd).
            // imm[12]   = inst[31]  (sign bit)
            // imm[11]   = inst[7]   (note: NOT inst[11])
            // imm[10:5] = inst[30:25]
            // imm[4:1]  = inst[11:8]
            // imm[0]    = 0 (branch targets are always 2-byte aligned)
            // Example: BEQ x1, x2, 8 ? imm = 0x00000008
            // -----------------------------------------------------------------
            7'b1100011:   // BEQ (Branch if Equal)
                imm_ext = {{19{instruction[31]}},  // 19 copies of sign bit
                           instruction[31],         // imm[12]
                           instruction[7],          // imm[11]
                           instruction[30:25],      // imm[10:5]
                           instruction[11:8],       // imm[4:1]
                           1'b0};                   // imm[0] = 0 (always even)

            // -----------------------------------------------------------------
            // R-Type: ADD, SUB, AND, OR, XOR (opcode = 0110011)
            // No immediate — output 0 (ALUSrc MUX will select rs2 anyway)
            // -----------------------------------------------------------------
            default:
                imm_ext = 32'h00000000;

        endcase
    end

endmodule
//=============================================================================
