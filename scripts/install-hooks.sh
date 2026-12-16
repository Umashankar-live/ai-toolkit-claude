#!/usr/bin/env bash
# Point git at the repository's .githooks folder and make the hook and scripts executable.
set -euo pipefail
ROOT=$(git rev-parse --show-toplevel)
cd "$ROOT"
git config core.hooksPath .githooks
chmod +x .githooks/* scripts/*.sh 2>/dev/null || true
git update-index --chmod=+x .githooks/pre-commit scripts/*.sh 2>/dev/null || true
echo "Hooks installed: core.hooksPath=.githooks (bypass once with git commit --no-verify)"
