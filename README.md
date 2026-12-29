# AniGravityWindowsScripts

Windows setup and utility batch scripts for RTX 4080 (16 GB VRAM) workstations, pre-wired for **Antigravity** (default) with an optional 1-click toggle to **Local Hosting (Ollama + OpenCode)**.

- **System tools** (`Git`, `Python 3.12`, `Blender 4.5 LTS`, `FFmpeg`, `Node.js LTS`, `uv`, `eSpeak-NG`, `Material Maker`, `Ollama`, `OpenCode`) install to their standard default Windows locations via `winget` / `npm`.
- **Project repos, venvs & launchers** live in **`G:\AI Stuff`**.
- **All models, checkpoints & caches** route to **`G:\AI Stuff\Models 2`**.

---

## Scripts (Run in Order)

### 1. `setup_warp_and_nanolize.bat`
Downloads and configures **NVIDIA Warp** and **NVlabs Nanolize / `nano-code2video`**.

- Installs `nano-code2video` & `nano-coding` skills to Antigravity (`%USERPROFILE%\.gemini\config\skills\`) and Claude/Codex/Cursor.
- Registers the `nanolize` MCP server in Antigravity (`%USERPROFILE%\.gemini\config\mcp_config.json`) and installs the `nanolize` Antigravity plugin if `agy` is on `PATH`.
- Pins to Python 3.11/3.12 (installs Python 3.12 side-by-side if only 3.15+ is present).
- Auto-selects CUDA 13.4 PyPI wheels (R580+ driver) or `+cu12` GitHub Release wheels (< R580 driver), configures Blender 4.5 LTS Cycles for **OptiX**, and runs a 1M-particle GPU verification test.

```bat
setup_warp_and_nanolize.bat
```

---

### 2. `setup_gamedev_studio.bat`
Downloads and configures the 14-repo **AI Game Dev Studio** stack into **`G:\AI Stuff\GameDevStudio`** with models/caches in **`G:\AI Stuff\Models 2`**.

| Category | Repos Included | Setup Behavior |
|---|---|---|
| **Agent Skills** | `Donchitos/Claude-Code-Game-Studios`, `gamedev-skills/awesome-gamedev-agent-skills` | Installs all `awesome-gamedev-agent-skills` globally to Antigravity (`~/.gemini/config/skills`) + Claude/Codex/Cursor; keeps `Claude-Code-Game-Studios` as a project template |
| **MCP & Engine Bridges** | `ahujasid/mcp-for-blender`, `CoplayDev/unity-mcp`, `ChiR24/Unreal_mcp`, `genex-games/genex-desktop` | Clones all 4, registers `blender` MCP in Antigravity (`~/.gemini/config/mcp_config.json`), runs `uvx mcp-for-blender setup --yes`, and downloads Genex Desktop Windows release into `installers\` |
| **Windows RTX 4080 AI Audio** | `ace-step/ACE-Step-1.5` (Composer), `hexgrad/kokoro` (Voice acting) | `ACE-Step-1.5` (`checkpoints\` NTFS-junctioned to `G:\AI Stuff\Models 2\ace-step-checkpoints`) + `Kokoro` PyTorch CUDA 12.4 in `venv-kokoro` (`HF_HOME` in `Models 2`) |
| **Standalone Creative Tools** | `RodZill4/material-maker`, `jaisurya-dev-art/rigby2d`, `chr15m/jsfxr` | Installs Material Maker via `winget`, downloads Rigby2D Windows release, creates `launch_jsfxr.bat` |
| **Heavy 3D AI Models (WSL2/Ref)** | `microsoft/TRELLIS.2`, `VAST-AI-Research/UniRig`, `Tencent-Hunyuan/HY-Motion-1.0` | Cloned into `models-3d\` for WSL2 / ComfyUI integration |

```bat
setup_gamedev_studio.bat
```

---

### 3. `setup_local_llm.bat`
Sets up **local LLM hosting** on your RTX 4080 (16 GB VRAM) without needing ChatGPT or paid APIs.

- Installs **Ollama** and **OpenCode CLI** (`@opencode/cli`) to default locations.
- Persists `OLLAMA_MODELS=G:\AI Stuff\Models 2\ollama`, `OLLAMA_FLASH_ATTENTION=1`, `OLLAMA_KV_CACHE_TYPE=q8_0`, and `OLLAMA_KEEP_ALIVE=5m` so all models live on `G:\AI Stuff\Models 2` and fit cleanly inside 16 GB VRAM.
- Lets you download RTX 4080-optimized coding/tool-calling models (`qwen3:14b`, `gpt-oss:20b`, optionally `devstral-small-2:24b`).
- Pre-wires OpenCode (`%USERPROFILE%\.config\opencode\opencode.json`) to your local Ollama server plus the `blender` and `nanolize` MCP servers.

```bat
setup_local_llm.bat
```

---

### 4. `switch_ai_mode.bat`
One-click toggle between **Antigravity (Cloud)** and **Local Host (Ollama on RTX 4080)**.

- **Antigravity mode:** Unloads local models and stops Ollama so **all 16 GB of RTX 4080 VRAM** is free for Blender OptiX, NVIDIA Warp, ACE-Step-1.5, and Kokoro TTS, while verifying your Antigravity skills & MCP config.
- **Local Host mode:** Starts Ollama with `G:\AI Stuff\Models 2\ollama`, lets you choose your active local model, and launches **OpenCode**, a local AI shell, or keeps `http://127.0.0.1:11434/v1` running in the background for Genex Desktop / Cline / etc.

```bat
switch_ai_mode.bat
:: or direct CLI mode:
switch_ai_mode.bat antigravity
switch_ai_mode.bat local
switch_ai_mode.bat status
```

---

### 5. `setup_simready_assets.bat` + `skills/simready-assets/`
Installs the **NVIDIA SimReady Assets** Agent Skill (`3,285` CC BY 4.0 OpenUSD 3D models with PBR materials & physics colliders) and an on-demand CLI (`simready_tool.py` / `G:\AI Stuff\SimReady\simready.bat`).

- Installs the skill globally to Antigravity (`%USERPROFILE%\.gemini\config\skills\simready-assets`) and Claude/Codex/Cursor.
- Builds the catalog index (`G:\AI Stuff\Models 2\simready-assets\index.json`) and downloads the **full ~506 GB dataset** into `G:\AI Stuff\Models 2\simready-assets` using parallel `hf_transfer` with automatic resume (creates `G:\AI Stuff\SimReady\resume_simready_full_download.bat` in case you pause/reboot; pass `--index-only` as 3rd arg to skip the full download).
- Lets you or your AI agent search, download individual assets on demand into `G:\AI Stuff\Models 2\simready-assets`, inspect USD bounds/physics/licenses, and convert `.usd` -> `.glb` / `.fbx` / `.blend` via Blender 4.5 LTS while automatically logging CC BY 4.0 attribution.

```bat
setup_simready_assets.bat
:: then search & fetch on demand:
"G:\AI Stuff\SimReady\simready.bat" search "office chair"
"G:\AI Stuff\SimReady\simready.bat" fetch appliance_microwave_a01
"G:\AI Stuff\SimReady\simready.bat" convert appliance_microwave_a01 --format glb --out microwave.glb
```

---

### 6. `setup_qwen_image_21.bat`
Downloads and configures **Qwen-Image-2.1 Turbo** ([abenzerps/Qwen-Image-2.1-Turbo-Quantized](https://huggingface.co/abenzerps/Qwen-Image-2.1-Turbo-Quantized), redirected from `Qwen-Image-2.1-Uncensored-GGUF`) with **ComfyUI** and **`ComfyUI-GGUF`**.

- Installs or updates ComfyUI at `G:\AI Stuff\ComfyUI` (or pass your existing ComfyUI path as the 3rd argument) and installs `leejet/ComfyUI-GGUF`.
- Routes all models to `G:\AI Stuff\Models 2\comfyui\` via `extra_model_paths.yaml` (`diffusion_models`, `text_encoders`, `vae`).
- Lets you pick your RTX 4080 quantization (`Q8_0`, `Q6_K`, `Q4_K_M`, `FP8`, or `INT8 ConvRot`), downloads the 8B Int8 text encoder + BF16 VAE + official 8-step Turbo workflow JSON, and creates `G:\AI Stuff\launch_comfyui_qwen21.bat` (pre-configured for low-VRAM / CPU text-encoder offload).

```bat
setup_qwen_image_21.bat
:: or pass an existing ComfyUI directory:
setup_qwen_image_21.bat "G:\AI Stuff" "G:\AI Stuff\Models 2" "G:\AI Stuff\ComfyUI"
```

---

### 7. `setup_noca.bat`
Downloads and configures **NVIDIA NOCA** ([NVIDIA/NOCA](https://github.com/NVIDIA/NOCA) — NVIDIA-Labs Open Computer Agent, Apache 2.0) for Windows via **WSL2 + Docker Desktop**.

- Checks/installs **Git**, **Docker Desktop** (default Windows location), and **WSL2 Ubuntu**.
- Installs the latest **`noca`** CLI inside WSL2 Ubuntu (via NVIDIA's official release `install.sh`), adds `$HOME/.local/bin` & `DOCKER_HOST` to `~/.bashrc`, and verifies `noca version`.
- Clones `NVIDIA/NOCA` into `G:\AI Stuff\NOCA\repo`, downloads & extracts the **Windows target controllers** (`noca-controllers-windows-*.zip`) into `G:\AI Stuff\NOCA\windows-controllers\`, syncs any NOCA skills into Antigravity (`~/.gemini/config/skills`), and creates `G:\AI Stuff\NOCA\open_noca_wsl.bat`.

```bat
setup_noca.bat
```

---

### 8. `setup_ai_pose_gallery.bat`
Downloads and configures **AI Pose Gallery & Character Studio** ([anhao/ai-pose-gallery-zh](https://github.com/anhao/ai-pose-gallery-zh)) — 14,022 local HD character/pose/depth-map/costume/portrait reference images with English/Chinese/Thai UI.

- Clones all 14,022 local reference images into `G:\AI Stuff\Models 2\ai-pose-gallery-zh`.
- Junction-links the native **ComfyUI custom node plugin** (`PoseGalleryNode`, `CostumeGalleryNode`, `PortraitGalleryNode`, `CharacterRecipeNode`) straight into `G:\AI Stuff\ComfyUI\custom_nodes\ai-pose-gallery-zh` (pairs directly with `setup_qwen_image_21.bat`).
- Registers the `ai-pose-gallery` Streamable HTTP MCP server (`https://ai-pose-gallery.anhao.app/mcp`) in Antigravity (`~/.gemini/config/mcp_config.json`) and OpenCode.
- Installs local Web Studio dependencies (`pnpm install`) and creates `G:\AI Stuff\launch_ai_pose_gallery.bat` (`http://localhost:5173`, connects directly to local ComfyUI).

```bat
setup_ai_pose_gallery.bat
```

---

### 9. `setup_blender_skills.bat`
Downloads and configures **[arjun988/blender-skills](https://github.com/arjun988/blender-skills)** (94 specialist Blender MCP skills covering hard-surface modeling, sculpting, retopology, UV unwrapping, PBR shading, rigging, optimization, and Unity/Unreal/Godot export).

- Clones the 94-skill library to `G:\AI Stuff\GameDevStudio\skills\blender-skills` and verifies the `blender` (`uvx mcp-for-blender`) MCP entry in Antigravity (`~/.gemini/config/mcp_config.json`).
- Lets you choose between **Router Only Globally (`blender-director`, recommended — zero prompt bloat)**, **Per-Project Only** (creates drag-and-drop `G:\AI Stuff\GameDevStudio\add_blender_skills_to_project.bat`), or **All 94 Skills Globally**.

```bat
setup_blender_skills.bat
```

---

### 10. `setup_3d_extras.bat`
Downloads and configures the 4 curated 3D extras into `G:\AI Stuff\3DExtras` with model weights routed to `G:\AI Stuff\Models 2`:

1. **`gokayfem/shader-skills`** — installs the `shader-art-coding` GLSL/WebGL2 agent skill globally into Antigravity (`~/.gemini/config/skills`) and Claude/Codex/Cursor.
2. **`domlysz/BlenderGIS`** — copies into Blender 4.5's user addons folder (`%APPDATA%\Blender Foundation\Blender\4.5\scripts\addons\BlenderGIS`) and enables it automatically.
3. **`Tencent-Hunyuan/Hunyuan3D-2`** — sets up local Photo-to-3D in `venv-hunyuan3d` (PyTorch CUDA 12.4, optional texture extensions if VS C++ Build Tools + CUDA Toolkit are installed) with `HF_HOME`/`TORCH_HOME` routed to `G:\AI Stuff\Models 2`, plus creates `G:\AI Stuff\3DExtras\launch_hunyuan3d.bat` (`--low_vram_mode` for RTX 4080 16 GB).
4. **`MrNeRF/LichtFeld-Studio`** — clones the GPLv3 3D Gaussian Splatting editor repo (prebuilt Windows binaries are available via `https://lichtfeld.io`).

```bat
setup_3d_extras.bat
```

---

### 11. 2-PC LAN Bridge (`setup_design_worker_lan.bat` + `connect_main_pc.sh`)
Connects your **Home Theater PC** (Antigravity Manager + Coding) to your **Windows RTX 4080 Main PC** (3D/Design Worker) over encrypted SSH on your home LAN:

- **On Windows RTX 4080 Main PC:** Run `setup_design_worker_lan.bat` **as Administrator** once to enable Windows built-in OpenSSH Server (TCP 22, Private LAN only), optionally install your Home Theater PC SSH key, and generate `G:\AI Stuff\start_design_worker.bat`.
- **On Home Theater Linux PC:**
  ```bash
  ./connect_main_pc.sh setup   # generates SSH key, saves Main PC IP/user, wires Antigravity Blender MCP
  ./connect_main_pc.sh tunnel  # forwards Blender (:9876), ComfyUI (:8188), Gradio (:7860), Ollama (:11434)
  ./connect_main_pc.sh status  # shows which forwarded Main PC services are live
  ```

---

### 12. `setup_rea.bat`
Installs **[morluto/rea](https://github.com/morluto/rea)** (*Reverse Engineer Anything*, MIT) from official upstream sources (`morluto/rea` + `rea-agents` npm package) into `G:\AI Stuff\REA`.

- Checks/installs Git and Node.js LTS (default Windows locations) and installs `rea-agents@latest` globally.
- Optional prompt to install **OpenJDK 21** + official **NSA Ghidra** (sets `GHIDRA_INSTALL_DIR` automatically) for native binary analysis.
- Syncs official REA skills into Antigravity (`~/.gemini/config/skills`) and launches the official `npx rea-agents@latest setup` wizard to back up and wire your MCP config cleanly.

```bat
setup_rea.bat
```

---

### 13. `setup_skillspector.bat`
Installs **[NVIDIA/SkillSpector](https://github.com/NVIDIA/SkillSpector)** (Apache 2.0) — NVIDIA's open-source security scanner for AI agent skills (scans for prompt injection, data exfiltration, dangerous AST/YARA patterns, supply-chain CVEs, and MCP tool poisoning).

- Installs `skillspector` via `uv tool install --python 3.12 skillspector` (or fallback venv in `G:\AI Stuff\SkillSpector\venv-skillspector`).
- Creates **`G:\AI Stuff\SkillSpector\scan_all_my_skills.bat`** (audits every skill installed in Antigravity/Claude/Codex/Cursor and writes a timestamped Markdown report to `G:\AI Stuff\SkillSpector\reports\`).
- Creates **`G:\AI Stuff\SkillSpector\scan_skill_before_install.bat`** (drag-and-drop a folder/ZIP or paste a GitHub URL to scan any skill *before* installing it).

```bat
setup_skillspector.bat
```
