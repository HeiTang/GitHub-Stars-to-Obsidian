#!/usr/bin/env bash
# Usage: update_stale.sh <repo_json_path>
# 只更新統計欄位：stars / last_pushed / archived / language / gh_topics / synced_at
# 保留：format / platforms / topics / summary_zh / status / priority / starred_at / body

set -euo pipefail
source "$(dirname "$0")/lib.sh"
load_config

REPO_JSON="$1"
TODAY=$(date -u +%Y-%m-%d)

full=$(jq -r '.repo.full_name' "$REPO_JSON")
owner=${full%%/*}
name=${full##*/}
name_safe=$(printf "%s" "$name" | tr ':<>"|?*\\' '-------')
file="$REPOS_DIR/$owner/$name_safe.md"

[[ -f "$file" ]] || { echo "ERROR: $file not found"; exit 1; }

stars=$(jq -r '.repo.stargazers_count' "$REPO_JSON")
last_pushed=$(jq -r '.repo.pushed_at[:10]' "$REPO_JSON")
archived=$(jq -r '.repo.archived' "$REPO_JSON")
language=$(jq -r '.repo.language // ""' "$REPO_JSON")
topics=$(jq -r '.repo.topics // [] | map("\"\(.)\"") | join(", ")' "$REPO_JSON")

language_esc=$(printf "%s" "$language" | sed 's/[\&/]/\\&/g')

sed_inplace "$file" \
  -e "s/^stars: .*/stars: $stars/" \
  -e "s/^last_pushed: .*/last_pushed: \"$last_pushed\"/" \
  -e "s/^archived: .*/archived: $archived/" \
  -e "s/^language: .*/language: \"$language_esc\"/" \
  -e "s/^gh_topics: .*/gh_topics: [$topics]/" \
  -e "s/^synced_at: .*/synced_at: \"$TODAY\"/"

echo "updated: $file"
