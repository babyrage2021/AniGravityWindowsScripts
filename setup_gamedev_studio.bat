@echo off
setlocal EnableExtensions EnableDelayedExpansion

title AI Game Dev Studio Setup - 14 Repos (Windows RTX 4080)

echo ============================================================================
echo   AI Game Dev Studio Setup - 14 Repos (Windows RTX 4080)
echo ============================================================================
echo.
echo System tools ^(Git, Python 3.12, Node.js LTS, uv, eSpeak-NG, Material Maker^)
echo install to their default Windows locations via winget.
echo.
echo Project files go to : G:\AI Stuff\GameDevStudio
echo Models ^& caches go to: G:\AI Stuff\Models 2
echo.

set "BASE_DIR=G:\AI Stuff"
if not "%~1"=="" set "BASE_DIR=%~1"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"

set "MODELS_DIR=%BASE_DIR%\Models 2"
if not "%~2"=="" set "MODELS_DIR=%~2"
if "%MODELS_DIR:~-1%"=="\" set "MODELS_DIR=%MODELS_DIR:~0,-1%"

set "STUDIO_DIR=%BASE_DIR%\GameDevStudio"

echo Base folder   : %BASE_DIR%
echo Studio folder : %STUDIO_DIR%
echo Models folder : %MODELS_DIR%
echo (Tip: pass custom paths: setup_gamedev_studio.bat "G:\AI Stuff" "G:\AI Stuff\Models 2")
echo.

for %%D in ("%BASE_DIR%") do set "TARGET_DRIVE=%%~dD"
if not exist "%TARGET_DRIVE%\" (
    echo [ERROR] Drive %TARGET_DRIVE% was not found. Connect %TARGET_DRIVE% or pass a custom path.
    pause
    exit /b 1
)

for %%F in (
    "%BASE_DIR%"
    "%STUDIO_DIR%"
    "%STUDIO_DIR%\skills"
    "%STUDIO_DIR%\mcps"
    "%STUDIO_DIR%\audio"
    "%STUDIO_DIR%\tools"
    "%STUDIO_DIR%\models-3d"
    "%STUDIO_DIR%\installers"
    "%MODELS_DIR%"
    "%MODELS_DIR%\huggingface"
    "%MODELS_DIR%\huggingface\hub"
    "%MODELS_DIR%\torch"
    "%MODELS_DIR%\ace-step-checkpoints"
    "%MODELS_DIR%\pip-cache"
    "%MODELS_DIR%\uv-cache"
) do (
    if not exist "%%~F" mkdir "%%~F"
    if not exist "%%~F" (
        echo [ERROR] Could not create directory: %%~F
        pause
        exit /b 1
    )
)

:: Route all model and package caches to MODELS_DIR
set "HF_HOME=%MODELS_DIR%\huggingface"
set "HUGGINGFACE_HUB_CACHE=%MODELS_DIR%\huggingface\hub"
set "TORCH_HOME=%MODELS_DIR%\torch"
set "PIP_CACHE_DIR=%MODELS_DIR%\pip-cache"
set "UV_CACHE_DIR=%MODELS_DIR%\uv-cache"

:: ----------------------------------------------------------------------------
:: Step 1: System Prerequisites (Default Windows Locations via winget)
:: ----------------------------------------------------------------------------
echo [1/7] Checking system prerequisites ^(default Windows locations^)...

set "HAS_WINGET=1"
where winget >nul 2>&1
if errorlevel 1 (
    set "HAS_WINGET=0"
    echo   [WARN] winget not found. Missing system tools will need manual installation.
)

:: Git
where git >nul 2>&1
if errorlevel 1 (
    if "%HAS_WINGET%"=="1" (
        echo   Installing Git...
        winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements
    ) else (
        echo [ERROR] Git is required. Install from https://git-scm.com/download/win
        pause
        exit /b 1
    )
) else (
    echo   Git: OK
)

:: Python 3.11 / 3.12 (required for PyTorch / Kokoro wheels)
call :find_python
if not defined PY_EXE (
    if "%HAS_WINGET%"=="1" (
        echo   Installing Python 3.12 side-by-side...
        winget install --id Python.Python.3.12 -e --source winget --accept-package-agreements --accept-source-agreements
        call :refresh_path
        call :find_python
    )
)
if not defined PY_EXE (
    echo [ERROR] Python 3.11 or 3.12 was not found. Install Python 3.12 and re-run.
    pause
    exit /b 1
)
echo   Python: %PY_EXE%
"%PY_EXE%" --version

