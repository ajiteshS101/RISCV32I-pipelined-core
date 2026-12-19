`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh 
// 
// Create Date: 17.12.2026 10:38:19
// Design Name: 
// Module Name: tb_control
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

module tb_control;

    reg  [6:0] op;
    reg  [2:0] funct3;
    reg        funct7_b5;

    wire       reg_write;
    wire [2:0] imm_src;
    wire       alu_src;
    wire       mem_write;
    wire [1:0] result_src;
    wire       branch;
    wire       jump;
    wire [3:0] alu_ctrl;

    integer errors = 0;

    control_unit dut (
        .op         (op),
        .funct3     (funct3),
        .funct7_b5  (funct7_b5),
        .reg_write  (reg_write),
        .imm_src    (imm_src),
        .alu_src    (alu_src),
        .mem_write  (mem_write),
        .result_src (result_src),
        .branch     (branch),
        .jump       (jump),
        .alu_ctrl   (alu_ctrl)
    );

    task check_ctrl;
        input [6:0] in_op;
        input [2:0] in_f3;
        input       in_f7b5;
        input       exp_rw;
        input [2:0] exp_imm;
        input       exp_asrc;
        input       exp_mw;
        input [1:0] exp_rsrc;
        input       exp_br;
        input       exp_jmp;
        input [3:0] exp_alu;
        input [8*24-1:0] test_name;
        begin
            op        = in_op;
            funct3    = in_f3;
            funct7_b5 = in_f7b5;
            #10;
            if (reg_write  !== exp_rw   ||
                imm_src    !== exp_imm  ||
                alu_src    !== exp_asrc ||
                mem_write  !== exp_mw   ||
                result_src !== exp_rsrc ||
                branch     !== exp_br   ||
                jump       !== exp_jmp  ||
                alu_ctrl   !== exp_alu) begin
                $display("[FAIL] %0s", test_name);
                $display("       got: rw=%b imm=%b asrc=%b mw=%b rsrc=%b br=%b jmp=%b alu=%b",
                         reg_write, imm_src, alu_src, mem_write, result_src, branch, jump, alu_ctrl);
                $display("       exp: rw=%b imm=%b asrc=%b mw=%b rsrc=%b br=%b jmp=%b alu=%b",
                         exp_rw, exp_imm, exp_asrc, exp_mw, exp_rsrc, exp_br, exp_jmp, exp_alu);
                errors = errors + 1;
            end else begin
                $display("[PASS] %0s", test_name);
            end
        end
    endtask

    initial begin
        //         op          f3      f7b5  rw    imm      asrc  mw    rsrc      br    jmp   alu         name
        check_ctrl(`OP_R_TYPE, 3'b000, 1'b0, 1'b1, `IMM_I,  1'b0, 1'b0, `RES_ALU, 1'b0, 1'b0, `ALU_ADD,   "R_ADD");
        check_ctrl(`OP_R_TYPE, 3'b000, 1'b1, 1'b1, `IMM_I,  1'b0, 1'b0, `RES_ALU, 1'b0, 1'b0, `ALU_SUB,   "R_SUB");
        check_ctrl(`OP_R_TYPE, 3'b111, 1'b0, 1'b1, `IMM_I,  1'b0, 1'b0, `RES_ALU, 1'b0, 1'b0, `ALU_AND,   "R_AND");
        check_ctrl(`OP_R_TYPE, 3'b110, 1'b0, 1'b1, `IMM_I,  1'b0, 1'b0, `RES_ALU, 1'b0, 1'b0, `ALU_OR,    "R_OR");
        check_ctrl(`OP_R_TYPE, 3'b010, 1'b0, 1'b1, `IMM_I,  1'b0, 1'b0, `RES_ALU, 1'b0, 1'b0, `ALU_SLT,   "R_SLT");

        // ADDI with positive immediate (f7b5=0) AND negative immediate (f7b5=1)
        check_ctrl(`OP_I_ALU,  3'b000, 1'b0, 1'b1, `IMM_I,  1'b1, 1'b0, `RES_ALU, 1'b0, 1'b0, `ALU_ADD,   "I_ADDI_pos");
        check_ctrl(`OP_I_ALU,  3'b000, 1'b1, 1'b1, `IMM_I,  1'b1, 1'b0, `RES_ALU, 1'b0, 1'b0, `ALU_ADD,   "I_ADDI_neg");

        // Memory & Control-flow instructions
        check_ctrl(`OP_LOAD,   3'b010, 1'b0, 1'b1, `IMM_I,  1'b1, 1'b0, `RES_MEM, 1'b0, 1'b0, `ALU_ADD,   "LOAD_LW");
        check_ctrl(`OP_STORE,  3'b010, 1'b0, 1'b0, `IMM_S,  1'b1, 1'b1, `RES_ALU, 1'b0, 1'b0, `ALU_ADD,   "STORE_SW");
        check_ctrl(`OP_BRANCH, 3'b000, 1'b0, 1'b0, `IMM_B,  1'b0, 1'b0, `RES_ALU, 1'b1, 1'b0, `ALU_SUB,   "BRANCH_BEQ");
        check_ctrl(`OP_JAL,    3'b000, 1'b0, 1'b1, `IMM_J,  1'b0, 1'b0, `RES_PC4, 1'b0, 1'b1, `ALU_ADD,   "JUMP_JAL");

        // Illegal opcode safety test
        check_ctrl(7'b1111111, 3'b111, 1'b1, 1'b0, `IMM_I,  1'b0, 1'b0, `RES_ALU, 1'b0, 1'b0, `ALU_ADD,   "ILLEGAL_OP");

        if (errors == 0)
            $display("ALL CONTROL UNIT TESTS PASSED.");
        else
            $display("CONTROL UNIT TESTBENCH FAILED with %0d error(s).", errors);

        $finish;
    end

endmodule
