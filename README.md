# GitHub Stars to Obsidian

> 把 GitHub Star 變成 Obsidian 內可搜尋、可篩選的工具箱，不再「只進不出」。

用 `gh` 抓你的 starred repos，分類成三維 schema（**format / platforms / topics**），寫成 Obsidian markdown notes，加上互動式 Dataview hub page。讓「我之前 star 過一個 macOS 自動化工具」這種模糊記憶在 5 秒內找回來。

**核心是純 bash 腳本，任何 *nix 環境都能跑。AI agent 整合是 UX 糖衣，不是必需。**

## 功能概覽

打開 vault 內的 `toolbox.md`：

- **頂部統計**：總數、待 triage、高優先、format 分布
- **Quick Presets**（9 個一鍵套用）：⭐高優先 / 🔍待 triage / 🤖AI / 🛡Security / 🍎macOS / 🪟Windows / 📝Obsidian / 🏠Home Assistant / 📦已封存
- **Live Filter**：Format / Platform chips（多選 OR）/ Topics 下拉（多選 + 搜尋）/ ★ 門檻 / Status / 全文 search
- **欄位排序**：點 header 切換 asc/desc
- **分頁**：每頁 50 筆
- **GitHub avatar**：repo owner 頭像顯示

下方三個固定 section：最近 30 天新加入 / 久未更新 (>1y) / 多 repo owner。

## 前置需求

### 安裝工具

| 工具 | macOS | Debian/Ubuntu | Arch | Fedora |
|---|---|---|---|---|
| `gh` CLI | `brew install gh` | `apt install gh` | `pacman -S github-cli` | `dnf install gh` |
| `jq` | `brew install jq` | `apt install jq` | `pacman -S jq` | `dnf install jq` |
| Obsidian | <https://obsidian.md> | 同（含 flatpak/snap） | 同 | 同 |
| Dataview plugin | Obsidian → Community plugins → 搜 `Dataview` | 同 | 同 | 同 |

Dataview 設定還需開：**Enable JavaScript queries** + **Enable inline JavaScript queries**。

### 支援平台

| OS | 狀態 |
|---|---|
| macOS | ✅ 完整測試 |
| Linux (Debian/Ubuntu/Fedora/Arch/openSUSE/Alpine) | ✅ 套件管理自動偵測 |
| Windows (WSL2) | ✅ 視為 Linux |
| Windows (原生) | ⚠️ 需 Git Bash 或 MSYS2 |

不確定自己缺什麼？跑 `bash scripts/check.sh` 一次驗收。

## 使用方式

| 模式 | 適合誰 | 怎麼用 |
|---|---|---|
| **A. AI Agent**（推薦給日常使用） | Claude Code 使用者（首選）；Codex / Cursor / Aider / 其他支援 Skill 格式的 agent | 安裝 → 對 agent 說一句話 → 它自動完成設定、分類、同步 |
| **B. 純 bash**（推薦給 cron、CI、no-AI 環境） | 不用 AI agent 的人；自動化排程；想自己掌控每步的人 | 安裝 → 跑 `init.sh setup` → 跑 sync 腳本 |

兩個模式**共用同一份 config.json、同一份 vault**，可混合使用（例如平日 cron 跑 bash sync、想找東西時開 Claude 對話）。


### Mode A: AI Agent 用法

1. 安裝

	依你的 agent 平台把整個資料夾放到對應 skill 位置：

	| Agent | Skill 路徑 |
	|---|---|
	| Claude Code | `~/.claude/skills/github-stars-to-obsidian/` |
	| 其他平台 | 查該平台 skill 安裝慣例（腳本會自動 self-locate） |

	```bash
	git clone <repo-url> ~/.claude/skills/github-stars-to-obsidian   # 以 Claude Code 為例
	```

2. 對 agent 說：

	```
	sync stars
	```

	（或「同步 star」「更新工具箱」等等效講法，見下方表格）

#### 觸發詞速查

| 想做什麼 | 對 agent 說 |
|---|---|
| 日常同步 | `sync stars` / `同步 star` / `更新工具箱` |
| 只看 diff，不要動 | `只看 diff 不要 sync` |
| 只刷統計，不要分類新的 | `只更新統計，不要 sync 新的` |
| Unstar 並刪檔 | `我 unstar 了 foo/bar，直接刪掉` |
| 補一個 topic | `把 X 加 topic Y` |
| 找東西 | `我之前 star 過一個跟 obsidian + AI 有關的東西` |
| 重新分類某 repo | `xtekky/gpt4free 的分類重做` |
| 把 hub view 改動同步回 template | `剛改了 toolbox 的 view，同步回 template` |

**預設行為**：sync 偵測已 unstar 時只標 `unstarred: true`，**不刪檔**。明說「直接刪掉」才會 `rm`。


### Mode B: 純 bash 用法

- 安裝

	裝去哪都行（腳本 self-locate），預設 `~/.local/share/github-stars-to-obsidian/` 或 `~/.claude/skills/github-stars-to-obsidian/`：

	```bash
	git clone <repo-url> ~/.local/share/github-stars-to-obsidian
	cd ~/.local/share/github-stars-to-obsidian
	```

- 初始化設定

	```bash
	bash scripts/init.sh setup     # 互動式設定 config.json
	bash scripts/init.sh           # scaffold toolbox.md 到 vault
	bash scripts/check.sh          # 驗收前置需求（會印出該裝什麼）
	```

- 同步 GitHub Stars

	```bash
	bash scripts/fetch.sh          # 抓 stars 到 /tmp/stars.json
	bash scripts/diff.sh           # 算 NEW / RENAMED / STALE / REMOVED
	```

