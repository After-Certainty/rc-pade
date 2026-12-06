# Releasing rc-pade

Pre-1.0 SemVer. Releases are **manual only** — nothing publishes on merge to `main`.

License: [Apache License 2.0](../LICENSE) (same as [PADE](https://github.com/After-Certainty/pade)).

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

Each archive contains the executable `rc-pade` at its root. Releases also include `SHA256SUMS` and `release-manifest.txt` (version, full source commit, UTC build timestamp, Go toolchain, platforms).

## Cut a release (GitHub Actions)

1. Ensure `main` is green (unit tests + packaging job).
2. Optionally exercise packaging without publishing: Actions → **Release** → **Run workflow** on **`main`**, enter the version, set **dry_run** to `true`.
3. To publish: Actions → **Release** → **Run workflow** on **`main`**, enter `v0.1.0` or `0.1.0` (normalized to a `v`-prefixed tag), leave **dry_run** false.
4. The workflow will:
   - reject non-`main` refs and invalid SemVer;
   - fail if the tag or GitHub Release already exists;
   - re-run unit and fixture projection checks;
   - build and verify all four archives from that exact commit;
   - create a GitHub Release tagged at that commit with archives, checksums, manifest, and generated notes.

Normal PRs and merges to `main` do **not** publish releases.

## Local builds and packaging

```bash
mise run build
./bin/rc-pade --version

VERSION=v0.1.0 mise run release-artifacts
# artifacts under dist/v0.1.0/

VERSION=v0.0.0 mise run verify-release-artifacts
# builds, checksum-verifies, and exercises the native packaged binary
```

Development builds without `VERSION=…` report `dev` plus the current git short commit when linked via `mise run build`.

## Checksum verification

Linux:

```bash
sha256sum -c SHA256SUMS --ignore-missing
```

macOS:

```bash
shasum -a 256 -c SHA256SUMS
```

Download both the platform archive and `SHA256SUMS` from the same GitHub Release, then verify before extracting.

## Pre-release verification

Before the first publish (or any subsequent cut):

1. `mise run test`
2. `mise run check-demo`
3. `VERSION=v0.0.0 mise run verify-release-artifacts` (or workflow **dry_run**)
4. Confirm CI packaging job is green on the commit you intend to release

## Partial publication failure recovery

- Do **not** force-move or retarget an existing tag to a different commit.
- If the workflow fails before the release is created, fix `main` and re-dispatch the same version (still absent on origin).
- If a release is created incomplete or corrupt: delete that GitHub Release **and** its tag only when maintainers agree the tag never left a trusted consumer pin; otherwise cut the next patch (e.g. `v0.1.1`) from a fixed commit.
- Prefer a **dry_run** after fixes before publishing again.
- Concurrent publishes of the same version are serialized (`cancel-in-progress: false`).

## Compatibility boundaries

`rc-pade` remains an experimental adapter:

- Runtime Conditions owns demand, validation, and trusted handoff.
- `rc-pade` projects already-accepted Profile demand through operator policy.
- PADE owns capability consumption, authorization, and fulfillment.
- Generated Intent and bindings do not grant authority.
- Policy API `rc-pade.local/v1alpha1` is provisional (pre-1.0).

Credential-free PADE CLI wire-format evidence lives in Experiment 012 (`mise run 012:compat`). Live broker/cloud proofs are separate experiments and are not part of the release gate.

## Consumer contract (pade-coder and similar)

Downstream installers should:

1. Pin an explicit release tag (e.g. `v0.1.0`).
2. Download `rc-pade-<tag>-<os>-<arch>.tar.gz` and `SHA256SUMS`.
3. Verify the archive checksum.
4. Extract `rc-pade` and install atomically (write temp + `mv` / `install`).
5. Run `rc-pade bind …` (or `generate`) without compiling from source.

Do not rely on `latest` floating tags for automated workspace provisioning.
