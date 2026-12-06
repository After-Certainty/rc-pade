# Experiment 016 — operator inputs (Checkpoint 4)

Operator-owned platform-support inputs for `rc-pade bind --verified-profile`.
These are not Runtime Conditions validation artifacts and do not contain secrets.

| File | Purpose |
|---|---|
| `policy.yaml` | ProjectionPolicy matching published `rc.source_control` / `git` |
| `allow-capabilities.txt` | Capability allowlist (`github.repo.read`, `github.repo.write`) |
| `broker_binding.json` | Non-secret broker-only binding template (endpoint/audience/identity) |

Policy `match.kind` is **`rc.source_control`**, matching the Checkpoint 2/3
published-vocabulary Profile. Historical Experiment 014/015 policies that match
`source_control` do **not** apply to this Profile.
