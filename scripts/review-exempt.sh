#!/usr/bin/env bash
# Usage: review-exempt.sh <event.json> <commits.json>
# C38: exits 0 only when a trusted bot opened the PR from its own branch in this repository
# and wrote every commit. A person's commit on a bot branch needs a review again.
set -euo pipefail

bots='{
  "dependabot[bot]": "^dependabot/",
  "oleg-koval-fleet[bot]": "^fleet/sync$"
}'

# The author field can be forged, so each commit must also be signed by GitHub.
jq -e -n --argjson bots "$bots" --slurpfile event "$1" --slurpfile commits "$2" '
  $event[0].pull_request as $pr
  | $pr.user.login as $bot
  | ($bots[$bot] // null) as $branch
  | ($commits[0] | flatten(1)) as $commits
  | $branch != null
    and $pr.head.repo.full_name == $pr.base.repo.full_name
    and ($pr.head.ref | test($branch))
    and ($commits | length) == $pr.commits
    and $commits[-1].sha == $pr.head.sha
    and all($commits[];
      .author.login == $bot and .committer.login == "web-flow" and .commit.verification.verified)
' > /dev/null
