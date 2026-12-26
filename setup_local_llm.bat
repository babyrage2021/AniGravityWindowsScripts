@echo off
setlocal EnableExtensions EnableDelayedExpansion

title Local LLM Host Setup - Ollama + OpenCode (Windows RTX 4080)

echo ============================================================================
echo   Local LLM Host Setup - Ollama + OpenCode (Windows RTX 4080 16GB VRAM)
echo ============================================================================
echo.
echo System tools ^(Ollama, Node.js LTS, OpenCode CLI^) install to default Windows
echo locations. All local LLM weights download to: G:\AI Stuff\Models 2\ollama
echo Local host config ^& helpers go to          : G:\AI Stuff\LocalLLM
echo.

set "BASE_DIR=G:\AI Stuff"
if not "%~1"=="" set "BASE_DIR=%~1"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"

set "MODELS_DIR=%BASE_DIR%\Models 2"
if not "%~2"=="" set "MODELS_DIR=%~2"
if "%MODELS_DIR:~-1%"=="\" set "MODELS_DIR=%MODELS_DIR:~0,-1%"

set "LOCAL_DIR=%BASE_DIR%\LocalLLM"
set "OLLAMA_MODELS_DIR=%MODELS_DIR%\ollama"

echo Base folder    : %BASE_DIR%
echo LocalLLM folder: %LOCAL_DIR%
echo Ollama models  : %OLLAMA_MODELS_DIR%
echo.

for %%D in ("%BASE_DIR%") do set "TARGET_DRIVE=%%~dD"
if not exist "%TARGET_DRIVE%\" (
    echo [ERROR] Drive %TARGET_DRIVE% was not found. Connect %TARGET_DRIVE% or pass a custom path.
    pause
    exit /b 1
)

for %%F in ("%BASE_DIR%" "%LOCAL_DIR%" "%MODELS_DIR%" "%OLLAMA_MODELS_DIR%") do (
    if not exist "%%~F" mkdir "%%~F"
    if not exist "%%~F" (
        echo [ERROR] Could not create directory: %%~F
        pause
        exit /b 1
    )
)

:: ----------------------------------------------------------------------------
:: Step 1: Configure Persistent RTX 4080 Ollama Environment Variables
:: ----------------------------------------------------------------------------
echo [1/5] Configuring Ollama model path ^& RTX 4080 16GB VRAM optimizations...

set "OLLAMA_MODELS=%OLLAMA_MODELS_DIR%"
set "OLLAMA_FLASH_ATTENTION=1"
set "OLLAMA_KV_CACHE_TYPE=q8_0"
set "OLLAMA_KEEP_ALIVE=5m"
set "OLLAMA_HOST=127.0.0.1:11434"

setx OLLAMA_MODELS "%OLLAMA_MODELS_DIR%" >nul
setx OLLAMA_FLASH_ATTENTION "1" >nul
setx OLLAMA_KV_CACHE_TYPE "q8_0" >nul
setx OLLAMA_KEEP_ALIVE "5m" >nul

echo   OLLAMA_MODELS          = %OLLAMA_MODELS_DIR%
echo   OLLAMA_FLASH_ATTENTION = 1
echo   OLLAMA_KV_CACHE_TYPE   = q8_0 ^(halves KV-cache VRAM for long agent context^)
echo   OLLAMA_KEEP_ALIVE      = 5m ^(auto-frees VRAM when idle for Blender/Warp^)
echo.

:: ----------------------------------------------------------------------------
:: Step 2: Install Ollama, Node.js LTS, and OpenCode CLI (Default Locations)
:: ----------------------------------------------------------------------------
echo [2/5] Checking Ollama, Node.js LTS, and OpenCode CLI...

set "HAS_WINGET=1"
where winget >nul 2>&1
if errorlevel 1 (
    set "HAS_WINGET=0"
    echo   [WARN] winget not found. Install Ollama from https://ollama.com/download
)

