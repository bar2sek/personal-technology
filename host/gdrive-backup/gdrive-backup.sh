#!/usr/bin/env bash
# ==============================================================================
# Nightly Read-Only Google Drive Backup — intel-server
# ==============================================================================
# Deployed to: /usr/local/bin/gdrive-backup.sh
# Triggered by: gdrive-backup.timer (daily at 01:15 local, before garage-nas 02:00 pull)
#
# Behavior:
#   1. Syncs Google Drive (read-only OAuth scope) to /var/mnt/tank/apps/gdrive-backup.
#   2. Exports native Google Docs/Sheets/Slides/Drawings to docx/xlsx/pptx/svg.
#   3. Guards against accidental mass deletion with --max-delete 500 (ZFS Sanoid
#      snapshots on intel-server + garage-nas also provide 30d/2yr rollback).
#   4. Sends an ntfy summary if NTFY_URL is configured in /etc/gdrive-backup.env.
# ==============================================================================
set -euo pipefail

RCLONE_CONF="/etc/rclone/gdrive-backup.conf"
REMOTE="gdrive:"
DEST="/var/mnt/tank/apps/gdrive-backup"
STATUS="OK"
SUMMARY=""

log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

notify() {
  local title="$1"
  local msg="$2"
  local prio="${3:-default}"
  if [[ -f /etc/gdrive-backup.env ]]; then
    # shellcheck disable=SC1091
    source /etc/gdrive-backup.env
  fi
  if [[ -n "${NTFY_URL:-}" ]]; then
    local auth_args=()
    if [[ -n "${NTFY_TOKEN:-}" ]]; then
      auth_args=(-H "Authorization: Bearer ${NTFY_TOKEN}")
    fi
    curl -fsS --max-time 10 \
      "${auth_args[@]}" \
      -H "Title: ${title}" \
      -H "Priority: ${prio}" \
      -d "${msg}" \
      "${NTFY_URL}" >/dev/null 2>&1 || log "WARN: ntfy notification failed"
  fi
}

run_sync() {
  if [[ ! -f "${RCLONE_CONF}" ]]; then
    SUMMARY="Missing rclone config at ${RCLONE_CONF}"
    return 1
  fi

  if [[ ! -d "${DEST}" ]]; then
    SUMMARY="Destination dataset not mounted at ${DEST}"
    return 1
  fi

  log "Starting Google Drive sync -> ${DEST}"
  rclone sync "${REMOTE}" "${DEST}" \
    --config "${RCLONE_CONF}" \
    --drive-export-formats "docx,xlsx,pptx,svg" \
    --fast-list \
    --max-delete 500 \
    --exclude "**/node_modules/**" \
    --exclude "**/.venv/**" \
    --exclude "**/.terraform/**" \
    --exclude "**/.DS_Store" \
    --transfers 4 \
    --checkers 8 \
    --stats-one-line \
    --stats 30s \
    --stats-log-level NOTICE || return 1

  local used files
  used="$(zfs list -H -o used tank/apps/gdrive-backup)"
  files="$(find "${DEST}" -type f | wc -l)"
  SUMMARY="used=${used}, files=${files}"
  log "Google Drive backup complete: ${SUMMARY}"
}

if ! run_sync; then
  STATUS="FAILED"
  SUMMARY="${SUMMARY:-rclone sync failed; check journalctl -u gdrive-backup.service}"
  log "ERROR: ${SUMMARY}"
fi

if [[ "${STATUS}" == "OK" ]]; then
  notify "Google Drive backup OK" "${SUMMARY}" "low"
else
  notify "Google Drive backup FAILED" "${SUMMARY}" "high"
  exit 1
fi
