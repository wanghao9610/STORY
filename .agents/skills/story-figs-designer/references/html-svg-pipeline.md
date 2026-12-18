# HTML/SVG Vector Figure Pipeline (9-Harness Portable)

This reference defines STORY's portable, zero-Python workflow for authoring conceptual, research-arc, cross-study synthesis, method/architecture, real-example, and mixed EN/CJK figures as single-file HTML/CSS/SVG rendered to crisp vector PDF via headless Chrome (`fig_render.pl html`).

Load this file on demand when authoring or revising an `.html` figure under `manus/figs/srcs/` (or redrawing a simplified figure for a defense deck in `story-defn-builder`).

## When to Use This Pipeline

- **First choice for:** Chapter 1 research-arc / thesis roadmap figures, doctoral cross-study synthesis diagrams, method and system architectures, annotated example comparisons, and any figure combining English + Simplified Chinese typography.
- **Not the only choice:** Pure quantitative data plots often work better in user-owned Python/Matplotlib (`references/plot-kit.md`) or TikZ/pgfplots; existing `.drawio`, `.svg`, or `.pptx` sources remain valid editable sources under `manus/figs/srcs/`.

## Exact Slot-Width Single-File Template

First measure the exact thesis text width from the active entry point (`STORY_MAIN` or `--main`):

```bash
perl .agents/skills/story-figs-designer/scripts/fig_render.pl measure
perl .agents/skills/story-figs-designer/scripts/fig_render.pl measure --main manus/main-zh.tex
```

Author the figure as one self-contained file at `manus/figs/srcs/<owner>_<slug>.html` (or `manus/figs/srcs/<owner>_<slug>/index.html` when bundled with local helper assets/fonts). Set `@page` and `body` to the exact target dimensions in CSS `pt` (1 CSS `pt` = 1 PDF/TeX `pt`, so `\includegraphics[width=\linewidth]{figs/srcs/<owner>_<slug>}` embeds at exact 1:1 scale with zero font scaling):

```html
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <!-- src: mates/project-a/wkdrs/results/summary.md#main-table sha256: <64-hex> -->
  <style>
    @page { size: 418.25pt 210pt; margin: 0; }
    * { box-sizing: border-box; }
    html, body {
      margin: 0;
      padding: 0;
      width: 418.25pt;
      height: 210pt;
      overflow: hidden;
      background: #ffffff;
      color: #16181a;
      font-family: "Lexend", "Noto Sans SC", "Heiti SC", "STHeiti", "Microsoft YaHei", sans-serif;
      font-size: 9pt;
      line-height: 1.25;
      -webkit-print-color-adjust: exact;
      print-color-adjust: exact;
    }
    .canvas {
      width: 418.25pt;
      height: 210pt;
      padding: 8pt;
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 10pt;
    }
    .title {
      font-family: "Roboto Serif", "Noto Serif SC", "Songti SC", "STSong", serif;
      font-size: 10.5pt;
      font-weight: 700;
      color: #12333b;
    }
  </style>
</head>
<body>
  <div class="canvas">
    <!-- CSS Grid/Flexbox cards + inline <svg> connectors & vector marks -->
  </div>
</body>
</html>
```

### Authoring Rules

- **Strict single-page fit:** Keep every element inside `[0, W] × [0, H]` with comfortable internal padding (at least `4–6 pt` from the page edge) so `fig_check.pl` reports 1 page and zero `[pdf-text-clipped]`.
- **Live vector text only:** Render all labels, equations, numbers, and legends as live HTML or SVG `<text>`. Never convert text to `<path>` outlines and never bake text into raster images.
- **Respect the type floor:** Keep all readable text at or above `min figure type` in `notes/style.md` `## Visual` (STORY default `9pt`, or higher when `degree/requirements.md` mandates; `14pt` for defense slide figures).
- **Zero network dependencies:** Never link remote Google Fonts, CDNs, or external URLs. Headless Chrome must render deterministically offline.

## Native EN + CJK Typography & `@font-face` Injection

