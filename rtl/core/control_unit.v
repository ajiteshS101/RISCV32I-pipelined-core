`timescale 1ns / 1ps
`include "riscv_defines.vh"
`default_nettype none
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 16.12.2026 11:15:29
// Design Name: 
// Module Name: control_unit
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


module control_unit (
    input  wire [6:0] op,
    input  wire [2:0] funct3,
    input  wire       funct7_b5,
    output reg        reg_write,
    output reg  [2:0] imm_src,
    output reg        alu_src_a, // 0: rs1, 1: PC (AUIPC)
    output reg        alu_src,   // 0: rs2, 1: imm_ext
    output reg        mem_write,
    output reg  [1:0] result_src,
    output reg        branch,
    output reg        jump,
    output reg        jalr,
    output reg        csr_read,
    output reg  [3:0] alu_ctrl
);

    reg  [1:0] alu_op;
    wire       is_rtype_sub;

    // -------------------------------------------------------------------------
    // Level 1: Main Decoder (driven by opcode)
    // -------------------------------------------------------------------------
    always @(*) 
        begin
            reg_write  = 1'b0;
            imm_src    = `IMM_I;
            alu_src    = 1'b0;
            mem_write  = 1'b0;
            result_src = `RES_ALU;
            branch     = 1'b0;
            jump       = 1'b0;
            alu_op     = 2'b00;
            alu_src_a  = 1'b0;
            jalr       = 1'b0;
            csr_read   = 1'b0;
    
            case (op)
                `OP_LOAD: 
                    begin
                        reg_write  = 1'b1;
                        imm_src    = `IMM_I;
                        alu_src    = 1'b1;
                        result_src = `RES_MEM;
                        alu_op     = 2'b00; // ADD (base + offset)
                    end
    
                `OP_STORE: 
                    begin
                        imm_src    = `IMM_S;
                        alu_src    = 1'b1;
                        mem_write  = 1'b1;
                        alu_op     = 2'b00; // ADD (base + offset)
                    end
    
                `OP_R_TYPE: 
                    begin
                        reg_write  = 1'b1;
                        alu_src    = 1'b0;
                        result_src = `RES_ALU;
                        alu_op     = 2'b10; // Decode funct3 / funct7_b5
                    end
    
                `OP_BRANCH: 
                    begin
                        imm_src    = `IMM_B;
                        alu_src    = 1'b0;
                        branch     = 1'b1;
                        alu_op     = 2'b01; // SUB (compare rs1 == rs2)
                    end
    
                `OP_I_ALU: 
                    begin
                        reg_write  = 1'b1;
                        imm_src    = `IMM_I;
                        alu_src    = 1'b1;
                        result_src = `RES_ALU;
                        alu_op     = 2'b10; // Decode funct3 (op[5]=0 blocks SUB)
                    end
    
                `OP_JAL: 
                    begin
                        reg_write  = 1'b1;
                        imm_src    = `IMM_J;
                        result_src = `RES_PC4;
                        jump       = 1'b1;
                        alu_op     = 2'b00; // ADD (base + offset)
                    end
                 `OP_JALR: 
                    begin
                        reg_write  = 1'b1;
                        imm_src    = `IMM_I;
                        alu_src    = 1'b1;
                        result_src = `RES_PC4;
                        jump       = 1'b1;
                        jalr       = 1'b1;
                        alu_op     = 2'b00;
                    end   
                 `OP_LUI: 
                     begin
                        reg_write  = 1'b1;
                        imm_src    = `IMM_U;
                        alu_src    = 1'b1;
                        result_src = `RES_ALU;
                        alu_op     = 2'b11; // PASS_B
                     end
                 `OP_AUIPC: 
                     begin
                        reg_write  = 1'b1;
                        imm_src    = `IMM_U;
                        alu_src_a  = 1'b1;  // Select PC in EX
                        alu_src    = 1'b1;
                        result_src = `RES_ALU;
                        alu_op     = 2'b00; // ADD (PC + imm_u)
                     end
                 `OP_SYSTEM: 
                     begin
                        // Support CSRRW (001), CSRRS (010), CSRRC (011) reads
                        if (funct3 == 3'b001 || funct3 == 3'b010 || funct3 == 3'b011) 
                            begin
                                reg_write  = 1'b1;
                                imm_src    = `IMM_I; // Carries 12-bit CSR address in imm_ext[11:0]
                                result_src = `RES_ALU;
                                csr_read   = 1'b1;
                            end
                     end       
                default:
                    begin
                    end
            endcase
        end

    // -------------------------------------------------------------------------
    // Level 2: ALU Decoder (driven by alu_op, funct3, op[5], funct7_b5)
    // -------------------------------------------------------------------------
    assign is_rtype_sub = funct7_b5 & op[5];

    always @(*) 
        begin
            alu_ctrl = `ALU_ADD;
            case (alu_op)
                2'b00: alu_ctrl = `ALU_ADD; // lw, sw, jal
                2'b01: alu_ctrl = `ALU_SUB; // beq
                2'b11: alu_ctrl = `ALU_PASS_B;
                2'b10: 
                    begin
                        case (funct3)
                            3'b000:  alu_ctrl = is_rtype_sub ? `ALU_SUB : `ALU_ADD;
                            3'b001:  alu_ctrl = `ALU_SLL;
                            3'b010:  alu_ctrl = `ALU_SLT;
                            3'b011:  alu_ctrl = `ALU_SLTU;
                            3'b100:  alu_ctrl = `ALU_XOR;
                            3'b101:  alu_ctrl = funct7_b5 ? `ALU_SRA : `ALU_SRL;
                            3'b110:  alu_ctrl = `ALU_OR;
                            3'b111:  alu_ctrl = `ALU_AND;
                            default: alu_ctrl = `ALU_ADD;
                        endcase
                    end
                default: alu_ctrl = `ALU_ADD;
            endcase
        end
endmodule

`default_nettype wire
