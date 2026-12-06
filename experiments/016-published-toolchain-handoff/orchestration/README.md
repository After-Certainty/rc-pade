# Experiment 016 — Checkpoint 5 orchestration harness

Local fail-closed lifecycle mirror of the Experiment 015 /
`pade-coder/modules/rc-pade-bindings` seam for the published-vocabulary handoff.

```text
revoke experiment-owned bindings → empty
        ↓
handoff.Verify (operator trusted.pub only)
        ↓ (only on VERIFY_OK)
rc-pade bind --verified-profile
        ↓ (only on bind success)
child / pade exec gate
```

[`run-lifecycle.sh`](run-lifecycle.sh) intentionally:

- uses an **experiment-owned** bindings path (does not modify
  `~/.config/pade/coder-bindings.yaml`);
- refuses consumer inputs that contain a producer `signer.key`;
- clears bindings **before** verify (016 lifecycle requirement);
- does **not** invoke bind when verify fails;
- does **not** invoke the child gate when verify or bind fails.

This is orchestration evidence only. Live broker authorize/deny is Checkpoint 6.
