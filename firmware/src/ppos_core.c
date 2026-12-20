#include "ppos_data.h"
#include "ppos.h"
#include "queue.h"
#include "context.h"

static task_t main_task;
static task_t *current_task = NULL;
static int next_id = 1;

void ppos_init()
{
    main_task.prev = NULL;
    main_task.next = NULL;
    main_task.id = 0;
    main_task.state = TASK_RUNNING;
    current_task = &main_task;
}

int task_init (task_t *task, void  (*start_func)(void *), void   *arg)
{
    if(!task || next_id >= TASKS_MAX || !start_func)
    {
        return -1;
    }

    uint32_t *stack_top = (uint32_t *)(task->stack + sizeof(task->stack));
    *--stack_top = 0;                          // s11
    *--stack_top = 0;                              // s10
    *--stack_top = 0;                              // s9
    *--stack_top = 0;                              // s8
    *--stack_top = 0;                              // s7
    *--stack_top = 0;                              // s6
    *--stack_top = 0;                              // s5
    *--stack_top = 0;                              // s4
    *--stack_top = 0;                              // s3
    *--stack_top = 0;                              // s2
    *--stack_top = (uint32_t) arg;                 // s1
    *--stack_top = (uint32_t) start_func;          // s0
    *--stack_top = (uint32_t) task_trampoline;     // ra
    task->prev = NULL;
    task->next = NULL;
    task->id = next_id++;
    task->state = TASK_READY;
    task->sp = (uint32_t) stack_top;
    return task->id;
}

int task_switch (task_t *task)
{
    if(task==NULL || task->state != TASK_READY)
    {
        return -1;
    }
    if(task == current_task)
    {
        return 0;
    }
    task_t *prev = current_task;
    current_task = task;
    if(prev->state == TASK_RUNNING)
    {
        prev->state = TASK_READY;
    }
    task->state = TASK_RUNNING;
    switch_context(&prev->sp, &task->sp);
    return 0;
}

int task_id ()
{
    return current_task ? current_task->id : -1;
}

void task_exit (int exit_code)
{
    (void) exit_code; // unused parameter
    current_task->state = TASK_TERMINATED;
    task_switch(&main_task);
}