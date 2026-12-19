# Visual Standards — Thesis Visual Craft Contract & `notes/style.md` `## Visual` Schema

This reference defines the visual craft standards for STORY thesis figures (and coordinates with `story-tabs-builder/references/table-design.md` for tables). Load it on demand during `story-figs-designer plan`, flagship or result figure authoring, and visual quality reviews.

## Institutional Precedence (`degree/requirements.md`)

**`degree/requirements.md` and `degree/profile.tex` always override every default in this guide.**

- Check `degree/requirements.md` before choosing typefaces, minimum font sizes, color usage, or table shading. If the institution mandates monochrome figures, Chinese Songti/Heiti + Times New Roman figure typography, a larger minimum font floor (for example, Chinese 五号 `10.5pt` or 小五号 `9pt`), or monochrome three-line tables (三线表), follow the confirmed institutional rule without exception.
- Check `degree/profile.tex` for `% dissertation_language` (`en | zh`) and `% degree_level` (`bachelor | master | doctoral`). Never invent institutional rules or infer degree level from conversation.
- Every plotted number, comparison, example snippet, and quantitative label remains governed by conventions §2 (`mates/` fingerprints, `.map.md` evidence map, `\todo{...}` for missing values). Visual polish never alters, interpolates, or fabricates data.

## The Visual Craft Contract

The visual counterpart to the prose human-writing contract (conventions §5):

1. **Visual quality is the first criterion.** Correct and tidy is necessary, never sufficient. A figure should look intentionally crafted for this thesis, never like raw plotting-library output or a machine-generated diagram.
2. **Clear visual hierarchy.** Separate layers by tone, weight, and size: quiet pale grounds gather related regions, fine rules organize structure, muted tones carry context and intervals, and saturated deep tones carry the primary comparison or contribution. Elements of equal visual weight throughout look unfinished.
3. **Rich graphic content, never dense text.** Compact compositions with no dead blank corners achieve richness through structure, layering, and underlying data detail (individual models, runs, layers, cases, distributions, and ranks alongside means) — never through text walls, bloated icons, or grids of repetitive mini-plots.
4. **Multi-depth layered color.** Build every figure around at least two contrasting, harmonious color families with multiple depth levels (deep primary tones, muted secondary tones, pale grounds, and 5+ step perceptual gradients in OKLab for continuous quantities). Single flat hues and default library palettes are rejected.
5. **Horizontal labels everywhere.** Keep axis ticks, category names, and annotations horizontal. When category names collide along a horizontal axis, transpose the chart into horizontal bars/dot-plots rather than rotating or slanting labels.
6. **Grayscale and accessibility survival.** Every distinction must survive grayscale printing and color-vision deficiency through distinct luminance steps plus redundant encoding (marker shapes, line styles, direct text labels, or hatching/ordering). Never rely on color alone.
7. **Live vector text only.** Every word, axis label, unit, and number must be real embedded vector text (never rasterized pixels, never outlined glyph paths, and never Type 3 bitmap fonts), verified by `fig_check.pl`.

## Anti-AI-Slop Prohibitions

Reject and revise any draft figure exhibiting these habits:

- **Middle-dot (`·`) text separators** inside figure labels, panel headers, or captions.
- **Cartoonish, oversized, or generic icons** (robots, gears, magnifying glasses, clipboards, lightbulbs, shields). When small icons genuinely clarify a schematic, keep them small, uniform in stroke weight, and strictly auxiliary.
- **Panel letters followed by sentence-long titles** (keep panel labels tight: `(a) Throughput by batch size`, not `(a) Our method achieves higher throughput across all batch sizes`).
- **Oversized KPI numbers, giant callout badges, or bloated headings** that dominate data or structure.
- **Default software blue and AI-card backgrounds** (standard Matplotlib blue/orange defaults, neon gradients, heavy drop shadows, glossy rounded cards).
- **Rotated or slanted tick/category names** and oversized decorative circles or blocks encoding minimal data.
- **Plain default sans-serif typefaces** (`Helvetica`, `Arial`, `TeX Gyre Heros`, `DejaVu Sans`) in figures.

## Tiered Rules by Thesis Display Kind

Plan all main-chapter displays as one coherent thesis set (`story-figs-designer plan`) rather than one disconnected figure at a time.

### Tier 1 — Flagship Thesis Figures

