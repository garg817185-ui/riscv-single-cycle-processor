//=============================================================================
// Module  : alu.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Arithmetic Logic Unit — performs all computation in the datapath.
//           Fully combinational (no clock). Result appears immediately.
//
// Operations (selected by alu_control):
//   000 ? ADD  : used by ADD, ADDI, LW/SW (address = base + offset)
//   001 ? SUB  : used by SUB, BEQ (comparison: rs1 - rs2, check zero)
//   010 ? AND  : used by AND
//   011 ? OR   : used by OR
//   100 ? XOR  : used by XOR
//
// zero_flag: Goes HIGH when alu_result == 0.
//   Critical for BEQ: if rs1 - rs2 == 0, then rs1 == rs2 ? branch taken.
//=============================================================================

module alu (
    input  wire [31:0] operand_a,    // First operand  — always from rs1
    input  wire [31:0] operand_b,    // Second operand — rs2 or sign-ext immediate
    input  wire [2:0]  alu_control,  // Operation code from ALU Control Unit
    output reg  [31:0] alu_result,   // Computed 32-bit result
    output wire        zero_flag     // 1 when alu_result == 0 (used for BEQ)
);

    // -------------------------------------------------------------------------
    // Local parameters: Operation codes (makes code self-documenting)
    // -------------------------------------------------------------------------
    localparam ALU_ADD = 3'b000;
    localparam ALU_SUB = 3'b001;
    localparam ALU_AND = 3'b010;
    localparam ALU_OR  = 3'b011;
    localparam ALU_XOR = 3'b100;

    // -------------------------------------------------------------------------
    // Combinational ALU logic
    // All arithmetic is 32-bit two's complement (wraps on overflow — correct
    // per RV32I spec which does not trap on integer overflow).
    // -------------------------------------------------------------------------
    always @(*) begin
        case (alu_control)
            ALU_ADD: alu_result = operand_a + operand_b;      // Addition
            ALU_SUB: alu_result = operand_a - operand_b;      // Subtraction
            ALU_AND: alu_result = operand_a & operand_b;      // Bitwise AND
            ALU_OR:  alu_result = operand_a | operand_b;      // Bitwise OR
            ALU_XOR: alu_result = operand_a ^ operand_b;      // Bitwise XOR
            default: alu_result = 32'h00000000;               // Safe default
        endcase
    end

    // -------------------------------------------------------------------------
    // Zero Flag: 1 if result is exactly zero, 0 otherwise
    // This is a simple 32-input NOR gate in hardware.
    // Used by Branch Unit: BEQ branches when zero_flag = 1
    // -------------------------------------------------------------------------
    assign zero_flag = (alu_result == 32'h00000000) ? 1'b1 : 1'b0;

endmodule
//=============================================================================
