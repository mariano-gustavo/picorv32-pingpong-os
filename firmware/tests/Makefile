# Testes unitarios no PC Host (x86_64) - independente da ISA RISC-V
#
# Como usar:
#   make -C firmware/tests TEST=testafila SRCS="../src/queue.c"
#   (ou apenas `make -C firmware/tests` para rodar o padrao abaixo)

HOST_CC   := gcc
BUILD_DIR := build
CFLAGS    := -Wall -Wextra -g -O0 -I../inc -DHOST_TEST

# Padrao inicial (P0 - Fila Generica)
TEST ?= testafila
SRCS ?= ../src/queue.c

TARGET := $(BUILD_DIR)/$(TEST).exe

.PHONY: all run clean

all: run

$(TARGET): $(TEST).c $(SRCS)
	mkdir -p $(BUILD_DIR)
	$(HOST_CC) $(CFLAGS) $(TEST).c $(SRCS) -o $@

run: $(TARGET)
	./$(TARGET)

clean:
	rm -rf $(BUILD_DIR)
