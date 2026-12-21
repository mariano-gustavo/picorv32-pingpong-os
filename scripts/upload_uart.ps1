param(
    [Parameter(Mandatory = $true)][string]$Port,
    [string]$BinFile = "",
    [int]$BaudRate = 115200,
    [int]$TimeoutMs = 5000
)

$ErrorActionPreference = "Stop"

function Get-Crc16CcittFalse([byte[]]$Data) {
    [uint16]$crc = 0xFFFF
    foreach ($b in $Data) {
        $crc = $crc -bxor ([uint16]$b -shl 8)
        for ($i = 0; $i -lt 8; $i++) {
            if (($crc -band 0x8000) -ne 0) {
                $crc = (($crc -shl 1) -band 0xFFFF) -bxor 0x1021
            } else {
                $crc = ($crc -shl 1) -band 0xFFFF
            }
        }
    }
    return $crc
}

function Read-Ack([System.IO.Ports.SerialPort]$Serial, [string]$StepName) {
    $resp = $Serial.ReadByte()
    if ($resp -eq 0x06) {
        return
    } elseif ($resp -eq 0x15) {
        throw "Bootloader respondeu NAK (0x15) na etapa: $StepName"
    } else {
        throw "Resposta inesperada 0x$($resp.ToString('X2')) na etapa: $StepName"
    }
}

$RootDir = Split-Path -Parent $PSScriptRoot
if (-not $BinFile) {
    $BinFile = Join-Path $RootDir "firmware\build\firmware.bin"
}

if (-not (Test-Path $BinFile)) {
    throw "Arquivo binario nao encontrado: $BinFile (compile o firmware antes)"
}

$Payload = [System.IO.File]::ReadAllBytes($BinFile)
if ($Payload.Length -eq 0 -or $Payload.Length -gt 8192) {
    throw "Tamanho invalido: $($Payload.Length) bytes (deve estar entre 1 e 8192 bytes)"
}

$LenLo = [byte]($Payload.Length -band 0xFF)
$LenHi = [byte](($Payload.Length -shr 8) -band 0xFF)
$Crc   = Get-Crc16CcittFalse $Payload
$CrcLo = [byte]($Crc -band 0xFF)
$CrcHi = [byte](($Crc -shr 8) -band 0xFF)

$Serial = New-Object System.IO.Ports.SerialPort $Port, $BaudRate, "None", 8, "One"
$Serial.ReadTimeout  = $TimeoutMs
$Serial.WriteTimeout = $TimeoutMs

try {
    $Serial.Open()
    $Serial.DiscardInBuffer()
    $Serial.DiscardOutBuffer()

    # Etapa 1: Sync (0x55, 0xAA) -> ACK
    Write-Host ">> [1/3] Sincronizando com bootloader em $Port @ $BaudRate bps..."
    $Sync = [byte[]]@(0x55, 0xAA)
    $Serial.Write($Sync, 0, 2)
    Read-Ack $Serial "Sync (0x55 0xAA)"

    # Etapa 2: Tamanho (len_lo, len_hi) -> ACK
    Write-Host ">> [2/3] Enviando tamanho ($($Payload.Length) bytes)..."
    $LenBytes = [byte[]]@($LenLo, $LenHi)
    $Serial.Write($LenBytes, 0, 2)
    Read-Ack $Serial "Tamanho"

    # Etapa 3: Payload + CRC-16 -> ACK
    Write-Host ">> [3/3] Enviando firmware + CRC-16 (0x$($Crc.ToString('X4')))..."
    $Serial.Write($Payload, 0, $Payload.Length)
    $CrcBytes = [byte[]]@($CrcLo, $CrcHi)
    $Serial.Write($CrcBytes, 0, 2)
    Read-Ack $Serial "Payload + CRC-16"

    Write-Host ">> Upload concluido com sucesso! Aplicacao iniciada em 0x0001_0000."
} finally {
    if ($Serial.IsOpen) {
        $Serial.Close()
    }
    $Serial.Dispose()
}
