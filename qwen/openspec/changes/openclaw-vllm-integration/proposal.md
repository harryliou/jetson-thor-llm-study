## Why

vLLM 已在 Jetson AGX Thor 上成功運行 Qwen3.5-122B-A10B（NVFP4），提供 OpenAI 相容 API。現在需要將 openclaw agent 串接至這個本地模型，取代雲端 API，讓 agent 任務完全在地端執行。

## What Changes

- 設定 openclaw 的 vLLM provider，指向 `http://127.0.0.1:8000/v1`
- 將 openclaw 預設模型切換為 `vllm//model`
- 設定 `VLLM_API_KEY` 環境變數（持久化至 shell 設定檔）
- 修正 `models.json` 中 `contextWindow` 數值（128000 → 16384，符合實際限制）

## Capabilities

### New Capabilities

- `openclaw-vllm-provider`: 設定 openclaw vLLM provider 並指定本地模型為預設

### Modified Capabilities

- `vllm-model-server`: context window 限制從未記錄更新為明確的 16384 tokens

## Impact

- `~/.openclaw/agents/main/agent/models.json`：更新 contextWindow
- `~/.bashrc` 或 `~/.profile`：新增 `VLLM_API_KEY` 環境變數
- openclaw 所有 agent 任務將使用本地 Qwen3.5 而非雲端模型
