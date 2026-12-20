# SoC PicoRV32 na Sipeed Tang Nano 9K — Bare-Metal C & Mini-RTOS (PingPongOS)

Projeto educacional de um **SoC RISC-V (`RV32IMC`)** baseado no soft-core **PicoRV32** implementado na FPGA **Sipeed Tang Nano 9K** (Gowin GW1NR-9), com foco na prática de **programação em C bare-metal** e no desenvolvimento incremental de um **mini-RTOS inspirado no PingPongOS** (Prof. Carlos Maziero).

---

## Objetivos do Projeto

1. **Hardware (FPGA / Verilog):** construir e validar, de forma incremental, um SoC funcional sobre a Tang Nano 9K com SRAM interna (8 KB), periféricos MMIO (`GPIO`, `UART`, `Timer`) e suporte a interrupções (`IRQ`).
2. **C Bare-Metal:** praticar programação de baixo nível sem biblioteca padrão de SO (*freestanding*), envolvendo *linker scripts*, código de *startup* (`start.S`), acesso a registradores mapeados em memória (`volatile` / MMIO) e integração com Assembly RISC-V.
3. **Sistemas Operacionais (PingPongOS):** implementar do zero, em hardware real, os mecanismos clássicos de um núcleo de SO — filas genéricas (`P0`), troca de contexto cooperativa em RISC-V (`P1`), gestão de tarefas (`P2`), escalonamento/dispatcher (`P3+`) e preempção por interrupção de timer na Fase 2.
4. **Validação em Múltiplas Camadas:** testar lógica independente de hardware no **PC host** (`gcc` nativo), validar o SoC completo em **simulação RTL** (`iverilog`/`vvp`/GTKWave) e executar na **placa real** (Gowin EDA).

---

## Metodologia e Uso de IA

Este projeto utiliza assistência de IA de forma delimitada (regras documentadas em [GEMINI.md](GEMINI.md)) para maximizar o aprendizado prático em **C bare-metal** e **Sistemas Operacionais**:

- **Desenvolvido pelo autor:** implementação da lógica em C bare-metal, estruturas de dados e núcleo do mini-RTOS (filas, gestão de tarefas, escalonamento, drivers e aplicações).
- **Apoio da IA:** implementação e validação dos módulos de hardware do SoC em Verilog (`rtl/`, constraints da Tang Nano 9K e testbenches em `sim/`), infraestrutura de build/scripts (`Makefile`, `linker.ld`, conversão `.hex`), documentação técnica e revisão/depuração de código como mentoria.

---

## Visão Geral do Hardware

- **Placa:** Sipeed Tang Nano 9K (`GW1NR-LV9QN88PC6/I5`, clock `27 MHz`, 6 LEDs, 2 botões, USB-UART via BL702).
- **CPU:** `picorv32` (`RV32IMC`, `ENABLE_MUL=1`, `ENABLE_DIV=1`).
- **Memória:** 8 KB de SRAM unificada em BSRAM (`0x0000_0000` – `0x0000_1FFF`, *stack* em `0x0000_2000`).
- **Periféricos MMIO (blocos de 4 KB a partir de `0x1000_0000`):**
  - `0x1000_0000` — **GPIO** (6 LEDs + Botão `S2`) — *Validado (sim + placa)*
  - `0x1000_1000` — **UART** (USB-UART BL702) — *Validado (sim)*
  - `0x1000_2000` — **Timer / SysTick** (32-bit @ 27 MHz) — *Validado (sim)*
  - `0x1000_3000` — **Controlador de IRQ** — *Planejado (Fase 2)*

Documentação completa de pinagem, mapa de memória e registradores: **[docs/hardware.md](docs/hardware.md)** (esquemático da placa em [docs/Tang_Nano_9k_3672_Schematic.pdf](docs/Tang_Nano_9k_3672_Schematic.pdf)).

---

## Estrutura de Diretórios

```text
softcore-picorvv32/
├── rtl/                 # Verilog sintetizavel (soc_top.v, cpu/, mem/, periph/)
├── fpga/                # Projeto Gowin EDA (tang_nano_9k/) e constraints (.cst, .sdc)
├── firmware/            # Firmware bare-metal em C/ASM (src/, inc/, linker.ld, Makefile)
│   └── tests/           # Testes unitarios no PC host (gcc nativo, independente de RISC-V)
├── sim/                 # Testbenches de simulacao RTL (tb_sram.v, tb_gpio.v, tb_soc.v)
├── scripts/             # Scripts auxiliares (build_fw.ps1, bin2hex.ps1/.py, run_host_test.ps1)
├── docs/                # Manual de referencia de hardware e esquematico da placa
├── Makefile             # Orquestracao de build do firmware e simulacao (iverilog/GTKWave)
└── README.md
```

---

## Como Compilar, Simular e Gravar

### Pré-requisitos
- **Toolchain RISC-V:** `riscv-none-elf-gcc` (ex.: xPack GNU RISC-V Embedded GCC)
- **Simulação RTL:** `iverilog`, `vvp` e `gtkwave`
- **Síntese FPGA:** Gowin EDA IDE
- **Testes no PC Host (opcional):** `gcc` nativo (ex.: Cygwin/MinGW)

### 1. Compilar firmware C bare-metal (gera `firmware/build/firmware.hex` e copia para `fpga/tang_nano_9k/`)
```powershell
powershell -ExecutionPolicy Bypass -File scripts/build_fw.ps1
# ou: make fw
```

### 2. Compilar e simular o SoC completo no `iverilog`
```powershell
powershell -ExecutionPolicy Bypass -File scripts/build_fw.ps1 -Sim
# ou: make
```

### 3. Rodar testes unitários no PC Host (ex.: P0 — fila genérica `testafila.c`)
```powershell
make -C firmware/tests TEST=testafila SRCS="../src/queue.c"
```

### 4. Gravar na Sipeed Tang Nano 9K
1. Abra `fpga/tang_nano_9k/tang_nano_9k.gprj` no **Gowin EDA**.
2. Execute **Synthesize** → **Place & Route**.
3. Grave o bitstream (`fpga/tang_nano_9k/impl/pnr/tang_nano_9k.fs`) via **Program Device** (`SRAM Program` para testes rápidos ou `embFlash` para gravação permanente).

---

## Progresso Atual

- **Hardware:** `sram.v` (`wre[3:0]`), `gpio.v` e `soc_top.v` validados na Tang Nano 9K; `uart.v` (`0x1000_1000`) e `timer.v` (`0x1000_2000`) implementados e validados em simulação (`iverilog`).
- **Firmware / Mini-RTOS (PingPongOS):**
  - [x] **P0** — Fila genérica circular duplamente encadeada (`queue.h` / `queue.c`) validada no host (`testafila.c`).
  - [x] **P1/P2** — Troca de contexto cooperativa em RISC-V (`context.S` + `task_trampoline`) e gestão básica de tarefas (`ppos_core.c`) validadas na placa.
  - [x] **P3** — Dispatcher, escalonador FCFS e `task_yield()` validados na Tang Nano 9K com tarefas cooperativas nos LEDs.
  - [ ] **Próximos passos:** `UART` (`0x1000_1000`), `Timer` (`0x1000_2000`), escalonamento por prioridades (`P4`) e interrupções (`IRQ`, Fase 2).
