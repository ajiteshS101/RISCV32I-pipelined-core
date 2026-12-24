`timescale 1ns / 1ps
`include "riscv_defines.vh"
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 24.12.2026 13:25:23
// Design Name: 
// Module Name: tb_verification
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


module tb_verification;
    
    localparam CLKS_PER_BIT = 8;

    reg         clk;
    reg         rst;
    reg         bpu_en;
    reg  [15:0] sw_in;
    wire [15:0] leds;
    wire        tx_serial;
    wire [31:0] cache_hits;
    wire [31:0] cache_misses;

    integer     errors = 0;
    reg  [7:0]  rx_buf [0:3];
    integer     rx_idx = 0;
    integer     mcycle_bpu_on  = 0;
    integer     mcycle_bpu_off = 0;

    rv32i_soc #(
        .IMEM_DEPTH   (256),
        .DMEM_WORDS   (1024),
        .CLKS_PER_BIT (CLKS_PER_BIT),
        .LOW_POWER_EN (0)
    ) u_soc (
        .clk          (clk),
        .rst          (rst),
        .bpu_en       (bpu_en),
        .sw_in        (sw_in),
        .leds         (leds),
        .tx_serial    (tx_serial),
        .cache_hits   (cache_hits),
        .cache_misses (cache_misses)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // 8N1 UART serial receiver monitor (samples center of each bit)
    always begin : uart_rx_mon
        integer b;
        reg [7:0] sh;
        @(negedge tx_serial);
        repeat (CLKS_PER_BIT / 2) @(posedge clk);
        if (tx_serial === 1'b0) begin
            for (b = 0; b < 8; b = b + 1) begin
                repeat (CLKS_PER_BIT) @(posedge clk);
                sh[b] = tx_serial;
            end
            repeat (CLKS_PER_BIT) @(posedge clk);
            if (tx_serial !== 1'b1) begin
                $display("[FAIL] UART stop bit error for byte %h", sh);
                errors = errors + 1;
            end else if (rx_idx < 4) begin
                rx_buf[rx_idx] = sh;
                rx_idx = rx_idx + 1;
            end
        end
    end

    task check_reg;
        input [4:0]  reg_idx;
        input [31:0] exp_val;
        input [8*28-1:0] test_name;
        begin
            if (u_soc.u_core.u_regfile.regs[reg_idx] !== exp_val) begin
                $display("[FAIL] %0s | x%0d = %h (exp %h)",
                         test_name, reg_idx, u_soc.u_core.u_regfile.regs[reg_idx], exp_val);
                errors = errors + 1;
            end else begin
                $display("[PASS] %0s | x%0d = %h", test_name, reg_idx, exp_val);
            end
        end
    endtask

    task run_suite;
        input        en_bpu;
        input [31:0] exp_misp;
        output integer loop_mcycle;
        integer t,r;
        begin
            bpu_en = en_bpu;
            rx_idx = 0;
            rx_buf[0] = 8'd0;
            rx_buf[1] = 8'd0;
            rst = 1'b1;
            repeat (3) @(posedge clk);
            @(negedge clk);
            rst = 1'b0;
            for (r = 1; r < 32; r = r + 1)
                u_soc.u_core.u_regfile.regs[r] = 32'd0;
            for (r = 0; r < 1024; r = r + 1)
                u_soc.u_dcache.ram[r] = 32'd0;
            begin : wait_done
                for (t = 0; t < 600; t = t + 1) begin
                    @(posedge clk);
                    if (u_soc.u_core.u_regfile.regs[31] === 32'd1) begin
                        repeat (5) @(posedge clk);
                        disable wait_done;
                    end
                end
            end

            $display("--- RUN (bpu_en=%0b): loop mcycle=%0d minstret=%0d mbrmisp=%0d | cache hits=%0d misses=%0d ---",
                     en_bpu,
                     u_soc.u_core.u_regfile.regs[3],
                     u_soc.u_core.u_regfile.regs[4],
                     u_soc.u_core.u_regfile.regs[5],
                     cache_hits, cache_misses);

            loop_mcycle = u_soc.u_core.u_regfile.regs[3];

            check_reg(5'd2,  32'd55,         "LOOP_sum_55");
            check_reg(5'd5,  exp_misp,       "BPU_mbrmisp");
            check_reg(5'd8,  32'h1122_3344,  "DCACHE_cold_miss");
            check_reg(5'd9,  32'h0000_0055,  "DCACHE_spatial_hit");
            check_reg(5'd11, 32'hFFFF_FFAA,  "DCACHE_hit_SB_LB");
            check_reg(5'd12, 32'h1122_AA44,  "DCACHE_hit_updated_LW");
            check_reg(5'd14, 32'h0000_0077,  "DCACHE_conflict_miss");
            check_reg(5'd15, 32'h1122_AA44,  "DCACHE_evict_reload");
            check_reg(5'd18, 32'h0000_1234,  "MMIO_switch_read");

            if (cache_hits !== 32'd3 || cache_misses !== 32'd3) begin
                $display("[FAIL] CACHE_STATS | hits=%0d misses=%0d (exp 3, 3)", cache_hits, cache_misses);
                errors = errors + 1;
            end else begin
                $display("[PASS] CACHE_STATS | hits=3 misses=3");
            end

            if (u_soc.u_dcache.ram[0] !== 32'h1122_AA44 || u_soc.u_dcache.ram[64] !== 32'h77) begin
                $display("[FAIL] BRAM_PERSIST | ram[0]=%h ram[64]=%h",
                         u_soc.u_dcache.ram[0], u_soc.u_dcache.ram[64]);
                errors = errors + 1;
            end else begin
                $display("[PASS] BRAM_PERSIST | ram[0]=1122AA44 ram[64]=00000077");
            end

            if (leds !== 16'h00A5) begin
                $display("[FAIL] MMIO_LEDS | leds=%h (exp 00a5)", leds);
                errors = errors + 1;
            end else begin
                $display("[PASS] MMIO_LEDS | leds=00a5");
            end

            if (rx_idx !== 2 || rx_buf[0] !== 8'h4F || rx_buf[1] !== 8'h4B) begin
                $display("[FAIL] UART_TX_OK | rx_idx=%0d bytes=%h %h (exp 4F 4B)",
                         rx_idx, rx_buf[0], rx_buf[1]);
                errors = errors + 1;
            end else begin
                $display("[PASS] UART_TX_OK | received \"%s%s\"", rx_buf[0], rx_buf[1]);
            end
        end
    endtask

    initial begin
        rst   = 1'b1;
        bpu_en = 1'b1;
        sw_in = 16'h1234;
        #1;

        // 1. 10-iteration loop (sum = 55) + CSR telemetry readout
        u_soc.u_imem.rom[ 0] = 32'h00A00093; // addi  x1, x0, 10
        u_soc.u_imem.rom[ 1] = 32'h00000113; // addi  x2, x0, 0
        u_soc.u_imem.rom[ 2] = 32'h00110133; // add   x2, x2, x1
        u_soc.u_imem.rom[ 3] = 32'hFFF08093; // addi  x1, x1, -1
        u_soc.u_imem.rom[ 4] = 32'hFE009CE3; // bne   x1, x0, -8
        u_soc.u_imem.rom[ 5] = 32'hB00021F3; // csrrs x3, mcycle, x0
        u_soc.u_imem.rom[ 6] = 32'hB0202273; // csrrs x4, minstret, x0
        u_soc.u_imem.rom[ 7] = 32'hFC1022F3; // csrrs x5, mbrmisp, x0

        // 2. D-Cache cold miss, spatial hit, SB write-through/update, conflict miss, reload
        u_soc.u_imem.rom[ 8] = 32'h11223337; // lui   x6, 0x11223
        u_soc.u_imem.rom[ 9] = 32'h34430313; // addi  x6, x6, 0x344
        u_soc.u_imem.rom[10] = 32'h00602023; // sw    x6, 0(x0)
        u_soc.u_imem.rom[11] = 32'h05500393; // addi  x7, x0, 0x55
        u_soc.u_imem.rom[12] = 32'h00702223; // sw    x7, 4(x0)
        u_soc.u_imem.rom[13] = 32'h00002403; // lw    x8, 0(x0)      (MISS #1)
        u_soc.u_imem.rom[14] = 32'h00402483; // lw    x9, 4(x0)      (HIT  #1)
        u_soc.u_imem.rom[15] = 32'h0AA00513; // addi  x10, x0, 0xAA
        u_soc.u_imem.rom[16] = 32'h00A000A3; // sb    x10, 1(x0)     (write-update hit)
        u_soc.u_imem.rom[17] = 32'h00100583; // lb    x11, 1(x0)     (HIT  #2)
        u_soc.u_imem.rom[18] = 32'h00002603; // lw    x12, 0(x0)     (HIT  #3)
        u_soc.u_imem.rom[19] = 32'h07700693; // addi  x13, x0, 0x77
        u_soc.u_imem.rom[20] = 32'h10D02023; // sw    x13, 0x100(x0)
        u_soc.u_imem.rom[21] = 32'h10002703; // lw    x14, 0x100(x0) (MISS #2 conflict)
        u_soc.u_imem.rom[22] = 32'h00002783; // lw    x15, 0(x0)     (MISS #3 reload)

        // 3. MMIO LEDs, Switches & UART TX "OK"
        u_soc.u_imem.rom[23] = 32'hFFFF0837; // lui   x16, 0xFFFF0
        u_soc.u_imem.rom[24] = 32'h0A500893; // addi  x17, x0, 0x0A5
        u_soc.u_imem.rom[25] = 32'h01182023; // sw    x17, 0(x16)    (LEDs)
        u_soc.u_imem.rom[26] = 32'h00C82903; // lw    x18, 12(x16)   (Switches)
        u_soc.u_imem.rom[27] = 32'h04F00993; // addi  x19, x0, 'O'
        u_soc.u_imem.rom[28] = 32'h01382223; // sw    x19, 4(x16)    (UART TX 'O')
        u_soc.u_imem.rom[29] = 32'h00882A03; // lw    x20, 8(x16)    (poll busy)
        u_soc.u_imem.rom[30] = 32'hFE0A1EE3; // bne   x20, x0, -4
        u_soc.u_imem.rom[31] = 32'h04B00A93; // addi  x21, x0, 'K'
        u_soc.u_imem.rom[32] = 32'h01582223; // sw    x21, 4(x16)    (UART TX 'K')
        u_soc.u_imem.rom[33] = 32'h00882B03; // lw    x22, 8(x16)    (poll busy)
        u_soc.u_imem.rom[34] = 32'hFE0B1EE3; // bne   x22, x0, -4
        u_soc.u_imem.rom[35] = 32'h00100F93; // addi  x31, x0, 1     (done)
        u_soc.u_imem.rom[36] = 32'h0000006F; // jal   x0, 0          (halt)

        run_suite(1'b1, 32'd2, mcycle_bpu_on);
        run_suite(1'b0, 32'd9, mcycle_bpu_off);

        if (mcycle_bpu_on < mcycle_bpu_off)
            $display("[PASS] BPU_SPEEDUP | BPU ON=%0d cycles vs OFF=%0d cycles (saved %0d cycles)",
                     mcycle_bpu_on, mcycle_bpu_off, mcycle_bpu_off - mcycle_bpu_on);
        else begin
            $display("[FAIL] BPU_SPEEDUP | ON=%0d OFF=%0d", mcycle_bpu_on, mcycle_bpu_off);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("ALL VERIFICATION (BPU + DCACHE + MMIO/UART) TESTS PASSED.");
        else
            $display("VERIFICATION TESTBENCH FAILED with %0d error(s).", errors);

        $finish;
    end

endmodule
