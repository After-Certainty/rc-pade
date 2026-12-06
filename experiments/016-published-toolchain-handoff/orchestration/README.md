# Experiment 016 — Checkpoint 5/6 orchestration harness

Local fail-closed lifecycle mirror of the Experiment 015 /
`pade-coder/modules/rc-pade-bindings` seam for the published-vocabulary handoff.

```text
revoke experiment-owned bindings → empty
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
- does **not** invoke bind when verify fails;
- does **not** invoke the child gate when verify or bind fails;
- invokes the child with released PADE v0.4.1 CLI syntax
  (`exec -f … --bindings … --capability … -- …`);
- propagates unexpected child exit codes (fake gate uses
  `--expected-child-rc 97`).

Helpers:

- [`fake-pade`](fake-pade) — records the real argv contract; exits 97 (simulated).
- [`probe-repo-read.sh`](probe-repo-read.sh) — live read via injected
  `GITHUB_TOKEN` + curl only (no ambient `gh`).
- [`probe-repo-write.sh`](probe-repo-write.sh) — deny marker (must not run).
- [`run-live-consumer.sh`](run-live-consumer.sh) — reproducible Checkpoint 6
  validate/plan/capabilities/read/write linkage to experiment-owned artifacts.

Checkpoint 5 is orchestration evidence only. Live broker authorize/deny is
Checkpoint 6 via `run-live-consumer.sh` + released `pade` v0.4.1.
