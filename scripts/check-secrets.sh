#!/usr/bin/env bash
set -euo pipefail

config=$(mktemp -d)
trap 'unlink "$config/gitleaks.toml"; rmdir "$config"' EXIT
printf '[extend]\nuseDefault = true\n' > "$config/gitleaks.toml"
flags=(--config "$config/gitleaks.toml" --gitleaks-ignore-path "$config" --ignore-gitleaks-allow --redact=100 --no-banner)
gitleaks git "${flags[@]}"
if [[ $# -gt 0 ]]; then
  gitleaks stdin "${flags[@]}" < "$1"
fi
