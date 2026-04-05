## ADDED Requirements

### Requirement: 統一 benchmark 流程可重複執行
系統 SHALL 提供可重複執行的 benchmark 流程，對每個測試模型量測 prefill 速度（tok/s）、generation 速度（tok/s）、記憶體用量（GB），使用固定 prompt 與固定輸出長度（200 tokens）。

#### Scenario: 執行 benchmark 取得速度數字
- **WHEN** 對運行中的 llama-server 發送標準測試 request（固定 prompt，max_tokens=200）
- **THEN** `docker logs llama-server` 中出現 `prompt eval time` 與 `eval time` 行，可解析出 tok/s 數值

#### Scenario: 記憶體用量量測
- **WHEN** llama-server 啟動並載入模型後
- **THEN** `docker stats --no-stream` 顯示 container 記憶體用量（GiB），`free -h` 顯示系統可用記憶體

### Requirement: 多模態 vision 能力驗證
支援 vision 的模型 SHALL 通過圖片輸入測試：使用本機圖片以 base64 inline 格式送入 `/v1/chat/completions`，確認模型可正常回應圖片內容描述。

#### Scenario: Vision 路徑正常
- **WHEN** 對載有 mmproj 的 llama-server 發送含 base64 圖片的 chat completion request
- **THEN** 回應包含對圖片內容的描述，HTTP status 200，無 500 錯誤

#### Scenario: 無 mmproj 的模型拒絕圖片輸入
- **WHEN** 對未載 mmproj 的 llama-server 發送含圖片的 request
- **THEN** server 回傳明確錯誤（非靜默忽略），或 README 記錄此限制

### Requirement: 比較結果記錄於 README
README.md SHALL 包含所有已測試模型的比較表，欄位包含：模型名稱、架構、量化格式、檔案大小、記憶體用量、prefill tok/s、generation tok/s、多模態支援、備註。

#### Scenario: README 比較表存在且完整
- **WHEN** 查看 `~/gamma4/README.md`
- **THEN** 存在一個包含至少 2 個已測試模型的比較表，每個模型都有 prefill 與 generation 速度的實測數字（非估計值）

#### Scenario: 踩坑紀錄更新
- **WHEN** 測試過程中遇到任何問題（下載失敗、相容性問題、格式錯誤等）
- **THEN** 該問題記錄於 README 的踩坑紀錄章節，包含根因與解法
