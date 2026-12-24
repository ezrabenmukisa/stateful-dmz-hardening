#!/usr/bin/env bash
# Automated DMZ Server Hardening & Stateful Firewall Setup (Ubuntu)
# Applies UFW perimeter filtering, SSH hardening, and Fail2ban SSH IPS.

set -euo pipefail

if [[ $EUID -ne 0 ]]; then
  echo "[!] Please run as root: sudo $0"
  exit 1
fi

echo "[*] 1. Updating packages and installing security stack..."
apt-get update -y
apt-get install -y nginx ufw nftables fail2ban lynis tcpdump openssh-server

echo "[*] 2. Configuring UFW stateful perimeter firewall..."
ufw default deny incoming
ufw default allow outgoing
ufw allow 80/tcp comment 'Allow Public DMZ HTTP'
ufw limit 22/tcp comment 'Rate-Limit Admin SSH'
ufw --force enable

echo "[*] 3. Hardening SSH daemon configuration..."
cp -n /etc/ssh/sshd_config /etc/ssh/sshd_config.bak
cat << 'SSH_EOF' > /etc/ssh/sshd_config.d/99-hardening.conf
PermitRootLogin no
PasswordAuthentication no
MaxAuthTries 3
LoginGraceTime 20
X11Forwarding no
AllowTcpForwarding no
ClientAliveInterval 300
ClientAliveCountMax 2
LogLevel VERBOSE
SSH_EOF
sshd -t
systemctl reload ssh

echo "[*] 4. Configuring Fail2ban active intrusion prevention..."
cat << 'F2B_EOF' > /etc/fail2ban/jail.local
[DEFAULT]
bantime  = 10m
findtime = 10m
maxretry = 3
backend  = systemd

[sshd]
enabled  = true
port     = ssh
filter   = sshd
maxretry = 3
F2B_EOF
systemctl enable --now fail2ban
systemctl restart fail2ban

echo "[+] Hardening complete. Current status:"
ufw status verbose
fail2ban-client status sshd
