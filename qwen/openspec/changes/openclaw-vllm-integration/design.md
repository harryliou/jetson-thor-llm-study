## Context

openclaw 是一個 AI agent 平台，透過 plugin 系統支援多種模型 provider。內建 `vllm` plugin 使用 OpenAI-compatible API 協議與本地 vLLM 伺服器通訊。

目前狀態：
- `~/.openclaw/agents/main/agent/models.json` 已存在，vLLM provider 部分設定正確，但 `contextWindow` 數值錯誤（128000，實際為 16384）
- openclaw 預設模型仍為 `anthropic/claude-opus-4-6`，沒有 Anthropic auth
- `VLLM_API_KEY` 環境變數未持久化

## Goals / Non-Goals

**Goals:**
- openclaw agent 執行任務時使用本地 Qwen3.5 vLLM，不依賴雲端 API
- 設定持久化（重開機後不需重設）
- 修正 contextWindow 數值符合實際限制

**Non-Goals:**
- 設定 gateway、channels（Telegram/Discord）或 cron jobs
- 多 agent 或多模型 fallback 設定
- vLLM 伺服器本身的設定調整

## Decisions

### 使用 `openclaw onboard --install-daemon` 互動流程

**選擇理由**：相較於 `configure --section model`，`onboard --install-daemon` 一併完成 provider 設定、gateway 啟動、以及將 gateway 安裝為 systemd service，確保重開機後 openclaw 自動啟動。這與 vLLM 需要手動啟動形成對稱 — 兩者都在開機後進入就緒狀態。

**替代方案**：`openclaw configure --section model` → 只設定模型，不安裝 daemon，重開機後需手動重啟 gateway。

### VLLM_API_KEY 使用任意值（dummy）

vLLM 本地伺服器不驗證 API key，openclaw vLLM plugin 需要 key 存在才會將 provider 列入可用清單。持久化至 `~/.bashrc`。

### contextWindow 修正至 16384

從 vLLM API 回傳的 `max_model_len: 16384` 取得正確數值。`maxTokens` 維持 8192（一次輸出合理上限）。

## Risks / Trade-offs

- **vLLM 未運行時 openclaw agent 無法工作** → 每次使用前確認 `docker ps | grep vllm-qwen35`
- **TTFT 10-20 秒** → openclaw 的 timeout 設定需確認是否夠長；若 timeout 太短 agent 會誤判失敗
- **CUDA memory leak（已知）** → crash loop 後需重開機，`--restart on-failure:3` 已限制重試次數

## Migration Plan

1. 執行 `export VLLM_API_KEY=dummy`
2. 執行 `openclaw configure --section model`，在互動流程中選擇 vLLM provider
3. 執行 `openclaw models set vllm//model` 設定預設
4. 修正 `~/.openclaw/agents/main/agent/models.json` 中 `contextWindow: 16384`
5. 將 `export VLLM_API_KEY=dummy` 加入 `~/.bashrc`

**Rollback**：`openclaw models set anthropic/claude-opus-4-6`

## Open Questions

- openclaw agent 的預設 request timeout 是多少？需確認是否 > 30 秒以容納 TTFT
