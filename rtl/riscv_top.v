//=============================================================================
// Module  : riscv_top.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Phase   : 9 - Top Level Wrapper
//
// Purpose:
//   This is the TOP-LEVEL MODULE ? the chip boundary.
//   It has only 2 ports (clk, rst) visible to the outside world.
//   Internally it instantiates single_cycle_datapath which contains
//   all 11 sub-modules connected together.
//
// Why do we need this file?
//   In real chip design, the top module = the IC package pins.
//   Everything inside is hidden from the user.
//   The testbench connects to riscv_top, not to the datapath directly.
//
// MEM_FILE:
//   The parameter holds the absolute path to instructions.mem
//   It flows: riscv_top ? single_cycle_datapath ? instruction_memory
//   Vivado XSIM requires FORWARD SLASHES even on Windows.
//
// Module Hierarchy:
//   riscv_top                        <-- YOU ARE HERE
//   ??? single_cycle_datapath        (u_datapath)
//       ??? pc                       (u_pc)
//       ??? instruction_memory       (u_imem)
//       ??? control_unit             (u_ctrl)
//       ??? register_file            (u_regfile)
//       ??? immediate_generator      (u_immgen)
//       ??? alu_control              (u_alu_ctrl)
//       ??? mux [ALUSrc]             (u_alu_src_mux)
//       ??? alu                      (u_alu)
//       ??? data_memory              (u_dmem)
//       ??? mux [WriteBack]          (u_wb_mux)
//       ??? branch_unit              (u_branch)
//=============================================================================

module riscv_top #(
    // -------------------------------------------------------------------------
    // MEM_FILE: Absolute path to instruction hex file.
    // Uses forward slashes (required by Vivado even on Windows).
    // Override this in the testbench if running from a different path.
    // -------------------------------------------------------------------------
    parameter MEM_FILE = "G:/_New Volume/riscprocesssor/Single_Cycle_RISC_Processor/program/instructions.mem"
)(
    input wire clk,  // Clock  : rising edge triggers PC update + register write
    input wire rst   // Reset  : 1 = hold PC at 0, clear registers
                     //          0 = processor runs normally
);

    //-------------------------------------------------------------------------
    // Instantiate the complete single-cycle datapath.
    //
    // .MEM_FILE(MEM_FILE) passes our parameter down one level so that
    // instruction_memory.v can call $readmemh with the correct file path.
    //
    // Only clk and rst are connected ? the datapath module exposes nothing else.
    //-------------------------------------------------------------------------
    single_cycle_datapath #(
        .MEM_FILE(MEM_FILE)
    ) u_datapath (
        .clk (clk),
        .rst (rst)
    );

endmodule
//=============================================================================
// End of riscv_top.v
//=============================================================================
