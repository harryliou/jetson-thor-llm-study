# Qwen3.5-122B-A10B on Jetson AGX Thor

在 NVIDIA Jetson AGX Thor（128 GB 統一記憶體）上，以 NVFP4 精度透過 vLLM 運行 Qwen3.5-122B-A10B MoE 大型語言模型，提供 OpenAI 相容 API。

---

## 硬體 / 系統需求

| 項目 | 需求 |
|------|------|
| 硬體 | NVIDIA Jetson AGX Thor（128 GB unified memory）|
| GPU | Blackwell，支援 FP4 tensor cores |
| 作業系統 | Ubuntu 24.04 LTS（aarch64）|
| CUDA 驅動 | 580.00+（CUDA 13.0）|
| Docker | 29.x+，需 nvidia-container-toolkit |
| 可用磁碟 | 至少 120 GB（Docker image ~52 GB + 模型 ~71 GB）|

---

## 這套方案做了什麼

本方案基於 [patrickbdevaney/qwen-3.5-122b-a10b-jetson-thor](https://github.com/patrickbdevaney/qwen-3.5-122b-a10b-jetson-thor)，核心是 vLLM，但針對 Jetson AGX Thor 做了以下關鍵處理：

### 1. vLLM 原始碼 Bug 修復（Patch）

vLLM（commit `6283021`）在 Jetson Thor 上載入 Qwen3.5 時有一個 bug：

**問題**：`RMSNormGated.__init__()` 缺少 `activation` 參數，但 `forward()` 在執行時會存取 `self.activation`，導致：
```
AttributeError: 'RMSNormGated' object has no attribute 'activation'
```

**修法**：在 `vllm/model_executor/layers/layernorm.py` 的 `__init__` 加入：
```python
activation: str = "silu",   # 加到 signature
self.activation = activation # 加到 body
```

這個修復已 bake 進 `vllm-thor-qwen35-nvfp4.tar.zst` 這個 Docker image（`vllm-thor-qwen35-latest.tar.gz` 則是**未修復版**）。

### 2. 停用有問題的 FlashInfer MoE FP4 kernel

FlashInfer 的 MoE FP4 kernel 在此版本有 bug，透過環境變數繞過：
```
VLLM_USE_FLASHINFER_MOE_FP4=0
```
注意：FlashInfer 的**一般 attention kernel** 仍正常啟用（`--attention-backend FLASHINFER`），只有 MoE 的 FP4 路徑被停用。

### 3. 模型量化：BF16 → NVFP4（W4A4）

原始 Qwen3.5-122B-A10B 為 BF16 格式（~234 GB），轉換為 NVFP4（compressed-tensors 格式，~71 GB）：

| 格式 | 精度 | 大小 | 說明 |
|------|------|------|------|
| 原始 BF16 | 16 bits/weight | ~234 GB | HuggingFace 官方 |
| NVFP4 | 4 bits/weight | ~71 GB | W4A4，Blackwell FP4 tensor cores |

NVFP4 利用 Blackwell GPU 原生的 FP4 tensor cores，不是純軟體模擬，因此效率高。

### 4. MoE Expert 重新分片（Reshard）

Qwen3.5-122B-A10B 是 MoE 架構（122B 總參數，每次 forward 啟用約 10B）。原始模型有 39 個 shard，為了讓單 GPU 推理效率最佳化，重新分片為 8 個 shard，並調整 expert weight layout。

### 成效

| 指標 | 數值 | 備注 |
|------|------|------|
| 解碼速率 | **18.9 tokens/s** | 單 GPU |
| 首 token 延遲（TTFT）| **10-20 秒** | 無 `--enforce-eager`，暖機後 |
| 首 token 延遲（有 `--enforce-eager`）| ~120 秒 | **不建議使用** |
| 峰值 VRAM（初始化）| ~97 GB | 128 GB unified memory 足夠 |
| 穩態 VRAM | ~75-80 GB | |
| 最大 context 長度 | 16,384 tokens | 更長會 OOM |
| 最大並行請求數 | 2 | 更高會增加 warmup 時間 |
| 首次啟動（CUDA graph warmup）| ~15-25 分鐘 | 後續啟動因有快取大幅縮短 |

---

## 參考資料

- Docker image + 腳本：[patrickbdevaney/qwen-3.5-122b-a10b-jetson-thor](https://github.com/patrickbdevaney/qwen-3.5-122b-a10b-jetson-thor)
- Docker image（HuggingFace）：`patrickbdevaney/Qwen3.5-122B-A10B-NVFP4-vllm-docker-jetson-agx-thor`
- 預建 NVFP4 模型：`patrickbdevaney/qwen-3.5-122b-a10b-nvfp4-resharded`

---

## 專案結構

```
~/qwen/
├── README.md                  # 本文件
├── pyproject.toml             # uv 專案設定（huggingface_hub 依賴）
├── uv.lock                    # 鎖定依賴版本
├── .venv/                     # uv 虛擬環境
└── openspec/                  # 實作規格文件

~/vllm-image/                  # vLLM Docker 映像下載暫存
~/Qwen3.5-122B-A10B-NVFP4/
│   └── resharded/             # NVFP4 模型權重（伺服器掛載路徑）
~/thor-vllm-cache/             # CUDA graph 快取（加速重啟）
~/qwen-3.5-122b-a10b-jetson-thor/  # 官方腳本 repo
    └── scripts/
        └── 03_serve.sh
```

---

## 安裝步驟

### 1. 安裝 uv

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
# 重開 terminal 或執行：
source $HOME/.cargo/env
```

### 2. 初始化 Python 環境

```bash
cd ~/qwen
uv venv
uv add huggingface_hub
# huggingface CLI 安裝後為 hf 指令（非 huggingface-cli）
uv run hf --version
```

### 3. 安裝 nvidia-container-toolkit

```bash
# 下載 GPG key（dearmor 後再 sudo cp）
curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey > /tmp/nvidia.gpg
gpg --dearmor < /tmp/nvidia.gpg > /tmp/nvidia-keyring.gpg
sudo cp /tmp/nvidia-keyring.gpg /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg

# 加入 apt repo
curl -s -L https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list \
  | sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' \
  > /tmp/nvidia-container-toolkit.list
sudo cp /tmp/nvidia-container-toolkit.list /etc/apt/sources.list.d/nvidia-container-toolkit.list

# 安裝
sudo apt-get update && sudo apt-get install -y nvidia-container-toolkit
```

### 4. 設定 Docker nvidia Runtime

```bash
sudo nvidia-ctk runtime configure --runtime=docker
sudo systemctl restart docker
# 驗證
docker info | grep -A3 Runtimes
```

### 5. 下載 vLLM Docker 映像（使用已套用 patch 的版本）

HuggingFace repo 有兩個 Docker image 檔案：

| 檔案 | 內容 |
|------|------|
| `vllm-thor-qwen35-latest.tar.gz` | 原始 runtime（**未套用 patch**，不建議使用）|
| `vllm-thor-qwen35-nvfp4.tar.zst` | **套用 RMSNormGated patch 的版本**（應使用此版）|

```bash
mkdir -p ~/vllm-image
cd ~/qwen

# 下載已 patch 的版本（~15.6 GB）
uv run hf download \
  patrickbdevaney/Qwen3.5-122B-A10B-NVFP4-vllm-docker-jetson-agx-thor \
  --include "vllm-thor-qwen35-nvfp4.tar.zst" \
  --local-dir ~/vllm-image

# 解壓並載入（OCI 格式）
zstd -d ~/vllm-image/vllm-thor-qwen35-nvfp4.tar.zst -o /tmp/nvfp4.tar
docker load -i /tmp/nvfp4.tar
rm /tmp/nvfp4.tar

# 確認
docker images | grep vllm-thor
```

> **說明**：`vllm-thor-qwen35-nvfp4.tar.zst` 套用了 `RMSNormGated activation` patch，
> 少了這個 patch 啟動時會出現 `AttributeError: 'RMSNormGated' object has no attribute 'activation'`。

### 6. Clone 官方腳本 repo

```bash
git clone https://github.com/patrickbdevaney/qwen-3.5-122b-a10b-jetson-thor.git \
  ~/qwen-3.5-122b-a10b-jetson-thor
```

### 7. 下載預建 NVFP4 模型權重

> **注意**：官方 repo 的 `01_reshard_nvfp4.sh` 有已知 bug（缺少轉換腳本，見
> [issue #1](https://github.com/patrickbdevaney/qwen-3.5-122b-a10b-jetson-thor/issues/1)）。
> 請直接下載作者已完成的 resharded 版本，無需自行轉換。

```bash
mkdir -p ~/Qwen3.5-122B-A10B-NVFP4/resharded
cd ~/qwen

# 下載預建 NVFP4 resharded 模型（~71 GB，8 個 shard）
uv run hf download patrickbdevaney/qwen-3.5-122b-a10b-nvfp4-resharded \
  --local-dir ~/Qwen3.5-122B-A10B-NVFP4/resharded

# 將檔案移到正確位置（下載後多一層目錄）
mv ~/Qwen3.5-122B-A10B-NVFP4/resharded/resharded/* ~/Qwen3.5-122B-A10B-NVFP4/resharded/
rmdir ~/Qwen3.5-122B-A10B-NVFP4/resharded/resharded

# 確認（預期：8）
ls ~/Qwen3.5-122B-A10B-NVFP4/resharded/*.safetensors | wc -l
```

### 8. 建立 CUDA Graph 快取目錄

```bash
mkdir -p ~/thor-vllm-cache
```

---

## 運行伺服器

### 啟動

```bash
~/qwen/serve.sh
# 輸入 sudo 密碼後即返回終端，server 在背景運行
```

> - **首次啟動**約需 10-20 分鐘進行 CUDA graph warmup，之後再啟動會快很多
> - 使用 `--restart on-failure:3`：失敗最多重試 3 次，不會無限 crash loop
> - **重開機後需手動執行 `~/qwen/serve.sh`**（Jetson CUDA memory 在 crash 後不會自動釋放，建議重開機後確認記憶體乾淨再啟動）
> - 禁止加 `--enforce-eager`，會導致首 token 延遲 ~120 秒

### 查看 log

```bash
docker logs -f vllm-qwen35
# Ctrl+C 離開 log（server 繼續運行）
```

等待出現以下訊息代表就緒：
```
INFO:     Application startup complete.
```

### 確認伺服器是否在運行

```bash
curl -s http://localhost:8000/v1/models | python3 -m json.tool
# 有回應 = 正在運行；Connection refused = 未啟動
```

### 停止伺服器

```bash
docker stop vllm-qwen35
```

### 重新啟動

```bash
docker start vllm-qwen35
# 第二次啟動因有 CUDA graph 快取，速度明顯快於首次
```

---

## API 使用方式

伺服器提供 **OpenAI 相容** API，可直接替換 `openai` SDK 的 base URL。

### curl 範例

```bash
# 預設（開啟思考模式，回應較慢但推理能力強）
curl -X POST http://localhost:8000/v1/chat/completions -H "Content-Type: application/json" -d '{"model":"/model","messages":[{"role":"user","content":"你好，請介紹一下你自己"}]}'
```

```bash
# 關閉思考模式（日常對話、簡單指令，速度快）
curl -X POST http://localhost:8000/v1/chat/completions -H "Content-Type: application/json" -d '{"model":"/model","messages":[{"role":"user","content":"你好"}],"chat_template_kwargs":{"enable_thinking":false}}'
```

### Python 範例（使用 openai SDK）

```bash
cd ~/qwen
uv add openai
```

```python
from openai import OpenAI

client = OpenAI(
    base_url="http://localhost:8000/v1",
    api_key="none",  # vLLM 不需要 API key
)

response = client.chat.completions.create(
    model="/model",
    messages=[
        {"role": "user", "content": "你好，請介紹一下你自己"}
    ]
)
print(response.choices[0].message.content)
```

---

## 效能參考

| 指標 | 數值 |
|------|------|
| 解碼速率 | ~18.9 tokens/s |
| 首 token 延遲（TTFT，暖機後）| 10-20 秒 |
| 峰值 VRAM | ~97 GB |
| 穩態 VRAM | ~75-80 GB |
| 最大上下文長度 | 16,384 tokens |
| 最大並行請求 | 2 |

---

## 常見問題

**Q: 首次啟動卡在 warmup 很久？**
正常。CUDA graph warmup 需要 10-20 分鐘。第二次啟動因為有 `~/thor-vllm-cache` 快取，會明顯更快。

**Q: 出現 `AttributeError: 'RMSNormGated' object has no attribute 'activation'`？**
使用了未 patch 的 Docker image（`vllm-thor-qwen35-latest.tar.gz`）。請改用 `vllm-thor-qwen35-nvfp4.tar.zst` 版本。

**Q: 出現 OOM（Out of Memory）錯誤？**
確認 `--gpu-memory-utilization` 未超過 `0.72`，且沒有其他程序佔用大量 GPU 記憶體（`nvidia-smi` 查看）。

**Q: 下載中斷可以續傳嗎？**
可以。`uv run hf download` 支援斷點續傳，重新執行同一指令即可。

**Q: 出現 `Free memory on device cuda:0 (XX/122.82 GiB) is less than desired GPU memory utilization`？**
Jetson 上 CUDA memory 在 container crash 後不會立即釋放，crash loop 會讓可用記憶體越來越少。解法：**重開機**，再執行 `~/qwen/serve.sh`。重開機後記憶體應回到 ~118 GiB 可用。

**Q: `01_reshard_nvfp4.sh` 失敗？**
已知 bug，缺少 `convert_to_nvfp4_moe_kernel_format.py`，見 [issue #1](https://github.com/patrickbdevaney/qwen-3.5-122b-a10b-jetson-thor/issues/1)。
請直接使用 `patrickbdevaney/qwen-3.5-122b-a10b-nvfp4-resharded` 預建模型。
