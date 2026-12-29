<div align="center">

# 🛡️ Linux Home Lab

**Practical Linux hardening configs, read-only security audit scripts, and step-by-step documentation for learning system administration and defensive security.**

[![CI](https://github.com/sayyxf/linux-homelab/actions/workflows/lint.yml/badge.svg)](https://github.com/sayyxf/linux-homelab/actions/workflows/lint.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Shell](https://img.shields.io/badge/Shell-Bash-4EAA25?logo=gnubash&logoColor=white)](scripts/)
[![Platform](https://img.shields.io/badge/OS-Ubuntu%20%7C%20Debian%20%7C%20Kali-E95420?logo=ubuntu&logoColor=white)](docs/)

</div>

---

## 📋 Overview

This repository provides a clean, reusable **Linux Home Lab baseline** built for Ubuntu, Debian, or Kali VMs (VirtualBox, VMware, or Proxmox). Every script is designed to be **safe by default**:

- **`security_audit.sh`** is strictly **read-only** — it checks your baseline posture and prints `PASS` / `WARN` / `FAIL` / `INFO` findings with optional Markdown report export.
- **`setup_ufw.sh`** runs in **`--dry-run`** mode by default so you can inspect every firewall rule before applying it.
- **`parse_auth_logs.sh`** parses SSH authentication failures from `/var/log/auth.log`, `journalctl`, or a supplied log file (including the synthetic `examples/sample_auth.log`).

> [!WARNING]
> **Legal & Safety Disclaimer:** Use these scripts and configurations strictly on your own home lab, virtual machines, or systems you are explicitly authorized to administer. Always keep a backup SSH session or VM console open before applying firewall or SSH changes.

---

## 🗂️ Repository Structure

```text
linux-homelab/
├── .github/workflows/
│   └── lint.yml                # CI: bash -n, ShellCheck & script smoke tests
├── scripts/
│   ├── security_audit.sh       # Read-only Linux security baseline audit
│   ├── setup_ufw.sh            # Safe UFW firewall setup (dry-run by default)
│   └── parse_auth_logs.sh      # SSH failed login & top source IP analyzer
├── configs/
│   ├── sshd_config.hardened    # Annotated OpenSSH hardening drop-in config
│   └── fail2ban-jail.local     # Annotated Fail2ban jail for SSH protection
├── docs/
│   ├── 01-user-management.md   # Least privilege, sudo & file permissions
│   ├── 02-ssh-hardening.md     # Key-based auth & safely hardening OpenSSH
│   ├── 03-ufw-firewall.md      # Default-deny firewalling & verification
│   └── 04-log-monitoring.md    # Reviewing auth logs, journalctl & Fail2ban
├── examples/
│   └── sample_auth.log         # Synthetic log file for safe local testing
└── screenshots/                # Optional lab screenshots
```

---

## 🚀 Quick Start

```bash
git clone https://github.com/sayyxf/linux-homelab.git
cd linux-homelab
chmod +x scripts/*.sh
```

### 1. Run the read-only security audit
```bash
# Print report to terminal (works as normal user; run with sudo for full checks)
./scripts/security_audit.sh

# Save a Markdown report
./scripts/security_audit.sh --output audit-report.md
```

### 2. Analyze SSH authentication logs
```bash
# Test immediately using the included synthetic sample log
./scripts/parse_auth_logs.sh examples/sample_auth.log

# Parse top 5 offending IPs on a live host (needs read access to auth logs)
sudo ./scripts/parse_auth_logs.sh --top 5
```

### 3. Preview UFW baseline firewall rules
```bash
# Safe dry-run (default) — prints commands without changing anything
./scripts/setup_ufw.sh --dry-run

# Apply on a lab VM with a custom SSH port (e.g., 2222)
sudo ./scripts/setup_ufw.sh --ssh-port 2222 --apply
```

---

## 🧱 Lab Architecture & Guides

Follow the guides in order when standing up a fresh VM:

1. **[01 — User Management & Permissions](docs/01-user-management.md):** Create a non-root sudo user, audit UID 0 accounts, and tighten sensitive file permissions.
2. **[02 — SSH Hardening](docs/02-ssh-hardening.md):** Configure Ed25519 keys, validate `configs/sshd_config.hardened` with `sshd -t`, and test login before closing your current session.
3. **[03 — UFW Firewall Baseline](docs/03-ufw-firewall.md):** Default-deny inbound traffic while safely keeping SSH access open.
4. **[04 — Log Monitoring & Fail2ban](docs/04-log-monitoring.md):** Detect brute-force attempts using `parse_auth_logs.sh`, `journalctl`, and `configs/fail2ban-jail.local`.

---

## 🧪 Suggested Lab Stack

| Component | Recommended Option |
| :--- | :--- |
| Hypervisor | VirtualBox / Proxmox / VMware |
| Server Target | Ubuntu Server LTS (minimal) |
| Analyst VM | Kali Linux or Parrot OS (isolated host-only/NAT network) |
| Core Tools | OpenSSH, UFW, Fail2ban, Nmap, Wireshark |

---

## 🤝 Contributing & Roadmap

- [x] Read-only Linux security baseline audit script
- [x] Dry-run-first UFW baseline script
- [x] SSH auth log parser with sample dataset
- [x] Hardened OpenSSH & Fail2ban reference configs
- [x] Step-by-step hardening documentation + GitHub Actions CI
- [ ] Add optional Lynis / CIS benchmark cross-reference notes
- [ ] Add real VM screenshots to `screenshots/`

---

## 📄 License

This project is licensed under the [MIT License](LICENSE).
