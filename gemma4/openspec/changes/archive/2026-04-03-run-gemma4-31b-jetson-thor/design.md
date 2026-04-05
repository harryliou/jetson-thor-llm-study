## Context

Jetson AGX Thor 上已有完整的 vLLM-on-Docker 運行流程（來自 ~/qwen-3.5-122b-a10b-jetson-thor）。現有 `vllm-thor:qwen35-latest` image 基於 `nvcr.io/nvidia/jetson/vllm:latest-jetson`，透過 container commit 方式加入必要 patch。Gemma 4 於 2026-04-02 發布，現有 image（vLLM 0.16.2，2026-02-26 build）不含 Gemma4ForCausalLM，必須拉取最新 NGC image。

硬體條件：
- Jetson AGX Thor，128 GB unified memory，Blackwell GPU（FP4 tensor cores）
- 905 GB NVMe，目前 21% 使用，空間充裕
- 現有 Docker image 大小：vllm-thor:qwen35-latest = 51.8 GB

## Goals / Non-Goals

**Goals:**
- 建立支援 Gemma 4 的 vLLM Docker image
- 以 `~/gamma4/serve.sh` 啟動 Gemma 4 vLLM server（port 8000）
- OpenClaw 透過既有 vLLM provider 串接 Gemma 4，context window 更新至實測值

**Non-Goals:**
- 同時運行 Qwen3.5 與 Gemma 4（VRAM 不夠同時跑兩個）
- 多模態功能（Gemma 4 有視覺能力，但 OpenClaw 不需要）
- 修改 OpenClaw gateway 或 daemon 設定

## Decisions

### Docker image 策略：從既有 image 做 patch-and-commit

**選擇**：拉取最新 `nvcr.io/nvidia/jetson/vllm:latest-jetson`，驗證 Gemma4 支援後，使用 `docker commit` 建立 `vllm-thor:gemma4-latest`。  
**理由**：延續 Qwen 的成功模式（05_patch_existing_image.sh）。若新 image 已乾淨支援 Gemma 4，可能完全不需要 patch。  
**替代方案**：在現有 `vllm-thor:qwen35-latest` 上升級 vLLM → 風險高，依賴鏈複雜。

### serve.sh 移除所有 MoE 相關參數

**選擇**：拿掉 `--reasoning-parser qwen3`、`--tool-call-parser qwen3_coder`、`ENV VLLM_USE_FLASHINFER_MOE_FP4=0`。  
**理由**：Gemma 4 31B 是 dense 模型（非 MoE），這些參數不適用，強制設定反而可能造成錯誤。tool-call-parser 待實測後決定（可能是 `hermes` 或不設定）。  

### gpu-memory-utilization 降低至 0.20

**選擇**：Gemma 4 NVFP4 約 20 GB，128 GB 的 0.20 = 25.6 GB，給模型 weights 的餘裕。  
**理由**：剩餘 ~100 GB 全部給 KV cache，支撐 128K context。  
**替代方案**：0.15（更保守）→ 若 OOM 再調降。

### max-model-len 設為 131072（128K）

**選擇**：直接嘗試 128K（131072 tokens）。  
**理由**：VRAM 充裕，這是 Gemma 4 的設計目標。若 KV cache 分配失敗再降至 32768 或 65536。  

### 模型路徑：~/Gemma-4-31B-IT-NVFP4（無需 reshard）

**選擇**：HuggingFace 直接下載，不做 resharding。  
**理由**：Qwen3.5 需要 reshard 是因為其 MoE 分片格式。Gemma 4 NVFP4 是 dense，NVIDIA 官方直接提供可用格式。

### openclaw contextWindow 待實測後更新

**選擇**：先啟動 vLLM，從 `/v1/models` API 回傳的 `max_model_len` 取得實際值，再更新 `models.json`。  
**理由**：避免設定與實際不符（Qwen 就是被這個問題困擾）。

## Risks / Trade-offs

- **新 NGC image 未必支援 Gemma 4** → 若 Gemma4ForCausalLM 不在 registry，需等待 NVIDIA 更新或手動安裝 vLLM wheel；此為最大風險點
- **tool-call-parser 未知** → 先不設定，測試 OpenClaw tool use 是否正常；若不正常再試 `hermes`
- **128K context 實際 OOM** → 降至 64K 或 32K；仍遠優於 Qwen 的 16K
- **Gemma 4 NVFP4 的 layernorm patch 需求未知** → 啟動時若出現 AttributeError 再比照 Qwen patch 方式處理
- **port 8000 衝突**：若 Qwen container 仍在運行需先停止

## Migration Plan

1. 停止 Qwen container：`docker stop vllm-qwen35`（若在運行）
2. Pull 最新 NGC image：`docker pull nvcr.io/nvidia/jetson/vllm:latest-jetson`
3. 驗證 Gemma4ForCausalLM 在 registry 中
4. Build `vllm-thor:gemma4-latest`（commit 方式）
5. 下載模型：`huggingface-cli download nvidia/Gemma-4-31B-IT-NVFP4`
6. 執行 `~/gamma4/serve.sh`，確認 server 就緒
7. 從 API 取得實際 `max_model_len`
8. 更新 `~/.openclaw/agents/main/agent/models.json` contextWindow
9. 更新 OpenClaw 預設模型至 `vllm//model`

**Rollback**：`docker stop vllm-gemma4 && docker start vllm-qwen35`（Qwen 原有 container/image 不刪除）

## Open Questions

- Gemma 4 31B NVFP4 的實際 tool-call 格式為何？是否需要 `--tool-call-parser`？
- NGC 最新 Jetson vLLM image 的 vLLM 版本？是否已包含 Gemma 4 Day-1 支援？
- OpenClaw 的 request timeout 設定是否 > 30 秒（Gemma 4 TTFT 預計比 Qwen 快，但仍需確認）
