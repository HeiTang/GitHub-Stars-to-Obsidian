#!/usr/bin/env bash
# Usage: reclassify.sh <owner/repo>
# 印出 repo 現有分類 + GitHub 最新資料 + README 摘要，
# 讓 Claude 看完重新給一份 classification JSON，再呼叫 apply_classification.sh

set -euo pipefail
source "$(dirname "$0")/lib.sh"
load_config

FULL="$1"
owner=${FULL%%/*}
name=${FULL##*/}
name_safe=$(printf "%s" "$name" | tr ':<>"|?*\\' '-------')
file="$REPOS_DIR/$owner/$name_safe.md"

[[ -f "$file" ]] || { echo "ERROR: $file not found" >&2; exit 1; }

# 抽現有分類
current=$(awk '
  /^format:/     { print; got_f=1 }
  /^platforms:/  { print; got_p=1 }
  /^topics:/     { print; got_t=1 }
  /^summary_zh:/ { print; got_s=1 }
  got_f && got_p && got_t && got_s { exit }
' "$file")

# 抓 GitHub 最新 + README 開頭
gh_data=$(gh api "repos/$FULL" --jq '{description, language, stargazers_count, topics, homepage, archived}' 2>/dev/null)
readme=$(gh api "repos/$FULL/readme" --jq '.content' 2>/dev/null | base64 -d 2>/dev/null | head -50 | head -c 1500)

cat <<EOF
=== Current classification ===
$current

=== GitHub latest ===
$gh_data

=== README excerpt ===
$readme

---
請 Claude 依此資訊重新給分類，寫成 JSON 存到 /tmp/cls_reclassify.json，再執行：
  bash $SKILL_DIR/scripts/apply_classification.sh $FULL /tmp/cls_reclassify.json
EOF
