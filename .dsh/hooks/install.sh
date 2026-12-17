#!/usr/bin/env bash
# Register STORY's DSH hooks in DeepSeek Harness's GLOBAL composition; running it again changes nothing.
#
# Three hooks: model_id provenance, the project-memory index injected from
# .story/memory/, and the commit guard that declines the git commands the STORY
# git safety policy forbids (see story_commit_guard.sh's header). The first two
# inject context on SessionStart; the guard decides instead, so it registers on
# PreToolUse matching DSH's `bash` tool.
#
# DSH reads no plugin configuration out of a project, so the row that loads the
# hook bridge has to live in the machine's own $DSH_HOME/cordis.patch.yml
# (default ~/.dsh/cordis.patch.yml), which every profile applies. This is
# one-time-per-machine setup: the bridge's configPath is relative and resolves
# against the directory dsh was launched in, so that one row then covers every
# STORY project with no per-project editing, and a project without .dsh/hooks.json
# registers nothing.
#
# Safe to re-run: the row is added only when it is not there already, the file is
# backed up before its first modification, and the row is appended as a new patch
# operation rather than rewriting anything.
#
# It installs no packages. The bridge is not a dsh dependency, so this script
# reports which of your profiles still need it and prints the command; running
# pnpm inside your profiles is yours to approve, not a side effect of this.
set -euo pipefail

home="${DSH_HOME:-$HOME/.dsh}"
patch="${home}/cordis.patch.yml"
bridge='@deepseek-ai/dsh-hooks-claude-code'
here="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

# Make sure this repo's hook scripts are executable.
for script in story_model_id.sh story_memory.sh story_commit_guard.sh; do
  [ -f "${here}/${script}" ] && chmod +x "${here}/${script}" 2>/dev/null || true
done

mkdir -p "${home}"
[ -f "${patch}" ] || : > "${patch}"

if awk -v b="${bridge}" '
  {
    line = $0
    sub(/#.*/, "", line)
    sub(/\r$/, "", line)
    if (line ~ /^[[:space:]]*-[[:space:]]+(insert|id|name):/) {
      if (has_bridge && has_story_cfg) found = 1
      has_bridge = 0
      has_story_cfg = 0
    }
    if (index(line, b)) has_bridge = 1
    if (line ~ /^[[:space:]]*configPath:[[:space:]]*["\047]?(\.\/)?\.dsh\/hooks\.json["\047]?[[:space:]]*$/) has_story_cfg = 1
  }
  END {
    if (has_bridge && has_story_cfg) found = 1
    exit !found
  }
' "${patch}" 2>/dev/null; then
  echo "STORY's ./.dsh/hooks.json bridge entry is already registered in ${patch} — left alone."
else
  wrote_backup=false
  if [ ! -e "${patch}.story-bak" ]; then
    cp "${patch}" "${patch}.story-bak"
    wrote_backup=true
  fi
  {
    printf '\n# --- STORY hooks (added by .dsh/hooks/install.sh) ---\n'
    printf '# configPath is relative on purpose: it resolves against the directory dsh was\n'
    printf '# launched in, so this one row serves every STORY project. A project without the\n'
    printf '# file registers nothing. See <project>/.dsh/cordis.patch.yml for the full note.\n'
    printf -- '- insert:\n'
    printf '    - id: story-hooks\n'
    printf "      name: '%s'\n" "${bridge}"
    printf '      config:\n'
    printf '        configPath: ./.dsh/hooks.json\n'
  } >> "${patch}"
  echo "Registered the STORY hook bridge in ${patch}"
  if [ "${wrote_backup}" = true ]; then
    echo "  backup written to ${patch}.story-bak"
  else
    echo "  existing backup preserved at ${patch}.story-bak"
  fi
  echo "  it now applies in every STORY project you launch dsh from — no per-project setup."
fi

# The row names a package that has to resolve from the profile that loads it.
# A profile missing it fails the row at boot, which is worth naming here rather
# than leaving to a startup error.
needs=()
profiles_found=0
if [ -d "${home}/profiles" ]; then
  for dir in "${home}"/profiles/*/; do
    [ -d "${dir}" ] || continue
    name="$(basename "${dir}")"
    [ "${name}" = "node_modules" ] && continue
    profiles_found=$((profiles_found + 1))
    [ -d "${dir}node_modules/${bridge}" ] || needs+=("${name}")
  done
fi

echo
if (( profiles_found > 0 && ${#needs[@]} == 0 )); then
  echo "Every profile already carries ${bridge}."
else
  echo "Add the bridge to each profile you use — it is not a dsh dependency:"
  if (( ${#needs[@]} > 0 )); then
    for name in "${needs[@]}"; do
      printf '  dsh plugin --profile %s add %s\n' "${name}" "${bridge}"
    done
  else
    printf '  dsh plugin --profile <name> add %s\n' "${bridge}"
  fi
fi
echo
echo "Then check the composed tree without booting it:"
echo "  dsh --profile <name> --dump-config"
