#include <stdint.h>

#define GPIO_OUT (*(volatile uint32_t *)0x10000000)
#define GPIO_IN  (*(volatile uint32_t *)0x10000004)

int main(void) {
    GPIO_OUT = 0x3F;
    while (1) {
    }
}
