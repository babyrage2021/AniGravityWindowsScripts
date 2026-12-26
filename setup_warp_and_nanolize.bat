@echo off
setlocal EnableExtensions EnableDelayedExpansion

title NVIDIA Warp + NVlabs Nanolize / Nano-Code2Video Setup (Windows RTX 4080)

echo ============================================================================
echo   NVIDIA Warp + NVlabs Nanolize / Nano-Code2Video Setup (Windows RTX 4080)
echo ============================================================================
echo.
echo This script downloads and sets up:
echo   1. NVIDIA Warp (GPU-accelerated Python physics/simulation framework)
echo   2. NVlabs Nanolize CLI/MCP + nano-code2video ^& nano-coding agent skills
echo   3. Blender 4.5 LTS (configured for RTX 4080 OptiX) + FFmpeg
echo.
echo NOTE: Neither NVIDIA Warp nor nano-code2video downloads standalone LLM
echo weights on install, but all model/asset/kernel caches ^(HuggingFace, PyTorch,
echo Warp CUDA cache, Nanolize assets, pip cache^) are routed to your Models dir.
echo The multi-agent Slurm cluster harness ^(nano-code2video\harness^) requires
echo Linux + Slurm + bubblewrap and is cloned locally for reference only.
echo.

set "INSTALL_DIR=G:\AI Stuff"
if not "%~1"=="" set "INSTALL_DIR=%~1"
if "%INSTALL_DIR:~-1%"=="\" set "INSTALL_DIR=%INSTALL_DIR:~0,-1%"

set "MODELS_DIR=%INSTALL_DIR%\Models 2"
if not "%~2"=="" set "MODELS_DIR=%~2"
if "%MODELS_DIR:~-1%"=="\" set "MODELS_DIR=%MODELS_DIR:~0,-1%"

echo Setup folder  : %INSTALL_DIR%
echo Models folder : %MODELS_DIR%
echo (Tip: pass custom paths as args: setup_warp_and_nanolize.bat "G:\AI Stuff" "G:\AI Stuff\Models 2")
echo.

for %%D in ("%INSTALL_DIR%") do set "TARGET_DRIVE=%%~dD"
if not exist "%TARGET_DRIVE%\" (
    echo [ERROR] Drive %TARGET_DRIVE% was not found. Make sure drive %TARGET_DRIVE% is connected
    echo         or pass a different folder as the first argument.
    pause
    exit /b 1
)

for %%F in (
    "%INSTALL_DIR%"
    "%MODELS_DIR%"
    "%MODELS_DIR%\huggingface"
    "%MODELS_DIR%\huggingface\hub"
    "%MODELS_DIR%\torch"
    "%MODELS_DIR%\warp-cache"
    "%MODELS_DIR%\nanolize-assets"
    "%MODELS_DIR%\pip-cache"
) do (
    if not exist "%%~F" mkdir "%%~F"
    if not exist "%%~F" (
        echo [ERROR] Could not create directory: %%~F
        pause
        exit /b 1
    )
)

:: Route all model, asset, and cache downloads during setup to MODELS_DIR
set "HF_HOME=%MODELS_DIR%\huggingface"
set "HUGGINGFACE_HUB_CACHE=%MODELS_DIR%\huggingface\hub"
set "TORCH_HOME=%MODELS_DIR%\torch"
set "WARP_CACHE_PATH=%MODELS_DIR%\warp-cache"
set "NANOLIZE_ASSETS_DIR=%MODELS_DIR%\nanolize-assets"
set "PIP_CACHE_DIR=%MODELS_DIR%\pip-cache"

