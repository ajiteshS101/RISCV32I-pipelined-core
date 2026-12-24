`timescale 1ns / 1ps
`default_nettype none
`include "riscv_defines.vh"
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 14.12.2026 11:08:43
// Design Name: 
// Module Name: immediate_gen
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


module imm_gen (
    input  wire [31:7] instr,
    input  wire [2:0]  imm_src,
    output reg  [31:0] imm_ext
);

    always @(*) 
        begin
            imm_ext = 32'd0;
            case (imm_src)
                // I-type (lw, addi): imm[11:0] = instr[31:20]
                `IMM_I: imm_ext = {{20{instr[31]}}, instr[31:20]};
    
                // S-type (sw): imm[11:5] = instr[31:25], imm[4:0] = instr[11:7]
                `IMM_S: imm_ext = {{20{instr[31]}}, instr[31:25], instr[11:7]};
    
                // B-type (beq): imm[12|10:5|4:1|11] + implicit 0
                `IMM_B: imm_ext = {{20{instr[31]}}, instr[7], instr[30:25], instr[11:8], 1'b0};
    
                // J-type (jal): imm[20|10:1|11|19:12] + implicit 0
                `IMM_J: imm_ext = {{12{instr[31]}}, instr[19:12], instr[20], instr[30:21], 1'b0};
                
                // U-type(lui): imm[31:12] + extended '0' for 12 bits 
                `IMM_U: imm_ext = {instr[31:12], 12'd0};
                default: imm_ext = 32'd0;
            endcase
    end

endmodule
`default_nettype wire
