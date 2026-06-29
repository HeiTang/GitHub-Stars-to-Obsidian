---
name: github-stars-to-obsidian
description: 同步 GitHub Star 到 Obsidian 工具箱。當使用者要求「同步 star」「更新 github 工具箱」「sync github stars」「整理 github star」「star 增量同步」「更新 stars」「github 工具箱 sync」「設定 github-stars-to-obsidian」「安裝 hub 視圖」「建立 toolbox 視圖」「scaffold hub」「install toolbox」時觸發。用 gh CLI 抓最新 starred 清單，比對 vault 內現有 notes，新增缺漏項（由 Claude 補 format/platforms/topics/summary_zh）、更新統計欄位、標記已 unstar 的項目，保留使用者手動編輯的欄位（status / priority / 為什麼 Star / 相關）。第一次使用須先設定（見「首次設定」）。
---

# GitHub Stars to Obsidian

維護 Obsidian vault 內 GitHub Star 工具箱的增量同步。

## 路徑慣例

本文件中 `<skill>` 表示 Skill 安裝目錄。Claude 載入 Skill 時，系統會在訊息中告知 Base directory，請以該目錄替換 `<skill>`。

常見 install 位置（決定 `<skill>` 實際值）：
- Claude Code: `~/.claude/skills/github-stars-to-obsidian/`
- 其他 agent 平台：依該平台 skill 安裝慣例

腳本內部已自動偵測 SKILL_DIR（透過 `${BASH_SOURCE[0]}`），所以**腳本本身無 hardcode 路徑**。Config 預設位於 `<skill>/config.json`，可用環境變數 `GITHUB_STARS_CONFIG` 覆寫。

## 三種使用情境（同一句話通殺）

無論使用者狀態如何，**他都只需要說一句話**（例如「sync stars」、「同步 star」）。Claude 透過「統一入口流程」自動判斷處置：

| 情境 | 自動偵測 | 自動處置 |
|---|---|---|
| **A. 初始化** | `config.json` 不存在 or 缺工具 | 引導設定（AskUserQuestion）+ 代裝可裝的工具 + scaffold hub |
| **B. 初次拉取** | config 已就緒，repos/ < 5 筆 | sync 流程；NEW 數百筆時 **fork agent** 分類，主對話保持乾淨 |
| **C. 後續增量同步** | config 已就緒，repos/ 已有大量檔 | sync 流程；主對話直接處理小量 NEW/STALE |

判斷邏輯由 Step 0 (check.sh) + repos/ 計數共同決定，不需要使用者宣告自己在哪個情境。

## Vault Layout（init 後）

```
<vault>/<notes_subpath>/
├── toolbox.md                  # Dataview hub page（從 templates scaffold）
└── repos/<owner>/<repo>.md     # 每個 star 一個 note
```

`vault` / `notes_subpath` 都從 `config.json` 讀。

## 統一入口流程（任何 sync 觸發詞通用）

**設計原則**：使用者只需要說一句話（例如「sync stars」），Claude 自動判斷目前在哪個狀態（初次安裝 / 缺工具 / 缺視圖 / 已就緒），自動修復可修的、引導不可自動修的。**使用者全程不需打任何指令**。

### Step 0: Preflight

```bash
bash <skill>/scripts/check.sh --quiet
```

讀 exit code + stderr output 判斷狀態。

### Step 1: 依問題分類自動處置

依 `[label]` 採取對應行動，**順序非常重要**（先處理底層依賴）：

#### 🟢 直接自動修，不問使用者

| 條件 | 動作 |
|---|---|
| 全綠 (exit 0) | 跳到 Step 3 sync |
| 只缺 `hub-missing` | `bash <skill>/scripts/init.sh` 一行解決，回 Step 0 |

#### 🟡 用 AskUserQuestion 引導，使用者點選即可（不需打字）

