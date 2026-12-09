//=============================================================================
// Testbench : riscv_top_tb.v
// Project   : 32-bit Single-Cycle RISC-V Processor
// Phase     : 9 - Full System Verification
//
// PURPOSE:
//   This is the MASTER testbench. It runs the entire processor and verifies
//   that all 9 instruction types produce correct results.
//
// TEST PROGRAM (instructions.mem) ? 18 instructions:
// ???????????????????????????????????????????????????????
// ? Word ?  Addr  ?    Instruction        ? Expected     ?
// ???????????????????????????????????????????????????????
// ?   0  ? 0x00   ? ADDI x1,  x0,  5     ? x1  = 5      ?
// ?   1  ? 0x04   ? ADDI x2,  x0,  3     ? x2  = 3      ?
// ?   2  ? 0x08   ? ADD  x3,  x1,  x2    ? x3  = 8      ?
// ?   3  ? 0x0C   ? SUB  x4,  x1,  x2    ? x4  = 2      ?
// ?   4  ? 0x10   ? AND  x5,  x1,  x2    ? x5  = 1      ?
// ?   5  ? 0x14   ? OR   x6,  x1,  x2    ? x6  = 7      ?
// ?   6  ? 0x18   ? XOR  x7,  x1,  x2    ? x7  = 6      ?
// ?   7  ? 0x1C   ? ADDI x8,  x0,  15    ? x8  = 15     ?
// ?   8  ? 0x20   ? SW   x3,  0(x0)      ? mem[0] = 8   ?
// ?   9  ? 0x24   ? SW   x4,  4(x0)      ? mem[1] = 2   ?
// ?  10  ? 0x28   ? LW   x9,  0(x0)      ? x9  = 8      ?
// ?  11  ? 0x2C   ? LW   x10, 4(x0)      ? x10 = 2      ?
// ?  12  ? 0x30   ? BEQ  x1,  x2,  +8    ? NOT taken    ?
// ?  13  ? 0x34   ? ADDI x11, x0,  42    ? x11 = 42     ?
// ?  14  ? 0x38   ? ADDI x12, x0,  5     ? x12 = 5      ?
// ?  15  ? 0x3C   ? BEQ  x1,  x12, +8   ? TAKEN?0x44   ?
// ?  16  ? 0x40   ? ADDI x13, x0,  99    ? SKIPPED      ?
// ?  17  ? 0x44   ? ADDI x13, x0,  100   ? x13 = 100    ?
// ???????????????????????????????????????????????????????
//
// KEY PASS CONDITION:
//   x13 = 100 (not 99) ? proves BEQ was TAKEN correctly
//
// HOW TO RUN IN VIVADO:
//   1. Add all rtl/*.v as Design Sources
//   2. Add testbench/riscv_top_tb.v as Simulation Source
//   3. Right-click riscv_top_tb ? Set as Top
//   4. Flow Navigator ? Run Simulation ? Run Behavioral Simulation
//   5. In Tcl Console type:  restart; run 350ns
//   6. Check console for PASS/FAIL messages
//=============================================================================

