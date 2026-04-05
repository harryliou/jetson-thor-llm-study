## Why

目前 Gemma 4 31B dense 模型在 Thor 上 generation 只有 9.7 tok/s，OpenClaw agent 任務體驗偏慢。Gemma 4 家族包含多個 MoE 與小型變體（26B-A4B、E4B、E2B），其中部分原生支援多模態輸入——而多模態是 OpenClaw 長期整合的目標需求。在決定正式切換前，需要系統性測試各變體並留下可查閱的比較紀錄。

## What Changes

- 對 Gemma 4 家族各模型變體進行標準化 benchmark（prefill 速度、generation 速度、記憶體用量）
- 驗證多模態能力（vision projector 載入、圖片輸入是否正常）
- 更新 `serve.sh` 支援 vision projector 掛載（multimodal）
- 更新 `README.md` 加入完整比較表與各模型踩坑紀錄
- 依測試結果更新 OpenClaw provider 設定指向最佳模型

## Capabilities

### New Capabilities

- `gemma4-model-benchmark`: 標準化測試流程與比較表，涵蓋速度、記憶體、多模態支援，紀錄於 README

### Modified Capabilities

- `vllm-gemma4-server`: serve.sh 需支援 vision projector（`--mmproj`）掛載，以啟用多模態
- `openclaw-gemma4-provider`: 切換模型後 contextWindow 與 model ID 需對應更新

## Impact

- `~/gamma4/serve.sh`：新增 `--mmproj` 參數與對應 volume mount
- `~/gamma4/README.md`：新增模型比較表、各變體測試結果章節
- `~/.openclaw/openclaw.json`：model ID、contextWindow 隨最終選定模型更新
- 需下載新模型 GGUF 檔（26B-A4B Q4_K_M ~14 GB、mmproj ~1 GB）
