#!/usr/bin/env bash
# Usage:
#   init.sh setup       — 互動式建立 config.json
#   init.sh             — 把 templates/* 拷到 vault（不覆蓋既有）
#   init.sh --force     — 強制覆蓋既有檔
#   init.sh --diff      — 印出 template vs vault 的 diff

set -euo pipefail
source "$(dirname "$0")/lib.sh"   # 取得 SKILL_DIR
CONFIG="${GITHUB_STARS_CONFIG:-$SKILL_DIR/config.json}"

# ===== setup 互動模式 =====
if [[ "${1:-}" == "setup" ]]; then
  echo "=== github-stars-to-obsidian setup ==="
  echo "Config 將寫入: $CONFIG"
  echo ""

  # 嘗試從 gh CLI 抓現有 user
  DEFAULT_GH=""
  if command -v gh >/dev/null 2>&1; then
    DEFAULT_GH=$(gh api user --jq .login 2>/dev/null || true)
  fi

  # 嘗試從 obsidian config 抓 vault（依 OS 找路徑）
  DEFAULT_VAULT=""
  OBS_CONF="$(obsidian_config_path)"
  if [[ -n "$OBS_CONF" && -f "$OBS_CONF" ]]; then
    DEFAULT_VAULT=$(jq -r '.vaults | to_entries | map(select(.value.open == true)) | .[0].value.path // empty' "$OBS_CONF" 2>/dev/null || true)
  fi

  read -p "GitHub username${DEFAULT_GH:+ [$DEFAULT_GH]}: " GU
  GU="${GU:-$DEFAULT_GH}"
  [[ -n "$GU" ]] || { echo "ERROR: github_user 必填"; exit 1; }

  read -p "Vault root path${DEFAULT_VAULT:+ [$DEFAULT_VAULT]}: " VP
  VP="${VP:-$DEFAULT_VAULT}"
  [[ -d "$VP" ]] || { echo "ERROR: $VP 不是目錄"; exit 1; }

  read -p "Notes subpath [03_Resources/GitHub Stars]: " SP
  SP="${SP:-03_Resources/GitHub Stars}"

  read -p "Hub filename [toolbox.md]: " HF
  HF="${HF:-toolbox.md}"

  mkdir -p "$(dirname "$CONFIG")"
  jq -n --arg u "$GU" --arg v "$VP" --arg s "$SP" --arg h "$HF" '
    {github_user: $u, vault_path: $v, notes_subpath: $s, hub_filename: $h}
  ' > "$CONFIG"
  echo ""
  echo "wrote: $CONFIG"
  cat "$CONFIG"
  echo ""
  echo "=== 接著跑 preflight 看看還缺什麼 ==="
  bash "$SKILL_DIR/scripts/check.sh" || true
  echo ""
  echo "→ 全綠後執行: bash $0    （把 toolbox.md scaffold 進 vault）"
  exit 0
fi

# ===== 安裝模式（需 config）=====
load_config

TARGET="$VAULT_PATH/$NOTES_SUBPATH"
FORCE=0
SHOW_DIFF=0
QUIET_DIFF=0
case "${1:-}" in
  --force)      FORCE=1 ;;
  --diff)       SHOW_DIFF=1 ;;
  --diff-quiet) QUIET_DIFF=1 ;;   # 不印 diff，僅以 exit code 表示有無差異
esac

mkdir -p "$REPOS_DIR"
echo "vault target: $TARGET"
echo ""

for f in "$HUB_FILE"; do
  src="$SKILL_DIR/templates/$f"
  dst="$TARGET/$f"
  [[ -f "$src" ]] || { echo "WARN: template missing: $src"; continue; }

  # 生成「替換後的 template」到暫存（substitute placeholders）
  tmp=$(mktemp)
  sed "s|__REPOS_PATH__|$NOTES_SUBPATH/repos|g" "$src" > "$tmp"

  if [[ $SHOW_DIFF -eq 1 ]]; then
    if [[ -f "$dst" ]]; then
      echo "--- diff: $f ---"
      diff -u "$dst" "$tmp" || true
    else
      echo "$f: vault 無此檔（template 即新內容）"
    fi
    rm "$tmp"
    continue
  fi

  if [[ $QUIET_DIFF -eq 1 ]]; then
    if [[ -f "$dst" ]]; then
      diff -q "$dst" "$tmp" >/dev/null 2>&1 || HAS_DIFF=1
    else
      HAS_DIFF=1
    fi
    rm "$tmp"
    continue
  fi

  if [[ -f "$dst" && $FORCE -eq 0 ]]; then
    echo "exists, skip:    $f   （--force 覆寫；--diff 看差異）"
  else
    cp "$tmp" "$dst"
    echo "$([ $FORCE -eq 1 ] && echo overwrote || echo created):    $f"
  fi
  rm "$tmp"
done

# quiet diff: 用 exit code 表達有無差異
if [[ $QUIET_DIFF -eq 1 ]]; then
  [[ "${HAS_DIFF:-0}" -eq 1 ]] && exit 1 || exit 0
fi
