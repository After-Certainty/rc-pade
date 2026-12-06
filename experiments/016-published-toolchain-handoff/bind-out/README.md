# Experiment 016 — Checkpoint 4 bind outputs

Non-secret artifacts from released `rc-pade` v0.1.0
`bind --verified-profile` against the Checkpoint 3 verified Profile and
[`../operator-inputs/`](../operator-inputs/).

| File | Purpose |
|---|---|
| `bindings.yaml` | Broker-only `github.repo.read` / `github.repo.write` bindings |
| `development-session.yaml` | Intent-only DevelopmentSession (no Material) |
| `support-report.yaml` | Local PlatformSupportReport (`supported_projected`) |

This is platform-support evidence only. It is **not** live broker authorization
or provider fulfillment (Checkpoint 6).
