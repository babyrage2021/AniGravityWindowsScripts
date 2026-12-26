---
name: simready-assets
description: >-
  Search, download on demand, inspect, and convert 3D assets from NVIDIA SimReady Assets
  (3,285 CC BY 4.0 OpenUSD models with PBR materials and physics colliders on Hugging Face).
  Use whenever a 3D game, Blender scene, nano-code2video film, or NVIDIA Warp simulation needs
  realistic 3D props (vehicles/parts, industrial/warehouse equipment, furniture, appliances,
  tools, medical gear, everyday objects) instead of modeling them from scratch.
---

# NVIDIA SimReady Assets (On-Demand 3D Asset Manager)

Dataset: `https://huggingface.co/datasets/nvidia/simready-assets` (3,285 USD assets, ~506 GB total, CC BY 4.0).

Assets live locally in `G:\AI Stuff\Models 2\simready-assets` (or `$SIMREADY_ASSETS_DIR`). Always search the local catalog index first; if an asset is marked `[LOCAL]`, use it directly without re-downloading. If an asset is `[REMOTE]`, fetch it on demand with `fetch` (or sync the full library with `fetch-all`).

## CLI Tool Location

Use the bundled helper script [simready_tool.py](./scripts/simready_tool.py) (or the Windows shortcut `G:\AI Stuff\SimReady\simready.bat`):

```bat
python "%USERPROFILE%\.gemini\config\skills\simready-assets\scripts\simready_tool.py" <command>
```

Environment variables (defaults match the Windows RTX 4080 setup):
- `SIMREADY_ASSETS_DIR` — defaults to `G:\AI Stuff\Models 2\simready-assets` (falls back to `~/simready-assets` on non-Windows)
- `BLENDER_EXE` — optional explicit path to `blender.exe` (auto-detected from `Blender 4.5` or `PATH`)

## Standard Workflow

### 1. Search Before Modeling From Scratch
Whenever a scene or game needs realistic props, search the local catalog first (auto-builds the ~250 KB index on first run):

```bat
python simready_tool.py categories
python simready_tool.py search "office chair" --limit 15
python simready_tool.py search "compressor" --category equipment
```

### 2. Fetch Only Required Assets (Cached, No Re-Downloads)
Download one or more asset IDs directly into `G:\AI Stuff\Models 2\simready-assets\<asset_id>`:

```bat
python simready_tool.py fetch appliance_microwave_a01 equipment_3d_printer_a01
```

Already-downloaded assets are reused automatically without hitting the network again.

### 3. Inspect Dimensions, Physics & License
Verify the root `.usd` path, bounding box size, unit scale, physics/collider metadata, textures, and CC BY 4.0 license before placing the asset:

```bat
python simready_tool.py inspect appliance_microwave_a01
```

### 4. Import or Convert for Your Target Engine
- **NVIDIA Warp:** Load the root `.usd` directly via `pxr.Usd` / `warp.sim` (preserves pre-authored colliders and physics attributes).
- **Blender 4.5 LTS / `nano-code2video` / `mcp-for-blender`:** Import the root `.usd` directly in Blender with `bpy.ops.wm.usd_import(filepath=...)`, or pre-convert to `.blend` / `.glb` / `.fbx`:

```bat
python simready_tool.py convert appliance_microwave_a01 --format glb --out .\assets\microwave.glb
python simready_tool.py convert appliance_microwave_a01 --format fbx --out .\assets\microwave.fbx
python simready_tool.py convert appliance_microwave_a01 --format blend --out .\assets\microwave.blend
```

`convert` automatically appends/updates a `SIMREADY_ATTRIBUTION.md` file beside the exported asset so CC BY 4.0 attribution is preserved.

## License & Attribution Rules
- NVIDIA SimReady Assets are licensed under **CC BY 4.0** (commercial use allowed with attribution).
- Always retain the asset's `LICENSE.txt` and attribution entry (`NVIDIA SimReady Assets — https://huggingface.co/datasets/nvidia/simready-assets`, asset ID, CC BY 4.0) whenever exporting assets into a project.
