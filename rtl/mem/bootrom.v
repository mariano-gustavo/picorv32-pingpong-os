module bootrom #(
    parameter INIT_FILE = "bootloader.hex"
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        sel,
    input  wire [8:0]  ad,    // 512 palavras de 32 bits = 2 KB (mem_addr[10:2])
    output reg  [31:0] dout,
    output reg         ready
);

    // 2 KB = 512 palavras de 32 bits (somente leitura, inferência de BSRAM)
    reg [31:0] rom_block [0:511];

    initial begin
        if (INIT_FILE != "") begin
            $readmemh(INIT_FILE, rom_block);
        end
    end

    wire access_en = sel && !ready;

    always @(posedge clk) begin
        if (access_en) begin
            dout <= rom_block[ad];
        end
    end

    always @(posedge clk) begin
        if (!rst_n)
            ready <= 1'b0;
        else
            ready <= access_en;
    end

endmodule
