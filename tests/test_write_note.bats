#!/usr/bin/env bats

setup() {
  SKILL_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
  TEST_VAULT="$(mktemp -d)"
  TEST_CONFIG="$TEST_VAULT/config.json"

  # Fake config
  cat > "$TEST_CONFIG" <<EOF
{
  "github_user": "test-user",
  "vault_path": "$TEST_VAULT",
  "notes_subpath": "stars",
  "hub_filename": "toolbox.md"
}
EOF

  mkdir -p "$TEST_VAULT/stars/repos"
  export GITHUB_STARS_CONFIG="$TEST_CONFIG"

  # Fake repo data + classification
  REPO_JSON="$(mktemp)"
  cat > "$REPO_JSON" <<EOF
{
  "starred_at": "2026-06-29T00:00:00Z",
  "repo": {
    "full_name": "test/repo",
    "id": 12345,
    "html_url": "https://github.com/test/repo",
    "language": "Python",
    "stargazers_count": 99,
    "license": {"spdx_id": "MIT"},
    "archived": false,
    "homepage": null,
    "topics": ["test"],
    "pushed_at": "2026-06-29T00:00:00Z",
    "description": "test repo"
  }
}
EOF
  CLS_JSON="$(mktemp)"
  cat > "$CLS_JSON" <<EOF
{"format":"CLI Tool","platforms":["macOS"],"topics":["Productivity"],"summary_zh":"測試"}
EOF
}

teardown() {
  rm -rf "$TEST_VAULT"
  rm -f "$REPO_JSON" "$CLS_JSON"
}

@test "write_note: 寫出檔含必要欄位" {
  run bash "$SKILL_DIR/scripts/write_note.sh" "$REPO_JSON" "$CLS_JSON"
  [ "$status" -eq 0 ]

  file="$TEST_VAULT/stars/repos/test/repo.md"
  [ -f "$file" ]
  grep -q '^repo: "test/repo"$'       "$file"
  grep -q '^repo_id: 12345$'          "$file"
  grep -q '^schema_version: 2$'       "$file"
  grep -q '^format: "CLI Tool"$'      "$file"
  grep -q '^topics: \["Productivity"\]$' "$file"
  grep -q '^gh_topics: \["test"\]$'   "$file"
  grep -q '^status: "triaging"$'      "$file"
  grep -q '^priority: 0$'             "$file"
}
