# Envia uma pergunta ao Qwen local e grava a resposta.
# Tenta a porta 4040 (35B do Hermes) e, se não responder, a 8080 (Flash Next em D:\llama).
# Por padrão o raciocínio (thinking) vem desligado; liga com -Think. Sem teto de tokens.
# Uso: .\ask.ps1 -PromptFile entrada\x.txt [-OutFile saida\x.md] [-MaxTokens N] [-System "..."] [-Port 8080] [-Think]
param(
  [Parameter(Mandatory)][string]$PromptFile,
  [string]$OutFile,
  [int]$MaxTokens,
  [string]$System = 'Responda em português do Brasil, de forma técnica, direta e correta.',
  [int]$Port,
  [switch]$Think
)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
if (-not $OutFile) { $OutFile = Join-Path 'saida' ([IO.Path]::GetFileNameWithoutExtension($PromptFile) + '.md') }
$ports = if ($Port) { @($Port) } else { @(4040, 8080) }
$base = $null
foreach ($p in $ports) {
  try { $model = (Invoke-RestMethod "http://127.0.0.1:$p/v1/models" -TimeoutSec 10).data[0].id; $base = "http://127.0.0.1:$p"; break } catch {}
}
if (-not $base) { throw "nenhum servidor local respondeu nas portas $($ports -join ', ')" }
$req = @{
  model = $model
  chat_template_kwargs = @{ enable_thinking = [bool]$Think }
  messages = @(
    @{ role = 'system'; content = $System },
    @{ role = 'user'; content = [IO.File]::ReadAllText((Resolve-Path $PromptFile)) }
  )
}
# Sem teto de tokens por padrão; só envia max_tokens se -MaxTokens for passado.
if ($PSBoundParameters.ContainsKey('MaxTokens')) { $req.max_tokens = $MaxTokens }
$body = $req | ConvertTo-Json -Depth 6
$sw = [Diagnostics.Stopwatch]::StartNew()
$r = Invoke-RestMethod "$base/v1/chat/completions" -Method Post -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 1800
$sw.Stop()
Set-Content -Encoding UTF8 -Path $OutFile -Value $r.choices[0].message.content
"modelo: $model | porta: $($base.Split(':')[-1]) | thinking: $([bool]$Think) | segundos: $([math]::Round($sw.Elapsed.TotalSeconds,1)) | tokens: $($r.usage.completion_tokens) | tok/s: $([math]::Round($r.timings.predicted_per_second,1)) | fim: $($r.choices[0].finish_reason) | arquivo: $OutFile"
