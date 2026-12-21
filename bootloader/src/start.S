/* Startup do Bootloader RISC-V (executa da Boot ROM em 0x0000_0000) */
.section .text.start
.global _start

_start:
    /* Stack no topo da SRAM (0x0001_2000) */
    la sp, _stack_top

    /* Zera .bss do bootloader (0x0001_1C00+) */
    la t0, _bss_start
    la t1, _bss_end
1:
    bgeu t0, t1, 2f
    sw zero, 0(t0)
    addi t0, t0, 4
    j 1b

2:
    call main

3:
    j 3b
