`timescale 1ns / 1ps
`include "riscv_defines.vh"
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 13.12.2026 11:35:05
// Design Name: 
// Module Name: tb_alu
// Project Name: RISCV32I_pipelined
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


module tb_alu;

    reg  [31:0] a;
    reg  [31:0] b;
    reg  [3:0]  alu_ctrl;
    wire [31:0] result;
    wire        zero;

    integer errors = 0;

    alu dut (
        .a        (a),
        .b        (b),
        .alu_ctrl (alu_ctrl),
        .result   (result),
        .zero     (zero)
    );

    task check_alu;
        input [31:0] in_a;
        input [31:0] in_b;
        input [3:0]  in_ctrl;
        input [31:0] exp_res;
        input        exp_zero;
        input [8*24-1:0] test_name;
        begin
            a        = in_a;
            b        = in_b;
            alu_ctrl = in_ctrl;
            #10;
            if (result !== exp_res || zero !== exp_zero) begin
                $display("[FAIL] %0s | a=%h b=%h ctrl=%b | got res=%h zero=%b | exp res=%h zero=%b",
                         test_name, in_a, in_b, in_ctrl, result, zero, exp_res, exp_zero);
                errors = errors + 1;
            end else begin
                $display("[PASS] %0s", test_name);
            end
        end
    endtask

    initial 
        begin
            // ADD tests
            check_alu(32'd15,        32'd27,        `ALU_ADD, 32'd42,        1'b0, "ADD_basic");
            check_alu(32'h7FFF_FFFF, 32'h0000_0001, `ALU_ADD, 32'h8000_0000, 1'b0, "ADD_overflow_wrap");
            check_alu(32'hFFFF_FFFF, 32'h0000_0001, `ALU_ADD, 32'd0,         1'b1, "ADD_zero_flag");
    
            // SUB tests
            check_alu(32'd50,        32'd20,        `ALU_SUB, 32'd30,        1'b0, "SUB_basic");
            check_alu(32'd42,        32'd42,        `ALU_SUB, 32'd0,         1'b1, "SUB_equal_zero");
            check_alu(32'd10,        32'd20,        `ALU_SUB, 32'hFFFF_FFF6, 1'b0, "SUB_negative");
    
            // AND / OR tests
            check_alu(32'hA5A5_F0F0, 32'h0F0F_FF00, `ALU_AND, 32'h0505_F000, 1'b0, "AND_mask");
            check_alu(32'hAAAA_0000, 32'h5555_0000, `ALU_AND, 32'd0,         1'b1, "AND_zero");
            check_alu(32'hA5A5_0000, 32'h0000_5A5A, `ALU_OR,  32'hA5A5_5A5A, 1'b0, "OR_combine");
    
            // SLT tests (signed edge cases)
            check_alu(32'hFFFF_FFFF, 32'd1,         `ALU_SLT, 32'd1,         1'b0, "SLT_neg1_lt_pos1");
            check_alu(32'd1,         32'hFFFF_FFFF, `ALU_SLT, 32'd0,         1'b1, "SLT_pos1_lt_neg1");
            check_alu(32'h8000_0000, 32'h7FFF_FFFF, `ALU_SLT, 32'd1,         1'b0, "SLT_intmin_lt_intmax");
            check_alu(32'd7,         32'd7,         `ALU_SLT, 32'd0,         1'b1, "SLT_equal");
    
            // Default safety test
            check_alu(32'hDEAD_BEEF, 32'h1234_5678, 4'b1111,  32'd0,         1'b1, "DEFAULT_invalid_op");
    
            if (errors == 0)
                $display("ALL ALU TESTS PASSED.");
            else
                $display("ALU TESTBENCH FAILED with %0d error(s).", errors);
    
            $finish;
    end

endmodule