:: Node.js LTS (for npx skills / MCP / jsfxr)
where node >nul 2>&1
if errorlevel 1 (
    if "%HAS_WINGET%"=="1" (
        echo   Installing Node.js LTS...
        winget install --id OpenJS.NodeJS.LTS -e --source winget --accept-package-agreements --accept-source-agreements
    ) else (
        echo   [WARN] Node.js not found. Install from https://nodejs.org/
    )
) else (
    echo   Node.js: OK
)

:: Astral uv (for ACE-Step-1.5 and mcp-for-blender)
where uv >nul 2>&1
if errorlevel 1 (
    if "%HAS_WINGET%"=="1" (
        echo   Installing uv...
        winget install --id astral-sh.uv -e --source winget --accept-package-agreements --accept-source-agreements
    ) else (
        echo   [WARN] uv not found. Install with: powershell -c "irm https://astral.sh/uv/install.ps1 | iex"
    )
) else (
    echo   uv: OK
)

:: eSpeak-NG (required for Kokoro TTS G2P on Windows)
where espeak-ng >nul 2>&1
if errorlevel 1 (
    if not exist "C:\Program Files\eSpeak NG\espeak-ng.exe" (
        if "%HAS_WINGET%"=="1" (
            echo   Installing eSpeak-NG ^(for Kokoro TTS^)...
            winget install --id eSpeak-NG.eSpeak-NG -e --source winget --accept-package-agreements --accept-source-agreements
        ) else (
            echo   [WARN] eSpeak-NG not found. Download from https://github.com/espeak-ng/espeak-ng/releases
        )
    ) else (
        echo   eSpeak-NG: OK
    )
) else (
    echo   eSpeak-NG: OK
)

:: Material Maker (11/14 - Standalone Procedural PBR Texture App)
if "%HAS_WINGET%"=="1" (
    echo   Installing/checking Material Maker ^(RodZill4/material-maker^)...
    winget install --id RodZill4.MaterialMaker -e --source winget --accept-package-agreements --accept-source-agreements
)

call :refresh_path
if exist "C:\Program Files\Git\cmd\git.exe" set "PATH=C:\Program Files\Git\cmd;%PATH%"
if exist "C:\Program Files\eSpeak NG\espeak-ng.exe" set "PATH=C:\Program Files\eSpeak NG;%PATH%"
if exist "%USERPROFILE%\.local\bin\uv.exe" set "PATH=%USERPROFILE%\.local\bin;%PATH%"
echo.

:: ----------------------------------------------------------------------------
:: Step 2: Agent Skills (1. Claude-Code-Game-Studios, 2. awesome-gamedev-agent-skills)
:: ----------------------------------------------------------------------------
echo [2/7] Setting up Agent Skills ^(Director + Game Designer^)...

call :clone_or_pull "https://github.com/Donchitos/Claude-Code-Game-Studios.git" "%STUDIO_DIR%\skills\Claude-Code-Game-Studios"
call :clone_or_pull "https://github.com/gamedev-skills/awesome-gamedev-agent-skills.git" "%STUDIO_DIR%\skills\awesome-gamedev-agent-skills"

:: Install awesome-gamedev-agent-skills into all standard Windows agent skill folders
set "SKILL_INSTALLER=%STUDIO_DIR%\install_gamedev_skills.py"
type nul > "%SKILL_INSTALLER%"
>> "%SKILL_INSTALLER%" echo import pathlib, shutil, sys
>> "%SKILL_INSTALLER%" echo src_root = pathlib.Path(sys.argv[1])
>> "%SKILL_INSTALLER%" echo targets = [pathlib.Path(p) for p in sys.argv[2:]]
>> "%SKILL_INSTALLER%" echo skill_dirs = sorted({f.parent for f in src_root.rglob("SKILL.md")})
>> "%SKILL_INSTALLER%" echo print(f"  Found {len(skill_dirs)} skills in {src_root.name}")
>> "%SKILL_INSTALLER%" echo for t in targets:
>> "%SKILL_INSTALLER%" echo     t.mkdir(parents=True, exist_ok=True)
>> "%SKILL_INSTALLER%" echo     for sd in skill_dirs:
>> "%SKILL_INSTALLER%" echo         dest = t / sd.name
>> "%SKILL_INSTALLER%" echo         shutil.copytree(sd, dest, dirs_exist_ok=True)
>> "%SKILL_INSTALLER%" echo print("  Installed skills to:", ", ".join(str(t) for t in targets))

