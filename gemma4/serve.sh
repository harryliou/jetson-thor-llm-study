#!/bin/bash
set -euo pipefail

IMAGE="ghcr.io/nvidia-ai-iot/llama_cpp:gemma4-jetson-thor"
CONTAINER="llama-gemma4"
PORT=8000
MODEL_PATH="$HOME/gamma4/models/gemma-4-31B-it-Q4_K_M.gguf"
MMPROJ_PATH=""  # 31B 無 mmproj；26B-A4B 用 "$HOME/gamma4/models/mmproj-F16.gguf"
CHAT_TEMPLATE="$HOME/gamma4/gemma4-chat-template-fixed.jinja"
CONTEXT=32768

# Preflight check
if [ ! -f "$MODEL_PATH" ]; then
    echo "ERROR: Model not found at $MODEL_PATH"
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
    echo "  Check: docker ps"
    exit 1
fi

# Free page cache
echo "=== Freeing page cache ==="
sudo sync
sudo sysctl -w vm.drop_caches=3

# Build mmproj args if file exists
MMPROJ_ARGS=""
if [ -n "${MMPROJ_PATH:-}" ] && [ -f "$MMPROJ_PATH" ]; then
    MMPROJ_ARGS="--mmproj /model/$(basename "$MMPROJ_PATH")"
    echo "=== Vision projector: $(basename "$MMPROJ_PATH") ==="
fi

MODEL_NAME=$(basename "$MODEL_PATH")
echo "=== Launching llama-server ($MODEL_NAME) ==="
docker run -d \
    --name "$CONTAINER" \
    --runtime nvidia \
    --gpus all \
    --network host \
    --pull always \
    -v "$(dirname "$MODEL_PATH"):/model:ro" \
    -v "$(dirname "$CHAT_TEMPLATE"):/templates:ro" \
    "$IMAGE" \
    llama-server \
        -m /model/"$MODEL_NAME" \
        --host 0.0.0.0 \
        --port "$PORT" \
        -c "$CONTEXT" \
        --jinja \
        --chat-template-file /templates/gemma4-chat-template-fixed.jinja \
        $MMPROJ_ARGS

echo ""
echo "Server starting in background. Commands:"
echo "  docker logs -f $CONTAINER                    # 追蹤 log"
echo "  curl -s http://localhost:$PORT/v1/models      # 確認就緒"
echo "  docker stop $CONTAINER                        # 停止"
echo ""
echo "Model:   $MODEL_PATH"
echo "Mmproj:  ${MMPROJ_PATH:-（未設定）}"
echo "Context: $CONTEXT"
