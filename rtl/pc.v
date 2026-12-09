//=============================================================================
// Module  : pc.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Program Counter — holds the address of the current instruction.
//           Updates on every rising clock edge to either:
//             (a) PC + 4  : normal sequential execution
//             (b) branch target : when a BEQ is taken
//           Resets to 0x00000000 on active-high reset.
//=============================================================================

module pc (
    input  wire        clk,      // Clock: PC updates on rising edge
    input  wire        rst,      // Active-high synchronous reset
    input  wire [31:0] next_pc,  // Next address: PC+4 or branch target
    output reg  [31:0] pc_out    // Current PC value ? sent to Instruction Memory
);

    // Synchronous reset, synchronous load
    // On rising edge: check reset first, then update
    always @(posedge clk) begin
        if (rst)
            pc_out <= 32'h00000000;  // Reset: go back to address 0
        else
            pc_out <= next_pc;       // Normal: load next address
    end

endmodule
//=============================================================================
