# Experiment 016 — Checkpoint 5/6 orchestration harness

Local fail-closed lifecycle mirror of the Experiment 015 /
`pade-coder/modules/rc-pade-bindings` seam for the published-vocabulary handoff.

```text
revoke experiment-owned bindings → empty
        ↓
refuse unsafe diagnostic/live control combinations
        ↓
trust/input checks (refuse producer signer.key sentinels)
        ↓
handoff.Verify (operator trusted.pub only)
        ↓ (only on VERIFY_OK)
rc-pade bind --verified-profile
        ↓ (only on bind success)
pade exec -f <session> --bindings <path> --capability <name> -- <cmd>
```

[`run-lifecycle.sh`](run-lifecycle.sh) intentionally:

- uses an **experiment-owned** bindings path (does not modify
  `~/.config/pade/coder-bindings.yaml`);
- clears bindings **before** trust/input checks and verify (016 lifecycle
  requirement), so accidental producer-key presence cannot leave stale
  successful bindings active;
- refuses consumer inputs that contain a producer `signer.key` (harmless
  sentinel regressions cover both handoff and work-dir paths);
- isolates `--skip-clear-before-verify` and `--expected-child-rc` to
  `--child-mode fake` only; live mode always clears and requires child exit 0;
- forces the committed [`fake-pade`](fake-pade) stub in fake mode (ignores
  `--pade` / `$PADE` so a real Consumer cannot be reached accidentally);
- does **not** invoke bind when verify fails;
- does **not** invoke the child gate when verify or bind fails;
- invokes the child with released PADE v0.4.1 CLI syntax
  (`exec -f … --bindings … --capability … -- …`);
- propagates unexpected child exit codes (fake gate uses
  `--expected-child-rc 97`).

Helpers:

- [`fake-pade`](fake-pade) — records the real argv contract; exits 97 (simulated).
- [`probe-repo-read.sh`](probe-repo-read.sh) — live read via injected
  `GITHUB_TOKEN` only: fixed `https://api.github.com` origin, `curl -q`,
  token via 0600 header file (not argv), redirects disabled, no ambient `gh`.
- [`probe-origin-regression.sh`](probe-origin-regression.sh) — credential-free
  disallowed-origin refusals with dummy Material.
- [`probe-repo-write.sh`](probe-repo-write.sh) — deny marker (must not run).
- [`run-live-consumer.sh`](run-live-consumer.sh) — reproducible Checkpoint 6
  validate/plan/capabilities/read/write linkage to experiment-owned artifacts.

Checkpoint 5 is orchestration evidence only. Live broker authorize/deny is
Checkpoint 6 via `run-live-consumer.sh` + released `pade` v0.4.1.
