#!/usr/bin/env bash
# STORY upstream consistency checks for the shared skill source, shared scripts,
# all nine harnesses, workflow conventions, documentation pairs, and repository layout.
# Run `bash .github/scripts/check_all.sh` to execute the full parallel offline suite.
set -uo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
cd "${ROOT_DIR}" || exit 1

# shellcheck source=../../.agents/scripts/json.sh
source "${ROOT_DIR}/.agents/scripts/json.sh"

ROOTS=(.agents/skills .claude/skills .cursor/skills .dsh/skills .kimi-code/skills .pi/skills .qwen/skills)
NAMED_ROOTS=(.claude/skills .cursor/skills .dsh/skills .kimi-code/skills .pi/skills .qwen/skills)
# Claude Code and Qwen Code are the only skill roots that read argument-hint.
# .agents is Codex's discovery root, whose validator rejects the key; the rest
# would carry an inert field. Pi reads it, but as a prompt-template field.
HINT_ROOTS=".claude/skills .qwen/skills"
FAILURES=0
CLEANUP_DIRS=()
cleanup() {
    local d
    for d in ${CLEANUP_DIRS[@]+"${CLEANUP_DIRS[@]}"}; do
        [[ -d "${d}" ]] || continue
        chmod -R u+rwx "${d}" 2>/dev/null || true
        rm -rf "${d}"
    done
}
trap cleanup EXIT

fail() { printf 'FAIL  %s\n' "$*"; FAILURES=$((FAILURES + 1)); }
ok() { printf 'ok    %s\n' "$*"; }
section() { printf '\n== %s ==\n' "$*"; }

list_skills() {
    find "$1" -mindepth 1 -maxdepth 1 -type d -name 'story-*' -exec basename {} \; | sort
}

frontmatter_has_line() {
    awk -v want="$2" 'NR == 1 { next } /^---[[:space:]]*$/ { exit } $0 == want { found = 1; exit } END { exit !found }' "$1"
}

frontmatter_has_key() {
    awk -v key="$2:" 'NR == 1 { next } /^---[[:space:]]*$/ { exit } index($0, key) == 1 { found = 1; exit } END { exit !found }' "$1"
}

# Extract sorted unique `§<n>` section numbers listed for a skill in the
# conventions' `### Section loading map` table.
conventions_map_sections() { # $1 = conventions path, $2 = skill name
    awk -v skill="$2" '
        /^### Section loading map[[:space:]]*$/ { in_map = 1; next }
        in_map && /^## / { exit }
        in_map && /^\|/ && index($0, "`" skill "`") > 0 {
            n = split($0, cols, "|")
            if (n >= 4) {
                secs = cols[4]
                while (match(secs, /§[0-9]+/)) {
                    print substr(secs, RSTART, RLENGTH)
                    secs = substr(secs, RSTART + RLENGTH)
                }
            }
            exit
        }
    ' "$1" | sort -u
}

# Extract sorted unique `§<n>` section numbers from a SKILL.md's `Shared conventions`
# line (before `; load §10/§11`).
skill_pointer_sections() { # $1 = SKILL.md path
    awk '
        /^\*\*Shared conventions\.\*\*/ {
            line = $0
            sub(/;.*$/, "", line)
            while (match(line, /§[0-9]+/)) {
                print substr(line, RSTART, RLENGTH)
                line = substr(line, RSTART + RLENGTH)
            }
            exit
        }
    ' "$1" | sort -u
}

section 'Seven skill trees and shared storage'
BASE="$(list_skills "${ROOTS[0]}")"
[[ -n "${BASE}" ]] || fail '.agents/skills contains no story-* skills'
for root in "${ROOTS[@]:1}"; do
    if [[ "$(list_skills "${root}")" != "${BASE}" ]]; then
        fail "${root} skill set differs from .agents/skills"
    fi
done

parity_errors=0
while IFS= read -r skill; do
    [[ -n "${skill}" ]] || continue
    baseline="$(cd ".agents/skills/${skill}" && find -L . -type f ! -path './agents/*' | sort)"
    for root in "${NAMED_ROOTS[@]}"; do
        listing="$(cd "${root}/${skill}" && find -L . -type f | sort)"
        if [[ "${listing}" != "${baseline}" ]]; then
            fail "${root}/${skill} file inventory differs from .agents/skills/${skill}"
            parity_errors=1
        fi
    done
done <<< "${BASE}"
(( parity_errors == 0 )) && ok "$(printf '%s\n' "${BASE}" | wc -l | tr -d ' ') skills have identical inventories across seven roots"

# Every manifest opens with a compact Shared conventions pointer naming the
# conventions path, exact § sections matching the Section loading map, and the
# .env controls (STORY_LANG, INVOLVE, STORY_MAIN). Claude-only frontmatter is
# read via `port.sh --print-claude-frontmatter` (no eval scraping).
CONVENTIONS="docs/mds/story-workflow/writing-workflow-conventions.md"
CLAUDE_ONLY_KEYS=(effort model context)
section 'Skill frontmatter, conventions, and explicit-only policy'
policy_errors=0
claude_fm_table="$(bash .github/scripts/port.sh --print-claude-frontmatter 2>/dev/null || true)"
claude_status_fm="$(bash .github/scripts/port.sh --print-claude-frontmatter story-flow-status 2>/dev/null || true)"
for status_line in 'model: sonnet' 'effort: medium' 'context: fork' 'background: false'; do
    if ! grep -qxF "${status_line}" <<< "${claude_status_fm}"; then
        fail "port.sh --print-claude-frontmatter no longer gives story-flow-status '${status_line}'"
        policy_errors=1
    fi
done
if grep -qE '^allowed-tools:.*\b(Write|Edit)\b' <<< "${claude_status_fm}"; then
    fail 'story-flow-status allowed-tools must stay strictly read-only (no Write/Edit)'
    policy_errors=1
fi
while IFS=$'\t' read -r _sk claude_line; do
    [[ "${claude_line}" == *:* ]] || continue
    case " ${CLAUDE_ONLY_KEYS[*]} " in
        *" ${claude_line%%:*} "*) ;;
        *) CLAUDE_ONLY_KEYS+=("${claude_line%%:*}") ;;
    esac
done <<< "${claude_fm_table}"

SLASH_ONLY=""
while IFS= read -r skill; do
    [[ -n "${skill}" ]] || continue
    map_secs="$(conventions_map_sections "${CONVENTIONS}" "${skill}")"
    if [[ -z "${map_secs}" ]]; then
        fail "${CONVENTIONS}: Section loading map has no row for ${skill}"
        policy_errors=1
    fi
    skill_claude_lines="$(bash .github/scripts/port.sh --print-claude-frontmatter "${skill}" 2>/dev/null || true)"
    if ! grep -q '^allowed-tools:' <<< "${skill_claude_lines}"; then
        fail "port.sh --print-claude-frontmatter missing allowed-tools for ${skill}"
        policy_errors=1
    fi
    for root in "${ROOTS[@]}"; do
        path="${root}/${skill}/SKILL.md"
        [[ -f "${path}" ]] || { fail "missing ${path}"; policy_errors=1; continue; }
        frontmatter_has_line "${path}" "name: ${skill}" || { fail "frontmatter name mismatch: ${path}"; policy_errors=1; }
        grep -q 'docs/mds/story-workflow/writing-workflow-conventions\.md' "${path}" || { fail "conventions not loaded: ${path}"; policy_errors=1; }
        for control in .env STORY_LANG INVOLVE STORY_MAIN; do
            grep -Fq -- "\`${control}\`" "${path}" || { fail "${path} does not name the shared control ${control}"; policy_errors=1; }
        done
        if [[ -n "${map_secs}" ]]; then
            ptr_secs="$(skill_pointer_sections "${path}")"
            if [[ "${ptr_secs}" != "${map_secs}" ]]; then
                fail "${path} Shared conventions sections [${ptr_secs//$'\n'/ }] differ from Section loading map [${map_secs//$'\n'/ }]"
                policy_errors=1
            fi
        fi
        claude_lines=""
        [[ "${root}" == .claude/skills ]] && claude_lines="${skill_claude_lines}"
        for key in "${CLAUDE_ONLY_KEYS[@]}"; do
            frontmatter_has_key "${path}" "${key}" || continue
            if ! grep -q "^${key}:" <<< "${claude_lines}"; then
                fail "${path} carries the Claude-only field ${key}:, which port.sh does not give ${skill} in this tree"
                policy_errors=1
            fi
        done
        while IFS= read -r claude_line; do
            [[ -n "${claude_line}" ]] || continue
            if ! frontmatter_has_line "${path}" "${claude_line}"; then
                fail "${path} lacks '${claude_line}' from port.sh --print-claude-frontmatter"
                policy_errors=1
            fi
        done <<< "${claude_lines}"
        case " ${HINT_ROOTS} " in
            *" ${root} "*)
                frontmatter_has_key "${path}" 'argument-hint' \
                    || { fail "missing argument-hint: ${path}"; policy_errors=1; }
                ;;
            *)
                if frontmatter_has_key "${path}" 'argument-hint'; then
                    fail "${path} carries an argument-hint this harness does not read"
                    policy_errors=1
                fi
                ;;
        esac
    done

    codex_manifest=".codex/skills/${skill}/agents/openai.yaml"
    neutral_manifest=".agents/skills/${skill}/agents/openai.yaml"
    [[ -f "${codex_manifest}" ]] || { fail "missing ${codex_manifest}"; policy_errors=1; continue; }
    [[ -L "${neutral_manifest}" ]] || { fail "${neutral_manifest} must link to the Codex-owned manifest"; policy_errors=1; }
    cmp -s "${codex_manifest}" "${neutral_manifest}" || { fail "Codex manifest link is broken: ${neutral_manifest}"; policy_errors=1; }
    grep -Fq '$'"${skill}" "${codex_manifest}" || { fail "default_prompt does not name \$${skill}: ${codex_manifest}"; policy_errors=1; }
    policy="$(sed -nE 's/^[[:space:]]*allow_implicit_invocation:[[:space:]]*(true|false)[[:space:]]*$/\1/p' "${codex_manifest}")"
    case "${policy}" in
        false) SLASH_ONLY="${SLASH_ONLY}${SLASH_ONLY:+$'\n'}${skill}" ;;
        true) ;;
        *) fail "invalid invocation policy: ${codex_manifest}"; policy_errors=1; continue ;;
    esac

    for root in "${NAMED_ROOTS[@]}"; do
        guarded=false
        frontmatter_has_line "${root}/${skill}/SKILL.md" 'disable-model-invocation: true' && guarded=true
        if [[ "${policy}" == false && "${guarded}" != true ]]; then
            fail "${root}/${skill}/SKILL.md lacks its explicit-only guard"
            policy_errors=1
        elif [[ "${policy}" == true && "${guarded}" == true ]]; then
            fail "${root}/${skill}/SKILL.md is guarded but Codex allows implicit invocation"
            policy_errors=1
        fi
    done
done <<< "${BASE}"

roster_slash_only() {
    sed -nE 's/^\| `(story-[a-z-]+)` † \|.*/\1/p' "$1" | sort
}
roster_all() {
    sed -nE 's/^\| `(story-[a-z-]+)`( †)? \|.*/\1/p' "$1" | sort
}
if [[ "$(roster_all "${CONVENTIONS}")" != "${BASE}" ]]; then
    fail "${CONVENTIONS}: skill roster differs from .agents/skills"
    policy_errors=1
fi
if [[ "$(roster_slash_only "${CONVENTIONS}")" != "$(printf '%s\n' "${SLASH_ONLY}" | sort)" ]]; then
    fail "${CONVENTIONS}: dagger set differs from the harness policy"
    policy_errors=1
fi
for guide in docs/mds/story-workflow/writing-workflow-skills.md docs/mds/story-workflow/writing-workflow-skills.zh-CN.md; do
    if [[ "$(roster_all "${guide}")" != "${BASE}" ]]; then
        fail "${guide}: skill table differs from .agents/skills"
        policy_errors=1
    fi
    if [[ "$(roster_slash_only "${guide}")" != "$(printf '%s\n' "${SLASH_ONLY}" | sort)" ]]; then
        fail "${guide}: † marks differ from the harness policy"
        policy_errors=1
    fi
done

ROUTER=".agents/commands/story.md"
ROUTER_DAGGER='s/^\| `(story-[a-z-]+)` \| † \|.*/\1/p'
ROUTER_ANY='s/^\| `(story-[a-z-]+)` \|.*$/\1/p'
router_rows() {
    sed -nE "$2" "$1" | sort
}
if [[ ! -f "${ROUTER}" ]]; then
    fail "${ROUTER} is missing"
    policy_errors=1
