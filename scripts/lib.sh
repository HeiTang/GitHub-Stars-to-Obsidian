#!/usr/bin/env bash
# 共用變數與函式
# 載入後可用：
#   SKILL_DIR
#   OS_KIND (Darwin / Linux / ...)
#   PKG_MGR / PKG_INSTALL (after detect_pkg_mgr)
#   load_config → GH_USER / VAULT_PATH / NOTES_SUBPATH / HUB_FILE / REPOS_DIR / HUB_PATH

# Self-locate
SKILL_DIR="${SKILL_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

# OS detection
OS_KIND="$(uname -s)"

# Package manager detection
detect_pkg_mgr() {
  if   command -v brew    >/dev/null 2>&1; then PKG_MGR="brew";   PKG_INSTALL="brew install"
  elif command -v apt-get >/dev/null 2>&1; then PKG_MGR="apt";    PKG_INSTALL="sudo apt-get install -y"
  elif command -v dnf     >/dev/null 2>&1; then PKG_MGR="dnf";    PKG_INSTALL="sudo dnf install -y"
  elif command -v pacman  >/dev/null 2>&1; then PKG_MGR="pacman"; PKG_INSTALL="sudo pacman -S --noconfirm"
  elif command -v zypper  >/dev/null 2>&1; then PKG_MGR="zypper"; PKG_INSTALL="sudo zypper install -y"
  elif command -v apk     >/dev/null 2>&1; then PKG_MGR="apk";    PKG_INSTALL="sudo apk add"
  else                                          PKG_MGR="?";      PKG_INSTALL=""
  fi
}

# Package name per package manager（多數一致，但 gh 在 pacman 叫 github-cli）
pkg_name() {
  local pkg="$1"
  case "$pkg" in
    gh)
      [[ "$PKG_MGR" == "pacman" ]] && echo "github-cli" || echo "gh" ;;
    *)
      echo "$pkg" ;;
  esac
}

# Obsidian config path（依 OS）
obsidian_config_path() {
  case "$OS_KIND" in
    Darwin)
      echo "$HOME/Library/Application Support/obsidian/obsidian.json" ;;
    Linux)
      # 標準 → flatpak → snap
      local candidates=(
        "$HOME/.config/obsidian/obsidian.json"
        "$HOME/.var/app/md.obsidian.Obsidian/config/obsidian/obsidian.json"
        "$HOME/snap/obsidian/current/.config/obsidian/obsidian.json"
      )
      for p in "${candidates[@]}"; do
        [[ -f "$p" ]] && { echo "$p"; return; }
      done
      echo "$HOME/.config/obsidian/obsidian.json"   # default guess
      ;;
    MINGW*|MSYS*|CYGWIN*)
      echo "$APPDATA/obsidian/obsidian.json" ;;
    *)
      echo "" ;;
  esac
}

# 跨平台 sed 就地編輯：sed -i.bak ... 對 BSD 與 GNU 都通
# Usage: sed_inplace <file> -e EXPR [-e EXPR ...]
sed_inplace() {
  local file="$1"; shift
  sed -i.bak "$@" "$file" && rm "$file.bak"
}

load_config() {
  local CONFIG="${GITHUB_STARS_CONFIG:-$SKILL_DIR/config.json}"
  if [[ ! -f "$CONFIG" ]]; then
    cat >&2 <<EOF
ERROR: github-stars-to-obsidian config not found at:
  $CONFIG

請執行下列任一：
  bash $SKILL_DIR/scripts/init.sh setup
  或在 Claude Code 對話內輸入：「設定 github-stars-to-obsidian」

EOF
    return 1
  fi
  GH_USER=$(jq -r '.github_user // ""'           "$CONFIG")
  VAULT_PATH=$(jq -r '.vault_path // ""'         "$CONFIG")
  NOTES_SUBPATH=$(jq -r '.notes_subpath // "03_Resources/GitHub Stars"' "$CONFIG")
  HUB_FILE=$(jq -r '.hub_filename // "toolbox.md"' "$CONFIG")
  REPOS_DIR="$VAULT_PATH/$NOTES_SUBPATH/repos"
  HUB_PATH="$VAULT_PATH/$NOTES_SUBPATH/$HUB_FILE"

  if [[ -z "$GH_USER" || -z "$VAULT_PATH" ]]; then
    echo "ERROR: config 缺 github_user 或 vault_path: $CONFIG" >&2
    return 1
  fi
  if [[ ! -d "$VAULT_PATH" ]]; then
    echo "ERROR: vault_path 不存在: $VAULT_PATH" >&2
    return 1
  fi
}
