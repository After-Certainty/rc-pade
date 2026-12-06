#!/usr/bin/env bash
# Non-publishing verification of release packaging and packaged CLI behavior.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION="${VERSION:-v0.0.0}"
COMMIT_FULL="${COMMIT_FULL:-$(git rev-parse HEAD 2>/dev/null || echo unknown)}"
COMMIT="${COMMIT:-$(git rev-parse --short HEAD 2>/dev/null || echo unknown)}"
BUILD_TIME="${BUILD_TIME:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}"
GO="$(command -v go)"
: "${GO:?go not found on PATH}"
export VERSION COMMIT COMMIT_FULL BUILD_TIME GO

case "$VERSION" in
  v[0-9]*.[0-9]*.[0-9]*) ;;
  *)
    echo "error: VERSION must look like v0.1.0 (got: $VERSION)" >&2
    exit 1
    ;;
esac
if ! [[ "$VERSION" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "error: VERSION must be strict SemVer vMAJOR.MINOR.PATCH (got: $VERSION)" >&2
  exit 1
fi

chmod +x scripts/release-build.sh scripts/build.sh
./scripts/release-build.sh

DIST="$ROOT/dist/${VERSION}"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/rc-pade-verify.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

echo "=== validating archives and checksums ==="
archives=(
  "rc-pade-${VERSION}-linux-amd64.tar.gz"
  "rc-pade-${VERSION}-linux-arm64.tar.gz"
  "rc-pade-${VERSION}-darwin-amd64.tar.gz"
  "rc-pade-${VERSION}-darwin-arm64.tar.gz"
)
for archive in "${archives[@]}"; do
  test -f "$DIST/$archive" || {
    echo "missing archive: $archive" >&2
    exit 1
  }
done
test -f "$DIST/SHA256SUMS"
test -f "$DIST/release-manifest.txt"

(
  cd "$DIST"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -c SHA256SUMS
  else
    shasum -a 256 -c SHA256SUMS
  fi
)

for archive in "${archives[@]}"; do
  stage="$WORK/extract-${archive%.tar.gz}"
  mkdir -p "$stage"
  tar -tzf "$DIST/$archive" | grep -qx 'rc-pade' || {
    echo "archive root must contain rc-pade: $archive" >&2
    exit 1
  }
  # Exactly one member at archive root.
  count="$(tar -tzf "$DIST/$archive" | wc -l | tr -d ' ')"
  if [[ "$count" != "1" ]]; then
    echo "archive must contain exactly one member (rc-pade): $archive has $count" >&2
    exit 1
  fi
  tar -xzf "$DIST/$archive" -C "$stage"
  test -f "$stage/rc-pade"
  test -x "$stage/rc-pade"
done

echo "=== validating release-manifest.txt ==="
grep -qx "version ${VERSION}" "$DIST/release-manifest.txt"
grep -q '^commit ' "$DIST/release-manifest.txt"
grep -q '^build_time ' "$DIST/release-manifest.txt"
grep -q '^go ' "$DIST/release-manifest.txt"
grep -q 'platforms linux/amd64 linux/arm64 darwin/amd64 darwin/arm64' "$DIST/release-manifest.txt"
manifest_commit="$(awk '/^commit /{print $2; exit}' "$DIST/release-manifest.txt")"
if [[ "$manifest_commit" != "$COMMIT_FULL" && "$COMMIT_FULL" != "unknown" ]]; then
  echo "manifest commit $manifest_commit != expected $COMMIT_FULL" >&2
  exit 1
fi

echo "=== rejecting invalid VERSION ==="
if VERSION=v0.1.0-beta GO="$GO" COMMIT="$COMMIT" COMMIT_FULL="$COMMIT_FULL" BUILD_TIME="$BUILD_TIME" \
  ./scripts/release-build.sh >/dev/null 2>"$WORK/invalid-version.err"; then
  echo "expected invalid VERSION to fail" >&2
  exit 1
fi
grep -qi 'SemVer\|VERSION' "$WORK/invalid-version.err"

# Native packaged binary exercises (host OS/arch only).
uname_s="$(uname -s)"
uname_m="$(uname -m)"
native_archive=""
case "${uname_s}-${uname_m}" in
  Linux-x86_64) native_archive="rc-pade-${VERSION}-linux-amd64.tar.gz" ;;
  Linux-aarch64|Linux-arm64) native_archive="rc-pade-${VERSION}-linux-arm64.tar.gz" ;;
  Darwin-x86_64) native_archive="rc-pade-${VERSION}-darwin-amd64.tar.gz" ;;
  Darwin-arm64) native_archive="rc-pade-${VERSION}-darwin-arm64.tar.gz" ;;
  *)
    echo "skipping packaged CLI execution on unsupported host: ${uname_s}-${uname_m}"
    echo "ok: verify-release-artifacts (structure/checksums only)"
    exit 0
    ;;
