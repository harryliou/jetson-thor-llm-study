# Jetson AGX Thor LLM Study

在 NVIDIA Jetson AGX Thor（128 GB unified memory）上跑 LLM 的實驗記錄。

## 硬體

| 項目 | 規格 |
|------|------|
| 機器 | NVIDIA Jetson AGX Thor |
| 記憶體 | 128 GB unified memory（GPU + CPU 共用）|
| GPU | Blackwell sm_110a，**20 SM**，FP4 tensor cores |
| 磁碟 | 936 GB NVMe |

## 實驗紀錄

| 資料夾 | 模型 | 推理引擎 | 狀態 |
|--------|------|----------|------|
| [`qwen/`](qwen/) | Qwen3.5-122B-A10B（NVFP4）| vLLM 0.19.0（nvidia-ai-iot）| ✅ 跑起來，9.7 tok/s |
| [`gemma4/`](gemma4/) | Gemma 4 26B-A4B / 31B（GGUF）| llama.cpp | ✅ 運行中，SWA 問題 |

詳細測試數字見 [COMPARE.md](COMPARE.md)。

## 主要結論

### Thor 的 GPU 算力是邊緣裝置等級

Thor 只有 **20 SM**，相比之下 GB10（DGX Spark）有 48 SM，H100 有 132 SM。SM 數量直接決定 LLM 推理速度的上限，9.7 tok/s 跑 122B 模型是硬體天花板，不是設定問題。

| | SM 數量 | NVFP4 TOPS | 定位 |
|--|--------|-----------|------|
| Jetson AGX Thor | 20 | — | 邊緣裝置（機器人/自駕）|
| GB10（DGX Spark）| 48 | 1000 | 桌面 AI server |
| H100 SXM | 132 | — | datacenter |

### NVFP4：硬體支援但 kernel 不完整

Thor 的 sm_110a 硬體有 FP4 tensor core，NVFP4 模型可以載入並執行。但最高效能的 MoE NVFP4 kernel（`TmaWarpSpecialized`）只針對 datacenter Blackwell（sm_100）編譯，在 sm_110a 上全部 skip，fallback 到次級 kernel（`FLASHINFER_CUTLASS`）。

**「支援 sm_110a」≠「跑得好」**——能跑起來，但不是最優路徑。

### Gemma 4 SWA 問題

Gemma 4 整個家族使用 SWA（Sliding Window Attention），導致 llama.cpp 的 KV cache 跨 request 失效。每次請求都需完整 prefill system prompt（OpenClaw ~21K token 約需 31 秒）。這是模型架構問題，換推理引擎也無法解決。

### 軟體生態與 datacenter 脫節

官方 vLLM、Ollama binary 不支援 sm_110a，需靠 Jetson AI Lab 客製 image（`ghcr.io/nvidia-ai-iot/vllm:latest-jetson-thor`、`ghcr.io/nvidia-ai-iot/llama_cpp:gemma4-jetson-thor`）。

## Docker Images

| Image | 用途 | 備註 |
|-------|------|------|
| `ghcr.io/nvidia-ai-iot/vllm:latest-jetson-thor` | vLLM 推理 | vLLM 0.19.0，CUDA 13.0，sm_110a 可用 |
| `ghcr.io/nvidia-ai-iot/llama_cpp:gemma4-jetson-thor` | llama.cpp 推理 | Gemma 4 GGUF 用 |
