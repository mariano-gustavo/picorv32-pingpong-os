#ifndef CONTEXT_H
#define CONTEXT_H

#include <stdint.h>

/*
 * Troca de contexto cooperativa (implementada em firmware/src/context.S).
 * Salva os 13 registradores callee-saved (ra, s0..s11) na pilha da tarefa
 * atual, atualiza *prev_sp, carrega sp de *next_sp e restaura o contexto.
 */
void switch_context(uint32_t *prev_sp, uint32_t *next_sp);

/*
 * Trampoline inicial para tarefas novas (firmware/src/context.S).
 * No task_init, preencha na pilha inicial:
 *   ra = (uint32_t)task_trampoline
 *   s0 = (uint32_t)start_routine
 *   s1 = (uint32_t)arg
 */
void task_trampoline(void);

#endif /* CONTEXT_H */
