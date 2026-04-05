## ADDED Requirements

### Requirement: nvidia-container-toolkit installed
The system SHALL have `nvidia-container-toolkit` installed from the official NVIDIA apt repository for aarch64.

#### Scenario: Package is installed
- **WHEN** `dpkg -l nvidia-container-toolkit` is run
- **THEN** the package is listed as installed with version >= 1.14

### Requirement: Docker nvidia runtime configured
The system SHALL configure Docker to use the `nvidia` container runtime by updating `/etc/docker/daemon.json` via `nvidia-ctk runtime configure --runtime=docker`.

#### Scenario: Runtime appears in Docker info
- **WHEN** `docker info` is run after configuration and daemon restart
- **THEN** output includes `nvidia` under `Runtimes`

#### Scenario: Default runtime set
- **WHEN** `/etc/docker/daemon.json` is read
- **THEN** it contains `"default-runtime": "nvidia"` OR `nvidia` is listed under `runtimes`

### Requirement: Docker daemon restarted after configuration
The system SHALL restart the Docker daemon after runtime configuration so changes take effect.

#### Scenario: Docker is running after restart
- **WHEN** `sudo systemctl restart docker` completes
- **THEN** `docker info` returns successfully without error

### Requirement: GPU accessible from Docker container
The system SHALL allow Docker containers to access the NVIDIA GPU when `--runtime=nvidia` or `--gpus all` is specified.

#### Scenario: GPU visible inside container
- **WHEN** `docker run --rm --runtime=nvidia nvidia/cuda:12.0-base nvidia-smi` is run
- **THEN** the container output shows the NVIDIA Thor GPU