`timescale 1ns / 1ps

module riscv_top_tb;

    //=========================================================================
    // SECTION 1: SIGNALS FOR DUT (Device Under Test)
    //=========================================================================
    reg clk;   // Clock signal driven by testbench
    reg rst;   // Reset signal driven by testbench

    //=========================================================================
    // SECTION 2: DUT INSTANTIATION
    //   We instantiate riscv_top (the chip).
    //   MEM_FILE is overridden here with the absolute path.
    //   The testbench is named "uut" (Unit Under Test) ? standard convention.
    //=========================================================================
    riscv_top #(
        .MEM_FILE("G:/_New Volume/riscprocesssor/Single_Cycle_RISC_Processor/program/instructions.mem")
    ) uut (
        .clk (clk),
        .rst (rst)
    );

    //=========================================================================
    // SECTION 3: CLOCK GENERATION
    //   Period = 10 ns ? Frequency = 100 MHz
    //   Clock starts at 0, toggles every 5 ns
    //   Timeline: 0?5?10?15?20... (each half-period = 5ns)
    //=========================================================================
    initial clk = 0;
    always #5 clk = ~clk;

    //=========================================================================
    // SECTION 4: HIERARCHICAL SIGNAL PROBES
    //   We read internal signals directly using the dot notation hierarchy.
    //   This is legal in testbenches ? we do NOT modify these signals.
    //
    //   Full hierarchy path:
    //   riscv_top_tb
    //     ??? uut (riscv_top)
    //           ??? u_datapath (single_cycle_datapath)
    //                 ??? u_pc.pc_out
    //                 ??? u_imem.instruction
    //                 ??? u_alu.alu_result
    //                 ??? reg_write (wire inside datapath)
    //                 ??? u_regfile.registers[i]
    //=========================================================================
    wire [31:0] w_pc          = uut.u_datapath.u_pc.pc_out;
    wire [31:0] w_instruction = uut.u_datapath.u_imem.instruction;
    wire [31:0] w_alu_result  = uut.u_datapath.u_alu.alu_result;
    wire        w_reg_write   = uut.u_datapath.reg_write;
    wire        w_mem_write   = uut.u_datapath.mem_write;
    wire        w_branch      = uut.u_datapath.branch;
    wire        w_zero        = uut.u_datapath.zero_flag;
    wire        w_br_taken    = uut.u_datapath.u_branch.branch_taken;

    //=========================================================================
    // SECTION 5: CYCLE COUNTER
    //   Counts clock edges from start of simulation.
    //   Helps identify which instruction is executing.
    //=========================================================================
    integer cycle_count;
    initial  cycle_count = 0;
    always @(posedge clk)
        cycle_count = cycle_count + 1;

    //=========================================================================
    // SECTION 6: PER-CYCLE TRACE (fires on every posedge after reset)
    //   Shows: Cycle, Time, PC, Instruction, ALU result, key control signals
    //   This is your "eye" into the processor during simulation.
    //=========================================================================
    always @(posedge clk) begin
        if (!rst) begin
            $display("[Cycle %02d | %0t ns]  PC=%08H  INSTR=%08H  ALU=%08H  rw=%b mw=%b br=%b z=%b taken=%b",
                cycle_count,
                $time,
                w_pc,
                w_instruction,
                w_alu_result,
                w_reg_write,
                w_mem_write,
                w_branch,
                w_zero,
                w_br_taken);
        end
    end

    //=========================================================================
    // SECTION 7: PASS/FAIL COUNTERS
    //=========================================================================
    integer pass_count;
    integer fail_count;

    //=========================================================================
    // SECTION 8: HELPER TASK ? check_reg
    //   Reads a register value from the register file hierarchy.
    //   Compares it to expected. Prints PASS or FAIL.
    //   reg_num  : which register (0?31)
    //   expected : what value it should hold
    //   name     : label for display (passed as string literal)
    //=========================================================================
    task check_reg;
        input  [4:0]  reg_num;
        input  [31:0] expected;
        input  [79:0] name;      // 10-char ASCII label
        reg    [31:0] actual;
        begin
            actual = uut.u_datapath.u_regfile.registers[reg_num];
            if (actual === expected) begin
                $display("    [PASS]  x%-2d  =  %-5d  (expected %-5d)", reg_num, actual, expected);
                pass_count = pass_count + 1;
            end else begin
                $display("    [FAIL]  x%-2d  =  %-5d  (expected %-5d)  *** MISMATCH ***", reg_num, actual, expected);
                fail_count = fail_count + 1;
            end
        end
    endtask

    //=========================================================================
    // SECTION 9: HELPER TASK ? check_mem
    //   Reads a data memory word by WORD INDEX (not byte address).
    //   word_idx 0 = byte address 0x00
    //   word_idx 1 = byte address 0x04
    //=========================================================================
    task check_mem;
        input  [5:0]  word_idx;
        input  [31:0] expected;
        input  [79:0] name;
        reg    [31:0] actual;
        begin
            actual = uut.u_datapath.u_dmem.mem[word_idx];
            if (actual === expected) begin
                $display("    [PASS]  mem[%0d] =  %-5d  (expected %-5d)", word_idx, actual, expected);
                pass_count = pass_count + 1;
            end else begin
                $display("    [FAIL]  mem[%0d] =  %-5d  (expected %-5d)  *** MISMATCH ***", word_idx, actual, expected);
                fail_count = fail_count + 1;
            end
        end
    endtask

    //=========================================================================
    // SECTION 10: MAIN STIMULUS BLOCK
    //=========================================================================
    initial begin

        //----------------------------------------------------------------------
        // A. HEADER
        //----------------------------------------------------------------------
        $display("");
        $display("=============================================================");
        $display("   32-bit Single-Cycle RISC-V Processor ? System Test");
        $display("   ISA: RV32I subset");
        $display("   Instructions: ADD SUB AND OR XOR ADDI LW SW BEQ");
        $display("=============================================================");

        //----------------------------------------------------------------------
        // B. RESET SEQUENCE
        //   Hold rst = 1 for 2 full clock cycles.
        //   This resets the PC to 0 and clears all registers.
        //   After reset: PC = 0, all registers = 0
        //----------------------------------------------------------------------
        pass_count = 0;
        fail_count = 0;
        rst = 1;
        $display("[INFO] Reset asserted (rst=1)...");
        @(posedge clk);   // wait cycle 1
        @(posedge clk);   // wait cycle 2
        @(negedge clk);   // align to negedge for clean release
        rst = 0;
        $display("[INFO] Reset released (rst=0). Processor is now RUNNING.");
        $display("-------------------------------------------------------------");
        $display(" CYCLE TRACE ? PC | Instruction | ALU | Control Signals");
        $display("-------------------------------------------------------------");

        //----------------------------------------------------------------------
        // C. RUN PROCESSOR FOR 25 CYCLES
        //   18 real instructions + 7 NOPs to let write-back settle.
        //   Single-cycle design: 1 instruction completes per clock cycle.
        //----------------------------------------------------------------------
        repeat(25) @(posedge clk);

        //----------------------------------------------------------------------
        // D. ONE EXTRA CYCLE + TINY DELAY
        //   Ensures the LAST instruction's write-back has committed to regfile.
        //----------------------------------------------------------------------
        @(posedge clk);
        #2;

        //----------------------------------------------------------------------
        // E. VERIFICATION SECTION
        //----------------------------------------------------------------------
        $display("");
        $display("=============================================================");
        $display("   VERIFICATION RESULTS");
        $display("=============================================================");

        //-- R-Type Instruction Checks ----------------------------------------
        $display("");
        $display("  [ R-Type Instructions ]");
        check_reg( 3,  8, "ADD x3    ");  // ADD  x3 = x1+x2 = 5+3 = 8
        check_reg( 4,  2, "SUB x4    ");  // SUB  x4 = x1-x2 = 5-3 = 2
        check_reg( 5,  1, "AND x5    ");  // AND  x5 = 5&3   = 001  = 1
        check_reg( 6,  7, "OR  x6    ");  // OR   x6 = 5|3   = 111  = 7
        check_reg( 7,  6, "XOR x7    ");  // XOR  x7 = 5^3   = 110  = 6

        //-- I-Type ADDI Checks -----------------------------------------------
        $display("");
        $display("  [ I-Type: ADDI Instructions ]");
        check_reg( 1,  5, "ADDI x1   ");  // ADDI x1 = 0+5 = 5
        check_reg( 2,  3, "ADDI x2   ");  // ADDI x2 = 0+3 = 3
        check_reg( 8, 15, "ADDI x8   ");  // ADDI x8 = 0+15 = 15

        //-- I-Type LW Checks -------------------------------------------------
        $display("");
        $display("  [ I-Type: LW Instructions ]");
        check_reg( 9,  8, "LW x9     ");  // LW x9  = mem[0] = 8
        check_reg(10,  2, "LW x10    ");  // LW x10 = mem[4] = 2

        //-- S-Type SW Checks (via memory) ------------------------------------
        $display("");
        $display("  [ S-Type: SW Instructions ]");
        check_mem( 0,  8, "SW mem[0] ");  // SW stored x3=8 at byte addr 0
        check_mem( 1,  2, "SW mem[1] ");  // SW stored x4=2 at byte addr 4

        //-- B-Type BEQ Checks ------------------------------------------------
        $display("");
        $display("  [ B-Type: BEQ Instructions ]");
        // BEQ NOT TAKEN: x1=5, x2=3 ? not equal ? x11=42 must have executed
        check_reg(11, 42, "BEQ_NTaken");  // x11=42 proves BEQ(x1,x2) NOT taken
        // BEQ TAKEN: x1=5, x12=5 ? equal ? jumped over x13=99, landed at x13=100
        check_reg(13,100, "BEQ_Taken ");  // x13=100 proves BEQ(x1,x12) TAKEN

        //-- x0 Hardwired Zero Check ------------------------------------------
        $display("");
        $display("  [ x0 Hardwired Zero ]");
        check_reg( 0,  0, "x0_zero   ");  // x0 must ALWAYS be 0

        //----------------------------------------------------------------------
        // F. FINAL SUMMARY
        //----------------------------------------------------------------------
        $display("");
        $display("=============================================================");
        $display("   FINAL SUMMARY");
        $display("=============================================================");
        $display("   Total Checks  : %0d", pass_count + fail_count);
        $display("   PASSED        : %0d", pass_count);
        $display("   FAILED        : %0d", fail_count);
        $display("");

        if (fail_count == 0) begin
            $display("   *** ALL TESTS PASSED! RISC-V PROCESSOR IS VERIFIED! ***");
        end else begin
            $display("   *** SIMULATION FAILED ? %0d ERROR(S) FOUND ***", fail_count);
            $display("   Debug tip: In waveform, trace:");
            $display("   PC ? INSTR ? ctrl signals ? ALU ? Writeback");
        end
        $display("=============================================================");

        //----------------------------------------------------------------------
        // G. FULL REGISTER FILE DUMP (all 32 registers)
        //   Useful for manual inspection in the console
        //----------------------------------------------------------------------
        $display("");
        $display("   [ Full Register File Dump ]");
        begin : reg_dump_block
            integer k;
            for (k = 0; k < 32; k = k + 1) begin
                $display("   x%-2d = %0d  (0x%08H)",
                    k,
                    uut.u_datapath.u_regfile.registers[k],
                    uut.u_datapath.u_regfile.registers[k]);
            end
        end

        //----------------------------------------------------------------------
        // H. DATA MEMORY DUMP (first 8 words)
        //----------------------------------------------------------------------
        $display("");
        $display("   [ Data Memory Dump ? first 8 words ]");
        begin : mem_dump_block
            integer m;
            for (m = 0; m < 8; m = m + 1) begin
                $display("   mem[%0d] (byte 0x%02H) = %0d  (0x%08H)",
                    m, m*4,
                    uut.u_datapath.u_dmem.mem[m],
                    uut.u_datapath.u_dmem.mem[m]);
            end
        end

        $display("");
        $display("[INFO] Simulation finished at %0t ns", $time);
        $finish;

    end // end initial

endmodule
//=============================================================================
// End of riscv_top_tb.v
//=============================================================================
