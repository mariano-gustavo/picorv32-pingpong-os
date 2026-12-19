param(
    [Parameter(Mandatory = $true)][string]$Test,
    [string[]]$Srcs = @("queue.c")
)

$ErrorActionPreference = "Stop"

$RootDir  = Split-Path -Parent $PSScriptRoot
$FwDir    = Join-Path $RootDir "firmware"
$TestsDir = Join-Path $FwDir "tests"
$SrcDir   = Join-Path $FwDir "src"
$IncDir   = Join-Path $FwDir "inc"
$BuildDir = Join-Path $TestsDir "build"

New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null

if ($Test.EndsWith(".c")) {
    $TestName = $Test
} else {
    $TestName = "$Test.c"
}
$TestFile = Join-Path $TestsDir $TestName
if (-not (Test-Path $TestFile)) {
    throw "Arquivo de teste nao encontrado: $TestFile"
}

$SrcFiles = @()
foreach ($s in $Srcs) {
    $full = Join-Path $SrcDir $s
    if (-not (Test-Path $full)) {
        throw "Arquivo fonte nao encontrado: $full"
    }
    $SrcFiles += $full
}

$OutName = [System.IO.Path]::GetFileNameWithoutExtension($TestFile) + ".exe"
$OutExe  = Join-Path $BuildDir $OutName

Write-Host ">> gcc (host) $TestFile + $($Srcs -join ', ')"
& gcc -Wall -Wextra -g -O0 "-I$IncDir" -DHOST_TEST $TestFile @SrcFiles -o $OutExe
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host ">> Executando $OutExe"
& $OutExe
exit $LASTEXITCODE
