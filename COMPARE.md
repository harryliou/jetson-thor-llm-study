# Model Comparison on Jetson AGX Thor

## 硬體

| 項目 | 規格 |
|------|------|
| 機器 | NVIDIA Jetson AGX Thor |
| 記憶體 | 128 GB unified memory |
| GPU | Blackwell sm_110a |
| 磁碟 | 936 GB NVMe |

## 測試方法

- **Generation 速度**：固定 prompt，max_tokens=200，量測 tok/s
- **記憶體用量**：`docker stats --no-stream` 量測 container 用量
- **KV cache**：連續兩次相同 system prompt 請求，觀察第二次是否明顯縮短

## 結果

| 模型 | 推理引擎 | 量化 | 模型大小 | 記憶體 | Generation | KV cache | 備註 |
|------|----------|------|---------|--------|------------|----------|------|
| Qwen3.5-122B-A10B | vLLM 0.19.0（nvidia-ai-iot）| NVFP4 | 72 GB | ~112 GB | **9.7 tok/s** | ✅ | context 16K |
| Qwen3-32B | vLLM（nvidia-ai-iot）| W4A16 | ~18 GB | 待測 | 待測 | 待測 | |
| gemma-4-26B-A4B-it | llama.cpp | UD-Q4_K_M | 16 GB | 待測 | 待測 | 待測 | SWA |
| gemma-4-31B-it | llama.cpp | Q4_K_M | 18.7 GB | 待測 | 待測 | 待測 | SWA |

## 啟動指令

### Qwen3.5-122B-A10B（vLLM，nvidia-ai-iot image）

模型路徑：`~/Qwen3.5-122B-A10B-NVFP4/resharded`（safetensors，已下載）

```bash
docker run -d \
  --name vllm-qwen35-122b \
  --runtime nvidia \
  --gpus all \
  --ipc=host \
  --network host \
  -v "$HOME/Qwen3.5-122B-A10B-NVFP4/resharded:/model:ro" \
  -v "$HOME/thor-vllm-cache:/root/.cache/vllm" \
  ghcr.io/nvidia-ai-iot/vllm:latest-jetson-thor \
  vllm serve /model \
    --host 0.0.0.0 \
    --port 8000 \
    --max-model-len 16384 \
    --max-num-seqs 2 \
    --gpu-memory-utilization 0.72 \
    --trust-remote-code \
    --quantization compressed-tensors
```

確認就緒：
```bash
curl -s http://localhost:8000/v1/models | python3 -m json.tool
```

### Qwen3-32B（待測）

### gemma-4-26B-A4B-it（待測）

### gemma-4-31B-it（待測）
