@echo off
setlocal EnableExtensions EnableDelayedExpansion

title NVIDIA NOCA (Open Computer Agent) Setup (Windows + WSL2 + Docker)

echo ============================================================================
echo   NVIDIA NOCA (Open Computer Agent) Setup (Windows + WSL2 + Docker)
echo ============================================================================
echo.
echo Repo: https://github.com/NVIDIA/NOCA ^(Apache 2.0^)
echo.
echo How NOCA runs on Windows:
echo   - Operator CLI ^& OpenShell sandbox run in WSL2 ^(Ubuntu^) + Docker Desktop
echo   - Windows target controllers + repo/demos live in: G:\AI Stuff\NOCA
echo   - System tools ^(Git, Docker Desktop, WSL2^) install in default locations
echo.

set "BASE_DIR=G:\AI Stuff"
if not "%~1"=="" set "BASE_DIR=%~1"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"

set "NOCA_DIR=%BASE_DIR%\NOCA"
set "NOCA_REPO=%NOCA_DIR%\repo"
set "NOCA_CTRL_DIR=%NOCA_DIR%\windows-controllers"

echo Base folder : %BASE_DIR%
echo NOCA folder : %NOCA_DIR%
echo.

for %%D in ("%BASE_DIR%") do set "TARGET_DRIVE=%%~dD"
if not exist "%TARGET_DRIVE%\" (
    echo [ERROR] Drive %TARGET_DRIVE% was not found. Connect %TARGET_DRIVE% or pass a custom path.
    pause
    exit /b 1
)

for %%F in ("%BASE_DIR%" "%NOCA_DIR%" "%NOCA_CTRL_DIR%") do (
    if not exist "%%~F" mkdir "%%~F"
    if not exist "%%~F" (
        echo [ERROR] Could not create directory: %%~F
        pause
        exit /b 1
    )
)

:: ----------------------------------------------------------------------------
:: Step 1: Check Prerequisites (Git, Docker Desktop, WSL2)
:: ----------------------------------------------------------------------------
echo [1/5] Checking Windows prerequisites ^(Git, Docker Desktop, WSL2^)...

set "HAS_WINGET=1"
where winget >nul 2>&1
if errorlevel 1 set "HAS_WINGET=0"

:: Git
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

:: Docker Desktop (default Windows location)
where docker >nul 2>&1
if errorlevel 1 (
    if not exist "C:\Program Files\Docker\Docker\Docker Desktop.exe" (
        if "%HAS_WINGET%"=="1" (
            echo   Installing Docker Desktop via winget...
            winget install --id Docker.DockerDesktop -e --source winget --accept-package-agreements --accept-source-agreements
            echo   [NOTE] Start Docker Desktop and enable "Use the WSL 2 based engine" + Ubuntu integration.
        ) else (
            echo   [WARN] Docker Desktop not found. Install from https://www.docker.com/products/docker-desktop/
        )
    ) else (
        echo   Docker Desktop: installed ^(make sure it is running^)
    )
) else (
    echo   Docker: OK
)

:: Check WSL2
set "HAS_WSL_DISTRO=0"
where wsl >nul 2>&1
if errorlevel 1 (
    echo   [WARN] wsl.exe not found. Run in Admin PowerShell: wsl --install -d Ubuntu
) else (
    wsl -l -q >nul 2>&1
    if not errorlevel 1 (
        for /f "usebackq delims=" %%L in (`wsl -l -q 2^>nul`) do (
            set "LINE_CHK=%%L"
            if not "!LINE_CHK!"=="" set "HAS_WSL_DISTRO=1"
        )
    )
)
if "%HAS_WSL_DISTRO%"=="0" (
    echo   [NOTE] No WSL2 Linux distro detected yet.
    echo          Attempting: wsl --install -d Ubuntu
    wsl --install -d Ubuntu
    echo   [NOTE] If WSL just installed, reboot Windows, launch Ubuntu once to create
    echo          your Linux username, start Docker Desktop, then re-run setup_noca.bat.
)
echo.

:: ----------------------------------------------------------------------------
:: Step 2: Clone NVIDIA/NOCA Repo & Resolve Latest Release Tag
:: ----------------------------------------------------------------------------
echo [2/5] Downloading NVIDIA/NOCA repository and checking latest release...

if exist "%NOCA_REPO%\.git" (
    echo   Updating NVIDIA/NOCA...
    git -C "%NOCA_REPO%" pull --ff-only
) else (
    echo   Cloning NVIDIA/NOCA...
    git clone --depth 1 https://github.com/NVIDIA/NOCA.git "%NOCA_REPO%"
)

