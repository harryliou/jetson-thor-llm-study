# Jetson AGX Thor LLM Study

在 NVIDIA Jetson AGX Thor（128 GB unified memory）上跑 LLM 的實驗記錄。

## 硬體

- **機器**：NVIDIA Jetson AGX Thor
- **記憶體**：128 GB unified memory（GPU + CPU 共用）
- **GPU**：Blackwell（sm_110a），支援 FP4 tensor cores
- **磁碟**：936 GB NVMe

## 實驗紀錄

| 資料夾 | 模型 | 推理引擎 | 狀態 |
|--------|------|----------|------|
| [`qwen/`](qwen/) | Qwen3.5-122B-A10B（NVFP4）| vLLM | 放棄（sm_110a 不相容）|
| [`gemma4/`](gemma4/) | Gemma 4 26B-A4B / 31B（GGUF）| llama.cpp | 運行中 |

## 主要結論

- **sm_110a（embedded Blackwell）軟體生態與 datacenter 脫節**：vLLM、Ollama 官方 binary 不支援，需靠 Jetson AI Lab 客製 image
- **Gemma 4 整個家族都有 SWA 問題**：KV cache 跨 request 失效，每次請求都要重新 prefill system prompt
- **Jetson AGX Thor 定位是邊緣裝置**，不是 AI server，能跑 LLM 但不是設計目標
