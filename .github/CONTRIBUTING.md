# Maintaining STORY harnesses and tooling

`.agents/skills/` is the neutral authored source for all sixteen bachelor's/master's/doctoral thesis skills. The six private skill roots (`.claude`, `.cursor`, `.dsh`, `.kimi-code`, `.pi`, `.qwen`) are generated entry trees; do not edit a linked or generated file there. Antigravity and Devin have no generated skill tree — both load `.agents/skills/` natively — and keep their `/story` and `/story-auto` wrapper skills outside it under `.agy/skills/` (registered by `.agents/skills.json`) and `.devin/skills/`.

Codex metadata is the one exception to this storage direction: `.codex/skills/<name>/agents/openai.yaml` owns each manifest, and `.agents/skills/<name>/agents/openai.yaml` links to it because Codex discovers the neutral root. `allow_implicit_invocation: false` marks the six explicit-only skills (`†`), and their private `SKILL.md` files are generated with `disable-model-invocation: true`. The neutral `.agents/skills/<name>/SKILL.md` cannot carry that key, since Codex validates that root. Pi excludes `.agents/skills/**` in `.pi/settings.json`, Cursor pins `.cursor/skills/` and guards the six `†` skills via `.cursor/rules/skill-roots.mdc`, Devin shadows each `†` skill with a generated `triggers: [user]` wrapper under `.devin/skills/<name>/SKILL.md` (with `.devin/rules/skill-roots.md` and cross-tool imports disabled in `.devin/config.json`), and Antigravity sets `disable-model-invocation: true` on `.agy/skills/{story,story-auto}/SKILL.md` while `AGENTS.md` §7 explicitly lists all six `†` skills. `check_consistency.sh` verifies every explicit-only guard across `.codex/skills/`, the six named trees, `.cursor/rules/skill-roots.mdc`, `.devin/rules/skill-roots.md`, `.devin/skills/`, `AGENTS.md`, `writing-workflow-conventions.md`, `writing-workflow-skills{,.zh-CN}.md`, and `.agents/commands/{story,story-auto}.md`.

## Unified porting engine (`port.sh` + `port.pl` + `port.conf`)

Porting across all harnesses is driven by the shared zero-CPAN core Perl 5 engine `.github/scripts/port/port.pl`, invoked via `.github/scripts/port.sh` and configured declaratively by `.github/scripts/port/port.conf` plus six minimal per-tree rules files (`.github/scripts/port/{claude,cursor,dsh,kimi-code,pi,qwen}.rules`, zero `.overrides`):

- **`argument-hint` and Claude-only frontmatter:** Both live in `.github/scripts/port/port.conf` (`[argument-hint]` and `[claude-frontmatter]`) and stay out of `.agents/skills/` so Codex's validator stays green. Only `.claude` and `.qwen` receive `argument-hint` in `SKILL.md`; Pi receives it in generated `.pi/prompts/<skill>.md`; Devin carries it on its `/story` and `/story-auto` wrappers. Only `.claude` receives `[claude-frontmatter]` (`allowed-tools:` on all 16 skills, plus `model: sonnet`, `effort: medium`, `context: fork`, `background: false` on read-only `story-flow-status`). `port.sh --print-claude-frontmatter [SKILL]` prints that table cleanly for `check_consistency.sh`.
- **Derived targets and pruning:** `port.sh --write` renders all six private skill trees (symlinking byte-identical `SKILL.md`, `scripts/`, and `references/` files back to `.agents/skills/`), generates `.pi/prompts/<skill>.md`, `.devin/skills/<†-skill>/SKILL.md`, and `.cursor/rules/agent-instructions.mdc` (mirroring `AGENTS.md` under four lines of rule frontmatter), and prunes stale skills, scripts, references, prompts, and wrappers no longer in `.agents/skills/`. `port.sh --check` verifies content and symlink shape byte for byte.

After editing any neutral skill, `references/*.md`, `AGENTS.md`, `port.conf`, or a Codex policy, run:

```bash
bash .github/scripts/port.sh --write
bash .github/scripts/check_all.sh
```

## Conventions, references, and zero-Python policy

