#!/usr/bin/env python3
"""
STS2 Stable Automated Decompiler CLI
Reliably decompiles the latest STS2 game C# assembly and Godot resources into a separate local reference directory.

Path resolution order (CLI flag -> environment variable -> Directory.Build.props):
    --game-dir    / STS2_PATH            / <Sts2Path>
    --output-dir  / STS2_DECOMPILED_PATH / <Sts2DecompiledPath>
    --gdre-path   / GDRE_TOOLS_PATH      / <GdreToolsPath> (or `gdre_tools` in PATH)

Usage:
    pnpm decompile                                         # Full code + localization update (Recommended)
    pnpm decompile -- --csharp-only                        # Only decompile C# code (~45s)
    pnpm decompile -- --full-assets                        # Full recovery including all 15k textures & audio (~3-4 min)
    python scripts/decompile.py --output-dir <empty-dir>   # Override target snapshot folder
"""

import argparse
import datetime
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

# Fix Windows console UTF-8 output
if sys.platform == "win32":
    try:
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stderr.reconfigure(encoding="utf-8")
    except Exception:
        pass

REPO_ROOT = Path(__file__).resolve().parent.parent


def log(msg: str):
    print(f"[{datetime.datetime.now().strftime('%H:%M:%S')}] {msg}", flush=True)


def read_build_prop(repo_root: Path, name: str) -> str | None:
    props_file = repo_root / "Directory.Build.props"
    if not props_file.is_file():
        return None
    text = props_file.read_text(encoding="utf-8")
    # Strip XML comments so commented examples are ignored.
    text = re.sub(r"<!--[\s\S]*?-->", "", text)
    match = re.search(rf"<{re.escape(name)}>([^<]*)</{re.escape(name)}>", text)
    if not match:
        return None
    value = match.group(1).strip().replace("&amp;", "&")
    return value or None


def resolve_path(cli_value: str | None, env_name: str, prop_name: str) -> str | None:
    if cli_value:
        return cli_value.strip()
    env_value = os.environ.get(env_name, "").strip()
    if env_value:
        return env_value
    return read_build_prop(REPO_ROOT, prop_name)


def find_game_files(game_dir: Path):
    exe_path = game_dir / "SlayTheSpire2.exe"
    pck_path = game_dir / "SlayTheSpire2.pck"

    # Locate sts2.dll (under data_sts2_*/).
    sts2_dll = None
    for p in game_dir.glob("**/sts2.dll"):
        if "mods" not in p.parts:
            sts2_dll = p
            break

    return exe_path, pck_path, sts2_dll


def run_csharp_decompile(sts2_dll: Path, output_src_dir: Path):
    t0 = time.time()
    log("=== [1/2] Decompiling C# Assembly (sts2.dll) via ilspycmd ===")
    if not sts2_dll or not sts2_dll.exists():
        raise FileNotFoundError(f"sts2.dll not found at {sts2_dll}")

    ilspycmd_path = shutil.which("ilspycmd")
    if not ilspycmd_path:
        raise EnvironmentError(
            "ilspycmd CLI tool not found in PATH. Install it via 'dotnet tool install -g ilspycmd'."
        )

    output_src_dir.mkdir(parents=True, exist_ok=True)

    cmd = [
        ilspycmd_path,
        "-p",
        "-o", str(output_src_dir),
        str(sts2_dll),
    ]
    log(f"Running ilspycmd on {sts2_dll.name}...")
    res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="ignore")
    if res.returncode != 0:
        raise RuntimeError(f"ilspycmd returned non-zero code {res.returncode}:\n{res.stderr}")
    log(f"[OK] C# decompilation complete in {time.time() - t0:.1f}s")


def run_gdre_recovery(gdre_exe: Path, input_target: Path, output_dir: Path, full_assets: bool = False):
    t0 = time.time()
    log("=== [2/2] Recovering Game Resources & Localization via GDRE Tools ===")
    if not gdre_exe.exists():
        raise FileNotFoundError(f"GDRE tools not found at {gdre_exe}")

    cmd = [
        str(gdre_exe),
        "--headless",
        f"--recover={input_target}",
        f"--output={output_dir}",
    ]
    if not full_assets:
        # Include localization only for fast, high-efficiency updates
        cmd.append("--include=res://localization/**")
        log("Running GDRE fast recovery (Localization)...")
    else:
        log("Running GDRE full recovery (All Assets, Shaders, Textures)...")

    res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="ignore")
    if res.returncode != 0:
        raise RuntimeError(res.stderr or res.stdout)
    log(f"[OK] GDRE Tools recovery complete in {time.time() - t0:.1f}s")


