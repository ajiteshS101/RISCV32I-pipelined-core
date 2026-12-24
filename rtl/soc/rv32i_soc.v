`timescale 1ns / 1ps
`default_nettype none
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:Ajitesh Seetesh 
// 
// Create Date: 24.12.2026 13:32:53
// Design Name: 
// Module Name: rv32i_soc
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


module rv32i_soc #(
    parameter IMEM_DEPTH   = 256,
    parameter IMEM_FILE    = "",
    parameter DMEM_WORDS   = 1024,
    parameter DMEM_FILE    = "",
    parameter CLKS_PER_BIT = 868,
    parameter LOW_POWER_EN = 0
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        bpu_en,
    input  wire [15:0] sw_in,
    output reg  [15:0] leds,
    output wire        tx_serial,
    output wire [31:0] cache_hits,
    output wire [31:0] cache_misses
);

    wire [31:0] pc_F;
    wire [31:0] instr_F;

    wire        mem_read_M;
    wire        mem_write_M;
    wire [31:0] alu_result_M;
    wire [31:0] write_data_M;
    wire [3:0]  mem_byte_en_M;
    wire [31:0] read_data_M;
    wire        mem_stall;

    wire        is_mmio_M   = (alu_result_M[31:16] == 16'hFFFF);
    wire        dcache_re_M = mem_read_M  && !is_mmio_M;
    wire        dcache_we_M = mem_write_M && !is_mmio_M;
    wire [31:0] dcache_rdata_M;

    wire        tx_busy;
    wire        mmio_we_M   = mem_write_M && is_mmio_M && !mem_stall;
    wire        tx_start    = mmio_we_M && (alu_result_M[3:2] == 2'b01) && !tx_busy;
    reg  [31:0] mmio_rdata_M;

    rv32i_core #(
        .LOW_POWER_EN (LOW_POWER_EN)
    ) u_core (
        .clk           (clk),
        .rst           (rst),
        .bpu_en        (bpu_en),
        .pc_F          (pc_F),
        .instr_F       (instr_F),
        .mem_read_M    (mem_read_M),
        .mem_write_M   (mem_write_M),
        .alu_result_M  (alu_result_M),
        .write_data_M  (write_data_M),
        .mem_byte_en_M (mem_byte_en_M),
        .read_data_M   (read_data_M),
        .mem_stall     (mem_stall)
    );

    imem #(
        .DEPTH     (IMEM_DEPTH),
        .INIT_FILE (IMEM_FILE)
    ) u_imem (
        .addr (pc_F),
        .rd   (instr_F)
    );

    dcache #(
        .MEM_WORDS (DMEM_WORDS),
        .INIT_FILE (DMEM_FILE)
    ) u_dcache (
        .clk          (clk),
        .rst          (rst),
        .cpu_re       (dcache_re_M),
        .cpu_we       (dcache_we_M),
        .cpu_be       (mem_byte_en_M),
        .cpu_addr     (alu_result_M),
        .cpu_wdata    (write_data_M),
        .cpu_rdata    (dcache_rdata_M),
        .mem_stall    (mem_stall),
        .cache_hits   (cache_hits),
        .cache_misses (cache_misses)
    );

    uart_tx #(
        .CLKS_PER_BIT (CLKS_PER_BIT)
    ) u_uart_tx (
        .clk       (clk),
        .rst       (rst),
        .tx_start  (tx_start),
        .tx_data   (write_data_M[7:0]),
        .tx_serial (tx_serial),
        .tx_busy   (tx_busy)
    );

    // MMIO write: GPIO LEDs at 0xFFFF_0000
    always @(posedge clk) begin
        if (rst) begin
            leds <= 16'd0;
        end else if (mmio_we_M && (alu_result_M[3:2] == 2'b00)) begin
            leds <= write_data_M[15:0];
        end
    end

    // MMIO read mux (0x00: LEDs, 0x08: UART tx_busy, 0x0C: Switches)
    always @(*) begin
        case (alu_result_M[3:2])
            2'b00:   mmio_rdata_M = {16'd0, leds};
            2'b10:   mmio_rdata_M = {31'd0, tx_busy};
            2'b11:   mmio_rdata_M = {16'd0, sw_in};
            default: mmio_rdata_M = 32'd0;
        endcase
    end

    assign read_data_M = is_mmio_M ? mmio_rdata_M : dcache_rdata_M;

endmodule

`default_nettype wire
