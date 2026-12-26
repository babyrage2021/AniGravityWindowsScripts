@echo off
setlocal EnableExtensions EnableDelayedExpansion

title 3D Extras Setup - Shader Skills, Hunyuan3D-2, BlenderGIS, LichtFeld Studio

echo ============================================================================
echo   3D Extras Setup (Windows RTX 4080 16GB VRAM)
echo ============================================================================
echo.
echo Installs and configures the 4 recommended 3D additions:
echo   1. gokayfem/shader-skills       ^(GLSL/Shadertoy agent skill -> Antigravity^)
echo   2. domlysz/BlenderGIS           ^(Auto-installed ^& enabled in Blender 4.5 LTS^)
echo   3. Tencent-Hunyuan/Hunyuan3D-2  ^(Local Photo-to-3D, models in Models 2^)
echo   4. MrNeRF/LichtFeld-Studio      ^(3D Gaussian Splatting repo + build/portal notes^)
echo.
echo Setup folder  : G:\AI Stuff\3DExtras
echo Models folder : G:\AI Stuff\Models 2
echo.

set "BASE_DIR=G:\AI Stuff"
if not "%~1"=="" set "BASE_DIR=%~1"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"

set "MODELS_DIR=%BASE_DIR%\Models 2"
if not "%~2"=="" set "MODELS_DIR=%~2"
if "%MODELS_DIR:~-1%"=="\" set "MODELS_DIR=%MODELS_DIR:~0,-1%"

set "EXTRAS_DIR=%BASE_DIR%\3DExtras"
set "STUDIO_SKILLS=%BASE_DIR%\GameDevStudio\skills"

for %%D in ("%BASE_DIR%") do set "TARGET_DRIVE=%%~dD"
if not exist "%TARGET_DRIVE%\" (
    echo [ERROR] Drive %TARGET_DRIVE% was not found. Connect %TARGET_DRIVE% or pass a custom path.
    pause
    exit /b 1
)

for %%F in (
    "%BASE_DIR%"
    "%EXTRAS_DIR%"
    "%STUDIO_SKILLS%"
    "%MODELS_DIR%"
    "%MODELS_DIR%\huggingface"
    "%MODELS_DIR%\huggingface\hub"
    "%MODELS_DIR%\torch"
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
set "TORCH_HOME=%MODELS_DIR%\torch"
set "PIP_CACHE_DIR=%MODELS_DIR%\pip-cache"

:: ----------------------------------------------------------------------------
:: Step 1: Check Git, Python 3.11/3.12, and Blender 4.5 LTS
:: ----------------------------------------------------------------------------
echo [1/5] Checking Git, Python 3.11/3.12, and Blender 4.5 LTS...

set "HAS_WINGET=1"
where winget >nul 2>&1
if errorlevel 1 set "HAS_WINGET=0"

where git >nul 2>&1
if errorlevel 1 (
    if exist "C:\Program Files\Git\cmd\git.exe" (
        set "PATH=C:\Program Files\Git\cmd;%PATH%"
    ) else (
        if "%HAS_WINGET%"=="1" (
            winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements
            call :refresh_path
            if exist "C:\Program Files\Git\cmd\git.exe" set "PATH=C:\Program Files\Git\cmd;%PATH%"
        )
    )
)
where git >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Git is required. Install from https://git-scm.com/download/win
    pause
    exit /b 1
)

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
    echo [ERROR] Python 3.11 or 3.12 is required. Install Python 3.12 and re-run.
    pause
    exit /b 1
)

call :find_blender
echo   Git     : OK
echo   Python  : %PY_EXE%
if defined BLENDER_EXE (
    echo   Blender : %BLENDER_EXE%
) else (
    echo   Blender : Not found ^(BlenderGIS will still be copied to Blender 4.5 addons folder^)
)
echo.

:: ----------------------------------------------------------------------------
:: Step 2: Install gokayfem/shader-skills (Antigravity + Claude/Codex/Cursor)
:: ----------------------------------------------------------------------------
echo [2/5] Installing gokayfem/shader-skills...

set "SHADER_REPO=%STUDIO_SKILLS%\shader-skills"
call :clone_or_pull "https://github.com/gokayfem/shader-skills.git" "%SHADER_REPO%"

set "SHADER_SYNC=%EXTRAS_DIR%\sync_shader_skills.py"
type nul > "%SHADER_SYNC%"
>> "%SHADER_SYNC%" echo import pathlib, shutil, sys
>> "%SHADER_SYNC%" echo repo = pathlib.Path(sys.argv[1])
>> "%SHADER_SYNC%" echo targets = [pathlib.Path(p) for p in sys.argv[2:]]
>> "%SHADER_SYNC%" echo skills = sorted({f.parent for f in repo.rglob("SKILL.md")})
>> "%SHADER_SYNC%" echo print(f"  Found {len(skills)} shader skill(s): {[s.name for s in skills]}")
>> "%SHADER_SYNC%" echo for t in targets:
>> "%SHADER_SYNC%" echo     t.mkdir(parents=True, exist_ok=True)
>> "%SHADER_SYNC%" echo     for sd in skills:
>> "%SHADER_SYNC%" echo         shutil.copytree(sd, t / sd.name, dirs_exist_ok=True)
>> "%SHADER_SYNC%" echo print("  Installed shader skills to Antigravity/Claude/Codex/Cursor.")

