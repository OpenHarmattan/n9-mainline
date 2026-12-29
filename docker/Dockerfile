# n9-mainline build environment: Debian 13 (trixie) with an armhf cross toolchain.
FROM debian:trixie
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential crossbuild-essential-armhf bc bison flex libssl-dev libelf-dev \
        device-tree-compiler cpio kmod rsync mmdebstrap arch-test qemu-user-static \
        git ca-certificates make python3 xz-utils zstd u-boot-tools \
        libncurses-dev pkg-config file wget fakeroot \
    && rm -rf /var/lib/apt/lists/*
# armhf userspace bits copied into the rescue initramfs (scripts/build-initramfs.sh)
RUN dpkg --add-architecture armhf && apt-get update \
    && apt-get install -y --no-install-recommends busybox-static:armhf dropbear-bin:armhf \
    && rm -rf /var/lib/apt/lists/*
# dt-schema for `make dtbs_check` (upstream DT patches must not add warnings); not in trixie.
RUN apt-get update && apt-get install -y --no-install-recommends python3-venv python3-dev \
    && rm -rf /var/lib/apt/lists/* \
    && python3 -m venv /opt/dtschema && /opt/dtschema/bin/pip install -q --no-cache-dir dtschema yamllint
ENV PATH=/opt/dtschema/bin:$PATH
ARG UID=1000
ARG GID=1000
RUN groupadd -g ${GID} builder && useradd -m -u ${UID} -g ${GID} builder
ENV ARCH=arm CROSS_COMPILE=arm-linux-gnueabihf-
WORKDIR /work
