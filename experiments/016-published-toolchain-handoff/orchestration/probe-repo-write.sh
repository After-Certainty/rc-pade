#!/usr/bin/env bash
# github.repo.write deny marker. Must not run when the broker rejects resolve.
set -euo pipefail
echo "ERROR: write child ran; broker deny did not hold" >&2
if [[ -n "${WRITE_CHILD_MARKER:-}" ]]; then
  echo ran >"$WRITE_CHILD_MARKER"
fi
exit 1
