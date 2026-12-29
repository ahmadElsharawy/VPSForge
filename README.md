<p align="center">
  <img src="docs/assets/banner.svg" alt="VPSForge" width="100%" />
</p>

# VPSForge v5.0.19

<p align="center">
  <img src="https://img.shields.io/badge/Version-v5.0.19-blue?style=for-the-badge&logo=git" alt="Version" />
  <img src="https://img.shields.io/badge/Platform-Ubuntu%2022.04%20|%2024.04-orange?style=for-the-badge&logo=ubuntu" alt="Platform" />
  <img src="https://img.shields.io/badge/Backend-Incus%20System%20Containers-brightgreen?style=for-the-badge&logo=linux" alt="Backend" />
  <img src="https://img.shields.io/badge/Storage-ZFS%20%7C%20BTRFS-red?style=for-the-badge&logo=disk" alt="Storage" />
  <img src="https://img.shields.io/badge/Proxy-Caddy%20Auto--SSL-blueviolet?style=for-the-badge&logo=caddy" alt="Proxy" />
  <img src="https://img.shields.io/badge/Traffic-Monthly%20quotas-yellow?style=for-the-badge&logo=speedtest" alt="Traffic" />
  <img src="https://img.shields.io/badge/License-MIT-green?style=for-the-badge" alt="License" />
  <img src="https://img.shields.io/github/v/tag/ahmadElsharawy/vpsforge?style=for-the-badge&logo=github&label=Latest" alt="Latest tag" />
  <img src="https://img.shields.io/badge/VPN-Xray%20%7C%20sing--box%20%7C%20Hysteria2%20%7C%20AmneziaWG-7C3AED?style=for-the-badge&logo=wireguard&logoColor=white" alt="VPN" />
  <img src="https://img.shields.io/github/last-commit/ahmadElsharawy/vpsforge?style=for-the-badge&logo=git&logoColor=white" alt="Last commit" />
</p>

<p align="center"><b>سيرفر Ubuntu واحد يبقى مصنع VPS: سيرفرات معزولة، مواقع HTTPS، VPN، وباك أب، كله من قايمة واحدة في الترمينال.</b></p>

> **An Interactive, Enterprise-Grade Hypervisor-like Terminal Manager for lightweight Linux (Ubuntu, Debian, Alpine, etc.) VPS containers powered by Incus.**

VPSForge turns one Ubuntu server into many small, separate VPSs. It joins **Incus** (system containers), **ZFS or BTRFS** copy-on-write storage, **iptables** NAT rules, **Caddy** automatic HTTPS and a set of **VPN** servers behind one numbered menu, so you never have to type an Incus command.

<p align="center"><img src="docs/assets/diagrams/split.svg" alt="One server becomes many VPSs" width="100%" /></p>

<p align="center"><img src="docs/assets/demos/live-dashboard.gif" alt="The VPSForge dashboard refreshing by itself" width="100%" /></p>

> 📷 **About the pictures.** The terminal pictures and recordings are real output of v5.0.17, recorded on a throw-away test server with demo data. `203.0.113.10`, `example.com` and the VPS names are examples, and keys and passwords are covered. Long waits are shortened, and a few warnings that only concern the test machine were cut. The moving diagrams are drawings.

## 🧭 Quick navigation

