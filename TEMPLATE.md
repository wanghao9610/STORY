# STORY — Peking University (北京大学, `pkuthss`) Template Guide

This branch adapts **STORY** to Peking University graduate theses using the official CTAN / TeX Live built-in **`pkuthss`** document class (`https://github.com/CasperVector/pkuthss`, v1.9.4 in TeX Live 2025).

> **Scope note (Graduate theses only):** `pkuthss` is designed for Peking University **master's (`master`)** and **doctoral (`doctor`)** theses and does **not** include an official undergraduate (`bachelor`) thesis template. Undergraduate authors should confirm their school or department's official template before adopting this branch.

---

## 1. Quick Start

```bash
# Build (auto-selects xelatex via `% !TeX program = xelatex` in manus/main.tex)
bash execs/run.sh

# Verify build, logs, profile consistency, and STORY checks
bash execs/scpts/lint.sh --no-build
```

- **Engine:** `xelatex` (mandatory with `pkuthss` + `UTF8` and `unicode-math`).
- **System class policy:** `pkuthss.cls` and its `.def`/logo files are loaded directly from TeX Live (not vendored into the repository, respecting LPPL 1.3c).
- **Zero-config fonts:** `manus/main.tex` passes `fontset=fandol` to `pkuthss` (`ctexbook`) so macOS, Linux, and Windows TeX Live installations compile identically without commercial SimSun/FangSong fonts. `story-pku.sty` selects TeX Live's `pkulogo.eps` inside `\maketitle` and `latexmkrc` passes `-dPDFSETTINGS=/prepress` to `xdvipdfmx`'s `rungs` EPS converter so the Base-14 `Times-Bold` inside TeX Live's PKU seal is 100% embedded (`pdffonts` shows `emb=yes` for every font, 0 Type 3 fonts).

---

## 2. File Layout & Adapter Layer

| Path | Role |
| --- | --- |
| `manus/main.tex` | PKU entry point (`\documentclass[UTF8,fontset=fandol]{pkuthss}` + `\usepackage{stys/story-pku}`) |
| `manus/stys/story-pku.sty` | Adapter layer: option switches (`doctor`/`master`/`blind`), package clash guard, `\storyloadprofile`, `\storyunivsetup`, `\pkucopyright`, `\origin`, and `gbt7714` (`natbib`) styling |
| `manus/stys/story.sty` | STORY authoring macros (`\todo`, `\parahead`, `\cmark`/`\xmark`, `\chapref`..`\algref`, `\tablestyle`, `x`/`y`/`z`/`Y`/`P`, `Light*` tints), with `unicode-math` guard on `amssymb` |
| `degree/profile.tex` | Canonical STORY degree profile + `\storyunivsetup{...}` PKU metadata block |
| `manus/fronts/abstract-zh.tex` | Chinese abstract (`cabstract`; keywords come from `ckeywords` in `degree/profile.tex`) |
| `manus/fronts/abstract.tex` | English abstract (`eabstract`; switches automatically to `beabstract` in blind mode; keywords come from `ekeywords`) |
| `manus/fronts/acknowledgements-zh.tex` | Acknowledgements (`\chapter{致谢}` in `\backmatter`; automatically skipped in blind mode) |
| `manus/backs/a_supporting-material-zh.tex` | Starter Chinese appendix (commented in `manus/main.tex` until populated) |

---

## 3. Class & Adapter Options (`manus/main.tex`)

All `pkuthss` and `ctexbook` class options work on `\documentclass[...]{pkuthss}`. In addition, `stys/story-pku.sty` consumes three convenience options passed either to `\documentclass[...]{pkuthss}` or `\usepackage[...]{stys/story-pku}`:

| Option | Effect |
| --- | --- |
| `UTF8` | Required by `pkuthss` under XeLaTeX. |
| `fontset=fandol` (default) | Cross-platform TeX Live Fandol CJK fonts (`FandolSong`, `FandolHei`, `FandolKai`, `FandolFang`). Switch to `fontset=mac`, `fontset=windows`, `fontset=ubuntu`, or `fontset=none` if rare characters are missing or commercial SimSun/FangSong fonts are required for final submission. |
| `doctor` (default) | Sets default `cthesisname={博士学位论文}`, `ethesisname={Doctor Thesis}`, `thesiscover={博士研究生学位论文}`. |
| `master` | Sets default `cthesisname={硕士学位论文}`, `ethesisname={Master Thesis}`, `thesiscover={硕士研究生学位论文}`. |
| `blind` (or `\blindtrue`) | Double-blind review mode: cover switches to `\makeblind`, English abstract switches `eabstract` to `beabstract`, and acknowledgements are omitted. |
| `ugly` | Enables `pkuthss`'s strict written-spec font sizes, caption size, keyword label (`KEY WORDS:`), and margins (see `texdoc pkuthss`). |
| `openany` | Suppresses blank even pages between chapters in two-sided mode. |

---

## 4. Metadata Mapping (`degree/profile.tex` → `\pkuthssinfo`)

`\storyloadprofile{../degree/profile}` captures STORY's standard single-argument fields without expanding fragile commands (`\thssnl`, `\\`, `\&`, `\LaTeX`), restores the native commands, and forwards the extracted token lists plus `\storyunivsetup{...}` via `\expanded{\noexpand\pkuthssinfo{...}}`:

