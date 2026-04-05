## Context

The Jetson AGX Thor is a production-ready edge AI platform with 128 GB unified CPU/GPU memory and a Blackwell GPU supporting FP4 native tensor cores. The machine currently runs Ubuntu 24.04 (aarch64) with Docker 29.3.1 and NVIDIA driver 580.00 (CUDA 13.0 at driver level). However, `nvidia-container-toolkit` is not installed, so Docker containers cannot access the GPU. The vLLM Docker image and Qwen3.5-122B-A10B model weights also need to be downloaded and prepared.

The upstream author (patrickbdevaney) has published a pre-built Docker image split across multiple tar.gz parts on HuggingFace, plus a companion GitHub repo with shell scripts for resharding and serving.

## Goals / Non-Goals

**Goals:**
- Enable GPU access from Docker containers via nvidia-container-toolkit
- Download and load the vLLM Docker image (`vllm-thor:qwen35-latest`)
- Download model weights from HuggingFace and reshard to NVFP4 format
- Launch the vLLM inference server on port 8000 with correct parameters
- Verify the server responds to OpenAI-compatible API requests

**Non-Goals:**
- Training or fine-tuning the model
- Exposing the API beyond localhost (no TLS, no auth)
- Integrating with any application beyond raw API validation
- Automating server startup on boot (systemd service)

## Decisions

### D1: Use upstream Docker image rather than building from source
The patrickbdevaney image is already compiled and tested for Jetson Thor's aarch64 Blackwell architecture with FlashInfer and compressed-tensors support. Building vLLM from source for Tegra is non-trivial and time-consuming.
- **Alternative**: Build vLLM from source — rejected due to complexity of Tegra-specific patches.

### D2: Mount CUDA graph cache as a persistent volume
The vLLM CUDA graph warmup takes 10-20 minutes on first run. Mounting `~/thor-vllm-cache:/root/.cache/vllm` persists the compiled graphs across container restarts.
- **Alternative**: Skip cache mount — rejected because repeated 10-20 min warmups are impractical.

### D3: Set `--gpu-memory-utilization 0.72`
The model uses ~97 GB peak VRAM. With 128 GB unified memory, 0.72 utilization leaves ~35 GB for the OS, KV cache overhead, and other processes. Values above 0.72 cause OOM on this hardware.
- **Alternative**: Higher utilization — rejected, confirmed OOM by upstream author.

### D4: Disable `--enforce-eager`
Eager mode bypasses CUDA graph capture and causes ~120 second time-to-first-token. Graph mode (default) reduces TTFT to 10-20 seconds after warmup.

### D5: Use `VLLM_USE_FLASHINFER_MOE_FP4=0` environment variable
Disables the FlashInfer MoE FP4 kernel which has compatibility issues on this image version. The standard kernel path is used instead.

### D6: Install nvidia-container-toolkit from official NVIDIA repo
The Ubuntu 24.04 apt repository does not include a Jetson-compatible version. NVIDIA's own libnvidia-container repo provides the correct aarch64 package.

## Risks / Trade-offs

- **[Risk] HuggingFace download size (~100+ GB)]** → Use `huggingface-cli download` with resume support, or `git-lfs` pull with retries. Ensure 861 GB free disk space (confirmed available).
- **[Risk] nvidia-container-toolkit apt repo may not have aarch64/Tegra builds** → Fall back to installing via `nvidia-ctk` bundled with JetPack, or use the `stable/deb` channel which does include `linux/arm64`.
- **[Risk] Docker daemon restart interrupts running containers** → Coordinate restart timing; the existing `insightone-*` containers will need to be restarted after `dockerd` restarts.
- **[Risk] CUDA graph cache invalidation after image updates** → Delete `~/thor-vllm-cache` and allow re-warmup if the Docker image is updated.
- **[Risk] Port 8000 conflict** → Check for existing listeners on port 8000 before starting.

## Migration Plan

1. Install `nvidia-container-toolkit` (non-destructive, additive package install)
2. Update `/etc/docker/daemon.json` to add nvidia runtime (requires `dockerd` restart)
3. Restart Docker — existing containers restart automatically if `restart: always` policy is set
4. Download HuggingFace assets (image parts + scripts repo)
5. Load Docker image
6. Reshard model weights (one-time operation, idempotent if re-run)
7. Start vLLM server
8. Validate with curl

**Rollback**: Remove `nvidia-container-toolkit`, revert `/etc/docker/daemon.json`, restart Docker. No persistent state changes beyond downloaded files.

## Open Questions

- Should the vLLM server be wrapped in a `docker-compose` service for easier management?
- Is `--max-num-seqs 2` sufficient for intended use, or should it be increased?