`fig_render.pl html` ships a pure-Perl SFNT/OpenType metadata parser (zero Python, zero `fontTools`) that reads `name`, `OS/2`, and `post` binary tables from `.ttf` and `.otf` font files and automatically injects `@font-face` rules right after `<head>` into a temporary sibling file (cleaned up automatically) before invoking Chrome.

Font search order:
1. Directories passed via `--fonts <dir>` (repeatable).
2. Directory configured in `.env` `FIG_FONTS_DIR=<path>` (e.g., `mates/manual/fonts/` or a machine-local font directory).
3. Sibling font files inside a multi-file figure folder `manus/figs/srcs/<owner>_<slug>/` (never `manus/figs/srcs/fonts/`, which fails `lint.sh` filename checks).
4. Installed system fonts matching your CSS `font-family` stack.

For mixed English + Chinese theses, pair Latin and CJK families in the same `font-family` declaration (Latin first, CJK second, e.g. `"Roboto Serif", "Noto Serif SC", "Songti SC", "STSong", serif` for headings and `"Lexend", "Noto Sans SC", "Heiti SC", "STHeiti", "Microsoft YaHei", sans-serif` for labels) so Latin numerals/symbols use the Latin face while Han characters render cleanly in the paired CJK face without glyph-weight jumps.

> **CJK Type 3 font warning in Chrome PDF:** Chrome's Skia PDF backend emits **`Type 3` fonts** for macOS `"PingFang SC"` and `"Hiragino Sans GB"` as well as CFF-outline `.otf` CJK fonts (such as `FandolSong-Regular.otf` or `NotoSansCJK-*.otf`), causing `fig_check.pl` to hard-fail with `ERROR [pdf-font-type3]` and tripping Deposit Gate 1 (`lint.sh --deposit`). For Chinese or bilingual HTML/SVG figures, always supply **TrueType `.ttf`** CJK files (`NotoSansSC-*.ttf` / `NotoSerifSC-*.ttf` via `--fonts` or `.env` `FIG_FONTS_DIR`) or rely on CID TrueType system fallbacks (`Heiti SC`, `STHeiti`, `Songti SC`, `STSong`, `Microsoft YaHei`), and confirm zero Type 3 fonts via `fig_check.pl` / `pdffonts`.

## Provenance, `.map.md`, and `.render.yml`

Every tracked `.html` figure MUST preserve STORY's evidence contract (conventions §2, §5):

1. **In-source anchors:** Add `<!-- src: mates/<path>#<anchor> sha256: <64-hex> -->` comments inside `<head>` or directly above each data-bearing block in `manus/figs/srcs/<owner>_<slug>.html`. `audit_figs.pl` verifies every `sha256:` digest against both `mates/MANIFEST.md` and disk bytes.
2. **Evidence map (`.map.md`):** Maintain `manus/figs/srcs/<owner>_<slug>.map.md` (or inside `manus/figs/srcs/<owner>_<slug>/`) mapping every plotted value, numeric annotation, quoted example, and comparative caption statement to its registered `mates/` anchor (`% src: mates/<path>#<anchor>`). For purely conceptual/architectural figures with zero quantitative claims, state `Evidence scope: conceptual / non-quantitative` clearly in `.map.md` while still citing any quoted notation or workflow source.
3. **Render metadata (`.render.yml`):** Pass `--render-yml` to `fig_render.pl html` so `manus/figs/srcs/<owner>_<slug>.render.yml` records exact `source_sha256`, `output_sha256`, `renderer: chrome-headless`, `rendered: YYYY-MM-DD`, and `target_width_pt`. `audit_figs.pl` checks this binding automatically.

## Optional Illustrative Spot Rasters (`role: illustrative-only`)

When the active harness provides an image-generation tool and a flagship schematic benefits from a clean illustrative spot visual (for example, an apparatus sketch or biological specimen silhouette):

