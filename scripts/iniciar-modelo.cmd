@echo off
cd /d C:\IA\llama.cpp
llama-server.exe ^
  -m "C:\IA\modelos\UD-IQ4_XS\Qwen3.8-Flash-Next-UD-IQ4_XS-00001-of-00004.gguf" ^
  --host 127.0.0.1 --port 8080 ^
  -ngl all --n-cpu-moe 45 ^
  -c 32768 --cache-type-k q8_0 --cache-type-v q8_0 ^
  -fa on --jinja ^
  >> C:\IA\logs\llama-server.log 2>&1