esac

NATIVE="$WORK/native"
mkdir -p "$NATIVE"
tar -xzf "$DIST/$native_archive" -C "$NATIVE"
BIN="$NATIVE/rc-pade"
chmod +x "$BIN"

echo "=== packaged --version ==="
version_out="$("$BIN" --version)"
echo "$version_out"
[[ "$version_out" == *"$VERSION"* ]] || {
  echo "version output missing $VERSION: $version_out" >&2
  exit 1
}
[[ "$version_out" == *"$COMMIT"* ]] || {
  echo "version output missing commit $COMMIT: $version_out" >&2
  exit 1
}

echo "=== packaged generate fixture ==="
"$BIN" generate \
  --profile "$ROOT/examples/s3-put-object/runtime-conditions.yaml" \
  --policy "$ROOT/examples/s3-put-object/policy.yaml" \
  | diff -u "$ROOT/examples/s3-put-object/expected-pade.yaml" -

echo "=== packaged bind success + fail-closed ==="
PROFILE="$ROOT/examples/s3-put-object/runtime-conditions.yaml"
POLICY="$ROOT/examples/s3-put-object/policy.yaml"
BROKER="$WORK/broker.json"
printf '%s\n' '{"provider":"broker","broker":{"endpoint":"https://broker.example.test","audience":"example-audience","identity":"gce"}}' >"$BROKER"

OUT_OK="$WORK/bindings-ok.yaml"
"$BIN" bind \
  --verified-profile "$PROFILE" \
  --policy "$POLICY" \
  --broker-binding "$BROKER" \
  --allow-capabilities aws.s3.bucket.write \
  --output "$OUT_OK"
grep -q 'aws.s3.bucket.write' "$OUT_OK"

# Stale capability replacement: pre-seed output, then successful bind must replace.
OUT_REPLACE="$WORK/bindings-replace.yaml"
printf '%s\n' 'version: "0.1"' 'capabilities:' '  stale.capability:' '    provider: broker' >"$OUT_REPLACE"
"$BIN" bind \
  --verified-profile "$PROFILE" \
  --policy "$POLICY" \
  --broker-binding "$BROKER" \
  --allow-capabilities aws.s3.bucket.write \
  --output "$OUT_REPLACE"
grep -q 'aws.s3.bucket.write' "$OUT_REPLACE"
if grep -q 'stale.capability' "$OUT_REPLACE"; then
  echo "stale capability was not replaced" >&2
  exit 1
fi

# Unsupported demand (empty rules policy) must fail closed with empty capabilities.
EMPTY_POLICY="$WORK/empty-policy.yaml"
printf '%s\n' 'apiVersion: rc-pade.local/v1alpha1' 'kind: ProjectionPolicy' 'rules: []' >"$EMPTY_POLICY"
OUT_UNSUPPORTED="$WORK/bindings-unsupported.yaml"
printf '%s\n' 'version: "0.1"' 'capabilities:' '  prior.cap:' '    provider: broker' >"$OUT_UNSUPPORTED"
if "$BIN" bind \
  --verified-profile "$PROFILE" \
  --policy "$EMPTY_POLICY" \
  --broker-binding "$BROKER" \
  --allow-capabilities aws.s3.bucket.write \
  --output "$OUT_UNSUPPORTED"; then
  echo "expected unsupported demand bind to fail" >&2
  exit 1
fi
grep -q 'capabilities: {}' "$OUT_UNSUPPORTED"

# Invalid operator policy (unknown field) must fail closed.
BAD_POLICY="$WORK/bad-policy.yaml"
printf '%s\n' 'apiVersion: rc-pade.local/v1alpha1' 'kind: ProjectionPolicy' 'rules:' '  - match: {kind: aws.s3, interfaceType: bucket}' '    covert: [interface.operations]' >"$BAD_POLICY"
OUT_BAD="$WORK/bindings-bad-policy.yaml"
if "$BIN" bind \
  --verified-profile "$PROFILE" \
  --policy "$BAD_POLICY" \
  --broker-binding "$BROKER" \
  --allow-capabilities aws.s3.bucket.write \
  --output "$OUT_BAD"; then
  echo "expected invalid policy bind to fail" >&2
  exit 1
fi
grep -q 'capabilities: {}' "$OUT_BAD"

# Denied capability (allowlist mismatch) must fail closed.
OUT_DENIED="$WORK/bindings-denied.yaml"
if "$BIN" bind \
  --verified-profile "$PROFILE" \
  --policy "$POLICY" \
  --broker-binding "$BROKER" \
  --allow-capabilities github.repo.read \
  --output "$OUT_DENIED"; then
  echo "expected denied capability bind to fail" >&2
  exit 1
fi
grep -q 'capabilities: {}' "$OUT_DENIED"

echo "ok: verify-release-artifacts"