- **Scope:** Chapter 1 research-arc / thesis roadmap figure, core method or capstone system architecture overview figures, and (for `doctoral` dissertations whose confirmed research arc calls for it) a cross-study synthesis diagram unifying multiple studies or publications.
- **Standard:** Highest visual craft; presents structure, relationships, and thesis contribution at a glance (it may preview a decisive finding, but must not read as an ordinary results plot).
- **Authoring:** Prefer `references/html-svg-pipeline.md` (single-file HTML/CSS/SVG → Chrome vector PDF) or clean TikZ. Strong candidates for `story-figs-designer explore` (2–4 parallel visual directions) using author-selected reference figures registered in `mates/manual/` and cataloged in `notes/style.md` `### Visual references`. Learn craft level and layering from references without copying their composition.

### Tier 2 — Chapter Result & Experiment Figures

- **Scope:** Quantitative and real-example figures across main chapters (`manus/chaps/<nn>_*.tex`).
- **One conclusion per figure:** Every element serves one clear sentence in `### Display plan`. Split unrelated metrics or populations into separate figures, a table, or an appendix. Never repeat the same result across two main-chapter figures.
- **Non-repeating forms across the thesis:** Assign Primary and Backup chart forms across all planned result figures at once so consecutive or sibling chapters do not recycle identical bar/line templates (e.g., range/dot plots, distributions with individual marks, ordered heatmaps with perceptual gradients, curves with shaded intervals, mirrored comparisons, stage flows, scatter with marginal summaries). Variety never justifies a form that misrepresents the data (a line joins only ordered values; areas/sectors show only parts of one total).
- **Detailed underlying data:** Plot individual cases, runs, budgets, layers, or subgroups alongside summary statistics whenever `mates/` holds them.
- **Span & compact height:** In single-column theses (`\textwidth` typically `410–468 pt`), mix full-width (`\linewidth`) multi-group displays with compact half-width (`0.48\linewidth`) or side-by-side displays so consecutive pages keep visual rhythm. Keep full-width figures low relative to their width as a preference — never by shrinking text below the minimum type floor.
- **No reference-figure lock-in:** Draw experiment figures freely from the data, planned form, and locked thesis palette rather than imitating schematic reference images.
- **Real-example figures:** Quote verbatim from fingerprinted `mates/` records (marking omissions with ellipses) and highlight the decisive difference clearly.

### Tier 3 — Back-Matter & Appendix Displays (`manus/backs/[a-z]_*`)

- **Scope:** Supporting plots, ablations, diagnostic curves, and supplementary tables in appendices.
- **Standard:** Keep simple in every respect. Use the most direct standard chart form, inheriting the thesis typefaces and palette lock from `notes/style.md` `## Visual` without extra decorative styling or multi-candidate exploration.
- **Minimum bar still holds:** Legible text above the type floor, zero overlap or clipping, zero AI-slop habits, and full `.map.md` + `fig_check.pl` provenance compliance.

### Tables vs. Figures

Tables are not figures: they use the thesis body typeface (never figure display typefaces) and follow `story-tabs-builder/references/table-design.md`. When `degree/requirements.md` mandates monochrome three-line tables (三线表), Open monochrome `booktabs` strictly overrides Banded shading.

## Bilingual EN / ZH Typography & CJK Rules

Choose one figure typeface pair for the entire thesis and record it in `notes/style.md` `## Visual`:

| Thesis language (`% dissertation_language`) | Recommended figure typefaces (headings / labels & body) | Notes |
| --- | --- | --- |
| `en` (English) | `Roboto Serif` + `Lexend`, `Avenir Heavy` + `Lexend`, `Optima`, or `Times New Roman` (bold/italic hierarchy) | Never plain `Helvetica`, `Arial`, or `TeX Gyre Heros`. |
| `zh` or bilingual (`en` + `cjk`) | `Noto Serif SC` + `Roboto Serif`, `Noto Sans SC` + `Lexend`, or `Source Han Serif/Sans SC` paired with `Roboto Serif`/`Lexend` | Match Latin and CJK stroke weight and visual x-height. |
| Institutional CJK mandate | `Songti SC` / `SimSun` + `Times New Roman` (serif) or `Heiti SC` / `SimHei` + `Lexend` (sans) | Use whenever `degree/requirements.md` specifies Songti/Heiti/Times. |

