#!/usr/bin/env bash
# Non-publishing verification of release packaging and packaged CLI behavior.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# shellcheck source=lib/version.sh
source "$ROOT/scripts/lib/version.sh"

VERSION="$(normalize_and_validate_version "${VERSION:-v0.0.0}")"
COMMIT_FULL="${COMMIT_FULL:-$(git rev-parse HEAD 2>/dev/null || echo unknown)}"
COMMIT="${COMMIT:-$(git rev-parse --short HEAD 2>/dev/null || echo unknown)}"
BUILD_TIME="${BUILD_TIME:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}"
GO="$(command -v go)"
: "${GO:?go not found on PATH}"
export VERSION COMMIT COMMIT_FULL BUILD_TIME GO
export GOTOOLCHAIN="${GOTOOLCHAIN:-local}"

chmod +x scripts/release-build.sh scripts/build.sh scripts/install-release.sh scripts/test-release-scripts.sh

echo "=== release script unit checks ==="
./scripts/test-release-scripts.sh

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
grep -q '^gototoolchain ' "$DIST/release-manifest.txt"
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
grep -Eqi 'SemVer|version' "$WORK/invalid-version.err"

if VERSION=v01.0.0 GO="$GO" COMMIT="$COMMIT" COMMIT_FULL="$COMMIT_FULL" BUILD_TIME="$BUILD_TIME" \
  ./scripts/release-build.sh >/dev/null 2>"$WORK/leading-zero.err"; then
  echo "expected leading-zero VERSION to fail" >&2
  exit 1
fi
grep -Eqi 'SemVer|leading|version' "$WORK/leading-zero.err"

if VERSION='v0.1.0;rm -rf /' GO="$GO" COMMIT="$COMMIT" COMMIT_FULL="$COMMIT_FULL" BUILD_TIME="$BUILD_TIME" \
  ./scripts/release-build.sh >/dev/null 2>"$WORK/meta.err"; then
  echo "expected shell-metacharacter VERSION to fail" >&2
  exit 1
fi
grep -Eqi 'invalid|SemVer|character|version' "$WORK/meta.err"

# Native packaged binary exercises (host OS/arch only).
uname_s="$(uname -s)"
uname_m="$(uname -m)"
native_archive=""
ARCH=""
case "${uname_s}-${uname_m}" in
  Linux-x86_64) native_archive="rc-pade-${VERSION}-linux-amd64.tar.gz"; ARCH=linux-amd64 ;;
  Linux-aarch64|Linux-arm64) native_archive="rc-pade-${VERSION}-linux-arm64.tar.gz"; ARCH=linux-arm64 ;;
  Darwin-x86_64) native_archive="rc-pade-${VERSION}-darwin-amd64.tar.gz"; ARCH=darwin-amd64 ;;
  Darwin-arm64) native_archive="rc-pade-${VERSION}-darwin-arm64.tar.gz"; ARCH=darwin-arm64 ;;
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

echo "=== install-release success + corrupted checksum failure ==="
FIXTURE="$WORK/install-fixture"
mkdir -p "$FIXTURE"
cp "$DIST/$native_archive" "$DIST/SHA256SUMS" "$FIXTURE/"
INSTALL_DEST="$WORK/install-bin"
BASE="file://${FIXTURE}" VERSION="$VERSION" ARCH="$ARCH" DEST_DIR="$INSTALL_DEST" \
  ./scripts/install-release.sh
test -x "$INSTALL_DEST/rc-pade"
"$INSTALL_DEST/rc-pade" --version | grep -q "$VERSION"

# Corrupt the matching digest; install must fail before writing the destination.
python3 - "$FIXTURE/SHA256SUMS" "$native_archive" <<'PY'
import pathlib, sys
path = pathlib.Path(sys.argv[1])
archive = sys.argv[2]
out = []
for line in path.read_text().splitlines():
    if not line.strip():
        continue
    digest, name = line.split("  ", 1)
    if name == archive:
        digest = ("0" if digest[0] != "0" else "1") + digest[1:]
    out.append(f"{digest}  {name}")
path.write_text("\n".join(out) + "\n")
PY
BAD_DEST="$WORK/install-bin-bad"
mkdir -p "$BAD_DEST"
if BASE="file://${FIXTURE}" VERSION="$VERSION" ARCH="$ARCH" DEST_DIR="$BAD_DEST" \
  ./scripts/install-release.sh >"$WORK/install-bad.out" 2>"$WORK/install-bad.err"; then
  echo "expected corrupted checksum install to fail" >&2
  exit 1
fi
test ! -e "$BAD_DEST/rc-pade"

echo "=== same-host archive reproducibility ==="
FIRST_DIGEST=""
SECOND_DIGEST=""
if command -v sha256sum >/dev/null 2>&1; then
  FIRST_DIGEST="$(sha256sum "$DIST/$native_archive" | awk '{print $1}')"
else
  FIRST_DIGEST="$(shasum -a 256 "$DIST/$native_archive" | awk '{print $1}')"
fi
# Rebuild with identical metadata.
VERSION="$VERSION" COMMIT="$COMMIT" COMMIT_FULL="$COMMIT_FULL" BUILD_TIME="$BUILD_TIME" \
  GO="$GO" GOTOOLCHAIN=local ./scripts/release-build.sh
if command -v sha256sum >/dev/null 2>&1; then
  SECOND_DIGEST="$(sha256sum "$DIST/$native_archive" | awk '{print $1}')"
else
  SECOND_DIGEST="$(shasum -a 256 "$DIST/$native_archive" | awk '{print $1}')"
fi
if [[ "$FIRST_DIGEST" != "$SECOND_DIGEST" ]]; then
  echo "error: archive digests differ across identical rebuilds on this host" >&2
  echo "  first=$FIRST_DIGEST" >&2
  echo "  second=$SECOND_DIGEST" >&2
  echo "Official release digests are produced on Linux CI with GNU tar." >&2
  exit 1
fi

echo "ok: verify-release-artifacts"