| | | |
|---|---|---|
| [🚀 Install](#1--quick-installation--setup) | [🖥️ Architecture](#2-️-system-architecture-overview) | [🌐 Network](#3--network-topology--inter-vps-isolation) |
| [🧭 Dashboard map](#4--main-dashboard--navigation-map) | [🔄 Lifecycle](#5--container-lifecycle--multi-selection-engine) | [🛠️ Every feature, step by step](#6-️-feature-by-feature-guide-with-pictures) |
| [🏠 Sites from your PC](#66b-sites-from-my-computer-reverse-tunnels-menu-12--4) | [🔒 VPN](#66c-vpn-menu-12--5) | [💾 Backups](#67-snapshots--compressed-backups-menu-13) |
| [⚙️ Internals](#7-️-engineering-secrets--core-algorithms) | [💻 CLI](#10--cli-command-reference) | [✅ Tested & limits](#11--what-was-tested-and-the-known-limits) |

## ⏱️ From zero to your first VPS

1. **Install** on an Ubuntu 22.04 or 24.04 server: `curl -sSL https://raw.githubusercontent.com/ahmadElsharawy/VPSForge/main/install.sh | sudo bash`
2. **Open the menu:** `sudo vpsforge`
3. **Type `1`** and answer the questions. Enter accepts the suggested answer, `0` goes one step back.
4. **Log in** from your computer: `ssh root@YOUR-SERVER-IP -p 9001`, then change the default password with `passwd`.

<p align="center"><img src="docs/assets/demos/ssh-login.gif" alt="Logging in to the new VPS from a laptop" width="734" /></p>

## 🌟 Features at a glance

| | Feature | What you get |
|---|---|---|
| 🧊 | **Isolated VPSs** | Incus system containers (Ubuntu, Debian, Alpine, Rocky, Alma, Fedora, Arch, CentOS Stream), unprivileged, each with its own fixed IP and SSH port `9000 + N`. Bulk create, clone, reinstall. |
| ⚡ | **Live resources** | Change RAM, CPU and disk while the VPS runs; Docker works inside. |
| 🔀 | **Port forwarding** | Host port to VPS port with conflict checks, kept across reboots. |
| 🌐 | **Domains + auto-SSL** | Caddy reverse proxy with free certificates per domain. |
| 🏠 | **Sites from your PC** | Reverse tunnels: a site on your own computer gets a public HTTPS domain. |
| 🔒 | **VPN per VPS** | Xray Reality / TLS, Hysteria2, sing-box for routers, WireGuard and AmneziaWG, with GB and day limits per device and a subscription link. Tailscale exit node if you want one. |
| 📸 | **Snapshots & backups** | Instant snapshots and portable compressed backups (export / import / replace). |
| 📊 | **Traffic quotas** | GB per month for each VPS, checked every 5 minutes; slowed to 1 Mbit when used up. |
| 🔄 | **Update & rollback** | `vpsforge update` to the latest or any tagged release; clean `uninstall`. |

---

> 📌 **Latest release: v5.0.19** (December 2026). Update with `vpsforge update`. All releases: `vpsforge update --list`.

## ✨ What's new since v5.0.0

| Version | What changed |
|---|---|
| **v5.0.19** | **Plain VLESS+TLS served by sing-box:** the `-TLS` links keep their address, port and user. Xray sends 8 KB pieces, sing-box 16 KB ones, and every piece costs a small router the same work, so a router downloads about a third more. If sing-box does not start on that port, Xray takes it back by itself. **Paused downloads:** in the VPN VPS one connection holds at most 3 MB received and 256 KB waiting to be sent. A hundred paused downloads of one customer used to fill the TCP memory of the whole host and slow everybody to 85 KB/s. |
| **v5.0.18** | **Firewall order:** the rule that keeps VPSs away from the cloud metadata address is now always the first `FORWARD` rule. On a fresh install it was placed below the ACCEPT rules and had no effect. `vpsforge update` corrects servers that are already installed. |
| **v5.0.17** | **Faster Reality:** Xray v26.12.22. The older one often kept decrypting twice, and a weak router then got about a third of its speed; now every connection switches to the direct path (24 of 24 measured, 3 of 24 before). |
| **v5.0.16** | **Tailscale** machines are named after their VPS (they were all called "Ubuntu"). |
| **v5.0.15** | **Tailscale on a VPN's VPS** (VPN menu 8, or asked while creating a VPN): the VPS becomes an exit node of your own Tailscale network. A copy of a VPS never keeps the original's Tailscale identity. |
| **v5.0.14** | **VPN devices:** adding one cuts nobody, a stopped one is cut at once, copies of a VPS start clean, no usage is lost. |
| **v5.0.13** | **Updates reach existing VPNs**, with pinned checksums and a way back. Hysteria2 data counts in the limits, its link carries the certificate's fingerprint, tunnels come back after a silent drop, **support tunnels for several routers**, `scripts/reboot-check.sh`. |
| **v5.0.10 - v5.0.12** | **VPN speed:** a caching DNS resolver inside the VPN VPS, and Hysteria2 answers with ChaCha20 (more than twice as fast on routers without AES). |
| **v5.0.7 - v5.0.9** | **Router links:** the Reality one uses `fp=chrome`, and the Router screen prints only the links a router should use. |
| **v5.0.5 - v5.0.6** | **Host tuning built in:** network settings and zram swap, which were set by hand on every server before. |
| **v5.0.1 - v5.0.4** | **AmneziaWG in the kernel** where the host can build the module, with a check every 5 minutes. Optional **TLS + Vision** router link. The subscription server moved inside the VPS. |

<details>
<summary><b>📜 Older releases (v5.0.0 down to v2.0.0): click to open</b></summary>

## ✨ What's new in v5.0.0

v5.0.0 gathers every change since v4.4.0 (v4.4.1 to v4.4.6) into one release:

| | Change | Since |
|---|---|---|
| 🛜 | **Router screen per device** (VPN > a device > **7) Router**): the AmneziaWG `.conf`, the WireGuard `.conf` and the links together in one screen, ready for a router bot. | v4.4.1 |
| 🌐 | **Faster VPN connections:** Xray and Hysteria2 resolve with `8.8.8.8` first (1.1.1.1 timed out from some clouds and every connection waited 5 s); WireGuard / AmneziaWG clients get DNS `8.8.8.8, 1.1.1.1`. | v4.4.2 |
| 🧭 | **VPS DNS:** every VPS uses `8.8.8.8` first with a 1 s timeout, so Xray Reality / TLS no longer wait 5-10 s per connection. | v4.4.3 |
| 🐢 | **Safer CPU cap:** a cap under 10% asks for a confirmation and is never remembered as the default (a 1% cap made VPS creation take an hour). | v4.4.4 |
| 🔐 | **Tunnels never use root:** Linux / macOS tunnels and "try once" use the restricted `vftun` user; one-line setup for Linux and OpenWrt; a **Show settings** screen. | v4.4.5 |
| 📡 | **OpenWrt without `dropbearconvert`** uses the OpenSSH key directly. | v4.4.5 |
| 🛡️ | **Temp files:** root-owned temp files use `mktemp` instead of predictable `/tmp` names (no symlink tricks by local users). | v4.4.6 |

## ✨ What's new in v4.4.0

- **sing-box Reality for weak routers:** every VPN gets a sixth protocol, a second VLESS+Reality server run by sing-box (v1.14.8, pinned and sha256-checked). It uses the same devices, UUIDs, Reality keys, short id and SNI as the Xray Reality, so nothing changes for existing devices except one more link, `...-REALITY-ROUTER` (fp=randomized). Xray's Reality always picks AES-GCM, which is slow on router CPUs without AES (MT7621: 36 Mbps); sing-box picks ChaCha20 for such a client (60 Mbps measured). Routers need **sing-box 1.14.8 or newer**.
  - Its public TCP port is the VPN port minus 10000 (46000 -> 36000), else the first free one of 8443, 2096, 2087, 2083, 2053, 4443, 8880, 8080, 9443. Old VPNs get it with VPN menu 7 > Edit > 8.
  - Its traffic counts in each device's data usage and the data limit switches it off too (per-device iptables counters, exact).
- **The link set per device:** `-REALITY` (apps), `-HY2`, `-TLS` (apps), `-TLS-ROUTER` (no fingerprint, ChaCha20 on Xray) and `-REALITY-ROUTER` (sing-box). Routers should use the two `-ROUTER` links; **AmneziaWG is the fastest on a router** (about line speed).
- **Hysteria2 uses BBR** (`ignoreClientBandwidth`) instead of Brutal: measured on a router, Brutal gave 2-4 Mbps and BBR 15.
- **TCP and UDP tuning:** the host gets 16 MB `rmem_max`/`wmem_max`, `tcp_rmem`/`tcp_wmem` max and the `fq` queue (old values are recorded in `/opt/vpsforge/.pre_install/sysctl.orig` and `vpsforge uninstall` restores them); each VPN VPS gets TCP BBR and the same buffers (BBR is per network namespace). WireGuard and AmneziaWG server interfaces use MTU 1340, like the client configs. The VLESS+TLS certificate was already ECDSA P-256. In the VPN VPS itself one connection holds at most 3 MB received and 256 KB waiting to be sent, so one customer with a hundred paused downloads does not slow the others.

> Since then: the `-REALITY-ROUTER` link uses `fp=chrome` (v5.0.7), and a sixth link, `-TLS-VISION-ROUTER`, was added.

## ✨ What's new in v4.3.0

- **AmneziaWG 2.0** as a fifth VPN protocol (installed from the project's prebuilt static release, sha256 pinned; no build inside the VPS), with a QUIC-like first packet in client configs (no speed loss measured).
- **Router TLS link** (`-TLS-ROUTER`), plus WireGuard MTU and host-module fixes.

## ✨ What's new in v4.2.0 - v4.2.4

- **WireGuard** as a fourth protocol next to Xray Reality, VLESS+TLS and Hysteria2: its own public UDP port, one peer per device, counted in the device's GB limit; device menu item 5 shows the `.conf` and a QR code (v4.2.0).
- New VPSs get `wireguard-tools` (v4.2.1) and `iptables` (v4.2.2); devices are added or removed without restarting Xray (v4.2.3); WireGuard listens on the right inner port (v4.2.4).

## ✨ What's new in v4.1.0

- **CPU usage cap:** right after the CPU cores question (create VPS and Edit > resources) you choose how much of the CPU the VPS may use, 1-100% (Enter = 70%). It is a hard limit (`limits.cpu.allowance` as `Nms/100ms`), so a busy or broken VPS can no longer take the whole host CPU. Shown in Details and kept on reinstall.
- **Safer number prompts:** traffic limits and some menu choices now reject letters and wrong values and ask again instead of silently using a default.

## ✨ What's new in v4.0.0

v4.0.0 gathers every change since v3.6.1 (v3.6.2 - v3.6.15): a security pass after an external pentest, safer VPN subscriptions and many fixes.
- **Security:** fixed tenant-to-host and tenant-to-tenant attacks found by an external pentest; host-service isolation now drops traffic above the per-service ACCEPT rules; the hardening is applied right away on `vpsforge update` (with the new code, not the old one).
- **VPN subscription:** served over HTTP by default, HTTPS only with a trusted certificate; a slow TLS handshake no longer blocks the whole subscription server.
- **VPN:** deleting a VPS now removes its VPN too (clean-host promise); no Hysteria UDP port collision when VPNs are created in parallel; no VPN residue left on a cloned VPS.
- **Port forwards:** the destination must be a VPS on this server; no collision between forwards.
- **Domains (Caddy):** a website domain pointing to a VPS no longer returns 502 (host isolation was dropping the VPS's replies).
- **Dashboard:** the server table and the VPS table are equally wide, and the borders stay in line with long VPS names.

## ✨ What's new in v3.6.1

Last small fixes of the audit:
- **Backup import:** two forwards of one backup can no longer be given the same public port.
- **Domains:** removing a VPS's last site cleans every domain of it from the VPS (also `a.com, b.com {` lines); the Cloudflare check accepts an indented `{`; the backup preview lists only site names.
- **Diagnose:** the SSL check reports only real Caddy errors (not a successful challenge), and the DNS check compares the IPv4 (A) record.
- **Menus:** a typo in the VPS name is not offered back as the default; per-VPS username/password says `0=Skip this VPS`; backup inspect shows the name stored inside the backup.

## ✨ What's new in v3.6.0

- **Permanent VPN subscription link per device** (`http://SERVER:<VPN port + 1>/s/<token>`): add it once in v2rayNG, Hiddify or v2rayN; **Update** always brings the current links. The names show the **days and GB left** (`1.2.3.4-vps1-29d-47GB-REALITY`), and apps that read the `subscription-userinfo` header show the usage too. Menu 12 > VPN > a device > **4) Subscription link**.
- It survives key resets, SNI and port changes (same link, new content); removing the device or the VPN makes it stop.
- A small permanent web server per VPN (`vpsforge-vpnsub-<port>`, starts after a reboot) serves the subscriptions and the 10-minute QR pages; it is removed with the VPN and by `vpsforge uninstall`.
- Links refresh by themselves every 5 minutes (with the limits check) and right after any change.

## ✨ What's new in v3.5.1

Second pass of the audit, every fix tested on a real server (`scripts/e2e.sh` 90/90, `scripts/vpn-test.sh` all passed):
- **VPSs are isolated again:** setup ran before it read the VPS network, so the rules that keep VPSs from reaching each other were silently skipped. They are now always applied (or a clear warning is shown). Run `vpsforge setup` once after updating.
- **VPN data limits and days really switch a device off:** the limit check rebuilt the VPN config without the TLS/Hysteria2 ports, so the switch-off failed and the device kept working. All three protocols now stop for that device, and a failed switch-off is retried.
- **Hysteria2 is pinned** to a tested version (v2.13.0) and checked against its published checksum, like Xray.
- **The forwards list can no longer be emptied by a failed write** (for example a full disk).
- IP change / swap keeps the SSH forward of older VPSs; IP-conflict repair reads the network itself.
- Numbers typed with a leading zero (`08`) work in every menu; typos in the distro, port, folder and bind-IP steps ask again instead of leaving the wizard.
- Smaller fixes: offline update check says it could not reach GitHub, uninstall `--dry-run` changes nothing, waiting for a VPS no longer hangs on an ERROR/FROZEN state, Caddy reinstall replaces its key, unused generic kernel headers are cleaned, clearer messages in several menus.
- `scripts/vpn-test.sh` now tests all three protocols, that none reaches a private address, and that limits cut all three.

## ✨ What's new in v3.5.0

Fixes from a full line-by-line audit of the project (each issue reproduced before it was fixed):
- **VPN security:** Hysteria2 users can no longer reach this server, the other VPSs or the cloud metadata service (169.254.169.254); like Xray, they reach the internet only.
- **Host SSH protected:** a port written with a leading zero (`022`) no longer slips past the check that keeps ports 22, 80 and 443 for the server.
- **SSH choice kept:** rebuilding the port-forward list no longer turns back on the public SSH forward of a VPS where it was switched off.
- **Subscription link** still works when the VPN app adds `?...` to it.
- **VPN overview** shows the real Hysteria2 UDP port of each VPN.
- **Dashboard disk sizes** are no longer sometimes shown as 0 (a cache was read while it was still being filled).
- `vpsforge setup` now says when it failed instead of "Setup completed.".
- Names like `vps08` no longer break the next VPS number; VPS number 0 (the bridge's own address) is refused.
- A tunnel with neither a public port nor a domain gets a clear error.
- Shell menu: no misleading "A for All", and a clear message for a stopped VPS. Rename shows the real name rules.

## ✨ What's new in v3.4.9

- **Every VPN link names its protocol:** the Reality link now ends in `-REALITY`, like `-HY2` and `-TLS`, so the app shows which is which.

## ✨ What's new in v3.4.8

- **One subscription link per device:** the 10-minute device page gives one QR code with all three links and a subscription link (`.../sub`) that adds Reality, Hysteria2 and TLS together in v2rayNG, Hiddify or v2rayN.
- **Hysteria2 passes UDP-filtering networks:** each VPN's Hysteria2 takes the first free UDP port of a tested list (443, 2053, 2083, ...), so it works on mobile networks that block other UDP ports. It also accepts both login forms apps send (`<uuid>` or `<name>:<uuid>`), which fixes v2rayNG.
- **Choose the SNI of each protocol** when creating a VPN (default `www.speedtest.net`).
- **Edit a VPN** (VPN menu 7): change the SNI of each protocol, reset keys, restart, or move Hysteria2 to another UDP port.
- **Tailscale on a VPN's VPS** (asked while creating a VPN, or VPN menu 8): installs Tailscale from its own signed source as an exit node of your Tailscale network, prints the sign-in link, and does not update itself. Removing the VPN signs it out, and a copy of the VPS gets a new identity.

## ✨ What's new in v3.4.7

- **Each VPN device now gives three protocols at once:** creating a VPN sets up VLESS+REALITY+vision, Hysteria2, and VLESS+TLS inside the VPS, all sharing the device's own identity, and the device shows a subscription of three links. Pick whichever works best on your network/app (Hysteria2 and VLESS+TLS work on sing-box clients like Karing too, not only Xray). Disabling a device or hitting its data limit removes it from all three.

## ✨ What's new in v3.4.6

- **VPN keeps the xtls-rprx-vision flow:** vision lowers CPU use and improves speed under load on Xray clients (v2rayNG). Clients that do not support vision (some sing-box builds such as Karing) should use v2rayNG or another vision-capable client.

## ✨ What's new in v3.4.4

- **Fresh cloud VMs install cleanly:** install, setup and update now wait for Ubuntu's automatic updates to release the apt lock before installing, so a fresh cloud VM no longer fails to install.
- **Broken Incus is repaired, not ignored:** setup now detects and repairs a broken incus install instead of silently using slower `dir` storage.

## ✨ What's new in v3.4.3

- **No more fixed waiting times:** VPSForge waits for the real thing (VPS running, network up, SSH listening, VPN QR page answering, freed disk space) however long it takes, and stops only if it really failed. Fixes errors on small/slow servers (1GB RAM).

## ✨ What's new in v3.4.2

- **HTTPS inside Docker no longer hangs:** a VPS's network card has MTU 1420 but Docker's own network uses 1500, so big replies were lost on some hosts. VPSForge now clamps TCP through the bridge (TCPMSS 1380); removed again on uninstall.

## ✨ What's new in v3.4.1

- `vpsforge uninstall` removes the ZFS tools again (zfs-zed was blocking the package removal), keeping the clean-host promise.

## ✨ What's new in v3.4.0

- **Each VPS sees only its own disk:** new servers use ZFS storage, so `df -h` inside a VPS shows its own limit (not the whole server). Existing servers can switch from **Settings → 8) Move VPSs to ZFS storage** (every VPS is stopped and moved safely; limits, IPs and ports are kept).
- Snapshots no longer use up the customer's disk limit; ZFS memory use is capped (1/8 of RAM) for small servers; freed space goes back to the real disk.
- Backing up a VPS whose disk is full now shows a clear message (free some space, then retry) instead of a raw Incus error.
- Port forwards of deleted VPSs are now also removed from the saved list, so they never come back after a reboot.

## ✨ What's new in v3.3.0

- **One VPS type: Isolated, and Docker works in it.** The Full (privileged) type is gone: every VPS is
  unprivileged (root inside is an ordinary host user, uid 1000000), so it is safe to rent, and Docker
  still runs in it. The TYPE column left the dashboard and the create wizard no longer asks for a type.
- **How Docker runs unprivileged:** Ubuntu's runc 1.3 cannot start containers in an unprivileged VPS
  (it reopens /proc files the VPS may not touch). VPSForge now copies crun 1.19.1 and fuse-overlayfs
  (pinned, sha256-checked, downloaded once per server) into each VPS, turns on nesting and /dev/fuse,
  and writes /etc/docker/daemon.json, so however Docker is installed later, it just works. Docker
  itself is not pre-installed, so small servers stay light.
- A VPS made by an older version becomes Isolated when it is repaired or reinstalled.

## ✨ What's new in v3.2.8

- **All eight distros verified; Fedora is marked as needing a strong VPS (2GB+ RAM).** With 256MB its
  package install timed out; with 2GB it creates in about 30 seconds.

## ✨ What's new in v3.2.7

- **Alpine is back in the distro menu.** It was dropped by mistake: BusyBox `ss` lists no sockets, so a
  test wrongly saw no SSH. An Alpine VPS does answer on port 22.

## ✨ What's new in v3.2.6

- **Rocky / Alma / RHEL 10 VPSs are created correctly.** NetworkManager's own DHCP connection beat the
  static one and left eth0 down; VPSForge now disables it, waits for NetworkManager and activates its
  own connection. Verified to survive a restart.

## ✨ What's new in v3.2.5

- Alpine was temporarily removed from the distro menu (restored in v3.2.7).

## ✨ What's new in v3.2.4

- **`vpsforge uninstall` removes its packages again (clean-host promise).** It read the pre-install
  record from a file name the capture step never writes (`packages_installed.txt` vs the actual
  `packages_present.txt`), so on every current install it printed "older VPSForge, none removed"
  and left Incus, Caddy and the rest behind. It now walks VPSForge's own package list, keeps any
  that were already on the server before install, and purges the ones it added.

## ✨ What's new in v3.2.3

- **Fixed a shellcheck parse error in the autostart-on-login setting.** A redirect was written
  inside a `[ ... ]` test (`[ -w /etc/profile.d 2>/dev/null ]`); it worked in Bash but broke the
  project's own `scripts/check.sh --lint` gate. The whole codebase is clean under shellcheck again.

## ✨ What's new in v3.2.2

- **Ctrl-C now cancels a running create/clone/backup at once.** A long step (such as the
  in-container package install) used to swallow the interrupt, so the operation ran to the end
  instead of stopping. `run_guarded` now runs the work in the background and waits on it, so a
  Ctrl-C, closed terminal or kill is acted on immediately: the operation stops and everything it
  had reserved (instance, IP, port, firewall rules) is cleaned up, leaving nothing behind.

## ✨ What's new in v3.2.1

- **Self-healing now clears stale port-forward (DNAT) rules too.** The startup sweep already
  removed FORWARD rules for addresses no VPS owns any more; it now also removes dangling DNAT
  rules in PREROUTING that point to a deleted VPS, so a reused port or IP can never route to the
  wrong VPS. Live VPSs keep every rule untouched.

## ✨ What's new in v3.2.0

- **Choose the VPS type when you create it.** The create wizard now asks:
  `1) Full (privileged)` - Docker works, only for you or people you trust;
  `2) Isolated (unprivileged)` - safe to rent to strangers, Docker does NOT work.
  The type is shown in a new **TYPE** column on the main dashboard. Tested on a real
  server: in an Isolated VPS, root inside is an ordinary host user (uid 1000000), cannot
  mount the host filesystem and cannot reach the host; in a Full VPS root is host root
  (uid 0). The full test suite passes on both types (e2e 90/90 Full and Isolated, VPN 55/55).
- **Clearer disk numbers.** The header shows `VPS STORAGE` (real pool size), and a line under
  it adds up: `Disk = Host OS + VPS storage + Backups + Available`, and splits VPS storage into
  `VPS data + OS images (shared)`. Each VPS row shows its full size (its data plus the OS files
  it shares), so rows can add up to more than VPS storage; the shared images are counted once.
- **No stale firewall rules after deleting a VPS.** An SSH-forward FORWARD rule had taken a few
  shapes across versions, and the old cleanup knew only one, so rules for deleted VPSs piled up
  (and could later accept traffic for a VPS that reuses the IP). Every FORWARD rule to the VPS's
  IP on port 22 is now removed, whatever its shape.

---

## ✨ What's new in v3.1.0

- **Choose the VPN's disguise site (Reality SNI).** Creating a VPN now asks which HTTPS site the VPN looks like to anyone watching the network (default `www.speedtest.net`, the last answer is offered next time). VPSForge checks that the site answers with TLS 1.3 + HTTP/2 before using it. The SNI is saved per VPN, so VPNs made earlier keep working unchanged. A device link carries the SNI: a VPN with another SNI needs new links. Tested: `www.microsoft.com` 55/55 (real connection through the VPN), the wizard with `www.apple.com`.

---

## ✨ What's new in v3.0.6

- **Dashboard back to box-drawing lines (`│ ─ ┼`).** The VT100 line drawing of v3.0.3 is printed as letters (`qqqx`) by some terminals, so it was removed.

---

## ✨ What's new in v3.0.5

- **The weekly tidy removes every old kernel package:** the shared header and tool packages that some clouds use (for example `linux-oracle-6.17-headers-6.17.0-1011`) were missed and kept about 150MB each. Tested on Oracle: after a reboot into the new kernel, the tidy removed all old kernel packages.

---

## ✨ What's new in v3.0.4

- **VPS disk limits are really enforced again.** Deleting a VPS, image or snapshot can make the kernel mark btrfs's quota data "inconsistent" (kernel log: `qgroup marked inconsistent`); while that mark is set **no disk limit works** (a VPS limited to 3GB could write 4.5GB) and every VPS shows a tiny usage. VPSForge now detects the mark and rescans the quotas by itself: after every delete, before a disk limit is set, when the dashboard opens and in the weekly tidy. Tested: on a server with the mark set, a 3GB VPS was stopped at 3GB (`Disk quota exceeded`).
- **HOST OS size is exact:** the ~5% that ext4 keeps for root is no longer counted as used by the OS.

---

## ✨ What's new in v3.0.3

- Dashboard drawn with VT100 line drawing (removed again in v3.0.6).
- **VPS disk usage is real:** without btrfs quotas Incus reports a tiny placeholder (16 KiB), which showed as `0.0GB`; such values are now ignored and the VPS folder is measured instead.

---

## ✨ What's new in v3.0.2

- **Auto-refresh leaves no leftovers:** every redraw clears the rest of each line, so pieces of the previous frame no longer stay on the screen.

---

## ✨ What's new in v3.0.1

- **Dashboard borders drawn with box-drawing lines** (`│ ─ ┼`): they stay straight in terminals whose font draws `-` narrower than letters (plain `| - +` is kept when the terminal cannot show UTF-8).

---

## ✨ What's new in v3.0.0

v3.0.0 gathers every change since v2.1.26 (v2.1.27 - v2.1.35): a full code review of every file, clean code (one function per file), safer uninstall, private backups and many fixes, all tested on two real servers.


- **Snapshot restore keeps the current IP and SSH port.** Restoring a snapshot taken before an IP change no longer brings back the old address (which another VPS may use now).
- **Domains with several names** (`a.com, www.a.com { ... }`) are read and edited correctly; comments and a last line without a newline no longer confuse the Caddy config reader.
- **Tunnels of stopped VPSs** and **disabled port forwards** are respected on restore and import; importing a backup with domains installs Caddy first when the host has none.
- **Safer uninstall:** other Incus projects, storage pools and containers that VPSForge did not make are kept; the packages and iptables rules go back to the record taken before the install.
- **Private backups:** backup folders are `700` and backup files `600`.
- **Cloned VPSs** get their own identity (no copied VPN), **reinstall** recovery after an interruption is safer, and a stopped or interrupted backup export no longer leaves Incus's internal backup behind.
- **Clean code:** one function per file everywhere (also the test scripts), long functions split by job.
- A failed reinstall of a private VPS no longer opens SSH to the internet; restoring port forwards removes stale old rules; editing a tunnel keeps its own ports.
- Many smaller fixes from a full review (port-forward listing, IP collisions, image list on ARM, the add wizard's `0 = Back`, the VPN overview says TCP).

---

## ✨ What's new in v2.1.26

- **README brought up to date** (no code change): the dashboard map and the file directory now include the tunnels and the VPN, the CLI reference shows `port-forward edit`, the Windows tunnel chapter explains how the site address is chosen, and a new chapter, [11. What was tested and the known limits](#11--what-was-tested-and-the-known-limits), says exactly what has been tried on a real server and what has not.

---

## ✨ What's new in v2.1.25

- **Windows tunnels no longer fail when your site listens on one address only.** The setup script used to forward visitors to `localhost`, which Windows may turn into `::1` (IPv6) while your site listens on `127.0.0.1` only (or the other way round): visitors got nothing. Before every connection the script now checks which of `127.0.0.1` and `::1` your site really answers on and uses that one (it falls back to `localhost` if the site is not running yet). Existing tunnels keep the old script: delete the tunnel and add it again to get the fix. Tested on Windows with Windows OpenSSH against a real tunnel.

---

## ✨ What's new in v2.1.24

- **VPN** (menu 12 > 5): turn any VPS into a fast VPN with **Xray (VLESS + Reality)**. Your phone or PC goes online with the VPS's IP and speed, and the traffic looks like a normal HTTPS visit to `www.speedtest.net`, so it is hard to block or slow down. Each device gets its own **data limit (GB) and number of days** (or unlimited) and is switched off by itself when one runs out (checked every 5 minutes); renew it any time. Share a device with a **QR page** (QR code + "Copy link", works for 10 minutes) or its `vless://` link; the app (v2rayNG, Streisand, V2Box, v2rayN) shows the name `<server IP>-<VPS>-<days>-<GB>` by itself. Measured on a 1-CPU ARM server: about 3x faster than WireGuard (the CPU is the limit; more CPUs = more speed). Tested by `scripts/vpn-test.sh` on a real host.
- **Every menu option checked end to end on a real server** (and its tests brought up to date): `port-forward edit` really edits a rule (the old one comes back if the new one fails); VPS names follow exactly what Incus accepts and are checked as you type them; error messages in Port Forward stay on screen; Settings prompts default to the current values; `vpsforge ram` checks and verifies.
- **Changing a VPS's internal IP really changes it.** The card used to keep its old address on a running VPS (a hidden setting was removed while it ran); now the new address is checked on the card and inside the VPS, and a refused change leaves everything as it was. Swapping two VPSs' IPs goes through a spare address, and two VPSs sharing one IP are fixed for real (the one that truly holds it keeps it).
- **Safer updates.** Two updates can no longer run at the same time (a lock), and the installed version is recorded only after the new code is verified, so a rolled-back update never claims the new version.
- **Safer storage migration and uninstall.** The move to BTRFS never touches containers VPSForge did not create and finishes by itself if it was stopped half-way. `vpsforge uninstall` keeps the storage pool, bridge and images of an Incus that was on the server before VPSForge.
- **Reinstall recovery keeps the website.** If a reinstall is killed half-way, the restored VPS keeps its port forwards and its Caddy file.
- **Smaller fixes:** removing the last route of a second domain no longer leaves an empty block in Caddy; deleting a tunnel of a stopped VPS removes its login when the VPS runs again; a real 1 Mbit speed limit survives the monthly quota reset; free disk space no longer counts what a VPS already used twice; name-based SSH ports never fall on a numbered VPS's port and a port the server itself uses is refused; the VPS list and the forward list ask Incus once instead of once per VPS.
- **On purpose:** VPSs stay *privileged* so Docker, WireGuard and the VPN work inside them. Give a VPS only to people you trust with root on it.
- **Tested on a real Oracle ARM server:** `scripts/e2e.sh`, `scripts/ui-test.py` (every menu, no safe mode), `scripts/vpn-test.sh` and `scripts/space-test.sh`.

---

## ✨ What's new in v2.1

- **Sites from MY computer** (menu 12 > 4): open a site that runs on your own PC to the internet through a VPS, **without opening any port on your router**. Your PC connects *out* to the VPS and visitors come in through the same connection. Add several tunnels per VPS, then list, start, stop, edit or delete each one (or all of them) from one table. A port tunnel appears in Port Forward (menu 11) by itself and disappears when you stop it. See [6.6b](#66b-sites-from-my-computer-reverse-tunnels-menu-12--4).
- **One line on Windows.** The menu shows a single line to paste in PowerShell plus a password. It downloads the setup from the VPS and installs it: an SSH key, a hidden task that starts at every login and reconnects by itself, and a desktop icon that opens a small window showing ON or OFF with **On / Off / Delete** buttons (Delete removes the tunnel from that computer and its icon). Linux and macOS get a one-line loop too.
- **Safe to give to a friend.** Each tunnel gets its own limited login (`vftun<port>`): it can open that one port and nothing else (no shell, no other forwards, no unix sockets, no password use elsewhere). "New key" takes access back from anyone; deleting one tunnel leaves the others untouched.
- **The main server stays clean by itself.** A weekly tidy (cron) trims the system journal (200 MB cap), removes old kernels, clears the apt cache and deletes damaged or half-written backups. Deleting a VPS returns its space to the real disk, and `vpsforge uninstall` also restores the firewall rules it added.
- **Damaged backups and snapshots never stay.** Every export and snapshot is verified right after it is made; a bad one is deleted at once with the reason shown. Importing a backup over an existing VPS keeps the old one aside until the new one is complete.
- **Fewer Incus calls** (one `incus list --format json` instead of one call per VPS), so menus stay fast on weak servers. Caddy domain removal handles every site block of a file, and port-forward rules are validated (protocol, IPv4, port range, reserved ports 22/80/443).
- **Backups, copies and snapshots keep tunnels, ports and domains right.** Importing a backup under a new name gives it a new internal IP and SSH port, moves its forwards and Caddy routes to them, checks every domain block for conflicts, keeps the saved login, and marks each tunnel *active* only if its public side really came back (otherwise *stopped*). A copy gets a new tunnel key. Cloning never copies the source's tunnels. A failed or cancelled import can no longer remove the original VPS's SSH port or forwards. A backup file without its `.info` is read directly (its settings live inside the archive), and an import stopped while changing Caddy puts every Caddy file back.
- **A full code review and the fixes from it.** Six Opus reviewers and a Gemini review read the whole project; the confirmed problems were fixed and tested on a real server. Highlights: a VPS can no longer reach another VPS's SSH port over the bridge; a failed reinstall keeps the original's domains, forwards, traffic quota and SSH choice; the owner's own forwards to port 22 survive; disabled forwards stay disabled at every start; traffic quotas keep a monthly running total that a VPS restart cannot reset; deleting snapshots and changing the OS of selected VPSs now ask first (`REINSTALL`); a port-forward edit is validated before the old rule is removed; a new VPS never takes an address another VPS holds; the weekly tidy no longer runs the full startup. Every forwarded port (not only SSH) is now accepted only for traffic that comes from outside the bridge, so a VPS cannot reach another VPS's forwarded ports either; older unrestricted rules are removed automatically at the next start.
- **More fixes from a second independent review.** Removing one domain no longer deletes the VPS's other domains; forwards bound to the server IP and IPv6 traffic are isolated between VPSs too; a clone of a VPS without public SSH stays without it; a new login gets the VPS password; the backup export check allows for Incus staging the tarball; the weekly tidy leaves files younger than an hour alone; an interrupted import is cancelled in Incus; a failed replace-import brings the original's domains back live; uninstall works without Incus and keeps other Incus projects, pools and volumes; the host's IPv6 router advertisements are no longer disturbed.
- **Reviewed and tested.** Offline tests (`scripts/test.sh`, 99 checks) and real-server UI tests cover the tunnel feature, including "add two tunnels, delete one, the other keeps working".

---

## ✨ What's new in v2.0.0

- **Nothing is ever left half-done.** Creating, importing, cloning, backing up, snapshotting and reinstalling are guarded: if anything fails or is stopped (error, Ctrl-C, closed terminal, even `kill -9` or a power cut), the half-made VPS is removed completely (disk, RAM limits, IP, SSH port, firewall rules, proxy config) and you are told why. A reinstall keeps the original aside and puts it back if the new one cannot be finished.
- **Clean server.** Deleting a VPS removes its snapshots and firewall rules, offers to delete its backups, and returns the freed space to the real disk. `vpsforge uninstall` puts the whole server back as it was before VPSForge (packages included).
- **The last answer is the default** in every prompt (RAM/CPU/disk/network/traffic, OS, ports, domain, protocol, selection...), so *Enter, Enter, Enter* repeats what you did before. **`0` goes back one step**, not to the start.
- **One edit menu** for one, several or all VPSs. **More operating systems**: Ubuntu, Debian, Alpine (about 10MB RAM, ideal for weak servers), Rocky, Alma, Fedora, Arch, CentOS.
- **Domains made simple** (menu 12, Domains & Reverse Proxy): add a domain in 5 guided steps, see all domains in one list, test or remove them; Caddy changes are validated and rolled back if invalid.
- **Clone a VPS** (menu 13, option 13): an instant exact copy to experiment on.
- **Protected against Incus updates**: the tested Incus is paused from updating, `vpsforge selftest` checks that every Incus command VPSForge needs still works, and Incus is repaired automatically if it breaks or disappears.
- **Faster and lighter**: cached public IP, one-time setup, BTRFS pool sized to the server (with a directory-pool fallback), swap for very small servers, backups compressed with zstd.
- **Every function is its own file**, grouped in topic folders, with offline tests (`scripts/test.sh`), real-server tests (`scripts/e2e.sh`, `scripts/ui-test.py`) and a loader (`lib/load_vpsforge_lib.sh`).

</details>

---

## 📑 Table of Contents

<details>
<summary><b>Full list of sections</b></summary>

1. [🚀 Quick Installation & Setup](#1--quick-installation--setup)
2. [🖥️ System Architecture Overview](#2-️-system-architecture-overview)
3. [🌐 Network Topology & Inter-VPS Isolation](#3--network-topology--inter-vps-isolation)
4. [🧭 Main Dashboard & Navigation Map](#4--main-dashboard--navigation-map)
5. [🔄 Container Lifecycle & Multi-Selection Engine](#5--container-lifecycle--multi-selection-engine)
6. [🛠️ Feature-by-Feature Guide with Pictures](#6-️-feature-by-feature-guide-with-pictures)
   - [6.1 VPS Creation Wizard (Menu 1)](#61-vps-creation-wizard-menu-1)
   - [6.2 VPS Deletion & Resource Cleanup (Menu 2)](#62-vps-deletion--resource-cleanup-menu-2)
   - [6.3 Container Reinstall & State Preservation (Menu 6)](#63-container-reinstall--state-preservation-menu-6)
   - [6.4 Resource Tuning & Live Modifications (Menu 7)](#64-resource-tuning--live-modifications-menu-7)
   - [6.5 Port Forwarding & Conflict Detection (Menu 11)](#65-port-forwarding--conflict-detection-menu-11)
   - [6.6 Domain Reverse Proxy & Auto-SSL via Caddy (Menu 12)](#66-domain-reverse-proxy--auto-ssl-via-caddy-menu-12)
   - [6.6b Sites from MY computer: reverse tunnels (Menu 12 > 4)](#66b-sites-from-my-computer-reverse-tunnels-menu-12--4)
   - [6.6c VPN (Menu 12 > 5)](#66c-vpn-menu-12--5)
   - [6.7 Snapshots & Compressed Backups (Menu 13)](#67-snapshots--compressed-backups-menu-13)
   - [6.8 Settings, updates and uninstall (Menu 14)](#68-settings-updates-and-uninstall-menu-14)
7. [⚙️ Engineering Secrets & Core Algorithms](#7-️-engineering-secrets--core-algorithms)
   - [7.1 Copy-on-Write & Instant Snapshots](#71-copy-on-write--instant-snapshots)
   - [7.2 Automated Live Storage Migration](#72-automated-live-storage-migration)
   - [7.3 Monthly Traffic Quotas & Throttling](#73-monthly-traffic-quotas--throttling)
   - [7.4 SSH 1-Click Repair & Native LXC Container Architecture](#74-ssh-1-click-repair--native-lxc-container-architecture)
   - [7.5 In-Place Auto-Update & Version Switcher](#75-in-place-auto-update--version-switcher)
8. [📂 Project File Directory & Module Structure](#8--project-file-directory--module-structure)
9. [🧠 AI / Developer System Reconstruction Guide](#9--ai--developer-system-reconstruction-guide)
10. [💻 CLI Command Reference](#10--cli-command-reference)
11. [✅ What was tested and the known limits](#11--what-was-tested-and-the-known-limits)


</details>

---

## 1. 🚀 Quick Installation & Setup

> 💡 **What happens:** the installer needs root. It installs `curl` and `git`, puts VPSForge in `/opt/vpsforge` and adds the `vpsforge` command. The **first time you open `vpsforge`** it installs Incus and the other packages, creates the `incusbr0` bridge and the storage pool (ZFS, else BTRFS), then opens the dashboard. Running the installer again is safe.

<p align="center"><img src="docs/assets/demos/install.gif" alt="Installing VPSForge with one line" width="100%" /></p>

### One-Line Quick Install (Recommended)
```bash
curl -sSL https://raw.githubusercontent.com/ahmadElsharawy/VPSForge/main/install.sh | sudo bash
sudo vpsforge
```

### Manual Installation
```bash
git clone https://github.com/ahmadElsharawy/VPSForge.git
cd VPSForge
sudo bash install.sh
```

### Ports to open at your cloud provider
VPSForge opens ports on the server. Oracle, Google, AWS and others also have their **own** firewall, and you open these there yourself:

| For | Ports |
|---|---|
| SSH of each VPS | TCP `9001`, `9002`, ... (`9000 + N`) |
| Websites | TCP `80` and `443` |
| A port forward or a tunnel without a domain | the port you chose |
| A VPN | the ports printed at the end of the VPN wizard |

### Version Update & Rollback
```bash
vpsforge update          # Update to the latest release (origin/main)
vpsforge update v5.0.16  # Switch to a tagged release
vpsforge update --list   # List all releases
vpsforge update --check  # Is there something newer?
vpsforge-update          # The same as "vpsforge update"
```

<p align="center"><img src="docs/assets/screens/cli-update-check.png" alt="vpsforge update --check says the server is up to date" width="693" /></p>

<details>
<summary><b>🔎 The installation as a flowchart</b></summary>

```mermaid
flowchart TD
    Start["curl install.sh | sudo bash"] --> CheckRoot{"Root?"}
    CheckRoot -->|No| FailExit["Stops with a message"]
    CheckRoot -->|Yes| Record["Records how the server looks now (used by uninstall)"]
    Record --> InstallPkgs["Installs curl and git"]
    InstallPkgs --> CloneRepo["Puts VPSForge in /opt/vpsforge"]
    CloneRepo --> Links["Adds the commands vpsforge and vpsforge-update"]
    Links --> First["First run of vpsforge"]
    First --> Pkgs["Installs Incus, iptables, zstd, ZFS / BTRFS tools"]
    Pkgs --> Bridge["Creates the bridge incusbr0"]
    Bridge --> Pool["Creates the storage pool: ZFS, else BTRFS, else a plain folder (70% of the free disk)"]
    Pool --> Kernel["Checks the kernel and sets network tuning, swap and firewall rules"]
    Kernel --> Ready["Opens the dashboard"]
```

</details>

---

## 2. 🖥️ System Architecture Overview

VPSForge is a set of Bash scripts that drives tools Linux already has:

```mermaid
graph TD
    subgraph UI_Layer["Terminal Interface Layer"]
        CLI["CLI Commands (vpsforge start, stop, list, etc.)"]
        Dash["Interactive Terminal Dashboard (numbered menus)"]
        Helper["Python Performance Aggregator (dashboard_helper.py)"]
    end

    subgraph Core_Control_Plane["VPSForge Core Control Plane (/opt/vpsforge/lib)"]
        Lifecycle["VPS Lifecycle Manager (create, delete, reinstall)"]
        Firewall["Firewall & NAT Manager (iptables rules & persistence)"]
        ProxyMgr["Reverse Proxy Manager (Caddyfile generator)"]
        QuotaMgr["Monthly Traffic Quotas (cron, every 5 minutes)"]
        VpnMgr["VPN & Tunnel Manager (Xray, sing-box, Hysteria2, WireGuard)"]
        SnapMgr["Backup & Snapshot Manager (copy-on-write & .tar)"]
    end

    subgraph Linux_Kernel_Daemons["Underlying Linux Daemons & Kernel Subsystems"]
        Incus["Incus Container Daemon (lxc/incus)"]
        Cgroup["Linux cgroups v2 (RAM & CPU throttling)"]
        TC["Incus network limits (bandwidth)"]
        IPT["iptables (port forwarding & isolation)"]
        BTRFS["ZFS or BTRFS (copy-on-write, instant snapshots)"]
        Caddy["Caddy Web Server (Automated Let's Encrypt SSL)"]
    end

    Dash --> Core_Control_Plane
    CLI --> Core_Control_Plane
    Helper --> Incus
    Core_Control_Plane --> Linux_Kernel_Daemons
```

---

## 3. 🌐 Network Topology & Inter-VPS Isolation

Each VPS gets a fixed address on a private network (Incus picks the network; the examples here use `10.135.30.0/24`). VPS number `N` gets the address `.99 + N` and the SSH port `9000 + N`, so the first one is `10.135.30.100` on port `9001`.

<p align="center"><img src="docs/assets/diagrams/traffic.svg" alt="How traffic from the internet reaches each VPS" width="100%" /></p>

> 💡 **How to read it:** every packet lands on your server first. iptables sends SSH and forwarded ports to the right VPS, Caddy answers HTTPS for your domains, and the VPN ports go to the VPS that carries the VPN.

### VPSs cannot reach each other

<p align="center"><img src="docs/assets/diagrams/isolation.svg" alt="Traffic between two VPSs is dropped, the internet is allowed" width="100%" /></p>

Here is the same thing from inside `web1`: the internet works, `db1` does not answer, and the VPS sees only its own RAM and cores.

<p align="center"><img src="docs/assets/demos/isolation.gif" alt="A VPS reaches the internet but not another VPS" width="656" /></p>

---

## 4. 🧭 Main Dashboard & Navigation Map

Run `sudo vpsforge` to open it. The top table is your server, the second one is your VPSs, and below them is the menu. Type a number and press Enter.

<p align="center"><img src="docs/assets/screens/dashboard.png" alt="The main dashboard with four VPSs" width="100%" /></p>

| Column | How to read it | Example |
|---|---|---|
| **RAM** | in use / limit of this VPS / the whole server | `78MB / 3072MB / 16087MB` |
| **CPU** | cores of this VPS / cores left / cores of the server | `1 / 3 / 4 Cores` |
| **DISK** | in use / limit / the whole server | `0.5GB / 10GB / 67.8GB` |
| **NETWORK_IO** | speed, then ↓ downloaded and ↑ uploaded with their monthly limit | `10000M [↓1.8M/500G ↑81K/500G]` |
| **PORT** | the SSH port on your server | `9001` |

<details>
<summary><b>🗺️ The whole menu as a map</b></summary>

```mermaid
graph LR
    Main["VPSFORGE MAIN DASHBOARD"] --> M1["1) Add VPS"]
    Main --> M2["2) Delete VPS"]
    Main --> M3["3) Start VPS"]
    Main --> M4["4) Stop VPS"]
    Main --> M5["5) Restart VPS"]
    Main --> M6["6) Reinstall VPS"]
    Main --> M7["7) Edit VPS"]
    Main --> M8["8) Details"]
    Main --> M9["9) Shell Attach"]
    Main --> M10["10) Connection Info"]
    Main --> M11["11) Port Forwarding"]
    Main --> M12["12) Domains & Reverse Proxy"]
    Main --> M13["13) Snapshots & Backups"]
    Main --> M14["14) Settings & Updates"]
    Main --> M15["15) Exit"]

    M12 --> D1["Add a domain / My domains"]
    M12 --> D2["Cloudflare real visitor IP"]
    M12 --> D3["Sites from MY computer (reverse tunnels)"]
    M12 --> D4["VPN"]

    M7 --> E1["RAM / CPU / Disk Limits"]
    M7 --> E2["Bandwidth & Traffic Quota"]
    M7 --> E3["SSH Port / User / Password"]
    M7 --> E4["Swap IP/Port / Rename"]
    M7 --> E5["Reinstall & Change OS"]

    M13 --> S1["Instant Snapshot (Create/Restore/Delete)"]
    M13 --> S2["Full Backup (Export/Import/Inspect .tar)"]
    M13 --> S3["Clone a VPS"]

    M14 --> T1["Auto refresh / auto start"]
    M14 --> T2["Repair connection"]
    M14 --> T3["Update / change version"]
    M14 --> T4["Uninstall / move to ZFS"]
```


</details>

---

## 5. 🔄 Container Lifecycle & Multi-Selection Engine

### Pick one VPS or many
Every menu that works on VPSs takes the same answers:

| You type | It picks |
|---|---|
| `2` | the second one in the list |
| `1,3` or `1 3` | several |
| `1-3` | a range |
| `web1` | by name |
| `web1,3-5` | a mix |
| `A` or `all` | every VPS |

<p align="center"><img src="docs/assets/screens/power-select.png" alt="Stopping two VPSs at once by name" width="701" /></p>

### Stop and start (menus 3, 4 and 5)

<p align="center"><img src="docs/assets/demos/stop-start.gif" alt="Two VPSs are stopped, then started again" width="100%" /></p>

<details>
<summary><b>🔎 The life of a VPS as a diagram</b></summary>

```mermaid
stateDiagram-v2
    [*] --> Running : 1) Add
    Running --> Stopped : 4) Stop
    Stopped --> Running : 3) Start
    Running --> Running : 5) Restart
    Running --> Throttled : monthly GB used up (1 Mbit)
    Throttled --> Running : new month or higher limit
    Running --> Reinstalling : 6) Reinstall
    Reinstalling --> Running : clean OS, same IP, port, limits and login
    Running --> Deleted : 2) Delete
    Stopped --> Deleted : 2) Delete
    Deleted --> [*]
```

</details>

---

## 6. 🛠️ Feature-by-Feature Guide with Pictures

### 6.1 VPS Creation Wizard (Menu 1)

<p align="center"><img src="docs/assets/diagrams/create.svg" alt="The six steps of creating a VPS" width="100%" /></p>

<p align="center"><img src="docs/assets/demos/create-vps.gif" alt="Creating a VPS from the first question to the dashboard" width="100%" /></p>

**1. How many, the name and the system.** You can create several at once, with the same settings or different ones.

<p align="center"><img src="docs/assets/screens/create-os.png" alt="Choosing the operating system" width="693" /></p>

**2. RAM, CPU, disk, speed and monthly GB.** Each one is *Unlimited* or a limit. The CPU cap (70% by default) keeps one busy VPS from taking the whole server.

<p align="center"><img src="docs/assets/screens/create-cpu.png" alt="Setting the RAM limit and the CPU cap" width="693" /></p>

**3. Check and confirm.** Nothing is created before this screen.

<p align="center"><img src="docs/assets/screens/create-summary.png" alt="The summary before creating" width="693" /></p>

**4. Done.** The last line is the command to log in.

<p align="center"><img src="docs/assets/screens/create-done.png" alt="The VPS is ready" width="693" /></p>

> 🔐 **Change the password.** A new VPS starts with user `root` and password `root`. Change it right after the first login with `passwd`, or from the menu: **7 > 8**.

If creating fails or you press Ctrl-C, everything it had reserved (disk, IP, port and firewall rules) is removed again.

**See the login again (menu 10):**

<p align="center"><img src="docs/assets/screens/connection.png" alt="Connection details of a VPS" width="693" /></p>

**Everything about one VPS (menu 8):**

<p align="center"><img src="docs/assets/screens/details.png" alt="The details screen of a VPS" width="693" /></p>

---

### 6.2 VPS Deletion & Resource Cleanup (Menu 2)

Pick the VPSs, then type `DELETE` in capitals. The VPS goes with its snapshots, port forwards, domains, VPN and firewall rules. If it has backups, you are asked whether to delete them too. The freed space returns to your server's disk.

<p align="center"><img src="docs/assets/demos/delete.gif" alt="Deleting a VPS" width="100%" /></p>

---

### 6.3 Container Reinstall & State Preservation (Menu 6)

Reinstall wipes the system and gives you a clean one. The files inside are **erased**; the IP, SSH port, limits and login stay. Type `REINSTALL` to confirm, or `0` to cancel. To change to another system, use **7 > 12**.

<p align="center"><img src="docs/assets/screens/reinstall-ask.png" alt="Reinstall asks you to type REINSTALL" width="701" /></p>

<details>
<summary><b>🔎 The steps as a flowchart</b></summary>

```mermaid
flowchart TD
    A["You type REINSTALL"] --> B["Remembers the IP, SSH port, RAM, CPU, disk, monthly GB and login"]
    B --> C["Sets the old VPS aside"]
    C --> D["Creates a clean VPS from the chosen system"]
    D --> E["Puts the settings back"]
    E --> F{"Did it work?"}
    F -->|Yes| G["The old one is removed"]
    F -->|No| H["The old one comes back"]
```

</details>

---

### 6.4 Resource Tuning & Live Modifications (Menu 7)

RAM, CPU, disk and speed change **while the VPS runs**, for one VPS or for several at once.

<p align="center"><img src="docs/assets/screens/edit-menu.png" alt="The edit menu" width="693" /></p>

Here `web1` gets 3 GB of RAM, and `free -m` inside it shows the new size straight away (menu 9 opens the shell):

<p align="center"><img src="docs/assets/demos/change-ram-live.gif" alt="Changing the RAM of a running VPS and checking it in its shell" width="100%" /></p>

<p align="center"><img src="docs/assets/screens/shell-ram.png" alt="free -m inside the VPS shows the new RAM" width="701" /></p>

---

### 6.5 Port Forwarding & Conflict Detection (Menu 11)

<p align="center"><img src="docs/assets/diagrams/ports.svg" alt="Ports of the server going to different VPSs" width="100%" /></p>

**Add a rule in 5 questions:** which VPS, the port on your server, the port inside the VPS, TCP or UDP, and which address accepts connections (`0.0.0.0` is everywhere).

<p align="center"><img src="docs/assets/demos/port-forward.gif" alt="Adding a port forward from 8080 to web1 port 3000" width="713" /></p>

**All rules in one list.** The SSH port of each VPS is there too.

<p align="center"><img src="docs/assets/screens/ports-menu.png" alt="The list of port forwards" width="817" /></p>

**A port that is already taken is caught before it does harm.** Here port 443 belongs to Caddy, so VPSForge warns and asks:

<p align="center"><img src="docs/assets/screens/ports-conflict.png" alt="Warning: port 443 is already used by Caddy" width="100%" /></p>

**What is really open right now** (choice 5) reads the live firewall:

<p align="center"><img src="docs/assets/screens/ports-nat.png" alt="Active NAT rules" width="100%" /></p>

---

### 6.6 Domain Reverse Proxy & Auto-SSL via Caddy (Menu 12)

<p align="center"><img src="docs/assets/diagrams/https.svg" alt="A visitor reaches an app in a VPS over HTTPS" width="100%" /></p>

<p align="center"><img src="docs/assets/screens/domains-menu.png" alt="The domains menu" width="100%" /></p>

**Give an app a domain:**
1. At your domain provider, make an **A record** that points the domain to your server's IP.
2. In VPSForge: **12 > 1**, pick the VPS and the port. Ports with an app listening on them are found for you.
3. Type the domain, and choose the whole domain or one folder such as `/api`.

<p align="center"><img src="docs/assets/demos/add-domain.gif" alt="Adding a domain to an app in web1" width="821" /></p>

VPSForge then tests the four things that usually go wrong:

<p align="center"><img src="docs/assets/screens/domain-check.png" alt="The four checks after adding a domain" width="100%" /></p>

**From a visitor's side:** first the forwarded port, then the domain.

<p align="center"><img src="docs/assets/demos/visitor.gif" alt="A visitor opens the forwarded port and the domain" width="385" /></p>

**Later:** **12 > 2** lists your domains. Pick one to test it, remove it or edit its config.

<p align="center"><img src="docs/assets/screens/domains-list.png" alt="The list of domains" width="693" /></p>

<p align="center"><img src="docs/assets/screens/domain-actions.png" alt="What you can do with a domain" width="693" /></p>

**Cloudflare:** with the orange cloud on, apps see Cloudflare's address instead of the visitor's. **12 > 3** passes on the real one.

<p align="center"><img src="docs/assets/screens/cloudflare.png" alt="Cloudflare real IP setup" width="693" /></p>

---

### 6.6b Sites from MY computer: reverse tunnels (Menu 12 > 4)

Your PC has no public address and the home router blocks incoming connections. The tunnel turns it around: the PC opens a connection **out** to a VPS, and visitors come back through it.

<p align="center"><img src="docs/assets/diagrams/tunnel.svg" alt="A site on a home PC reached through the server" width="100%" /></p>

<p align="center"><img src="docs/assets/screens/tunnels-menu.png" alt="The tunnels menu" width="693" /></p>

**1. Make the tunnel.** Choose the VPS, the port on it, the port of your site on the PC, and a **domain** (HTTPS) or a **public port**.

<p align="center"><img src="docs/assets/demos/tunnel-add.gif" alt="Adding a tunnel with a domain" width="735" /></p>

**2. Connect your computer.** Choose what runs your site:

| Choice | What you get |
|---|---|
| **Windows** | One line and a password. Paste it once in PowerShell: it saves the key, adds a hidden auto-start task and a desktop icon with On / Off / Delete. |
| **Linux / macOS / OpenWrt** | One line. It saves the key and keeps the tunnel running by itself (systemd, launchd or procd). |
| **More** | Try it once, make a **new key** (takes the access back), or remove a setup. |
| **Show settings** | Host, port, user, key: for a router or your own script. |

<p align="center"><img src="docs/assets/screens/tunnel-linux.png" alt="The one line to paste on Linux or macOS" width="100%" /></p>

<p align="center"><img src="docs/assets/demos/tunnel-connect.gif" alt="Pasting the line on a laptop, then opening the site through its public domain" width="100%" /></p>

**3. Watch it.** *My tunnels* shows whether your PC is connected. Pick one to start, stop, edit or delete it.

<p align="center"><img src="docs/assets/screens/tunnels-list.png" alt="A connected tunnel in the list" width="817" /></p>

<p align="center"><img src="docs/assets/screens/tunnel-actions.png" alt="What you can do with a tunnel" width="693" /></p>

> The password only downloads the setup, and it changes every time the line is shown. Computers that are already connected keep working.

**Who can do what.** The line and password belong to a limited login that exists only for that tunnel port. It cannot open a shell, cannot open any other port and cannot reach other services in the VPS, so it is safe to hand to a friend whose site cannot be exposed otherwise. Cloud firewalls (Oracle VCN, Google VPC) are yours: open the public TCP port there yourself.

**Coming back after a drop.** If the computer or router loses the connection without closing it (reboot, new internet address), the VPS frees the port after about 45 seconds. A watchdog in the VPS also cuts a login that stayed connected without its port, so a Dropbear client that did not notice the refusal connects again. The tunnel is back in about a minute and a half.

**Support tunnels for several routers (menu 12 > 4 > 3).** Choose the VPS, the first port and how many routers. Each router gets its own port, its own login and its own key, and the settings of each one are printed, with the server's host key. A router can only open its own port, so a leaked key is taken back (*More > new key*) without touching the others.

**Manage them** in *My tunnels*: one table with each tunnel's state (`ACTIVE - connected`, `ACTIVE - waiting for your PC`, `STOPPED`), and start / stop / edit / delete for one tunnel or for all tunnels of a VPS.

---

### 6.6c VPN (Menu 12 > 5)

Turn a VPS into a VPN for your phones, computers and routers. All their internet goes out through the VPS, with its IP and its speed. To anyone watching, the main one (Reality) looks like a normal HTTPS visit to a big website.

<p align="center"><img src="docs/assets/diagrams/vpn.svg" alt="Phones and routers connect to one VPS with several protocols" width="100%" /></p>

<p align="center"><img src="docs/assets/screens/vpn-menu.png" alt="The VPN menu" width="701" /></p>

#### Create a VPN (12 > 5 > 1)
Five questions: the VPS, the public port (8443 by default), the website it looks like, whether to add Tailscale, and a last look. Then add your first device.

<p align="center"><img src="docs/assets/demos/vpn-create.gif" alt="Creating a VPN and its first device" width="100%" /></p>

The last step lists **every port the VPN uses**. Open them in your cloud provider's firewall. With port `8443` they were:

| Protocol | Port on the server |
|---|---|
| VLESS + Reality | TCP `8443` |
| VLESS + TLS | TCP `18443` (VPN port + 10000) |
| QR page and subscription link | TCP `8444` (VPN port + 1) |
| Hysteria2, WireGuard, AmneziaWG | one UDP port each, the first free one from a tested list |
| sing-box Reality and TLS + Vision (routers) | one TCP port each, the first free one |

The VPN screen always shows the real ports, together with each device's GB, days left and whether it is in use:

<p align="center"><img src="docs/assets/screens/vpn-overview.png" alt="The VPN screen with one device" width="100%" /></p>

#### Add a device (12 > 5 > 2)
A name, a **data limit in GB** and a **number of days** (0 is unlimited for both). A device switches itself off when one of them runs out (checked every 5 minutes). **12 > 5 > 4** gives it new GB and days from today.

#### Connect it
Free apps: **v2rayNG** (Android), **Streisand** or **V2Box** (iPhone), **v2rayN** (Windows), and the WireGuard or AmneziaWG apps.

<p align="center"><img src="docs/assets/screens/vpn-device-menu.png" alt="Seven ways to connect a device" width="100%" /></p>

| Choice | Best for |
|---|---|
| **1) QR code** | a phone: scan it in the app |
| **2) Links** | pasting one protocol by hand |
| **3) Page with QR** | sending it to someone; the page closes after 10 minutes |
| **4) Subscription link** | the easiest: add it once, and *Update* always brings the current links and shows the GB and days left |
| **5) WireGuard / 6) AmneziaWG** | the `.conf` file and its QR code |
| **7) Router** | everything a router needs in one screen |

<p align="center"><img src="docs/assets/screens/vpn-qr.png" alt="A QR code in the terminal (this one opens the project page)" width="380" /></p>

<p align="center"><sub>The QR code in this picture opens this project's page, not a VPN.</sub></p>

<p align="center"><img src="docs/assets/screens/vpn-subscription.png" alt="The permanent subscription link" width="100%" /></p>

<details>
<summary><b>🔗 The six links of a device, and which to use</b></summary>

| Link ends in | Protocol | For |
|---|---|---|
| `-REALITY` | Xray VLESS + Reality + Vision | phones and computers, the default |
| `-HY2` | Hysteria2 (UDP) | phones and computers, weak or lossy networks |
| `-TLS` | Xray VLESS + TLS | apps without Reality |
| `-TLS-ROUTER` | the same, without a browser fingerprint | routers |
| `-REALITY-ROUTER` | sing-box Reality | routers with sing-box 1.14.8 or newer |
| `-TLS-VISION-ROUTER` | sing-box TLS + Vision | routers |

The name starts with the server, the VPS, the days and the GB, for example `203.0.113.10-vpn1-30d-50GB-REALITY`.

<p align="center"><img src="docs/assets/screens/vpn-links.png" alt="The links of one device, with the keys covered" width="100%" /></p>

</details>

<details>
<summary><b>🛜 The Router screen</b></summary>

<p align="center"><img src="docs/assets/screens/vpn-router.png" alt="AmneziaWG, WireGuard and the router links in one screen, with the keys covered" width="100%" /></p>

</details>

#### Change it later (12 > 5 > 7)
Change the website of each protocol, move Hysteria2 to another port, restart the VPN, or make new keys. New keys and new website names need new links on every device; the subscription link brings them by itself.

#### Tailscale (12 > 5 > 8)
The VPN's VPS can also be an **exit node of your own Tailscale network**. You get a sign-in link; after you sign in, allow the exit node in your Tailscale admin page. Removing the VPN signs it out.

#### Devices and reboots

- **Changing one device no longer cuts the others.** Adding, removing or switching off a device (also by its data limit or days) leaves the other users connected on every protocol, and Hysteria2 bytes now count in the data limit. sing-box keeps 16 unused identities loaded for new devices. It still restarts once: on the first update to v5.0.13 or later, when those 16 are used up, when a device that was switched off before the last restart is renewed, and when ports, the SNI, keys, certificates or the program change. A removed device may stay connected to sing-box until the next restart, but nothing it asks for reaches the internet.
- **Check a reboot:** `sudo bash /opt/vpsforge/repo/scripts/reboot-check.sh save` before, the same with `compare` after. It lists what did not come back (network card, kernel settings, modules, each VPS with its services, tunnels, ports and NAT) and changes nothing.

#### Router settings (OpenWrt)

VPSForge never touches the router; these are the settings that measured best on a MT7621 router (OpenWrt 25.12), for the person who sets it up:
- **Best protocol: AmneziaWG 2.0** (about 150 Mbps both ways), with **MTU 1340**.
- **sing-box 1.14.8 mipsle-softfloat** with `GOGC=200` for the `-REALITY-ROUTER` link (about 33/60 Mbps) or the `-TLS-ROUTER` link (30/55); the other links (`-REALITY`, `-TLS`) pick AES and give about 18/36.
- **BBR + fq** (`net.ipv4.tcp_congestion_control=bbr`, `net.core.default_qdisc=fq`), **software flow offloading** on, **`packet_steering=1`** and **irqbalance**.
- Hysteria2 and smux/h2mux are slower on the router; do not use them there.

**Speed:** measured from Frankfurt to a 1-CPU ARM VPS in Jeddah with Ookla speedtest: about **410 Mbit/s down / 570 up**, against 138 / 310 with WireGuard (the server's single CPU is at 100%: more CPUs give more speed). Normal HTTPS browsing needs even less CPU (Xray's *Vision* passes already-encrypted data through without encrypting it twice).

**Clean:** removing a device stops it at once; removing the VPN (12 > 5 > 6) removes its programs, services and files from the VPS and its port from the server. Deleting the VPS or `vpsforge uninstall` remove everything too.

---

### 6.7 Snapshots & Compressed Backups (Menu 13)

| | Snapshot | Backup |
|---|---|---|
| **Where** | on the same server, same disk | a file in `/opt/vpsforge-backups` |
| **Speed** | instant | minutes, by size |
| **Good for** | before a risky change | keeping a copy, moving to another server |

<p align="center"><img src="docs/assets/screens/backups-menu.png" alt="The snapshots and backups menu" width="718" /></p>

#### Snapshots: go back in time

<p align="center"><img src="docs/assets/diagrams/snapshot.svg" alt="A snapshot shares its blocks until something changes" width="100%" /></p>

<p align="center"><img src="docs/assets/demos/snapshot.gif" alt="Making a snapshot named before-update" width="626" /></p>

**Something broke? Restore it (13 > 3).** Changes made after the snapshot are lost, so VPSForge asks first. The VPS keeps its current IP and SSH port.

<p align="center"><img src="docs/assets/demos/snapshot-restore.gif" alt="Restoring the snapshot" width="100%" /></p>

#### Backups: keep or move a VPS

<p align="center"><img src="docs/assets/diagrams/backup.svg" alt="A backup file moves a VPS to another server" width="100%" /></p>

**Export (13 > 5)** makes one compressed `.tar` file and tests that it can be read. **Inspect (13 > 7)** shows what is in it.

<p align="center"><img src="docs/assets/demos/backup-export.gif" alt="Exporting a backup and looking inside it" width="100%" /></p>

<p align="center"><img src="docs/assets/screens/backup-inspect.png" alt="The details stored in a backup file" width="693" /></p>

**Move to another server:**
1. Export the VPS here.
2. Copy the file: `scp /opt/vpsforge-backups/FILE.tar root@NEW-SERVER:/opt/vpsforge-backups/`
3. There: **13 > 6**, pick the file. If the name, a port or a domain is already taken, it asks what to do.

#### Clone: an instant copy to try things on

The copy gets its own IP and SSH port. Break it, delete it, and the original never notices.

<p align="center"><img src="docs/assets/demos/clone.gif" alt="Cloning web1 with one command" width="100%" /></p>

---

### 6.8 Settings, updates and uninstall (Menu 14)

<p align="center"><img src="docs/assets/screens/settings-menu.png" alt="The settings menu" width="801" /></p>

**Repair Connection (14 > 3)** is the first thing to try when a VPS stops answering: it fixes its network, DNS, SSH and port forward.

**Update or go back to an older version (14 > 4):**

<p align="center"><img src="docs/assets/diagrams/update.svg" alt="The six steps of an update" width="100%" /></p>

<p align="center"><img src="docs/assets/screens/update-menu.png" alt="The version manager" width="693" /></p>

<details>
<summary><b>📋 The list of releases</b></summary>

<p align="center"><img src="docs/assets/screens/cli-update-list.png" alt="vpsforge update --list" width="693" /></p>

</details>

**Uninstall (14 > 7)** puts the server back as it was. Look first, nothing is changed: `vpsforge uninstall --dry-run`

<p align="center"><img src="docs/assets/screens/cli-uninstall.png" alt="The start of an uninstall dry run" width="100%" /></p>

---

## 7. ⚙️ Engineering Secrets & Core Algorithms

### 7.1 Copy-on-Write & Instant Snapshots

A plain folder (`dir` storage) copies every byte for each snapshot, which takes minutes. VPSForge prefers **ZFS**, then **BTRFS**, and uses a plain folder only when the kernel has neither. With both, a snapshot is a second pointer to the same blocks, and only what changes later takes space (the moving picture is in [6.7](#67-snapshots--compressed-backups-menu-13)).

| | ZFS | BTRFS |
|---|---|---|
| Used when | the server can load ZFS | ZFS is not available |
| Instant snapshots and clones | yes | yes |
| `df -h` inside a VPS shows | only its own disk | the whole pool |
| Size of the pool | 70% of the free disk (at least 10 GB) | the same |

---

### 7.2 Automated Live Storage Migration
If an existing server has containers running on the default `dir` storage driver, VPSForge automatically moves them to a faster pool (ZFS, else BTRFS) without losing containers or configurations:

```mermaid
flowchart TD
    StartMigration["ensure_setup.sh detects default storage pool is 'dir'"] --> HasContainers{"Are containers present?"}
    HasContainers -->|No| RecreateClean["Delete dir pool & create a ZFS / BTRFS default pool"]
    HasContainers -->|Yes| CreateTemp["Create a temporary ZFS / BTRFS pool"]
    CreateTemp --> StopRunning["Stop all active containers gracefully"]
    StopRunning --> MoveToTemp["Move each VPS to the temporary pool"]
    MoveToTemp --> DetachProfiles["Detach root disk device from default profile"]
    DetachProfiles --> DeleteDirPool["Delete legacy 'dir' storage pool"]
    DeleteDirPool --> CreateBtrfsDefault["Create the new 'default' pool"]
    CreateBtrfsDefault --> RebindProfile["Re-bind root disk device to default profile"]
    RebindProfile --> MoveBack["Move each VPS back"]
    MoveBack --> DestroyTemp["Delete the temporary pool"]
    DestroyTemp --> RestartContainers["Restart containers that were previously running"]
    RestartContainers --> MigrationComplete["Done"]
```

The VPSs are stopped while they move. A server on BTRFS can switch to ZFS with **14 > 8**.

---

### 7.3 Monthly Traffic Quotas & Throttling

<p align="center"><img src="docs/assets/diagrams/quota.svg" alt="The counter fills up, the speed drops, and a new month starts over" width="100%" /></p>

Every 5 minutes cron runs `vpsforge quota-check`. It reads the traffic counters of every VPS from Incus and adds what is new to a monthly total, so a restart loses nothing. A VPS over its limit is slowed to 1 Mbit instead of being stopped, so you can still log in. A new month or a higher limit gives the full speed back.

<details>
<summary><b>🔎 The check as a flowchart</b></summary>

```mermaid
flowchart TD
    Cron["cron, every 5 minutes"] --> Read["Read the network counters of every VPS from Incus"]
    Read --> Month{"A new month?"}
    Month -->|Yes| Zero["Start the total from zero, full speed"]
    Month -->|No| Add["Add what is new to the monthly total"]
    Zero --> Add
    Add --> Cmp{"Total at or over the limit?"}
    Cmp -->|Yes| Slow["Remember the real speed, then set 1 Mbit both ways"]
    Cmp -->|"No, and it was slowed"| Back["Put the real speed back"]
    Cmp -->|No| Next["Next VPS"]
    Slow --> Next
    Back --> Next
```

</details>

---

### 7.4 SSH 1-Click Repair & Native LXC Container Architecture
Incus system containers run full-system init (`systemd` as PID 1). Rather than using artificial container markers (such as legacy `/.dockerenv`), VPSForge operates on native LXC virtualization detection (`systemd-detect-virt` -> `lxc`).

When guest connectivity or service issues occur, 1-Click Repair restores network interfaces, DNS, and SSH services transparently:

```mermaid
flowchart TD
    SSHFailed["OpenSSH Service fails or hangs on boot"] --> RepairTrigger["User triggers 'Repair Connection'"]
    RepairTrigger --> RefreshProfile["Apply Incus compatibility profile & restart instance"]
    RefreshProfile --> ConfigGuestOpt["Ensure guest locale and clean container environment"]
    ConfigGuestOpt --> ReWriteNet["Re-apply static network configuration inside guest"]
    ReWriteNet --> RestartSSHD["Ensure SSH is installed, configured & active"]
    RestartSSHD --> RebuildNATRules["Rebuild host iptables DNAT forwarding"]
    RebuildNATRules --> SuccessConnect["SSH connection immediately functional!"]
```

---

### 7.5 In-Place Auto-Update & Version Switcher
VPSForge enforces a **Single Source of Truth** architecture with atomic synchronization between the canonical Git repository (`/opt/vpsforge/repo`) and the active production runtime (`/opt/vpsforge`):

```mermaid
flowchart TD
    UpdateRun["User runs: vpsforge update [latest|tag]"] --> SafeStash["Auto-stash uncommitted changes & backup local commits"]
    SafeStash --> FetchAll["Fetch all remote branches & tags from GitHub"]
    FetchAll --> ResolveTarget["Find the version: latest or a tag"]
    ResolveTarget --> CheckoutRef["Checkout resolved commit in /opt/vpsforge/repo"]
    CheckoutRef --> StagedBuild["Stage lib/ and vpsforge.sh in temporary staging directory"]
    StagedBuild --> ChmodExec["Apply executable permissions (chmod 755)"]
    ChmodExec --> AtomicSwap["Atomic Swap: replace /opt/vpsforge/lib & purge deleted files"]
    AtomicSwap --> VerifyInstall{"Verify Integrity: diff -r -q active repo?"}
    VerifyInstall -->|Fail| Rollback["Auto-Rollback to previous version backup"]
    VerifyInstall -->|Pass| SaveCommit["Write .installed_commit metadata & refresh symlinks"]
    SaveCommit --> ReExec["Re-exec active script in-memory for instant live reload"]
```

---

## 8. 📂 Project File Directory & Module Structure

**Rule: every function lives in its own file, named after the function, inside a folder named after its topic.**
`lib/load_vpsforge_lib.sh` (`load_vpsforge_lib`) sources every file under `lib/`, so folders can be reorganized freely.

```
vpsforge.sh                  # Entry point & CLI dispatcher
install.sh                   # Installer (records the server's original state first)
release.sh                   # Git release tagging script
scripts/
  check.sh                   # bash -n on every script + one-function-per-file rule
  test.sh                    # Offline unit tests (no root / incus needed)
  e2e.sh                     # End-to-end test of every feature on a real VPS (root)
  space-test.sh              # Measures real disk use of snapshots/backups/deleted VPSs
  ui-test.py                 # Drives every real menu through a terminal and checks the result on the server
  vpn-test.sh                # VPN end to end: devices, limits, QR page, removal (real host, root)
  reboot-check.sh            # Compares the server and its VPSs before and after a reboot (only reads)
lib/
  load_vpsforge_lib.sh                  # load_vpsforge_lib: loads constants, then every function file
  core/
    common/                  # constants, small helpers (pause, ram_mb, is_valid_username)
    vps/                     # create/ guest/ image/ network/ user/ ssh_port/ state/ preserve/ profile/ reinstall/ repair/
    network/                 # host/ ip/ guest/ ssh/
    firewall/                # rules/ persistence/ bulk/ display/ isolation/ metadata/
    resources/               # cpu/ ram/ disk/ network/ traffic/ host/ allocation/ device/
    selection/               # interactive/ numbering/ parser/
    setup/                   # install/ storage/ compat/ kernel/ update/ preinstall/
    proxy/caddy/             # Caddy install, validate-or-rollback, IP follow, conflict checks
    proxy/tunnel/            # reverse tunnels: records, limited logins, Windows setup script
    proxy/vpn/               # VPN (Xray, sing-box, Hysteria2, WireGuard, AmneziaWG, Tailscale): devices, limits, links
    backups/                 # list / delete / clean orphaned backups
    incus/                   # keeps Incus healthy: pause updates, self-test, online repair
    uninstall/               # vpsforge uninstall: puts the server back as it was
  dashboard/
    main/                    # dashboard table + main loop
    1-add ... 14-settings/   # numbered menus; actions grouped in sub-folders (menu/, actions/, selection/ ...)
    dashboard_helper.py      # Python helper that builds the stats table
docs/assets/                 # Pictures of this README: screens/ demos/ diagrams/
```

### Keeping the host clean
- Deleting a VPS removes its snapshots, offers to delete its backups, removes its firewall rules and proxy config, and returns the freed space to the real disk (`reclaim_pool_space`; also automatic every Sunday).
- `vpsforge uninstall` removes containers, snapshots, backups, the storage pool, bridge, firewall rules, proxy configs, cron/system files and VPSForge itself, and restores `ip_forward`. It also purges the packages VPSForge installed (using the record in `/opt/vpsforge/.pre_install`). Use `--dry-run` to preview, `--keep-backups` to keep backups.
- `vpsforge tidy` additionally empties the apt cache, trims the system journal (200 MB cap), removes old kernels and deletes damaged backups. It also runs by itself every week (cron).

---

## 9. 🧠 AI / Developer System Reconstruction Guide

<details>
<summary><b>Open the 7-step blueprint</b></summary>

If you are an AI assistant or software engineer tasked with building a similar hypervisor manager from scratch, adhere to this exact blueprint:

1. **Choose Incus over Docker:** Docker is containerized process management; Incus provides complete system init containers with persistent networking, custom kernels/modules, and systemd daemons.
2. **Mandate ZFS or BTRFS Storage:** Directory storage (`dir`) is unusable for production hypervisors due to linear disk copy times. A loopback pool file (70% of the free disk) gives instant Copy-on-Write branching without a dedicated partition.
3. **Deterministic Networking:** Disable DHCP clients inside guest images; write static YAML (Netplan) or interfaces files into the container's rootfs before starting it.
4. **Calculated Port Offsets:** Establish fixed port formulas (`SSH = 9000 + ID`) to eliminate collision tracking complexity.
5. **Traffic Accounting from Incus:** Read every VPS's interface counters with one `incus list --format json`, and keep a running monthly total, because the counters start from zero when a VPS restarts.
6. **Throttle, Never Kill:** Do not stop a container that used up its quota; set its network limit to 1 Mbit so SSH still works, and remember the real speed to put it back.
7. **Caddy Reverse Proxy Automation:** Use Caddy's `import /etc/caddy/vpsforge/*.caddy` pattern for atomic, zero-downtime subdomain routing and automated SSL certificate lifecycles.

</details>

---

## 10. 💻 CLI Command Reference

Automate VPSForge or integrate it with external billing systems and web control panels using the native CLI:

```bash
vpsforge                         # Launch the interactive terminal dashboard
vpsforge --version               # Check the current version
vpsforge list                    # View a formatted status table of all containers
vpsforge details <vps>           # Print detailed resource, port, proxy, and snapshot metadata
vpsforge start|stop|restart <vps>
vpsforge ram <vps> <MB>          # Set container RAM limit (e.g. vpsforge ram vps1 1024)
vpsforge snapshot <vps> [name]   # Create an instant snapshot
vpsforge backup <vps>            # Export a full self-contained backup (zstd compressed)
vpsforge clone <vps> [new]       # Instant exact copy of a VPS (own IP and SSH port)
vpsforge clean-backups           # List and delete backups whose VPS no longer exists
vpsforge reclaim                 # Give space freed inside the VPS pool back to the real disk
vpsforge tidy                    # reclaim + empty apt cache + trim system logs
vpsforge quota-check             # Traffic quotas, VPN device limits and pending tunnel clean-up (also every 5 minutes by cron)
vpsforge repair-all              # Rebuild all guest static network configs and SSH rules
vpsforge port-forward            # Port-forwarding CLI (add / edit <old rule> <new rule> / delete / list ...)
vpsforge setup                   # Force the full host setup again
vpsforge update [latest|vX.Y.Z]  # Update from GitHub (or switch to a tagged release); --check / --list
vpsforge selftest                # Check that the Incus commands VPSForge needs still work (run after an Incus update)
vpsforge incus status|pin|unpin|repair   # Incus version, pause/allow its updates, repair it
vpsforge uninstall               # Remove everything; --dry-run, --yes, --keep-backups
```

<p align="center"><img src="docs/assets/screens/cli-list.png" alt="vpsforge list in the terminal" width="100%" /></p>

**Check that Incus still does everything VPSForge needs**, for example after an Incus update:

<p align="center"><img src="docs/assets/demos/selftest.gif" alt="vpsforge selftest passes 14 checks" width="338" /></p>

<p align="center"><img src="docs/assets/screens/cli-incus.png" alt="The port-forward usage line and the Incus status" width="100%" /></p>

---

## 11. ✅ What was tested and the known limits

**Tested on a real server:** two Oracle Cloud ARM (Ampere) servers, 1 CPU, about 6 GB RAM, Ubuntu 24.04, Incus 6.0, with real VPSs on them. Full run for v3.0.0:

| Test | Result |
|---|---|
| `scripts/test.sh` (offline, no root) | 113 / 113 |
| `vpsforge selftest` (Incus compatibility) | 14 / 14 |
| `scripts/e2e.sh` (creates its own VPS and tries every feature) | 90 / 90 and 89 / 89 |
| `scripts/ui-test.py` (types into every real menu) | 87 / 87 |
| `scripts/vpn-test.sh` (VPN devices, limits, QR page, removal) | 52 / 52 |
| `scripts/space-test.sh` (snapshots, backups, deleted VPSs leave no files behind) | clean |
| `vpsforge uninstall` on a server with other Incus containers, then reinstall | packages and iptables back as before, other containers kept |

The Windows tunnel script was tried on Windows 10 with Windows OpenSSH against a real tunnel.

**v5.0.17:** the offline tests (`scripts/test.sh`) pass 407 / 407 and `vpsforge selftest` 14 / 14 on an x86 test machine with Ubuntu 24.04. The recordings in this README were made there: creating, changing, cloning, restoring and deleting VPSs, a port forward, a domain, a tunnel and a VPN with one device. That machine's kernel has no WireGuard, so WireGuard did not run there, and no phone or router was connected to its VPN.

**Not tried in the full run above:** x86 servers, other cloud providers, other host systems than Ubuntu 24.04, the VPN inside Alpine / Debian / Rocky VPSs (the installer has paths for them), and the Linux / macOS tunnel line with a site that listens on one address only.

**Limits you should know:**
- Every VPS is **Isolated (unprivileged)**: root inside a VPS is an ordinary user on the server (uid 1000000), so a VPS can be rented to strangers. Docker works in it through crun + fuse-overlayfs. CPU, RAM, network and normal disk use run at full speed; only writes inside a Docker container's own layer (image pulls, builds) go through FUSE and are slower, so keep heavy data in Docker volumes (`-v`), which are native.
- The Docker helpers (crun and fuse-overlayfs) are downloaded once per server from their GitHub releases (sha256 checked); without internet access to GitHub, Docker inside new VPSs will not start.
- The **VPN speed is limited by the CPU of the server**: about 410 Mbit/s down / 570 up on 1 ARM CPU (Frankfurt to Jeddah, Ookla). More CPUs give more speed. Your own internet and the route to the server are limits too.
- The VPN needs its TCP and UDP ports open in the **cloud provider's firewall**, not only on the server ([the list](#66c-vpn-menu-12--5)).
- The VPN programs are downloaded from their GitHub releases (checksum checked) when a VPN is created, so the VPS needs internet access to GitHub.
- A free 1-CPU server cannot give 1 Gbit/s through a VPN; for that use 2-4 CPUs.
- New VPSs start with the password `root`. Change it before you give a VPS to anyone.

---

## 📄 License

VPSForge is open-source software under the MIT License.
