# 03 — UFW Firewall Baseline

A host firewall enforces a **default-deny inbound** posture so only explicitly approved services are reachable.

## 1. Install UFW (Ubuntu / Debian)

```bash
sudo apt update && sudo apt install -y ufw
```

## 2. Preview Rules Safely (Dry-Run)

Always inspect what rules will be applied before enabling the firewall:

```bash
./scripts/setup_ufw.sh --dry-run
```

If you changed your SSH port (for example, to `2222`), specify it explicitly so you do not lock yourself out:

```bash
./scripts/setup_ufw.sh --ssh-port 2222 --dry-run
```

To also allow web traffic on a lab web server:

```bash
./scripts/setup_ufw.sh --ssh-port 22 --allow 80/tcp --allow 443/tcp --dry-run
```

## 3. Apply Rules on Your Lab VM

> **Important:** Make sure you have console access (VirtualBox/Proxmox) or a second SSH window ready.

```bash
sudo ./scripts/setup_ufw.sh --ssh-port 22 --apply
```

## 4. Verify & Manage Rules

```bash
# Check active rules with numbers
sudo ufw status numbered

# Delete a rule by number
sudo ufw delete <number>

# Check listening sockets alongside firewall rules
sudo ss -tulpn
```

> **Note on `ufw limit`:** `ufw limit <port>/tcp` denies connections if a single IP initiates 6 or more connections within 30 seconds — a simple built-in defense against brute-force bursts.