"%PY_EXE%" "%SKILL_INSTALLER%" "%STUDIO_DIR%\skills\awesome-gamedev-agent-skills" "%USERPROFILE%\.claude\skills" "%USERPROFILE%\.codex\skills" "%USERPROFILE%\.cursor\skills" "%USERPROFILE%\.gemini\antigravity\skills" "%USERPROFILE%\.gemini\config\skills"

:: Also copy Claude-Code-Game-Studios skills to a local bundle (full template stays in STUDIO_DIR\skills\Claude-Code-Game-Studios)
"%PY_EXE%" "%SKILL_INSTALLER%" "%STUDIO_DIR%\skills\Claude-Code-Game-Studios\.claude\skills" "%STUDIO_DIR%\skills\claude-game-studio-skills-copy"
echo   Note: To start a new game with Claude-Code-Game-Studios, copy the template folder:
echo         %STUDIO_DIR%\skills\Claude-Code-Game-Studios
echo.

:: ----------------------------------------------------------------------------
:: Step 3: MCP Bridges (3. unity-mcp, 4. Unreal_mcp, 5. genex-desktop, 6. mcp-for-blender)
:: ----------------------------------------------------------------------------
echo [3/7] Downloading MCP Servers ^& Engine Bridges...

call :clone_or_pull "https://github.com/ahujasid/mcp-for-blender.git" "%STUDIO_DIR%\mcps\mcp-for-blender"
call :clone_or_pull "https://github.com/CoplayDev/unity-mcp.git" "%STUDIO_DIR%\mcps\unity-mcp"
call :clone_or_pull "https://github.com/ChiR24/Unreal_mcp.git" "%STUDIO_DIR%\mcps\Unreal_mcp"
call :clone_or_pull "https://github.com/genex-games/genex-desktop.git" "%STUDIO_DIR%\mcps\genex-desktop"

where uvx >nul 2>&1
if not errorlevel 1 (
    echo   Running uvx mcp-for-blender setup --yes...
    uvx mcp-for-blender setup --yes
) else (
    echo   [NOTE] uvx not yet in PATH; after restarting CMD run: uvx mcp-for-blender setup --yes
)

:: Wire mcp-for-blender into Antigravity global mcp_config.json
echo   Configuring Antigravity global MCP server ^(blender^)...
set "AGY_MCP_CFG=%USERPROFILE%\.gemini\config\mcp_config.json"
"%PY_EXE%" -c "import json, pathlib, sys; p=pathlib.Path(sys.argv[1]); p.parent.mkdir(parents=True, exist_ok=True); d=json.loads(p.read_text(encoding='utf-8')) if p.exists() and p.read_text(encoding='utf-8').strip() else {}; d.setdefault('mcpServers', {})['blender']={'command': 'uvx', 'args': ['mcp-for-blender']}; p.write_text(json.dumps(d, indent=2) + '\n', encoding='utf-8'); print('  Updated', p)" "%AGY_MCP_CFG%"

:: Download latest Windows installer for Genex Desktop if published on GitHub Releases
call :download_win_release "genex-games/genex-desktop" "%STUDIO_DIR%\installers"
echo.

:: ----------------------------------------------------------------------------
:: Step 4: Standalone Creative Tools (10. rigby2d, 13. jsfxr; 11. Material Maker done in Step 1)
:: ----------------------------------------------------------------------------
echo [4/7] Setting up Standalone Creative Tools ^(Rigby2D, jsfxr^)...

call :clone_or_pull "https://github.com/jaisurya-dev-art/rigby2d.git" "%STUDIO_DIR%\tools\rigby2d"
call :clone_or_pull "https://github.com/chr15m/jsfxr.git" "%STUDIO_DIR%\tools\jsfxr"

:: Download latest Windows release for Rigby2D if available
call :download_win_release "jaisurya-dev-art/rigby2d" "%STUDIO_DIR%\installers"
echo.

:: ----------------------------------------------------------------------------
:: Step 5: Windows RTX 4080 AI Audio Models (12. ACE-Step-1.5, 14. Kokoro TTS)
:: ----------------------------------------------------------------------------
echo [5/7] Setting up AI Audio Models ^(ACE-Step-1.5 + Kokoro TTS -> %MODELS_DIR%^)...

:: --- ACE-Step-1.5 (Composer) ---
set "ACESTEP_DIR=%STUDIO_DIR%\audio\ACE-Step-1.5"
call :clone_or_pull "https://github.com/ace-step/ACE-Step-1.5.git" "%ACESTEP_DIR%"

