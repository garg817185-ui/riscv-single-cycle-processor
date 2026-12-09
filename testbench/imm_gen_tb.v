//=============================================================================
// Module  : imm_gen_tb.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Testbench for immediate_generator.v
//           Verifies correct extraction and sign-extension for:
//             I-Type (ADDI +ve, ADDI -ve, LW)
//             S-Type (SW)
//             B-Type (BEQ)
//             R-Type (ADD — no immediate, expect 0)
//
// All instruction encodings are hand-verified against RISC-V spec.
//=============================================================================

`timescale 1ns / 1ps

module imm_gen_tb;

    //-------------------------------------------------------------------------
    // Signals
    //-------------------------------------------------------------------------
    reg  [31:0] instruction;  // Drives the immediate generator
    wire [31:0] imm_ext;      // The sign-extended immediate output

    integer errors = 0;

    //-------------------------------------------------------------------------
    // Instantiate the Immediate Generator (DUT)
    //-------------------------------------------------------------------------
    immediate_generator uut (
        .instruction (instruction),
        .imm_ext     (imm_ext)
    );

    //-------------------------------------------------------------------------
    // Task: Apply instruction and check immediate output
    //-------------------------------------------------------------------------
    task check_imm;
        input [31:0] instr;
        input [31:0] expected;
        input [255:0] label;
        begin
            instruction = instr;
            #10;  // Allow combinational logic to settle (10ns)
            if (imm_ext === expected)
                $display("  PASS | %-32s | imm = 0x%08h", label, imm_ext);
            else begin
                $display("  FAIL | %-32s | imm = 0x%08h (Expected 0x%08h)",
                         label, imm_ext, expected);
                errors = errors + 1;
            end
        end
    endtask

    //-------------------------------------------------------------------------
    // Main Test Sequence
    // All instruction encodings verified against RISC-V ISA spec
    //-------------------------------------------------------------------------
    initial begin
        $display("==========================================================");
        $display("   Immediate Generator Testbench");
        $display("==========================================================");

        //----------------------------------------------------------------------
        // I-TYPE: ADDI — Positive Immediate
        // ADDI x1, x0, 5 ? x1 = 0 + 5 = 5
        // Encoding: imm=5, rs1=x0, funct3=000, rd=x1, opcode=0010011
        // Binary: 000000000101_00000_000_00001_0010011
        // Hex:    0x00500093
        // Expected imm_ext: 32'h00000005
        //----------------------------------------------------------------------
        $display("\n--- I-Type Tests ---");
        check_imm(32'h00500093, 32'h00000005, "ADDI x1,x0,+5 (I-Type)");

        //----------------------------------------------------------------------
        // I-TYPE: ADDI — Negative Immediate (sign extension test)
        // ADDI x1, x0, -1 ? x1 = -1 = 0xFFFFFFFF
        // Encoding: imm=-1 (12-bit 0xFFF), rs1=x0, rd=x1, opcode=0010011
        // Binary: 111111111111_00000_000_00001_0010011
        // Hex:    0xFFF00093
        // Expected imm_ext: 32'hFFFFFFFF (sign-extended -1)
        //----------------------------------------------------------------------
        check_imm(32'hFFF00093, 32'hFFFFFFFF, "ADDI x1,x0,-1 (I-Type neg)");

        //----------------------------------------------------------------------
        // I-TYPE: ADDI — Largest positive 12-bit immediate
        // imm = 2047 = 0x7FF
        // Encoding: imm=0x7FF, rs1=x0, rd=x1, opcode=0010011
        // Binary: 011111111111_00000_000_00001_0010011
        // Hex:    0x7FF00093
        // Expected imm_ext: 32'h000007FF
        //----------------------------------------------------------------------
        check_imm(32'h7FF00093, 32'h000007FF, "ADDI x1,x0,+2047 (max pos)");

        //----------------------------------------------------------------------
        // I-TYPE: ADDI — Largest negative 12-bit immediate
        // imm = -2048 = 0x800 in 12-bit two's complement
        // Encoding: imm=0x800, opcode=0010011
        // Binary: 100000000000_00000_000_00001_0010011
        // Hex:    0x80000093
        // Expected imm_ext: 32'hFFFFF800 (-2048 sign-extended)
        //----------------------------------------------------------------------
        check_imm(32'h80000093, 32'hFFFFF800, "ADDI x1,x0,-2048 (max neg)");

        //----------------------------------------------------------------------
        // I-TYPE: LW — Load Word
        // LW x2, 8(x1) ? x2 = Memory[x1 + 8]
        // Encoding: imm=8, rs1=x1, funct3=010, rd=x2, opcode=0000011
        // Binary: 000000001000_00001_010_00010_0000011
        // Hex:    0x0080A103
        // Expected imm_ext: 32'h00000008
        //----------------------------------------------------------------------
        check_imm(32'h0080A103, 32'h00000008, "LW x2,8(x1) (I-Type load)");

        //----------------------------------------------------------------------
        // S-TYPE: SW — Store Word
        // SW x2, 8(x1) ? Memory[x1 + 8] = x2
        // Encoding: imm[11:5]=0000000, rs2=x2, rs1=x1, funct3=010,
        //           imm[4:0]=01000, opcode=0100011
        // Binary: 0000000_00010_00001_010_01000_0100011
        // Hex:    0x0020A423
        // Expected imm_ext: 32'h00000008
        //----------------------------------------------------------------------
        $display("\n--- S-Type Tests ---");
        check_imm(32'h0020A423, 32'h00000008, "SW x2,8(x1)  (S-Type)");

        //----------------------------------------------------------------------
        // S-TYPE: SW — Negative Offset
        // SW x2, -4(x1) ? Memory[x1 - 4] = x2
        // imm = -4 = 0xFFC in 12-bit ? imm[11:5]=1111111, imm[4:0]=11100
        // Encoding: imm[11:5]=1111111, rs2=x2, rs1=x1, funct3=010,
        //           imm[4:0]=11100, opcode=0100011
        // Binary: 1111111_00010_00001_010_11100_0100011
        // Hex:    0xFE20AE23
        // Expected imm_ext: 32'hFFFFFFFC (-4)
        //----------------------------------------------------------------------
        check_imm(32'hFE20AE23, 32'hFFFFFFFC, "SW x2,-4(x1) (S-Type neg)");

        //----------------------------------------------------------------------
        // B-TYPE: BEQ — Branch Equal, Positive Offset
        // BEQ x1, x2, +8 ? if(x1==x2) PC = PC + 8
        // imm = 8: imm[12]=0, imm[11]=0, imm[10:5]=000000, imm[4:1]=0100
        // Encoding: inst[31]=0, inst[30:25]=000000, rs2=x2, rs1=x1,
        //           funct3=000, inst[11:8]=0100, inst[7]=0, opcode=1100011
        // Hex:    0x00208463
        // Expected imm_ext: 32'h00000008
        //----------------------------------------------------------------------
        $display("\n--- B-Type Tests ---");
        check_imm(32'h00208463, 32'h00000008, "BEQ x1,x2,+8 (B-Type)");

        //----------------------------------------------------------------------
        // B-TYPE: BEQ — Branch Equal, Negative Offset
        // BEQ x1, x2, -8 ? if(x1==x2) PC = PC - 8
        // imm = -8: 13-bit = 1_1111_1111_1000
        // Hex:    0xFE208CE3 (from instructions.mem)
        // Expected imm_ext: 32'hFFFFFFF8 (-8 sign-extended)
        //----------------------------------------------------------------------
        check_imm(32'hFE208CE3, 32'hFFFFFFF8, "BEQ x1,x2,-8 (B-Type neg)");

        //----------------------------------------------------------------------
        // R-TYPE: ADD — No immediate, output must be 0
        // ADD x3, x1, x2
        // Encoding: 0000000_00010_00001_000_00011_0110011
        // Hex:    0x002081B3
        // Expected imm_ext: 32'h00000000
        //----------------------------------------------------------------------
        $display("\n--- R-Type Tests ---");
        check_imm(32'h002081B3, 32'h00000000, "ADD x3,x1,x2 (R-Type, imm=0)");

        //----------------------------------------------------------------------
        // Test Summary
        //----------------------------------------------------------------------
        $display("\n==========================================================");
        if (errors == 0)
            $display("   ALL IMMEDIATE GENERATOR TESTS PASSED");
        else
            $display("   TESTS FAILED: %0d error(s)", errors);
        $display("==========================================================");

        $finish;
    end

endmodule
//=============================================================================
