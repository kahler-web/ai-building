# Sobe o modelo do modo pedido (trocando se o outro estiver na placa), envia a pergunta via ask.ps1 e registra o ultimo uso.
# Modos: rapido (35B-A3B, sem raciocinio), raciocinio (35B-A3B, com raciocinio), pesado (Flash Next).
# Uso: .\janela.ps1 -PromptFile entrada\x.txt [-Modo rapido|raciocinio|pesado]
param(
  [Parameter(Mandatory)][string]$PromptFile,
  [ValidateSet('rapido', 'raciocinio', 'pesado')][string]$Modo = 'rapido'
)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

$lockPath = Join-Path $PSScriptRoot 'janela.lock'
$ultimoUsoPath = Join-Path $PSScriptRoot 'ultimo-uso.txt'
$healthUrl = 'http://127.0.0.1:8080/health'
$pollSeconds = 3

# Qual modelo cada modo precisa, como reconhece-lo na linha de comando, como subir e quanto esperar.
if ($Modo -eq 'pesado') {
  $want = 'Flash-Next'; $startScript = 'D:\llama\start-flash-next.ps1'; $maxWait = [TimeSpan]::FromMinutes(8)
} else {
  $want = '35B-A3B'; $startScript = 'D:\llama\start-35b.ps1'; $maxWait = [TimeSpan]::FromMinutes(2)
}

function Test-HermesHealth {
  try {
    $r = Invoke-RestMethod -Uri $healthUrl -TimeoutSec 5
    return ($r.status -eq 'ok')
  } catch {
    return $false
  }
}

function Get-LlamaServers {
  @(Get-CimInstance Win32_Process -Filter "Name='llama-server.exe'")
}

function Write-UltimoUso {
  [IO.File]::WriteAllText($ultimoUsoPath, [DateTimeOffset]::Now.ToString('o'))
}

$lockInfo = @(
  "pid=$PID"
  "started=$([DateTimeOffset]::Now.ToString('o'))"
) -join [Environment]::NewLine
[IO.File]::WriteAllText($lockPath, $lockInfo)

$bootSeconds = 0
$askFailed = $false
try {
  $servers = @(Get-LlamaServers)
  $rightOne = ($servers.Count -eq 1) -and ([string]$servers[0].CommandLine -like "*$want*")
  if (-not ($rightOne -and (Test-HermesHealth))) {
    $sw = [Diagnostics.Stopwatch]::StartNew()
    if (-not $rightOne -and $servers.Count -gt 0) {
      # Modelo errado (ou mais de um servidor): derruba todos antes de subir o certo.
      Get-Process -Name 'llama-server' -ErrorAction SilentlyContinue | Stop-Process -Force
      $stopWait = [Diagnostics.Stopwatch]::StartNew()
      while ((@(Get-LlamaServers)).Count -gt 0 -and $stopWait.Elapsed.TotalSeconds -lt 30) { Start-Sleep -Seconds 1 }
      Start-Sleep -Seconds 2
    }
    # Sobe o certo so se nenhum llama-server estiver rodando (nunca dois ao mesmo tempo).
    if ((@(Get-LlamaServers)).Count -eq 0) {
      & $startScript | Out-Null
    }
    $ok = $false
    while ($sw.Elapsed -lt $maxWait) {
      $now = @(Get-LlamaServers)
      if ($now.Count -eq 1 -and ([string]$now[0].CommandLine -like "*$want*") -and (Test-HermesHealth)) {
        $ok = $true
        break
      }
      Start-Sleep -Seconds $pollSeconds
    }
    $sw.Stop()
    $bootSeconds = [math]::Round($sw.Elapsed.TotalSeconds, 1)
    if (-not $ok) {
      Write-Output "ERRO: modelo do modo $Modo nao subiu"
      Write-Output "modo: $Modo"
      exit 1
    }
  }

  Write-UltimoUso
  try {
    if ($Modo -eq 'raciocinio') {
      & (Join-Path $PSScriptRoot 'ask.ps1') -PromptFile $PromptFile -Port 8080 -Think
    } else {
      & (Join-Path $PSScriptRoot 'ask.ps1') -PromptFile $PromptFile -Port 8080
    }
  } catch {
    $askFailed = $true
    throw
  } finally {
    Write-UltimoUso
  }
  Write-Output "boot_s: $bootSeconds"
  Write-Output "modo: $Modo"
} finally {
  if (Test-Path -LiteralPath $lockPath) {
    Remove-Item -LiteralPath $lockPath -Force -ErrorAction SilentlyContinue
  }
}
if ($askFailed) { exit 1 }
