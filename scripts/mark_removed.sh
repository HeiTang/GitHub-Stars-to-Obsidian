#!/usr/bin/env bash
# Usage: mark_removed.sh <owner/repo>
# 在 frontmatter 加 unstarred: true + unstarred_at，不刪檔

set -euo pipefail
source "$(dirname "$0")/lib.sh"
load_config

FULL="$1"
TODAY=$(date -u +%Y-%m-%d)

owner=${FULL%%/*}
name=${FULL##*/}
name_safe=$(printf "%s" "$name" | tr ':<>"|?*\\' '-------')
file="$REPOS_DIR/$owner/$name_safe.md"

[[ -f "$file" ]] || { echo "WARN: $file not found, skip"; exit 0; }

if grep -q '^unstarred:' "$file"; then
  echo "already marked: $file"
  exit 0
fi

awk -v today="$TODAY" '
  /^archived:/ {
    print
    print "unstarred: true"
    print "unstarred_at: \"" today "\""
    next
  }
  { print }
' "$file" > "$file.tmp" && mv "$file.tmp" "$file"

echo "marked removed: $file"
