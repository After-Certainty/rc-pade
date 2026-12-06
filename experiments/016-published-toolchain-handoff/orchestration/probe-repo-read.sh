#!/usr/bin/env bash
# Credential-safe github.repo.read probe for Experiment 016 live Consumer runs.
# Uses only the process-scoped GITHUB_TOKEN injected by `pade exec`. Never calls
# `gh` and never prints the token. Ambient ~/.config/gh/hosts.yml is irrelevant.
#
# Safety constraints (PR #34 re-review):
# - Fixed HTTPS origin https://api.github.com (operator allowlist = that origin only)
# - curl -q disables ambient curl rc/config
# - Bearer token is written to a 0600 header file and passed as -H @file (not argv)
# - Redirects disabled; HTTPS-only proto
set -euo pipefail

ALLOWED_API_ORIGIN="https://api.github.com"

if [[ -z "${GITHUB_TOKEN:-}" ]]; then
  echo "error: GITHUB_TOKEN is not set (expected pade-injected Material only)" >&2
  exit 1
fi

# Refuse ambient gh auth fallback.
unset GH_TOKEN || true

REPO="${GITHUB_REPOSITORY:-After-Certainty/after-certainty}"
if [[ "$REPO" != */* || "$REPO" == *".."* || "$REPO" == *" "* ]]; then
  echo "error: GITHUB_REPOSITORY must be owner/name" >&2
  exit 1
fi

# Operator-controlled allowlist: only the intended HTTPS GitHub API origin.
# A caller/workload cannot redirect Material to another host via GITHUB_API_URL.
API_ORIGIN="${GITHUB_API_URL:-$ALLOWED_API_ORIGIN}"
API_ORIGIN="${API_ORIGIN%/}"
if [[ "$API_ORIGIN" != "$ALLOWED_API_ORIGIN" ]]; then
  echo "error: disallowed API origin ${API_ORIGIN@Q}; only ${ALLOWED_API_ORIGIN@Q} is permitted" >&2
  echo "credential_sent=false" >&2
  exit 1
fi
if [[ "$API_ORIGIN" != https://* ]]; then
  echo "error: API origin must be https" >&2
  echo "credential_sent=false" >&2
  exit 1
fi

URL="${API_ORIGIN}/repos/${REPO}"
tmp="$(mktemp)"
hdr="$(mktemp)"
trap 'rm -f "$tmp" "$hdr"' EXIT
chmod 0600 "$tmp" "$hdr"
# Keep the token out of curl argv: header file only.
printf 'Authorization: Bearer %s\n' "$GITHUB_TOKEN" >"$hdr"
# Drop token from this shell environment before spawning curl.
unset GITHUB_TOKEN

http_code="$(
  curl -q \
    --proto '=https' \
    --proto-redir '=https' \
    --max-redirs 0 \
    -sS \
    -o "$tmp" \
    -w '%{http_code}' \
    -H @"$hdr" \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    -H "User-Agent: exp016-probe-repo-read" \
    "$URL"
)"

# Scrub header file ASAP after the request.
: >"$hdr"

if [[ "$http_code" != "200" ]]; then
  echo "error: GitHub API /repos/${REPO} returned HTTP ${http_code}" >&2
  exit 1
fi

python3 - "$tmp" "$REPO" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
want = sys.argv[2]
full = data.get("full_name") or ""
if full.lower() != want.lower():
    raise SystemExit(f"error: unexpected full_name {full!r} (want {want!r})")
print(f"repo_full_name={full}")
print(f"repo_name={full.split('/', 1)[1]}")
print("auth=github_token_from_pade_exec")
print("ambient_gh_unused=true")
print("api_origin=https://api.github.com")
print("curl_ambient_config_disabled=true")
print("token_in_curl_argv=false")
print("redirects_disabled=true")
PY
