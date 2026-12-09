# Minecraft Server — Fabric 1.21.1 trên GitHub Codespaces

Repo này dựng Minecraft Java server chạy trong Codespaces: **Minecraft 1.21.1 + Fabric Loader 0.16.14 + Java 21**, playit.gg tunnel cho bạn bè kết nối và backup world lên branch riêng `world-backups`.

> **Lưu ý về Codespaces:** đây là môi trường phát triển tạm thời, có giới hạn RAM/giờ sử dụng và sẽ bị xóa khi bạn xóa Codespace. Backup lên GitHub thường xuyên. Không có cơ chế nào đảm bảo “không bao giờ mất dữ liệu”; hãy tải thêm bản backup về máy hoặc lưu ở nơi khác. Codespaces không phải dịch vụ host Minecraft 24/7.

## Cấu trúc repo

```text
.devcontainer/
  devcontainer.json       # Port, extension, chmod scripts lúc tạo Codespace
  Dockerfile              # Ubuntu + Java 21 + screen/tmux + playit CLI
scripts/
  setup.sh                # Cài Fabric server, EULA và cấu hình mặc định
  start.sh                # Tính heap, chạy playit và server trong screen
  update-pack.sh          # Nén resource pack, cập nhật URL + SHA-1
  backup.sh               # save-all, tạo archive, push sang world-backups
mods/                     # Mod chạy server (đưa file .jar vào đây)
client-mods-pack/         # Mod chỉ cần phía client hoặc gói gửi bạn bè
resourcepack-src/         # Nội dung nguồn của resource pack (pack.mcmeta ở root)
resourcepack/             # pack.zip đã build — publish cùng repo public
server/                   # Runtime server sinh ra bởi setup.sh (được gitignore)
```

## 1. Fork và tạo Codespace

1. Fork repo này trên GitHub, sau đó mở **Code → Codespaces → Create codespace on main**.
2. Chờ devcontainer build xong. Container cài Ubuntu, Java 21, `screen`, `tmux`, `curl`, `jq`, `zip`, `git` và playit CLI. Các file `scripts/*.sh` được cấp quyền thực thi tự động.
3. Trong terminal Codespaces, cài server:

   ```bash
   bash scripts/setup.sh
   ```

   Lệnh tải Fabric Installer/loader, tải Minecraft server tương ứng và tạo `server/`. Script ghi `eula=true` theo yêu cầu. **Chỉ tiếp tục/chạy server nếu bạn đã đọc và đồng ý EULA:** <https://aka.ms/MinecraftEULA>.

4. Đặt tên người chơi được phép vào server (whitelist đang bật):

   ```bash
   cd server
   java -jar fabric-server-launch.jar nogui
   ```

   Có thể chạy lần đầu bằng `bash scripts/start.sh`, attach vào console bằng `screen -r minecraft`, sau đó nhập:

   ```text
   whitelist add TenMinecraftCuaBan
   op TenMinecraftCuaBan
   stop
   ```

   Nếu cấu hình whitelist/OP từ console lần đầu, gõ `stop` để dừng server an toàn. Sau đó dùng `bash scripts/start.sh` cho các lần khởi động tiếp theo.

## 2. Kết nối từ Internet với playit.gg

1. Tạo tài khoản tại <https://playit.gg>, tạo tunnel **Minecraft Java / TCP / port 25565**, rồi lấy **Agent Secret** từ dashboard (không phải tunnel address).
2. Trong GitHub repo: **Settings → Secrets and variables → Codespaces → New repository secret**.
3. Tên secret: `PLAYIT_SECRET`; giá trị: Agent Secret. Không commit secret vào repo, file `.env`, hoặc terminal history.
4. Rebuild/reopen Codespace để nạp secret. `bash scripts/start.sh` khởi chạy agent nền và ghi log vào `playit.log` (file này không được commit). Địa chỉ tunnel sẽ hiển thị trong output/log của agent hoặc dashboard playit; gửi địa chỉ đó cho bạn bè.

> Secret Codespaces của repo có thể áp dụng cho Codespaces được tạo từ repo/fork theo thiết lập GitHub của bạn; nếu fork không nhận được secret, hãy thêm lại secret trong Settings của fork. Không chia sẻ `PLAYIT_SECRET` — người có secret có thể dùng agent của bạn.

## 3. Thêm mods

- **Mod server:** tải đúng bản Fabric 1.21.1 từ nguồn đáng tin cậy, đưa file `.jar` vào `mods/`, sau đó chạy `bash scripts/setup.sh` để copy vào `server/mods/`. Restart server. Kiểm tra kỹ dependency, phiên bản loader, giấy phép và yêu cầu cài client.
- **Mod cần cả client và server:** đặt một bản mod tương ứng trong `mods/` và bản client trong `client-mods-pack/`. Gửi/gói thư mục `client-mods-pack/` riêng cho bạn bè; nó không được tự động nạp vào server.
- **Mod chỉ client:** chỉ đặt trong `client-mods-pack/`.
- Không phải mod nào cũng tương thích server; đừng đưa shader, mod giao diện client-only hoặc mod cho Forge/NeoForge vào server. Client cần cùng mod/version với server khi mod yêu cầu.

