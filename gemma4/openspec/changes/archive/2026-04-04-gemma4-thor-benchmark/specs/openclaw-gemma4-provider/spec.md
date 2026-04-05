## MODIFIED Requirements

### Requirement: OpenClaw 預設模型指向本地 Gemma 4
OpenClaw SHALL 將本地 llama-server 上實際運行的模型設為預設模型，model ID 與 contextWindow 須與 `curl http://localhost:8000/v1/models` 回傳值一致。

#### Scenario: 確認預設模型 ID 與 server 一致
- **WHEN** 執行 `openclaw models status`
- **THEN** 顯示的 model ID 與 `curl http://localhost:8000/v1/models` 回傳的 `id` 欄位相同

#### Scenario: 無 Anthropic API key 時仍可運行
- **WHEN** 環境中不存在 `ANTHROPIC_API_KEY`，但 `VLLM_API_KEY` 已設定
- **THEN** `openclaw models status` 不顯示 auth 錯誤，agent 任務可正常發起

### Requirement: contextWindow 數值符合實際運行設定
`~/.openclaw/openclaw.json` 中的 `contextWindow` SHALL 等於 `serve.sh` 中設定的 `CONTEXT` 值，確保 OpenClaw 不送出超過 server 接受上限的 request。

#### Scenario: contextWindow 與 serve.sh CONTEXT 一致
- **WHEN** 查看 `~/.openclaw/openclaw.json` 與 `~/gamma4/serve.sh`
- **THEN** `contextWindow` 值等於 `CONTEXT` 變數值

#### Scenario: 端對端 agent 任務完成
- **WHEN** 執行一個基本 OpenClaw agent 任務
- **THEN** 任務完成，`docker logs llama-gemma4` 顯示有請求進入，無 timeout 錯誤
