---
title: "Ubuntu Server Autoinstall (cloud-init)"
date: 2026-12-20
tags:
  - homelab/architecture
  - linux/ubuntu
  - cloud-init
status: in-progress
aliases:
  - "Host Cloud-Init"
---

# Ubuntu Server Autoinstall (`cloud-init`)

Declarative bare-metal Ubuntu 24.04 LTS provisioning templates for the consolidated homelab hosts (see [[115-single-node-hybrid-consolidation|docs/115]]).

## Design Invariants

- **OS disk only:** `cloud-init` formats only the matched NVMe boot drive(s). Data drives (SATA SSDs / HDDs) are never touched by autoinstall, so re-imaging an OS drive can never wipe a ZFS data pool.
- **Zero secrets in Git:** `user-data.example.yaml` holds placeholders (`__PASSWORD_HASH__`, `__SSH_PUBKEY__`). Rendered `user-data` files are gitignored (`host/cloud-init/*/user-data`).
- **Key-only SSH:** Password SSH is disabled (`allow-pw: false`); the local password hash is strictly for physical console fallback.

## Hosts

| Directory | Host | Boot Storage | Notes |
| :--- | :--- | :--- | :--- |
| `garage-nas/` | Ryzen 7 3800X | Single 1TB NVMe (`/dev/nvme0n1`) | Temporary bridge host during rack rebuild, then final RTC-wake pull-backup NAS. |
| `intel-server/` *(upcoming)* | Intel `ASUS PRIME B760M-A AX D4` | Mirrored 2× 1TB Crucial NVMe | Permanent 24/7 all-flash Docker/ZFS host. |

## Step-by-Step: Render & Boot via Local HTTP Seed

Serving `user-data` over HTTP from your workstation avoids re-flashing USB sticks when iterating.

### 1. Render `user-data` Locally (Gitignored)

Run from `personal-technology/`:

```bash
PW_HASH=$(openssl passwd -6)
SSH_KEY=$(cat ~/.ssh/id_ed25519.pub)
python3 -c '
import pathlib, sys
src = pathlib.Path("host/cloud-init/garage-nas/user-data.example.yaml").read_text()
out = src.replace("__PASSWORD_HASH__", sys.argv[1]).replace("__SSH_PUBKEY__", sys.argv[2])
pathlib.Path("host/cloud-init/garage-nas/user-data").write_text(out)
' "$PW_HASH" "$SSH_KEY"
```

### 2. Serve the Seed Directory Over HTTP

Find your Mac's LAN IP (`ipconfig getifaddr en0`) and start a temporary HTTP server:

```bash
python3 -m http.server 8000 --directory host/cloud-init/garage-nas
```

### 3. Boot Ubuntu 24.04 LTS Server ISO

1. Boot the target machine from a standard Ubuntu 24.04 LTS Server USB installer.
2. At the GRUB menu (`Try or Install Ubuntu Server`), press **`e`** to edit the boot entry.
3. On the `linux /casper/vmlinuz ...` line, append (before `---`):
   ```text
   autoinstall ds=nocloud-net;s=http://<MAC_LAN_IP>:8000/
   ```
4. Press **`Ctrl+X`** or **`F10`** to boot. Watch the Mac terminal for `GET /meta-data` and `GET /user-data` (HTTP `200`).
5. The installer runs unattended and reboots automatically. Remove the USB stick at reboot.

## Verification After Reboot

```bash
ssh admin@<HOST_IP> "hostnamectl && lsblk -o NAME,SIZE,MODEL,FSTYPE,MOUNTPOINTS && zfs version"
```

Confirm:
- SSH logs in with your `ed25519` key (no password prompt) and `sudo true` succeeds.
- Only `/dev/nvme0n1` is partitioned for Ubuntu; all SATA drives (`/dev/sd*`) are untouched.
- If the NVMe previously held Talos/Ceph/Windows partitions, `subiquity` wipes them cleanly on `/dev/nvme0n1`.
