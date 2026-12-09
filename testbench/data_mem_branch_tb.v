//=============================================================================
// Module  : data_mem_branch_tb.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Testbench for data_memory.v and branch_unit.v
//
// PART A — Data Memory:
//   Test SW (synchronous write) and LW (combinational read)
//   Verify mem_write=0 guard, mem_read=0 output, multiple addresses
//
// PART B — Branch Unit:
//   All 4 combinations of (branch, zero_flag)
//   Positive and negative branch offsets
//   Sequential PC+4 for non-branch instructions
//
// PART C — Integration Scenario:
//   SW followed by LW at same address (memory round-trip)
//   BEQ taken and not-taken with realistic PC values
//=============================================================================

`timescale 1ns / 1ps

module data_mem_branch_tb;

    //=========================================================================
    // Data Memory Signals
    //=========================================================================
    reg         clk;
    reg         mem_write;
    reg         mem_read;
    reg  [31:0] addr;
    reg  [31:0] write_data;
    wire [31:0] read_data;

    //=========================================================================
    // Branch Unit Signals
    //=========================================================================
    reg         branch;
    reg         zero_flag;
    reg  [31:0] pc;
    reg  [31:0] imm_ext;
    wire [31:0] next_pc;
    wire        branch_taken;

    //=========================================================================
    // Error counter
    //=========================================================================
    integer errors = 0;

    //=========================================================================
    // Instantiate Data Memory (DUT 1)
    //=========================================================================
    data_memory uut_dmem (
        .clk        (clk),
        .mem_write  (mem_write),
        .mem_read   (mem_read),
        .addr       (addr),
        .write_data (write_data),
        .read_data  (read_data)
    );

    //=========================================================================
    // Instantiate Branch Unit (DUT 2)
    //=========================================================================
    branch_unit uut_branch (
        .branch       (branch),
        .zero_flag    (zero_flag),
        .pc           (pc),
        .imm_ext      (imm_ext),
        .next_pc      (next_pc),
        .branch_taken (branch_taken)
    );

    //=========================================================================
    // Clock Generation: 10ns period = 100 MHz
    //=========================================================================
    initial clk = 0;
    always #5 clk = ~clk;

    //=========================================================================
    // Task: Perform SW (synchronous write) — apply signals and clock
    //=========================================================================
    task do_sw;
        input [31:0] a;      // Byte address
        input [31:0] data;   // Data to store
        begin
            addr       = a;
            write_data = data;
            mem_write  = 1'b1;
            mem_read   = 1'b0;
            @(posedge clk); #1;  // Write happens on this clock edge
            mem_write  = 1'b0;   // Deassert write enable
        end
    endtask

    //=========================================================================
    // Task: Perform LW (combinational read) — check immediately after addr set
    //=========================================================================
    task do_lw_check;
        input [31:0] a;        // Byte address
        input [31:0] expected; // Expected data
        input [255:0] label;
        begin
            addr      = a;
            mem_read  = 1'b1;
            mem_write = 1'b0;
            #5;  // Allow combinational output to settle
            if (read_data === expected) begin
                $display("  PASS | %-26s | addr=0x%08h data=0x%08h",
                         label, a, read_data);
            end else begin
                $display("  FAIL | %-26s | addr=0x%08h got=0x%08h exp=0x%08h",
                         label, a, read_data, expected);
                errors = errors + 1;
            end
            mem_read = 1'b0;
        end
    endtask

    //=========================================================================
    // Task: Check Branch Unit output
    //=========================================================================
    task check_branch;
        input        br;      // branch signal
        input        zf;      // zero_flag
        input [31:0] cur_pc;  // current PC
        input [31:0] imm;     // immediate offset
        input [31:0] exp_npc; // expected next_pc
        input        exp_taken;
        input [255:0] label;
        begin
            branch    = br;
            zero_flag = zf;
            pc        = cur_pc;
            imm_ext   = imm;
            #5; // Combinational settle
            if ((next_pc === exp_npc) && (branch_taken === exp_taken)) begin
                $display("  PASS | %-30s | next_pc=0x%08h taken=%b",
                         label, next_pc, branch_taken);
            end else begin
                $display("  FAIL | %-30s | next_pc=0x%08h(exp=0x%08h) taken=%b(exp=%b)",
                         label, next_pc, exp_npc, branch_taken, exp_taken);
                errors = errors + 1;
            end
        end
    endtask

    //=========================================================================
    // Main Test Sequence
    //=========================================================================
    initial begin
        // Initialize inputs
        mem_write  = 1'b0;
        mem_read   = 1'b0;
        addr       = 32'h0;
        write_data = 32'h0;
        branch     = 1'b0;
        zero_flag  = 1'b0;
        pc         = 32'h0;
        imm_ext    = 32'h0;

        $display("==========================================================");
        $display("   Data Memory + Branch Unit Testbench");
        $display("==========================================================");

        //======================================================================
        // PART A: Data Memory Tests
        //======================================================================
        $display("\n========== PART A: Data Memory (SW + LW) ===================");

        //----------------------------------------------------------------------
        // TEST A1: SW then LW — basic write and read back
        // SW x2, 0(x0)  : store 0xDEADBEEF at address 0x00
        //----------------------------------------------------------------------
        $display("\n--- A1: SW then LW (basic round-trip) ---");
        do_sw(32'h00000000, 32'hDEADBEEF);  // SW: mem[0] = 0xDEADBEEF
        do_lw_check(32'h00000000, 32'hDEADBEEF, "LW from addr 0x00");

        // SW at address 0x04 (word 1), LW back
        do_sw(32'h00000004, 32'hCAFEBABE);
        do_lw_check(32'h00000004, 32'hCAFEBABE, "LW from addr 0x04");

        // SW at address 0x08 (word 2), LW back
        do_sw(32'h00000008, 32'h12345678);
        do_lw_check(32'h00000008, 32'h12345678, "LW from addr 0x08");

        // SW at address 0x0C (word 3), LW back
        do_sw(32'h0000000C, 32'hABCD1234);
        do_lw_check(32'h0000000C, 32'hABCD1234, "LW from addr 0x0C");

        //----------------------------------------------------------------------
        // TEST A2: Verify different addresses are independent
        // Write to multiple addresses and read them all back
        //----------------------------------------------------------------------
        $display("\n--- A2: Multiple Address Independence ---");
        // Verify previously written addresses are still correct
        do_lw_check(32'h00000000, 32'hDEADBEEF, "Re-read addr 0x00");
        do_lw_check(32'h00000004, 32'hCAFEBABE, "Re-read addr 0x04");
        do_lw_check(32'h00000008, 32'h12345678, "Re-read addr 0x08");
        do_lw_check(32'h0000000C, 32'hABCD1234, "Re-read addr 0x0C");

        //----------------------------------------------------------------------
        // TEST A3: Overwrite — write new value to existing address
        //----------------------------------------------------------------------
        $display("\n--- A3: Overwrite addr 0x00 ---");
        do_sw(32'h00000000, 32'hFFFFFFFF);       // Overwrite
        do_lw_check(32'h00000000, 32'hFFFFFFFF, "addr 0x00 overwritten");
        // Other addresses must be unaffected
        do_lw_check(32'h00000004, 32'hCAFEBABE, "addr 0x04 unaffected");

        //----------------------------------------------------------------------
        // TEST A4: mem_write = 0 guard — no write should occur
        //----------------------------------------------------------------------
        $display("\n--- A4: Write Guard (mem_write=0) ---");
        // Try to write garbage when mem_write=0
        addr       = 32'h00000004;
        write_data = 32'h00000000;
        mem_write  = 1'b0;          // Write DISABLED
        mem_read   = 1'b0;
        @(posedge clk); #1;         // Clock ticks — should NOT write
        do_lw_check(32'h00000004, 32'hCAFEBABE, "0x04 unchanged (wr=0)");

        //----------------------------------------------------------------------
        // TEST A5: mem_read = 0 — output must be 0x00000000
        //----------------------------------------------------------------------
        $display("\n--- A5: Read Gate (mem_read=0) ---");
        addr     = 32'h00000004;    // Address with valid data
        mem_read = 1'b0;            // Read DISABLED
        #5;
        if (read_data === 32'h00000000)
            $display("  PASS | mem_read=0 ? output=0x00000000      | got=0x%08h", read_data);
        else begin
            $display("  FAIL | mem_read=0 ? output should be 0     | got=0x%08h", read_data);
            errors = errors + 1;
        end

        //----------------------------------------------------------------------
        // TEST A6: High address (word 20 = byte addr 0x50)
        //----------------------------------------------------------------------
        $display("\n--- A6: High Address (0x50 = word index 20) ---");
        do_sw(32'h00000050, 32'h99887766);
        do_lw_check(32'h00000050, 32'h99887766, "LW from addr 0x50");

        //----------------------------------------------------------------------
        // TEST A7: Store zero (valid write of 0x0)
        //----------------------------------------------------------------------
        $display("\n--- A7: Store Zero ---");
        do_sw(32'h00000010, 32'h00000000);
        do_lw_check(32'h00000010, 32'h00000000, "LW zero from 0x10");

        //======================================================================
        // PART B: Branch Unit Tests
        //======================================================================
        $display("\n========== PART B: Branch Unit ==============================");
        $display("\n--- All 4 combinations of (branch, zero_flag) ---");

        // Case 1: branch=0, zero=0 ? PC+4 (non-branch instruction like ADD)
        check_branch(0, 0, 32'h00000000, 32'h00000010,
                     32'h00000004, 1'b0, "br=0 z=0 ? PC+4");

        // Case 2: branch=0, zero=1 ? PC+4 (e.g. SUB that happens to equal 0)
        check_branch(0, 1, 32'h00000004, 32'h00000010,
                     32'h00000008, 1'b0, "br=0 z=1 ? PC+4 (no branch)");

        // Case 3: branch=1, zero=0 ? PC+4 (BEQ but rs1 != rs2, not taken)
        check_branch(1, 0, 32'h00000008, 32'h00000010,
                     32'h0000000C, 1'b0, "br=1 z=0 ? PC+4 (not taken)");

        // Case 4: branch=1, zero=1 ? branch target (BEQ and rs1==rs2, TAKEN!)
        check_branch(1, 1, 32'h00000008, 32'h00000010,
                     32'h00000018, 1'b1, "br=1 z=1 ? TAKEN! PC+imm");

        $display("\n--- Positive Branch Offset ---");
        // BEQ at PC=0x0C, offset=+8 ? target=0x14
        check_branch(1, 1, 32'h0000000C, 32'h00000008,
                     32'h00000014, 1'b1, "PC=0x0C + imm=8 ? 0x14");

        // BEQ at PC=0x20, offset=+16 ? target=0x30
        check_branch(1, 1, 32'h00000020, 32'h00000010,
                     32'h00000030, 1'b1, "PC=0x20 + imm=16 ? 0x30");

        $display("\n--- Negative Branch Offset (backward branch) ---");
        // BEQ at PC=0x1C, offset=-8 (0xFFFFFFF8) ? target=0x14
        check_branch(1, 1, 32'h0000001C, 32'hFFFFFFF8,
                     32'h00000014, 1'b1, "PC=0x1C + imm=-8 ? 0x14");

        // BEQ at PC=0x20, offset=-32 (0xFFFFFFE0) ? target=0x00
        check_branch(1, 1, 32'h00000020, 32'hFFFFFFE0,
                     32'h00000000, 1'b1, "PC=0x20 + imm=-32 ? 0x00");

        $display("\n--- Verify PC+4 is always correct magnitude ---");
        check_branch(0, 0, 32'h00000000, 32'h0,
                     32'h00000004, 1'b0, "PC=0x00 ? PC+4=0x04");
        check_branch(0, 0, 32'h000000FC, 32'h0,
                     32'h00000100, 1'b0, "PC=0xFC ? PC+4=0x100");
        check_branch(0, 0, 32'h00001000, 32'h0,
                     32'h00001004, 1'b0, "PC=0x1000 ? PC+4=0x1004");

        //======================================================================
        // PART C: Integration Scenario
        //======================================================================
        $display("\n========== PART C: Integration Scenarios ===================");

        $display("\n--- Scenario 1: ADDI x1,x0,42 then SW x1,20(x0) then LW x2,20(x0) ---");
        // Step 1: Store value 42 at address 20 (simulating SW x1, 20(x0))
        //         addr = x0 + 20 = 0x14, write_data = x1 = 42
        do_sw(32'h00000014, 32'h0000002A);  // 42 = 0x2A
        // Step 2: Load from address 20 (simulating LW x2, 20(x0))
        //         addr = x0 + 20 = 0x14, expect 42
        do_lw_check(32'h00000014, 32'h0000002A, "LW: x2 = mem[20] = 42");
        $display("  ? x2 should now equal 42 = 0x2A ?");

        $display("\n--- Scenario 2: BEQ loop (x1=x2=5, branch backward by 8) ---");
        // Simulate: x1 and x2 are equal ? BEQ taken, jumps back
        // PC=0x10 (instruction at 0x10), offset=-8 ? target=0x08
        check_branch(1, 1, 32'h00000010, 32'hFFFFFFF8,
                     32'h00000008, 1'b1, "BEQ loop: PC=0x10 ? 0x08");
        $display("  ? Processor loops back to 0x08 (loop iteration)");

        $display("\n--- Scenario 3: BEQ exit (x1=1, x2=2, not equal, fall through) ---");
        check_branch(1, 0, 32'h00000010, 32'hFFFFFFF8,
                     32'h00000014, 1'b0, "BEQ exit: PC=0x10 ? 0x14");
        $display("  ? Processor exits loop, continues to 0x14");

        //======================================================================
        // Test Summary
        //======================================================================
        $display("\n==========================================================");
        if (errors == 0)
            $display("   ALL DATA MEMORY + BRANCH UNIT TESTS PASSED");
        else
            $display("   TESTS FAILED: %0d error(s)", errors);
        $display("==========================================================");

        $finish;
    end

endmodule
//=============================================================================
