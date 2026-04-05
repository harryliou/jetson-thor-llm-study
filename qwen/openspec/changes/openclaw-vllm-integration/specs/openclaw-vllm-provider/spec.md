## ADDED Requirements

### Requirement: VLLM_API_KEY 環境變數持久化
系統 SHALL 在 `~/.bashrc` 中設定 `VLLM_API_KEY` 環境變數（值為任意非空字串），使 openclaw vLLM plugin 在每次 shell 啟動後自動可用。

#### Scenario: 新開 shell 後 provider 可見
- **WHEN** 使用者開啟新 terminal
- **THEN** `openclaw models list --all --provider vllm` 列出 `vllm//model`

### Requirement: openclaw 預設模型為 vllm//model
系統 SHALL 將 openclaw 的預設模型設定為 `vllm//model`，使所有 agent 任務預設使用本地 Qwen3.5。

#### Scenario: models status 顯示正確預設
- **WHEN** 執行 `openclaw models status`
- **THEN** `Default` 欄位顯示 `vllm//model`

#### Scenario: agent 任務使用本地模型
- **WHEN** 執行任意 openclaw agent 任務（如 `openclaw agent`）
- **THEN** 請求發送至 `http://127.0.0.1:8000/v1/chat/completions`，不觸發任何雲端 API

### Requirement: vLLM provider 透過互動流程設定
系統 SHALL 透過 `openclaw configure --section model` 的互動流程完成 vLLM provider 設定，確保 auth-profiles.json 與 models.json 狀態一致。

#### Scenario: configure 完成後 provider auth 正常
- **WHEN** `openclaw configure --section model` 流程完成
- **THEN** `openclaw models status` 的 Auth overview 顯示 vllm provider 有有效認證
