#!/usr/bin/env bash
# Reproducible live Consumer linkage for Experiment 016 Checkpoint 6.
# Uses released PADE v0.4.1 CLI syntax against experiment-owned session +
# bindings produced by verify→bind. Does not modify ~/.config/pade/coder-bindings.yaml.
set -euo pipefail

usage() {
  echo "usage: $0 --root EXP_ROOT --session SESSION --bindings BINDINGS [--pade BIN] [--capability NAME] [--mode read|write|validate|plan|capabilities]" >&2
  exit 2
}

PADE_BIN="${PADE:-pade}"
CAPABILITY="github.repo.read"
MODE="read"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --root) ROOT="$2"; shift 2 ;;
    --session) SESSION="$2"; shift 2 ;;
    --bindings) BINDINGS="$2"; shift 2 ;;
    --pade) PADE_BIN="$2"; shift 2 ;;
    --capability) CAPABILITY="$2"; shift 2 ;;
    --mode) MODE="$2"; shift 2 ;;
    *) usage ;;
  esac
done
: "${ROOT:?}" "${SESSION:?}" "${BINDINGS:?}"

PROBE_READ="$ROOT/orchestration/probe-repo-read.sh"
PROBE_WRITE="$ROOT/orchestration/probe-repo-write.sh"

case "$MODE" in
  validate)
    exec "$PADE_BIN" validate -f "$SESSION" --bindings "$BINDINGS"
    ;;
  plan)
    exec "$PADE_BIN" plan -f "$SESSION" --bindings "$BINDINGS"
    ;;
  capabilities)
    exec "$PADE_BIN" capabilities -f "$SESSION" --bindings "$BINDINGS"
    ;;
  read)
    exec "$PADE_BIN" exec \
      -f "$SESSION" \
      --bindings "$BINDINGS" \
      --capability github.repo.read \
      -- \
      "$PROBE_READ"
    ;;
  write)
    export WRITE_CHILD_MARKER="${WRITE_CHILD_MARKER:-$(mktemp)}"
    set +e
    "$PADE_BIN" exec \
      -f "$SESSION" \
      --bindings "$BINDINGS" \
      --capability github.repo.write \
      -- \
      "$PROBE_WRITE"
    rc=$?
    set -e
    if [[ -f "$WRITE_CHILD_MARKER" && -s "$WRITE_CHILD_MARKER" ]]; then
      echo "write_child_marker=present" >&2
    else
      echo "write_child_marker=absent"
    fi
    exit "$rc"
    ;;
  *)
    echo "unknown mode: $MODE" >&2
    exit 2
    ;;
esac
