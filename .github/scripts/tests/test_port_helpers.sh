#!/usr/bin/env bash
# Offline regressions for port.sh / port.pl: helper links, two-stage Markdown
# porting (including STORY's 6 .rules files), frontmatter sync/preservation,
# symlink promotion/demotion, --regen, all 5 target classes, --print-claude-frontmatter,
# and prune_stale().
set -euo pipefail
ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
trees=(claude cursor dsh kimi-code pi qwen)
mkdir -p "$fixture/.github/scripts/port" "$fixture/.agents/skills/example/scripts"
for tree in "${trees[@]}"; do printf 'sentinel\tchanged\n' > "$fixture/.github/scripts/port/$tree.rules"; done
printf '#!/bin/bash\nprintf sentinel\n' > "$fixture/.agents/skills/example/scripts/check.sh"
chmod +x "$fixture/.agents/skills/example/scripts/check.sh"
port() { PORT_ROOT="$fixture" perl "$ROOT_DIR/.github/scripts/port/port.pl" "$@" > "$fixture/result"; }

# 1. Shell helpers are generated as exact relative links and repaired when drifted.
if port check "${trees[@]}"; then echo 'missing helper passed check' >&2; exit 1; fi
port write "${trees[@]}"
for tree in "${trees[@]}"; do
    target="$fixture/.$tree/skills/example/scripts/check.sh"
    [[ -L $target && -x $target ]]
    cmp -s "$target" "$fixture/.agents/skills/example/scripts/check.sh"
done
port check "${trees[@]}"
target="$fixture/.claude/skills/example/scripts/check.sh"
rm "$target"
printf 'wrong\n' > "$target"
if port check "${trees[@]}"; then echo 'drifted helper passed check' >&2; exit 1; fi
port write "${trees[@]}"
port check "${trees[@]}"

# 2. --tree argument validation in port.sh.
rc=0
missing_tree_err="$(bash "$ROOT_DIR/.github/scripts/port.sh" --tree 2>&1)" || rc=$?
[[ $rc -eq 2 && $missing_tree_err == *'--tree requires a tree name'* ]] || {
    echo "unexpected --tree error (rc=$rc): $missing_tree_err" >&2
    exit 1
}

# 3. Two-stage Markdown porting using STORY's real 6 .rules files, frontmatter
#    sync/preservation, symlink promotion/demotion, and --regen.
mdfix="$fixture/md"
mkdir -p "$mdfix/.github/scripts/port" \
    "$mdfix/.agents/skills/story-demo/references" \
    "$mdfix/docs/mds/story-workflow"

