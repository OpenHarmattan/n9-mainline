# n9-refresh build environment: Debian 13 (trixie) with an armhf cross toolchain.
FROM debian:trixie
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        crossbuild-essential-armhf bc bison flex libssl-dev libelf-dev \
        device-tree-compiler cpio kmod rsync mmdebstrap qemu-user-static \
        git ca-certificates make python3 xz-utils zstd u-boot-tools \
        libncurses-dev pkg-config file wget fakeroot \
    && rm -rf /var/lib/apt/lists/*
ARG UID=1000
ARG GID=1000
RUN groupadd -g ${GID} builder && useradd -m -u ${UID} -g ${GID} builder
ENV ARCH=arm CROSS_COMPILE=arm-linux-gnueabihf-
WORKDIR /work