"%PY_EXE%" "%SHADER_SYNC%" "%SHADER_REPO%" "%USERPROFILE%\.gemini\config\skills" "%USERPROFILE%\.gemini\antigravity\skills" "%USERPROFILE%\.claude\skills" "%USERPROFILE%\.codex\skills" "%USERPROFILE%\.cursor\skills"
echo.

:: ----------------------------------------------------------------------------
:: Step 3: Install & Enable domlysz/BlenderGIS in Blender 4.5 LTS
:: ----------------------------------------------------------------------------
echo [3/5] Installing domlysz/BlenderGIS into Blender 4.5 LTS...

set "BGIS_REPO=%EXTRAS_DIR%\BlenderGIS"
call :clone_or_pull "https://github.com/domlysz/BlenderGIS.git" "%BGIS_REPO%"

set "BLENDER_ADDONS=%APPDATA%\Blender Foundation\Blender\4.5\scripts\addons"
if not exist "%BLENDER_ADDONS%" mkdir "%BLENDER_ADDONS%"
if exist "%BGIS_REPO%\__init__.py" (
    echo   Copying BlenderGIS to "%BLENDER_ADDONS%\BlenderGIS"...
    xcopy /E /I /Y /Q "%BGIS_REPO%\*" "%BLENDER_ADDONS%\BlenderGIS\" >nul
    if exist "%BLENDER_ADDONS%\BlenderGIS\.git" rmdir /s /q "%BLENDER_ADDONS%\BlenderGIS\.git"
)

if defined BLENDER_EXE call :enable_blendergis
echo.

:: ----------------------------------------------------------------------------
:: Step 4: Set Up Tencent-Hunyuan/Hunyuan3D-2 (RTX 4080 16GB Low-VRAM Mode)
:: ----------------------------------------------------------------------------
echo [4/5] Setting up Tencent-Hunyuan/Hunyuan3D-2 ^(Photo-to-3D^)...

set "H3D_DIR=%EXTRAS_DIR%\Hunyuan3D-2"
set "H3D_VENV=%EXTRAS_DIR%\venv-hunyuan3d"
call :clone_or_pull "https://github.com/Tencent-Hunyuan/Hunyuan3D-2.git" "%H3D_DIR%"

if exist "%H3D_VENV%\Scripts\python.exe" call :check_venv_py "%H3D_VENV%"
if not exist "%H3D_VENV%\Scripts\python.exe" (
    echo   Creating Python 3.12 venv for Hunyuan3D-2...
    "%PY_EXE%" -m venv "%H3D_VENV%"
)

:: Route all Hunyuan3D-2 HuggingFace & PyTorch model weights to G:\AI Stuff\Models 2
set "H3D_SC=%H3D_VENV%\Lib\site-packages\sitecustomize.py"
type nul > "%H3D_SC%"
>> "%H3D_SC%" echo import os
>> "%H3D_SC%" echo _MODELS = r"%MODELS_DIR%"
>> "%H3D_SC%" echo os.environ.setdefault("MODELS_DIR", _MODELS)
>> "%H3D_SC%" echo os.environ.setdefault("HF_HOME", os.path.join(_MODELS, "huggingface"))
>> "%H3D_SC%" echo os.environ.setdefault("HUGGINGFACE_HUB_CACHE", os.path.join(_MODELS, "huggingface", "hub"))
>> "%H3D_SC%" echo os.environ.setdefault("TORCH_HOME", os.path.join(_MODELS, "torch"))

echo   Installing PyTorch CUDA 12.4 + Hunyuan3D-2 requirements...
"%H3D_VENV%\Scripts\python.exe" -m pip install --upgrade pip setuptools wheel
"%H3D_VENV%\Scripts\pip.exe" install --upgrade torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu124
if exist "%H3D_DIR%\requirements.txt" (
    "%H3D_VENV%\Scripts\pip.exe" install --upgrade -r "%H3D_DIR%\requirements.txt"
)
if exist "%H3D_DIR%\setup.py" (
    "%H3D_VENV%\Scripts\pip.exe" install --no-deps -e "%H3D_DIR%"
)

:: Attempt optional C++ texture extension builds (requires Visual Studio C++ Build Tools + CUDA Toolkit)
call :try_build_h3d_texgen

