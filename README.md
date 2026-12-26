# AniGravityWindowsScripts

Windows setup and utility batch scripts.

## Scripts

### `setup_warp_and_nanolize.bat`
Downloads and configures both **NVIDIA Warp** and **NVlabs Nanolize / `nano-code2video`** on a Windows PC with an NVIDIA RTX 4080 (or other CUDA-capable NVIDIA GPU).

#### What it installs & configures
- **Prerequisites via `winget`** (if missing): Git, Python 3.12, Blender 4.5 LTS, and FFmpeg.
- **NVIDIA Warp** ([NVIDIA/warp](https://github.com/NVIDIA/warp)):
  - Checks your NVIDIA driver version via `nvidia-smi`.
  - Installs `warp-lang[examples]` (CUDA 13.4) from PyPI on R580+ drivers, or automatically fetches the latest `+cu12` Windows wheel from GitHub Releases on older drivers.
  - Verifies GPU execution with a 1,000,000-particle gravity simulation (`test_warp_gpu.py`).
- **NVlabs Nanolize & `nano-code2video`** ([NVlabs/nanolize](https://github.com/NVlabs/nanolize)):
  - Installs the `nanolize` CLI/MCP server plus Python helpers (`numpy`, `scipy`, `pillow`, `moderngl`).
  - Installs the `nano-code2video` and `nano-coding` skills for Claude Code, Codex, Cursor, and Antigravity.
  - Configures Blender 4.5 LTS Cycles to use **OptiX** (with CUDA fallback) on your RTX 4080.
  - Note: The multi-agent Slurm cluster harness (`nano-code2video/harness`) requires Linux + Slurm + `bwrap` and is cloned locally for reference only.

#### Usage
```bat
setup_warp_and_nanolize.bat
```
Or specify a custom install directory:
```bat
setup_warp_and_nanolize.bat D:\AI
```
