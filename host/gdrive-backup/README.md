---
title: "Nightly Read-Only Google Drive Backup (rclone + ZFS)"
date: 2026-12-31
tags:
  - homelab/backups
  - rclone
  - google-drive
  - zfs
  - systemd
status: evergreen
aliases:
  - "Google Drive Backup"
  - "intel-server rclone Backup"
---

# ☁️ Nightly Read-Only Google Drive Backup (`intel-server` → `garage-nas`)

macOS Time Machine explicitly excludes Apple FileProvider cloud storage mounts (`~/Library/CloudStorage/GoogleDrive-*`), and native Google Docs/Sheets/Slides on macOS are only `.gdoc`/`.gsheet` web-shortcut stubs. This stack backs up Google Drive directly onto `intel-server`'s ZFS `tank` pool using a **strictly read-only** OAuth token (`drive.readonly`), exporting native Google Workspace files to portable Office/SVG formats, and piggybacking on Sanoid + `garage-nas` nightly pull replication.

---

## 🏗️ Architecture & Nightly Schedule

```mermaid
graph LR
    GD["Google Drive<br>(Read-Only OAuth Scope)"] -->|"01:15 rclone sync<br>export docx/xlsx/pptx/svg"| ZFS["intel-server<br>tank/apps/gdrive-backup<br>(lz4, Sanoid recursive)"]
    ZFS -->|"02:00 syncoid pull<br>(zfsbackup hold,send)"| NAS["garage-nas<br>vault/backups/intel-server/apps"]
    ZFS -->|"Success / Failure summary"| NTFY["ntfy (127.0.0.1:8085)<br>topic: homelab-alerts"]
```

- **Read-Only Isolation:** OAuth scope is strictly `drive.readonly`; `intel-server` can never edit or delete files in Google Drive.
- **Deletion Guard + Point-in-Time Rollback:** `--max-delete 500` stops an accidental upstream wipe from clearing the local mirror, while Sanoid (`recursive = zfs` on `tank/apps`) keeps 24 hourly / 30 daily / 3 monthly ZFS snapshots replicated nightly to `garage-nas`.
- **Portable Exports:** Native Google Docs, Sheets, Slides, and Drawings are exported automatically as `.docx`, `.xlsx`, `.pptx`, and `.svg`.
- **Exclusions:** Skips build/dependency caches (`node_modules/`, `.venv/`, `.terraform/`, `.DS_Store`).

---

## 📦 Files

| File | Target on `intel-server` | Purpose |
| :--- | :--- | :--- |
| `gdrive-backup.sh` | `/usr/local/bin/gdrive-backup.sh` | `rclone sync` runner with `--max-delete 500`, ZFS size/file summary, and optional `ntfy` Bearer-auth alerting |
| `gdrive-backup.service` | `/etc/systemd/system/gdrive-backup.service` | Oneshot systemd unit (`Nice=10`, `IOSchedulingClass=idle`) |
| `gdrive-backup.timer` | `/etc/systemd/system/gdrive-backup.timer` | Daily schedule at `01:15` local time (before `garage-nas` 02:00 RTC wake) |
| *(runtime secret)* | `/etc/rclone/gdrive-backup.conf` (`0600`) | Personal GCP Desktop OAuth client + read-only refresh token (never committed to Git) |
| *(runtime secret)* | `/etc/gdrive-backup.env` (`0600`) | `NTFY_URL` (`http://127.0.0.1:8085/homelab-alerts`) + write-only `NTFY_TOKEN` |

---

## 🚀 Setup & Deployment