:: ----------------------------------------------------------------------------
:: Step 1: Check NVIDIA GPU & Driver Version
:: ----------------------------------------------------------------------------
echo [1/7] Checking NVIDIA GPU and driver version...
set "DRIVER_MAJOR=0"
where nvidia-smi >nul 2>&1
if errorlevel 1 (
    echo   [WARN] nvidia-smi not found in PATH. Make sure NVIDIA drivers are installed.
) else (
    for /f "usebackq tokens=1,2 delims=," %%A in (`nvidia-smi --query-gpu=name,driver_version --format=csv,noheader`) do (
        echo   Detected GPU: %%A ^(Driver %%B^)
        for /f "tokens=1 delims=." %%M in ("%%B") do (
            set "DRV_CLEAN=%%M"
            set "DRV_CLEAN=!DRV_CLEAN: =!"
            set "DRIVER_MAJOR=!DRV_CLEAN!"
        )
    )
)
if not defined DRIVER_MAJOR set "DRIVER_MAJOR=0"
if "%DRIVER_MAJOR%"=="" set "DRIVER_MAJOR=0"
echo   Parsed NVIDIA driver major version: %DRIVER_MAJOR%
if %DRIVER_MAJOR% LSS 580 (
    echo   [NOTE] PyPI warp-lang uses CUDA 13.4 ^(requires R580+ driver^).
    echo          Driver ^< 580 detected -- will auto-select the CUDA 12 ^(+cu12^) wheel.
    echo          ^(Update to NVIDIA R580+ driver anytime for CUDA 13 support.^)
) else (
    echo   Driver is R580+ -- compatible with CUDA 13.4 PyPI warp-lang wheels.
)
echo.

:: ----------------------------------------------------------------------------
:: Step 2: Ensure winget prerequisites (Git, Python 3.12, Blender 4.5 LTS, FFmpeg)
:: ----------------------------------------------------------------------------
echo [2/7] Checking prerequisites ^(Git, Python 3.12, Blender 4.5 LTS, FFmpeg^)...

set "HAS_WINGET=1"
where winget >nul 2>&1
if errorlevel 1 (
    set "HAS_WINGET=0"
    echo   [WARN] winget not found. Missing tools will need manual installation.
)

:: --- Git ---
where git >nul 2>&1
if errorlevel 1 (
    if "%HAS_WINGET%"=="1" (
        echo   Installing Git via winget...
        winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements
    ) else (
        echo [ERROR] Git is required. Install from https://git-scm.com/download/win
        pause
        exit /b 1
    )
) else (
    echo   Git: OK
)

:: --- Python 3.11 / 3.12 (preferred for warp-lang[examples] / usd-core / nanolize wheels) ---
call :find_python
if not defined PY_EXE (
    if "%HAS_WINGET%"=="1" (
        echo   Python 3.11/3.12 not found ^(newer versions like 3.15 lack usd-core wheels^).
        echo   Installing Python 3.12 side-by-side via winget...
        winget install --id Python.Python.3.12 -e --source winget --accept-package-agreements --accept-source-agreements
        call :refresh_path
        call :find_python
    )
)
if not defined PY_EXE (
    echo [ERROR] Python 3.11 or 3.12 was not found. Install Python 3.12 from https://www.python.org/downloads/
    echo         and re-run this script.
    pause
    exit /b 1
)
echo   Python: %PY_EXE%
"%PY_EXE%" --version

:: --- Blender 4.5 LTS ---
call :find_blender
if not defined BLENDER_EXE (
    if "%HAS_WINGET%"=="1" (
        echo   Installing Blender 4.5 LTS via winget...
        winget install --id BlenderFoundation.Blender.LTS.4.5 -e --source winget --accept-package-agreements --accept-source-agreements
        if errorlevel 1 (
            echo   [WARN] BlenderFoundation.Blender.LTS.4.5 not found in winget, trying BlenderFoundation.Blender...
            winget install --id BlenderFoundation.Blender -e --source winget --accept-package-agreements --accept-source-agreements
        )
        call :refresh_path
        call :find_blender
    ) else (
        echo   [WARN] Blender not found. Download Blender 4.5 LTS from https://www.blender.org/download/lts/4-5/
    )
)
if defined BLENDER_EXE (
    echo   Blender: %BLENDER_EXE%
) else (
    echo   [WARN] Blender executable still not detected in default paths.
)

