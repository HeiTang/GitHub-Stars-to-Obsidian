---
title: GitHub 工具箱
cssclasses:
  - wide
---

# 🧰 GitHub 工具箱

> [!info] 同步狀態
> ```dataviewjs
> const pages = dv.pages('"__REPOS_PATH__"').where(p => p.unstarred !== true);
> const total = pages.length;
> const triaging = pages.where(p => p.status === "triaging").length;
> const high = pages.where(p => p.priority >= 2).length;
> const archived = pages.where(p => p.archived === true).length;
> const lastSync = pages.values.map(p => p.synced_at).filter(x => x).sort().reverse()[0];
> dv.paragraph(`**${total}** 個 star・**${triaging}** 待 triage・**${high}** 高優先・**${archived}** 已封存・最後同步 \`${lastSync}\``);
> ```

> [!tldr] Format 分布
> ```dataviewjs
> const pages = dv.pages('"__REPOS_PATH__"').where(p => p.unstarred !== true);
> const byFormat = {};
> for (const p of pages) byFormat[p.format] = (byFormat[p.format] || 0) + 1;
> const sorted = Object.entries(byFormat).sort((a,b) => b[1] - a[1]);
> dv.paragraph(sorted.map(([t, n]) => `\`${t}\` ${n}`).join(" ・ "));
> ```

---

## 🔎 Live Filter（互動篩選）

```dataviewjs
const root = dv.container;
const pages = dv.pages('"__REPOS_PATH__"').where(p => p.unstarred !== true);

// === State ===
const PAGE_SIZE = 50;
const state = {
  format: "",
  platforms: new Set(),         // 多選 OR
  topics: new Set(),            // 多選 OR
  search: "",
  sortKey: "stars",             // 排序欄位
  sortDir: "desc",              // "asc" | "desc"
  minStars: 0,                  // 0 = All
  status: "",                   // "" = All
  archived: false,              // true = only archived
  minPriority: 0,               // 0 = All
  page: 1                       // 當前頁
};

const SORT_OPTIONS = [
  {value: "stars-desc",       label: "★ 高→低",       key: "stars",       dir: "desc"},
  {value: "stars-asc",        label: "★ 低→高",       key: "stars",       dir: "asc"},
  {value: "format-asc",       label: "類型 A→Z",      key: "format",      dir: "asc"},
  {value: "starred_at-desc",  label: "Starred 新→舊", key: "starred_at",  dir: "desc"},
  {value: "starred_at-asc",   label: "Starred 舊→新", key: "starred_at",  dir: "asc"},
  {value: "last_pushed-desc", label: "Pushed 新→舊",  key: "last_pushed", dir: "desc"},
  {value: "last_pushed-asc",  label: "Pushed 舊→新",  key: "last_pushed", dir: "asc"}
];

const COLUMNS = [
  {label: "Repo",  sortKey: null},
  {label: "類型",  sortKey: "format"},
  {label: "平台",  sortKey: null},
  {label: "主題",  sortKey: null},
  {label: "★",     sortKey: "stars",   numeric: true},
  {label: "說明",  sortKey: null}
];

