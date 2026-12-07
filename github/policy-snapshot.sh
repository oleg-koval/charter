#!/usr/bin/env bash
set -euo pipefail

if [[ ! "$POLICY_COMMIT" =~ ^[0-9a-f]{40}$ ]] || ! git cat-file -e "${POLICY_COMMIT}^{commit}"; then
  echo '::error::policy-commit must be a full commit SHA available in the checkout' >&2
  exit 1
fi

snapshot=$(mktemp -d "$RUNNER_TEMP/charter-policy.XXXXXXXX")
for file in rules.toml checks.toml; do
  git show "$POLICY_COMMIT:$POLICY_DIR/$file" > "$snapshot/$file"
done
if git cat-file -e "$POLICY_COMMIT:$POLICY_DIR/baseline.json" 2>/dev/null; then
  git show "$POLICY_COMMIT:$POLICY_DIR/baseline.json" > "$snapshot/baseline.json"
fi
printf 'dir=%s\n' "$snapshot" >> "$GITHUB_OUTPUT"
