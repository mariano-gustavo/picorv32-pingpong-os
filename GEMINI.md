# Contexto do Projeto: SoC PicoRV32 na Sipeed Tang Nano 9K

## Hardware e FPGA
- **Placa:** Sipeed Tang Nano 9K (FPGA Gowin GW1NR-9, oscilador 27 MHz, 6 LEDs, 2 botões, USB-UART via BL702).
- **CPU:** Soft-core `picorv32` (`picorv32.v`) usando interface de memória nativa (`mem_valid`, `mem_ready`, `mem_addr`, `mem_wdata`, `mem_wstrb`, `mem_rdata`).
- **Parâmetros da CPU:**
  - `PROGADDR_RESET = 32'h0000_0000`
  - `STACKADDR = 32'h0000_2000` (topo dos 8 KB de BSRAM)
  - `COMPRESSED_ISA = 1`, `ENABLE_MUL = 1`, `ENABLE_DIV = 1`

## Memória e Barramento
- **SRAM interna (`sram.v`):** 8 KB (2048 palavras de 32 bits) mapeada a partir de `0x0000_0000`, inicializada com `$readmemh("firmware.hex", ram_block)`.
- **Atenção:** `sram.v` deve usar `wre[3:0]` conectado ao `mem_wstrb` para suportar escritas de byte/halfword (`sb`/`sh`) geradas por C e Rust, e `ad[10:0]` conectado a `mem_addr[12:2]`.
- **Periféricos (MMIO):** Mapear a partir de `0x1000_0000` em blocos de 4 KB (`GPIO`, `UART`, `Timer`, `IRQ`).
- **Referência completa de hardware:** Consultar [docs/hardware.md](docs/hardware.md) para pinagem da Tang Nano 9K, mapa de memória completo, registradores MMIO e roadmap das Fases 1 e 2.

## Estrutura de Diretórios
- `rtl/` — Verilog sintetizável (`rtl/cpu/picorv32.v`, `rtl/mem/sram.v`, `rtl/periph/`, e futuro `rtl/soc_top.v`).
- `fpga/` — Projeto Gowin EDA para a Tang Nano 9K e `fpga/constraints/` (`.cst`, `.sdc`); `fpga/impl/` é ignorado no Git.
- `firmware/` — Projeto único em C bare-metal (`src/`, `inc/`, `tests/` para testes unitários no PC host com `gcc` nativo, `linker.ld`, `Makefile`; compilado com `riscv-none-elf-gcc` para `firmware/build/`).
- `sim/` — Testbenches de simulação RTL (`iverilog`/`vvp`; saídas em `sim/build/`).
- `scripts/` — Scripts auxiliares em Python (ex.: conversão `.bin` → `firmware.hex` em palavras de 32 bits).
- `docs/` — Documentação técnica do projeto (ex.: [docs/hardware.md](docs/hardware.md) com mapa de memória, pinagem e registradores MMIO).

## Responsabilidades do Agente
- **Propósito principal:** O objetivo deste projeto é que o **usuário pratique programação em C bare-metal** sobre um SoC RISC-V real.
- **Hardware (Verilog / FPGA):** Desenvolver, ajustar e validar o SoC em Verilog (`rtl/soc_top.v`, `rtl/mem/sram.v`, periféricos MMIO em `rtl/periph/` como LEDs, botões, UART, timers, etc.), constraints da Tang Nano 9K (`fpga/constraints/`) e testbenches de simulação (`sim/`), sempre quando solicitado.
- **Documentação de interface HW/SW:** Sempre que implementar ou alterar um periférico, documentar claramente o mapa de memória (endereços MMIO, bits de registradores, polaridade, timing/restrições) para que o usuário escreva o código em C que o controla.
- **Atualização do roadmap:** A cada validação concluída (em simulação ou na placa Tang Nano 9K), atualizar automaticamente a tabela de status e o roadmap de implementação em [docs/hardware.md](docs/hardware.md) (além do `## Objetivo Atual` neste arquivo).
- **Suporte à compilação e validação do C:** Auxiliar na infraestrutura de build (`Makefile`, `linker.ld`, `start.S`, scripts em `scripts/` para gerar `firmware.hex`), na execução de simulações (`iverilog`/`vvp`) com o firmware compilado e na depuração de erros de compilação, linkagem ou integração com o hardware.
- **Regra de aprendizado (C bare-metal):** **Não** implementar automaticamente a lógica da aplicação ou drivers em C (`firmware/src/*.c`), a menos que o usuário peça explicitamente. Priorizar revisão de código, explicações, dicas e diagnóstico de bugs para preservar a prática do usuário.

## Objetivo Atual
- Fase 1 (itens 1 e 2) validada na Tang Nano 9K: `sram.v` (`wre[3:0]`), `gpio.v`, `soc_top.v`, constraints `.cst`/`.sdc` e infraestrutura de build/simulação funcionando com firmware em C bare-metal acendendo os LEDs na placa.
- Próximos passos de hardware (quando solicitado): implementar `rtl/periph/uart.v` (`0x1000_1000`) e `rtl/periph/timer.v` (`0x1000_2000`), seguidos pelo controlador de IRQ na Fase 2.