- **Single-file conventions with verified Section loading map:** `docs/mds/story-workflow/writing-workflow-conventions.md` keeps all eleven numbered sections (`§1–§11`), with a top-level `### Section loading map` naming exact line ranges and each skill's required section subset. Only `§11` (harness adapters) may name a harness, hook event, or harness config path; `§1–§10` stay harness-neutral. `check_consistency.sh` verifies all eleven headings, pinned subsections, exact `L<start>–<end>` line ranges in the loading map, the pre-§11 harness boundary, and every skill manifest's two-line `**Shared conventions.**` pointer across all seven trees. Renumbering a section requires re-auditing every `§n` citation first.
- **English-only kebab-case `references/`:** Optional on-demand skill references live under `.agents/skills/<skill>/references/*.md`, strictly in English with lowercase kebab-case filenames (zero `*_zh.md` files). `port.sh` symlinks them into all six named harness trees, and `check_consistency.sh` enforces kebab-case naming and zero `*_zh.md` references.
- **Zero Python anywhere in STORY:** STORY ships **zero `.py` files** (outside user-created figure plotting scripts in a thesis's `manus/figs/srcs/`). All runtime scripts, hooks, porting, auditors, and tests use **Bash 3.2 + POSIX awk + core Perl 5** (standard library only, zero CPAN, zero `jq`, zero Python), plus Node.js 24 strictly for testing TypeScript/JS Pi extensions and the DSH router. `check_all.sh` enforces this by shadowing `jq`, `python`, and `python3` with failing PATH stubs for every Shell/Perl suite.

## Shared 8-script `.agents/scripts/` core and 7 zero-Python Perl 5 helpers

- **Canonical 8-script core (`.agents/scripts/`):** All nine harnesses ship thin hook adapters (`story_commit_guard.sh`, `story_memory.sh`, `story_model_id.sh`, plus `story_involve_gate.sh` in five harnesses, `story_bash_gate.sh` in Claude Code and Devin, and `story_involve_record.sh` in Devin) that source the eight shared Bash 3.2 / POSIX awk core files:
  - `json.awk`, `json.sh`, `shell_heredoc.sh`, `commit_guard.sh`, `bash_gate.sh`, `involve.sh`, `memory.sh`, `model_id.sh`
  - Plus STORY's two cross-skill mechanical helpers: `rekey.sh` (conflict-free chapter/appendix/asset rekeying) and `refs.sh` (`--scan`, `--sync-index`, boundary-safe `--rename`).
  - Obsolete `*_core.sh`, `*_common.sh`, and `*_index.sh` scripts are rejected by `check_consistency.sh` and cleaned downstream via `execs/update.sh --prune-retired`.
- **Pi extensions and agents:** `.pi/extensions/` ships `story-hooks/index.ts`, `story-permission-gate.ts`, `story-questionnaire.ts`, `story-plan-mode/`, and `story-subagent/`, paired with three named agents under `.pi/agents/` (`story-auditor.md`, `story-collector.md`, `story-implementer.md`).
- **Seven shared zero-Python core Perl 5 skill helpers:**
  - `.agents/skills/story-clms-auditor/scripts/audit_inputs.pl` (`snapshot` / `check [--has-current-all]`, `inputs_sha256` binding `wkdrs/reports/CLAIMS_*.md`);
  - `.agents/skills/story-cite-auditor/scripts/cite_check.pl` (`scan` / `snapshot` / `check [--has-current-all]`, natbib + biblatex citation/hygiene/note audit and `inputs_sha256` binding `wkdrs/reports/CITES_*.md`);
  - `.agents/skills/story-copy-editor/scripts/check_conservation.pl` (exact conservation of numbers, math, keys, `% src:`, `\todo{}`, and float bodies);
  - `.agents/skills/story-copy-editor/scripts/style_metrics.pl` (EN/ZH prose dial measurement and `Never`/notation-canon checks, ignoring `## Visual`);
  - `.agents/skills/story-figs-designer/scripts/audit_figs.pl` (outline, `manus/figs/`, `figs/srcs/` including `.html`, `.map.md`/`.render.yml`, `MANIFEST.md` SHA-256, `<owner>_` key audit, and batch `fig_check.pl` PDF gate);
  - `.agents/skills/story-figs-designer/scripts/fig_render.pl` (`html` headless Chrome vector PDF + pure-Perl `@font-face` injector, `table` tight preview, fast chapter-scoped `onpage`, `grid`/`pages` contact sheets, and TeX `measure`);
  - `.agents/skills/story-figs-designer/scripts/fig_check.pl` (graded Poppler PDF check for page count, slot width, embedded fonts, Type 3 fonts, type floor, edge clipping, text-on-text overlap, and `strays` unbacked numbers).
  - All seven follow exit codes `0` (clean/current), `2` (findings/stale/hard-blocker), `1` (error/unknown) and are symlinked into all six named harness trees by `port.sh`. Zero bundled `.ttf`/`.otf`/`.png` binaries ship in STORY; custom fonts load via `.env` `FIG_FONTS_DIR`, `--fonts`, or per-figure folders.
- **Four-script runtime ceiling (`execs/scpts/`):** `execs/scpts/` stays strictly at four scripts (`inputs.sh`, `lint.sh`, `fmt.sh`, `import.sh`), with `inputs.sh` providing the shared shell foundation for `run.sh`, `lint.sh`, `import.sh`, `fmt.sh`, `scan.sh`, `rekey.sh`, and `refs.sh`.

## Test suites, `check_all.sh`, `pre-push`, and CI

All automated test suites live under `.github/scripts/tests/` (never flat under `.github/scripts/`):

- **Local parallel entrypoint:** `bash .github/scripts/check_all.sh` (add `--fast` to skip slower suites) runs `port.sh --check`, `check_consistency.sh`, all Node tests (`node --test .github/scripts/tests/*.test.mjs`: `json`, `dsh-router`, `plan-mode`, `story-hooks`, `subagent`), and all offline Shell/Perl suites (`test_port_helpers.sh`, `test_hooks.sh`, `test_harness_hooks.sh`, `test_inputs.sh`, `test_import.sh`, `test_degree_levels.sh`, `test_rekey_refs.sh`, `test_update.sh`, `test_skill_helpers.sh`) in parallel under a fake `jq`/`python`/`python3` PATH trap, printing a per-suite timing table.
- **TeX Live build & format suites:** `bash .github/scripts/tests/test_build.sh` and `bash .github/scripts/tests/test_fmt.sh` run real `pdflatex`/`xelatex`/`latexindent` compilation and formatting regressions.
- **GitHub Actions CI (`.github/workflows/consistency.yml`):** Sets `permissions: contents: read` and `concurrency` cancel-in-progress; runs the static/offline consistency matrix on `[ubuntu-latest, macos-latest]` with Node 24, and runs the TeX build/format job inside `container: texlive/texlive:latest`.
- **Tracked pre-push hook:** Enable once per clone so local pushes run `check_all.sh` automatically:

```bash
git config core.hooksPath .github/hooks
```

A failing check declines the push; `git push --no-verify` or `STORY_SKIP_CHECKS=1` skips it once. Add a regression fixture with every gate, auditor, script, or template change and confirm it fails before the fix.

Behavior also needs a task-level check after any change to authorization, routing, `story-auto`, or confirmation points: run independent fresh-session scenarios covering a local edit, a read-only status/audit request (never starting a writing successor), already-authorized work, an `AGENTS.md` §1 ask-first choice at `INVOLVE=low`, a protected-record write, and a `story-auto` `†` skill subagent dispatch (preserving confirmation points) or stop at a pre-existing dirty shared ledger.

## `AGENTS.md`, `update.sh`, en/zh pairs, landing pages, and template memory

- **`AGENTS.md` vs `CONTRIBUTING.md`:** `AGENTS.md` ships to every thesis and `.github/` does not, so maintainer-only rules belong here. Change shared workflow rules in `writing-workflow-conventions.md` and keep `AGENTS.md` concise; `port.sh --write` mirrors `AGENTS.md` into `.cursor/rules/agent-instructions.mdc`.
- **`execs/update.sh` contract:** Syncs shared instructions, skills, `.agents/scripts/`, `/story` and `/story-auto`, selected harness trees/hooks, workflow conventions, and `execs/`. Supports `--diff` / `--dry-run`, `--ref`, `--harnesses`, `--skill`, `--force`, `--adopt`, and `--prune-retired`. Hook configs, project configs, and the four writing root configs (`latexmkrc`, `.latexindent.yaml`, `.editorconfig`, `.vscode/settings.json`, grouped in `HARNESS_FILES`) are installed when missing on both ordinary updates and `--adopt`, kept on ordinary updates (with JSON AST drift notices), and overwritten only with `--force`. Only `.gitignore`, `.env.example`, `degree/`, and `manus/` arrive solely via `--adopt` when absent. Document any non-synced or kept template/config updates in `CHANGELOG.md`.
- **En/zh pairs and landing pages:** Instructions, conventions, `references/*.md`, `CHANGELOG.md`, and this guide are English-only. Exactly four Markdown pairs ship with a Simplified Chinese twin: `README{,.zh-CN}.md`, `docs/mds/story-workflow/writing-workflow-skills{,.zh-CN}.md`, `degree/committee{,.zh-CN}.md`, and `degree/requirements{,.zh-CN}.md` (keep both halves in sync; `check_consistency.sh` rejects any other `*.zh-CN.md` or `*_zh.md`). Both landing pages (`docs/htmls/story.html` and `docs/htmls/story_zh.html`, linked from `docs/index{,_zh}.html`) share `docs/srcs/story.css` and `docs/srcs/story.js` with `<noscript>` reveal fallbacks.
- **Template memory cleanliness:** Upstream STORY memories live only under the git-ignored `.story/memory/local/`; `check_consistency.sh` ensures `.story/memory/` ships strictly `.gitkeep` in any STORY template repository.
