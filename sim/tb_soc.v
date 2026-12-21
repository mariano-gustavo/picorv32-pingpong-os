`timescale 1ns / 1ps

module tb_soc;
    parameter BOOT_INIT_FILE = "bootloader/build/bootloader.hex";
    parameter SRAM_INIT_FILE = "firmware/build/firmware.hex";
    parameter MAX_CYCLES     = 20000;

    reg        clk      = 1'b0;
    reg        btn_s1_n = 1'b1; // Reset solto
    reg        btn_s2_n = 1'b1; // Botão S2 solto
    wire [5:0] led_n;
    wire       uart_tx;
    reg        uart_rx  = 1'b1; // Idle = 1

    // Oscilador 27 MHz (período ~37.037 ns)
    always #18.518 clk = ~clk;

    soc_top #(
        .BOOT_INIT_FILE (BOOT_INIT_FILE),
        .SRAM_INIT_FILE (SRAM_INIT_FILE),
        .POR_BITS       (3)
    ) dut (
        .clk      (clk),
        .btn_s1_n (btn_s1_n),
        .btn_s2_n (btn_s2_n),
        .led_n    (led_n),
        .uart_tx  (uart_tx),
        .uart_rx  (uart_rx)
    );

    reg [5:0] prev_led_n = 6'b111111;
    integer   cycle      = 0;
    integer   max_cycles = MAX_CYCLES;
    reg [1023:0] hex_override;

    always @(posedge clk) begin
        cycle <= cycle + 1;
        if (led_n !== prev_led_n) begin
            $display("[ciclo %0d | t=%0t] LEDs mudaram: led_n=%06b (logico=%06b)",
                     cycle, $time, led_n, ~led_n);
            prev_led_n <= led_n;
        end
    end

    initial begin
        if ($value$plusargs("hex=%s", hex_override)) begin
            $readmemh(hex_override, dut.u_sram.ram_block);
            $display("Override de firmware via +hex=%0s", hex_override);
        end
        if ($value$plusargs("cycles=%d", max_cycles)) begin
            $display("Override de ciclos via +cycles=%0d", max_cycles);
        end

        $dumpfile("sim/build/soc.vcd");
        $dumpvars(0, tb_soc);

        $display("Iniciando simulacao do SoC (%0d ciclos)...", max_cycles);

        // Pulso inicial de reset via S1
        btn_s1_n = 1'b0;
        repeat (5) @(posedge clk);
        btn_s1_n = 1'b1;

        repeat (max_cycles) @(posedge clk);

        $display("Fim da simulacao (%0d ciclos). Estado final: led_n=%06b (logico=%06b)",
                 max_cycles, led_n, ~led_n);
        $finish;
    end
endmodule
