# STORY — Zhejiang University (`zju`) Thesis Template

This branch adapts [STORY](https://github.com/wanghao9610/STORY) to **Zhejiang University (浙江大学)** using the community-maintained `zjuthesis` document class.

## Upstream Template & License

- **Upstream repository:** <https://github.com/TheNetAdmin/zjuthesis>
- **Vendored commit & version:** `a2c82cb` (`v10.0.1`, per `manus/stys/zjuthesis/config/version.tex`)
- **License:** [MIT License](manus/stys/zjuthesis/LICENSE) (`Copyright (c) 2018 - 2022 Zixuan Wang and Contributors`; preserved verbatim in `manus/stys/zjuthesis/LICENSE`)
- **Minimal vendored tree (`manus/stys/zjuthesis/`, ~532 KB):**
  - `LICENSE`, `zjuthesis.cls` (verbatim)
  - `config/**` (all configuration files; 4 minimal documented MIT adaptations listed below)
  - `figure/logo/{zju,zjuchar}.pdf` (official ZJU calligraphy and emblem)
  - `page/graduate/**`, `page/graduate-eng/**`, `page/undergraduate/final/{cover,cover-part,previous,promise,toc}.tex`
  - Zero upstream example bodies/docs; every vendored file is under 110 KB.
- **Minimal MIT adaptations in `manus/stys/zjuthesis/`** (each marked `% [STORY-ZJU MIT adaptation]`):
  1. `config/packages.tex` — gates `biblatex` behind `\def\storyzjubibbackend{biblatex}` (defaulting to `bibtex` + `gbt7714` in `story-zju.sty`, stubbing `\bibfont`, `\bibitemsep`, `\bibnamesep`, `\bibinitsep`, and `\defbibheading`).
  2. `config/path.tex` — registers upstream `body/ref.bib` only when `biblatex` is active and the file exists (STORY stores references in `manus/bibs/reference.bib`).
  3. `config/format/general/fonts.tex` — sets cross-platform TeX Live bundled fonts (**Fandol** CJK + **TeX Gyre Termes**) by default instead of OS-specific `PingFang.ttc` / `STSong` / `SimSun` / `Times New Roman`, and declares `\setmainfont` before `\setCJKmainfont` to eliminate `TU/ptm/m/n` font warnings from `mathptmx`.
  4. `config/format/general/language.tex` — fixes the upstream English-mode typo `\def\listoffigures{Code}` to `\def\lstlistlistingname{Code}` so `\listoffigures` renders properly when `Language=english`.
  5. `page/graduate/{cover-chn,title-chn,title-eng}.tex` & `page/undergraduate/final/cover.tex` — replace non-wrapping `\uline{\hfill ... \hfill}` title/department/major slots with `story-zju.sty`'s `\storyzjuulines` and flexible vertical glue so realistic 20+ char Chinese titles and 45+ char English lines auto-wrap cleanly inside `\linewidth` with zero clipping, zero phantom blank lines, and strict single-page cover fit.

## Engine, Build, and Lint

`zjuthesis` requires **XeLaTeX** (`% !TeX program = xelatex`, `% !LW recipe = XeLaTeX`). STORY's build and lint scripts work out of the box (recursive `TEXINPUTS` includes `manus/stys//`):

```bash
bash execs/run.sh
bash execs/scpts/lint.sh
```

## Architecture

- **`manus/main.tex`** — ZJU entry point (defaults to `Degree=graduate, GradLevel=doctor, Type=thesis, Language=chinese, MajorFormat=general, TwoSide=true, BlindReview=false`) with commented switches for `master`, `undergraduate`, `english`, `BlindReview=true`, fontsets, and `biblatex`.
- **`manus/stys/story-zju.sty`** — Thin LaTeX3 adapter loaded after `zjuthesis.cls`:
  - Sets `\ifstory@chinese` from `\Language` **before** loading `manus/stys/story.sty` so `\parahead`, `\chapref`–`\algref`, and `\storylocalized` localize properly in both Chinese and English modes (`zjuthesis` always loads `ctexrep` with `scheme=chinese`).
  - Appends `stys/zjuthesis/figure/` to `\graphicspath` after `story.sty` (`{{figs/srcs/}{stys/zjuthesis/figure/}}`) and redirects `\inputpage` / `\checkandinput` to check optional local `./page/...` overrides first and then `stys/zjuthesis/page/...` (bypassing upstream's hardcoded `./page/...`).
  - Defaults to TeX Live's `gbt7714` (`bibtex` + `gbt7714-numerical`, GB/T 7714-2015) with ZJU's 5-hao Songti single-spaced bibliography formatting and TOC entry.
  - Wraps ZJU's native covers, inner title pages, originality/authorization declarations (`auth-claim.tex` for graduates; `promise.tex` for undergraduates), front matter, TOC, body matter, and appendix numbering (`\storyzjucover`, `\storyzjufrontmatter`, `\storyzjutoc`, `\storyzjubodymatter`, `\storyzjupostmatter`, plus a standard `\appendix` hook).
  - Provides `storyabstract[zh|en]`, `\storykeywords[zh|en]{...}`, and `storyacknowledgements` (which automatically suppresses its content when `BlindReview=true`).
  - Provides `\storyloadprofile{../degree/profile}` and `\storyunivsetup{...}` to capture STORY's metadata macros without expanding fragile tokens (`\\`, `\&`, `\LaTeX`, `\the\year`), split multi-line titles/departments/majors containing `\\` onto ZJU's 2- or 3-line cover slots, update ZJU's cover macros, and populate PDF Title/Author metadata (clearing Author during `BlindReview=true`).

## Switching Options in `manus/main.tex`

### Degree Level, Type, Layout & Blind Review

Adjust the `\documentclass[...]{zjuthesis}` options in `manus/main.tex`:

```latex
% Doctoral thesis (default):
\documentclass[Degree=graduate, GradLevel=doctor, Type=thesis, Language=chinese, ...]{zjuthesis}

% Master's academic thesis / professional thesis:
% Degree=graduate, GradLevel=master, Type=thesis   (硕士学位论文)
% Degree=graduate, GradLevel=master, Type=design   (硕士专业学位论文)

% Undergraduate thesis / capstone design:
% Degree=undergraduate, Type=thesis, Period=final  (本科生毕业论文)
% Degree=undergraduate, Type=design, Period=final  (本科生毕业设计)

% English graduate thesis:
% Degree=graduate, GradLevel=doctor, Language=english

% Blind review (masks StudentName, StudentID, AdvisorName, ColaboratorName,
% reviewer names, PDF Author metadata, and hides acknowledgements):
% BlindReview=true

% Single-sided screen reading (no blank even pages):
% TwoSide=false
```

Keep `% degree_level:` (`doctoral` | `master` | `bachelor`), `% dissertation_language:` (`zh` | `en`), and `\degree{...}` in `degree/profile.tex` synchronized once confirmed. When figures, tables, or algorithms are added, flip `ListOfFigures=true`, `ListOfTables=true`, or `ListOfAlgorithms=true`.

### English Mode (`Language=english`)

1. Set `Language=english` in `\documentclass[...]{zjuthesis}` (supported for `Degree=graduate`).
2. `story-zju.sty` automatically switches `\chapref`–`\algref`, `\parahead`, TOC/LOF/LOT/LOA labels, and bibliography headings to English (`References`), while keeping ZJU's bilingual Chinese/English cover, declaration, and certification pages (`page/graduate-eng/`).
3. To customize `cover-eng-custom.tex` or English declaration/certification pages without editing vendored files, place an override at `manus/page/graduate-eng/<name>.tex` — `story-zju.sty` checks `./page/...` before `stys/zjuthesis/page/...`.
4. Set `% dissertation_language: en` in `degree/profile.tex` once confirmed.

### Fonts

By default, `story-zju.sty` uses **Fandol** CJK (`FandolFang` body text, `FandolSong`, `FandolHei`, `FandolKai`) and **TeX Gyre Termes** (Times-compatible Latin), bundled with TeX Live so builds produce 100% embedded non-Type-3 outline fonts identically on macOS and Linux.

Switch fontsets or CJK body typeface via package options in `manus/main.tex`:

```latex
\usepackage{stys/story-zju}                         % fandol + fangsong (default)
% \usepackage[fontset=mac]{stys/story-zju}          % macOS Songti SC / Heiti SC / Kaiti SC / STFangsong + Times New Roman
% \usepackage[fontset=windows]{stys/story-zju}      % Windows SimSun / SimHei / KaiTi / FangSong + Times New Roman
% \usepackage[fontset=auto]{stys/story-zju}         % macOS -> Windows -> Fandol auto-detection
% \usepackage[fontset=fandol,cjk-main=songti]{stys/story-zju}  % Songti body text (e.g., CS)
```

Every `mac`/`windows` font lookup is guarded with `\IfFontExistsTF` and falls back to Fandol / TeX Gyre Termes if a system font is absent.

### Bibliography (`bibtex` default vs. `biblatex` + `biber`)

- **Default (`bibtex` + `gbt7714`):** Uses TeX Live's `gbt7714` package (`natbib` + `gbt7714-numerical`, GB/T 7714-2015). Once `manus/bibs/reference.bib` has at least one cited entry, uncomment in `manus/main.tex`:
  ```latex
  \bibliographystyle{gbt7714-numerical}
  \bibliography{bibs/reference}
  ```
  (Switch to `gbt7714-author-year` if your department uses author-year citations.)
- **Optional (`biblatex` + `biber`, native `zjuthesis`):** On platforms with a working `biber` binary, you may switch to `zjuthesis`'s native `biblatex` (`style=gb7714-2015`):
  1. Uncomment `\def\storyzjubibbackend{biblatex}` **before** `\documentclass[...]{zjuthesis}` in `manus/main.tex`.
  2. Uncomment `\addbibresource{bibs/reference.bib}` in the preamble.
  3. Keep `\bibliographystyle` / `\bibliography` commented and uncomment `\begingroup\linespreadsingle{}\printbibliography[title={参考文献}]\endgroup` (or `title={References}` in English mode).

## `degree/profile.tex` Field Mapping

`degree/profile.tex` remains the single source of truth for all degree metadata. `\storyloadprofile{../degree/profile}` maps STORY's standard macros onto `zjuthesis` automatically without expanding fragile commands (`\\`, `\&`, `\LaTeX`, `\the\year`):

| STORY Macro / `\storyunivsetup` Key | `zjuthesis` Macro | Notes |
| --- | --- | --- |
| `\title{\storylocalized{EN}{ZH}}` | `\Title`, `\TitleEng` | `\\` splits automatically into `\titletwolines`/`\titlethreelines` and `\titleengtwolines`/`\titleengthreelines` |
| `\author{\storylocalized{EN}{ZH}}` | `\StudentName` | Also sets PDF `Author` (cleared when `BlindReview=true`) |
| `\advisor{\storylocalized{EN}{ZH}}` | `\AdvisorName` | Masked when `BlindReview=true` |
| `\department{\storylocalized{EN}{ZH}}` | `\Department` | `\\` splits automatically into `\departmenttwolines` |
| `\graduationdate{\storylocalized{EN}{ZH}}` | `\SubmitDate` | Printed on cover as 论文递交日期 / 递交日期 |
| `student-id` / `StudentID` | `\StudentID` | Masked when `BlindReview=true` |
| `major` / `Major` | `\Major` | 学科(专业) / 专业学位类别; `\\` splits into `\majortwolines` |
| `topic` / `Topic` | `\Topic` | 研究方向 / 专业学位领域 (graduate cover) |
| `collaborator` / `ColaboratorName` | `\ColaboratorName` | 合作导师 (masked when `BlindReview=true`) |
| `class-number` / `clc` / `ClassNumber` | `\ClassNumber` | 分类号 (Chinese Library Classification) |
| `security` / `secret-level` / `Security` | `\Security` | 密级 (default `无`) |
| `grade` / `Grade` | `\Grade` | 4-digit cohort year without `级` (undergraduate cover only) |

Standard STORY overrides (`title`, `title*`, `student-name`, `advisor-name`, `department`, `submit-date`) are also accepted inside `\storyunivsetup{...}` and take precedence over the forwarded STORY fields.

## Updating STORY Workflow (`execs/update.sh`)

`execs/update.sh` syncs only STORY-managed workflow assets (`.agents/`, harness skill/hook/command trees, `AGENTS.md`, `.cursor/rules/`, `docs/mds/story-workflow/`, and `execs/`). It **never** overwrites `manus/`, `degree/`, `TEMPLATE.md`, `README.md`, or `README.zh-CN.md`.

On a thesis instance cloned from this `zju` branch, you can safely pull upstream STORY workflow updates from `main` at any time without affecting your ZJU template or vendored `manus/stys/zjuthesis/`:

```bash
bash execs/update.sh --diff   # preview workflow updates from upstream main
bash execs/update.sh          # apply workflow updates safely
```
