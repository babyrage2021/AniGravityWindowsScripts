@echo off
setlocal EnableExtensions EnableDelayedExpansion

title Blender Skills (94 Specialist MCP Skills) Setup (Windows)

echo ============================================================================
echo   Blender Skills (arjun988/blender-skills - 94 Specialist MCP Skills)
echo ============================================================================
echo.
echo Repo   : https://github.com/arjun988/blender-skills
echo Target : G:\AI Stuff\GameDevStudio\skills\blender-skills
echo.

set "BASE_DIR=G:\AI Stuff"
if not "%~1"=="" set "BASE_DIR=%~1"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"

set "STUDIO_DIR=%BASE_DIR%\GameDevStudio"
set "SKILLS_REPO=%STUDIO_DIR%\skills\blender-skills"

for %%D in ("%BASE_DIR%") do set "TARGET_DRIVE=%%~dD"
if not exist "%TARGET_DRIVE%\" (
    echo [ERROR] Drive %TARGET_DRIVE% was not found. Connect %TARGET_DRIVE% or pass a custom path.
    pause
    exit /b 1
)

for %%F in ("%BASE_DIR%" "%STUDIO_DIR%" "%STUDIO_DIR%\skills") do (
    if not exist "%%~F" mkdir "%%~F"
    if not exist "%%~F" (
        echo [ERROR] Could not create directory: %%~F
        pause
        exit /b 1
    )
)

:: ----------------------------------------------------------------------------
:: Step 1: Check Git & Python
:: ----------------------------------------------------------------------------
echo [1/4] Checking Git ^& Python...

