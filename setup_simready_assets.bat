@echo off
setlocal EnableExtensions EnableDelayedExpansion

title NVIDIA SimReady Assets Skill + Full Dataset Setup (Windows)

echo ============================================================================
echo   NVIDIA SimReady Assets Skill + Full Dataset Setup (3,285 CC BY 4.0 USDs)
echo ============================================================================
echo.
echo This script installs:
echo   1. The simready-assets Agent Skill ^(Antigravity/Claude/Codex/Cursor^)
echo   2. Search, fetch, inspect ^& Blender USD-to-GLB/FBX converter CLI
echo   3. Local catalog index + FULL NVIDIA SimReady Assets download ^(~506 GB^)
echo      ^(supports automatic resume if stopped or interrupted^)
echo.
echo Full dataset downloads into : G:\AI Stuff\Models 2\simready-assets
echo Helper scripts live in      : G:\AI Stuff\SimReady
echo ^(Tip: pass --index-only as 3rd arg to skip the 506 GB full download.^)
echo.

set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"

set "BASE_DIR=G:\AI Stuff"
if not "%~1"=="" set "BASE_DIR=%~1"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"

set "MODELS_DIR=%BASE_DIR%\Models 2"
if not "%~2"=="" set "MODELS_DIR=%~2"
if "%MODELS_DIR:~-1%"=="\" set "MODELS_DIR=%MODELS_DIR:~0,-1%"

set "SIMREADY_HOME=%BASE_DIR%\SimReady"
set "SIMREADY_ASSETS_DIR=%MODELS_DIR%\simready-assets"
set "SKILL_SRC=%SCRIPT_DIR%\skills\simready-assets"

if not exist "%SKILL_SRC%\SKILL.md" (
    echo [ERROR] Expected skill folder at: %SKILL_SRC%
    echo         Run this script from inside the AniGravityWindowsScripts repo folder.
    pause
    exit /b 1
)

for %%D in ("%BASE_DIR%") do set "TARGET_DRIVE=%%~dD"
if not exist "%TARGET_DRIVE%\" (
    echo [ERROR] Drive %TARGET_DRIVE% was not found. Connect %TARGET_DRIVE% or pass a custom path.
    pause
    exit /b 1
)

