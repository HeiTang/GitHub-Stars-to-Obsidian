#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"
load_config

# 鎖：避免併發 sync 撞車（mkdir 是 POSIX atomic，macOS/Linux 通用）
LOCK_DIR="/tmp/github-stars-to-obsidian.lock.d"
if ! mkdir "$LOCK_DIR" 2>/dev/null; then
  echo "ERROR: 另一個 sync 正在跑（$LOCK_DIR 已存在）。如確認沒在跑，執行 'rmdir $LOCK_DIR' 後再試。" >&2
  exit 1
fi
trap "rmdir '$LOCK_DIR' 2>/dev/null" EXIT

# Rate limit 預檢
RL=$(gh api rate_limit --jq '.resources.core.remaining' 2>/dev/null || echo "0")
RL_RESET=$(gh api rate_limit --jq '.resources.core.reset' 2>/dev/null || echo "0")
if [[ $RL -lt 100 ]]; then
  RESET_TIME=$(date -r "$RL_RESET" "+%H:%M:%S" 2>/dev/null || echo "unknown")
  echo "⚠️  gh rate limit 低 ($RL remaining)；reset at $RESET_TIME" >&2
  if [[ $RL -lt 10 ]]; then
    echo "ERROR: rate limit 過低，可能無法完成 fetch" >&2
    exit 1
  fi
fi

gh api -H "Accept: application/vnd.github.star+json" \
  "/users/$GH_USER/starred?per_page=100" --paginate \
  | jq -s 'add' > /tmp/stars.json

echo "fetched $(jq length /tmp/stars.json) stars for $GH_USER (rate remaining: $RL)"
