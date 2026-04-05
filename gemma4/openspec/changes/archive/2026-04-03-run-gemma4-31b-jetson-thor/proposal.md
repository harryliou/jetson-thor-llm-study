## Why

Qwen3.5-122B-A10B 在 Jetson AGX Thor 上因 OOM 限制只能使用 16,384 token context window，嚴重制約 OpenClaw agent 任務的複雜度。Google 於 2026-04-02 發布的 Gemma 4 31B NVFP4 僅需 ~20 GB VRAM，可在相同硬體上釋放 ~100 GB 給 KV cache，預計實現 128K+ context。

## What Changes

- 拉取最新 `nvcr.io/nvidia/jetson/vllm:latest-jetson` image 並驗證 Gemma 4 架構支援
- 建立 `vllm-thor:gemma4-latest` Docker image（參考 Qwen 的 commit 方式，只在必要時加 patch）
- 下載 `nvidia/Gemma-4-31B-IT-NVFP4` 模型至本機
- 撰寫 Gemma 4 專用 `serve.sh`（移除 MoE 相關參數，擴大 context/seq 設定）
- 將 OpenClaw 模型切換至本地 Gemma 4 vLLM endpoint，更新 contextWindow 至實測值

## Capabilities

### New Capabilities

- `vllm-gemma4-server`: 以 Docker 運行 Gemma 4 31B NVFP4 的 vLLM 伺服器，提供 OpenAI-compatible API
- `openclaw-gemma4-provider`: OpenClaw 串接 Gemma 4 vLLM endpoint，取代 Qwen3.5 成為預設模型

### Modified Capabilities

（無現有 spec 需修改）

## Impact

- `~/gamma4/serve.sh`（新增）：Gemma 4 vLLM 啟動腳本
- `~/.openclaw/agents/main/agent/models.json`：更新 contextWindow 至實測值
- Docker image：新增 `vllm-thor:gemma4-latest`
- 本機磁碟：約 20-25 GB 模型檔案（705 GB 可用，充裕）
- OpenClaw 所有 agent 任務將使用本地 Gemma 4，不依賴雲端 API
