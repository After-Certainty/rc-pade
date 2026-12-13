# Experiment 017 — PADE v0.4.3 release compatibility

**Question:** Can the **released PADE v0.4.3 CLI** still consume the
`DevelopmentSession` manifests produced by `rc-pade`, without changing
historical Runtime Conditions inputs or original experiment evidence?

This experiment is new, dated compatibility evidence. It does **not** rewrite
Experiment 012 (PADE v0.4.1 offline compatibility) or Experiment 016
(published-toolchain live PADE v0.4.1 authorize/deny).

## Provenance

- Release: [PADE v0.4.3](https://github.com/After-Certainty/pade/releases/tag/v0.4.3)
- Source commit: `da6ffc919ee8b4fa7ae324dc6755bb742764433f`
- Release archives: hard-pinned SHA-256 values in `run.sh` and `provenance.yaml`
- Toolchain: Go 1.26.10 from root `mise.toml` / GitHub Actions
- Inputs: original S3 fixture and pinned Experiment 002 real RC profile; unchanged policy and expected manifests
- Offline broker: **not contacted**; no cloud credentials or binding used

## Run

From repository root:

```bash
mise run 017:compat
# or
bash experiments/017-pade-v043-compatibility/run.sh
```

Requires Go, Python 3, curl, tar, and SHA-256 utilities. Linux amd64, Linux arm64 and macOS arm64 supported. Set `RC_PADE_017_WORK` to select an output directory; by default output is saved under gitignored `experiments/017-pade-v043-compatibility/generated/`.

## Assertions

For **both** profiles:

1. Download the v0.4.3 binary and verify a separately hard-pinned SHA-256.
2. Check the official CLI's version and source commit.
3. Generate the new `DevelopmentSession` with the current projector.
4. Diff against the original expected YAML **byte-for-byte**.
5. Invoke `pade validate` and `pade --json plan` with user bindings disabled.
6. Assert exactly one `aws.s3.bucket.write` capability, `access: write`, `required: true`, `bound: false`, `status: unbound`.

The CI workflow uploads non-secret manifests, validation output, JSON plans and local run provenance.

## Offline result (2026-12-12)

On `gcp-dev`, with Go 1.26.10:

- checksum-verified `pade-v0.4.3-linux-amd64.tar.gz`
- `pade version v0.4.3 (da6ffc9, built 2026-12-12T22:27:59Z)`
- both S3 projections matched the historical expected YAML
- `validate` and `plan` passed with bindings disabled

This is an **offline CLI wire-format compatibility** result.

## Live GCE broker smoke (2026-12-12)

A separate dated live check used the same released Consumer against the
currently deployed broker. It does **not** replace Experiment 016's v0.4.1
published-toolchain result.

Sanitized observations:

- `pade identity --detect` selected GCE and minted no credentials
- explicit `--provider gce` inspected allowlisted claims only; the JWT was not printed and the numeric Google subject was not recorded
- bindings kept explicit `identity: gce`
- `github.repo.read` authorized; the GitHub probe child ran
- `github.repo.write` was denied with `resolve failed: broker resolve denied (http 403)`; the write child did not run

Replay:

```bash
PADE_BINDINGS="$HOME/.config/pade/coder-bindings.yaml" \
  bash experiments/017-pade-v043-compatibility/run-live.sh
```

See [`live-2026-12-12.yaml`](live-2026-12-12.yaml). GitHub Actions has no GCE
workload identity, so CI of `run.sh` is not live broker evidence.

## Limits and historical integrity

This experiment does not prove Cursor Cloud identity, live S3 fulfillment, or
a change to broker policy. Experiments 004, 005C, 007, 012, and 016 retain the
PADE versions they originally tested.
