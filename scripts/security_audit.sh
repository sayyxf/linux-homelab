#!/usr/bin/env bash
# ==============================================================================
# security_audit.sh — Read-only Linux security baseline audit
#
# Performs non-destructive checks for common hardening settings across users,
# permissions, OpenSSH, firewalling, listening ports, and automatic updates.
#
# Usage:
#   ./scripts/security_audit.sh
#   ./scripts/security_audit.sh --output audit-report.md
# ==============================================================================

set -euo pipefail

OUTPUT_FILE=""
PASS_COUNT=0
WARN_COUNT=0
FAIL_COUNT=0
INFO_COUNT=0
REPORT_LINES=()

usage() {
  cat <<'EOF'
Usage: security_audit.sh [OPTIONS]

Read-only Linux security baseline audit.

Options:
  -o, --output FILE   Write audit report as Markdown to FILE
  -h, --help          Show this help message and exit
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -o|--output)
      if [[ $# -lt 2 ]]; then
        echo "Error: --output requires a file path." >&2
        exit 1
      fi
      OUTPUT_FILE="$2"
      shift 2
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

record() {
  local level="$1"
  local check="$2"
  local detail="$3"

  case "$level" in
    PASS) ((PASS_COUNT+=1)) ;;
    WARN) ((WARN_COUNT+=1)) ;;
    FAIL) ((FAIL_COUNT+=1)) ;;
    INFO) ((INFO_COUNT+=1)) ;;
  esac

  printf '[%-4s] %-34s %s\n' "$level" "$check" "$detail"
  REPORT_LINES+=("| **${level}** | ${check} | ${detail} |")
}

