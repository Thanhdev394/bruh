#!/usr/bin/env bash
# Build the downloadable resource pack and update server.properties URL + SHA-1.
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PACK_SRC="${RESOURCEPACK_SRC:-${ROOT_DIR}/resourcepack-src}"
PACK_DIR="${RESOURCEPACK_DIR:-${ROOT_DIR}/resourcepack}"
PACK_ZIP="${PACK_DIR}/pack.zip"
SERVER_PROPERTIES="${SERVER_PROPERTIES:-${ROOT_DIR}/server/server.properties}"

log() { printf '\n\033[1;36m[pack]\033[0m %s\n' "$*"; }
die() { printf '\n\033[1;31m[pack: ERROR]\033[0m %s\n' "$*" >&2; exit 1; }
command -v zip >/dev/null || die "Cần cài zip."
command -v sha1sum >/dev/null || die "Cần sha1sum."
[[ -d "$PACK_SRC" ]] || die "Không tìm thấy thư mục nguồn: $PACK_SRC"
[[ -f "$SERVER_PROPERTIES" ]] || die "Chưa có $SERVER_PROPERTIES — hãy chạy bash scripts/setup.sh trước."

# A valid Java resource pack needs pack.mcmeta at archive root.
[[ -s "$PACK_SRC/pack.mcmeta" ]] || die "Thiếu $PACK_SRC/pack.mcmeta (bắt buộc)."
if [[ -z "$(find "$PACK_SRC" -mindepth 1 -print -quit)" ]]; then
  die "Thư mục resourcepack-src đang trống."
fi

# GitHub raw content URLs for a public repo. Private repositories cannot be
# downloaded by vanilla clients without an authenticated hosting solution.
REPO="${GITHUB_REPOSITORY:-}"
if [[ -z "$REPO" ]]; then
  REMOTE_URL="$(git -C "$ROOT_DIR" remote get-url origin 2>/dev/null || true)"
  if [[ "$REMOTE_URL" =~ github\.com[:/]([^/]+/[^/.]+)(\.git)?$ ]]; then
    REPO="${BASH_REMATCH[1]}"
  fi
fi
[[ -n "$REPO" ]] || die "Không đọc được repo GitHub. Đặt GITHUB_REPOSITORY=owner/repo."
PACK_BRANCH="${RESOURCE_PACK_BRANCH:-${GITHUB_REF_NAME:-main}}"
[[ "$PACK_BRANCH" != *' '* ]] || die "RESOURCE_PACK_BRANCH không được chứa dấu cách."
PACK_URL="https://raw.githubusercontent.com/${REPO}/${PACK_BRANCH}/resourcepack/pack.zip"

mkdir -p "$PACK_DIR"
# Zip the CONTENTS (not the enclosing directory), so pack.mcmeta is at root.
rm -f "$PACK_ZIP" "$PACK_ZIP.tmp"
(
  cd "$PACK_SRC"
  zip -qr "$PACK_ZIP.tmp" . -x '*/.DS_Store' '*/Thumbs.db'
)
mv "$PACK_ZIP.tmp" "$PACK_ZIP"
PACK_SHA1="$(sha1sum "$PACK_ZIP" | awk '{print tolower($1)}')"
[[ "$PACK_SHA1" =~ ^[0-9a-f]{40}$ ]] || die "Không tạo được SHA-1 hợp lệ."

# Update only these properties, preserving all other lines and avoiding duplicates.
TMP_PROPERTIES="$(mktemp "${SERVER_PROPERTIES}.XXXXXX")"
trap 'rm -f "$TMP_PROPERTIES"' EXIT
awk -v url="$PACK_URL" -v sha="$PACK_SHA1" '
  BEGIN { url_written=0; sha_written=0 }
  /^resource-pack=/ { if (!url_written++) print "resource-pack=" url; next }
  /^resource-pack-sha1=/ { if (!sha_written++) print "resource-pack-sha1=" sha; next }
  { print }
  END {
    if (!url_written) print "resource-pack=" url
    if (!sha_written) print "resource-pack-sha1=" sha
  }
' "$SERVER_PROPERTIES" > "$TMP_PROPERTIES"
cat "$TMP_PROPERTIES" > "$SERVER_PROPERTIES"
rm -f "$TMP_PROPERTIES"
trap - EXIT

log "Đã tạo $PACK_ZIP"
printf 'URL:  %s\nSHA1: %s\n' "$PACK_URL" "$PACK_SHA1"
printf '%s\n' "Lưu ý: commit/push resourcepack/pack.zip lên branch '$PACK_BRANCH' (repo public) để client có thể tải được."
