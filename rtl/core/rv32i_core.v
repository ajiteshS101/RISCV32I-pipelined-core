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

module rv32i_core (
    input  wire        clk,
    input  wire        rst,
    
    // Instruction Memory Interface
    output reg  [31:0] pc_F,
    input  wire [31:0] instr_F,

    // Data Memory Interface
    output reg         mem_write_M,
    output reg  [31:0] alu_result_M,
    output reg  [31:0] write_data_M,
    input  wire [31:0] read_data_M
);

    // =========================================================================
    // Internal Inter-Stage Wires & Pipeline Registers
    // =========================================================================
    // Hazard Unit signals
    wire [1:0]  forward_a_E;
    wire [1:0]  forward_b_E;
    wire        stall_F;
    wire        stall_D;
    wire        flush_D;
    wire        flush_E;
    
    // IF stage
    wire [31:0] pc_plus4_F;
    wire [31:0] pc_next_F;

    // IF/ID pipeline registers
    reg  [31:0] instr_D;
    reg  [31:0] pc_D;
    reg  [31:0] pc_plus4_D;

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

    // EX stage wires
    reg [31:0] src_a_E;
    wire [31:0] src_b_E;
    wire [31:0] alu_result_E;
    wire        zero_E;
    wire [31:0] pc_target_E;
    wire        pc_src_E;
    reg [31:0] write_data_E;

    // EX/MEM pipeline registers (mem_write_M, alu_result_M, write_data_M are outputs)
    reg         reg_write_M;
    reg  [1:0]  result_src_M;
    reg  [4:0]  rd_M;
    reg  [31:0] pc_plus4_M;

    // MEM/WB pipeline registers
    reg         reg_write_W;
    reg  [1:0]  result_src_W;
    reg  [31:0] alu_result_W;
    reg  [31:0] read_data_W;
    reg  [4:0]  rd_W;
    reg  [31:0] pc_plus4_W;

    // WB stage writeback result
    reg  [31:0] result_W;
    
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
        .pc_src_E      (pc_src_E),
        .forward_a_E   (forward_a_E),
        .forward_b_E   (forward_b_E),
        .stall_F       (stall_F),
        .stall_D       (stall_D),
        .flush_D       (flush_D),
        .flush_E       (flush_E)
    );
    
    // =========================================================================
    // 1. IF STAGE (Instruction Fetch)
    // =========================================================================
    assign pc_plus4_F = pc_F + 32'd4;
    assign pc_next_F  = pc_src_E ? pc_target_E : pc_plus4_F;

    always @(posedge clk) 
        begin
            if (rst)
                pc_F <= 32'd0;
            else if(!stall_F)
                pc_F <= pc_next_F;
        end

    // =========================================================================
    // IF/ID Pipeline Register
    // =========================================================================
    always @(posedge clk) 
        begin
            if (rst || flush_D) 
                begin
                    instr_D    <= `INSTR_NOP;
                    pc_D       <= 32'd0;
                    pc_plus4_D <= 32'd0;
                end 
            else if(!stall_D)
                begin
                    instr_D    <= instr_F;
                    pc_D       <= pc_F;
                    pc_plus4_D <= pc_plus4_F;
                end
        end

    // =========================================================================
    // 2. ID STAGE (Instruction Decode & Register Read)
    // =========================================================================
    assign rs1_D = instr_D[19:15];
    assign rs2_D = instr_D[24:20];
    assign rd_D  = instr_D[11:7];

    control_unit u_ctrl (
        .op         (instr_D[6:0]),
        .funct3     (instr_D[14:12]),
        .funct7_b5  (instr_D[30]),
        .reg_write  (reg_write_D),
        .imm_src    (imm_src_D),
        .alu_src    (alu_src_D),
        .mem_write  (mem_write_D),
        .result_src (result_src_D),
        .branch     (branch_D),
        .jump       (jump_D),
        .alu_ctrl   (alu_ctrl_D)
    );

    imm_gen u_imm_gen (
        .instr   (instr_D[31:7]),
        .imm_src (imm_src_D),
        .imm_ext (imm_ext_D)
    );

    regfile u_regfile (
        .clk (clk),
        .we  (reg_write_W),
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
                    reg_write_E  <= 1'b0;
                    result_src_E <= `RES_ALU;
                    mem_write_E  <= 1'b0;
                    jump_E       <= 1'b0;
                    branch_E     <= 1'b0;
                    alu_ctrl_E   <= `ALU_ADD;
                    alu_src_E    <= 1'b0;
                    rd1_E        <= 32'd0;
                    rd2_E        <= 32'd0;
                    rs1_E        <= 5'd0;
                    rs2_E        <= 5'd0;
                    pc_E         <= 32'd0;
                    rd_E         <= 5'd0;
                    imm_ext_E    <= 32'd0;
                    pc_plus4_E   <= 32'd0;
                end 
            else 
                begin
                    reg_write_E  <= reg_write_D;
                    result_src_E <= result_src_D;
                    mem_write_E  <= mem_write_D;
                    jump_E       <= jump_D;
                    branch_E     <= branch_D;
                    alu_ctrl_E   <= alu_ctrl_D;
                    alu_src_E    <= alu_src_D;
                    rd1_E        <= rd1_D;
                    rd2_E        <= rd2_D;
                    pc_E         <= pc_D;
                    rd_E         <= rd_D;
                    rs1_E        <= rs1_D;
                    rs2_E        <= rs2_D;
                    imm_ext_E    <= imm_ext_D;
                    pc_plus4_E   <= pc_plus4_D;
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
    assign src_b_E      = alu_src_E ? imm_ext_E : write_data_E;

    alu u_alu (
        .a        (src_a_E),
        .b        (src_b_E),
        .alu_ctrl (alu_ctrl_E),
        .result   (alu_result_E),
        .zero     (zero_E)
    );

    assign pc_target_E = pc_E + imm_ext_E;
    assign pc_src_E    = (branch_E & zero_E) | jump_E;

    // =========================================================================
    // EX/MEM Pipeline Register
    // =========================================================================
    always @(posedge clk) 
        begin
            if (rst) 
                begin
                    reg_write_M  <= 1'b0;
                    result_src_M <= `RES_ALU;
                    mem_write_M  <= 1'b0;
                    alu_result_M <= 32'd0;
                    write_data_M <= 32'd0;
                    rd_M         <= 5'd0;
                    pc_plus4_M   <= 32'd0;
                end 
            else 
                begin
                    reg_write_M  <= reg_write_E;
                    result_src_M <= result_src_E;
                    mem_write_M  <= mem_write_E;
                    alu_result_M <= alu_result_E;
                    write_data_M <= write_data_E;
                    rd_M         <= rd_E;
                    pc_plus4_M   <= pc_plus4_E;
                end
        end

    // =========================================================================
    // 4. MEM STAGE (Pass-through to external dmem)
    // =========================================================================

    // MEM/WB Pipeline Register
    // =========================================================================
    always @(posedge clk) 
    begin
        if (rst) 
            begin
                reg_write_W  <= 1'b0;
                result_src_W <= `RES_ALU;
                alu_result_W <= 32'd0;
                read_data_W  <= 32'd0;
                rd_W         <= 5'd0;
                pc_plus4_W   <= 32'd0;
            end 
        else 
            begin
                reg_write_W  <= reg_write_M;
                result_src_W <= result_src_M;
                alu_result_W <= alu_result_M;
                read_data_W  <= read_data_M;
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
