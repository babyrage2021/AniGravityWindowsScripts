@echo off
setlocal EnableExtensions EnableDelayedExpansion

title Switch AI Mode - Antigravity (Cloud) vs Local Host (Ollama RTX 4080)

set "BASE_DIR=G:\AI Stuff"
set "MODELS_DIR=%BASE_DIR%\Models 2"
set "LOCAL_DIR=%BASE_DIR%\LocalLLM"
set "OLLAMA_MODELS_DIR=%MODELS_DIR%\ollama"
set "MODE_FILE=%LOCAL_DIR%\active_mode.txt"

if not exist "%LOCAL_DIR%" mkdir "%LOCAL_DIR%" >nul 2>&1

:: Support direct CLI arguments: switch_ai_mode.bat local | antigravity | status
if /i "%~1"=="antigravity" goto :mode_antigravity
if /i "%~1"=="cloud" goto :mode_antigravity
if /i "%~1"=="local" goto :mode_local
if /i "%~1"=="status" goto :show_status

:menu
set "CUR_MODE=unknown"
if exist "%MODE_FILE%" set /p CUR_MODE=<"%MODE_FILE%"

cls
echo ============================================================================
echo   AI Host Mode Switcher  ^(Current mode: %CUR_MODE%^)
echo ============================================================================
echo.
echo   [1] Antigravity ^(Cloud^)
echo       - Stops Ollama and unloads local models from GPU
echo       - Frees 100%% of your RTX 4080 16GB VRAM for Blender / Warp / ACE-Step
echo       - Verifies Antigravity skills ^& MCP servers ^(~/.gemini/config^)
echo.
echo   [2] Local Host ^(Offline / Free on RTX 4080^)
echo       - Starts Ollama using models in %OLLAMA_MODELS_DIR%
echo       - Enables Flash Attention + q8_0 KV cache + 5m auto-unload
echo       - Launches OpenCode or a Local AI shell ^(also works with Genex Desktop^)
echo.
echo   [3] Show Status ^(GPU VRAM, Ollama models, Antigravity MCP ^& skills^)
echo   [4] Exit
echo.
set "CHOICE="
set /p "CHOICE=Choose an option [1-4]: "
if "%CHOICE%"=="1" goto :mode_antigravity
if "%CHOICE%"=="2" goto :mode_local
if "%CHOICE%"=="3" goto :show_status
if "%CHOICE%"=="4" exit /b 0
goto :menu

:: ----------------------------------------------------------------------------
:: Mode 1: Antigravity (Cloud - Max VRAM for Blender / Warp / Audio)
:: ----------------------------------------------------------------------------
:mode_antigravity
echo.
echo [Switching to Antigravity ^(Cloud^) mode...]

call :find_ollama
if defined OLLAMA_EXE (
    echo   Unloading any running Ollama models from RTX 4080 VRAM...
    for /f "usebackq skip=1 tokens=1" %%M in (`"%OLLAMA_EXE%" ps 2^>nul`) do (
        "%OLLAMA_EXE%" stop %%M >nul 2>&1
    )
)
taskkill /IM "ollama app.exe" /F >nul 2>&1
taskkill /IM "ollama.exe" /F >nul 2>&1
echo antigravity> "%MODE_FILE%"

echo   Ollama stopped. Checking Antigravity config...
if exist "%USERPROFILE%\.gemini\config\mcp_config.json" (
    echo   [OK] Antigravity MCP config: %USERPROFILE%\.gemini\config\mcp_config.json
) else (
    echo   [NOTE] Run setup_warp_and_nanolize.bat / setup_gamedev_studio.bat to populate mcp_config.json
)
if exist "%USERPROFILE%\.gemini\config\skills\nano-code2video\SKILL.md" (
    echo   [OK] Antigravity skills installed in: %USERPROFILE%\.gemini\config\skills
) else (
    echo   [NOTE] Skills folder not found at %USERPROFILE%\.gemini\config\skills
)

where nvidia-smi >nul 2>&1
if not errorlevel 1 (
    echo.
    echo   Current RTX 4080 VRAM usage:
    nvidia-smi --query-gpu=name,memory.used,memory.total --format=csv,noheader
)
echo.
echo   Active mode is now: ANTIGRAVITY ^(Cloud^).
echo   Open Antigravity IDE/CLI to use your skills ^& MCP tools with full GPU VRAM.
echo.
if not "%~1"=="" exit /b 0
pause
goto :menu

:: ----------------------------------------------------------------------------
:: Mode 2: Local Host (Ollama on RTX 4080 + OpenCode / Genex Desktop)
:: ----------------------------------------------------------------------------
:mode_local
echo.
echo [Switching to Local Host ^(Ollama on RTX 4080^) mode...]

call :find_ollama
if not defined OLLAMA_EXE (
    echo   [ERROR] Ollama is not installed. Run setup_local_llm.bat first.
    pause
    goto :menu
)

set "OLLAMA_MODELS=%OLLAMA_MODELS_DIR%"
set "OLLAMA_FLASH_ATTENTION=1"
set "OLLAMA_KV_CACHE_TYPE=q8_0"
set "OLLAMA_KEEP_ALIVE=5m"
set "OLLAMA_HOST=127.0.0.1:11434"