:: --- FFmpeg ---
where ffmpeg >nul 2>&1
if errorlevel 1 (
    if "%HAS_WINGET%"=="1" (
        echo   Installing FFmpeg via winget...
        winget install --id Gyan.FFmpeg -e --source winget --accept-package-agreements --accept-source-agreements
        call :refresh_path
    ) else (
        echo   [WARN] FFmpeg not found. Download from https://www.gyan.dev/ffmpeg/builds/
    )
) else (
    echo   FFmpeg: OK
)

call :refresh_path
where git >nul 2>&1
if errorlevel 1 (
    if exist "C:\Program Files\Git\cmd\git.exe" set "PATH=C:\Program Files\Git\cmd;%PATH%"
)
echo.

:: ----------------------------------------------------------------------------
:: Step 3: Clone / Update Repositories into INSTALL_DIR
:: ----------------------------------------------------------------------------
echo [3/7] Downloading GitHub repositories into "%INSTALL_DIR%"...

if exist "%INSTALL_DIR%\warp\.git" (
    echo   Updating NVIDIA/warp...
    git -C "%INSTALL_DIR%\warp" pull --ff-only
) else (
    echo   Cloning NVIDIA/warp...
    git clone --depth 1 https://github.com/NVIDIA/warp.git "%INSTALL_DIR%\warp"
    if errorlevel 1 (
        echo [ERROR] Failed to clone NVIDIA/warp.
        pause
        exit /b 1
    )
)

if exist "%INSTALL_DIR%\nanolize\.git" (
    echo   Updating NVlabs/nanolize...
    git -C "%INSTALL_DIR%\nanolize" pull --ff-only
) else (
    echo   Cloning NVlabs/nanolize...
    git clone --depth 1 https://github.com/NVlabs/nanolize.git "%INSTALL_DIR%\nanolize"
    if errorlevel 1 (
        echo [ERROR] Failed to clone NVlabs/nanolize.
        pause
        exit /b 1
    )
)
echo.

:: ----------------------------------------------------------------------------
:: Step 4: Create Python Virtual Environment and Install Packages
:: ----------------------------------------------------------------------------
echo [4/7] Creating Python virtual environment and installing packages...

set "VENV_DIR=%INSTALL_DIR%\venv-warp-nanolize"
if exist "%VENV_DIR%\Scripts\python.exe" call :check_existing_venv
if not exist "%VENV_DIR%\Scripts\python.exe" (
    "%PY_EXE%" -m venv "%VENV_DIR%"
    if errorlevel 1 (
        echo [ERROR] Failed to create Python virtual environment.
        pause
        exit /b 1
    )
)

set "VENV_PY=%VENV_DIR%\Scripts\python.exe"
set "VENV_PIP=%VENV_DIR%\Scripts\pip.exe"

:: Persist default model/cache paths inside this venv via sitecustomize.py
set "SITECUSTOM=%VENV_DIR%\Lib\site-packages\sitecustomize.py"
type nul > "%SITECUSTOM%"
>> "%SITECUSTOM%" echo import os
>> "%SITECUSTOM%" echo _MODELS = r"%MODELS_DIR%"
>> "%SITECUSTOM%" echo os.environ.setdefault("MODELS_DIR", _MODELS)
>> "%SITECUSTOM%" echo os.environ.setdefault("HF_HOME", os.path.join(_MODELS, "huggingface"))
>> "%SITECUSTOM%" echo os.environ.setdefault("HUGGINGFACE_HUB_CACHE", os.path.join(_MODELS, "huggingface", "hub"))
>> "%SITECUSTOM%" echo os.environ.setdefault("TORCH_HOME", os.path.join(_MODELS, "torch"))
>> "%SITECUSTOM%" echo os.environ.setdefault("WARP_CACHE_PATH", os.path.join(_MODELS, "warp-cache"))
>> "%SITECUSTOM%" echo os.environ.setdefault("NANOLIZE_ASSETS_DIR", os.path.join(_MODELS, "nanolize-assets"))

