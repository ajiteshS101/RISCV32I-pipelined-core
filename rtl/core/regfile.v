`timescale 1ns / 1ps
`default_nettype none
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 16.12.2026 10:03:45
// Design Name: 
// Module Name: regfile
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


module regfile (
    input  wire        clk,
    input  wire        we,
    input  wire [4:0]  rs1,
    input  wire [4:0]  rs2,
    input  wire [4:0]  rd,
    input  wire [31:0] wd,
    output wire [31:0] rd1,
    output wire [31:0] rd2
);

    // x1..x31 storage (x0 register is hardwired to 0)
    reg [31:0] regs [1:31];
    integer i;
    initial 
        begin
            for (i = 1; i < 32; i = i + 1) 
                begin
                    regs[i] = 32'd0;
                end
        end

    // Synchronous write on posedge clk
    always @(posedge clk) begin
        if (we && (rd != 5'd0)) begin
            regs[rd] <= wd;
        end
    end

    // Combinational read with WB-to-ID internal write-through bypass
    assign rd1 = (rs1 == 5'd0)       ? 32'd0 :
                 (we && (rd == rs1)) ? wd    : regs[rs1];
    assign rd2 = (rs2 == 5'd0)       ? 32'd0 :
                 (we && (rd == rs2)) ? wd    : regs[rs2];

endmodule

`default_nettype wire
