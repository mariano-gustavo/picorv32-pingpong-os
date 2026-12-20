`timescale 1ns / 1ps

module tb_uart;
    reg         clk   = 1'b0;
    reg         rst_n = 1'b0;
    reg         sel   = 1'b0;
    reg  [3:0]  addr  = 4'd0;
    reg  [3:0]  wstrb = 4'b0000;
    reg  [31:0] wdata = 32'd0;
    wire [31:0] rdata;
    wire        ready;
    wire        uart_tx;
    wire        rx_irq;

    always #18.5 clk = ~clk; // ~27 MHz

    // Loopback TX -> RX para validar transmissor e receptor juntos
    uart #(.DEFAULT_DIV(16'd8)) dut (
        .clk     (clk),
        .rst_n   (rst_n),
        .sel     (sel),
        .addr    (addr),
        .wstrb   (wstrb),
        .wdata   (wdata),
        .rdata   (rdata),
        .ready   (ready),
        .uart_tx (uart_tx),
        .uart_rx (uart_tx),
        .rx_irq  (rx_irq)
    );

    task mmio_write(input [3:0] offset, input [31:0] data);
        begin
            @(negedge clk);
            sel   = 1'b1;
            addr  = offset;
            wdata = data;
            wstrb = 4'b1111;
            @(posedge clk);
            while (!ready) @(posedge clk);
            @(negedge clk);
            sel   = 1'b0;
            wstrb = 4'b0000;
        end
    endtask

    task mmio_read(input [3:0] offset, output [31:0] data);
        begin
            @(negedge clk);
            sel   = 1'b1;
            addr  = offset;
            wstrb = 4'b0000;
            @(posedge clk);
            while (!ready) @(posedge clk);
            data = rdata;
            @(negedge clk);
            sel  = 1'b0;
        end
    endtask

    reg [31:0] rd;
    integer errors = 0;

    initial begin
        #50;
        rst_n = 1'b1;
        repeat (4) @(posedge clk);

        // 1. Verifica leitura do UART_DIV padrao (8) e escrita de novo divisor (10)
        mmio_read(4'h8, rd);
        if (rd !== 32'd8) begin
            $display("ERRO UART_DIV reset: esperado 8, obtido %0d", rd);
            errors = errors + 1;
        end
        mmio_write(4'h8, 32'd10);
        mmio_read(4'h8, rd);
        if (rd !== 32'd10) begin
            $display("ERRO UART_DIV write: esperado 10, obtido %0d", rd);
            errors = errors + 1;
        end

        // 2. Envia byte 0xA5 via loopback TX -> RX
        mmio_write(4'h0, 32'h0000_00A5);

        // Espera TX_BUSY == 0 e RX_VALID == 1
        mmio_read(4'h4, rd);
        while (rd[0] == 1'b1 || rd[1] == 1'b0) begin
            mmio_read(4'h4, rd);
        end

        // Le o byte recebido em UART_DATA
        mmio_read(4'h0, rd);
        if (rd !== 32'h0000_00A5) begin
            $display("ERRO loopback 0xA5: obtido %02h", rd);
            errors = errors + 1;
        end

        // Confirma que RX_VALID foi limpo apos leitura
        mmio_read(4'h4, rd);
        if (rd[1] !== 1'b0) begin
            $display("ERRO: RX_VALID nao foi limpo apos leitura");
            errors = errors + 1;
        end

        // 3. Testa RX_OVERRUN enviando dois bytes sem ler o primeiro
        mmio_write(4'h0, 32'h0000_003C);
        mmio_read(4'h4, rd);
        while (rd[0] == 1'b1 || rd[1] == 1'b0) mmio_read(4'h4, rd);

        mmio_write(4'h0, 32'h0000_005A);
        mmio_read(4'h4, rd);
        while (rd[0] == 1'b1) mmio_read(4'h4, rd);
        repeat (15) @(posedge clk);

        mmio_read(4'h4, rd);
        if (rd[2] !== 1'b1) begin
            $display("ERRO: RX_OVERRUN esperado 1, obtido %0b", rd[2]);
            errors = errors + 1;
        end
        mmio_read(4'h0, rd);
        if (rd !== 32'h0000_005A) begin
            $display("ERRO overrun ultimo byte: esperado 5A, obtido %02h", rd);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("PASS: tb_uart (UART_DIV, TX/RX loopback 8N1, RX_VALID, RX_OVERRUN validados)");
        else
            $display("FAIL: tb_uart (%0d erros)", errors);

        $finish;
    end
endmodule
