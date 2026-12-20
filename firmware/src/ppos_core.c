#include "ppos_data.h"
#include "ppos.h"
#include "queue.h"
#include "context.h"

// Variaveis globais ==========================================================
static task_t main_task;
static task_t *current_task = NULL;
static task_t dispatcher_task;
static int next_id = 1;
static int user_task;

// Fila de tarefas prontas para execução
static task_t *ready_queue = NULL;

//=============================================================================
static void dispatcher(void *arg);
static task_t *scheduler(void);

void ppos_init()
{
    main_task.prev = NULL;
    main_task.next = NULL;
    main_task.id = 0;
    main_task.state = TASK_RUNNING;
    current_task = &main_task;
    task_init(&dispatcher_task, (void *) dispatcher, NULL);
}

int task_init (task_t *task, void  (*start_func)(void *), void   *arg)
{
    if(task != &dispatcher_task && user_task >= TASKS_MAX)
    {
        return -1;
    }
    if(task == NULL || start_func == NULL)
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

    if(task != &dispatcher_task &&  user_task < TASKS_MAX)
    {
        queue_append((queue_t **) &ready_queue, (queue_t *) task);
        user_task++;
    }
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
    if(current_task == &dispatcher_task)
    {
        task_switch(&main_task);
    }
    else
    {
        task_switch(&dispatcher_task);
    }
}
static void dispatcher(void *arg)
{
    (void) arg;
    while( user_task > 0)
    {
        task_t *next = scheduler();
        if(next != NULL)
        {
            task_switch(next);
            if(next->state == TASK_TERMINATED)
            {
                user_task--;
            }
        }
    }
    task_exit(0);
}

void task_yield ()
{
    if(current_task == &dispatcher_task)
    {
        return;
    }

    current_task->state = TASK_READY;
    if(current_task != &main_task)
    {
        queue_append((queue_t **) &ready_queue, (queue_t *) current_task);
    }
    task_switch(&dispatcher_task);
}

static task_t *scheduler()
{
    if(ready_queue == NULL)
    {
        return NULL;
    }
    task_t *next_task = ready_queue;
    queue_remove((queue_t **) &ready_queue, (queue_t *) next_task);
    return next_task;
}