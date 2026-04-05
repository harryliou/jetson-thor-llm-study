# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Repo Does

This repo manages running **Qwen3.5-122B-A10B** (NVFP4 quantized) on a **NVIDIA Jetson AGX Thor** (128 GB unified memory) via vLLM, exposing an OpenAI-compatible API on port 8000. It is an ops/infrastructure repo, not a software library — the primary artifacts are `serve.sh` and documentation.

## Common Commands

### Python environment (uv)
```bash
uv venv                        # create .venv
uv add <package>               # add dependency
uv run hf download ...         # download HuggingFace assets
```

### Server lifecycle
```bash
~/qwen/serve.sh                # start server in background (requires sudo for page cache flush)
docker logs -f vllm-qwen35     # tail logs; wait for "Application startup complete."
docker stop vllm-qwen35        # stop
docker start vllm-qwen35       # restart (faster — uses CUDA graph cache in ~/thor-vllm-cache)
```

### Check server health
```bash
curl -s http://localhost:8000/v1/models | python3 -m json.tool
```

### API calls (single-line — do NOT use backslash line continuations)
```bash
# Thinking mode on (default)
curl -X POST http://localhost:8000/v1/chat/completions -H "Content-Type: application/json" -d '{"model":"/model","messages":[{"role":"user","content":"hello"}]}'

# Thinking mode off
curl -X POST http://localhost:8000/v1/chat/completions -H "Content-Type: application/json" -d '{"model":"/model","messages":[{"role":"user","content":"hello"}],"chat_template_kwargs":{"enable_thinking":false}}'
```

## Architecture

```
~/qwen/serve.sh                          # Docker launch script (the main artifact)
~/Qwen3.5-122B-A10B-NVFP4/resharded/    # Model weights (71 GB, 8 shards) — mounted read-only into container
~/thor-vllm-cache/                       # CUDA graph cache — mounted into container, persists across restarts
~/qwen-3.5-122b-a10b-jetson-thor/        # Upstream reference scripts (not modified)
```

The Docker image `vllm-thor:qwen35-latest` (loaded from `vllm-thor-qwen35-nvfp4.tar.zst`) contains a patched vLLM with two critical fixes baked in:
1. `RMSNormGated.__init__()` receives `activation` param (upstream bug)
2. `VLLM_USE_FLASHINFER_MOE_FP4=0` — FlashInfer MoE FP4 kernel is disabled (buggy); regular FlashInfer attention is still used via `--attention-backend FLASHINFER`

Key vLLM serve flags in `serve.sh`:
- `--max-model-len 16384` — hard limit; longer context causes OOM
- `--max-num-seqs 2` — max concurrent requests
- `--gpu-memory-utilization 0.72` — do not exceed this
- `--restart on-failure:3` — prevents infinite crash loop that exhausts CUDA memory

## Known Operational Issues

**CUDA memory not released after crash**: The nvgpu driver does not free GPU memory when a container crashes. A crash loop will progressively reduce available memory. Only a full reboot restores ~118 GiB free. Always reboot before restarting after a crash loop.

**First startup**: CUDA graph warmup takes 10–20 minutes. Subsequent starts are much faster due to `~/thor-vllm-cache`.

**Do not use `--enforce-eager`**: Increases TTFT from ~15s to ~120s.

## OpenSpec Workflow

Changes are tracked under `openspec/changes/`. Active changes are in named subdirectories; completed changes are archived under `openspec/changes/archive/`. Use `/opsx:propose`, `/opsx:apply`, and `/opsx:archive` skills for the full workflow.