:: Route ACE-Step checkpoints folder to G:\AI Stuff\Models 2\ace-step-checkpoints via NTFS Junction
if not exist "%ACESTEP_DIR%\checkpoints" (
    echo   Linking ACE-Step checkpoints to "%MODELS_DIR%\ace-step-checkpoints"...
    mklink /J "%ACESTEP_DIR%\checkpoints" "%MODELS_DIR%\ace-step-checkpoints"
)

where uv >nul 2>&1
if not errorlevel 1 (
    echo   Syncing ACE-Step-1.5 dependencies with uv...
    pushd "%ACESTEP_DIR%"
    uv sync
    popd
) else (
    echo   [WARN] uv not in PATH; open a new CMD in "%ACESTEP_DIR%" and run: uv sync
)

:: --- Kokoro-82M TTS (Voice Acting) ---
set "KOKORO_DIR=%STUDIO_DIR%\audio\kokoro"
set "KOKORO_VENV=%STUDIO_DIR%\audio\venv-kokoro"
call :clone_or_pull "https://github.com/hexgrad/kokoro.git" "%KOKORO_DIR%"

if exist "%KOKORO_VENV%\Scripts\python.exe" call :check_venv_py "%KOKORO_VENV%"
if not exist "%KOKORO_VENV%\Scripts\python.exe" (
    echo   Creating Python 3.12 venv for Kokoro TTS...
    "%PY_EXE%" -m venv "%KOKORO_VENV%"
)

:: Persist model cache paths inside Kokoro venv via sitecustomize.py
set "KOKORO_SC=%KOKORO_VENV%\Lib\site-packages\sitecustomize.py"
type nul > "%KOKORO_SC%"
>> "%KOKORO_SC%" echo import os
>> "%KOKORO_SC%" echo _MODELS = r"%MODELS_DIR%"
>> "%KOKORO_SC%" echo os.environ.setdefault("MODELS_DIR", _MODELS)
>> "%KOKORO_SC%" echo os.environ.setdefault("HF_HOME", os.path.join(_MODELS, "huggingface"))
>> "%KOKORO_SC%" echo os.environ.setdefault("HUGGINGFACE_HUB_CACHE", os.path.join(_MODELS, "huggingface", "hub"))
>> "%KOKORO_SC%" echo os.environ.setdefault("TORCH_HOME", os.path.join(_MODELS, "torch"))

echo   Installing PyTorch CUDA 12.4 + Kokoro TTS into venv-kokoro...
"%KOKORO_VENV%\Scripts\python.exe" -m pip install --upgrade pip setuptools wheel
"%KOKORO_VENV%\Scripts\pip.exe" install --upgrade torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu124
if errorlevel 1 (
    echo   [WARN] PyTorch cu124 index failed; installing default torch...
    "%KOKORO_VENV%\Scripts\pip.exe" install --upgrade torch
)
"%KOKORO_VENV%\Scripts\pip.exe" install --upgrade kokoro soundfile "misaki[en]"
echo.

:: ----------------------------------------------------------------------------
:: Step 6: Clone Heavy / Linux-Primary 3D AI Model Repos (Reference / WSL2)
:: (7. TRELLIS.2, 8. UniRig, 9. HY-Motion-1.0)
:: ----------------------------------------------------------------------------
echo [6/7] Cloning Heavy 3D AI Model Repos for reference / WSL2...
echo   ^(NOTE: TRELLIS.2, UniRig, and HY-Motion-1.0 target Linux CUDA extensions;
echo    on Windows RTX 4080 16GB, run via WSL2 or ComfyUI community nodes.^)

call :clone_or_pull "https://github.com/microsoft/TRELLIS.2.git" "%STUDIO_DIR%\models-3d\TRELLIS.2"
call :clone_or_pull "https://github.com/VAST-AI-Research/UniRig.git" "%STUDIO_DIR%\models-3d\UniRig"
call :clone_or_pull "https://github.com/Tencent-Hunyuan/HY-Motion-1.0.git" "%STUDIO_DIR%\models-3d\HY-Motion-1.0"
echo.

:: ----------------------------------------------------------------------------
:: Step 7: Create Convenience Launchers & Kokoro GPU Test Script
:: ----------------------------------------------------------------------------
echo [7/7] Creating convenience launchers and Kokoro test script...

