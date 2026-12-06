#!/usr/bin/env bash
# Experiment 016 Checkpoint 5 — fail-closed orchestration harness.
# Mirrors the Experiment 015 / modules/rc-pade-bindings seam locally:
#   1) revoke experiment-owned bindings BEFORE handoff verify
#   2) verify with operator-owned trusted.pub only (no producer private key)
#   3) invoke rc-pade bind only after verify accepts exact bytes
#   4) invoke child/pade only after bind succeeds
# Does not modify ~/.config/pade/coder-bindings.yaml.
set -euo pipefail

usage() {
  echo "usage: $0 --root EXP_ROOT --work WORK_DIR --handoff BUNDLE --trusted-pub PUB --policy POLICY --broker BROKER --allow ALLOW --rc-pade BIN [--skip-clear-before-verify]" >&2
  exit 2
}

SKIP_CLEAR=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --root) ROOT="$2"; shift 2 ;;
    --work) WORK="$2"; shift 2 ;;
    --handoff) HANDOFF="$2"; shift 2 ;;
    --trusted-pub) TRUSTED_PUB="$2"; shift 2 ;;
    --policy) POLICY="$2"; shift 2 ;;
    --broker) BROKER="$2"; shift 2 ;;
    --allow) ALLOW="$2"; shift 2 ;;
    --rc-pade) RC_PADE="$2"; shift 2 ;;
    --skip-clear-before-verify) SKIP_CLEAR=1; shift ;;
    *) usage ;;
  esac
done
: "${ROOT:?}" "${WORK:?}" "${HANDOFF:?}" "${TRUSTED_PUB:?}" "${POLICY:?}" "${BROKER:?}" "${ALLOW:?}" "${RC_PADE:?}"

BINDINGS="$WORK/bindings.yaml"
VERIFIED="$WORK/verified-profile.yaml"
SESSION="$WORK/development-session.yaml"
SUPPORT="$WORK/support-report.yaml"
LOG="$WORK/orchestration.log"
PADE_LOG="$WORK/pade-invocations.log"
BIND_LOG="$WORK/bind-invocations.log"
VERIFY_BIN="$WORK/bin/verify-handoff"
PADE_BIN="$WORK/bin/pade"

mkdir -p "$WORK/bin" "$WORK"
: >"$LOG"
: >"$PADE_LOG"
: >"$BIND_LOG"
export PADE_INVOCATION_LOG="$PADE_LOG"

say() { printf 'orchestration: %s\n' "$*" | tee -a "$LOG"; }

revoke_empty() {
  local reason="$1"
  local tmp
  tmp="$(mktemp "$BINDINGS.XXXXXX")"
  printf 'version: "0.1"\ncapabilities: {}\n' >"$tmp"
  chmod 0600 "$tmp"
  mv -f "$tmp" "$BINDINGS"
  say "revoke_empty reason=$reason path=$BINDINGS sha256=$(sha256sum "$BINDINGS" | awk '{print $1}')"
}

# Consumer must not see producer private key.
if [[ -e "$HANDOFF/signer.key" ]]; then
  say "STOP: producer private key present in handoff inputs"
  exit 1
fi
if [[ -e "$WORK/signer.key" ]]; then
  say "STOP: producer private key present in work dir"
  exit 1
fi

if [[ -f "$BINDINGS" ]]; then
  say "bindings_before_clear sha256=$(sha256sum "$BINDINGS" | awk '{print $1}')"
else
  say "bindings_before_clear=missing"
fi

if [[ "$SKIP_CLEAR" -eq 0 ]]; then
  # Critical Experiment 016 lifecycle requirement (and 015/module.pade dynamic clear).
  revoke_empty "before_handoff_verify"
else
  say "DIAGNOSTIC skip_clear_before_verify=1 (stale bindings may survive verify failure)"
fi

rm -f "$VERIFIED"
say "verifying_handoff bundle=$HANDOFF trusted_pub=$TRUSTED_PUB"
set +e
VERIFY_OUT="$(VERIFIED_PROFILE_OUT="$VERIFIED" "$VERIFY_BIN" "$HANDOFF" "$TRUSTED_PUB" 2>&1)"
VERIFY_RC=$?
set -e
printf '%s\n' "$VERIFY_OUT" | while IFS= read -r line; do say "verifier: $line"; done

if [[ "$VERIFY_RC" -ne 0 ]]; then
  revoke_empty "untrusted_handoff"
  say "STOP: untrusted_handoff verification_failed rc=$VERIFY_RC"
  say "rc_pade_bind_invoked=false"
  say "pade_child_invoked=false"
  say "bind_invocation_lines=$(wc -l <"$BIND_LOG")"
  say "pade_invocation_lines=$(wc -l <"$PADE_LOG")"
  exit 1
fi

if [[ ! -f "$VERIFIED" ]]; then
  revoke_empty "verified_profile_missing"
  say "STOP: verified profile missing after VERIFY_OK"
  exit 1
fi

say "handoff_verified=true verified_sha256=$(sha256sum "$VERIFIED" | awk '{print $1}')"
say "invoking_rc_pade_bind"
printf 'bind_invoked\n' >>"$BIND_LOG"
set +e
BIND_OUT="$("$RC_PADE" bind \
  --verified-profile "$VERIFIED" \
  --policy "$POLICY" \
  --broker-binding "$BROKER" \
  --allow-capabilities "$ALLOW" \
  --output "$BINDINGS" \
  --session-out "$SESSION" \
  --support-report "$SUPPORT" 2>&1)"
BIND_RC=$?
set -e
printf '%s\n' "$BIND_OUT" | while IFS= read -r line; do say "bind: $line"; done
if [[ "$BIND_RC" -ne 0 ]]; then
  say "STOP: bind_failed rc=$BIND_RC (bindings left empty by rc-pade bind revoke)"
  say "pade_child_invoked=false"
  say "pade_invocation_lines=$(wc -l <"$PADE_LOG")"
  exit 1
fi

say "bind_ok bindings_sha256=$(sha256sum "$BINDINGS" | awk '{print $1}')"
say "invoking_pade_child_gate"
# Child execution only after bind success (015 workload waits on bind sync).
set +e
"$PADE_BIN" exec -- github.repo.read -- true
PADE_RC=$?
set -e
say "pade_child_rc=$PADE_RC"
say "COMPLETE"
