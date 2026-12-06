#!/usr/bin/env bash
# Verify the recorded Checkpoint 2 public producer bundle.
# Does not create or require a private signing key.
set -euo pipefail

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)"
BUNDLE="$ROOT/experiments/016-published-toolchain-handoff/producer-bundle"
EXPECTED_PROFILE_SHA256="d7500e073999c659779e5234edb48b16de4ceddf2ca8903fce88d95e0b6fb214"
EXPECTED_PUBKEY_SHA256="854f876794dff01a3fa950b2f566e5cab10b75742e5b43013262852b431c5a77"
EXPECTED_SOURCE_CONTROL_SHA256="4171f8120792887d3088e30a7bcfb6bad58f887056cedd56416937e0c3842d1d"
RC_DEMOS_REPO="${RC_DEMOS_REPO:-https://github.com/runtimeconditions/rc-demos.git}"
RC_DEMOS_REF="${RC_DEMOS_REF:-8d1231b73a471e2d2b5fa272719aac235bef95f6}"
WORK="${RC_PADE_EXPERIMENT_WORK:-$ROOT/.work/experiment-016-verify}"
export PATH="${HOME}/.local/go/bin:${PATH:-}"
export GOTOOLCHAIN="${GOTOOLCHAIN:-auto}"

if [[ -e "$BUNDLE/signer.key" ]]; then
  echo "refusing: private signing key must not be present under producer-bundle/" >&2
  exit 1
fi

python3 - <<PY
import hashlib, json, pathlib
base = pathlib.Path("$BUNDLE")
prof = (base / "profile.yaml").read_bytes()
pub = (base / "trusted.pub").read_bytes()
ev = json.loads((base / "evidence.json").read_text())
prof_sha = hashlib.sha256(prof).hexdigest()
pub_sha = hashlib.sha256(pub).hexdigest()
assert prof_sha == "$EXPECTED_PROFILE_SHA256", prof_sha
assert pub_sha == "$EXPECTED_PUBKEY_SHA256", pub_sha
assert ev["profile_sha256"] == prof_sha
assert len(pub) == 32
assert (base / "evidence.sig").stat().st_size == 64
assert len(ev["resolved_extensions"]) == 1
assert ev["resolved_extensions"][0]["sha256"] == "$EXPECTED_SOURCE_CONTROL_SHA256"
for ext in ev["resolved_extensions"]:
    path = base / "extensions" / f"{ext['sha256']}.yaml"
    data = path.read_bytes()
    assert hashlib.sha256(data).hexdigest() == ext["sha256"], ext["id"]
print("local_digest_checks_ok")
print(f"profile_sha256={prof_sha} bytes={len(prof)}")
print(f"trusted_pub_sha256={pub_sha}")
print(f"source_control_sha256={ev['resolved_extensions'][0]['sha256']}")
PY

mkdir -p "$WORK"
if [[ ! -d "$WORK/rc-demos/.git" ]]; then
  git clone "$RC_DEMOS_REPO" "$WORK/rc-demos"
fi
git -C "$WORK/rc-demos" fetch --depth 1 origin "$RC_DEMOS_REF"
git -C "$WORK/rc-demos" checkout --detach "$RC_DEMOS_REF"

VERIFY_GO="$WORK/verify_once.go"
cat > "$VERIFY_GO" <<'EOF'
package main

import (
	"crypto/ed25519"
	"fmt"
	"os"

	"github.com/runtimeconditions/rc-demos/validated-profile-handoff/handoff"
)

func main() {
	pub, err := os.ReadFile(os.Args[2])
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	profile, err := handoff.Verify(os.Args[1], ed25519.PublicKey(pub))
	if err != nil {
		fmt.Fprintln(os.Stderr, "VERIFY_FAIL", err)
		os.Exit(1)
	}
	fmt.Println("VERIFY_OK", handoff.Digest(profile), len(profile))
}
EOF

(
  cd "$WORK/rc-demos/validated-profile-handoff"
  go run "$VERIFY_GO" "$BUNDLE" "$BUNDLE/trusted.pub"
)

echo "checkpoint-2 producer-bundle verification succeeded"
