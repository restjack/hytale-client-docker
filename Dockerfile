# A fixed version of LinuxServer's image for programs with a screen in the browser.
FROM ghcr.io/linuxserver/baseimage-selkies:debiantrixie-7a7a73f9-ls159@sha256:8a46d5b8a7df3424f93f7a9296722d7ba02eb1e79e01a8b3a54fb05c829d2180

LABEL org.opencontainers.image.title="Hytale Client Docker" \
      org.opencontainers.image.description="Not official. Runs the Hytale client with a screen in the browser. Contains no Hytale files." \
      org.opencontainers.image.source="https://github.com/restjack/hytale-client-docker" \
      org.opencontainers.image.licenses="MIT"

# webkit2gtk and gtk: the window of the launcher. firefox-esr: the page where you log in.
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        ca-certificates curl firefox-esr jq libgtk-3-0t64 libicu76 libwebkit2gtk-4.1-0 procps python3 python3-pil tesseract-ocr tesseract-ocr-eng unzip xdg-utils && \
    apt-get autoclean && \
    rm -rf /var/lib/apt/lists/* /var/tmp/* /tmp/*

# Everything the base image can do and this one does not need is off.
ENV TITLE="Hytale test client" \
    PIXELFLUX_WAYLAND=true \
    CUSTOM_USER=hytale \
    HYTALE_AUTOSTART=true \
    HYTALE_REQUESTS=false \
    HYTALE_TEST_WORLD="Screenshot Test" \
    SELKIES_MANUAL_WIDTH=1920 \
    SELKIES_MANUAL_HEIGHT=1080 \
    DISABLE_SUDO=true \
    DISABLE_TERMINALS=true \
    START_DOCKER=false \
    NO_STEAM=true \
    NO_WEBCAM=true \
    NO_GAMEPAD=true \
    SELKIES_MICROPHONE_ENABLED=false \
    SELKIES_WEBCAM_ENABLED=false \
    SELKIES_PRINTING_ENABLED=false \
    SELKIES_FILE_TRANSFERS=none \
    SELKIES_COMMAND_ENABLED=false \
    SELKIES_UI_SIDEBAR_SHOW_APPS=false \
    SELKIES_ENABLE_SHARING=false

COPY /root /

EXPOSE 3001
VOLUME /config
