#!/bin/sh
# Run a command (default: shell) in the n9-build container, with the project mounted at /work.
set -e
cd "$(dirname "$0")/.."
docker build -q -t n9-build --build-arg UID="$(id -u)" --build-arg GID="$(id -g)" docker >/dev/null
[ -t 0 ] && TTY=-it || TTY=-i
exec docker run --rm $TTY -u "$(id -u):$(id -g)" -v "$PWD:/work" -w /work n9-build "${@:-bash}"