else
    if [[ "$(router_rows "${ROUTER}" "${ROUTER_ANY}")" != "${BASE}" ]]; then
        fail "${ROUTER}: shared /story router differs from .agents/skills"
        policy_errors=1
    fi
    if [[ "$(router_rows "${ROUTER}" "${ROUTER_DAGGER}")" != "$(printf '%s\n' "${SLASH_ONLY}" | sort)" ]]; then
        fail "${ROUTER}: shared /story router dagger set differs from the harness policy"
        policy_errors=1
    fi
fi

# Cursor and Devin also discover .agents/skills; AGENTS.md §7 guards Antigravity.
SKILL_ROOTS_RULE=".cursor/rules/skill-roots.mdc"
rule_slash_only="$(grep -F 'explicit-only' "${SKILL_ROOTS_RULE}" 2>/dev/null | grep -oE '`story-[a-z-]+`' | tr -d '`' | sort -u)"
if [[ "${rule_slash_only}" != "$(printf '%s\n' "${SLASH_ONLY}" | sort)" ]]; then
    fail "${SKILL_ROOTS_RULE}: explicit-only list differs from the harness policy:"
    diff <(printf '%s\n' "${SLASH_ONLY}" | sort) <(printf '%s\n' "${rule_slash_only}") | sed 's/^/      /'
    policy_errors=1
fi
DEVIN_SKILL_ROOTS_RULE=".devin/rules/skill-roots.md"
devin_rule_slash_only="$(awk '
    (p = index($0, "marked †")) > 0 {
        rest = substr($0, p)
        if ((a = index(rest, " — ")) > 0) {
            rest = substr(rest, a + length(" — "))
            if ((b = index(rest, " — ")) > 0) print substr(rest, 1, b - 1)
        }
    }
' "${DEVIN_SKILL_ROOTS_RULE}" 2>/dev/null | grep -oE '`story-[a-z-]+`' | tr -d '`' | sort -u)"
if [[ "${devin_rule_slash_only}" != "$(printf '%s\n' "${SLASH_ONLY}" | sort)" ]]; then
    fail "${DEVIN_SKILL_ROOTS_RULE}: † explicit-only list differs from the harness policy:"
    diff <(printf '%s\n' "${SLASH_ONLY}" | sort) <(printf '%s\n' "${devin_rule_slash_only}") | sed 's/^/      /'
    policy_errors=1
fi
agents_slash_only="$(grep -F 'Explicit-only (`†`)' AGENTS.md 2>/dev/null | grep -oE '`story-[a-z-]+`' | tr -d '`' | sort -u)"
if [[ "${agents_slash_only}" != "$(printf '%s\n' "${SLASH_ONLY}" | sort)" ]]; then
    fail "AGENTS.md: Explicit-only (†) skills list differs from the harness policy:"
    diff <(printf '%s\n' "${SLASH_ONLY}" | sort) <(printf '%s\n' "${agents_slash_only}") | sed 's/^/      /'
    policy_errors=1
fi
(( policy_errors == 0 )) && ok "conventions, Section loading map, skills guide (en/zh), /story router, AGENTS.md, and all seven trees agree on $(printf '%s\n' "${BASE}" | wc -l | tr -d ' ') skills and $(printf '%s\n' "${SLASH_ONLY}" | wc -l | tr -d ' ') explicit-only skills; Claude-only frontmatter matches port.sh --print-claude-frontmatter"

