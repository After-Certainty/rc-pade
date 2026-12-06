# Experiment 016 — published-vocabulary producer handoff (Checkpoint 2)

Public artifacts only. **Never** place a private signing key in this directory.

| File | Purpose |
|---|---|
| `profile.yaml` | Minimal PADE-relevant Profile using published `rc.source_control` |
| `evidence.json` | Signed handoff claims (`rc-demos-handoff-experiment-1`) |
| `evidence.sig` | Detached Ed25519 signature over exact `evidence.json` bytes |
| `extensions/<sha256>.yaml` | Exact published extension definition bytes bound by evidence |
| `trusted.pub` | Experiment public verification key (32-byte Ed25519) |

This bundle is the published-toolchain success-path producer artifact: validation
ran against **unmodified** published HTTPS definition bytes. It is not a rewrite
of Experiment 014 Case A (that historical bundle remains under Experiment 014
and used a private catalog adaptation).

Verify with the upstream handoff package against `trusted.pub`. Do not treat
`trusted.pub` from an untrusted download as a production trust anchor; it is
recorded here as the key that signed this experiment bundle.

See [`../checkpoint-2-provenance.yaml`](../checkpoint-2-provenance.yaml) for
pins, digests, and closure checks against Checkpoint 1 published digests.
