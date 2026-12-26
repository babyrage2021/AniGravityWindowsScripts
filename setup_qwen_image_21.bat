@echo off
setlocal EnableExtensions EnableDelayedExpansion

title Qwen-Image-2.1 Turbo (GGUF / FP8) + ComfyUI Setup (Windows RTX 4080)

echo ============================================================================
echo   Qwen-Image-2.1 Turbo (GGUF / FP8) + ComfyUI Setup (Windows RTX 4080)
echo ============================================================================
echo.
echo Repo   : https://huggingface.co/abenzerps/Qwen-Image-2.1-Turbo-Quantized
echo          ^(redirected from Qwen-Image-2.1-Uncensored-GGUF^)
echo Features: 8-step Turbo, native RGBA transparency, text-to-image + editing,
echo           CPU/RAM text-encoder offload + RTX 4080 GPU diffusion.
echo.
echo Setup folder  : G:\AI Stuff\ComfyUI
echo Models folder : G:\AI Stuff\Models 2\comfyui
echo.

set "BASE_DIR=G:\AI Stuff"
if not "%~1"=="" set "BASE_DIR=%~1"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"

set "MODELS_DIR=%BASE_DIR%\Models 2"
if not "%~2"=="" set "MODELS_DIR=%~2"
if "%MODELS_DIR:~-1%"=="\" set "MODELS_DIR=%MODELS_DIR:~0,-1%"

set "COMFY_DIR=%BASE_DIR%\ComfyUI"
if not "%~3"=="" set "COMFY_DIR=%~3"
if "%COMFY_DIR:~-1%"=="\" set "COMFY_DIR=%COMFY_DIR:~0,-1%"

set "COMFY_MODELS=%MODELS_DIR%\comfyui"

echo Base folder    : %BASE_DIR%
echo ComfyUI folder : %COMFY_DIR%
echo Models folder  : %COMFY_MODELS%
echo (Tip: pass custom ComfyUI path as 3rd arg if you already have one installed.)
echo.

for %%D in ("%BASE_DIR%") do set "TARGET_DRIVE=%%~dD"
if not exist "%TARGET_DRIVE%\" (
    echo [ERROR] Drive %TARGET_DRIVE% was not found. Connect %TARGET_DRIVE% or pass a custom path.
    pause
    exit /b 1
)

for %%F in (
    "%BASE_DIR%"
    "%MODELS_DIR%"
    "%COMFY_MODELS%"
    "%COMFY_MODELS%\diffusion_models"
    "%COMFY_MODELS%\text_encoders"
    "%COMFY_MODELS%\vae"
    "%COMFY_MODELS%\checkpoints"
    "%COMFY_MODELS%\loras"
    "%MODELS_DIR%\huggingface"
    "%MODELS_DIR%\huggingface\hub"
    "%MODELS_DIR%\pip-cache"
) do (
    if not exist "%%~F" mkdir "%%~F"
    if not exist "%%~F" (
        echo [ERROR] Could not create directory: %%~F
        pause
        exit /b 1
    )
)

set "HF_HOME=%MODELS_DIR%\huggingface"
set "HUGGINGFACE_HUB_CACHE=%MODELS_DIR%\huggingface\hub"
set "PIP_CACHE_DIR=%MODELS_DIR%\pip-cache"

:: ----------------------------------------------------------------------------
:: Step 1: Prerequisites (Git, Python 3.12 in default locations)
:: ----------------------------------------------------------------------------
echo [1/6] Checking prerequisites ^(Git, Python 3.11/3.12^)...

set "HAS_WINGET=1"
where winget >nul 2>&1
if errorlevel 1 set "HAS_WINGET=0"

where git >nul 2>&1
if errorlevel 1 (
    if "%HAS_WINGET%"=="1" (
        echo   Installing Git via winget...
        winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements
        call :refresh_path
    ) else (
        echo [ERROR] Git is required. Install from https://git-scm.com/download/win
        pause
        exit /b 1
    )
) else (
    echo   Git: OK
)
if exist "C:\Program Files\Git\cmd\git.exe" set "PATH=C:\Program Files\Git\cmd;%PATH%"

