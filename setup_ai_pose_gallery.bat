@echo off
setlocal EnableExtensions EnableDelayedExpansion

title AI Pose Gallery + Character Studio + ComfyUI Plugin Setup (Windows)

echo ============================================================================
echo   AI Pose Gallery + Character Studio + ComfyUI Plugin Setup (Windows)
echo ============================================================================
echo.
echo Repo : https://github.com/anhao/ai-pose-gallery-zh
echo Data : 14,022 local HD images ^(1,000 character cards, 1,439 poses + depth maps,
echo        3,224 outfits, 1,499 portraits^), English/Chinese/Thai UI,
echo        ComfyUI custom nodes, Web Studio, and Antigravity Remote/Local MCP.
echo.
echo Repo ^& 14,022 images : G:\AI Stuff\Models 2\ai-pose-gallery-zh
echo ComfyUI plugin link  : G:\AI Stuff\ComfyUI\custom_nodes\ai-pose-gallery-zh
echo Launcher             : G:\AI Stuff\launch_ai_pose_gallery.bat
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

set "GALLERY_DIR=%MODELS_DIR%\ai-pose-gallery-zh"

for %%D in ("%BASE_DIR%") do set "TARGET_DRIVE=%%~dD"
if not exist "%TARGET_DRIVE%\" (
    echo [ERROR] Drive %TARGET_DRIVE% was not found. Connect %TARGET_DRIVE% or pass a custom path.
    pause
    exit /b 1
)

for %%F in ("%BASE_DIR%" "%MODELS_DIR%") do (
    if not exist "%%~F" mkdir "%%~F"
    if not exist "%%~F" (
        echo [ERROR] Could not create directory: %%~F
        pause
        exit /b 1
    )
)

:: ----------------------------------------------------------------------------
:: Step 1: Check Prerequisites (Git, Node.js LTS, pnpm)
:: ----------------------------------------------------------------------------
echo [1/5] Checking prerequisites ^(Git, Node.js LTS, pnpm^)...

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

where node >nul 2>&1
if errorlevel 1 (
    if "%HAS_WINGET%"=="1" (
        echo   Installing Node.js LTS via winget...
        winget install --id OpenJS.NodeJS.LTS -e --source winget --accept-package-agreements --accept-source-agreements
        call :refresh_path
    ) else (
        echo   [WARN] Node.js not found. Local Web Studio requires Node.js LTS.
    )
) else (
    echo   Node.js: OK
)

where pnpm >nul 2>&1
if errorlevel 1 (
    where npm >nul 2>&1
    if not errorlevel 1 (
        echo   Installing pnpm globally...
        call npm install -g --allow-scripts=pnpm pnpm
        if errorlevel 1 call npm install -g pnpm
        call :refresh_path
    )
) else (
    echo   pnpm: OK
)
echo.

:: ----------------------------------------------------------------------------
:: Step 2: Clone / Update anhao/ai-pose-gallery-zh into Models 2
:: ----------------------------------------------------------------------------
echo [2/5] Downloading ai-pose-gallery-zh ^(14,022 HD reference images^)...

call :fetch_pose_gallery
if errorlevel 1 (
    echo [ERROR] Failed to download anhao/ai-pose-gallery-zh.
    echo         Check your internet connection and re-run setup_ai_pose_gallery.bat
    echo         ^(ZIP fallback supports automatic resume^).
    pause
    exit /b 1
)
echo.

:: ----------------------------------------------------------------------------
:: Step 3: Link Native ComfyUI Custom Node Plugin (via NTFS Junction)
:: ----------------------------------------------------------------------------
echo [3/5] Linking ComfyUI custom node plugin...

if exist "%COMFY_DIR%\custom_nodes" (
    set "COMFY_LINK=%COMFY_DIR%\custom_nodes\ai-pose-gallery-zh"
    if not exist "!COMFY_LINK!" (
        echo   Creating junction: !COMFY_LINK! -^> %GALLERY_DIR%
        mklink /J "!COMFY_LINK!" "%GALLERY_DIR%"
    ) else (
        echo   ComfyUI plugin already linked at "!COMFY_LINK!".
    )
) else (
    echo   [NOTE] ComfyUI not found at "%COMFY_DIR%".
    echo          Run setup_qwen_image_21.bat first, then re-run this script to link the plugin.
)
echo.

