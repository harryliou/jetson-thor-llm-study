## TDD 原則說明

每個任務遵循 **RED → GREEN → VERIFY** 循環：
- **RED**: 先寫/執行檢測指令，確認當前狀態「失敗」（尚未就緒）
- **GREEN**: 執行實作步驟，讓狀態達到預期
- **VERIFY**: 重新執行同一檢測指令，確認「通過」

---

## 1. 安裝 nvidia-container-toolkit

### 1.1 確認 NVIDIA GPG key 尚未存在（RED）
- [x] 1.1 `ls /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg 2>/dev/null && echo EXISTS || echo MISSING`
  - 預期輸出：`MISSING`

### 1.2 新增 NVIDIA GPG key（GREEN）
- [x] 1.2 `curl -fsSL https://nvidia.github.io/libnvidia-container/gpgkey | sudo gpg --dearmor -o /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg`

### 1.3 驗證 GPG key 已建立（VERIFY）
- [x] 1.3 `ls -lh /usr/share/keyrings/nvidia-container-toolkit-keyring.gpg`
  - 預期：檔案存在，大小 > 0

### 1.4 確認 apt repo 尚未加入（RED）
- [x] 1.4 `cat /etc/apt/sources.list.d/nvidia-container-toolkit.list 2>/dev/null && echo EXISTS || echo MISSING`
  - 預期輸出：`MISSING`

### 1.5 新增 apt repository（GREEN）
- [x] 1.5 `curl -s -L https://nvidia.github.io/libnvidia-container/stable/deb/nvidia-container-toolkit.list | sed 's#deb https://#deb [signed-by=/usr/share/keyrings/nvidia-container-toolkit-keyring.gpg] https://#g' | sudo tee /etc/apt/sources.list.d/nvidia-container-toolkit.list`

### 1.6 驗證 repo 已加入（VERIFY）
- [x] 1.6 `cat /etc/apt/sources.list.d/nvidia-container-toolkit.list`
  - 預期：包含 `nvidia.github.io` 的 deb 行

### 1.7 確認套件尚未安裝（RED）
- [x] 1.7 `dpkg -l nvidia-container-toolkit 2>/dev/null && echo INSTALLED || echo NOT_INSTALLED`
  - 預期輸出：`NOT_INSTALLED`

### 1.8 更新 apt 快取並安裝（GREEN）
- [x] 1.8 `sudo apt-get update && sudo apt-get install -y nvidia-container-toolkit`

### 1.9 驗證安裝成功（VERIFY）
- [x] 1.9 `dpkg -l nvidia-container-toolkit | grep '^ii'`
  - 預期：顯示 `ii  nvidia-container-toolkit` 版本行
- [x] 1.10 `which nvidia-ctk && nvidia-ctk --version`
  - 預期：顯示版本號

---

## 2. 設定 Docker nvidia Runtime

### 2.1 確認 daemon.json 目前無 nvidia runtime（RED）
- [x] 2.1 `cat /etc/docker/daemon.json 2>/dev/null && echo EXISTS || echo MISSING`
  - 預期：`MISSING` 或內容不含 `nvidia`

### 2.2 執行 nvidia-ctk 設定（GREEN）
- [x] 2.2 `sudo nvidia-ctk runtime configure --runtime=docker`

### 2.3 驗證 daemon.json 已更新（VERIFY）
- [x] 2.3 `cat /etc/docker/daemon.json | grep nvidia`
  - 預期：出現 `nvidia` runtime 設定

### 2.4 重啟 Docker daemon（GREEN）
- [x] 2.4 `sudo systemctl restart docker`

### 2.5 驗證 Docker 正常運作且 nvidia runtime 已列出（VERIFY）
- [x] 2.5 `docker info 2>/dev/null | grep -A5 'Runtimes'`
  - 預期：`Runtimes:` 下包含 `nvidia`