"%VENV_PY%" -m pip install --upgrade pip setuptools wheel

:: Install NVIDIA Warp (CUDA 13 on R580+ driver, or CUDA 12 wheel on older drivers)
if %DRIVER_MAJOR% GEQ 580 (
    echo   Installing NVIDIA Warp [examples] ^(CUDA 13.4 wheel from PyPI^)...
    "%VENV_PIP%" install --upgrade "warp-lang[examples]"
    if errorlevel 1 (
        echo   [WARN] warp-lang[examples] failed; installing core warp-lang + example helpers...
        "%VENV_PIP%" install --upgrade warp-lang matplotlib pillow psutil pyglet
    )
) else (
    call :install_warp_cu12
)
if errorlevel 1 (
    echo [ERROR] Failed to install warp-lang.
    pause
    exit /b 1
)

:: Install NVlabs nanolize CLI + MCP server
echo   Installing NVlabs nanolize CLI / MCP server...
"%VENV_PIP%" install --upgrade -e "%INSTALL_DIR%\nanolize"
if errorlevel 1 (
    echo   [WARN] Editable install of nanolize had an issue; check Python/build output above.
)

:: Install common Python packages used by nano-code2video stacks (audio, 2D, ModernGL)
echo   Installing nano-code2video Python helpers ^(numpy, scipy, pillow, moderngl^)...
"%VENV_PIP%" install --upgrade numpy scipy pillow moderngl
echo.

:: ----------------------------------------------------------------------------
:: Step 5: Install nano-code2video and nano-coding Skills for AI Agents
:: ----------------------------------------------------------------------------
echo [5/7] Installing nano-code2video and nano-coding skills...

set "SKILL_C2V_SRC=%INSTALL_DIR%\nanolize\nano-code2video\skill"
set "SKILL_NANO_SRC=%INSTALL_DIR%\nanolize\nano-skill\SKILL.md"

:: Always keep a local copy inside INSTALL_DIR\skills
call :copy_skills "%INSTALL_DIR%\skills"

:: Install into standard agent skill directories on Windows
call :copy_skills "%USERPROFILE%\.claude\skills"
call :copy_skills "%USERPROFILE%\.codex\skills"
call :copy_skills "%USERPROFILE%\.cursor\skills"
call :copy_skills "%USERPROFILE%\.gemini\antigravity\skills"
call :copy_skills "%USERPROFILE%\.gemini\config\skills"
echo   Skills installed to local folder and Antigravity/Claude/Codex/Cursor user paths.

:: Wire nanolize MCP server into Antigravity global mcp_config.json
echo   Configuring Antigravity global MCP server ^(nanolize^)...
set "AGY_MCP_CFG=%USERPROFILE%\.gemini\config\mcp_config.json"
set "NANOLIZE_EXE=%VENV_DIR%\Scripts\nanolize.exe"
"%VENV_PY%" -c "import json, pathlib, sys; p=pathlib.Path(sys.argv[1]); p.parent.mkdir(parents=True, exist_ok=True); d=json.loads(p.read_text(encoding='utf-8')) if p.exists() and p.read_text(encoding='utf-8').strip() else {}; d.setdefault('mcpServers', {})['nanolize']={'command': sys.argv[2], 'args': ['serve']}; p.write_text(json.dumps(d, indent=2) + '\n', encoding='utf-8'); print('  Updated', p)" "%AGY_MCP_CFG%" "%NANOLIZE_EXE%"

:: Install nanolize Antigravity plugin if agy CLI is installed
where agy >nul 2>&1
if not errorlevel 1 (
    echo   Installing nanolize plugin in Antigravity CLI...
    agy plugin install https://github.com/NVlabs/nanolize.git
)
echo.

:: ----------------------------------------------------------------------------
:: Step 6: Configure Blender 4.5 LTS for RTX 4080 OptiX GPU Rendering
:: ----------------------------------------------------------------------------
echo [6/7] Configuring Blender Cycles for RTX 4080 ^(OptiX^)...

