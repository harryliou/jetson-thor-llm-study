## ADDED Requirements

### Requirement: Docker image 支援 Gemma 4 架構
系統 SHALL 提供包含 Gemma4ForCausalLM 架構支援的 vLLM Docker image，標記為 `vllm-thor:gemma4-latest`，可在 Jetson AGX Thor 上運行。

#### Scenario: 驗證 Gemma 4 在 model registry 中
- **WHEN** 執行 `docker run --rm vllm-thor:gemma4-latest python3 -c "...registry check..."`
- **THEN** 輸出包含 `Gemma4ForCausalLM` 字串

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

### Requirement: context window 達 32K tokens 以上
llama-server SHALL 以至少 32,768 tokens 的 context 運行，確保優於 Qwen3.5 的 16,384 限制。

#### Scenario: 確認實際 context window
- **WHEN** server 就緒後呼叫 `curl http://localhost:8000/v1/models`
- **THEN** 回傳 JSON 中 `max_model_len` 值 >= 32768

### Requirement: gpu-memory-utilization 不超過 0.25
serve.sh SHALL 設定 `--gpu-memory-utilization` 不超過 0.25，確保模型 weights + KV cache 不超過硬體可用 VRAM。

#### Scenario: 啟動不 OOM
- **WHEN** 執行 serve.sh 並等待 server 就緒
- **THEN** `docker logs llama-gemma4` 不含 `CUDA out of memory` 錯誤
