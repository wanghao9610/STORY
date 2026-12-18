# Exact-Point Matplotlib Plot Kit (Zero-Tracked-`.py` Cookbook)

STORY ships **zero tracked `.py` files** in its workflow toolchain. This reference is a self-contained copy-in cookbook for user-owned data-plotting scripts placed in a thesis under `manus/figs/srcs/<owner>_<slug>.py` (executed with the author's local `python3`).

Load this file on demand when authoring or revising a quantitative data plot in Python/Matplotlib.

> **CRITICAL CJK PITFALL (`pdf.fonttype: 42` + `.otf`):**
> Matplotlib with `"pdf.fonttype": 42` embeds TrueType fonts cleanly, but **prints CFF-outline `.otf` CJK fonts (such as `NotoSansCJK-*.otf` or `SourceHanSans*.otf`) as blank glyphs in PDF output!**
> For Chinese or bilingual thesis plots (`% dissertation_language: zh` or mixed EN+CJK labels), do one of two things:
> 1. Load a **TrueType `.ttf`** CJK font file (e.g., `NotoSansSC-Regular.ttf`, `NotoSerifSC-Regular.ttf`, or system `.ttf` faces from `FIG_FONTS_DIR`), **never** a CFF `.otf` CJK face; OR
> 2. Route mixed EN+CJK charts and annotated diagrams through `references/html-svg-pipeline.md` using **TrueType `.ttf`** CJK faces (`NotoSansSC`/`NotoSerifSC` `.ttf`) or CID TrueType system fallbacks (`Heiti SC`, `STHeiti`, `Songti SC`, `STSong`, `Microsoft YaHei`) — avoid CFF `.otf` CJK faces and macOS `PingFang SC` / `Hiragino Sans GB`, which Chrome's PDF backend turns into `Type 3` fonts (failing `fig_check.pl` `[pdf-font-type3]` and Deposit Gate 1).
> Always inspect the rendered 3× PNG and run `fig_check.pl` / `pdffonts` after rendering!

## Core Principle: Exact TeX-Point Layout

1. Measure the exact thesis text width once via:
   ```bash
   perl .agents/skills/story-figs-designer/scripts/fig_render.pl measure
   ```
2. Set `figsize=(W / 72.0, H / 72.0)` so `1 pt` in Matplotlib equals `1 pt` in the compiled thesis when included with `\includegraphics[width=\linewidth]{figs/srcs/<owner>_<slug>}` (for full width) or a fixed fraction (for half-width side-by-side plots).
3. **Never enable `tight_layout()` or `bbox_inches="tight"`:** both resize the sheet unpredictably and break 1:1 typography.
4. **Always embed real vector fonts:** set `"pdf.fonttype": 42`, `"ps.fonttype": 42`, and `"svg.fonttype": "none"` so the PDF never falls back to Type 3 bitmap fonts (which fail `fig_check.pl` and Deposit Gate 1).
5. **Respect STORY's minimum type floor:** default `9.0 pt` (matching `notes/style.md` `## Visual` and overridden upward by `degree/requirements.md`, e.g., `10.5 pt` 五号 / `9.0 pt` 小五号).

## Self-Contained Copy-In Boilerplate

Copy and trim the helpers below into `manus/figs/srcs/<owner>_<slug>.py`. Every data series MUST read directly from registered `mates/` files with an adjacent `# src:` anchor comment.

```python
#!/usr/bin/env python3
"""Thesis figure: <short description>."""
# src: mates/project-a/wkdrs/results/metrics.csv#run_id sha256: <64-hex>

import datetime
import hashlib
import os
import pathlib
import numpy as np
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib import font_manager
from matplotlib.colors import to_hex, to_rgb
from matplotlib.lines import Line2D
from matplotlib.textpath import TextPath

# --- 1. Slot geometry & palette lock (match notes/style.md ## Visual) ---
W_PT = 418.25               # Measured via fig_render.pl measure (TeX \textwidth)
H_PT = 195.0                # Proposed compact height in pt
MIN_PT = 9.0                # STORY default 9.0 pt (or degree/requirements.md floor)

INK    = "#16181a"          # Primary text & axes
GREY   = "#5a5a5a"          # Intervals & muted context
LEADER = "#3c3c3c"          # Direct callout leaders (survives print at 0.6 pt)
RULE   = "#9a9a9a"          # Dashed reference lines
OURS   = "#1f5561"          # Primary deep series (from notes/style.md ### Palette)
BASE_A = "#c85a32"          # Contrasting secondary series

FS = {"head": MIN_PT + 1.0, "title": MIN_PT + 0.5, "label": MIN_PT + 0.5, "tick": MIN_PT, "note": MIN_PT}
LW = {"spine": 0.8, "tick": 0.8, "line": 1.4, "thin": 0.7, "rule": 0.6, "leader": 0.6, "edge": 0.5, "ring": 0.8}
MARK, NAMED, TICK, OFFSET = 4.6, 5.6, 3.0, 5.0
TINT, SHADE = 0.55, 0.35

KINDS = {
    "ours": ("o", OURS, "Proposed"),
    "base": ("s", BASE_A, "Baseline A"),
}

# --- 2. Font setup (TrueType .ttf only for CJK! Never CFF .otf for CJK) ---
def setup_fonts(ttf_paths=(), fallback_family="Lexend"):
    """Register local .ttf font files (e.g., from FIG_FONTS_DIR) and set rcParams."""
    family = fallback_family
    for idx, p in enumerate(ttf_paths):
        fp = pathlib.Path(p).expanduser().resolve()
        if fp.is_file():
            font_manager.fontManager.addfont(str(fp))
            if idx == 0:
                family = font_manager.FontProperties(fname=str(fp)).get_name()
    plt.rcParams.update({
        "font.family": family, "font.size": FS["tick"], "text.color": INK,
        "axes.edgecolor": INK, "axes.labelcolor": INK, "axes.linewidth": LW["spine"],
        "axes.spines.top": False, "axes.spines.right": False,
        "axes.labelsize": FS["label"], "axes.titlesize": FS["title"],
        "axes.unicode_minus": True,
        "xtick.color": INK, "ytick.color": INK, "xtick.direction": "out", "ytick.direction": "out",
        "xtick.major.size": TICK, "ytick.major.size": TICK,
        "xtick.major.width": LW["tick"], "ytick.major.width": LW["tick"],
        "xtick.major.pad": 2.2, "ytick.major.pad": 2.2,
        "xtick.labelsize": FS["tick"], "ytick.labelsize": FS["tick"],
        "lines.linewidth": LW["line"], "lines.solid_capstyle": "round", "lines.markersize": MARK,
        "legend.frameon": False, "legend.fontsize": FS["note"],
        "mathtext.default": "regular",
        "pdf.fonttype": 42, "ps.fonttype": 42, "svg.fonttype": "none",  # Zero Type 3 fonts
        "figure.dpi": 72, "savefig.dpi": 300,
        "figure.facecolor": "white", "savefig.facecolor": "white",
    })
    return family

# --- 3. Exact-pt top-left Canvas & TextPath outline measurement ---
def text_width(s, size=FS["note"], weight="normal", family=None):
    """True printed width in pt from glyph outlines (avoids screen-renderer overflow)."""
    fam = family or plt.rcParams["font.family"]
    if isinstance(fam, list):
        fam = fam[0]
    prop = font_manager.FontProperties(family=fam, weight=weight)
    return float(TextPath((0, 0), s, size=size, prop=prop).get_extents().x1)

class Canvas:
    """W x H pt figure; x runs right and y runs down from top-left."""
    def __init__(self, width=W_PT, height=H_PT):
        self.W, self.H = float(width), float(height)
        self.fig = plt.figure(figsize=(self.W / 72.0, self.H / 72.0))

    def axes(self, x, y, w, h, offset=OFFSET):
        ax = self.fig.add_axes([x / self.W, 1.0 - (y + h) / self.H, w / self.W, h / self.H])
        for side in ("left", "bottom"):
            ax.spines[side].set_position(("outward", offset))
        return ax

    def text(self, x, y, s, size=FS["note"], weight="normal", ha="left", va="baseline", color=INK, **kw):
        return self.fig.text(x / self.W, 1.0 - y / self.H, s, fontsize=size,
                             fontweight=weight, ha=ha, va=va, color=color, **kw)

    def rule(self, x0, x1, y, lw=LW["rule"], color=RULE):
        self.fig.add_artist(Line2D([x0 / self.W, x1 / self.W], [1.0 - y / self.H] * 2,
                                   lw=lw, color=color, solid_capstyle="butt"))

    def panel_title(self, x, y, letter, title):
        self.text(x, y, f"({letter})", FS["title"], "bold")
        self.text(x + text_width(f"({letter})", FS["title"], "bold") + 3.5, y, title, FS["title"])

    def key(self, x, y, kinds=None, align="right", gap=14.0):
        items = [(k, self.text(0, y, KINDS[k][2], FS["note"]), text_width(KINDS[k][2], FS["note"]))
                 for k in (kinds or list(KINDS))]
        lead = MARK + 3.2
        total = sum(lead + w for _, _, w in items) + gap * max(0, len(items) - 1)
        cx = x - total if align == "right" else x
        for k, t, w in items:
            marker, color, _ = KINDS[k]
            ms = MARK if marker == "o" else MARK * 0.886
            self.fig.add_artist(Line2D([(cx + MARK / 2) / self.W], [1.0 - (y - 2.6) / self.H],
                                       marker=marker, ls="", ms=ms, mfc=tint(color), mec=color,
                                       mew=LW["edge"], transform=self.fig.transFigure))
            t.set_x((cx + lead) / self.W)
            cx += lead + w + gap

    def save(self, pdf_path):
        pdf = pathlib.Path(pdf_path)
        pdf.parent.mkdir(parents=True, exist_ok=True)
        self.fig.savefig(pdf)
        plt.close(self.fig)
        return pdf

# --- 4. Color depth & OKLab perceptual ramp ---
def tint(color, t=TINT):
    r, g, b = to_rgb(color)
    return to_hex((r + (1 - r) * t, g + (1 - g) * t, b + (1 - b) * t))

def shade(color, t=SHADE):
    return to_hex(tuple(v * (1 - t) for v in to_rgb(color)))

_M1 = np.array([[0.4122214708, 0.5363325363, 0.0514459929],
                [0.2119034982, 0.6806995451, 0.1073969566],
                [0.0883024619, 0.2817188376, 0.6299787005]])
_M2 = np.array([[0.2104542553, 0.7936177850, -0.0040720468],
                [1.9779984951, -2.4285922050, 0.4505937099],
                [0.0259040371, 0.7827717662, -0.8086757660]])

def to_oklab(h):
    c = np.array(to_rgb(h))
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return _M2 @ np.cbrt(_M1 @ lin)

def from_oklab(o):
    lin = np.clip(np.linalg.inv(_M1) @ ((np.linalg.inv(_M2) @ o) ** 3), 0.0, 1.0)
    return to_hex(np.where(lin <= 0.0031308, 12.92 * lin, 1.055 * lin ** (1 / 2.4) - 0.055))

def ramp(n, anchors=("#edf4f6", "#9dc3cc", "#4f8c9b", "#1f5561", "#12333b")):
    oks = [to_oklab(a) for a in anchors]
    segs = len(oks) - 1
    out = []
    for u in np.linspace(0.0, 1.0, n):
        k = min(int(u * segs), segs - 1)
        t = u * segs - k
        out.append(from_oklab(oks[k] * (1 - t) + oks[k + 1] * t))
    return out

# --- 5. Axis framing, marks, and direct labeling ---
def frame(ax, xticks, yticks, xfmt="%g", yfmt="%g"):
    """Ticks with clean outward spines ending exactly at the first and last tick."""
    ax.set_xticks(xticks)
    ax.set_yticks(yticks)
    ax.set_xticklabels([(xfmt % v).replace("-", "\u2212") for v in xticks])
    ax.set_yticklabels([(yfmt % v).replace("-", "\u2212") for v in yticks])
    ax.spines["bottom"].set_bounds(min(xticks), max(xticks))
    ax.spines["left"].set_bounds(min(yticks), max(yticks))

def xlabel(ax, s, xticks):
    """Center x-label on the bounded axis spine rather than the full axes box."""
    lo, hi = ax.get_xlim()
    return ax.set_xlabel(s, labelpad=3.0, x=((min(xticks) + max(xticks)) / 2 - lo) / (hi - lo))

def axis_label(name, better=None, sub=None):
    arrow = {"low": " \u2190", "high": " \u2192", None: ""}[better]
    return name + arrow + (f"\n{sub}" if sub else "")

def points(ax, x, y, kind, named=False):
    """Background marks tinted; named foreground marks larger, darker, white-ringed."""
    marker, color, _ = KINDS[kind]
    d = NAMED if named else MARK
    side = d if marker == "o" else d * 0.886
    return ax.scatter(x, y, s=side ** 2, marker=marker,
                      facecolors=shade(color) if named else tint(color),
                      edgecolors="white" if named else color,
                      linewidths=LW["ring"] if named else LW["edge"],
                      zorder=5 if named else 4 - list(KINDS).index(kind) * 0.1, clip_on=False)

def beside(ax, xy, s, side="right", dy=0.0):
    """Direct label beside its mark (prefer over leaders whenever free space exists)."""
    gap = NAMED / 2 + 2.8
    dx, ha = (gap, "left") if side == "right" else (-gap, "right")
    return ax.annotate(s, xy, xytext=(dx, dy), textcoords="offset points",
                       ha=ha, va="center", fontsize=FS["note"], linespacing=1.12, zorder=6)

def callout(ax, xy, s, to="up", length=12.0, ha=None, shift=0.0):
    """Straight dark leader when a point sits inside a dense cluster."""
    ux, uy = {"up": (0, 1), "down": (0, -1), "left": (-1, 0), "right": (1, 0)}[to]
    ax.annotate("", xy, xytext=(ux * length, uy * length), textcoords="offset points", zorder=6,
                arrowprops=dict(arrowstyle="-", lw=LW["leader"], color=LEADER,
                                shrinkA=0.0, shrinkB=NAMED / 2 + 1.4))
    far = length + 1.6
    if uy:
        return ax.annotate(s, xy, xytext=(shift, uy * far), textcoords="offset points",
                           ha=ha or "center", va="bottom" if uy > 0 else "top",
                           fontsize=FS["note"], linespacing=1.12, zorder=6)
    return ax.annotate(s, xy, xytext=(ux * far, shift), textcoords="offset points",
                       ha="left" if ux > 0 else "right", va="center",
                       fontsize=FS["note"], linespacing=1.12, zorder=6)

def reference(ax, y, x0, x1):
    return ax.plot([x0, x1], [y, y], color=RULE, lw=LW["thin"], dashes=(3, 2),
                   zorder=1, solid_capstyle="butt")

def stat(ax, s, x=1.0):
    return ax.text(x, 1.0, s, transform=ax.transAxes, ha="right", va="top", fontsize=FS["note"])

# --- 6. Emit .render.yml hash binding beside the PDF ---
def write_render_yml(script_path, pdf_path, width_pt=W_PT):
    def sha256(p):
        return hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
    yml = pathlib.Path(pdf_path).with_suffix(".render.yml")
    yml.write_text(
        f"source: {pathlib.Path(script_path).name}\n"
        f"source_sha256: {sha256(script_path)}\n"
        f"output: {pathlib.Path(pdf_path).name}\n"
        f"output_sha256: {sha256(pdf_path)}\n"
        f"renderer: matplotlib\n"
        f"rendered: {datetime.date.today().isoformat()}\n"
        f"target_width_pt: {width_pt:g}\n",
        encoding="utf-8",
    )
```

## Known Matplotlib Pitfalls

- **CJK `.otf` blank-glyph & Type 3 bugs:** Repeated for emphasis — with `pdf.fonttype: 42`, CFF `.otf` CJK fonts print invisible in Matplotlib PDFs, and Chrome's PDF backend emits `Type 3` fonts for CFF `.otf` CJK faces and macOS `PingFang SC`/`Hiragino Sans GB`. Always use TrueType `.ttf` CJK files (or CID TrueType system fallbacks `Heiti SC`/`Songti SC`/`Microsoft YaHei` in `references/html-svg-pipeline.md`).
- **Screen-renderer text measurement:** Measuring text via Tk/Agg renderer underestimates printed PDF width and causes clipping. Always use `TextPath` (`text_width()`).
- **`shade()` hue shift:** Darkening warm orange pushes it toward brown and blue toward navy; marks that must read clearly as their legend category should keep the full hue (or a modest shade step).
- **`tight_layout()` distortion:** Leave it off; place axes and labels directly in points on `Canvas`.
- **Hatch fills:** Dense diagonal hatching can intersect inline labels in PDF geometry; avoid hatching behind text.
- **Rotated x-axis names:** Vertical or slanted category names are hard to read — transpose to horizontal bars/dots instead.

## Provenance & Verification Checklist

1. Place `# src: mates/<path>#<anchor> sha256: <64-hex>` comments beside every data load inside `manus/figs/srcs/<owner>_<slug>.py`.
2. Maintain `manus/figs/srcs/<owner>_<slug>.map.md` mapping every plotted series, numeric callout, and comparative caption claim to `mates/`.
3. Run the script (`python3 manus/figs/srcs/<owner>_<slug>.py`) to emit both `.pdf` and `.render.yml`, render a 3× inspection PNG into `wkdrs/figs_studio/<owner>_<slug>/`, and verify:
   ```bash
   pdftoppm -png -r 216 -f 1 -l 1 -singlefile \
     manus/figs/srcs/04_ablation.pdf wkdrs/figs_studio/04_ablation/preview
   perl .agents/skills/story-figs-designer/scripts/fig_check.pl \
     manus/figs/srcs/04_ablation.pdf --width 418.25 --floor 9 \
     --sources mates/project-a/wkdrs/results/metrics.csv manus/figs/04_ablation.tex
   perl .agents/skills/story-figs-designer/scripts/audit_figs.pl
   ```