call :find_python
if not defined PY_EXE (
    if "%HAS_WINGET%"=="1" (
        echo   Installing Python 3.12 via winget...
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
echo.

:: ----------------------------------------------------------------------------
:: Step 2: Install or Update ComfyUI + ComfyUI-GGUF Custom Node
:: ----------------------------------------------------------------------------
echo [2/6] Setting up ComfyUI and ComfyUI-GGUF...

if exist "%COMFY_DIR%\.git" (
    echo   Updating existing ComfyUI at "%COMFY_DIR%"...
    git -C "%COMFY_DIR%" pull --ff-only
) else (
    if exist "%COMFY_DIR%\main.py" (
        echo   Found existing ComfyUI installation at "%COMFY_DIR%".
    ) else (
        echo   Cloning ComfyUI into "%COMFY_DIR%"...
        git clone --depth 1 https://github.com/Comfy-Org/ComfyUI.git "%COMFY_DIR%"
        if errorlevel 1 (
            echo [ERROR] Failed to clone ComfyUI.
            pause
            exit /b 1
        )
    )
)

set "COMFY_VENV=%COMFY_DIR%\venv"
set "COMFY_PY=%COMFY_VENV%\Scripts\python.exe"
set "COMFY_PIP=%COMFY_VENV%\Scripts\pip.exe"

:: Detect ComfyUI portable embedded Python if user pointed to portable ComfyUI
if exist "%COMFY_DIR%\..\python_embeded\python.exe" (
    set "COMFY_PY=%COMFY_DIR%\..\python_embeded\python.exe"
    set "COMFY_PIP=%COMFY_DIR%\..\python_embeded\Scripts\pip.exe"
    echo   Using ComfyUI portable Python: !COMFY_PY!
) else (
    if exist "%COMFY_PY%" call :check_venv_py "%COMFY_VENV%"
    if not exist "%COMFY_PY%" (
        echo   Creating Python 3.12 venv for ComfyUI...
        "%PY_EXE%" -m venv "%COMFY_VENV%"
        if errorlevel 1 (
            echo [ERROR] Failed to create ComfyUI venv.
            pause
            exit /b 1
        )
    )
    echo   Installing PyTorch CUDA 12.4 + ComfyUI requirements...
    call :install_comfy_deps
)

"%COMFY_PY%" -m pip install --upgrade huggingface_hub hf_transfer

:: Install ComfyUI-GGUF custom node (for .gguf diffusion models)
set "GGUF_NODE=%COMFY_DIR%\custom_nodes\ComfyUI-GGUF"
if exist "%GGUF_NODE%\.git" (
    echo   Updating ComfyUI-GGUF...
    git -C "%GGUF_NODE%" pull --ff-only
) else (
    echo   Cloning leejet/ComfyUI-GGUF...
    git clone --depth 1 https://github.com/leejet/ComfyUI-GGUF.git "%GGUF_NODE%"
)
if exist "%GGUF_NODE%\requirements.txt" (
    "%COMFY_PY%" -m pip install --upgrade -r "%GGUF_NODE%\requirements.txt"
)
echo.

:: ----------------------------------------------------------------------------
:: Step 3: Wire ComfyUI extra_model_paths.yaml -> G:\AI Stuff\Models 2\comfyui
:: ----------------------------------------------------------------------------
echo [3/6] Wiring ComfyUI model paths to "%COMFY_MODELS%"...

set "EXTRA_YAML=%COMFY_DIR%\extra_model_paths.yaml"
"%COMFY_PY%" -c "import pathlib, sys; p=pathlib.Path(sys.argv[1]); base=sys.argv[2]; block='\nmodels_2_comfyui:\n    base_path: ' + base + '\n    diffusion_models: diffusion_models\n    unet: diffusion_models\n    text_encoders: text_encoders\n    clip: text_encoders\n    vae: vae\n    checkpoints: checkpoints\n    loras: loras\n'; txt=p.read_text(encoding='utf-8') if p.exists() else ''; p.write_text((txt.rstrip() + '\n' + block) if 'models_2_comfyui:' not in txt else txt, encoding='utf-8'); print('  Configured', p)" "%EXTRA_YAML%" "%COMFY_MODELS%"
echo.

:: ----------------------------------------------------------------------------
:: Step 4: Choose Quantization & Download Qwen-Image-2.1 Turbo Files to Models 2
:: ----------------------------------------------------------------------------
echo [4/6] Choose which Qwen-Image-2.1 Turbo diffusion model to download ^(RTX 4080 16GB^):
echo.
echo   [1] Q8_0 GGUF         ^(7.69 GB - highest GGUF quality, fits RTX 4080 16GB^) [DEFAULT]
echo   [2] Q6_K GGUF         ^(6.29 GB - great balance for 2K resolution^)
echo   [3] Q4_K_M GGUF       ^(4.42 GB - smallest/fastest GGUF, max VRAM headroom^)
echo   [4] FP8 Safetensors   ^(7.13 GB - native Ada FP8 Tensor Cores, no GGUF node needed^)
echo   [5] INT8 ConvRot      ^(7.26 GB - recommended ComfyUI Safetensors^)
echo   [6] Skip model downloads ^(ComfyUI + GGUF node setup only^)
echo.
set "QUANT_CHOICE=1"
if /i "%~4"=="--auto" goto :select_quant
set /p "QUANT_CHOICE=Select option [1-6] (press Enter for 1): "
if "%QUANT_CHOICE%"=="" set "QUANT_CHOICE=1"

:select_quant
set "DIFF_FILE="
if "%QUANT_CHOICE%"=="1" set "DIFF_FILE=qwen-image-2.1-turbo-Q8_0.gguf"
if "%QUANT_CHOICE%"=="2" set "DIFF_FILE=qwen-image-2.1-turbo-Q6_K.gguf"
if "%QUANT_CHOICE%"=="3" set "DIFF_FILE=qwen-image-2.1-turbo-Q4_K_M.gguf"
if "%QUANT_CHOICE%"=="4" set "DIFF_FILE=qwen-image-2.1-turbo-fp8.safetensors"
if "%QUANT_CHOICE%"=="5" set "DIFF_FILE=qwen-image-2.1-turbo-int8_convrot.safetensors"

if defined DIFF_FILE (
    call :download_qwen_models
) else (
    echo   Skipping model downloads.
)
echo.

:: ----------------------------------------------------------------------------
:: Step 5: Download Official ComfyUI 8-Step Turbo Workflow Template
:: ----------------------------------------------------------------------------
echo [5/6] Downloading official ComfyUI Qwen-Image-2.1 Turbo workflow JSON...

set "WF_DIR=%COMFY_DIR%\user\default\workflows"
if not exist "%WF_DIR%" mkdir "%WF_DIR%"
set "WF_FILE=%WF_DIR%\qwen_image_2_1_turbo_t2i.json"
powershell -NoProfile -Command "try { Invoke-WebRequest 'https://raw.githubusercontent.com/Comfy-Org/workflow_templates/main/templates/image_qwen_image_2_1_turbo_t2i.json' -OutFile '%WF_FILE%'; Write-Host '  Saved workflow:' '%WF_FILE%' } catch { Write-Host '  [NOTE] Could not fetch workflow JSON; open Qwen Image 2.1 Turbo from ComfyUI Template Library.' }"
echo.

:: ----------------------------------------------------------------------------
:: Step 6: Create RTX 4080 ComfyUI Launcher (CPU Text Encoder Offload)
:: ----------------------------------------------------------------------------
echo [6/6] Creating RTX 4080 ComfyUI launcher ^(%BASE_DIR%\launch_comfyui_qwen21.bat^)...

set "LAUNCH_BAT=%BASE_DIR%\launch_comfyui_qwen21.bat"
type nul > "%LAUNCH_BAT%"
>> "%LAUNCH_BAT%" echo @echo off
>> "%LAUNCH_BAT%" echo title ComfyUI - Qwen-Image-2.1 Turbo (RTX 4080)
>> "%LAUNCH_BAT%" echo set "HF_HOME=%MODELS_DIR%\huggingface"
>> "%LAUNCH_BAT%" echo set "HUGGINGFACE_HUB_CACHE=%MODELS_DIR%\huggingface\hub"
>> "%LAUNCH_BAT%" echo echo Starting ComfyUI with Qwen-Image-2.1 Turbo models from:
>> "%LAUNCH_BAT%" echo echo   %COMFY_MODELS%
>> "%LAUNCH_BAT%" echo echo.
>> "%LAUNCH_BAT%" echo echo Tip: In ComfyUI, open Workflows: qwen_image_2_1_turbo_t2i.json
>> "%LAUNCH_BAT%" echo echo      - For GGUF: swap Load Diffusion Model to Unet Loader (GGUF)
>> "%LAUNCH_BAT%" echo echo      - For CPU text-encoder offload: set Load CLIP device = cpu
>> "%LAUNCH_BAT%" echo echo      - Keep 8-step Turbo ManualSigmas and CFG = 1.0
>> "%LAUNCH_BAT%" echo echo      - Browser URL: http://127.0.0.1:8188
>> "%LAUNCH_BAT%" echo echo.
>> "%LAUNCH_BAT%" echo cd /d "%COMFY_DIR%"
>> "%LAUNCH_BAT%" echo "%COMFY_PY%" main.py --auto-launch --lowvram %%*
>> "%LAUNCH_BAT%" echo pause

echo.
echo ============================================================================
echo   QWEN-IMAGE-2.1 TURBO SETUP COMPLETE
echo ============================================================================
echo   ComfyUI folder : %COMFY_DIR%
echo   Models folder  : %COMFY_MODELS%
echo   Workflow JSON  : %WF_FILE%
echo   Launcher       : Double-click %LAUNCH_BAT%
echo.
echo   Quick ComfyUI settings for RTX 4080 ^(16GB VRAM^):
echo     1. Open qwen_image_2_1_turbo_t2i.json in ComfyUI
echo     2. Diffusion model : select your downloaded Qwen-Image-2.1 Turbo file
echo        ^(use "Unet Loader (GGUF)" node for .gguf, or "Load Diffusion Model" for FP8/INT8^)
echo     3. Load CLIP       : qwen3vl_8b_int8_convrot.safetensors ^(type: qwen_image, device: cpu^)
echo     4. Load VAE        : qwen_image_2.1_vae_bf16.safetensors
echo     5. Keep exact 8-step Turbo ManualSigmas + Euler + CFG 1.0
echo ============================================================================
pause
exit /b 0

:: ============================================================================
:: Helper Subroutines
:: ============================================================================

:install_comfy_deps
"%COMFY_PY%" -m pip install --upgrade pip setuptools wheel
"%COMFY_PY%" -c "import torch; raise SystemExit(0 if torch.cuda.is_available() else 1)" >nul 2>&1
if errorlevel 1 (
    "%COMFY_PIP%" install --upgrade torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu124
)
"%COMFY_PIP%" install --upgrade -r "%COMFY_DIR%\requirements.txt"
exit /b 0

:download_qwen_models
echo   Downloading 3 files into "%COMFY_MODELS%" ^(with auto-resume^):
echo     - Diffusion    : %DIFF_FILE%
echo     - Text Encoder : text_encoders/qwen3vl_8b_int8_convrot.safetensors ^(9.35 GB^)
echo     - VAE          : vae/qwen_image_2.1_vae_bf16.safetensors ^(0.68 GB^)
echo.
set "DL_SCRIPT=%BASE_DIR%\download_qwen_image_21.py"
type nul > "%DL_SCRIPT%"
>> "%DL_SCRIPT%" echo import os, pathlib, sys
>> "%DL_SCRIPT%" echo os.environ.setdefault("HF_HUB_ENABLE_HF_TRANSFER", "1")
>> "%DL_SCRIPT%" echo from huggingface_hub import hf_hub_download
>> "%DL_SCRIPT%" echo repo_id = "abenzerps/Qwen-Image-2.1-Turbo-Quantized"
>> "%DL_SCRIPT%" echo models_root = pathlib.Path(sys.argv[1])
>> "%DL_SCRIPT%" echo diff_file = sys.argv[2]
>> "%DL_SCRIPT%" echo targets = [
>> "%DL_SCRIPT%" echo     (diff_file, models_root / "diffusion_models"),
>> "%DL_SCRIPT%" echo     ("text_encoders/qwen3vl_8b_int8_convrot.safetensors", models_root),
>> "%DL_SCRIPT%" echo     ("vae/qwen_image_2.1_vae_bf16.safetensors", models_root),
>> "%DL_SCRIPT%" echo ]
>> "%DL_SCRIPT%" echo for filename, dest in targets:
>> "%DL_SCRIPT%" echo     dest.mkdir(parents=True, exist_ok=True)
>> "%DL_SCRIPT%" echo     print(f"Downloading {filename} to {dest}")
>> "%DL_SCRIPT%" echo     out = hf_hub_download(repo_id=repo_id, filename=filename, local_dir=str(dest))
>> "%DL_SCRIPT%" echo     print(f"  Saved: {out}")

"%COMFY_PY%" "%DL_SCRIPT%" "%COMFY_MODELS%" "%DIFF_FILE%"
if errorlevel 1 (
    echo   [WARN] Download interrupted or failed. Re-run this script to resume automatically.
)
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
