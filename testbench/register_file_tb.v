//=============================================================================
// Module  : register_file_tb.v
// Project : 32-bit Single-Cycle RISC-V Processor
// Purpose : Testbench for register_file.v
//           Tests: reset, write/read, x0 always-zero rule,
//                  write-enable guard, dual read ports, sequential writes.
//=============================================================================

`timescale 1ns / 1ps

module register_file_tb;

    //-------------------------------------------------------------------------
    // Testbench Signals
    //-------------------------------------------------------------------------
    reg        clk;
    reg        rst;
    reg  [4:0] rs1;          // Read address port 1
    reg  [4:0] rs2;          // Read address port 2
    reg  [4:0] rd;           // Write address
    reg  [31:0] write_data;  // Data to write
    reg        reg_write;    // Write enable
    wire [31:0] read_data1;  // Read output port 1
    wire [31:0] read_data2;  // Read output port 2

    integer errors = 0;      // Error counter

    //-------------------------------------------------------------------------
    // Instantiate the Register File (DUT)
    //-------------------------------------------------------------------------
    register_file uut (
        .clk        (clk),
        .rst        (rst),
        .rs1        (rs1),
        .rs2        (rs2),
        .rd         (rd),
        .write_data (write_data),
        .reg_write  (reg_write),
        .read_data1 (read_data1),
        .read_data2 (read_data2)
    );

    //-------------------------------------------------------------------------
    // Clock Generation: 10ns period = 100 MHz
    //-------------------------------------------------------------------------
    initial clk = 0;
    always #5 clk = ~clk;

    //-------------------------------------------------------------------------
    // Task: Write to a register (applies data on next clock edge)
    //-------------------------------------------------------------------------
    task write_reg;
        input [4:0]  addr;
        input [31:0] data;
        begin
            rd         = addr;
            write_data = data;
            reg_write  = 1;
            @(posedge clk); #1;  // Wait for clock edge + settle
            reg_write  = 0;      // De-assert write enable after write
        end
    endtask

    //-------------------------------------------------------------------------
    // Task: Check a read value and report pass/fail
    //-------------------------------------------------------------------------
    task check_read;
        input [4:0]  addr;
        input [31:0] expected;
        input [255:0] label;
        reg [31:0] actual;
        begin
            rs1 = addr;
            #1;  // Small delay for combinational output to settle
            actual = read_data1;
            if (actual === expected)
                $display("  PASS | %-24s | x%-2d = 0x%08h", label, addr, actual);
            else begin
                $display("  FAIL | %-24s | x%-2d = 0x%08h (Expected 0x%08h)",
                         label, addr, actual, expected);
                errors = errors + 1;
            end
        end
    endtask

    //-------------------------------------------------------------------------
    // Main Test Sequence
    //-------------------------------------------------------------------------
    integer i;
    initial begin
        $display("==========================================================");
        $display("   Register File Testbench");
        $display("==========================================================");

        // Initialize all inputs
        rst        = 1;
        reg_write  = 0;
        rs1        = 5'd0;
        rs2        = 5'd0;
        rd         = 5'd0;
        write_data = 32'h00000000;

        //----------------------------------------------------------------------
        // TEST 1: Synchronous Reset — All registers must read as 0
        //----------------------------------------------------------------------
        $display("\n--- TEST 1: Synchronous Reset ---");
        @(posedge clk); #1;  // Let reset take effect
        rst = 0;
        // Check a few registers
        check_read(5'd0,  32'h00000000, "x0 after reset");
        check_read(5'd1,  32'h00000000, "x1 after reset");
        check_read(5'd15, 32'h00000000, "x15 after reset");
        check_read(5'd31, 32'h00000000, "x31 after reset");

        //----------------------------------------------------------------------
        // TEST 2: Write and Read Back — Basic functionality
        //----------------------------------------------------------------------
        $display("\n--- TEST 2: Write x1 = 0xDEADBEEF, Read Back ---");
        write_reg(5'd1, 32'hDEADBEEF);
        check_read(5'd1, 32'hDEADBEEF, "x1 write/read");

        //----------------------------------------------------------------------
        // TEST 3: x0 Always Reads Zero (THE MOST IMPORTANT RULE)
        // Even if we try to write 0xFFFFFFFF into x0, it must stay 0
        //----------------------------------------------------------------------
        $display("\n--- TEST 3: x0 Always Zero Rule ---");
        write_reg(5'd0, 32'hFFFFFFFF);  // Try to corrupt x0
        check_read(5'd0, 32'h00000000, "x0 write blocked");

        //----------------------------------------------------------------------
        // TEST 4: Write Enable Guard — reg_write=0 must NOT write
        //----------------------------------------------------------------------
        $display("\n--- TEST 4: Write Enable Guard (reg_write = 0) ---");
        // x2 currently = 0x00000000
        rd         = 5'd2;
        write_data = 32'hCAFEBABE;
        reg_write  = 0;         // Write enable is OFF
        @(posedge clk); #1;    // Clock ticks — should NOT write
        check_read(5'd2, 32'h00000000, "x2 unchanged (wr_en=0)");

        //----------------------------------------------------------------------
        // TEST 5: Sequential writes to x1–x5
        // Each register should hold its unique value independently
        //----------------------------------------------------------------------
        $display("\n--- TEST 5: Sequential Writes x1-x5 ---");
        write_reg(5'd1, 32'h00000001);  // x1 = 1
        write_reg(5'd2, 32'h00000002);  // x2 = 2
        write_reg(5'd3, 32'h00000003);  // x3 = 3
        write_reg(5'd4, 32'h00000004);  // x4 = 4
        write_reg(5'd5, 32'h00000005);  // x5 = 5

        check_read(5'd1, 32'h00000001, "x1 = 1");
        check_read(5'd2, 32'h00000002, "x2 = 2");
        check_read(5'd3, 32'h00000003, "x3 = 3");
        check_read(5'd4, 32'h00000004, "x4 = 4");
        check_read(5'd5, 32'h00000005, "x5 = 5");

        //----------------------------------------------------------------------
        // TEST 6: Dual Read Port — Read two different registers at once
        // rs1 = x1, rs2 = x2 ? should return 1 and 2 simultaneously
        //----------------------------------------------------------------------
        $display("\n--- TEST 6: Simultaneous Dual Port Read ---");
        rs1 = 5'd1;   // Read x1
        rs2 = 5'd2;   // Read x2
        #1;            // Combinational settle
        if ((read_data1 === 32'h00000001) && (read_data2 === 32'h00000002)) begin
            $display("  PASS | Dual Port Read          | x1=0x%08h, x2=0x%08h",
                     read_data1, read_data2);
        end else begin
            $display("  FAIL | Dual Port Read          | x1=0x%08h, x2=0x%08h (Expected 1, 2)",
                     read_data1, read_data2);
            errors = errors + 1;
        end

        //----------------------------------------------------------------------
        // TEST 7: Write to high registers (x28–x31)
        //----------------------------------------------------------------------
        $display("\n--- TEST 7: Write/Read High Registers ---");
        write_reg(5'd28, 32'hAABBCCDD);
        write_reg(5'd31, 32'h12345678);
        check_read(5'd28, 32'hAABBCCDD, "x28 high register");
        check_read(5'd31, 32'h12345678, "x31 high register");

        //----------------------------------------------------------------------
        // TEST 8: Write 0 to a register (valid operation)
        //----------------------------------------------------------------------
        $display("\n--- TEST 8: Write 0 to x3 ---");
        write_reg(5'd3, 32'h00000000);
        check_read(5'd3, 32'h00000000, "x3 = 0 (valid write)");

        //----------------------------------------------------------------------
        // TEST 9: Overwrite — write new value to x1 (should update)
        //----------------------------------------------------------------------
        $display("\n--- TEST 9: Overwrite x1 ---");
        write_reg(5'd1, 32'hBEEFCAFE);
        check_read(5'd1, 32'hBEEFCAFE, "x1 overwritten");

        //----------------------------------------------------------------------
        // Test Summary
        //----------------------------------------------------------------------
        $display("\n==========================================================");
        if (errors == 0)
            $display("   ALL REGISTER FILE TESTS PASSED");
        else
            $display("   TESTS FAILED: %0d error(s)", errors);
        $display("==========================================================");

        $finish;
    end

endmodule
//=============================================================================
