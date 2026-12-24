`timescale 1ns / 1ps
`default_nettype none
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 18.12.2026 10:26:14
// Design Name: 
// Module Name: dmem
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


module dmem #(
    parameter DEPTH = 256
) (
    input  wire        clk,
    input  wire        we,
    input  wire [31:0] addr,
    input  wire [31:0] wd,
    input  wire [3:0]  byte_en,
    output wire [31:0] rd
);

    reg [31:0] ram [0:DEPTH-1];

    integer i;
    initial 
        begin
            for (i = 0; i < DEPTH; i = i + 1) 
                begin
                    ram[i] = 32'd0;
                end
        end

    // Synchronous write, combinational read
    always @(posedge clk) 
        begin
            if (we) 
                begin
                    if (byte_en[0]) ram[addr[9:2]][7:0]   <= wd[7:0];
                    if (byte_en[1]) ram[addr[9:2]][15:8]  <= wd[15:8];
                    if (byte_en[2]) ram[addr[9:2]][23:16] <= wd[23:16];
                    if (byte_en[3]) ram[addr[9:2]][31:24] <= wd[31:24];
                end
        end

    assign rd = ram[addr[9:2]];

endmodule

`default_nettype wire
