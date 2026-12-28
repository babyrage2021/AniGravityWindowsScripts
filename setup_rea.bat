@echo off
setlocal EnableExtensions EnableDelayedExpansion

title REA (Reverse Engineer Anything) Setup (Windows)

echo ============================================================================
echo   REA: Reverse Engineer Anything (morluto/rea) Setup (Windows)
echo ============================================================================
echo.
echo Official repo : https://github.com/morluto/rea ^(MIT^)
echo Official npm  : rea-agents
echo.
echo System tools ^(Git, Node.js LTS, optional OpenJDK 21^) install to default
echo Windows locations via winget. REA files ^& optional Ghidra live in:
echo   G:\AI Stuff\REA
echo.

set "BASE_DIR=G:\AI Stuff"
if not "%~1"=="" set "BASE_DIR=%~1"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"

set "REA_DIR=%BASE_DIR%\REA"
set "REA_REPO=%REA_DIR%\repo"
set "GHIDRA_ROOT=%REA_DIR%\ghidra"

for %%D in ("%BASE_DIR%") do set "TARGET_DRIVE=%%~dD"
if not exist "%TARGET_DRIVE%\" (
    echo [ERROR] Drive %TARGET_DRIVE% was not found. Connect %TARGET_DRIVE% or pass a custom path.
    pause
    exit /b 1
)

for %%F in ("%BASE_DIR%" "%REA_DIR%") do (
    if not exist "%%~F" mkdir "%%~F"
    if not exist "%%~F" (
        echo [ERROR] Could not create directory: %%~F
        pause
        exit /b 1
    )
)

:: ----------------------------------------------------------------------------
:: Step 1: Check Prerequisites (Git, Node.js LTS)
:: ----------------------------------------------------------------------------
echo [1/5] Checking prerequisites ^(Git, Node.js LTS^)...

set "HAS_WINGET=1"
where winget >nul 2>&1
if errorlevel 1 set "HAS_WINGET=0"

