#!/usr/bin/env python3
"""On-demand catalog indexer, searcher, downloader, inspector, and Blender converter
for NVIDIA SimReady Assets (https://huggingface.co/datasets/nvidia/simready-assets).
"""

from __future__ import annotations

import argparse
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
from collections import Counter
from datetime import datetime, timezone

REPO_ID = "nvidia/simready-assets"
DEFAULT_WIN_DIR = r"G:\AI Stuff\Models 2\simready-assets"


def get_assets_dir(override: str | None = None) -> pathlib.Path:
    if override:
        return pathlib.Path(override)
    env = os.environ.get("SIMREADY_ASSETS_DIR")
    if env:
        return pathlib.Path(env)
    if os.name == "nt" and pathlib.Path("G:\\").exists():
        return pathlib.Path(DEFAULT_WIN_DIR)
    return pathlib.Path.home() / "simready-assets"


def tokenize(name: str) -> list[str]:
    spaced = re.sub(r"([a-z0-9])([A-Z])", r"\1 \2", name)
    return [t.lower() for t in re.split(r"[^A-Za-z0-9]+", spaced) if t]


def split_category(asset_id: str) -> str:
    parts = asset_id.split("_", 1)
    return parts[0].lower() if parts else "misc"


def build_index(assets_dir: pathlib.Path) -> dict:
    try:
        from huggingface_hub import HfApi
    except ImportError as exc:
        raise SystemExit(
            "huggingface_hub is required. Install with: pip install huggingface_hub"
        ) from exc

    api = HfApi()
    print(f"Fetching top-level asset catalog from Hugging Face ({REPO_ID})...")
    items = []
    for entry in api.list_repo_tree(REPO_ID, repo_type="dataset", recursive=False):
        entry_type = type(entry).__name__
        path = getattr(entry, "path", "")
        if entry_type == "RepoFolder" and path and not path.startswith("."):
            items.append(
                {
                    "id": path,
                    "category": split_category(path),
                    "tokens": tokenize(path),
                }
            )

    items.sort(key=lambda x: x["id"].lower())
    index = {
        "repo_id": REPO_ID,
        "license": "CC-BY-4.0",
        "updated_utc": datetime.now(timezone.utc).isoformat(),
        "count": len(items),
        "assets": items,
    }
    assets_dir.mkdir(parents=True, exist_ok=True)
    idx_path = assets_dir / "index.json"
    idx_path.write_text(json.dumps(index, indent=2) + "\n", encoding="utf-8")
    print(f"Indexed {len(items)} SimReady assets -> {idx_path}")
    return index


def load_index(assets_dir: pathlib.Path, auto_build: bool = True) -> dict:
    idx_path = assets_dir / "index.json"
    if not idx_path.exists():
        if not auto_build:
            raise SystemExit(f"Index not found at {idx_path}. Run: simready_tool.py index")
        return build_index(assets_dir)
    return json.loads(idx_path.read_text(encoding="utf-8"))


def find_root_usd(asset_dir: pathlib.Path) -> pathlib.Path | None:
    if not asset_dir.exists():
        return None
    exts = {".usd", ".usda", ".usdc", ".usdz"}
    top = sorted(
        p for p in asset_dir.iterdir() if p.is_file() and p.suffix.lower() in exts
    )
    if top:
        return top[0]
    skip = {"payloads", "source_assets", ".thumbs"}
    for p in sorted(asset_dir.rglob("*")):
        if p.is_file() and p.suffix.lower() in exts:
            if not any(part.lower() in skip for part in p.relative_to(asset_dir).parts):
                return p
    return None


def cmd_index(args: argparse.Namespace) -> int:
    assets_dir = get_assets_dir(args.dir)
    index = build_index(assets_dir)
    cats = Counter(a["category"] for a in index["assets"])
    print(f"Top categories ({len(cats)} total):")
    for cat, cnt in cats.most_common(15):
        print(f"  {cat:<22} {cnt}")
    return 0


def cmd_categories(args: argparse.Namespace) -> int:
    assets_dir = get_assets_dir(args.dir)
    index = load_index(assets_dir)
    cats = Counter(a["category"] for a in index["assets"])
    print(f"Categories in {REPO_ID} ({index['count']} assets total):")
    for cat, cnt in cats.most_common():
        print(f"  {cat:<24} {cnt}")
    return 0


