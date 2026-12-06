#!/usr/bin/env bash
# Offline tests for SemVer helpers (no network, no Go build required).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib/version.sh
source "$ROOT/scripts/lib/version.sh"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/rc-pade-script-test.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

echo "=== SemVer normalization / rejection ==="
got="$(normalize_and_validate_version '0.1.0')"
[[ "$got" == "v0.1.0" ]] || { echo "normalize 0.1.0 failed: $got" >&2; exit 1; }
got="$(normalize_and_validate_version 'v0.1.0')"
[[ "$got" == "v0.1.0" ]] || { echo "normalize v0.1.0 failed: $got" >&2; exit 1; }
# Equivalent inputs normalize identically.
[[ "$(normalize_and_validate_version '0.1.0')" == "$(normalize_and_validate_version 'v0.1.0')" ]]

reject() {
  local input="$1"
  if normalize_and_validate_version "$input" >/dev/null 2>"$WORK/semver.err"; then
    echo "expected rejection for: $input" >&2
    exit 1
  fi
  grep -Eqi 'SemVer|invalid|empty|character' "$WORK/semver.err"
}

reject ''
reject 'v0.1.0-beta'
reject 'v01.0.0'
reject 'v0.01.0'
reject 'v0.1.00'
reject 'v0.1'
reject 'v0.1.0.1'
reject 'v0.1.0;rm -rf /'
reject 'v0.1.0$(reboot)'
reject 'v0.1.0`id`'
reject $'v0.1.0\n'
reject 'latest'

echo "ok: test-release-scripts"