// === Styles ===
const css = `
.gs-filter { padding:10px; background:var(--background-secondary); border-radius:6px; margin-bottom:12px; display:flex; flex-direction:column; gap:8px; }
.gs-row { display:flex; gap:10px; flex-wrap:wrap; align-items:center; }
.gs-label { font-size:11px; opacity:0.6; margin-right:2px; }
.gs-input, .gs-select { padding:3px 8px; border-radius:4px; background:var(--background-primary); color:var(--text-normal); border:1px solid var(--background-modifier-border); }
.gs-input { min-width:180px; }
.gs-chip { padding:2px 8px; border-radius:12px; cursor:pointer; background:var(--background-primary); color:var(--text-muted); border:1px solid var(--background-modifier-border); font-size:12px; user-select:none; }
.gs-chip:hover { background:var(--background-modifier-hover); }
.gs-chip.active { background:var(--interactive-accent); color:var(--text-on-accent); border-color:var(--interactive-accent); }
.gs-btn { padding:3px 10px; border-radius:4px; cursor:pointer; background:var(--interactive-normal); color:var(--text-normal); border:1px solid var(--background-modifier-border); }
.gs-count { font-size:11px; opacity:0.6; margin-bottom:6px; }

.gs-dropdown { position:relative !important; display:inline-block !important; }
.gs-dropdown-summary { list-style:none !important; cursor:pointer; }
.gs-dropdown-summary::-webkit-details-marker { display:none !important; }
.gs-dropdown-summary::after { content:" ▾"; opacity:0.5; font-size:10px; margin-left:2px; }
.gs-dropdown[open] .gs-dropdown-summary::after { content:" ▴"; }
.gs-dropdown-panel { position:absolute !important; top:100% !important; left:0 !important; z-index:1000 !important; margin-top:4px !important;
  background:var(--background-primary) !important; border:1px solid var(--background-modifier-border) !important;
  border-radius:6px !important; padding:8px !important; width:280px !important; max-height:360px !important; overflow-y:auto !important;
  box-shadow:0 4px 12px rgba(0,0,0,0.2) !important; display:flex !important; flex-direction:column !important; gap:6px !important; }
.gs-dropdown-search { width:100% !important; box-sizing:border-box !important; }
.gs-dropdown-list { display:flex !important; flex-direction:column !important; gap:1px !important; width:100% !important; }
.gs-dropdown-item { display:flex !important; flex-direction:row !important; align-items:center !important;
  width:100% !important; padding:4px 6px !important; border-radius:4px !important; font-size:12px !important;
  cursor:pointer !important; user-select:none !important; }
.gs-dropdown-item:hover { background:var(--background-modifier-hover) !important; }
.gs-dropdown-item.checked { background:var(--background-modifier-hover) !important; }
.gs-checkbox { width:14px; height:14px; flex-shrink:0; margin-right:8px; border:1.5px solid var(--text-muted); border-radius:3px; display:inline-flex; align-items:center; justify-content:center; font-size:11px; line-height:1; color:transparent; }
.gs-dropdown-item.checked .gs-checkbox { background:var(--interactive-accent); border-color:var(--interactive-accent); color:var(--text-on-accent); }
.gs-dropdown-item.checked .gs-checkbox::after { content:"✓"; }
.gs-item-label { flex:1; }
.gs-item-count { opacity:0.5; font-size:10px; margin-left:6px; }

.gs-th-sortable { cursor:pointer !important; user-select:none; }
.gs-th-sortable:hover { background:var(--background-modifier-hover); }
.gs-sort-arrow { opacity:0.6; font-size:10px; margin-left:3px; }
.gs-pager { margin-left:12px; display:inline-flex; gap:4px; align-items:center; }
.gs-pager-btn { padding:1px 7px; border-radius:3px; cursor:pointer; border:1px solid var(--background-modifier-border); font-size:11px; user-select:none; background:var(--background-primary); }
.gs-pager-btn:hover { background:var(--background-modifier-hover); }
.gs-pager-btn.disabled { opacity:0.3; cursor:not-allowed; pointer-events:none; }
.gs-pager-info { font-size:11px; opacity:0.7; margin:0 4px; }
`;
// 永遠移除舊的並重新注入，避免 Dataview re-render 時用到陳舊 CSS
const oldStyle = document.getElementById("gs-filter-style");
if (oldStyle) oldStyle.remove();
const styleEl = document.createElement("style");
styleEl.id = "gs-filter-style";
styleEl.textContent = css;
document.head.appendChild(styleEl);

// === Container ===
const ctrl = root.createDiv({cls: "gs-filter"});

// --- Row 0: Quick Presets ---
const presetRow = ctrl.createDiv({cls: "gs-row"});
presetRow.createSpan({cls:"gs-label", text:"Quick"});

