module sram #(
    parameter INIT_FILE = "firmware.hex"
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        sel,
    input  wire [3:0]  wre,
    input  wire [10:0] ad,
    input  wire [31:0] din,
    output reg  [31:0] dout,
    output reg         ready
);

    // 8 KB = 2048 palavras de 32 bits
    // Separado do bloco de reset para garantir inferência de BSRAM no Gowin EDA
    reg [31:0] ram_block [0:2047];

    initial begin
        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, ram_block);
        end
    end

    wire access_en = sel && !ready;

    always @(posedge clk) begin
        if (access_en) begin
            if (wre[0]) ram_block[ad][7:0]   <= din[7:0];
            if (wre[1]) ram_block[ad][15:8]  <= din[15:8];
            if (wre[2]) ram_block[ad][23:16] <= din[23:16];
            if (wre[3]) ram_block[ad][31:24] <= din[31:24];
            dout <= ram_block[ad];
        end
    end

    always @(posedge clk) begin
        if (!rst_n)
            ready <= 1'b0;
        else
            ready <= access_en;
    end

endmodule
