module soc_top #(
    parameter INIT_FILE = "firmware.hex",
    parameter POR_BITS  = 6
) (
    input  wire       clk,       // 27 MHz (pino 52)
    input  wire       btn_s1_n,  // Reset físico ativo-baixo (pino 3)
    input  wire       btn_s2_n,  // Botão usuário ativo-baixo (pino 4)
    output wire [5:0] led_n      // 6 LEDs on-board ativo-baixo (pinos 10,11,13,14,15,16)
);

    // -------------------------------------------------------------------------
    // Reset: Power-On Reset (POR) + botão físico S1 (sincronizado)
    // -------------------------------------------------------------------------
    reg [POR_BITS-1:0] por_cnt = {POR_BITS{1'b0}};
    reg btn_rst_sync_0 = 1'b0;
    reg btn_rst_sync_1 = 1'b0;

    always @(posedge clk) begin
        btn_rst_sync_0 <= btn_s1_n;
        btn_rst_sync_1 <= btn_rst_sync_0;

        if (!btn_rst_sync_1) begin
            por_cnt <= {POR_BITS{1'b0}};
        end else if (!(&por_cnt)) begin
            por_cnt <= por_cnt + 1'b1;
        end
    end

    wire rst_n = &por_cnt;

    // -------------------------------------------------------------------------
    // Barramento nativo do PicoRV32
    // -------------------------------------------------------------------------
    wire        mem_valid;
    wire        mem_instr;
    wire        mem_ready;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_wstrb;
    wire [31:0] mem_rdata;

    picorv32 #(
        .ENABLE_COUNTERS     (1),
        .ENABLE_COUNTERS64   (0),
        .ENABLE_REGS_16_31   (1),
        .ENABLE_REGS_DUALPORT(1),
        .TWO_STAGE_SHIFT     (1),
        .BARREL_SHIFTER      (1),
        .TWO_CYCLE_COMPARE   (0),
        .TWO_CYCLE_ALU       (0),
        .COMPRESSED_ISA      (1),
        .CATCH_MISALIGN      (1),
        .CATCH_ILLINSN       (1),
        .ENABLE_PCPI         (0),
        .ENABLE_MUL          (1),
        .ENABLE_FAST_MUL     (0),
        .ENABLE_DIV          (1),
        .ENABLE_IRQ          (0),
        .ENABLE_IRQ_QREGS    (0),
        .ENABLE_IRQ_TIMER    (0),
        .ENABLE_TRACE        (0),
        .REGS_INIT_ZERO      (1),
        .PROGADDR_RESET      (32'h0000_0000),
        .STACKADDR           (32'h0000_2000)
    ) u_cpu (
        .clk       (clk),
        .resetn    (rst_n),
        .mem_valid (mem_valid),
        .mem_instr (mem_instr),
        .mem_ready (mem_ready),
        .mem_addr  (mem_addr),
        .mem_wdata (mem_wdata),
        .mem_wstrb (mem_wstrb),
        .mem_rdata (mem_rdata)
    );

    // -------------------------------------------------------------------------
    // Decodificação de endereços
    //   0x0000_0000 - 0x0000_1FFF : SRAM (8 KB)
    //   0x1000_0000 - 0x1000_0FFF : GPIO (4 KB)
    // -------------------------------------------------------------------------
    wire sram_sel = mem_valid && (mem_addr[31:13] == 19'd0);
    wire gpio_sel = mem_valid && (mem_addr[31:12] == 20'h10000);
    wire unmapped_sel = mem_valid && !sram_sel && !gpio_sel;

    wire [31:0] sram_rdata;
    wire        sram_ready;

    wire [31:0] gpio_rdata;
    wire        gpio_ready;

    reg         unmapped_ready;
    always @(posedge clk) begin
        if (!rst_n)
            unmapped_ready <= 1'b0;
        else
            unmapped_ready <= unmapped_sel && !unmapped_ready;
    end

    assign mem_ready = sram_ready | gpio_ready | unmapped_ready;
    assign mem_rdata = sram_sel ? sram_rdata :
                       gpio_sel ? gpio_rdata :
                       32'hDEAD_BEEF;

    // -------------------------------------------------------------------------
    // SRAM Interna (8 KB)
    // -------------------------------------------------------------------------
    sram #(
        .INIT_FILE (INIT_FILE)
    ) u_sram (
        .clk   (clk),
        .rst_n (rst_n),
        .sel   (sram_sel),
        .wre   (mem_wstrb),
        .ad    (mem_addr[12:2]),
        .din   (mem_wdata),
        .dout  (sram_rdata),
        .ready (sram_ready)
    );

    // -------------------------------------------------------------------------
    // Periférico GPIO (6 LEDs + Botão S2)
    // -------------------------------------------------------------------------
    wire [5:0] gpio_leds;

    gpio u_gpio (
        .clk     (clk),
        .rst_n   (rst_n),
        .sel     (gpio_sel),
        .addr    (mem_addr[3:0]),
        .wstrb   (mem_wstrb),
        .wdata   (mem_wdata),
        .rdata   (gpio_rdata),
        .ready   (gpio_ready),
        .led_out (gpio_leds),
        .btn_in  (~btn_s2_n) // Converte ativo-baixo físico para ativo-alto lógico
    );

    // Converte ativo-alto lógico (1 = aceso) para ativo-baixo físico da placa
    assign led_n = ~gpio_leds;

endmodule
