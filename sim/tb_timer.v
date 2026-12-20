`timescale 1ns / 1ps

module tb_timer;
    reg         clk   = 1'b0;
    reg         rst_n = 1'b0;
    reg         sel   = 1'b0;
    reg  [3:0]  addr  = 4'd0;
    reg  [3:0]  wstrb = 4'b0000;
    reg  [31:0] wdata = 32'd0;
    wire [31:0] rdata;
    wire        ready;
    wire        timer_irq;

    always #18.5 clk = ~clk; // ~27 MHz

    timer dut (
        .clk       (clk),
        .rst_n     (rst_n),
        .sel       (sel),
        .addr      (addr),
        .wstrb     (wstrb),
        .wdata     (wdata),
        .rdata     (rdata),
        .ready     (ready),
        .timer_irq (timer_irq)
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

        // 1. Configura TIMER_CMP = 20, TIMER_CNT = 0, CTRL = EN | AUTO_RELOAD | IRQ_EN (0x7)
        mmio_write(4'h8, 32'd20);
        mmio_write(4'h4, 32'd0);
        mmio_write(4'h0, 32'h0000_0007);

        // Aguarda 25 ciclos para garantir match e auto-reload
        repeat (25) @(posedge clk);

        mmio_read(4'hC, rd);
        if (rd[0] !== 1'b1 || timer_irq !== 1'b1) begin
            $display("ERRO MATCH/IRQ: esperado STATUS=1 e timer_irq=1, obtido %0h / %0b", rd, timer_irq);
            errors = errors + 1;
        end

        // Confirma que CNT deu auto-reload (deve estar menor que 20)
        mmio_read(4'h4, rd);
        if (rd >= 32'd20) begin
            $display("ERRO AUTO_RELOAD: CNT esperado < 20, obtido %0d", rd);
            errors = errors + 1;
        end

        // 2. Testa Write-1-to-Clear (W1C) em TIMER_STATUS
        mmio_write(4'hC, 32'h0000_0001);
        mmio_read(4'hC, rd);
        if (rd[0] !== 1'b0 || timer_irq !== 1'b0) begin
            $display("ERRO W1C: esperado STATUS=0 e timer_irq=0, obtido %0h / %0b", rd, timer_irq);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("PASS: tb_timer (EN, AUTO_RELOAD, MATCH, W1C, timer_irq validados)");
        else
            $display("FAIL: tb_timer (%0d erros)", errors);

        $finish;
    end
endmodule
