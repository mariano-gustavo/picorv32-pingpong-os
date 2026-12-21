param(
    [Parameter(Mandatory = $true)][string]$InputBin,
    [Parameter(Mandatory = $true)][string]$OutputHex,
    [int]$Words = 2048
)

$ErrorActionPreference = "Stop"

$MaxBytes = $Words * 4
$Bytes    = [System.IO.File]::ReadAllBytes($InputBin)

if ($Bytes.Length -gt $MaxBytes) {
    throw "ERRO: firmware ($($Bytes.Length) bytes) excede a capacidade da SRAM ($MaxBytes bytes)."
}

$Padded = New-Object byte[] $MaxBytes
[System.Array]::Copy($Bytes, $Padded, $Bytes.Length)

$Lines = New-Object System.Collections.Generic.List[string] $Words
for ($i = 0; $i -lt $MaxBytes; $i += 4) {
    $word = [System.BitConverter]::ToUInt32($Padded, $i)
    $Lines.Add($word.ToString("X8"))
}

$OutDir = Split-Path -Parent $OutputHex
if ($OutDir -and -not (Test-Path $OutDir)) {
    New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
}

[System.IO.File]::WriteAllLines($OutputHex, $Lines)
Write-Host "Gerado $OutputHex ($($Bytes.Length) bytes uteis / $MaxBytes bytes SRAM)"

$RootDir = Split-Path -Parent $PSScriptRoot
$FpgaDir = Join-Path $RootDir "fpga\tang_nano_9k"
if (Test-Path $FpgaDir) {
    $HexName = Split-Path -Leaf $OutputHex
    $FpgaHex = Join-Path $FpgaDir $HexName
    Copy-Item -Path $OutputHex -Destination $FpgaHex -Force
    Write-Host "Copiado para $FpgaHex"
}
