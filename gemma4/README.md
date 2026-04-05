# Gemma 4 on Jetson AGX Thor

從 Qwen3.5-122B-A10B 遷移至 Gemma 4 31B，目標是突破 OpenClaw agent 的 context window 限制。

## 為什麼換

| | Qwen3.5-122B-A10B（舊）| Gemma 4 31B（新）|
|---|---|---|
| Context window | 16,384 token（OOM 限制）| **262,144（256K）**|
| VRAM 用量 | ~75–80 GB | ~18.7 GB |
| 模型架構 | MoE（10B active / 122B total）| Dense 31B |
| 量化格式 | NVFP4（resharded）| Q4_K_M GGUF |
| 推理引擎 | vLLM | llama.cpp |
| 生成速度 | ~N/A（OOM 邊緣）| ~8–10 tok/s |

Qwen 在這台機器上只能跑到 16K context（再多就 OOM），而且 NVFP4 量化在 Jetson Thor 上有 CUDA 相容性問題（詳見踩坑紀錄）。Gemma 4 31B Q4_K_M 只佔 18.7 GB，256K context 全開，穩定運行。

## 硬體

- **機器**：NVIDIA Jetson AGX Thor
- **記憶體**：128 GB unified memory（GPU + CPU 共用）
- **GPU**：Blackwell（sm_110a），支援 FP4 tensor cores
- **磁碟**：936 GB NVMe

## 模型

### gemma-4-26B-A4B-it（MoE，目前使用）

- **HuggingFace**：`unsloth/gemma-4-26B-A4B-it-GGUF`
- **量化格式**：UD-Q4_K_M GGUF
- **架構**：MoE，26B 總參數，4B active（推理速度接近 4B）
- **多模態**：✓（需另下載 mmproj）
- **本機路徑**：`~/gamma4/models/gemma-4-26B-A4B-it-UD-Q4_K_M.gguf`

```python
from huggingface_hub import hf_hub_download
# 主模型（~14 GB）
hf_hub_download(
    repo_id='unsloth/gemma-4-26B-A4B-it-GGUF',
    filename='gemma-4-26B-A4B-it-UD-Q4_K_M.gguf',
    local_dir='/home/asus/gamma4/models',
)
# Vision projector（~1 GB）
hf_hub_download(
    repo_id='unsloth/gemma-4-26B-A4B-it-GGUF',
    filename='mmproj-F16.gguf',
    local_dir='/home/asus/gamma4/models',
)
```

### gemma-4-26B-A4B-it（MoE）

已測試但不推薦用於 default OpenClaw：SWA 架構導致 KV cache 跨 request 失效，每次請求都要重新 prefill 26K system prompt（~31 秒）。詳見已知限制。

---

### gemma-4-31B-it（Dense，**目前使用**）

- **HuggingFace**：`ggml-org/gemma-4-31B-it-GGUF`
- **量化格式**：Q4_K_M GGUF
- **大小**：18.7 GB
- **多模態**：✓（需另下載 mmproj）
- **本機路徑**：`~/gamma4/models/gemma-4-31B-it-Q4_K_M.gguf`

```python
from huggingface_hub import hf_hub_download
# 主模型（18.7 GB）
hf_hub_download(
    repo_id='ggml-org/gemma-4-31B-it-GGUF',
    filename='gemma-4-31B-it-Q4_K_M.gguf',
    local_dir='/home/asus/gamma4/models',
)
# Vision projector（~1 GB，啟用多模態）
hf_hub_download(
    repo_id='ggml-org/gemma-4-31B-it-GGUF',
    filename='mmproj-gemma-4-31B-it-f16.gguf',
    local_dir='/home/asus/gamma4/models',
)
```

支援斷點續傳，中斷後重新執行同一指令即可繼續。

## 環境

| 項目 | 版本 / 值 |
|------|----------|
| 推理引擎 | llama.cpp（`llama-server`）|
| Docker image | `ghcr.io/nvidia-ai-iot/llama_cpp:gemma4-jetson-thor` |
| 來源 | Jetson AI Lab 官方（針對 sm_110a 編譯）|
| 模型格式 | GGUF Q4_K_M |
| API | OpenAI-compatible（port 8000）|
| Context window（serve.sh）| 131,072（128K KV cache 上限）|
| Context window（模型原生）| 262,144（256K）|
| Chat template | `gemma4-chat-template-fixed.jinja`（修補版，見下文）|

## 使用方式

### 啟動 llama-server

```bash
bash ~/gamma4/serve.sh
```

啟動後追蹤 log：

```bash
docker logs -f llama-gemma4
```

確認 server 就緒（出現 `server is listening`）：

