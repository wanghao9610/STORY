# STORY Sun Yat-sen University (`sysu`) Thesis Template

This branch adapts [STORY](https://github.com/wanghao9610/STORY) to **Sun Yat-sen University (中山大学)** using the upstream `sysuthesis` document class.

## Upstream Template & License

- **Upstream repository:** <https://github.com/SYSU-SCC/sysu-thesis>
- **Vendored version & commit:** `sysuthesis` v2.1.1 (`2026-06-15`, +1 commit at `33eb453`)
- **Licenses:**
  - Repository license: **GNU General Public License v3.0 or later (GPL-3.0-or-later)** — vendored verbatim at [`manus/stys/sysuthesis/LICENSE`](manus/stys/sysuthesis/LICENSE).
  - File-level headers in `sysuthesis.cls` and the GB/T 7714-2025 bibliography styles (`sysuthesis-*.bst`, `sysuthesis-*.bbx`, `sysuthesis-*.cbx`): **LaTeX Project Public License (LPPL) v1.3c or later**.
- **Verbatim bundling policy:** All vendored upstream files under `manus/stys/sysuthesis/` (`sysuthesis.cls`, `LICENSE`, `sysuthesis-{numerical,authoryear}.bst`, `sysuthesis-{numeric,authoryear}.{bbx,cbx}`, `sysuthesis-inline.cbx`, and `image/template/{SYSULogo,sysu-logo}.pdf`) are copied **verbatim** with zero modifications. All STORY integration lives in [`manus/stys/story-sysu.sty`](manus/stys/story-sysu.sty).

## Engine, Build, and Lint

`sysuthesis` requires **XeLaTeX** (recommended) or LuaLaTeX; pdfLaTeX is not supported. `manus/main.tex` declares `% !TeX program = xelatex` and `% !LW recipe = XeLaTeX`, and `execs/run.sh` automatically sets recursive `TEXINPUTS`/`BSTINPUTS` covering `manus/stys//`, so STORY's build and lint scripts work out of the box:

```bash
bash execs/run.sh
bash execs/scpts/lint.sh
```

## Architecture

- **`manus/main.tex`** — SYSU thesis entry point (`\documentclass[degree=doctor,fontset=fandol]{sysuthesis}`) wiring `\maketitle`, `\copyrightpage`, `\frontmatter` (Chinese/English abstracts, table of contents), `\mainmatter`, bibliography, `\appendix`, and `\backmatter` (acknowledgements, optional research achievements).
- **`manus/stys/story-sysu.sty`** — Thin LaTeX3 adapter loaded before content:
  - Suppresses the `amssymb` vs. `unicode-math` clash (`sysuthesis.cls:482` and `\newcommand\square` at `sysuthesis.cls:1289`) while loading `manus/stys/story.sty` (which also carries a 1-line `\@ifpackageloaded{unicode-math}` guard), restoring `ver@amssymb.sty` afterwards so `math-font=cm` or `math-font=none` still works if selected.
  - Bridges `sysuthesis`'s language flag (`\ifsysu@main@language@chinese`) into `\ifstory@chinese` before loading `story.sty` because `sysuthesis.cls` loads `ctexbook` with `scheme=plain`, ensuring `\storylocalized`, `\parahead`, and `\chapref`–`\algref` localize accurately in both Chinese and English modes.
  - Configures `logo-path = stys/sysuthesis/image/template` in `\sysusetup` and preserves `\graphicspath{{figs/srcs/}{stys/sysuthesis/image/template/}}` so both graduate (`SYSULogo.pdf`) and bachelor (`sysu-logo.pdf`) covers resolve cleanly.
  - Patches `\sysu@title@page@graduate@zh` in memory so `\\` line breaks inside bilingual `\title` values work safely inside the cover's `tabularx` title block without editing `sysuthesis.cls`.
  - Provides `\storyloadprofile{../degree/profile}`, which captures STORY's standard metadata macros (`\title`, `\author`, `\university`, `\department`, `\submissionstatement`, `\degree`, `\advisor`, `\committee`, `\graduationdate`, `\copyrightyear`), splits raw EN/ZH token lists from `\storylocalized{EN}{ZH}` without expanding fragile commands (`\\`, `\&`, `\LaTeX`, `\the\year`), restores native macro meanings, safely handles both ISO `YYYY-MM-DD` and free-text `\graduationdate` values, and forwards fields to `\sysusetup{...}`.
  - Provides `\storyunivsetup{...}` for SYSU-specific fields (applied after standard fields so explicit overrides take precedence).
- **Front & back matter:**
  - `manus/fronts/abstract-zh.tex` uses `sysuthesis`'s native `abstract` environment (keywords come from `keywords` in `\storyunivsetup`).
  - `manus/fronts/abstract.tex` uses `sysuthesis`'s native `abstract*` environment (keywords come from `keywords*` in `\storyunivsetup`).
  - `manus/fronts/acknowledgements-zh.tex` uses `sysuthesis`'s native `acknowledgements` environment (placed in `\backmatter`, commented out until drafted).
  - Official covers (`\maketitle`) and originality/authorization/integrity declarations (`\copyrightpage`) are generated natively by `sysuthesis`.

## Switching Options in `manus/main.tex`

### Degree Level, Degree Type, Language, and Output Mode

```latex
\documentclass[degree=doctor,fontset=fandol]{sysuthesis}                          % 博士学位论文 (default)
% \documentclass[degree=master,fontset=fandol]{sysuthesis}                        % 硕士学位论文
% \documentclass[degree=bachelor,fontset=fandol]{sysuthesis}                      % 本科毕业论文（设计）
% \documentclass[degree=master,degree-type=professional,fontset=fandol]{sysuthesis} % 专业学位论文
% \documentclass[degree=doctor,language=english,fontset=fandol]{sysuthesis}       % English thesis
% \documentclass[degree=doctor,output=electronic,fontset=fandol]{sysuthesis}      % 电子版单面彩色链接
```

- Keep `% degree_level:` (`doctoral` | `master` | `bachelor`), `% dissertation_language:` (`zh` | `en`), and `\degree{...}` in `degree/profile.tex` synchronized with the class options once confirmed.
- Additional `sysuthesis` class options include `openany` (default) / `openright`, `section-style=chinese|arabic` (bachelor section numbering), and `badge-color=green|red|black`.

### Fonts

`manus/main.tex` defaults to `fontset=fandol` (TeX Gyre Termes/Heros/Cursor + Fandol Song/Hei/Fang/Kai + XITS Math via `unicode-math`), which is bundled with TeX Live and compiles identically across macOS and Linux with 100% embedded outline fonts.

- `fontset=auto` selects platform fonts automatically (`windows` -> SimSun/SimHei/Times New Roman, `mac` -> Songti SC/Heiti SC/Times New Roman, `ubuntu` -> Noto CJK, else `fandol`). Note that `fontset=mac` defines `zhyuan` with `Yuanyi SC` (which is absent on recent macOS releases if `\CJKfamily{zhyuan}` is invoked) and `degree-type=professional` uses `LiSu` / `Baoli SC` (falling back to `\sffamily` under `fandol`).
- Before final submission, SYSU's upstream guide recommends compiling with `fontset=windows` (SimSun/SimHei + Times New Roman) if institutional review checks exact font metrics.
- Math font & style can be configured inside `\sysusetup{...}` in `manus/main.tex`: `math-font = auto | xits | stix | libertinus | newcm | lm | cm | newtx | none` and `math-style = TeX | GB | ISO`.

### Bibliography Backend

- **Default: BibTeX + `natbib` (GB/T 7714-2025).** `manus/main.tex` loads `\usepackage[sort]{natbib}` and keeps `% \bibliographystyle{sysuthesis-numerical}` + `% \bibliography{bibs/reference}` commented until `manus/bibs/reference.bib` contains at least one cited entry.
  - Set `cite-style = super` (default, superscript `[1]`) or `cite-style = inline` (inline `[1]`) in `\sysusetup{...}`, or use `\inlinecite{key}` locally.
  - For author-year citations, switch to `\usepackage{natbib}` and `\bibliographystyle{sysuthesis-authoryear}`.
- **Optional: BibLaTeX + Biber (GB/T 7714-2025).** Comment out `\usepackage[sort]{natbib}`, uncomment one `biblatex` style line (`sysuthesis-numeric`, `bibstyle=sysuthesis-numeric,citestyle=sysuthesis-inline`, or `sysuthesis-authoryear`) plus `\addbibresource{bibs/reference.bib}`, and uncomment `\printbibliography` instead of `\bibliographystyle` / `\bibliography`. Note that BibLaTeX requires a working `biber` binary on your platform.

## `degree/profile.tex` Field Mapping

| STORY field in `degree/profile.tex` | Forwarded to `sysuthesis` | Notes |
| --- | --- | --- |
| `\title{\storylocalized{EN}{ZH}}` | `title = {ZH}`, `title* = {EN}` | Supports `\\`, `\&`, `\LaTeX` without premature expansion; monolingual plain `\title{...}` clears the opposite cover placeholder |
| `\author{\storylocalized{EN}{ZH}}` | `author = {ZH}`, `author* = {EN}` | Printed on cover and graduate abstracts |
| `\university{...}` | `\story@university` | Pre-filled as `Sun Yat-sen University` / `中山大学`; `sysuthesis` prints the official emblem and university title |
| `\department{\storylocalized{EN}{ZH}}` | `department = {ZH}` | Printed on bachelor covers |
| `\submissionstatement{}` | `\story@submissionstatement` | Left empty (`sysuthesis` prints the official cover designation) |
| `\degree{...}` | `\story@degree` | Kept in sync with `% degree_level:` and class option `degree=` |
| `\advisor{\storylocalized{EN}{ZH}}` | `supervisor = {ZH}`, `supervisor* = {EN}` | Separate multiple supervisors with ASCII commas `,` |
| `\committee{}` | `\story@committee` | Graduate cover prints blank defense committee signature lines |
| `\graduationdate{...}` | `date` (if ISO `YYYY-MM-DD`) or cover/acknowledgements date text | Both ISO `YYYY-MM-DD` (formatted natively as `YYYY 年 M 月`) and free text (e.g. `2027年5月`) are supported safely |
| `\copyrightyear{...}` | `\story@copyrightyear` | Stored in STORY fallback macro |

SYSU-specific keys live in `\storyunivsetup{...}` at the bottom of `degree/profile.tex`:

- `speciality`, `speciality*` — discipline/major printed on covers and graduate abstracts (`major`/`major*` accepted as aliases)
- `student-id` — student ID (printed on bachelor covers)
- `practice-supervisor`, `practice-supervisor*` — optional practice supervisor(s) (comma-separated)
- `professional-type`, `professional-type*` — professional degree category when using `degree-type=professional`
- `secret-level`, `secret-level*`, `secret-year` — confidentiality level (`绝密` | `机密` | `秘密` | `控阅`, empty = public) and duration in years
- `date` — optional ISO `YYYY-MM-DD` override taking precedence over `\graduationdate`
- `reviewer` — optional `true` | `false` flag for graduate declaration page
- `keywords`, `keywords*` (and optional `keywords**` for bachelor French abstract) — ASCII comma-separated abstract keywords

## `execs/update.sh` Compatibility

`bash execs/update.sh` updates only STORY-managed workflow assets (`.agents/`, `.agy/`, `.claude/`, `.codex/`, `.cursor/`, `.devin/`, `.dsh/`, `.kimi-code/`, `.pi/`, `.qwen/`, `AGENTS.md`, `docs/mds/story-workflow/`, and `execs/`). It **never** overwrites `manus/`, `degree/`, or `TEMPLATE.md`, so `manus/stys/sysuthesis/`, `manus/stys/story-sysu.sty`, `manus/stys/story.sty`, `manus/main.tex`, and `degree/profile.tex` remain intact across upstream STORY updates.
