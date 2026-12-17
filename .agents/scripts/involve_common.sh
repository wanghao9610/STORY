# shellcheck shell=bash
# Shared STORY involvement-level and protected-path helpers. Sourced by all
# five story_involve_gate.sh hooks, Claude's story_involve_level.sh, and
# .agents/scripts/bash_gate.sh.
# Requires Bash 3.2 and POSIX awk (no jq or Python).
[ -n "${STORY_INVOLVE_COMMON_LIB:-}" ] && declare -F story_involve_init_root >/dev/null 2>&1 && return 0
STORY_INVOLVE_COMMON_LIB=1

source "$(dirname -- "${BASH_SOURCE[0]}")/json.sh" || return 1

# Normalize both logical and physical spellings of the project root so symlinked
# workspaces (e.g. macOS /var -> /private/var or symlinked thesis directories)
# match tool paths regardless of which spelling the harness passes.
story_involve_init_root() { # $1 = candidate project root path
    local raw="$1" l p
    while [[ "${raw}" == *//* ]]; do raw="${raw//\/\///}"; done
    raw="${raw%/}"
    l="$(cd -- "${raw}" 2>/dev/null && pwd || true)"
    p="$(cd -- "${raw}" 2>/dev/null && pwd -P || true)"
    while [[ "${l}" == *//* ]]; do l="${l//\/\///}"; done
    while [[ "${p}" == *//* ]]; do p="${p//\/\///}"; done
    STORY_ROOT_LOGICAL="${l:-${raw}}"
    STORY_ROOT_LOGICAL="${STORY_ROOT_LOGICAL%/}"
    STORY_ROOT_PHYSICAL="${p:-${STORY_ROOT_LOGICAL}}"
    STORY_ROOT_PHYSICAL="${STORY_ROOT_PHYSICAL%/}"
    STORY_ROOT="${STORY_ROOT_PHYSICAL}"
}

# Strict .env INVOLVE reader: accepts optional leading whitespace, `export`,
# matching single/double quotes, and trailing `# comment`. Invalid values print
# nothing (falling back to medium/prompt).
story_env_involve() { # $1 = project root
    [ -r "$1/.env" ] || return 0
    LC_ALL=C awk '
        /^[[:blank:]]*(export[[:blank:]]+)?INVOLVE=/ {
            sub(/^[^=]*=/, "")
            sub(/\r$/, "")
            value = $0
        }
        END {
            q = sprintf("%c", 39)
            if (value ~ ("^(low|\"low\"|" q "low" q ")([[:blank:]]+#[^\r]*)?[[:blank:]]*$")) print "low"
            else if (value ~ ("^(medium|\"medium\"|" q "medium" q ")([[:blank:]]+#[^\r]*)?[[:blank:]]*$")) print "medium"
            else if (value ~ ("^(high|\"high\"|" q "high" q ")([[:blank:]]+#[^\r]*)?[[:blank:]]*$")) print "high"
        }
    ' "$1/.env"
}

# Return the last `involve=<level>` word in an invocation's argument text.
story_involve_token() { # $1 = argument text
    local word token=""
    local -a words=()
    read -ra words <<< "$1"
    for word in ${words[@]+"${words[@]}"}; do
        case "${word}" in
            involve=low|involve=medium|involve=high) token="${word#involve=}" ;;
        esac
    done
    printf '%s' "${token}"
}

# low < medium (or unset) < high.
story_involve_rank() { # $1 = level
    case "$1" in
        low) printf 1 ;;
        high) printf 3 ;;
        *) printf 2 ;;
    esac
}

# Return `<size>:<mtime>:<inode>` for a file if `stat` is available, else empty.
_story_file_meta() { # $1 = path
    case "${OSTYPE:-}" in
        darwin*|*bsd*)
            stat -f '%z:%Fm:%i' "$1" 2>/dev/null || stat -c '%s:%y:%i' "$1" 2>/dev/null || true ;;
        *)
            stat -c '%s:%y:%i' "$1" 2>/dev/null || stat -f '%z:%Fm:%i' "$1" 2>/dev/null || true ;;
    esac
}

