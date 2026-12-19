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
    output reg        alu_src,
    output reg        mem_write,
    output reg  [1:0] result_src,
    output reg        branch,
    output reg        jump,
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
                2'b10: 
                    begin
                        case (funct3)
                            3'b000:  alu_ctrl = is_rtype_sub ? `ALU_SUB : `ALU_ADD; // sub vs add/addi
                            3'b010:  alu_ctrl = `ALU_SLT;                           // slt
                            3'b110:  alu_ctrl = `ALU_OR;                            // or
                            3'b111:  alu_ctrl = `ALU_AND;                           // and
                            default: alu_ctrl = `ALU_ADD;
                        endcase
                    end
                default: alu_ctrl = `ALU_ADD;
            endcase
        end
endmodule

`default_nettype wire
