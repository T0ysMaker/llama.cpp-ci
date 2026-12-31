#!/usr/bin/env bash
# Full update flow: resolve tag, build (skip if already staged), deploy, report versions.
# Usage: update.sh [ref]   (ref = llama.cpp tag like b13119, or commit sha; FORCE_REBUILD=1 forces rebuild)
set -euo pipefail
DIR=$(cd "$(dirname "$0")" && pwd)
STAGING=/mnt/store/Staging/llama.cpp
BIN=/home/khalid/AI/llama.cpp/build/bin
TAG="${1:-}"
if [ -z "$TAG" ]; then
  TAG=$(curl -sf https://api.github.com/repos/ggml-org/llama.cpp/releases/latest | grep -m1 '"tag_name"' | cut -d'"' -f4)
fi
[ -n "$TAG" ] || { echo "UPDATE_FAIL: could not resolve a tag"; exit 1; }

OLD_VERSION=$(LD_LIBRARY_PATH=$BIN "$BIN/llama-server" --version 2>&1 | head -1 | sed 's/^version: //' || echo unknown)
echo "UPDATE_START tag=$TAG"
echo "OLD_VERSION=$OLD_VERSION"

if [ -x "$STAGING/builds/$TAG/bin/llama-server" ] && [ "${FORCE_REBUILD:-0}" != "1" ]; then
  echo "BUILD_SKIP staged build exists for $TAG (FORCE_REBUILD=1 to rebuild)"
else
  "$DIR/build.sh" "$TAG"
fi

"$DIR/deploy.sh" "$TAG"
NEW_VERSION=$(cat "$STAGING/builds/$TAG/version.txt" 2>/dev/null || echo unknown)
echo "NEW_VERSION=$NEW_VERSION"
echo "UPDATE_DONE tag=$TAG old=$OLD_VERSION new=$NEW_VERSION"