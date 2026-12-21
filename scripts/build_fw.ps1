param(
    [switch]$Clean,
    [switch]$Disasm,
    [switch]$Sim
)

$ErrorActionPreference = "Stop"

$RootDir      = Split-Path -Parent $PSScriptRoot
$FwDir        = Join-Path $RootDir "firmware"
$SrcDir       = Join-Path $FwDir "src"
$IncDir       = Join-Path $FwDir "inc"
$BuildDir     = Join-Path $FwDir "build"
$LinkerScript = Join-Path $FwDir "linker.ld"

if ($Clean) {
    if (Test-Path $BuildDir) {
        Remove-Item -Recurse -Force $BuildDir
        Write-Host "Limpo: $BuildDir"
    }
    exit 0
}

New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null

$ArchFlags = @("-march=rv32imc", "-mabi=ilp32")
$CFlags    = $ArchFlags + @("-Os", "-Wall", "-Wextra", "-ffreestanding", "-nostdlib", "-I$IncDir")
$LdFlags   = $ArchFlags + @("-T", $LinkerScript, "-nostdlib")

$Sources = @()
$Sources += Get-ChildItem -Path $SrcDir -Filter "*.S" -ErrorAction SilentlyContinue
$Sources += Get-ChildItem -Path $SrcDir -Filter "*.c" -ErrorAction SilentlyContinue

if ($Sources.Count -eq 0) {
    throw "Nenhum arquivo .S ou .c encontrado em $SrcDir"
}

$Objs = @()
foreach ($src in $Sources) {
    $obj = Join-Path $BuildDir ($src.BaseName + ".o")
    Write-Host ">> riscv-none-elf-gcc -c $($src.Name)"
    & riscv-none-elf-gcc @CFlags -c $src.FullName -o $obj
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    $Objs += $obj
}

$ElfFile = Join-Path $BuildDir "firmware.elf"
$BinFile = Join-Path $BuildDir "firmware.bin"
$HexFile = Join-Path $BuildDir "firmware.hex"
$MapFile = Join-Path $BuildDir "firmware.map"

Write-Host ">> Linkando firmware.elf"
& riscv-none-elf-gcc @LdFlags "-Wl,-Map=$MapFile" @Objs -o $ElfFile
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

& riscv-none-elf-size $ElfFile

Write-Host ">> Gerando firmware.bin"
& riscv-none-elf-objcopy -O binary $ElfFile $BinFile
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# Converte .bin (little-endian) para .hex de 2048 palavras de 32 bits ($readmemh)
$MaxWords = 2048
$MaxBytes = $MaxWords * 4
$Bytes    = [System.IO.File]::ReadAllBytes($BinFile)

if ($Bytes.Length -gt $MaxBytes) {
    throw "ERRO: firmware ($($Bytes.Length) bytes) excede a capacidade da SRAM ($MaxBytes bytes)."
}

$Padded = New-Object byte[] $MaxBytes
[System.Array]::Copy($Bytes, $Padded, $Bytes.Length)

$Lines = New-Object System.Collections.Generic.List[string] $MaxWords
for ($i = 0; $i -lt $MaxBytes; $i += 4) {
    $word = [System.BitConverter]::ToUInt32($Padded, $i)
    $Lines.Add($word.ToString("X8"))
}
[System.IO.File]::WriteAllLines($HexFile, $Lines)
Write-Host ">> Gerado $HexFile ($($Bytes.Length) bytes uteis / $MaxBytes bytes SRAM)"

$FpgaDir = Join-Path $RootDir "fpga\tang_nano_9k"
if (Test-Path $FpgaDir) {
    $FpgaHex = Join-Path $FpgaDir "firmware.hex"
    Copy-Item -Path $HexFile -Destination $FpgaHex -Force
    Write-Host ">> Copiado para $FpgaHex"
}

if ($Disasm) {
    $LstFile = Join-Path $BuildDir "firmware.lst"
    & riscv-none-elf-objdump -d -S $ElfFile | Out-File -FilePath $LstFile -Encoding ascii
    Write-Host ">> Gerado $LstFile"
}

if ($Sim) {
    $SimBuild = Join-Path $RootDir "sim\build"
    New-Item -ItemType Directory -Force -Path $SimBuild | Out-Null
    $VvpFile = Join-Path $SimBuild "soc.vvp"
    Write-Host ">> Compilando simulacao do SoC (iverilog)"
    Push-Location $RootDir
    try {
        & iverilog -o $VvpFile sim/tb_soc.v rtl/soc_top.v rtl/cpu/picorv32.v rtl/mem/bootrom.v rtl/mem/sram.v rtl/periph/gpio.v rtl/periph/uart.v rtl/periph/timer.v
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
        Write-Host ">> Executando simulacao (vvp)"
        & vvp $VvpFile
        if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    } finally {
        Pop-Location
    }
}
