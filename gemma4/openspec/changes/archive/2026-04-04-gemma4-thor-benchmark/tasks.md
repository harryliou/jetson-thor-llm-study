## 1. 準備 benchmark 工具

- [x] 1.1 確認 docker logs 可正確解析 `prompt eval time` / `eval time`，建立標準量測指令（curl + log grep）
- [x] 1.2 準備本機測試圖片（截圖或靜態圖），確認可以 base64 encode 為 inline 格式

## 2. Baseline：記錄 31B dense 完整數字

- [x] 2.1 以 context=32768 啟動 llama-gemma4（現有 serve.sh）
- [x] 2.2 執行 benchmark：記錄 prefill tok/s、generation tok/s、docker stats 記憶體用量
- [x] 2.3 更新 README 比較表（31B 欄位填入實測數字）

## 3. 下載 26B-A4B 模型

- [x] 3.1 用 `hf_hub_download` 下載 `unsloth/gemma-4-26B-A4B-it-GGUF` 的 `gemma-4-26B-A4B-it-UD-Q4_K_M.gguf` 至 `~/gamma4/models/`
- [x] 3.2 下載 `mmproj-F16.gguf`（vision projector）至 `~/gamma4/models/`

## 4. 更新 serve.sh 支援 mmproj

- [x] 4.1 在 serve.sh 加入 `MMPROJ_PATH` 變數與對應 volume mount
- [x] 4.2 加入條件邏輯：`MMPROJ_PATH` 非空時才加 `--mmproj` 參數
- [x] 4.3 更新 `MODEL_PATH` 指向 26B-A4B Q4_K_M

## 5. Benchmark：26B-A4B MoE

- [x] 5.1 停舊 container，以 26B-A4B + mmproj 啟動 server，確認所有層 offload 到 GPU
- [x] 5.2 執行 benchmark：記錄 prefill tok/s、generation tok/s、記憶體用量
- [x] 5.3 執行 vision 測試：base64 圖片送入，確認回應正常（HTTP 200，有描述內容）
- [x] 5.4 更新 README 比較表（26B-A4B 欄位）

## 6. 更新 OpenClaw 設定

- [x] 6.1 更新 `~/.openclaw/openclaw.json`：model ID 指向新模型，contextWindow 與 serve.sh CONTEXT 一致
- [x] 6.2 執行 `openclaw models status` 確認無錯誤
- [x] 6.3 發送一個基本 agent 任務，確認 docker logs 有收到請求且完成

## 7. 完善 README

- [x] 7.1 確認 README 比較表包含所有已測試模型的完整數字
- [x] 7.2 補充踩坑紀錄（下載問題、mmproj 相容性、vision 格式等）
- [x] 7.3 更新「已知限制」章節反映當前選定模型的實際狀況
