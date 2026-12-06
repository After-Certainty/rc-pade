# Experiment 016 — published toolchain handoff

**Status:** Checkpoint 1 recorded (documentation / inspection only). Live
producer, consumer, bind, and broker acceptance criteria are **not** yet
demonstrated. Do not treat Experiment 016 as complete.

## Question

Can independently released Runtime Conditions, rc-pade, and PADE components be
composed end to end — published profiling and extension resolution, independent
validation and signed handoff, released `rc-pade bind`, released PADE Consumer,
and the existing deployed broker — without rebuilding released tools from source
or manually staging unpublished validation artifacts?

## Why this experiment exists

Experiments 014 and 015 proved the trust and binding seams with a mix of
released PADE, experiment-local Coder orchestration, and often source-built or
commit-pinned adapters:

```text
signed RC handoff (rc-demos, commit-pinned verifier)
        ↓
verified Profile bytes
        ↓
pade-coder/modules/rc-pade-bindings (git pin)
        ↓
rc-pade bind (source / commit pin in live templates)
        ↓
PADE v0.4.1
        ↓
deployed broker
```

Since then:

- `rc-pade` **v0.1.0** published release binaries with checksums;
- `runtimeconditions/rc-demos` PRs #6 and #10 merged published catalog
  validation and published binding packages into the handoff path;
- Runtime Conditions publishes extension definitions over HTTPS and exposes a
  public extension registry viewer;
- `coder/registry#1166` merged the PADE community module (subsequent context).

The new variable for Experiment 016 is **composition of published tooling,
vocabulary, and versioned contracts** rather than another binding-seam redesign.

## Dependency

Run Experiment 015 first (complete on `main`).

Experiment 015 established:

- signed handoff verification before projection;
- active Coder path using `rc-pade bind --verified-profile` through
  `pade-coder/modules/rc-pade-bindings`;
- live `github.repo.read` authorize / `github.repo.write` deny on the deployed
  broker.

Experiment 016 reuses that architecture. It does not reopen the 011/report seam
and does not rewrite 001–015 evidence.

## Hypothesis

A reproducible chain can use released and published components for each step
that already has a published artifact:

```text
Ordinary workload source
        ↓
Published RC profiling tooling (rc-cli / go-rc-profiler)
        ↓
Runtime Conditions Profile
        ↓
Published extension resolution (HTTPS definitions + snapshot)
        ↓
Independent RC validation (rc profile validate)
        ↓
Signed validation evidence (rc-demos validated-profile-handoff)
        ↓
Independent handoff verification
        ↓
Exact verified Profile bytes
        ↓
rc-pade v0.1.0 bind --verified-profile
        ↓
PADE Consumer bindings
        ↓
Released PADE Consumer (v0.4.1)
        ↓
Deployed PADE broker
        ↓
Authorized workload execution
```

Where a step still lacks a published binary or normative schema, the experiment
pins an exact commit and labels it **experimental orchestration**, not a
released contract.

## Trust boundary

> The downstream platform can trust that the exact Runtime Conditions artifacts
> it received completed an upstream validation step without the platform becoming
> that validator — and can project those bytes with released `rc-pade` without
> importing RC validation or signing into PADE.

Signing must not turn Runtime Conditions demand into a PADE grant.

Preserve the existing `rc-pade bind --verified-profile` contract documented in
[`docs/verified-profile-bindings.md`](../../docs/verified-profile-bindings.md).
Do not redefine it here.

Keep these decisions independently observable:

```text
1. Is the RC handoff trusted?
2. Is the Runtime Conditions demand valid? / Does rc-pade support/map it?
3. Did platform binding lifecycle complete?
4. Is this runtime subject authorized by the PADE broker?
```

## Non-goals

Do not:

- rebuild released `rc-pade` or PADE from source unless a concrete release
  deficiency is found and recorded;
- invent a new signed-handoff format or RC core resource type;
- add RC validation or signing logic to `rc-pade` or PADE core;
- introduce new extensions, capability registries, or PADE protocol concepts
  without demonstrated necessity;
- modify deployed broker, IAM, or authorization policy without explicit
  approval;
- consume the Coder Registry PADE module as a live 016 requirement (that is
  subsequent `pade-coder` Experiment 003 context);
- claim production PKI, key rotation, or universal catalog coverage;
- remove or rewrite Experiments 001–015.

## Starting point

Before changing anything live, inspect current publications and implementations.

### rc-pade

- GitHub Release `v0.1.0` (commit `b06d4295b5d7f596eb17d4c092b6546352329e50`)
- [`docs/release.md`](../../docs/release.md)
- [`docs/verified-profile-bindings.md`](../../docs/verified-profile-bindings.md)
- [`scripts/install-release.sh`](../../scripts/install-release.sh)
- [`testdata/published/`](../../testdata/published/) (request-logger outsidePADE fixture)

