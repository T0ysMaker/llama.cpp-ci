#!/usr/bin/env bash
# Build llama.cpp at the given ref (tag/commit) into /mnt/store/Staging/llama.cpp/builds/<ref>/
# Usage: build.sh <ref>
set -euo pipefail
REF="${1:?usage: build.sh <ref>}"
BASE=/mnt/store/Staging/llama.cpp
SRC=$BASE/src
BUILD=$BASE/builds/$REF

mkdir -p "$BASE"
if [ ! -d "$SRC/.git" ]; then
  git clone https://github.com/ggml-org/llama.cpp "$SRC"
fi
cd "$SRC"
git fetch --tags --force origin
git checkout -q "$REF"

rm -rf "$BUILD"
mkdir -p "$BUILD"
cd "$BUILD"
cmake "$SRC" \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=ON \
  -DCMAKE_BUILD_RPATH='$ORIGIN' \
  -DCMAKE_INSTALL_RPATH='$ORIGIN' \
  -DGGML_CUDA=ON \
  -DGGML_CUDA_FA=ON \
  -DGGML_CUDA_GRAPHS=ON \
  -DGGML_CUDA_NCCL=ON \
  -DGGML_CUDA_ENABLE_UNIFIED_MEMORY=ON \
  -DGGML_CUDA_COMPRESSION_MODE=size \
  -DGGML_NATIVE=OFF \
  -DCMAKE_CUDA_COMPILER=/usr/local/cuda/bin/nvcc \
  -DCMAKE_C_COMPILER=/usr/lib/ccache/cc \
  -DCMAKE_CXX_COMPILER=/usr/lib/ccache/c++
cmake --build . -j"$(nproc)"

VER=$(cd "$SRC" && git describe --tags --always 2>/dev/null || echo "$REF")
printf '%s\n' "$VER" > "$BUILD/version.txt"
echo "BUILD_OK ref=$REF version=$VER"