#!/usr/bin/env bash
# Usage: audit.sh [--ai-only | --todo-only]
# Scans vault for quality issues:
#   1. AI-related (by gh_topics / desc) but topics 缺 AI 標籤
#   2. summary_zh 仍含 [待補]
#   3. 缺 format / repo_id / schema_version 等必欄
# Output: report to stdout, exit 0 if all clean, 1 if any issue.

set -uo pipefail
source "$(dirname "$0")/lib.sh"
load_config

FILTER="${1:-all}"
AI_KEYWORDS='llm|llms|gpt|claude|claude-code|anthropic|openai|gemini|deepseek|ollama|mistral|qwen|huggingface|langchain|autogen|crewai|langgraph|\bagent\b|agents|multi-agent|agentic|autonomous-agent|copilot|codex|\bmcp\b|model-context-protocol|chatbot|ai-agents|ai-llm|prompt-engineering'
# 真正算 AI 的 topic 白名單（user 已標其中一個 = 不再 nag）
AI_TOPICS='AI-LLM|AI-Agent|MCP|Agents|Claude|OpenAI'

ISSUES=0

if [[ "$FILTER" == "all" || "$FILTER" == "--ai-only" ]]; then
  echo "=== 🤖 AI 嫌疑但缺 topic ==="
  echo "（gh_topics 或 description 含 LLM/Agent 關鍵字，但 topics 沒對應標籤）"
  echo ""
  AI_HITS=0
  find "$REPOS_DIR" -name "*.md" | while read -r f; do
    # user 已標 audit_ignore: true → 跳過
    grep -q '^audit_ignore: true$' "$f" && continue

    topics=$(awk '/^topics:/ {gsub(/^topics: */, ""); print; exit}' "$f")
    gh_topics=$(awk '/^gh_topics:/ {gsub(/^gh_topics: */, ""); print; exit}' "$f")
    desc=$(grep -m1 '^> ' "$f" 2>/dev/null || echo "")

    combined=$(echo "$gh_topics $desc" | tr '[:upper:]' '[:lower:]')
    if echo "$combined" | grep -qE "$AI_KEYWORDS"; then
      if ! echo "$topics" | grep -qE "$AI_TOPICS"; then
        repo=$(awk '/^repo:/ {gsub(/^repo: *"?|"? *$/, ""); print; exit}' "$f")
        hit=$(echo "$combined" | grep -oE "$AI_KEYWORDS" | sort -u | tr '\n' ',' | sed 's/,$//')
        echo "  • $repo"
        echo "    topics: $topics"
        echo "    觸發: $hit"
        echo "    （若這不是 AI，加 frontmatter \`audit_ignore: true\` 永久跳過）"
        AI_HITS=$((AI_HITS + 1))
      fi
    fi
  done
fi

if [[ "$FILTER" == "all" || "$FILTER" == "--todo-only" ]]; then
  echo ""
  echo "=== 📝 summary_zh 含 [待補] ==="
  echo ""
  TODO_HITS=0
  grep -rln '\[待補\]' "$REPOS_DIR" 2>/dev/null | while read -r f; do
    repo=$(awk '/^repo:/ {gsub(/^repo: *"?|"? *$/, ""); print; exit}' "$f")
    summary=$(awk '/^summary_zh:/ {gsub(/^summary_zh: *"?|"? *$/, ""); print; exit}' "$f")
    echo "  • $repo"
    echo "    $summary"
    TODO_HITS=$((TODO_HITS + 1))
  done
fi

if [[ "$FILTER" == "all" ]]; then
  echo ""
  echo "=== ⚠️  Schema 缺欄位 ==="
  echo "（缺 format / repo_id / schema_version 之一）"
  echo ""
  find "$REPOS_DIR" -name "*.md" | while read -r f; do
    missing=""
    grep -q '^format:'         "$f" || missing="$missing format"
    grep -q '^repo_id:'        "$f" || missing="$missing repo_id"
    grep -q '^schema_version:' "$f" || missing="$missing schema_version"
    if [[ -n "$missing" ]]; then
      repo=$(awk '/^repo:/ {gsub(/^repo: *"?|"? *$/, ""); print; exit}' "$f")
      echo "  • $repo   缺: $missing"
    fi
  done
fi