where git >nul 2>&1
if errorlevel 1 (
    if exist "C:\Program Files\Git\cmd\git.exe" (
        set "PATH=C:\Program Files\Git\cmd;%PATH%"
    ) else (
        where winget >nul 2>&1
        if not errorlevel 1 (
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

call :find_python
if not defined PY_EXE (
    echo [ERROR] Python is required to install skills/MCP config. Run setup_warp_and_nanolize.bat first.
    pause
    exit /b 1
)
echo   Git    : OK
echo   Python : %PY_EXE%
echo.

:: ----------------------------------------------------------------------------
:: Step 2: Clone / Update arjun988/blender-skills
:: ----------------------------------------------------------------------------
echo [2/4] Downloading arjun988/blender-skills...

if exist "%SKILLS_REPO%\.git" (
    echo   Updating existing checkout at "%SKILLS_REPO%"...
    git -C "%SKILLS_REPO%" pull --ff-only
) else (
    echo   Cloning https://github.com/arjun988/blender-skills.git...
    git clone --depth 1 https://github.com/arjun988/blender-skills.git "%SKILLS_REPO%"
    if errorlevel 1 (
        echo [ERROR] Failed to clone arjun988/blender-skills.
        pause
        exit /b 1
    )
)

:: Ensure Antigravity global mcp_config.json has blender MCP server wired
call :wire_blender_mcp
echo.

:: ----------------------------------------------------------------------------
:: Step 3: Create Per-Project Helper (Drag-and-Drop Any Project Folder)
:: ----------------------------------------------------------------------------
echo [3/4] Creating per-project helper script...

set "PROJ_HELPER=%STUDIO_DIR%\add_blender_skills_to_project.bat"
type nul > "%PROJ_HELPER%"
>> "%PROJ_HELPER%" echo @echo off
>> "%PROJ_HELPER%" echo setlocal
>> "%PROJ_HELPER%" echo set "PROJ_DIR=%%~1"
>> "%PROJ_HELPER%" echo if "%%PROJ_DIR%%"=="" set /p "PROJ_DIR=Enter path to your 3D/Blender project folder: "
>> "%PROJ_HELPER%" echo if "%%PROJ_DIR%%"=="" exit /b 1
>> "%PROJ_HELPER%" echo if "%%PROJ_DIR:~-1%%"=="\" set "PROJ_DIR=%%PROJ_DIR:~0,-1%%"
>> "%PROJ_HELPER%" echo if not exist "%%PROJ_DIR%%" (
>> "%PROJ_HELPER%" echo     echo [ERROR] Folder not found: %%PROJ_DIR%%
>> "%PROJ_HELPER%" echo     pause
>> "%PROJ_HELPER%" echo     exit /b 1
>> "%PROJ_HELPER%" echo )
>> "%PROJ_HELPER%" echo "%PY_EXE%" "%STUDIO_DIR%\install_blender_skills.py" project "%SKILLS_REPO%" "%%PROJ_DIR%%"
>> "%PROJ_HELPER%" echo pause

:: Write the Python skill installer helper
set "PY_HELPER=%STUDIO_DIR%\install_blender_skills.py"
type nul > "%PY_HELPER%"
>> "%PY_HELPER%" echo import pathlib, shutil, sys
>> "%PY_HELPER%" echo mode = sys.argv[1]
>> "%PY_HELPER%" echo repo = pathlib.Path(sys.argv[2])
>> "%PY_HELPER%" echo roots = [repo / ".claude" / "skills", repo / "skills", repo]
>> "%PY_HELPER%" echo src_root = next((r for r in roots if r.exists() and list(r.rglob("SKILL.md"))), repo)
>> "%PY_HELPER%" echo skill_dirs = sorted({f.parent for f in src_root.rglob("SKILL.md")})
>> "%PY_HELPER%" echo ref_dir = src_root / "references"
>> "%PY_HELPER%" echo print(f"  Discovered {len(skill_dirs)} Blender skill(s) in {src_root}")
>> "%PY_HELPER%" echo.
>> "%PY_HELPER%" echo def copy_all(dest_skills: pathlib.Path):
>> "%PY_HELPER%" echo     dest_skills.mkdir(parents=True, exist_ok=True)
>> "%PY_HELPER%" echo     for sd in skill_dirs:
>> "%PY_HELPER%" echo         shutil.copytree(sd, dest_skills / sd.name, dirs_exist_ok=True)
>> "%PY_HELPER%" echo     if ref_dir.exists():
>> "%PY_HELPER%" echo         shutil.copytree(ref_dir, dest_skills / "references", dirs_exist_ok=True)
>> "%PY_HELPER%" echo.
>> "%PY_HELPER%" echo def install_router(dest_skills: pathlib.Path):
>> "%PY_HELPER%" echo     dest_skills.mkdir(parents=True, exist_ok=True)
>> "%PY_HELPER%" echo     directors = [sd for sd in skill_dirs if "director" in sd.name.lower()]
>> "%PY_HELPER%" echo     target = directors[0] if directors else (skill_dirs[0] if skill_dirs else None)
>> "%PY_HELPER%" echo     if not target:
>> "%PY_HELPER%" echo         print("  [WARN] No SKILL.md found in repository.")
>> "%PY_HELPER%" echo         return
>> "%PY_HELPER%" echo     dst = dest_skills / target.name
>> "%PY_HELPER%" echo     shutil.copytree(target, dst, dirs_exist_ok=True)
>> "%PY_HELPER%" echo     skill_md = dst / "SKILL.md"
>> "%PY_HELPER%" echo     note = f"\n\n## Local Specialist Skills Path\nAll {len(skill_dirs)} specialist sub-skills and references are stored locally at:\n`{src_root}`\nRead the matching specialist `skill-name/SKILL.md` file from that directory on demand.\n"
>> "%PY_HELPER%" echo     txt = skill_md.read_text(encoding="utf-8")
>> "%PY_HELPER%" echo     if "## Local Specialist Skills Path" not in txt:
>> "%PY_HELPER%" echo         skill_md.write_text(txt.rstrip() + note, encoding="utf-8")
>> "%PY_HELPER%" echo     print(f"  Installed router skill '{target.name}' -> {dst}")
>> "%PY_HELPER%" echo.
>> "%PY_HELPER%" echo if mode == "router":
>> "%PY_HELPER%" echo     for p in sys.argv[3:]:
>> "%PY_HELPER%" echo         install_router(pathlib.Path(p))
>> "%PY_HELPER%" echo elif mode == "global":
>> "%PY_HELPER%" echo     for p in sys.argv[3:]:
>> "%PY_HELPER%" echo         d = pathlib.Path(p)
>> "%PY_HELPER%" echo         copy_all(d)
>> "%PY_HELPER%" echo         print(f"  Installed all {len(skill_dirs)} skills -> {d}")
>> "%PY_HELPER%" echo elif mode == "project":
>> "%PY_HELPER%" echo     proj = pathlib.Path(sys.argv[3])
>> "%PY_HELPER%" echo     for sub in (proj / ".agents" / "skills", proj / ".claude" / "skills"):
>> "%PY_HELPER%" echo         copy_all(sub)
>> "%PY_HELPER%" echo         print(f"  Installed all {len(skill_dirs)} skills -> {sub}")
echo   Created: %PROJ_HELPER%
echo.

:: ----------------------------------------------------------------------------
:: Step 4: Choose Installation Scope
:: ----------------------------------------------------------------------------
echo [4/4] Choose how to install the 94 Blender skills:
echo.
echo   [1] Router Only Globally ^(RECOMMENDED - installs blender-director globally
echo       pointing to all 94 skills on disk; zero prompt/context bloat^) [DEFAULT]
echo   [2] Per-Project Only ^(no global skills; drag-and-drop any 3D project folder
echo       onto add_blender_skills_to_project.bat when needed^)
echo   [3] All 94 Skills Globally ^(adds all 94 skills to every chat - heavier context,
echo       not recommended if using local 14B/20B Ollama models^)
echo.

set "INSTALL_MODE=1"
if /i "%~2"=="--router" set "INSTALL_MODE=1" & goto :apply_mode
if /i "%~2"=="--project" set "INSTALL_MODE=2" & goto :apply_mode
if /i "%~2"=="--global" set "INSTALL_MODE=3" & goto :apply_mode
set /p "INSTALL_MODE=Select option [1-3] (press Enter for 1): "
if "%INSTALL_MODE%"=="" set "INSTALL_MODE=1"

:apply_mode
if "%INSTALL_MODE%"=="1" (
    "%PY_EXE%" "%PY_HELPER%" router "%SKILLS_REPO%" "%USERPROFILE%\.gemini\config\skills" "%USERPROFILE%\.gemini\antigravity\skills" "%USERPROFILE%\.claude\skills" "%USERPROFILE%\.codex\skills" "%USERPROFILE%\.cursor\skills"
)
if "%INSTALL_MODE%"=="2" (
    echo   Skipping global install. Drag any 3D project folder onto:
    echo     %PROJ_HELPER%
)
if "%INSTALL_MODE%"=="3" (
    "%PY_EXE%" "%PY_HELPER%" global "%SKILLS_REPO%" "%USERPROFILE%\.gemini\config\skills" "%USERPROFILE%\.gemini\antigravity\skills" "%USERPROFILE%\.claude\skills" "%USERPROFILE%\.codex\skills" "%USERPROFILE%\.cursor\skills"
)

echo.
echo ============================================================================
echo   BLENDER SKILLS SETUP COMPLETE
echo ============================================================================
echo   Full 94-skill repo : %SKILLS_REPO%
echo   Per-project helper : %PROJ_HELPER%
echo   Antigravity MCP    : %USERPROFILE%\.gemini\config\mcp_config.json ^(blender^)
echo.
echo   Remember: In Blender 4.5 LTS, press N -^> BlenderMCP tab -^> Connect
echo   so Antigravity / OpenCode can drive Blender directly.
echo ============================================================================
pause
exit /b 0

:: ============================================================================
:: Helper Subroutines
:: ============================================================================

:wire_blender_mcp
set "AGY_MCP_CFG=%USERPROFILE%\.gemini\config\mcp_config.json"
"%PY_EXE%" -c "import json, pathlib, sys; p=pathlib.Path(sys.argv[1]); p.parent.mkdir(parents=True, exist_ok=True); d=json.loads(p.read_text(encoding='utf-8')) if p.exists() and p.read_text(encoding='utf-8').strip() else {}; d.setdefault('mcpServers', {}).setdefault('blender', {'command': 'uvx', 'args': ['mcp-for-blender']}); p.write_text(json.dumps(d, indent=2) + '\n', encoding='utf-8'); print('  Verified Antigravity Blender MCP:', p)" "%AGY_MCP_CFG%"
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