| 條件 | 動作 |
|---|---|
| `config 不存在`（檔案沒有，check.sh 印 info 提示）| 用 `AskUserQuestion` 一次問 4 個欄位（github_user / vault_path / notes_subpath / hub_filename），帶入自動偵測的預設（`gh api user`、`obsidian_config_path`）；確認後 `jq -n` 寫入 config、自動跑 `init.sh` scaffold、回 Step 0 |
| `gh` 缺 | `AskUserQuestion`「要我幫你執行 `<PKG_INSTALL gh>` 嗎？」是 → `bash -c <指令>`、回 Step 0；否 → halt |
| `jq` 缺 | 同上 |

#### 🔴 必須使用者親自操作（halt + 給明確指引）

| 條件 | 給的指引 |
|---|---|
| `gh-auth` | 「請在 terminal 執行 `gh auth login`（這是互動式 OAuth，需要你登入瀏覽器）。完成後對我說『再試一次』」 |
| `dataview-plugin` | 「請打開 Obsidian → Settings → Community plugins → 搜尋 'Dataview' → Install + Enable。完成後對我說『再試一次』」 |
| `dataviewjs` | 「請打開 Obsidian → Settings → Dataview → 啟用『Enable JavaScript queries』與『Enable inline JavaScript queries』。完成後對我說『再試一次』」 |
| `obsidian-vault` | 「config 內的 `vault_path` 不是 Obsidian vault（沒有 `.obsidian/` 資料夾）。要我重新設定嗎？」是 → 重跑 config 設定流程 |

### Step 2: 修完後再 check 一次

每次自動處置完，**重跑 Step 0** 直到全綠（exit 0）或卡在 🔴 狀態。

### Step 3: Sync

進入下方「Sync 流程」（fetch + diff + 處理 NEW/RENAMED/STALE/REMOVED）。

---

### 教學用 bash 路徑（願意打指令的使用者可用）

> 對話流程是預設體驗，但底下這些指令都可在 terminal 自己跑——適合自動化、cron、不依賴 Claude 的場景。

| 動作 | bash 指令 |
|---|---|
| 一次性設定 config | `bash <skill>/scripts/init.sh setup` |
| Scaffold hub 視圖到 vault | `bash <skill>/scripts/init.sh` |
| 強制覆寫 hub（template 升級時） | `bash <skill>/scripts/init.sh --force` |
| Preflight 完整輸出 | `bash <skill>/scripts/check.sh` |
| 手動 sync | 依序跑 `fetch.sh` → `diff.sh` → 處理 NEW/STALE 等 |

## 三維 Schema 關鍵概念

| 維度 | 問題 | 多/單 | 角色 |
|---|---|---|---|
| `format` | 「是哪一種**形式**」 | 單選 | 形式/形態（CLI / Library / App 等，**不含主題詞**） |
| `platforms` | 「跑在哪些**環境**」 | 多選 | 執行載體 |
| `topics` | 「跟哪些**主題**有關」 | 多選 | 主題標籤（AI / Security / Productivity 等） |
| `gh_topics` | 「GitHub 原始 topics」 | 多選 | metadata 備份，**不用來篩** |

**關鍵原則**：`format` 是純形式，**禁止**塞入主題詞（如 `AI-LLM`、`AI-Agent`）。所有 AI 相關標記放 `topics`。

## 跨平台支援

| OS | 狀態 |
|---|---|
| macOS | ✅ 完整支援（建議裝 Homebrew） |
| Linux (Debian/Ubuntu/Fedora/Arch/openSUSE/Alpine) | ✅ 套件管理自動偵測（sudo 安裝需 user 確認）|
| Windows (WSL2) | ✅ 視為 Linux |
| Windows (原生) | ⚠️ 部分（需 Git Bash；Obsidian config 走 `%APPDATA%`）|

## Sync 流程（由「統一入口流程」Step 3 進入）

### 1. Fetch

```bash
bash <skill>/scripts/fetch.sh
```

產出 `/tmp/stars.json`。

### 2. Diff

```bash
bash <skill>/scripts/diff.sh
```

