#!/usr/bin/env bash
# Full update flow: resolve tag (latest release if none given), build, deploy.
# Usage: update.sh [ref]   (ref = llama.cpp tag like b13119, or commit sha)
set -euo pipefail
TAG="${1:-}"
if [ -z "$TAG" ]; then
  TAG=$(curl -sf https://api.github.com/repos/ggml-org/llama.cpp/releases/latest | grep -m1 '"tag_name"' | cut -d'"' -f4)
fi
[ -n "$TAG" ] || { echo "UPDATE_FAIL: could not resolve a tag"; exit 1; }
echo "UPDATE_START tag=$TAG"
/home/khalid/AI/llama-ci/build.sh "$TAG"
/home/khalid/AI/llama-ci/deploy.sh "$TAG"
echo "UPDATE_DONE tag=$TAG"