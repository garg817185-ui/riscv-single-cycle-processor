//=============================================================================
// Module  : mux.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Parameterized 2-to-1 Multiplexer.
//           Instantiated TWICE in the single-cycle datapath:
//
//   Instance 1 — ALUSrc MUX:
//     in0 = read_data2 (rs2 from register file)
//     in1 = imm_ext    (sign-extended immediate)
//     sel = alu_src    (from Control Unit)
//     out = operand_b  (goes to ALU input B)
//
//   Instance 2 — WriteBack MUX:
//     in0 = alu_result  (computed ALU output)
//     in1 = read_data   (data loaded from memory, for LW)
//     sel = mem_to_reg  (from Control Unit)
//     out = write_data  (goes to register file write port)
//
// Parameter:
//   WIDTH — data bus width in bits (default 32 for RV32I)
//=============================================================================

module mux #(
    parameter WIDTH = 32    // Bus width — default 32 bits for RISC-V
)(
    input  wire [WIDTH-1:0] in0,  // Input 0: selected when sel = 0
    input  wire [WIDTH-1:0] in1,  // Input 1: selected when sel = 1
    input  wire             sel,  // Selection signal (1-bit)
    output wire [WIDTH-1:0] out   // Output: either in0 or in1
);

    // -------------------------------------------------------------------------
    // Combinational selection — a single ternary in hardware is a MUX gate
    // sel=0 ? out = in0 (pass through register value or ALU result)
    // sel=1 ? out = in1 (pass through immediate or memory data)
    // -------------------------------------------------------------------------
    assign out = sel ? in1 : in0;

endmodule
//=============================================================================
