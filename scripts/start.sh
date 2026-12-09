#!/usr/bin/env bash
# Start playit tunnel in the background and Fabric server in the foreground.
set -Eeuo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SERVER_DIR="${SERVER_DIR:-${ROOT_DIR}/server}"
SESSION="${MC_SCREEN_SESSION:-minecraft}"

log() { printf '\n\033[1;36m[start]\033[0m %s\n' "$*"; }
die() { printf '\n\033[1;31m[start: ERROR]\033[0m %s\n' "$*" >&2; exit 1; }

[[ -d "$SERVER_DIR" ]] || die "Không tìm thấy $SERVER_DIR. Chạy bash scripts/setup.sh trước."
[[ -f "$SERVER_DIR/eula.txt" ]] || die "Chưa có EULA. Chạy bash scripts/setup.sh trước."
[[ -f "$SERVER_DIR/fabric-server-launch.jar" ]] || die "Thiếu Fabric launcher. Chạy bash scripts/setup.sh trước."
command -v java >/dev/null || die "Không tìm thấy Java."
command -v screen >/dev/null || die "Không tìm thấy screen."

# Read memory limit from cgroups v2/v1 (Codespaces container limit), then fall
# back to host memory. Keep 25% for OS/editor/tunnel; JVM gets 75% max heap.
MEM_BYTES=""
if [[ -r /sys/fs/cgroup/memory.max ]]; then
  VALUE="$(cat /sys/fs/cgroup/memory.max)"
  [[ "$VALUE" != max ]] && MEM_BYTES="$VALUE"
elif [[ -r /sys/fs/cgroup/memory/memory.limit_in_bytes ]]; then
  MEM_BYTES="$(cat /sys/fs/cgroup/memory/memory.limit_in_bytes)"
fi
if [[ -z "$MEM_BYTES" || ! "$MEM_BYTES" =~ ^[0-9]+$ || "$MEM_BYTES" -gt 9000000000000000000 ]]; then
  MEM_BYTES="$(awk '/MemTotal:/ {printf "%.0f", $2*1024}' /proc/meminfo)"
fi
TOTAL_MIB=$(( MEM_BYTES / 1024 / 1024 ))
MAX_MIB=$(( TOTAL_MIB * 75 / 100 ))
MIN_MIB=$(( TOTAL_MIB * 25 / 100 ))
(( MAX_MIB >= 512 )) || die "RAM giới hạn chỉ ${TOTAL_MIB} MiB — không đủ cho server Minecraft (khuyến nghị >= 2 GiB)."
(( MIN_MIB >= 512 )) || MIN_MIB=512
(( MIN_MIB < MAX_MIB )) || MIN_MIB=$(( MAX_MIB / 2 ))
log "RAM giới hạn ${TOTAL_MIB} MiB | Java heap: ${MIN_MIB}M - ${MAX_MIB}M (75% max)"

# Configure playit.gg. Save a Codespaces Secret named PLAYIT_SECRET under
# Repository Settings > Secrets and variables > Codespaces, then rebuild/reopen.
if [[ -n "${PLAYIT_SECRET:-}" ]]; then
  command -v playit >/dev/null || die "PLAYIT_SECRET đã đặt nhưng CLI playit không có trong PATH. Rebuild Codespace."
  if ! pgrep -af '[p]layit.*--secret' >/dev/null 2>&1; then
    log "Khởi động playit tunnel nền..."
    # Secret is provided through environment; do not print it into logs.
    nohup playit --secret "$PLAYIT_SECRET" > "$ROOT_DIR/playit.log" 2>&1 < /dev/null &
    echo "$!" > "$ROOT_DIR/.playit.pid"
    sleep 2
    if ! kill -0 "$(cat "$ROOT_DIR/.playit.pid")" 2>/dev/null; then
      tail -n 30 "$ROOT_DIR/playit.log" >&2 || true
      die "playit thoát ngay sau khi khởi động. Kiểm tra PLAYIT_SECRET và playit.log."
    fi
  else
    log "playit đã chạy. Log: $ROOT_DIR/playit.log"
  fi
else
  log "PLAYIT_SECRET chưa được đặt — server sẽ chạy nhưng chưa public tunnel."
  log "Thêm secret trong GitHub: Settings > Secrets and variables > Codespaces > New repository secret."
  log "Tên: PLAYIT_SECRET. Lấy Agent Secret từ dashboard.playit.gg."
fi

if screen -list | grep -Fq ".$SESSION"; then
  die "Screen session '$SESSION' đang tồn tại. Attach bằng: screen -r $SESSION (hoặc dừng server trước)."
fi

# GC selection: Shenandoah is the default. Set MC_GC=g1 to use G1 + Aikar's
# flags, which are tuned specifically for G1 and should not be mixed with Shenandoah.
GC_MODE="${MC_GC:-shenandoah}"
case "$GC_MODE" in
  shenandoah)
    GC_FLAGS=(
      -XX:+UseShenandoahGC
      -XX:+AlwaysPreTouch
      -XX:+DisableExplicitGC
      -XX:+ParallelRefProcEnabled
      -XX:MaxGCPauseMillis=100
      -XX:+PerfDisableSharedMem
      -Djava.awt.headless=true
    )
    ;;
  g1)
    # Aikar's flags (G1GC-specific) for a responsive multiplayer server.
    GC_FLAGS=(
      -XX:+UseG1GC
      -XX:+ParallelRefProcEnabled
      -XX:MaxGCPauseMillis=200
      -XX:+UnlockExperimentalVMOptions
      -XX:+DisableExplicitGC
      -XX:+AlwaysPreTouch
      -XX:G1NewSizePercent=30
      -XX:G1MaxNewSizePercent=40
      -XX:G1HeapRegionSize=8M
      -XX:G1ReservePercent=20
      -XX:G1HeapWastePercent=5
      -XX:G1MixedGCCountTarget=4
      -XX:InitiatingHeapOccupancyPercent=15
      -XX:G1MixedGCLiveThresholdPercent=90
      -XX:G1RSetUpdatingPauseTimePercent=5
      -XX:SurvivorRatio=32
      -XX:+PerfDisableSharedMem
      -Djava.awt.headless=true
    )
    ;;
  *) die "MC_GC phải là 'shenandoah' (mặc định) hoặc 'g1'." ;;
esac

cd "$SERVER_DIR"
log "Chạy Fabric server trong screen session '$SESSION' với $GC_MODE..."
log "Attach console: screen -r $SESSION | Detach: Ctrl+A rồi D | Tắt server: gõ stop"
# --no-screen makes Codespaces terminal interaction reliable; screen keeps it alive
# when this shell disconnects. Run in foreground and preserve console commands.
exec screen -DmS "$SESSION" java \
  "-Xms${MIN_MIB}M" "-Xmx${MAX_MIB}M" \
  "${GC_FLAGS[@]}" \
  -jar fabric-server-launch.jar nogui
