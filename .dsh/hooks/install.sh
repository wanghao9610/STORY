#!/usr/bin/env bash
# Register STORY's DSH hooks in DeepSeek Harness's GLOBAL composition; running it again changes nothing.
#
# Three hooks: model_id provenance, the project-memory index injected from
# .story/memory/, and the commit guard that declines the git commands the STORY
# git safety policy forbids. The first two inject context on SessionStart; the
# guard decides instead, so it registers on PreToolUse matching DSH's `bash` tool.
#
# DSH reads no plugin configuration out of a project, so the row that loads the
# hook bridge has to live in the machine's own $DSH_HOME/cordis.patch.yml
# (default ~/.dsh/cordis.patch.yml), which every profile applies. This is
# one-time-per-machine setup: the bridge's configPath is relative and resolves
# against the directory dsh was launched in, so that one row then covers every
# STORY project with no per-project editing, and a project without .dsh/hooks.json
# registers nothing.
#
# Safe to re-run: the row is added only when no active (uncommented) block
# already binds the bridge to `./.dsh/hooks.json`, the file is backed up with a
# unique timestamped backup before modification, and the row is appended as a
# new patch operation rather than rewriting anything.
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

# Quote- and comment-aware YAML check: STORY's own bridge + `./.dsh/hooks.json`
# row must appear together in one active (non-commented) block, so a user's
# custom bridge pointed at another configPath (e.g. `./.dsh/star-hooks.json`)
# or a commented-out example never suppresses registration.
has_story_bridge_block() { # $1 = patch file, $2 = bridge package name
  LC_ALL=C awk -v b="$2" '
    function strip_comment(raw,    i, c, q, out) {
      sub(/\r$/, "", raw)
      if (raw ~ /^[[:space:]]*#/) return ""
      out = ""; q = ""
      for (i = 1; i <= length(raw); i++) {
        c = substr(raw, i, 1)
        if (q == "") {
          if (c == "#") break
          if (c == "\"" || c == "\047") q = c
        } else if (q == "\"") {
          if (c == "\\" && i < length(raw)) { out = out c substr(raw, ++i, 1); continue }
          if (c == "\"") q = ""
        } else if (q == "\047") {
          if (c == "\047") q = ""
        }
        out = out c
      }
      return out
    }
    {
      line = strip_comment($0)
      if (line ~ /^[[:space:]]*$/) next
      if (line ~ /^[[:space:]]*-[[:space:]]+(insert|id|name):/) {
        if (has_bridge && has_story_cfg) found = 1
        has_bridge = 0
        has_story_cfg = 0
      }
      if (index(line, b) > 0) has_bridge = 1
      if (line ~ /^[[:space:]]*configPath:[[:space:]]*["\047]?(\.\/)?\.dsh\/hooks\.json["\047]?[[:space:]]*$/) has_story_cfg = 1
    }
    END {
      if (has_bridge && has_story_cfg) found = 1
      exit !found
    }
  ' "$1"
}

if has_story_bridge_block "${patch}" "${bridge}" 2>/dev/null; then
  echo "STORY's ./.dsh/hooks.json bridge entry is already registered in ${patch} — left alone."
else
  bak="$(mktemp "${patch}.story-bak-$(date '+%Y%m%d-%H%M%S')-XXXXXX")"
  cp -p "${patch}" "${bak}"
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
  echo "  backup written to ${bak}"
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