where git >nul 2>&1
if errorlevel 1 (
    if exist "C:\Program Files\Git\cmd\git.exe" (
        set "PATH=C:\Program Files\Git\cmd;%PATH%"
    ) else (
        if "%HAS_WINGET%"=="1" (
            echo   Installing Git via winget...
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

where node >nul 2>&1
if errorlevel 1 (
    if "%HAS_WINGET%"=="1" (
        echo   Installing Node.js LTS via winget...
        winget install --id OpenJS.NodeJS.LTS -e --source winget --accept-package-agreements --accept-source-agreements
        call :refresh_path
    )
)
where node >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Node.js LTS is required. Install from https://nodejs.org/ and re-run.
    pause
    exit /b 1
)
echo   Git     : OK
echo   Node.js : OK
node --version
echo.

:: ----------------------------------------------------------------------------
:: Step 2: Clone Official morluto/rea Repo & Install rea-agents CLI/MCP
:: ----------------------------------------------------------------------------
echo [2/5] Installing official morluto/rea repo ^& rea-agents npm package...

if exist "%REA_REPO%\.git" (
    echo   Updating morluto/rea...
    git -C "%REA_REPO%" pull --ff-only
) else (
    echo   Cloning https://github.com/morluto/rea.git...
    git clone --depth 1 https://github.com/morluto/rea.git "%REA_REPO%"
)

echo   Installing rea-agents@latest globally via npm...
call npm install -g rea-agents@latest
call :refresh_path
echo.

:: ----------------------------------------------------------------------------
:: Step 3: Optional Native Binary Backend (OpenJDK 21 + Official NSA Ghidra)
:: ----------------------------------------------------------------------------
echo [3/5] Optional: Install OpenJDK 21 + NSA Ghidra for native .exe/.dll decompilation?
echo       ^(JS/Web/Electron/APK/.NET inspection works without Ghidra.^)
echo.
set "WANT_GHIDRA=n"
if /i "%~2"=="--with-ghidra" set "WANT_GHIDRA=y"
if /i not "%~2"=="--with-ghidra" (
    if /i not "%~2"=="--skip-ghidra" (
        set /p "WANT_GHIDRA=Install OpenJDK 21 + NSA Ghidra now? [y/N]: "
    )
)
if /i "%WANT_GHIDRA%"=="y" call :install_ghidra
echo.

:: ----------------------------------------------------------------------------
:: Step 4: Sync Official REA Skills to Antigravity & Other Agents
:: ----------------------------------------------------------------------------
echo [4/5] Syncing official REA skills to Antigravity ^& other agents...

call :find_python
if defined PY_EXE call :sync_rea_skills
echo.

:: ----------------------------------------------------------------------------
:: Step 5: Run Official Interactive REA Agent Setup Wizard + Create Helper
:: ----------------------------------------------------------------------------
echo [5/5] Creating helper launcher ^& running official REA setup wizard...

set "REA_HELP=%REA_DIR%\rea_setup_and_check.bat"
type nul > "%REA_HELP%"
>> "%REA_HELP%" echo @echo off
>> "%REA_HELP%" echo title REA Setup and Readiness Check
>> "%REA_HELP%" echo cd /d "%REA_DIR%"
>> "%REA_HELP%" echo call npx -y rea-agents@latest setup
>> "%REA_HELP%" echo pause
echo   Created: %REA_HELP%
echo.
echo   Launching official REA setup wizard ^(choose Antigravity when prompted^)...
echo   ^(You can re-run %REA_HELP% anytime to update or add another agent.^)
echo.

pushd "%REA_DIR%"
call npx -y rea-agents@latest setup
popd

echo.
echo ============================================================================
echo   REA SETUP COMPLETE
echo ============================================================================
echo   REA folder     : %REA_DIR%
echo   Official repo  : %REA_REPO%
echo   Re-run wizard  : %REA_HELP%
echo   Restart Antigravity once so it loads the new REA MCP server ^& skill.
echo ============================================================================
pause
exit /b 0

:: ============================================================================
:: Helper Subroutines
:: ============================================================================

:install_ghidra
where java >nul 2>&1
if errorlevel 1 (
    if "%HAS_WINGET%"=="1" (
        echo   Installing Adoptium Temurin OpenJDK 21 via winget...
        winget install --id EclipseAdoptium.Temurin.21.JDK -e --source winget --accept-package-agreements --accept-source-agreements
        call :refresh_path
    ) else (
        echo   [WARN] Install OpenJDK 21 from https://adoptium.net/ to run Ghidra.
    )
) else (
    echo   Java: OK
)
if not exist "%GHIDRA_ROOT%" mkdir "%GHIDRA_ROOT%"
echo   Checking latest official NSA Ghidra release on GitHub...
powershell -NoProfile -Command "$ErrorActionPreference='Stop'; try { $r=Invoke-RestMethod 'https://api.github.com/repos/NationalSecurityAgency/ghidra/releases/latest'; $a=$r.assets | Where-Object { $_.name -like 'ghidra_*_PUBLIC_*.zip' } | Select-Object -First 1; if($a){ $zip=Join-Path '%GHIDRA_ROOT%' $a.name; if(-not (Test-Path $zip)){ Write-Host ('  Downloading ' + $a.name); curl.exe -L -C - -o $zip $a.browser_download_url }; Write-Host '  Extracting Ghidra...'; tar -xf $zip -C '%GHIDRA_ROOT%'; $dir=Get-ChildItem '%GHIDRA_ROOT%' -Directory | Where-Object { $_.Name -like 'ghidra_*' } | Select-Object -First 1; if($dir){ [Environment]::SetEnvironmentVariable('GHIDRA_INSTALL_DIR', $dir.FullName, 'User'); Write-Host ('  Set GHIDRA_INSTALL_DIR=' + $dir.FullName) } } } catch { Write-Host ('  [WARN] Ghidra download failed: ' + $_.Exception.Message) }"
exit /b 0

:sync_rea_skills
set "REA_SKILL_SYNC=%REA_DIR%\sync_rea_skills.py"
type nul > "%REA_SKILL_SYNC%"
>> "%REA_SKILL_SYNC%" echo import pathlib, shutil, sys
>> "%REA_SKILL_SYNC%" echo repo = pathlib.Path(sys.argv[1])
>> "%REA_SKILL_SYNC%" echo targets = [pathlib.Path(p) for p in sys.argv[2:]]
>> "%REA_SKILL_SYNC%" echo skills = sorted({f.parent for f in repo.rglob("SKILL.md")})
>> "%REA_SKILL_SYNC%" echo if not skills:
>> "%REA_SKILL_SYNC%" echo     print("  No standalone SKILL.md folders found in repo (REA wizard installs agent skills directly).")
>> "%REA_SKILL_SYNC%" echo     raise SystemExit(0)
>> "%REA_SKILL_SYNC%" echo for t in targets:
>> "%REA_SKILL_SYNC%" echo     t.mkdir(parents=True, exist_ok=True)
>> "%REA_SKILL_SYNC%" echo     for sd in skills:
>> "%REA_SKILL_SYNC%" echo         shutil.copytree(sd, t / sd.name, dirs_exist_ok=True)
>> "%REA_SKILL_SYNC%" echo print(f"  Synced {len(skills)} REA skill(s) to Antigravity/Claude/Codex/Cursor.")
"%PY_EXE%" "%REA_SKILL_SYNC%" "%REA_REPO%" "%USERPROFILE%\.gemini\config\skills" "%USERPROFILE%\.gemini\antigravity\skills" "%USERPROFILE%\.claude\skills" "%USERPROFILE%\.codex\skills" "%USERPROFILE%\.cursor\skills"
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
