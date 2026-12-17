PREFIX   := riscv-none-elf-
CC       := $(PREFIX)gcc
OBJCOPY  := $(PREFIX)objcopy
OBJDUMP  := $(PREFIX)objdump
SIZE     := $(PREFIX)size

BUILD_DIR := build
TARGET    := $(BUILD_DIR)/firmware

ARCH_FLAGS := -march=rv32imc -mabi=ilp32
CFLAGS     := $(ARCH_FLAGS) -Os -Wall -Wextra -ffreestanding -nostdlib -Iinc
LDFLAGS    := $(ARCH_FLAGS) -T linker.ld -nostdlib -Wl,-Map=$(TARGET).map

ASM_SRCS := $(wildcard src/*.S)
C_SRCS   := $(wildcard src/*.c)
OBJS     := $(patsubst src/%.S,$(BUILD_DIR)/%.o,$(ASM_SRCS)) \
            $(patsubst src/%.c,$(BUILD_DIR)/%.o,$(C_SRCS))

.PHONY: all disasm clean

all: $(TARGET).hex

$(BUILD_DIR):
	powershell -Command "New-Item -ItemType Directory -Force -Path '$(BUILD_DIR)' | Out-Null"

$(BUILD_DIR)/%.o: src/%.S | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD_DIR)/%.o: src/%.c | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(TARGET).elf: $(OBJS) linker.ld
	$(CC) $(LDFLAGS) $(OBJS) -o $@
	$(SIZE) $@

$(TARGET).bin: $(TARGET).elf
	$(OBJCOPY) -O binary $< $@

$(TARGET).hex: $(TARGET).bin
	powershell -ExecutionPolicy Bypass -File ../scripts/bin2hex.ps1 $< $@ 2048

disasm: $(TARGET).elf
	$(OBJDUMP) -d -S $< > $(TARGET).lst

clean:
	powershell -Command "if (Test-Path '$(BUILD_DIR)') { Remove-Item -Recurse -Force '$(BUILD_DIR)' }"