const presets = [
  {label: "⭐ 高優先",         apply: s => { s.minPriority = 1; }},
  {label: "🔍 待 triage",       apply: s => { s.status = "triaging"; }},
  {label: "🤖 AI / Agent / MCP", apply: s => { ["AI-LLM","AI-Agent","Agents","MCP","Claude","OpenAI"].forEach(t => s.topics.add(t)); }},
  {label: "🛡 Security & RE",   apply: s => { ["Security","Reverse-Engineering","OSINT","CTF","Privacy"].forEach(t => s.topics.add(t)); }},
  {label: "🍎 macOS",           apply: s => { s.platforms.add("macOS"); }},
  {label: "🪟 Windows",         apply: s => { s.platforms.add("Windows"); }},
  {label: "📝 Obsidian",        apply: s => { s.topics.add("Obsidian"); }},
  {label: "🏠 Home Assistant",  apply: s => { s.topics.add("Home-Assistant"); }},
  {label: "📦 已封存",          apply: s => { s.archived = true; }}
];

for (const preset of presets) {
  const btn = presetRow.createEl("span", {cls:"gs-chip"});
  btn.textContent = preset.label;
  btn.style.fontSize = "13px";
  btn.addEventListener("click", () => {
    resetState();
    preset.apply(state);
    syncUI();
    render();
  });
}

// --- Row 1: Type / Search / Sort / Reset ---
const row1 = ctrl.createDiv({cls: "gs-row"});

function makeSelect(parent, label, opts, key) {
  parent.createSpan({cls:"gs-label", text: label});
  const sel = parent.createEl("select", {cls:"gs-select"});
  sel.createEl("option", {text: "All", value: ""});
  for (const o of opts) sel.createEl("option", {text: o, value: o});
  sel.addEventListener("change", () => { state[key] = sel.value; state.page = 1; render(); });
  return sel;
}

const formats  = [...new Set(pages.values.map(p => p.format).filter(Boolean))].sort();
const plats  = [...new Set(pages.values.flatMap(p => p.platforms || []))].sort();

// theme 連同出現次數，依次數 desc 排序（讓常用主題排前面）
const topicCount = {};
pages.values.forEach(p => (p.topics || []).forEach(t => topicCount[t] = (topicCount[t] || 0) + 1));
const topicsSorted = Object.entries(topicCount).sort((a,b) => b[1] - a[1]);

const formatSel = makeSelect(row1, "Format", formats, "format");

row1.createSpan({cls:"gs-label", text:"Search"});
const search = row1.createEl("input", {cls:"gs-input", attr:{type:"text", placeholder:"repo / 說明 / 主題"}});
search.addEventListener("input", () => { state.search = search.value.toLowerCase().trim(); state.page = 1; render(); });

row1.createSpan({cls:"gs-label", text:"Sort"});
const sortSel = row1.createEl("select", {cls:"gs-select"});
SORT_OPTIONS.forEach(o => sortSel.createEl("option", {text: o.label, value: o.value}));
sortSel.addEventListener("change", () => {
  const opt = SORT_OPTIONS.find(o => o.value === sortSel.value);
  if (opt) { state.sortKey = opt.key; state.sortDir = opt.dir; state.page = 1; render(); }
});

const resetBtn = row1.createEl("button", {cls:"gs-btn", text:"Reset"});

// --- Row 2: Platform chips (multi-select OR) ---
const row2 = ctrl.createDiv({cls: "gs-row"});
row2.createSpan({cls:"gs-label", text:"Platform"});
const platChips = {};
for (const p of plats) {
  const chip = row2.createEl("span", {cls:"gs-chip", text: p});
  chip.addEventListener("click", () => {
    if (state.platforms.has(p)) state.platforms.delete(p);
    else state.platforms.add(p);
    chip.classList.toggle("active");
    state.page = 1;
    render();
  });
  platChips[p] = chip;
}

// --- Row 3: Theme dropdown (multi-select with search) ---
const topicRow = ctrl.createDiv({cls: "gs-row"});
topicRow.createSpan({cls:"gs-label", text:"Topics"});

