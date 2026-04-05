## 1. 準備環境

- [ ] 1.1 確認 vLLM 正在運行：`curl -s http://localhost:8000/v1/models | python3 -m json.tool`
- [ ] 1.2 設定暫時環境變數：`export VLLM_API_KEY=dummy`

## 2. 執行 onboard 流程（含 daemon 安裝）

- [ ] 2.1 執行 `openclaw onboard --install-daemon`
- [ ] 2.2 在流程中選擇 vLLM 作為 provider
- [ ] 2.3 在流程中輸入 base URL：`http://127.0.0.1:8000/v1`
- [ ] 2.4 在流程中輸入 model ID：`/model`
- [ ] 2.5 確認 gateway daemon 安裝成功（systemd service）

## 3. 設定預設模型

- [ ] 3.1 執行 `openclaw models set vllm//model`
- [ ] 3.2 確認 `openclaw models status` 的 Default 欄位顯示 `vllm//model`

## 4. 修正 contextWindow

- [ ] 4.1 編輯 `~/.openclaw/agents/main/agent/models.json`，將 `contextWindow` 從 128000 改為 16384
- [ ] 4.2 確認修改後檔案 JSON 格式正確：`python3 -m json.tool ~/.openclaw/agents/main/agent/models.json`

## 5. 持久化環境變數

- [ ] 5.1 將 `export VLLM_API_KEY=dummy` 加入 `~/.bashrc`
- [ ] 5.2 執行 `source ~/.bashrc` 並確認 `echo $VLLM_API_KEY` 輸出非空

## 6. 端對端驗證

- [ ] 6.1 執行 `openclaw models list --provider vllm` 確認 `vllm//model` 出現（不需 `--all`）
- [ ] 6.2 確認 gateway daemon 狀態：`openclaw gateway status` 或 `systemctl status openclaw`
- [ ] 6.3 執行一次簡單 agent 任務，確認回應來自本地 Qwen3.5
