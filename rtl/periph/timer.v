module timer (
    input  wire        clk,
    input  wire        rst_n,
    // Interface MMIO (base 0x1000_2000)
    input  wire        sel,
    input  wire [3:0]  addr,   // mem_addr[3:0]
    input  wire [3:0]  wstrb,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata,
    output reg         ready,
    // Saida de interrupcao (Fase 2)
    output wire        timer_irq
);

    wire [1:0] reg_idx = addr[3:2];
    wire       wr_en   = sel && !ready && (wstrb != 4'b0000);
    wire       rd_en   = sel && !ready && (wstrb == 4'b0000);

    reg        ctrl_en;
    reg        ctrl_auto_reload;
    reg        ctrl_irq_en;
    reg [31:0] cnt;
    reg [31:0] cmp;
    reg        match_flag;

    assign timer_irq = match_flag && ctrl_irq_en;

    always @(posedge clk) begin
        if (!rst_n) begin
            ready            <= 1'b0;
            rdata            <= 32'h0000_0000;
            ctrl_en          <= 1'b0;
            ctrl_auto_reload <= 1'b0;
            ctrl_irq_en      <= 1'b0;
            cnt              <= 32'h0000_0000;
            cmp              <= 32'hFFFF_FFFF;
            match_flag       <= 1'b0;
        end else begin
            ready <= sel && !ready;

            // Contagem de 32 bits @ SYS_CLK (27 MHz)
            if (ctrl_en) begin
                if (cnt == cmp) begin
                    match_flag <= 1'b1;
                    if (ctrl_auto_reload)
                        cnt <= 32'h0000_0000;
                    else
                        cnt <= cnt + 32'd1;
                end else begin
                    cnt <= cnt + 32'd1;
                end
            end

            // Escrita MMIO (tem prioridade sobre a contagem no mesmo ciclo)
            if (wr_en) begin
                case (reg_idx)
                    2'b00: begin // +0x00 TIMER_CTRL
                        if (wstrb[0]) begin
                            ctrl_en          <= wdata[0];
                            ctrl_auto_reload <= wdata[1];
                            ctrl_irq_en      <= wdata[2];
                        end
                    end
                    2'b01: begin // +0x04 TIMER_CNT
                        if (wstrb[0]) cnt[7:0]   <= wdata[7:0];
                        if (wstrb[1]) cnt[15:8]  <= wdata[15:8];
                        if (wstrb[2]) cnt[23:16] <= wdata[23:16];
                        if (wstrb[3]) cnt[31:24] <= wdata[31:24];
                    end
                    2'b10: begin // +0x08 TIMER_CMP
                        if (wstrb[0]) cmp[7:0]   <= wdata[7:0];
                        if (wstrb[1]) cmp[15:8]  <= wdata[15:8];
                        if (wstrb[2]) cmp[23:16] <= wdata[23:16];
                        if (wstrb[3]) cmp[31:24] <= wdata[31:24];
                    end
                    2'b11: begin // +0x0C TIMER_STATUS (W1C)
                        if (wstrb[0] && wdata[0])
                            match_flag <= 1'b0;
                    end
                endcase
            end

            // Leitura MMIO
            if (rd_en) begin
                case (reg_idx)
                    2'b00: rdata <= {29'd0, ctrl_irq_en, ctrl_auto_reload, ctrl_en};
                    2'b01: rdata <= cnt;
                    2'b10: rdata <= cmp;
                    2'b11: rdata <= {31'd0, match_flag};
                endcase
            end
        end
    end

endmodule
