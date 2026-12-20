module uart #(
    parameter DEFAULT_DIV = 16'd234 // 27 MHz / 115200 bps = 234.375 (~0.16% erro)
) (
    input  wire        clk,
    input  wire        rst_n,
    // Interface MMIO (base 0x1000_1000)
    input  wire        sel,
    input  wire [3:0]  addr,    // mem_addr[3:0]
    input  wire [3:0]  wstrb,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata,
    output reg         ready,
    // Pinos seriais 8N1 (idle = 1)
    output reg         uart_tx,
    input  wire        uart_rx,
    // Saida de interrupcao (Fase 2)
    output wire        rx_irq
);

    wire [1:0] reg_idx = addr[3:2];
    wire       wr_en   = sel && !ready && (wstrb != 4'b0000);
    wire       rd_en   = sel && !ready && (wstrb == 4'b0000);

    // Divisor de baud rate (minimo seguro = 2)
    reg [15:0] uart_div;
    wire [15:0] eff_div = (uart_div < 16'd2) ? 16'd2 : uart_div;

    // -------------------------------------------------------------------------
    // Transmissor (TX) 8N1
    // -------------------------------------------------------------------------
    reg        tx_busy;
    reg [15:0] tx_cnt;
    reg [3:0]  tx_bit_idx; // 0..9 (start, 8 dados, stop)
    reg [9:0]  tx_shift;

    // -------------------------------------------------------------------------
    // Receptor (RX) 8N1 com sincronizador de 2 flip-flops
    // -------------------------------------------------------------------------
    reg        rx_sync_0;
    reg        rx_sync_1;
    reg        rx_prev;

    reg        rx_active;
    reg [15:0] rx_cnt;
    reg [3:0]  rx_bit_idx; // 0..7 dados, 8 = stop
    reg [7:0]  rx_shift;

    reg [7:0]  rx_data;
    reg        rx_valid;
    reg        rx_overrun;

    assign rx_irq = rx_valid;

    always @(posedge clk) begin
        if (!rst_n) begin
            ready      <= 1'b0;
            rdata      <= 32'h0000_0000;
            uart_div   <= DEFAULT_DIV;

            uart_tx    <= 1'b1;
            tx_busy    <= 1'b0;
            tx_cnt     <= 16'd0;
            tx_bit_idx <= 4'd0;
            tx_shift   <= 10'h3FF;

            rx_sync_0  <= 1'b1;
            rx_sync_1  <= 1'b1;
            rx_prev    <= 1'b1;
            rx_active  <= 1'b0;
            rx_cnt     <= 16'd0;
            rx_bit_idx <= 4'd0;
            rx_shift   <= 8'd0;
            rx_data    <= 8'd0;
            rx_valid   <= 1'b0;
            rx_overrun <= 1'b0;
        end else begin
            ready <= sel && !ready;

            // Sincronizador RX
            rx_sync_0 <= uart_rx;
            rx_sync_1 <= rx_sync_0;
            rx_prev   <= rx_sync_1;

            // --- Maquina de estados TX ---
            if (tx_busy) begin
                if (tx_cnt == 16'd0) begin
                    if (tx_bit_idx == 4'd9) begin
                        tx_busy <= 1'b0;
                        uart_tx <= 1'b1;
                    end else begin
                        tx_bit_idx <= tx_bit_idx + 4'd1;
                        tx_shift   <= {1'b1, tx_shift[9:1]};
                        uart_tx    <= tx_shift[1];
                        tx_cnt     <= eff_div - 16'd1;
                    end
                end else begin
                    tx_cnt <= tx_cnt - 16'd1;
                end
            end

            // --- Maquina de estados RX ---
            if (!rx_active) begin
                // Borda de descida (start bit)
                if (rx_prev && !rx_sync_1) begin
                    rx_active  <= 1'b1;
                    rx_bit_idx <= 4'd0;
                    // Espera 1.5 bit-times para amostrar no meio do bit 0
                    rx_cnt     <= eff_div + (eff_div >> 1) - 16'd1;
                end
            end else begin
                if (rx_cnt == 16'd0) begin
                    if (rx_bit_idx < 4'd8) begin
                        rx_shift   <= {rx_sync_1, rx_shift[7:1]};
                        rx_bit_idx <= rx_bit_idx + 4'd1;
                        rx_cnt     <= eff_div - 16'd1;
                    end else begin
                        // Stop bit
                        rx_active <= 1'b0;
                        if (rx_sync_1) begin
                            if (rx_valid)
                                rx_overrun <= 1'b1;
                            rx_data  <= rx_shift;
                            rx_valid <= 1'b1;
                        end
                    end
                end else begin
                    rx_cnt <= rx_cnt - 16'd1;
                end
            end

            // --- Escrita MMIO ---
            if (wr_en) begin
                case (reg_idx)
                    2'b00: begin // +0x00 UART_DATA (inicia TX se livre)
                        if (wstrb[0] && !tx_busy) begin
                            tx_shift   <= {1'b1, wdata[7:0], 1'b0}; // stop, D7..D0, start
                            uart_tx    <= 1'b0;                     // start bit imediato
                            tx_busy    <= 1'b1;
                            tx_bit_idx <= 4'd0;
                            tx_cnt     <= eff_div - 16'd1;
                        end
                    end
                    2'b10: begin // +0x08 UART_DIV
                        if (wstrb[0]) uart_div[7:0]  <= wdata[7:0];
                        if (wstrb[1]) uart_div[15:8] <= wdata[15:8];
                    end
                    default: ;
                endcase
            end

            // --- Leitura MMIO ---
            if (rd_en) begin
                case (reg_idx)
                    2'b00: begin // +0x00 UART_DATA (limpa RX_VALID e RX_OVERRUN)
                        rdata      <= {24'd0, rx_data};
                        rx_valid   <= 1'b0;
                        rx_overrun <= 1'b0;
                    end
                    2'b01: begin // +0x04 UART_STATUS
                        rdata <= {29'd0, rx_overrun, rx_valid, tx_busy};
                    end
                    2'b10: begin // +0x08 UART_DIV
                        rdata <= {16'd0, uart_div};
                    end
                    default: rdata <= 32'h0000_0000;
                endcase
            end
        end
    end

endmodule
