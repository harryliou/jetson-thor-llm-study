## MODIFIED Requirements

### Requirement: vLLM server 的 context window 限制
The system SHALL configure openclaw's vLLM provider entry with `contextWindow: 16384`, matching the server's actual `max_model_len` as returned by the `/v1/models` API.

#### Scenario: models.json contextWindow 正確
- **WHEN** 檢查 `~/.openclaw/agents/main/agent/models.json`
- **THEN** vllm provider 的 model 項目中 `contextWindow` 為 `16384`

#### Scenario: 超過 context 限制的請求被拒絕
- **WHEN** 發送超過 16384 tokens 的請求至 `http://localhost:8000/v1/chat/completions`
- **THEN** vLLM 回傳錯誤，而非靜默截斷或 OOM crash