const topicDropdown = topicRow.createEl("details", {cls: "gs-dropdown"});
const topicSummary = topicDropdown.createEl("summary", {cls: "gs-chip gs-dropdown-summary"});
topicSummary.textContent = "All";

const topicPanel = topicDropdown.createDiv({cls: "gs-dropdown-panel"});
const topicSearchInput = topicPanel.createEl("input", {cls:"gs-input gs-dropdown-search", attr:{type:"text", placeholder:"Search…"}});
const topicListEl = topicPanel.createDiv({cls:"gs-dropdown-list"});

const topicChips = {};  // 命名沿用，存的是 item div 元素（用 .checked class 表示選中）
for (const [t, n] of topicsSorted) {
  const item = topicListEl.createEl("div", {cls: "gs-dropdown-item"});
  item.createSpan({cls: "gs-checkbox"});
  item.createSpan({cls: "gs-item-label", text: t});
  item.createSpan({cls: "gs-item-count", text: String(n)});
  item.dataset.value = t;
  item.addEventListener("click", (e) => {
    e.stopPropagation();
    if (state.topics.has(t)) { state.topics.delete(t); item.classList.remove("checked"); }
    else                      { state.topics.add(t);    item.classList.add("checked"); }
    updateTopicSummary();
    state.page = 1;
    render();
  });
  topicChips[t] = item;
}

function updateTopicSummary() {
  topicSummary.textContent = state.topics.size === 0
    ? "All"
    : (state.topics.size <= 2 ? [...state.topics].join(", ") : `${state.topics.size} selected`);
}

topicSearchInput.addEventListener("input", () => {
  const q = topicSearchInput.value.toLowerCase();
  topicListEl.querySelectorAll(".gs-dropdown-item").forEach(item => {
    item.style.display = item.dataset.value.toLowerCase().includes(q) ? "" : "none";
  });
});
// 防 details 內 input/checkbox 觸發 details toggle
topicPanel.addEventListener("click", e => e.stopPropagation());

// 點外部關閉 dropdown（全局只註冊一次）
if (!window.__gsDropdownClose) {
  window.__gsDropdownClose = (e) => {
    document.querySelectorAll("details.gs-dropdown").forEach(d => {
      if (!d.contains(e.target)) d.removeAttribute("open");
    });
  };
  document.addEventListener("click", window.__gsDropdownClose);
}

// --- Row 4: Min Stars + Status ---
const row3 = ctrl.createDiv({cls: "gs-row"});

row3.createSpan({cls:"gs-label", text:"★ ≥"});
const starChips = {};
const starPresets = [["All",0], ["100",100], ["1k",1000], ["10k",10000], ["100k",100000]];
starPresets.forEach(([label, val]) => {
  const chip = row3.createEl("span", {cls:"gs-chip", text: label});
  if (val === 0) chip.classList.add("active");
  chip.addEventListener("click", () => {
    state.minStars = val;
    Object.values(starChips).forEach(c => c.classList.remove("active"));
    chip.classList.add("active");
    state.page = 1;
    render();
  });
  starChips[val] = chip;
});

row3.createSpan({cls:"gs-label", text:"  Status", attr:{style:"margin-left:16px;"}});
const statusChips = {};
const statuses = ["All", "triaging", "keep", "try", "archive"];
statuses.forEach(s => {
  const chip = row3.createEl("span", {cls:"gs-chip", text: s});
  if (s === "All") chip.classList.add("active");
  chip.addEventListener("click", () => {
    state.status = (s === "All") ? "" : s;
    Object.values(statusChips).forEach(c => c.classList.remove("active"));
    chip.classList.add("active");
    state.page = 1;
    render();
  });
  statusChips[s] = chip;
});

// === Output ===
const count  = root.createDiv({cls: "gs-count"});
const result = root.createDiv();