set "OPTIX_SCRIPT=%INSTALL_DIR%\enable_blender_optix.py"
type nul > "%OPTIX_SCRIPT%"
>> "%OPTIX_SCRIPT%" echo import bpy
>> "%OPTIX_SCRIPT%" echo prefs = bpy.context.preferences.addons["cycles"].preferences
>> "%OPTIX_SCRIPT%" echo enabled = []
>> "%OPTIX_SCRIPT%" echo for backend in ("OPTIX", "CUDA"):
>> "%OPTIX_SCRIPT%" echo     try:
>> "%OPTIX_SCRIPT%" echo         prefs.compute_device_type = backend
>> "%OPTIX_SCRIPT%" echo         if hasattr(prefs, "refresh_devices"):
>> "%OPTIX_SCRIPT%" echo             prefs.refresh_devices()
>> "%OPTIX_SCRIPT%" echo         else:
>> "%OPTIX_SCRIPT%" echo             prefs.get_devices()
>> "%OPTIX_SCRIPT%" echo         for d in prefs.devices:
>> "%OPTIX_SCRIPT%" echo             if d.type == backend:
>> "%OPTIX_SCRIPT%" echo                 d.use = True
>> "%OPTIX_SCRIPT%" echo                 enabled.append(f"{backend}: {d.name}")
>> "%OPTIX_SCRIPT%" echo             else:
>> "%OPTIX_SCRIPT%" echo                 d.use = False
>> "%OPTIX_SCRIPT%" echo         if enabled:
>> "%OPTIX_SCRIPT%" echo             break
>> "%OPTIX_SCRIPT%" echo     except Exception as exc:
>> "%OPTIX_SCRIPT%" echo         print(f"Skipping {backend}: {exc}")
>> "%OPTIX_SCRIPT%" echo bpy.ops.wm.save_userpref()
>> "%OPTIX_SCRIPT%" echo print("Blender Cycles GPU devices enabled:", enabled)

if defined BLENDER_EXE (
    "%BLENDER_EXE%" -b --python-exit-code 1 -P "%OPTIX_SCRIPT%"
) else (
    echo   [SKIP] Blender not found; run enable_blender_optix.py manually after installing Blender 4.5 LTS.
)
echo.

:: ----------------------------------------------------------------------------
:: Step 7: Create Helper Launchers & Verify NVIDIA Warp on RTX 4080
:: ----------------------------------------------------------------------------
echo [7/7] Creating helper scripts and testing NVIDIA Warp on RTX 4080...

set "WARP_TEST=%INSTALL_DIR%\test_warp_gpu.py"
type nul > "%WARP_TEST%"
>> "%WARP_TEST%" echo import os
>> "%WARP_TEST%" echo import time
>> "%WARP_TEST%" echo import numpy as np
>> "%WARP_TEST%" echo import warp as wp
>> "%WARP_TEST%" echo.
>> "%WARP_TEST%" echo wp.init()
>> "%WARP_TEST%" echo print("Warp version:", wp.__version__)
>> "%WARP_TEST%" echo print("Warp cache dir:", wp.config.kernel_cache_dir)
>> "%WARP_TEST%" echo print("Models dir:", os.environ.get("MODELS_DIR", ""))
>> "%WARP_TEST%" echo print("CUDA available:", wp.is_cuda_available())
>> "%WARP_TEST%" echo for dev in wp.get_devices():
>> "%WARP_TEST%" echo     print("  Device:", dev)
>> "%WARP_TEST%" echo.
>> "%WARP_TEST%" echo num_particles = 1_000_000
>> "%WARP_TEST%" echo dt = 0.01
>> "%WARP_TEST%" echo.
>> "%WARP_TEST%" echo @wp.kernel
>> "%WARP_TEST%" echo def gravity_step(pos: wp.array(dtype=wp.vec3), vel: wp.array(dtype=wp.vec3)):
>> "%WARP_TEST%" echo     i = wp.tid()
>> "%WARP_TEST%" echo     p = pos[i]
>> "%WARP_TEST%" echo     dist_sq = wp.length_sq(p) + 0.01
>> "%WARP_TEST%" echo     acc = -1000.0 / dist_sq * wp.normalize(p)
>> "%WARP_TEST%" echo     vel[i] = vel[i] + acc * dt
>> "%WARP_TEST%" echo     pos[i] = p + vel[i] * dt
>> "%WARP_TEST%" echo.
>> "%WARP_TEST%" echo rng = np.random.default_rng(42)
>> "%WARP_TEST%" echo positions = wp.array(rng.normal(size=(num_particles, 3)), dtype=wp.vec3)
>> "%WARP_TEST%" echo velocities = wp.array(rng.normal(size=(num_particles, 3)), dtype=wp.vec3)
>> "%WARP_TEST%" echo.
>> "%WARP_TEST%" echo t0 = time.perf_counter()
>> "%WARP_TEST%" echo for _ in range(100):
>> "%WARP_TEST%" echo     wp.launch(gravity_step, dim=num_particles, inputs=[positions, velocities])
>> "%WARP_TEST%" echo wp.synchronize()
>> "%WARP_TEST%" echo elapsed = time.perf_counter() - t0
>> "%WARP_TEST%" echo print(f"Simulated {num_particles:,} particles x 100 steps on {wp.get_device()} in {elapsed:.3f}s")

