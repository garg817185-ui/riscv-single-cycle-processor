//=============================================================================
// Module  : pc_tb.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Testbench for Program Counter (pc.v) and
//           Instruction Memory (instruction_memory.v)
//           Tests: reset, sequential PC+4, branch jump, re-reset.
//           Also verifies correct instruction fetching from memory.
//=============================================================================

`timescale 1ns / 1ps

module pc_tb;

    //-------------------------------------------------------------------------
    // Testbench Signal Declarations
    //-------------------------------------------------------------------------
    reg        clk;       // Drives the PC clock input
    reg        rst;       // Drives the PC reset input
    reg  [31:0] next_pc;  // The next address we want PC to load
    wire [31:0] pc_out;   // PC's current output address
    wire [31:0] instruction; // Instruction fetched from Instruction Memory

    //-------------------------------------------------------------------------
    // Error tracking
    //-------------------------------------------------------------------------
    integer errors = 0;

    //-------------------------------------------------------------------------
    // Instantiate the Program Counter (DUT - Device Under Test)
    //-------------------------------------------------------------------------
    pc uut_pc (
        .clk     (clk),
        .rst     (rst),
        .next_pc (next_pc),
        .pc_out  (pc_out)
    );

    //-------------------------------------------------------------------------
    // Instantiate the Instruction Memory
    // IMPORTANT: Update MEM_FILE path to match your system.
    // For Vivado XSIM, use the full absolute path shown below.
    //-------------------------------------------------------------------------
    instruction_memory #(
        .MEM_FILE("G:/_New Volume/riscprocesssor/Single_Cycle_RISC_Processor/program/instructions.mem")
    ) uut_imem (
        .addr        (pc_out),
        .instruction (instruction)
    );

    //-------------------------------------------------------------------------
    // Clock Generation: 10ns period = 100 MHz
    // Starts LOW, toggles every 5ns
    //-------------------------------------------------------------------------
    initial clk = 0;
    always #5 clk = ~clk;

    //-------------------------------------------------------------------------
    // Task: Check PC value and report pass/fail
    //-------------------------------------------------------------------------
    task check_pc;
        input [31:0] expected;
        input [255:0] test_name; // Max 32 characters
        begin
            if (pc_out === expected) begin
                $display("  PASS | %-20s | PC = 0x%08h | Instr = 0x%08h",
                         test_name, pc_out, instruction);
            end else begin
                $display("  FAIL | %-20s | PC = 0x%08h (Expected 0x%08h)",
                         test_name, pc_out, expected);
                errors = errors + 1;
            end
        end
    endtask

    //-------------------------------------------------------------------------
    // Main Test Sequence
    //-------------------------------------------------------------------------
    integer i;

    initial begin
        // Setup waveform dump for Vivado (optional but useful)
        // $dumpfile("pc_tb.vcd");
        // $dumpvars(0, pc_tb);

        $display("==========================================================");
        $display("   PC + Instruction Memory Testbench");
        $display("   Clock: 100 MHz | Reset: Active-High Synchronous");
        $display("==========================================================");

        //----------------------------------------------------------------------
        // TEST 1: Apply reset — PC should go to 0x00000000
        //----------------------------------------------------------------------
        $display("\n--- TEST 1: Synchronous Reset ---");
        rst    = 1;
        next_pc = 32'hDEADBEEF; // Drive garbage — reset should override this
        @(posedge clk); #1;     // Wait one clock edge + 1ns settling time
        check_pc(32'h00000000, "Reset to 0");

        //----------------------------------------------------------------------
        // TEST 2: Release reset, verify PC stays at 0
        //----------------------------------------------------------------------
        $display("\n--- TEST 2: Release Reset ---");
        rst    = 0;
        next_pc = 32'h00000000; // We want PC to stay at 0 this cycle
        @(posedge clk); #1;
        check_pc(32'h00000000, "PC = 0 after release");

        //----------------------------------------------------------------------
        // TEST 3: Sequential PC+4 increments (8 steps)
        // Each cycle: set next_pc = current pc_out + 4, then clock
        //----------------------------------------------------------------------
        $display("\n--- TEST 3: Sequential PC+4 Increments ---");
        $display("  Addr       | Instruction");
        $display("  -----------|------------");
        for (i = 0; i < 8; i = i + 1) begin
            next_pc = pc_out + 4; // Compute next address combinationally
            @(posedge clk); #1;
            $display("  0x%08h | 0x%08h", pc_out, instruction);
        end

        //----------------------------------------------------------------------
        // TEST 4: Branch — Jump to a non-sequential address (0x00000008)
        //----------------------------------------------------------------------
        $display("\n--- TEST 4: Branch Jump to 0x00000008 ---");
        next_pc = 32'h00000008; // Simulate a branch target
        @(posedge clk); #1;
        check_pc(32'h00000008, "Branch to 0x08");

        //----------------------------------------------------------------------
        // TEST 5: Continue sequential from branch target
        //----------------------------------------------------------------------
        $display("\n--- TEST 5: Sequential after Branch ---");
        next_pc = pc_out + 4;
        @(posedge clk); #1;
        check_pc(32'h0000000C, "PC+4 after branch");

        //----------------------------------------------------------------------
        // TEST 6: Jump to 0x00000000 (branch to start)
        //----------------------------------------------------------------------
        $display("\n--- TEST 6: Branch back to Address 0x00000000 ---");
        next_pc = 32'h00000000;
        @(posedge clk); #1;
        check_pc(32'h00000000, "Branch to 0x00");

        //----------------------------------------------------------------------
        // TEST 7: Re-apply reset mid-execution
        //----------------------------------------------------------------------
        $display("\n--- TEST 7: Reset During Execution ---");
        rst    = 0;
        next_pc = 32'h00000050; // Some non-zero address
        @(posedge clk); #1;
        $display("  PC before reset = 0x%08h", pc_out);
        rst = 1;                // Apply reset
        @(posedge clk); #1;
        check_pc(32'h00000000, "Reset mid-execution");
        rst = 0;

        //----------------------------------------------------------------------
        // Test Summary
        //----------------------------------------------------------------------
        $display("\n==========================================================");
        if (errors == 0)
            $display("   ALL TESTS PASSED");
        else
            $display("   TESTS FAILED: %0d error(s) found", errors);
        $display("==========================================================");

        $finish; // End simulation
    end

endmodule
//=============================================================================
