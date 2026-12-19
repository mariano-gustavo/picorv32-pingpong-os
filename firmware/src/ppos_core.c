#include "ppos_data.h"
#include "queue.h"
#include "context.h"
task_t tasks[TASKS_MAX];

task_t *create_task(uint32_t pc)
{
    task_t *task = NULL;
    uint8_t i;
    for(i  = 0; i < TASKS_MAX; i++)
    {
        if(tasks[i].state == TASK_UNUSED)
        {
            task = &tasks[i];
            break;
        }
    }

    if(task == NULL)
    return NULL;
    
    uint32_t *sp = (uint32_t *) &task->stack[sizeof(task->stack)];
    *--sp = 0;                      // s11
    *--sp = 0;                      // s10
    *--sp = 0;                      // s9
    *--sp = 0;                      // s8
    *--sp = 0;                      // s7
    *--sp = 0;                      // s6
    *--sp = 0;                      // s5
    *--sp = 0;                      // s4
    *--sp = 0;                      // s3
    *--sp = 0;                      // s2
    *--sp = 0;                      // s1
    *--sp = 0;                      // s0
    *--sp = (uint32_t) pc;          // ra
    
    task->prev = NULL;
    task->next = NULL;
    task->id = i + 1;
    task->state = TASK_RUNNING;
    task->sp = (uint32_t) sp;
    return task;
}

void task_switch(task_t *prev, task_t *next)
{
    switch_context(&prev->sp, &next->sp);
}

uint32_t get_task_id(task_t *task)
{
    return task->id;
}