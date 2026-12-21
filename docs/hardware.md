# Manual de Referência de Hardware — SoC PicoRV32 (Tang Nano 9K)

Este documento define a arquitetura, o mapa de memória, os registradores MMIO e a pinagem do SoC RISC-V implementado na **Sipeed Tang Nano 9K** (Gowin GW1NR-9). Ele serve como referência oficial entre o hardware (Verilog) e o firmware em C bare-metal.

---

## 1. Visão Geral da CPU e Clock

- **FPGA:** Gowin GW1NR-LV9QN88PC6/I5 (Sipeed Tang Nano 9K)
- **Clock do Sistema (`SYS_CLK`):** `27 MHz` (período ≈ `37,037 ns`)
- **Reset:** Power-On Reset interno + botão físico `S1` (ativo-baixo)
- **CPU:** `picorv32` (interface de memória nativa)
- **Parâmetros Principais:**
  - `PROGADDR_RESET = 32'h0000_0000` *(Boot ROM)*
  - `STACKADDR = 32'h0001_2000` *(topo dos 8 KB de SRAM principal)*
  - `COMPRESSED_ISA = 1` (`RV32IMC`)
  - `ENABLE_MUL = 1`, `ENABLE_DIV = 1`
  - **Fase 2 (IRQ):** `ENABLE_IRQ = 1`, `ENABLE_IRQ_QREGS = 1`, `PROGADDR_IRQ = 32'h0000_0010`

---

## 2. Pinagem da Sipeed Tang Nano 9K

| Sinal | Pino FPGA | Padrão I/O | Polaridade Física | Uso no SoC |
| :--- | :---: | :---: | :---: | :--- |
| `clk` | `52` | `LVCMOS33` | Oscilador 27 MHz | Clock principal do SoC |
| `btn_s1_n` | `3` | `LVCMOS18` | Ativo-baixo (`0` = apertado) | Reset físico (`rst_n`) |
| `btn_s2_n` | `4` | `LVCMOS18` | Ativo-baixo (`0` = apertado) | Botão de usuário (`GPIO_IN[0]`) |
| `led_n[0..5]` | `10, 11, 13, 14, 15, 16` | `LVCMOS18` | Ativo-baixo (`0` = aceso) | LEDs on-board (`GPIO_OUT[5:0]`) |
| `uart_tx` | `17` | `LVCMOS33` | Idle = `1` | TX da FPGA → RX do BL702 (USB-UART) |
| `uart_rx` | `18` | `LVCMOS33` | Idle = `1` | RX da FPGA ← TX do BL702 (USB-UART) |

> **Nota sobre polaridade:** Nos pinos físicos da placa, os LEDs e botões são ativo-baixo. No `soc_top.v`, a inversão será tratada na borda do chip para que, no software em C, **`1` = LED aceso** e **`1` = botão pressionado**.

---

## 3. Mapa de Memória Global

Decodificação de endereços no barramento nativo do `picorv32`:
- `mem_addr[31:28] == 4'h0`: Memória interna (SRAM)
- `mem_addr[31:28] == 4'h1`: Periféricos MMIO (blocos fixos de 4 KB selecionados por `mem_addr[15:12]`)

| Faixa de Endereços | Tamanho | Periférico / Memória | Fase | Status |
| :--- | :---: | :--- | :---: | :---: |
| `0x0000_0000` – `0x0000_07FF` | 2 KB | **Boot ROM** (`bootrom.v`, `bootloader.hex`) | Fase 1 | Validado (sim + placa) |
| `0x0001_0000` – `0x0001_1FFF` | 8 KB | **SRAM Principal** (`sram.v`, aplicação) | Fase 1 | Validado (sim + placa) |
| `0x1000_0000` – `0x1000_0FFF` | 4 KB | **GPIO** (6 LEDs + Botão S2) | Fase 1 | Validado (sim + placa) |
| `0x1000_1000` – `0x1000_1FFF` | 4 KB | **UART** (USB-UART BL702) | Fase 1 | Validado (sim + placa) |
| `0x1000_2000` – `0x1000_2FFF` | 4 KB | **Timer / SysTick** (32-bit @ 27 MHz) | Fase 1 | Validado (sim + placa) |
| `0x1000_3000` – `0x1000_3FFF` | 4 KB | **Controlador de IRQ** | Fase 2 | Planejado |

> Todos os registradores MMIO são acessados em palavras de 32 bits alinhadas (`offset` múltiplo de 4 bytes). Bits marcados como *Reservado* retornam `0` na leitura e devem ser escritos como `0`. Endereços não mapeados completam a transação em 1 ciclo e retornam `0xDEAD_BEEF` na leitura (evitando travamento do barramento).

### 3.1 Tamanho Total e Distribuição da Memória do Sistema

