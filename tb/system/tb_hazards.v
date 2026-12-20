`timescale 1ns / 1ps
`include "riscv_defines.vh"
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 20.12.2026 15:26:47
// Design Name: 
// Module Name: tb_hazards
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

module tb_hazards;

    reg         clk;
    reg         rst;

    wire [31:0] pc_F;
    wire [31:0] instr_F;
    wire        mem_write_M;
    wire [31:0] alu_result_M;
    wire [31:0] write_data_M;
    wire [31:0] read_data_M;

    integer errors       = 0;
    integer cycle_count  = 0;
    integer stall_cycles = 0;
    integer flush_cycles = 0;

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

    // Telemetry monitor while out of reset
    always @(posedge clk) begin
        if (!rst) begin
            cycle_count <= cycle_count + 1;
            if (u_core.stall_F) stall_cycles <= stall_cycles + 1;
            if (u_core.flush_D) flush_cycles <= flush_cycles + 1;
        end
    end

    task check_reg;
        input [4:0]  reg_idx;
        input [31:0] exp_val;
        input [8*28-1:0] test_name;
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
        #1;

        // 1. Back-to-back EX-to-EX (MEM forward)
        u_imem.rom[ 0] = 32'h00500093; // PC=  0: addi x1, x0, 5        (x1 = 5)
        u_imem.rom[ 1] = 32'h00308113; // PC=  4: addi x2, x1, 3        (x2 = 8)

        // 2. Simultaneous WB forward (x3) + MEM forward (x4)
        u_imem.rom[ 2] = 32'h00A00193; // PC=  8: addi x3, x0, 10       (x3 = 10)
        u_imem.rom[ 3] = 32'h00100213; // PC= 12: addi x4, x0, 1        (x4 = 1)
        u_imem.rom[ 4] = 32'h004182B3; // PC= 16: add  x5, x3, x4       (x5 = 11)

        // 3. Double-match priority (MEM x6=2 must beat WB x6=1)
        u_imem.rom[ 5] = 32'h00100313; // PC= 20: addi x6, x0, 1        (x6 = 1, older)
        u_imem.rom[ 6] = 32'h00200313; // PC= 24: addi x6, x0, 2        (x6 = 2, newer)
        u_imem.rom[ 7] = 32'h00A30393; // PC= 28: addi x7, x6, 10       (x7 = 12, NOT 11)

        // 4. Store-data forward (x7 -> sw) + Load-use stall (lw x8 -> addi x9)
        u_imem.rom[ 8] = 32'h00702023; // PC= 32: sw   x7, 0(x0)        (dmem[0] = 12)
        u_imem.rom[ 9] = 32'h00002403; // PC= 36: lw   x8, 0(x0)        (x8 = 12)
        u_imem.rom[10] = 32'h00540493; // PC= 40: addi x9, x8, 5        (x9 = 17, 1-cycle stall)

        // 5. Back-to-back store-data forward (addi x10 -> sw x10)
        u_imem.rom[11] = 32'h02A00513; // PC= 44: addi x10, x0, 42      (x10 = 42)
        u_imem.rom[12] = 32'h00A02223; // PC= 48: sw   x10, 4(x0)       (dmem[1] = 42)

        // 6. x0 non-forwarding immunity
        u_imem.rom[13] = 32'h00208033; // PC= 52: add  x0, x1, x2       (must NOT forward 13)
        u_imem.rom[14] = 32'h00700593; // PC= 56: addi x11, x0, 7       (x11 = 7, NOT 20)

        // 7. Load-use stall directly into taken BEQ + 2-stage flush
        u_imem.rom[15] = 32'h00402603; // PC= 60: lw   x12, 4(x0)       (x12 = 42)
        u_imem.rom[16] = 32'h00A60663; // PC= 64: beq  x12, x10, +12    (taken -> PC=76)
        u_imem.rom[17] = 32'h06300693; // PC= 68: addi x13, x0, 99      (POISON 1 - flushed)
        u_imem.rom[18] = 32'h05800713; // PC= 72: addi x14, x0, 88      (POISON 2 - flushed)
        u_imem.rom[19] = 32'h03700793; // PC= 76: addi x15, x0, 55      (x15 = 55)

        // 8. JAL 2-stage flush + link register read at target
        u_imem.rom[20] = 32'h00C0086F; // PC= 80: jal  x16, +12         (x16 = 84, -> PC=92)
        u_imem.rom[21] = 32'h04D00693; // PC= 84: addi x13, x0, 77      (POISON 3 - flushed)
        u_imem.rom[22] = 32'h04200713; // PC= 88: addi x14, x0, 66      (POISON 4 - flushed)
        u_imem.rom[23] = 32'h01080893; // PC= 92: addi x17, x16, 16     (x17 = 100)

        // 9. Backward-branch accumulation loop (sum 4+3+2+1 = 10)
        u_imem.rom[24] = 32'h00400913; // PC= 96: addi x18, x0, 4       (counter = 4)
        u_imem.rom[25] = 32'h00000993; // PC=100: addi x19, x0, 0       (sum = 0)
        u_imem.rom[26] = 32'h012989B3; // PC=104: add  x19, x19, x18    (sum += counter)
        u_imem.rom[27] = 32'hFFF90913; // PC=108: addi x18, x18, -1     (counter--)
        u_imem.rom[28] = 32'h00090463; // PC=112: beq  x18, x0, +8      (exit -> PC=120)
        u_imem.rom[29] = 32'hFF5FF06F; // PC=116: jal  x0, -12          (loop -> PC=104)
        u_imem.rom[30] = 32'h00100A13; // PC=120: addi x20, x0, 1       (done = 1)
        u_imem.rom[31] = 32'h0000006F; // PC=124: jal  x0, 0            (halt)

        repeat (2) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;

        // Wait for halt PC=124 (plus 5 cycles to drain WB), with 200-cycle timeout
        begin : wait_done
            integer t;
            for (t = 0; t < 200; t = t + 1) begin
                @(posedge clk);
                if (u_core.u_regfile.regs[20] === 32'd1) begin
                    repeat (5) @(posedge clk);
                    disable wait_done;
                end
            end
        end

        check_reg(5'd1,  32'd5,   "FWD_EX_x1");
        check_reg(5'd2,  32'd8,   "FWD_EX_to_EX_x2");
        check_reg(5'd5,  32'd11,  "FWD_WB_and_MEM_x5");
        check_reg(5'd6,  32'd2,   "FWD_double_match_x6");
        check_reg(5'd7,  32'd12,  "FWD_MEM_beats_WB_x7");
        check_reg(5'd8,  32'd12,  "LW_x8");
        check_reg(5'd9,  32'd17,  "LOAD_USE_STALL_x9");
        check_reg(5'd10, 32'd42,  "STORE_FWD_src_x10");
        check_reg(5'd11, 32'd7,   "X0_NO_FORWARD_x11");
        check_reg(5'd12, 32'd42,  "LW_before_BEQ_x12");
        check_reg(5'd13, 32'd0,   "FLUSH_poison1_3_x13");
        check_reg(5'd14, 32'd0,   "FLUSH_poison2_4_x14");
        check_reg(5'd15, 32'd55,  "BEQ_target_x15");
        check_reg(5'd16, 32'd84,  "JAL_link_x16");
        check_reg(5'd17, 32'd100, "JAL_WB_bypass_x17");
        check_reg(5'd18, 32'd0,   "LOOP_counter_x18");
        check_reg(5'd19, 32'd10,  "LOOP_sum_4_3_2_1_x19");
        check_reg(5'd20, 32'd1,   "LOOP_done_flag_x20");

        if (u_dmem.ram[0] !== 32'd12 || u_dmem.ram[1] !== 32'd42) begin
            $display("[FAIL] DMEM_store_fwd | ram[0]=%0d (exp 12) ram[1]=%0d (exp 42)",
                     u_dmem.ram[0], u_dmem.ram[1]);
            errors = errors + 1;
        end else begin
            $display("[PASS] DMEM_store_fwd | ram[0]=12 ram[1]=42");
        end

        if (stall_cycles < 2 || flush_cycles < 6) begin
            $display("[FAIL] TELEMETRY | stalls=%0d (exp >=2) flushes=%0d (exp >=6)",
                     stall_cycles, flush_cycles);
            errors = errors + 1;
        end else begin
            $display("[PASS] TELEMETRY | total_cycles=%0d stalls=%0d flushes=%0d",
                     cycle_count, stall_cycles, flush_cycles);
        end

        if (errors == 0)
            $display("ALL PHASE 3 HAZARD & FORWARDING TESTS PASSED.");
        else
            $display("PHASE 3 HAZARD TESTBENCH FAILED with %0d error(s).", errors);

        $finish;
    end

endmodule
