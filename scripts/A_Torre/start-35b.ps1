# Sobe o Qwen3.6-35B-A3B (modo rapido/raciocinio), especialistas parcialmente na CPU. Porta 8080.
param([int]$CpuMoe = 24, [int]$Ctx = 16384)
$m = "$env:LOCALAPPDATA\hermes\models\Qwen3.6-35B-A3B-UD-Q4_K_M.gguf"
Start-Process -FilePath 'D:\llama\llama-server.exe' -WindowStyle Minimized -RedirectStandardError 'D:\llama\server-35b.log' -RedirectStandardOutput 'D:\llama\server-35b.out.log' -ArgumentList @('-m', $m, '-ngl', 'all', '--n-cpu-moe', $CpuMoe, '-c', $Ctx, '-ctk', 'q8_0', '-ctv', 'q8_0', '-fa', 'on', '--jinja', '--host', '127.0.0.1', '--port', '8080', '--alias', 'Qwen3.6-35B-A3B')
"iniciado: n-cpu-moe $CpuMoe, ctx $Ctx, porta 8080, log D:\llama\server-35b.log"
