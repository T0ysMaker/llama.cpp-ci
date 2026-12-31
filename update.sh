#!/usr/bin/env bash
# llama.cpp in-place update — mirrors the manual process:
#   cd ~/AI/llama.cpp -> current version -> git pull -> if new code:
#   backup whole dir -> cmake configure+build (Release, clean-first) -> validate
#   success: report new version | failure: restore backup + report error
# Output contract (key=value lines), parsed by the n8n Code node:
#   RESULT=NEW_CODE|NO_CODE, STATUS=SUCCESS|FAILURE, OLD_VERSION, NEW_VERSION, ERROR
set -uo pipefail
SRC=/home/khalid/AI/llama.cpp
BACKUP_BASE=/mnt/store/Backups/llama.cpp
KEEP=2

cd "$SRC" || { echo "RESULT=NO_CODE"; echo "ERROR=cannot cd $SRC"; exit 0; }

OLD_VERSION=$(build/bin/llama-server --version 2>&1 | head -1)
BEFORE=$(git rev-parse HEAD 2>/dev/null)
git pull >/tmp/llama-pull.log 2>&1
AFTER=$(git rev-parse HEAD 2>/dev/null)

if [ "$BEFORE" = "$AFTER" ]; then
  echo "RESULT=NO_CODE"
  echo "OLD_VERSION=$OLD_VERSION"
  exit 0
fi

echo "RESULT=NEW_CODE"
echo "OLD_VERSION=$OLD_VERSION"

TS=$(date +%Y%m%d-%H%M%S)
BK="$BACKUP_BASE/$TS"
mkdir -p "$BACKUP_BASE"
if ! rsync -a "$SRC/" "$BK/"; then
  echo "STATUS=FAILURE"
  echo "ERROR=backup copy failed"
  exit 0
fi
# rotate backups: keep newest $KEEP timestamped dirs
ls -1d "$BACKUP_BASE"/20*/ 2>/dev/null | sed 's:/$::' | sort -r | tail -n +$((KEEP + 1)) | while read -r old; do rm -rf "$old"; done

BUILD_LOG=/tmp/llama-build-$TS.log
# fresh configure with the manual-process flags (clear stale cache so flags are authoritative)
rm -f build/CMakeCache.txt
if ! cmake -B build -DGGML_CUDA=ON -DGGML_CUDA_NCCL=ON -DCMAKE_CUDA_ARCHITECTURES="120" -DGGML_CUDA_ENABLE_UNIFIED_MEMORY=ON -DGGML_NATIVE=OFF > "$BUILD_LOG" 2>&1; then
  ERR=$(tail -5 "$BUILD_LOG" | tr '\n' ' ')
  rsync -a "$BK/" "$SRC/"
  echo "STATUS=FAILURE"
  echo "ERROR=cmake configure failed: $ERR"
  exit 0
fi
if ! cmake --build build --config Release -j"$(nproc)" --clean-first >> "$BUILD_LOG" 2>&1; then
  ERR=$(tail -5 "$BUILD_LOG" | tr '\n' ' ')
  rsync -a "$BK/" "$SRC/"
  echo "STATUS=FAILURE"
  echo "ERROR=build failed: $ERR"
  exit 0
fi

# validate: run the new binary (loads all libs); capture version
VER_OUT=$(build/bin/llama-server --version 2>&1)
RC=$?
NEW_VERSION=$(printf '%s\n' "$VER_OUT" | head -1)
if [ $RC -ne 0 ]; then
  rsync -a "$BK/" "$SRC/"
  echo "STATUS=FAILURE"
  echo "ERROR=validation failed: $VER_OUT"
  exit 0
fi

echo "STATUS=SUCCESS"
echo "NEW_VERSION=$NEW_VERSION"