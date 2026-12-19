`timescale 1ns / 1ps
`default_nettype none
`include "riscv_defines.vh"
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 18.12.2026 10:09:54
// Design Name: 
// Module Name: imem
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


module imem #(
    parameter DEPTH     = 256,
    parameter INIT_FILE = ""
) (
    input  wire [31:0] addr,
    output wire [31:0] rd
);

    reg [31:0] rom [0:DEPTH-1];

    integer i;
    initial 
        begin
            for (i = 0; i < DEPTH; i = i + 1) 
                begin
                    rom[i] = `INSTR_NOP;
                end
            if (INIT_FILE != "") 
                begin
                    $readmemh(INIT_FILE, rom);
                end
    end
    // Word-aligned read (256 words -> addr[9:2])
    assign rd = rom[addr[9:2]];

endmodule

`default_nettype wire