- **Boot ROM (somente leitura):** **2 KB (2.048 bytes / 512 palavras de 32 bits)** em BSRAM dedicada (`0x0000_0000` – `0x0000_07FF`), inicializada com `bootloader.hex` na síntese.
- **Memória principal (SRAM unificada):** **8 KB (8.192 bytes / 2.048 palavras de 32 bits)** em BSRAM interna (`0x0001_0000` – `0x0001_1FFF`), onde o bootloader grava o `firmware.bin` recebido pela UART e salta para `0x0001_0000`.
- **Espaço MMIO (Periféricos):** **16 KB** alocados (`0x1000_0000` – `0x1000_3FFF`), divididos em 4 blocos de 4 KB (`GPIO`, `UART`, `Timer`, `IRQ`).

#### Distribuição Interna dos 8 KB de SRAM (`firmware/linker.ld`)

```text
0x0001_2000  +-----------------------------------+  <- _stack_top (STACKADDR)
             |              Stack                |
             |          (cresce para ↓)          |
             |                 v                 |
             |                                   |
             |           Espaço Livre            |
             |                                   |
_bss_end     +-----------------------------------+
             |  .bss / .sbss / COMMON            |  (zerado no boot por start.S)
_bss_start   +-----------------------------------+
             |  .data / .sdata                   |  (variáveis globais inicializadas)
             +-----------------------------------+
             |  .rodata / .srodata               |  (constantes e strings)
             +-----------------------------------+
             |  .text                            |  (código compilado em C)
             +-----------------------------------+
0x0001_0000  |  .text.start (_start)             |  <- Entrada da aplicacao
             +-----------------------------------+
```

> **Atenção em C bare-metal:** Como código, dados e *stack* compartilham os mesmos **8 KB**, evite arrays grandes na *stack* ou recursão profunda para não colidir com `.bss`/`.data` (*stack overflow*). O uso exato de `.text`, `.data` e `.bss` é exibido a cada compilação pelo `riscv-none-elf-size`.

---

## 4. Especificação dos Periféricos

### 4.1 Boot ROM (`0x0000_0000` – `0x0000_07FF`) e SRAM Interna (`0x0001_0000` – `0x0001_1FFF`) — Fase 1
- **Boot ROM (`bootrom.v`):** 2 KB (512 palavras de 32 bits, somente leitura), inicializada com `bootloader.hex`. Executa no reset (`PROGADDR_RESET`), aguarda até 3 s (`Timer`) pelo handshake UART `0x55 0xAA` (`115200 8N1`), valida tamanho (`<= 8192`) e **CRC-16/CCITT-FALSE** (`0x1021`, init `0xFFFF`), grava o `firmware.bin` em `0x0001_0000` e salta para a aplicação (ou salta automaticamente no timeout se já houver firmware válido na SRAM).
- **SRAM Principal (`sram.v`):** 8 KB (2048 palavras de 32 bits), `ad[10:0] = mem_addr[12:2]`, escrita por byte `wre[3:0] = mem_wstrb[3:0]` (`sb`, `sh`, `sw`).

---

### 4.2 GPIO (`0x1000_0000`) — Fase 1

Controla os 6 LEDs on-board e lê o botão `S2` (com sincronizador de 2 flip-flops contra metaestabilidade).

| Offset | Nome | Acesso | Reset | Descrição |
| :---: | :--- | :---: | :---: | :--- |
| `+0x00` | `GPIO_OUT` | R/W | `0x0000_0000` | Bits `[5:0]` controlam `LED[5:0]` (`1` = aceso, `0` = apagado) |
| `+0x04` | `GPIO_IN` | RO | `0x0000_0000` | Bit `[0]` = estado do botão `S2` (`1` = pressionado, `0` = solto) |
| `+0x08` | `GPIO_SET` | WO | — | Escrever `1` nos bits `[5:0]` seta os respectivos bits em `GPIO_OUT` |
| `+0x0C` | `GPIO_CLR` | WO | — | Escrever `1` nos bits `[5:0]` limpa os respectivos bits em `GPIO_OUT` |

---

### 4.3 UART (`0x1000_1000`) — Fase 1

Interface serial assíncrona **8N1** (8 bits de dados, sem paridade, 1 stop bit) conectada à ponte USB-UART BL702.

| Offset | Nome | Acesso | Reset | Descrição |
| :---: | :--- | :---: | :---: | :--- |
| `+0x00` | `UART_DATA` | R/W | `0x0000_0000` | **Escrita:** inicia transmissão do byte `[7:0]` (ignorar se `TX_BUSY=1`).<br>**Leitura:** retorna último byte recebido `[7:0]` e limpa `RX_VALID`. |
| `+0x04` | `UART_STATUS` | RO | `0x0000_0000` | `[0]` `TX_BUSY` (`1` = transmissor ocupado)<br>`[1]` `RX_VALID` (`1` = byte recebido pronto para leitura)<br>`[2]` `RX_OVERRUN` (`1` = novo byte chegou antes da leitura anterior; limpo ao ler `UART_DATA`) |
| `+0x08` | `UART_DIV` | R/W | `234` (`0xEA`) | Divisor de baud rate: `UART_DIV = SYS_CLK / baud_rate`.<br>Padrão: `27_000_000 / 115_200 ≈ 234` (erro ~0,16%). |

