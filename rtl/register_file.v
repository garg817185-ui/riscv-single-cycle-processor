//=============================================================================
// Module  : register_file.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : 32-register file with two asynchronous read ports and one
//           synchronous write port. Register x0 is hardwired to zero.
//
// Read  : Combinational (asynchronous) — data appears instantly on rs1/rs2
// Write : Synchronous  — data written to rd on rising clock edge
//         Write to x0 (address 0) is silently ignored.
//=============================================================================

module register_file (
    input  wire        clk,         // Clock — write occurs on rising edge
    input  wire        rst,         // Active-high synchronous reset
    // Read ports (combinational)
    input  wire [4:0]  rs1,         // Read address port 1 (source register 1)
    input  wire [4:0]  rs2,         // Read address port 2 (source register 2)
    // Write port (synchronous)
    input  wire [4:0]  rd,          // Write address (destination register)
    input  wire [31:0] write_data,  // Data to write into rd
    input  wire        reg_write,   // Write enable: 1 = write, 0 = hold
    // Read outputs
    output wire [31:0] read_data1,  // Data from register rs1
    output wire [31:0] read_data2   // Data from register rs2
);

    // -------------------------------------------------------------------------
    // Register array: 32 registers, each 32 bits wide
    // Index 0 = x0 (always zero), index 31 = x31
    // -------------------------------------------------------------------------
    reg [31:0] registers [0:31];

    integer i;  // Loop variable for reset

    // -------------------------------------------------------------------------
    // Synchronous Write Port (and Reset)
    // On rising clock edge:
    //   - If reset: clear all registers to zero
    //   - Else if reg_write=1 AND rd != x0: write write_data into registers[rd]
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst) begin
            // Clear all registers to 0 on reset
            for (i = 0; i < 32; i = i + 1)
                registers[i] <= 32'h00000000;
        end else if (reg_write && (rd != 5'b00000)) begin
            // Write to destination register (x0 write is blocked)
            registers[rd] <= write_data;
        end
        // If reg_write=0 or rd=x0: no action — registers hold their values
    end

    // -------------------------------------------------------------------------
    // Asynchronous (Combinational) Read Ports
    // x0 always reads as 0, regardless of what is stored internally.
    // For all other registers, return current stored value.
    // -------------------------------------------------------------------------
    assign read_data1 = (rs1 == 5'b00000) ? 32'h00000000 : registers[rs1];
    assign read_data2 = (rs2 == 5'b00000) ? 32'h00000000 : registers[rs2];

endmodule
//=============================================================================
