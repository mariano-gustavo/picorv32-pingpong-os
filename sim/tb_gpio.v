`timescale 1ns / 1ps

module tb_gpio;
    reg         clk   = 1'b0;
    reg         rst_n = 1'b0;
    reg         sel   = 1'b0;
    reg  [3:0]  addr  = 4'd0;
    reg  [3:0]  wstrb = 4'b0000;
    reg  [31:0] wdata = 32'd0;
    wire [31:0] rdata;
    wire        ready;
    wire [5:0]  led_out;
    reg         btn_in = 1'b0;

    always #18.5 clk = ~clk; // ~27 MHz

    gpio dut (
        .clk     (clk),
        .rst_n   (rst_n),
        .sel     (sel),
        .addr    (addr),
        .wstrb   (wstrb),
        .wdata   (wdata),
        .rdata   (rdata),
        .ready   (ready),
        .led_out (led_out),
        .btn_in  (btn_in)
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

        // 1. GPIO_OUT (+0x00)
        mmio_write(4'h0, 32'h0000_0015); // 010101
        if (led_out !== 6'b010101) begin
            $display("ERRO GPIO_OUT: esperado 010101, obtido %06b", led_out);
            errors = errors + 1;
        end
        mmio_read(4'h0, rd);
        if (rd !== 32'h0000_0015) begin
            $display("ERRO leitura GPIO_OUT: esperado 00000015, obtido %08h", rd);
            errors = errors + 1;
        end

        // 2. GPIO_SET (+0x08)
        mmio_write(4'h8, 32'h0000_0022); // seta bits 5 e 1 -> 110111
        if (led_out !== 6'b110111) begin
            $display("ERRO GPIO_SET: esperado 110111, obtido %06b", led_out);
            errors = errors + 1;
        end

        // 3. GPIO_CLR (+0x0C)
        mmio_write(4'hC, 32'h0000_0011); // limpa bits 4 e 0 -> 100110
        if (led_out !== 6'b100110) begin
            $display("ERRO GPIO_CLR: esperado 100110, obtido %06b", led_out);
            errors = errors + 1;
        end

        // 4. GPIO_IN (+0x04) com sincronizador de 2 ciclos
        btn_in = 1'b1;
        repeat (3) @(posedge clk);
        mmio_read(4'h4, rd);
        if (rd !== 32'h0000_0001) begin
            $display("ERRO GPIO_IN=1: esperado 00000001, obtido %08h", rd);
            errors = errors + 1;
        end

        btn_in = 1'b0;
        repeat (3) @(posedge clk);
        mmio_read(4'h4, rd);
        if (rd !== 32'h0000_0000) begin
            $display("ERRO GPIO_IN=0: esperado 00000000, obtido %08h", rd);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("PASS: tb_gpio (GPIO_OUT, GPIO_SET, GPIO_CLR, GPIO_IN validados)");
        else
            $display("FAIL: tb_gpio (%0d erros)", errors);

        $finish;
    end
endmodule
