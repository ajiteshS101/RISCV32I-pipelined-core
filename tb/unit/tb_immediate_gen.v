`timescale 1ns / 1ps
`include "riscv_defines.vh"
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 15.12.2026 11:11:55
// Design Name: 
// Module Name: tb_immediate_gen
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


module tb_imm_gen;

    reg  [31:0] instr;
    reg  [2:0]  imm_src;
    wire [31:0] imm_ext;

    integer errors = 0;

    imm_gen dut (
        .instr   (instr[31:7]),
        .imm_src (imm_src),
        .imm_ext (imm_ext)
    );

    task check_imm;
        input [31:0] in_instr;
        input [2:0]  in_src;
        input [31:0] exp_imm;
        input [8*24-1:0] test_name;
        begin
            instr   = in_instr;
            imm_src = in_src;
            #10;
            if (imm_ext !== exp_imm) begin
                $display("[FAIL] %0s | instr=%h src=%b | got=%h | exp=%h",
                         test_name, in_instr, in_src, imm_ext, exp_imm);
                errors = errors + 1;
            end 
            else 
                begin
                    $display("[PASS] %0s", test_name);
                end
        end
    endtask

    initial 
        begin
            // I-type: addi x1, x0, imm
            check_imm(32'h0640_0093, `IMM_I, 32'h0000_0064, "I_pos_100");
            check_imm(32'hFFF0_0093, `IMM_I, 32'hFFFF_FFFF, "I_neg_1");
            check_imm(32'h8000_0093, `IMM_I, 32'hFFFF_F800, "I_min_neg2048");
    
            // S-type: sw x2, 40(x1) and sw x0, -4(x0)
            check_imm(32'h0220_A423, `IMM_S, 32'h0000_0028, "S_pos_40");
            check_imm(32'hFE00_2E23, `IMM_S, 32'hFFFF_FFFC, "S_neg_4");
    
            // B-type: beq x0, x0, offset (+12, -8, and bit-11 scramble check +2048)
            check_imm(32'h0000_0663, `IMM_B, 32'h0000_000C, "B_pos_12");
            check_imm(32'hFE00_0CE3, `IMM_B, 32'hFFFF_FFF8, "B_neg_8");
            check_imm(32'h0000_00E3, `IMM_B, 32'h0000_0800, "B_bit11_scramble");
    
            // J-type: jal x1, +20; jal x0, -4; and bit-scramble check (0x000A_5800)
            check_imm(32'h0140_00EF, `IMM_J, 32'h0000_0014, "J_pos_20");
            check_imm(32'hFFDF_F06F, `IMM_J, 32'hFFFF_FFFC, "J_neg_4");
            check_imm(32'h001A_506F, `IMM_J, 32'h000A_5800, "J_scramble_A5800");
    
            // Default safety test
            check_imm(32'hFFFF_FFFF, 3'b111, 32'h0000_0000, "DEFAULT_invalid_src");
    
            if (errors == 0)
                $display("ALL IMM_GEN TESTS PASSED.");
            else
                $display("IMM_GEN TESTBENCH FAILED with %0d error(s).", errors);
    
            $finish;
        end
    
endmodule

