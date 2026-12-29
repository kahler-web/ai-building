# Sobe o Qwen3.8 Flash Next fora do Hermes, especialistas lidos do SSD (mmap). Porta 8080.
param([int]$CpuMoe = 45, [int]$Ctx = 32768)
$m = "$env:LOCALAPPDATA\hermes\models\Qwen3.8-Flash-Next-UD-IQ4_XS-00001-of-00003.gguf"
Start-Process -FilePath 'D:\llama\llama-server.exe' -WindowStyle Minimized -RedirectStandardError 'D:\llama\server.log' -RedirectStandardOutput 'D:\llama\server.out.log' -ArgumentList @('-m', $m, '--load-mode', 'mmap', '--lazy-mode', 'on', '-ngl', 'all', '--n-cpu-moe', $CpuMoe, '-c', $Ctx, '-ctk', 'q8_0', '-ctv', 'q8_0', '-fa', 'on', '--jinja', '--host', '127.0.0.1', '--port', '8080', '--alias', 'Qwen3.8-Flash-Next')
"iniciado: n-cpu-moe $CpuMoe, ctx $Ctx, porta 8080, log D:\llama\server.log"