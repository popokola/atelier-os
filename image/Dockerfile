FROM node:22-bookworm-slim AS cli
RUN npm install -g @openai/codex
FROM debian:bookworm-slim
ARG DESK_UID
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
 bash openssh-server rsync ca-certificates curl dbus-daemon dbus-bin firefox-esr libavcodec59 fonts-dejavu-core foot git grim python3 python3-pil pulseaudio pulseaudio-utils tmux wtype procps xkb-data && \
 rm -f /etc/ssh/ssh_host_*key* && useradd -u "$DESK_UID" -m -s /bin/bash browser && mkdir -p /work /run/gui /run/browser && chown browser /run/browser && chmod 700 /run/browser && rm -rf /var/lib/apt/lists/*
ENV WAYLAND_DISPLAY=/run/gui/screen MOZ_ENABLE_WAYLAND=1 LANG=C.UTF-8
COPY --from=cli /usr/local/ /usr/local/
COPY atelier.conf /etc/ssh/atelier.conf
COPY terminal.ini /etc/atelier-terminal.ini
COPY hub atelier atelier-ssh desk browser boot desktop-mcp /usr/local/bin/
RUN codex mcp add atelier -- /usr/local/bin/desktop-mcp
COPY AGENTS.md /AGENTS.md
WORKDIR /work
CMD ["/usr/local/bin/boot"]
