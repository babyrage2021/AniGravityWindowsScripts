@echo off
setlocal EnableExtensions EnableDelayedExpansion

title NVIDIA SkillSpector (Agent Skill Security Scanner) Setup (Windows)

echo ============================================================================
echo   NVIDIA SkillSpector - Agent Skill Security Scanner Setup (Windows)
echo ============================================================================
echo.
echo Repo   : https://github.com/NVIDIA/SkillSpector ^(Apache 2.0^)
echo Purpose: Scans Antigravity/Claude/Codex/Cursor skills for prompt injection,
echo          data exfiltration, dangerous code, YARA, CVEs, and MCP poisoning.
echo.
echo Helper scripts ^& reports live in: G:\AI Stuff\SkillSpector
echo.

set "BASE_DIR=G:\AI Stuff"
if not "%~1"=="" set "BASE_DIR=%~1"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"

set "MODELS_DIR=%BASE_DIR%\Models 2"
if not "%~2"=="" set "MODELS_DIR=%~2"
if "%MODELS_DIR:~-1%"=="\" set "MODELS_DIR=%MODELS_DIR:~0,-1%"

set "SS_DIR=%BASE_DIR%\SkillSpector"
set "SS_REPORTS=%SS_DIR%\reports"

for %%D in ("%BASE_DIR%") do set "TARGET_DRIVE=%%~dD"
if not exist "%TARGET_DRIVE%\" (
    echo [ERROR] Drive %TARGET_DRIVE% was not found. Connect %TARGET_DRIVE% or pass a custom path.
    pause
    exit /b 1
)

for %%F in ("%BASE_DIR%" "%SS_DIR%" "%SS_REPORTS%" "%MODELS_DIR%" "%MODELS_DIR%\pip-cache" "%MODELS_DIR%\uv-cache") do (
    if not exist "%%~F" mkdir "%%~F"
    if not exist "%%~F" (
        echo [ERROR] Could not create directory: %%~F
        pause
        exit /b 1
    )
)

set "PIP_CACHE_DIR=%MODELS_DIR%\pip-cache"
set "UV_CACHE_DIR=%MODELS_DIR%\uv-cache"

:: ----------------------------------------------------------------------------
:: Step 1: Install NVIDIA SkillSpector (Python 3.12 via uv or dedicated venv)
:: ----------------------------------------------------------------------------
echo [1/3] Installing NVIDIA SkillSpector ^(Python 3.12 with prebuilt YARA wheels^)...

set "SS_EXE="
set "HAS_WINGET=1"
where winget >nul 2>&1
if errorlevel 1 set "HAS_WINGET=0"

if exist "%USERPROFILE%\.local\bin\uv.exe" set "PATH=%USERPROFILE%\.local\bin;%PATH%"
where uv >nul 2>&1
if errorlevel 1 (
    if "%HAS_WINGET%"=="1" (
        echo   Installing uv via winget...
        winget install --id astral-sh.uv -e --source winget --accept-package-agreements --accept-source-agreements
        call :refresh_path
        if exist "%USERPROFILE%\.local\bin\uv.exe" set "PATH=%USERPROFILE%\.local\bin;%PATH%"
    )
)

where uv >nul 2>&1
if not errorlevel 1 (
    echo   Installing skillspector via uv tool ^(Python 3.12^)...
    uv tool install --upgrade --python 3.12 skillspector
    call :find_skillspector
)

if not defined SS_EXE call :install_skillspector_venv

if not defined SS_EXE (
    echo [ERROR] Failed to install skillspector. Ensure Python 3.12 or uv is available.
    pause
    exit /b 1
)

echo   SkillSpector: %SS_EXE%
"%SS_EXE%" --version
echo.

:: ----------------------------------------------------------------------------
:: Step 2: Create 1-Click Audit Scripts (Audit All Installed + Pre-Install Check)
:: ----------------------------------------------------------------------------
echo [2/3] Creating 1-click security scan scripts in "%SS_DIR%"...

