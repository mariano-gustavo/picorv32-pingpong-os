
#include <stdint.h>
#include "queue.h"

int16_t queue_size(queue_t *queue)
{
    if (queue == NULL)
    {
        return 0;
    }

    int16_t count = 0;
    queue_t *curr = queue;

    do
    {
        count++;
        curr = curr->next;
    } while (curr != queue);

    return count;
}

int16_t queue_append(queue_t **queue, queue_t *elem)
{
    if (queue == NULL || elem == NULL)
    {
        return -1;
    }

    if (elem->prev != NULL || elem->next != NULL)
    {
        return -1;
    }

    if (*queue == NULL)
    {
        *queue = elem;
        elem->prev = elem;
        elem->next = elem;
        return 0;
    }

    queue_t *head = *queue;
    queue_t *tail = head->prev;

    tail->next = elem;
    elem->prev = tail;
    elem->next = head;
    head->prev = elem;

    return 0;
}

int16_t queue_remove(queue_t **queue, queue_t *elem)
{
    if (queue == NULL || *queue == NULL || elem == NULL)
    {
        return -1;
    }

    queue_t *curr = *queue;
    uint8_t found = 0;

    do
    {
        if (curr == elem)
        {
            found = 1;
            break;
        }
        curr = curr->next;
    } while (curr != *queue);

    if (!found)
    {
        return -1;
    }

    if (elem->next == elem && elem->prev == elem)
    {
        *queue = NULL;
    }
    else
    {
        elem->prev->next = elem->next;
        elem->next->prev = elem->prev;

        if (*queue == elem)
        {
            *queue = elem->next;
        }
    }

    elem->prev = NULL;
    elem->next = NULL;

    return 0;
}

#ifdef HOST_TEST
void queue_print (char *name, queue_t *queue, void print_elem (void*) )
{
    printf("%s: [", name ? name : "");
    if(queue != NULL)
    {
        queue_t *curr = queue;
        do
        {
                if(print_elem!= NULL)
                {
                    print_elem(curr);
                }
                curr = curr->next;
                if(curr != queue)
                {
                    printf(" ");
                }
        }while(curr != queue);
        printf("]\n");
        return;
    }
}
#endif