:: Ollama
call :find_ollama
if not defined OLLAMA_EXE (
    if "%HAS_WINGET%"=="1" (
        echo   Installing Ollama via winget...
        winget install --id Ollama.Ollama -e --source winget --accept-package-agreements --accept-source-agreements
        call :refresh_path
        call :find_ollama
    )
)
if not defined OLLAMA_EXE (
    echo [ERROR] Ollama was not found. Install from https://ollama.com/download and re-run.
    pause
    exit /b 1
)
echo   Ollama: %OLLAMA_EXE%

:: Node.js LTS (for OpenCode CLI)
where node >nul 2>&1
if errorlevel 1 (
    if "%HAS_WINGET%"=="1" (
        echo   Installing Node.js LTS via winget...
        winget install --id OpenJS.NodeJS.LTS -e --source winget --accept-package-agreements --accept-source-agreements
        call :refresh_path
    )
)

:: OpenCode CLI (local coding agent that uses Ollama + MCP servers)
where opencode >nul 2>&1
if errorlevel 1 (
    where npm >nul 2>&1
    if not errorlevel 1 (
        echo   Installing OpenCode CLI ^(@opencode/cli^)...
        call npm install -g @opencode/cli
    ) else (
        echo   [WARN] npm not found; install OpenCode later with: npm install -g @opencode/cli
    )
) else (
    echo   OpenCode CLI: OK
)
echo.

:: ----------------------------------------------------------------------------
:: Step 3: Restart Ollama with OLLAMA_MODELS pointing to G:\AI Stuff\Models 2\ollama
:: ----------------------------------------------------------------------------
echo [3/5] Starting Ollama server pointing to "%OLLAMA_MODELS_DIR%"...

:: Stop any pre-existing Ollama process that started before OLLAMA_MODELS was set
taskkill /IM "ollama app.exe" /F >nul 2>&1
taskkill /IM "ollama.exe" /F >nul 2>&1
timeout /t 2 /nobreak >nul

start "Ollama Server (G:\AI Stuff\Models 2)" /MIN "%OLLAMA_EXE%" serve
call :wait_ollama
if errorlevel 1 (
    echo [ERROR] Ollama server did not start on http://127.0.0.1:11434
    pause
    exit /b 1
)
echo   Ollama server is running on http://127.0.0.1:11434
echo.

:: ----------------------------------------------------------------------------
:: Step 4: Download RTX 4080 (16GB VRAM) Coding & Agent Models
:: ----------------------------------------------------------------------------
echo [4/5] Choose which local models to download to "%OLLAMA_MODELS_DIR%":
echo.
echo   [1] Recommended RTX 4080 Pack ^(DEFAULT^):
echo       - qwen3:14b   ^(~9.3 GB  - rock-solid tool calling, ~6 GB VRAM left for 32K-64K ctx^)
echo       - gpt-oss:20b ^(~14 GB   - fast MoE reasoning/coding, ~3.6B active params^)
echo   [2] Lightweight / Fast only:
echo       - qwen3:14b   ^(~9.3 GB^)
echo   [3] Full RTX 4080 Coding Pack ^(Recommended + Devstral agentic coding^):
echo       - qwen3:14b + gpt-oss:20b + devstral-small-2:24b ^(~14 GB^)
echo   [4] Skip model downloads for now
echo.
set "MODEL_CHOICE=1"
if /i "%~3"=="--auto" goto :run_model_choice
set /p "MODEL_CHOICE=Select option [1-4] (press Enter for 1): "
if "%MODEL_CHOICE%"=="" set "MODEL_CHOICE=1"

