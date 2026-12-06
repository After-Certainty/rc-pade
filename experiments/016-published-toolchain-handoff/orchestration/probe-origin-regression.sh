#!/usr/bin/env bash
# Credential-free regression: disallowed GITHUB_API_URL must fail closed before
# any Material is sent. Uses dummy token only; never contacts a network peer.
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
PROBE="$ROOT/probe-repo-read.sh"
export GITHUB_TOKEN="dummy-material-not-a-real-secret"
export GITHUB_REPOSITORY="After-Certainty/after-certainty"

fail_case() {
  local name="$1"
  local url="$2"
  set +e
  out="$(GITHUB_API_URL="$url" "$PROBE" 2>&1)"
  rc=$?
  set -e
  echo "case=$name rc=$rc"
  printf '%s\n' "$out"
  test "$rc" -ne 0
  printf '%s\n' "$out" | grep -q 'disallowed API origin\|API origin must be https'
  printf '%s\n' "$out" | grep -q 'credential_sent=false'
  echo "PASS $name"
}

fail_case http_origin "http://127.0.0.1:9"
fail_case other_https_origin "https://evil.example"
fail_case trailing_host "https://api.github.com.evil.example"

echo "probe_origin_regression_ok"
