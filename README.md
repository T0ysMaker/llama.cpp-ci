# llama.cpp update & deploy automation (frankstien.cir)

Manual-trigger flow: **n8n → SSH → host build → swap → restart llama-swap → health check (auto-rollback on failure)**.

## Pieces (on frankstien.cir, 100.84.134.124)

| Piece | Where | Role |
|---|---|---|
| `/mnt/store/Staging/llama.cpp/scripts/update.sh [tag]` | frankstien | entrypoint: resolve tag (latest GitHub release if empty) → build → deploy |
| `.../scripts/build.sh <ref>` | frankstien | clone/fetch `ggml-org/llama.cpp` into `.../src`, checkout ref, cmake build (flags mirror the production CMakeCache: Release, GGML_CUDA=ON/FA/GRAPHS/NCCL/unified-mem/compression=size, GGML_NATIVE=OFF, pinned nvcc, ccache) into `.../builds/<ref>/` |
| `.../scripts/deploy.sh <ref>` | frankstien | sanity-check staged bin → swap `~/AI/llama.cpp/build/bin` (whole dir: 85 shared libs, absolute RUNPATH) → `sudo -n systemctl restart llama-swap` → poll `http://100.84.134.124:4044/health` → rollback on any failure |
| `/mnt/store/Backups/llama.cpp/` | frankstien | `bin-<stamp>` backups (2 kept) + `tags/<stamp>-<ref>.txt` version tags |
| n8n workflow "llama.cpp update & deploy" | n8n.frankstien.cir | Manual Trigger → SSH node (cred `frankstien-deploy`, key `/mnt/store/Staging/llama.cpp/keys/n8n_deploy`) runs `update.sh` |
| Uptime Kuma | uptime.zebot.ryd | external verification of the service after deploy |
| changedetection.io | detect.zebot.ryd | optional passive "new llama.cpp release" heads-up (not a trigger) |

`~/AI` and `~/Apps` hold only deployed apps/services; all CI working data lives under `/mnt/store`.

## Trigger

n8n UI → workflow **"llama.cpp update & deploy"** → Execute. To build a specific tag, edit the SSH command to `update.sh <tag>` (blank = latest release via GitHub API).

## Root prerequisite (installed 2026-12-31)

```
khalid ALL=(ALL) NOPASSWD: /usr/bin/systemctl restart llama-swap   # /etc/sudoers.d/llama-swap-restart
```

## Notes / history

- Woodpecker CI (wpci.frankstien.cir) is installed but **not used** by this flow: its manual-trigger handler requires a configured forge to resolve branch heads, and GitHub forge needs an OAuth app. Repo `T0ysMaker/llama.cpp-ci` was registered in its DB (insert_repo.js) in case that changes; `.woodpecker.yml` here is unused.
- Woodpecker API token: minted JWT signed with the user `hash` column, stored `~/Apps/Woodpecker/api-token` (600). Tokens shown in the dashboard are signed with an older hash and fail with "User not authorized".
- The n8n container reaches frankstien over Tailscale; deploy key auth verified (`N8N_SSH_OK`).
- Rollback path: `/mnt/store/Backups/llama.cpp/bin-<stamp>` (2 kept). Manual rollback: swap dir back + restart.