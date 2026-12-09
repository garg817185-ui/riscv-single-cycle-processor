//=============================================================================
// Module  : control_unit_tb.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Testbench for control_unit.v and mux.v
//
// PART A — Control Unit: Apply each opcode, verify all 7 control signals
// PART B — MUX: Verify ALUSrc MUX and WriteBack MUX behavior
// PART C — Integration: Confirm MUX outputs match expected datapath routing
//=============================================================================

`timescale 1ns / 1ps

module control_unit_tb;

    //=========================================================================
    // Control Unit I/O
    //=========================================================================
    reg  [6:0] opcode;
    wire       reg_write;
    wire       alu_src;
    wire [1:0] alu_op;
    wire       mem_write;
    wire       mem_read;
    wire       mem_to_reg;
    wire       branch;

    //=========================================================================
    // MUX Signals — ALUSrc MUX
    //=========================================================================
    reg  [31:0] rs2_data;      // Register file read_data2 (rs2)
    reg  [31:0] imm_data;      // Sign-extended immediate
    wire [31:0] alu_operand_b; // ALU input B (MUX output)

    //=========================================================================
    // MUX Signals — WriteBack MUX
    //=========================================================================
    reg  [31:0] alu_result_in;   // ALU computed result
    reg  [31:0] mem_data_in;     // Data read from memory
    wire [31:0] write_back_data; // Data to write into register (MUX output)

    //=========================================================================
    // Error counter
    //=========================================================================
    integer errors = 0;

    //=========================================================================
    // Instantiate Control Unit
    //=========================================================================
    control_unit uut_ctrl (
        .opcode    (opcode),
        .reg_write (reg_write),
        .alu_src   (alu_src),
        .alu_op    (alu_op),
        .mem_write (mem_write),
        .mem_read  (mem_read),
        .mem_to_reg(mem_to_reg),
        .branch    (branch)
    );

    //=========================================================================
    // Instantiate ALUSrc MUX (sel = alu_src from Control Unit)
    //=========================================================================
    mux #(.WIDTH(32)) mux_alu_src (
        .in0 (rs2_data),       // sel=0: use register rs2
        .in1 (imm_data),       // sel=1: use immediate
        .sel (alu_src),        // Driven by Control Unit
        .out (alu_operand_b)   // Goes to ALU operand B
    );

    //=========================================================================
    // Instantiate WriteBack MUX (sel = mem_to_reg from Control Unit)
    //=========================================================================
    mux #(.WIDTH(32)) mux_writeback (
        .in0 (alu_result_in),   // sel=0: write ALU result to register
        .in1 (mem_data_in),     // sel=1: write memory data to register (LW)
        .sel (mem_to_reg),      // Driven by Control Unit
        .out (write_back_data)  // Goes to register file write port
    );

    //=========================================================================
    // Task: Check all 7 control signals at once
    //=========================================================================
    task check_ctrl;
        input [6:0]  opc;
        // Expected values
        input exp_reg_write;
        input exp_alu_src;
        input [1:0] exp_alu_op;
        input exp_mem_write;
        input exp_mem_read;
        input exp_mem_to_reg;
        input exp_branch;
        input [255:0] label;
        reg pass;
        begin
            opcode = opc;
            #10; // Combinational settle
            pass = (reg_write  === exp_reg_write)  &&
                   (alu_src    === exp_alu_src)     &&
                   (alu_op     === exp_alu_op)      &&
                   (mem_write  === exp_mem_write)   &&
                   (mem_read   === exp_mem_read)    &&
                   (mem_to_reg === exp_mem_to_reg)  &&
                   (branch     === exp_branch);

            if (pass) begin
                $display("  PASS | %-10s | rw=%b asrc=%b aop=%02b mw=%b mr=%b m2r=%b br=%b",
                    label, reg_write, alu_src, alu_op,
                    mem_write, mem_read, mem_to_reg, branch);
            end else begin
                $display("  FAIL | %-10s |", label);
                $display("         Got    : rw=%b asrc=%b aop=%02b mw=%b mr=%b m2r=%b br=%b",
                    reg_write, alu_src, alu_op,
                    mem_write, mem_read, mem_to_reg, branch);
                $display("         Expected: rw=%b asrc=%b aop=%02b mw=%b mr=%b m2r=%b br=%b",
                    exp_reg_write, exp_alu_src, exp_alu_op,
                    exp_mem_write, exp_mem_read, exp_mem_to_reg, exp_branch);
                errors = errors + 1;
            end
        end
    endtask

    //=========================================================================
    // Task: Check MUX output
    //=========================================================================
    task check_mux;
        input [31:0] i0;
        input [31:0] i1;
        input        s;
        input [31:0] expected;
        input [255:0] label;
        reg  [31:0] result;
        begin
            // For ALUSrc MUX test: drive inputs and check
            rs2_data = i0;
            imm_data = i1;
            // Override alu_src by using a local opcode that sets it correctly
            // We test MUX directly by looking at alu_operand_b when
            // opcode selects alu_src=s
            // Set opcode to match desired sel:
            //   sel=0: R-type (alu_src=0) ? opcode=0110011
            //   sel=1: ADDI   (alu_src=1) ? opcode=0010011
            if (s == 1'b0)
                opcode = 7'b0110011; // R-type ? alu_src=0
            else
                opcode = 7'b0010011; // ADDI   ? alu_src=1
            #10;
            if (alu_operand_b === expected) begin
                $display("  PASS | %-24s | sel=%b out=0x%08h", label, s, alu_operand_b);
            end else begin
                $display("  FAIL | %-24s | sel=%b out=0x%08h (exp=0x%08h)",
                         label, s, alu_operand_b, expected);
                errors = errors + 1;
            end
        end
    endtask

    //=========================================================================
    // Main Test Sequence
    //=========================================================================
    initial begin
        // Initialize inputs
        opcode       = 7'b0;
        rs2_data     = 32'h0;
        imm_data     = 32'h0;
        alu_result_in = 32'h0;
        mem_data_in  = 32'h0;

        $display("==========================================================");
        $display("   Control Unit + MUX Testbench");
        $display("==========================================================");
        $display("  Signal Key: rw=reg_write  asrc=alu_src  aop=alu_op");
        $display("              mw=mem_write  mr=mem_read   m2r=mem_to_reg  br=branch");
        $display("----------------------------------------------------------");

        //======================================================================
        // PART A: Control Unit — one test per instruction type
        //======================================================================
        $display("\n========== PART A: Control Unit Decoding ===================");

        // R-Type: ADD, SUB, AND, OR, XOR
        // reg_write=1, alu_src=0, alu_op=10, mem_write=0, mem_read=0, m2r=0, branch=0
        check_ctrl(7'b0110011, 1,0,2'b10, 0,0,0,0, "R-Type");

        // ADDI
        // reg_write=1, alu_src=1, alu_op=11, mem_write=0, mem_read=0, m2r=0, branch=0
        check_ctrl(7'b0010011, 1,1,2'b11, 0,0,0,0, "ADDI");

        // LW
        // reg_write=1, alu_src=1, alu_op=00, mem_write=0, mem_read=1, m2r=1, branch=0
        check_ctrl(7'b0000011, 1,1,2'b00, 0,1,1,0, "LW");

        // SW
        // reg_write=0, alu_src=1, alu_op=00, mem_write=1, mem_read=0, m2r=0, branch=0
        check_ctrl(7'b0100011, 0,1,2'b00, 1,0,0,0, "SW");

        // BEQ
        // reg_write=0, alu_src=0, alu_op=01, mem_write=0, mem_read=0, m2r=0, branch=1
        check_ctrl(7'b1100011, 0,0,2'b01, 0,0,0,1, "BEQ");

        // Unknown opcode — all signals must be 0 (safe state)
        check_ctrl(7'b1111111, 0,0,2'b00, 0,0,0,0, "Unknown");
        check_ctrl(7'b0000000, 0,0,2'b00, 0,0,0,0, "Zero opc");

        //======================================================================
        // PART B: MUX Tests
        //======================================================================
        $display("\n========== PART B: MUX Tests ================================");

        $display("\n--- ALUSrc MUX (sel driven by Control Unit alu_src) ---");
        // sel=0 (R-type): output must be rs2_data (register value)
        check_mux(32'hAAAAAAAA, 32'hBBBBBBBB, 1'b0, 32'hAAAAAAAA,
                  "ALUSrc sel=0 ? rs2 (reg)");

        // sel=1 (ADDI): output must be imm_data (immediate value)
        check_mux(32'hAAAAAAAA, 32'hBBBBBBBB, 1'b1, 32'hBBBBBBBB,
                  "ALUSrc sel=1 ? imm");

        // Test with real values (rs2=5, imm=10)
        check_mux(32'h00000005, 32'h0000000A, 1'b0, 32'h00000005,
                  "ALUSrc sel=0 ? rs2=5");
        check_mux(32'h00000005, 32'h0000000A, 1'b1, 32'h0000000A,
                  "ALUSrc sel=1 ? imm=10");

        $display("\n--- WriteBack MUX (sel driven by Control Unit mem_to_reg) ---");
        // For LW: mem_to_reg=1 ? output memory data
        alu_result_in = 32'hDEADBEEF;
        mem_data_in   = 32'hCAFEBABE;
        opcode = 7'b0000011; // LW: mem_to_reg=1
        #10;
        if (write_back_data === 32'hCAFEBABE)
            $display("  PASS | WB MUX sel=1 (LW)        | out=0x%08h (mem_data)", write_back_data);
        else begin
            $display("  FAIL | WB MUX sel=1 (LW)        | out=0x%08h (exp=0xCAFEBABE)", write_back_data);
            errors = errors + 1;
        end

        // For R-type: mem_to_reg=0 ? output ALU result
        opcode = 7'b0110011; // R-type: mem_to_reg=0
        #10;
        if (write_back_data === 32'hDEADBEEF)
            $display("  PASS | WB MUX sel=0 (R-type)    | out=0x%08h (alu_result)", write_back_data);
        else begin
            $display("  FAIL | WB MUX sel=0 (R-type)    | out=0x%08h (exp=0xDEADBEEF)", write_back_data);
            errors = errors + 1;
        end

        // For ADDI: mem_to_reg=0 ? output ALU result
        opcode = 7'b0010011; // ADDI: mem_to_reg=0
        alu_result_in = 32'h0000001F; // 31
        #10;
        if (write_back_data === 32'h0000001F)
            $display("  PASS | WB MUX sel=0 (ADDI)      | out=0x%08h (alu_result)", write_back_data);
        else begin
            $display("  FAIL | WB MUX sel=0 (ADDI)      | out=0x%08h (exp=0x1F)", write_back_data);
            errors = errors + 1;
        end

        //======================================================================
        // PART C: Integration Scenario — Trace a full LW instruction
        // Demonstrates that ALL control signals work together correctly
        //======================================================================
        $display("\n========== PART C: Integration Scenario (LW x2, 8(x1)) =====");

        // Simulate: LW x2, 8(x1)
        // The opcode is 0000011 (Load)
        // Expected: alu_src=1 (use immediate 8), mem_read=1, mem_to_reg=1
        opcode        = 7'b0000011;  // LW opcode
        rs2_data      = 32'hDEAD0000; // rs2 (not used for LW, but wired)
        imm_data      = 32'h00000008; // imm = 8 (offset)
        alu_result_in = 32'h00001008; // ALU computed: x1(0x1000) + 8 = 0x1008
        mem_data_in   = 32'hABCDEF99; // Data read from memory[0x1008]
        #10;

        $display("  Opcode    = %07b (LW)", opcode);
        $display("  reg_write = %b (must be 1: write loaded data to rd)", reg_write);
        $display("  alu_src   = %b (must be 1: use imm=8 for address calc)", alu_src);
        $display("  mem_read  = %b (must be 1: read from RAM)", mem_read);
        $display("  mem_to_reg= %b (must be 1: write RAM data to rd)", mem_to_reg);
        $display("  branch    = %b (must be 0: not a branch)", branch);
        $display("  ALUSrc MUX out   = 0x%08h (must be 0x00000008 = imm)", alu_operand_b);
        $display("  WriteBack MUX out= 0x%08h (must be 0xABCDEF99 = mem_data)", write_back_data);

        if (reg_write==1 && alu_src==1 && mem_read==1 && mem_to_reg==1 &&
            branch==0 && alu_operand_b==32'h8 && write_back_data==32'hABCDEF99)
            $display("  LW Integration: ALL SIGNALS CORRECT");
        else begin
            $display("  LW Integration: ONE OR MORE SIGNALS WRONG");
            errors = errors + 1;
        end

        $display("\n--- BEQ Not-Taken Scenario (x1=5, x2=7, not equal) ---");
        opcode        = 7'b1100011;   // BEQ opcode
        rs2_data      = 32'h00000007; // rs2 = 7
        imm_data      = 32'h00000010; // offset = 16 (branch target offset)
        #10;
        $display("  branch    = %b (must be 1)", branch);
        $display("  alu_src   = %b (must be 0: compare registers, not imm)", alu_src);
        $display("  reg_write = %b (must be 0: BEQ never writes)", reg_write);
        $display("  ALUSrc MUX out = 0x%08h (must be rs2=0x00000007)", alu_operand_b);
        if (branch==1 && alu_src==0 && reg_write==0 && alu_operand_b==32'h7)
            $display("  BEQ Integration: ALL SIGNALS CORRECT");
        else begin
            $display("  BEQ Integration: ONE OR MORE SIGNALS WRONG");
            errors = errors + 1;
        end

        //======================================================================
        // Test Summary
        //======================================================================
        $display("\n==========================================================");
        if (errors == 0)
            $display("   ALL CONTROL UNIT + MUX TESTS PASSED");
        else
            $display("   TESTS FAILED: %0d error(s)", errors);
        $display("==========================================================");

        $finish;
    end

endmodule
//=============================================================================