```bash
curl -s http://localhost:8000/v1/models | python3 -m json.tool
```

**停止：**
```bash
docker stop llama-gemma4
```

**主要參數：**

| 參數 | 值 | 說明 |
|------|-----|------|
| `-m` | `/model/gemma-4-31B-it-Q4_K_M.gguf` | 模型路徑（volume mount）|
| `-c` | `131072` | KV cache context window（128K）|
| `--host` | `0.0.0.0` | 對外監聽 |
| `--port` | `8000` | API port |
| `--jinja` | — | 啟用 Jinja2 template engine |
| `--chat-template-file` | `/templates/gemma4-chat-template-fixed.jinja` | 修補版 chat template |

### 啟動 OpenClaw

```bash
openclaw gateway
```

Terminal UI：
```bash
openclaw tui
```

## 踩坑紀錄

### 嘗試 1：NGC image（失敗）

```bash
docker pull nvcr.io/nvidia/jetson/vllm:latest-jetson
```

`docker login nvcr.io` 成功後仍回傳 **401 Unauthorized**。原因：NGC 上的 Jetson vLLM tag 已過期，無法存取。

**決定**：改用 surgical patch 方式，在現有 `vllm-thor:qwen35-latest`（0.16.2+cu130）上疊加 Gemma4 Python 檔案。

---

### 嘗試 2：Surgical patch on vLLM 0.16.2（失敗）

從 vLLM upstream `origin/main` git checkout 以下檔案並修改 registry：

- `gemma4.py`, `gemma4_mm.py`, `gemma4_rope.py`
- `gate_linear.py`（GateLinear）
- `gemma4_reasoning_parser.py`, `gemma4_tool_parser.py`
- `transformers` 升級至 5.5.0

**錯誤 1**：`ValueError: Unknown RoPE scaling type proportional`
- 根因：vLLM 0.16.2 不認識 Gemma 4 的 proportional RoPE scaling
- 暫時修法：手動加入 `Gemma4RotaryEmbedding` → 繞過

**錯誤 2**：`vision_tower.std_bias` — unexpected key in state_dict
- 根因：upstream main 的 `gemma4_mm.py` 與 NVFP4 模型權重格式不符（版本錯位）
- vLLM 0.16.2 與 Gemma4 NVFP4 所需最低版本（0.17.2rc1+）差距過大，patch 無法填補

**決定**：放棄 surgical patch，改用官方 DockerHub image。

---

### 嘗試 3：官方 `vllm/vllm-openai:gemma4-cu130`（失敗）

- arm64 manifest 確認存在，vLLM 0.17.2rc1+，Gemma4 實作正確
- 但啟動時 `flashinfer_mm_fp4` 呼叫 cutlass backend 失敗：

```
CUDA error: no kernel image is available for execution on the device
```

**根因**：此 image 的 CUDA kernel 編譯針對 datacenter GPU（sm_80/86/89/90），不含 Jetson Thor 的 **sm_110a** 架構。這是編譯時決定，無法用環境變數繞過。

> **為何 NVFP4 在 Jetson Thor 上無法使用**
>
> Jetson Thor 的 GPU 架構是 sm_110a（Blackwell embedded）。現有所有 vLLM NVFP4 image 都是為 datacenter Blackwell（sm_100/sm_120）或更早的 Hopper/Ampere 編譯，不含 sm_110a 的 kernel。
> 這不是驅動問題，而是 CUDA kernel 編譯目標的問題。除非有人重新針對 sm_110a 編譯，否則無解。

**決定**：改用 Jetson AI Lab 官方建議的 llama.cpp + GGUF 方案。

---

### 嘗試 4：llama.cpp `-hf` 自動下載（失敗）

原本打算用 llama-server 的 `-hf ggml-org/gemma-4-31B-it-GGUF:Q4_K_M` 讓 server 自動下載模型，但實際執行時出現：

```
common_download_file_single_online: HEAD failed, status: 404
```

這個 image 版本的 llama.cpp 不支援 `-hf repo:filename` 縮寫格式，無法自動下載。

**修法**：改用 `hf_hub_download` 手動下載模型到本機，再透過 Docker volume mount 掛入容器。

---

### 嘗試 5（成功）：llama.cpp + GGUF，手動掛載模型

```bash
docker run -d \
    --name llama-gemma4 \
    --runtime nvidia \
    --gpus all \
    --network host \
    -v ~/gamma4/models:/model:ro \
    ghcr.io/nvidia-ai-iot/llama_cpp:gemma4-jetson-thor \
    llama-server \
        -m /model/gemma-4-31B-it-Q4_K_M.gguf \
        --host 0.0.0.0 \
        --port 8000 \
        -c 131072
```

