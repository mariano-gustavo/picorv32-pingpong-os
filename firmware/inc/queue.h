#ifndef __QUEUE_H__
#define __QUEUE_H__
#ifndef NULL
#define NULL ((void *) 0)
#endif

typedef struct queue_t
{
    struct queue_t *prev;
    struct queue_t *next;     
} queue_t;

int16_t queue_size(queue_t * queue);
int16_t queue_append(queue_t **queue, queue_t *elem);
int16_t queue_remove(queue_t **queue, queue_t *elem);

#ifdef HOST_TEST
    void queue_print (char *name, queue_t *queue, void print_elem (void*) ) ;
#endif
#endif