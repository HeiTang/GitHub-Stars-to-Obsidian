#!/usr/bin/env bash
# Diff vault 與 API：用 repo_id 為主鍵，偵測 RENAMED
# 輸出：
#   /tmp/sync_new.json     - 新 star（vault 沒有此 id）
#   /tmp/sync_stale.json   - pushed 更新（id 同、full_name 同）
#   /tmp/sync_renamed.json - repo 改名（id 同、full_name 異）
#   /tmp/sync_removed.txt  - 已 unstar（vault 有但 API 沒有此 id）

set -euo pipefail
source "$(dirname "$0")/lib.sh"
load_config

[[ -f /tmp/stars.json ]] || { echo "ERROR: /tmp/stars.json missing — run fetch.sh first" >&2; exit 1; }
[[ -d "$REPOS_DIR" ]]    || { echo "ERROR: $REPOS_DIR missing (run init.sh)" >&2; exit 1; }

# Vault state: id<TAB>full_name<TAB>last_pushed
find "$REPOS_DIR" -mindepth 2 -maxdepth 2 -name "*.md" -print0 \
| while IFS= read -r -d '' f; do
    id=$(awk '/^repo_id:/ {gsub(/^repo_id: */, ""); print; exit}' "$f")
    full=$(awk '/^repo:/ {gsub(/^repo: *"?|"? *$/, ""); print; exit}' "$f")
    pushed=$(awk '/^last_pushed:/ {gsub(/^last_pushed: *"?|"? *$/, ""); print; exit}' "$f")
    [[ -n "$id" && -n "$full" ]] && printf "%s\t%s\t%s\n" "$id" "$full" "$pushed"
done | sort -k1,1 > /tmp/vault_state.tsv

# API state: id<TAB>full_name<TAB>last_pushed
jq -r '.[] | [.repo.id, .repo.full_name, .repo.pushed_at[:10]] | @tsv' /tmp/stars.json \
  | sort -k1,1 > /tmp/api_state.tsv

# NEW: api ids not in vault
join -t $'\t' -v 2 /tmp/vault_state.tsv /tmp/api_state.tsv | cut -f1 > /tmp/new_ids.txt

# REMOVED: vault ids not in api
join -t $'\t' -v 1 /tmp/vault_state.tsv /tmp/api_state.tsv \
  | awk -F'\t' '{print $2}' > /tmp/sync_removed.txt   # 印 full_name 讓 mark_removed 用

# Common ids: split into STALE / RENAMED
join -t $'\t' /tmp/vault_state.tsv /tmp/api_state.tsv \
  | awk -F'\t' '
    {
      id=$1; vault_full=$2; vault_pushed=$3; api_full=$4; api_pushed=$5
      if (vault_full != api_full)         print id > "/tmp/renamed_ids.txt"
      else if (api_pushed > vault_pushed) print id > "/tmp/stale_ids.txt"
    }
  '
touch /tmp/stale_ids.txt /tmp/renamed_ids.txt

# Materialize JSON
jq --slurpfile ids <(jq -Rs 'split("\n") | map(select(length > 0) | tonumber)' /tmp/new_ids.txt) '
  [.[] | select(.repo.id as $i | $ids[0] | index($i))]
' /tmp/stars.json > /tmp/sync_new.json

jq --slurpfile ids <(jq -Rs 'split("\n") | map(select(length > 0) | tonumber)' /tmp/stale_ids.txt) '
  [.[] | select(.repo.id as $i | $ids[0] | index($i))]
' /tmp/stars.json > /tmp/sync_stale.json

jq --slurpfile ids <(jq -Rs 'split("\n") | map(select(length > 0) | tonumber)' /tmp/renamed_ids.txt) '
  [.[] | select(.repo.id as $i | $ids[0] | index($i))]
' /tmp/stars.json > /tmp/sync_renamed.json

echo "NEW:     $(jq length /tmp/sync_new.json)"
echo "RENAMED: $(jq length /tmp/sync_renamed.json)"
echo "STALE:   $(jq length /tmp/sync_stale.json)"
echo "REMOVED: $(wc -l < /tmp/sync_removed.txt | tr -d ' ')"
echo ""
echo "Outputs:"
echo "  /tmp/sync_new.json"
echo "  /tmp/sync_renamed.json"
echo "  /tmp/sync_stale.json"
echo "  /tmp/sync_removed.txt"