def cmd_search(args: argparse.Namespace) -> int:
    assets_dir = get_assets_dir(args.dir)
    index = load_index(assets_dir)
    q_tokens = tokenize(args.query)
    q_raw = args.query.lower().strip()
    cat_filter = args.category.lower().strip() if args.category else None

    scored: list[tuple[int, dict]] = []
    for item in index["assets"]:
        if cat_filter and item["category"] != cat_filter:
            continue
        asset_id_l = item["id"].lower()
        tokens = item["tokens"]
        score = 0
        if q_raw and q_raw in asset_id_l:
            score += 50
        for qt in q_tokens:
            if qt in tokens:
                score += 20
            elif any(qt in t for t in tokens):
                score += 10
        if score > 0:
            scored.append((score, item))

    scored.sort(key=lambda pair: (-pair[0], pair[1]["id"].lower()))
    if not scored:
        print(f"No assets matched '{args.query}'. Try 'categories' to browse.")
        return 0

    print(f"Found {len(scored)} matches for '{args.query}' (showing top {min(len(scored), args.limit)}):")
    for score, item in scored[: args.limit]:
        local_dir = assets_dir / item["id"]
        status = "[LOCAL]" if find_root_usd(local_dir) else "[REMOTE]"
        print(f"  {status:8} {item['id']:<48} (category: {item['category']})")
    return 0


def cmd_fetch_all(args: argparse.Namespace) -> int:
    try:
        from huggingface_hub import snapshot_download
    except ImportError as exc:
        raise SystemExit(
            "huggingface_hub is required. Install with: pip install huggingface_hub"
        ) from exc

    os.environ.setdefault("HF_HUB_ENABLE_HF_TRANSFER", "1")
    assets_dir = get_assets_dir(args.dir)
    assets_dir.mkdir(parents=True, exist_ok=True)

    usage = shutil.disk_usage(assets_dir)
    free_gb = usage.free / (1024**3)
    print(f"Target folder : {assets_dir}")
    print(f"Free space    : {free_gb:.1f} GB (full dataset is ~506 GB)")
    if free_gb < 520:
        print(
            "[WARN] Less than 520 GB free on target drive! Download will resume if you free space later."
        )

    import time

    max_retries = max(1, args.retries)
    for attempt in range(1, max_retries + 1):
        try:
            print(
                f"[FULL DOWNLOAD] Attempt {attempt}/{max_retries} — syncing all 3,285 assets from {REPO_ID}..."
            )
            snapshot_download(
                repo_id=REPO_ID,
                repo_type="dataset",
                local_dir=str(assets_dir),
                max_workers=args.workers,
            )
            print(f"[OK] Full NVIDIA SimReady Assets dataset synced to: {assets_dir}")
            return 0
        except KeyboardInterrupt:
            print("\n[PAUSED] Interrupted by user. Re-run anytime to resume where it left off.")
            return 130
        except Exception as exc:
            print(f"[WARN] Download interrupted on attempt {attempt}: {exc}")
            if attempt < max_retries:
                wait_s = min(60, 10 * attempt)
                print(f"  Retrying in {wait_s}s (progress is cached and will resume automatically)...")
                time.sleep(wait_s)
            else:
                print("[ERROR] Max retries reached. Re-run resume_simready_full_download.bat to continue.")
                return 1
    return 1


def cmd_fetch(args: argparse.Namespace) -> int:
    try:
        from huggingface_hub import snapshot_download
    except ImportError as exc:
        raise SystemExit(
            "huggingface_hub is required. Install with: pip install huggingface_hub"
        ) from exc

    assets_dir = get_assets_dir(args.dir)
    assets_dir.mkdir(parents=True, exist_ok=True)
    index = load_index(assets_dir)
    valid_ids = {a["id"] for a in index["assets"]}
    lower_map = {a["id"].lower(): a["id"] for a in index["assets"]}

    for raw_id in args.asset_ids:
        asset_id = raw_id if raw_id in valid_ids else lower_map.get(raw_id.lower(), raw_id)
        local_dir = assets_dir / asset_id
        existing = find_root_usd(local_dir)
        if existing and not args.force:
            print(f"[CACHED] {asset_id} -> {existing}")
            continue

        print(f"[FETCH] Downloading {asset_id} from {REPO_ID} into {assets_dir}...")
        snapshot_download(
            repo_id=REPO_ID,
            repo_type="dataset",
            allow_patterns=[f"{asset_id}/**"],
            local_dir=str(assets_dir),
        )
        root_usd = find_root_usd(local_dir)
        if root_usd:
            print(f"[OK] {asset_id} -> {root_usd}")
        else:
            print(f"[WARN] Downloaded {asset_id}, but no root .usd found in {local_dir}")
    return 0


