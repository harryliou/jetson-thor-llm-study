## MODIFIED Requirements

### Requirement: serve.sh 啟動 Gemma 4 llama-server
系統 SHALL 提供 `~/gamma4/serve.sh`，以 Docker 背景模式啟動指定 GGUF 模型，監聽 port 8000，提供 OpenAI-compatible API。模型路徑與 context 大小透過 shell 變數設定，支援選擇性載入 vision projector（mmproj）。

#### Scenario: 正常啟動（純文字模型）
- **WHEN** `MMPROJ_PATH` 未設定或為空，執行 `bash ~/gamma4/serve.sh`
- **THEN** container 在背景啟動，`curl http://localhost:8000/v1/models` 回傳含模型資訊的 JSON，不含 `--mmproj` 參數

#### Scenario: 正常啟動（多模態模型）
- **WHEN** `MMPROJ_PATH` 指向有效的 mmproj GGUF 檔，執行 `bash ~/gamma4/serve.sh`
- **THEN** container 啟動時帶有 `--mmproj` 參數，`docker logs` 確認 vision projector 載入成功

#### Scenario: 已在運行時
- **WHEN** container 已在運行時再次執行 `serve.sh`
- **THEN** 輸出提示 server 已在運行，不重複啟動，exit code 0

#### Scenario: port 8000 被佔用
- **WHEN** port 8000 被其他程序佔用
- **THEN** 輸出明確錯誤訊息，exit code 非 0