- **Minimum type size (`min figure type`):** STORY defaults to **`9pt`** (fit for single-column 10–12pt thesis body text). Override upward whenever `degree/requirements.md` mandates a larger size (e.g., `10.5pt` 五号 or `9pt` 小五号), or adjust explicitly in `notes/style.md` `## Visual` for dense multi-panel figures (never below `7pt`). Defense slides (`story-defn-builder`) enforce a **`14pt`** floor.
- **Custom font storage (zero bundled binaries):** STORY ships zero `.ttf`/`.otf`/`.png` font binaries. Place project-local `.ttf`/`.otf` files in a directory pointed to by `.env` `FIG_FONTS_DIR` (for example, `mates/manual/fonts/` or a local font directory outside `manus/`), pass `--fonts <dir>` to `fig_render.pl`, or store figure-specific fonts inside a multi-file source directory `manus/figs/srcs/<owner>_<slug>/`. **Never** create `manus/figs/srcs/fonts/` — `lint.sh` enforces `<owner>_<slug>` on every top-level entry in `manus/figs/srcs/`.
- **CJK PDF font embedding warning:** With `pdf.fonttype: 42`, Matplotlib prints CFF `.otf` CJK fonts blank, and Chrome's PDF backend converts CFF `.otf` CJK fonts as well as macOS `PingFang SC`/`Hiragino Sans GB` into `Type 3` fonts (failing `fig_check.pl` and Deposit Gate 1). Always use TrueType `.ttf` CJK fonts (`NotoSansSC`/`NotoSerifSC` `.ttf` via `FIG_FONTS_DIR`) or CID TrueType system fallbacks (`Heiti SC`, `STHeiti`, `Songti SC`, `STSong`, `Microsoft YaHei`).

## Caption Discipline

- Write captions in `manus/figs/<owner>_<slug>.tex` outside the rendered graphic (never bake the figure number or caption paragraph into the PDF).
- Keep captions **affirmative and self-contained**: lead with the visual takeaway, then supply the reading key (symbols, colors, error bars, baseline definitions, or truncated-axis markers).
- Include **zero disclaimers, apologies, or defensive justifications**, and avoid repeating full numerical tables or procedures already stated in the chapter prose.
- Follow conventions §5 & §8 formatting: one sentence per line (format English with `bash execs/scpts/fmt.sh`, break Chinese sentences by hand), and anchor every numeric or comparative statement in `<owner>_<slug>.map.md`.

## Reference Pool (`mates/manual/`)

To establish a visual craft target for flagship figures, authors may register curated reference figures into `mates/manual/` (via `story-evid-curator register`, or reference a local path documented in `notes/style.md` `### Visual references`). Catalog each reference with its typefaces, specific visual strengths, and explicit `Adapt / Avoid` notes. Never copy a reference figure's composition or data.

## `notes/style.md` `## Visual` Schema

`notes/style.md` is co-owned at the section level:
- `story-copy-editor style` owns the prose sections (`## Dials`, `## Thesis voice and conventions`, `## Prefer / Avoid`, `## Never`, `## Samples`) and **must preserve `## Visual` untouched**.
- `story-figs-designer` owns `## Visual` (and may lazily create `notes/style.md` with frontmatter + `## Visual` when absent) and **must preserve all prose sections untouched**.
- `story-tabs-builder`, `story-defn-builder`, and `audit_figs.pl` read `## Visual` (with `degree/requirements.md` always taking precedence).

Use this exact English structural schema so `audit_figs.pl` and `style_metrics.pl` parse cleanly:

```markdown
## Visual

### Visual dials
| Dial | Setting | Notes |
|---|---|---|
| figure typefaces | Roboto Serif + Lexend | headings / body (or EN+ZH pair matching % dissertation_language) |
| min figure type | 9pt | degree/requirements.md floor overrides (STORY default 9pt) |
| target slot widths | full=418.25pt, half=200.0pt | measured via fig_render.pl measure |
| table style (main) | banded | open (three-line / 三线表) whenever degree/requirements.md mandates |
| table style (appendix) | open | clean booktabs (longtable for multi-page manus/backs/) |
| grayscale safe | required | distinct luminance + markers/dashes |

### Palette
| Role / Entity | Hex | Depth / Usage |
|---|---|---|
| Ours (primary) | #1f5561 | deep primary data & emphasis |
| Baseline A | #c85a32 | contrasting secondary series |
| Neutral / Context | #5a5a5a | intervals, rules, muted context |
| Ground tint | #f3f6f7 | quiet panel/header ground |
| Gradient (5-step) | #edf4f6 -> #9dc3cc -> #4f8c9b -> #1f5561 -> #12333b | OKLab continuous ramp |

### Display plan
| ID | Conclusion (one sentence) | Primary form | Backup form | Span / Width | Tier |
|---|---|---|---|---|---|
| F001 | ... | thesis-arc diagram | layered pipeline | full (418.25pt) | flagship |

### Visual references
| Path (mates/manual/...) | Typefaces | Strengths | Adapt / Avoid |
|---|---|---|---|
| mates/manual/ref-example.png | Roboto Serif + Noto Serif SC | crisp layering, restrained palette | keep icons minimal; avoid dense corner notes |
```