def cmd_inspect(args: argparse.Namespace) -> int:
    assets_dir = get_assets_dir(args.dir)
    local_dir = assets_dir / args.asset_id
    if not local_dir.exists():
        raise SystemExit(
            f"Asset not downloaded yet: {local_dir}\nRun: simready_tool.py fetch {args.asset_id}"
        )

    root_usd = find_root_usd(local_dir)
    textures = list((local_dir / "textures").rglob("*")) if (local_dir / "textures").exists() else []
    tex_files = [p for p in textures if p.is_file()]
    total_bytes = sum(p.stat().st_size for p in local_dir.rglob("*") if p.is_file())
    license_file = local_dir / "LICENSE.txt"
    manifest_file = local_dir / "com.nvidia.simready.packaging.json"

    print(f"Asset ID     : {args.asset_id}")
    print(f"Local folder : {local_dir}")
    print(f"Disk size    : {total_bytes / (1024 * 1024):.2f} MB")
    print(f"Root USD     : {root_usd or 'NOT FOUND'}")
    print(f"Textures     : {len(tex_files)} files")
    print(f"License file : {license_file if license_file.exists() else 'CC-BY-4.0 (dataset default)'}")
    if manifest_file.exists():
        print(f"Manifest     : {manifest_file}")

    if root_usd:
        try:
            from pxr import Usd, UsdGeom, UsdPhysics

            stage = Usd.Stage.Open(str(root_usd))
            up_axis = UsdGeom.GetStageUpAxis(stage)
            mpu = UsdGeom.GetStageMetersPerUnit(stage)
            meshes = 0
            rigid_bodies = 0
            colliders = 0
            for prim in stage.Traverse():
                if prim.IsA(UsdGeom.Mesh):
                    meshes += 1
                if prim.HasAPI(UsdPhysics.RigidBodyAPI):
                    rigid_bodies += 1
                if prim.HasAPI(UsdPhysics.CollisionAPI):
                    colliders += 1
            bbox_cache = UsdGeom.BBoxCache(
                Usd.TimeCode.Default(), [UsdGeom.Tokens.default_, UsdGeom.Tokens.render]
            )
            bounds = bbox_cache.ComputeWorldBound(stage.GetPseudoRoot()).ComputeAlignedRange()
            size = bounds.GetSize()
            print(f"USD Up Axis  : {up_axis}  (metersPerUnit={mpu})")
            print(f"USD Geometry : {meshes} meshes, {rigid_bodies} rigid bodies, {colliders} colliders")
            print(f"USD Bounds   : {size[0]:.3f} x {size[1]:.3f} x {size[2]:.3f} (stage units)")
        except ImportError:
            print("USD Details  : Install usd-core to inspect USD bounds & physics metadata.")
        except Exception as exc:
            print(f"USD Details  : Could not inspect stage ({exc})")
    return 0


def find_blender() -> str | None:
    env = os.environ.get("BLENDER_EXE")
    if env and pathlib.Path(env).exists():
        return env
    default_45 = pathlib.Path(r"C:\Program Files\Blender Foundation\Blender 4.5\blender.exe")
    if default_45.exists():
        return str(default_45)
    found = shutil.which("blender")
    if found:
        return found
    bf = pathlib.Path(r"C:\Program Files\Blender Foundation")
    if bf.exists():
        for d in sorted(bf.glob("Blender*"), reverse=True):
            exe = d / "blender.exe"
            if exe.exists():
                return str(exe)
    return None


def append_attribution(out_path: pathlib.Path, asset_id: str) -> None:
    attr_file = out_path.parent / "SIMREADY_ATTRIBUTION.md"
    entry = f"- `{asset_id}` — NVIDIA SimReady Assets (https://huggingface.co/datasets/{REPO_ID}), licensed under CC BY 4.0."
    if attr_file.exists():
        existing = attr_file.read_text(encoding="utf-8")
        if f"`{asset_id}`" in existing:
            return
        attr_file.write_text(existing.rstrip() + "\n" + entry + "\n", encoding="utf-8")
    else:
        header = "# NVIDIA SimReady Assets Attribution (CC BY 4.0)\n\n"
        attr_file.write_text(header + entry + "\n", encoding="utf-8")


