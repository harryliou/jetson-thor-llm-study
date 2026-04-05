## 1. 初始化 Repo

- [x] 1.1 建立 `README.md`（初稿）：專案目的、硬體環境、與 Qwen 的差異對照表
- [x] 1.2 確認 `.gitignore` 存在（排除模型權重、Docker cache）
- [x] 1.3 **git commit**：`init: add README and project skeleton`

## 2. 嘗試 vLLM + NVFP4（已放棄，記錄留存）

- [x] 2.1 停止 Qwen container：`docker stop vllm-qwen35`
- [x] 2.2 嘗試 NGC image → 401 Unauthorized（tag 已過期）
- [x] 2.3 Surgical patch on vllm 0.16.2 → vision_tower.std_bias weight mismatch
- [x] 2.4 官方 `vllm/vllm-openai:gemma4-cu130`（arm64）→ flashinfer_mm_fp4 kernel 不含 sm_110a
- [x] 2.5 確認根因：Jetson Thor sm_110a 無法使用任何現有 vLLM + NVFP4 image
- [x] 2.6 更新 README.md：完整踩坑紀錄（3 次失敗及根因）

## 3. 改用 llama.cpp + GGUF（Jetson AI Lab 官方方案）

- [x] 3.1 確認方案：Jetson AI Lab 官方文件明確推薦 `ghcr.io/nvidia-ai-iot/llama_cpp:gemma4-jetson-thor`
- [x] 3.2 改寫 `serve.sh`：llama-server + GGUF Q4_K_M + context 131072
- [x] 3.3 更新 README.md：環境表格、使用方式、模型說明全部改為 llama.cpp 方案
- [x] 3.4 **git commit**：`feat: switch to llama.cpp+GGUF, document vLLM failure history`

## 4. 啟動並驗證 llama-server

- [x] 4.1 執行 `bash ~/gamma4/serve.sh`
- [x] 4.2 追蹤 log 直到出現 `server is listening on http://0.0.0.0:8000`
- [x] 4.3 確認 API 就緒：`curl -s http://localhost:8000/v1/models` 回傳正確
- [x] 4.4 記錄實際 context window：n_ctx_train=262144（256K）、n_params=30.7B
- [x] 4.5 更新 README.md：補充實測數據
- [x] 4.6 **git commit**：`feat: verify llama-server, context=256K`

## 5. 串接 OpenClaw

- [x] 5.1 確認 llama-server OpenAI-compatible API 格式與 OpenClaw vLLM provider 相容
- [x] 5.2 設定環境變數：`export VLLM_API_KEY=sk-DUMMY`（llama-server 不需要 key，但 OpenClaw 需要非空值）
- [x] 5.3 設定預設模型：`openclaw models set vllm/gemma-4-31B-it-Q4_K_M.gguf`
- [x] 5.4 更新 `~/.openclaw/openclaw.json` 與 `models.json` 的 `contextWindow` 為 262144
- [x] 5.5 修復 llama-server Jinja2 chat template bug：`value['type'] | upper` 無法處理 array type（如 `["string", "null"]`）
      - 根因：Gemma 4 GGUF 內嵌 chat template 中，tool parameter type 為 nullable 時 OpenClaw 傳入陣列，Jinja2 `upper` filter 不支援陣列
      - 修法：提取並修補 chat template → `gemma4-chat-template-fixed.jinja`，加入 `_vtype` 正規化（array → 取第一個非 null 元素）
      - 在 `serve.sh` 加入 `--jinja --chat-template-file /templates/gemma4-chat-template-fixed.jinja`
- [x] 5.6 持久化環境變數：`export VLLM_API_KEY=sk-DUMMY` 已加入 `~/.bashrc`
- [x] 5.7 更新 README.md：加入 OpenClaw 設定區段（Provider 設定 + Chat Template 修補說明）

## 6. 端對端驗證

- [x] 6.1 確認 `openclaw models status` 顯示正確模型，無 auth 錯誤
- [x] 6.2 執行一次簡單 agent 任務，確認完成（TUI 正常回應）
- [x] 6.3 確認 `docker logs llama-gemma4` 中有請求進入（POST /v1/chat/completions 200）
- [x] 6.4 確認 context window 提升：實測 14,588 tokens prompt（超過 Qwen 16K 上限），slot n_ctx=131072 正常完成
- [x] 6.5 更新 README.md：加入測試結果（日期、任務、結果）
- [x] 6.6 **git commit**：`feat: openclaw integration complete, e2e verified`