輸出四類（**用 `repo_id` 為主鍵**，repo 改名也偵測得出）：
- `/tmp/sync_new.json`     — vault 沒有此 id（新 star）
- `/tmp/sync_renamed.json` — id 同但 full_name 變了（**repo 改名**）
- `/tmp/sync_stale.json`   — id 同、name 同、pushed_at 比 vault 新
- `/tmp/sync_removed.txt`  — vault 有但 API 沒此 id（已 unstar）

印 user 一行摘要：「NEW X / RENAMED Y / STALE Z / REMOVED W」，**徵詢是否繼續**。

### 2.5. 備份（destructive 操作前可選）

如果 RENAMED + REMOVED 合計 > 5 或 user 要求，先 snapshot：

```bash
bash <skill>/scripts/backup.sh
```

產出 `<vault>/<notes_subpath>/.backups/repos.bak.<ts>/`，保留最近 5 份。

### 3. NEW — 新增分類

對 `/tmp/sync_new.json` 內每個 repo：

- 你（Claude）依下方 **Schema 字典**判斷 `format` / `platforms` / `topics` / `summary_zh`
- 寫單筆 classification JSON 到 `/tmp/cls_<owner>_<name>.json`
- 呼叫：
  ```bash
  bash <skill>/scripts/write_note.sh <repo_json> <classification_json>
  ```

#### 規模化策略（依 NEW 數量）

| NEW 數量 | 處理方式 |
|---|---|
| **0**    | 跳過此步 |
| **1-10** | 主對話內逐筆分類 + 呼叫 write_note.sh |
| **11-50** | 主對話內，每 ≤30 一批，每批跑完 `find ... | wc -l` 驗計數 |
| **> 50（情境 B：初次拉取）** | **fork agent 處理**：傳完整 schema 字典 + 範例給 fork，由 fork 跑分類 + 寫檔。fork 完成後讀回報告。主對話 context 保持乾淨 |

Fork prompt 必要要素：
1. 完整的 schema 字典（format/platforms/topics enum）
2. 分類規則表（從本 SKILL.md 複製）
3. write_note.sh 用法
4. /tmp/sync_new.json 位置
5. 約束：不可動 toolbox.md / 不要 commit / 新增 vocab 詞要回報
6. 完成後產出 < 300 字報告：總數、format/platforms/topics 分布、待補 case

### 4. STALE — 只更新統計

```bash
bash <skill>/scripts/update_stale.sh <repo_json>
```

只更新：`stars` / `last_pushed` / `archived` / `language` / `gh_topics` / `synced_at`。

**絕對不要動**：`format` / `platforms` / `topics` / `summary_zh` / `status` / `priority` / `starred_at` / body。

### 5. RENAMED — 處理改名（**新**）

對 `/tmp/sync_renamed.json` 內每筆：

```bash
bash <skill>/scripts/rename_repo.sh <repo_json>
```

腳本會用 `repo_id` 找到舊檔，更新 `repo` / `url` / `owner` 三個 frontmatter 欄位，並把檔案移到新 `<owner>/<name>.md` 路徑。**user 編輯的 topics / status / priority / 為什麼 Star 全保留**。

### 6. REMOVED — 標記 unstarred

```bash
bash <skill>/scripts/mark_removed.sh <owner/repo>
```

加 `unstarred: true` + `unstarred_at`，**不刪檔**。例外：user 明確說「直接刪 X」才用 `rm` + `rmdir`。

### 7. Template drift 檢查（每次 sync 後跑）

```bash
bash <skill>/scripts/init.sh --diff-quiet
```

exit code 0 = vault 跟 template 一致；exit 1 = 有 diff。若有 diff，問 user：
- `sync 回 template`（你改了視圖想推到 skill）→ 手動 `cp`，記得把實際路徑換回 `__REPOS_PATH__`
- `用 template 蓋掉 vault`（你想還原預設）→ `init.sh --force`
- `先不動`（記下提醒，下次再說）

### 8. Reclassify 個別 repo（**新**，按需）

如果 user 對某個 repo 的分類不滿意：

```bash
bash <skill>/scripts/reclassify.sh <owner/repo>
```