### Runtime Conditions

- `runtimeconditions/rc-demos` tag `v0.1.0` /
  `8d1231b73a471e2d2b5fa272719aac235bef95f6` (tag only; no release binaries)
- `validated-profile-handoff/PUBLISHED-MIGRATION.md` (published catalog + pins)
- `rc-cli` v0.6.0 (handoff-documented) vs newer published CLIs
- Published definitions under `https://runtimeconditions.io/extensions/...`
- Public viewer: https://extensions.runtimeconditions.io
  (`runtimeconditions/extension-registry` — documentation/discovery, not a new
  resolution protocol)

### PADE / Coder

- PADE Release **v0.4.1** (live-proven in Experiments 012–015)
- PADE v0.4.2 exists (Go security-only) — **not** selected for 016 without a
  deliberate later upgrade decision
- `pade-coder/modules/rc-pade-bindings` (git-pinned; no Registry entry yet)
- `coder/registry#1166` → `registry.coder.com/after-certainty/pade/coder` 1.0.0
  (subsequent context only)

Treat current published artifacts as authoritative when they differ from older
experiment pins. Record divergences in provenance.

## Reconciled pins (Checkpoint 1)

| Component | Pin | Notes |
|-----------|-----|-------|
| rc-pade | **v0.1.0** | First experiment expected to consume the published release binary |
| PADE | **v0.4.1** | Proven with deployed broker; do not silently take v0.4.2 |
| rc-cli (handoff docs) | **v0.6.0** | Bundled profiler v0.8.0 / schema 0.4.0 per PUBLISHED-MIGRATION |
| rc-demos | **v0.1.0** / `8d1231b7…` | Includes merged PRs #6 and #10; no release assets |
| Extension resolution | Immutable HTTPS definition URLs | Snapshot exact bytes; fail closed on retrieval failure |
| pade-coder rc-pade-bindings | Exp 015 pin `c40ba8c…` until deliberately bumped | Still experimental distribution (git), not Registry |

Install rc-pade only via checksum verification:

```bash
VERSION=v0.1.0 ARCH=linux-amd64 ./scripts/install-release.sh
```

### Published versus experimental

**Released / published**

- `rc-pade` v0.1.0 archives + `SHA256SUMS`
- PADE v0.4.1 archives + `SHA256SUMS`
- `rc-cli` v0.6.0 (and newer published CLIs)
- Extension definition documents at versioned HTTPS URLs

**Experimental / commit-pinned orchestration**

- Signed handoff evidence format (`rc-demos-handoff-experiment-1` lineage)
- `validated-profile-handoff` verifier (no standalone published binary)
- Coder template wiring and `modules/rc-pade-bindings` git consumption
- Any retained Experiment 014 producer catalog adaptation for Case A

### Catalog finding (Checkpoint 1)

Published
`https://runtimeconditions.io/extensions/rc/source-control/0.1.0/runtimeconditions.extension.yaml`
still declares kind **`rc.source_control`**. Experiment 014’s Case A Profile used
unnamespaced `source_control` and required a private catalog adaptation for
stock validation. That **gap remains open** for PADE-relevant source-control
demand under today’s published catalog. Checkpoint 1 does not claim stock
catalog validation of Case A without adaptation.

Published `common-integrations` / `env-configuration` **v1alpha2** URLs resolve
(HTTP 200) and match the handoff migration docs. The request-logger published
Profile in [`testdata/published/`](../../testdata/published/) remains the
local proof of decode + `outsidePADE` for `api`/`http` and `cache`/`key_value`
— not broker fulfillment.

## Acceptance criteria

All items below are **targets**. None are claimed demonstrated by Checkpoint 1.

- Profile generation using published RC tooling and vocabulary.
- Live resolution of published extension definitions and their dependencies.
- Independent validation and signed evidence covering exact Profile and
  extension bytes.
- Rejection of tampered or untrusted handoff artifacts.
- Consumption of unchanged, verified Profile bytes by released rc-pade v0.1.0.
- Separation of RC validity, platform support, broker authorization, and
  provider fulfillment.
- Explicit handling of unsupported and optional Conditions.
- Fail-closed behavior that prevents stale or unauthorized bindings from
  remaining active.
- Successful live broker-mediated fulfillment of authorized demand (reuse
  `github.repo.read` authorize / `github.repo.write` deny; optional S3 from
  007/011 where practical).
- Rejection of unauthorized capability requests.

Record actual versions, digests, commands, results, and limitations.
Distinguish simulated verification from live execution evidence.

## Checkpoint 1 — reconcile publications and document the plan

Inspect releases, digests, upstream handoff docs, and the published extension
surface. Write this runbook and
[`checkpoint-1-provenance.yaml`](checkpoint-1-provenance.yaml).