:: Python batch scanner helper
set "AUDIT_PY=%SS_DIR%\audit_installed_skills.py"
type nul > "%AUDIT_PY%"
>> "%AUDIT_PY%" echo import datetime, pathlib, subprocess, sys
>> "%AUDIT_PY%" echo ss_exe = sys.argv[1]
>> "%AUDIT_PY%" echo report_dir = pathlib.Path(sys.argv[2])
>> "%AUDIT_PY%" echo extra_args = sys.argv[3:]
>> "%AUDIT_PY%" echo home = pathlib.Path.home()
>> "%AUDIT_PY%" echo roots = [
>> "%AUDIT_PY%" echo     home / ".gemini" / "config" / "skills",
>> "%AUDIT_PY%" echo     home / ".claude" / "skills",
>> "%AUDIT_PY%" echo     home / ".codex" / "skills",
>> "%AUDIT_PY%" echo     home / ".cursor" / "skills",
>> "%AUDIT_PY%" echo ]
>> "%AUDIT_PY%" echo seen = {}
>> "%AUDIT_PY%" echo for r in roots:
>> "%AUDIT_PY%" echo     if not r.exists():
>> "%AUDIT_PY%" echo         continue
>> "%AUDIT_PY%" echo     for md in sorted(r.rglob("SKILL.md")):
>> "%AUDIT_PY%" echo         sd = md.parent
>> "%AUDIT_PY%" echo         seen.setdefault(sd.name, sd)
>> "%AUDIT_PY%" echo if not seen:
>> "%AUDIT_PY%" echo     print("No installed SKILL.md folders found.")
>> "%AUDIT_PY%" echo     raise SystemExit(0)
>> "%AUDIT_PY%" echo report_dir.mkdir(parents=True, exist_ok=True)
>> "%AUDIT_PY%" echo stamp = datetime.datetime.now().strftime("%%Y%%m%%d_%%H%%M%%S")
>> "%AUDIT_PY%" echo summary_path = report_dir / f"skill_audit_{stamp}.md"
>> "%AUDIT_PY%" echo sections = [f"# NVIDIA SkillSpector Audit ({stamp})\n\nScanned {len(seen)} unique installed skills.\n"]
>> "%AUDIT_PY%" echo flagged = []
>> "%AUDIT_PY%" echo for idx, (name, sd) in enumerate(sorted(seen.items()), 1):
>> "%AUDIT_PY%" echo     print(f"[{idx}/{len(seen)}] Scanning {name} ({sd})...")
>> "%AUDIT_PY%" echo     cmd = [ss_exe, "scan", str(sd), "--no-llm", "--format", "markdown"] + extra_args
>> "%AUDIT_PY%" echo     proc = subprocess.run(cmd, capture_output=True, text=True)
>> "%AUDIT_PY%" echo     out = (proc.stdout or "").strip() or (proc.stderr or "").strip()
>> "%AUDIT_PY%" echo     sections.append(f"## {name}\nPath: `{sd}` (exit={proc.returncode})\n\n{out}\n")
>> "%AUDIT_PY%" echo     if proc.returncode:
>> "%AUDIT_PY%" echo         flagged.append((name, proc.returncode))
>> "%AUDIT_PY%" echo         print(f"  [REVIEW] {name} returned code {proc.returncode}")
>> "%AUDIT_PY%" echo summary_path.write_text("\n---\n\n".join(sections), encoding="utf-8")
>> "%AUDIT_PY%" echo print(f"\nFull audit report saved to: {summary_path}")
>> "%AUDIT_PY%" echo print(f"Flagged/non-zero skills: {len(flagged)}")
>> "%AUDIT_PY%" echo for n, c in flagged:
>> "%AUDIT_PY%" echo     print(f"  - {n} (exit={c})")

call :find_python

