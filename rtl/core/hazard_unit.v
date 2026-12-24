`timescale 1ns / 1ps
`default_nettype none
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 20.12.2026 10:19:53
// Design Name: 
// Module Name: hazard_unit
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

module hazard_unit (
    // Register indices & write enables
    input  wire [4:0] rs1_D,
    input  wire [4:0] rs2_D,
    input  wire [4:0] rs1_E,
    input  wire [4:0] rs2_E,
    input  wire [4:0] rd_E,
    input  wire [4:0] rd_M,
    input  wire [4:0] rd_W,
    input  wire       reg_write_M,
    input  wire       reg_write_W,
    input  wire       mispredict_E,  // 1 when BPU mispredicts direction or target
    input  wire       mem_stall,     // 1 during multi-cycle D-cache refill

    // Load-use & branch/jump indicators
    input  wire       result_src_E0, // 1 when EX instruction is a load (RES_MEM)
    
    // Forwarding mux selects (00: RegFile, 01: WB, 10: MEM)
    output reg  [1:0] forward_a_E,
    output reg  [1:0] forward_b_E,

    // Pipeline stall & flush controls
    output wire       stall_F,
    output wire       stall_D,
    output wire       flush_D,
    output wire       flush_E,
    output wire       stall_E,
    output wire       stall_M,
    output wire       stall_W
);
    wire lw_stall;
    // -------------------------------------------------------------------------
    // 1. EX-Stage Data Forwarding (MEM priority > WB priority; never forward x0)
    // -------------------------------------------------------------------------
    always @(*) 
        begin
            forward_a_E = 2'b00;
            if ((rs1_E == rd_M) && reg_write_M && (rs1_E != 5'd0))
                forward_a_E = 2'b10; // Forward from EX/MEM (alu_result_M)
            else if ((rs1_E == rd_W) && reg_write_W && (rs1_E != 5'd0))
                forward_a_E = 2'b01; // Forward from WB (result_W)
        end

    always @(*) 
        begin
            forward_b_E = 2'b00;
            if ((rs2_E == rd_M) && reg_write_M && (rs2_E != 5'd0))
                forward_b_E = 2'b10; // Forward from EX/MEM (alu_result_M)
            else if ((rs2_E == rd_W) && reg_write_W && (rs2_E != 5'd0))
                forward_b_E = 2'b01; // Forward from WB (result_W)
        end
        
    // -------------------------------------------------------------------------
    // 2. Load-Use Hazard Detection (1-cycle stall + EX bubble)
    // -------------------------------------------------------------------------
    assign lw_stall = result_src_E0 && (rd_E != 5'd0) &&
                      ((rs1_D == rd_E) || (rs2_D == rd_E));

    // -------------------------------------------------------------------------
    // 3. Combined Stall & Control-Hazard Flush Signals
    // -------------------------------------------------------------------------
    assign stall_F = lw_stall || mem_stall;
    assign stall_D = lw_stall || mem_stall;
    assign flush_D = mispredict_E && !mem_stall;
    assign flush_E = (lw_stall || mispredict_E) && !mem_stall;
    assign stall_E = mem_stall;
    assign stall_M = mem_stall;
    assign stall_W = mem_stall;

endmodule

`default_nettype wire