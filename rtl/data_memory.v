//=============================================================================
// Module  : data_memory.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Data Memory (RAM) for LW and SW instructions.
//
//   WRITE : Synchronous  — on rising clock edge when mem_write = 1 (SW)
//   READ  : Combinational (async) — read_data appears immediately (LW)
//
// Memory size: 64 words × 32 bits = 256 bytes (addresses 0x00 to 0xFF)
// Addressing : byte-addressed externally, word-indexed internally
//              word_index = addr[7:2]  (= addr / 4)
//
// Datapath connections:
//   addr       ? ALU result (rs1 + sign_extended_offset)
//   write_data ? rs2 value from Register File   (SW: data to store)
//   read_data  ? WriteBack MUX input 1          (LW: data to load)
//=============================================================================

module data_memory (
    input  wire        clk,         // Clock — write occurs on rising edge only
    input  wire        mem_write,   // Write enable: 1 = perform store (SW)
    input  wire        mem_read,    // Read enable:  1 = output valid data (LW)
    input  wire [31:0] addr,        // Byte address from ALU result
    input  wire [31:0] write_data,  // Data to store into memory (rs2 value)
    output wire [31:0] read_data    // Data read from memory (to WriteBack MUX)
);

    // -------------------------------------------------------------------------
    // Memory array: 64 words × 32 bits = 256 bytes
    // Can hold data for up to 64 unique word-aligned variables
    // -------------------------------------------------------------------------
    reg [31:0] mem [0:63];

    // -------------------------------------------------------------------------
    // Initialize all memory to zero at simulation start
    // Prevents X-propagation during LW before any SW has occurred
    // -------------------------------------------------------------------------
    integer i;
    initial begin
        for (i = 0; i < 64; i = i + 1)
            mem[i] = 32'h00000000;
    end

    // -------------------------------------------------------------------------
    // Synchronous Write Port (SW instruction)
    // On rising clock edge: if mem_write = 1, store write_data at word_index
    // Only one instruction (SW) triggers a write; all others: mem_write = 0
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (mem_write)
            mem[addr[7:2]] <= write_data;
            // addr[7:2] converts byte address to word index (÷4)
            // Example: addr=0x0C ? index=3 ? mem[3]
    end

    // -------------------------------------------------------------------------
    // Combinational (Asynchronous) Read Port (LW instruction)
    // read_data is valid immediately after addr changes (no clock needed)
    // When mem_read = 0 (non-LW instructions): output 0 (don't care anyway,
    //   because mem_to_reg = 0 will select ALU result at the WriteBack MUX)
    // -------------------------------------------------------------------------
    assign read_data = mem_read ? mem[addr[7:2]] : 32'h00000000;

endmodule
//=============================================================================