`mods/` và `client-mods-pack/` là thư mục staging, các file `.jar` bị gitignore để tránh commit nhầm binary/copyright. Hãy lưu danh sách mod và link tải trong tài liệu riêng nếu cần tái tạo pack.

### Tùy chỉnh phiên bản

Mặc định là Minecraft `1.21.1`, Fabric Loader `0.16.14`, Java 21. Có thể ghi đè khi chạy:

```bash
MC_VERSION=1.20.1 FABRIC_LOADER_VERSION=0.16.14 bash scripts/setup.sh
```

Minecraft <= 1.20.4 cần Java 17. Khi đổi phiên bản, hãy sửa `.devcontainer/Dockerfile` sang `openjdk-17-jdk-headless` và rebuild Codespace. Server setup cũ không tự bị xóa; hãy sao lưu trước khi thay phiên bản.

## 4. Resource pack

1. Thêm asset vào `resourcepack-src/` (ví dụ `assets/minecraft/textures/...`) và sửa `resourcepack-src/pack.mcmeta`. File `pack.mcmeta` cần ở root của thư mục nguồn.
2. Đảm bảo repo GitHub là **public** — client Minecraft vanilla không thể tải file raw từ private repo khi không có xác thực.
3. Build/update URL và SHA-1 trong `server/server.properties`:

   ```bash
   bash scripts/update-pack.sh
   ```

   Có thể chỉ định repo/branch rõ ràng: `GITHUB_REPOSITORY=owner/repo RESOURCE_PACK_BRANCH=main bash scripts/update-pack.sh`. Script mặc định tự đọc `GITHUB_REPOSITORY` hoặc remote `origin`; mặc định branch là `GITHUB_REF_NAME`, nếu không có thì `main`.

4. Commit và push `resourcepack/pack.zip` cùng các thay đổi resource pack lên **đúng branch** đã dùng trong URL. Sau khi tải được file raw, khởi động lại server hoặc gõ `reload` (khuyến nghị restart) để cập nhật cấu hình. Người chơi có thể cần thoát/vào lại.

Đường dẫn phát hành: `https://raw.githubusercontent.com/owner/repo/branch/resourcepack/pack.zip`. Repo/branch phải public và file phải được push trước khi client tải. Thay đổi file zip làm đổi SHA-1.

## 5. Chạy, quản lý và backup

```bash
bash scripts/setup.sh       # cài server lần đầu
bash scripts/update-pack.sh # đóng gói pack + sửa server.properties
bash scripts/start.sh       # khởi chạy playit nền và Minecraft trong screen
screen -r minecraft         # attach vào console server
# Ctrl+A rồi D để detach, giữ server chạy nền
# gõ stop trong console để lưu và dừng server đúng cách
bash scripts/backup.sh      # save-all flush, nén world và push branch world-backups
```

`start.sh` nhận giới hạn RAM container (cgroups), dành tối đa 75% cho heap; Codespaces ít RAM có thể không đủ chạy modpack. Mặc định sử dụng Shenandoah GC. Có thể đổi sang G1 với bộ cờ Aikar (chỉ dành cho G1) như sau:

```bash
MC_GC=g1 bash scripts/start.sh
```

### Backup lên GitHub

- Trước khi chạy `backup.sh`, hãy đảm bảo bạn đã đăng nhập GitHub trong môi trường Codespaces và repo có quyền **Contents: Read and write** (fork thường có sẵn; nếu Codespace được tạo từ repo tổ chức, admin có thể cần cấp quyền). Script dùng git remote `origin` hiện tại.
- Script gửi `save-all flush`, đợi 5 giây mặc định, tạo `backups/<UTC timestamp>-world.tar.gz` trong workspace, rồi commit/push chỉ archive sang branch `world-backups`. Có thể chỉnh thời gian chờ bằng `BACKUP_SAVE_WAIT=10 bash scripts/backup.sh`.
- Backup local nằm trong `backups/` và bị gitignore trên branch chính; bản trên `world-backups` tồn tại độc lập. Lần đầu chạy tạo branch này nếu chưa có.
- Lưu ý dung lượng GitHub và thời gian push: world lớn có thể khiến push thất bại. Giữ nhiều archive làm tăng lịch sử branch; dọn bản cũ có thể cần rewrite lịch sử. Tải thêm bản backup về máy/remote storage để có bản dự phòng độc lập.

## Cấu hình script

| Biến | Mặc định | Ý nghĩa |
|---|---|---|
| `MC_VERSION` | `1.21.1` | Phiên bản Minecraft cho Fabric installer |
| `FABRIC_LOADER_VERSION` | `0.16.14` | Phiên bản Fabric Loader |
| `SERVER_DIR` | `./server` | Thư mục runtime server |
| `PLAYIT_SECRET` | (không đặt) | Agent Secret; dùng Codespaces Secret |
| `MC_GC` | `shenandoah` | `shenandoah` hoặc `g1` (Aikar's flags) |
| `BACKUP_BRANCH` | `world-backups` | Nhánh lưu world archive |
| `BACKUP_SAVE_WAIT` | `5` | Số giây đợi save-all trước khi nén |
