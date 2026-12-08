#!/usr/bin/env bash
set -euo pipefail

config=$(mktemp -d)
trap 'unlink "$config/gitleaks.toml"; unlink "$config/.gitleaksignore"; rmdir "$config"' EXIT
printf '[extend]\nuseDefault = true\n' > "$config/gitleaks.toml"
: > "$config/.gitleaksignore"
flags=(--config "$config/gitleaks.toml" --gitleaks-ignore-path "$config/.gitleaksignore" --ignore-gitleaks-allow --redact=100 --no-banner)
if [[ $# -gt 0 ]]; then
  gitleaks stdin "${flags[@]}" < "$1"
else
  gitleaks git "${flags[@]}"
fi