cp "$ROOT_DIR"/.github/scripts/port/*.rules "$mdfix/.github/scripts/port/"
cat > "$mdfix/.github/scripts/port/port.conf" <<'EOF'
prefix = story
conventions = docs/mds/story-workflow/writing-workflow-conventions.md
conventions_roster_section = 9
EOF

cat > "$mdfix/docs/mds/story-workflow/writing-workflow-conventions.md" <<'EOF'
# Conventions

## 9. Skill roster

| Skill | Owns |
| --- | --- |
| `story-demo` † | demo slash-only skill |
EOF

cat > "$mdfix/.agents/skills/story-demo/SKILL.md" <<'EOF'
---
name: story-demo
description: >-
  Neutral description line one,
  line two.
---

# Demo

Ask via your question tool, run in one shell call (shell), dispatch writing sub-agents, or run headless / scripted.
EOF

cat > "$mdfix/.agents/skills/story-demo/references/shared.md" <<'EOF'
# Shared Reference

Plain neutral guidance identical in every tree.
EOF

# Seed harness SKILL.md files with harness-owned keys and stale frontmatter.
for tree in "${trees[@]}"; do
    mkdir -p "$mdfix/.$tree/skills/story-demo/references"
    cp "$mdfix/.agents/skills/story-demo/references/shared.md" "$mdfix/.$tree/skills/story-demo/references/shared.md"
done
cat > "$mdfix/.claude/skills/story-demo/SKILL.md" <<'EOF'
---
name: story-demo
model: sonnet
effort: medium
context: fork
argument-hint: "[ARG]"
allowed-tools:
  - Bash(echo:*)
description: stale description
---

# Demo

stale body
EOF
for tree in cursor dsh kimi-code pi qwen; do
    cat > "$mdfix/.$tree/skills/story-demo/SKILL.md" <<'EOF'
---
name: story-demo
description: stale description
---

# Demo

stale body
EOF
done

port_md() { PORT_ROOT="$mdfix" perl "$ROOT_DIR/.github/scripts/port/port.pl" "$@" > "$mdfix/result"; }

# Check must fail before write (stale body, stale frontmatter, unlinked identical ref).
if port_md check "${trees[@]}"; then echo 'stale markdown fixture passed check' >&2; exit 1; fi

# Write ports two-stage bodies, syncs description + disable-model-invocation, promotes identical ref to symlink.
port_md write "${trees[@]}"
port_md check "${trees[@]}"

# Verify two-stage body adaptation via STORY's real .rules files.
grep -Fq 'Ask via AskUserQuestion, run in one Bash call (Bash), dispatch `Agent` subagents (`subagent_type: general-purpose`), or run headless / scripted.' "$mdfix/.claude/skills/story-demo/SKILL.md"
grep -Fq 'Ask via AskQuestion, run in one Shell call (Shell), dispatch `Task` subagents with no `subagent_type` set (Cursor publishes no built-in type that writes files), or run headless / scripted.' "$mdfix/.cursor/skills/story-demo/SKILL.md"
grep -Fq 'Ask via ask_user_question, run in one bash call (bash), dispatch `subagent` calls, or run non-interactive `dsh --profile headless`, no human to answer.' "$mdfix/.dsh/skills/story-demo/SKILL.md"
grep -Fq 'Ask via AskUserQuestion, run in one Bash call (Bash), dispatch `Agent` subagents (`subagent_type: coder`), or run non-interactive `kimi -p`, no human to answer.' "$mdfix/.kimi-code/skills/story-demo/SKILL.md"
grep -Fq 'Ask via `story_questionnaire`, run in one `bash` call (`bash`), dispatch `story_subagent` dispatches (`agent: "story-implementer"`), or run headless / scripted.' "$mdfix/.pi/skills/story-demo/SKILL.md"
grep -Fq 'Ask via `ask_user_question`, run in one `run_shell_command` call (`run_shell_command`), dispatch `agent` subagents (`subagent_type: general-purpose`), or run headless / scripted.' "$mdfix/.qwen/skills/story-demo/SKILL.md"

# Verify harness-owned keys in .claude stayed intact while description & disable-model-invocation synced.
for want in 'model: sonnet' 'effort: medium' 'context: fork' 'argument-hint: "[ARG]"' '  - Bash(echo:*)' 'disable-model-invocation: true' '  Neutral description line one,'; do
    grep -Fqx "$want" "$mdfix/.claude/skills/story-demo/SKILL.md" || {
        echo "missing expected claude frontmatter line: $want" >&2
        exit 1
    }
done
for tree in cursor dsh kimi-code pi qwen; do
    grep -Fqx 'disable-model-invocation: true' "$mdfix/.$tree/skills/story-demo/SKILL.md"
    grep -Fqx '  Neutral description line one,' "$mdfix/.$tree/skills/story-demo/SKILL.md"
done

# Verify symlink promotion on byte-identical shared.md.
for tree in "${trees[@]}"; do
    ref="$mdfix/.$tree/skills/story-demo/references/shared.md"
    [[ -L $ref ]] || { echo "$ref should be a symlink" >&2; exit 1; }
    [[ "$(readlink "$ref")" == "../../../../.agents/skills/story-demo/references/shared.md" ]]
done

# Verify removing † in §9 removes disable-model-invocation: true across all trees.
cat > "$mdfix/docs/mds/story-workflow/writing-workflow-conventions.md" <<'EOF'
# Conventions

## 9. Skill roster

| Skill | Owns |
| --- | --- |
| `story-demo` | demo unmarked skill |
EOF
if port_md check "${trees[@]}"; then echo 'stale disable-model-invocation passed check' >&2; exit 1; fi
port_md write "${trees[@]}"
port_md check "${trees[@]}"
for tree in "${trees[@]}"; do
    if grep -Fq 'disable-model-invocation' "$mdfix/.$tree/skills/story-demo/SKILL.md"; then
        echo "$tree still carries disable-model-invocation after † removal" >&2
        exit 1
    fi
done

# Verify symlink demotion -> real file when a rule makes shared.md harness-specific, then re-promotion.
printf 'Plain neutral guidance\tCursor-only guidance\n' >> "$mdfix/.github/scripts/port/cursor.rules"
if port_md check cursor; then echo 'harness-specific symlink passed check' >&2; exit 1; fi
port_md write cursor
[[ ! -L "$mdfix/.cursor/skills/story-demo/references/shared.md" ]]
grep -Fq 'Cursor-only guidance' "$mdfix/.cursor/skills/story-demo/references/shared.md"
grep -Fq 'Plain neutral guidance' "$mdfix/.agents/skills/story-demo/references/shared.md"
port_md check "${trees[@]}"
# Restore original cursor.rules -> shared.md promotes back to a symlink.
cp "$ROOT_DIR/.github/scripts/port/cursor.rules" "$mdfix/.github/scripts/port/cursor.rules"
if port_md check cursor; then echo 'unlinked identical file passed check' >&2; exit 1; fi
port_md write cursor
[[ -L "$mdfix/.cursor/skills/story-demo/references/shared.md" ]]
port_md check "${trees[@]}"

# Verify --regen captures hand-edited overrides and invalidates Stage-1 Claude cache when claude regenerates.
cat > "$mdfix/.claude/skills/story-demo/SKILL.md" <<'EOF'
---
name: story-demo
model: sonnet
effort: medium
context: fork
argument-hint: "[ARG]"
allowed-tools:
  - Bash(echo:*)
description: >-
  Neutral description line one,
  line two.
---

# Demo

Ask via AskUserQuestion, run in one Bash call (Bash), dispatch `Agent` (`subagent_type: Explore`), or run headless / scripted.
EOF
cat > "$mdfix/.cursor/skills/story-demo/SKILL.md" <<'EOF'
---
name: story-demo
description: >-
  Neutral description line one,
  line two.
---

# Demo

Ask via AskQuestion, run in one Shell call (Shell), dispatch `Task` (`subagent_type: explore`), or run headless / scripted.
EOF
# Regenerating claude and cursor in one invocation must make cursor anchor on claude's new override.
port_md regen claude cursor
grep -Fq 'subagent_type: Explore' "$mdfix/.github/scripts/port/claude.overrides"
grep -Fq 'subagent_type: explore' "$mdfix/.github/scripts/port/cursor.overrides"
port_md write "${trees[@]}"
port_md check "${trees[@]}"

# 4. Non-SKILL.md helpers (.md/.sh/.awk/.pl, preserving -x, no .py special-casing) & CRLF split_fm.
extfix="$fixture/ext"
mkdir -p "$extfix/.github/scripts/port" \
    "$extfix/.agents/skills/story-ext/scripts" \
    "$extfix/.agents/skills/story-ext/references"
for tree in "${trees[@]}"; do
    : > "$extfix/.github/scripts/port/$tree.rules"
    mkdir -p "$extfix/.$tree/skills/story-ext"
done
printf 'NEUTRAL_MARK\tCLAUDE_MARK\n' > "$extfix/.github/scripts/port/claude.rules"
printf '#!/usr/bin/env bash\necho ok\n' > "$extfix/.agents/skills/story-ext/scripts/run.sh"
printf 'BEGIN { print "awk" }\n' > "$extfix/.agents/skills/story-ext/scripts/helper.awk"
printf '#!/usr/bin/env perl\nprint "pl\\n";\n' > "$extfix/.agents/skills/story-ext/scripts/audit.pl"
printf 'print("ignored py")\n' > "$extfix/.agents/skills/story-ext/scripts/legacy.py"
chmod +x "$extfix/.agents/skills/story-ext/scripts/run.sh" "$extfix/.agents/skills/story-ext/scripts/audit.pl"
printf '# Guide\n\nUses NEUTRAL_MARK.\n' > "$extfix/.agents/skills/story-ext/references/guide.md"
printf -- '---  \r\nname: story-ext\r\ndescription: CRLF neutral desc\r\n---  \r\n\r\nBody with NEUTRAL_MARK.\n' \
    > "$extfix/.agents/skills/story-ext/SKILL.md"
for tree in "${trees[@]}"; do
    printf -- '---\nname: story-ext\ndescription: stale\n---\n\nold\n' > "$extfix/.$tree/skills/story-ext/SKILL.md"
done
port_ext() { PORT_ROOT="$extfix" perl "$ROOT_DIR/.github/scripts/port/port.pl" "$@" > "$extfix/result"; }
port_ext write "${trees[@]}"
port_ext check "${trees[@]}"
# .sh/.pl/.awk auto-created as links with -x preserved (.sh/.pl executable, .awk not); .py not ported.
for tree in "${trees[@]}"; do
    [[ -L "$extfix/.$tree/skills/story-ext/scripts/run.sh" && -x "$extfix/.$tree/skills/story-ext/scripts/run.sh" ]]
    [[ -L "$extfix/.$tree/skills/story-ext/scripts/audit.pl" && -x "$extfix/.$tree/skills/story-ext/scripts/audit.pl" ]]
    [[ -L "$extfix/.$tree/skills/story-ext/scripts/helper.awk" && ! -x "$extfix/.$tree/skills/story-ext/scripts/helper.awk" ]]
    [[ ! -e "$extfix/.$tree/skills/story-ext/scripts/legacy.py" ]]
    # Missing .md reference auto-created as real file because claude.rules changed NEUTRAL_MARK -> CLAUDE_MARK.
    [[ -f "$extfix/.$tree/skills/story-ext/references/guide.md" && ! -L "$extfix/.$tree/skills/story-ext/references/guide.md" ]]
    grep -Fq 'CLAUDE_MARK' "$extfix/.$tree/skills/story-ext/references/guide.md"
    grep -Fqx 'description: CRLF neutral desc' "$extfix/.$tree/skills/story-ext/SKILL.md"
done

# 5. Strict line-numbered load_overrides(), refusal to write/regen on broken anchors, and fixed hunks().
brkfix="$fixture/brk"
mkdir -p "$brkfix/.github/scripts/port" "$brkfix/.agents/skills/story-brk"
for tree in "${trees[@]}"; do
    : > "$brkfix/.github/scripts/port/$tree.rules"
    mkdir -p "$brkfix/.$tree/skills/story-brk"
done
printf -- '---\nname: story-brk\ndescription: anchor test\n---\n\nLine A\nLine B\nLine C\n' > "$brkfix/.agents/skills/story-brk/SKILL.md"
for tree in "${trees[@]}"; do
    cp "$brkfix/.agents/skills/story-brk/SKILL.md" "$brkfix/.$tree/skills/story-brk/SKILL.md"
done
# 5a. Malformed line in overrides dies with line number.
printf '# comment\nnot-a-record\n' > "$brkfix/.github/scripts/port/claude.overrides"
rc=0
bad_ovr="$(PORT_ROOT="$brkfix" perl "$ROOT_DIR/.github/scripts/port/port.pl" check claude 2>&1)" || rc=$?
[[ $rc -ne 0 && $bad_ovr == *'claude.overrides:2: unexpected line in override file'* ]] || {
    echo "expected line-numbered override error (rc=$rc): $bad_ovr" >&2
    exit 1
}
# 5b. Broken Stage-1 anchor refuses overwrite in --write (both claude and downstream cursor) and refuses --regen.
cat > "$brkfix/.github/scripts/port/claude.overrides" <<'EOF'
### story-brk/SKILL.md
--- 1
NONEXISTENT_ANCHOR
+++ 1
REPLACED
EOF
printf -- '---\nname: story-brk\ndescription: anchor test\n---\n\nKEEP_CLAUDE\n' > "$brkfix/.claude/skills/story-brk/SKILL.md"
printf -- '---\nname: story-brk\ndescription: anchor test\n---\n\nKEEP_CURSOR\n' > "$brkfix/.cursor/skills/story-brk/SKILL.md"
printf '# sentinel cursor overrides\n' > "$brkfix/.github/scripts/port/cursor.overrides"
if PORT_ROOT="$brkfix" perl "$ROOT_DIR/.github/scripts/port/port.pl" write claude cursor > "$brkfix/wout"; then
    echo 'write with broken anchor unexpectedly succeeded' >&2
    exit 1
fi
grep -Fq 'KEEP_CLAUDE' "$brkfix/.claude/skills/story-brk/SKILL.md"
grep -Fq 'KEEP_CURSOR' "$brkfix/.cursor/skills/story-brk/SKILL.md"
if PORT_ROOT="$brkfix" perl "$ROOT_DIR/.github/scripts/port/port.pl" regen cursor > "$brkfix/rout"; then
    echo 'regen with broken Stage-1 anchor unexpectedly succeeded' >&2
    exit 1
fi
grep -Fq '# sentinel cursor overrides' "$brkfix/.github/scripts/port/cursor.overrides"
# 5c. Fixed hunks(): pure insertion right at top of body (after frontmatter) and after shared prefix round-trips cleanly.
rm -f "$brkfix/.github/scripts/port/claude.overrides" "$brkfix/.github/scripts/port/cursor.overrides"
printf -- '---\nname: story-brk\ndescription: anchor test\n---\n\nINSERTED TOP\n\nLine A\nLine B\nINSERTED MID\nLine C\n' \
    > "$brkfix/.claude/skills/story-brk/SKILL.md"
PORT_ROOT="$brkfix" perl "$ROOT_DIR/.github/scripts/port/port.pl" regen claude > "$brkfix/hunk_regen"
PORT_ROOT="$brkfix" perl "$ROOT_DIR/.github/scripts/port/port.pl" check claude > "$brkfix/hunk_check"
grep -Fq 'INSERTED TOP' "$brkfix/.github/scripts/port/claude.overrides"
grep -Fq 'INSERTED MID' "$brkfix/.github/scripts/port/claude.overrides"

# 6. Full 5-target-class unification, --print-claude-frontmatter, and prune_stale().
fullfix="$fixture/full"
mkdir -p "$fullfix/.github/scripts/port" \
    "$fullfix/.agents/skills/story-alpha/agents" \
    "$fullfix/.agents/skills/story-beta/agents" \
    "$fullfix/.codex/skills/story-alpha/agents" \
    "$fullfix/.pi/prompts" \
    "$fullfix/.devin/skills/story" \
    "$fullfix/.devin/skills/story-auto" \
    "$fullfix/docs/mds/story-workflow"
for tree in "${trees[@]}"; do
    : > "$fullfix/.github/scripts/port/$tree.rules"
done
cat > "$fullfix/.github/scripts/port/port.conf" <<'EOF'
prefix = story
conventions = docs/mds/story-workflow/writing-workflow-conventions.md
conventions_roster_section = 9
cursor_rule_description = Custom test rule
cursor_rule_strip_h1 = 1
devin_note_roster = conventions roster
devin_paths_note = 0

[claude-frontmatter]
story-alpha = model: sonnet
story-alpha = effort: medium
story-alpha = context: fork
story-alpha = background: false
story-alpha = allowed-tools: Read, Grep, Glob

[argument-hint]
story-alpha = [TARGET] [involve=<level>]
story-beta = [ITEM] [involve=high]
EOF
cat > "$fullfix/docs/mds/story-workflow/writing-workflow-conventions.md" <<'EOF'
## 9. Skill roster

| Skill | Owns |
| --- | --- |
| `story-alpha` | unmarked skill |
| `story-beta` † | explicit-only skill |
EOF
cat > "$fullfix/.agents/skills/story-alpha/SKILL.md" <<'EOF'
---
name: story-alpha
description: >-
  Alpha skill description.
---

# Alpha

Alpha neutral body.
EOF
cat > "$fullfix/.agents/skills/story-beta/SKILL.md" <<'EOF'
---
name: story-beta
description: >-
  Beta explicit-only description.
---

# Beta

Beta neutral body.
EOF
cat > "$fullfix/.codex/skills/story-alpha/agents/openai.yaml" <<'EOF'
interface:
  display_name: "Alpha"
  short_description: "Run alpha summary"
policy:
  allow_implicit_invocation: true
EOF
# Place story-beta's openai.yaml in .agents to test automatic move to .codex + symlink on --write.
cat > "$fullfix/.agents/skills/story-beta/agents/openai.yaml" <<'EOF'
interface:
  display_name: "Beta"
  short_description: "Run beta coach"
policy:
  allow_implicit_invocation: false
EOF
printf '# Agent Instructions\n\nFollow project rules.\n' > "$fullfix/AGENTS.md"
printf 'router\n' > "$fullfix/.pi/prompts/story.md"
printf 'auto\n' > "$fullfix/.pi/prompts/story-auto.md"
printf 'devin router\n' > "$fullfix/.devin/skills/story/SKILL.md"
printf 'devin auto\n' > "$fullfix/.devin/skills/story-auto/SKILL.md"

# 6a. --print-claude-frontmatter contract (single skill, full table, unknown/empty skill, conflict check).
all_cfm="$(PORT_ROOT="$fullfix" perl "$ROOT_DIR/.github/scripts/port/port.pl" print-claude-frontmatter)"
alpha_cfm="$(PORT_ROOT="$fullfix" perl "$ROOT_DIR/.github/scripts/port/port.pl" print-claude-frontmatter story-alpha)"
beta_cfm="$(PORT_ROOT="$fullfix" perl "$ROOT_DIR/.github/scripts/port/port.pl" print-claude-frontmatter story-beta)"
[[ "$all_cfm" == $'story-alpha\tmodel: sonnet\nstory-alpha\teffort: medium\nstory-alpha\tcontext: fork\nstory-alpha\tbackground: false\nstory-alpha\tallowed-tools: Read, Grep, Glob' ]]
[[ "$alpha_cfm" == $'model: sonnet\neffort: medium\ncontext: fork\nbackground: false\nallowed-tools: Read, Grep, Glob' ]]
[[ -z "$beta_cfm" ]]
rc=0
bash "$ROOT_DIR/.github/scripts/port.sh" --print-claude-frontmatter --tree claude >/dev/null 2>&1 || rc=$?
[[ $rc -eq 2 ]]

# 6b. Materialize all 5 target classes from scratch via --write, then verify via --check.
port_full() { PORT_ROOT="$fullfix" PORT_FILTERED=0 perl "$ROOT_DIR/.github/scripts/port/port.pl" "$@" > "$fullfix/result"; }
if port_full check "${trees[@]}"; then echo 'unmaterialized full fixture passed check' >&2; exit 1; fi
port_full write "${trees[@]}"
port_full check "${trees[@]}"

# Verify Class 1: frontmatter synced per harness; identical unmarked skills become symlinks.
grep -Fqx 'effort: medium' "$fullfix/.claude/skills/story-alpha/SKILL.md"
grep -Fqx 'context: fork' "$fullfix/.claude/skills/story-alpha/SKILL.md"
grep -Fqx 'background: false' "$fullfix/.claude/skills/story-alpha/SKILL.md"
grep -Fqx 'allowed-tools: Read, Grep, Glob' "$fullfix/.claude/skills/story-alpha/SKILL.md"
grep -Fqx 'argument-hint: "[TARGET] [involve=<level>]"' "$fullfix/.claude/skills/story-alpha/SKILL.md"
grep -Fqx 'argument-hint: "[TARGET] [involve=<level>]"' "$fullfix/.qwen/skills/story-alpha/SKILL.md"
[[ -L "$fullfix/.cursor/skills/story-alpha/SKILL.md" ]]
[[ ! -L "$fullfix/.cursor/skills/story-beta/SKILL.md" ]]
grep -Fqx 'disable-model-invocation: true' "$fullfix/.cursor/skills/story-beta/SKILL.md"

# Verify Class 2: Codex manifest symlinks (including auto-moved story-beta).
[[ -f "$fullfix/.codex/skills/story-beta/agents/openai.yaml" && ! -L "$fullfix/.codex/skills/story-beta/agents/openai.yaml" ]]
for s in story-alpha story-beta; do
    [[ -L "$fullfix/.agents/skills/$s/agents/openai.yaml" ]]
    [[ "$(readlink "$fullfix/.agents/skills/$s/agents/openai.yaml")" == "../../../../.codex/skills/$s/agents/openai.yaml" ]]
done

# Verify Class 3: Pi prompts.
grep -Fqx 'description: "Run alpha summary"' "$fullfix/.pi/prompts/story-alpha.md"
grep -Fqx 'argument-hint: "[TARGET] [involve=<level>]"' "$fullfix/.pi/prompts/story-alpha.md"
grep -Fq 'Read `.pi/skills/story-alpha/SKILL.md`' "$fullfix/.pi/prompts/story-alpha.md"
grep -Fqx 'description: "Run beta coach"' "$fullfix/.pi/prompts/story-beta.md"

# Verify Class 4: Devin wrappers (only for † story-beta, not unmarked story-alpha).
[[ ! -e "$fullfix/.devin/skills/story-alpha" ]]
[[ -f "$fullfix/.devin/skills/story-beta/SKILL.md" ]]
grep -Fqx '  - user' "$fullfix/.devin/skills/story-beta/SKILL.md"
grep -Fq 'Read `.agents/skills/story-beta/SKILL.md`' "$fullfix/.devin/skills/story-beta/SKILL.md"

# Verify Class 5: Cursor rule mirror (both strip_h1=1 and strip_h1=0).
grep -Fqx 'description: Custom test rule' "$fullfix/.cursor/rules/agent-instructions.mdc"
grep -Fqx 'Follow project rules.' "$fullfix/.cursor/rules/agent-instructions.mdc"
! grep -Fq '# Agent Instructions' "$fullfix/.cursor/rules/agent-instructions.mdc"
perl -i -pe 's/^cursor_rule_strip_h1 = 1$/cursor_rule_strip_h1 = 0/' "$fullfix/.github/scripts/port/port.conf"
if port_full check "${trees[@]}"; then echo 'drifted cursor rule passed check' >&2; exit 1; fi
port_full write "${trees[@]}"
port_full check "${trees[@]}"
grep -Fqx '# Agent Instructions' "$fullfix/.cursor/rules/agent-instructions.mdc"

# 6c. prune_stale(): stale skill dir, stale file, stale agents/openai.yaml, dangling symlink,
#     stale .pi/prompts/<prefix>-*.md, and stale .devin/skills/<prefix>-* (keeping router & -auto).
mkdir -p "$fullfix/.claude/skills/story-obsolete" \
    "$fullfix/.cursor/skills/story-alpha/references" \
    "$fullfix/.dsh/skills/story-alpha/agents" \
    "$fullfix/.qwen/skills/story-alpha/scripts" \
    "$fullfix/.devin/skills/story-alpha" \
    "$fullfix/.devin/skills/story-obsolete"
printf 'stale\n' > "$fullfix/.claude/skills/story-obsolete/SKILL.md"
printf 'stale\n' > "$fullfix/.cursor/skills/story-alpha/references/obsolete.md"
printf 'stale\n' > "$fullfix/.dsh/skills/story-alpha/agents/openai.yaml"
ln -s /nonexistent/dangling "$fullfix/.qwen/skills/story-alpha/scripts/dangling.sh"
printf 'stale prompt\n' > "$fullfix/.pi/prompts/story-obsolete.md"
printf 'stale devin\n' > "$fullfix/.devin/skills/story-alpha/SKILL.md"
printf 'stale devin\n' > "$fullfix/.devin/skills/story-obsolete/SKILL.md"

if port_full check "${trees[@]}"; then echo 'stale generated files passed check' >&2; exit 1; fi
port_full write "${trees[@]}"
port_full check "${trees[@]}"

[[ ! -e "$fullfix/.claude/skills/story-obsolete" ]]
[[ ! -e "$fullfix/.cursor/skills/story-alpha/references/obsolete.md" ]]
[[ ! -e "$fullfix/.dsh/skills/story-alpha/agents/openai.yaml" ]]
[[ ! -L "$fullfix/.qwen/skills/story-alpha/scripts/dangling.sh" ]]
[[ ! -e "$fullfix/.pi/prompts/story-obsolete.md" ]]
[[ ! -e "$fullfix/.devin/skills/story-alpha" ]]
[[ ! -e "$fullfix/.devin/skills/story-obsolete" ]]
# Router & -auto files must remain untouched by prune_stale.
[[ -f "$fullfix/.pi/prompts/story.md" && -f "$fullfix/.pi/prompts/story-auto.md" ]]
[[ -f "$fullfix/.devin/skills/story/SKILL.md" && -f "$fullfix/.devin/skills/story-auto/SKILL.md" ]]

echo 'ok    port helpers: 5 target classes, STORY 6 .rules files, prune_stale, fixed hunks, CRLF split_fm, --print-claude-frontmatter, and --regen'
