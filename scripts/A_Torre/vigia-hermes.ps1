# Vigia do Hermes: se llama-server estiver ocioso ha mais de 30 min, desliga o processo.
# Uso: .\vigia-hermes.ps1 [-DryRun]
param([switch]$DryRun)

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

$lockPath = Join-Path $PSScriptRoot 'janela.lock'
$ultimoUsoPath = Join-Path $PSScriptRoot 'ultimo-uso.txt'
$logPath = Join-Path $PSScriptRoot 'vigia.log'
$idleLimit = [TimeSpan]::FromMinutes(30)
$staleLock = [TimeSpan]::FromMinutes(20)

function Write-VigiaLog {
  param([string]$Message)
  $line = "$([DateTimeOffset]::Now.ToString('o')) $Message"
  Add-Content -Encoding UTF8 -Path $logPath -Value $line
  Write-Output $line
}

function Write-VigiaOut {
  param([string]$Message)
  if ($DryRun) {
    Write-Output "DryRun: $Message"
  } else {
    Write-VigiaLog $Message
  }
}

$procs = @(Get-Process -Name 'llama-server' -ErrorAction SilentlyContinue)
if ($procs.Count -eq 0) {
  if ($DryRun) {
    Write-Output 'DryRun: llama-server nao esta rodando; nada a fazer.'
  }
  return
}

if (Test-Path -LiteralPath $lockPath) {
  $lockAge = [DateTime]::Now - (Get-Item -LiteralPath $lockPath).LastWriteTime
  if ($lockAge -le $staleLock) {
    Write-VigiaOut "janela.ps1 em execucao (lock ativo, idade $([math]::Round($lockAge.TotalMinutes, 1)) min); nao vou desligar o Hermes."
    return
  }
  Write-VigiaOut "lock obsoleto ignorado: idade $([math]::Round($lockAge.TotalMinutes, 1)) min"
}

$candidates = New-Object System.Collections.Generic.List[datetimeoffset]
foreach ($proc in $procs) {
  if ($proc.StartTime) {
    $candidates.Add([DateTimeOffset]$proc.StartTime)
  }
}
if (Test-Path -LiteralPath $ultimoUsoPath) {
  $raw = ([IO.File]::ReadAllText($ultimoUsoPath)).Trim()
  try {
    $candidates.Add([DateTimeOffset]::Parse($raw))
  } catch {
    Write-VigiaOut "nao consegui ler ultimo-uso.txt ($raw)"
  }
}

if ($candidates.Count -eq 0) {
  Write-VigiaOut 'sem timestamp de uso nem StartTime; nao vou desligar.'
  return
}

$latest = $candidates[0]
foreach ($c in $candidates) {
  if ($c -gt $latest) { $latest = $c }
}
$idle = [DateTimeOffset]::Now - $latest
$pids = ($procs | ForEach-Object { $_.Id }) -join ','

if ($idle -le $idleLimit) {
  if ($DryRun) {
    Write-Output "DryRun: Hermes ocioso ha $([math]::Round($idle.TotalMinutes, 1)) min (limite 30); permanece ligado. PIDs: $pids"
  }
  return
}

Write-VigiaOut "Hermes ocioso ha $([math]::Round($idle.TotalMinutes, 1)) min; desligando llama-server (PIDs: $pids)."
if ($DryRun) { return }

$procs | Stop-Process
Start-Sleep -Seconds 2
$left = @(Get-Process -Name 'llama-server' -ErrorAction SilentlyContinue)
if ($left.Count -gt 0) {
  $left | Stop-Process -Force
  Start-Sleep -Seconds 1
  $left = @(Get-Process -Name 'llama-server' -ErrorAction SilentlyContinue)
}
if ($left.Count -gt 0) {
  Write-VigiaLog "falha ao encerrar llama-server (PIDs: $(($left | ForEach-Object { $_.Id }) -join ','))."
  exit 1
}
Write-VigiaLog 'llama-server encerrado.'