:: Create Hunyuan3D-2 Gradio launcher tuned for RTX 4080 16GB (--low_vram_mode)
set "H3D_BAT=%EXTRAS_DIR%\launch_hunyuan3d.bat"
type nul > "%H3D_BAT%"
>> "%H3D_BAT%" echo @echo off
>> "%H3D_BAT%" echo title Hunyuan3D-2 Photo-to-3D (RTX 4080 16GB Low-VRAM Mode)
>> "%H3D_BAT%" echo set "HF_HOME=%MODELS_DIR%\huggingface"
>> "%H3D_BAT%" echo set "HUGGINGFACE_HUB_CACHE=%MODELS_DIR%\huggingface\hub"
>> "%H3D_BAT%" echo set "TORCH_HOME=%MODELS_DIR%\torch"
>> "%H3D_BAT%" echo call "%H3D_VENV%\Scripts\activate.bat"
>> "%H3D_BAT%" echo cd /d "%H3D_DIR%"
>> "%H3D_BAT%" echo echo First run downloads ~14 GB of Hunyuan3D-2 weights into: %MODELS_DIR%\huggingface
>> "%H3D_BAT%" echo python gradio_app.py --low_vram_mode %%*
>> "%H3D_BAT%" echo pause
echo   Created launcher: %H3D_BAT%
echo.

:: ----------------------------------------------------------------------------
:: Step 5: Clone MrNeRF/LichtFeld-Studio (3D Gaussian Splatting Editor)
:: ----------------------------------------------------------------------------
echo [5/5] Downloading MrNeRF/LichtFeld-Studio ^(3D Gaussian Splatting^)...

set "LF_DIR=%EXTRAS_DIR%\LichtFeld-Studio"
call :clone_or_pull "https://github.com/MrNeRF/LichtFeld-Studio.git" "%LF_DIR%"
echo   [NOTE] LichtFeld-Studio source is GPLv3 ^(build with CMake + MSVC + CUDA Toolkit:
echo          cmake --preset windows-release^). Ready-to-run Windows binaries are
echo          hosted on https://lichtfeld.io ^(not on GitHub Releases^).

echo.
echo ============================================================================
echo   3D EXTRAS SETUP COMPLETE
echo ============================================================================
echo   1. Shader Skills    : Installed to %USERPROFILE%\.gemini\config\skills ^(Antigravity^)
echo   2. BlenderGIS       : Installed to %BLENDER_ADDONS%\BlenderGIS
echo   3. Hunyuan3D-2      : Double-click %H3D_BAT%
echo                         ^(models download automatically into %MODELS_DIR%\huggingface^)
echo   4. LichtFeld-Studio : Cloned to %LF_DIR% ^(prebuilt Windows app: https://lichtfeld.io^)
echo ============================================================================
pause
exit /b 0

:: ============================================================================
:: Helper Subroutines
:: ============================================================================

:enable_blendergis
set "ENABLE_BGIS=%EXTRAS_DIR%\enable_blendergis.py"
type nul > "%ENABLE_BGIS%"
>> "%ENABLE_BGIS%" echo import bpy
>> "%ENABLE_BGIS%" echo try:
>> "%ENABLE_BGIS%" echo     bpy.ops.preferences.addon_enable(module="BlenderGIS")
>> "%ENABLE_BGIS%" echo     bpy.ops.wm.save_userpref()
>> "%ENABLE_BGIS%" echo     print("  Enabled BlenderGIS in Blender 4.5 preferences.")
>> "%ENABLE_BGIS%" echo except Exception as exc:
>> "%ENABLE_BGIS%" echo     print("  [NOTE] Enable BlenderGIS manually in Edit / Preferences / Add-ons:", exc)
"%BLENDER_EXE%" -b -P "%ENABLE_BGIS%"
exit /b 0

:try_build_h3d_texgen
if exist "%H3D_DIR%\hy3dgen\texgen\custom_rasterizer\setup.py" (
    echo   Attempting to build Hunyuan3D-2 custom_rasterizer ^(needs VS C++ Build Tools + CUDA^)...
    pushd "%H3D_DIR%\hy3dgen\texgen\custom_rasterizer"
    "%H3D_VENV%\Scripts\pip.exe" install --no-build-isolation . >nul 2>&1
    if errorlevel 1 (
        echo   [NOTE] custom_rasterizer build skipped ^(install Visual Studio C++ Build Tools + CUDA Toolkit to enable texture painting; shape generation still works^).
    ) else (
        echo   custom_rasterizer: Built OK
    )
    popd
)
if exist "%H3D_DIR%\hy3dgen\texgen\differentiable_renderer\setup.py" (
    pushd "%H3D_DIR%\hy3dgen\texgen\differentiable_renderer"
    "%H3D_VENV%\Scripts\pip.exe" install --no-build-isolation . >nul 2>&1
    if errorlevel 1 (
        echo   [NOTE] differentiable_renderer build skipped ^(optional for texture painting^).
    ) else (
        echo   differentiable_renderer: Built OK
    )
    popd
)
exit /b 0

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
