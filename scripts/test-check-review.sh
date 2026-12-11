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
# Stub verify-review: passes only when it gets the review table and nothing after the section.
printf '#!/usr/bin/env bash\ngrep -qF "| C1 | PASS |" "$2" && ! grep -qx ok "$2"\n' > "$work/charter"
chmod +x "$work/charter"
body "$review"
if CHARTER_BIN=false bash "$script" "$work/body.md" "$head"; then exit 1; fi
body "${review//Reviewed head: \`$head\`/}"
if CHARTER_BIN="$work/charter" bash "$script" "$work/body.md" ""; then exit 1; fi
body "$review"
CHARTER_BIN="$work/charter" bash "$script" "$work/body.md" "$head" > /dev/null
echo "check-review: ok"
