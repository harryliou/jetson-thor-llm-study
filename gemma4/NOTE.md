# Gemma 4 on Jetson AGX Thor

從 Qwen3.5-122B-A10B 搬移至 Gemma 4 31B-IT-NVFP4，目標是改善 OpenClaw agent 的 context window 限制。

---

## 為什麼換

| 問題 | Qwen3.5（舊）| Gemma 4 31B NVFP4 |
|------|-------------|-------------------|
| Context window | 16,384 token（OOM 限制）| 預計 128K+（VRAM 充裕）|
| VRAM 用量 | ~75-80 GB | 估計 ~20 GB |
| OpenClaw 整合 | 自己串接 | NVIDIA + Google 官方推薦 |
| 推理速度 | 18.9 tok/s | 預計更快（31B dense vs 10B active）|

---

## 模型資訊

- HuggingFace: `nvidia/Gemma-4-31B-IT-NVFP4`
- 架構: Dense 31B，NVFP4 量化（Blackwell FP4 tensor cores）
- 授權: Apache 2.0
- 官方支援: vLLM Day-1，Jetson AGX Thor / Blackwell 確認支援

---

## 硬體

- NVIDIA Jetson AGX Thor（128 GB unified memory）
- GPU: Blackwell，支援 FP4 tensor cores
- 預計 VRAM 用量: ~20 GB → 剩餘 ~100 GB 可給 KV cache（長 context）

---

## 實測結果

### Gemma 4 31B Q4_K_M（llama.cpp）

| Context | 記憶體用量 | 可用記憶體 | Prefill | Generation |
|---------|-----------|-----------|---------|------------|
| 131072  | 85.7 GB   | 430 MB    | timeout | timeout    |
| 32768   | 17.8 GB   | 93 GB     | 57 tok/s | 9.7 tok/s |

- 131072 context 時 KV cache + CUDA buffer 吃掉 ~53 GB，系統記憶體見底導致 timeout
- 32768 context 後記憶體恢復正常，但 9.7 tok/s 對 OpenClaw agent 互動仍偏慢
- 下一步：評估換較小模型

---

## 待辦

- [ ] 確認目前 Jetson 上 vLLM 版本是否支援 Gemma 4（需 vLLM >= 25.09）
- [ ] 下載 `nvidia/Gemma-4-31B-IT-NVFP4`
- [ ] 測試 vLLM serve
- [ ] 確認實際可用 context length
- [ ] 串接 OpenClaw（`openclaw configure --section model`）
- [ ] 比較 agent 任務效果

---

## 參考

- [nvidia/Gemma-4-31B-IT-NVFP4](https://huggingface.co/nvidia/Gemma-4-31B-IT-NVFP4)
- [NVIDIA Blog: Bringing AI Closer to the Edge with Gemma 4](https://developer.nvidia.com/blog/bringing-ai-closer-to-the-edge-and-on-device-with-gemma-4/)
- [NVIDIA Blog: From RTX to Spark - Gemma 4 Local Agentic AI](https://blogs.nvidia.com/blog/rtx-ai-garage-open-models-google-gemma-4/)
- [MarkTechPost: OpenClaw + Gemma 4](https://www.marktechpost.com/2026/04/02/defeating-the-token-tax-how-google-gemma-4-nvidia-and-openclaw-are-revolutionizing-local-agentic-ai-from-rtx-desktops-to-dgx-spark/)