function render() {
  let filtered = pages.values.filter(x => {
    if (state.format && x.format !== state.format) return false;
    if (state.platforms.size > 0 && !(x.platforms || []).some(p => state.platforms.has(p))) return false;
    if (state.topics.size > 0 && !(x.topics || []).some(t => state.topics.has(t))) return false;
    if (state.minStars > 0 && (x.stars || 0) < state.minStars) return false;
    if (state.status && x.status !== state.status) return false;
    if (state.archived === true && x.archived !== true) return false;
    if (state.minPriority > 0 && (x.priority || 0) < state.minPriority) return false;
    if (state.search) {
      const blob = (x.repo + " " + (x.summary_zh||"") + " " + (x.topics||[]).join(" ") + " " + (x.platforms||[]).join(" ") + " " + (x.language||"")).toLowerCase();
      if (!blob.includes(state.search)) return false;
    }
    return true;
  });

  // Sort
  if (state.sortKey) {
    const dir = state.sortDir === "desc" ? -1 : 1;
    filtered.sort((a, b) => {
      const av = a[state.sortKey], bv = b[state.sortKey];
      const aNum = typeof av === "number", bNum = typeof bv === "number";
      if (aNum && bNum) return ((av || 0) - (bv || 0)) * dir;
      return String(av || "").localeCompare(String(bv || "")) * dir;
    });
  }

  // Pagination
  const totalPages = Math.max(1, Math.ceil(filtered.length / PAGE_SIZE));
  if (state.page > totalPages) state.page = totalPages;
  if (state.page < 1) state.page = 1;
  const startIdx = (state.page - 1) * PAGE_SIZE;
  const endIdx = Math.min(startIdx + PAGE_SIZE, filtered.length);
  const pageItems = filtered.slice(startIdx, endIdx);

  result.empty();
  const table = result.createEl("table", {cls: "dataview"});
  const thead = table.createEl("thead").createEl("tr");
  for (const col of COLUMNS) {
    const th = thead.createEl("th");
    th.textContent = col.label;
    if (col.sortKey) {
      th.classList.add("gs-th-sortable");
      if (state.sortKey === col.sortKey) {
        const arrow = th.createEl("span", {cls:"gs-sort-arrow"});
        arrow.textContent = state.sortDir === "desc" ? "▼" : "▲";
      }
      th.addEventListener("click", () => {
        if (state.sortKey === col.sortKey) {
          state.sortDir = state.sortDir === "desc" ? "asc" : "desc";
        } else {
          state.sortKey = col.sortKey;
          state.sortDir = col.numeric ? "desc" : "asc";
        }
        state.page = 1;
        sortSel.value = `${state.sortKey}-${state.sortDir}`;
        render();
      });
    }
  }
  const tbody = table.createEl("tbody");
  for (const x of pageItems) {
    const row = tbody.createEl("tr");
    const c1 = row.createEl("td");
    c1.innerHTML = `<img src="https://github.com/${x.owner}.png?size=40" width="20" height="20" style="width:20px;height:20px;vertical-align:middle;border-radius:50%;margin-right:4px;object-fit:cover"> <a href="${x.url}" target="_blank">${x.repo}</a>`;
    row.createEl("td", {text: x.format || ""});
    row.createEl("td", {text: (x.platforms || []).join(" · ")});
    row.createEl("td", {text: (x.topics || []).slice(0, 3).join(" · ")});
    row.createEl("td", {text: (x.stars || 0).toLocaleString()});
    row.createEl("td", {text: x.summary_zh || ""});
  }

  // Footer: count + pagination
  count.empty();
  count.createSpan({
    text: filtered.length === 0
      ? "無結果"
      : `${startIdx + 1}-${endIdx} / ${filtered.length} 筆`,
    attr: {style: "opacity:0.7;"}
  });
  if (totalPages > 1) {
    const pager = count.createDiv({cls: "gs-pager"});
    pager.style.display = "inline-flex";
    const mkBtn = (text, page, dis) => {
      const b = pager.createEl("span", {cls: "gs-pager-btn" + (dis ? " disabled" : "")});
      b.textContent = text;
      if (!dis) b.addEventListener("click", () => { state.page = page; render(); });
    };
    mkBtn("«",  1,              state.page === 1);
    mkBtn("‹",  state.page - 1, state.page === 1);
    pager.createSpan({cls: "gs-pager-info", text: `${state.page} / ${totalPages}`});
    mkBtn("›",  state.page + 1, state.page === totalPages);
    mkBtn("»",  totalPages,     state.page === totalPages);
  }
}