- 之後針對每筆處理（NEW 需要分類資料、其他可批次）：

	```bash
	# 對每個 NEW：你自己決定 format/platforms/topics/summary_zh，寫成 JSON 再呼叫
	bash scripts/write_note.sh <repo_json> <classification_json>

	# 對每個 STALE：純自動，loop 跑
	jq -c '.[]' /tmp/sync_stale.json | while read line; do
		echo "$line" > /tmp/one.json
		bash scripts/update_stale.sh /tmp/one.json
	done

	# 對每個 RENAMED：純自動
	jq -c '.[]' /tmp/sync_renamed.json | while read line; do
		echo "$line" > /tmp/one.json
		bash scripts/rename_repo.sh /tmp/one.json
	done

	# 對每個 REMOVED：純自動
	while read repo; do bash scripts/mark_removed.sh "$repo"; done < /tmp/sync_removed.txt

	# 寫 sync log 到 vault 內 _sync_log.md
	bash scripts/log_sync.sh

	# （可選）跑 audit 找品質問題
	bash scripts/audit.sh
	```

	> NEW 分類是 Mode B 唯一的人工瓶頸 —— 若沒有 AI agent，需要你自己讀 description / topics 給出分類 JSON。

#### Cron 範例

```bash
# crontab：每天清晨 4 點跑 fetch + diff，產出狀態文件供之後處理
0 4 * * * cd ~/.local/share/github-stars-to-obsidian && bash scripts/fetch.sh && bash scripts/diff.sh > ~/.cache/stars_diff.log 2>&1
```

## How it works

### 三維 Schema

每個 star = 一個 .md note，frontmatter 含三個分類維度：

| 維度 | 是什麼 | 多/單 | 範例 |
|---|---|---|---|
| `format` | **形式**（純結構） | 單選 | `CLI Tool` / `App` / `Library` / `Awesome-List` ... 13 類 |
| `platforms` | **執行環境** | 多選 | `macOS` / `Windows` / `Linux` / `Web` / `Docker` ... 12 類 |
| `topics` | **主題標籤** | 多選 | `AI-LLM` / `Security` / `Productivity` ... ~50 詞可擴充 |

**關鍵原則**：`format` 是純形式，**禁止**塞主題詞（如 `AI-LLM`、`AI-Agent`）—— AI 屬性只放 `topics`。
> 例：`ollama/ollama` → `format: CLI Tool`、`topics: [AI-LLM, Local]`

完整字典與分類規則見 [`SKILL.md`](./SKILL.md)。

### 還有個 `gh_topics`（GitHub 原始 topics）

| 欄位 | 來源 | 用途 |
|---|---|---|
| `topics` | Claude（Mode A）/ 你（Mode B） | 篩選用 |
| `gh_topics` | GitHub API | metadata 備份，**不用來篩** |

`gh_topics` 有時會給彩蛋——例如發現「這專案用 LangGraph」這種 README 沒寫的細節。

### Sync 時**永遠不會覆蓋**你手動編輯的欄位

當 STALE（repo 有新 push），只更新統計：

- ✅ 自動更新：`stars` / `last_pushed` / `archived` / `language` / `gh_topics` / `synced_at`
- 🚫 **絕對不動**：`format` / `platforms` / `topics` / `summary_zh` / `status` / `priority` / body

你手寫的「為什麼 Star」、調過的 priority、改過的 topics 永遠保留。

### Repo 改名也不會掉資料

用 `repo_id`（GitHub 穩定數字 ID）為主鍵，repo 改名時：
- ✅ 偵測為 **RENAMED**（不是 REMOVED + NEW）
- ✅ 自動 mv 檔案到新路徑、更新 `repo` / `url` / `owner`
- ✅ 你的所有手寫資料**保留**

### Configuration

`config.json`（gitignored）：

```json
{
  "github_user": "your-username",
  "vault_path": "/absolute/path/to/your/obsidian/vault",
  "notes_subpath": "03_Resources/GitHub Stars",
  "hub_filename": "toolbox.md"
}
```

**多 vault / 多帳號**：用 `GITHUB_STARS_CONFIG` 環境變數指向不同 config：

```bash
GITHUB_STARS_CONFIG=~/configs/work-stars.json bash scripts/fetch.sh
```

## Troubleshooting

| 症狀 | 解 |
|---|---|
| `ERROR: config not found` | Mode A: 對 agent 說「sync stars」會引導；Mode B: `bash scripts/init.sh setup` |
| `ERROR: vault_path 不存在` | config 內路徑錯字，編輯 `config.json` |
| Dataview hub 區塊空白 | 沒開 Enable JavaScript queries（Obsidian Settings → Dataview）|
| `_stars.base 無法解析` | 舊 Bases 殘留，刪 `_stars.base` |
| Theme dropdown 沒 popover | 重開 tab 觸發 Dataview re-render |
| sync 慢 | 應 < 30 秒。檢查 `gh api rate_limit` |
| `another sync running` | 殘留鎖：`rmdir /tmp/github-stars-to-obsidian.lock.d` |
| Dataview indexing 慢 | > 1000 顆 stars 可能變慢；> 5000 顆未實測；10k+ 建議按 owner sharding 或 fork 修 query 加 `LIMIT` |

## Development

```bash
# 跑 bats 測試（先 brew install bats-core）
bats tests/

# 跨平台驗證（需 Docker）
bash docker/run-tests.sh   # 跑 Ubuntu / Alpine / Arch 三個容器
```

## License

[MIT](./LICENSE)
