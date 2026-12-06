#!/usr/bin/env bash
# Build release artifacts: rc-pade for linux/amd64, linux/arm64,
# darwin/amd64, and darwin/arm64. Writes dist/<version>/ archives,
# SHA256SUMS, and release-manifest.txt.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# shellcheck source=lib/version.sh
source "$ROOT/scripts/lib/version.sh"

VERSION="$(normalize_and_validate_version "${VERSION:?VERSION is required (e.g. v0.1.0)}")"
COMMIT_FULL="${COMMIT_FULL:-$(git rev-parse HEAD 2>/dev/null || echo unknown)}"
COMMIT="${COMMIT:-$(git rev-parse --short HEAD 2>/dev/null || echo unknown)}"
BUILD_TIME="${BUILD_TIME:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}"
GO="${GO:-go}"
DIST="$ROOT/dist/${VERSION}"

# Pin toolchain resolution for release packaging.
export GOTOOLCHAIN="${GOTOOLCHAIN:-local}"
export CGO_ENABLED=0

LDFLAGS="-s -w \
  -X github.com/After-Certainty/rc-pade/internal/version.Version=${VERSION} \
  -X github.com/After-Certainty/rc-pade/internal/version.Commit=${COMMIT} \
  -X github.com/After-Certainty/rc-pade/internal/version.BuildTime=${BUILD_TIME}"

rm -rf "$DIST"
mkdir -p "$DIST"

PLATFORMS=(
  "linux amd64"
  "linux arm64"
  "darwin amd64"
  "darwin arm64"
)

# Create a deterministic gzip tarball when the host tar supports GNU options.
# Official release digests are produced on Linux (ubuntu-latest) CI.
pack_archive() {
  local stagedir="$1" archive="$2"
  local bin="$stagedir/rc-pade"
  chmod 0755 "$bin"

  # Normalize mtime to BUILD_TIME for archive metadata stability.
  if date -u -d "$BUILD_TIME" +%Y%m%d%H%M.%S >/dev/null 2>&1; then
    touch -d "$BUILD_TIME" "$bin"
  elif date -u -j -f "%Y-%m-%dT%H:%M:%SZ" "$BUILD_TIME" +%Y%m%d%H%M.%S >/dev/null 2>&1; then
    local stamp
    stamp="$(date -u -j -f "%Y-%m-%dT%H:%M:%SZ" "$BUILD_TIME" +%Y%m%d%H%M.%S)"
    touch -t "$stamp" "$bin"
  fi

  (
    cd "$stagedir"
    export COPYFILE_DISABLE=1
    if tar --version 2>/dev/null | grep -q 'GNU tar'; then
      tar --sort=name --owner=0 --group=0 --numeric-owner \
        --mtime="$BUILD_TIME" -cf - rc-pade | gzip -n >"$archive"
    else
      # BSD tar: mtime normalized above; ownership may still vary by host.
      tar -cf - rc-pade | gzip -n >"$archive"
    fi
  )
}

build_one() {
  local goos="$1" goarch="$2"
  local out="$DIST/${goos}-${goarch}"
  local archive="$DIST/rc-pade-${VERSION}-${goos}-${goarch}.tar.gz"
  mkdir -p "$out"
  echo "=== building ${goos}/${goarch} ==="
  GOOS="$goos" GOARCH="$goarch" CGO_ENABLED=0 GOTOOLCHAIN="$GOTOOLCHAIN" \
    "$GO" build -trimpath -mod=readonly -ldflags "$LDFLAGS" -o "$out/rc-pade" ./cmd/rc-pade
  pack_archive "$out" "$archive"
}

for platform in "${PLATFORMS[@]}"; do
  # shellcheck disable=SC2086
  build_one $platform
done

write_checksums() {
  (
    cd "$DIST"
    # Stable checksum file order.
    if command -v sha256sum >/dev/null 2>&1; then
      sha256sum \
        "rc-pade-${VERSION}-linux-amd64.tar.gz" \
        "rc-pade-${VERSION}-linux-arm64.tar.gz" \
        "rc-pade-${VERSION}-darwin-amd64.tar.gz" \
        "rc-pade-${VERSION}-darwin-arm64.tar.gz" >SHA256SUMS
    elif command -v shasum >/dev/null 2>&1; then
      shasum -a 256 \
        "rc-pade-${VERSION}-linux-amd64.tar.gz" \
        "rc-pade-${VERSION}-linux-arm64.tar.gz" \
        "rc-pade-${VERSION}-darwin-amd64.tar.gz" \
        "rc-pade-${VERSION}-darwin-arm64.tar.gz" >SHA256SUMS
    else
      echo "error: neither sha256sum nor shasum found" >&2
      exit 1
    fi
  )
}

write_checksums

GO_VERSION="$("$GO" version)"
{
  echo "version ${VERSION}"
  echo "commit ${COMMIT_FULL}"
  echo "build_time ${BUILD_TIME}"
  echo "go ${GO_VERSION}"
  echo "gototoolchain ${GOTOOLCHAIN}"
  echo "platforms linux/amd64 linux/arm64 darwin/amd64 darwin/arm64"
} >"$DIST/release-manifest.txt"

# Remove staging dirs; keep archives + checksums + manifest.
rm -rf "$DIST"/linux-* "$DIST"/darwin-*

echo "ok: release artifacts in $DIST"
ls -la "$DIST"
