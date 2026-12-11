#!/usr/bin/env bash
set -euo pipefail

script=$(cd "$(dirname "$0")" && pwd)/check-review.sh
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
head=0123456789abcdef0123456789abcdef01234567
other=fedcba9876543210fedcba9876543210fedcba98

body() { printf '## TL;DR (for humans)\n\nText.\n\n%s\n## Proof\n\nok\n' "$1" > "$work/body.md"; }
review="## Independent review

Reviewed head: \`$head\`

| rule | verdict | evidence |
|---|---|---|
| C1 | PASS | no mutation |
"

body ""
if CHARTER_BIN=true bash "$script" "$work/body.md" "$head"; then exit 1; fi
body "${review//$head/$other}"
if CHARTER_BIN=true bash "$script" "$work/body.md" "$head"; then exit 1; fi
body "$review"
if CHARTER_BIN=false bash "$script" "$work/body.md" "$head"; then exit 1; fi
CHARTER_BIN=true bash "$script" "$work/body.md" "$head" > /dev/null
echo "check-review: ok"
