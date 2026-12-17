module gpio (
    input  wire        clk,
    input  wire        rst_n,
    // Interface MMIO (base 0x1000_0000)
    input  wire        sel,
    input  wire [3:0]  addr,   // mem_addr[3:0]
    input  wire [3:0]  wstrb,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata,
    output reg         ready,
    // Pinos lógicos (ativo-alto internamente; inversão feita no soc_top)
    output reg  [5:0]  led_out,
    input  wire        btn_in
);

    // Sincronizador de 2 estágios para o botão S2 (evita metaestabilidade)
    reg btn_sync_0;
    reg btn_sync_1;

    always @(posedge clk) begin
        if (!rst_n) begin
            btn_sync_0 <= 1'b0;
            btn_sync_1 <= 1'b0;
        end else begin
            btn_sync_0 <= btn_in;
            btn_sync_1 <= btn_sync_0;
        end
    end

    wire [1:0] reg_idx = addr[3:2];
    wire       wr_en   = sel && !ready && (wstrb != 4'b0000);
    wire       rd_en   = sel && !ready && (wstrb == 4'b0000);

    always @(posedge clk) begin
        if (!rst_n) begin
            ready   <= 1'b0;
            rdata   <= 32'h0000_0000;
            led_out <= 6'b000000;
        end else begin
            ready <= sel && !ready;

            // Escrita nos registradores MMIO (usa byte 0, wstrb[0])
            if (wr_en && wstrb[0]) begin
                case (reg_idx)
                    2'b00: led_out <= wdata[5:0];             // +0x00 GPIO_OUT
                    2'b10: led_out <= led_out |  wdata[5:0];  // +0x08 GPIO_SET
                    2'b11: led_out <= led_out & ~wdata[5:0];  // +0x0C GPIO_CLR
                    default: ;
                endcase
            end

            // Leitura dos registradores MMIO
            if (rd_en) begin
                case (reg_idx)
                    2'b00: rdata <= {26'd0, led_out};         // +0x00 GPIO_OUT
                    2'b01: rdata <= {31'd0, btn_sync_1};      // +0x04 GPIO_IN
                    default: rdata <= 32'h0000_0000;
                endcase
            end
        end
    end

endmodule
