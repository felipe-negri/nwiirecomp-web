#!/usr/bin/env bash
# Toolchain for scripts/port.sh: emsdk (pinned) in ./emsdk. Native compiler, cmake, ninja and python3
# come from the host.
set -euo pipefail
cd "$(dirname "$0")/.."
EMSDK_VERSION="${EMSDK_VERSION:-6.0.12}"
if [ ! -d emsdk ]; then git clone -q https://github.com/emscripten-core/emsdk.git emsdk; fi
if [ "$(cat emsdk/.recomp-version 2>/dev/null)" != "$EMSDK_VERSION" ]; then
  ./emsdk/emsdk install "$EMSDK_VERSION"
  ./emsdk/emsdk activate "$EMSDK_VERSION"
  echo "$EMSDK_VERSION" > emsdk/.recomp-version
fi