def cmd_convert(args: argparse.Namespace) -> int:
    assets_dir = get_assets_dir(args.dir)
    local_dir = assets_dir / args.asset_id
    root_usd = find_root_usd(local_dir)
    if not root_usd:
        raise SystemExit(
            f"Asset not found locally: {local_dir}\nRun: simready_tool.py fetch {args.asset_id}"
        )

    blender = find_blender()
    if not blender:
        raise SystemExit("Blender executable not found. Set BLENDER_EXE or install Blender 4.5 LTS.")

    fmt = args.format.lower()
    out_path = pathlib.Path(args.out).resolve()
    out_path.parent.mkdir(parents=True, exist_ok=True)

    py_code = f"""
import bpy, sys
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.wm.usd_import(filepath={str(root_usd)!r})
try:
    bpy.ops.file.pack_all()
except Exception:
    pass
fmt = {fmt!r}
out = {str(out_path)!r}
if fmt == "glb":
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB")
elif fmt == "fbx":
    bpy.ops.export_scene.fbx(filepath=out, path_mode="COPY", embed_textures=True)
elif fmt == "blend":
    bpy.ops.wm.save_as_mainfile(filepath=out)
else:
    raise ValueError(f"Unsupported format: {{fmt}}")
print("Exported:", out)
"""
    with tempfile.NamedTemporaryFile("w", suffix=".py", delete=False, encoding="utf-8") as tf:
        tf.write(py_code)
        script_path = tf.name

    try:
        proc = subprocess.run(
            [blender, "-b", "--python-exit-code", "1", "-P", script_path],
            check=False,
        )
        if proc.returncode != 0:
            return proc.returncode
    finally:
        pathlib.Path(script_path).unlink(missing_ok=True)

    append_attribution(out_path, args.asset_id)
    print(f"[OK] Converted {args.asset_id} -> {out_path}")
    print(f"[OK] Updated attribution log: {out_path.parent / 'SIMREADY_ATTRIBUTION.md'}")
    return 0


def cmd_list_local(args: argparse.Namespace) -> int:
    assets_dir = get_assets_dir(args.dir)
    if not assets_dir.exists():
        print(f"No local SimReady assets directory yet: {assets_dir}")
        return 0
    found = []
    for d in sorted(assets_dir.iterdir()):
        if d.is_dir() and not d.name.startswith("."):
            usd = find_root_usd(d)
            if usd:
                mb = sum(p.stat().st_size for p in d.rglob("*") if p.is_file()) / (1024 * 1024)
                found.append((d.name, mb, usd))
    if not found:
        print(f"No assets downloaded yet in {assets_dir}.")
        return 0
    total_mb = sum(x[1] for x in found)
    print(f"Local SimReady assets in {assets_dir} ({len(found)} assets, {total_mb:.1f} MB total):")
    for name, mb, usd in found:
        print(f"  {name:<48} {mb:7.1f} MB  ({usd.name})")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="NVIDIA SimReady Assets on-demand CLI")
    parser.add_argument("--dir", help="Override SimReady assets cache directory")
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("index", help="Build/refresh the local 3,285-asset catalog index from Hugging Face")
    sub.add_parser("categories", help="List asset categories and counts")

    p_search = sub.add_parser("search", help="Search the SimReady asset catalog")
    p_search.add_argument("query", help="Keywords (e.g. 'office chair', 'compressor', 'pallet')")
    p_search.add_argument("--category", help="Filter by category prefix")
    p_search.add_argument("--limit", type=int, default=20, help="Max results to display")

    p_fetch = sub.add_parser("fetch", help="Download specific asset(s) on demand")
    p_fetch.add_argument("asset_ids", nargs="+", help="One or more asset IDs from search")
    p_fetch.add_argument("--force", action="store_true", help="Re-download even if already cached")

    p_all = sub.add_parser("fetch-all", help="Download the full ~506 GB dataset with auto-resume")
    p_all.add_argument("--workers", type=int, default=8, help="Parallel download workers (default: 8)")
    p_all.add_argument("--retries", type=int, default=10, help="Auto-retry count on network drop (default: 10)")

    p_inspect = sub.add_parser("inspect", help="Inspect a downloaded asset's USD bounds, physics & license")
    p_inspect.add_argument("asset_id", help="Downloaded asset ID")

    p_conv = sub.add_parser("convert", help="Convert a downloaded USD asset via Blender 4.5 LTS")
    p_conv.add_argument("asset_id", help="Downloaded asset ID")
    p_conv.add_argument("--format", choices=["glb", "fbx", "blend"], required=True)
    p_conv.add_argument("--out", required=True, help="Output file path")

    sub.add_parser("list-local", help="List already-downloaded assets and disk usage")

    args = parser.parse_args()
    dispatch = {
        "index": cmd_index,
        "categories": cmd_categories,
        "search": cmd_search,
        "fetch": cmd_fetch,
        "fetch-all": cmd_fetch_all,
        "inspect": cmd_inspect,
        "convert": cmd_convert,
        "list-local": cmd_list_local,
    }
    return dispatch[args.cmd](args)


if __name__ == "__main__":
    raise SystemExit(main())
