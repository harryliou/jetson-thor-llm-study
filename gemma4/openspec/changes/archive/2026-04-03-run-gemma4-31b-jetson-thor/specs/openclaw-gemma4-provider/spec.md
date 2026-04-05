## ADDED Requirements

### Requirement: OpenClaw 預設模型指向本地 Gemma 4
OpenClaw SHALL 將 `vllm//model` 設定為預設模型，指向 `http://127.0.0.1:8000/v1`，取代 `anthropic/claude-opus-4-6`。

#### Scenario: 確認預設模型
- **WHEN** 執行 `openclaw models status`
- **THEN** `Default` 欄位顯示 `vllm//model`，不顯示 Anthropic 相關錯誤

#### Scenario: 無 Anthropic API key 時仍可運行
- **WHEN** 環境中不存在 `ANTHROPIC_API_KEY`，但 `VLLM_API_KEY` 已設定
- **THEN** `openclaw models status` 不顯示 auth 錯誤，agent 任務可正常發起

### Requirement: contextWindow 數值符合 vLLM 實際回傳
`~/.openclaw/agents/main/agent/models.json` 中 vllm//model 的 `contextWindow` SHALL 與 vLLM `/v1/models` 回傳的 `max_model_len` 一致，且不小於 32768。

#### Scenario: contextWindow 設定正確
- **WHEN** 查看 `~/.openclaw/agents/main/agent/models.json`
- **THEN** vllm//model 的 `contextWindow` 值 >= 32768，與實際 vLLM server 相符

### Requirement: VLLM_API_KEY 持久化
`VLLM_API_KEY` 環境變數 SHALL 持久化至 shell 設定檔（`~/.bashrc`），確保重開機後 OpenClaw vLLM provider 仍可用。

#### Scenario: 重新開啟 shell 後仍有效
- **WHEN** 開啟新的 terminal session
- **THEN** `echo $VLLM_API_KEY` 輸出非空字串

### Requirement: 端對端 agent 任務使用本地模型
OpenClaw agent 執行任務時 SHALL 呼叫本地 vLLM endpoint，不發出任何對 Anthropic/OpenAI 雲端 API 的請求。

#### Scenario: 簡單 agent 任務完成
- **WHEN** 執行一個基本 OpenClaw agent 任務
- **THEN** 任務完成，`docker logs vllm-gemma4` 顯示有請求進入，無雲端 API 呼叫
