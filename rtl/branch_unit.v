//=============================================================================
// Module  : branch_unit.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Branch Logic — computes next PC value every cycle.
//           Selects between sequential (PC+4) and branch target (PC+imm).
//
// Every cycle, two candidate addresses are computed in parallel:
//   pc_plus4      = PC + 4           (always, for sequential flow)
//   branch_target = PC + imm_ext     (only used when branch is taken)
//
// Branch is TAKEN when:
//   branch = 1   (Control Unit says this is a branch instruction, i.e. BEQ)
//   AND
//   zero_flag = 1 (ALU computed rs1 - rs2 = 0, meaning rs1 == rs2)
//
// next_pc is selected by a MUX:
//   branch_taken = 0 ? next_pc = pc_plus4      (sequential)
//   branch_taken = 1 ? next_pc = branch_target (branch taken)
//
// Note on imm_ext:
//   The B-type immediate from immediate_generator.v already has LSB=0
//   (the 1'b0 appended in the encoding), so it represents a byte offset.
//   branch_target = PC + imm_ext is correct — no extra shifting needed.
//
// Connections in datapath:
//   branch    ? control_unit output
//   zero_flag ? alu output
//   pc        ? pc_out (current program counter)
//   imm_ext   ? immediate_generator output
//   next_pc   ? pc module input (next_pc)
//=============================================================================

module branch_unit (
    input  wire        branch,       // 1 = this is a branch instruction (BEQ)
    input  wire        zero_flag,    // 1 = ALU result was zero (rs1 == rs2)
    input  wire [31:0] pc,           // Current PC value (from pc_out)
    input  wire [31:0] imm_ext,      // Sign-extended branch offset (from Imm Gen)
    output wire [31:0] next_pc,      // Next PC ? feeds back into PC register
    output wire        branch_taken  // 1 when branch is actually taken (debug)
);

    // -------------------------------------------------------------------------
    // Compute both candidate next PCs (computed every cycle in parallel)
    // -------------------------------------------------------------------------
    wire [31:0] pc_plus4;       // Sequential: next instruction
    wire [31:0] branch_target;  // Branch: jump target

    assign pc_plus4      = pc + 32'h00000004;  // Always PC + 4 bytes
    assign branch_target = pc + imm_ext;        // PC + signed byte offset

    // -------------------------------------------------------------------------
    // Branch decision: TAKEN only when both conditions are true
    //   branch    = 1  ? Control Unit confirmed this is BEQ
    //   zero_flag = 1  ? ALU confirmed rs1 == rs2
    // -------------------------------------------------------------------------
    assign branch_taken = branch & zero_flag;

    // -------------------------------------------------------------------------
    // PC selection MUX:
    //   branch_taken = 0 ? sequential flow  (pc_plus4)
    //   branch_taken = 1 ? branch taken     (branch_target)
    // This is the final decision point that feeds the PC register.
    // -------------------------------------------------------------------------
    assign next_pc = branch_taken ? branch_target : pc_plus4;

endmodule
//=============================================================================
