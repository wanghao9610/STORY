# STORY Fudan University (`fdu`) Thesis Template

This branch adapts [STORY](https://github.com/wanghao9610/STORY) to **Fudan University (复旦大学)** using TeX Live's built-in `fduthesis` document class.

## Upstream Template & License

- **Upstream repository:** <https://github.com/stone-zeng/fduthesis> (CTAN package `fduthesis`)
- **Verified TeX Live version:** `fduthesis` v0.9a (`2023-05-27`, TeX Live 2025)
- **License:** [LaTeX Project Public License (LPPL) v1.3c](https://www.latex-project.org/lppl.txt) or later (Maintainer: Xiangdong Zeng)
- **Bundling policy:** `fduthesis.cls`, `fduthesis-en.cls`, `fduthesis.def`, and official Fudan vector emblems (`fudan-name.pdf`, `fudan-emblem.pdf`, `fudan-emblem-new.pdf`) are loaded directly from TeX Live — **not** vendored into this repository. Ensure `fduthesis` is installed (e.g., full TeX Live or `tlmgr install fduthesis`).

## Engine, Build, and Lint

`fduthesis` requires **XeLaTeX** (recommended) or LuaLaTeX; pdfLaTeX is not supported. `manus/main.tex` declares `% !TeX program = xelatex` and `% !LW recipe = XeLaTeX`, so STORY's build and lint scripts work out of the box:

```bash
bash execs/run.sh
bash execs/scpts/lint.sh
```

## Architecture

- **`manus/main.tex`** — Fudan entry point (`\documentclass[type=doctor]{fduthesis}`) with commented switches for degree level, layout, English mode, fonts, scanned declaration PDF, and bibliography backend.
- **`manus/stys/story-fdu.sty`** — Thin LaTeX3 adapter loaded before content:
  - Guards the `unicode-math` vs. `amssymb` clash (`manus/stys/story.sty` skips `amssymb` whenever `unicode-math` is already loaded).
  - Loads `manus/stys/story.sty` so all STORY authoring macros (`\todo`, `\parahead`, `\headbf`, `\cmark`, `\xmark`, `\chapref`–`\algref`, `\tablestyle`, `x`/`y`/`z`/`Y`/`P` columns, `Light*` row tints, `\graphicspath{{figs/srcs/}}`) work unchanged.
  - Provides `\storyloadprofile{../degree/profile}`, which captures STORY's standard metadata macros (`\title`, `\author`, `\university`, `\department`, `\submissionstatement`, `\degree`, `\advisor`, `\committee`, `\graduationdate`, `\copyrightyear`), splits raw EN/ZH token lists from `\storylocalized{EN}{ZH}` **without** expanding fragile commands (`\\`, `\&`, `\LaTeX`, `\zhtoday`, `\the\year`), restores native macro meanings, and forwards them to `\fdusetup{info={...}}`.
  - Provides `\storyunivsetup{...}` for FDU-specific fields.
- **Automatic covers & declarations (`auto-make-cover = true`):**
  - **Cover I (`\makecoveri`)** and **Cover II (`\makecoverii`, `指导小组成员` when `instructors` is non-empty)** are generated automatically at `\begin{document}` — do not call `\maketitle`.
  - **Cover III (`\makecoveriii`)** — Fudan's official Originality Statement (`复旦大学学位论文独创性声明`) and Authorization Statement (`复旦大学学位论文使用授权声明`) — is generated automatically at `\end{document}`. To substitute a scanned signed PDF, set `declaration-page = {signed-declaration.pdf}` inside `\fdusetup{style={...}}`.

## Switching Options in `manus/main.tex`

### Degree Level & Page Sides

```latex
\documentclass[type=doctor]{fduthesis}           % 博士学位论文 (default, twoside)
% \documentclass[type=master]{fduthesis}         % 硕士学位论文
% \documentclass[type=bachelor]{fduthesis}       % 本科毕业论文
% \documentclass[type=doctor,oneside]{fduthesis} % 单面排版 (screen reading)
```

Keep `% degree_level:` (`doctoral` | `master` | `bachelor`) and `\degree{...}` in `degree/profile.tex` synchronized with `type=...`, and set `degree-type = academic` (学术学位) or `professional` (专业学位) in `\storyunivsetup` for graduate theses (`bachelor` ignores `degree-type`).

### English Thesis (`fduthesis-en`)

1. Switch the class line in `manus/main.tex` to `\documentclass[type=doctor]{fduthesis-en}`.
2. Comment out `\input{fronts/abstract-zh}` (in `fduthesis-en`, only the English abstract is used; `story-fdu.sty` aliases `abstract*` to `abstract` automatically so `fronts/abstract.tex` compiles cleanly, or you may switch it to `\begin{abstract}`).
3. Keep `cjk-font` commented in `\fdusetup{style={...}}` (`cjk-font` is defined only by the Chinese `fduthesis` class; `fduthesis-en` uses `fandol` for the Chinese cover/declaration pages automatically).
4. Set `% dissertation_language: en` in `degree/profile.tex` once confirmed.

### Fonts

`fduthesis` defaults to `style/font = times` (XITS + TeX Gyre Heros/Cursor + XITS Math) and `style/cjk-font = fandol` (Fandol Song/Hei/Fang/Kai), which are bundled with TeX Live and compile identically on macOS and Linux with 100% embedded outline fonts. To switch fonts in `manus/main.tex`:

- Western & math: `font = times | times* | libertinus | palatino | garamond | lm | none`
- CJK (`fduthesis` only): `cjk-font = fandol | mac | windows | adobe | founder | sinotype | sourcehan | none`

### Bibliography (`bibtex` vs. `biblatex`)

On Day 1 (before `manus/bibs/reference.bib` exists and is cited), bibliography options stay commented so `latexmk` does not fail on an empty bibliography. Once you add `manus/bibs/reference.bib` and cite entries, uncomment **one** backend in `\fdusetup{style={...}}` and uncomment `\printbibliography` in `\backmatter`:

- **BibTeX + `gbt7714` (GB/T 7714-2015, omit `.bib` suffix):**
  ```latex
  bib-backend  = bibtex,
  bib-style    = numerical,      % numerical | author-year | <custom .bst>
  bib-resource = {bibs/reference},
  ```
- **BibLaTeX + Biber + `gb7714-2015` (include `.bib` suffix):**
  ```latex
  bib-backend  = biblatex,
  bib-style    = numerical,      % numerical | author-year | <custom .bbx>
  bib-resource = {bibs/reference.bib},
  ```

## `degree/profile.tex` Field Mapping

| Source in `degree/profile.tex` | Target in `fduthesis` | Notes |
| --- | --- | --- |
| `\title{\storylocalized{EN}{ZH}}` | `info/title` (ZH), `info/title*` (EN) | Preserves `\\`, `\&`, `\LaTeX` unexpanded (`fduthesis` strips `\\` for `pdftitle`) |
| `\author{\storylocalized{EN}{ZH}}` | `info/author` (ZH), `info/author*` (EN) | `author` appears on cover; `author*` sets `pdfauthor` in `fduthesis-en` |
| `\university{...}` | Stored in STORY metadata | Fixed to Fudan University (`复旦大学`); cover emblem uses `fudan-name.pdf` |
| `\department{\storylocalized{EN}{ZH}}` | `info/department` (ZH) | Printed on Cover I (`院系`) |
| `\submissionstatement{}` | Empty | Kept active for `lint.sh`; `fduthesis` renders cover type from `type=` |
| `\degree{\storylocalized{EN}{ZH}}` | Stored in STORY metadata | Checked by `lint.sh` against `% degree_level:` |
| `\advisor{\storylocalized{EN}{ZH}}` | `info/supervisor` (ZH) | Overridable via `\storyunivsetup{supervisor = {...}}` |
| `\committee{...}` | `info/instructors` (ZH) | Comma-separated list for Cover II (`指导小组成员`); overridable via `instructors` |
| `\graduationdate{\storylocalized{EN}{ZH}}` | `info/date` (ZH) | Empty preserves `fduthesis` default `\zhtoday` |
| `\copyrightyear{...}` | Stored in STORY metadata | Checked by `lint.sh --deposit` (four-digit year required for deposit) |
| `\storyunivsetup{degree-type = ...}` | `info/degree` | `academic` (default) or `professional` (alias `degree` also accepted) |
| `\storyunivsetup{major = ...}` | `info/major` | `专业` (or `专业学位类别（领域）` when `professional`) |
| `\storyunivsetup{student-id = ...}` | `info/student-id` | 11-digit Fudan student ID (`学号`) |
| `\storyunivsetup{school-id = ...}` | `info/school-id` | Default `10246` (`学校代码`) |
| `\storyunivsetup{keywords = ...}` | `info/keywords` | Comma-separated Chinese keywords printed by `abstract` |
| `\storyunivsetup{keywords* = ...}` | `info/keywords*` | Comma-separated English keywords printed by `abstract*` |
| `\storyunivsetup{clc = ...}` / `jel = ...` | `info/clc` / `info/jel` | Printed after keywords when non-empty (`jel` replaces `clc` in English abstract) |
| `\storyunivsetup{secret-level = ...}` / `secret-year = ...` | `info/secret-level` / `info/secret-year` | `none` (default), `i` (秘密), `ii` (机密), `iii` (绝密) |

## Front & Back Matter Files

- `manus/fronts/abstract-zh.tex` — Chinese abstract (`\begin{abstract}...\end{abstract}`)
- `manus/fronts/abstract.tex` — English abstract (`\begin{abstract*}...\end{abstract*}`)
- `manus/fronts/acknowledgements-zh.tex` — Acknowledgements (`\begin{acknowledgements}...\end{acknowledgements}`, placed in `\backmatter`, commented until drafted)
- `manus/backs/a_supporting-material-zh.tex` — Starter appendix (commented in `manus/main.tex` until real supporting material is added)

## `execs/update.sh` Compatibility

`bash execs/update.sh` synchronizes only STORY-managed workflow and harness files (`.agents/`, harness directories, `execs/`, `AGENTS.md`, `docs/mds/story-workflow/`) from upstream `main` and **never** overwrites `manus/`, `degree/`, `TEMPLATE.md`, `README.md`, or `README.zh-CN.md`. You can safely pull upstream STORY workflow improvements without disturbing the Fudan University template layer.
