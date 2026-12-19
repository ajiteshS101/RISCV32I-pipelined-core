`timescale 1ns / 1ps
`include "riscv_defines.vh"

//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 19.12.2026 12:41:58
// Design Name: 
// Module Name: tb_pipeline_nop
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

module tb_pipeline_nop;

    reg         clk;
    reg         rst;

    wire [31:0] pc_F;
    wire [31:0] instr_F;
    wire        mem_write_M;
    wire [31:0] alu_result_M;
    wire [31:0] write_data_M;
    wire [31:0] read_data_M;

    integer errors = 0;

    rv32i_core u_core (
        .clk          (clk),
        .rst          (rst),
        .pc_F         (pc_F),
        .instr_F      (instr_F),
        .mem_write_M  (mem_write_M),
        .alu_result_M (alu_result_M),
        .write_data_M (write_data_M),
        .read_data_M  (read_data_M)
    );

    imem #(.DEPTH(256)) u_imem (
        .addr (pc_F),
        .rd   (instr_F)
    );

    dmem #(.DEPTH(256)) u_dmem (
        .clk  (clk),
        .we   (mem_write_M),
        .addr (alu_result_M),
        .wd   (write_data_M),
        .rd   (read_data_M)
    );

    // 100 MHz clock (10 ns period)
    initial clk = 1'b0;
    always #5 clk = ~clk;

    task check_reg;
        input [4:0]  reg_idx;
        input [31:0] exp_val;
        input [8*24-1:0] test_name;
        begin
            if (u_core.u_regfile.regs[reg_idx] !== exp_val) begin
                $display("[FAIL] %0s | x%0d = %h (exp %h)",
                         test_name, reg_idx, u_core.u_regfile.regs[reg_idx], exp_val);
                errors = errors + 1;
            end else begin
                $display("[PASS] %0s | x%0d = %h", test_name, reg_idx, exp_val);
            end
        end
    endtask

    initial begin
        rst = 1'b1;

        // Wait #1 so imem/dmem/regfile initial blocks finish before loading program
        #1;
        u_imem.rom[ 0] = 32'h00500093; // PC=  0: addi x1, x0, 5        (x1 = 5)
        u_imem.rom[ 1] = 32'h00C00113; // PC=  4: addi x2, x0, 12       (x2 = 12)
        u_imem.rom[ 2] = 32'hFFD00193; // PC=  8: addi x3, x0, -3       (x3 = 0xFFFF_FFFD)
        u_imem.rom[ 3] = 32'h00000013; // PC= 12: nop
        u_imem.rom[ 4] = 32'h00208233; // PC= 16: add  x4, x1, x2       (x4 = 17, tests WB->ID bypass on x2)
        u_imem.rom[ 5] = 32'h401102B3; // PC= 20: sub  x5, x2, x1       (x5 = 7)
        u_imem.rom[ 6] = 32'h0020F333; // PC= 24: and  x6, x1, x2       (x6 = 4)
        u_imem.rom[ 7] = 32'h0020E3B3; // PC= 28: or   x7, x1, x2       (x7 = 13)
        u_imem.rom[ 8] = 32'h0011A433; // PC= 32: slt  x8, x3, x1       (x8 = 1, signed -3 < 5)
        u_imem.rom[ 9] = 32'h00402823; // PC= 36: sw   x4, 16(x0)       (dmem[4] = 17)
        u_imem.rom[10] = 32'h00000013; // PC= 40: nop
        u_imem.rom[11] = 32'h00000013; // PC= 44: nop
        u_imem.rom[12] = 32'h01002483; // PC= 48: lw   x9, 16(x0)       (x9 = 17)
        u_imem.rom[13] = 32'h00000013; // PC= 52: nop
        u_imem.rom[14] = 32'h00000013; // PC= 56: nop
        u_imem.rom[15] = 32'h00448863; // PC= 60: beq  x9, x4, +16      (taken -> PC=76, WB->ID bypass on x9)
        u_imem.rom[16] = 32'h00000013; // PC= 64: nop                   (delay slot 1)
        u_imem.rom[17] = 32'h00000013; // PC= 68: nop                   (delay slot 2)
        u_imem.rom[18] = 32'h06300513; // PC= 72: addi x10, x0, 99      (SKIPPED if beq works)
        u_imem.rom[19] = 32'h02A00513; // PC= 76: addi x10, x0, 42      (x10 = 42)
        u_imem.rom[20] = 32'h010005EF; // PC= 80: jal  x11, +16         (x11 = 84, jump -> PC=96)
        u_imem.rom[21] = 32'h00000013; // PC= 84: nop                   (delay slot 1)
        u_imem.rom[22] = 32'h00000013; // PC= 88: nop                   (delay slot 2)
        u_imem.rom[23] = 32'h05800613; // PC= 92: addi x12, x0, 88      (SKIPPED if jal works)
        u_imem.rom[24] = 32'h04D00613; // PC= 96: addi x12, x0, 77      (x12 = 77)

        // Hold reset for 2 rising edges, then release
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;

        // Run enough cycles for all instructions to retire through WB
        repeat (40) @(posedge clk);

        check_reg(5'd1,  32'd5,         "ADDI_x1_pos");
        check_reg(5'd2,  32'd12,        "ADDI_x2_pos");
        check_reg(5'd3,  32'hFFFF_FFFD, "ADDI_x3_neg3");
        check_reg(5'd4,  32'd17,        "ADD_x4_17");
        check_reg(5'd5,  32'd7,         "SUB_x5_7");
        check_reg(5'd6,  32'd4,         "AND_x6_4");
        check_reg(5'd7,  32'd13,        "OR_x7_13");
        check_reg(5'd8,  32'd1,         "SLT_x8_signed");
        check_reg(5'd9,  32'd17,        "LW_x9_17");
        check_reg(5'd10, 32'd42,        "BEQ_taken_x10");
        check_reg(5'd11, 32'd84,        "JAL_link_x11");
        check_reg(5'd12, 32'd77,        "JAL_target_x12");

        if (u_dmem.ram[4] !== 32'd17) begin
            $display("[FAIL] SW_dmem4 | ram[4] = %h (exp 00000011)", u_dmem.ram[4]);
            errors = errors + 1;
        end else begin
            $display("[PASS] SW_dmem4 | ram[4] = 00000011");
        end

        if (errors == 0)
            $display("ALL PHASE 2 PIPELINE (NOP-PADDED) TESTS PASSED.");
        else
            $display("PHASE 2 PIPELINE TESTBENCH FAILED with %0d error(s).", errors);

        $finish;
    end

endmodule