for %%F in (
    "%BASE_DIR%"
    "%SIMREADY_HOME%"
    "%MODELS_DIR%"
    "%SIMREADY_ASSETS_DIR%"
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
set "HF_HUB_ENABLE_HF_TRANSFER=1"
setx SIMREADY_ASSETS_DIR "%SIMREADY_ASSETS_DIR%" >nul

:: ----------------------------------------------------------------------------
:: Step 1: Select Python 3.11/3.12 & Venv (reuse venv-warp-nanolize if present)
:: ----------------------------------------------------------------------------
echo [1/5] Preparing Python environment...

set "USE_VENV=%SIMREADY_HOME%\venv-simready"
if exist "%BASE_DIR%\venv-warp-nanolize\Scripts\python.exe" call :check_warp_venv

if not exist "%USE_VENV%\Scripts\python.exe" (
    call :find_python
    if not defined PY_EXE (
        where winget >nul 2>&1
        if not errorlevel 1 (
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
    echo   Creating venv at "%USE_VENV%"...
    "%PY_EXE%" -m venv "%USE_VENV%"
    if not exist "%USE_VENV%\Scripts\python.exe" (
        echo [ERROR] Failed to create venv at "%USE_VENV%".
        pause
        exit /b 1
    )
)

set "VENV_PY=%USE_VENV%\Scripts\python.exe"
set "VENV_PIP=%USE_VENV%\Scripts\pip.exe"
echo   Using Python: %VENV_PY%

echo   Installing huggingface_hub + hf_transfer ^(and usd-core if missing^)...
"%VENV_PIP%" install --upgrade huggingface_hub hf_transfer
"%VENV_PY%" -c "import pxr" >nul 2>&1
if errorlevel 1 (
    "%VENV_PIP%" install --upgrade usd-core
    if errorlevel 1 echo   [NOTE] usd-core optional install skipped; search/fetch/Blender convert still work.
)
echo.

:: ----------------------------------------------------------------------------
:: Step 2: Install simready-assets Skill to Antigravity & Other Agents
:: ----------------------------------------------------------------------------
echo [2/5] Installing simready-assets skill...

call :copy_simready_skill "%SIMREADY_HOME%\skill"
call :copy_simready_skill "%USERPROFILE%\.gemini\config\skills"
call :copy_simready_skill "%USERPROFILE%\.gemini\antigravity\skills"
call :copy_simready_skill "%USERPROFILE%\.claude\skills"
call :copy_simready_skill "%USERPROFILE%\.codex\skills"
call :copy_simready_skill "%USERPROFILE%\.cursor\skills"
echo   Installed to Antigravity ^(~/.gemini/config/skills^) and Claude/Codex/Cursor paths.
echo.

:: ----------------------------------------------------------------------------
:: Step 3: Create simready.bat & resume_simready_full_download.bat Wrappers
:: ----------------------------------------------------------------------------
echo [3/5] Creating CLI ^& resume wrappers in "%SIMREADY_HOME%"...

set "CLI_BAT=%SIMREADY_HOME%\simready.bat"
type nul > "%CLI_BAT%"
>> "%CLI_BAT%" echo @echo off
>> "%CLI_BAT%" echo set "SIMREADY_ASSETS_DIR=%SIMREADY_ASSETS_DIR%"
>> "%CLI_BAT%" echo set "HF_HOME=%MODELS_DIR%\huggingface"
>> "%CLI_BAT%" echo set "HUGGINGFACE_HUB_CACHE=%MODELS_DIR%\huggingface\hub"
>> "%CLI_BAT%" echo set "HF_HUB_ENABLE_HF_TRANSFER=1"
>> "%CLI_BAT%" echo "%VENV_PY%" "%SIMREADY_HOME%\skill\simready-assets\scripts\simready_tool.py" %%*

set "RESUME_BAT=%SIMREADY_HOME%\resume_simready_full_download.bat"
type nul > "%RESUME_BAT%"
>> "%RESUME_BAT%" echo @echo off
>> "%RESUME_BAT%" echo title Resume NVIDIA SimReady Assets Full Download (506 GB)
>> "%RESUME_BAT%" echo call "%CLI_BAT%" fetch-all --workers 8 --retries 20
>> "%RESUME_BAT%" echo pause
echo   Created: %CLI_BAT%
echo   Created: %RESUME_BAT%
echo.

:: ----------------------------------------------------------------------------
:: Step 4: Build Local Catalog Index (~250 KB for all 3,285 assets)
:: ----------------------------------------------------------------------------
echo [4/5] Building local SimReady catalog index...
"%VENV_PY%" "%SIMREADY_HOME%\skill\simready-assets\scripts\simready_tool.py" --dir "%SIMREADY_ASSETS_DIR%" index
if errorlevel 1 (
    echo   [WARN] Could not build index right now. Run later: "%CLI_BAT%" index
)
echo.

:: ----------------------------------------------------------------------------
:: Step 5: Download Full NVIDIA SimReady Assets Dataset (~506 GB, auto-resume)
:: ----------------------------------------------------------------------------
if /i "%~3"=="--index-only" (
    echo [5/5] Skipping full 506 GB download ^(--index-only specified^).
) else (
    echo [5/5] Downloading FULL NVIDIA SimReady Assets dataset ^(~506 GB, 3,285 models^)...
    echo       Target: %SIMREADY_ASSETS_DIR%
    echo       You can press Ctrl+C anytime and resume later via:
    echo       %RESUME_BAT%
    echo.
    "%VENV_PY%" "%SIMREADY_HOME%\skill\simready-assets\scripts\simready_tool.py" --dir "%SIMREADY_ASSETS_DIR%" fetch-all --workers 8 --retries 20
)

echo.
echo ============================================================================
echo   NVIDIA SIMREADY ASSETS SETUP COMPLETE
echo ============================================================================
echo   Skill installed : %USERPROFILE%\.gemini\config\skills\simready-assets
echo   Asset library   : %SIMREADY_ASSETS_DIR%
echo   CLI wrapper     : %CLI_BAT%
echo   Resume download : %RESUME_BAT%
echo.
echo   Quick examples:
echo     "%CLI_BAT%" categories
echo     "%CLI_BAT%" search "office chair"
echo     "%CLI_BAT%" inspect appliance_microwave_a01
echo     "%CLI_BAT%" convert appliance_microwave_a01 --format glb --out microwave.glb
echo ============================================================================
pause
exit /b 0

:: ============================================================================
:: Helper Subroutines
:: ============================================================================

:check_warp_venv
"%BASE_DIR%\venv-warp-nanolize\Scripts\python.exe" -c "import sys; raise SystemExit(0 if sys.version_info[:2] in ((3,11),(3,12)) else 1)" >nul 2>&1
if not errorlevel 1 set "USE_VENV=%BASE_DIR%\venv-warp-nanolize"
exit /b 0

:copy_simready_skill
set "DEST_ROOT=%~1"
if not exist "%DEST_ROOT%\simready-assets" mkdir "%DEST_ROOT%\simready-assets"
xcopy /E /I /Y /Q "%SKILL_SRC%\*" "%DEST_ROOT%\simready-assets\" >nul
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
