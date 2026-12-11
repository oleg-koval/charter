#!/usr/bin/env bash
# Usage: check-review.sh <pr-body-file> <head-sha> [charter-dir]
# C38: the PR body must hold an independent review of the current head that passes verify-review.
set -euo pipefail

body=$1 head=$2 dir=${3:-.charter}
charter=${CHARTER_BIN:-charter}
how="Ask a reviewer who sees only the diff to fill the table from 'charter rubric', then add it under '## Independent review' with the line 'Reviewed head: <sha>'."

if [[ ! $head =~ ^[0-9a-f]{40}$ ]]; then
  echo "::error::Expected the PR head as a 40-character sha, got '$head'."; exit 1
fi
section=$(awk '/^## Independent review[[:space:]]*$/ { inside = 1; next } /^## / { inside = 0 } inside' "$body")
if [[ -z "${section//[[:space:]]/}" ]]; then
  echo "::error::No '## Independent review' section in the PR description. $how"
  exit 1
fi

reviewed=$(grep -o -E 'Reviewed head: `?[0-9a-f]{40}' <<<"$section" | grep -o -E '[0-9a-f]{40}' | tail -n 1 || true)
if [[ "$reviewed" != "$head" ]]; then
  echo "::error::The independent review covers '${reviewed:-no commit}', not the PR head $head. Review the new commits. $how"
  exit 1
fi

table=$(mktemp)
trap 'rm -f "$table"' EXIT
printf '%s\n' "$section" > "$table"
"$charter" verify-review "$table" --dir "$dir"
