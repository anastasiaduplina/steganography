#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT/native/build"

mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR"

cmake .. -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5
cmake --build . --config Release -j"$(sysctl -n hw.ncpu 2>/dev/null || nproc 2>/dev/null || echo 4)"

if [[ "$(uname)" == "Darwin" ]]; then
  LIB="$BUILD_DIR/libjpegstego.dylib"
elif [[ "$(uname)" == "Linux" ]]; then
  LIB="$BUILD_DIR/libjpegstego.so"
else
  echo "Unsupported OS: $(uname)" >&2
  exit 1
fi

if [[ ! -f "$LIB" ]]; then
  echo "Build finished but library not found: $LIB" >&2
  exit 1
fi

echo "Built $LIB"
