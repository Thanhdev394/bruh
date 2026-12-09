#!/usr/bin/env bash
# Install Fabric server files into server/ and prepare the repo's working dirs.
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SERVER_DIR="${SERVER_DIR:-${ROOT_DIR}/server}"
MC_VERSION="${MC_VERSION:-1.21.1}"
# Pin a stable loader by default; override FABRIC_LOADER_VERSION to update it.
FABRIC_LOADER_VERSION="${FABRIC_LOADER_VERSION:-0.16.14}"
FABRIC_INSTALLER_VERSION="${FABRIC_INSTALLER_VERSION:-1.0.3}"

log() { printf '\n\033[1;36m[setup]\033[0m %s\n' "$*"; }
die() { printf '\n\033[1;31m[setup: ERROR]\033[0m %s\n' "$*" >&2; exit 1; }
command -v java >/dev/null || die "Java chưa cài. Hãy mở repo bằng devcontainer đã cấu hình (Java 21)."
command -v curl >/dev/null || die "Cần curl."
command -v jq >/dev/null || die "Cần jq."

JAVA_MAJOR="$(java -version 2>&1 | sed -nE 's/.*version "([0-9]+).*/\1/p' | head -n1)"
[[ "$JAVA_MAJOR" =~ ^[0-9]+$ ]] || die "Không xác định được phiên bản Java."
[[ "$MC_VERSION" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]] || die "MC_VERSION không hợp lệ: $MC_VERSION (dạng ví dụ 1.21.1)."
if [[ "$(printf '%s\n%s\n' '1.20.5' "$MC_VERSION" | sort -V | head -n1)" == '1.20.5' ]]; then
  (( JAVA_MAJOR >= 21 )) || die "Minecraft $MC_VERSION cần Java 21+. Java hiện tại: $JAVA_MAJOR"
else
  (( JAVA_MAJOR >= 17 )) || die "Minecraft $MC_VERSION cần Java 17+. Java hiện tại: $JAVA_MAJOR"
fi

mkdir -p "$SERVER_DIR/mods" "$ROOT_DIR/mods" "$ROOT_DIR/client-mods-pack" \
  "$ROOT_DIR/resourcepack-src" "$ROOT_DIR/resourcepack"

# A root-level mods/ is the curated server mod staging area. Keep it separate
# from client-mods-pack/; copy server mods to server/mods at setup time.
if [[ -d "$ROOT_DIR/mods" ]]; then
  find "$ROOT_DIR/mods" -maxdepth 1 -type f -iname '*.jar' -exec cp -n -t "$SERVER_DIR/mods" -- {} + 2>/dev/null || true
fi

if [[ -f "$SERVER_DIR/fabric-server-launch.jar" && "${1:-}" != "--force" ]]; then
  log "Fabric server đã được cài tại $SERVER_DIR (dùng --force để cài lại)."
else
  TMP_DIR="$(mktemp -d)"
  trap 'rm -rf "$TMP_DIR"' EXIT
  INSTALLER="$TMP_DIR/fabric-installer.jar"
  INSTALLER_URL="https://maven.fabricmc.net/net/fabricmc/fabric-installer/${FABRIC_INSTALLER_VERSION}/fabric-installer-${FABRIC_INSTALLER_VERSION}.jar"
  log "Tải Fabric Installer $FABRIC_INSTALLER_VERSION..."
  curl --fail --location --retry 3 --retry-delay 2 "$INSTALLER_URL" -o "$INSTALLER"
  log "Cài Fabric Loader $FABRIC_LOADER_VERSION cho Minecraft $MC_VERSION..."
  java -jar "$INSTALLER" server \
    -mcversion "$MC_VERSION" \
    -loader "$FABRIC_LOADER_VERSION" \
    -downloadMinecraft \
    -dir "$SERVER_DIR"
fi

# Keep EULA at server root; the owner explicitly accepts by running setup.sh.
printf 'eula=true\n' > "$SERVER_DIR/eula.txt"

# Start from a useful safe default config without overwriting existing settings.
if [[ ! -f "$SERVER_DIR/server.properties" ]]; then
  cat > "$SERVER_DIR/server.properties" <<'PROPERTIES'
# Minecraft Java server defaults. Keep online-mode enabled for account security.
motd=Fabric 1.21.1 Server
server-port=25565
server-ip=
online-mode=true
max-players=8
view-distance=8
simulation-distance=6
enable-command-block=false
white-list=true
enforce-whitelist=true
PROPERTIES
fi

# Copy newly staged server-side mods into the actual server directory.
find "$ROOT_DIR/mods" -maxdepth 1 -type f -iname '*.jar' -exec cp -n -t "$SERVER_DIR/mods" -- {} + 2>/dev/null || true

log "Setup xong. Server: $SERVER_DIR"
printf '%s\n' \
  "- Thêm mod server vào mods/ rồi chạy lại bash scripts/setup.sh để copy vào server/mods/." \
  "- Mods chỉ cần phía client: client-mods-pack/." \
  "- EULA: đã ghi eula=true theo yêu cầu; hãy chỉ chạy server nếu bạn đồng ý Mojang EULA: https://aka.ms/MinecraftEULA" \
  "- Chạy server: bash scripts/start.sh"
