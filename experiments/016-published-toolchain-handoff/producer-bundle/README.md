# Experiment 016 — published-vocabulary producer handoff (Checkpoint 2)

Public artifacts only. **Never** place a private signing key in this directory.

| File | Purpose |
|---|---|
| `profile.yaml` | Exact bytes from `rc profile generate` over `workload/` (unchanged) |
| `evidence.json` | Signed handoff claims (`rc-demos-handoff-experiment-1`) |
| `evidence.sig` | Detached Ed25519 signature over exact `evidence.json` bytes |
| `extensions/<sha256>.yaml` | Exact published extension definition bytes bound by evidence |
| `trusted.pub` | Experiment public verification key (32-byte Ed25519) |

Generation used published `rc-cli` + `runtimeconditions.io/x/rc/source@v0.2.0`
against unmodified published HTTPS `source-control/0.2.0` definition bytes.
Historical Experiment 014 Case A is unchanged and is not this success path.

See [`../checkpoint-2-provenance.yaml`](../checkpoint-2-provenance.yaml).
