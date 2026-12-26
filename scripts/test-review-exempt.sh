#!/usr/bin/env bash
set -euo pipefail

script=$(cd "$(dirname "$0")" && pwd)/review-exempt.sh
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

event='{"pull_request": {"user": {"login": "dependabot[bot]"}, "commits": 1,
  "head": {"ref": "dependabot/weekly-1", "sha": "abc", "repo": {"full_name": "o/r"}},
  "base": {"repo": {"full_name": "o/r"}}}}'
commits='[[{"sha": "abc", "author": {"login": "dependabot[bot]"}, "committer": {"login": "web-flow"},
  "commit": {"verification": {"verified": true}}}]]'

# exempt <event edit> <commits edit>: each edit is a jq filter applied to the valid case above.
exempt() {
  jq "$1" <<<"$event" > "$work/event.json"
  jq "$2" <<<"$commits" > "$work/commits.json"
  bash "$script" "$work/event.json" "$work/commits.json"
}
refuse() { if exempt "$1" "$2" 2> /dev/null; then echo "wrongly exempt: $1 $2"; exit 1; fi; }

exempt . .
exempt '.pull_request |= (.user.login = "oleg-koval-fleet[bot]" | .head.ref = "fleet/sync")' \
  '.[0][0].author.login = "oleg-koval-fleet[bot]"'

refuse '.pull_request.user.login = "someone"' .
refuse '.pull_request.head.ref = "feature"' .
refuse '.pull_request.head.ref = "x/dependabot/weekly-1"' .
refuse '.pull_request.head.repo.full_name = "fork/r"' .
refuse '.pull_request.head.repo = null' .
refuse '.pull_request.head.sha = "newer"' .
refuse '.pull_request.commits = 2' .
refuse . '.[0] = []'
refuse . '.[0][0].author.login = "oleg-koval"'
refuse . '.[0][0].author = null'
refuse . '.[0][0].committer.login = "someone"'
refuse . '.[0][0].commit.verification.verified = false'
refuse '.pull_request.commits = 2' '. + [[.[0][0] | .author.login = "oleg-koval"]]'
echo "review-exempt: ok"
