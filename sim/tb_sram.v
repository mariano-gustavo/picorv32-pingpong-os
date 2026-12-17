`timescale 1ns / 1ps

module tb_sram;
    reg         clk = 1'b0;
    reg         rst_n = 1'b0;
    reg         sel = 1'b0;
    reg  [3:0]  wre = 4'b0000;
    reg  [10:0] ad  = 11'd0;
    reg  [31:0] din = 32'd0;
    wire [31:0] dout;
    wire        ready;

    always #18.5 clk = ~clk; // ~27 MHz

    sram #(.INIT_FILE("")) dut (
        .clk   (clk),
        .rst_n (rst_n),
        .sel   (sel),
        .wre   (wre),
        .ad    (ad),
        .din   (din),
        .dout  (dout),
        .ready (ready)
    );

    task write_mem(input [10:0] addr, input [31:0] data, input [3:0] strb);
        begin
            @(negedge clk);
            sel = 1'b1;
            ad  = addr;
            din = data;
            wre = strb;
            @(posedge clk);
            while (!ready) @(posedge clk);
            @(negedge clk);
            sel = 1'b0;
            wre = 4'b0000;
        end
    endtask

    task read_mem(input [10:0] addr, output [31:0] data);
        begin
            @(negedge clk);
            sel = 1'b1;
            ad  = addr;
            wre = 4'b0000;
            @(posedge clk);
            while (!ready) @(posedge clk);
            data = dout;
            @(negedge clk);
            sel = 1'b0;
        end
    endtask

    reg [31:0] rd;
    integer errors = 0;

    initial begin
        #50;
        rst_n = 1'b1;

        // 1. Escrita completa 32-bit (sw)
        write_mem(11'd10, 32'h1122_3344, 4'b1111);
        read_mem(11'd10, rd);
        if (rd !== 32'h1122_3344) begin
            $display("ERRO sw: esperado 11223344, lido %08h", rd);
            errors = errors + 1;
        end

        // 2. Escrita de byte 0 (sb)
        write_mem(11'd10, 32'h0000_00AA, 4'b0001);
        read_mem(11'd10, rd);
        if (rd !== 32'h1122_33AA) begin
            $display("ERRO sb[0]: esperado 112233AA, lido %08h", rd);
            errors = errors + 1;
        end

        // 3. Escrita de byte 2 (sb)
        write_mem(11'd10, 32'h00BB_0000, 4'b0100);
        read_mem(11'd10, rd);
        if (rd !== 32'h11BB_33AA) begin
            $display("ERRO sb[2]: esperado 11BB33AA, lido %08h", rd);
            errors = errors + 1;
        end

        // 4. Escrita de halfword superior (sh)
        write_mem(11'd10, 32'hCAFE_0000, 4'b1100);
        read_mem(11'd10, rd);
        if (rd !== 32'hCAFE_33AA) begin
            $display("ERRO sh[3:2]: esperado CAFE33AA, lido %08h", rd);
            errors = errors + 1;
        end

        if (errors == 0)
            $display("PASS: tb_sram (sw, sb, sh validados sem erros)");
        else
            $display("FAIL: tb_sram (%0d erros)", errors);

        $finish;
    end
endmodule
