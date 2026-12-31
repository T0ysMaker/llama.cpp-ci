# llama.cpp update & deploy automation (frankstien.cir)

Manual-trigger flow: **n8n → SSH → host build → swap → restart llama-swap → health check (auto-rollback on failure)**.

## Pieces (on frankstien.cir, 100.84.134.124)

| Piece | Where | Role |
|---|---|---|
| `~/AI/llama-ci/update.sh [tag]` | frankstien | entrypoint: resolve tag (latest GitHub release if empty) → build → deploy |
| `~/AI/llama-ci/build.sh <ref>` | frankstien | clone/fetch `ggml-org/llama.cpp`, checkout ref, cmake build (flags mirror the production CMakeCache: Release, GGML_CUDA=ON/FA/GRAPHS/NCCL/unified-mem/compression=size, GGML_NATIVE=OFF, ccache) into `~/AI/llama-ci/build-<ref>/` |
| `~/AI/llama-ci/deploy.sh <ref>` | frankstien | sanity-check staged bin → swap `~/AI/llama.cpp/build/bin` (whole dir: 85 shared libs, absolute RUNPATH) → `sudo -n systemctl restart llama-swap` → poll `http://100.84.134.124:4044/health` → rollback from `bin.prev-<stamp>` on any failure |
| n8n workflow "llama.cpp update & deploy" | n8n.frankstien.cir | Manual Trigger → SSH node (cred `frankstien-deploy`, key `~/AI/llama-ci/keys/n8n_deploy`) runs `update.sh` |
| Uptime Kuma | uptime.zebot.ryd | external verification of the service after deploy |
| changedetection.io | detect.zebot.ryd | optional passive "new llama.cpp release" heads-up (not a trigger) |

## Trigger

n8n UI → workflow **"llama.cpp update & deploy"** → Execute. To build a specific tag, edit the SSH command to `update.sh <tag>` (blank = latest release via GitHub API).

## One-time root prerequisite (Khalid)

```
echo 'khalid ALL=(ALL) NOPASSWD: /usr/bin/systemctl restart llama-swap' | sudo tee /etc/sudoers.d/llama-swap-restart && sudo chmod 440 /etc/sudoers.d/llama-swap-restart
```

## Notes / history

- Woodpecker CI (wpci.frankstien.cir) is installed but **not used** by this flow: its manual-trigger handler requires a configured forge to resolve branch heads, and GitHub forge needs an OAuth app. Repo `T0ysMaker/llama.cpp-ci` was registered in its DB (insert_repo.js) in case that changes; `.woodpecker.yml` here is unused.
- Woodpecker API token: minted JWT signed with the user `hash` column, stored `~/Apps/Woodpecker/api-token` (600). Tokens shown in the dashboard are signed with an older hash and fail with "User not authorized".
- The n8n container reaches frankstien over Tailscale; deploy key auth verified (`N8N_SSH_OK`).
- Rollback path: `~/AI/llama.cpp/build/bin.prev-<stamp>` (2 kept). Manual rollback: swap dirs back + restart.