set "NOCA_TAG="
call :get_latest_noca_tag
if not defined NOCA_TAG set "NOCA_TAG=v0.0.2"
echo   Target NOCA release tag: %NOCA_TAG%
echo.

:: ----------------------------------------------------------------------------
:: Step 3: Download & Extract Windows Target Controllers Archive
:: ----------------------------------------------------------------------------
echo [3/5] Downloading NOCA Windows target controllers ^(%NOCA_TAG%^)...

call :download_win_controllers "%NOCA_TAG%" "%NOCA_CTRL_DIR%"

:: Install any NOCA agent skills found in the repo into Antigravity & other agents
call :find_python
if defined PY_EXE call :sync_noca_skills
echo.

:: ----------------------------------------------------------------------------
:: Step 4: Install NOCA CLI Inside WSL2
:: ----------------------------------------------------------------------------
echo [4/5] Installing NOCA CLI inside WSL2...

if "%HAS_WSL_DISTRO%"=="1" (
    call :install_noca_in_wsl
) else (
    echo   [SKIP] WSL2 distro not ready yet. Re-run setup_noca.bat after Ubuntu WSL2 setup finishes.
)
echo.

:: ----------------------------------------------------------------------------
:: Step 5: Create 1-Click WSL2 NOCA Terminal Launcher
:: ----------------------------------------------------------------------------
echo [5/5] Creating launcher script ^(%NOCA_DIR%\open_noca_wsl.bat^)...

set "NOCA_BAT=%NOCA_DIR%\open_noca_wsl.bat"
type nul > "%NOCA_BAT%"
>> "%NOCA_BAT%" echo @echo off
>> "%NOCA_BAT%" echo title NVIDIA NOCA (WSL2 Operator Terminal)
>> "%NOCA_BAT%" echo echo Opening WSL2 NOCA Operator Terminal...
>> "%NOCA_BAT%" echo echo   Make sure Docker Desktop is running with WSL2 integration enabled.
>> "%NOCA_BAT%" echo echo   Windows controllers: %NOCA_CTRL_DIR%
>> "%NOCA_BAT%" echo echo   Local Ollama URL from WSL2/Docker: http://host.docker.internal:11434/v1
>> "%NOCA_BAT%" echo echo   Useful commands: noca version  /  noca --help  /  noca router provider --help
>> "%NOCA_BAT%" echo echo.
>> "%NOCA_BAT%" echo wsl bash -lc "export PATH=$HOME/.local/bin:$PATH; export DOCKER_HOST=unix:///var/run/docker.sock; exec bash"

echo.
echo ============================================================================
echo   NVIDIA NOCA SETUP COMPLETE
echo ============================================================================
echo   NOCA repo          : %NOCA_REPO%
echo   Windows controllers: %NOCA_CTRL_DIR%
echo   WSL2 launcher      : Double-click %NOCA_BAT%
echo.
echo   Before your first NOCA run:
echo     1. Start Docker Desktop ^(enable WSL 2 engine + Ubuntu distro integration^)
echo     2. Open %NOCA_BAT% and check: noca version ^&^& docker info
echo     3. Configure a model provider ^(local Ollama via switch_ai_mode.bat local,
echo        or Gemini / OpenAI / Anthropic API^) via: noca router provider create
echo     4. See Quickstart: https://nvidia-noca.docs.buildwithfern.com/noca/docs/quickstart
echo ============================================================================
pause
exit /b 0

:: ============================================================================
:: Helper Subroutines
:: ============================================================================

:sync_noca_skills
set "NOCA_SKILL_SYNC=%NOCA_DIR%\sync_noca_skills.py"
type nul > "%NOCA_SKILL_SYNC%"
>> "%NOCA_SKILL_SYNC%" echo import pathlib, shutil, sys
>> "%NOCA_SKILL_SYNC%" echo repo = pathlib.Path(sys.argv[1])
>> "%NOCA_SKILL_SYNC%" echo targets = [pathlib.Path(p) for p in sys.argv[2:]]
>> "%NOCA_SKILL_SYNC%" echo skills = sorted({f.parent for f in repo.rglob("SKILL.md")})
>> "%NOCA_SKILL_SYNC%" echo if not skills:
>> "%NOCA_SKILL_SYNC%" echo     print("  No standalone SKILL.md folders found in repo.")
>> "%NOCA_SKILL_SYNC%" echo     raise SystemExit(0)
>> "%NOCA_SKILL_SYNC%" echo for t in targets:
>> "%NOCA_SKILL_SYNC%" echo     t.mkdir(parents=True, exist_ok=True)
>> "%NOCA_SKILL_SYNC%" echo     for sd in skills:
>> "%NOCA_SKILL_SYNC%" echo         shutil.copytree(sd, t / sd.name, dirs_exist_ok=True)
>> "%NOCA_SKILL_SYNC%" echo print(f"  Installed {len(skills)} NOCA skill(s) to agent skill directories.")
"%PY_EXE%" "%NOCA_SKILL_SYNC%" "%NOCA_REPO%" "%USERPROFILE%\.gemini\config\skills" "%USERPROFILE%\.gemini\antigravity\skills" "%USERPROFILE%\.claude\skills" "%USERPROFILE%\.codex\skills" "%USERPROFILE%\.cursor\skills"
exit /b 0