:: ACE-Step Launcher
set "ACESTEP_BAT=%STUDIO_DIR%\launch_acestep.bat"
type nul > "%ACESTEP_BAT%"
>> "%ACESTEP_BAT%" echo @echo off
>> "%ACESTEP_BAT%" echo set "HF_HOME=%MODELS_DIR%\huggingface"
>> "%ACESTEP_BAT%" echo set "HUGGINGFACE_HUB_CACHE=%MODELS_DIR%\huggingface\hub"
>> "%ACESTEP_BAT%" echo set "TORCH_HOME=%MODELS_DIR%\torch"
>> "%ACESTEP_BAT%" echo set "UV_CACHE_DIR=%MODELS_DIR%\uv-cache"
>> "%ACESTEP_BAT%" echo cd /d "%ACESTEP_DIR%"
>> "%ACESTEP_BAT%" echo if exist "start_gradio_ui.bat" (
>> "%ACESTEP_BAT%" echo     call start_gradio_ui.bat
>> "%ACESTEP_BAT%" echo ) else (
>> "%ACESTEP_BAT%" echo     uv run acestep
>> "%ACESTEP_BAT%" echo )
>> "%ACESTEP_BAT%" echo pause

:: Kokoro Test Script
set "KOKORO_TEST=%STUDIO_DIR%\audio\test_kokoro_tts.py"
type nul > "%KOKORO_TEST%"
>> "%KOKORO_TEST%" echo import os
>> "%KOKORO_TEST%" echo import torch
>> "%KOKORO_TEST%" echo import soundfile as sf
>> "%KOKORO_TEST%" echo from kokoro import KPipeline
>> "%KOKORO_TEST%" echo.
>> "%KOKORO_TEST%" echo print("CUDA available:", torch.cuda.is_available(), torch.cuda.get_device_name(0) if torch.cuda.is_available() else "CPU")
>> "%KOKORO_TEST%" echo print("HF_HOME:", os.environ.get("HF_HOME"))
>> "%KOKORO_TEST%" echo pipe = KPipeline(lang_code="a")
>> "%KOKORO_TEST%" echo text = "Kokoro voice acting is ready on your R T X 4080."
>> "%KOKORO_TEST%" echo for i, (_, _, audio) in enumerate(pipe(text, voice="af_heart")):
>> "%KOKORO_TEST%" echo     out = f"kokoro_test_{i}.wav"
>> "%KOKORO_TEST%" echo     sf.write(out, audio, 24000)
>> "%KOKORO_TEST%" echo     print("Wrote", out)

:: Kokoro Shell Launcher
set "KOKORO_BAT=%STUDIO_DIR%\open_kokoro_env.bat"
type nul > "%KOKORO_BAT%"
>> "%KOKORO_BAT%" echo @echo off
>> "%KOKORO_BAT%" echo set "MODELS_DIR=%MODELS_DIR%"
>> "%KOKORO_BAT%" echo set "HF_HOME=%MODELS_DIR%\huggingface"
>> "%KOKORO_BAT%" echo set "HUGGINGFACE_HUB_CACHE=%MODELS_DIR%\huggingface\hub"
>> "%KOKORO_BAT%" echo set "TORCH_HOME=%MODELS_DIR%\torch"
>> "%KOKORO_BAT%" echo if exist "C:\Program Files\eSpeak NG\espeak-ng.exe" set "PATH=C:\Program Files\eSpeak NG;%%PATH%%"
>> "%KOKORO_BAT%" echo call "%KOKORO_VENV%\Scripts\activate.bat"
>> "%KOKORO_BAT%" echo cd /d "%STUDIO_DIR%\audio"
>> "%KOKORO_BAT%" echo echo Kokoro TTS ready. Run: python test_kokoro_tts.py
>> "%KOKORO_BAT%" echo cmd /k

:: jsfxr Launcher (opens local HTML app in browser)
set "JSFXR_BAT=%STUDIO_DIR%\launch_jsfxr.bat"
type nul > "%JSFXR_BAT%"
>> "%JSFXR_BAT%" echo @echo off
>> "%JSFXR_BAT%" echo start "" "%STUDIO_DIR%\tools\jsfxr\index.html"

