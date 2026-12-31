# llama.cpp CI wrapper

Thin repo that triggers Woodpecker builds of upstream
[ggml-org/llama.cpp](https://github.com/ggml-org/llama.cpp) (fetched as
`ggerganov/llama.cpp`, which redirects there) at a given tag and stages the
built binaries for deployment to `frankstien.cir`'s `llama-swap` service.

- Pipeline: `.woodpecker.yml` (CUDA 13.3 build, flags mirror the on-host build)
- Trigger: manual, via Woodpecker API (`POST /api/repos/T0ysMaker/llama.cpp-ci/builds`, param `CI_TAG`)
- Orchestrator: n8n workflow `llama.cpp update` on `n8n.frankstien.cir`
- Deploy: `/home/khalid/AI/llama-ci/deploy.sh` on frankstien.cir (backup -> swap -> restart llama-swap -> health check -> auto-rollback)

No source is stored here; the pipeline clones upstream at build time.