- **Strict role boundary:** Every generated raster is strictly `role: illustrative-only`. It may never encode quantitative data, plot axes, error bars, or experimental screenshots (real visual evidence must come from fingerprinted `mates/`).
- **Prompt hygiene:** Require a plain white background (`#ffffff`), clear silhouette, restrained palette matching `notes/style.md` `### Palette`, and **zero text, zero letters, zero numbers, zero arrows**.
- **Storage & layering:** Save rasters under `manus/figs/srcs/<owner>_<slug>.assets/` (or inside `manus/figs/srcs/<owner>_<slug>/assets/`), embed with relative `<img src="03_arch.assets/spot.png">`, and place all labels, callouts, and connectors as live HTML/SVG vector overlays. Because `fig_render.pl html` creates its temporary injected HTML right beside the source HTML, relative `<img>` paths resolve identically.
- **Record in `.map.md`:** Document each spot asset's filename, prompt summary, and `role: illustrative-only (no evidentiary claim)` in `<owner>_<slug>.map.md`.

## Render, Inspect, and Verify Commands

```bash
# 1. Render vector PDF + 3x PNG preview + .render.yml
perl .agents/skills/story-figs-designer/scripts/fig_render.pl html \
  manus/figs/srcs/03_pipeline.html \
  manus/figs/srcs/03_pipeline.pdf \
  --scale 3 \
  --render-yml manus/figs/srcs/03_pipeline.render.yml

# 2. Run deterministic PDF quality + stray-number check
#    (pass cited mates/ files + figure .tex for data figures; --no-strays for pure schematics)
perl .agents/skills/story-figs-designer/scripts/fig_check.pl \
  manus/figs/srcs/03_pipeline.pdf \
  --width 418.25 --floor 9 \
  --sources mates/project-a/wkdrs/results/summary.md manus/figs/03_pipeline.tex

# 3. Optional fast chapter-scoped on-page preview (does not touch manus/)
perl .agents/skills/story-figs-designer/scripts/fig_render.pl onpage \
  manus/figs/srcs/03_pipeline.pdf \
  wkdrs/figs_studio/03_pipeline/onpage.png \
  --label fig:pipeline \
  --chapter manus/chaps/03_method.tex

# 4. Run full figure inventory, hash, and PDF gate audit
perl .agents/skills/story-figs-designer/scripts/audit_figs.pl
```

Always inspect the 3× PNG (`manus/figs/srcs/<owner>_<slug>.png` — keep previews in `wkdrs/` or remove stray unreferenced `.png` files before committing so tracked `manus/figs/srcs/` stays clean; pass `--no-png` when regenerating tracked outputs after visual review, or render studio drafts inside `wkdrs/figs_studio/<owner>_<slug>/`).

## Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| `Chrome/Chromium not found` | Browser binary not in default PATH or macOS app location | Set `CHROME=/path/to/chrome` in `.env` (or environment). |
| `[pdf-page-count] Pages=2` | Element height or margin spilled past `@page` height | Check `overflow: hidden`, reduce padding/gap, or increase `@page` height slightly. |
| `[pdf-text-clipped]` | SVG `<text>` or HTML label touches page border | Add `4–6 pt` outer canvas padding and expand SVG `viewBox` margin. |
| `[pdf-text-overlap]` | Two text elements intersect in PDF bounding boxes | Widen box/track, shorten label, or increase line/grid gap. |
| `[pdf-font-type3]` on CJK text | Chrome emits `Type 3` for `"PingFang SC"`, `"Hiragino Sans GB"`, or CFF `.otf` CJK fonts | Switch to TrueType `.ttf` CJK files (`NotoSansSC`/`NotoSerifSC` `.ttf`) or CID TrueType system fallbacks (`Heiti SC`, `STHeiti`, `Songti SC`, `STSong`, `Microsoft YaHei`). |
| CJK glyphs show as tofu boxes (`□`) | No CJK font found on system or `--fonts` | Point `.env` `FIG_FONTS_DIR` or `--fonts` to a folder with TrueType `NotoSansSC`/`NotoSerifSC` `.ttf` files (or use CID TrueType system fallbacks `Heiti SC`/`Songti SC`/`Microsoft YaHei`). |
| Unreferenced `.png` beside `.pdf` | `fig_render.pl html` generated a 3× preview PNG in `manus/figs/srcs/` | Preview drafts in `wkdrs/figs_studio/`, or pass `--no-png` when rendering directly to `manus/figs/srcs/`. |