# Scan a transcript for the latest STORY command involvement state using a
# reverse-chunk growing-tail window and a user-scoped (path, size, mtime, inode)
# cache under ${TMPDIR:-/tmp}/story_cache_${UID}/.
# Prints `typed_seen|typed_token|skill_token`.
story_transcript_involve_state() { # $1 = harness (claude|agy|codex|qwen), $2 = transcript path
    local harness="$1" transcript="$2"
    if [[ -z "${transcript}" || ! -r "${transcript}" ]]; then
        printf '0||'
        return 0
    fi

    local meta="" size="" uid cache_dir cache_key cache_name cache_file
    local can_cache=false cached_k="" cached_v=""
    meta="$(_story_file_meta "${transcript}")"
    if [[ -n "${meta}" ]]; then
        size="${meta%%:*}"
        uid="${UID:-$(id -u 2>/dev/null || printf 0)}"
        cache_dir="${TMPDIR:-/tmp}/story_cache_${uid}"
        if [[ ! -e "${cache_dir}" ]]; then
            mkdir -p -m 700 "${cache_dir}" 2>/dev/null || true
        fi
        if [[ -d "${cache_dir}" && ! -L "${cache_dir}" && -O "${cache_dir}" ]]; then
            cache_key="${harness}|${transcript}|${meta}"
            cache_name="${harness}_${transcript//[^A-Za-z0-9._-]/_}"
            if (( ${#cache_name} > 180 )); then
                cache_name="${cache_name:0:85}_${#cache_name}_${cache_name:${#cache_name}-80}"
            fi
            cache_file="${cache_dir}/${cache_name}.cache"
            can_cache=true
            if [[ -f "${cache_file}" && ! -L "${cache_file}" && -r "${cache_file}" ]]; then
                { IFS= read -r cached_k && IFS= read -r cached_v; } < "${cache_file}" 2>/dev/null || true
                if [[ "${cached_k}" == "${cache_key}" ]]; then
                    printf '%s' "${cached_v}"
                    return 0
                fi
            fi
        fi
    fi

    # Reverse-chunk growing tail scan: once a suffix window contains a typed `T`
    # command, everything before it is superseded and never needs to be read.
    local records="" found_t=false win
    case "${size}" in
        ''|*[!0-9]*) size="" ;;
    esac
    if [[ -n "${size}" ]] && (( size > 262144 )); then
        for win in 262144 2097152 16777216; do
            (( win < size )) || break
            records="$(tail -c "${win}" "${transcript}" 2>/dev/null | story_json_invocations "${harness}" 1 2>/dev/null || true)"
            case $'\n'"${records}" in
                *$'\n'T$'\t'*) found_t=true; break ;;
            esac
        done
    fi
    if [[ "${found_t}" != true ]]; then
        records="$(story_json_invocations "${harness}" 0 < "${transcript}" 2>/dev/null || true)"
    fi

    local record typed="" typed_seen=0 skill="" typed_tok="" result
    if [[ -n "${records}" ]]; then
        while IFS= read -r record; do
            case "${record}" in
                T$'\t'*) typed="${record#T$'\t'}"; typed_seen=1; skill="" ;;
                S$'\t'*) skill="$(story_involve_token "${record#S$'\t'}")" ;;
            esac
        done <<< "${records}"
    fi
    (( typed_seen )) && typed_tok="$(story_involve_token "${typed}")"
    result="${typed_seen}|${typed_tok}|${skill}"

    if [[ "${can_cache}" == true ]]; then
        local tmp_file="${cache_file}.$$"
        if printf '%s\n%s\n' "${cache_key}" "${result}" > "${tmp_file}" 2>/dev/null; then
            mv -f "${tmp_file}" "${cache_file}" 2>/dev/null || rm -f "${tmp_file}" 2>/dev/null || true
        fi
    fi
    printf '%s' "${result}"
}

# Resolve effective involvement level from transcript (when available) + .env.
# Prints low, medium, high, or nothing.
story_resolve_involve_level() { # $1 = harness (claude|agy|codex|qwen|none), $2 = transcript path, $3 = project root
    local harness="$1" transcript="$2" root_dir="$3"
    local state="0||" typed_seen="0" typed_tok="" skill="" base=""
    if [[ "${harness}" != "none" && -n "${transcript}" ]]; then
        state="$(story_transcript_involve_state "${harness}" "${transcript}")"
        typed_seen="${state%%|*}"
        state="${state#*|}"
        typed_tok="${state%%|*}"
        skill="${state#*|}"
    fi
    [[ "${typed_seen}" == "1" ]] && base="${typed_tok}"
    [[ -n "${base}" ]] || base="$(story_env_involve "${root_dir}")"
    case "${base}" in
        low|medium|high) ;;
        *) base="" ;;
    esac
    if [[ -n "${skill}" ]] && (( $(story_involve_rank "${skill}") > $(story_involve_rank "${base}") )); then
        printf '%s' "${skill}"
    else
        printf '%s' "${base}"
    fi
}

