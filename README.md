# AniGravityWindowsScripts

Windows setup and utility batch scripts for RTX 4080 / CUDA workstations.

System tools (`Git`, `Python 3.12`, `Blender 4.5 LTS`, `FFmpeg`, `Node.js LTS`, `uv`, `eSpeak-NG`, `Material Maker`) install to their standard default Windows locations via `winget`. Project repos, venvs, and launchers live in **`G:\AI Stuff`**, and all model weights, checkpoints, and caches route to **`G:\AI Stuff\Models 2`**.

---

## Scripts

### 1. `setup_warp_and_nanolize.bat`
Downloads and configures **NVIDIA Warp** and **NVlabs Nanolize / `nano-code2video`**.

- **Setup root:** `G:\AI Stuff` (`warp`, `nanolize`, `venv-warp-nanolize`, `skills`, `open_warp_nanolize_env.bat`)
- **Models & caches:** `G:\AI Stuff\Models 2` (`HF_HOME`, `HUGGINGFACE_HUB_CACHE`, `TORCH_HOME`, `WARP_CACHE_PATH`, `NANOLIZE_ASSETS_DIR`, `PIP_CACHE_DIR`)
- **RTX 4080 features:**
  - Pins to Python 3.11/3.12 (installs Python 3.12 side-by-side if only 3.15+ is present).
  - Auto-selects CUDA 13.4 PyPI wheels (R580+ driver) or `+cu12` GitHub Release wheels (< R580 driver).
  - Configures Blender 4.5 LTS Cycles for **OptiX** GPU rendering.
  - Verifies Warp with a 1,000,000-particle GPU gravity test (`test_warp_gpu.py`).
  - Note: `nano-code2video/harness` requires Linux + Slurm + `bwrap` and is cloned for reference only.

```bat
setup_warp_and_nanolize.bat
:: or custom paths:
setup_warp_and_nanolize.bat "G:\AI Stuff" "G:\AI Stuff\Models 2"
```

---

### 2. `setup_gamedev_studio.bat`
Downloads and configures the 14-repo **AI Game Dev Studio** stack into **`G:\AI Stuff\GameDevStudio`** with models/caches in **`G:\AI Stuff\Models 2`**.

| Category | Repos Included | Setup Behavior |
|---|---|---|
| **Agent Skills** | `Donchitos/Claude-Code-Game-Studios`, `gamedev-skills/awesome-gamedev-agent-skills` | Clones both; installs all `awesome-gamedev-agent-skills` globally to Claude Code, Codex, Cursor, and Antigravity; keeps `Claude-Code-Game-Studios` as a project template |
| **MCP & Engine Bridges** | `ahujasid/mcp-for-blender`, `CoplayDev/unity-mcp`, `ChiR24/Unreal_mcp`, `genex-games/genex-desktop` | Clones all 4, runs `uvx mcp-for-blender setup --yes`, and downloads the latest Genex Desktop Windows release into `installers\` |
| **Windows RTX 4080 AI Audio** | `ace-step/ACE-Step-1.5` (Composer), `hexgrad/kokoro` (Voice acting) | Sets up `ACE-Step-1.5` via `uv sync` with `checkpoints\` NTFS-junctioned to `G:\AI Stuff\Models 2\ace-step-checkpoints`; installs `Kokoro` + PyTorch CUDA 12.4 in `venv-kokoro` with `HF_HOME` routed to `G:\AI Stuff\Models 2`; creates `launch_acestep.bat` and `open_kokoro_env.bat` |
| **Standalone Creative Tools** | `RodZill4/material-maker`, `jaisurya-dev-art/rigby2d`, `chr15m/jsfxr` | Installs Material Maker via `winget`, clones Rigby2D + downloads its Windows release into `installers\`, clones `jsfxr` + creates `launch_jsfxr.bat` |
| **Heavy 3D AI Models (WSL2/Ref)** | `microsoft/TRELLIS.2`, `VAST-AI-Research/UniRig`, `Tencent-Hunyuan/HY-Motion-1.0` | Cloned into `models-3d\` for reference / WSL2 / ComfyUI integration (these repos target Linux CUDA extensions / 24GB VRAM natively) |

```bat
setup_gamedev_studio.bat
:: or custom paths:
setup_gamedev_studio.bat "G:\AI Stuff" "G:\AI Stuff\Models 2"
```
