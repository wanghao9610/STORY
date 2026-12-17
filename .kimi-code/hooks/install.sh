#!/usr/bin/env bash
# Register STORY's Kimi hooks in Kimi's GLOBAL config; running it again changes nothing.
#
# Three hooks: model_id provenance, the project-memory index injected from
# .story/memory/, and the commit guard that declines the git commands the STORY
# git safety policy forbids (see story_commit_guard.sh's header). The first two
# inject context on UserPromptSubmit; the guard decides instead, so it registers
# on PreToolUse matching Bash.
#
# Kimi has no project-level hook config, so the [[hooks]] entries must live in
# the global config at $KIMI_CODE_HOME/config.toml (default ~/.kimi-code/config.toml).
# This is one-time-per-machine setup: because the command paths are relative and
# Kimi runs hooks from the project root, those entries then cover every STORY
# dissertation repository with no per-project editing.
#
# Safe to re-run: each hook is registered only when it is not there already, so a
# machine set up before the commit guard existed gains just that one. It backs
# the config up before its first modification, and appends new [[hooks]] table
# arrays (valid TOML) rather than rewriting anything.
set -euo pipefail

cfg="${KIMI_CODE_HOME:-$HOME/.kimi-code}/config.toml"
# script | label | event | matcher | timeout (empty matcher = every occurrence)
hooks=("story_model_id.sh|STORY model_id provenance hook|UserPromptSubmit||10"
       "story_memory.sh|STORY project-memory hook|UserPromptSubmit||10"
       "story_commit_guard.sh|STORY commit guard|PreToolUse|Bash|60")

# Make sure this repo's hook scripts are executable.
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
for row in "${hooks[@]}"; do
  script="${row%%|*}"
  [ -f "$here/${script}" ] && chmod +x "$here/${script}" 2>/dev/null || true
done

mkdir -p "$(dirname "$cfg")"
[ -f "$cfg" ] || : > "$cfg"

backed_up=false
wrote_backup=false
added=0
for row in "${hooks[@]}"; do
  IFS='|' read -r script label event matcher timeout <<< "$row"

  if awk -v s="${script}" '{ line=$0; sub(/#.*/, "", line); if (index(line, s)) found=1 } END { exit !found }' "$cfg" 2>/dev/null; then
    echo "${label} already registered in $cfg — skipped."
    continue
  fi

  if [ "$backed_up" = false ]; then
    if [ ! -e "$cfg.story-bak" ]; then
      cp "$cfg" "$cfg.story-bak"
      wrote_backup=true
    fi
    backed_up=true
  fi

  {
    printf '\n# --- %s (added by .kimi-code/hooks/install.sh) ---\n' "${label}"
    printf '[[hooks]]\n'
    printf 'event = "%s"\n' "${event}"
    if [ -n "${matcher}" ]; then printf 'matcher = "%s"\n' "${matcher}"; fi
    printf 'command = ".kimi-code/hooks/%s"\n' "${script}"
    printf 'timeout = %s\n' "${timeout}"
  } >> "$cfg"

  echo "Registered ${label} in $cfg"
  added=$(( added + 1 ))
done

if (( added == 0 )); then
  echo "Nothing to do — all three STORY hooks were already registered."
  exit 0
fi

if [ "$wrote_backup" = true ]; then
  echo "  backup written to $cfg.story-bak"
else
  echo "  existing backup preserved at $cfg.story-bak"
fi
echo "  they now run in every STORY dissertation repository — no per-project setup needed."
