---
name: story-flow-status
model: sonnet
effort: medium
context: fork
background: false
allowed-tools: Read, Grep, Glob, Bash(bash .agents/skills/story-flow-status/scripts/scan.sh), Bash(bash .agents/skills/story-flow-status/scripts/scan.sh:*), Bash(bash .claude/skills/story-flow-status/scripts/scan.sh), Bash(bash .claude/skills/story-flow-status/scripts/scan.sh:*), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/scan.sh), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/scan.sh:*), Bash(perl .agents/skills/story-clms-auditor/scripts/audit_inputs.pl check:*), Bash(perl .claude/skills/story-clms-auditor/scripts/audit_inputs.pl check:*), Bash(perl .agents/skills/story-cite-auditor/scripts/cite_check.pl check:*), Bash(perl .claude/skills/story-cite-auditor/scripts/cite_check.pl check:*), Bash(bash execs/scpts/import.sh --diff:*), Bash(execs/scpts/import.sh --diff:*), Bash(bash execs/scpts/import.sh --check:*), Bash(execs/scpts/import.sh --check:*), Bash(bash execs/scpts/lint.sh --no-build:*), Bash(execs/scpts/lint.sh --no-build:*), Bash(bash .agents/scripts/refs.sh --scan:*), Bash(.agents/scripts/refs.sh --scan:*), Bash(grep:*), Bash(sed -n:*), Bash(awk:*), Agent, Bash(git status:*), Bash(git log:*), Bash(git tag -l:*)
description: Use when the thesis state is unclear or the author asks for status or the next step. Reads the whole STORY repository and reports degree-level validity, evidence health, chapter/claim/contribution coverage, applicable milestone gates, build and lint state, and exactly one recommended next action. Strictly read-only; writes no files.
argument-hint: "[DESCRIPTION] [involve=<level>]"
---

# Report thesis workflow status

**Shared conventions.** Read `docs/mds/story-workflow/writing-workflow-conventions.md` (§1, §3, §6, §7, §8, §9; load §10/§11 only when needed).
Read `.env` once for `STORY_LANG`, `INVOLVE`, and `STORY_MAIN`; resolve language and authorization per §7 (never overriding confirmation points or `AGENTS.md` §1 choices).

Strictly read-only. From the repository root, run `bash .agents/skills/story-flow-status/scripts/scan.sh` (or `scripts/scan.sh` in this skill's directory; pass `--verbose` only when full file excerpts or raw manifests are needed). Summarize directly from the compact scan output without re-running `lint.sh` or re-reading `tasks/audits.md`:

- **Degree & committee:** degree level, thesis type, dissertation language (empty is unconfirmed, off-list is invalid, never a fact), `unresolved requirement rows:` (unchecked boxes only), and `committee.md` confirmed count;
- **Story & outline:** `notes/story.md` status (`discovery`/`finalized`), `notes/outline.md` `provisional: true` marker (flagging a `discovery` story beside an outline, conventions §3), and contribution-map readiness under the confirmed degree level;
- **Status counts:** outline, claims, contributions, publications (open means `candidate` or `in-scope`; handle a confirmed-absence file with no table cleanly), and references;
- **Evidence health:** `integrity:` (`ok`, `pinned`, `tampered`, `missing`, `unregistered`; conventions §3); the scan does not check upstream `stale`, so route staleness checks to `story-evid-curator check`;
- **Citations & reading notes:** `refs.sh --scan` summary of bibliography entries, index rows (missing row = `unverified`), reading-note coverage, duplicate DOIs, and `Used in chapters` drift;
- **Milestones & feedback:** each milestone's kind and status (excluding `supervision`, reported only through its open promises), the active milestone, `miles/*/response/ledger.md` disposition counts, and applicable deposit gates (conventions §6, Deposit gates — never declaring readiness, which only `story-depo-packer` does);
- **Tasks & audits:** blocking open tasks by file separately from advisory `tasks/prose.md`, plus `Claims` and `Citations` whole-thesis `inputs_sha256` freshness (`current | stale | unknown`, checked by `audit_inputs.pl check --has-current-all` and `cite_check.pl check --has-current-all`) and open `tasks/audits.md` counts reported by the scan;
- **Build & lint:** active entry point, page count, `build: current|stale|unknown`, `todo markers:`, and full `lint.sh --no-build` `Result:` together with its `FAIL:` and key `WARN:` lines when the build is current (else `not run`).

Distinguish absent, unknown, invalid, stale, blocked, and complete states. Give exactly one `Next action:` line per conventions §8 (Completion handoff), treating an absent `notes/*.md` artifact as an uninitialized stage its first creator owns (conventions §1). An absent or invalid degree level comes first for any level-specific workflow: recommend the author action of confirming `degree/profile.tex`, never an assumed mode. Never writes files and never commits (§7); the report ends the run and never starts the skill it recommends.
