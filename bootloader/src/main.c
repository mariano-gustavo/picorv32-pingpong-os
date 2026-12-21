/*
 * Bootloader UART em C bare-metal para o SoC PicoRV32 (Tang Nano 9K)
 *
 * Enderecos principais (docs/hardware.md):
 *   SRAM da aplicacao : 0x0001_0000 (8 KB, ate 0x0001_1FFF)
 *   GPIO_OUT          : 0x1000_0000 (LEDs [5:0], 1 = aceso)
 *   GPIO_IN           : 0x1000_0004 (Botao S2 [0], 1 = pressionado)
 *   UART_DATA         : 0x1000_1000 (R: le byte RX e limpa RX_VALID | W: envia byte TX)
 *   UART_STATUS       : 0x1000_1004 ([0]=TX_BUSY, [1]=RX_VALID, [2]=RX_OVERRUN)
 *   UART_DIV          : 0x1000_1008 (padrao 234 = 115200 bps @ 27 MHz)
 *
 * Protocolo esperado pelo scripts/upload_uart.ps1 (115200 8N1):
 *   1. Aguardar 2 bytes magicos: 0x55, 0xAA
 *   2. Ler 2 bytes de tamanho (little-endian): len = lo | (hi << 8)
 *   3. Ler `len` bytes da UART e gravar sequencialmente a partir de 0x0001_0000
 *   4. Enviar byte de confirmacao ACK (0x06) pela UART
 *   5. Saltar para a aplicacao: ((void (*)(void))0x00010000)();
 */

#include <stdint.h>

#define APP_BASE_ADDR   0x00010000u
#define UART_STATUS     0x10001004u
#define UART_DATA       0x10001000u
#define UART_DIV        0x10001008u

#define TIMER_CTRL      0x10002000u
#define TIMER_CNT       0x10002004u
#define TIMER_CMP       0x10002008u
#define TIMER_STATUS    0x1000200Cu

uint16_t wait_bootloader();
uint8_t uart_getc(void);
void uart_putc(uint8_t c);
void init_timer0(void);
void jump_to_application(void);

int main(void)
{
    init_timer0();
    uint16_t firmware_size = 0;
    
    uint8_t crc_lo, crc_hi;
    uint16_t crc_fw = 0;

    while(1)
    {
        uint16_t crc = 0xffff;
        firmware_size = wait_bootloader();
    
        if(firmware_size > 0 && firmware_size <= 8192)
        {
            uart_putc(0x06);
        }
        else
        {
            uart_putc(0x15);
            continue;
        }
    
        for(uint16_t idx = 0; idx < firmware_size; idx++)
        {
            uint8_t byte = uart_getc();
    
            *(volatile uint8_t *)(APP_BASE_ADDR + idx) = byte;
            crc^= byte << 8;
            for(uint8_t i = 0; i< 8; i++)
            {
                if(crc & 0x8000)
                {
                    crc = (crc << 1)^0x1021;
                }
                else
                {
                    crc = crc << 1;
                }
            }
        }

        crc_lo = uart_getc();
        crc_hi = uart_getc();
        crc_fw = crc_hi << 8 | crc_lo;

        if(crc == crc_fw)
        {
            uart_putc(0x06);
            while((*(volatile uint32_t *) UART_STATUS) & (1 << 0));

            jump_to_application();
        }
        else
        {
            uart_putc(0x15);
        }
    }
}

uint16_t wait_bootloader(void)
{
    while (1)
    {
        init_timer0();
        while (!((*(volatile uint32_t *)TIMER_STATUS) & 1))
        {
            if (*(volatile uint32_t *)UART_STATUS & (1 << 1))
            {
                if (uart_getc() == 0x55 && uart_getc() == 0xAA)
                {
                    uart_putc(0x06); // ACK
                    uint8_t len_lo = uart_getc();
                    uint8_t len_hi = uart_getc();
                    return (uint16_t)(len_lo | (len_hi << 8));
                }
            }
        }

        if (*(volatile uint32_t *)APP_BASE_ADDR != 0)
        {
            jump_to_application();
        }
    }
}

uint8_t uart_getc(void)
{
    while(!((*(volatile uint32_t *) UART_STATUS) & (1 << 1)));
    return *(volatile uint8_t *)UART_DATA;
}

void uart_putc(uint8_t c)
{
    while((*(volatile uint32_t *) UART_STATUS) & (1 << 0));
    *(volatile uint8_t *) UART_DATA = c;
}

void init_timer0(void)
{
    *(volatile uint32_t *) TIMER_CNT = 0;
    *(volatile uint32_t *) TIMER_CMP = 81000000;
    *(volatile uint32_t *) TIMER_STATUS = 1;
    *(volatile uint32_t *) TIMER_CTRL = 1;
}

void jump_to_application(void)
{
    *(volatile uint32_t *)TIMER_CTRL = 0;
    void (*app_entry)(void) = (void (*)(void))APP_BASE_ADDR;
    app_entry();
}