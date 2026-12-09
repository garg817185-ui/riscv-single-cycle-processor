//=============================================================================
// Module  : alu_tb.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Testbench for alu.v and alu_control.v
//
// Tests:
//   PART A — ALU direct: drives alu_control manually, checks alu_result + zero_flag
//   PART B — ALU Control: drives alu_op + funct fields, checks alu_control output
//   PART C — Integration: drives alu_op + funct, checks final ALU output
//=============================================================================

`timescale 1ns / 1ps

module alu_tb;

    //=========================================================================
    // ALU Signals
    //=========================================================================
    reg  [31:0] operand_a;
    reg  [31:0] operand_b;
    reg  [2:0]  alu_ctrl_direct;  // Drive ALU directly in PART A
    wire [31:0] alu_result;
    wire        zero_flag;

    //=========================================================================
    // ALU Control Signals
    //=========================================================================
    reg  [1:0]  alu_op;
    reg  [2:0]  funct3;
    reg         funct7_5;
    wire [2:0]  alu_ctrl_decoded;  // Output of ALU Control Unit

    //=========================================================================
    // Error counter
    //=========================================================================
    integer errors = 0;

    //=========================================================================
    // Instantiate ALU — driven by PART A direct control
    //=========================================================================
    alu uut_alu (
        .operand_a   (operand_a),
        .operand_b   (operand_b),
        .alu_control (alu_ctrl_direct),
        .alu_result  (alu_result),
        .zero_flag   (zero_flag)
    );

    //=========================================================================
    // Instantiate ALU Control Unit
    //=========================================================================
    alu_control uut_alu_ctrl (
        .alu_op      (alu_op),
        .funct3      (funct3),
        .funct7_5    (funct7_5),
        .alu_control (alu_ctrl_decoded)
    );

    //=========================================================================
    // Task: Check ALU result and zero_flag
    //=========================================================================
    task check_alu;
        input [31:0] a;
        input [31:0] b;
        input [2:0]  ctrl;
        input [31:0] exp_result;
        input        exp_zero;
        input [255:0] label;
        begin
            operand_a      = a;
            operand_b      = b;
            alu_ctrl_direct = ctrl;
            #10;  // Combinational settle
            if ((alu_result === exp_result) && (zero_flag === exp_zero)) begin
                $display("  PASS | %-32s | result=0x%08h zero=%b",
                         label, alu_result, zero_flag);
            end else begin
                $display("  FAIL | %-32s | result=0x%08h(exp=0x%08h) zero=%b(exp=%b)",
                         label, alu_result, exp_result, zero_flag, exp_zero);
                errors = errors + 1;
            end
        end
    endtask

    //=========================================================================
    // Task: Check ALU Control output
    //=========================================================================
    task check_alu_ctrl;
        input [1:0]  op;
        input [2:0]  f3;
        input        f7_5;
        input [2:0]  exp_ctrl;
        input [255:0] label;
        begin
            alu_op   = op;
            funct3   = f3;
            funct7_5 = f7_5;
            #10;
            if (alu_ctrl_decoded === exp_ctrl) begin
                $display("  PASS | %-32s | alu_ctrl=%03b", label, alu_ctrl_decoded);
            end else begin
                $display("  FAIL | %-32s | alu_ctrl=%03b (Expected %03b)",
                         label, alu_ctrl_decoded, exp_ctrl);
                errors = errors + 1;
            end
        end
    endtask

    //=========================================================================
    // Main Test Sequence
    //=========================================================================
    initial begin
        // Initialize all inputs
        operand_a       = 32'h0;
        operand_b       = 32'h0;
        alu_ctrl_direct = 3'b000;
        alu_op          = 2'b00;
        funct3          = 3'b000;
        funct7_5        = 1'b0;

        $display("==========================================================");
        $display("   ALU + ALU Control Testbench");
        $display("==========================================================");

        //======================================================================
        // PART A: ALU Direct Tests
        // Drive alu_ctrl_direct manually, verify computation
        //======================================================================
        $display("\n========== PART A: ALU Operations ==========================");

        //----------------------------------------------------------------------
        // ADD Tests
        //----------------------------------------------------------------------
        $display("\n--- ADD (alu_control = 000) ---");
        // Simple addition
        check_alu(32'd5, 32'd3, 3'b000, 32'd8, 1'b0,
                  "ADD: 5 + 3 = 8");

        // Addition resulting in zero (zero_flag test)
        check_alu(32'h00000000, 32'h00000000, 3'b000, 32'h00000000, 1'b1,
                  "ADD: 0 + 0 = 0, zero=1");

        // 32-bit overflow wrap (RISC-V: no trap, wraps modulo 2^32)
        check_alu(32'hFFFFFFFF, 32'h00000001, 3'b000, 32'h00000000, 1'b1,
                  "ADD: 0xFFFFFFFF + 1 = 0 (wrap)");

        // Positive + Negative (two's complement: 10 + (-3) = 7)
        check_alu(32'd10, 32'hFFFFFFFD, 3'b000, 32'd7, 1'b0,
                  "ADD: 10 + (-3) = 7");

        // Address calculation (like LW x2, 8(x1) where x1=0x1000)
        check_alu(32'h00001000, 32'h00000008, 3'b000, 32'h00001008, 1'b0,
                  "ADD: 0x1000 + 8 = 0x1008 (LW addr)");

        //----------------------------------------------------------------------
        // SUB Tests
        //----------------------------------------------------------------------
        $display("\n--- SUB (alu_control = 001) ---");
        // Simple subtraction
        check_alu(32'd10, 32'd7, 3'b001, 32'd3, 1'b0,
                  "SUB: 10 - 7 = 3");

        // Equal values ? result = 0, zero_flag = 1 (BEQ trigger!)
        check_alu(32'd42, 32'd42, 3'b001, 32'h00000000, 1'b1,
                  "SUB: 42 - 42 = 0, zero=1 (BEQ!)");

        // Not equal ? zero_flag = 0 (BEQ not taken)
        check_alu(32'd5, 32'd3, 3'b001, 32'd2, 1'b0,
                  "SUB: 5 - 3 = 2, zero=0 (no BEQ)");

        // Negative result (3 - 7 = -4 = 0xFFFFFFFC in two's complement)
        check_alu(32'd3, 32'd7, 3'b001, 32'hFFFFFFFC, 1'b0,
                  "SUB: 3 - 7 = -4 = 0xFFFFFFFC");

        //----------------------------------------------------------------------
        // AND Tests
        //----------------------------------------------------------------------
        $display("\n--- AND (alu_control = 010) ---");
        // No bits in common ? 0
        check_alu(32'hFF00FF00, 32'h00FF00FF, 3'b010, 32'h00000000, 1'b1,
                  "AND: 0xFF00FF00 & 0x00FF00FF = 0");

        // AND with all ones (identity)
        check_alu(32'hABCDEF01, 32'hFFFFFFFF, 3'b010, 32'hABCDEF01, 1'b0,
                  "AND: 0xABCDEF01 & 0xFFFF = 0xABCDEF01");

        // Mask lower 8 bits
        check_alu(32'h12345678, 32'h000000FF, 3'b010, 32'h00000078, 1'b0,
                  "AND: 0x12345678 & 0xFF = 0x78 (mask)");

        //----------------------------------------------------------------------
        // OR Tests
        //----------------------------------------------------------------------
        $display("\n--- OR  (alu_control = 011) ---");
        // Complementary bits ? all ones
        check_alu(32'hFF00FF00, 32'h00FF00FF, 3'b011, 32'hFFFFFFFF, 1'b0,
                  "OR: 0xFF00FF00 | 0x00FF00FF = 0xFFFFFFFF");

        // OR with zero (identity)
        check_alu(32'hDEADBEEF, 32'h00000000, 3'b011, 32'hDEADBEEF, 1'b0,
                  "OR: 0xDEADBEEF | 0 = 0xDEADBEEF");

        // Set specific bits
        check_alu(32'h00000000, 32'hFFFFFFFF, 3'b011, 32'hFFFFFFFF, 1'b0,
                  "OR: 0 | 0xFFFFFFFF = 0xFFFFFFFF");

        //----------------------------------------------------------------------
        // XOR Tests
        //----------------------------------------------------------------------
        $display("\n--- XOR (alu_control = 100) ---");
        // XOR with itself ? 0 (self-inverse property)
        check_alu(32'hFFFFFFFF, 32'hFFFFFFFF, 3'b100, 32'h00000000, 1'b1,
                  "XOR: 0xFFFF ^ 0xFFFF = 0 (self-inverse)");

        // Alternating bits produce all ones
        check_alu(32'hA5A5A5A5, 32'h5A5A5A5A, 3'b100, 32'hFFFFFFFF, 1'b0,
                  "XOR: 0xA5A5 ^ 0x5A5A = 0xFFFF");

        // XOR with 0 (identity)
        check_alu(32'hDEADBEEF, 32'h00000000, 3'b100, 32'hDEADBEEF, 1'b0,
                  "XOR: 0xDEADBEEF ^ 0 = 0xDEADBEEF");

        //======================================================================
        // PART B: ALU Control Decoding Tests
        // Drive alu_op + funct fields, verify alu_ctrl output
        //======================================================================
        $display("\n========== PART B: ALU Control Decoding ====================");

        $display("\n--- alu_op=00: Force ADD (LW/SW) ---");
        check_alu_ctrl(2'b00, 3'b000, 1'b0, 3'b000, "op=00 ? ADD (LW)");
        check_alu_ctrl(2'b00, 3'b111, 1'b1, 3'b000, "op=00 ? ADD (ignore funct)");

        $display("\n--- alu_op=01: Force SUB (BEQ) ---");
        check_alu_ctrl(2'b01, 3'b000, 1'b0, 3'b001, "op=01 ? SUB (BEQ)");
        check_alu_ctrl(2'b01, 3'b111, 1'b1, 3'b001, "op=01 ? SUB (ignore funct)");

        $display("\n--- alu_op=11: Force ADD (ADDI) ---");
        check_alu_ctrl(2'b11, 3'b000, 1'b0, 3'b000, "op=11 ? ADD (ADDI, f7=0)");
        // Key test: even with funct7_5=1 (would be SUB in R-type), still ADD
        check_alu_ctrl(2'b11, 3'b000, 1'b1, 3'b000, "op=11 ? ADD (ADDI, f7=1 safe!)");

        $display("\n--- alu_op=10: R-Type Decode ---");
        check_alu_ctrl(2'b10, 3'b000, 1'b0, 3'b000, "op=10 f3=000 f7=0 ? ADD");
        check_alu_ctrl(2'b10, 3'b000, 1'b1, 3'b001, "op=10 f3=000 f7=1 ? SUB");
        check_alu_ctrl(2'b10, 3'b111, 1'b0, 3'b010, "op=10 f3=111 ? AND");
        check_alu_ctrl(2'b10, 3'b110, 1'b0, 3'b011, "op=10 f3=110 ? OR");
        check_alu_ctrl(2'b10, 3'b100, 1'b0, 3'b100, "op=10 f3=100 ? XOR");

        //======================================================================
        // PART C: Integration — ALU Control drives ALU (End-to-End)
        // Set funct fields ? ALU Control decodes ? verify ALU result
        // Note: for this part, wire alu_ctrl_direct to alu_ctrl_decoded
        //       We achieve this by assigning alu_ctrl_direct = alu_ctrl_decoded
        //======================================================================
        $display("\n========== PART C: Integration (ALU Ctrl ? ALU) ============");

        // ADD x1=10, x2=20
        alu_op = 2'b10; funct3 = 3'b000; funct7_5 = 1'b0; #1;
        operand_a = 32'd10; operand_b = 32'd20;
        alu_ctrl_direct = alu_ctrl_decoded; #10;
        if (alu_result == 32'd30 && zero_flag == 1'b0)
            $display("  PASS | Integration ADD: 10+20=30         | result=0x%08h zero=%b", alu_result, zero_flag);
        else begin
            $display("  FAIL | Integration ADD                   | result=0x%08h (exp=30)", alu_result);
            errors = errors + 1;
        end

        // SUB x1=x2=15 ? BEQ condition
        alu_op = 2'b10; funct3 = 3'b000; funct7_5 = 1'b1; #1;
        operand_a = 32'd15; operand_b = 32'd15;
        alu_ctrl_direct = alu_ctrl_decoded; #10;
        if (alu_result == 32'h0 && zero_flag == 1'b1)
            $display("  PASS | Integration SUB BEQ: 15-15=0 z=1  | result=0x%08h zero=%b", alu_result, zero_flag);
        else begin
            $display("  FAIL | Integration SUB BEQ               | result=0x%08h (exp=0 z=1)", alu_result);
            errors = errors + 1;
        end

        // ADDI: alu_op=11, funct7_5=1 (simulating negative imm bit) ? still ADD
        alu_op = 2'b11; funct3 = 3'b000; funct7_5 = 1'b1; #1;
        operand_a = 32'd100; operand_b = 32'hFFFFFC00;  // -1024 sign-extended
        alu_ctrl_direct = alu_ctrl_decoded; #10;
        if (alu_result == 32'd100 + 32'hFFFFFC00)
            $display("  PASS | Integration ADDI: 100+(-1024)safe | result=0x%08h", alu_result);
        else begin
            $display("  FAIL | Integration ADDI                  | result=0x%08h", alu_result);
            errors = errors + 1;
        end

        //======================================================================
        // Test Summary
        //======================================================================
        $display("\n==========================================================");
        if (errors == 0)
            $display("   ALL ALU + ALU CONTROL TESTS PASSED");
        else
            $display("   TESTS FAILED: %0d error(s)", errors);
        $display("==========================================================");

        $finish;
    end

endmodule
//=============================================================================
