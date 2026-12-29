# How to build your AI building

**Cloud bots + a local model on your own GPU.**  
The heavy lifting runs at home; the cloud reviews.

> Built on the Grok Bot template by Lauren Tan ([@poteto](https://github.com/poteto)).  
> Open material — share it freely.  
> By Gabriel Kahler · Florianópolis, Brazil · v1.0 · Dec 2026

**Quick links**  
[Short version (EN)](docs/ai-building-short-version-EN.pdf) · [Full guide (EN)](docs/ai-building-guide-full-EN.pdf) · [Versão curta (PT)](docs/predio-de-ia-versao-curta-PT.pdf) · [Guia completo (PT)](docs/guia-predio-de-ia-completo-PT.pdf) · [LICENSE](LICENSE)

---

## Overview

This repository accompanies the guide **How to build your AI building** (23-page full version + short summary, in English and Portuguese).

It started with a misread screenshot of `@poteto`’s Activity Monitor full of “Grok Bot” processes. Those processes were only the desktop app bridging to cloud bots. The idea that stuck was: *what if the heavy work actually ran locally?*

The result is a hybrid architecture:

- **Cloud bots (the floors)** handle direct questions, review drafts, fix math/errors, and deliver final answers.
- **Local model (the basement)** generates heavy first versions (long reports, calculations, memos) with reasoning visible in the output.
- **Zero inbound ports** — the desktop app keeps an outbound connection; `llama-server` listens only on `127.0.0.1`.
- **Graceful fallback** — if the local PC is offline, times out, or returns `MODELO_LOCAL_OFFLINE` (exit code 2), the cloud bots continue alone.

---

## Architecture & Routing

1. A request reaches a cloud bot.
2. Direct questions are answered immediately (or escalated locally only with explicit approval if very heavy).
3. Heavy background tasks are written to a file and sent through `ask.ps1` (single entry point, one task at a time).
4. `ask.ps1` tries failover targets in order (`35B` on `:4040` if present, then `Flash` on `:8080`), disables reasoning-only starvation (`enable_thinking=false` + high `max_tokens`), logs the call, and returns stdout.
5. The cloud bot reviews, corrects, and delivers the final response.

The steps above describe the original routing. For the routing used since Dec 28, 2026, see [Three-mode local models](notes/three-modes-update.md).

No port forwarding is required. The PC calls the cloud.

---

## Hardware (reference machine: A_Torre)

| Part          | What was used              | Why it matters |
|---------------|----------------------------|----------------|
| GPU           | RTX 3080 Ti 12 GB          | Attention layers + KV cache (~11.6 GiB measured) |
| RAM           | 64 GB DDR5                 | MoE experts live here (rest of the ~87 GB GGUF is mmap’d from NVMe) |
| Storage       | Fast NVMe (e.g. 990 PRO)   | Required for acceptable mmap performance |
| Motherboard   | Gigabyte X670              | Needs AC BACK / recovery support |
| OS            | Windows                    | PowerShell + Task Scheduler (logic is portable) |
| Metering      | MOES Zigbee smart plug     | Optional but necessary for real energy numbers |

```text
C:\IA\
├── llama.cpp\          # llama-server.exe (CUDA build) + cudart
├── modelos\            # .gguf files (UD-IQ4_XS\*.gguf)
├── logs\               # chamadas.log, energia.csv, llama-server.log
├── ask.ps1             # single entry point with failover
├── iniciar-modelo.cmd
└── logger-energia.ps1
```

Rule of thumb: with less RAM, drop to a smaller GGUF (~35B) and keep the rest of the guide unchanged.

---

## Setup (high-level)

1. Download the CUDA x64 build of `llama.cpp` + matching `cudart` and extract to `C:\IA\llama.cpp\`. Verify with `nvidia-smi` and `llama-server.exe --version`.
2. Download the GGUF (reference: `unsloth/Qwen3.8-Flash-Next-GGUF`, `UD-IQ4_XS` quant, ~87 GB, split parts) into `C:\IA\modelos\`. Point the server at the first part only.
3. Use `iniciar-modelo.cmd` (included in this repo).
4. Confirm `http://127.0.0.1:8080/health` returns `{"status":"ok"}` after the model finishes loading.
5. Install the Grok Bot desktop app, keep it signed in, and paste the content of `local-model-rules.txt` into each bot’s instructions.

Full scripts, flag explanations, failover logic, and unattended setup are in the 23-page guides:

- [Full guide (EN)](docs/ai-building-guide-full-EN.pdf)
- [Guia completo (PT)](docs/guia-predio-de-ia-completo-PT.pdf)

---

## Unattended operation & security

> [!WARNING]
> Prompt injection cannot be stopped by instructions alone. The rule “only call `ask.ps1`” is an instruction to the bot, not a technical lock. Use a dedicated non-admin Windows account with no secrets, keys, or personal documents, and review `chamadas.log` periodically.

Recovery sequence (tested by pulling the power):

- BIOS: `AC BACK = Always On`, `ErP = Disabled`
- Disable sleep/hibernate (`powercfg`)
- Sysinternals Autologon (Domain = computer name on local accounts)
- 1-minute delayed `ONLOGON` scheduled task for `iniciar-modelo.cmd` (no elevated privileges)
- Grok Bot app set to start with Windows

BIOS safety note: update on a UPS (or at least not during a storm) and locate the recovery method (Q-Flash Plus on Gigabyte) *before* you need it.

---

## First measured night (Dec 6, 2026)

Overnight test on the RTX 3080 Ti (00:05–08:19 BRT, 6.6 h under load, Celesc B1 tariff R$ 0.921/kWh, PTAX 5.6934):

| Metric                    | Value                          |
|---------------------------|--------------------------------|
| Tasks completed           | 108 (0 errors)                 |
| Tokens generated          | 431,505 (~18 tok/s effective)  |
| Extra AI energy           | 1.30 kWh ≈ R$ 1.19 (US$ 0.21)  |
| Energy per task           | ~R$ 0.011 / US$ 0.002          |
| Whole PC idle (model loaded) | ~134 W                      |
| Whole PC average under load  | ~330 W                      |

Cloud token savings were not yet baselined from a single night and will be measured over the following weeks of normal use.

> [!NOTE]
> Chapter 12 of the full guide contains a back-of-the-envelope net-metering estimate for Florianópolis (Law 14.300/2022). It is illustrative only — not an engineering design or quote.

---

## Update: three local modes (Dec 28, 2026)

The local setup was changed from a single model to three modes: Qwen3.6-35B-A3B without thinking (`rapido`) or with thinking (`raciocinio`), on demand, and Qwen3.8-Flash-Next (`pesado`) for batch jobs. The two models take turns on port 8080, and the max-token limit was removed from `ask.ps1`.

See [Three-mode local models](notes/three-modes-update.md) for the measurements, the reasoning behind the change, and what still needs to be verified. The setup steps, scripts, and bot rules elsewhere in this repository describe the original configuration.

---

## Credits

- Original template & inspiration: Lauren Tan ([@poteto](https://github.com/poteto) on GitHub and X)
- Author: Gabriel Kahler (Florianópolis, SC, Brazil)
- A CORASOL® & RAFALUA® project

---

## Support

This material is free and open.

If it helped:

- [Buy me a coffee on Ko-fi](https://ko-fi.com/gabrielkahler)
- In Brazil: Pix key `3316563e-6235-41be-aa8d-03d18e062282`
- Or just open an Issue (or Discussion) on this repository with the title **Cafezinho com o Gabriel** and any motivational phrase.

---

## License

MIT License — Copyright (c) 2026 Gabriel Kahler.

You can use, copy, modify, and share this material freely. See the [LICENSE](LICENSE) file for the full text.

---

<small>I didn’t know how to use GitHub at first, so I made the guides as PDFs, shared them on Google Drive, and posted about it on X. Nobody commented, and only one stranger liked the post. Now the same material is here, properly organized.</small>
