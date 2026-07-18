# syntax=docker/dockerfile:1
ARG BASE_IMAGE="ubuntu:latest"
FROM $BASE_IMAGE AS runtime

USER root

ARG DEBIAN_FRONTEND=noninteractive
ARG NAME=admin
ARG MAIN=/home/$NAME
ARG UID=1000
ARG GID=1000
ARG LC_ALL=C.UTF-8
ARG LANG=C.UTF-8
ARG TZ=Etc/UTC

# Set timezone
ENV LC_ALL=$LC_ALL
ENV LANG=$LANG
ENV TZ=$TZ

# Add user
RUN set -e; \
    EXISTING_USER=$(id -nu $UID 2>/dev/null || true); \
    EXISTING_GID=$(id -g $UID 2>/dev/null || true); \
    if [ -n "$EXISTING_USER" ] && ([ "$EXISTING_USER" != "$NAME" ] || [ "$EXISTING_GID" != "$GID" ]); then \
        userdel -rf "$EXISTING_USER"; \
    fi; \
    getent group $GID >/dev/null 2>&1 || groupadd -g $GID "$NAME"; \
    id $UID >/dev/null 2>&1 || useradd -u $UID -g $GID -m -d "$MAIN" -s /bin/bash "$NAME"; \
	mkdir -pm 755 /etc/sudoers.d; \
    echo "$(id -un $UID) ALL=(ALL) NOPASSWD: ALL" >> /etc/sudoers.d/$(id -un $UID); \
    chmod 440 "/etc/sudoers.d/$(id -un $UID)";

# Install build tools
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update && \
    apt-get install -y \
    python3 \
    python3-pip \
    python3-venv

RUN pip install --break-system-packages --ignore-installed --no-cache-dir \
    jupyterlab \
    jupyter-server-proxy

COPY /rootfs/etc/s6-overlay/ /etc/s6-overlay/
COPY --chmod=755 /rootfs/usr/local/bin/startup /usr/local/bin/startup
RUN mkdir -p /etc/s6-overlay/s6-rc.d/startup/env && \
	printf "%s" "$NAME" > /etc/s6-overlay/s6-rc.d/startup/env/NAME && \
	printf "%s" "$MAIN" > /etc/s6-overlay/s6-rc.d/startup/env/MAIN

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
	CMD bash -c '/command/s6-svstat -o up /run/service/* | grep -q "false" && exit 1 || exit 0'

EXPOSE 8888
VOLUME "$MAIN"

ENTRYPOINT [ "/init" ]
CMD [ "sleep", "infinity" ]
