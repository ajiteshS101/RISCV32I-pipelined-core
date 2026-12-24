`timescale 1ns / 1ps
`default_nettype none
`include "riscv_defines.vh"
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 22.12.2026 15:13:51
// Design Name: 
// Module Name: csr_unit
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


module csr_unit (
    input  wire        clk,
    input  wire        rst,

    // Hardware event strobes
    input  wire        instret_inc, // 1 when a valid instruction retires in WB
    input  wire        stall_inc,   // 1 when pipeline stalls (load-use / cache)
    input  wire        brmisp_inc,  // 1 when control-flow redirect/mispredict fires

    // Read port (EX stage)
    input  wire [11:0] csr_addr,
    output reg  [31:0] csr_rdata
);

    reg [31:0] mcycle;
    reg [31:0] minstret;
    reg [31:0] mstall;
    reg [31:0] mbrmisp;

    always @(posedge clk) 
        begin
            if (rst) 
                begin
                    mcycle   <= 32'd0;
                    minstret <= 32'd0;
                    mstall   <= 32'd0;
                    mbrmisp  <= 32'd0;
                end 
            else 
                begin
                    mcycle <= mcycle + 32'd1;
                    if (instret_inc) minstret <= minstret + 32'd1;
                    if (stall_inc)   mstall   <= mstall   + 32'd1;
                    if (brmisp_inc)  mbrmisp  <= mbrmisp  + 32'd1;
                end
        end

    always @(*) 
        begin
            case (csr_addr)
                `CSR_MCYCLE,   `CSR_CYCLE:   csr_rdata = mcycle;
                `CSR_MINSTRET, `CSR_INSTRET: csr_rdata = minstret;
                `CSR_MSTALL:                 csr_rdata = mstall;
                `CSR_MBRMISP:                csr_rdata = mbrmisp;
                default:                     csr_rdata = 32'd0;
            endcase
        end

endmodule

`default_nettype wire
