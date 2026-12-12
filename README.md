# rc-pade

`rc-pade` is an experimental adapter that projects [Runtime Conditions](https://runtimeconditions.github.io/) demand into [PADE](https://github.com/After-Certainty/pade) `DevelopmentSession` intent.

The current boundary is:

```text
application source
      ↓
Runtime Conditions profiler / composition
      ↓
RuntimeConditionsProfile
      ↓
Runtime Conditions validation / trusted handoff
      ↓
verified Profile bytes
      ↓
rc-pade + operator mapping policy
      ↓
PADE DevelopmentSession / Consumer bindings
      ↓
PADE consumer / broker / provider
```

Neither side imports the other's implementation. `rc-pade` reads and writes their wire formats.

## Initial experiment

The first fixture projects a Runtime Conditions S3 requirement:

```yaml
kind: aws.s3
interface:
  type: bucket
  operations:
    - name: PutObject
```

through an explicit operator policy:

```yaml
apiVersion: rc-pade.local/v1alpha1
kind: ProjectionPolicy
rules:
  - match:
      kind: aws.s3
      interfaceType: bucket
    operations:
      PutObject:
        capability: aws.s3.bucket.write
        access: write
```

into PADE intent:

```yaml
apiVersion: pade.local/v1alpha1
kind: DevelopmentSession
metadata:
  name: s3-put-object
spec:
  capabilities:
    aws.s3.bucket.write:
      access: write
      required: true
```

The real generated fixture also carries source-profile/workload provenance as annotations.

## Install from a GitHub Release

Prefer pinned, checksum-verified release binaries for automated consumers
(for example Coder workspace startup). Supported archives:

`linux/amd64`, `linux/arm64`, `darwin/amd64`, `darwin/arm64`.

Use [`scripts/install-release.sh`](scripts/install-release.sh): it downloads the
exact asset basename, selects one matching `SHA256SUMS` entry, verifies that
archive, and only then extracts and atomically installs into `~/.local/bin`.

```bash
# From a checkout (preserves scripts/lib/version.sh next to install-release.sh):
VERSION=v0.1.0 ARCH=linux-amd64 ./scripts/install-release.sh
# ARCH: linux-amd64 | linux-arm64 | darwin-amd64 | darwin-arm64
# optional overrides on the same command line:
#   DEST_DIR=/usr/local/bin BASE=https://github.com/After-Certainty/rc-pade/releases/download/v0.1.0
```

If copying the helper outside a checkout, keep `scripts/install-release.sh` and
`scripts/lib/version.sh` in that relative layout (the installer sources
`scripts/lib/version.sh`).

Equivalent consumer contract for automation: pin `VERSION`, download
`rc-pade-${VERSION}-${ARCH}.tar.gz` **and** `SHA256SUMS` under those exact names,
verify the single matching digest, then extract/install. Prefer the tested
installer above rather than hand-rolled shell. Do not rename the archive before
checksum verification, and do not continue on checksum failure.

Asset naming details: [docs/release.md](docs/release.md).

## Build from source

Requires Go 1.22+ (this repo pins toolchain `go1.26.10` via `mise` / `go.mod`).

```bash
mise run build
./bin/rc-pade --version
```

Or without mise:

```bash
./scripts/build.sh
./bin/rc-pade --version
```

## Run it

Generate portable PADE session intent from a Profile:

```bash
rc-pade generate \
  --profile examples/s3-put-object/runtime-conditions.yaml \
  --policy examples/s3-put-object/policy.yaml \
  --support-report /tmp/support-report.yaml
```

After an external Runtime Conditions trust/validation gate has accepted exact
Profile bytes, generate fail-closed PADE Consumer bindings without passing
validator-specific evidence into rc-pade:

```bash
rc-pade bind \
  --verified-profile /path/to/verified-profile.yaml \
  --policy /path/to/policy.yaml \
  --broker-binding /path/to/broker.json \
  --allow-capabilities github.repo.read,github.repo.write \
  --output /absolute/path/to/bindings.yaml
```

The `bind` command does not validate Runtime Conditions and does not accept a
validator module, validation report, signing format, or trust key. Its
`--verified-profile` input is an explicit precondition supplied by the caller's
trust boundary. See [Verified Profile → PADE bindings boundary](docs/verified-profile-bindings.md).

Version and build provenance:

```bash
rc-pade --version
# e.g. v0.1.0 (abc1234, built 2026-12-06T20:00:00Z) or dev
```

With [mise](https://mise.jdx.dev/):

```bash
mise run test
mise run demo
mise run check-demo
mise run verify-release-artifacts
```

Release packaging and publication: [docs/release.md](docs/release.md).

## Experiment rules

This repository intentionally keeps the first version narrow:

- RC conditions are **demand**, not grants.
- Projection policy owns the opinionated translation from RC semantics to opaque PADE capability names.
- A generated `DevelopmentSession` remains an untrusted request. PADE broker/provider policy still decides what authority, if any, is fulfilled.
- `optional: true` on an RC condition becomes `required: false` in the projected PADE capability.
- Unmapped conditions or operations fail closed rather than silently dropping authority requirements.
- Unmatched **optional** Conditions also fail closed by default. Operators may set
  `onUnsupportedOptional: continue` on the ProjectionPolicy to skip them after an
  explicit local `PlatformSupportReport` outcome (`unsupported_optional`). That
  report is an rc-pade platform-support artifact, not an upstream Runtime
  Conditions standard, and it is not broker authorization or provider fulfillment.
- Continuation is never silent: `Project` rejects continue mode (use
  `ProjectWithSupport`), and CLI `generate`/`bind` require `--support-report` when
  continue is enabled. Artifact paths must not collide with bindings/session outputs.
- The adapter does not infer credentials, AWS account, Region, bucket identity, IAM actions, environment variables, or a provider binding.
- The adapter does not provision resources.
- Runtime Conditions validation and handoff trust remain outside the platform-support projection boundary.

## Why a separate adapter?

Runtime Conditions describes what a workload requires. PADE describes development-session authority/material intent. The mapping between those models is environment and operator policy, not a semantic that either upstream project needs to own.

Keeping that opinion here lets both contracts evolve independently and makes the interoperability claim testable: an independent implementation can compose the two published formats without importing either codebase.

## Published Profile compatibility

`rc-pade` consumes already-verified Runtime Conditions Profiles. It preserves
canonical first-party extension refs (`/extensions/rc/...:v1alpha2`), unnamed
Conditions, extension-defined `configuration`, and structured operation fields
(`method`/`path`/…). Local reporting labels (`condition[i]` when `name` is
omitted) are separate from Profile bytes and are never written back into the
Profile.

A committed fixture from upstream `runtimeconditions/rc-demos` lives under
[`testdata/published/`](testdata/published/). The request-logger Profile proves
decode + explicit `outsidePADE` classification for `api`/`http` and
`cache`/`key_value`. That is **not** PADE fulfillment: those requirements are
outside PADE’s responsibility. Existing S3 and source-control projection paths
remain the PADE-relevant compatibility surface.

Verified handoffs must feed **exact Profile bytes** into `bind` /
`--verified-profile`. Typed decode preserves semantics for projection; it must
not reserialize or normalize trusted handoff artifacts.

## Status

Pre-1.0 experimental software. The policy format (`rc-pade.local/v1alpha1`) is local to this repository and deliberately provisional. Behavior verified in CI and experiments should be distinguished from remaining integration work (for example switching `pade-coder` from source builds to pinned release binaries).

Interoperability proofs live under [`experiments/`](experiments/), from minimal RC→session fixtures through Coder/GCE identity (005C), composed rc-demos Profile consumption (006), and broker-mediated AWS S3 fulfillment (007). See the [experiment index](experiments/README.md). Experiments 013 and 014 established durable fresh-workspace delivery and signed validation handoff. Experiment 015 dogfoods the reusable `bind` command through `pade-coder/modules/rc-pade-bindings`, closing the active 011/report compatibility seam while preserving 011–014 as historical evidence. Experiment 016 proves published-toolchain composition: published `rc profile generate` from ordinary workload source, released rc-pade v0.1.0 bind, and released PADE v0.4.1 against the deployed broker (live `github.repo.read` authorize / `github.repo.write` deny on a published `rc.source_control` Profile), with fail-closed orchestration proven before live fulfillment. Experiment 017 adds a new checksum-pinned PADE v0.4.3 offline compatibility check and a separate 2026-12-12 GCE authorize/deny smoke; it does not rewrite Experiments 012 or 016.

## Security boundary

Projection requests authority; it does not grant it. Operator projection policies
reject unknown fields, while Profiles retain extension-defined data and need a
separate Runtime Conditions validation/trust gate. The `bind` command starts by
revoking the target bindings file to an empty capability map and leaves it empty
on any later failure. See [security boundaries and the policy-decoding
regression](docs/security-boundaries.md) and [Verified Profile → PADE bindings
boundary](docs/verified-profile-bindings.md).

## License

Licensed under the [Apache License 2.0](LICENSE), same as PADE.