:: Create interactive shell launcher inside INSTALL_DIR
set "SHELL_BAT=%INSTALL_DIR%\open_warp_nanolize_env.bat"
type nul > "%SHELL_BAT%"
>> "%SHELL_BAT%" echo @echo off
>> "%SHELL_BAT%" echo set "MODELS_DIR=%MODELS_DIR%"
>> "%SHELL_BAT%" echo set "HF_HOME=%MODELS_DIR%\huggingface"
>> "%SHELL_BAT%" echo set "HUGGINGFACE_HUB_CACHE=%MODELS_DIR%\huggingface\hub"
>> "%SHELL_BAT%" echo set "TORCH_HOME=%MODELS_DIR%\torch"
>> "%SHELL_BAT%" echo set "WARP_CACHE_PATH=%MODELS_DIR%\warp-cache"
>> "%SHELL_BAT%" echo set "NANOLIZE_ASSETS_DIR=%MODELS_DIR%\nanolize-assets"
>> "%SHELL_BAT%" echo set "PIP_CACHE_DIR=%MODELS_DIR%\pip-cache"
>> "%SHELL_BAT%" echo call "%%~dp0venv-warp-nanolize\Scripts\activate.bat"
if defined BLENDER_EXE call :append_blender_path "%BLENDER_EXE%" "%SHELL_BAT%"
>> "%SHELL_BAT%" echo echo Environment active: NVIDIA Warp + Nanolize + Blender + FFmpeg
>> "%SHELL_BAT%" echo echo Models/cache folder: %%MODELS_DIR%%
>> "%SHELL_BAT%" echo echo Try: python test_warp_gpu.py  /  nanolize --help  /  blender --version
>> "%SHELL_BAT%" echo cd /d "%%~dp0"
>> "%SHELL_BAT%" echo cmd /k

echo   Running 1,000,000-particle Warp GPU verification...
"%VENV_PY%" "%WARP_TEST%"
if errorlevel 1 (
    echo.
    echo [WARN] Warp GPU test returned an error. If you saw a CUDA driver error,
    echo        update your NVIDIA driver to R580+ or install the +cu12 wheel from:
    echo        https://github.com/NVIDIA/warp/releases
)

