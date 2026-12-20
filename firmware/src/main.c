/*
 * Ping-Pong de LEDs usando o kernel PPOS (P2 - Gestao de Tarefas)
 *
 * Referencia MMIO (docs/hardware.md):
 *   GPIO_OUT : 0x1000_0000 (bits [5:0] = LEDs, 1 = aceso)
 */

#include <stdint.h>
#include "ppos.h"

#define GPIO_OUT (*(volatile uint32_t *)0x10000000)

/* Use um valor curto (~200) para simulacao no iverilog e ~1000000 na Tang Nano 9K */
#define DELAY_LOOPS 1000000

static task_t Ping, Pong;

static void busy_delay(uint32_t loops)
{
    for (volatile uint32_t i = 0; i < loops; i++)
    {
    }
}

static void BodyPing(void *arg)
{
    uint32_t led_mask = (uint32_t)(uintptr_t)arg;

    for (int i = 0; i < 4; i++)
    {
        GPIO_OUT = led_mask;
        busy_delay(DELAY_LOOPS);
        task_switch(&Pong);
    }

    task_exit(0);
}

static void BodyPong(void *arg)
{
    uint32_t led_mask = (uint32_t)(uintptr_t)arg;

    for (int i = 0; i < 4; i++)
    {
        GPIO_OUT = led_mask;
        busy_delay(DELAY_LOOPS);
        task_switch(&Ping);
    }

    task_exit(0);
}

int main(void)
{
    ppos_init();

    task_init(&Ping, BodyPing, (void *)(uintptr_t)0x01); /* LED0 */
    task_init(&Pong, BodyPong, (void *)(uintptr_t)0x02); /* LED1 */

    task_switch(&Ping);

    /* Quando Ping chamar task_exit(0), a execucao volta para ca e acende todos os 6 LEDs */
    GPIO_OUT = 0x3F;

    while (1)
    {
    }
}
