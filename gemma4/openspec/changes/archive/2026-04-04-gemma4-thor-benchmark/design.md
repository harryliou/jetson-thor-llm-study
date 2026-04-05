## Context

Jetson AGX Thor（128 GB unified memory，Blackwell sm_110a）上目前跑 Gemma 4 31B Q4_K_M（dense），generation 9.7 tok/s。推理引擎為 llama.cpp（`ghcr.io/nvidia-ai-iot/llama_cpp:gemma4-jetson-thor`），透過 OpenAI-compatible API 串接 OpenClaw。

實測發現速度瓶頸是 dense 31B 參數量本身，context 大小影響有限（32K vs 131K 速度幾乎相同）。Gemma 4 家族有 MoE 與小型變體，部分支援 vision（帶 mmproj 檔案）。

**測試候選：**

| 模型 | 架構 | 活躍參數 | 多模態 | 預期 gen 速度 |
|------|------|---------|--------|--------------|
| gemma-4-31B-it Q4_K_M | Dense | 31B | ✗（無 mmproj）| 9.7 tok/s（基準）|
| gemma-4-26B-A4B-it Q4_K_M | MoE | 4B active | ✓（有 mmproj）| ~40-70 tok/s（預估）|
| gemma-4-E4B-it Q4_K_M | Dense | 4B | ✓ | ~80+ tok/s（預估）|

## Goals / Non-Goals

**Goals:**
- 以統一的 benchmark 流程比較各模型的 prefill 速度、generation 速度、記憶體用量
- 確認各模型的多模態能力（mmproj 載入、圖片輸入能否正常完成 tool call）
- 更新 serve.sh 支援 `--mmproj` 掛載
- 將比較結果與踩坑紀錄記入 README，作為長期參考

**Non-Goals:**
- 不測試量化精度以外的品質 benchmark（MMLU、HumanEval 等）
- 不測試 E2B（2B 太小，不符 OpenClaw agent 任務需求）
- 不自行編譯 llama.cpp image（使用現有 Jetson AI Lab 官方 image）

## Decisions

### D1：使用 llama.cpp 的 `timings` log 作為速度量測來源

**選擇**：從 `docker logs` 解析 `prompt eval time` / `eval time`，而非用 wall clock time 算 token/s。

**理由**：wall clock 包含網路延遲與 Docker overhead；llama.cpp 內部 timings 只量推理本身，更乾淨。

**替代方案**：用 `/v1/chat/completions` 的 `usage` 搭配 wall clock → 有 overhead，排除。

---

### D2：多模態測試用固定圖片 + 固定 prompt

**選擇**：準備一張本機測試圖（截圖或靜態圖），搭配固定 prompt「描述圖片內容」，確認 vision 路徑可通。

**理由**：OpenClaw 主要用途是接收用戶傳來的圖片並進行分析，能完成基本 vision 任務即代表整合路徑正確。

---

### D3：serve.sh 用環境變數控制是否載入 mmproj

**選擇**：在 serve.sh 加入 `MMPROJ_PATH` 變數，非空時才加 `--mmproj` 參數。

**理由**：31B 目前沒有 mmproj；切換模型時不需要改多處，只改變數即可。

---

### D4：benchmark 順序：26B-A4B 優先

**選擇**：先測 26B-A4B Q4_K_M，再視需要測 E4B。

**理由**：26B-A4B 的 MoE 特性讓它在「速度 vs 能力」的 trade-off 上最有吸引力；如果夠快且品質可接受，E4B 就不需要測。

## Risks / Trade-offs

- **[Risk] 26B-A4B mmproj 與 llama.cpp image 版本不相容** → 先確認 image 內 llama.cpp 版本支援 `--mmproj` + MoE，若不支援改用 E4B
- **[Risk] MoE 模型在 llama.cpp 的 GPU offload 可能不完整** → 觀察啟動 log 的 offload layer 數，若未全 offload 記錄原因
- **[Risk] 下載 26B-A4B Q4_K_M（~14 GB）+ mmproj（~1 GB）需要時間** → 用 `hf_hub_download` 支援斷點續傳

## Migration Plan

1. 停現有 llama-gemma4 container
2. 下載新模型 GGUF 至 `~/gamma4/models/`
3. 更新 serve.sh（MMPROJ_PATH、MODEL_PATH）
4. 重啟 server，執行 benchmark
5. 依結果更新 openclaw.json（model ID、contextWindow）
6. 若新模型不理想，還原 MODEL_PATH 至 31B 即可回滾

## Open Questions

- 26B-A4B 的 mmproj 需要用 BF16 還是 F16 版本？（llama.cpp 通常偏好 F16）
- OpenClaw 傳圖片的 API 格式（base64 inline 或 URL）是否與 llama.cpp vision 相容？