- **image**：`ghcr.io/nvidia-ai-iot/llama_cpp:gemma4-jetson-thor`（Jetson AI Lab 官方，針對 sm_110a 編譯）
- **模型**：本機 `~/gamma4/models/gemma-4-31B-it-Q4_K_M.gguf`（18.7 GB）
- llama-server 提供 OpenAI-compatible API，與 OpenClaw 相容
- 實測：n_ctx_train=262144，n_params=30.7B，全部 61 層 offload 到 GPU

---

### 踩坑 6：OpenClaw 串接 — Chat Template Array Type Bug（已修）

**現象**：OpenClaw 連上 llama-server 後，每次送出訊息都回傳 HTTP 500：

```
While executing FilterExpression at line 18, column 34 in source:
...if -%}↵            {%- if value['type'] | upper == 'STRING' -%}↵
                                           ^
Error: Unknown (built-in) filter 'upper' for type Array
```

**根因分析**：

這個錯誤不是出在 OpenClaw，而是出在 **llama-server 的 Jinja2 chat template**。

Gemma 4 的 GGUF 模型內嵌了一個 chat template，用來把對話與工具定義格式化成模型的輸入格式。其中處理 tool parameter 型別的程式碼為：

```jinja2
{%- if value['type'] | upper == 'STRING' -%}
```

OpenClaw 在送出工具定義時，nullable 參數的型別遵循 JSON Schema 標準，使用陣列格式：

```json
{ "type": ["string", "null"] }
```

Jinja2 的 `upper` filter 只支援字串，不支援陣列，因此直接崩潰。llama-server 回傳 500，OpenClaw 將其顯示為錯誤。

問題重複出現在 template 的多處：
- `value['type'] | upper == 'STRING'`（比較判斷）
- `value['type'] | upper == 'OBJECT'`
- `value['type'] | upper == 'ARRAY'`
- `{{ value['type'] | upper }}`（輸出）
- `response_declaration['type'] | upper`（response 型別）

**修法**：

從 `GET http://localhost:8000/props` 取出模型內嵌的完整 chat template，在 `format_parameters` 巨集的 property 迴圈中加入一行型別正規化：

```jinja2
{%- set _vtype = value['type'] if value['type'] is string
    else (value['type'] | reject('equalto', 'null') | list | first | default('string')) -%}
```

邏輯：如果 `type` 是字串就直接用；如果是陣列，就取第一個不是 `"null"` 的元素（即主要型別）。

對 `response_declaration['type']` 同樣加入正規化：

```jinja2
{%- set _resptype = response_declaration['type'] if response_declaration['type'] is string
    else (response_declaration['type'] | reject('equalto', 'null') | list | first | default('string')) -%}
```

修補後的 template 存為 `~/gamma4/gemma4-chat-template-fixed.jinja`。`serve.sh` 啟動時透過以下參數套用，覆蓋 GGUF 內嵌版本：

```bash
--jinja --chat-template-file /templates/gemma4-chat-template-fixed.jinja
```

## 模型比較

Gemma 4 整個家族（31B dense 含在內）都使用 SWA（Sliding Window Attention），導致 llama.cpp 的 KV cache 無法跨 request 保留。每次請求都需要完整 prefill system prompt，prefill 速度成為關鍵指標。

| 模型 | 架構 | 量化 | 檔案大小 | 記憶體用量 | Prefill（21K prompt）| Generation | 多模態 | KV cache |
|------|------|------|---------|-----------|---------------------|------------|--------|----------|
| gemma-4-31B-it | Dense 31B | Q4_K_M | 18.7 GB | 17.8 GB | **94 秒** | 8.4 tok/s | ✓（需 mmproj）| ✗（SWA）|
| gemma-4-26B-A4B-it ✅ | MoE 4B active | UD-Q4_K_M | 16 GB | 16.3 GB | **31 秒** | 38.5 tok/s | ✓ | ✗（SWA）|

**結論：26B-A4B MoE 在 prefill 與 generation 兩項均優於 31B Dense。** 兩者 KV cache 皆因 SWA 失效，prefill 速度由活躍參數量決定（MoE 只需計算 4B active params）。

---

## 測試結果

### llama-server 啟動驗證（2026-04-03）

```json
{
  "id": "gemma-4-31B-it-Q4_K_M.gguf",
  "owned_by": "llamacpp",
  "meta": {
    "n_ctx_train": 262144,
    "n_params": 30697345596,
    "size": 18671229168
  }
}
```

