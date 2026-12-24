`timescale 1ns / 1ps
`include "riscv_defines.vh"
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 23.12.2026 11:52:38
// Design Name: 
// Module Name: tb_rv32i_full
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


module tb_rv32i_full;

    reg         clk;
    reg         rst;

    wire [31:0] pc_F;
    wire [31:0] instr_F;
    wire        mem_write_M;
    wire [3:0]  mem_byte_en_M;
    wire [31:0] alu_result_M;
    wire [31:0] write_data_M;
    wire [31:0] read_data_M;

    integer errors = 0;

    rv32i_core u_core (
        .clk           (clk),
        .rst           (rst),
        .pc_F          (pc_F),
        .instr_F       (instr_F),
        .mem_write_M   (mem_write_M),
        .mem_byte_en_M (mem_byte_en_M),
        .alu_result_M  (alu_result_M),
        .write_data_M  (write_data_M),
        .read_data_M   (read_data_M)
    );

    imem #(.DEPTH(256)) u_imem (
        .addr (pc_F),
        .rd   (instr_F)
    );

    dmem #(.DEPTH(256)) u_dmem (
        .clk     (clk),
        .we      (mem_write_M),
        .byte_en (mem_byte_en_M),
        .addr    (alu_result_M),
        .wd      (write_data_M),
        .rd      (read_data_M)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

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

        // 1. LUI & AUIPC
        u_imem.rom[ 0] = 32'h123450B7; // lui   x1, 0x12345        -> 0x12345000
        u_imem.rom[ 1] = 32'h67808093; // addi  x1, x1, 0x678      -> 0x12345678
        u_imem.rom[ 2] = 32'h00001117; // auipc x2, 1              -> 0x00001008

        // 2. I-Type ALU (SLTI, SLTIU, XORI, ORI, ANDI, SLLI, SRLI, SRAI)
        u_imem.rom[ 3] = 32'hFFB00193; // addi  x3, x0, -5         -> 0xFFFFFFFB
        u_imem.rom[ 4] = 32'hFFF1A213; // slti  x4, x3, -1         -> 1
        u_imem.rom[ 5] = 32'h00A1B293; // sltiu x5, x3, 10         -> 0
        u_imem.rom[ 6] = 32'hFFF1B313; // sltiu x6, x3, -1         -> 1
        u_imem.rom[ 7] = 32'h0FF1C393; // xori  x7, x3, 0xFF       -> 0xFFFFFF04
        u_imem.rom[ 8] = 32'h00F3E393; // ori   x7, x7, 0x0F       -> 0xFFFFFF0F
        u_imem.rom[ 9] = 32'h0FF3F413; // andi  x8, x7, 0xFF       -> 0x0000000F
        u_imem.rom[10] = 32'h00441493; // slli  x9, x8, 4          -> 0x000000F0
        u_imem.rom[11] = 32'h0021D513; // srli  x10, x3, 2         -> 0x3FFFFFFE
        u_imem.rom[12] = 32'h4021D593; // srai  x11, x3, 2         -> 0xFFFFFFFE

        // 3. R-Type ALU (SLL, SRL, SRA, XOR, SLTU)
        u_imem.rom[13] = 32'h00400613; // addi  x12, x0, 4
        u_imem.rom[14] = 32'h00C416B3; // sll   x13, x8, x12       -> 0x000000F0
        u_imem.rom[15] = 32'h00C1D733; // srl   x14, x3, x12       -> 0x0FFFFFFF
        u_imem.rom[16] = 32'h40C1D7B3; // sra   x15, x3, x12       -> 0xFFFFFFFF
        u_imem.rom[17] = 32'h00944833; // xor   x16, x8, x9        -> 0x000000FF
        u_imem.rom[18] = 32'h003438B3; // sltu  x17, x8, x3        -> 1

        // 4. Sub-word Stores (SW, SB, SH) & Loads (LB, LBU, LH, LHU)
        u_imem.rom[19] = 32'h00102023; // sw    x1, 0(x0)          -> mem[0]=0x12345678
        u_imem.rom[20] = 32'h0AB00913; // addi  x18, x0, 0xAB
        u_imem.rom[21] = 32'h012000A3; // sb    x18, 1(x0)         -> mem[0]=0x1234AB78
        u_imem.rom[22] = 32'h000089B7; // lui   x19, 8             -> 0x00008000
        u_imem.rom[23] = 32'h00198993; // addi  x19, x19, 1        -> 0x00008001
        u_imem.rom[24] = 32'h01301123; // sh    x19, 2(x0)         -> mem[0]=0x8001AB78
        u_imem.rom[25] = 32'h00100A03; // lb    x20, 1(x0)         -> 0xFFFFFFAB
        u_imem.rom[26] = 32'h00104A83; // lbu   x21, 1(x0)         -> 0x000000AB
        u_imem.rom[27] = 32'h00201B03; // lh    x22, 2(x0)         -> 0xFFFF8001
        u_imem.rom[28] = 32'h00205B83; // lhu   x23, 2(x0)         -> 0x00008001

        // 5. All Remaining Branches (BNE, BLT, BGE, BLTU, BGEU + not-taken)
        u_imem.rom[29] = 32'h00000C13; // addi  x24, x0, 0
        u_imem.rom[30] = 32'h00819463; // bne   x3, x8, +8         (taken)
        u_imem.rom[31] = 32'h001C6C13; // ori   x24, x24, 1        (flushed)
        u_imem.rom[32] = 32'h0081C463; // blt   x3, x8, +8         (taken)
        u_imem.rom[33] = 32'h002C6C13; // ori   x24, x24, 2        (flushed)
        u_imem.rom[34] = 32'h00345463; // bge   x8, x3, +8         (taken)
        u_imem.rom[35] = 32'h004C6C13; // ori   x24, x24, 4        (flushed)
        u_imem.rom[36] = 32'h00346463; // bltu  x8, x3, +8         (taken)
        u_imem.rom[37] = 32'h008C6C13; // ori   x24, x24, 8        (flushed)
        u_imem.rom[38] = 32'h0081F463; // bgeu  x3, x8, +8         (taken)
        u_imem.rom[39] = 32'h010C6C13; // ori   x24, x24, 16       (flushed)
        u_imem.rom[40] = 32'h0081E463; // bltu  x3, x8, +8         (NOT taken)
        u_imem.rom[41] = 32'h020C6C13; // ori   x24, x24, 32       (executed -> 0x20)

        // 6. JALR with odd target (must clear LSB -> PC=180)
        u_imem.rom[42] = 32'h0B500C93; // addi  x25, x0, 181
        u_imem.rom[43] = 32'h000C8D67; // jalr  x26, x25, 0        (x26=176, -> PC=180)
        u_imem.rom[44] = 32'h040C6C13; // ori   x24, x24, 64       (flushed)

        // 7. Hardware CSR Performance Counters + Back-to-Back CSR Forwarding
        u_imem.rom[45] = 32'hB0002DF3; // csrrs x27, mcycle, x0
        u_imem.rom[46] = 32'hB0202E73; // csrrs x28, minstret, x0
        u_imem.rom[47] = 32'hFC102EF3; // csrrs x29, mbrmisp, x0   (exact = 6)
        u_imem.rom[48] = 32'h00AE8F13; // addi  x30, x29, 10       (exact = 16)
        u_imem.rom[49] = 32'h00100F93; // addi  x31, x0, 1         (done)
        u_imem.rom[50] = 32'h0000006F; // jal   x0, 0              (halt)

        repeat (2) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;

        begin : wait_done
            integer t;
            for (t = 0; t < 200; t = t + 1) begin
                @(posedge clk);
                if (u_core.u_regfile.regs[31] === 32'd1) begin
                    repeat (5) @(posedge clk);
                    disable wait_done;
                end
            end
        end

        check_reg(5'd1,  32'h1234_5678, "LUI_plus_ADDI");
        check_reg(5'd2,  32'h0000_1008, "AUIPC");
        check_reg(5'd4,  32'h0000_0001, "SLTI_signed");
        check_reg(5'd5,  32'h0000_0000, "SLTIU_false");
        check_reg(5'd6,  32'h0000_0001, "SLTIU_true");
        check_reg(5'd7,  32'hFFFF_FF0F, "XORI_and_ORI");
        check_reg(5'd8,  32'h0000_000F, "ANDI");
        check_reg(5'd9,  32'h0000_00F0, "SLLI");
        check_reg(5'd10, 32'h3FFF_FFFE, "SRLI_logical");
        check_reg(5'd11, 32'hFFFF_FFFE, "SRAI_arith");
        check_reg(5'd13, 32'h0000_00F0, "SLL");
        check_reg(5'd14, 32'h0FFF_FFFF, "SRL_logical");
        check_reg(5'd15, 32'hFFFF_FFFF, "SRA_arith");
        check_reg(5'd16, 32'h0000_00FF, "XOR");
        check_reg(5'd17, 32'h0000_0001, "SLTU");
        check_reg(5'd20, 32'hFFFF_FFAB, "LB_sign_ext");
        check_reg(5'd21, 32'h0000_00AB, "LBU_zero_ext");
        check_reg(5'd22, 32'hFFFF_8001, "LH_sign_ext");
        check_reg(5'd23, 32'h0000_8001, "LHU_zero_ext");
        check_reg(5'd24, 32'h0000_0020, "ALL_6_BRANCHES_mask");
        check_reg(5'd26, 32'h0000_00B0, "JALR_link_addr");
        check_reg(5'd29, 32'h0000_0006, "CSR_mbrmisp_exact6");
        check_reg(5'd30, 32'h0000_0010, "CSR_EX_forward_16");

        if (u_dmem.ram[0] !== 32'h8001_AB78) begin
            $display("[FAIL] DMEM_SB_SH_SW | ram[0] = %h (exp 8001AB78)", u_dmem.ram[0]);
            errors = errors + 1;
        end else begin
            $display("[PASS] DMEM_SB_SH_SW | ram[0] = 8001AB78");
        end

        if (u_core.u_regfile.regs[27] > u_core.u_regfile.regs[28] &&
            u_core.u_regfile.regs[28] >= 32'd35) begin
            $display("[PASS] CSR_COUNTERS | mcycle=%0d minstret=%0d mbrmisp=%0d",
                     u_core.u_regfile.regs[27],
                     u_core.u_regfile.regs[28],
                     u_core.u_regfile.regs[29]);
        end else begin
            $display("[FAIL] CSR_COUNTERS | mcycle=%0d minstret=%0d",
                     u_core.u_regfile.regs[27], u_core.u_regfile.regs[28]);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("ALL PHASE 4A FULL RV32I + CSR TESTS PASSED.");
        else
            $display("PHASE 4A TESTBENCH FAILED with %0d error(s).", errors);

        $finish;
    end

endmodule
