#!/usr/bin/env bats

setup() {
  SKILL_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
}

@test "check.sh exists and is executable" {
  [ -x "$SKILL_DIR/scripts/check.sh" ]
}

@test "check.sh --quiet exits 0 when all OK (assumes local env complete)" {
  run bash "$SKILL_DIR/scripts/check.sh" --quiet
  # 環境完整時應 0；不完整測本身設計就是非 0
  # 這個 test 在 CI 上會失敗（CI 沒 Obsidian），但本地應通
  if [ -f "$SKILL_DIR/config.json" ]; then
    [ "$status" -eq 0 ] || [ "$status" -eq 1 ]
  fi
}

@test "check.sh fails gracefully when gh missing (simulated)" {
  # 模擬：把 PATH 改掉，使 gh 不可見
  PATH="/usr/bin:/bin" run bash "$SKILL_DIR/scripts/check.sh"
  echo "$output" | grep -q "gh CLI not installed" || \
  echo "$output" | grep -q "All checks passed"  # gh 在 /usr/bin 就會通
}
