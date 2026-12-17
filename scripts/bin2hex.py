#!/usr/bin/env python3
"""Converte um binario raw (.bin) RISC-V little-endian em firmware.hex (palavras de 32 bits)
compativel com $readmemh em Icarus Verilog e Gowin EDA.
"""

import argparse
import struct
import sys
from pathlib import Path


def main() -> int:
    parser = argparse.ArgumentParser(description="Converte .bin em .hex de 32 bits para $readmemh.")
    parser.add_argument("input", type=Path, help="Arquivo binario de entrada (.bin)")
    parser.add_argument("output", type=Path, help="Arquivo hex de saida (.hex)")
    parser.add_argument(
        "--words",
        type=int,
        default=2048,
        help="Total de palavras de 32 bits na SRAM (padrao: 2048 = 8 KB)",
    )
    args = parser.parse_args()

    data = args.input.read_bytes()
    max_bytes = args.words * 4

    if len(data) > max_bytes:
        print(
            f"ERRO: firmware ({len(data)} bytes) excede a capacidade da SRAM ({max_bytes} bytes).",
            file=sys.stderr,
        )
        return 1

    # Completa ate o tamanho exato da SRAM com zeros (evita avisos no $readmemh)
    padded = data + b"\x00" * (max_bytes - len(data))

    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("w", encoding="ascii", newline="\n") as f:
        for i in range(0, max_bytes, 4):
            (word,) = struct.unpack_from("<I", padded, i)
            f.write(f"{word:08X}\n")

    print(f"Gerado {args.output} ({len(data)} bytes uteis / {max_bytes} bytes SRAM)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
