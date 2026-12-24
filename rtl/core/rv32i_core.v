`timescale 1ns / 1ps
`default_nettype none
`include "riscv_defines.vh"
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 19.12.2026 10:01:09
// Design Name: 
// Module Name: rv32i_core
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

module rv32i_core #(
    parameter LOW_POWER_EN = 0
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        bpu_en,
    
    // Instruction Memory Interface
    output reg  [31:0] pc_F,
    input  wire [31:0] instr_F,

    // Data Memory Interface
    output wire        mem_read_M,
    output reg         mem_write_M,
    output reg  [31:0] alu_result_M,
    output reg  [31:0] write_data_M,
    output reg  [3:0]  mem_byte_en_M,
    input  wire [31:0] read_data_M,
    input  wire        mem_stall
);

    // =========================================================================
    // Internal Inter-Stage Wires & Pipeline Registers
    // =========================================================================
    // Hazard Unit signals
    wire [1:0]  forward_a_E;
    wire [1:0]  forward_b_E;
    wire        stall_F;
    wire        stall_D;
    wire        stall_E;
    wire        stall_M;
    wire        stall_W;
    wire        flush_D;
    wire        flush_E;
    
    // IF stage
    wire [31:0] pc_plus4_F;
    wire        pred_taken_F;
    wire [31:0] pred_target_F;
    wire [31:0] pc_next_F;

    // IF/ID pipeline registers
    reg         valid_D;
    reg  [31:0] instr_D;
    reg  [31:0] pc_D;
    reg  [31:0] pc_plus4_D;
    reg         pred_taken_D;
    reg  [31:0] pred_target_D;

    // ID stage wires
    wire [4:0]  rs1_D;
    wire [4:0]  rs2_D;
    wire [4:0]  rd_D;
    wire        reg_write_D;
    wire [2:0]  imm_src_D;
    wire        alu_src_D;
    wire        mem_write_D;
    wire [1:0]  result_src_D;
    wire        branch_D;
    wire        jump_D;
    wire [3:0]  alu_ctrl_D;
    wire [31:0] imm_ext_D;
    wire [31:0] rd1_D;
    wire [31:0] rd2_D;
    wire        jalr_D;
    wire        csr_read_D;
    wire        alu_src_a_D;
    wire [2:0]  funct3_D;

    // ID/EX pipeline registers
    reg         reg_write_E;
    reg  [1:0]  result_src_E;
    reg         mem_write_E;
    reg         jump_E;
    reg         branch_E;
    reg  [3:0]  alu_ctrl_E;
    reg         alu_src_E;
    reg  [31:0] rd1_E;
    reg  [31:0] rd2_E;
    reg  [31:0] pc_E;
    reg  [4:0]  rd_E;
    reg  [31:0] imm_ext_E;
    reg  [31:0] pc_plus4_E;
    reg  [4:0]  rs1_E;
    reg  [4:0]  rs2_E;
    reg         valid_E;
    reg         jalr_E;
    reg         csr_read_E;
    reg  [2:0]  funct3_E;
    reg         alu_src_a_E;
    reg         pred_taken_E;
    reg  [31:0] pred_target_E;

    // EX stage wires
    reg  [31:0] src_a_E;
    wire [31:0] alu_a_E;
    wire [31:0] src_b_E;
    wire        alu_active_E;
    wire [31:0] alu_in_a_E;
    wire [31:0] alu_in_b_E;
    wire [31:0] alu_result_E;
    wire        zero_E;
    wire [31:0] csr_rdata_E;
    wire [31:0] ex_result_E;
    reg         branch_cond_E;
    wire [31:0] pc_target_E;
    wire        actual_taken_E;
    wire        dir_misp_E;
    wire        target_misp_E;
    wire        mispredict_E;
    wire [31:0] redirect_pc_E;
    wire        bpu_update_en_E;
    reg  [31:0] write_data_E;
    reg  [3:0]  mem_byte_en_E;
    reg  [31:0] store_data_E;

    // EX/MEM pipeline registers (mem_write_M, alu_result_M, write_data_M, mem_byte_en_M are outputs)
    reg         valid_M;
    reg         reg_write_M;
    reg  [1:0]  result_src_M;
    reg  [2:0]  funct3_M;
    reg  [4:0]  rd_M;
    reg  [31:0] pc_plus4_M;

    // MEM stage wires
    reg  [7:0]  sel_byte_M;
    reg  [15:0] sel_half_M;
    reg  [31:0] load_data_M;

    // MEM/WB pipeline registers
    reg         valid_W;
    reg         reg_write_W;
    reg  [1:0]  result_src_W;
    reg  [31:0] alu_result_W;
    reg  [31:0] read_data_W;
    reg  [4:0]  rd_W;
    reg  [31:0] pc_plus4_W;

    // WB stage writeback result
    reg  [31:0] result_W;

    assign mem_read_M = valid_M && (result_src_M == `RES_MEM);

    // =========================================================================
    // Dynamic Branch Predictor Unit (64-Entry 2-Bit BHT + BTB)
    // =========================================================================
    bpu #(.ENTRIES(64)) u_bpu (
        .clk             (clk),
        .rst             (rst),
        .bpu_en          (bpu_en),
        .pc_F            (pc_F),
        .pred_taken_F    (pred_taken_F),
        .pred_target_F   (pred_target_F),
        .update_en_E     (bpu_update_en_E),
        .pc_E            (pc_E),
        .actual_taken_E  (actual_taken_E),
        .actual_target_E (pc_target_E)
    );

    // =========================================================================
    // Hazard & Forwarding Unit
    // =========================================================================
    hazard_unit u_hazard (
        .rs1_D         (rs1_D),
        .rs2_D         (rs2_D),
        .rs1_E         (rs1_E),
        .rs2_E         (rs2_E),
        .rd_E          (rd_E),
        .rd_M          (rd_M),
        .rd_W          (rd_W),
        .reg_write_M   (reg_write_M),
        .reg_write_W   (reg_write_W),
        .result_src_E0 (result_src_E == `RES_MEM),
        .mispredict_E  (mispredict_E),
        .mem_stall     (mem_stall),
        .forward_a_E   (forward_a_E),
        .forward_b_E   (forward_b_E),
        .stall_F       (stall_F),
        .stall_D       (stall_D),
        .stall_E       (stall_E),
        .stall_M       (stall_M),
        .stall_W       (stall_W),
        .flush_D       (flush_D),
        .flush_E       (flush_E)
    );

    // =========================================================================
    // Hardware Performance Counter CSR Unit
    // =========================================================================
    csr_unit u_csr (
        .clk         (clk),
        .rst         (rst),
        .instret_inc (valid_W && !mem_stall),
        .stall_inc   (stall_F),
        .brmisp_inc  (mispredict_E && !mem_stall),
        .csr_addr    (imm_ext_E[11:0]),
        .csr_rdata   (csr_rdata_E)
    );
    
    // =========================================================================
    // 1. IF STAGE (Instruction Fetch)
    // =========================================================================
    assign pc_plus4_F = pc_F + 32'd4;
    assign pc_next_F  = mispredict_E ? redirect_pc_E
                                     : (pred_taken_F ? pred_target_F : pc_plus4_F);

    always @(posedge clk) 
        begin
            if (rst)
                pc_F <= 32'd0;
            else if (mispredict_E && !mem_stall)
                pc_F <= redirect_pc_E;
            else if (!stall_F)
                pc_F <= pc_next_F;
        end

    // =========================================================================
    // IF/ID Pipeline Register
    // =========================================================================
    always @(posedge clk) 
        begin
            if (rst || flush_D) 
                begin
                    valid_D       <= 1'b0;
                    instr_D       <= `INSTR_NOP;
                    pc_D          <= 32'd0;
                    pc_plus4_D    <= 32'd0;
                    pred_taken_D  <= 1'b0;
                    pred_target_D <= 32'd0;
                end 
            else if (!stall_D)
                begin
                    valid_D       <= 1'b1;
                    instr_D       <= instr_F;
                    pc_D          <= pc_F;
                    pc_plus4_D    <= pc_plus4_F;
                    pred_taken_D  <= pred_taken_F;
                    pred_target_D <= pred_target_F;
                end
        end

    // =========================================================================
    // 2. ID STAGE (Instruction Decode & Register Read)
    // =========================================================================
    assign rs1_D    = instr_D[19:15];
    assign rs2_D    = instr_D[24:20];
    assign rd_D     = instr_D[11:7];
    assign funct3_D = instr_D[14:12];

    control_unit u_ctrl (
        .op         (instr_D[6:0]),
        .funct3     (funct3_D),
        .funct7_b5  (instr_D[30]),
        .reg_write  (reg_write_D),
        .imm_src    (imm_src_D),
        .alu_src_a  (alu_src_a_D),
        .alu_src    (alu_src_D),
        .mem_write  (mem_write_D),
        .result_src (result_src_D),
        .branch     (branch_D),
        .jump       (jump_D),
        .jalr       (jalr_D),
        .csr_read   (csr_read_D),
        .alu_ctrl   (alu_ctrl_D)
    );

    imm_gen u_imm_gen (
        .instr   (instr_D[31:7]),
        .imm_src (imm_src_D),
        .imm_ext (imm_ext_D)
    );

    regfile u_regfile (
        .clk (clk),
        .we  (reg_write_W && !mem_stall),
        .rs1 (rs1_D),
        .rs2 (rs2_D),
        .rd  (rd_W),
        .wd  (result_W),
        .rd1 (rd1_D),
        .rd2 (rd2_D)
    );

    // =========================================================================
    // ID/EX Pipeline Register
    // =========================================================================
    always @(posedge clk) 
        begin
            if (rst || flush_E)
                begin
                    valid_E       <= 1'b0;
                    reg_write_E   <= 1'b0;
                    result_src_E  <= `RES_ALU;
                    mem_write_E   <= 1'b0;
                    jump_E        <= 1'b0;
                    jalr_E        <= 1'b0;
                    branch_E      <= 1'b0;
                    csr_read_E    <= 1'b0;
                    funct3_E      <= 3'd0;
                    alu_ctrl_E    <= `ALU_ADD;
                    alu_src_a_E   <= 1'b0;
                    alu_src_E     <= 1'b0;
                    rd1_E         <= 32'd0;
                    rd2_E         <= 32'd0;
                    rs1_E         <= 5'd0;
                    rs2_E         <= 5'd0;
                    pc_E          <= 32'd0;
                    rd_E          <= 5'd0;
                    imm_ext_E     <= 32'd0;
                    pc_plus4_E    <= 32'd0;
                    pred_taken_E  <= 1'b0;
                    pred_target_E <= 32'd0;
                end 
            else if (!stall_E)
                begin
                    valid_E       <= valid_D;
                    reg_write_E   <= reg_write_D;
                    result_src_E  <= result_src_D;
                    mem_write_E   <= mem_write_D;
                    jump_E        <= jump_D;
                    jalr_E        <= jalr_D;
                    branch_E      <= branch_D;
                    csr_read_E    <= csr_read_D;
                    funct3_E      <= funct3_D;
                    alu_ctrl_E    <= alu_ctrl_D;
                    alu_src_a_E   <= alu_src_a_D;
                    alu_src_E     <= alu_src_D;
                    rd1_E         <= rd1_D;
                    rd2_E         <= rd2_D;
                    pc_E          <= pc_D;
                    rd_E          <= rd_D;
                    rs1_E         <= rs1_D;
                    rs2_E         <= rs2_D;
                    imm_ext_E     <= imm_ext_D;
                    pc_plus4_E    <= pc_plus4_D;
                    pred_taken_E  <= pred_taken_D;
                    pred_target_E <= pred_target_D;
                end
        end

    // =========================================================================
    // 3. EX STAGE (Execute & Branch/Jump Resolution)
    // =========================================================================
    always @(*) 
        begin
            case (forward_a_E)
                2'b00:   src_a_E = rd1_E;
                2'b01:   src_a_E = result_W;
                2'b10:   src_a_E = alu_result_M;
                default: src_a_E = rd1_E;
            endcase
        end

    always @(*) 
        begin
            case (forward_b_E)
                2'b00:   write_data_E = rd2_E;
                2'b01:   write_data_E = result_W;
                2'b10:   write_data_E = alu_result_M;
                default: write_data_E = rd2_E;
            endcase
        end

    assign alu_a_E      = alu_src_a_E ? pc_E      : src_a_E;
    assign src_b_E      = alu_src_E   ? imm_ext_E : write_data_E;
    assign alu_active_E = valid_E && !csr_read_E && !branch_E && !(jump_E && !jalr_E) && !stall_E;
    assign alu_in_a_E   = LOW_POWER_EN ? (alu_active_E ? alu_a_E : 32'd0) : alu_a_E;
    assign alu_in_b_E   = LOW_POWER_EN ? (alu_active_E ? src_b_E : 32'd0) : src_b_E;

    alu u_alu (
        .a        (alu_in_a_E),
        .b        (alu_in_b_E),
        .alu_ctrl (alu_ctrl_E),
        .result   (alu_result_E),
        .zero     (zero_E)
    );

    assign ex_result_E = csr_read_E ? csr_rdata_E : alu_result_E;

    always @(*)
        begin
            branch_cond_E = 1'b0;
            case (funct3_E)
                3'b000:  branch_cond_E = (src_a_E == write_data_E);
                3'b001:  branch_cond_E = (src_a_E != write_data_E);
                3'b100:  branch_cond_E = ($signed(src_a_E) <  $signed(write_data_E));
                3'b101:  branch_cond_E = ($signed(src_a_E) >= $signed(write_data_E));
                3'b110:  branch_cond_E = (src_a_E <  write_data_E);
                3'b111:  branch_cond_E = (src_a_E >= write_data_E);
                default: branch_cond_E = 1'b0;
            endcase
        end

    assign pc_target_E     = jalr_E ? ((src_a_E + imm_ext_E) & 32'hFFFF_FFFE)
                                    : (pc_E + imm_ext_E);
    assign actual_taken_E  = (branch_E & branch_cond_E) | jump_E;
    assign dir_misp_E      = (pred_taken_E != actual_taken_E);
    assign target_misp_E   = pred_taken_E && actual_taken_E && (pred_target_E != pc_target_E);
    assign mispredict_E    = valid_E && (dir_misp_E || target_misp_E);
    assign redirect_pc_E   = actual_taken_E ? pc_target_E : pc_plus4_E;
    assign bpu_update_en_E = valid_E && (branch_E || jump_E) && !stall_E;

    always @(*)
        begin
            mem_byte_en_E = 4'b1111;
            store_data_E  = write_data_E;
            case (funct3_E)
                3'b000:
                    begin
                        mem_byte_en_E = 4'b0001 << alu_result_E[1:0];
                        store_data_E  = {4{write_data_E[7:0]}};
                    end
                3'b001:
                    begin
                        mem_byte_en_E = alu_result_E[1] ? 4'b1100 : 4'b0011;
                        store_data_E  = {2{write_data_E[15:0]}};
                    end
                default:
                    begin
                        mem_byte_en_E = 4'b1111;
                        store_data_E  = write_data_E;
                    end
            endcase
        end

    // =========================================================================
    // EX/MEM Pipeline Register
    // =========================================================================
    always @(posedge clk) 
        begin
            if (rst) 
                begin
                    valid_M       <= 1'b0;
                    reg_write_M   <= 1'b0;
                    result_src_M  <= `RES_ALU;
                    mem_write_M   <= 1'b0;
                    mem_byte_en_M <= 4'b0000;
                    funct3_M      <= 3'd0;
                    alu_result_M  <= 32'd0;
                    write_data_M  <= 32'd0;
                    rd_M          <= 5'd0;
                    pc_plus4_M    <= 32'd0;
                end 
            else if (!stall_M)
                begin
                    valid_M       <= valid_E;
                    reg_write_M   <= reg_write_E;
                    result_src_M  <= result_src_E;
                    mem_write_M   <= mem_write_E;
                    mem_byte_en_M <= mem_byte_en_E;
                    funct3_M      <= funct3_E;
                    alu_result_M  <= ex_result_E;
                    write_data_M  <= store_data_E;
                    rd_M          <= rd_E;
                    pc_plus4_M    <= pc_plus4_E;
                end
        end

    // =========================================================================
    // 4. MEM STAGE (Sub-Word Load Alignment: LB / LBU / LH / LHU / LW)
    // =========================================================================
    always @(*)
        begin
            case (alu_result_M[1:0])
                2'b00:   sel_byte_M = read_data_M[7:0];
                2'b01:   sel_byte_M = read_data_M[15:8];
                2'b10:   sel_byte_M = read_data_M[23:16];
                default: sel_byte_M = read_data_M[31:24];
            endcase
        end

    always @(*)
        begin
            sel_half_M = alu_result_M[1] ? read_data_M[31:16] : read_data_M[15:0];
        end

    always @(*)
        begin
            case (funct3_M)
                3'b000:  load_data_M = {{24{sel_byte_M[7]}}, sel_byte_M};
                3'b001:  load_data_M = {{16{sel_half_M[15]}}, sel_half_M};
                3'b010:  load_data_M = read_data_M;
                3'b100:  load_data_M = {24'd0, sel_byte_M};
                3'b101:  load_data_M = {16'd0, sel_half_M};
                default: load_data_M = read_data_M;
            endcase
        end

    // =========================================================================
    // MEM/WB Pipeline Register
    // =========================================================================
    always @(posedge clk) 
    begin
        if (rst) 
            begin
                valid_W      <= 1'b0;
                reg_write_W  <= 1'b0;
                result_src_W <= `RES_ALU;
                alu_result_W <= 32'd0;
                read_data_W  <= 32'd0;
                rd_W         <= 5'd0;
                pc_plus4_W   <= 32'd0;
            end 
        else if (!stall_W)
            begin
                valid_W      <= valid_M;
                reg_write_W  <= reg_write_M;
                result_src_W <= result_src_M;
                alu_result_W <= alu_result_M;
                read_data_W  <= load_data_M;
                rd_W         <= rd_M;
                pc_plus4_W   <= pc_plus4_M;
            end
    end

    // =========================================================================
    // 5. WB STAGE (Writeback Result Mux)
    // =========================================================================
    always @(*) begin
        case (result_src_W)
            `RES_ALU: result_W = alu_result_W;
            `RES_MEM: result_W = read_data_W;
            `RES_PC4: result_W = pc_plus4_W;
            default:  result_W = alu_result_W;
        endcase
    end

endmodule
`default_nettype wire
