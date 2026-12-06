#!/usr/bin/env bash
# Experiment 016 — fail-closed orchestration harness.
# Mirrors the Experiment 015 / modules/rc-pade-bindings seam locally:
#   1) revoke experiment-owned bindings BEFORE trust checks / handoff verify
#   2) verify with operator-owned trusted.pub only (no producer private key)
#   3) invoke rc-pade bind only after verify accepts exact bytes
#   4) invoke child/pade only after bind succeeds, with real PADE CLI syntax
# Does not modify ~/.config/pade/coder-bindings.yaml.
#
# Diagnostic-only controls (--skip-clear-before-verify, --expected-child-rc)
# are isolated to --child-mode fake. Live mode always clears before trust and
# requires actual child exit 0.
set -euo pipefail

usage() {
  echo "usage: $0 --root EXP_ROOT --work WORK_DIR --handoff BUNDLE --trusted-pub PUB --policy POLICY --broker BROKER --allow ALLOW --rc-pade BIN [--pade BIN] [--child-mode fake|live] [--skip-clear-before-verify] [--expected-child-rc N]" >&2
  echo "note: --skip-clear-before-verify and --expected-child-rc are fake/diagnostic only" >&2
  exit 2
}

SKIP_CLEAR=0
EXPECTED_CHILD_RC=""
CHILD_MODE="fake"
PADE_BIN=""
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
    --pade) PADE_BIN="$2"; shift 2 ;;
    --skip-clear-before-verify) SKIP_CLEAR=1; shift ;;
    --expected-child-rc) EXPECTED_CHILD_RC="$2"; shift 2 ;;
    --child-mode) CHILD_MODE="$2"; shift 2 ;;
    *) usage ;;
  esac
done
: "${ROOT:?}" "${WORK:?}" "${HANDOFF:?}" "${TRUSTED_PUB:?}" "${POLICY:?}" "${BROKER:?}" "${ALLOW:?}" "${RC_PADE:?}"

case "$CHILD_MODE" in
  fake|live) ;;
  *)
    echo "orchestration: STOP: invalid --child-mode ${CHILD_MODE@Q} (want fake|live)" >&2
    exit 2
    ;;
esac

BINDINGS="$WORK/bindings.yaml"
VERIFIED="$WORK/verified-profile.yaml"
SESSION="$WORK/development-session.yaml"
SUPPORT="$WORK/support-report.yaml"
LOG="$WORK/orchestration.log"
PADE_LOG="$WORK/pade-invocations.log"
BIND_LOG="$WORK/bind-invocations.log"
VERIFY_BIN="${VERIFY_BIN:-$WORK/bin/verify-handoff}"
FAKE_PADE="$ROOT/orchestration/fake-pade"

mkdir -p "$WORK/bin" "$WORK"
: >"$LOG"
: >"$PADE_LOG"
: >"$BIND_LOG"
export PADE_INVOCATION_LOG="$PADE_LOG"

say() { printf 'orchestration: %s\n' "$*" | tee -a "$LOG"; }

revoke_empty() {
  local reason="$1"
  local tmp
  mkdir -p "$(dirname "$BINDINGS")"
  tmp="$(mktemp "$BINDINGS.XXXXXX")"
  printf 'version: "0.1"\ncapabilities: {}\n' >"$tmp"
  chmod 0600 "$tmp"
  mv -f "$tmp" "$BINDINGS"
  say "revoke_empty reason=$reason path=$BINDINGS sha256=$(sha256sum "$BINDINGS" | awk '{print $1}')"
}

if [[ -f "$BINDINGS" ]]; then
  say "bindings_before_clear sha256=$(sha256sum "$BINDINGS" | awk '{print $1}')"
else
  say "bindings_before_clear=missing"
fi

# Fake mode always uses the committed stub so a real Consumer cannot be reached
# accidentally via --pade / $PADE.
if [[ "$CHILD_MODE" == "fake" ]]; then
  if [[ ! -x "$FAKE_PADE" ]]; then
    say "STOP: committed fake-pade missing or not executable: $FAKE_PADE"
    exit 1
  fi
  if [[ -n "$PADE_BIN" && "$PADE_BIN" != "$FAKE_PADE" ]]; then
    say "DIAGNOSTIC ignoring --pade ${PADE_BIN@Q}; fake mode forces committed stub"
  fi
  PADE_BIN="$FAKE_PADE"
else
  # Live mode: real Consumer binary required; diagnostic flags forbidden.
  if [[ -z "$PADE_BIN" ]]; then
    PADE_BIN="${PADE:-}"
  fi
  if [[ -z "$PADE_BIN" ]]; then
    say "STOP: live mode requires --pade BIN or PADE in environment"
    revoke_empty "refuse_live_without_pade"
    say "rc_pade_bind_invoked=false"
    say "pade_child_invoked=false"
    exit 1
  fi
  if [[ "$PADE_BIN" == "$FAKE_PADE" ]]; then
    say "STOP: live mode cannot use fake-pade stub"
    revoke_empty "refuse_live_with_fake_pade"
    say "rc_pade_bind_invoked=false"
    say "pade_child_invoked=false"
    exit 1
  fi
