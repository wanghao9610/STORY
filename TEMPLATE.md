# Harbin Institute of Technology (`hit`) — STORY Template Guide

This branch adapts [STORY](https://github.com/wanghao9610/STORY) to **Harbin Institute of Technology (哈尔滨工业大学, HIT)** using the TeX Live built-in [`hithesis`](https://ctan.org/pkg/hithesis) document class ([upstream repository](https://github.com/dustincys/hithesis), LPPL 1.3a+). `hithesis.cls`, `hithesis.cfg`, and `hithesis.bst` are loaded directly from your TeX Live installation — none of them are vendored into this repository.

## Prerequisites & Quick Start

- **TeX distribution:** TeX Live 2020+ / MacTeX (verified on TeX Live 2025) with XeLaTeX, `hithesis`, `ctex`, `xeCJK`, Fandol CJK fonts, `newtxtext`, and `natbib`.
- **Build & check:**
  ```bash
  bash execs/run.sh
  bash execs/scpts/lint.sh
  ```
  `manus/main.tex` declares `% !TeX program = xelatex`, so `execs/run.sh` selects XeLaTeX automatically with no `.env` changes required.

## What Changed from Generic STORY

| File | Role on the `hit` branch |
| --- | --- |
| `manus/stys/story-hit.sty` | Bridge package loaded by `manus/main.tex`: enables Chinese mode (`\story@chinesetrue`) before loading `stys/story` (since `hithesis` loads `ctexbook` with `scheme=plain`), provides `\storyloadprofile{../degree/profile}` and `\storyunivsetup{...}`, populates PDF `Title`/`Author` metadata, and adds `\storytableofengcontents`. |
| `manus/stys/story.sty` | Adds an `\@ifpackageloaded{ccaption}{}` guard around `\RequirePackage{caption}` so `hithesis`'s `[subfigure]{ccaption}` and `subfigure` never clash with `caption`. |
| `manus/main.tex` | Single HIT XeLaTeX entry point (`type=doctor` by default, `hithesis.bst`, HIT front/back matter order, native `\makecover` and `\authorization`). Generic `manus/main-zh.tex`, `manus/stys/story.cls`, `manus/stys/story.bst`, `docs/exmps/`, and redundant English front/back twins are removed. |
| `degree/profile.tex` | Keeps all STORY comment headers (`% degree_level:` and `% dissertation_language:` stay empty until confirmed) and canonical macros, pre-fills `\university` for HIT and `\submissionstatement{}`, sets `% official_template: https://github.com/dustincys/hithesis`, and appends `\storyunivsetup{...}` for HIT-specific keys. |
| `manus/fronts/abstract-zh.tex`, `abstract.tex`, `acknowledgements-zh.tex` | Adapted to `hithesis`'s `cabstract` / `eabstract` (plus `\ckeywords` / `\ekeywords`) and `acknowledgements` environments while preserving STORY's starter placeholder wording. |

> **Do not load `\usepackage{hithesis}`.** TeX Live's companion `hithesis.sty` contains unrelated personal biology acronyms and TikZ macros from the upstream author's dissertation. Use `\documentclass[...]{hithesis}` with `\usepackage{stys/story-hit}` only.

## Degree Modes (`doctor` / `master` / `bachelor`)

`hithesis` requires `type=doctor`, `type=master`, or `type=bachelor` in `\documentclass[...]{hithesis}` (`manus/main.tex`):

- **Doctoral (`type=doctor`, default):** Compiles out of the box with **zero external image files**. Produces the two Chinese covers, English cover, Chinese & English abstracts, Chinese & English tables of contents (`\tableofcontents` + `\storytableofengcontents`), main body, and HIT's originality/authorization statement (`\authorization`).
- **Master's (`type=master`):** Compiles out of the box with **zero external image files**. Change `type=doctor` to `type=master` in `manus/main.tex`; `\storytableofengcontents` automatically skips the English TOC per HIT guidelines.
- **Bachelor's (`type=bachelor`) — external cover logo assets required:**
  `hithesis.cls` invokes `\includegraphics[width=6.2cm]{hitlogo}` and `\includegraphics[width=10.5cm]{bthesistitle}` on the bachelor second cover page. In TeX Live, `hitlogo.eps` and `bthesistitle.eps` are shipped **only under `texmf-dist/doc/xelatex/hithesis/figures/`** (not under `tex/`), so `kpsewhich` does not find them automatically.
  To build a bachelor's thesis:
  1. Copy the two official cover graphics from your TeX Live installation (or from [`dustincys/hithesis`](https://github.com/dustincys/hithesis)) into `manus/stys/`:
     ```bash
     cp "$(kpsewhich -var-value=TEXMFDIST)/doc/xelatex/hithesis/figures/hitlogo.eps" \
        "$(kpsewhich -var-value=TEXMFDIST)/doc/xelatex/hithesis/figures/bthesistitle.eps" \
        manus/stys/
     ```
     Placing them under `manus/stys/` satisfies STORY's filename conventions (`lint.sh` §5 does not restrict `manus/stys/`) and is resolved automatically via `\graphicspath{{figs/srcs/}{stys/}}` and `execs/run.sh`'s `TEXINPUTS`.
  2. Switch `manus/main.tex` to `type=bachelor` and populate `cstudentid`, `csubject` (major), and optionally `ctitleone`/`ctitletwo` (two-line title on the second bachelor cover) in `\storyunivsetup{...}` inside `degree/profile.tex`.

## Font, Math & Layout Options

- **`newtxmath=false` (required default on TeX Live 2020+):** `hithesis.cls` v2.0.11 loads `newtxmath` before `amssymb`, which fails on TeX Live 2020+ with `! LaTeX Error: Command '\Bbbk' already defined`. Keeping `newtxmath=false` avoids the clash while retaining `newtxtext` (Times-compatible Roman text) and embedded Type 1C Computer Modern math fonts. If you prefer Times-style math fonts, keep `newtxmath=false` in `\documentclass` and uncomment the two lines immediately below it in `manus/main.tex`:
  ```tex
  \let\Bbbk\relax
  \usepackage{newtxmath}
  ```
- **`fontset=fandol` (cross-platform default):** Uses TeX Live's bundled Fandol CJK fonts so both macOS and Linux builds succeed with zero missing characters and 100% embedded non-Type-3 fonts (`pdffonts`). For rare CJK glyphs or institution-specific system fonts on local machines, switch to `fontset=mac` (macOS), `fontset=windows` / `fontset=windowsnew` (Windows or installed SimSun/SimHei), or `fontset=siyuan` (Adobe Source Han Serif CN).
- **Other `hithesis` class options:**
  - `newgeometry=two` (enabled by default): refined HIT page-frame margins recommended by `hithesis`.
  - `library=true`: electronic library submission mode (suppresses blank verso pages and forces `openright=false`).
  - `openright=true`: start chapters on odd (right-hand) pages for double-sided doctoral printing.
  - `fulltime=false`: non-full-time candidate cover layout (set `cstudenttype` / `estudenttype` in `\storyunivsetup`).
  - `subtitle=true`: display cover subtitle (set `csubtitle` / `esubtitle` in `\storyunivsetup`).

## Metadata Mapping (`degree/profile.tex` → `hithesis`)

`\storyloadprofile{../degree/profile}` captures STORY's canonical fields without expanding fragile LaTeX commands, restores native `\title`/`\author`/etc., forwards them to `hithesis`, and then applies `\storyunivsetup{...}` so HIT-specific overrides always take precedence:

| STORY macro in `degree/profile.tex` | Mapped `hithesis` macro(s) | Notes |
| --- | --- | --- |
| `\title{\storylocalized{EN}{ZH}}` | `\ctitlecover`, `\ctitle`, `\ctitleone`/`\ctitletwo`, `\etitle` | `\\` is kept in `\ctitlecover` (and splits `\ctitleone`/`\ctitletwo`), stripped in `\ctitle` (bookmarks & declaration), and turned into a space in `\etitle` (avoiding `hithesis`'s LR-mode `\settowidth` error). |
| `\author{\storylocalized{EN}{ZH}}` | `\cauthor`, `\eauthor` | Also populates PDF `Author` metadata. |
| `\university{\storylocalized{EN}{ZH}}` | `\hit@cschoolname`, `\hit@eschoolname` | Pre-filled with `Harbin Institute of Technology` / `哈尔滨工业大学`. |
| `\department{\storylocalized{EN}{ZH}}` | `\caffil`, `\eaffil` | Printed as 所在单位 / Affiliation (or 院（系） for bachelor). Use `\emultiline[t]{Line 1 \\ Line 2}` if English affiliation needs manual breaks. |
| `\degree{\storylocalized{EN}{ZH}}` | `\cxueke`, `\exueke` (and `\hit@cdegree`/`\hit@edegree`) | Automatically strips trailing `博士`/`硕士`/`学士` and leading `Doctor of `/`Master of `/`Bachelor of ` to derive discipline names (e.g., `工学博士` → `cxueke=工学`, `Doctor of Philosophy` → `exueke=Philosophy`). Override explicitly via `cxueke`, `exueke`, `cdegree`, or `edegree` in `\storyunivsetup`. |
| `\advisor{\storylocalized{EN}{ZH}}` | `\csupervisor`, `\esupervisor` | Add associate/co-supervisors via `cassosupervisor`, `eassosupervisor`, `ccosupervisor`, `ecosupervisor` in `\storyunivsetup`. |
| `\graduationdate{\storylocalized{EN}{ZH}}` | `\cdate`, `\edate` | Falls back to `hithesis`'s current-date default if left empty. |
| `\submissionstatement{}`, `\committee{}`, `\copyrightyear{...}` | Captured & retained | Not printed on HIT covers (`\submissionstatement{}` stays empty). |

**HIT-specific keys in `\storyunivsetup{...}`:** `statesecrets` (密级), `natclassifiedindex` (国内图书分类号), `intclassifiedindex` (国际图书分类号), `csubject` / `esubject` (学科/专业), `cxueke` / `exueke`, `cdegree` / `edegree`, `ctitlecover`, `ctitleone` / `ctitletwo`, `csubtitle` / `esubtitle`, `cstudentid` (学号), `cstudenttype` / `estudenttype`, `cassosupervisor` / `eassosupervisor`, `ccosupervisor` / `ecosupervisor`.

## Front Matter, Back Matter & Bibliography

- **Abstracts & keywords:** `hithesis`'s `\makecover` typesets both abstracts immediately after the covers. Therefore `manus/fronts/abstract-zh.tex` (`cabstract` + `\ckeywords{...}`) and `manus/fronts/abstract.tex` (`eabstract` + `\ekeywords{...}`) must be `\input` **before** `\makecover`. Separate keywords with ASCII commas `,`; `hithesis` formats Chinese keywords with `；` automatically.
- **Bilingual chapter titles (doctoral TOC):** Standard `\chapter{绪论}` works unchanged. To include an entry in the doctoral English TOC (`\tableofengcontents`), append an optional trailing bracket: `\chapter{绪论}[Introduction]`, `\section{研究背景}[Research Background]`.
- **Declaration & back matter:** `\authorization` generates HIT's official originality statement and usage authorization (use `\authorization[scan.pdf]` to embed a signed scan). Acknowledgements live in `manus/fronts/acknowledgements-zh.tex` (`\begin{acknowledgements}...\end{acknowledgements}`) and are included in `\backmatter` per HIT thesis order. Optional HIT environments (`denotation`, `conclusions`, `publication`, `resume`) and `manus/backs/a_supporting-material-zh.tex` (inside `\begin{appendix}...\end{appendix}`) are scaffolded as comments in `manus/main.tex`.
- **Bibliography:** `hithesis` loads `natbib` (`[sort&compress]`, superscript numeric citations by default; use `\inlinecite{key}` or `\onlinecite{key}` for inline `[1]` citations) and pairs with TeX Live's built-in `\bibliographystyle{hithesis}`. For Chinese `.bib` entries, add `language = {zh}` so `hithesis.bst` formats Chinese author/punctuation conventions cleanly.
- **STORY updates (`execs/update.sh`):** All HIT adaptations live under `manus/`, `degree/profile.tex`, `TEMPLATE.md`, and the top README banners, so `bash execs/update.sh` updates STORY's workflow skills and scripts cleanly without overwriting this template.
