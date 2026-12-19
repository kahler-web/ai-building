# ask.ps1 – single entry point to the local model
# Usage: powershell -NoProfile -File C:\IA\ask.ps1 -PromptFile C:\IA\tarefas\t1.txt

param(
    [string]$Prompt,
    [string]$PromptFile,
    [string]$System = "You are an assistant engineer. Show your reasoning and calculations step by step.",
    [int]$MaxTokens = 16000,   # high: long answers
    [int]$TimeoutSec = 1800
)

$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force C:\IA\logs | Out-Null

if ($PromptFile) {
    $Prompt = Get-Content -Raw -Encoding UTF8 $PromptFile
}
if (-not $Prompt) {
    Write-Error "Pass -Prompt or -PromptFile"
    exit 1
}

# Order: smaller model first, then the big one
$alvos = @(
    @{ Name = "35B";   Url = "http://127.0.0.1:4040" },
    @{ Name = "Flash"; Url = "http://127.0.0.1:8080" }
)

function Test-Alvo($url) {
    try {
        (Invoke-RestMethod "$url/health" -TimeoutSec 3).status -eq "ok"
    } catch {
        $false
    }
}

$json = @{
    messages = @(
        @{ role = "system"; content = $System },
        @{ role = "user";   content = $Prompt }
    )
    max_tokens = $MaxTokens
    temperature = 0.6
    chat_template_kwargs = @{ enable_thinking = $false }   # REASONING OFF
} | ConvertTo-Json -Depth 6

$bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

foreach ($a in $alvos) {
    if (-not (Test-Alvo $a.Url)) { continue }

    try {
        $t0 = Get-Date
        $r = Invoke-RestMethod "$($a.Url)/v1/chat/completions" -Method Post `
            -ContentType "application/json; charset=utf-8" -Body $bytes -TimeoutSec $TimeoutSec

        $seg = [int]((Get-Date) - $t0).TotalSeconds

        # 1 line per call: the energy logger counts these lines
        Add-Content C:\IA\logs\chamadas.log ("{0};{1};{2};{3}" -f (Get-Date -Format s), $a.Name, $r.usage.completion_tokens, $seg)

        $r.choices[0].message.content
        exit 0
    } catch {
        Write-Warning "Failed on $($a.Name): $($_.Exception.Message)"
    }
}

Write-Output "MODELO_LOCAL_OFFLINE"
exit 2