### 1. Google Cloud Desktop OAuth Client (Free Personal Project)
1. Create a personal project in Google Cloud Console (`homelab-rclone-backup`) and enable the **Google Drive API**.
2. Under **Google Auth Platform → Branding**, fill in App name, Support/Developer emails, and **App domain** (`https://bar2sek.com`, `https://bar2sek.com/privacy`, authorized domain `bar2sek.com`) and save.
3. Under **Audience**, click **Publish app** → **In production** (prevents Google's 7-day Testing refresh-token expiry; no Google verification submission is needed for personal use).
4. Under **Clients**, create a **Desktop app** client (`intel-server-rclone`) and store the Client ID and Client Secret securely.

### 2. Authorize `rclone` on Mac (Read-Only)
```bash
umask 077 && rclone config create gdrive drive scope=drive.readonly client_id='<CLIENT_ID>' client_secret='<CLIENT_SECRET>' --config /tmp/gdrive-backup.conf
rclone lsd gdrive: --config /tmp/gdrive-backup.conf
```

### 3. Deploy Dataset, Config & Timer to `intel-server`
```bash
scp /tmp/gdrive-backup.conf host/gdrive-backup/gdrive-backup.sh host/gdrive-backup/gdrive-backup.service host/gdrive-backup/gdrive-backup.timer intel-server:/tmp/ && rm -f /tmp/gdrive-backup.conf
```

```bash
ssh intel-server 'sudo zfs create -p tank/apps/gdrive-backup && sudo install -d -m 700 /etc/rclone && sudo install -m 600 -o root -g root /tmp/gdrive-backup.conf /etc/rclone/gdrive-backup.conf && sudo install -m 755 -o root -g root /tmp/gdrive-backup.sh /usr/local/bin/gdrive-backup.sh && sudo install -m 644 -o root -g root /tmp/gdrive-backup.service /etc/systemd/system/gdrive-backup.service && sudo install -m 644 -o root -g root /tmp/gdrive-backup.timer /etc/systemd/system/gdrive-backup.timer && rm -f /tmp/gdrive-backup.conf /tmp/gdrive-backup.sh /tmp/gdrive-backup.service /tmp/gdrive-backup.timer && sudo systemctl daemon-reload && sudo systemctl enable --now gdrive-backup.timer'
```

Creating `tank/apps/gdrive-backup` under `tank/apps` automatically inherits `compression=lz4`, `atime=off`, Sanoid recursive snapshots, and `zfsbackup` `hold,send` permissions for `garage-nas`.

### 4. `ntfy` Alerting (`/etc/gdrive-backup.env`)
Ensure `/var/mnt/tank/apps/ntfy/server.yml` uses `base-url: "https://ntfy.bar2sek.com"`, create a publish-only `backups` user with `write-only` access to `homelab-alerts`, and write `/etc/gdrive-backup.env` (`0600`, `root:root`) with `NTFY_URL` and `NTFY_TOKEN`.

---

## ✅ Verification

```bash
ssh intel-server 'sudo systemctl start gdrive-backup.service && sudo journalctl -u gdrive-backup.service -n 15 --no-pager'
ssh intel-server 'zfs list -t snapshot -r tank/apps/gdrive-backup | tail -n 5'
```

- Verified 2026-12-31: initial sync pulled **37.0 GiB / 40,152 files** (including gitignored private files and exported `.docx`/`.xlsx`/`.pptx` files); incremental scan completed in **1m 02s** with **0 errors**, Sanoid hourly snapshots created automatically, and `ntfy` push verified on iPhone (`https://ntfy.bar2sek.com` → `homelab-alerts`).

---

## 🛠️ Troubleshooting & Gotchas

- **Google Drive `403 cannotDownloadAbusiveFile`:** Google's AV scanner blocks downloads of flagged legacy executables/archives, causing `rclone sync` to exit non-zero and skip deletions. Delete the flagged files from Google Drive (preferred) or exclude their path.
- **`--stats-log-level NOTICE`:** Without this flag, `rclone --stats 30s` logs at `INFO` level and prints no periodic progress lines in `journalctl`.
- **Bash `set -e` inside `if ! run_sync`:** Bash disables `errexit` inside any function called in an `if` condition; keep `|| return 1` on the `rclone sync` command so sync failures properly trigger `STATUS="FAILED"` and high-priority `ntfy` alerts.
