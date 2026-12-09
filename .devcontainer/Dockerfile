# syntax=docker/dockerfile:1
# =============================================================================
# Dockerfile — Minecraft Server trên GitHub Codespaces
# Base: Ubuntu 24.04 (devcontainers/base) + Java 21 + playit CLI
# Java 21 bắt buộc cho Minecraft >= 1.20.5 (bao gồm 1.21.1).
# Nếu bạn hạ xuống MC <= 1.20.4, đổi openjdk-21-jdk-headless -> openjdk-17-jdk-headless
# =============================================================================
FROM mcr.microsoft.com/devcontainers/base:ubuntu

USER root
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# --- Cài packages hệ thống -------------------------------------------------
# openjdk-21-jdk-headless : Java 21 cho MC 1.20.5+ (1.21.1 dùng Java 21)
# screen / tmux           : chạy server nền, attach/detach không mất tiến trình
# curl / jq / wget        : tải installer, mods (Modrinth API), xử lý JSON
# zip / unzip             : đóng gói resource pack, giải nén mods
# git / ca-certificates   : backup/push lên GitHub
# procps                  : free, ps (tính RAM động trong start.sh)
# dos2unix                : tránh lỗi CRLF khi push từ Windows
RUN apt-get update && apt-get install -y --no-install-recommends \
        openjdk-21-jdk-headless \
        screen \
        tmux \
        curl \
        wget \
        jq \
        zip \
        unzip \
        tar \
        git \
        ca-certificates \
        procps \
        dos2unix \
        less \
        nano \
    && rm -rf /var/lib/apt/lists/*

# --- Cài playit CLI (tunnel port 25565, không cần mở port thủ công) --------
# Chạy installer chính thức và yêu cầu build fail rõ ràng nếu CLI không được cài.
# install.sh có thể cài vào ~/.local/bin (root) hoặc /usr/local/bin.
RUN set -eux; \
    echo "==> Installing playit CLI..."; \
    curl -fsSL https://playit.gg/install.sh | bash; \
    if [ ! -x /usr/local/bin/playit ] && [ -x /root/.local/bin/playit ]; then \
        install -m 0755 /root/.local/bin/playit /usr/local/bin/playit; \
    fi; \
    test -x /usr/local/bin/playit; \
    /usr/local/bin/playit --version || /usr/local/bin/playit version || true

# --- Kiểm tra môi trường ----------------------------------------------------
RUN java -version \
    && echo "--- Java home: $JAVA_HOME ---" \
    && ls /usr/lib/jvm/ || true

# --- User vscode (mặc định của Codespaces) ----------------------------------
USER vscode
WORKDIR /workspaces

# Đảm bảo playit trong PATH của vscode user
ENV PATH="/home/vscode/.local/bin:${PATH}"

CMD ["sleep", "infinity"]
