#!/usr/bin/env bash
# Download one pinned rc-pade release archive, verify its SHA-256, and install atomically.
set -euo pipefail

VERSION="${VERSION:?VERSION is required (e.g. v0.1.0)}"
ARCH="${ARCH:?ARCH is required (e.g. linux-amd64)}"
DEST_DIR="${DEST_DIR:-${HOME}/.local/bin}"
DEST_NAME="${DEST_NAME:-rc-pade}"
BASE="${BASE-}"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib/version.sh
source "$ROOT/scripts/lib/version.sh"

VERSION="$(normalize_and_validate_version "$VERSION")"
if [[ -z "$BASE" ]]; then
  BASE="https://github.com/After-Certainty/rc-pade/releases/download/${VERSION}"
fi

case "$ARCH" in
  linux-amd64|linux-arm64|darwin-amd64|darwin-arm64) ;;
  *)
    echo "error: unsupported ARCH=${ARCH}" >&2
    exit 1
    ;;
esac

ARCHIVE="rc-pade-${VERSION}-${ARCH}.tar.gz"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/rc-pade-install.XXXXXX")"
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT

download() {
  local url_or_path="$1" out="$2"
  if [[ "$url_or_path" == file://* ]]; then
    cp "${url_or_path#file://}" "$out"
  elif [[ -f "$url_or_path" ]]; then
    cp "$url_or_path" "$out"
  else
    curl --fail --location --retry 3 --silent --show-error "$url_or_path" -o "$out"
  fi
}

echo "Downloading ${ARCHIVE} and SHA256SUMS from ${BASE}"
download "${BASE}/${ARCHIVE}" "${WORK}/${ARCHIVE}"
download "${BASE}/SHA256SUMS" "${WORK}/SHA256SUMS"

# Select exactly one digest entry for this archive basename.
: >"${WORK}/SHA256SUMS.one"
match_count=0
while IFS= read -r line || [[ -n "$line" ]]; do
  [[ -z "$line" ]] && continue
  # GNU coreutils format: "<hex>  <filename>" (two spaces).
  digest="${line%%  *}"
  name="${line#*  }"
  if [[ "$digest" == "$line" || -z "$name" ]]; then
    continue
  fi
  if [[ "$name" != "$ARCHIVE" ]]; then
    continue
  fi
  if ! [[ "$digest" =~ ^[0-9a-fA-F]{64}$ ]]; then
    echo "error: malformed digest for ${ARCHIVE}" >&2
    exit 1
  fi
  match_count=$((match_count + 1))
  printf '%s  %s\n' "$digest" "$name" >>"${WORK}/SHA256SUMS.one"
done <"${WORK}/SHA256SUMS"

if [[ "$match_count" -eq 0 ]]; then
  echo "error: no SHA256SUMS entry for ${ARCHIVE}" >&2
  exit 1
fi
if [[ "$match_count" -ne 1 ]]; then
  echo "error: duplicate SHA256SUMS entries for ${ARCHIVE}" >&2
  exit 1
fi

(
  cd "$WORK"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -c SHA256SUMS.one
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 -c SHA256SUMS.one
  else
    echo "error: neither sha256sum nor shasum found" >&2
    exit 1
  fi
)

# Only extract after successful verification.
tar -xzf "${WORK}/${ARCHIVE}" -C "$WORK"
test -f "${WORK}/rc-pade"
test -x "${WORK}/rc-pade"

mkdir -p "$DEST_DIR"
TMP_BIN="${DEST_DIR}/.${DEST_NAME}.tmp.$$"
FINAL_BIN="${DEST_DIR}/${DEST_NAME}"
cp "${WORK}/rc-pade" "$TMP_BIN"
chmod 0755 "$TMP_BIN"
mv -f "$TMP_BIN" "$FINAL_BIN"

echo "installed ${FINAL_BIN}"
"$FINAL_BIN" --version
