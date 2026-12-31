#!/usr/bin/env bash
# Full update flow: resolve tag (latest release if none given), build, deploy.
# Usage: update.sh [ref]   (ref = llama.cpp tag like b13119, or commit sha)
set -euo pipefail
DIR=$(cd "$(dirname "$0")" && pwd)
TAG="${1:-}"
if [ -z "$TAG" ]; then
  TAG=$(curl -sf https://api.github.com/repos/ggml-org/llama.cpp/releases/latest | grep -m1 '"tag_name"' | cut -d'"' -f4)
fi
[ -n "$TAG" ] || { echo "UPDATE_FAIL: could not resolve a tag"; exit 1; }
echo "UPDATE_START tag=$TAG"
"$DIR/build.sh" "$TAG"
"$DIR/deploy.sh" "$TAG"
echo "UPDATE_DONE tag=$TAG"