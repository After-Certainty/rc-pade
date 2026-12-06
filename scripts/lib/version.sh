#!/usr/bin/env bash
# Shared SemVer helpers for release packaging and GitHub Actions.
# Strict numeric SemVer: vMAJOR.MINOR.PATCH with no leading zeroes.

normalize_and_validate_version() {
  local raw="${1-}"
  local v="$raw"

  if [[ -z "$v" ]]; then
    echo "error: version is empty" >&2
    return 1
  fi

  case "$v" in
    v*) ;;
    *) v="v${v}" ;;
  esac

  # Reject shell metacharacters and anything outside [v0-9.].
  if [[ "$v" == *$'\n'* || "$v" == *$'\r'* || "$v" =~ [^v0-9.] ]]; then
    echo "error: version contains invalid characters (got: ${raw})" >&2
    return 1
  fi

  # No leading zeroes in any numeric component (0 is allowed; 01 is not).
  if ! [[ "$v" =~ ^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
    echo "error: version must be strict SemVer vMAJOR.MINOR.PATCH without leading zeroes (got: ${raw})" >&2
    return 1
  fi

  printf '%s\n' "$v"
}