set "SCAN_ALL_BAT=%SS_DIR%\scan_all_my_skills.bat"
type nul > "%SCAN_ALL_BAT%"
>> "%SCAN_ALL_BAT%" echo @echo off
>> "%SCAN_ALL_BAT%" echo title NVIDIA SkillSpector - Audit All Installed Agent Skills
>> "%SCAN_ALL_BAT%" echo "%PY_EXE%" "%AUDIT_PY%" "%SS_EXE%" "%SS_REPORTS%" %%*
>> "%SCAN_ALL_BAT%" echo pause

set "SCAN_ONE_BAT=%SS_DIR%\scan_skill_before_install.bat"
type nul > "%SCAN_ONE_BAT%"
>> "%SCAN_ONE_BAT%" echo @echo off
>> "%SCAN_ONE_BAT%" echo title NVIDIA SkillSpector - Scan Skill Before Install
>> "%SCAN_ONE_BAT%" echo set "TARGET=%%~1"
>> "%SCAN_ONE_BAT%" echo if "%%TARGET%%"=="" set /p "TARGET=Enter skill folder, zip, or GitHub URL to scan: "
>> "%SCAN_ONE_BAT%" echo if "%%TARGET%%"=="" exit /b 1
>> "%SCAN_ONE_BAT%" echo "%SS_EXE%" scan "%%TARGET%%" --no-llm
>> "%SCAN_ONE_BAT%" echo pause

echo   Created: %SCAN_ALL_BAT%
echo   Created: %SCAN_ONE_BAT%
echo.

:: ----------------------------------------------------------------------------
:: Step 3: Optional Immediate Static Audit of Installed Skills
:: ----------------------------------------------------------------------------
echo [3/3] Ready to scan all currently installed skills ^(static --no-llm scan, no API key needed^).
set "RUN_NOW=y"
if /i "%~3"=="--no-scan" set "RUN_NOW=n"
if /i not "%~3"=="--no-scan" (
    set /p "RUN_NOW=Run full audit of your installed skills right now? [Y/n]: "
)
if "%RUN_NOW%"=="" set "RUN_NOW=y"
if /i "%RUN_NOW%"=="y" (
    "%PY_EXE%" "%AUDIT_PY%" "%SS_EXE%" "%SS_REPORTS%"
)

echo.
echo ============================================================================
echo   NVIDIA SKILLSPECTOR SETUP COMPLETE
echo ============================================================================
echo   CLI binary       : %SS_EXE%
echo   Audit all skills : Double-click %SCAN_ALL_BAT%
echo   Pre-install scan : Drag-and-drop folder/URL onto %SCAN_ONE_BAT%
echo   Audit reports    : %SS_REPORTS%
echo ============================================================================
pause
exit /b 0

:: ============================================================================
:: Helper Subroutines
:: ============================================================================

:install_skillspector_venv
call :find_python
if not defined PY_EXE exit /b 1
set "SS_VENV=%SS_DIR%\venv-skillspector"
if not exist "%SS_VENV%\Scripts\python.exe" (
    echo   Creating Python 3.12 venv at "%SS_VENV%"...
    "%PY_EXE%" -m venv "%SS_VENV%"
)
"%SS_VENV%\Scripts\python.exe" -m pip install --upgrade pip
"%SS_VENV%\Scripts\pip.exe" install --upgrade skillspector
if exist "%SS_VENV%\Scripts\skillspector.exe" set "SS_EXE=%SS_VENV%\Scripts\skillspector.exe"
exit /b 0

:find_skillspector
set "SS_EXE="
for /f "usebackq delims=" %%S in (`where skillspector 2^>nul`) do if not defined SS_EXE set "SS_EXE=%%S"
if defined SS_EXE exit /b 0
if exist "%USERPROFILE%\.local\bin\skillspector.exe" set "SS_EXE=%USERPROFILE%\.local\bin\skillspector.exe"
if defined SS_EXE exit /b 0
if exist "%SS_DIR%\venv-skillspector\Scripts\skillspector.exe" set "SS_EXE=%SS_DIR%\venv-skillspector\Scripts\skillspector.exe"
exit /b 0

:find_python
set "PY_EXE="
for %%V in (3.12 3.13 3.11) do (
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