def verify_decompilation(output_dir: Path, args):
    log("=== Verifying Output Source ===")
    src_dir = output_dir / "src"
    loc_dir = output_dir / "localization"

    csharp_files = list(src_dir.glob("**/*.cs")) if src_dir.exists() else []
    json_files = list(loc_dir.glob("**/*.json")) if loc_dir.exists() else []

    log(f"Decompiled C# files (.cs):    {len(csharp_files)}")
    log(f"Localization JSON files:      {len(json_files)}")

    if not args.csharp_only and not json_files:
        log("ERROR: No localization files found.")
        return False
    if not args.resources_only and not csharp_files:
        log("ERROR: No C# files found in output src directory!")
        return False

    log("[OK] Source code verification passed successfully!")
    return True


def main():
    parser = argparse.ArgumentParser(description="STS2 Stable Automated Decompiler CLI")
    parser.add_argument(
        "--game-dir",
        type=str,
        default=None,
        help="STS2 installation directory (fallback: STS2_PATH env or Directory.Build.props <Sts2Path>)",
    )
    parser.add_argument(
        "--output-dir",
        type=str,
        default=None,
        help="Empty output directory outside this repo (fallback: STS2_DECOMPILED_PATH env or Directory.Build.props <Sts2DecompiledPath>)",
    )
    parser.add_argument(
        "--gdre-path",
        type=str,
        default=None,
        help="Path to gdre_tools executable (fallback: GDRE_TOOLS_PATH env, Directory.Build.props <GdreToolsPath>, or PATH)",
    )
    parser.add_argument("--csharp-only", action="store_true", help="Only decompile C# assembly sts2.dll")
    parser.add_argument("--resources-only", action="store_true", help="Only recover Godot PCK resources")
    parser.add_argument("--full-assets", action="store_true", help="Recover all 15k+ textures, shaders & audio (slower)")
    args = parser.parse_args()

    if args.resources_only and args.csharp_only:
        parser.error("Choose either --resources-only or --csharp-only.")

    raw_game_dir = resolve_path(args.game_dir, "STS2_PATH", "Sts2Path")
    raw_output_dir = resolve_path(args.output_dir, "STS2_DECOMPILED_PATH", "Sts2DecompiledPath")
    raw_gdre_path = resolve_path(args.gdre_path, "GDRE_TOOLS_PATH", "GdreToolsPath") or shutil.which("gdre_tools")

    if not raw_game_dir:
        parser.error("Missing game directory. Pass --game-dir, set STS2_PATH, or configure <Sts2Path> in Directory.Build.props.")
    if not raw_output_dir:
        parser.error("Missing output directory. Pass --output-dir, set STS2_DECOMPILED_PATH, or configure <Sts2DecompiledPath> in Directory.Build.props.")
    if not args.csharp_only and not raw_gdre_path:
        parser.error("Missing GDRE Tools executable. Pass --gdre-path, set GDRE_TOOLS_PATH, or configure <GdreToolsPath> in Directory.Build.props.")

    game_dir = Path(raw_game_dir)
    output_dir = Path(raw_output_dir)
    gdre_exe = Path(raw_gdre_path) if raw_gdre_path else None

    if not game_dir.exists():
        log(f"Error: Game directory not found at {game_dir}")
        sys.exit(1)

    exe_path, pck_path, sts2_dll = find_game_files(game_dir)
    target_input = exe_path if exe_path.exists() else pck_path

    if output_dir.exists() and any(output_dir.iterdir()):
        parser.error("Use an empty output directory to preserve existing references.")
    output_dir.mkdir(parents=True, exist_ok=True)
    src_dir = output_dir / "src"

    log(f"STS2 Game Directory: {game_dir}")
    log(f"Target PCK/EXE:      {target_input}")
    log(f"Target C# Assembly:  {sts2_dll}")
    log(f"Output Destination:  {output_dir}")

    total_start = time.time()

    if not args.resources_only:
        run_csharp_decompile(sts2_dll, src_dir)

    if not args.csharp_only:
        assert gdre_exe is not None
        run_gdre_recovery(gdre_exe, target_input, output_dir, full_assets=args.full_assets)

    success = verify_decompilation(output_dir, args)
    if not success:
        sys.exit(1)

    log(f"\n[DONE] Decompilation finished in {time.time() - total_start:.1f}s. Output: {output_dir}")


if __name__ == "__main__":
    main()
