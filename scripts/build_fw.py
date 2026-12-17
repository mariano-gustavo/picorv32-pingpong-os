#!/usr/bin/env python3
"""Compila o firmware bare-metal em C/ASM (firmware/src/) e gera firmware/build/firmware.hex.

Uso:
    python scripts/build_fw.py           # Compila e gera firmware.hex
    python scripts/build_fw.py --disasm  # Tambem gera disassembly (.lst)
    python scripts/build_fw.py --clean   # Remove firmware/build/
"""

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FW_DIR = ROOT / "firmware"
SRC_DIR = FW_DIR / "src"
INC_DIR = FW_DIR / "inc"
BUILD_DIR = FW_DIR / "build"
LINKER_SCRIPT = FW_DIR / "linker.ld"
BIN2HEX = ROOT / "scripts" / "bin2hex.py"

PREFIX = "riscv-none-elf-"
ARCH_FLAGS = ["-march=rv32imc", "-mabi=ilp32"]
CFLAGS = ARCH_FLAGS + ["-Os", "-Wall", "-Wextra", "-ffreestanding", "-nostdlib", f"-I{INC_DIR}"]
LDFLAGS = ARCH_FLAGS + ["-T", str(LINKER_SCRIPT), "-nostdlib"]


def run(cmd: list[str]) -> None:
    print(">>", " ".join(cmd))
    subprocess.run(cmd, check=True)


def main() -> int:
    parser = argparse.ArgumentParser(description="Build do firmware bare-metal RISC-V.")
    parser.add_argument("--clean", action="store_true", help="Limpa firmware/build/")
    parser.add_argument("--disasm", action="store_true", help="Gera disassembly firmware.lst")
    args = parser.parse_args()

    if args.clean:
        shutil.rmtree(BUILD_DIR, ignore_errors=True)
        print("Limpo:", BUILD_DIR)
        return 0

    BUILD_DIR.mkdir(parents=True, exist_ok=True)

    sources = sorted(SRC_DIR.glob("*.S")) + sorted(SRC_DIR.glob("*.c"))
    if not sources:
        print("ERRO: nenhum arquivo .S ou .c encontrado em firmware/src/", file=sys.stderr)
        return 1

    objs: list[Path] = []
    for src in sources:
        obj = BUILD_DIR / f"{src.stem}.o"
        run([f"{PREFIX}gcc", *CFLAGS, "-c", str(src), "-o", str(obj)])
        objs.append(obj)

    elf = BUILD_DIR / "firmware.elf"
    bin_file = BUILD_DIR / "firmware.bin"
    hex_file = BUILD_DIR / "firmware.hex"
    map_file = BUILD_DIR / "firmware.map"

    run([f"{PREFIX}gcc", *LDFLAGS, f"-Wl,-Map={map_file}", *(str(o) for o in objs), "-o", str(elf)])
    run([f"{PREFIX}size", str(elf)])
    run([f"{PREFIX}objcopy", "-O", "binary", str(elf), str(bin_file)])
    run([sys.executable, str(BIN2HEX), str(bin_file), str(hex_file), "--words", "2048"])

    if args.disasm:
        lst_file = BUILD_DIR / "firmware.lst"
        result = subprocess.run([f"{PREFIX}objdump", "-d", "-S", str(elf)], check=True, capture_output=True, text=True)
        lst_file.write_text(result.stdout, encoding="utf-8")
        print("Gerado:", lst_file)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