腳本印出當前分類 + GitHub 最新 + README 摘要。你（Claude）重新給分類 JSON，再呼叫：

```bash
bash <skill>/scripts/apply_classification.sh <owner/repo> /tmp/cls_reclassify.json
```

只更新 `format` / `platforms` / `topics` / `summary_zh` 四欄，其他不動。

### 9. 寫 sync log

```bash
bash <skill>/scripts/log_sync.sh
```

把本次 NEW/RENAMED/STALE/REMOVED 統計、NEW format 分布、RENAMED 與 REMOVED 清單，prepend 到 `<vault>/<notes_subpath>/_sync_log.md`（新的在上）。長期記錄能看「我 star 趨勢」「哪個月清掉最多」。

### 10. 跑 audit（每 ~5 次 sync 跑一次即可，不必每次）

```bash
bash <skill>/scripts/audit.sh
```

掃 vault 找品質問題：
- **AI 嫌疑但缺 topic**：gh_topics 或 description 含 `llm/gpt/claude/agent/mcp/...` 等關鍵字，但 `topics` 沒對應的 `AI-LLM`/`AI-Agent`/`MCP`/`Agents` 等
- **summary_zh 含 [待補]**
- **Schema 缺欄位**（format / repo_id / schema_version）

可加 `--ai-only` / `--todo-only` 只看其中一類。

對 user 報告幾筆需 review，由 user 決定要不要呼叫 `reclassify.sh` 個別處理（**audit 不會自動修**——可能是 false positive）。

**永久跳過誤報**：對 false positive 在該 note frontmatter 加 `audit_ignore: true`，下次 audit 不再 flag。範例：
```yaml
priority: 0
audit_ignore: true
tags: ["github-star"]
```

### 11. 報告

簡短回報（< 200 字）：
- NEW / RENAMED / STALE / REMOVED 各幾筆
- NEW 的 format 分布
- 是否動到 vocab（新增 platform/topic 詞，要 user 追認）
- 異常 case（無 description、archived 但仍同步、檔名含 fs 不合法字元等）
- Template drift 狀態（有/無）
- audit 發現幾筆 AI 嫌疑（若這次有跑 audit）

## Schema 字典

### format（單選 enum，13 類；**純形式**）

`CLI Tool` / `Library` / `Framework` / `App` / `DevOps` / `Editor-Plugin` / `Browser-Extension` / `Self-Hosted` / `Dataset` / `Awesome-List` / `Template` / `Learning` / `Other`

判斷優先序：

| 訊號 | format |
|---|---|
| 名字/desc 含 `awesome` / `curated list` | `Awesome-List` |
| Obsidian/Logseq/VSCode/JetBrains 插件 | `Editor-Plugin` |
| Chrome/Firefox/Safari 擴充功能 | `Browser-Extension` |
| self-hostable web app（n8n / Mattermost / Vaultwarden 等） | `Self-Hosted` |
| 主介面是 CLI（含 LLM runtime / MCP server / coding agent CLI） | `CLI Tool` |
| 桌面/手機/Web 終端使用者應用 | `App` |
| npm/pypi/crates 給開發者引入的庫 | `Library` |
| React/Vue/Next.js/Astro/agent framework 等開發框架 | `Framework` |
| 容器/IaC/監控/CI/部署 | `DevOps` |
| boilerplate / .gitignore / cookiecutter / skill template | `Template` |
| 教學 / roadmap / book / 課程 | `Learning` |
| 純資料集 / 字典檔 / 詞庫 | `Dataset` |
| 玩具 / esoteric / 看不懂用途 | `Other` |

**關鍵決策規則**：
- LLM runtime / inference / agent **不再是獨立 format** —— 看實際形態判斷：ollama 是 `CLI Tool`、AutoGPT 是 `Framework`、openclaw 是 `App`。AI 屬性透過 `topics` 標記。
- MCP server → `CLI Tool` + topic `MCP`
- AI 助理 CLI（gemini-cli / copilot-cli / codex）→ `CLI Tool` + topic `AI-Agent`
- Awesome list 即使主題是 AI 也是 `Awesome-List`

