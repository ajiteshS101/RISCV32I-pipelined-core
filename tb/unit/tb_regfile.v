`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 16.12.2026 10:47:49
// Design Name: 
// Module Name: tb_regfile
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module tb_regfile;

    reg         clk;
    reg         we;
    reg  [4:0]  rs1;
    reg  [4:0]  rs2;
    reg  [4:0]  rd;
    reg  [31:0] wd;
    wire [31:0] rd1;
    wire [31:0] rd2;

    integer errors = 0;

    regfile dut (
        .clk (clk),
        .we  (we),
        .rs1 (rs1),
        .rs2 (rs2),
        .rd  (rd),
        .wd  (wd),
        .rd1 (rd1),
        .rd2 (rd2)
    );

    // 100 MHz clock (10 ns period)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    task check_reads;
        input [31:0] exp_rd1;
        input [31:0] exp_rd2;
        input [8*28-1:0] test_name;
        begin
            #1;
            if (rd1 !== exp_rd1 || rd2 !== exp_rd2) begin
                $display("[FAIL] %0s | got rd1=%h rd2=%h | exp rd1=%h rd2=%h",
                         test_name, rd1, rd2, exp_rd1, exp_rd2);
                errors = errors + 1;
            end else begin
                $display("[PASS] %0s", test_name);
            end
        end
    endtask

    initial begin
        we  = 1'b0;
        rs1 = 5'd0;
        rs2 = 5'd0;
        rd  = 5'd0;
        wd  = 32'd0;

        // 1. Write x1 = 0xAAAA_1111 and test same-cycle bypass on rs1
        @(negedge clk);
        we  = 1'b1;
        rd  = 5'd1;
        wd  = 32'hAAAA_1111;
        rs1 = 5'd1;
        rs2 = 5'd0;
        check_reads(32'hAAAA_1111, 32'd0, "BYPASS_rs1_x1");

        // 2. After posedge, drop we=0 and verify x1 persisted in storage
        @(posedge clk);
        @(negedge clk);
        we  = 1'b0;
        wd  = 32'hFFFF_FFFF; // should NOT bypass when we=0
        rs1 = 5'd1;
        rs2 = 5'd1;
        check_reads(32'hAAAA_1111, 32'hAAAA_1111, "STORED_x1_no_bypass_we0");

        // 3. Write x31 = 0x5555_FFFF and test dual-port bypass (rs1 & rs2 = x31)
        we  = 1'b1;
        rd  = 5'd31;
        wd  = 32'h5555_FFFF;
        rs1 = 5'd31;
        rs2 = 5'd31;
        check_reads(32'h5555_FFFF, 32'h5555_FFFF, "BYPASS_dual_port_x31");

        // 4. After posedge, verify x1 and x31 coexist cleanly
        @(posedge clk);
        @(negedge clk);
        we  = 1'b0;
        rs1 = 5'd1;
        rs2 = 5'd31;
        check_reads(32'hAAAA_1111, 32'h5555_FFFF, "STORED_x1_and_x31");

        // 5. Attempt write to x0: must NOT bypass and must NOT store
        we  = 1'b1;
        rd  = 5'd0;
        wd  = 32'hDEAD_BEEF;
        rs1 = 5'd0;
        rs2 = 5'd0;
        check_reads(32'd0, 32'd0, "X0_no_bypass_on_write");

        @(posedge clk);
        @(negedge clk);
        we  = 1'b0;
        rs1 = 5'd0;
        rs2 = 5'd0;
        check_reads(32'd0, 32'd0, "X0_still_zero_after_clk");

        // 6. Overwrite x1 while reading x1 (rs2) and x31 (rs1)
        we  = 1'b1;
        rd  = 5'd1;
        wd  = 32'h1234_5678;
        rs1 = 5'd31;
        rs2 = 5'd1;
        check_reads(32'h5555_FFFF, 32'h1234_5678, "BYPASS_rs2_overwrite_x1");

        @(posedge clk);
        @(negedge clk);
        we  = 1'b0;
        rs1 = 5'd1;
        rs2 = 5'd31;
        check_reads(32'h1234_5678, 32'h5555_FFFF, "STORED_overwritten_x1");

        if (errors == 0)
            $display("ALL REGFILE TESTS PASSED.");
        else
            $display("REGFILE TESTBENCH FAILED with %0d error(s).", errors);

        $finish;
    end

endmodule
