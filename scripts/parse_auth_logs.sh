#!/usr/bin/env bash
# ==============================================================================
# parse_auth_logs.sh — Summarize failed SSH logins and top source IPs
#
# Reads either a provided log file, /var/log/auth.log, or journalctl (ssh/sshd).
#
# Usage:
#   ./scripts/parse_auth_logs.sh examples/sample_auth.log
#   ./scripts/parse_auth_logs.sh --top 5 examples/sample_auth.log
#   sudo ./scripts/parse_auth_logs.sh --top 10
# ==============================================================================

set -euo pipefail

TOP_N=10
LOG_FILE=""

usage() {
  cat <<'EOF'
Usage: parse_auth_logs.sh [OPTIONS] [LOG_FILE]

Summarize failed SSH password attempts, accepted logins, and top source IPs.

Options:
  -n, --top N    Number of top offending IPs/users to show (default: 10)
  -h, --help     Show this help message and exit

If LOG_FILE is omitted, tries /var/log/auth.log, then 'journalctl -u ssh/sshd'.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -n|--top)
      [[ $# -lt 2 ]] && { echo "Error: --top requires a number." >&2; exit 1; }
      if [[ ! "$2" =~ ^[0-9]+$ ]] || (( $2 < 1 )); then
        echo "Error: --top must be a positive integer." >&2
        exit 1
      fi
      TOP_N="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    -*)
      echo "Error: Unknown option '$1'." >&2
      usage >&2
      exit 1
      ;;
    *)
      if [[ -n "$LOG_FILE" ]]; then
        echo "Error: Multiple log files provided." >&2
        exit 1
      fi
      LOG_FILE="$1"
      shift
      ;;
  esac
done

TMP_LOG="$(mktemp)"
trap 'rm -f "$TMP_LOG"' EXIT

SOURCE_LABEL=""
if [[ -n "$LOG_FILE" ]]; then
  if [[ ! -r "$LOG_FILE" ]]; then
    echo "Error: Cannot read log file '${LOG_FILE}'." >&2
    exit 1
  fi
  cp "$LOG_FILE" "$TMP_LOG"
  SOURCE_LABEL="$LOG_FILE"
elif [[ -r /var/log/auth.log ]]; then
  cp /var/log/auth.log "$TMP_LOG"
  SOURCE_LABEL="/var/log/auth.log"
elif command -v journalctl >/dev/null 2>&1; then
  journalctl -u ssh -u sshd --no-pager > "$TMP_LOG" 2>/dev/null || true
  SOURCE_LABEL="journalctl (ssh/sshd)"
else
  echo "Error: No readable auth log found. Pass a file path (e.g. examples/sample_auth.log)." >&2
  exit 1
fi

FAILED_COUNT="$(grep -c 'Failed password' "$TMP_LOG" || true)"
INVALID_USER_COUNT="$(grep -c 'Invalid user ' "$TMP_LOG" || true)"
ACCEPTED_COUNT="$(grep -c 'Accepted ' "$TMP_LOG" || true)"

echo "=============================================================================="
echo " SSH Authentication Log Summary"
echo " Source: ${SOURCE_LABEL}"
echo "=============================================================================="
echo " Failed password attempts : ${FAILED_COUNT}"
echo " Invalid user events      : ${INVALID_USER_COUNT}"
echo " Accepted logins          : ${ACCEPTED_COUNT}"
echo ""

echo "Top ${TOP_N} source IPs (failed password attempts):"
if (( FAILED_COUNT > 0 )); then
  awk '/Failed password/ {
    for (i = 1; i <= NF; i++) {
      if ($i == "from" && (i + 1) <= NF) {
        print $(i + 1)
        break
      }
    }
  }' "$TMP_LOG" | sort | uniq -c | sort -rn | head -n "$TOP_N" \
    | awk '{ printf "  %5d  %s\n", $1, $2 }'
else
  echo "  (none)"
fi
echo ""

echo "Top ${TOP_N} targeted usernames (failed password attempts):"
if (( FAILED_COUNT > 0 )); then
  awk '/Failed password/ {
    for (i = 1; i <= NF; i++) {
      if ($i == "user" && (i + 1) <= NF) {
        print $(i + 1)
        break
      }
      if ($i == "for" && (i + 1) <= NF && $(i + 1) != "invalid") {
        print $(i + 1)
        break
      }
    }
  }' "$TMP_LOG" | sort | uniq -c | sort -rn | head -n "$TOP_N" \
    | awk '{ printf "  %5d  %s\n", $1, $2 }'
else
  echo "  (none)"
fi
