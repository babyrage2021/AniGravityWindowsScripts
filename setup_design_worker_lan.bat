@echo off
setlocal EnableExtensions EnableDelayedExpansion

title Main PC Design Worker LAN Bridge Setup (Windows RTX 4080)

echo ============================================================================
echo   Main PC Design Worker LAN Bridge Setup (Windows RTX 4080)
echo ============================================================================
echo.
echo Sets up this Windows RTX 4080 PC as a secure LAN Design Worker for your
echo Home Theater PC ^(Antigravity Manager^) over encrypted SSH tunneling:
echo   - Enables Windows built-in OpenSSH Server ^(TCP 22 on Private LAN only^)
echo   - Optionally installs your Home Theater PC SSH public key ^(passwordless^)
echo   - Creates G:\AI Stuff\start_design_worker.bat ^(Blender 4.5 + ComfyUI^)
echo.

:: Check for Administrator privileges (required for OpenSSH Server + firewall)
net session >nul 2>&1
if errorlevel 1 (
    echo [ERROR] Please right-click setup_design_worker_lan.bat and select
    echo         "Run as administrator" so Windows OpenSSH Server can be enabled.
    pause
    exit /b 1
)

set "BASE_DIR=G:\AI Stuff"
if not "%~1"=="" set "BASE_DIR=%~1"
if "%BASE_DIR:~-1%"=="\" set "BASE_DIR=%BASE_DIR:~0,-1%"

if not exist "%BASE_DIR%" mkdir "%BASE_DIR%" >nul 2>&1

:: ----------------------------------------------------------------------------
:: Step 1: Install & Start OpenSSH Server (Windows Capability -> winget fallback)
:: ----------------------------------------------------------------------------
echo [1/4] Enabling OpenSSH Server ^(sshd^)...

powershell -NoProfile -Command "if (-not (Get-Service sshd -ErrorAction SilentlyContinue)) { $cap = Get-WindowsCapability -Online | Where-Object Name -like 'OpenSSH.Server*'; if ($cap -and $cap.State -ne 'Installed') { Write-Host '  Trying Windows Optional Feature (OpenSSH.Server)...'; try { Add-WindowsCapability -Online -Name $cap.Name -ErrorAction Stop | Out-Null } catch { Write-Host ('  [NOTE] Windows Optional Feature failed: ' + $_.Exception.Message) } } }"

powershell -NoProfile -Command "if (Get-Service sshd -ErrorAction SilentlyContinue) { exit 0 } else { exit 1 }"
if errorlevel 1 (
    echo   Windows capability did not register sshd -- installing Microsoft.OpenSSH.Preview via winget...
    winget install --id Microsoft.OpenSSH.Preview -e --source winget --accept-package-agreements --accept-source-agreements --override "ADDLOCAL=Server"
    if exist "C:\Program Files\OpenSSH\install-sshd.ps1" (
        powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Program Files\OpenSSH\install-sshd.ps1"
    )
)

powershell -NoProfile -Command "if (Get-Service sshd -ErrorAction SilentlyContinue) { Set-Service -Name sshd -StartupType Automatic; Start-Service sshd; Write-Host '  sshd service:' (Get-Service sshd).Status } else { Write-Host '  [ERROR] sshd service still not found. Install OpenSSH Server via Settings -> System -> Optional features.' }"

:: Allow TCP 22 on Private LAN profile only
powershell -NoProfile -Command "$rule = Get-NetFirewallRule -Name 'OpenSSH-Server-In-TCP-LAN' -ErrorAction SilentlyContinue; if (-not $rule) { New-NetFirewallRule -Name 'OpenSSH-Server-In-TCP-LAN' -DisplayName 'OpenSSH Server (Private LAN)' -Enabled True -Direction Inbound -Protocol TCP -Action Allow -LocalPort 22 -Profile Private | Out-Null; Write-Host '  Firewall rule created (TCP 22, Private LAN only).' } else { Write-Host '  Firewall rule already active.' }"
echo.

:: ----------------------------------------------------------------------------
:: Step 2: Optional Passwordless SSH Public Key Setup (from Home Theater PC)
:: ----------------------------------------------------------------------------
echo [2/4] Optional: Add Home Theater PC SSH public key for passwordless access
echo       ^(On Home Theater PC run: ./connect_main_pc.sh setup  to print the key^)
echo.
set "PUBKEY="
set /p "PUBKEY=Paste ssh-ed25519 public key (or press Enter to skip for now): "
if not "%PUBKEY%"=="" call :install_ssh_pubkey
echo.

:: ----------------------------------------------------------------------------
:: Step 3: Create G:\AI Stuff\start_design_worker.bat
:: ----------------------------------------------------------------------------
echo [3/4] Creating 1-click Design Worker launcher ^(%BASE_DIR%\start_design_worker.bat^)...

