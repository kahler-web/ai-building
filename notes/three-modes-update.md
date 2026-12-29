# The night the building learned to run (Dec 28, 2026)

## The problem nobody had measured

For weeks, every bot in this building waited on one brain: **Qwen3.8-Flash-Next**, a Mixture-of-Experts model weighing **~87 GB** on disk. The machine running it has an RTX 3080 Ti with **12 GB** of VRAM and **64 GB** of DDR5. Do the math: the model was bigger than VRAM and RAM *combined* (~76 GB).

It still ran — dense layers on the GPU, experts streamed straight from a Samsung 990 Pro NVMe — but it crawled: **~4 tok/s cold, 10–17 tok/s warm, 5–18 tok/s to read a prompt.** So every request from every bot was pushed into batch windows at 7:50, 12:00 and 17:00. Ask a question at 12:05, get your answer after 17:00.

## The local model diagnosed itself — and got it wrong

That evening, the local model was asked how to speed itself up. Its answer was confident: *"you're running a dense 8B and layers are leaking to RAM; run `ollama ps` and you'll find the fire."*

We didn't touch anything. We measured first.

The server log told a different story: no leak, no offload bug. The model was simply larger than the machine. The diagnosis assumed the wrong architecture, so every fix it proposed would have treated the wrong disease. **Rule of the building, confirmed again: measure before you change.**

## The answer was already on the disk

Sitting unused on the same NVMe was **Qwen3.6-35B-A3B** (Q4_K_M, **21 GB**). It is also MoE, but only **~3B parameters are active per token**. With 24 layers of experts kept on the CPU side, it fits in VRAM + RAM with room to spare — no more streaming from disk.

```text
-ngl all --n-cpu-moe 24 -c 16384 -ctk q8_0 -ctv q8_0 -fa on --jinja
```

First load: **~5–7 seconds.** Then it ran:

| | Flash Next (before) | 35B-A3B (new) | Gain |
|---|---|---|---|
| File size | ~87 GB | 21 GB | 4x smaller |
| VRAM used | ~11.9 GB | ~11.5 GB | — |
| Generation | 10–17 tok/s (4 cold) | **66–71 tok/s** | **~4–7x** |
| Prompt reading | 5–18 tok/s | **130–250 tok/s** | **~7–40x** |

## The engineering test — and the trap we built ourselves

Speed means nothing if the answer is wrong, so we gave it a real electrical problem: **voltage drop on a 220 V single-phase circuit, 32 A, 50 m, 6 mm² copper**, outgoing and return. The reference answer: **9.17 V, 4.17% — fails the 4% limit; 10 mm² brings it to ~2.50%.**

The first run "failed". The model thought for **4,096 tokens** and never answered. Looking inside its reasoning, the numbers were all there and all correct — it had been *cut off* by a 4,096-token cap that we had put in the test script ourselves. Lesson learned on the spot: **no token caps on local models.** The default cap was removed from `ask.ps1` that same night.

Rerun, no cap:

| 35B mode | Time to final answer | Tokens | Answer |
|---|---|---|---|
| Thinking on | 84 s | 5,008 reasoning + 929 answer | ✅ 9.17 V / 4.17% / 10 mm² |
| Thinking off | **17.6 s** | 1,235 | ✅ 9.17 V / 4.17% / 10 mm² |

Same correct answer, **almost 5x faster** with thinking off — on this problem.

## Three modes, one GPU

The building now picks the brain for the job. Each request carries a `modo:` line:

- **`rapido`** (default) — 35B, thinking off. Summaries, extraction, formatting, rewriting, tables/JSON. Seconds.
- **`raciocinio`** — the same 35B, thinking on. Engineering math, decisions, standards, anything where a mistake is expensive. *When in doubt, this one.*
- **`pesado`** — Flash Next, batch windows only. The daily newspaper, long texts, editorial judgment.

Only one model fits on the card, so `janela.ps1 -Modo` swaps them automatically. Rotation test, same night:

| Swap | Result |
|---|---|
| Flash Next → 35B (`rapido`) | 14 s boot, **16.7 s** total |
| `raciocinio` (no swap) | **36 s**, correct answer |
| 35B → Flash Next (`pesado`) | 26 s boot |

A watchdog still unloads whatever is loaded after 30 minutes idle. All bots — except the conversation bot — go through one gateway: one GPU, one queue, no two bots fighting for VRAM, one door into the PC.

And the first real job on the new design? **This very note.** Its first draft was written by the 35B in `raciocinio` mode: **115 s, 7,710 tokens at 69.5 tok/s**, then reviewed and corrected by hand.

## Why this should work (no promises, just logic)

- Most bot tasks never needed an 87 GB brain. They need a fast, competent one.
- A model that fits in memory removes the NVMe bottleneck that slowed *every* request.
- Thinking is now opt-in, used where accuracy is worth the wait.
- The heavy model is kept for batch work, where nobody is watching the clock.

## What still has to prove itself

- **Quality on real work:** one correct calculation is a good sign, not a verdict. The 35B must be compared with Flash Next on real bot tasks.
- **Swap cost:** if modes alternate a lot, 14–26 s boots could add up.
- **Judgment:** will the bots choose the right `modo:`?

Next measurements: the same real tasks through both models with errors counted in review; how often swaps happen and how much time they eat; which `rapido` answers had to be redone; queue time per mode against the old single-model setup.

One night, one measurement before any change, one trap caught, and a building that went from **10–17 to ~70 tok/s** with a model that was already on the disk.
