# Stateful Firewall + Intrusion Prevention on a Demilitarised Endpoint with Access Hardening

## Problem Statement
Default Linux server deployments expose unnecessary attack surfaces: unfirewalled ports leak host state via TCP `RST` responses, default SSH configurations permit unlimited password brute-force attempts, and web servers broadcast software version banners. This project implements a multi-layered defense-in-depth architecture on Ubuntu Linux and validates every control against live reconnaissance and brute-force attacks from Kali Linux.

## Lab Architecture & Environment

![Architecture Diagram](architecture/topology.png)

- **Target Defense Server (`ubuntu`):** Ubuntu Linux hosting `nginx` (DMZ web service), `sshd` (remote administration), `ufw`/`nftables` (stateful firewall), and `fail2ban` (active IPS).
- **Threat Actor Node (`kali`):** Kali Linux executing `nmap` service enumeration and `hydra` SSH brute-force attacks.
- **Monitoring & Design (`macOS`):** Wireshark (packet inspection), `tcpdump`, Lynis (endpoint auditing), and Cisco Packet Tracer (topology modeling).

## Security Controls Implemented
1. **Stateful Perimeter Filtering (`ufw` / `nftables`):**
   - Configured `default deny incoming` to silently drop unsolicited probes (`filtered` state) rather than leaking TCP `RST` frames.
   - Permitted public DMZ web traffic (`80/tcp`) and applied kernel-level connection rate-limiting (`limit 22/tcp`) on SSH.
2. **Service & Endpoint Hardening (`sshd` & `nginx`):**
   - Disabled root login (`PermitRootLogin no`), enforced key-based authentication (`PasswordAuthentication no`), restricted authentication attempts (`MaxAuthTries 3`), and enabled `VERBOSE` auth logging.
   - Verified `server_tokens off` in Nginx to prevent HTTP version disclosure.
3. **Active Intrusion Prevention (`fail2ban`):**
   - Configured a systemd-backed `sshd` jail (`maxretry = 3`, `bantime = 10m`) that dynamically injects `nftables` drop rules upon detecting brute-force patterns.

## Measurable Results (Before vs. After)

| Security Metric | Baseline (Unhardened) | Hardened State | Verification Method |
| :--- | :--- | :--- | :--- |
| **Lynis Hardening Index** | `64` | `69` | `lynis audit system` |
| **Closed Port Behavior** | `998 closed (reset)` — leaks TCP `RST` | `998 filtered (no-response)` — silent `DROP` | `nmap -sV -Pn` & Wireshark |
| **SSH Brute-Force Defense** | Unlimited login attempts permitted | Auto-banned after 3 failed attempts | `hydra` + `fail2ban-client status` |
| **SSH Authentication** | Password auth enabled | Key-only (`PasswordAuthentication no`) | `sshd -T` |

### Packet-Level Verification (Wireshark)

#### 1. Stateful Perimeter Filtering (`Port 80 Allowed` vs. `Port 3306 Silently Dropped`)
![Wireshark Firewall Proof](screenshots/01-wireshark-firewall-drop.png)
*Port `80` completes a full TCP 3-way handshake (`SYN` → `SYN, ACK` → `ACK`), whereas probes to closed port `3306` receive zero `RST` replies due to `ufw`'s default `DROP` policy.*

#### 2. Active Intrusion Prevention (`Fail2ban` Dynamic SSH Ban)
![Wireshark Fail2ban Proof](screenshots/02-wireshark-fail2bin-ban.png)
*After three failed authentication sessions from `192.168.139.226`, `fail2ban` dynamically injects an `nftables` drop rule—forcing all subsequent `SYN` attempts into unacknowledged `TCP Retransmission` states.*

## Repository Structure
- `architecture/` — Cisco Packet Tracer topology (`.pkt`) and exported architecture diagram (`.png`).
- `screenshots/` — Annotated Wireshark packet captures demonstrating firewall filtering and `fail2ban` enforcement.
- `configs/` — Sanitized `ufw` rules, `99-sshd-hardening.conf`, and `fail2ban` `jail.local`.
- `audit-logs/` — Raw `nmap`, `lynis`, and `fail2ban` before/after evidence logs.
- `pcaps/` — `tcpdump` packet captures analyzed in Wireshark proving dropped `SYN` probes and live `fail2ban` IP blocking.
- `scripts/` — Idempotent Bash script (`harden-dmz-server.sh`) to automate the firewall, SSH, and `fail2ban` hardening deployment.
