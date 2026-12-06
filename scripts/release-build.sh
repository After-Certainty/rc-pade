#!/usr/bin/env bash
# Build release artifacts: rc-pade for linux/amd64, linux/arm64,
# darwin/amd64, and darwin/arm64. Writes dist/<version>/ archives,
# SHA256SUMS, and release-manifest.txt.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION="${VERSION:?VERSION is required (e.g. v0.1.0)}"
COMMIT_FULL="${COMMIT_FULL:-$(git rev-parse HEAD 2>/dev/null || echo unknown)}"
COMMIT="${COMMIT:-$(git rev-parse --short HEAD 2>/dev/null || echo unknown)}"
BUILD_TIME="${BUILD_TIME:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}"
GO="${GO:-go}"
DIST="$ROOT/dist/${VERSION}"

case "$VERSION" in
  v[0-9]*.[0-9]*.[0-9]*) ;;
  *)
    echo "error: VERSION must look like v0.1.0 (got: $VERSION)" >&2
    exit 1
    ;;
esac

# Reject non-strict SemVer (e.g. v1.2.3-beta, v01.0.0 extras beyond X.Y.Z).
if ! [[ "$VERSION" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "error: VERSION must be strict SemVer vMAJOR.MINOR.PATCH (got: $VERSION)" >&2
  exit 1
fi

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

build_one() {
  local goos="$1" goarch="$2"
  local out="$DIST/${goos}-${goarch}"
  mkdir -p "$out"
  echo "=== building ${goos}/${goarch} ==="
  GOOS="$goos" GOARCH="$goarch" CGO_ENABLED=0 \
    "$GO" build -trimpath -ldflags "$LDFLAGS" -o "$out/rc-pade" ./cmd/rc-pade
  chmod 0755 "$out/rc-pade"
  tar -C "$out" -czf "$DIST/rc-pade-${VERSION}-${goos}-${goarch}.tar.gz" rc-pade
}

for platform in "${PLATFORMS[@]}"; do
  # shellcheck disable=SC2086
  build_one $platform
done

write_checksums() {
  (
    cd "$DIST"
    if command -v sha256sum >/dev/null 2>&1; then
      sha256sum rc-pade-"${VERSION}"-*.tar.gz > SHA256SUMS
    elif command -v shasum >/dev/null 2>&1; then
      shasum -a 256 rc-pade-"${VERSION}"-*.tar.gz > SHA256SUMS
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
  echo "platforms linux/amd64 linux/arm64 darwin/amd64 darwin/arm64"
} >"$DIST/release-manifest.txt"

# Remove staging dirs; keep archives + checksums + manifest.
rm -rf "$DIST"/linux-* "$DIST"/darwin-*

echo "ok: release artifacts in $DIST"
ls -la "$DIST"