function resetState() {
  state.format = ""; state.platforms.clear(); state.topics.clear();
  state.search = ""; state.sortKey = "stars"; state.sortDir = "desc"; state.minStars = 0;
  state.status = ""; state.archived = false; state.minPriority = 0;
  state.page = 1;
}

function syncUI() {
  formatSel.value = state.format;
  search.value = state.search;
  sortSel.value = `${state.sortKey}-${state.sortDir}`;
  Object.entries(platChips).forEach(([p, c]) => c.classList.toggle("active", state.platforms.has(p)));
  Object.entries(topicChips).forEach(([t, c]) => c.classList.toggle("checked", state.topics.has(t)));
  updateTopicSummary();
  Object.values(starChips).forEach(c => c.classList.remove("active"));
  if (starChips[state.minStars]) starChips[state.minStars].classList.add("active");
  Object.values(statusChips).forEach(c => c.classList.remove("active"));
  const sKey = state.status || "All";
  if (statusChips[sKey]) statusChips[sKey].classList.add("active");
}

resetBtn.addEventListener("click", () => {
  resetState();
  syncUI();
  render();
});

render();
```

---

## 🆕 最近 30 天加入

```dataviewjs
const cutoff = dv.date("today").minus(dv.duration("30d"));
const pages = dv.pages('"__REPOS_PATH__"')
  .where(p => p.unstarred !== true && p.starred_at && dv.date(p.starred_at) >= cutoff)
  .sort(p => -dv.date(p.starred_at));

const rows = pages.map(p => [
  `<img src="https://github.com/${p.owner}.png?size=40" width="20" height="20" style="width:20px;height:20px;vertical-align:middle;border-radius:50%;margin-right:4px;object-fit:cover"> [${p.repo}](${p.url})`,
  p.format,
  p.starred_at,
  p.summary_zh || ""
]);

dv.table(["Repo", "類型", "Star 日期", "說明"], rows);
```

---

## 💤 久未更新（>1 年沒 push）

```dataviewjs
const cutoff = dv.date("today").minus(dv.duration("365d"));
const pages = dv.pages('"__REPOS_PATH__"')
  .where(p => p.unstarred !== true && !p.archived && p.last_pushed && dv.date(p.last_pushed) < cutoff)
  .sort(p => dv.date(p.last_pushed));

const rows = pages.map(p => {
  const days = Math.floor((Date.now() - new Date(p.last_pushed).getTime()) / 86400000);
  return [
    `[${p.repo}](${p.url})`,
    p.format,
    p.last_pushed,
    `${days} 天`,
    p.summary_zh || ""
  ];
});

dv.table(["Repo", "類型", "最後 push", "沉睡", "說明"], rows);
```

---

## 👤 多 repo owner（你關注的人）

```dataviewjs
const pages = dv.pages('"__REPOS_PATH__"').where(p => p.unstarred !== true);
const byOwner = {};
for (const p of pages) {
  if (!byOwner[p.owner]) byOwner[p.owner] = [];
  byOwner[p.owner].push(p);
}
const multi = Object.entries(byOwner)
  .filter(([o, ps]) => ps.length >= 2)
  .sort((a, b) => b[1].length - a[1].length);

const rows = multi.map(([owner, ps]) => [
  `<img src="https://github.com/${owner}.png?size=56" width="28" height="28" style="width:28px;height:28px;vertical-align:middle;border-radius:50%;margin-right:6px;object-fit:cover"> [${owner}](https://github.com/${owner})`,
  ps.length,
  ps.map(p => `[${p.repo.split("/")[1]}](${p.url})`).join(" · ")
]);

dv.table(["Owner", "Star 數", "Repos"], rows);
```
