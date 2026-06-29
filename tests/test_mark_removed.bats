#!/usr/bin/env bats

setup() {
  SKILL_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
  TEST_VAULT="$(mktemp -d)"
  cat > "$TEST_VAULT/config.json" <<EOF
{ "github_user": "x", "vault_path": "$TEST_VAULT", "notes_subpath": "stars", "hub_filename": "toolbox.md" }
EOF
  export GITHUB_STARS_CONFIG="$TEST_VAULT/config.json"

  mkdir -p "$TEST_VAULT/stars/repos/test"
  cat > "$TEST_VAULT/stars/repos/test/repo.md" <<EOF
---
repo: "test/repo"
archived: false
synced_at: "2025-01-01"
---

body
EOF
}

teardown() { rm -rf "$TEST_VAULT"; }

@test "mark_removed: 加 unstarred + unstarred_at，不刪檔" {
  run bash "$SKILL_DIR/scripts/mark_removed.sh" "test/repo"
  [ "$status" -eq 0 ]

  file="$TEST_VAULT/stars/repos/test/repo.md"
  [ -f "$file" ]   # 不刪
  grep -q '^unstarred: true$' "$file"
  grep -q '^unstarred_at:' "$file"
}

@test "mark_removed: idempotent（再跑一次不會重複加）" {
  bash "$SKILL_DIR/scripts/mark_removed.sh" "test/repo"
  bash "$SKILL_DIR/scripts/mark_removed.sh" "test/repo"

  file="$TEST_VAULT/stars/repos/test/repo.md"
  count=$(grep -c '^unstarred: true$' "$file")
  [ "$count" -eq 1 ]
}
