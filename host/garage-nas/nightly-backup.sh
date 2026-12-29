#!/usr/bin/env bash
# ==============================================================================
# Nightly Pull-Only ZFS Backup & RTC-Wake Poweroff — garage-nas
# ==============================================================================
# Deployed to: /usr/local/bin/nightly-backup.sh
# Triggered by: garage-nas-backup.service (on boot, after network-online & zfs)
#
# Behavior:
#   1. Pulls incremental ZFS snapshots from intel-server (read-only zfsbackup).
#   2. Prunes vault snapshots per /etc/sanoid/sanoid.conf.
#   3. On the 1st of the month, runs a full `zpool scrub -w vault`.
#   4. Arms the motherboard RTC wakealarm for the next 02:00 local time.
#   5. Auto-powers off ONLY during the nightly window (01:00-05:59) unless
#      /run/no-auto-poweroff exists, so daytime maintenance boots stay online.
# ==============================================================================
set -euo pipefail

PRIMARY_HOST="10.0.1.96"
PRIMARY_USER="zfsbackup"
SSH_KEY="/root/.ssh/id_ed25519_syncoid"
WAKE_HOUR="02:00"
STATUS="OK"
SUMMARY=""

log() {
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

notify() {
  local title="$1"
  local msg="$2"
  local prio="${3:-default}"
  if [[ -f /etc/garage-nas-backup.env ]]; then
    # shellcheck disable=SC1091
    source /etc/garage-nas-backup.env
  fi
  if [[ -n "${NTFY_URL:-}" ]]; then
    curl -fsS --max-time 10 \
      -H "Title: ${title}" \
      -H "Priority: ${prio}" \
      -d "${msg}" \
      "${NTFY_URL}" >/dev/null 2>&1 || log "WARN: ntfy notification failed"
  fi
}

arm_rtc_wake() {
  local now_epoch target_epoch
  now_epoch="$(date +%s)"
  target_epoch="$(date -d "today ${WAKE_HOUR}" +%s)"
  if (( target_epoch <= now_epoch + 300 )); then
    target_epoch="$(date -d "tomorrow ${WAKE_HOUR}" +%s)"
  fi
  log "Arming RTC wakealarm for $(date -d "@${target_epoch}" '+%Y-%m-%d %H:%M:%S %Z')"
  rtcwake -m no -t "${target_epoch}"
}

run_backup() {
  log "Waiting for ${PRIMARY_HOST} reachability..."
  for _ in $(seq 1 12); do
    if ping -c 1 -W 2 "${PRIMARY_HOST}" >/dev/null 2>&1; then
      break
    fi
    sleep 5
  done

  log "Pulling tank/apps -> vault/backups/intel-server/apps"
  syncoid --sshkey="${SSH_KEY}" \
    --recursive --no-sync-snap --no-privilege-elevation \
    --recvoptions="o canmount=off" \
    "${PRIMARY_USER}@${PRIMARY_HOST}:tank/apps" \
    "vault/backups/intel-server/apps"

  log "Pulling tank/backups -> vault/backups/intel-server/backups"
  syncoid --sshkey="${SSH_KEY}" \
    --no-sync-snap --no-privilege-elevation \
    --recvoptions="o canmount=off" \
    "${PRIMARY_USER}@${PRIMARY_HOST}:tank/backups" \
    "vault/backups/intel-server/backups"

  log "Pruning vault snapshots via sanoid"
  sanoid --prune-snapshots

  if [[ "$(date +%d)" == "01" ]]; then
    log "1st of the month: running full zpool scrub on vault"
    zpool scrub -w vault
  fi

  local health used snaps
  health="$(zpool list -H -o health vault)"
  used="$(zfs list -H -o used vault/backups/intel-server)"
  snaps="$(zfs list -H -t snapshot -r vault/backups/intel-server | wc -l)"
  SUMMARY="vault=${health}, used=${used}, snapshots=${snaps}"
  log "Backup complete: ${SUMMARY}"
}

if ! run_backup; then
  STATUS="FAILED"
  SUMMARY="syncoid/sanoid failed; check journalctl -u garage-nas-backup.service"
  log "ERROR: ${SUMMARY}"
fi

# Always arm next RTC wake even if backup failed, so we retry tomorrow.
arm_rtc_wake || log "WARN: Failed to arm RTC wakealarm"

if [[ "${STATUS}" == "OK" ]]; then
  notify "garage-nas backup OK" "${SUMMARY}" "low"
else
  notify "garage-nas backup FAILED" "${SUMMARY}" "high"
fi

# Only auto-poweroff during the nightly window (01:00-05:59 local time).
CURRENT_HOUR="$(date +%H)"
if (( 10#${CURRENT_HOUR} >= 1 && 10#${CURRENT_HOUR} <= 5 )) && [[ ! -f /run/no-auto-poweroff ]]; then
  log "Nightly window active (${CURRENT_HOUR}:xx); powering off in 15s..."
  sleep 15
  systemctl poweroff
else
  log "Outside nightly window (${CURRENT_HOUR}:xx) or /run/no-auto-poweroff set; staying online."
fi
