# Releasing rc-pade

Pre-1.0 SemVer. Releases are **manual only** — nothing publishes on merge to `main`.

License: [Apache License 2.0](../LICENSE) (same as [PADE](https://github.com/After-Certainty/pade)). Maintainer-approved for this repository.

Before the first cut, confirm origin has **no** conflicting tag/release for the intended version (`git ls-remote --tags origin`, GitHub Releases). This repository had none when the distribution workflow landed.

## Supported platforms

Release archives ship for:

- `linux/amd64`
- `linux/arm64`
- `darwin/amd64`
- `darwin/arm64`

Asset names:

```text
rc-pade-vX.Y.Z-linux-amd64.tar.gz
rc-pade-vX.Y.Z-linux-arm64.tar.gz
rc-pade-vX.Y.Z-darwin-amd64.tar.gz
rc-pade-vX.Y.Z-darwin-arm64.tar.gz
```

Each archive contains the executable `rc-pade` at its root. Releases also include `SHA256SUMS` and `release-manifest.txt` (version, full source commit, UTC build timestamp, Go toolchain / `GOTOOLCHAIN`, platforms).

Official checksums are produced on **Linux** (`ubuntu-latest`) with GNU tar, `gzip -n`, normalized archive mtime/ownership, `GOTOOLCHAIN=local`, and `go build -trimpath -mod=readonly`. Same-host rebuilds with identical metadata must match; cross-host digests (e.g. macOS BSD tar) are not the consumer contract—use the published GitHub Release `SHA256SUMS`.

## Cut a release (GitHub Actions)

1. Ensure `main` is green (unit tests + packaging job).
2. Optionally exercise packaging without publishing: Actions → **Release** → **Run workflow** on **`main`**, enter the version, set **dry_run** to `true` (uploads workflow artifacts only).
3. To publish: same workflow on **`main`**, version `v0.1.0` or `0.1.0` (normalized; leading zeroes rejected), **dry_run** false.
4. The workflow will:
   - reject non-`main` refs and invalid SemVer (including shell metacharacters and leading zeroes);
   - serialize all release runs (`concurrency: rc-pade-release`);
   - fail closed if the tag or release already exists (distinguishing absence from API/network errors);
   - re-run unit, fixture, and release-script checks;
   - build and verify all four archives from that exact commit;
   - atomically reserve `refs/tags/<version>` at that commit (create-only);
   - create a **draft** release with `--verify-tag` and all required assets, confirm tag provenance + asset names, then publish the draft.

Normal PRs and merges to `main` do **not** publish releases. Verification/build jobs use `contents: read`; only the publish job gets `contents: write`.

`0.1.0` and `v0.1.0` normalize to the same tag and cannot publish concurrently because of the repository-wide concurrency group.

## Local builds and packaging

```bash
mise run build
./bin/rc-pade --version

VERSION=v0.1.0 mise run release-artifacts
# artifacts under dist/v0.1.0/

VERSION=v0.0.0 mise run verify-release-artifacts
# builds, checksum-verifies, install-script checks, native packaged CLI exercises
```

Development builds without `VERSION=…` report `dev` plus the current git short commit when linked via `mise run build`.

## Installation and checksum verification

Use the tested installer ([`scripts/install-release.sh`](../scripts/install-release.sh)).
It downloads exact asset basenames, requires exactly one matching `SHA256SUMS`
entry, verifies that digest, and only then extracts and atomically installs:

```bash
VERSION=v0.1.0 ARCH=linux-amd64 ./scripts/install-release.sh
```

Do **not** paste ad-hoc download/`tar`/`mv` sequences into interactive shells:
comments like “only after success” are not fail-closed. Do **not** use
`sha256sum -c SHA256SUMS --ignore-missing` against a renamed archive.

## Pre-release verification

1. `mise run test`
2. `mise run check-demo`
3. `./scripts/test-release-scripts.sh`
4. `VERSION=v0.0.0 mise run verify-release-artifacts` (or workflow **dry_run**)
5. Confirm CI packaging job is green on the commit you intend to release

## Partial publication failure recovery

- Do **not** force-move or retarget an existing tag to a different commit.
- Publish flow: **atomically reserve** `refs/tags/<version>` at the verified commit (create-only), create a **draft** release with `--verify-tag`, confirm the tag still peels to that commit and all assets are present, then undraft.
- If tag reservation succeeds but draft creation fails: the lightweight tag now exists at the intended commit with no release. Either (a) re-run publish after fixing the failure (absence checks must be adjusted/skippable only for that reserved tag at the same commit—prefer deleting the unused tag when it never left a trusted pin, then re-dispatch), or (b) cut the next patch version. Do not move the tag.
- If draft exists but asset verification fails: leave it unpublished; delete the draft (and the reserved tag only if unused/unpinned) after inspection, then re-run.
- If the workflow fails before tag reservation, fix `main` and re-dispatch the same version (still absent on origin).
- If a published release is corrupt: prefer the next patch (e.g. `v0.1.1`) from a fixed commit rather than rewriting history.
- Prefer a **dry_run** after fixes before publishing again.
- Repository-wide concurrency prevents overlapping Actions publish attempts (`cancel-in-progress: false`); create-only tag reservation additionally guards against external tag writers racing the release job.

## Compatibility boundaries

`rc-pade` remains an experimental adapter:

- Runtime Conditions owns demand, validation, and trusted handoff.
- `rc-pade` projects already-accepted Profile demand through operator policy.
- PADE owns capability consumption, authorization, and fulfillment.
- Generated Intent and bindings do not grant authority.
- Policy API `rc-pade.local/v1alpha1` is provisional (pre-1.0).

### Runtime Conditions CLI (`rc-cli`) interoperability

`rc-pade` does **not** depend on `rc-cli` (or any Runtime Conditions implementation) at build or runtime. Interoperability is wire-format only: an external RC validation/trust gate supplies **exact verified Profile bytes** to `rc-pade bind --verified-profile`. Operators may use `rc-cli` or another validator outside this repository; that tool is not packaged, imported, or invoked by `rc-pade`.

Credential-free PADE CLI wire-format evidence lives in Experiment 012 (`mise run 012:compat`). Live broker/cloud proofs are separate experiments and are not part of the release gate.

## Consumer contract (pade-coder and similar)

Downstream installers should:

1. Pin an explicit release tag (e.g. `v0.1.0`).
2. Download `rc-pade-<tag>-<os>-<arch>.tar.gz` and `SHA256SUMS` under those exact names.
3. Verify the single matching archive checksum (fail closed).
4. Extract `rc-pade` and install atomically (temp file + `mv`).
5. Run `rc-pade bind …` (or `generate`) without compiling from source.

Do not rely on `latest` floating tags for automated workspace provisioning.