### 2.6 GPU 可從容器內存取（VERIFY — 完整 smoke test）
- [x] 2.6 `docker run --rm --runtime=nvidia --env NVIDIA_VISIBLE_DEVICES=all ubuntu:22.04 sh -c "apt-get install -y --quiet nvidia-utils-* 2>/dev/null; nvidia-smi" 2>&1 | tail -5`
  - 預期：顯示 `NVIDIA Thor` GPU

---

## 3. 安裝 uv 與 HuggingFace CLI

### 3.1 確認 uv 尚未安裝（RED）
- [x] 3.1 `which uv 2>/dev/null && echo INSTALLED || echo MISSING`
  - 預期輸出：`MISSING`

### 3.2 安裝 uv（GREEN）
- [x] 3.2 `curl -LsSf https://astral.sh/uv/install.sh | sh`

### 3.3 載入 uv 到當前 shell（GREEN）
- [x] 3.3 `source $HOME/.local/bin/env`（或重新開啟 terminal）

### 3.4 驗證 uv 安裝成功（VERIFY）
- [x] 3.4 `uv --version`
  - 預期：輸出版本號（如 `uv 0.x.x`）

### 3.5 初始化 uv 專案環境（GREEN）
- [x] 3.5 `cd ~/qwen && uv init --no-package 2>/dev/null || true`
- [x] 3.6 `cd ~/qwen && uv venv`

### 3.6 確認 huggingface-cli 尚未安裝（RED）
- [x] 3.7 `which huggingface-cli 2>/dev/null && echo INSTALLED || echo MISSING`
  - 預期輸出：`MISSING`

### 3.7 用 uv 安裝 huggingface_hub（GREEN）
- [x] 3.8 `cd ~/qwen && uv add huggingface_hub`

### 3.8 驗證 CLI 可用（VERIFY）
- [x] 3.9 `cd ~/qwen && uv run hf --version` (CLI installed as `hf`, not `huggingface-cli` — v1.8.0 confirmed)
  - 預期：輸出版本號（如 `0.x.x`）

---

## 4. 下載並載入 vLLM Docker 映像

### 4.1 確認下載目錄不存在（RED）
- [x] 4.1 `ls ~/vllm-image/ 2>/dev/null && echo EXISTS || echo MISSING`

### 4.2 建立下載目錄（GREEN）
- [x] 4.2 `mkdir -p ~/vllm-image && cd ~/vllm-image`

### 4.3 下載映像（GREEN — 單一檔案 ~15.7 GB）
- [x] 4.3 `cd ~/qwen && uv run hf download patrickbdevaney/Qwen3.5-122B-A10B-NVFP4-vllm-docker-jetson-agx-thor --include "vllm-thor-qwen35-latest.tar.gz" --local-dir ~/vllm-image`

### 4.4 驗證檔案下載完整（VERIFY）
- [x] 4.4 `ls -lh ~/vllm-image/vllm-thor-qwen35-latest.tar.gz`
  - 15G

### 4.5 校驗 sha256（VERIFY）
- [x] 4.5 `sha256sum ~/vllm-image/vllm-thor-qwen35-latest.tar.gz`
  - ✓ `5c25e37021f8f2db6859cc58d12ca65bf7f222d4e54ab36ed051474bed703643`

### 4.6 確認 Docker 映像尚未載入（RED）
- [x] 4.6 `docker images | grep vllm-thor && echo EXISTS || echo MISSING`

### 4.7 載入 Docker 映像（GREEN）
- [x] 4.7 `docker load -i ~/vllm-image/vllm-thor-qwen35-latest.tar.gz`

### 4.8 驗證映像已載入（VERIFY）
- [x] 4.8 `docker images | grep 'vllm-thor'`
  - ✓ `vllm-thor:qwen35-latest` 51.6GB

---

## 5. 下載模型權重（預建 NVFP4）並解壓

### 5.1 確認腳本 repo 尚未 clone（RED）
- [x] 5.1 `ls ~/qwen-3.5-122b-a10b-jetson-thor 2>/dev/null && echo EXISTS || echo MISSING`