:run_model_choice
if "%MODEL_CHOICE%"=="1" (
    call :pull_model qwen3:14b
    call :pull_model gpt-oss:20b
    set "DEFAULT_LOCAL_MODEL=qwen3:14b"
)
if "%MODEL_CHOICE%"=="2" (
    call :pull_model qwen3:14b
    set "DEFAULT_LOCAL_MODEL=qwen3:14b"
)
if "%MODEL_CHOICE%"=="3" (
    call :pull_model qwen3:14b
    call :pull_model gpt-oss:20b
    call :pull_model devstral-small-2:24b
    set "DEFAULT_LOCAL_MODEL=qwen3:14b"
)
if "%MODEL_CHOICE%"=="4" (
    echo   Skipping model downloads.
    set "DEFAULT_LOCAL_MODEL=qwen3:14b"
)
if not defined DEFAULT_LOCAL_MODEL set "DEFAULT_LOCAL_MODEL=qwen3:14b"
echo.

:: ----------------------------------------------------------------------------
:: Step 5: Write OpenCode + Local Host Config (Ollama + Blender & Nanolize MCP)
:: ----------------------------------------------------------------------------
echo [5/5] Writing OpenCode local-host config ^(Ollama + MCP servers^)...

call :find_python
set "OPENCODE_CFG=%USERPROFILE%\.config\opencode\opencode.json"
set "BACKUP_CFG=%LOCAL_DIR%\opencode.json"
set "NANOLIZE_EXE=%BASE_DIR%\venv-warp-nanolize\Scripts\nanolize.exe"

set "CFG_WRITER=%LOCAL_DIR%\write_opencode_config.py"
type nul > "%CFG_WRITER%"
>> "%CFG_WRITER%" echo import json, pathlib, sys
>> "%CFG_WRITER%" echo cfg_paths = [pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])]
>> "%CFG_WRITER%" echo default_model = sys.argv[3]
>> "%CFG_WRITER%" echo nanolize_exe = sys.argv[4]
>> "%CFG_WRITER%" echo cfg = {
>> "%CFG_WRITER%" echo     "$schema": "https://opencode.ai/config.json",
>> "%CFG_WRITER%" echo     "model": f"ollama/{default_model}",
>> "%CFG_WRITER%" echo     "provider": {
>> "%CFG_WRITER%" echo         "ollama": {
>> "%CFG_WRITER%" echo             "npm": "@ai-sdk/openai-compatible",
>> "%CFG_WRITER%" echo             "options": {
>> "%CFG_WRITER%" echo                 "baseURL": "http://127.0.0.1:11434/v1",
>> "%CFG_WRITER%" echo                 "apiKey": "ollama"
>> "%CFG_WRITER%" echo             },
>> "%CFG_WRITER%" echo             "models": {
>> "%CFG_WRITER%" echo                 "qwen3:14b": {"name": "Qwen3 14B (RTX 4080)", "tools": True},
>> "%CFG_WRITER%" echo                 "gpt-oss:20b": {"name": "GPT-OSS 20B MoE (RTX 4080)", "tools": True},
>> "%CFG_WRITER%" echo                 "devstral-small-2:24b": {"name": "Devstral Small 2 24B", "tools": True}
>> "%CFG_WRITER%" echo             }
>> "%CFG_WRITER%" echo         }
>> "%CFG_WRITER%" echo     },
>> "%CFG_WRITER%" echo     "mcp": {
>> "%CFG_WRITER%" echo         "blender": {
>> "%CFG_WRITER%" echo             "type": "local",
>> "%CFG_WRITER%" echo             "command": ["uvx", "mcp-for-blender"]
>> "%CFG_WRITER%" echo         }
>> "%CFG_WRITER%" echo     }
>> "%CFG_WRITER%" echo }
>> "%CFG_WRITER%" echo if pathlib.Path(nanolize_exe).exists():
>> "%CFG_WRITER%" echo     cfg["mcp"]["nanolize"] = {"type": "local", "command": [nanolize_exe, "serve"]}
>> "%CFG_WRITER%" echo for p in cfg_paths:
>> "%CFG_WRITER%" echo     p.parent.mkdir(parents=True, exist_ok=True)
>> "%CFG_WRITER%" echo     p.write_text(json.dumps(cfg, indent=2) + "\n", encoding="utf-8")
>> "%CFG_WRITER%" echo     print("  Wrote", p)

