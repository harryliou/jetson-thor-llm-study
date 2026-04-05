#!/bin/bash
set -euo pipefail

MODEL_PATH="$HOME/Qwen3.5-122B-A10B-NVFP4/resharded"
CACHE_DIR="$HOME/thor-vllm-cache"
IMAGE="vllm-thor:qwen35-latest"
CONTAINER="vllm-qwen35"
PORT=8000

# Preflight checks
if [ ! -f "$MODEL_PATH/config.json" ]; then
    echo "ERROR: Model not found at $MODEL_PATH"
    exit 1
fi

if ! docker image inspect "$IMAGE" &>/dev/null; then
    echo "ERROR: Docker image $IMAGE not found."
    exit 1
fi

if docker ps --format '{{.Names}}' | grep -q "^${CONTAINER}$"; then
    echo "Server is already running. Use:"
    echo "  docker logs -f $CONTAINER   # 查看 log"
    echo "  docker stop $CONTAINER      # 停止"
    exit 0
fi

# Remove stopped/crashed container if exists
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER}$"; then
    echo "=== Removing stopped container ==="
    docker rm "$CONTAINER"
fi

if ss -tlnp | grep -q ":$PORT "; then
    echo "ERROR: Port $PORT is already in use."
    exit 1
fi

# Free page cache
echo "=== Freeing page cache ==="
sudo sync
sudo sysctl -w vm.drop_caches=3

mkdir -p "$CACHE_DIR"

# Launch in background
echo "=== Launching vLLM server in background ==="
docker run -d \
    --name "$CONTAINER" \
    --runtime nvidia \
    --gpus all \
    --ipc=host \
    --network host \
    --restart on-failure:3 \
    -e LD_PRELOAD=/usr/lib/aarch64-linux-gnu/nvidia/libcuda.so.1 \
    -e HF_HUB_DISABLE_XET=1 \
    -e VLLM_USE_FLASHINFER_MOE_FP4=0 \
    -v "$MODEL_PATH:/model:ro" \
    -v "$CACHE_DIR:/root/.cache/vllm" \
    "$IMAGE" \
    vllm serve /model \
        --host 0.0.0.0 \
        --port "$PORT" \
        --max-model-len 16384 \
        --max-num-seqs 2 \
        --max-num-batched-tokens 8192 \
        --gpu-memory-utilization 0.72 \
        --trust-remote-code \
        --quantization compressed-tensors \
        --attention-backend FLASHINFER \
        --reasoning-parser qwen3 \
        --enable-auto-tool-choice \
        --tool-call-parser qwen3_coder

echo ""
echo "Server starting in background. Commands:"
echo "  docker logs -f $CONTAINER                    # 追蹤 log"
echo "  curl -s http://localhost:$PORT/v1/models      # 確認就緒"
echo "  docker stop $CONTAINER                        # 停止"
