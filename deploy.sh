#!/usr/bin/env bash
# Deploy a staged build (/mnt/store/Staging/llama.cpp/builds/<ref>/bin) into
# ~/AI/llama.cpp/build/bin, restart llama-swap, verify health; roll back on any failure.
# Backups + version tags live under /mnt/store/Backups/llama.cpp.
# Usage: deploy.sh <ref>
set -euo pipefail
REF="${1:?usage: deploy.sh <ref>}"
STAGING=/mnt/store/Staging/llama.cpp
BACKUPS=/mnt/store/Backups/llama.cpp
L=/home/khalid/AI/llama.cpp
STAGE=$STAGING/builds/$REF/bin
BIN=$L/build/bin
STAMP=$(date +%Y%m%d-%H%M%S)

[ -x "$STAGE/llama-server" ] || { echo "DEPLOY_FAIL: staged build missing for $REF"; exit 1; }
LD_LIBRARY_PATH=$STAGE "$STAGE/llama-server" --version >/dev/null 2>&1 || { echo "DEPLOY_FAIL: staged binary sanity check failed"; exit 1; }

# prepare new bin dir next to the live one, then swap with atomic mv's
rm -rf "$BIN.new" "$BIN.bad-$STAMP"
cp -a "$STAGE" "$BIN.new"
LD_LIBRARY_PATH=$BIN.new "$BIN.new/llama-server" --version >/dev/null 2>&1 || { echo "DEPLOY_FAIL: new bin sanity check failed"; rm -rf "$BIN.new"; exit 1; }

mv "$BIN" "$BACKUPS/bin-$STAMP"
mv "$BIN.new" "$BIN"
mkdir -p "$BACKUPS/tags"
VER=$(cat "$STAGING/builds/$REF/version.txt" 2>/dev/null || echo "$REF")
printf '%s\n' "$VER" > "$BACKUPS/tags/$STAMP-$REF.txt"

if ! sudo -n /usr/bin/systemctl restart llama-swap; then
  echo "RESTART_FAIL: sudo -n restart failed (sudoers entry missing?) - rolling back"
  rm -rf "$BIN"
  mv "$BACKUPS/bin-$STAMP" "$BIN"
  exit 1
fi

ok=0
for _ in $(seq 1 30); do
  if curl -sf -o /dev/null --max-time 5 http://100.84.134.124:4044/health; then ok=1; break; fi
  sleep 2
done
if [ "$ok" -ne 1 ] || ! systemctl is-active --quiet llama-swap; then
  echo "HEALTH_FAIL: router unhealthy or service inactive - rolling back"
  rm -rf "$BIN"
  mv "$BACKUPS/bin-$STAMP" "$BIN"
  sudo -n /usr/bin/systemctl restart llama-swap || true
  exit 1
fi

# keep only the 2 most recent backups
ls -d "$BACKUPS"/bin-* 2>/dev/null | sort | head -n -2 | xargs -r rm -rf

VER=$(cat "$STAGING/builds/$REF/version.txt" 2>/dev/null || echo unknown)
echo "DEPLOY_OK ref=$REF version=$VER backup=$BACKUPS/bin-$STAMP"