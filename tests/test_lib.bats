#!/usr/bin/env bats
# Run: bats tests/    (requires bats-core: brew install bats-core)

setup() {
  SKILL_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/.." && pwd)"
  source "$SKILL_DIR/scripts/lib.sh"
}

@test "lib: SKILL_DIR self-locates correctly" {
  [ -d "$SKILL_DIR/scripts" ]
  [ -f "$SKILL_DIR/SKILL.md" ]
}

@test "lib: OS_KIND is detected" {
  [ -n "$OS_KIND" ]
}

@test "lib: detect_pkg_mgr sets PKG_MGR and PKG_INSTALL" {
  detect_pkg_mgr
  [ -n "$PKG_MGR" ]
}

@test "lib: pkg_name maps gh correctly per package manager" {
  PKG_MGR="brew";   [ "$(pkg_name gh)" = "gh" ]
  PKG_MGR="apt";    [ "$(pkg_name gh)" = "gh" ]
  PKG_MGR="pacman"; [ "$(pkg_name gh)" = "github-cli" ]
}

@test "lib: obsidian_config_path returns OS-appropriate path" {
  path="$(obsidian_config_path)"
  case "$OS_KIND" in
    Darwin) [[ "$path" == *"Library/Application Support/obsidian"* ]] ;;
    Linux)  [[ "$path" == *"/obsidian/obsidian.json" ]] ;;
  esac
}

@test "lib: sed_inplace edits and cleans .bak" {
  tmp="$(mktemp)"
  echo "hello world" > "$tmp"
  sed_inplace "$tmp" -e "s/world/bats/"
  [ "$(cat "$tmp")" = "hello bats" ]
  [ ! -f "$tmp.bak" ]   # 不留 .bak
  rm "$tmp"
}
