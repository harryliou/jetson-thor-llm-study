#!/bin/bash
# Standard benchmark script for Gemma 4 models on Jetson AGX Thor
# Usage: bash benchmark.sh
set -euo pipefail

CONTAINER="${CONTAINER:-llama-gemma4}"
PORT="${PORT:-8000}"
MAX_TOKENS=200
PROMPT="List 5 Linux commands for checking system memory usage. Be concise."

echo "=== Gemma 4 Benchmark ==="
echo "Container: $CONTAINER"
echo "Port:      $PORT"
echo ""

# Wait for server to be ready
echo "Waiting for server..."
for i in $(seq 1 30); do
    if curl -sf "http://localhost:$PORT/v1/models" >/dev/null 2>&1; then
        break
    fi
    sleep 2
done

# Get model name
MODEL_ID=$(curl -s "http://localhost:$PORT/v1/models" | python3 -c "import json,sys; print(json.load(sys.stdin)['data'][0]['id'])")
echo "Model: $MODEL_ID"
echo ""

# Memory before
echo "--- Memory ---"
docker stats --no-stream "$CONTAINER" 2>/dev/null | tail -1 | awk '{print "Container: " $4}'
free -h | awk '/^Mem:/ {print "Available: " $7}'
echo ""

# Run inference
echo "--- Inference ---"
curl -s --max-time 300 "http://localhost:$PORT/v1/chat/completions" \
    -H "Content-Type: application/json" \
    -d "{
        \"model\": \"$MODEL_ID\",
        \"messages\": [{\"role\": \"user\", \"content\": \"$PROMPT\"}],
        \"max_tokens\": $MAX_TOKENS,
        \"stream\": false
    }" > /dev/null

# Parse timings from llama.cpp logs
echo "--- Timings (from llama.cpp logs) ---"
docker logs "$CONTAINER" 2>&1 \
    | grep -E "prompt eval time|^       eval time" \
    | tail -2 \
    | awk '
        /prompt eval time/ { match($0, /([0-9.]+) tokens per second/, a); print "Prefill:    " a[1] " tok/s" }
        /eval time/        { match($0, /([0-9.]+) tokens per second/, a); print "Generation: " a[1] " tok/s" }
    '
