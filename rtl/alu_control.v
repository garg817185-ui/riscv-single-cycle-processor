//=============================================================================
// Module  : alu_control.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : ALU Control Unit — decodes alu_op + funct fields into the exact
//           3-bit alu_control signal for the ALU.
//
// Sits between the Control Unit and the ALU.
// The Control Unit provides a coarse hint (alu_op[1:0]).
// This module refines it using instruction fields (funct3, funct7[5]).
//
// DESIGN NOTE — ADDI vs SUB Ambiguity:
//   For R-type: instruction[30] = funct7[5] (0=ADD, 1=SUB)
//   For ADDI  : instruction[30] = imm[10]   (NOT a function selector!)
//   Solution  : Control Unit uses alu_op=11 exclusively for ADDI.
//               This module forces ADD for alu_op=11, ignoring funct7[5].
//
// alu_op encoding (set by Control Unit based on opcode):
//   2'b00 ? Force ADD   (LW, SW: address = base + offset)
//   2'b01 ? Force SUB   (BEQ: compare rs1 - rs2, check zero)
//   2'b10 ? R-type ops  (decode from funct3 + funct7[5])
//   2'b11 ? Force ADD   (ADDI: safe, ignores imm[10] confusion)
//=============================================================================

module alu_control (
    input  wire [1:0] alu_op,       // Coarse operation hint from Control Unit
    input  wire [2:0] funct3,       // instruction[14:12] — operation subtype
    input  wire       funct7_5,     // instruction[30] — ADD(0) vs SUB(1) for R-type
    output reg  [2:0] alu_control   // Exact operation code sent to ALU
);

    // -------------------------------------------------------------------------
    // Combinational decoding
    // -------------------------------------------------------------------------
    always @(*) begin
        case (alu_op)

            // ------------------------------------------------------------------
            // alu_op = 00: Force ADD
            // Used by: LW (address = rs1 + imm), SW (address = rs1 + imm)
            // funct3 and funct7 are ignored — always ADD
            // ------------------------------------------------------------------
            2'b00: alu_control = 3'b000;  // ADD

            // ------------------------------------------------------------------
            // alu_op = 01: Force SUB
            // Used by: BEQ (compute rs1 - rs2, check zero flag)
            // funct3 and funct7 are ignored — always SUB
            // ------------------------------------------------------------------
            2'b01: alu_control = 3'b001;  // SUB

            // ------------------------------------------------------------------
            // alu_op = 11: Force ADD (ADDI)
            // MUST NOT look at funct7[5] here — it's part of the immediate.
            // funct3=000 for ADDI, and we always want ADD.
            // ------------------------------------------------------------------
            2'b11: alu_control = 3'b000;  // ADD (ADDI)

            // ------------------------------------------------------------------
            // alu_op = 10: R-Type — decode from funct3 and funct7[5]
            // ADD  : funct3=000, funct7[5]=0 ? opcode 000
            // SUB  : funct3=000, funct7[5]=1 ? opcode 001
            // AND  : funct3=111              ? opcode 010
            // OR   : funct3=110              ? opcode 011
            // XOR  : funct3=100              ? opcode 100
            // ------------------------------------------------------------------
            2'b10: begin
                case (funct3)
                    3'b000: begin
                        // funct7[5] distinguishes ADD from SUB
                        if (funct7_5)
                            alu_control = 3'b001;  // SUB (funct7[5]=1)
                        else
                            alu_control = 3'b000;  // ADD (funct7[5]=0)
                    end
                    3'b111: alu_control = 3'b010;  // AND
                    3'b110: alu_control = 3'b011;  // OR
                    3'b100: alu_control = 3'b100;  // XOR
                    // Any other funct3: default to ADD (safe fallback)
                    default: alu_control = 3'b000;
                endcase
            end

            // Safe default (should never reach here)
            default: alu_control = 3'b000;

        endcase
    end

endmodule
//=============================================================================