# True when a path relative to the project root is safe to auto-approve at
# involve=low: no leading slash, no `..` traversal, no root-level dotfile or
# dot-directory, and outside mates/, degree/, and miles/*/feedback/.
story_involve_rel_ok() { # $1 = relative path
    local rel="$1"
    while [[ "${rel}" == *//* ]]; do rel="${rel//\/\///}"; done
    while [[ "${rel}" == ./* ]]; do rel="${rel#./}"; done
    [[ -n "${rel}" ]] || return 1
    case "${rel}" in
        /*|..|../*|*/..|*/../*) return 1 ;;
        .*) return 1 ;;
        mates|mates/*|degree|degree/*|miles/*/feedback|miles/*/feedback/*) return 1 ;;
    esac
    return 0
}

# True when an absolute path lies inside the initialized project root (matching
# physical or logical spelling, or resolving an existing symlinked parent
# directory to STORY_ROOT_PHYSICAL) and passes story_involve_rel_ok.
story_involve_path_ok() { # $1 = absolute path
    local p="$1" rel=""
    [[ -n "${p}" ]] || return 1
    while [[ "${p}" == *//* ]]; do p="${p//\/\///}"; done
    case "${p}" in
        */..|*/../*) return 1 ;;
    esac
    if [[ -n "${STORY_ROOT_PHYSICAL:-}" && "${p}" == "${STORY_ROOT_PHYSICAL}"/* ]]; then
        rel="${p#"${STORY_ROOT_PHYSICAL}"/}"
    elif [[ -n "${STORY_ROOT_LOGICAL:-}" && "${p}" == "${STORY_ROOT_LOGICAL}"/* ]]; then
        rel="${p#"${STORY_ROOT_LOGICAL}"/}"
    elif [[ "${p}" == /* && -n "${STORY_ROOT_PHYSICAL:-}" ]]; then
        local dir="${p%/*}" base="${p##*/}" pdir=""
        [[ -n "${dir}" ]] || dir="/"
        pdir="$(cd -- "${dir}" 2>/dev/null && pwd -P || true)"
        while [[ "${pdir}" == *//* ]]; do pdir="${pdir//\/\///}"; done
        pdir="${pdir%/}"
        if [[ "${pdir}" == "${STORY_ROOT_PHYSICAL}" ]]; then
            rel="${base}"
        elif [[ "${pdir}" == "${STORY_ROOT_PHYSICAL}"/* ]]; then
            rel="${pdir#"${STORY_ROOT_PHYSICAL}"/}/${base}"
        else
            return 1
        fi
    else
        return 1
    fi
    story_involve_rel_ok "${rel}"
}

# Map a working directory inside the project root to its relative prefix (empty
# when equal to the root). Returns 1 if the directory lies outside the root.
story_involve_cwd_rel() { # $1 = working directory; prints relative prefix
    local d="$1" p=""
    while [[ "${d}" == *//* ]]; do d="${d//\/\///}"; done
    d="${d%/}"
    p="$(cd -- "${d}" 2>/dev/null && pwd -P || true)"
    while [[ "${p}" == *//* ]]; do p="${p//\/\///}"; done
    p="${p%/}"
    local cand
    for cand in "${p}" "${d}"; do
        [[ -n "${cand}" ]] || continue
        if [[ "${cand}" == "${STORY_ROOT_PHYSICAL}" || "${cand}" == "${STORY_ROOT_LOGICAL}" ]]; then
            printf ''
            return 0
        fi
        if [[ -n "${STORY_ROOT_PHYSICAL}" && "${cand}" == "${STORY_ROOT_PHYSICAL}"/* ]]; then
            printf '%s' "${cand#"${STORY_ROOT_PHYSICAL}"/}"
            return 0
        fi
        if [[ -n "${STORY_ROOT_LOGICAL}" && "${cand}" == "${STORY_ROOT_LOGICAL}"/* ]]; then
            printf '%s' "${cand#"${STORY_ROOT_LOGICAL}"/}"
            return 0
        fi
    done
    return 1
}