No producer bundle changes, no Coder template, no live broker exercise.

### Stop condition

If a required published artifact is missing, checksum-unverifiable, or clearly
incompatible with the Experiment 015 bind path, stop and record the blocker
before any live integration work.

**Checkpoint 1 recorded:** [`checkpoint-1-provenance.yaml`](checkpoint-1-provenance.yaml).
Published pins reconciled; Case A stock-catalog gap remains; no live execution.

## Checkpoint 2 — published producer path

Produce a signed validation handoff using published RC tooling and published
extension resolution (reuse `rc-demos` validated-profile-handoff; do not
reimplement). Prefer published vocabulary. If Case A still requires catalog
adaptation, record that as an explicit experimental exception with digests.

### Expected provenance

```text
checkpoint-2-provenance.yaml
```

## Checkpoint 3 — independent handoff verification

Verify signature and digests independently of rc-pade. Prove rejection of
tampered Profile bytes, tampered extension bytes, and untrusted signer.
Emit exact verified Profile bytes for bind.

### Expected provenance

```text
checkpoint-3-provenance.yaml
```

## Checkpoint 4 — released rc-pade bind

Install **rc-pade v0.1.0** via `scripts/install-release.sh` (checksum-verified).
Run `rc-pade bind --verified-profile …` against unchanged verified bytes,
operator policy, and allowlist. Confirm fail-closed empty bindings on failure.
Exercise optional/unsupported Condition handling where in scope.

### Expected provenance

```text
checkpoint-4-provenance.yaml
```

## Checkpoint 5 — released PADE Consumer + live broker

Use released **PADE v0.4.1** with bindings from Checkpoint 4 against the
existing deployed broker. Prove authorized fulfillment and unauthorized
rejection without changing broker policy. Distinguish simulated checks from
live execution.

### Expected provenance

```text
checkpoint-5-provenance.yaml
```

## Checkpoint 6 — adversarial and lifecycle fail-closed cases

Cover untrusted handoff startup, stale binding revocation, and any remaining
negative cases required by the acceptance list. No infra/IAM changes without
approval.

### Expected provenance

```text
checkpoint-6-provenance.yaml
```

## Checkpoint 7 — evidence and index reconciliation

Update status lines and the experiment index with actual results. Point
subsequent `pade-coder` Experiment 003 at this provenance when that work
starts. Do not claim completion until live acceptance criteria are met.

### Expected provenance

```text
checkpoint-7-provenance.yaml
```

## Subsequent integration context (out of scope for 016)

Keep these outside Experiment 016 execution:

- `pade-coder` Experiment 003 using released components;
- fresh-workspace provisioning/lifecycle verification beyond what 016 needs;
- consumption of `registry.coder.com/after-certainty/pade/coder`;
- further Coder Registry contributions;
- assessment of deeper native Runtime Conditions integration.

## Evidence hygiene

Never record:

- private signing keys;
- JWTs or GCE workload tokens;
- Coder session tokens;
- GitHub tokens;
- GitHub Material values;
- AWS access keys, secrets, or session tokens;
- numeric Google subject identifiers;
- secret artifact-source credentials.

Safe evidence includes:

- public repository/commit/tag pins;
- public verification-key fingerprint;
- Profile/evidence/policy/extension hashes;
- rc-pade, PADE, and rc-cli versions;
- Coder template/version names;
- bindings path, mode, and digest;
- capability names;
- synchronization names;
- verifier/bind success or failure;
- broker authorization/denial outcomes;
- non-sensitive child observations.

## What success proves

Experiment 016 succeeds when the acceptance criteria above are demonstrated with
recorded pins and digests, using released binaries wherever they exist, without
collapsing the four independent decisions into one “green” step.

## What success does not prove

It does not establish:

- a normative Runtime Conditions signing format or production PKI;
- that every published extension is PADE-relevant or projector-supported;
- that stock catalogs validate historical Case A without adaptation (Checkpoint 1
  finds that gap still open);
- that local PADE bindings grant authority;
- that the Coder Registry PADE module has been live-proven on GCE;
- universal Coder compatibility.

## Suggested Cursor workflow

Work interactively through:

```text
experiments/016-published-toolchain-handoff/README.md
```

Do not implement the entire experiment at once.

Start with **Checkpoint 1 only**.

For every checkpoint:

1. inspect current published artifacts and live state;
2. report differences from the pins in this runbook;
3. propose the smallest change for that checkpoint;
4. explain expected evidence and stop conditions;
5. make the change only after agreement;
6. inspect the actual result;
7. create or update only that checkpoint’s provenance file;
8. stop before the next checkpoint.

Prefer released installers and upstream `rc-demos` handoff code over copying
logic into this repository.

Do not print or persist private signing keys, JWTs, GitHub tokens, AWS
credential values, Coder session tokens, or other secret Material.
