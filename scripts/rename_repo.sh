#!/usr/bin/env bash
# Usage: rename_repo.sh <repo_json_path>
# 處理 repo 改名：
#   1. 用 repo_id 找到 vault 內舊檔
#   2. 改 frontmatter (repo / url / owner)
#   3. 把檔案移到 <new_owner>/<new_name>.md
#   4. 保留 user 編輯的所有欄位（topics / status / priority / body）

set -euo pipefail
source "$(dirname "$0")/lib.sh"
load_config

REPO_JSON="$1"
TODAY=$(date -u +%Y-%m-%d)

new_id=$(jq -r '.repo.id' "$REPO_JSON")
new_full=$(jq -r '.repo.full_name' "$REPO_JSON")
new_url=$(jq -r '.repo.html_url' "$REPO_JSON")
new_owner=${new_full%%/*}
new_name=${new_full##*/}
new_name_safe=$(printf "%s" "$new_name" | tr ':<>"|?*\\' '-------')

# Find existing file by repo_id (scan all .md, match repo_id)
old_file=$(grep -rl "^repo_id: $new_id$" "$REPOS_DIR" --include="*.md" 2>/dev/null | head -1)
if [[ -z "$old_file" ]]; then
  echo "ERROR: no file with repo_id=$new_id found" >&2
  exit 1
fi

old_full=$(awk '/^repo:/ {gsub(/^repo: *"?|"? *$/, ""); print; exit}' "$old_file")
echo "renaming: $old_full → $new_full"

new_dir="$REPOS_DIR/$new_owner"
new_file="$new_dir/$new_name_safe.md"

# Update frontmatter fields in old file first
sed_inplace "$old_file" \
  -e "s|^repo: .*|repo: \"$new_full\"|" \
  -e "s|^url: .*|url: \"$new_url\"|" \
  -e "s|^owner: .*|owner: \"$new_owner\"|" \
  -e "s|^synced_at: .*|synced_at: \"$TODAY\"|"

# Move file
mkdir -p "$new_dir"
mv "$old_file" "$new_file"

# Cleanup empty old owner dir
old_dir=$(dirname "$old_file")
rmdir "$old_dir" 2>/dev/null || true

echo "moved: $new_file"
