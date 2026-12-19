# STORY Wuhan University (`whu`) Thesis Template

This branch adapts [STORY](https://github.com/wanghao9610/STORY) to **Wuhan University (武汉大学)** using the upstream [`whu-thesis`](https://github.com/whutug/whu-thesis) document class.

## Upstream Template & License

- **Upstream repository:** <https://github.com/whutug/whu-thesis>
- **Vendored release / commit:** `v2.4.0` (`2025-03-17`, commit `4f116f0`)
- **Licenses:**
  - `manus/stys/whuthesis/whu-thesis.cls`, `manus/stys/whuthesis/LICENSE`, and `manus/stys/whuthesis/logo/{whu-name,whu-logo}.pdf`: **[LaTeX Project Public License (LPPL) v1.3c](https://www.latex-project.org/lppl.txt) or later** (Copyright © 2019–2025 WHUTUG).
  - `manus/stys/whuthesis/data/gbt7714-2005-whu-numerical.bst`: optional WHU-customized GB/T 7714-2005 numerical BibTeX style (**GNU General Public License v3.0 or later**, per file header).
- **LPPL compliance & minimal vendoring:** All upstream files under `manus/stys/whuthesis/` are vendored **verbatim** and never modified. Every STORY integration patch and metadata bridge lives in `manus/stys/story-whu.sty`.

## Engine, Build, and Lint

`whu-thesis` requires **XeLaTeX** (recommended) or LuaLaTeX; pdfLaTeX is not supported. `manus/main.tex` declares `% !TeX program = xelatex` and `% !LW recipe = XeLaTeX`, so STORY's build and lint scripts work out of the box (with recursive `TEXINPUTS`/`BSTINPUTS` over `manus/stys//`):

```bash
bash execs/run.sh
bash execs/scpts/lint.sh
```

## Architecture

- **`manus/main.tex`** — WHU entry point (`\documentclass[type=doctor,class=academic]{whu-thesis}`) with commented switches for degree level, degree category, layout, fonts, front/back declarations, and bibliography backend.
- **`manus/stys/whuthesis/`** — Minimal verbatim upstream bundle (`whu-thesis.cls`, `LICENSE`, `logo/{whu-name,whu-logo}.pdf`, `data/gbt7714-2005-whu-numerical.bst`).
- **`manus/stys/story-whu.sty`** — Thin LaTeX3 adapter loaded right after `\documentclass`:
  - Sets `\story@chinesetrue` before loading `manus/stys/story.sty` so all STORY authoring macros (`\todo`, `\parahead`, `\headbf`, `\cmark`, `\xmark`, `\chapref`–`\algref`, `\tablestyle`, `x`/`y`/`z`/`Y`/`P` columns, `Light*` row tints) initialize in Chinese mode.
  - Appends `stys/whuthesis/` to `\graphicspath` after `story.sty` and patches `\__whu_{bachelor,master,doctor}_cover_ii_logo:` (`./logo/whu-logo.pdf` → `logo/whu-logo.pdf`) via Expl3 regex patching so both `logo/whu-name.pdf` and `logo/whu-logo.pdf` resolve cleanly across all degree levels.
  - Redirects `whu-thesis.cls`'s auto-generated frontmatter inputs (`pages/abstract.tex`, `pages/enabstract.tex`, `pages/innovation.tex`) to STORY's `manus/fronts/` convention (`fronts/abstract-zh.tex`, `fronts/abstract.tex`, and optional `fronts/innovation-zh.tex` for doctoral dissertations, with fallback to legacy `pages/*.tex`). For `type=doctor`, the `论文创新点` page is emitted automatically whenever `manus/fronts/innovation-zh.tex` exists and omitted on Day-1 builds so no blank page is produced.
  - Wraps unnumbered cover/statement pages in `pageanchor=false` to eliminate duplicate PDF `@page.1` anchors, and disables the graduate authorization form (`license = false`) by default for `type=bachelor` (which already prints `版权使用授权书` in frontmatter).
  - Initializes `bib-backend = bibtex` (uninitialized in upstream `whu-thesis.cls`, where `\printbibliography` would otherwise be undefined) and `math-font = default` (zero-warning pairing with `amssymb` + `mathtools` loaded by `whu-thesis.cls` and `story.sty`, 100% embedded outline fonts). Automatically configures `natbib` in superscript numerical mode if `bib-style = gbt7714-2005-whu-numerical` is selected.
  - Provides `\storyloadprofile{../degree/profile}` and `\storyunivsetup{...}`, splitting `\storylocalized{EN}{ZH}` without expanding fragile tokens (`\\`, `\&`, `\LaTeX{}`), restoring native commands, and forwarding fields to `\whusetup{info={...}}`.

## Switching Options in `manus/main.tex`

### Degree Type, Category, and Layout

```latex
\documentclass[type=doctor,class=academic]{whu-thesis}     % 学术学位博士论文 (default)
% \documentclass[type=doctor,class=professional]{whu-thesis} % 专业学位博士论文
% \documentclass[type=master,class=academic]{whu-thesis}     % 学术学位硕士论文
% \documentclass[type=master,class=professional]{whu-thesis} % 专业学位硕士论文
% \documentclass[type=bachelor]{whu-thesis}                  % 本科毕业论文（设计）
```

Additional class options: `oneside`, `twoside`, `openany`, `draft`, `showframe`. Keep `% degree_level:` (`doctoral` | `master` | `bachelor`) and `\degree{...}` in `degree/profile.tex` synchronized with `type=...`.

Useful `\whusetup{style={...}}` page switches:
- `library = true` — electronic library copy (suppresses inserted blank pages).
- `license = false` — omits the auto-generated `《武汉大学学位论文使用授权协议书》` at `\end{document}` (e.g., when inserting a scanned signed form).
- `chapter-page-header = true` — shows running headers on chapter opening pages (master/doctor).
- `bachelor-encover = true` — enables the English cover page for `type=bachelor`.

### Fonts

Default cross-platform TeX Live configuration in `manus/main.tex`:

- `font = termes` — TeX Gyre Termes (`termes` | `xits` | `times` | `default`).
- `math-font = default` — classic `amsmath` + `amssymb` + `mathtools` + `mathrsfs` with **0 warnings** and 100% embedded Type 1C / CID Type 0C fonts. To use OpenType Unicode math fonts instead, switch to `math-font = termes` or `math-font = xits` (loads `unicode-math`, which prints two benign `mathtools` compatibility notices).
- `cjk-font = fandol` — Fandol Song/Hei/Fang/Kai, bundled with TeX Live across macOS and Linux. On macOS or Windows with system fonts installed, you may switch to `cjk-font = mac`, `cjk-font = windows`, `cjk-font = sourcehan`, `cjk-font = founder`, or `cjk-font = none` (and optionally `cjk-fakefont = true`).

### Bibliography Backend

**Default: BibTeX + `gbt7714`** (matches STORY's cross-platform BibTeX default and avoids Biber binary issues on newer macOS releases):

```latex
\whusetup{
  style = {
    bib-backend  = bibtex,
    % Master/doctor default: author-year (gbt7714-2005-author-year.bst)
    % Bachelor default: numerical (gbt7714-numerical.bst)
    % Uncomment ONE style override if needed:
    % bib-style  = numerical,                  % gbt7714-2005-numerical.bst (TeX Live)
    % bib-style  = gbt7714-2005-whu-numerical, % vendored WHU numerical .bst
    bib-resource = {bibs/reference},           % omit .bib suffix for BibTeX
  }
}
```

Uncomment `bib-resource` and `\printbibliography` in `manus/main.tex` once `manus/bibs/reference.bib` contains at least one cited entry.

**Optional: BibLaTeX + Biber** (requires a working `biber` binary on your host):

```latex
\whusetup{
  style = {
    bib-backend  = biblatex,
    bib-style    = numerical,             % numerical | author-year | <custom .bbx>
    bib-resource = {bibs/reference.bib},  % include .bib suffix for BibLaTeX
  }
}
```

## `degree/profile.tex` Field Mapping

All metadata remains in `degree/profile.tex`. Standard STORY macros are forwarded automatically by `\storyloadprofile{../degree/profile}`, and WHU-specific fields are configured in `\storyunivsetup{...}` at the bottom of `degree/profile.tex`:

| STORY / `\storyunivsetup` field | Forwarded `whu-thesis` `info` key | Notes |
| --- | --- | --- |
| `\title{\storylocalized{EN}{ZH}}` | `title`, `title*` | Supports `\\` line breaks (stripped from running headers), `\&`, `\LaTeX{}` |
| `\author{\storylocalized{EN}{ZH}}` | `author`, `author*` | Cover I (ZH) and Cover II (EN) |
| `\department{\storylocalized{EN}{ZH}}` | `department`, `department*` | Bachelor Cover I (ZH) and Cover II (EN) |
| `\advisor{\storylocalized{EN}{ZH}}` | `supervisor`, `supervisor*` | Paired with `academic-title` / `academic-title*` |
| `\copyrightyear{NNNN}` | `year` | Forwarded automatically when set to an explicit 4-digit year |
| `student-id` | `student-id` | 学号 (Cover I & Master Cover II) |
| `academic-title`, `academic-title*` | `academic-title`, `academic-title*` | 校内导师职称 (e.g. `教授` / `Prof`, without trailing dot in EN) |
| `supervisor-outer`, `academic-title-outer` | `supervisor-outer`, `academic-title-outer` | Optional 校外导师姓名与职称 (`class=professional`) |
| `subject`, `subject*` | `subject`, `subject*` | Optional 学科名称 (printed as `学科、专业` when non-empty) |
| `major`, `major*` | `major`, `major*` | 专业名称 / 专业学位类别、领域 |
| `research-area`, `research-area*` | `research-area`, `research-area*` | 研究方向 / Speciality |
| `year`, `month`, `day` | `year`, `month`, `day` | Integer cover date overrides (`day` appears on doctoral Cover II) |
| `clc`, `udc`, `secret-level` | `clc`, `udc`, `secret-level` | 分类号、UDC、密级 (top of graduate Cover I) |
| `keywords`, `keywords*` | `keywords`, `keywords*` | Comma-separated ZH/EN keywords printed at end of abstracts |

## Frontmatter & Backmatter Files

- **`manus/fronts/abstract-zh.tex`** & **`manus/fronts/abstract.tex`** — Plain abstract body text (no `\begin{abstract}` wrapper; `whu-thesis` emits the chapter headings and keywords automatically at `\begin{document}`).
- **`manus/fronts/innovation-zh.tex`** (optional, doctoral only) — Create this file with plain prose / list items to automatically populate WHU's doctoral `论文创新点` page right after `论文原创性声明`.
- **`manus/fronts/acknowledgements-zh.tex`** — Wrapped in `whu-thesis`'s native `\begin{acknowledgements}...\end{acknowledgements}` environment (uncomment `\input{fronts/acknowledgements-zh}` in `manus/main.tex` once drafted).
- **Declarations & Authorization** — `论文原创性声明` (all levels), `版权使用授权书` (bachelor), and `武汉大学学位论文使用授权协议书` (master/doctor, at `\end{document}`) are generated automatically by `whu-thesis.cls`; separate `declaration*.tex` files are not needed.
- **`manus/backs/a_supporting-material-zh.tex`** — Starter Chinese appendix (uncomment under `\appendix` once it holds real material).

## Compatibility with `execs/update.sh`

- **Updating an existing WHU thesis instance** (`bash execs/update.sh`): Updates STORY's scripts (`execs/`), agent skills, rules, hooks, and workflow docs (`docs/mds/story-workflow/`) while leaving thesis-owned files (`manus/main.tex`, `manus/stys/story-whu.sty`, `manus/stys/whuthesis/`, `manus/fronts/`, `manus/chaps/`, `manus/backs/`, `degree/profile.tex`, `TEMPLATE.md`) untouched.
- **Note on upstream sync (`--from <main>`):** Always pass `--branch whu` (or pull from the `whu` branch) if re-running `--adopt` or syncing template assets so generic `manus/stys/story.{cls,bst}` / `manus/main-zh.tex` from `main` are not re-introduced.
