#!/usr/bin/env bash
# Preflight check — 檢查所有前置需求並印出修復建議
# Usage: check.sh [--quiet]    (quiet 只在有問題時印)
set -uo pipefail
source "$(dirname "$0")/lib.sh"
detect_pkg_mgr

QUIET=0
[[ "${1:-}" == "--quiet" ]] && QUIET=1

MISSING=()
SUGGESTIONS=()

ok()   { [[ $QUIET -eq 0 ]] && echo "✅ $1"; }
miss() { echo "❌ $1"; MISSING+=("$2"); SUGGESTIONS+=("$3"); }
warn() { echo "⚠️  $1"; MISSING+=("$2"); SUGGESTIONS+=("$3"); }
info() { [[ $QUIET -eq 0 ]] && echo "ℹ️  $1"; }

# 給 install 建議：用偵測到的 PKG_MGR；偵測不到給官方連結
suggest_install() {
  local pkg="$1" url="$2"
  if [[ -n "$PKG_INSTALL" ]]; then
    echo "$PKG_INSTALL $(pkg_name "$pkg")"
  else
    echo "see $url"
  fi
}

[[ $QUIET -eq 0 ]] && { echo "=== github-stars-to-obsidian preflight ==="; echo; }

# 1. OS + 套件管理
[[ $QUIET -eq 0 ]] && echo "OS: $OS_KIND  /  Package manager: $PKG_MGR"
if [[ "$PKG_MGR" == "?" && "$OS_KIND" == "Darwin" ]]; then
  info "macOS 沒裝 Homebrew，建議裝（https://brew.sh）以便自動安裝依賴"
fi

# 2. gh CLI
if command -v gh >/dev/null 2>&1; then
  ok "gh CLI installed ($(gh --version | head -1 | awk '{print $3}'))"
  if gh auth status >/dev/null 2>&1; then
    GH_LOGIN=$(gh api user --jq .login 2>/dev/null || echo "?")
    ok "gh authenticated as: $GH_LOGIN"
  else
    miss "gh not authenticated" "gh-auth" "gh auth login"
  fi
else
  miss "gh CLI not installed" "gh" "$(suggest_install gh https://cli.github.com/manual/installation)"
fi

# 3. jq
if command -v jq >/dev/null 2>&1; then
  ok "jq installed ($(jq --version))"
else
  miss "jq not installed" "jq" "$(suggest_install jq https://jqlang.github.io/jq/download/)"
fi

# 4. Config + vault checks
CONFIG="${GITHUB_STARS_CONFIG:-$SKILL_DIR/config.json}"
if [[ -f "$CONFIG" ]]; then
  ok "config.json present: $CONFIG"

  if load_config 2>/dev/null; then
    ok "vault_path exists: $VAULT_PATH"

    if [[ -d "$VAULT_PATH/.obsidian" ]]; then
      ok "Obsidian vault detected (.obsidian/)"

      DV_DIR="$VAULT_PATH/.obsidian/plugins/dataview"
      if [[ -d "$DV_DIR" ]]; then
        ok "Dataview plugin installed"

        if [[ -f "$DV_DIR/data.json" ]] && jq -e '.enableDataviewJs == true' "$DV_DIR/data.json" >/dev/null 2>&1; then
          ok "Dataview JS queries enabled"
        else
          warn "Dataview JS queries DISABLED" "dataviewjs" \
               "Obsidian → Settings → Dataview → 開 'Enable JavaScript queries' 與 'Enable inline JavaScript queries'"
        fi
      else
        miss "Dataview plugin NOT installed" "dataview-plugin" \
             "Obsidian → Settings → Community plugins → 搜 'Dataview' → Install + Enable"
      fi
    else
      warn "vault 內無 .obsidian/，可能不是 Obsidian vault" "obsidian-vault" \
           "確認 config.json 的 vault_path 指向 Obsidian vault 根目錄"
    fi

    if [[ -f "$HUB_PATH" ]]; then
      ok "hub page exists: $HUB_FILE"
    else
      warn "hub page 未建立" "hub-missing" \
           "bash $SKILL_DIR/scripts/init.sh"
    fi
  fi
else
  info "config.json 還沒設定 → bash $SKILL_DIR/scripts/init.sh setup"
fi

# Summary
echo ""
if [[ ${#MISSING[@]} -eq 0 ]]; then
  [[ $QUIET -eq 0 ]] && echo "✓ All checks passed."
  exit 0
else
  echo "=== 需要處理 ${#MISSING[@]} 項 ==="
  for i in "${!MISSING[@]}"; do
    echo "  [${MISSING[$i]}]  →  ${SUGGESTIONS[$i]}"
  done
  exit 1
fi
