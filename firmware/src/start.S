/* Startup minimo RISC-V (RV32IMC) para o SoC PicoRV32 */
.section .text.start
.global _start

_start:
    /* Inicializa o Stack Pointer no topo dos 8 KB de SRAM (0x0000_2000) */
    la sp, _stack_top

    /* Zera a secao .bss */
    la t0, _bss_start
    la t1, _bss_end
1:
    bgeu t0, t1, 2f
    sw zero, 0(t0)
    addi t0, t0, 4
    j 1b

2:
    /* Chama main() em C */
    call main

    /* Trava aqui caso main() retorne */
3:
    j 3b
