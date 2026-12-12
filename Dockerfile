FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive
ENV PORT=8910

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    unzip \
    libfontconfig1 \
    libfreetype6 \
    libgl1 \
    libxcursor1 \
    libxext6 \
    libxi6 \
    libxinerama1 \
    libxrandr2 \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL "https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip" -o /tmp/godot.zip \
    && unzip -q /tmp/godot.zip -d /tmp/godot_extract \
    && mv /tmp/godot_extract/Godot_v4.7.2-stable_linux.x86_64 /usr/local/bin/godot \
    && chmod +x /usr/local/bin/godot \
    && rm -rf /tmp/godot.zip /tmp/godot_extract

WORKDIR /app
COPY . /app

# Tạo sẵn cache import tối giản (không kèm asset 3D/audio client) để Server build & khởi động tức thì trên Render Free Tier (512MB RAM)
RUN /usr/local/bin/godot --headless --path /app --import || true

EXPOSE 8910

CMD ["/bin/sh", "-c", "/usr/local/bin/godot --headless --path /app res://core/dedicated_server.tscn -- --server --port=${PORT:-8910}"]