| 項目 | 實測值 |
|------|--------|
| Context window（模型原生）| **262,144（256K）** |
| Context window（serve.sh 設定）| 131,072（128K）|
| 參數量 | 30.7B |
| 模型大小 | 18.67 GB |
| GPU offload | 61/61 層 |
| 生成速度 | 9.7 tok/s（實測）|
| Prefill 速度 | 58 tok/s（實測）|
| API endpoint | `http://localhost:8000/v1` |
| Model ID | `gemma-4-31B-it-Q4_K_M.gguf` |

### Context window vs 記憶體實測（2026-04-03）

| Context | 記憶體用量 | 可用記憶體 | Prefill | Generation |
|---------|-----------|-----------|---------|------------|
| 131,072 | 85.7 GB | 430 MB | 58 tok/s | 9.7 tok/s |
| 32,768  | 17.8 GB | 93 GB  | 57 tok/s | 9.7 tok/s |

速度幾乎無差異，瓶頸是 31B 參數量本身。131K context 時系統記憶體見底（430 MB），導致 OpenClaw 請求 timeout，非推理速度問題。目前設為 32K。

### OpenClaw 整合驗證（2026-04-03）

| 項目 | 結果 |
|------|------|
| `openclaw models status` | 正確顯示 `vllm/gemma-4-31B-it-Q4_K_M.gguf`，無 auth 錯誤 |
| 簡單 agent 任務 | TUI 正常回應，`docker logs` 確認 POST /v1/chat/completions 200 |
| Chat template bug | 修補後 tool calling 不再觸發 500 |
| Context window | TUI 顯示 262k；實測 prompt 14,588 tokens（超過 Qwen 舊上限 16K），slot n_ctx=131072 正常完成 |
| 生成速度 | 9.7 tok/s（實測）|

## OpenClaw 設定

### Provider 設定

OpenClaw 使用 `vllm` provider 對接 llama-server：

| 設定項目 | 值 |
|---------|-----|
| Provider | `vllm` |
| Base URL | `http://127.0.0.1:8000/v1` |
| API type | `openai-completions` |
| API Key | `sk-DUMMY`（llama-server 不驗 key，但 OpenClaw 要求非空值）|
| Model ID | `gemma-4-26B-A4B-it-UD-Q4_K_M.gguf` |
| Context window | 32,768 |

設定檔：`~/.openclaw/openclaw.json`

環境變數（已加入 `~/.bashrc`）：
```bash
export VLLM_API_KEY=sk-DUMMY
```

### 設定流程

初次設定時執行 wizard：

```bash
openclaw onboard
```

選擇：
- Setup mode: **QuickStart**
- Provider: **vLLM**（llama-server 提供 OpenAI-compatible API，選 vLLM 即可）
- API Key: `sk-DUMMY`
- Model ID: `gemma-4-31B-it-Q4_K_M.gguf`

設定後確認：

```bash
openclaw models status
```

## 已知限制

| 項目 | 說明 |
|------|------|
| **SWA 導致 KV cache 失效（所有 Gemma 4 變體）** | Gemma 4 整個家族均使用 SWA，llama.cpp 無法跨 request 保留 KV cache。每次請求都需完整 prefill system prompt。OpenClaw 的 coding profile 約 21K token：31B 需 ~94 秒，26B-A4B 需 ~31 秒。llama.cpp 已知 bug，尚未修復。參考：[PR #13194](https://github.com/ggml-org/llama.cpp/pull/13194#issuecomment-2868343055) |
| Reasoning 佔用 token | 26B-A4B 有 reasoning（thinking）機制，thinking 內容放在 `reasoning_content` 欄位，`max_tokens` 需設 > 200 才能確保 `content` 非空 |
| NVFP4 不可用 | Jetson Thor sm_110a 與現有 vLLM NVFP4 image 不相容 |
| Token 計數顯示 `?` | OpenClaw 無法從 llama-server 取得即時 token 用量，顯示問號，不影響功能 |

## 參考

- [Jetson AI Lab: Gemma 4 31B](https://www.jetson-ai-lab.com/models/gemma4-31b)
- [NVIDIA Blog: Gemma 4 on Jetson](https://developer.nvidia.com/blog/bringing-ai-closer-to-the-edge-and-on-device-with-gemma-4/)
- [unsloth/gemma-4-26B-A4B-it-GGUF](https://huggingface.co/unsloth/gemma-4-26B-A4B-it-GGUF)
- [ggml-org/gemma-4-31B-it-GGUF](https://huggingface.co/ggml-org/gemma-4-31B-it-GGUF)
- [~/qwen-3.5-122b-a10b-jetson-thor](../qwen-3.5-122b-a10b-jetson-thor/)（Qwen 的完整建置紀錄）
