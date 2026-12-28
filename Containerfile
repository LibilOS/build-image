# Entorno reproducible para compilar paquetes .deb de LibilOS en cualquier equipo con Docker o Podman.
# Ejemplo de uso desde la raíz del espacio de trabajo (donde vive manifest/, apps/, system/, libs/):
#   docker build -t libilos-builder -f build/image/Containerfile build/image
#   docker run --rm -v "$PWD:/trabajo/libilos" -w /trabajo/libilos libilos-builder \
#     bash -c "cd apps/calculator && dpkg-buildpackage -b -us -uc"

FROM debian:trixie-slim

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8

# Cámara necesita libcamera 0.8, que está en backports y trae de ahí libdw y libelf
RUN echo "deb http://deb.debian.org/debian trixie-backports main" > /etc/apt/sources.list.d/backports.list

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    git \
    cargo \
    rustc \
    cmake \
    ninja-build \
    g++ \
    clang \
    lld \
    llvm \
    pkg-config \
    build-essential \
    dpkg-dev \
    debhelper \
    qt6-base-dev \
    qt6-declarative-dev \
    qt6-svg-dev \
    qt6-wayland-dev \
    qt6-multimedia-dev \
    qt6-positioning-dev \
    liblayershellqtinterface-dev \
    libasound2-dev \
    libsqlite3-dev \
    libpam0g-dev \
    libcamera-dev/trixie-backports \
    libdw-dev/trixie-backports \
    libelf-dev/trixie-backports \
    libgstreamer1.0-dev \
    libgstreamer-plugins-base1.0-dev \
    libdrm-dev \
    libegl-dev \
    libgbm-dev \
    libfreetype-dev \
    libinput-dev \
    libpixman-1-dev \
    libseat-dev \
    libudev-dev \
    libxkbcommon-dev \
    libflatpak-dev \
    libgtk-4-dev \
    libwebkitgtk-6.0-dev \
    qml6-module-qtquick \
    qml6-module-qtquick-window \
    qml6-module-qtquick-shapes \
    qml6-module-qtquick-controls \
    qml6-module-qtquick-layouts \
    qml6-module-qtmultimedia \
    qml6-module-qtpositioning \
    qml6-module-qttest \
    qt6-svg-plugins \
    qt6-image-formats-plugins \
    qt6-wayland \
    python3 \
    python3-dbus \
    python3-gi \
    mmdebstrap \
    dosfstools \
    e2fsprogs \
    mtools \
    android-sdk-libsparse-utils \
    apt-utils \
    zstd \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /trabajo/libilos
