# Three-mode scripts (Dec 28, 2026)

Scripts for the three-mode local setup described in [notes/three-modes-update.md](../../notes/three-modes-update.md). The older single-model scripts stay in `scripts/`.

| Script | What it does |
|---|---|
| `janela.ps1 -PromptFile f [-Modo rapido\|raciocinio\|pesado]` | Makes sure the right model is on the GPU (swaps if needed, never two servers at once), sends the prompt via `ask.ps1`, records last use. |
| `ask.ps1` | Sends one prompt to the local `llama-server` and saves the answer. Thinking off by default (`-Think` turns it on). No max-token cap unless `-MaxTokens` is passed. |
| `start-35b.ps1` | Starts Qwen3.6-35B-A3B on port 8080 (`rapido` / `raciocinio`). |
| `start-flash-next.ps1` | Starts Qwen3.8-Flash-Next on port 8080 (`pesado`), experts streamed from the NVMe via mmap. |
| `vigia-hermes.ps1 [-DryRun]` | Watchdog (Windows scheduled task, every 5 min): stops `llama-server` after 30 min idle, respects the lock held by `janela.ps1`. |

Paths assume `llama-server.exe` in `D:\llama` and models under `%LOCALAPPDATA%\hermes\models`; adjust to your machine.
