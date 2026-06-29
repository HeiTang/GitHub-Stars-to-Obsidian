#!/usr/bin/env bash
# Usage: write_note.sh <repo_json_path> <classification_json_path>
#   classification: { "format": "...", "platforms": [...], "topics": [...], "summary_zh": "..." }

set -euo pipefail
source "$(dirname "$0")/lib.sh"
load_config

REPO_JSON="$1"
CLASS_JSON="$2"
TODAY=$(date -u +%Y-%m-%d)

full=$(jq -r '.repo.full_name' "$REPO_JSON")
owner=${full%%/*}
name=${full##*/}
name_safe=$(printf "%s" "$name" | tr ':<>"|?*\\' '-------')

mkdir -p "$REPOS_DIR/$owner"

yaml=$(jq -r --slurpfile c "$CLASS_JSON" --arg today "$TODAY" '
  $c[0] as $meta
  | {
      repo: .repo.full_name,
      repo_id: .repo.id,
      schema_version: 2,
      url: .repo.html_url,
      owner: (.repo.full_name | split("/") | .[0]),
      language: (.repo.language // ""),
      format: $meta.format,
      platforms: $meta.platforms,
      topics: $meta.topics,
      summary_zh: $meta.summary_zh,
      stars: .repo.stargazers_count,
      license: (.repo.license.spdx_id // ""),
      archived: .repo.archived,
      homepage: (.repo.homepage // ""),
      gh_topics: (.repo.topics // []),
      last_pushed: .repo.pushed_at[:10],
      starred_at: .starred_at[:10],
      synced_at: $today,
      status: "triaging",
      priority: 0,
      tags: ["github-star"]
    }
  | to_entries | map(
    if (.value | type) == "array" then
      "\(.key): [\(.value | map("\"\(.)\"") | join(", "))]"
    elif (.value | type) == "boolean" or (.value | type) == "number" then
      "\(.key): \(.value)"
    else
      "\(.key): \"\(.value | tostring | gsub("\""; "\\\""))\""
    end
  ) | join("\n")
' "$REPO_JSON")

desc=$(jq -r '.repo.description // ""' "$REPO_JSON")
szh=$(jq -r '.summary_zh' "$CLASS_JSON")
url=$(jq -r '.repo.html_url' "$REPO_JSON")

cat > "$REPOS_DIR/$owner/$name_safe.md" <<MD
---
$yaml
---

# [$full]($url)

> $desc

## 中文摘要
$szh

## 為什麼 Star
- [ ] 待補

## 相關
-
MD

echo "wrote: $REPOS_DIR/$owner/$name_safe.md"
