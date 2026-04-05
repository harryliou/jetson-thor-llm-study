# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Repo Is

Configuration and tooling for running Gemma 4 on a **Jetson AGX Thor** (128 GB unified memory, Blackwell sm_110a GPU) and connecting it to **OpenClaw** as a local AI agent backend.

Inference engine: **llama.cpp** via Docker (`ghcr.io/nvidia-ai-iot/llama_cpp:gemma4-jetson-thor`)
API: OpenAI-compatible on `localhost:8000`
OpenClaw config: `~/.openclaw/openclaw.json`

## Key Commands

```bash
# Start llama-server
bash serve.sh

# Tail logs
docker logs -f llama-gemma4

# Verify server ready
curl -s http://localhost:8000/v1/models | python3 -m json.tool

# Stop server
docker stop llama-gemma4

# Run benchmark (prefill/generation tok/s + memory)
bash benchmark.sh

# OpenClaw (requires separate terminal or --daemon)
openclaw gateway
openclaw tui
openclaw models status
```

## serve.sh Variables

Edit these at the top of `serve.sh` to switch models or enable vision:

| Variable | Current | Notes |
|----------|---------|-------|
| `MODEL_PATH` | `gemma-4-31B-it-Q4_K_M.gguf` | Switch to `gemma-4-26B-A4B-it-UD-Q4_K_M.gguf` for MoE |
| `MMPROJ_PATH` | `""` | Set to `$HOME/gamma4/models/mmproj-F16.gguf` (26B-A4B) or `mmproj-gemma-4-31B-it-f16.gguf` (31B) to enable vision |
| `CONTEXT` | `32768` | 131072 causes memory exhaustion (85 GB used, 430 MB free) |

After changing variables, restart: `docker stop llama-gemma4 && bash serve.sh`

When switching to 26B-A4B, also update `~/.openclaw/openclaw.json` model ID and run `openclaw config set agents.defaults.llm.idleTimeoutSeconds 300`.

## Critical Architecture Notes

**SWA breaks KV cache for all Gemma 4 models.** Every request re-processes the full system prompt regardless of model. With OpenClaw's ~21K coding profile system prompt:
- 26B-A4B MoE: ~31s prefill, 38.5 tok/s generation → preferred
- 31B Dense: ~94s prefill, 8.4 tok/s generation

**Chat template patch is required.** The GGUF-embedded template crashes on JSON Schema array types (`"type": ["string", "null"]`). `gemma4-chat-template-fixed.jinja` fixes this; `serve.sh` passes it via `--chat-template-file`. Do not remove this flag.

**OpenClaw idleTimeoutSeconds must be ≥ 300.** Default is 60s, which is shorter than the prefill time for long prompts. Set via:
```bash
openclaw config set agents.defaults.llm.idleTimeoutSeconds 300
```

**OpenClaw gateway must be started separately** from `openclaw tui`. The TUI does not spawn a gateway.

## OpenSpec

Design decisions and specs live in `openspec/`. Active changes go in `openspec/changes/`, canonical specs in `openspec/specs/`. Completed changes are archived under `openspec/changes/archive/YYYY-MM-DD-<name>/`.
