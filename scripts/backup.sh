#!/usr/bin/env bash
# Save the running world's state, create a timestamped archive, and push it to
# the dedicated world-backups branch (never commits world data to the source branch).
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SERVER_DIR="${SERVER_DIR:-${ROOT_DIR}/server}"
WORLD_DIR="${WORLD_DIR:-${SERVER_DIR}/world}"
BACKUP_BRANCH="${BACKUP_BRANCH:-world-backups}"
BACKUP_DIR="${BACKUP_DIR:-${ROOT_DIR}/backups}"

log() { printf '\n\033[1;36m[backup]\033[0m %s\n' "$*"; }
die() { printf '\n\033[1;31m[backup: ERROR]\033[0m %s\n' "$*" >&2; exit 1; }

command -v git >/dev/null || die "Cần git."
command -v tar >/dev/null || die "Cần tar."
command -v screen >/dev/null || die "Cần screen."
[[ -d "$WORLD_DIR" ]] || die "Không thấy world folder: $WORLD_DIR"
[[ "$BACKUP_BRANCH" =~ ^[A-Za-z0-9._-]+$ ]] || die "BACKUP_BRANCH không hợp lệ."

# Ask a running server to flush its chunks before taking a filesystem snapshot.
# screen -X returns nonzero if no matching session is running; a stopped server
# can still be backed up, but must have been cleanly stopped first.
if screen -list | grep -Fq ".${MC_SCREEN_SESSION:-minecraft}"; then
  log "Gửi save-all flush đến console server..."
  screen -S "${MC_SCREEN_SESSION:-minecraft}" -p 0 -X stuff $'save-all flush\n'
  sleep "${BACKUP_SAVE_WAIT:-5}"
else
  log "Server không chạy trong screen; tiếp tục backup world đã dừng."
fi

STAMP="$(date -u +'%Y%m%dT%H%M%SZ')"
ARCHIVE="${STAMP}-world.tar.gz"
mkdir -p "$BACKUP_DIR"
tar -czf "${BACKUP_DIR}/${ARCHIVE}" -C "$SERVER_DIR" world
[[ -s "${BACKUP_DIR}/${ARCHIVE}" ]] || die "Tạo archive thất bại."
log "Đã tạo $BACKUP_DIR/$ARCHIVE ($(du -h "${BACKUP_DIR}/${ARCHIVE}" | cut -f1))."

# Use a disposable local repo to avoid switching the user's active branch or
# polluting it with world data. First publish a local copy for inspection, then
# commit that archive as a dedicated history entry on world-backups.
TMP_REPO="$(mktemp -d)"
cleanup() { rm -rf "$TMP_REPO"; }
trap cleanup EXIT

git -C "$TMP_REPO" init -q
git -C "$TMP_REPO" config user.name "${GIT_AUTHOR_NAME:-Minecraft Backup Bot}"
git -C "$TMP_REPO" config user.email "${GIT_AUTHOR_EMAIL:-minecraft-backup@users.noreply.github.com}"
REMOTE_URL="$(git -C "$ROOT_DIR" remote get-url origin 2>/dev/null || true)"
[[ -n "$REMOTE_URL" ]] || die "Không tìm thấy git remote origin."
git -C "$TMP_REPO" remote add origin "$REMOTE_URL"

if git -C "$TMP_REPO" fetch --quiet --depth=1 origin "refs/heads/${BACKUP_BRANCH}"; then
  git -C "$TMP_REPO" checkout -q -B "$BACKUP_BRANCH" FETCH_HEAD
else
  # First run: initialize an orphan branch containing only backup archives.
  git -C "$TMP_REPO" checkout -q --orphan "$BACKUP_BRANCH"
fi
mkdir -p "$TMP_REPO/backups"
cp "${BACKUP_DIR}/${ARCHIVE}" "$TMP_REPO/backups/"
git -C "$TMP_REPO" add "backups/${ARCHIVE}"
git -C "$TMP_REPO" commit -q -m "Backup Minecraft world ${STAMP}"
git -C "$TMP_REPO" push origin "HEAD:refs/heads/${BACKUP_BRANCH}"

log "Đã push backup lên origin/$BACKUP_BRANCH/backups/$ARCHIVE"
log "Giữ lại bản local: $BACKUP_DIR/$ARCHIVE"
