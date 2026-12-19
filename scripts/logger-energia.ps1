# logger-energia.ps1 - one line every 5 minutes in energia.csv
$csv = "C:\IA\logs\energia.csv"
$log = "C:\IA\logs\chamadas.log"

if (-not (Test-Path $csv)) {
    "hora;gpu_w;gpu_pct;vram_mb;cpu_pct;ram_livre_mb;chamadas_ia" | Out-File $csv -Encoding utf8
}

function Contar {
    if (Test-Path $log) { (Get-Content $log).Count } else { 0 }
}

$anterior = Contar

while ($true) {
    $g = (& nvidia-smi --query-gpu=power.draw,utilization.gpu,memory.used --format=csv,noheader,nounits) -split "," | ForEach-Object { $_.Trim() }
    $cpu = [int](Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average
    $ram = [int]((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1024)

    $total = Contar
    $novas = $total - $anterior
    $anterior = $total

    ("{0};{1};{2};{3};{4};{5};{6}" -f (Get-Date -Format s), $g[0], $g[1], $g[2], $cpu, $ram, $novas) | Add-Content $csv

    Start-Sleep -Seconds 300
}
