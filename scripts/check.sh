#!/usr/bin/env bash
# Format check, lint and tests. Runs in CI and inside the local container.
set -euo pipefail

if [[ "${1:-}" == "--fix" ]]; then
    stylua .
else
    stylua --check .
fi
luacheck .
busted
