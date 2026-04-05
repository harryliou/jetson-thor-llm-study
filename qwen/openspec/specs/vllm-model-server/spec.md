## ADDED Requirements

### Requirement: vLLM Docker image loaded
The system SHALL have the `vllm-thor:qwen35-latest` Docker image available locally, loaded from the reassembled tar.gz downloaded from HuggingFace.

#### Scenario: Image exists after load
- **WHEN** `docker images` is run after loading
- **THEN** `vllm-thor` with tag `qwen35-latest` appears in the image list

### Requirement: Model weights downloaded and resharded
The system SHALL download the Qwen3.5-122B-A10B-NVFP4 weights from HuggingFace and run `scripts/01_reshard_nvfp4.sh` to produce resharded weights at `~/Qwen3.5-122B-A10B-NVFP4/resharded/`.

#### Scenario: Resharded weights directory exists
- **WHEN** resharding script completes successfully
- **THEN** `~/Qwen3.5-122B-A10B-NVFP4/resharded/` exists and contains model files

### Requirement: vLLM server starts with correct parameters
The system SHALL launch the vLLM OpenAI-compatible API server with the following parameters:
- `--quantization compressed-tensors`
- `--attention-backend FLASHINFER`
- `--gpu-memory-utilization 0.72`
- `--max-model-len 16384`
- `--max-num-seqs 2`
- Environment: `VLLM_USE_FLASHINFER_MOE_FP4=0`, `LD_PRELOAD=/usr/lib/aarch64-linux-gnu/nvidia/libcuda.so.1`, `HF_HUB_DISABLE_XET=1`
- `--enforce-eager` SHALL NOT be used

#### Scenario: Server process starts without error
- **WHEN** `bash scripts/03_serve.sh` or the equivalent docker run command is executed
- **THEN** the container starts and vLLM begins CUDA graph warmup without crashing

#### Scenario: Server ready after warmup
- **WHEN** CUDA graph warmup completes (within 20 minutes)
- **THEN** the server listens on port 8000 and accepts HTTP connections

### Requirement: Server responds to OpenAI-compatible API
The system SHALL respond to POST requests at `http://localhost:8000/v1/chat/completions` with valid JSON chat completions.

#### Scenario: Basic inference request succeeds
- **WHEN** a POST request is sent to `/v1/chat/completions` with a user message
- **THEN** the response contains a valid `choices[0].message.content` field with HTTP 200

#### Scenario: VRAM usage within bounds
- **WHEN** the server is running under steady-state load
- **THEN** `nvidia-smi` shows VRAM usage between 75-80 GB (not exceeding 97 GB peak)

### Requirement: CUDA graph cache persisted across restarts
The system SHALL mount `~/thor-vllm-cache` as `/root/.cache/vllm` inside the container so compiled CUDA graphs are reused on subsequent server starts.

#### Scenario: Cache directory exists and is mounted
- **WHEN** the server container is started
- **THEN** `~/thor-vllm-cache` exists on the host and is volume-mounted into the container
