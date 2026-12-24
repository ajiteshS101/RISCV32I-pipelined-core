`timescale 1ns / 1ps
`default_nettype none
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 23.12.2026 17:03:00
// Design Name: 
// Module Name: bpu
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


module bpu #(
    parameter ENTRIES = 64
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        bpu_en,

    // IF-stage prediction lookup
    input  wire [31:0] pc_F,
    output wire        pred_taken_F,
    output wire [31:0] pred_target_F,

    // EX-stage resolution & table update (gated with !stall_E)
    input  wire        update_en_E,
    input  wire [31:0] pc_E,
    input  wire        actual_taken_E,
    input  wire [31:0] actual_target_E
);

    wire [5:0]  if_idx = pc_F[7:2];
    wire [23:0] if_tag = pc_F[31:8];
    wire [5:0]  ex_idx = pc_E[7:2];
    wire [23:0] ex_tag = pc_E[31:8];

    reg  [1:0]  bht        [0:ENTRIES-1];
    reg         btb_valid  [0:ENTRIES-1];
    reg  [23:0] btb_tag    [0:ENTRIES-1];
    reg  [31:0] btb_target [0:ENTRIES-1];

    wire btb_hit_F = bpu_en && btb_valid[if_idx] && (btb_tag[if_idx] == if_tag);

    assign pred_taken_F  = btb_hit_F && bht[if_idx][1]; // MSB of 2-bit counter
    assign pred_target_F = pred_taken_F ? btb_target[if_idx] : (pc_F + 32'd4);

    integer i;
    always @(posedge clk) 
        begin
            if (rst) 
                begin
                    for (i = 0; i < ENTRIES; i = i + 1) 
                        begin
                            bht[i]        <= 2'b01; // Weakly Not-Taken
                            btb_valid[i]  <= 1'b0;
                            btb_tag[i]    <= 24'd0;
                            btb_target[i] <= 32'd0;
                        end
                end 
            else if (bpu_en && update_en_E) 
                begin
                    if (btb_valid[ex_idx] && (btb_tag[ex_idx] == ex_tag)) 
                        begin
                            if (actual_taken_E) 
                                begin
                                    btb_target[ex_idx] <= actual_target_E; // Tracks dynamic JALR targets
                                    bht[ex_idx]        <= (bht[ex_idx] == 2'b11) ? 2'b11 : (bht[ex_idx] + 2'd1);
                                end 
                            else 
                                begin
                                    bht[ex_idx]        <= (bht[ex_idx] == 2'b00) ? 2'b00 : (bht[ex_idx] - 2'd1);
                                end
                        end 
                   else if (actual_taken_E) 
                       begin
                            // Allocate only on taken branches/jumps to avoid deleting live entries
                            btb_valid[ex_idx]  <= 1'b1;
                            btb_tag[ex_idx]    <= ex_tag;
                            btb_target[ex_idx] <= actual_target_E;
                            bht[ex_idx]        <= 2'b10; // Weakly Taken
                        end
                end
            end

endmodule
`default_nettype wire