# Helper to read effective sshd directive from sshd_config + drop-in dir
get_sshd_setting() {
  local key="$1"
  if command -v sshd >/dev/null 2>&1 && [[ "$(id -u)" -eq 0 ]]; then
    sshd -T 2>/dev/null | awk -v k="${key,,}" '$1 == k { print $2; exit }'
    return
  fi

  local files=()
  [[ -r /etc/ssh/sshd_config ]] && files+=("/etc/ssh/sshd_config")
  if [[ -d /etc/ssh/sshd_config.d ]]; then
    for f in /etc/ssh/sshd_config.d/*.conf; do
      [[ -r "$f" ]] && files+=("$f")
    done
  fi
  if [[ ${#files[@]} -eq 0 ]]; then
    return
  fi
  # First match wins in OpenSSH, skip comments
  awk -v k="${key,,}" '
    BEGIN { IGNORECASE=1 }
    /^[[:space:]]*#/ { next }
    tolower($1) == k { print $2; exit }
  ' "${files[@]}" 2>/dev/null || true
}

main() {
  local host os_name kernel_ver run_date
  host="$(hostname 2>/dev/null || echo 'unknown')"
  if [[ -r /etc/os-release ]]; then
    os_name="$(awk -F= '/^PRETTY_NAME=/{gsub(/"/,"",$2); print $2}' /etc/os-release)"
  else
    os_name="$(uname -s)"
  fi
  kernel_ver="$(uname -r)"
  run_date="$(date -u '+%Y-%m-%d %H:%M UTC')"

  echo "=============================================================================="
  echo " Linux Security Baseline Audit (read-only)"
  echo " Host: ${host} | OS: ${os_name} | Kernel: ${kernel_ver}"
  echo " Time: ${run_date}"
  echo "=============================================================================="

  # 1. Privilege context
  if [[ "$(id -u)" -eq 0 ]]; then
    record "INFO" "Execution context" "Running as root (full audit enabled)"
  else
    record "INFO" "Execution context" "Running as non-root ($(id -un)); some checks may be limited"
  fi

  # 2. Check UID 0 accounts
  if [[ -r /etc/passwd ]]; then
    local uid0_users
    uid0_users="$(awk -F: '$3 == 0 {print $1}' /etc/passwd | tr '\n' ' ' | sed 's/ *$//')"
    if [[ "$uid0_users" == "root" ]]; then
      record "PASS" "UID 0 accounts" "Only 'root' has UID 0"
    elif [[ -n "$uid0_users" ]]; then
      record "FAIL" "UID 0 accounts" "Unexpected UID 0 users found: ${uid0_users}"
    fi
  else
    record "INFO" "UID 0 accounts" "/etc/passwd not readable"
  fi

  # 3. Check sensitive file permissions
  local file expected_max actual_perm
  for entry in "/etc/passwd:644" "/etc/group:644" "/etc/shadow:640" "/etc/ssh/sshd_config:600"; do
    file="${entry%%:*}"
    expected_max="${entry##*:}"
    if [[ -e "$file" ]]; then
      actual_perm="$(stat -c '%a' "$file" 2>/dev/null || echo '')"
      if [[ -z "$actual_perm" ]]; then
        record "INFO" "Permissions: ${file}" "Unable to stat file"
      elif (( 8#$actual_perm <= 8#$expected_max )); then
        record "PASS" "Permissions: ${file}" "Mode ${actual_perm} (<= ${expected_max})"
      else
        record "WARN" "Permissions: ${file}" "Mode ${actual_perm} is looser than recommended ${expected_max}"
      fi
    fi
  done

  # 4. SSH hardening checks
  if [[ -r /etc/ssh/sshd_config ]] || [[ -d /etc/ssh/sshd_config.d ]]; then
    local permit_root pass_auth empty_pass
    permit_root="$(get_sshd_setting "PermitRootLogin")"
    pass_auth="$(get_sshd_setting "PasswordAuthentication")"
    empty_pass="$(get_sshd_setting "PermitEmptyPasswords")"

    case "${permit_root,,}" in
      no|prohibit-password|without-password)
        record "PASS" "SSH PermitRootLogin" "Set to '${permit_root}'"
        ;;
      "")
        record "INFO" "SSH PermitRootLogin" "Not explicitly set (verify with 'sudo sshd -T')"
        ;;
      *)
        record "FAIL" "SSH PermitRootLogin" "Set to '${permit_root}' (recommend 'no')"
        ;;
    esac

    case "${pass_auth,,}" in
      no)
        record "PASS" "SSH PasswordAuthentication" "Disabled ('no')"
        ;;
      "")
        record "INFO" "SSH PasswordAuthentication" "Not explicitly set (OpenSSH default is often 'yes')"
        ;;
      *)
        record "WARN" "SSH PasswordAuthentication" "Enabled ('${pass_auth}'); prefer key-based auth"
        ;;
    esac

    case "${empty_pass,,}" in
      no|"")
        record "PASS" "SSH PermitEmptyPasswords" "Disabled (${empty_pass:-default 'no'})"
        ;;
      *)
        record "FAIL" "SSH PermitEmptyPasswords" "Set to '${empty_pass}' (must be 'no')"
        ;;
    esac
  else
    record "INFO" "OpenSSH config" "Not present on this host"
  fi

  # 5. Firewall check (UFW)
  if command -v ufw >/dev/null 2>&1; then
    local ufw_status
    ufw_status="$(ufw status 2>/dev/null | head -n 1 || echo '')"
    if [[ "$ufw_status" == *"active"* && "$ufw_status" != *"inactive"* ]]; then
      record "PASS" "UFW Firewall" "Active"
    elif [[ "$ufw_status" == *"inactive"* ]]; then
      record "WARN" "UFW Firewall" "Installed but inactive"
    else
      record "INFO" "UFW Firewall" "Needs root privileges to check status"
    fi
  else
    record "INFO" "UFW Firewall" "ufw not installed"
  fi

  # 6. Fail2ban service check
  if command -v fail2ban-client >/dev/null 2>&1; then
    if command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet fail2ban 2>/dev/null; then
      record "PASS" "Fail2ban service" "Active and running"
    else
      record "WARN" "Fail2ban service" "Installed but not active (or systemd unavailable)"
    fi
  else
    record "INFO" "Fail2ban service" "fail2ban not installed"
  fi

  # 7. Listening TCP ports
  if command -v ss >/dev/null 2>&1; then
    local listen_count
    listen_count="$(ss -tlnH 2>/dev/null | wc -l | tr -d ' ')"
    record "INFO" "Listening TCP sockets" "${listen_count} port(s) reported by 'ss -tlnH'"
  elif command -v netstat >/dev/null 2>&1; then
    local listen_count
    listen_count="$(netstat -tln 2>/dev/null | tail -n +3 | wc -l | tr -d ' ')"
    record "INFO" "Listening TCP sockets" "${listen_count} port(s) reported by 'netstat -tln'"
  else
    record "INFO" "Listening TCP sockets" "Neither 'ss' nor 'netstat' available"
  fi

  # 8. Unattended security upgrades (Debian/Ubuntu)
  if [[ -r /etc/apt/apt.conf.d/20auto-upgrades ]]; then
    if grep -q 'Unattended-Upgrade "1"' /etc/apt/apt.conf.d/20auto-upgrades; then
      record "PASS" "Unattended upgrades" "Enabled in 20auto-upgrades"
    else
      record "WARN" "Unattended upgrades" "Present but not enabled"
    fi
  else
    record "INFO" "Unattended upgrades" "Debian/Ubuntu auto-upgrade config not found"
  fi

  echo "------------------------------------------------------------------------------"
  echo " Summary: PASS=${PASS_COUNT}  WARN=${WARN_COUNT}  FAIL=${FAIL_COUNT}  INFO=${INFO_COUNT}"
  echo "------------------------------------------------------------------------------"

  if [[ -n "$OUTPUT_FILE" ]]; then
    {
      echo "# Linux Security Audit Report"
      echo ""
      echo "- **Host:** \`${host}\`"
      echo "- **OS:** ${os_name}"
      echo "- **Kernel:** \`${kernel_ver}\`"
      echo "- **Generated:** ${run_date}"
      echo "- **Summary:** \`PASS=${PASS_COUNT}\` · \`WARN=${WARN_COUNT}\` · \`FAIL=${FAIL_COUNT}\` · \`INFO=${INFO_COUNT}\`"
      echo ""
      echo "| Status | Check | Detail |"
      echo "| :--- | :--- | :--- |"
      for line in "${REPORT_LINES[@]}"; do
        echo "$line"
      done
    } > "$OUTPUT_FILE"
    echo "Markdown report written to: ${OUTPUT_FILE}"
  fi
}

main