### 5.2 Clone 腳本 repo（GREEN）
- [x] 5.2 `git clone https://github.com/patrickbdevaney/qwen-3.5-122b-a10b-jetson-thor.git ~/qwen-3.5-122b-a10b-jetson-thor`

### 5.3 確認腳本存在（VERIFY）
- [x] 5.3 `ls ~/qwen-3.5-122b-a10b-jetson-thor/scripts/01_reshard_nvfp4.sh`

### 5.4 確認工作流程（VERIFY）
- [x] 5.4 閱讀腳本後確認：`vllm-thor-qwen35-nvfp4.tar.zst` 是已完成的 NVFP4 模型，
  直接解壓到 `resharded/` 即可，**無需執行 reshard 腳本**。

### 5.5 確認權重目錄尚未存在（RED）
- [ ] 5.5 `ls ~/Qwen3.5-122B-A10B-NVFP4/ 2>/dev/null && echo EXISTS || echo MISSING`
  - 預期：`MISSING`（或僅含下載中的 .zst 檔）

### 5.6 下載 NVFP4 模型（GREEN — 單一 zst 檔 ~15.6 GB）
- [ ] 5.6 `cd ~/qwen && uv run hf download patrickbdevaney/Qwen3.5-122B-A10B-NVFP4-vllm-docker-jetson-agx-thor --include "vllm-thor-qwen35-nvfp4.tar.zst" --local-dir ~/Qwen3.5-122B-A10B-NVFP4`

### 5.7 校驗 sha256（VERIFY）
- [ ] 5.7 `sha256sum ~/Qwen3.5-122B-A10B-NVFP4/vllm-thor-qwen35-nvfp4.tar.zst`
  - 預期：`21a0b7429f39f7619860176c376765aa1b5f8d67ee4a0bc7180c7dbcf456d4d9`

### 5.8 確認 resharded 目錄不存在（RED）
- [ ] 5.8 `ls ~/Qwen3.5-122B-A10B-NVFP4/resharded 2>/dev/null && echo EXISTS || echo MISSING`
  - 預期：`MISSING`

### 5.9 解壓模型到 resharded/（GREEN）
- [ ] 5.9 `mkdir -p ~/Qwen3.5-122B-A10B-NVFP4/resharded && zstd -d ~/Qwen3.5-122B-A10B-NVFP4/vllm-thor-qwen35-nvfp4.tar.zst -c | tar -xf - -C ~/Qwen3.5-122B-A10B-NVFP4/resharded/`

### 5.10 驗證解壓完成（VERIFY）
- [ ] 5.10 `ls ~/Qwen3.5-122B-A10B-NVFP4/resharded/ | head -10 && du -sh ~/Qwen3.5-122B-A10B-NVFP4/resharded/`
  - 預期：包含 config.json、*.safetensors 等模型檔案

---

## 6. 準備執行環境

### 6.1 確認 CUDA graph cache 目錄不存在（RED）
- [x] 6.1 `ls ~/thor-vllm-cache 2>/dev/null && echo EXISTS || echo MISSING`
  - 預期：`MISSING`

### 6.2 建立 cache 目錄（GREEN）
- [x] 6.2 `mkdir -p ~/thor-vllm-cache`

### 6.3 驗證目錄建立（VERIFY）
- [x] 6.3 `ls -ld ~/thor-vllm-cache`
  - 預期：目錄存在

### 6.4 確認 port 8000 未被佔用（RED / 前置檢查）
- [x] 6.4 `ss -tlnp | grep ':8000' && echo PORT_IN_USE || echo PORT_FREE`
  - 預期：`PORT_FREE`；若佔用需先排查

---

## 7. 啟動 vLLM 推理伺服器

### 7.1 確認伺服器尚未運行（RED）
- [ ] 7.1 `curl -s http://localhost:8000/v1/models 2>/dev/null && echo RUNNING || echo NOT_RUNNING`
  - 預期：`NOT_RUNNING`

### 7.2 查閱 serve 腳本內容（人工確認）
- [ ] 7.2 `cat ~/qwen-3.5-122b-a10b-jetson-thor/scripts/03_serve.sh`
  - 確認腳本參數與 design.md 中的設定一致（無 `--enforce-eager`、`--gpu-memory-utilization 0.72` 等）

