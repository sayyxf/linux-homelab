#!/usr/bin/env bash
# ==============================================================================
# setup_ufw.sh — Baseline UFW firewall setup (safe dry-run by default)
#
# Configures default-deny incoming, default-allow outgoing, rate-limited SSH,
# and optional extra ports. Does NOT modify anything unless --apply is passed.
#
# Usage:
#   ./scripts/setup_ufw.sh --dry-run
#   sudo ./scripts/setup_ufw.sh --ssh-port 2222 --apply
#   sudo ./scripts/setup_ufw.sh --ssh-port 22 --allow 80/tcp --allow 443/tcp --apply
# ==============================================================================

set -euo pipefail

SSH_PORT=22
APPLY=false
EXTRA_RULES=()

usage() {
  cat <<'EOF'
Usage: setup_ufw.sh [OPTIONS]

Configure a baseline UFW firewall safely (dry-run by default).

Options:
  --ssh-port PORT     SSH port to allow with rate limiting (default: 22)
  --allow RULE        Additional UFW allow rule (e.g., 80/tcp, 443/tcp). Repeatable.
  --dry-run           Print commands without executing them (default)
  --apply             Actually apply UFW rules (requires root / sudo)
  -h, --help          Show this help message and exit
EOF
}

validate_port() {
  local p="$1"
  if [[ ! "$p" =~ ^[0-9]+$ ]] || (( p < 1 || p > 65535 )); then
    echo "Error: Invalid port '${p}'. Must be between 1 and 65535." >&2
    exit 1
  fi
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --ssh-port)
      [[ $# -lt 2 ]] && { echo "Error: --ssh-port requires a value." >&2; exit 1; }
      SSH_PORT="$2"
      validate_port "$SSH_PORT"
      shift 2
      ;;
    --allow)
      [[ $# -lt 2 ]] && { echo "Error: --allow requires a rule (e.g. 80/tcp)." >&2; exit 1; }
      EXTRA_RULES+=("$2")
      shift 2
      ;;
    --dry-run)
      APPLY=false
      shift
      ;;
    --apply)
      APPLY=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: Unknown option '$1'." >&2
      usage >&2
      exit 1
      ;;
  esac
done

run_cmd() {
  if [[ "$APPLY" == true ]]; then
    echo "[EXEC] $*"
    "$@"
  else
    echo "[DRY-RUN] $*"
  fi
}

if [[ "$APPLY" == true ]]; then
  if [[ "$(id -u)" -ne 0 ]]; then
    echo "Error: --apply requires root privileges. Run with sudo." >&2
    exit 1
  fi
  if ! command -v ufw >/dev/null 2>&1; then
    echo "Error: 'ufw' is not installed. Install it first (e.g., sudo apt install ufw)." >&2
    exit 1
  fi
else
  echo "=== Dry-run mode (no firewall changes will be made) ==="
  echo "Reminder: Keep a backup SSH session or VM console open before using --apply."
  echo ""
fi

run_cmd ufw default deny incoming
run_cmd ufw default allow outgoing
run_cmd ufw limit "${SSH_PORT}/tcp" comment "Rate-limited SSH"

for rule in "${EXTRA_RULES[@]}"; do
  run_cmd ufw allow "$rule"
done

if [[ "$APPLY" == true ]]; then
  echo "[EXEC] ufw --force enable"
  ufw --force enable
  echo ""
  ufw status verbose
else
  echo "[DRY-RUN] ufw enable"
  echo "[DRY-RUN] ufw status verbose"
  echo ""
  echo "Review the commands above, then re-run with sudo and --apply on your lab VM."
fi
