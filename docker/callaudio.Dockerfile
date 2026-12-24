# Build environment of scripts/build-callaudio.sh: armhf cross toolchain and PipeWire's headers,
# plus a native compiler for the host tests.
FROM debian:trixie
RUN dpkg --add-architecture armhf && apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends git ca-certificates make patch \
        file pkg-config gcc libc6-dev gcc-arm-linux-gnueabihf libc6-dev-armhf-cross libpipewire-0.3-dev:armhf \
    && rm -rf /var/lib/apt/lists/*
