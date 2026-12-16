---
paths:
  - "scripts/**"
  - ".githooks/**"
---

# Script conventions

- Every script exists twice with the same behaviour: `scripts/<kebab-name>.sh` (bash, Git Bash/Linux/macOS) and
  `scripts/<Verb-Noun>.ps1` (PowerShell 7). Change both in the same PR.
- Shared helpers: `scripts/lib/common.sh` and `scripts/lib/Common.psm1` (logging, CI annotations, tool detection,
  changed files, YAML→JSON, failure-pattern table). Add a helper there, not in one script.
- Exit codes: 0 pass (warnings allowed), 1 findings, 2 usage error. A missing optional tool prints
  `skipped: <tool> not installed` and does not fail unless `--strict` / `-Strict`.
- Support `--changed-only` / `-ChangedOnly` and `--help` / `-Help`.
- Emit annotations for GitHub Actions (`::error`), Azure Pipelines (`##vso[task.logissue]`) and plain `ERROR:` in
  CodeBuild.
- Diagnostic scripts are read-only: no delete, apply, scale, rollout, sync or AWS write calls.
- Bash: `set -euo pipefail`, quote variables, no GNU-only flags when a POSIX one works. PowerShell:
  `Set-StrictMode -Version Latest`, `$ErrorActionPreference = 'Stop'`, approved verbs.
- LF line endings; mark `.sh` executable (`git update-index --chmod=+x`).
