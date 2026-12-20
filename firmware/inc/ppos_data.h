#ifndef __PPOS_DATA_H__
#define __PPOS_DATA_H__
#include <stdint.h>
#include "queue.h"

#define TASKS_MAX 8

#define TASK_UNUSED 0
#define TASK_RUNNING 1
#define TASK_READY 2
#define TASK_TERMINATED 3

typedef struct task_t
{
    struct task_t *prev;
    struct task_t *next;
    uint16_t id;
    uint16_t state;
    uint32_t sp;
    uint8_t stack[256] __attribute__((aligned(16)));    
} task_t;

typedef struct
{

} semaphore_t;

typedef struct
{

} mutex_t;

typedef struct
{

} barrier_t;

typedef struct
{

} mqueue_t;

#endif