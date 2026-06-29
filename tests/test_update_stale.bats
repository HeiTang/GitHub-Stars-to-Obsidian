#!/usr/bin/env bats

setup() {
  SKILL_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
  TEST_VAULT="$(mktemp -d)"
  TEST_CONFIG="$TEST_VAULT/config.json"
  cat > "$TEST_CONFIG" <<EOF
{ "github_user": "x", "vault_path": "$TEST_VAULT", "notes_subpath": "stars", "hub_filename": "toolbox.md" }
EOF
  export GITHUB_STARS_CONFIG="$TEST_CONFIG"

  # 寫一個帶 user 編輯欄位的檔
  mkdir -p "$TEST_VAULT/stars/repos/test"
  cat > "$TEST_VAULT/stars/repos/test/repo.md" <<EOF
---
repo: "test/repo"
repo_id: 99
schema_version: 2
url: "https://github.com/test/repo"
owner: "test"
language: "Python"
format: "CLI Tool"
platforms: ["macOS"]
topics: ["UserEdited"]
summary_zh: "用戶手寫摘要"
stars: 10
license: "MIT"
archived: false
homepage: ""
gh_topics: ["old"]
last_pushed: "2025-01-01"
starred_at: "2024-01-01"
synced_at: "2025-01-01"
status: "keep"
priority: 2
tags: ["github-star"]
---

# body 不該被動
EOF

  REPO_JSON="$(mktemp)"
  cat > "$REPO_JSON" <<EOF
{
  "repo": {
    "full_name": "test/repo",
    "stargazers_count": 200,
    "license": {"spdx_id": "MIT"},
    "archived": false,
    "language": "Python",
    "topics": ["new-topic"],
    "pushed_at": "2026-06-29T00:00:00Z"
  }
}
EOF
}

teardown() {
  rm -rf "$TEST_VAULT"
  rm -f "$REPO_JSON"
}

@test "update_stale: 更新 stats 但保留 user 欄位" {
  run bash "$SKILL_DIR/scripts/update_stale.sh" "$REPO_JSON"
  [ "$status" -eq 0 ]

  file="$TEST_VAULT/stars/repos/test/repo.md"

  # 應被更新
  grep -q '^stars: 200$'              "$file"
  grep -q '^last_pushed: "2026-06-29"$' "$file"
  grep -q '^gh_topics: \["new-topic"\]$' "$file"

  # 不該被動（user editable）
  grep -q '^format: "CLI Tool"$'       "$file"
  grep -q '^topics: \["UserEdited"\]$' "$file"
  grep -q '^summary_zh: "用戶手寫摘要"$' "$file"
  grep -q '^status: "keep"$'           "$file"
  grep -q '^priority: 2$'              "$file"
  grep -q "^# body 不該被動$"          "$file"
}