:: ----------------------------------------------------------------------------
:: Step 4: Wire Antigravity + OpenCode Remote MCP (Zero-Install Streamable HTTP)
:: ----------------------------------------------------------------------------
echo [4/5] Wiring ai-pose-gallery MCP server into Antigravity ^& OpenCode...

call :find_python
if defined PY_EXE call :wire_mcp_configs
echo.

:: ----------------------------------------------------------------------------
:: Step 5: Install Web Studio Dependencies & Create Local Launcher
:: ----------------------------------------------------------------------------
echo [5/5] Installing local Web Studio dependencies ^& creating launcher...

where pnpm >nul 2>&1
if not errorlevel 1 (
    pushd "%GALLERY_DIR%"
    call pnpm install
    popd
) else (
    echo   [WARN] pnpm not found on PATH; open a new CMD in "%GALLERY_DIR%" and run: pnpm install
)

set "LAUNCH_BAT=%BASE_DIR%\launch_ai_pose_gallery.bat"
type nul > "%LAUNCH_BAT%"
>> "%LAUNCH_BAT%" echo @echo off
>> "%LAUNCH_BAT%" echo title AI Pose Gallery + Character Studio (http://localhost:5173)
>> "%LAUNCH_BAT%" echo echo Starting local AI Pose Gallery Web Studio + local MCP...
>> "%LAUNCH_BAT%" echo echo   Web UI    : http://localhost:5173  (switch to English via flag icon top-right)
>> "%LAUNCH_BAT%" echo echo   Local MCP : http://localhost:5173/mcp
>> "%LAUNCH_BAT%" echo echo   Tip: Can send directly to local ComfyUI at http://127.0.0.1:8188
>> "%LAUNCH_BAT%" echo echo.
>> "%LAUNCH_BAT%" echo cd /d "%GALLERY_DIR%"
>> "%LAUNCH_BAT%" echo start "" http://localhost:5173
>> "%LAUNCH_BAT%" echo call pnpm dev
>> "%LAUNCH_BAT%" echo pause

echo.
echo ============================================================================
echo   AI POSE GALLERY SETUP COMPLETE
echo ============================================================================
echo   Repo + 14,022 images : %GALLERY_DIR%
echo   Web Studio launcher  : Double-click %LAUNCH_BAT%
echo   ComfyUI plugin       : %COMFY_DIR%\custom_nodes\ai-pose-gallery-zh
echo                          ^(Right-click canvas in ComfyUI for Pose/Outfit/Portrait/Recipe nodes^)
echo   Antigravity MCP      : https://ai-pose-gallery.anhao.app/mcp
echo                          ^(configured in %USERPROFILE%\.gemini\config\mcp_config.json^)
echo ============================================================================
pause
exit /b 0

:: ============================================================================
:: Helper Subroutines
:: ============================================================================

:fetch_pose_gallery
if exist "%GALLERY_DIR%\.git" (
    echo   Updating existing repo at "%GALLERY_DIR%"...
    git -C "%GALLERY_DIR%" -c http.version=HTTP/1.1 -c http.postBuffer=524288000 pull --ff-only
    exit /b 0
)
if exist "%GALLERY_DIR%\package.json" (
    echo   Existing download found at "%GALLERY_DIR%".
    exit /b 0
)

set "ZIP_FILE=%MODELS_DIR%\ai-pose-gallery-zh-main.zip"
if exist "%ZIP_FILE%" goto :resume_gallery_zip

:: Try shallow git clone with HTTP/1.1 + large buffer + no low-speed timeout (up to 2 tries)
for /l %%T in (1,1,2) do (
    if not exist "%GALLERY_DIR%\package.json" (
        if exist "%GALLERY_DIR%" rmdir /s /q "%GALLERY_DIR%" >nul 2>&1
        echo   Git clone attempt %%T/2 ^(HTTP/1.1 + large buffer for 14,022 images^)...
        git -c http.version=HTTP/1.1 -c http.postBuffer=524288000 -c http.lowSpeedLimit=0 -c http.lowSpeedTime=999999 -c core.compression=0 clone --depth 1 https://github.com/anhao/ai-pose-gallery-zh.git "%GALLERY_DIR%"
    )
)
if exist "%GALLERY_DIR%\package.json" exit /b 0

:: Fallback: resumable HTTP ZIP download with curl.exe (-C -)
echo.
echo   [NOTE] Git pack stream disconnected ^(common on multi-GB GitHub image repos^).
echo          Switching to resumable ZIP download via curl ^(supports resume on re-run^)...
:resume_gallery_zip
for /l %%R in (1,1,5) do (
    echo   ZIP download attempt %%R/5...
    curl.exe -L -C - --retry 5 --retry-delay 5 -o "%ZIP_FILE%" "https://github.com/anhao/ai-pose-gallery-zh/archive/refs/heads/main.zip"
    if not errorlevel 1 goto :extract_gallery_zip
)
exit /b 1

:extract_gallery_zip
echo   Extracting "%ZIP_FILE%" ^(this may take a couple of minutes for 14,022 images^)...
if exist "%MODELS_DIR%\ai-pose-gallery-zh-main" rmdir /s /q "%MODELS_DIR%\ai-pose-gallery-zh-main"
tar -xf "%ZIP_FILE%" -C "%MODELS_DIR%"
if errorlevel 1 (
    powershell -NoProfile -Command "Expand-Archive -Path '%ZIP_FILE%' -DestinationPath '%MODELS_DIR%' -Force"
)
if exist "%MODELS_DIR%\ai-pose-gallery-zh-main\package.json" (
    if exist "%GALLERY_DIR%" rmdir /s /q "%GALLERY_DIR%"
    move "%MODELS_DIR%\ai-pose-gallery-zh-main" "%GALLERY_DIR%" >nul
    del /q "%ZIP_FILE%" >nul 2>&1
    exit /b 0
)
exit /b 1

:wire_mcp_configs
set "MCP_SCRIPT=%BASE_DIR%\wire_pose_gallery_mcp.py"
type nul > "%MCP_SCRIPT%"
>> "%MCP_SCRIPT%" echo import json, pathlib, sys
>> "%MCP_SCRIPT%" echo agy_cfg = pathlib.Path(sys.argv[1])
>> "%MCP_SCRIPT%" echo oc_cfg = pathlib.Path(sys.argv[2])
>> "%MCP_SCRIPT%" echo url = "https://ai-pose-gallery.anhao.app/mcp"
>> "%MCP_SCRIPT%" echo agy_cfg.parent.mkdir(parents=True, exist_ok=True)
>> "%MCP_SCRIPT%" echo d = json.loads(agy_cfg.read_text(encoding="utf-8")) if agy_cfg.exists() and agy_cfg.read_text(encoding="utf-8").strip() else {}
>> "%MCP_SCRIPT%" echo d.setdefault("mcpServers", {})["ai-pose-gallery"] = {"url": url}
>> "%MCP_SCRIPT%" echo agy_cfg.write_text(json.dumps(d, indent=2) + "\n", encoding="utf-8")
>> "%MCP_SCRIPT%" echo print("  Updated Antigravity MCP:", agy_cfg)
>> "%MCP_SCRIPT%" echo if oc_cfg.exists() and oc_cfg.read_text(encoding="utf-8").strip():
>> "%MCP_SCRIPT%" echo     oc = json.loads(oc_cfg.read_text(encoding="utf-8"))
>> "%MCP_SCRIPT%" echo     oc.setdefault("mcp", {})["ai-pose-gallery"] = {"type": "remote", "url": url}
>> "%MCP_SCRIPT%" echo     oc_cfg.write_text(json.dumps(oc, indent=2) + "\n", encoding="utf-8")
>> "%MCP_SCRIPT%" echo     print("  Updated OpenCode MCP:", oc_cfg)
"%PY_EXE%" "%MCP_SCRIPT%" "%USERPROFILE%\.gemini\config\mcp_config.json" "%USERPROFILE%\.config\opencode\opencode.json"
exit /b 0

:find_python
set "PY_EXE="
for %%V in (3.12 3.11) do (
    if not defined PY_EXE call :try_py_launcher %%V
)
if defined PY_EXE exit /b 0
for %%P in (
    "%BASE_DIR%\venv-warp-nanolize\Scripts\python.exe"
    "%LOCALAPPDATA%\Programs\Python\Python312\python.exe"
    "C:\Program Files\Python312\python.exe"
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
