#!/usr/bin/env bash
# Usage: apply_classification.sh <owner/repo> <classification_json>
# 只更新 format / platforms / topics / summary_zh 四欄，body 不動

set -euo pipefail
source "$(dirname "$0")/lib.sh"
load_config

FULL="$1"
CLASS_JSON="$2"
owner=${FULL%%/*}
name=${FULL##*/}
name_safe=$(printf "%s" "$name" | tr ':<>"|?*\\' '-------')
file="$REPOS_DIR/$owner/$name_safe.md"

[[ -f "$file" ]] || { echo "ERROR: $file not found" >&2; exit 1; }

format=$(jq -r '.format'    "$CLASS_JSON")
platforms=$(jq -r '.platforms | map("\"\(.)\"") | join(", ")' "$CLASS_JSON")
topics=$(jq -r '.topics    | map("\"\(.)\"") | join(", ")' "$CLASS_JSON")
summary=$(jq -r '.summary_zh' "$CLASS_JSON" | sed 's/[\&/]/\\&/g')

sed_inplace "$file" \
  -e "s/^format: .*/format: \"$format\"/" \
  -e "s/^platforms: .*/platforms: [$platforms]/" \
  -e "s/^topics: .*/topics: [$topics]/" \
  -e "s/^summary_zh: .*/summary_zh: \"$summary\"/"

echo "reclassified: $file"
