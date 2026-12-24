`timescale 1ns / 1ps
`default_nettype none
`include "riscv_defines.vh"

//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:Ajitesh Seetesh
// 
// Create Date: 13.12.2026 10:02:27
// Design Name: 
// Module Name: alu
// Project Name: RISCV32I_pipelined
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


module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  alu_ctrl,
    output reg  [31:0] result,
    output wire        zero
);

    always @(*) 
        begin
            result = 32'd0;
            case (alu_ctrl)
                `ALU_ADD: result = a + b;
                `ALU_SUB: result = a - b;
                `ALU_AND: result = a & b;
                `ALU_OR:  result = a | b;
                `ALU_SLT: result = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
                `ALU_XOR:    result = a ^ b;
                `ALU_SLL:    result = a << b[4:0];
                `ALU_SRL:    result = a >> b[4:0];
                `ALU_SRA:    result = $signed(a) >>> b[4:0];
                `ALU_SLTU:   result = (a < b) ? 32'd1 : 32'd0;
                `ALU_PASS_B: result = b; // Used by LUI  
                default:  result = 32'd0;
            endcase
        end
    assign zero = (result == 32'd0);

endmodule

`default_nettype wire
