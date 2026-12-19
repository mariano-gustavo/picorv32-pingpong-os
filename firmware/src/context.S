/*
 * Troca de contexto cooperativa para RISC-V 32-bit (RV32IMC / ABI ilp32)
 *
 * Assinatura em C (firmware/inc/context.h):
 *   void switch_context(uint32_t *prev_sp, uint32_t *next_sp);
 *
 * Argumentos pela ABI RISC-V:
 *   a0 = prev_sp (endereco do campo sp do TCB da tarefa atual)
 *   a1 = next_sp (endereco do campo sp do TCB da proxima tarefa)
 *
 * Layout do stack frame (13 registradores callee-saved = 52 bytes):
 *   sp +  0 : ra
 *   sp +  4 : s0
 *   sp +  8 : s1
 *   sp + 12 : s2
 *   sp + 16 : s3
 *   sp + 20 : s4
 *   sp + 24 : s5
 *   sp + 28 : s6
 *   sp + 32 : s7
 *   sp + 36 : s8
 *   sp + 40 : s9
 *   sp + 44 : s10
 *   sp + 48 : s11
 */

.section .text
.global switch_context
.align 2

switch_context:
    /* 1. Salva os registradores callee-saved na pilha da tarefa atual */
    addi sp, sp, -52
    sw   ra,   0(sp)
    sw   s0,   4(sp)
    sw   s1,   8(sp)
    sw   s2,  12(sp)
    sw   s3,  16(sp)
    sw   s4,  20(sp)
    sw   s5,  24(sp)
    sw   s6,  28(sp)
    sw   s7,  32(sp)
    sw   s8,  36(sp)
    sw   s9,  40(sp)
    sw   s10, 44(sp)
    sw   s11, 48(sp)

    /* 2. Troca o ponteiro de pilha (*prev_sp = sp; sp = *next_sp) */
    sw   sp, 0(a0)
    lw   sp, 0(a1)

    /* 3. Restaura os registradores callee-saved da pilha da proxima tarefa */
    lw   ra,   0(sp)
    lw   s0,   4(sp)
    lw   s1,   8(sp)
    lw   s2,  12(sp)
    lw   s3,  16(sp)
    lw   s4,  20(sp)
    lw   s5,  24(sp)
    lw   s6,  28(sp)
    lw   s7,  32(sp)
    lw   s8,  36(sp)
    lw   s9,  40(sp)
    lw   s10, 44(sp)
    lw   s11, 48(sp)
    addi sp, sp, 52

    /* 4. Retorna para o endereco em ra da proxima tarefa */
    ret

/*
 * Ponto de entrada inicial de uma tarefa nova (usado na 1a ativacao):
 *   s0 = endereco de start_routine(void *arg)
 *   s1 = ponteiro arg
 * Move arg -> a0, chama start_routine(arg) e encerra via task_exit(0) caso retorne.
 */
.global task_trampoline
.align 2

task_trampoline:
    mv   a0, s1
    jalr ra, s0, 0
    li   a0, 0
    j    task_exit
