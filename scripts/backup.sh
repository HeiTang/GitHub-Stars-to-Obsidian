#!/usr/bin/env bash
# 在 vault 內建一份 repos.bak.<timestamp> snapshot
# 保留最近 N 份（預設 5），舊的自動刪
# Usage: backup.sh [keep_n]

set -euo pipefail
source "$(dirname "$0")/lib.sh"
load_config

KEEP="${1:-5}"
TS=$(date -u +%Y%m%d_%H%M%S)
SNAP="$VAULT_PATH/$NOTES_SUBPATH/.backups/repos.bak.$TS"

mkdir -p "$(dirname "$SNAP")"
cp -R "$REPOS_DIR" "$SNAP"
echo "backed up: $SNAP"

# 清理舊 snapshot
ls -1dt "$VAULT_PATH/$NOTES_SUBPATH/.backups/repos.bak."* 2>/dev/null \
  | tail -n +$((KEEP + 1)) \
  | while read -r old; do
      rm -rf "$old"
      echo "pruned: $old"
    done
