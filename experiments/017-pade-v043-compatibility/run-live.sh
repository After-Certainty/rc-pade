#!/usr/bin/env bash
# Experiment 017 live GCE broker smoke with released PADE v0.4.3.
# Records authorize/deny only. Never prints JWTs, tokens, or provider secrets.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT="${RC_PADE_017_LIVE_WORK:-$ROOT/experiments/017-pade-v043-compatibility/generated-live}"
VERSION="v0.4.3"
SOURCE_COMMIT="da6ffc919ee8b4fa7ae324dc6755bb742764433f"
BINDINGS="${PADE_BINDINGS:-$HOME/.config/pade/coder-bindings.yaml}"
SESSION="$ROOT/experiments/017-pade-v043-compatibility/live-session.yaml"
AUDIENCE="https://pade-broker-754719312452.us-central1.run.app"
PROBE_READ="$ROOT/experiments/016-published-toolchain-handoff/orchestration/probe-repo-read.sh"
PROBE_WRITE="$ROOT/experiments/016-published-toolchain-handoff/orchestration/probe-repo-write.sh"

mkdir -p "$OUT"
umask 077

if [[ ! -f "$BINDINGS" ]]; then
  echo "missing bindings: $BINDINGS" >&2
  exit 1
fi
if ! grep -q 'identity: gce' "$BINDINGS"; then
  echo "expected explicit identity: gce in bindings" >&2
  exit 1
fi

PADE_BIN="${PADE_BIN:-$(command -v pade)}"
VERSION_OUTPUT="$("$PADE_BIN" --version)"
echo "$VERSION_OUTPUT"
if [[ "$VERSION_OUTPUT" != *"$VERSION"* || "$VERSION_OUTPUT" != *"${SOURCE_COMMIT:0:7}"* ]]; then
  echo "PADE version/source mismatch" >&2
  exit 1
fi

# Detection must not mint credentials. Capture only allowlisted diagnostic text.
"$PADE_BIN" identity --detect >"$OUT/identity-detect.txt"
if grep -Eiq 'eyJ[A-Za-z0-9_-]+\.' "$OUT/identity-detect.txt"; then
  echo "identity detect output looked like a JWT; refusing to keep it" >&2
  rm -f "$OUT/identity-detect.txt"
  exit 1
fi

"$PADE_BIN" identity --provider gce --audience "$AUDIENCE" --json >"$OUT/identity-gce.json"
python3 - "$OUT/identity-gce.json" <<'PY'
import json, sys
path = sys.argv[1]
with open(path, encoding="utf-8") as f:
    data = json.load(f)
blob = json.dumps(data)
if "eyJ" in blob:
    raise SystemExit("identity JSON contained JWT-like material")
# Keep only a sanitized allowlist of non-secret fields. Never record
# numeric Google subjects, emails, JWTs, or raw claim dumps.
keep = {}
for key in ("provider", "audience", "issuer", "expiresAt", "unverified"):
    if key in data:
        keep[key] = data[key]
keep["subjectRecorded"] = False
if not keep:
    keep = {"keys": sorted(data.keys()), "subjectRecorded": False}
with open(path, "w", encoding="utf-8") as f:
    json.dump(keep, f, indent=2, sort_keys=True)
    f.write("\n")
print("sanitized identity keys:", ", ".join(sorted(keep)))
PY

marker="$(mktemp "$OUT/write-child.XXXXXX")"
rm -f "$marker"
export WRITE_CHILD_MARKER="$marker"
export GITHUB_REPOSITORY="${GITHUB_REPOSITORY:-After-Certainty/after-certainty}"

set +e
"$PADE_BIN" exec -f "$SESSION" --bindings "$BINDINGS" --capability github.repo.read \
  -- bash "$PROBE_READ" >"$OUT/read.stdout" 2>"$OUT/read.stderr"
read_rc=$?
set -e
if [[ "$read_rc" -ne 0 ]]; then
  echo "github.repo.read did not authorize" >&2
  cat "$OUT/read.stderr" >&2
  exit 1
fi
if grep -Eiq 'GITHUB_TOKEN=|eyJ' "$OUT/read.stdout" "$OUT/read.stderr"; then
  echo "read probe leaked credential-like material" >&2
  exit 1
fi

set +e
"$PADE_BIN" exec -f "$SESSION" --bindings "$BINDINGS" --capability github.repo.write \
  -- bash "$PROBE_WRITE" >"$OUT/write.stdout" 2>"$OUT/write.stderr"
write_rc=$?
set -e
if [[ "$write_rc" -eq 0 ]]; then
  echo "github.repo.write unexpectedly succeeded" >&2
  exit 1
fi
if [[ -f "$marker" ]]; then
  echo "write child ran; broker deny did not hold" >&2
  exit 1
fi
if ! grep -Eq 'resolve failed: broker resolve denied \(http 403\)' "$OUT/write.stderr"; then
  echo "write denial did not match the expected broker 403 diagnostic" >&2
  cat "$OUT/write.stderr" >&2
  exit 1
fi
if grep -Eiq 'GITHUB_TOKEN=|eyJ' "$OUT/write.stdout" "$OUT/write.stderr"; then
  echo "write probe leaked credential-like material" >&2
  exit 1
fi

printf 'pade_release=%s\npade_commit=%s\nidentity=gce\nread=authorized\nwrite=denied_http_403\nchild_ran=false\n' \
  "$VERSION" "$SOURCE_COMMIT" >"$OUT/live-provenance.txt"
echo "PASS Experiment 017 live GCE smoke: read authorized, write denied"