echo.
echo ============================================================================
echo   SETUP COMPLETE
echo ============================================================================
echo   Setup folder   : %INSTALL_DIR%
echo   Models/caches  : %MODELS_DIR%
echo   Virtual env    : %VENV_DIR%
echo   NVIDIA Warp    : %INSTALL_DIR%\warp  (run: python test_warp_gpu.py)
echo   Nanolize repo  : %INSTALL_DIR%\nanolize  (CLI: nanolize --help)
echo   Agent skills   : nano-code2video ^& nano-coding installed to:
echo                    - %INSTALL_DIR%\skills
echo                    - %USERPROFILE%\.gemini\config\skills ^(Antigravity^)
echo                    - %USERPROFILE%\.claude\skills / .codex / .cursor
echo   Antigravity MCP: %USERPROFILE%\.gemini\config\mcp_config.json ^(nanolize^)
echo   Open shell     : Double-click %SHELL_BAT%
echo ============================================================================
pause
exit /b 0

:: ============================================================================
:: Helper Subroutines
:: ============================================================================

:check_existing_venv
"%VENV_DIR%\Scripts\python.exe" -c "import sys; raise SystemExit(0 if sys.version_info[:2] in ((3,11),(3,12)) else 1)" >nul 2>&1
if errorlevel 1 (
    echo   [NOTE] Existing venv uses an incompatible Python version; recreating with Python 3.12...
    rmdir /s /q "%VENV_DIR%"
)
exit /b 0

:install_warp_cu12
echo   Querying latest NVIDIA Warp +cu12 Windows wheel from GitHub Releases...
set "CU12_URL="
for /f "usebackq delims=" %%U in (`powershell -NoProfile -Command "$r=Invoke-RestMethod 'https://api.github.com/repos/NVIDIA/warp/releases/latest'; foreach($a in $r.assets){ if($a.name -like '*+cu12-py3-none-win_amd64.whl'){ $a.browser_download_url; break } }"`) do set "CU12_URL=%%U"
if defined CU12_URL (
    echo   Installing CUDA 12 wheel: !CU12_URL!
    "%VENV_PIP%" install --upgrade "warp-lang[examples] @ !CU12_URL!"
    if not errorlevel 1 exit /b 0
    echo   [WARN] warp-lang[examples] extra failed ^(likely usd-core^); installing core CUDA 12 wheel + helpers...
    "%VENV_PIP%" install --upgrade "!CU12_URL!" matplotlib pillow psutil pyglet
    exit /b !errorlevel!
)
echo   [WARN] Could not resolve +cu12 wheel URL from GitHub API; installing default PyPI wheel...
"%VENV_PIP%" install --upgrade "warp-lang[examples]"
if not errorlevel 1 exit /b 0
"%VENV_PIP%" install --upgrade warp-lang matplotlib pillow psutil pyglet
exit /b %errorlevel%

:append_blender_path
>> "%~2" echo set "PATH=%~dp1;%%PATH%%"
exit /b 0

:copy_skills
set "DEST_ROOT=%~1"
if not exist "%DEST_ROOT%\nano-code2video" mkdir "%DEST_ROOT%\nano-code2video"
if not exist "%DEST_ROOT%\nano-coding" mkdir "%DEST_ROOT%\nano-coding"
xcopy /E /I /Y /Q "%SKILL_C2V_SRC%\*" "%DEST_ROOT%\nano-code2video\" >nul
copy /Y "%SKILL_NANO_SRC%" "%DEST_ROOT%\nano-coding\SKILL.md" >nul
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

:find_blender
set "BLENDER_EXE="
if exist "C:\Program Files\Blender Foundation\Blender 4.5\blender.exe" (
    set "BLENDER_EXE=C:\Program Files\Blender Foundation\Blender 4.5\blender.exe"
    exit /b 0
)
for /f "usebackq delims=" %%B in (`where blender 2^>nul`) do if not defined BLENDER_EXE set "BLENDER_EXE=%%B"
if defined BLENDER_EXE exit /b 0
for /d %%D in ("C:\Program Files\Blender Foundation\Blender*") do (
    if exist "%%~D\blender.exe" set "BLENDER_EXE=%%~D\blender.exe"
)
exit /b 0

:refresh_path
for /f "usebackq delims=" %%P in (`powershell -NoProfile -Command "[Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')"`) do set "PATH=%%P"
exit /b 0
