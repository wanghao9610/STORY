# STORY — Shanghai Jiao Tong University (SJTU / 上海交通大学) Template Branch

This branch adapts STORY's thesis manuscript layer (`manus/` and `degree/profile.tex`) to Shanghai Jiao Tong University's official LaTeX thesis class, **`sjtuthesis`** from **`sjtutex`**. All STORY workflow skills, agent harnesses, provenance ledgers, build/lint scripts, and deposit gates remain identical to `main`.

## Upstream Template & License

| Item | Value |
| --- | --- |
| Institution | Shanghai Jiao Tong University (上海交通大学) |
| Document class | `sjtuthesis` (part of `sjtutex`, built into TeX Live 2024/2025) |
| Tested version | `sjtutex` v2.2 (2025-02-12, TeX Live 2025) |
| Upstream repos | [sjtug/SJTUThesis](https://github.com/sjtug/SJTUThesis) · [sjtug/SJTUTeX](https://github.com/sjtug/SJTUTeX) · [CTAN `sjtutex`](https://ctan.org/pkg/sjtutex) |
| License | LaTeX Project Public License (LPPL) 1.3c (SJTU visual-identity graphics are copyrighted by Shanghai Jiao Tong University) |
| Distribution policy | Loaded directly from TeX Live (not vendored in `manus/stys/`) |
| Compiler | XeLaTeX (`% !TeX program = xelatex`, selected automatically by `bash execs/run.sh`) |

Install TeX Live 2024+ (or MacTeX 2024+) with the `sjtutex` and `gbt7714` packages (`tlmgr install sjtutex gbt7714`, or `scheme-full`). View the upstream manual locally with `texdoc sjtutex`.

## Architecture

- **`manus/main.tex`** — SJTU entry point loading `\documentclass[type=doctor,cjk-font=fandol]{sjtuthesis}`, `gbt7714`, and `stys/story-sjtu`, then calling `\storyloadprofile{../degree/profile}`.
- **`manus/stys/story-sjtu.sty`** — thin adapter package that:
  1. Synchronizes STORY's `\ifstory@chinese` flag with `sjtuthesis`'s active language (`\g__sjtu_lang_tl`) before loading `stys/story`, so `\chapref`, `\figref`, `\tabref`, `\eqnref`, `\appref`, `\algref`, and `\parahead` automatically match `lang=zh` or `lang=en`.
  2. Guards `amssymb` against `newtxmath` / `newpxmath` / `unicode-math` clashes (together with the minimal guard in `manus/stys/story.sty`) and loads `hyperref` with `hidelinks` so `sjtuthesis` populates PDF bookmarks and metadata (`pdftitle`, `pdfauthor`, `pdfsubject`, `pdfkeywords`).
  3. Provides `\storyloadprofile{../degree/profile}` and `\storyunivsetup{...}`, capturing STORY's 10 standard profile fields (`\title`, `\author`, `\university`, `\department`, `\submissionstatement`, `\degree`, `\advisor`, `\committee`, `\graduationdate`, `\copyrightyear`), extracting raw EN/ZH token lists from `\storylocalized{EN}{ZH}` without expanding fragile commands (`\\`, `\&`, `\LaTeX`), restoring native LaTeX commands, forwarding all metadata to `\sjtusetup{info={...}}`, and normalizing the Chinese/English cover table to SJTU's canonical field order.
  4. Aligns `natbib`/`gbt7714`'s bibliography heading (`\bibsection`) with `sjtuthesis`'s native chapter heading, TOC entry, bookmarks, and running header.
- **`manus/stys/story.sty`** — STORY's authoring macros (`\todo`, `\parahead`, `\headbf`, `\cmark`, `\xmark`, `\chapref`..`\algref`, `\tablestyle`, `x`/`y`/`z`/`Y`/`P` columns, `Light*` tints, `\graphicspath{{figs/srcs/}}`).

## Switching Degree, Language, Review Mode, Fonts, and Bibliography

Edit the `\documentclass[...]{sjtuthesis}` line at the top of `manus/main.tex`:

| Setting | Default | Options & Notes |
| --- | --- | --- |
| Degree level | `type=doctor` | `type=doctor`, `type=master`, `type=bachelor`. Keep `% degree_level:` in `degree/profile.tex` synchronized (`doctoral`, `master`, `bachelor`). |
| Language | `lang=zh` (implicit) | `lang=zh` or `lang=en` (also supports `de`, `ja`). Keep `% dissertation_language:` in `degree/profile.tex` synchronized (`zh` or `en`). `story-sjtu.sty` automatically switches STORY's cross-reference macros to match. |
| Blind review | off | Add `review` to hide sensitive cover fields (author, student ID, supervisors, fund) and omit `\copyrightpage`, `acknowledgements`, and `resume`. |
| Page layout | `twoside,openright` (implicit) | Default matches SJTU double-sided print format. Add `oneside` for single-sided electronic reading. |
| CJK fontset | `cjk-font=fandol` | `fandol` ships with TeX Live and builds identically on macOS and Linux. Switch to `cjk-font=mac`, `cjk-font=windows`, `cjk-font=ubuntu`, or omit `cjk-font` for automatic OS detection when those fonts are installed. |
| Latin / Math fonts | `text-font=newtx` (implicit) | Supports `newtx`, `times`, `stixtwo`, `xits`, `newpx`, `cambria`, `newcm`, `lm`, `libertinus`. OpenType `unicode-math` fontsets (`stixtwo`, `xits`, `newcm`, `libertinus`) are guarded automatically against `amssymb`. |
| Bibliography | BibTeX + `gbt7714` | Default loads `\usepackage[sort&compress]{gbt7714}` and pairs with `\bibliographystyle{gbt7714-numerical}` + `\bibliography{bibs/reference}` in `\backmatter` (uncomment once `manus/bibs/reference.bib` has cited entries). To use `biblatex` + `biber` (`gb7714-2015`), comment out `gbt7714`, uncomment `\usepackage[backend=biber,style=gb7714-2015]{biblatex}` + `\addbibresource{bibs/reference.bib}`, and use `\printbibliography[heading=bibintoc]` in `\backmatter`. |

## `degree/profile.tex` Field Mapping

STORY's canonical `degree/profile.tex` remains the single source of truth for both `lint.sh` and `sjtuthesis`:

| STORY field in `degree/profile.tex` | Forwarded `sjtuthesis` `info` key(s) | Notes |
| --- | --- | --- |
| `\title{\storylocalized{EN}{ZH}}` | `en/title`, `zh/title` | Supports `\\`, `\&`, `\LaTeX`; override cover line breaks separately via `zh/display-title` / `en/display-title` in `\storyunivsetup`. |
| `\author{\storylocalized{EN}{ZH}}` | `en/author`, `zh/author` | Suppressed automatically in `review` mode. |
| `\university{...}` | (built into `sjtuthesis`) | Pre-filled as `Shanghai Jiao Tong University` / `上海交通大学`; SJTU badge and institution name are rendered natively by `sjtuthesis`. |
| `\department{\storylocalized{EN}{ZH}}` | `en/department`, `zh/department` | Printed in the Chinese cover table and at the foot of the English title page. |
| `\submissionstatement{}` | `en/subject`, `zh/subject` (only if non-empty) | Left empty by default so `sjtuthesis` prints the official degree-aware subtitle (`上海交通大学博士/硕士/学士学位论文` and English equivalent). |
| `\degree{\storylocalized{EN}{ZH}}` | `en/degree`, `zh/degree` | Must agree with `% degree_level:` once confirmed (e.g., `Doctor of Philosophy` / `工学博士`). |
| `\advisor{\storylocalized{EN}{ZH}}` | `en/supervisor`, `zh/supervisor` | Suppressed automatically in `review` mode. |
| `\graduationdate{\storylocalized{EN}{ZH}}` | `en/display-date`, `zh/display-date` | Free-text dates (e.g., `June 2027` / `2027年6月`). Set `date = {YYYY-MM}` in `\storyunivsetup` for automatic bilingual ISO date formatting. |
| `\committee{}` / `\copyrightyear{...}` | Retained for STORY ledgers & Deposit Gate 7 | Set `\copyrightyear{YYYY}` to a confirmed 4-digit year before deposit. |

SJTU-specific keys belong inside `\storyunivsetup{...}` at the bottom of `degree/profile.tex` (forwarded directly into `\sjtusetup{info={...}}`):

- `zh/keywords = {关键词一, 关键词二, 关键词三}` and `en/keywords = {Keyword one, Keyword two, Keyword three}` — comma-separated lists rendered automatically at the end of `\begin{abstract}[lang=zh]` and `\begin{abstract}[lang=en]`, and embedded into PDF `pdfkeywords`.
- `id = {021000000001}` (alias `student-id`) — student ID (`学号`, suppressed in `review` mode).
- `zh/major = {...}`, `en/major = {...}` — discipline / major (`学科 / 专业`).
- `zh/assoc-supervisor = {...}`, `en/assoc-supervisor = {...}`, `zh/co-supervisor = {...}`, `en/co-supervisor = {...}` — optional associate / co-supervisors.
- `zh/fund = {...}`, `en/fund = {...}` — optional funding footnotes on title pages (suppressed in `review` mode).
- `zh/display-title = {...}`, `en/display-title = {...}` — optional cover-only title with custom `\\` line breaks.
- `date = {2027-06}` (or `YYYY-MM-DD`) — optional ISO date overriding `\graduationdate` with SJTU's formatted date in both languages.
- `zh/custom/<name> = {Label}{Value}` / `en/custom/<name> = {Label}{Value}` — optional extra rows in the title-page table (`sjtutex` v2.2+).

## Native Front- and Back-Matter Environments

- `\maketitle` renders both the Chinese title page (with built-in SJTU badge `sjtu-vi-badge-reg-red.pdf`) and the English title page.
- `\copyrightpage` renders SJTU's official `原创性声明` and `使用授权书` (pass `\copyrightpage[file=scan.pdf]` with `\usepackage{pdfpages}` to embed a signed scan; automatically omitted in `review` mode).
- `manus/fronts/abstract-zh.tex` uses `\begin{abstract}[lang=zh] ... \end{abstract}` and `manus/fronts/abstract.tex` uses `\begin{abstract}[lang=en] ... \end{abstract}` (note `sjtuthesis` v2.2 uses `[lang=en]` rather than `abstract*`).
- `manus/fronts/acknowledgements-zh.tex` uses `\begin{acknowledgements} ... \end{acknowledgements}` and is placed in `\backmatter` per SJTU convention (automatically hidden in `review` mode).
- Optional SJTU back-matter environments from `sjtuthesis` (`achievements` + `bibliolist`/`bibliolist*`, `resume`, and bachelor `digest`) can be added in `\backmatter` as needed; see `texdoc sjtutex`.

## Build, Lint, and `execs/update.sh` Compatibility

```bash
bash execs/run.sh
bash execs/scpts/lint.sh --no-build
```

`execs/update.sh` syncs only STORY-managed workflow files (`.agents/`, harness trees, `execs/`, `AGENTS.md`, `docs/mds/story-workflow/`) from `main`. It **never** overwrites `manus/`, `degree/`, or `TEMPLATE.md`, so an SJTU thesis created from this branch can run `bash execs/update.sh` freely to receive future STORY workflow updates without losing the SJTU template setup.