| STORY field (`degree/profile.tex`) | Mapped `pkuthssinfo` key(s) | Notes |
| --- | --- | --- |
| `\title{\storylocalized{EN}{ZH}}` | `etitle`, `ctitle` | Use `\thssnl` (not `\\`) for manual line breaks so `\makeblind` also compiles cleanly. |
| `\author{\storylocalized{EN}{ZH}}` | `eauthor`, `cauthor` | Used on cover, English abstract, and PDF metadata. |
| `\university{\storylocalized{EN}{ZH}}` | `euniversity`, `cuniversity` | Pre-filled with `Peking University` / `北京大学`. |
| `\department{\storylocalized{EN}{ZH}}` | `school` | Chinese unit name on cover. |
| `\advisor{\storylocalized{EN}{ZH}}` | `ementor`, `cmentor` | Multiple advisors may use `\\` in Chinese with `mentorlines={2}` in `\storyunivsetup`. |
| `\graduationdate{\storylocalized{EN}{ZH}}` | `date` | Chinese date shown at the bottom of the cover. |
| `\submissionstatement{}`, `\degree{...}`, `\committee{}`, `\copyrightyear{...}` | Stored in STORY internal macros | Preserved for STORY lint and deposit gates (`\submissionstatement{}` stays empty since PKU covers omit it). |

PKU-specific keys live in `\storyunivsetup{...}` at the bottom of `degree/profile.tex` and always take precedence over mapped defaults:

- `studentid`, `cmajor`, `emajor`, `direction`, `mentorlines`
- `ckeywords`, `ekeywords` (printed automatically at the bottom of `cabstract` and `eabstract`/`beabstract`)
- `degreetype` (`1` = 学术学位, `2` = 专业学位, `0` = hidden)
- `blindid`, `discipline` (一级学科, printed on `\makeblind` double-blind cover)
- Optional overrides: `cthesisname`, `ethesisname`, `thesiscover`, `cabstractname`, `eabstractname`

Keep `% degree_level:` (`master` or `doctoral`) and `% dissertation_language:` (`zh`) empty until author-confirmed, then fill them along with the placeholder fields before deposit.

---

## 5. Copyright & Originality Statements (`\pkucopyright` and `\origin`)

`pkuthss.cls` v1.9.4 does not define built-in `\pkucopyright` or `\origin` macros; instead, the official TeX Live distribution provides `example/chap/copy.tex` and `example/chap/origin.tex` under the 3-clause BSD license. `manus/stys/story-pku.sty` wraps those exact PKU institutional statements using `\providecommand{\pkucopyright}` and `\providecommand{\origin}` (so any future native class command takes precedence automatically) and `manus/main.tex` places `\pkucopyright` right after the cover and `\origin` at the end of `\backmatter`.

---

## 6. Bibliography Backends

Both backends keep bibliography generation commented out on Day 1 so a fresh clone with no citations never triggers BibTeX/Biber errors in `lint.sh`.

### Default: BibTeX + `gbt7714` (GB/T 7714-2015 Numerical)

Works across all platforms and TeX Live builds (including macOS arm64 environments where TeX Live's universal `biber` wrapper is affected by Apple's `lipo -extract_family` removal).

1. Add entries to `manus/bibs/reference.bib` and cite them with `\cite{...}`.
2. Keep `\usepackage{gbt7714}` active in `manus/main.tex` (`story-pku.sty` automatically styles `\bibsection` via `\specialchap{\bibname}`, sets `\bibfont` to `\zihao{5}\linespread{1.27}\selectfont`, and sets `\bibsep` to `3bp`).
3. Uncomment in `manus/main.tex`:
   ```latex
   \bibliographystyle{gbt7714-numerical}
   \bibliography{bibs/reference}
   ```

### Optional: `biblatex` + `biber` (`caspervector` or `gb7714-2015`)

`pkuthss`'s upstream examples use `biblatex` with `biblatex-caspervector` (or `biblatex-gb7714-2015`) and `biber`. To switch on platforms with a working `biber` binary:

1. Comment out `\usepackage{gbt7714}` and the `\bibliographystyle` / `\bibliography` lines in `manus/main.tex`.
2. Uncomment either `style=caspervector` (`sorting=ecnyt`, `cenyt`, or `none`; optional `ugly`) or `style=gb7714-2015`, plus `\renewcommand*{\bibfont}`, `\setlength{\bibitemsep}{3bp}`, `\addbibresource{bibs/reference.bib}`, and `\printbibliography[heading=bibintoc,title={参考文献}]`.
3. For Chinese pinyin sorting with `caspervector`, configure `$biber = 'biber -l zh__pinyin --output-safechars %O %S';` in `latexmkrc` (see `texdoc pkuthss` and `texdoc biblatex-caspervector`).

---

## 7. Notes & Troubleshooting

- **Table font size:** `pkuthss` deliberately leaves table font sizes to the author; confirm your school's required table size (typically 五号 `\zihao{5}` or 小五号 `\zihao{-5}`) and configure `\tablestyle` accordingly.
- **Rare CJK characters:** If Fandol reports `Missing character:` for uncommon Chinese glyphs (e.g., `〇` or rare names), switch `fontset=fandol` to `fontset=mac` (macOS) or `fontset=windows` (Windows) or configure `fontset=none` with full-coverage GB18030 fonts.
- **PDF hyperlink boxes:** Colored boxes around links appear only on screen and do not print; uncomment `\hypersetup{hidelinks}` in `manus/main.tex` if you want them hidden on screen as well.
