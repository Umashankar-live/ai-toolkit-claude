#!/usr/bin/env bash
# Copy the Claude Code DevOps toolkit into a project repository.
# Existing files are never overwritten unless --force is given (a different existing file is reported as SKIP).
# An existing, different CLAUDE.md is kept and the toolkit version is written as CLAUDE.devops.md instead.
# Exit codes: 0 done, 1 error, 2 usage error.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: scripts/install-claude-toolkit.sh --target <repo> [--dry-run] [--force] [--with-docs]

  --target <repo>  project repository root to install into
  --dry-run        show what would be copied, write nothing
  --force          overwrite files that already exist and differ
  --with-docs      also copy docs/ to <repo>/docs/ai-toolkit-claude/

Example:
  scripts/install-claude-toolkit.sh --target ~/src/my-project --dry-run
EOF
}

TARGET="" FORCE=0 DRY=0 DOCS=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --target) TARGET="${2:-}"; shift 2 ;;
    --force) FORCE=1; shift ;;
    --dry-run) DRY=1; shift ;;
    --with-docs) DOCS=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
  esac
done
[[ -n "$TARGET" ]] || { usage >&2; exit 2; }
[[ -d "$TARGET" ]] || { echo "Target folder not found: $TARGET" >&2; exit 2; }

SOURCE=$(cd "$(dirname "$0")/.." && pwd)
TARGET=$(cd "$TARGET" && pwd)
[[ "$TARGET" != "$SOURCE" ]] || { echo "Target is the toolkit folder itself." >&2; exit 2; }
[[ -e "$TARGET/.git" ]] || echo "WARNING: $TARGET is not the root of a git repository. Continuing." >&2

N_ADD=0 N_SAME=0 N_SKIP=0 N_OVERWRITE=0

list_files() {
  cd "$SOURCE"
  for item in CLAUDE.md .mcp.json .claude scripts templates .githooks .gitattributes; do
    [[ -e "$item" ]] && find "$item" -type f
  done
  [[ $DOCS -eq 1 ]] && find docs -type f
  return 0
}

while IFS= read -r rel; do
  [[ "$rel" == ".claude/settings.local.json" ]] && continue
  dest_rel="$rel"
  [[ $DOCS -eq 1 && "$rel" == docs/* ]] && dest_rel="docs/ai-toolkit-claude/${rel#docs/}"
  dest="$TARGET/$dest_rel"
  action=ADD
  if [[ -e "$dest" ]]; then
    if cmp -s "$SOURCE/$rel" "$dest"; then action=SAME
    elif [[ $FORCE -eq 1 ]]; then action=OVERWRITE
    elif [[ "$rel" == "CLAUDE.md" ]]; then
      dest_rel="CLAUDE.devops.md"; dest="$TARGET/$dest_rel"
      if [[ -e "$dest" ]]; then
        if cmp -s "$SOURCE/$rel" "$dest"; then action=SAME; else action=SKIP; fi
      fi
      echo "NOTE  CLAUDE.md exists. Toolkit version goes to CLAUDE.devops.md - add the line '@CLAUDE.devops.md' to your CLAUDE.md."
    else action=SKIP
    fi
  fi
  case "$action" in ADD) N_ADD=$((N_ADD+1)) ;; SAME) N_SAME=$((N_SAME+1)) ;; SKIP) N_SKIP=$((N_SKIP+1)) ;; OVERWRITE) N_OVERWRITE=$((N_OVERWRITE+1)) ;; esac
  if [[ $DRY -eq 1 || "$action" == SKIP || "$action" == OVERWRITE ]]; then printf '%-9s %s\n' "$action" "$dest_rel"; fi
  if [[ $DRY -eq 0 && ( "$action" == ADD || "$action" == OVERWRITE ) ]]; then
    mkdir -p "$(dirname "$dest")"
    cp -p "$SOURCE/$rel" "$dest"
  fi
done < <(list_files)

LINE='.claude/settings.local.json'
if ! { [[ -f "$TARGET/.gitignore" ]] && grep -qxF "$LINE" "$TARGET/.gitignore"; }; then
  echo "GITIGNORE add $LINE"
  [[ $DRY -eq 1 ]] || printf '\n# Claude Code personal settings\n%s\n' "$LINE" >> "$TARGET/.gitignore"
fi

echo
[[ $DRY -eq 1 ]] && label='Dry run (nothing written)' || label='Done'
echo "$label: ADD=$N_ADD SAME=$N_SAME SKIP=$N_SKIP OVERWRITE=$N_OVERWRITE"
if [[ $N_SKIP -gt 0 ]]; then
  echo 'SKIP = a different file already exists. Merge it by hand, or rerun with --force to overwrite.'
  echo '       For .mcp.json and .claude/settings.json, merge the entries rather than overwriting.'
fi
cat <<'EOF'

Next steps (in the target repository):
  1. cp .claude/settings.local.example.json .claude/settings.local.json and fill in your values
  2. scripts/check-claude-setup.sh
  3. claude   ->  trust the folder, approve the MCP servers, then run /agents and /mcp
  4. Review the changes with git status and commit them through a pull request
EOF
