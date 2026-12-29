# 01 — User Management & Permissions

Never administer a Linux server directly as `root`. Start by creating a dedicated non-root user with `sudo` access and verifying file permissions.

## 1. Create a Non-Root Admin User

```bash
# Replace 'labadmin' with your chosen username
sudo adduser labadmin
sudo usermod -aG sudo labadmin
```

Verify `sudo` works **before** locking down root login:

```bash
su - labadmin
sudo whoami   # Expected output: root
```

## 2. Audit Accounts & Privileges

```bash
# Confirm only 'root' has UID 0
awk -F: '$3 == 0 {print $1}' /etc/passwd

# List users in the sudo group
getent group sudo

# Lock root password (optional once sudo + SSH keys are verified)
# sudo passwd -l root
```

## 3. Baseline File Permissions

| File | Recommended Max Mode | Purpose |
| :--- | :--- | :--- |
| `/etc/passwd` | `644` | Public user metadata |
| `/etc/group` | `644` | Group definitions |
| `/etc/shadow` | `640` | Password hashes (root/shadow only) |
| `/etc/ssh/sshd_config` | `600` | SSH daemon configuration |
| `~/.ssh/` | `700` | User SSH directory |
| `~/.ssh/authorized_keys` | `600` | Allowed public keys |

Verify quickly with:

```bash
stat -c '%a %n' /etc/passwd /etc/group /etc/shadow /etc/ssh/sshd_config
```

You can also automate these checks using:

```bash
./scripts/security_audit.sh
```