echo.
echo ============================================================================
echo   GAME DEV STUDIO SETUP COMPLETE
echo ============================================================================
echo   Studio root   : %STUDIO_DIR%
echo   Models/caches : %MODELS_DIR%
echo.
echo   1. Agent Skills installed globally ^(Antigravity/Claude/Codex/Cursor^):
echo      - awesome-gamedev-agent-skills ^(router + all engine/design skills^)
echo      - Claude-Code-Game-Studios template: %STUDIO_DIR%\skills\Claude-Code-Game-Studios
echo   2. MCP Servers ^& Engine Bridges ^(Antigravity mcp_config.json updated^):
echo      - Blender MCP : %STUDIO_DIR%\mcps\mcp-for-blender ^(install addon in Blender^)
echo      - Unity MCP   : %STUDIO_DIR%\mcps\unity-mcp
echo      - Unreal MCP  : %STUDIO_DIR%\mcps\Unreal_mcp
echo      - Genex       : %STUDIO_DIR%\mcps\genex-desktop ^(installer in installers\^)
echo   3. AI Audio ^(Windows RTX 4080, models in %MODELS_DIR%^):
echo      - ACE-Step 1.5: Double-click %ACESTEP_BAT%
echo      - Kokoro TTS  : Double-click %KOKORO_BAT% and run: python test_kokoro_tts.py
echo   4. Creative Tools:
echo      - Material Maker installed via winget ^(check Start Menu^)
echo      - Rigby2D     : %STUDIO_DIR%\tools\rigby2d ^(installer in installers\^)
echo      - jsfxr SFX   : Double-click %JSFXR_BAT%
echo   5. Heavy 3D AI Repos ^(cloned for WSL2/reference^):
echo      - TRELLIS.2, UniRig, HY-Motion-1.0 in %STUDIO_DIR%\models-3d
echo ============================================================================
pause
exit /b 0

:: ============================================================================
:: Helper Subroutines
:: ============================================================================

:clone_or_pull
set "REPO_URL=%~1"
set "DEST_DIR=%~2"
if exist "%DEST_DIR%\.git" (
    echo   Updating %DEST_DIR%...
    git -C "%DEST_DIR%" pull --ff-only
) else (
    echo   Cloning %REPO_URL%...
    git clone --depth 1 "%REPO_URL%" "%DEST_DIR%"
    if errorlevel 1 echo   [WARN] Clone failed for %REPO_URL% ^(continuing...^)
)
exit /b 0

:download_win_release
set "GH_REPO=%~1"
set "OUT_DIR=%~2"
echo   Checking GitHub Releases for %GH_REPO% Windows build...
powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; $r=Invoke-RestMethod 'https://api.github.com/repos/%GH_REPO%/releases/latest'; $a=$r.assets | Where-Object { $_.name -match '(win|windows).*\.(exe|msi|zip)$' } | Select-Object -First 1; if($a){ $dst=Join-Path '%OUT_DIR%' $a.name; if(-not (Test-Path $dst)){ Write-Host ('  Downloading ' + $a.name); Invoke-WebRequest $a.browser_download_url -OutFile $dst } else { Write-Host ('  Already downloaded: ' + $a.name) } } else { Write-Host '  No Windows binary release found; source repo cloned.' }"
exit /b 0

:check_venv_py
set "CHECK_VENV=%~1"
"%CHECK_VENV%\Scripts\python.exe" -c "import sys; raise SystemExit(0 if sys.version_info[:2] in ((3,11),(3,12)) else 1)" >nul 2>&1
if errorlevel 1 (
    echo   [NOTE] Existing venv uses incompatible Python version; recreating with Python 3.12...
    rmdir /s /q "%CHECK_VENV%"
)
exit /b 0

:find_python
set "PY_EXE="
for %%V in (3.12 3.11) do (
    if not defined PY_EXE call :try_py_launcher %%V
)
if defined PY_EXE exit /b 0
for %%P in (
    "%LOCALAPPDATA%\Programs\Python\Python312\python.exe"
    "C:\Program Files\Python312\python.exe"
    "%LOCALAPPDATA%\Programs\Python\Python311\python.exe"
    "C:\Program Files\Python311\python.exe"
) do (
    if not defined PY_EXE if exist "%%~P" set "PY_EXE=%%~P"
)
if defined PY_EXE exit /b 0
for /f "usebackq delims=" %%P in (`python -c "import sys; print(sys.executable) if sys.version_info[:2] in ((3,11),(3,12)) else sys.exit(1)" 2^>nul`) do set "PY_EXE=%%P"
exit /b 0

:try_py_launcher
for /f "usebackq delims=" %%P in (`py -%~1 -c "import sys; print(sys.executable)" 2^>nul`) do set "PY_EXE=%%P"
exit /b 0

:refresh_path
for /f "usebackq delims=" %%P in (`powershell -NoProfile -Command "[Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')"`) do set "PATH=%%P"
exit /b 0