if defined PY_EXE (
    "%PY_EXE%" "%CFG_WRITER%" "%OPENCODE_CFG%" "%BACKUP_CFG%" "%DEFAULT_LOCAL_MODEL%" "%NANOLIZE_EXE%"
) else (
    echo   [WARN] Python not found to generate opencode.json automatically.
)

:: Save default mode as Antigravity (so Ollama stops and frees VRAM until user switches)
echo antigravity> "%LOCAL_DIR%\active_mode.txt"

echo.
echo   Installed local Ollama models:
"%OLLAMA_EXE%" list
echo.
echo   Stopping Ollama for now so your RTX 4080 has 100%% VRAM free for Antigravity/Blender/Warp.
taskkill /IM "ollama.exe" /F >nul 2>&1

echo.
echo ============================================================================
echo   LOCAL LLM HOST SETUP COMPLETE
echo ============================================================================
echo   Models stored in : %OLLAMA_MODELS_DIR%
echo   OpenCode config  : %OPENCODE_CFG%
echo   Default model    : %DEFAULT_LOCAL_MODEL%
echo   OpenAI endpoint  : http://127.0.0.1:11434/v1 ^(when local mode is active^)
echo.
echo   Use switch_ai_mode.bat anytime to switch between:
echo     - Antigravity ^(Cloud - frees all 16GB RTX 4080 VRAM^)
echo     - Local Host  ^(Ollama on RTX 4080 + OpenCode / Genex Desktop^)
echo ============================================================================
pause
exit /b 0

:: ============================================================================
:: Helper Subroutines
:: ============================================================================

:pull_model
echo   Pulling %~1 into "%OLLAMA_MODELS_DIR%"...
"%OLLAMA_EXE%" pull %~1
if errorlevel 1 echo   [WARN] Could not pull %~1 ^(check model name or internet connection^).
exit /b 0

:wait_ollama
for /l %%I in (1,1,15) do (
    powershell -NoProfile -Command "try { Invoke-RestMethod 'http://127.0.0.1:11434/api/tags' -TimeoutSec 2 | Out-Null; exit 0 } catch { exit 1 }" >nul 2>&1
    if not errorlevel 1 exit /b 0
    timeout /t 1 /nobreak >nul
)
exit /b 1

:find_ollama
set "OLLAMA_EXE="
for /f "usebackq delims=" %%O in (`where ollama 2^>nul`) do if not defined OLLAMA_EXE set "OLLAMA_EXE=%%O"
if defined OLLAMA_EXE exit /b 0
if exist "%LOCALAPPDATA%\Programs\Ollama\ollama.exe" set "OLLAMA_EXE=%LOCALAPPDATA%\Programs\Ollama\ollama.exe"
if defined OLLAMA_EXE exit /b 0
if exist "C:\Program Files\Ollama\ollama.exe" set "OLLAMA_EXE=C:\Program Files\Ollama\ollama.exe"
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
    "%BASE_DIR%\venv-warp-nanolize\Scripts\python.exe"
) do (
    if not defined PY_EXE if exist "%%~P" set "PY_EXE=%%~P"
)
if defined PY_EXE exit /b 0
for /f "usebackq delims=" %%P in (`where python 2^>nul`) do if not defined PY_EXE set "PY_EXE=%%P"
exit /b 0

:try_py_launcher
for /f "usebackq delims=" %%P in (`py -%~1 -c "import sys; print(sys.executable)" 2^>nul`) do set "PY_EXE=%%P"
exit /b 0

:refresh_path
for /f "usebackq delims=" %%P in (`powershell -NoProfile -Command "[Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')"`) do set "PATH=%%P"
exit /b 0
