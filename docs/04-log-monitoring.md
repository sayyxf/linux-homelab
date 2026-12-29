# 04 — Log Monitoring & Fail2ban

Hardening reduces your attack surface; monitoring confirms what is actually hitting your server.

## 1. Summarize SSH Failures with `parse_auth_logs.sh`

Try it right away with the included synthetic sample log:

```bash
./scripts/parse_auth_logs.sh examples/sample_auth.log
```

On a live Ubuntu/Debian lab server:

```bash
sudo ./scripts/parse_auth_logs.sh --top 10
```

## 2. Manual Investigation Commands

```bash
# View recent SSH events with systemd journalctl
sudo journalctl -u ssh -n 50 --no-pager

# Filter only failed password entries since today
sudo journalctl -u ssh --since today | grep "Failed password"

# Check successful logins & reboots
last -n 15
lastb -n 15   # Failed logins (requires sudo)
```

## 3. Set Up Fail2ban for Automated Blocking

Install Fail2ban:

```bash
sudo apt update && sudo apt install -y fail2ban
```

Copy the reference configuration [`configs/fail2ban-jail.local`](../configs/fail2ban-jail.local) (adjust `ignoreip` and `port` if you changed SSH port):

```bash
sudo cp configs/fail2ban-jail.local /etc/fail2ban/jail.local
sudo fail2ban-client -t
sudo systemctl enable --now fail2ban
```

Check banned IPs and jail status:

```bash
sudo fail2ban-client status sshd
```

To unban an IP manually (e.g., if you accidentally lock out a lab client):

```bash
sudo fail2ban-client set sshd unbanip <ip-address>
```