### 7.3 啟動伺服器（GREEN）
- [ ] 7.3 `cd ~/qwen-3.5-122b-a10b-jetson-thor && bash scripts/03_serve.sh`
  - 或使用手動指令（如 serve 腳本不符預期）：
    ```bash
    docker run -d --name vllm-qwen35 --runtime=nvidia \
      -e VLLM_USE_FLASHINFER_MOE_FP4=0 \
      -e LD_PRELOAD=/usr/lib/aarch64-linux-gnu/nvidia/libcuda.so.1 \
      -e HF_HUB_DISABLE_XET=1 \
      -v ~/Qwen3.5-122B-A10B-NVFP4/resharded:/model \
      -v ~/thor-vllm-cache:/root/.cache/vllm \
      -p 8000:8000 \
      vllm-thor:qwen35-latest \
      python -m vllm.entrypoints.openai.api_server \
        --model /model \
        --quantization compressed-tensors \
        --attention-backend FLASHINFER \
        --gpu-memory-utilization 0.72 \
        --max-model-len 16384 \
        --max-num-seqs 2
    ```

### 7.4 追蹤 CUDA graph warmup 進度（監控）
- [ ] 7.4 `docker logs -f vllm-qwen35 2>&1 | grep -E "warmup|graph|ready|error|Error"`
  - 等待出現 `Application startup complete` 或類似就緒訊息（最長 20 分鐘）

### 7.5 驗證伺服器正在監聽（VERIFY）
- [ ] 7.5 `curl -s http://localhost:8000/v1/models | python3 -m json.tool`
  - 預期：回傳 JSON，包含 model ID

---

## 8. API 端點驗收測試

### 8.1 測試基本推理請求（VERIFY）
- [ ] 8.1 `curl -s http://localhost:8000/v1/chat/completions -H "Content-Type: application/json" -d '{"model":"/model","messages":[{"role":"user","content":"Reply with: OK"}]}' | python3 -m json.tool`
  - 預期：HTTP 200，`choices[0].message.content` 非空

### 8.2 驗證 VRAM 使用量在預期範圍（VERIFY）
- [ ] 8.2 `nvidia-smi --query-gpu=memory.used,memory.total --format=csv`
  - 預期：used 在 75,000 - 97,000 MiB 之間

### 8.3 驗證 CUDA graph cache 重用（VERIFY — 重啟測試）
- [ ] 8.3 記錄首次啟動到就緒的時間（從 7.3 開始計時）
- [ ] 8.4 `docker stop vllm-qwen35 && docker start vllm-qwen35`
- [ ] 8.5 `docker logs -f vllm-qwen35 2>&1 | grep -E "warmup|ready"` — 第二次啟動應明顯快於首次

### 8.4 完整系統驗收（VERIFY — 全部通過即完成）
- [ ] 8.6 `curl -s http://localhost:8000/v1/chat/completions -H "Content-Type: application/json" -d '{"model":"/model","messages":[{"role":"user","content":"Say hello in Traditional Chinese"}]}' | python3 -c "import sys,json; r=json.load(sys.stdin); print(r['choices'][0]['message']['content']); exit(0 if r['choices'] else 1)"`
  - 預期：exit code 0，輸出繁體中文回應

---

## 9. 建立 README.md 文件

### 9.1 確認 README.md 尚未存在（RED）
- [x] 9.1 `ls ~/qwen/README.md 2>/dev/null && echo EXISTS || echo MISSING`
  - 已存在（openspec 自動生成），已更新修正下載指令與工作流程

### 9.2 建立 README.md（GREEN）
- [x] 9.2 建立 `~/qwen/README.md`，內容包含：環境需求、安裝步驟、啟動/停止指令、API 使用範例

### 9.3 驗證 README 可讀（VERIFY）
- [x] 9.3 `cat ~/qwen/README.md | wc -l`
  - 預期：行數 > 50
