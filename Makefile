# Estrutura de diretorios
RTL       = rtl
SIM       = sim
SIM_BUILD = sim/build

# Arquivos RTL e Testbench
RTL_SRCS  = $(RTL)/soc_top.v $(RTL)/cpu/picorv32.v $(RTL)/mem/bootrom.v $(RTL)/mem/sram.v $(RTL)/periph/gpio.v $(RTL)/periph/uart.v $(RTL)/periph/timer.v
TB_FILE   = $(SIM)/tb_soc.v
OUTPUT    = $(SIM_BUILD)/soc.vvp
VCD_FILE  = $(SIM_BUILD)/soc.vcd

.PHONY: all boot fw upload compile run wave test clean

# Alvo padrao: compila bootloader, firmware C, compila RTL, roda simulacao e abre GTKWave
all: boot fw compile run wave

# Compila o bootloader (Boot ROM 2 KB) -> bootloader/build/bootloader.hex
boot:
	$(MAKE) -C bootloader

# Compila o firmware bare-metal C -> firmware/build/firmware.bin / .hex
fw:
	$(MAKE) -C firmware

# Envia firmware/build/firmware.bin para a placa via UART (ex.: make upload PORT=COM5)
upload: fw
	powershell -ExecutionPolicy Bypass -File scripts/upload_uart.ps1 -Port $(PORT)

# Compila a simulacao do SoC com Icarus Verilog
compile:
	powershell -Command "New-Item -ItemType Directory -Force -Path '$(SIM_BUILD)' | Out-Null"
	iverilog -o $(OUTPUT) $(TB_FILE) $(RTL_SRCS)

# Executa a simulacao
run:
	vvp $(OUTPUT)

# Abre as formas de onda no GTKWave
wave:
	gtkwave $(VCD_FILE)

# Roda os testbenches unitarios (SRAM, GPIO, UART e Timer)
test:
	powershell -Command "New-Item -ItemType Directory -Force -Path '$(SIM_BUILD)' | Out-Null"
	iverilog -o $(SIM_BUILD)/tb_sram.vvp $(SIM)/tb_sram.v $(RTL)/mem/sram.v
	vvp $(SIM_BUILD)/tb_sram.vvp
	iverilog -o $(SIM_BUILD)/tb_gpio.vvp $(SIM)/tb_gpio.v $(RTL)/periph/gpio.v
	vvp $(SIM_BUILD)/tb_gpio.vvp
	iverilog -o $(SIM_BUILD)/tb_uart.vvp $(SIM)/tb_uart.v $(RTL)/periph/uart.v
	vvp $(SIM_BUILD)/tb_uart.vvp
	iverilog -o $(SIM_BUILD)/tb_timer.vvp $(SIM)/tb_timer.v $(RTL)/periph/timer.v
	vvp $(SIM_BUILD)/tb_timer.vvp

# Limpa artefatos de build do firmware e simulacao
clean:
	$(MAKE) -C firmware clean
	powershell -Command "if (Test-Path '$(SIM_BUILD)') { Remove-Item -Recurse -Force '$(SIM_BUILD)' }"