:install_noca_in_wsl
set "NOCA_SH=%NOCA_DIR%\install_noca_wsl.sh"
type nul > "%NOCA_SH%"
>> "%NOCA_SH%" echo # NVIDIA NOCA WSL2 installer
>> "%NOCA_SH%" echo set -e
>> "%NOCA_SH%" echo export PATH="$HOME/.local/bin:$PATH"
>> "%NOCA_SH%" echo export DOCKER_HOST="unix:///var/run/docker.sock"
>> "%NOCA_SH%" echo NOCA_TAG="%NOCA_TAG%"
>> "%NOCA_SH%" echo echo "  Installing NVIDIA NOCA ${NOCA_TAG} in WSL2..."
>> "%NOCA_SH%" echo curl -fsSL "https://github.com/NVIDIA/NOCA/releases/download/${NOCA_TAG}/install.sh" ^| NOCA_INSTALL_VERSION="${NOCA_TAG}" sh
>> "%NOCA_SH%" echo grep -q '\.local/bin' "$HOME/.bashrc" ^|^| echo 'export PATH="$HOME/.local/bin:$PATH"' ^>^> "$HOME/.bashrc"
>> "%NOCA_SH%" echo grep -q 'DOCKER_HOST' "$HOME/.bashrc" ^|^| echo 'export DOCKER_HOST="unix:///var/run/docker.sock"' ^>^> "$HOME/.bashrc"
>> "%NOCA_SH%" echo noca version
>> "%NOCA_SH%" echo if docker info ^>/dev/null 2^>^&1; then
>> "%NOCA_SH%" echo   echo "  WSL2 Docker: OK"
>> "%NOCA_SH%" echo else
>> "%NOCA_SH%" echo   echo "  [NOTE] Start Docker Desktop and enable WSL2 integration before running NOCA."
>> "%NOCA_SH%" echo fi
wsl bash -c "tr -d '\r' | bash" < "%NOCA_SH%"
if errorlevel 1 (
    echo   [WARN] WSL2 NOCA install hit an issue. Ensure curl and tar are installed in Ubuntu:
    echo          wsl sudo apt update ^&^& wsl sudo apt install -y curl tar lsof
    echo          and then re-run setup_noca.bat.
)
exit /b 0

:get_latest_noca_tag
for /f "usebackq delims=" %%T in (`powershell -NoProfile -Command "try { (Invoke-RestMethod 'https://api.github.com/repos/NVIDIA/NOCA/releases/latest').tag_name } catch { '' }"`) do set "NOCA_TAG=%%T"
exit /b 0

:download_win_controllers
set "REL_TAG=%~1"
set "OUT_DIR=%~2"
powershell -NoProfile -Command "$ErrorActionPreference='Stop'; try { $r=Invoke-RestMethod 'https://api.github.com/repos/NVIDIA/NOCA/releases/tags/%REL_TAG%'; $a=$r.assets | Where-Object { $_.name -like 'noca-controllers-windows-*.zip' } | Select-Object -First 1; if($a){ $zip=Join-Path '%OUT_DIR%' $a.name; if(-not (Test-Path $zip)){ Write-Host ('  Downloading ' + $a.name); Invoke-WebRequest $a.browser_download_url -OutFile $zip } else { Write-Host ('  Already downloaded: ' + $a.name) }; Write-Host '  Extracting Windows controllers...'; Expand-Archive -Path $zip -DestinationPath '%OUT_DIR%' -Force; Write-Host '  Extracted to %OUT_DIR%' } else { Write-Host '  [NOTE] No Windows controller zip found in release %REL_TAG%.' } } catch { Write-Host ('  [WARN] Controller download failed: ' + $_.Exception.Message) }"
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
