//=============================================================================
// Module  : instruction_memory.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Instruction Memory (ROM).
//           Stores the program instructions.
//           Loaded from a .mem hex file at simulation start via $readmemh.
//           Provides combinational (asynchronous) read — no clock needed.
//           Accepts a byte address from the PC; converts to word index.
//=============================================================================

module instruction_memory #(
    // Path to the .mem file — override this at instantiation for correct path
    parameter MEM_FILE = "instructions.mem"
)(
    input  wire [31:0] addr,         // Byte address from Program Counter
    output wire [31:0] instruction   // 32-bit instruction output (combinational)
);

    // Memory array: 64 words x 32 bits = 256 bytes of program space
    // Enough to hold our test programs (can be increased if needed)
    reg [31:0] mem [0:63];

    // -------------------------------------------------------------------------
    // Load program from hex file at simulation start
    // $readmemh reads one hex word per line into the array
    // -------------------------------------------------------------------------
    initial begin
        $readmemh(MEM_FILE, mem);
    end

    // -------------------------------------------------------------------------
    // Combinational (asynchronous) read
    // Convert byte address to word index by dropping bottom 2 bits:
    //   addr[7:2] gives bits [7:2] = word index for a 64-word memory
    //   (addr / 4) effectively
    // -------------------------------------------------------------------------
    assign instruction = mem[addr[7:2]];

endmodule
//=============================================================================