fi

# Refuse unsafe control combinations before trust/verify/bind/pade. Always clear
# first so preseeded stale bindings cannot survive a refused diagnostic combo
# (including skip-clear + live, which would otherwise bypass revocation).
UNSAFE_COMBO=0
UNSAFE_REASON=""
if [[ "$CHILD_MODE" == "live" && "$SKIP_CLEAR" -eq 1 ]]; then
  UNSAFE_COMBO=1
  UNSAFE_REASON="skip_clear_forbidden_in_live_mode"
elif [[ "$CHILD_MODE" == "live" && -n "$EXPECTED_CHILD_RC" ]]; then
  UNSAFE_COMBO=1
  UNSAFE_REASON="expected_child_rc_forbidden_in_live_mode"
fi
if [[ "$UNSAFE_COMBO" -eq 1 ]]; then
  revoke_empty "refuse_unsafe_controls"
  say "STOP: unsafe controls refused reason=$UNSAFE_REASON child_mode=$CHILD_MODE"
  say "rc_pade_bind_invoked=false"
  say "pade_child_invoked=false"
  say "verifier_invoked=false"
  say "bind_invocation_lines=$(wc -l <"$BIND_LOG")"
  say "pade_invocation_lines=$(wc -l <"$PADE_LOG")"
  exit 1
fi

# Clear before trust/input checks so accidental producer-key presence cannot
# leave preseeded successful bindings active. The skip-clear diagnostic is
# fake-mode only (enforced above).
if [[ "$SKIP_CLEAR" -eq 0 ]]; then
  revoke_empty "before_trust_checks"
else
  say "DIAGNOSTIC skip_clear_before_verify=1 (fake mode only; stale bindings may survive until later failure handling)"
fi

# Remove stale verified/session outputs before re-verify.
rm -f "$VERIFIED" "$SESSION" "$SUPPORT"

# Consumer must not see producer private key. Checks run AFTER revoke so a
# refusal still leaves empty experiment-owned bindings.
if [[ -e "$HANDOFF/signer.key" ]]; then
  say "STOP: producer private key present in handoff inputs"
  say "rc_pade_bind_invoked=false"
  say "pade_child_invoked=false"
  say "bind_invocation_lines=$(wc -l <"$BIND_LOG")"
  say "pade_invocation_lines=$(wc -l <"$PADE_LOG")"
  exit 1
fi
if [[ -e "$WORK/signer.key" ]]; then
  say "STOP: producer private key present in work dir"
  say "rc_pade_bind_invoked=false"
  say "pade_child_invoked=false"
  say "bind_invocation_lines=$(wc -l <"$BIND_LOG")"
  say "pade_invocation_lines=$(wc -l <"$PADE_LOG")"
  exit 1
fi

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
say "session_sha256=$(sha256sum "$SESSION" | awk '{print $1}')"
say "invoking_pade_child_gate mode=$CHILD_MODE pade_bin=$PADE_BIN"

# Real PADE v0.4.1 contract: exec -f <session> --bindings <path> --capability <name> -- <cmd>
CHILD_CMD=(true)
if [[ "$CHILD_MODE" == "live" ]]; then
  CHILD_CMD=("$ROOT/orchestration/probe-repo-read.sh")
fi

# Record the exact released-CLI argv before invoking. Fake-pade also appends to
# PADE_INVOCATION_LOG; real pade does not, so the harness line is authoritative
# for live linkage evidence.
printf 'pade_invoked args=exec -f %s --bindings %s --capability github.repo.read -- %s\n' \
  "$SESSION" "$BINDINGS" "${CHILD_CMD[*]}" >>"$PADE_LOG"
set +e
"$PADE_BIN" exec \
  -f "$SESSION" \
  --bindings "$BINDINGS" \
  --capability github.repo.read \
  -- \
  "${CHILD_CMD[@]}"
PADE_RC=$?
set -e
say "pade_child_rc=$PADE_RC"

# --expected-child-rc is fake/diagnostic only (enforced above for live).
if [[ "$CHILD_MODE" == "fake" && -n "$EXPECTED_CHILD_RC" ]]; then
  if [[ "$PADE_RC" -ne "$EXPECTED_CHILD_RC" ]]; then
    say "STOP: child_rc=$PADE_RC expected=$EXPECTED_CHILD_RC"
    exit 1
  fi
  say "COMPLETE expected_child_rc=$EXPECTED_CHILD_RC mode=fake"
  exit 0
fi

# Live mode (and fake without expected-rc) require actual success.
if [[ "$PADE_RC" -ne 0 ]]; then
  say "STOP: child_failed rc=$PADE_RC"
  exit "$PADE_RC"
fi
say "COMPLETE mode=$CHILD_MODE"
