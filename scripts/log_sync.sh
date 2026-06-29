#!/usr/bin/env bash
# Usage: log_sync.sh
# 讀 /tmp/sync_*.json 算 NEW/RENAMED/STALE/REMOVED 與 format 分布，
# prepend 到 <vault>/<notes_subpath>/_sync_log.md（新的在上）

set -euo pipefail
source "$(dirname "$0")/lib.sh"
load_config

LOG="$VAULT_PATH/$NOTES_SUBPATH/_sync_log.md"
TS=$(date -u "+%Y-%m-%d %H:%M:%S UTC")

# 各類數量
NEW=$(jq length /tmp/sync_new.json 2>/dev/null || echo 0)
RENAMED=$(jq length /tmp/sync_renamed.json 2>/dev/null || echo 0)
STALE=$(jq length /tmp/sync_stale.json 2>/dev/null || echo 0)
REMOVED=$(wc -l < /tmp/sync_removed.txt 2>/dev/null | tr -d ' ')
[[ -z "$REMOVED" ]] && REMOVED=0

# NEW 的 format 分布（從 vault 內最近寫入的檔讀）
NEW_FORMATS=""
if [[ $NEW -gt 0 ]]; then
  NEW_FORMATS=$(jq -r '.[] | .repo.full_name' /tmp/sync_new.json | while read full; do
    owner=${full%%/*}
    name=${full##*/}
    name_safe=$(printf "%s" "$name" | tr ':<>"|?*\\' '-------')
    f="$REPOS_DIR/$owner/$name_safe.md"
    [[ -f "$f" ]] && awk '/^format:/ {gsub(/^format: *"?|"? *$/, ""); print; exit}' "$f"
  done | sort | uniq -c | sort -rn | awk '{printf "%s×%d ", $2, $1}')
fi

# RENAMED 的 old → new
RENAMED_LINES=""
if [[ $RENAMED -gt 0 ]]; then
  RENAMED_LINES=$(jq -r '.[] | "  - " + .repo.full_name + " (id=\(.repo.id))"' /tmp/sync_renamed.json)
fi

# REMOVED 的 repo
REMOVED_LINES=""
if [[ $REMOVED -gt 0 ]]; then
  REMOVED_LINES=$(awk '{print "  - " $0}' /tmp/sync_removed.txt)
fi

# 組 entry
ENTRY=$(cat <<EOF
## $TS

- **NEW**: $NEW${NEW_FORMATS:+    ($NEW_FORMATS)}
- **RENAMED**: $RENAMED
- **STALE**: $STALE
- **REMOVED**: $REMOVED
${RENAMED_LINES:+
### Renamed
$RENAMED_LINES
}
${REMOVED_LINES:+
### Removed
$REMOVED_LINES
}
EOF
)

# Prepend：第一次建立 vs 追加
if [[ ! -f "$LOG" ]]; then
  cat > "$LOG" <<EOF
---
title: GitHub Stars Sync Log
---

# Sync Log

$ENTRY
EOF
else
  # 在 "# Sync Log" 行之後插入新 entry
  awk -v entry="$ENTRY" '
    /^# Sync Log$/ {
      print
      print ""
      print entry
      next
    }
    { print }
  ' "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
fi

echo "log appended: $LOG"