call :find_blender
set "WORKER_BAT=%BASE_DIR%\start_design_worker.bat"
type nul > "%WORKER_BAT%"
>> "%WORKER_BAT%" echo @echo off
>> "%WORKER_BAT%" echo title RTX 4080 Design Worker (Blender MCP + ComfyUI)
>> "%WORKER_BAT%" echo echo ============================================================================
>> "%WORKER_BAT%" echo echo   RTX 4080 Design Worker Active
>> "%WORKER_BAT%" echo echo ============================================================================
>> "%WORKER_BAT%" echo echo   Windows user : %%USERNAME%%
>> "%WORKER_BAT%" echo powershell -NoProfile -Command "Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | ForEach-Object { Write-Host ('  LAN IP       : ' + $_.IPAddress + ' (' + $_.InterfaceAlias + ')') }"
>> "%WORKER_BAT%" echo echo.
>> "%WORKER_BAT%" echo echo   Ports tunneled securely over SSH from Home Theater PC:
>> "%WORKER_BAT%" echo echo     9876  - Blender 4.5 MCP (click Connect in Blender N-panel)
>> "%WORKER_BAT%" echo echo     8188  - ComfyUI + Qwen-Image-2.1
>> "%WORKER_BAT%" echo echo     7860  - Hunyuan3D-2 / ACE-Step Gradio
>> "%WORKER_BAT%" echo echo     11434 - Ollama (RTX 4080)
>> "%WORKER_BAT%" echo echo ============================================================================
>> "%WORKER_BAT%" echo echo.
call :append_blender_launch
>> "%WORKER_BAT%" echo set "START_COMFY="
>> "%WORKER_BAT%" echo set /p "START_COMFY=Also launch ComfyUI Qwen-Image-2.1 now? [y/N]: "
>> "%WORKER_BAT%" echo if /i "%%START_COMFY%%"=="y" if exist "%BASE_DIR%\launch_comfyui_qwen21.bat" start "ComfyUI Qwen-Image-2.1" "%BASE_DIR%\launch_comfyui_qwen21.bat"
>> "%WORKER_BAT%" echo echo.
>> "%WORKER_BAT%" echo echo Ready. Leave this PC awake and connect from Home Theater PC with:
>> "%WORKER_BAT%" echo echo   ./connect_main_pc.sh tunnel
>> "%WORKER_BAT%" echo pause
echo   Created: %WORKER_BAT%
echo.

:: ----------------------------------------------------------------------------
:: Step 4: Print LAN Connection Details for Home Theater PC
:: ----------------------------------------------------------------------------
echo [4/4] Connection details for your Home Theater PC:
echo.
echo   Windows Username : %USERNAME%
powershell -NoProfile -Command "Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | ForEach-Object { Write-Host ('  LAN IPv4         : ' + $_.IPAddress + ' (' + $_.InterfaceAlias + ')') }"
echo.
echo ============================================================================
echo   MAIN PC DESIGN WORKER READY
echo ============================================================================
echo   Next steps:
echo     1. Double-click %WORKER_BAT% ^(and click Connect in Blender MCP panel^)
echo     2. On your Home Theater PC, run:
echo          ./connect_main_pc.sh setup
echo          ./connect_main_pc.sh tunnel
echo ============================================================================
pause
exit /b 0

:: ============================================================================
:: Helper Subroutines
:: ============================================================================

:append_blender_launch
if not defined BLENDER_EXE goto :append_blender_manual
>> "%WORKER_BAT%" echo echo Launching Blender 4.5 LTS...
>> "%WORKER_BAT%" echo start "" "%BLENDER_EXE%"
exit /b 0
:append_blender_manual
>> "%WORKER_BAT%" echo echo [NOTE] Launch Blender 4.5 LTS manually and click Connect on MCP for Blender.
exit /b 0

:install_ssh_pubkey
set "ADMIN_KEYS=C:\ProgramData\ssh\administrators_authorized_keys"
set "USER_SSH_DIR=%USERPROFILE%\.ssh"
set "USER_KEYS=%USER_SSH_DIR%\authorized_keys"

if not exist "%USER_SSH_DIR%" mkdir "%USER_SSH_DIR%"
>> "%USER_KEYS%" echo %PUBKEY%

:: On Windows, accounts in Administrators group read administrators_authorized_keys
if not exist "C:\ProgramData\ssh" mkdir "C:\ProgramData\ssh"
>> "%ADMIN_KEYS%" echo %PUBKEY%
icacls "%ADMIN_KEYS%" /inheritance:r /grant "Administrators:F" /grant "SYSTEM:F" >nul 2>&1
echo   Installed SSH public key to:
echo     - %USER_KEYS%
echo     - %ADMIN_KEYS%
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
