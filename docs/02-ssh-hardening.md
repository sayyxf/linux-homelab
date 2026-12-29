# 02 — SSH Hardening

SSH is one of the most frequently targeted services on Linux servers. Hardening it combines **key-based authentication**, disabling direct root logins, and tightening idle/retry limits.

> **Important:** Always keep your current SSH session (or VM console) open while testing a new SSH configuration in a **second terminal**.

## 1. Generate an Ed25519 SSH Key Pair (on your client)

```bash
ssh-keygen -t ed25519 -C "homelab-admin"
```

Copy the public key to your lab VM:

```bash
ssh-copy-id labadmin@<vm-ip>
```

Test logging in with the key before disabling passwords:

```bash
ssh -o PasswordAuthentication=no labadmin@<vm-ip>
```

## 2. Apply the Hardened Drop-in Configuration

Review [`configs/sshd_config.hardened`](../configs/sshd_config.hardened), adjust any optional lines (such as `AllowUsers` or custom `Port`), and copy it into `/etc/ssh/sshd_config.d/`:

```bash
sudo cp configs/sshd_config.hardened /etc/ssh/sshd_config.d/99-hardening.conf
sudo chmod 600 /etc/ssh/sshd_config.d/99-hardening.conf
```

## 3. Validate Syntax & Reload Safely

```bash
# Always test config syntax first!
sudo sshd -t

# If there are no errors, reload SSH
sudo systemctl reload ssh   # On some distros: sshd
```

## 4. Verify Effective Settings

```bash
sudo sshd -T | grep -E '^(permitrootlogin|passwordauthentication|permitemptypasswords|maxauthtries|x11forwarding)'
```

Open a **new terminal** and confirm you can log in with your SSH key before closing your original session.