# Validate YAML frontmatter values: no plain (unquoted) scalar with ': ', ' #', or trailing ':'.
yaml_errors=0
while IFS= read -r file; do
    while IFS= read -r bad; do
        fail "${file}: frontmatter value is not a valid plain YAML scalar: ${bad}"
        yaml_errors=1
    done < <(awk '
        { sub(/\r$/, "") }
        NR == 1 { if ($0 !~ /^---[[:space:]]*$/) exit; next }
        /^---[[:space:]]*$/ { exit }
        /^[A-Za-z_-]+: / {
            value = $0; sub(/^[A-Za-z_-]+: /, "", value)
            if (value ~ /^["'\''|>]/) next
            if (index(value, ": ") || index(value, " #") || value ~ /:$/) print NR ": " $0
        }' "${file}")
done < <(find .agents .agy .claude .codex .cursor .devin .dsh .kimi-code .pi .qwen \
    \( -name SKILL.md -o -path '*/commands/*.md' -o -path '.pi/prompts/*.md' -o -name '*.mdc' -o -path '.devin/rules/*.md' \) \
    -not -path '*/node_modules/*' 2>/dev/null | sort)
(( yaml_errors == 0 )) && ok "no plain (unquoted) skill, command, prompt, or rule frontmatter value holds ': ' or ' #' or ends in ':'"

section 'Workflow conventions: sections, loading map, adapter boundary, human-writing contract'
conv_errors=0
CONV_HEADINGS=(
    '1. Sources of truth'
    '2. Evidence contract'
    '3. Structured record IDs and states'
    '4. Publication reuse and attribution'
    '5. Chapter contract'
    '6. Milestone contract'
    '7. Interaction, language, and provenance'
    '8. Verification'
    '9. Skill roster'
    '10. Project memory'
    '11. Harness adapters'
)
actual_headings="$(sed -nE 's/^## (.+)$/\1/p' "${CONVENTIONS}")"
if [[ "${actual_headings}" != "$(printf '%s\n' "${CONV_HEADINGS[@]}")" ]]; then
    fail "${CONVENTIONS} headings changed; skills and hooks cite them as §n and 'section n'. Re-audit those citations, then update CONV_HEADINGS:"
    diff <(printf '%s\n' "${CONV_HEADINGS[@]}") <(printf '%s\n' "${actual_headings}") | sed 's/^/      /'
    conv_errors=1
fi
grep -qxF '### Section loading map' "${CONVENTIONS}" || {
    fail "${CONVENTIONS}: missing '### Section loading map' header"
    conv_errors=1
}
if ! perl -e '
use strict;
use warnings;
my ($path) = @ARGV;
open my $fh, "<", $path or die "cannot read $path: $!\n";
my @lines = <$fh>;
close $fh;
my $total = scalar @lines;
my %sec_start;
my @sec_order;
for my $i (0 .. $#lines) {
    if ($lines[$i] =~ /^## ([0-9]+)\. /) {
        $sec_start{$1} = $i + 1;
        push @sec_order, $1;
    }
}
my %sec_end;
for my $idx (0 .. $#sec_order) {
    my $n = $sec_order[$idx];
    $sec_end{$n} = ($idx < $#sec_order) ? ($sec_start{$sec_order[$idx + 1]} - 1) : $total;
}
my $in_map = 0;
my $checked = 0;
my @errs;
for my $line (@lines) {
    if ($line =~ /^### Section loading map\s*$/) { $in_map = 1; next; }
    last if $in_map && $line =~ /^## /;
    next unless $in_map;
    if ($line =~ /^\|\s*`§([0-9]+)`\s*\|\s*`L([0-9]+)(?:–|-)([0-9]+)`\s*\|/) {
        my ($n, $s, $e) = ($1, $2, $3);
        $checked++;
        if (!exists $sec_start{$n}) {
            push @errs, "map names unknown section §$n";
        } elsif ($s != $sec_start{$n} || $e != $sec_end{$n}) {
            push @errs, "map §$n claims L$s-$e, actual is L$sec_start{$n}-$sec_end{$n}";
        }
    }
}
push @errs, "expected 11 section rows in Section loading map, found $checked" if $checked != 11;
if (@errs) { print "$_\n" for @errs; exit 1; }
' "${CONVENTIONS}"; then
    fail "${CONVENTIONS}: Section loading map line ranges drifted from actual headings"
    conv_errors=1
fi
for pinned in '5|Human-writing contract' '8|Completion handoff' '8|Goal runs' '8|Delegation and collaborative multi-agent sessions' '11|Invocation and tags' '11|Hooks and model provenance' '11|Multi-agent adapters'; do
    if ! awk -v want="${pinned}" '
        /^## [0-9]+\. / { n = $2; sub(/\.$/, "", n) }
        /^### / { h = substr($0, 5); if (n "|" h == want) found = 1 }
        END { exit !found }' "${CONVENTIONS}"; then
        fail "${CONVENTIONS}: '### ${pinned#*|}' is no longer under §${pinned%%|*}"
        conv_errors=1
    fi
done
for rule in 'Preserve the record.' 'Match the writer.' 'Review pattern clusters, not words.' 'Rewrite and verify.'; do
    grep -qF "**${rule}**" "${CONVENTIONS}" || { fail "${CONVENTIONS}: the human-writing contract (§5) lost its '${rule}' rule"; conv_errors=1; }
done
HARNESS_WORDS='antigravity|claude|codex|cursor|devin|kimi|qwen|(^|[^[:alnum:]_])(agy|pi|dsh)([^[:alnum:]_]|$)|spawn_agent|reasoning_effort|AgentSwarm|SessionStart|SubagentStart|default_effort|UserPromptSubmit|PreToolUse|PermissionRequest|beforeShellExecution|before_agent_start|model_select|tool_call|openai\.yaml|allow_implicit_invocation|disable-model-invocation|hooks\.json|hooks\.v1\.json|skills\.json|settings\.json|\$story-|/skill:|/swarm|/teamwork|run_workflow|Agent Teams|story_subagent|invoke_subagent|define_subagent'
harness_hits="$(awk '/^## 11\. /{exit} {print}' "${CONVENTIONS}" | grep -niE "${HARNESS_WORDS}" || true)"
if [[ -n "${harness_hits}" ]]; then
    fail "${CONVENTIONS}: harness-specific wording before §11 (harness adapters), the one section allowed to carry it:"
    printf '%s\n' "${harness_hits}" | sed 's/^/      /'
    conv_errors=1
fi
for neutral_doc in AGENTS.md .agents/commands/story-auto.md; do
    neutral_hits="$(grep -niE "${HARNESS_WORDS}" "${neutral_doc}" || true)"
    if [[ -n "${neutral_hits}" ]]; then
        fail "${neutral_doc}: harness-specific wording violates adapter boundary:"
        printf '%s\n' "${neutral_hits}" | sed 's/^/      /'
        conv_errors=1
    fi
done
if ! grep -qF '**Collaborative multi-agent sessions:**' AGENTS.md; then
    fail 'AGENTS.md: missing multi-agent collaboration guardrails in §7'
    conv_errors=1
fi
if ! grep -qF '### Parallel and multi-agent coordination' .agents/commands/story-auto.md; then
    fail '.agents/commands/story-auto.md: missing parallel and multi-agent coordination section'
    conv_errors=1
fi
PARALLEL_SKILLS=(story-chap-drafter story-cite-auditor story-clms-auditor story-copy-editor story-exam-reviewer story-figs-designer story-refs-curator story-tabs-builder)
while IFS= read -r skill; do
    [[ -n "${skill}" ]] || continue
    want_del=false
    case " ${PARALLEL_SKILLS[*]} " in *" ${skill} "*) want_del=true ;; esac
    for root in "${ROOTS[@]}"; do
        has_del=false
        grep -qF '**Delegation.**' "${root}/${skill}/SKILL.md" 2>/dev/null && has_del=true
        if [[ "${want_del}" == true && "${has_del}" != true ]]; then
            fail "${root}/${skill}/SKILL.md: missing **Delegation.** cue (conventions §8)"
            conv_errors=1
        elif [[ "${want_del}" == false && "${has_del}" == true ]]; then
            fail "${root}/${skill}/SKILL.md: serialized/gate skill must not carry a **Delegation.** cue"
            conv_errors=1
        fi
    done
done <<< "${BASE}"
if ! awk '/^## 11\. /{f=1;next} f&&NF{print;exit}' "${CONVENTIONS}" | grep -Fq 'This is the one section of this file that names a harness'; then
    fail "${CONVENTIONS}: §11 (harness adapters) no longer opens by claiming the harness names"
    conv_errors=1
fi
HUMAN_WRITING_SKILLS=(story-chap-drafter story-copy-editor story-exam-reviewer)
for root in "${ROOTS[@]}"; do
    for skill in "${HUMAN_WRITING_SKILLS[@]}"; do
        grep -qi 'human-writing contract' "${root}/${skill}/SKILL.md" 2>/dev/null || {
            fail "${root}/${skill}/SKILL.md does not cite the human-writing contract (conventions §5)"
            conv_errors=1
        }
    done
done
(( conv_errors == 0 )) && ok "conventions keep their ${#CONV_HEADINGS[@]} numbered sections + Section loading map; only §11 names a harness; ${#HUMAN_WRITING_SKILLS[@]} prose skills cite §5 in every tree"

section 'Completion handoff contract'
handoff_errors=0
for path in \
    AGENTS.md \
    .cursor/rules/agent-instructions.mdc \
    README.md \
    docs/mds/story-workflow/writing-workflow-conventions.md \
    docs/mds/story-workflow/writing-workflow-skills.md; do
    if ! grep -qF '`Next action:`' "${path}"; then
        fail "English completion handoff is missing from ${path}"
        handoff_errors=1
    fi
done
for path in \
    README.zh-CN.md \
    docs/mds/story-workflow/writing-workflow-skills.zh-CN.md; do
    if ! grep -qF '`下一步：`' "${path}"; then
        fail "Chinese completion handoff is missing from ${path}"
        handoff_errors=1
    fi
done
if ! grep -qF 'recommendation, not authorization' docs/mds/story-workflow/writing-workflow-conventions.md || \
   ! grep -qF 'This recommendation does not authorize another skill to run.' docs/mds/story-workflow/writing-workflow-skills.md || \
   ! grep -qF '这项建议不构成运行另一个 skill 的授权。' docs/mds/story-workflow/writing-workflow-skills.zh-CN.md; then
    fail 'completion handoff does not preserve the authorization boundary in the conventions and both skills guides'
    handoff_errors=1
fi
(( handoff_errors == 0 )) && ok 'every workflow step reports one localized next action without expanding authorization'

section 'Goal run grant (/story-auto)'
auto_errors=0
AUTO_PROCEDURE=".agents/commands/story-auto.md"
AUTO_ENTRIES=(
    "${AUTO_PROCEDURE}"
    .agy/skills/story-auto/SKILL.md
    .claude/commands/story-auto.md
    .cursor/commands/story-auto.md
    .devin/skills/story-auto/SKILL.md
    .qwen/commands/story-auto.md
    .pi/prompts/story-auto.md
    .codex/plugins/story/skills/story-auto/SKILL.md
    .kimi-code/plugins/story/skills/story-auto/SKILL.md
    .dsh/commands/story/lib/index.js
)
if [[ ! -f "${AUTO_PROCEDURE}" ]]; then
    fail "missing the shared goal-run procedure ${AUTO_PROCEDURE}"
    auto_errors=1
else
    for phrase in \
        'including the six explicit-only skills marked †' \
        'announce one line first' \
        'dispatch one subagent' \
        'what matched -> what ran -> what it wrote' \
        'Q&A ledger' \
        'Green lint is never the check' \
        'nothing in a goal run writes `mates/`' \
        'write anything under `degree/`' \
        'write or edit received feedback under `miles/*/feedback/`' \
        'declare a deposit ready' \
        'commit, push, upload, submit, or tag' \
        'git status --porcelain' \
        'read-only / audit / review only' \
        'inputs_sha256' \
        '(skill, target, mode, trigger)' \
        'are asked and waited on at every involve level' \
        'a full pass made no progress' \
        'It ends with exactly one `Next action:` line'; do
        if ! grep -qF -- "${phrase}" "${AUTO_PROCEDURE}"; then
            fail "${AUTO_PROCEDURE} lost a goal-run rule or limit: ${phrase}"
            auto_errors=1
        fi
    done
    if grep -qE 'never starts a skill marked †|is never started' "${AUTO_PROCEDURE}"; then
        fail "${AUTO_PROCEDURE} still carries stale 'never starts †' wording"
        auto_errors=1
    fi
    grant_line="$(grep -m1 'One of the six explicit-only skills marked †' "${AUTO_PROCEDURE}")"
    grant_named="$(grep -oE '`story-[a-z-]+`' <<< "${grant_line}" | tr -d '`' | sort -u)"
    if [[ "${grant_named}" != "$(printf '%s\n' "${SLASH_ONLY}" | sort)" ]]; then
        fail "${AUTO_PROCEDURE}: the explicit-grant † bullet must name exactly the roster's explicit-only skills:"
        diff <(printf '%s\n' "${SLASH_ONLY}" | sort) <(printf '%s\n' "${grant_named}") | sed 's/^/      /'
        auto_errors=1
    fi
fi
for path in "${AUTO_ENTRIES[@]}"; do
    [[ -f "${path}" ]] || continue
    leaks="$( { grep -niE 'stop=|auto=unattended|\.await|squash|worktree|tier=' "${path}"; \
                grep -nE '(STAR|STORY)_[A-Z]+_MODEL' "${path}"; } | sort -t: -k1,1n -u)"
    if [[ -n "${leaks}" ]]; then
        fail "${path} carries STAR goal-run machinery STORY does not grant:"
        printf '%s\n' "${leaks}" | sed 's/^/      /'
        auto_errors=1
    fi
done
if ! awk '/^### Goal runs/{f=1;next} /^#/{f=0} f' "${CONVENTIONS}" | grep -qF 'including the six explicit-only skills marked †' || \
   awk '/^### Goal runs/{f=1;next} /^#/{f=0} f' "${CONVENTIONS}" | grep -qF 'never starts a skill marked †'; then
    fail "${CONVENTIONS}: §8 Goal runs must document the explicit grant covering the six † skills (and carry no stale 'never starts' wording)"
    auto_errors=1
fi
if ! grep -qF '(../../../.agents/commands/story-auto.md)' "${CONVENTIONS}"; then
    fail "${CONVENTIONS}: §8 Goal runs does not link the procedure"
    auto_errors=1
fi
if ! grep -qF '`story-auto <goal>`' AGENTS.md || grep -qF '/story-auto' AGENTS.md; then
    fail 'AGENTS.md must name `story-auto <goal>`, harness-neutrally, as the one standing authorization'
    auto_errors=1
fi
grep -qF 'story-auto <goal>' .agents/commands/story.md || { fail '.agents/commands/story.md does not name story-auto as the one standing authorization'; auto_errors=1; }
(( auto_errors == 0 )) && ok "/story-auto explicit grant covers all 16 skills (including the $(printf '%s\n' "${SLASH_ONLY}" | wc -l | tr -d ' ') explicit-only skills via subagent dispatch), keeps evidence, degree facts, feedback, deposit, and outward transfer bounded, and carries no STAR-only machinery"

section 'Codex STORY plugin layout'
plugin_errors=0
MARKETPLACE=".codex/plugins/marketplace.json"
PLUGIN_ROOT=".codex/plugins/story"
DISCOVERY=".agents/plugins/marketplace.json"
if [[ ! -L "${DISCOVERY}" ]]; then
    fail "${DISCOVERY} is not a file symlink"
    plugin_errors=1
elif [[ "$(readlink "${DISCOVERY}")" != "../../.codex/plugins/marketplace.json" ]]; then
    fail "${DISCOVERY} does not point to ../../.codex/plugins/marketplace.json"
    plugin_errors=1
elif ! cmp -s "${DISCOVERY}" "${MARKETPLACE}"; then
    fail "${DISCOVERY} does not resolve to ${MARKETPLACE}"
    plugin_errors=1
fi
if ! cat "${MARKETPLACE}" "${PLUGIN_ROOT}/.codex-plugin/plugin.json" | story_json_awk 'END {
    r = stream(input); m = get(r, 0); p = get(r, 1); e = get(m, "plugins")
    e0 = get(e, 0); src = get(e0, "source"); pol = get(e0, "policy")
    mi = get(m, "interface"); pi = get(p, "interface")
    if (size(r) != 2 || field(m, "name") != "story" || field(mi, "displayName") != "STORY" ||
        size(e) != 1 || field(e0, "name") != "story" ||
        size(src) != 2 || field(src, "source") != "local" || field(src, "path") != "./.codex/plugins/story" ||
        size(pol) != 2 || field(pol, "installation") != "AVAILABLE" || field(pol, "authentication") != "ON_INSTALL" ||
        field(e0, "category") != "Productivity" ||
        field(p, "name") != "story" || field(p, "skills") != "./skills/" ||
        field(pi, "composerIcon") != "./assets/icon.png" || field(pi, "logo") != "./assets/icon.png") exit 1
}' >/dev/null 2>&1; then
    fail "Codex STORY plugin or marketplace metadata is invalid"
    plugin_errors=1
fi
skill_file="${PLUGIN_ROOT}/skills/story/SKILL.md"
if [[ ! -f "${skill_file}" ]] || \
   ! frontmatter_has_line "${skill_file}" "name: story" || \
   ! grep -qF '.agents/commands/story.md' "${skill_file}" || \
   ! grep -qF 'STORY_LANG' "${skill_file}"; then
    fail "${skill_file} is not a wrapper around the shared router (or lacks STORY_LANG guidance)"
    plugin_errors=1
fi
if [[ ! -s "${PLUGIN_ROOT}/assets/icon.png" ]] || \
   ! grep -qF 'allow_implicit_invocation: false' "${PLUGIN_ROOT}/skills/story/agents/openai.yaml"; then
    fail "${PLUGIN_ROOT} lacks its icon or explicit-only invocation policy"
    plugin_errors=1
fi
AUTO_SKILL="${PLUGIN_ROOT}/skills/story-auto/SKILL.md"
if [[ ! -f "${AUTO_SKILL}" ]] || \
   ! frontmatter_has_line "${AUTO_SKILL}" 'name: story-auto' || \
   ! grep -qF 'Read `.agents/commands/story-auto.md`' "${AUTO_SKILL}" || \
   ! grep -qF 'explicit grant' "${AUTO_SKILL}" || \
   ! grep -qF 'subagent' "${AUTO_SKILL}" || \
   grep -qF 'is never started' "${AUTO_SKILL}" || \
   ! grep -qF 'allow_implicit_invocation: false' "${PLUGIN_ROOT}/skills/story-auto/agents/openai.yaml"; then
    fail "${PLUGIN_ROOT}/skills/story-auto is not the explicit-only wrapper around the shared goal-run procedure (or drops its explicit-grant † rule)"
    plugin_errors=1
fi
if ! grep -qF '$story-auto' "${PLUGIN_ROOT}/.codex-plugin/plugin.json"; then
    fail "${PLUGIN_ROOT}/.codex-plugin/plugin.json does not describe \$story-auto"
    plugin_errors=1
fi
(( plugin_errors == 0 )) && ok 'Codex owns one branded story plugin, with $story and the explicit-only $story-auto; .agents exposes only its marketplace file'

section 'Kimi and DSH STORY router layouts'
router_entry_errors=0
KIMI_MARKETPLACE=".kimi-code/plugins/marketplace.json"
KIMI_PLUGIN_ROOT=".kimi-code/plugins/story"
if ! cat "${KIMI_MARKETPLACE}" "${KIMI_PLUGIN_ROOT}/.kimi-plugin/plugin.json" | story_json_awk 'END {
    r = stream(input); m = get(r, 0); p = get(r, 1); e = get(m, "plugins")
    e0 = get(e, 0); pi = get(p, "interface")
    if (size(r) != 2 || type(get(m, "version")) != "string" || field(m, "version") != "2" ||
        size(e) != 1 || size(e0) != 3 ||
        field(e0, "id") != "story" || field(e0, "displayName") != "STORY" || field(e0, "source") != "./.kimi-code/plugins/story" ||
        field(p, "name") != "story" || field(p, "skills") != "./skills/" || field(pi, "displayName") != "STORY") exit 1
}' >/dev/null 2>&1; then
    fail 'Kimi STORY plugin or marketplace metadata is invalid'
    router_entry_errors=1
fi
skill_file="${KIMI_PLUGIN_ROOT}/skills/story/SKILL.md"
if [[ ! -f "${skill_file}" ]] || \
   ! frontmatter_has_line "${skill_file}" 'name: story' || \
   ! frontmatter_has_line "${skill_file}" 'disableModelInvocation: true' || \
   ! grep -qF '.agents/commands/story.md' "${skill_file}" || \
   ! grep -qF 'STORY_LANG' "${skill_file}"; then
    fail "${skill_file} is not an explicit-only wrapper around the shared router (or lacks STORY_LANG guidance)"
    router_entry_errors=1
fi

DSH_COMMAND_ROOT=".dsh/commands/story"
if ! story_json_eval '
    if (field(r, "name") != "story" ||
        type(get(r, "private")) != "boolean" || field(r, "private") != "true" ||
        field(r, "type") != "module" || field(r, "main") != "lib/index.js" ||
        val(at(r, "dsh.bundle.patch")) != "./cordis.patch.yml") exit 1
' < "${DSH_COMMAND_ROOT}/package.json" >/dev/null 2>&1; then
    fail 'DSH STORY command package metadata is invalid'
    router_entry_errors=1
fi
if [[ ! -f "${DSH_COMMAND_ROOT}/lib/index.js" ]] || \
   ! grep -qF 'ctx.commands.register' "${DSH_COMMAND_ROOT}/lib/index.js" || \
   ! grep -qF '.agents/commands/story.md' "${DSH_COMMAND_ROOT}/lib/index.js" || \
   ! grep -qF 'story-flow-status' "${DSH_COMMAND_ROOT}/lib/index.js"; then
    fail 'DSH /story command does not delegate to the shared router'
    router_entry_errors=1
fi
if command -v node >/dev/null 2>&1; then
    node --check "${DSH_COMMAND_ROOT}/lib/index.js" || { fail "node --check failed on ${DSH_COMMAND_ROOT}/lib/index.js"; router_entry_errors=1; }
fi
if [[ ! -f "${DSH_COMMAND_ROOT}/cordis.patch.yml" ]] || \
   ! grep -qE '^[[:space:]]*- id: story[[:space:]]*$' "${DSH_COMMAND_ROOT}/cordis.patch.yml" || \
   ! grep -qE "^[[:space:]]*name: ['\"]?story['\"]?[[:space:]]*$" "${DSH_COMMAND_ROOT}/cordis.patch.yml"; then
    fail 'DSH /story bundle patch does not register the story plugin'
    router_entry_errors=1
fi
KIMI_AUTO_SKILL="${KIMI_PLUGIN_ROOT}/skills/story-auto/SKILL.md"
if [[ ! -f "${KIMI_AUTO_SKILL}" ]] || \
   ! frontmatter_has_line "${KIMI_AUTO_SKILL}" 'name: story-auto' || \
   ! frontmatter_has_line "${KIMI_AUTO_SKILL}" 'disableModelInvocation: true' || \
   ! grep -qF 'Read `.agents/commands/story-auto.md`' "${KIMI_AUTO_SKILL}" || \
   ! grep -qF 'explicit grant' "${KIMI_AUTO_SKILL}" || \
   ! grep -qF 'subagent' "${KIMI_AUTO_SKILL}" || \
   grep -qF 'is never started' "${KIMI_AUTO_SKILL}"; then
    fail "${KIMI_PLUGIN_ROOT}/skills/story-auto is not the explicit-only wrapper around the shared goal-run procedure (or drops its explicit-grant † rule)"
    router_entry_errors=1
fi
if ! grep -qF '/story-auto' "${KIMI_PLUGIN_ROOT}/.kimi-plugin/plugin.json"; then
    fail "${KIMI_PLUGIN_ROOT}/.kimi-plugin/plugin.json does not describe /story-auto"
    router_entry_errors=1
fi
if ! grep -qF 'name: "story-auto",' "${DSH_COMMAND_ROOT}/lib/index.js" || \
   ! grep -qF 'Read \`.agents/commands/story-auto.md\`' "${DSH_COMMAND_ROOT}/lib/index.js" || \
   ! grep -qF 'explicit grant' "${DSH_COMMAND_ROOT}/lib/index.js" || \
   ! grep -qF 'subagent' "${DSH_COMMAND_ROOT}/lib/index.js" || \
   grep -qF 'is never started' "${DSH_COMMAND_ROOT}/lib/index.js" || \
   ! grep -qF '/story-auto' "${DSH_COMMAND_ROOT}/cordis.patch.yml"; then
    fail "${DSH_COMMAND_ROOT} does not also register /story-auto forwarding to the shared goal-run procedure (or drops its explicit-grant † rule)"
    router_entry_errors=1
fi
if [[ "$(grep -cF '${spelling}' "${DSH_COMMAND_ROOT}/lib/index.js")" != 4 ]] || \
   ! grep -qF "a skill's command is \`/skill:story-<name> <argument>\` wherever the shared file writes \`/story-<name> <argument>\`, except \`/story-auto <goal>\`, which DSH registers as a command" "${DSH_COMMAND_ROOT}/lib/index.js"; then
    fail "${DSH_COMMAND_ROOT}/lib/index.js: each of its four follow-ups must respell /story-<name> as /skill:story-<name>, leaving the registered /story-auto command as written"
    router_entry_errors=1
fi
(( router_entry_errors == 0 )) && ok 'Kimi and DSH expose explicit /story and /story-auto front doors backed by the shared router and goal-run procedure'

section 'Router deployment, documentation, and CHANGELOG.md'
deployment_errors=0
for router_tree in ".codex/plugins" ".dsh/commands" ".kimi-code/plugins" ".agy/skills" ".devin/skills" ".devin/rules"; do
    if [[ "$(grep -Fxc "        \"${router_tree}\"" execs/update.sh)" -ne 2 ]]; then
        fail "execs/update.sh must carry ${router_tree} in both adopt and full-update paths"
        deployment_errors=1
    fi
done
for optional_tree in ".dsh/commands" ".kimi-code/plugins" ".agy/skills" ".devin/skills" ".devin/rules"; do
    if ! grep -qF "\"${optional_tree}\")" execs/update.sh; then
        fail "execs/update.sh does not allow an older ref to omit ${optional_tree}"
        deployment_errors=1
    fi
done
if ! grep -qF 'if is_optional_path "${tree}"; then' execs/update.sh; then
    fail "execs/update.sh --adopt does not skip router packages absent from an older ref"
    deployment_errors=1
fi
if [[ ! -f CHANGELOG.md ]] || ! grep -Eq '[0-9]{4}-[0-9]{2}-[0-9]{2}' CHANGELOG.md; then
    fail 'CHANGELOG.md is missing or carries no dated release entries'
    deployment_errors=1
fi
for readme in README.md README.zh-CN.md; do
    if ! grep -qF 'CHANGELOG.md' "${readme}"; then
        fail "${readme} does not link to CHANGELOG.md"
        deployment_errors=1
    fi
    for command in \
        'codex plugin marketplace add .' \
        'codex plugin add story@story' \
        '/plugins install ./.kimi-code/plugins/story' \
        '/reload' \
        'dsh plugin --profile YOUR_PROFILE add ./.dsh/commands/story' \
        'dsh --profile YOUR_PROFILE --dump-config'; do
        if ! grep -qF "${command}" "${readme}"; then
            fail "${readme} omits router setup step: ${command}"
            deployment_errors=1
        fi
    done
    for shared_topic in \
        '/story-auto' \
        'STORY_LANG' \
        'STORY_HARNESSES' \
        'INVOLVE=low' \
        '.story/memory/' \
        'bash execs/update.sh --diff' \
        'bash execs/update.sh TAG_OR_BRANCH' \
        'bash execs/update.sh --harnesses claude' \
        'bash execs/update.sh --skill story-flow-status' \
        '--adopt' \
        '--force' \
        '--prune-retired' \
        '@misc{story2026' \
        'effort: medium'; do
        if ! grep -qF -- "${shared_topic}" "${readme}"; then
            fail "${readme} omits shared setup or update topic: ${shared_topic}"
            deployment_errors=1
        fi
    done
done
grep -qxF '## Citation' README.md || { fail 'README.md missing ## Citation heading'; deployment_errors=1; }
grep -qxF '## 引用' README.zh-CN.md || { fail 'README.zh-CN.md missing ## 引用 heading'; deployment_errors=1; }
for guide in docs/mds/story-workflow/writing-workflow-skills.md docs/mds/story-workflow/writing-workflow-skills.zh-CN.md; do
    guide_h3="$(sed -nE 's/^### (story-[a-z-]+)$/\1/p' "${guide}" | sort)"
    if [[ "${guide_h3}" != "${BASE}" ]]; then
        fail "${guide}: ### story-* skill headings differ from .agents/skills"
        deployment_errors=1
    fi
done
if [[ "$(sed -nE 's/^## (.+)$/\1/p' docs/mds/story-workflow/writing-workflow-skills.md)" != "$(printf '%s\n' 'The pipeline' 'Invoking the skills' 'The skills' 'Where everything is defined')" ]]; then
    fail 'docs/mds/story-workflow/writing-workflow-skills.md must keep the unified 4-section structure'
    deployment_errors=1
fi
if [[ "$(sed -nE 's/^## (.+)$/\1/p' docs/mds/story-workflow/writing-workflow-skills.zh-CN.md)" != "$(printf '%s\n' '流水线' '怎么调用' '各个 skill' '各处定义在哪')" ]]; then
    fail 'docs/mds/story-workflow/writing-workflow-skills.zh-CN.md must keep the unified 4-section structure'
    deployment_errors=1
fi
for ref_file in \
    .agents/skills/story-refs-curator/references/venue-tiers.md \
    .agents/skills/story-refs-curator/references/source-policy.md \
    .agents/skills/story-refs-curator/references/refs-index-template.md \
    .agents/skills/story-copy-editor/references/style-profile.md \
    .agents/skills/story-figs-designer/references/visual-standards.md \
    .agents/skills/story-figs-designer/references/html-svg-pipeline.md \
    .agents/skills/story-figs-designer/references/plot-kit.md \
    .agents/skills/story-figs-designer/references/studio-workflow.md \
    .agents/skills/story-tabs-builder/references/table-design.md; do
    [[ -f "${ref_file}" ]] || { fail "missing shared English reference: ${ref_file}"; deployment_errors=1; }
done
for fig_ref in visual-standards.md html-svg-pipeline.md plot-kit.md studio-workflow.md; do
    grep -qF "references/${fig_ref}" .agents/skills/story-figs-designer/SKILL.md || {
        fail ".agents/skills/story-figs-designer/SKILL.md does not point to references/${fig_ref}"
        deployment_errors=1
    }
done
grep -qF 'references/table-design.md' .agents/skills/story-tabs-builder/SKILL.md || {
    fail '.agents/skills/story-tabs-builder/SKILL.md does not point to references/table-design.md'
    deployment_errors=1
}
while IFS= read -r ref_path; do
    [[ -n "${ref_path}" ]] || continue
    ref_base="$(basename -- "${ref_path}")"
    if [[ ! "${ref_base}" =~ ^[a-z0-9]+(-[a-z0-9]+)*\.md$ ]]; then
        fail "${ref_path}: skill reference filename must be lowercase kebab-case English (no underscores or _zh)"
        deployment_errors=1
    fi
done < <(find .agents/skills -path '*/references/*.md' 2>/dev/null | sort)
stale_core_refs="$(grep -RInE --exclude-dir=.git --exclude-dir=wkdrs --exclude-dir=.story \
    '\b(memory_index|involve_common)\.sh\b' AGENTS.md README.md README.zh-CN.md .agents/ .github/CONTRIBUTING.md docs/mds/ 2>/dev/null || true)"
if [[ -n "${stale_core_refs}" ]]; then
    fail 'stale pre-unification hook-core script names remain in active docs/instructions:'
    printf '%s\n' "${stale_core_refs}" | sed 's/^/      /'
    deployment_errors=1
fi
(( deployment_errors == 0 )) && ok 'all router packages update by harness, tolerate older refs, and share one setup template; CHANGELOG.md carries dated entries and is linked from both READMEs'

section 'Harness entry points, shared hook cores, and all-9-harness configurations'
harness_errors=0
for path in \
    .agents/commands/story.md \
    .agents/commands/story-auto.md \
    .claude/commands/story.md \
    .cursor/commands/story.md \
    .qwen/commands/story.md \
    .pi/prompts/story.md \
    .claude/commands/story-auto.md \
    .cursor/commands/story-auto.md \
    .qwen/commands/story-auto.md \
    .pi/prompts/story-auto.md \
    .codex/plugins/story/skills/story-auto/SKILL.md \
    .kimi-code/plugins/story/skills/story/SKILL.md \
    .kimi-code/plugins/story/skills/story-auto/SKILL.md \
    .dsh/commands/story/lib/index.js \
    .pi/APPEND_SYSTEM.md; do
    [[ -f "${path}" ]] || { fail "missing harness entry point: ${path}"; harness_errors=1; }
done
for wrapper in \
    .claude/commands/story.md \
    .cursor/commands/story.md \
    .qwen/commands/story.md \
    .pi/prompts/story.md; do
    if [[ -f "${wrapper}" ]] && ! grep -qF '.agents/commands/story.md' "${wrapper}"; then
        fail "${wrapper} does not delegate to the shared .agents/commands/story.md router"
        harness_errors=1
    fi
done
for wrapper in \
    .claude/commands/story-auto.md \
    .cursor/commands/story-auto.md \
    .qwen/commands/story-auto.md \
    .pi/prompts/story-auto.md; do
    [[ -f "${wrapper}" ]] || continue
    if ! grep -qF '.agents/commands/story-auto.md' "${wrapper}" || \
       ! grep -qF 'explicit grant' "${wrapper}" || \
       ! grep -qF 'subagent' "${wrapper}" || \
       grep -qF 'is never started' "${wrapper}"; then
        fail "${wrapper} does not delegate to the shared .agents/commands/story-auto.md procedure, or drops its explicit-grant † rule"
        harness_errors=1
    fi
done
if [[ -f .claude/commands/story-auto.md ]] && \
   ! frontmatter_has_line .claude/commands/story-auto.md 'disable-model-invocation: true'; then
    fail '.claude/commands/story-auto.md must stay user-only (disable-model-invocation: true)'
    harness_errors=1
fi
for qcmd in .qwen/commands/story.md .qwen/commands/story-auto.md; do
    frontmatter_has_key "${qcmd}" 'argument-hint' || { fail "${qcmd} lacks argument-hint"; harness_errors=1; }
done
while IFS= read -r skill; do
    prompt=".pi/prompts/${skill}.md"
    if [[ ! -f "${prompt}" ]]; then
        fail "missing Pi prompt: ${prompt}"
        harness_errors=1
    elif ! frontmatter_has_key "${prompt}" 'argument-hint'; then
        fail "${prompt} lacks the per-skill argument-hint Pi reads from a prompt template"
        harness_errors=1
    fi
done <<< "${BASE}"

for cfg in .claude/settings.json .codex/hooks.json .cursor/hooks.json .dsh/hooks.json .pi/settings.json .qwen/settings.json \
           .agents/hooks.json .agents/skills.json .devin/hooks.v1.json .devin/config.json; do
    story_json_eval '' < "${cfg}" >/dev/null 2>&1 || { fail "invalid JSON: ${cfg}"; harness_errors=1; }
done

# Shared hook cores and cross-skill scripts under .agents/scripts/ (canonical 8-core + rekey/refs).
for core in json.awk json.sh shell_heredoc.sh commit_guard.sh bash_gate.sh involve.sh memory.sh model_id.sh rekey.sh refs.sh; do
    [[ -f ".agents/scripts/${core}" ]] || { fail "missing shared script: .agents/scripts/${core}"; harness_errors=1; }
done
for obsolete in .agents/scripts/*_core.sh .agents/scripts/*_common.sh .agents/scripts/*_index.sh; do
    [[ -e "${obsolete}" ]] && { fail "obsolete shared script must be removed: ${obsolete}"; harness_errors=1; }
done

# Verify all hook executables exist and source their canonical shared cores.
for root in .claude/hooks .codex/hooks .qwen/hooks .agy/hooks .devin/hooks; do
    for hook in story_commit_guard.sh story_involve_gate.sh story_memory.sh story_model_id.sh; do
        [[ -x "${root}/${hook}" ]] || { fail "missing or non-executable ${root}/${hook}"; harness_errors=1; }
    done
done
for root in .cursor/hooks .dsh/hooks .kimi-code/hooks; do
    for hook in story_commit_guard.sh story_memory.sh story_model_id.sh; do
        [[ -x "${root}/${hook}" ]] || { fail "missing or non-executable ${root}/${hook}"; harness_errors=1; }
    done
done
for hook in story_commit_guard.sh story_memory.sh story_model_id.sh; do
    [[ -x ".pi/extensions/story-hooks/${hook}" ]] || { fail "missing or non-executable .pi/extensions/story-hooks/${hook}"; harness_errors=1; }
done
for root in .agy/hooks .claude/hooks .codex/hooks .cursor/hooks .devin/hooks .dsh/hooks .kimi-code/hooks .pi/extensions/story-hooks .qwen/hooks; do
    grep -qF 'commit_guard.sh' "${root}/story_commit_guard.sh" || { fail "${root}/story_commit_guard.sh does not source .agents/scripts/commit_guard.sh"; harness_errors=1; }
    grep -qF 'memory.sh' "${root}/story_memory.sh" || { fail "${root}/story_memory.sh does not source .agents/scripts/memory.sh"; harness_errors=1; }
    grep -qF 'model_id.sh' "${root}/story_model_id.sh" || { fail "${root}/story_model_id.sh does not source .agents/scripts/model_id.sh"; harness_errors=1; }
done
for gate in .claude/hooks/story_bash_gate.sh .devin/hooks/story_bash_gate.sh; do
    [[ -x "${gate}" ]] || { fail "missing or non-executable ${gate}"; harness_errors=1; }
    grep -qF 'bash_gate.sh' "${gate}" || { fail "${gate} does not source .agents/scripts/bash_gate.sh"; harness_errors=1; }
done
for gate in .agy/hooks/story_involve_gate.sh .claude/hooks/story_involve_gate.sh .codex/hooks/story_involve_gate.sh .devin/hooks/story_involve_gate.sh .qwen/hooks/story_involve_gate.sh; do
    grep -qE '(involve\.sh|story_involve_level\.sh)' "${gate}" || { fail "${gate} does not source .agents/scripts/involve.sh"; harness_errors=1; }
    grep -qF 'story_involve_path_ok' "${gate}" || { fail "${gate} does not validate paths via story_involve_path_ok"; harness_errors=1; }
done
for helper in .claude/hooks/story_involve_level.sh .devin/hooks/story_involve_level.sh .devin/hooks/story_involve_record.sh; do
    [[ -x "${helper}" ]] || { fail "missing or non-executable ${helper}"; harness_errors=1; }
    grep -qE '(involve\.sh|story_involve_level\.sh)' "${helper}" || { fail "${helper} does not source .agents/scripts/involve.sh"; harness_errors=1; }
done
grep -qF 'self=".claude/hooks/story_model_id.sh"' .agents/scripts/model_id.sh || { fail '.agents/scripts/model_id.sh injects a Claude path its allow rule cannot match'; harness_errors=1; }
[[ -x .dsh/hooks/install.sh && -x .kimi-code/hooks/install.sh ]] || { fail 'DSH or Kimi global hook installer is not executable'; harness_errors=1; }

# Deep structural validation of ALL 9 harness registrations & settings (core Perl 5, zero Python).
if ! perl -MJSON::PP -e '
use strict;
use warnings;
use JSON::PP qw(decode_json);

my @errs;
sub req { my ($cond, $msg) = @_; push @errs, $msg unless $cond; }
sub slurp {
    my ($path) = @_;
    open my $fh, "<:raw", $path or die "cannot read $path: $!\n";
    local $/;
    my $data = <$fh>;
    close $fh;
    return $data;
}
sub load_json { return decode_json(slurp($_[0])); }
sub has_match {
    my ($groups, $matcher, $needle) = @_;
    for my $g (@{ $groups || [] }) {
        next unless ref($g) eq "HASH" && ($g->{matcher} // "") eq $matcher;
        for my $h (@{ $g->{hooks} || [] }) {
            return 1 if ref($h) eq "HASH" && index(($h->{command} // ""), $needle) >= 0;
        }
    }
    return 0;
}
sub collect_cmds {
    my ($groups) = @_;
    my @out;
    for my $g (@{ $groups || [] }) {
        next unless ref($g) eq "HASH";
        for my $h (@{ $g->{hooks} || [] }) {
            push @out, ($h->{command} // "") if ref($h) eq "HASH";
        }
    }
    return @out;
}
sub any_in {
    my ($needle, @list) = @_;
    for my $item (@list) { return 1 if index($item, $needle) >= 0; }
    return 0;
}
sub contains_exact {
    my ($want, $arr) = @_;
    for my $item (@{ $arr || [] }) { return 1 if defined($item) && !ref($item) && $item eq $want; }
    return 0;
}
sub is_json_false {
    my ($v) = @_;
    return defined($v) && JSON::PP::is_bool($v) && !$v;
}

# 1. Antigravity (.agents/hooks.json + .agents/skills.json)
my $agy = load_json(".agents/hooks.json");
my @ss_cmds = map { $_->{command} // "" } @{ $agy->{"story-session-init"}{SessionStart} || [] };
req(any_in("../.agy/hooks/story_model_id.sh", @ss_cmds), ".agents/hooks.json missing story_model_id.sh in SessionStart");
req(any_in("../.agy/hooks/story_memory.sh", @ss_cmds), ".agents/hooks.json missing story_memory.sh in SessionStart");
req(has_match($agy->{"story-commit-guard"}{PreToolUse}, "run_command", "../.agy/hooks/story_commit_guard.sh"),
    ".agents/hooks.json missing run_command matcher for story_commit_guard.sh");
req(has_match($agy->{"story-involve-gate"}{PreToolUse}, "write_file|edit_file|write_to_file|replace_file_content|multi_replace_file_content", "../.agy/hooks/story_involve_gate.sh"),
    ".agents/hooks.json missing CLI+IDE file matcher for story_involve_gate.sh");
my $agy_skills_raw = slurp(".agents/skills.json");
req(index($agy_skills_raw, ".agy/skills") >= 0, ".agents/skills.json does not register .agy/skills");

# 2. Claude Code (.claude/settings.json)
my $cl = load_json(".claude/settings.json");
my $cl_allow = $cl->{permissions}{allow} || [];
for my $rule (
    "Bash(bash .claude/hooks/story_model_id.sh --resolve:*)",
    "Bash(bash .claude/skills/story-flow-status/scripts/scan.sh)",
    "Bash(bash .claude/skills/story-flow-status/scripts/scan.sh:*)",
) {
    req(contains_exact($rule, $cl_allow), ".claude/settings.json permissions.allow missing: $rule");
}
my $cl_pre = $cl->{hooks}{PreToolUse} || [];
my @cl_ss_cmds = collect_cmds($cl->{hooks}{SessionStart});
my @cl_sub_cmds = collect_cmds($cl->{hooks}{SubagentStart});
req(has_match($cl_pre, "Edit|Write|NotebookEdit", ".claude/hooks/story_involve_gate.sh"), ".claude/settings.json missing story_involve_gate.sh");
req(has_match($cl_pre, "Bash", ".claude/hooks/story_commit_guard.sh"), ".claude/settings.json missing story_commit_guard.sh");
req(has_match($cl_pre, "Bash", ".claude/hooks/story_bash_gate.sh"), ".claude/settings.json missing story_bash_gate.sh");
req(any_in(".claude/hooks/story_model_id.sh", @cl_ss_cmds), ".claude/settings.json missing story_model_id.sh");
req(any_in(".claude/hooks/story_memory.sh", @cl_ss_cmds), ".claude/settings.json missing story_memory.sh");
req(any_in(".claude/hooks/story_model_id.sh --subagent", @cl_sub_cmds), ".claude/settings.json missing SubagentStart story_model_id.sh --subagent");
req(any_in(".claude/hooks/story_memory.sh --subagent", @cl_sub_cmds), ".claude/settings.json missing SubagentStart story_memory.sh --subagent");

# 3. Codex (.codex/hooks.json) — both SessionStart hooks must be in un-matched group(s) so /clear fires both
my $cx = load_json(".codex/hooks.json")->{hooks} || {};
req(has_match($cx->{PreToolUse}, "Bash", ".codex/hooks/story_commit_guard.sh"), ".codex/hooks.json missing Bash story_commit_guard.sh");
req(has_match($cx->{PermissionRequest}, "apply_patch", ".codex/hooks/story_involve_gate.sh"), ".codex/hooks.json missing apply_patch story_involve_gate.sh");
my @cx_unmatched_ss;
for my $g (@{ $cx->{SessionStart} || [] }) {
    next unless ref($g) eq "HASH" && !($g->{matcher} // "");
    for my $h (@{ $g->{hooks} || [] }) {
        push @cx_unmatched_ss, ($h->{command} // "") if ref($h) eq "HASH";
    }
}
req(any_in(".codex/hooks/story_model_id.sh", @cx_unmatched_ss), ".codex/hooks.json must register story_model_id.sh in an un-matched SessionStart group");
req(any_in(".codex/hooks/story_memory.sh", @cx_unmatched_ss), ".codex/hooks.json must register story_memory.sh in an un-matched SessionStart group");

# 4. Cursor (.cursor/hooks.json)
my $cu = load_json(".cursor/hooks.json")->{hooks} || {};
my @cu_bse = map { $_->{command} // "" } @{ $cu->{beforeShellExecution} || [] };
my @cu_ss = map { $_->{command} // "" } @{ $cu->{sessionStart} || [] };
req(any_in("story_commit_guard.sh", @cu_bse), ".cursor/hooks.json missing story_commit_guard.sh");
req(any_in("story_model_id.sh", @cu_ss), ".cursor/hooks.json missing story_model_id.sh");
req(any_in("story_memory.sh", @cu_ss), ".cursor/hooks.json missing story_memory.sh");

# 5. Devin (.devin/hooks.v1.json + .devin/config.json)
my $dv = load_json(".devin/hooks.v1.json");
my $dv_pre = $dv->{PreToolUse} || [];
my @dv_ss_cmds = collect_cmds($dv->{SessionStart});
my @dv_ups_cmds = collect_cmds($dv->{UserPromptSubmit});
req(has_match($dv_pre, "^exec\$", ".devin/hooks/story_commit_guard.sh"), ".devin/hooks.v1.json missing ^exec\$ story_commit_guard.sh");
req(has_match($dv_pre, "^exec\$", ".devin/hooks/story_bash_gate.sh"), ".devin/hooks.v1.json missing ^exec\$ story_bash_gate.sh");
req(has_match($dv_pre, "^(edit|write|notebook_edit)\$", ".devin/hooks/story_involve_gate.sh"), ".devin/hooks.v1.json missing anchored edit matcher for story_involve_gate.sh");
req(any_in(".devin/hooks/story_involve_record.sh", @dv_ups_cmds), ".devin/hooks.v1.json missing UserPromptSubmit story_involve_record.sh");
req(any_in(".devin/hooks/story_model_id.sh", @dv_ss_cmds), ".devin/hooks.v1.json missing story_model_id.sh");
req(any_in(".devin/hooks/story_memory.sh", @dv_ss_cmds), ".devin/hooks.v1.json missing story_memory.sh");
my $dv_cfg = load_json(".devin/config.json");
for my $k ("claude", "codex", "cursor") {
    my $disabled = 0;
    if (ref($dv_cfg->{imports}) eq "HASH" && is_json_false($dv_cfg->{imports}{$k})) {
        $disabled = 1;
    } elsif (is_json_false($dv_cfg->{$k})) {
        $disabled = 1;
    } else {
        for my $v (values %$dv_cfg) {
            if (ref($v) eq "HASH" && is_json_false($v->{$k})) { $disabled = 1; last; }
        }
    }
    req($disabled, ".devin/config.json does not disable $k import");
}

# 6. DSH (.dsh/hooks.json)
my $dsh = load_json(".dsh/hooks.json")->{hooks} || {};
my @dsh_ss_cmds = collect_cmds($dsh->{SessionStart});
req(any_in(".dsh/hooks/story_model_id.sh", @dsh_ss_cmds), ".dsh/hooks.json missing story_model_id.sh");
req(any_in(".dsh/hooks/story_memory.sh", @dsh_ss_cmds), ".dsh/hooks.json missing story_memory.sh");
req(has_match($dsh->{PreToolUse}, "bash", ".dsh/hooks/story_commit_guard.sh"), ".dsh/hooks.json missing bash story_commit_guard.sh");

# 7. Pi (.pi/settings.json)
my $pi = load_json(".pi/settings.json");
req(contains_exact("!**/.agents/skills/**", $pi->{skills}), ".pi/settings.json missing !**/.agents/skills/**");
req(is_json_false($pi->{enableSkillCommands}), ".pi/settings.json must set enableSkillCommands: false");

# 8. Qwen Code (.qwen/settings.json)
my $qw = load_json(".qwen/settings.json");
my $qw_allow = $qw->{permissions}{allow} || [];
for my $rule (
    "Bash(bash .qwen/hooks/story_model_id.sh --resolve *)",
    "Bash(bash .qwen/skills/story-flow-status/scripts/scan.sh)",
    "Bash(bash .qwen/skills/story-flow-status/scripts/scan.sh *)",
) {
    req(contains_exact($rule, $qw_allow), ".qwen/settings.json permissions.allow missing: $rule");
}
my $qw_pre = $qw->{hooks}{PreToolUse} || [];
my @qw_ss_cmds = collect_cmds($qw->{hooks}{SessionStart});
req(has_match($qw_pre, "^(edit|write_file|notebook_edit)\$", ".qwen/hooks/story_involve_gate.sh"), ".qwen/settings.json missing anchored edit matcher for story_involve_gate.sh");
req(has_match($qw_pre, "^run_shell_command\$", ".qwen/hooks/story_commit_guard.sh"), ".qwen/settings.json missing anchored run_shell_command matcher for story_commit_guard.sh");
req(any_in(".qwen/hooks/story_model_id.sh", @qw_ss_cmds), ".qwen/settings.json missing story_model_id.sh");
req(any_in(".qwen/hooks/story_memory.sh", @qw_ss_cmds), ".qwen/settings.json missing story_memory.sh");

# 9. Kimi Code (.kimi-code/hooks.example.toml) — parse [[hooks]] blocks without Python
my @km_hooks;
my $cur;
for my $line (split /\r?\n/, slurp(".kimi-code/hooks.example.toml")) {
    $line =~ s/^\s+|\s+$//g;
    next if $line eq "" || $line =~ /^#/;
    if ($line eq "[[hooks]]") {
        $cur = {};
        push @km_hooks, $cur;
        next;
    }
    next unless $cur;
    if ($line =~ /^([A-Za-z0-9_]+)\s*=\s*"([^"]*)"/) {
        $cur->{$1} = $2;
    } elsif ($line =~ /^([A-Za-z0-9_]+)\s*=\s*([0-9]+)/) {
        $cur->{$1} = $2 + 0;
    }
}
req((grep { ($_->{event} // "") eq "UserPromptSubmit" && ($_->{command} // "") eq ".kimi-code/hooks/story_model_id.sh" } @km_hooks),
    ".kimi-code/hooks.example.toml missing UserPromptSubmit story_model_id.sh");
req((grep { ($_->{event} // "") eq "UserPromptSubmit" && ($_->{command} // "") eq ".kimi-code/hooks/story_memory.sh" } @km_hooks),
    ".kimi-code/hooks.example.toml missing UserPromptSubmit story_memory.sh");
req((grep { ($_->{event} // "") eq "PreToolUse" && ($_->{matcher} // "") eq "Bash" && ($_->{command} // "") eq ".kimi-code/hooks/story_commit_guard.sh" && ($_->{timeout} // 0) >= 30 } @km_hooks),
    ".kimi-code/hooks.example.toml missing PreToolUse/Bash story_commit_guard.sh with timeout >= 30");

if (@errs) {
    print "$_\n" for @errs;
    exit 1;
}
'
then
    fail 'one or more harness registration configs failed structural validation'
    harness_errors=1
fi

# DSH composition patch + Pi TypeScript extension wiring.
[[ -f .dsh/cordis.patch.yml ]] || { fail 'missing DSH composition patch'; harness_errors=1; }
grep -qF '@deepseek-ai/dsh-hooks-claude-code' .dsh/cordis.patch.yml || { fail '.dsh/cordis.patch.yml lacks @deepseek-ai/dsh-hooks-claude-code'; harness_errors=1; }
grep -qF './.dsh/hooks.json' .dsh/cordis.patch.yml || { fail '.dsh/cordis.patch.yml lacks ./.dsh/hooks.json'; harness_errors=1; }
[[ -f .pi/extensions/story-hooks/index.ts ]] || { fail 'missing Pi session-context extension'; harness_errors=1; }
for needle in '"tool_call"' 'story_commit_guard.sh' 'story_memory.sh' 'story_model_id.sh' 'ctx.cwd' 'GUARD_PRECHECK' 'GUARD_TIMEOUT_MS' 'modelPending' 'memoryPending'; do
    grep -qF "${needle}" .pi/extensions/story-hooks/index.ts || {
        fail ".pi/extensions/story-hooks/index.ts missing ${needle}"
        harness_errors=1
    }
done
for agent_name in story-auditor story-collector story-implementer; do
    agent_file=".pi/agents/${agent_name}.md"
    if [[ ! -f "${agent_file}" ]]; then
        fail "missing Pi agent: ${agent_file}"
        harness_errors=1
    elif ! frontmatter_has_line "${agent_file}" "name: ${agent_name}"; then
        fail "${agent_file} missing frontmatter name: ${agent_name}"
        harness_errors=1
    fi
done
for ext_file in \
    .pi/extensions/story-permission-gate.ts \
    .pi/extensions/story-questionnaire.ts \
    .pi/extensions/story-plan-mode/index.ts \
    .pi/extensions/story-plan-mode/utils.ts \
    .pi/extensions/story-subagent/agents.ts \
    .pi/extensions/story-subagent/index.ts \
    .pi/extensions/story-subagent/process-lifecycle.ts; do
    [[ -f "${ext_file}" ]] || { fail "missing Pi extension file: ${ext_file}"; harness_errors=1; }
done
if [[ -f .pi/extensions/story-permission-gate.ts ]]; then
    grep -qF -- '-[a-z]*r|--recursive' .pi/extensions/story-permission-gate.ts || {
        fail '.pi/extensions/story-permission-gate.ts missing tightened rm -r flag regex'
        harness_errors=1
    }
fi
if [[ -f .pi/extensions/story-questionnaire.ts ]]; then
    grep -qF '"story_questionnaire"' .pi/extensions/story-questionnaire.ts || {
        fail '.pi/extensions/story-questionnaire.ts missing story_questionnaire tool name'
        harness_errors=1
    }
fi
if [[ -f .pi/extensions/story-plan-mode/index.ts ]]; then
    for needle in 'STORY_PI_PLAN_MODE' '"story_subagent"' '"story-plan"' 'wasPlanMode'; do
        grep -qF "${needle}" .pi/extensions/story-plan-mode/index.ts || {
            fail ".pi/extensions/story-plan-mode/index.ts missing ${needle}"
            harness_errors=1
        }
    done
fi
if [[ -f .pi/extensions/story-subagent/index.ts ]]; then
    for needle in '"story_subagent"' 'STORY_PI_PLAN_MODE' 'truncateParallelOutput'; do
        grep -qF "${needle}" .pi/extensions/story-subagent/index.ts || {
            fail ".pi/extensions/story-subagent/index.ts missing ${needle}"
            harness_errors=1
        }
    done
fi

# Antigravity and Devin router wrappers + Devin explicit-only wrappers.
devin_user_only() {
    awk '
        NR == 1 { next }
        /^---[[:space:]]*$/ { exit }
        /^triggers:[[:space:]]*\[[[:space:]]*user[[:space:]]*\][[:space:]]*$/ { ok = 1; exit }
        /^triggers:[[:space:]]*$/ { in_t = 1; next }
        in_t && /^[[:space:]]*-[[:space:]]*user[[:space:]]*$/ { ok = 1; exit }
        in_t && /^[^[:space:]]/ { in_t = 0 }
        END { exit !ok }
    ' "$1" 2>/dev/null
}
frontmatter_description() {
    LC_ALL=C awk '
        { sub(/\r$/, "") }
        NR == 1 { if ($0 !~ /^---[[:space:]]*$/) exit 1; next }
        /^---[[:space:]]*$/ { exit }
        !in_desc && /^description:[[:space:]]*/ {
            val = $0
            sub(/^description:[[:space:]]*/, "", val)
            if (val ~ /^[>|][-+]?[[:space:]]*$/) {
                in_desc = 1
                next
            }
            out = val
            exit
        }
        in_desc {
            if ($0 ~ /^[[:space:]]+/) {
                line = $0
                sub(/^[[:space:]]+/, "", line)
                out = (out == "" ? line : out " " line)
                next
            }
            exit
        }
        END {
            if (out == "") exit 1
            print out
        }
    ' "$1" 2>/dev/null
}
for w in .agy/skills/story .agy/skills/story-auto .devin/skills/story .devin/skills/story-auto; do
    grep -qF ".agents/commands/${w##*/}.md" "${w}/SKILL.md" 2>/dev/null || { fail "${w}/SKILL.md does not point at .agents/commands/${w##*/}.md"; harness_errors=1; }
done
for w in .agy/skills/story .agy/skills/story-auto; do
    grep -qF 'disable-model-invocation: true' "${w}/SKILL.md" 2>/dev/null || { fail "${w}/SKILL.md lacks disable-model-invocation: true"; harness_errors=1; }
done
for w in .agy/skills/story-auto .devin/skills/story-auto; do
    if ! grep -qF 'explicit grant' "${w}/SKILL.md" 2>/dev/null || \
       ! grep -qF 'subagent' "${w}/SKILL.md" 2>/dev/null || \
       grep -qF 'is never started' "${w}/SKILL.md" 2>/dev/null; then
        fail "${w}/SKILL.md drops the explicit-grant † rule"
        harness_errors=1
    fi
done
for w in .devin/skills/story .devin/skills/story-auto; do
    devin_user_only "${w}/SKILL.md" || { fail "${w}/SKILL.md lacks triggers: [user]"; harness_errors=1; }
done
grep -qF 'note_agy_hooks' execs/update.sh || { fail "execs/update.sh lacks note_agy_hooks"; harness_errors=1; }
while IFS= read -r skill; do
    [[ -n "${skill}" ]] || continue
    has=false; [[ -f ".devin/skills/${skill}/SKILL.md" ]] && has=true
    want=false; grep -qxF "${skill}" <<< "${SLASH_ONLY}" && want=true
    if [[ "${has}" != "${want}" ]]; then
        fail ".devin/skills/${skill}: a user-only wrapper exists exactly for the slash-only skills"
        harness_errors=1
    elif [[ "${has}" == true ]]; then
        grep -qF ".agents/skills/${skill}/SKILL.md" ".devin/skills/${skill}/SKILL.md" || {
            fail ".devin/skills/${skill}/SKILL.md does not read .agents/skills/${skill}/SKILL.md"
            harness_errors=1
        }
        devin_user_only ".devin/skills/${skill}/SKILL.md" || {
            fail ".devin/skills/${skill}/SKILL.md lacks triggers: [user]"
            harness_errors=1
        }
        neutral_desc="$(frontmatter_description ".agents/skills/${skill}/SKILL.md" || true)"
        devin_desc="$(frontmatter_description ".devin/skills/${skill}/SKILL.md" || true)"
        if [[ -z "${neutral_desc}" || "${devin_desc}" != "${neutral_desc}" ]]; then
            fail ".devin/skills/${skill}/SKILL.md description drifted from .agents/skills/${skill}/SKILL.md"
            harness_errors=1
        fi
    fi
done <<< "${BASE}"

(( harness_errors == 0 )) && ok 'all nine harnesses have valid entry points, registrations, and shared hook cores'

section 'Project memory hooks'
memory_errors=0
MEMORY_HOOKS=(
    .claude/hooks/story_memory.sh
    .codex/hooks/story_memory.sh
    .cursor/hooks/story_memory.sh
    .dsh/hooks/story_memory.sh
    .kimi-code/hooks/story_memory.sh
    .pi/extensions/story-hooks/story_memory.sh
    .qwen/hooks/story_memory.sh
    .agy/hooks/story_memory.sh
    .devin/hooks/story_memory.sh
)
for f in .agents/scripts/memory.sh "${CONVENTIONS}"; do
    grep -qF ' · ' "${f}" 2>/dev/null || \
        { fail "${f} no longer carries the memory index separator ' · '"; memory_errors=1; }
done
{ grep -qF -- '-v-180d' .agents/scripts/memory.sh && grep -qF '180 days ago' .agents/scripts/memory.sh; } || \
    { fail '.agents/scripts/memory.sh lost a spelling of the 180-day cutoff (-v-180d / 180 days ago)'; memory_errors=1; }
grep -qF 'f["type"] == "env"' .agents/scripts/memory.sh || \
    { fail '.agents/scripts/memory.sh no longer gates the stale mark on the literal type env'; memory_errors=1; }
grep -qF '180 days' "${CONVENTIONS}" || \
    { fail 'conventions §10 no longer states the 180-day aging window'; memory_errors=1; }

memory_fixture="$(mktemp -d)"
CLEANUP_DIRS+=("${memory_fixture}")
mkdir -p "${memory_fixture}/.story/memory/local" "${memory_fixture}/.story/memory/00_dir.md"
ln -s /nonexistent/broken-target "${memory_fixture}/.story/memory/01_broken.md"
mkdir -p "${memory_fixture}/.agents" && cp -R .agents/scripts "${memory_fixture}/.agents/"
printf -- '---\ntype: env\nscope: machine:box\nsummary: biber is missing here\nverified: 2025-01-01\n---\nbody\n' > "${memory_fixture}/.story/memory/old-biber.md"
printf -- '---\ntype: insight\nscope: milestone:proposal\nsummary: table IDs outlast row numbers\nverified: 2025-01-01\n---\nbody\n' > "${memory_fixture}/.story/memory/table-ids.md"
printf -- '---\ntype: deadend\nscope: global\nsummary: a per-paper chapter order failed the mock examination\nverified: 2026-03-01\n---\nbody\n' > "${memory_fixture}/.story/memory/paper-order.md"
printf -- '---\ntype: env\nscope: global\nsummary: latexmk runs xelatex here\nverified: "%s"\n---\nbody\n' "$(date +%Y-%m-%d)" > "${memory_fixture}/.story/memory/quoted-date.md"
printf -- '---\r\ntype: insight\r\nscope: global\r\nsummary: crlf parses cleanly\r\nverified: 2026-04-01\r\n---\r\nbody\r\n' > "${memory_fixture}/.story/memory/crlf-entry.md"
printf -- '---\ntype: pref\nscope: global\nverified: 2026-09-01\n---\n\nThe first body line stands in.\n' > "${memory_fixture}/.story/memory/local/legacy.md"
printf -- '# Project Memory — index\n\n---\ntype: env\nscope: global\nsummary: a hand-kept line\n---\n\n- env · global · 2020-01-01 · [gone](gone.md) — a hand-kept line\n' > "${memory_fixture}/.story/memory/MEMORY.md"
memory_reference=""
for f in "${MEMORY_HOOKS[@]}"; do
    mkdir -p "${memory_fixture}/$(dirname "${f}")"
    cp "${f}" "${memory_fixture}/${f}"
    listed="$(bash "${memory_fixture}/${f}" --list </dev/null 2>/dev/null)"
    newest="$(sed -n '/^Shared (\.story\/memory\/):$/{n;p;q;}' <<< "${listed}")"
    if [[ "$(grep -c '^- ' <<< "${listed}")" != 6 || "$(grep -c '\[stale:' <<< "${listed}")" != 1 || \
          "${newest}" != *"[quoted-date](quoted-date.md)"* || "${newest}" == *"[stale:"* || \
          "${listed}" != *"— The first body line stands in."* || "${listed}" == *"a hand-kept line"* || \
          "${listed}" != *"crlf parses cleanly"* || "${listed}" == *$'\r'* ]]; then
        fail "${f} --list does not index the fixture store (6 lines, 1 stale mark, newest shared first, legacy summary fallback, dir/broken-symlink tolerated, CRLF stripped cleanly, MEMORY.md ignored):"
        printf '%s\n' "${listed:-<nothing>}" | sed 's/^/      /'
        memory_errors=1
    elif [[ -z "${memory_reference}" ]]; then
        memory_reference="${listed}"
    elif [[ "${listed}" != "${memory_reference}" ]]; then
        fail "${f} --list prints a different index from ${MEMORY_HOOKS[0]}:"
        diff <(printf '%s\n' "${memory_reference}") <(printf '%s\n' "${listed}") | sed 's/^/      /'
        memory_errors=1
    fi
done
rm -rf "${memory_fixture}/.story/memory/local"
for f in "${MEMORY_HOOKS[@]}"; do
    status=0
    out="$(bash "${memory_fixture}/${f}" <<< '{}' 2>/dev/null)" || status=$?
    case "${f}" in
        .cursor/*) shape='additional_context' ;;
        .agy/*) shape='injectSteps.0.systemMessage.systemMessage' ;;
        .kimi-code/*|.pi/*) shape='text' ;;
        *) shape='hookSpecificOutput.additionalContext' ;;
    esac
    if (( status != 0 )); then
        fail "${f} exits ${status} when local/ is absent"
        memory_errors=1
    elif [[ "${shape}" == text ]]; then
        [[ "${out}" == "STORY project memory"* && "${out}" == *"table IDs outlast row numbers"* ]] || \
            { fail "${f} does not print the index as plain text starting 'STORY project memory'"; memory_errors=1; }
    elif ! story_json_eval 'v = at(r, a(1)); if (type(v) != "string" || index(val(v), "table IDs outlast row numbers") == 0) exit 1' "${shape}" <<< "${out}" >/dev/null 2>&1; then
        fail "${f} does not print JSON carrying the index in ${shape}"
        memory_errors=1
    fi
done
rm -rf "${memory_fixture}"
(( memory_errors == 0 )) && ok "all ${#MEMORY_HOOKS[@]} memory hooks build the same index from .agents/scripts/memory.sh (tolerating dirs/broken symlinks, stripping CRLF, marking aged env stale)"

# Upstream template memory cleanliness check (applies in the STORY template repo
# and forks alike, detected via .github/scripts/port.sh).
section 'Upstream memory store ships as its template'
if [[ -f .github/scripts/port.sh ]]; then
    shipped_memory="$(git ls-files -z --cached --others --exclude-standard -- .story/memory | while IFS= read -r -d '' rel; do
        [[ -e "${rel}" || -L "${rel}" ]] && printf '%s\n' "${rel}"
    done)"
    if [[ "${shipped_memory}" == '.story/memory/.gitkeep' ]]; then
        ok '.story/memory/ ships only the .gitkeep the template tracks'
    else
        fail ".story/memory/ would ship more than .gitkeep; STORY's own memories belong under the git-ignored .story/memory/local/:"
        diff <(printf '%s\n' '.story/memory/.gitkeep') <(printf '%s\n' "${shipped_memory}") | sed 's/^/      /'
    fi
else
    ok 'skipped outside the STORY template repository: a thesis versions its own memories'
fi

section 'Cursor rule mirrors AGENTS.md'
CURSOR_RULE=".cursor/rules/agent-instructions.mdc"
if diff AGENTS.md <(tail -n +6 "${CURSOR_RULE}") >/dev/null; then
    ok "${CURSOR_RULE} matches the AGENTS.md body"
else
    fail "${CURSOR_RULE} has drifted from AGENTS.md:"
    diff AGENTS.md <(tail -n +6 "${CURSOR_RULE}") | sed 's/^/      /'
fi

section 'Chinese editions'
markdown_errors=0
ZH_PAIRS=(
    "README.md|README.zh-CN.md"
    "docs/mds/story-workflow/writing-workflow-skills.md|docs/mds/story-workflow/writing-workflow-skills.zh-CN.md"
    "degree/committee.md|degree/committee.zh-CN.md"
    "degree/requirements.md|degree/requirements.zh-CN.md"
)
ZH_ALLOWED=""
for pair in "${ZH_PAIRS[@]}"; do
    for half in "${pair%%|*}" "${pair#*|}"; do
        [[ -f "${half}" ]] || { fail "${half} is missing; ${pair%%|*} ships as an en/zh pair"; markdown_errors=1; }
    done
    ZH_ALLOWED="${ZH_ALLOWED}./${pair#*|}"$'\n'
done
while IFS= read -r path; do
    if ! grep -qxF -- "${path}" <<<"${ZH_ALLOWED}"; then
        fail "${path}: STORY ships no Chinese edition of this file; the English one is the only copy"
        markdown_errors=1
    fi
done < <(find . \( -path './.git' -o -path './wkdrs' -o -path './notes' -o -path './miles' -o -path './tasks' -o -path './mates' -o -path './.story/memory' \) -prune \
    -o \( -type f -o -type l \) \( -name '*.zh-CN.md' -o -name '*_zh.md' \) -print | sort)
while IFS= read -r path; do
    fail "${path}: SKILL.md has no Chinese edition; a Chinese run reads SKILL.md and replies in Chinese"
    markdown_errors=1
done < <(find "${ROOTS[@]}" .agy/skills .codex/skills .codex/plugins .devin/skills .kimi-code/plugins -name SKILL_zh.md | sort)
(( markdown_errors == 0 )) && ok "${#ZH_PAIRS[@]} en/zh pairs ship; no other Chinese edition or SKILL_zh.md is present (CHANGELOG.md is English-only)"

spec_errors=0
for spec in human-writing-guide memory_spec model_id_spec; do
    spec_path="docs/mds/story-workflow/${spec}.md"
    if [[ -e "${spec_path}" || -L "${spec_path}" ]]; then
        fail "${spec_path} is back; the conventions absorbed it, so change the section that did instead"
        spec_errors=1
    fi
done
(( spec_errors == 0 )) && ok 'the human-writing guide, memory spec, and model-id spec stay folded into the conventions'
spec_links="$(grep -RInE --exclude-dir=.git --exclude-dir=wkdrs --exclude-dir=notes --exclude-dir=miles \
    --exclude-dir=tasks --exclude-dir=mates --exclude-dir=manus --exclude-dir=.story \
    '(human-writing-guide|memory_spec|model_id_spec)(\.zh-CN)?\.md' . 2>/dev/null |
    grep -vE '^\./(\.github/scripts/check_consistency\.sh|execs/update\.sh):' || true)"
if [[ -n "${spec_links}" ]]; then
    fail 'a file still points at a retired workflow spec; cite the conventions section that absorbed it:'
    printf '%s\n' "${spec_links}" | sed 's/^/      /'
else
    ok 'no file points at the retired human-writing guide, memory spec, or model-id spec'
fi

section 'Scripts, tests layout, and repository layout'
script_errors=0
while IFS= read -r script; do
    bash -n "${script}" || { fail "bash syntax: ${script}"; script_errors=1; }
done < <(find -L execs .agents/scripts .agents/skills .agy/hooks .claude/hooks .codex/hooks .cursor/hooks .devin/hooks .dsh/hooks .kimi-code/hooks .pi/extensions/story-hooks .qwen/hooks .github/scripts -type f -name '*.sh' | sort)
bash -n .github/hooks/pre-push || { fail 'bash syntax: .github/hooks/pre-push'; script_errors=1; }
perl -c .github/scripts/port/port.pl >/dev/null 2>&1 || { fail 'perl syntax: .github/scripts/port/port.pl'; script_errors=1; }
for pl_script in \
    .agents/skills/story-clms-auditor/scripts/audit_inputs.pl \
    .agents/skills/story-cite-auditor/scripts/cite_check.pl \
    .agents/skills/story-copy-editor/scripts/check_conservation.pl \
    .agents/skills/story-copy-editor/scripts/style_metrics.pl \
    .agents/skills/story-figs-designer/scripts/audit_figs.pl \
    .agents/skills/story-figs-designer/scripts/fig_render.pl \
    .agents/skills/story-figs-designer/scripts/fig_check.pl; do
    [[ -x "${pl_script}" ]] || { fail "missing or non-executable Perl helper: ${pl_script}"; script_errors=1; continue; }
    perl -c "${pl_script}" >/dev/null 2>&1 || { fail "perl syntax: ${pl_script}"; script_errors=1; }
done
while IFS= read -r pl_test; do
    perl -c "${pl_test}" >/dev/null 2>&1 || { fail "perl syntax: ${pl_test}"; script_errors=1; }
done < <(find .github/scripts/tests -type f -name '*.pl' | sort)
py_files="$(find . \( -path './.git' -o -path './wkdrs' -o -path './manus/figs/srcs' \) -prune -o -name '*.py' -print)"
if [[ -n "${py_files}" ]]; then
    fail "STORY ships zero Python scripts; found: ${py_files}"
    script_errors=1
fi
[[ -f .github/scripts/port/port.conf ]] || { fail 'missing .github/scripts/port/port.conf'; script_errors=1; }
for tree in claude cursor dsh kimi-code pi qwen; do
    [[ -f ".github/scripts/port/${tree}.rules" ]] || { fail "missing .github/scripts/port/${tree}.rules"; script_errors=1; }
done
for script in execs/run.sh execs/update.sh execs/scpts/import.sh execs/scpts/lint.sh execs/scpts/fmt.sh .github/scripts/check_all.sh .github/scripts/check_consistency.sh .github/scripts/port.sh .github/scripts/port/port.pl .github/hooks/pre-push; do
    [[ -x "${script}" ]] || { fail "non-executable entrypoint: ${script}"; script_errors=1; }
done
for test_sh in .github/scripts/tests/test_*.sh; do
    [[ -x "${test_sh}" ]] || { fail "non-executable test suite: ${test_sh}"; script_errors=1; }
done
for mjs in dsh-router json plan-mode story-hooks subagent; do
    [[ -f ".github/scripts/tests/${mjs}.test.mjs" ]] || { fail "missing Node test suite: .github/scripts/tests/${mjs}.test.mjs"; script_errors=1; }
done
for stray in .github/scripts/test_*.sh .github/scripts/*.test.mjs; do
    [[ -e "${stray}" ]] && { fail "test file belongs under .github/scripts/tests/: ${stray}"; script_errors=1; }
done
scpts_actual="$(find execs/scpts -mindepth 1 -maxdepth 1 -type f -exec basename {} \; | sort | tr '\n' ' ')"
if [[ "${scpts_actual}" != "fmt.sh import.sh inputs.sh lint.sh " ]]; then
    fail "execs/scpts/ must contain strictly the 4 scripts (fmt.sh import.sh inputs.sh lint.sh), found: ${scpts_actual}"
    script_errors=1
fi
grep -qF 'inputs.sh' execs/scpts/lint.sh || { fail 'execs/scpts/lint.sh does not source execs/scpts/inputs.sh'; script_errors=1; }
grep -qF 'execs/scpts/inputs.sh' .agents/skills/story-flow-status/scripts/scan.sh || { fail 'scan.sh does not source execs/scpts/inputs.sh'; script_errors=1; }
(( script_errors == 0 )) && ok 'shell scripts parse, managed entrypoints and .github/scripts/tests/ suites are executable, execs/scpts/ holds strictly 4 scripts, and lint.sh/scan.sh share inputs.sh'

# Status scan ledger counts and visible \todo parity with inputs.sh.
scan_fixture="$(mktemp -d)"
CLEANUP_DIRS+=("${scan_fixture}")
mkdir -p "${scan_fixture}/degree" "${scan_fixture}/notes" "${scan_fixture}/manus"
mkdir -p "${scan_fixture}/execs/scpts"
cp execs/scpts/inputs.sh "${scan_fixture}/execs/scpts/"
printf '%s\n' '# Claims' '' '## Ledger' '' \
    '| ID | Claim | Contribution | Source | Status |' \
    '|---|---|---|---|---|' \
    '| C001 | Accuracy improves by 2 points | K1 | `mates/a.csv` | verified |' \
    '| C002 | The error \|e\| stays below 0.1 | K1 | manus/chaps/03_results.tex | drafted |' \
    '| C003 | `P(A \| B)` exceeds 0.5 | K2 | | unsourced |' \
    '| C004 | Plain claim | K2 | x | `unsourced` |' > "${scan_fixture}/notes/claims.md"
scan_counts="$(cd "${scan_fixture}" && bash "${ROOT_DIR}/.agents/skills/story-flow-status/scripts/scan.sh" 2>/dev/null | grep -F 'notes/claims.md [Ledger] Status:')"
rm -rf "${scan_fixture}"
if [[ "${scan_counts}" == 'notes/claims.md [Ledger] Status: verified=1 drafted=1 unsourced=2 (4 rows)' ]]; then
    ok 'the status scan counts ledger statuses past an escaped \| in a cell'
else
    fail "the status scan miscounts a ledger with an escaped \\| in a cell: ${scan_counts:-no Status line}"
fi

scan_fixture="$(mktemp -d)"
CLEANUP_DIRS+=("${scan_fixture}")
mkdir -p "${scan_fixture}/degree" "${scan_fixture}/notes" "${scan_fixture}/manus/chaps"
mkdir -p "${scan_fixture}/execs/scpts"
cp execs/scpts/inputs.sh "${scan_fixture}/execs/scpts/"
touch "${scan_fixture}/manus/main.tex"
printf '%s\n' 'A proof.\\% \todo{tighten the bound}' > "${scan_fixture}/manus/chaps/01_a.tex"
printf '%s\n' '\todo{% the bound' '  tighten it}' > "${scan_fixture}/manus/chaps/02_b.tex"
printf 'R\351sum\351 \\todo{x}\n' > "${scan_fixture}/manus/chaps/03_c.tex"
printf '%s\n' '\todo%' '  {split}' 'The rate is \verb|50%| here. \todo{after verb}' > "${scan_fixture}/manus/chaps/04_d.tex"
printf '\\chapter{E}\r%% a note\r\\todo{after a lone CR}\r' > "${scan_fixture}/manus/chaps/05_e.tex"
scan_utf8="$(locale -a 2>/dev/null | grep -Eix 'c\.utf-?8|en_us\.utf-?8' | head -n 1 || true)"
scan_todos="$(cd "${scan_fixture}" && LC_ALL="${scan_utf8}" bash "${ROOT_DIR}/.agents/skills/story-flow-status/scripts/scan.sh" 2>/dev/null | grep -F 'todo markers:')"
if [[ "${scan_todos}" == 'todo markers: 5' ]]; then
    ok "the status scan counts visible \\todo markers by inputs.sh/lint.sh rules"
else
    fail "the status scan's todo count departs from lint's rules: ${scan_todos:-no todo line} (expected 5)"
fi
chmod 000 "${scan_fixture}/manus/chaps/05_e.tex"
if [[ ! -r "${scan_fixture}/manus/chaps/05_e.tex" ]]; then
    scan_todos="$(cd "${scan_fixture}" && bash "${ROOT_DIR}/.agents/skills/story-flow-status/scripts/scan.sh" 2>/dev/null | grep -F 'todo markers:')"
    if [[ "${scan_todos}" == 'todo markers: 4 (not counted in manus/chaps/05_e.tex, which lint fails on)' ]]; then
        ok 'the status scan names a manuscript file it cannot read instead of counting it as clean'
    else
        fail "the status scan hides a manuscript file it cannot read: ${scan_todos:-no todo line}"
    fi
fi
chmod -R u+rwx "${scan_fixture}"
rm -rf "${scan_fixture}"

grep -q 'Systematic Toolchain for Organizing Research over Years' README.md || fail 'README.md lacks the official expansion'
grep -q 'STAR takes the STAGE to tell a STORY' README.md || fail 'README.md lacks the official tagline'
for path in degree/profile.tex degree/requirements.md notes/.gitkeep notes/refs/.gitkeep mates/MANIFEST.md manus/main.tex manus/main-zh.tex manus/stys/story.cls manus/stys/story.sty miles/.gitkeep tasks/.gitkeep .story/memory/.gitkeep; do
    [[ -f "${path}" ]] || fail "missing core path: ${path}"
done
for path in notes notes/refs; do
    [[ -d "${path}" ]] || fail "missing core directory: ${path}"
done
[[ "$(readlink docs/index.html 2>/dev/null)" == htmls/story.html ]] || fail 'docs/index.html link is wrong'
[[ "$(readlink docs/index_zh.html 2>/dev/null)" == htmls/story_zh.html ]] || fail 'docs/index_zh.html link is wrong'
[[ "$(readlink docs/htmls/srcs 2>/dev/null)" == ../srcs ]] || fail 'docs/htmls/srcs link is wrong'
[[ "$(readlink docs/htmls/exmps 2>/dev/null)" == ../exmps ]] || fail 'docs/htmls/exmps link is wrong'
[[ "$(readlink docs/exmps/stys 2>/dev/null)" == ../../manus/stys ]] || fail 'docs/exmps/stys link is wrong'
for asset in docs/srcs/story.css docs/srcs/story.js docs/exmps/main.tex docs/exmps/main-zh.tex docs/exmps/profile.tex docs/exmps/story-example-en.pdf docs/exmps/story-example-zh.pdf; do
    [[ -s "${asset}" ]] || fail "missing docs asset: ${asset}"
done
if command -v node >/dev/null 2>&1; then
    node --check docs/srcs/story.js || fail 'node --check failed on docs/srcs/story.js'
fi
for page in docs/htmls/story.html docs/htmls/story_zh.html; do
    grep -qF '<link rel="stylesheet" href="./srcs/story.css">' "${page}" || fail "${page} does not link ./srcs/story.css"
    grep -qF '<script src="./srcs/story.js"></script>' "${page}" || fail "${page} does not load ./srcs/story.js"
    grep -qF '<noscript><style>.reveal{opacity:1;transform:none}</style></noscript>' "${page}" || fail "${page} missing <noscript> reveal fallback"
    grep -qF './exmps/story-example-en.pdf' "${page}" || fail "${page} does not link ./exmps/story-example-en.pdf"
    grep -qF './exmps/story-example-zh.pdf' "${page}" || fail "${page} does not link ./exmps/story-example-zh.pdf"
    if [[ "$(grep -c '<style>' "${page}")" != 1 ]]; then
        fail "${page} has unexpected inline <style> blocks outside <noscript>"
    fi
done

stale_paths="$(find . \( -path './.git' -o -path './wkdrs' -o -path './.story/memory' \) -prune -o \( -iname 'stage-*' -o -iname 'stage_*' -o -iname '.stage' \) -print)"
[[ -z "${stale_paths}" ]] || fail "stale STAGE-owned paths remain: ${stale_paths}"
bad_words="$(grep -RIniE --exclude-dir=.git --exclude-dir=wkdrs --exclude='*.bst' --exclude='check_consistency.sh' '\bstoryd\b|\bstorys\b|\bstoryt(ed|s|up|swith)?\b|[a-z_]storyt' . 2>/dev/null | grep -v '^\./\.story/memory/' || true)"
[[ -z "${bad_words}" ]] || { fail 'mechanical rename artifacts remain:'; printf '%s\n' "${bad_words}" | sed 's/^/      /'; }

if (( FAILURES > 0 )); then
    printf '\n%d consistency failure(s).\n' "${FAILURES}"
    exit 1
fi
printf '\nAll STORY consistency checks passed.\n'
