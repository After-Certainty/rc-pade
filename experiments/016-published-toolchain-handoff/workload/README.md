# Experiment 016 workload source

Ordinary Go workload used as the **published Profile generation** input for
Checkpoint 2. Declares `rc.source_control` / `git` via the published binding
package `runtimeconditions.io/x/rc/source@v0.2.0`.

Generate with checksum-verified published `rc-cli` v0.6.3 (required for
`runtimeconditions.io/x/rc/source@v0.2.0` / published `source-control/0.2.0`):

```bash
rc profile generate \
  --dir experiments/016-published-toolchain-handoff/workload \
  --name exp016-published-source-control \
  --workload-uri github.com/After-Certainty/rc-pade/experiments/016-published-toolchain-handoff/workload \
  --workload-version experiment-016 \
  --out experiments/016-published-toolchain-handoff/workload/generated.profile.yaml
```

Validate and sign that **unchanged** generated Profile with
`validated-profile-handoff` against a live HTTPS published closure (no adapted
catalog). Producer-side RC-invalid demands (e.g. `access: [admin]`) must fail
validation with no signed handoff artifacts.