### platforms（多選陣列，受控字典）

`macOS` / `Windows` / `Linux` / `iOS` / `Android` / `Web` / `CLI` / `Cross-platform` / `Docker` / `Self-Hosted` / `Browser-Extension` / `Cloudflare`

**Normalize 規則**：
- `Browser` → `Web`（已棄用）
- 新增 platform 詞**要先問 user**

### topics（多選陣列，可擴充）

常用詞（已 settled）：
`AI-LLM` / `AI-Agent` / `Agents` / `Security` / `Obsidian` / `Infra` / `DevOps` / `Productivity` / `Discovery` / `Frontend` / `Backend` / `Scraping` / `Career` / `Roadmap` / `Esoteric` / `中文資源` / `Boilerplate` / `Animation` / `Toy` / `Local` / `Privacy` / `Self-Hosted` / `Automation` / `CLI` / `Game` / `Audio` / `Video` / `Image` / `Data` / `Database` / `Auth` / `Crypto` / `Reverse-Engineering` / `Education` / `Reference` / `Template` / `Theme` / `Plugin` / `MCP` / `Claude` / `OpenAI` / `Cloudflare` / `Apple` / `Windows-Tool` / `macOS-Tool` / `Home-Assistant` / `RSS` / `Discord` / `Telegram` / `OSINT` / `CTF`

新主題可加，但**先確認既有 vocab 無對應詞才加**。新增詞要在報告中列出讓 user 追認。

### summary_zh

- ≤ 40 字
- 動詞/名詞開頭，**禁用**「一個...的工具」
- 抓重點，非逐字翻譯
- 專有詞保留原文（Obsidian / Claude / Codex / MCP 等）
- 無 description 且 README 無線索 → 標 `[待補] <推測>`，回報中列出

## 約束

- **不要動 vault 內的 `toolbox.md`**（user 已調好的視圖配置；要改 template 改 `templates/` 那份）
- **不要主動 git commit**（vault 通常有 auto-sync hook）
- 寫檔失敗（檔名含 `:` `<` `>` `"` `|` `?` `*`）→ write_note.sh 已自動換 `-`，回報中列出
- 如果 user 在執行前說「只看 diff 不要 sync」，跑完 step 2 就停
- 如果 user 在執行前說「只更新統計、不要 sync 新的」，跳過 step 3、4（NEW / RENAMED）

## 規模上限

實測上限 **~500 stars**：
- 296 顆 sync ≈ 30 秒，無感
- 1000 顆預估 ≈ 90 秒，仍可接受
- 5000 顆**未測**：Dataview indexing 可能 lag、find 變慢、gh rate limit 可能受壓
- 10000+ 顆建議考慮 sharding（按 owner 分多個子 vault）或自己 fork 改 query 加 `LIMIT`

如果使用者 stars 數 > 1000，先告知這個 caveat。

## Template 維護

`templates/toolbox.md` 用 `__REPOS_PATH__` placeholder，init 時被 sed 替換成 `<notes_subpath>/repos`。

當 user 對 vault 內 toolbox.md 做了實質改動（新增 view、修 bug），**主動詢問是否同步回 template**：

```bash
# Vault → template（要記得把實際路徑換回 placeholder）
sed "s|\"<notes_subpath>/repos\"|\"__REPOS_PATH__\"|g" \
  "$VAULT_PATH/$NOTES_SUBPATH/$HUB_FILE" \
  > <skill>/templates/toolbox.md
```

也可 `init.sh --diff` 看當前 vault 跟 template 差多少。

## 設定檔 schema (`config.json`)

```json
{
  "github_user": "your-github-username",
  "vault_path": "/absolute/path/to/your/obsidian/vault",
  "notes_subpath": "03_Resources/GitHub Stars",
  "hub_filename": "toolbox.md"
}
```

範本：`config.example.json`

可用環境變數 `GITHUB_STARS_CONFIG` 指向不同位置（多 vault 用）。
