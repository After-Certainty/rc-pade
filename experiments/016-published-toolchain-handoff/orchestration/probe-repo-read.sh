#!/usr/bin/env bash
# Credential-safe github.repo.read probe for Experiment 016 live Consumer runs.
# Uses only the process-scoped GITHUB_TOKEN injected by `pade exec`. Never calls
# `gh` and never prints the token. Ambient ~/.config/gh/hosts.yml is irrelevant.
set -euo pipefail

if [[ -z "${GITHUB_TOKEN:-}" ]]; then
  echo "error: GITHUB_TOKEN is not set (expected pade-injected Material only)" >&2
  exit 1
fi

# Refuse to fall back to ambient gh auth: ensure GH_TOKEN is not silently used
# by other tools. This probe uses curl + GITHUB_TOKEN exclusively.
unset GH_TOKEN || true

REPO="${GITHUB_REPOSITORY:-After-Certainty/after-certainty}"
if [[ "$REPO" != */* ]]; then
  echo "error: GITHUB_REPOSITORY must be owner/name" >&2
  exit 1
fi

API_URL="${GITHUB_API_URL:-https://api.github.com}"
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

http_code="$(
  curl -sS -o "$tmp" -w '%{http_code}' \
    -H "Authorization: Bearer ${GITHUB_TOKEN}" \
    -H "Accept: application/vnd.github+json" \
    -H "X-GitHub-Api-Version: 2022-11-28" \
    -H "User-Agent: exp016-probe-repo-read" \
    "${API_URL}/repos/${REPO}"
)"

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
PY
