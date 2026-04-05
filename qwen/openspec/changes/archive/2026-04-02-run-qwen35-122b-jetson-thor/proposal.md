## Why

The Jetson AGX Thor machine has the hardware capability (128 GB unified memory, Blackwell GPU with FP4 tensor cores) to run Qwen3.5-122B-A10B at NVFP4 precision via vLLM, but the required software stack (nvidia-container-runtime, Docker GPU runtime configuration, model weights, and vLLM Docker image) is not yet in place. This change sets up the complete environment to successfully serve the model as an OpenAI-compatible API endpoint.

## What Changes

- Install and configure `nvidia-container-toolkit` to enable GPU access inside Docker containers
- Configure Docker daemon to use `nvidia` as the container runtime
- Download and reassemble the split vLLM Docker image (`vllm-thor:qwen35-latest`) from HuggingFace
- Clone the companion scripts repo and reshard the model weights to NVFP4 format
- Launch the vLLM inference server with correct parameters (no `--enforce-eager`, 0.72 GPU memory utilization, 16384 max context)
- Validate the server responds correctly via the OpenAI-compatible `/v1/chat/completions` endpoint

## Capabilities

### New Capabilities

- `nvidia-docker-runtime`: Install and configure nvidia-container-toolkit so Docker containers can access the Jetson Thor GPU
- `vllm-model-server`: Download, load, and serve Qwen3.5-122B-A10B-NVFP4 via the vLLM OpenAI-compatible API server

### Modified Capabilities

## Impact

- **System**: Adds `nvidia-container-toolkit` package; modifies `/etc/docker/daemon.json`; requires `docker` service restart
- **Disk**: ~100+ GB for model weights in `/home/asus/Qwen3.5-122B-A10B-NVFP4/resharded/` and Docker image cache
- **Memory**: Server uses ~97 GB peak VRAM, ~75-80 GB steady-state
- **Port**: Exposes port `8000` for the inference API
- **Dependencies**: HuggingFace CLI or `git-lfs` for weight download; `git` for scripts repo clone
