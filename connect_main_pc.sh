#!/usr/bin/env bash
set -euo pipefail

# Connect Home Theater PC (Antigravity Manager / Coder) to Windows RTX 4080 Main PC (Design Worker)
# Usage:
#   ./connect_main_pc.sh setup   # Generate SSH key, save Main PC IP/user, wire Antigravity MCP
#   ./connect_main_pc.sh tunnel  # Open encrypted SSH tunnel (Blender 9876, ComfyUI 8188, Gradio 7860, Ollama 11434)
#   ./connect_main_pc.sh status  # Check which forwarded Main PC services are reachable

CONF_FILE="$HOME/.config/anigravity-bridge.env"
KEY_FILE="$HOME/.ssh/id_ed25519"
CMD="${1:-tunnel}"

load_conf() {
  if [[ -f "$CONF_FILE" ]]; then
    # shellcheck disable=SC1090
    source "$CONF_FILE"
  fi
}

save_conf() {
  mkdir -p "$(dirname "$CONF_FILE")"
  cat > "$CONF_FILE" <<EOF
MAIN_PC_IP="${MAIN_PC_IP}"
MAIN_PC_USER="${MAIN_PC_USER}"
EOF
  chmod 600 "$CONF_FILE"
}

ensure_uv() {
  export PATH="$HOME/.local/bin:$PATH"
  if ! command -v uvx >/dev/null 2>&1; then
    echo "[*] Installing uv (for uvx mcp-for-blender)..."
    curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.local/bin:$PATH"
  fi
}

wire_antigravity_mcp() {
  local uvx_bin
  uvx_bin="$(command -v uvx || echo "$HOME/.local/bin/uvx")"
  python3 - "$HOME/.gemini/config/mcp_config.json" "$uvx_bin" <<'PY'
import json, pathlib, sys
p = pathlib.Path(sys.argv[1])
uvx_bin = sys.argv[2]
p.parent.mkdir(parents=True, exist_ok=True)
d = json.loads(p.read_text(encoding="utf-8")) if p.exists() and p.read_text(encoding="utf-8").strip() else {}
servers = d.setdefault("mcpServers", {})
servers["blender"] = {"command": uvx_bin, "args": ["mcp-for-blender"]}
servers.setdefault("ai-pose-gallery", {"url": "https://ai-pose-gallery.anhao.app/mcp"})
p.write_text(json.dumps(d, indent=2) + "\n", encoding="utf-8")
print(f"[OK] Updated Antigravity MCP config: {p}")
PY
}

cmd_setup() {
  load_conf
  echo "=== Home Theater PC -> Main PC (RTX 4080) Bridge Setup ==="
  if [[ ! -f "$KEY_FILE" ]]; then
    mkdir -p "$HOME/.ssh"
    chmod 700 "$HOME/.ssh"
    ssh-keygen -t ed25519 -f "$KEY_FILE" -N "" -C "antigravity-manager@$(hostname)"
  fi

  echo
  echo "Your Home Theater PC SSH public key (paste into setup_design_worker_lan.bat on Main PC):"
  echo "------------------------------------------------------------------------"
  cat "${KEY_FILE}.pub"
  echo "------------------------------------------------------------------------"
  echo

  read -r -p "Main PC LAN IP [${MAIN_PC_IP:-192.168.1.x}]: " ip_in
  MAIN_PC_IP="${ip_in:-${MAIN_PC_IP:-}}"
  read -r -p "Main PC Windows username [${MAIN_PC_USER:-TomboyEnjoyer}]: " user_in
  MAIN_PC_USER="${user_in:-${MAIN_PC_USER:-TomboyEnjoyer}}"

  if [[ -z "$MAIN_PC_IP" ]]; then
    echo "[ERROR] Main PC IP is required."
    exit 1
  fi
  save_conf
  echo "[OK] Saved bridge config to $CONF_FILE"

  ensure_uv
  wire_antigravity_mcp

  echo
  echo "[*] Testing SSH connection to ${MAIN_PC_USER}@${MAIN_PC_IP}..."
  if ssh -o BatchMode=yes -o ConnectTimeout=5 -i "$KEY_FILE" "${MAIN_PC_USER}@${MAIN_PC_IP}" "echo SSH_OK" 2>/dev/null; then
    echo "[OK] Passwordless SSH to Main PC works!"
  else
    echo "[NOTE] Passwordless SSH not active yet."
    echo "       Run setup_design_worker_lan.bat (as Admin) on your Main PC and paste the public key above."
  fi
}

cmd_tunnel() {
  load_conf
  if [[ -z "${MAIN_PC_IP:-}" || -z "${MAIN_PC_USER:-}" ]]; then
    echo "[NOTE] Not configured yet — running setup first..."
    cmd_setup
    load_conf
  fi

  echo "=== Opening Encrypted LAN Tunnel to Main PC (${MAIN_PC_USER}@${MAIN_PC_IP}) ==="
  echo "  localhost:9876  -> Main PC Blender 4.5 MCP"
  echo "  localhost:8188  -> Main PC ComfyUI + Qwen-Image-2.1"
  echo "  localhost:7860  -> Main PC Hunyuan3D-2 / ACE-Step Gradio"
  echo "  localhost:11434 -> Main PC Ollama (RTX 4080)"
  echo "  Press Ctrl+C to close the tunnel."
  echo

  exec ssh -N \
    -o ServerAliveInterval=30 \
    -o ServerAliveCountMax=3 \
    -o ExitOnForwardFailure=no \
    -i "$KEY_FILE" \
    -L 127.0.0.1:9876:127.0.0.1:9876 \
    -L 127.0.0.1:8188:127.0.0.1:8188 \
    -L 127.0.0.1:7860:127.0.0.1:7860 \
    -L 127.0.0.1:11434:127.0.0.1:11434 \
    "${MAIN_PC_USER}@${MAIN_PC_IP}"
}

cmd_status() {
  load_conf
  echo "=== Bridge Status (Main PC: ${MAIN_PC_USER:-unset}@${MAIN_PC_IP:-unset}) ==="
  for entry in "9876:Blender MCP" "8188:ComfyUI (Qwen-Image-2.1)" "7860:Hunyuan3D-2 / Gradio" "11434:Ollama (RTX 4080)"; do
    port="${entry%%:*}"
    label="${entry#*:}"
    if (echo > "/dev/tcp/127.0.0.1/${port}") >/dev/null 2>&1; then
      printf "  [UP]   localhost:%-5s  %s\n" "$port" "$label"
    else
      printf "  [DOWN] localhost:%-5s  %s\n" "$port" "$label"
    fi
  done
}

case "$CMD" in
  setup)  cmd_setup ;;
  tunnel) cmd_tunnel ;;
  status) cmd_status ;;
  *)
    echo "Usage: $0 {setup|tunnel|status}"
    exit 1
    ;;
esac