---

### 4.4 Timer / SysTick (`0x1000_2000`) — Fase 1

Contador crescente de 32 bits sincronizado ao clock de `27 MHz` (overflow completo a cada ~159 segundos).

| Offset | Nome | Acesso | Reset | Descrição |
| :---: | :--- | :---: | :---: | :--- |
| `+0x00` | `TIMER_CTRL` | R/W | `0x0000_0000` | `[0]` `EN`: `1` habilita a contagem<br>`[1]` `AUTO_RELOAD`: `1` zera `TIMER_CNT` automaticamente ao atingir `TIMER_CMP`<br>`[2]` `IRQ_EN`: *(Fase 2)* `1` gera pulso de IRQ quando ocorre match |
| `+0x04` | `TIMER_CNT` | R/W | `0x0000_0000` | Valor atual do contador de 32 bits |
| `+0x08` | `TIMER_CMP` | R/W | `0xFFFF_FFFF` | Valor de comparação (*match*) |
| `+0x0C` | `TIMER_STATUS` | R/W1C | `0x0000_0000` | `[0]` `MATCH`: vai para `1` quando `TIMER_CNT == TIMER_CMP`. Escrever `1` limpa a flag (*Write-1-to-Clear*). |

> **Dica de cálculo para firmware:** `1 ms = 27_000` ciclos (`TIMER_CMP = 26999` com `AUTO_RELOAD = 1`); `1 us = 27` ciclos.

---

### 4.5 Controlador de Interrupções (`0x1000_3000`) — Fase 2

Integra os periféricos do SoC às entradas `irq[31:0]` do `picorv32` (`ENABLE_IRQ = 1`, `PROGADDR_IRQ = 32'h0000_0010`).

#### Mapeamento das Linhas `irq[31:0]` no `picorv32`

| Bit `irq` | Origem | Tipo | Observação |
| :---: | :--- | :---: | :--- |
| `irq[0]` | Timer interno do `picorv32` | Interno | Reservado pela CPU |
| `irq[1]` | `EBREAK` / `ECALL` / Instrução ilegal | Interno | Reservado pela CPU |
| `irq[2]` | Erro de barramento / acesso desalinhado | Interno | Reservado pela CPU |
| `irq[3]` | **Timer Match** (`0x1000_2000`) | Externo | Disparado quando `TIMER_STATUS.MATCH` ativa com `IRQ_EN=1` |
| `irq[4]` | **UART RX** (`0x1000_1000`) | Externo | Disparado quando um novo byte completa recepção (`RX_VALID`) |
| `irq[5]` | **Botão S2** (`0x1000_0000`) | Externo | Disparado na borda de pressionamento de `S2` |

#### Registradores MMIO do Controlador de IRQ

| Offset | Nome | Acesso | Reset | Descrição |
| :---: | :--- | :---: | :---: | :--- |
| `+0x00` | `IRQ_PENDING` | R/W1C | `0x0000_0000` | Bits pendentes das fontes externas: `[0]` Timer, `[1]` UART RX, `[2]` Botão S2. Escrever `1` limpa a pendência. |
| `+0x04` | `IRQ_ENABLE` | R/W | `0x0000_0000` | Habilitação por fonte externa: `[0]` Timer, `[1]` UART RX, `[2]` Botão S2 (`1` = habilitada). |

---

## 5. Roadmap de Implementação de Hardware

- **Fase 1 (Base do SoC + Periféricos por Polling):**
  - [x] Atualizar `rtl/mem/sram.v` para suportar `wre[3:0]` (`mem_wstrb`) + testbench `sim/tb_sram.v` *(validado em simulação e na Tang Nano 9K)*.
  - [x] Implementar `rtl/periph/gpio.v` e `rtl/soc_top.v` (CPU + SRAM + GPIO) + constraints da Tang Nano 9K (`fpga/constraints/`) *(validado em simulação e na Tang Nano 9K)*.
  - [x] Implementar `rtl/periph/uart.v` (TX/RX 8N1) + testbench `sim/tb_uart.v` *(validado em simulação e na Tang Nano 9K)*.
  - [x] Implementar `rtl/periph/timer.v` (32-bit com `AUTO_RELOAD` e `MATCH`) + testbench `sim/tb_timer.v` *(validado em simulação e na Tang Nano 9K)*.
- **Fase 2 (Interrupções):**
  - [ ] Habilitar `ENABLE_IRQ = 1` no `picorv32` em `rtl/soc_top.v`, implementar `rtl/periph/irq_ctrl.v` e conectar Timer, UART RX e Botão S2 + testbench de IRQ.
