`timescale 1ns / 1ps
`default_nettype none
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Ajitesh Seetesh
// 
// Create Date: 24.12.2026 19:28:37
// Design Name: 
// Module Name: dcache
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


module dcache #(
    parameter MEM_WORDS = 1024, // 4 KB backing BRAM
    parameter INIT_FILE = ""
) (
    input  wire        clk,
    input  wire        rst,

    // CPU MEM-stage interface
    input  wire        cpu_re,
    input  wire        cpu_we,
    input  wire [3:0]  cpu_be,
    input  wire [31:0] cpu_addr,
    input  wire [31:0] cpu_wdata,
    output wire [31:0] cpu_rdata,
    output wire        mem_stall,

    // Telemetry counters
    output reg  [31:0] cache_hits,
    output reg  [31:0] cache_misses
);

    localparam CACHE_LINES = 16;
    localparam S_IDLE      = 1'b0;
    localparam S_REFILL    = 1'b1;

    // Backing synchronous Block RAM (maps to Artix-7 RAMB36E1/RAMB18E1)
    (* ram_style = "block" *)
    reg [31:0] ram [0:MEM_WORDS-1];
    reg [31:0] bram_rdata;

    integer m;
    initial begin
        for (m = 0; m < MEM_WORDS; m = m + 1) begin
            ram[m] = 32'd0;
        end
        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, ram);
        end
    end

    // Direct-mapped cache arrays (16 lines x 4 words = 64 words)
    reg         cache_valid [0:CACHE_LINES-1];
    reg  [23:0] cache_tag   [0:CACHE_LINES-1];
    reg  [31:0] cache_data  [0:CACHE_LINES*4-1];

    reg         state;
    reg  [1:0]  refill_cnt;
    reg         was_refill;

    // Address breakdown
    wire [1:0]  req_off  = cpu_addr[3:2];
    wire [3:0]  req_idx  = cpu_addr[7:4];
    wire [23:0] req_tag  = cpu_addr[31:8];
    wire [7:0]  req_line = cpu_addr[11:4];

    wire hit = cache_valid[req_idx] && (cache_tag[req_idx] == req_tag);

    // Combinational BRAM port control
    reg         bram_we;
    reg  [9:0]  bram_addr;
    reg  [3:0]  bram_be;
    reg  [31:0] bram_wdata;

    always @(*) begin
        bram_we    = 1'b0;
        bram_addr  = cpu_addr[11:2];
        bram_be    = cpu_be;
        bram_wdata = cpu_wdata;

        if (state == S_IDLE) begin
            if (cpu_we) begin
                bram_we   = 1'b1;
                bram_addr = cpu_addr[11:2];
            end else if (cpu_re && !hit) begin
                // Launch word 0 read on the miss cycle
                bram_addr = {req_line, 2'd0};
            end
        end else begin
            // Pipeline next word read while latching current bram_rdata
            bram_addr = {req_line, refill_cnt + 2'd1};
        end
    end

    // Synchronous BRAM write + 1-cycle registered read
    always @(posedge clk) begin
        if (bram_we) begin
            if (bram_be[0]) ram[bram_addr][7:0]   <= bram_wdata[7:0];
            if (bram_be[1]) ram[bram_addr][15:8]  <= bram_wdata[15:8];
            if (bram_be[2]) ram[bram_addr][23:16] <= bram_wdata[23:16];
            if (bram_be[3]) ram[bram_addr][31:24] <= bram_wdata[31:24];
        end
        bram_rdata <= ram[bram_addr];
    end

    // Stall & combinational hit read
    assign mem_stall = ((state == S_IDLE) && cpu_re && !hit) || (state == S_REFILL);
    assign cpu_rdata = cache_data[{req_idx, req_off}];

    // Cache FSM, write-update, refill, and telemetry
    integer i;
    always @(posedge clk) begin
        if (rst) begin
            state        <= S_IDLE;
            refill_cnt   <= 2'd0;
            was_refill   <= 1'b0;
            cache_hits   <= 32'd0;
            cache_misses <= 32'd0;
            for (i = 0; i < CACHE_LINES; i = i + 1) begin
                cache_valid[i] <= 1'b0;
                cache_tag[i]   <= 24'd0;
            end
        end else begin
            case (state)
                S_IDLE: begin
                    was_refill <= 1'b0;
                    // Write-through + write-update on hit
                    if (cpu_we && hit) begin
                        if (cpu_be[0]) cache_data[{req_idx, req_off}][7:0]   <= cpu_wdata[7:0];
                        if (cpu_be[1]) cache_data[{req_idx, req_off}][15:8]  <= cpu_wdata[15:8];
                        if (cpu_be[2]) cache_data[{req_idx, req_off}][23:16] <= cpu_wdata[23:16];
                        if (cpu_be[3]) cache_data[{req_idx, req_off}][31:24] <= cpu_wdata[31:24];
                    end

                    if (cpu_re) begin
                        if (!hit) begin
                            cache_misses <= cache_misses + 32'd1;
                            state        <= S_REFILL;
                            refill_cnt   <= 2'd0;
                        end else if (!was_refill) begin
                            cache_hits   <= cache_hits + 32'd1;
                        end
                    end
                end

                S_REFILL: begin
                    cache_data[{req_idx, refill_cnt}] <= bram_rdata;
                    if (refill_cnt == 2'd3) begin
                        cache_tag[req_idx]   <= req_tag;
                        cache_valid[req_idx] <= 1'b1;
                        state                <= S_IDLE;
                        was_refill           <= 1'b1;
                    end else begin
                        refill_cnt <= refill_cnt + 2'd1;
                    end
                end
            endcase
        end
    end

endmodule

`default_nettype wire