:: Ensure Ollama server is running with OLLAMA_MODELS pointing to G:\AI Stuff\Models 2\ollama
call :check_ollama_up
if errorlevel 1 (
    echo   Starting Ollama server ^(models: %OLLAMA_MODELS_DIR%^)...
    start "Ollama Server (Local Host)" /MIN "%OLLAMA_EXE%" serve
    call :wait_ollama
    if errorlevel 1 (
        echo   [ERROR] Ollama failed to respond on http://127.0.0.1:11434
        pause
        goto :menu
    )
) else (
    echo   Ollama server is already running on http://127.0.0.1:11434
)

echo local> "%MODE_FILE%"

echo.
echo   Available local models in %OLLAMA_MODELS_DIR%:
"%OLLAMA_EXE%" list
echo.

if not "%~1"=="" (
    echo   Active mode is now: LOCAL HOST ^(http://127.0.0.1:11434/v1^).
    exit /b 0
)

set "PICK_MODEL="
set /p "PICK_MODEL=Enter model name to set as default (or press Enter to keep current): "
if not "%PICK_MODEL%"=="" call :set_opencode_model "%PICK_MODEL%"

echo.
echo   Local Host is ACTIVE ^(OpenAI-compatible endpoint: http://127.0.0.1:11434/v1^)
echo   What would you like to launch now?
echo     [1] Launch OpenCode CLI ^(uses local Ollama + Blender/Nanolize MCP^)
echo     [2] Open Local AI Command Prompt ^(with OPENAI_BASE_URL / OLLAMA env vars^)
echo     [3] Return to menu ^(keep Ollama running in background for Genex Desktop / Cline^)
echo.
set "LAUNCH_OPT=3"
set /p "LAUNCH_OPT=Select [1-3] (default 3): "

if "%LAUNCH_OPT%"=="1" (
    where opencode >nul 2>&1
    if not errorlevel 1 (
        cd /d "%BASE_DIR%"
        opencode
    ) else (
        echo   [WARN] opencode not found on PATH; trying ollama launch opencode...
        "%OLLAMA_EXE%" launch opencode
    )
    goto :menu
)

if "%LAUNCH_OPT%"=="2" (
    set "OPENAI_BASE_URL=http://127.0.0.1:11434/v1"
    set "OPENAI_API_KEY=ollama"
    cd /d "%BASE_DIR%"
    start "Local AI Shell (Ollama RTX 4080)" cmd /k "echo Local Host active: http://127.0.0.1:11434/v1 && echo Models: %OLLAMA_MODELS_DIR% && echo Run: opencode  /  ollama list  /  ollama ps"
    goto :menu
)

goto :menu

:: ----------------------------------------------------------------------------
:: Mode 3: Show Status
:: ----------------------------------------------------------------------------
:show_status
echo.
echo ============================================================================
echo   CURRENT AI HOST STATUS
echo ============================================================================
set "CUR_MODE=unknown"
if exist "%MODE_FILE%" set /p CUR_MODE=<"%MODE_FILE%"
echo   Recorded mode  : %CUR_MODE%
echo   Models folder  : %OLLAMA_MODELS_DIR%
echo.

call :check_ollama_up
if errorlevel 1 (
    echo   Ollama server  : STOPPED ^(VRAM free for Blender / Warp / ACE-Step^)
) else (
    echo   Ollama server  : RUNNING on http://127.0.0.1:11434
    call :find_ollama
    if defined OLLAMA_EXE (
        echo   Loaded in VRAM :
        "%OLLAMA_EXE%" ps
    )
)

echo.
where nvidia-smi >nul 2>&1
if not errorlevel 1 (
    echo   GPU Status     :
    nvidia-smi --query-gpu=name,memory.used,memory.total,utilization.gpu --format=csv,noheader
)

echo.
if exist "%USERPROFILE%\.gemini\config\mcp_config.json" (
    echo   Antigravity MCP: %USERPROFILE%\.gemini\config\mcp_config.json
) else (
    echo   Antigravity MCP: Not configured yet
)
if exist "%USERPROFILE%\.config\opencode\opencode.json" (
    echo   OpenCode Config: %USERPROFILE%\.config\opencode\opencode.json
) else (
    echo   OpenCode Config: Not configured yet ^(run setup_local_llm.bat^)
)
echo ============================================================================
echo.
if not "%~1"=="" exit /b 0
pause
goto :menu

:: ============================================================================
:: Helper Subroutines
:: ============================================================================

:set_opencode_model
set "NEW_MODEL=%~1"
set "OC_CFG=%USERPROFILE%\.config\opencode\opencode.json"
if not exist "%OC_CFG%" (
    echo   [NOTE] %OC_CFG% not found; run setup_local_llm.bat first.
    exit /b 0
)
powershell -NoProfile -Command "$p='%OC_CFG%'; $j=Get-Content $p -Raw | ConvertFrom-Json; $j.model='ollama/%NEW_MODEL%'; $j | ConvertTo-Json -Depth 10 | Set-Content -Path $p -Encoding UTF8; Write-Host ('  Updated OpenCode default model to ollama/%NEW_MODEL%')"
exit /b 0

:check_ollama_up
powershell -NoProfile -Command "try { Invoke-RestMethod 'http://127.0.0.1:11434/api/tags' -TimeoutSec 2 | Out-Null; exit 0 } catch { exit 1 }" >nul 2>&1
exit /b %errorlevel%

:wait_ollama
for /l %%I in (1,1,15) do (
    call :check_ollama_up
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
