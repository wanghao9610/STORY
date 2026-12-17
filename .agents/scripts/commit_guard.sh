# shellcheck shell=bash
# Shared STORY git commit-guard core. Sourced by all nine harness adapters and
# (for story_command_position) by .agents/scripts/bash_gate.sh.
# Requires Bash 3.2 and git (no jq or Python).
[ -n "${STORY_COMMIT_GUARD_LIB:-}" ] && declare -F story_commit_guard_run >/dev/null 2>&1 && return 0
STORY_COMMIT_GUARD_LIB=1

# True when $1 ends with an unescaped double quote.
_story_ends_unescaped_dquote() {
    local s="$1" bs=0
    [[ "${s}" == *\" ]] || return 1
    s="${s%\"}"
    while [[ "${s}" == *\\ ]]; do
        s="${s%\\}"
        bs=$((bs + 1))
    done
    (( bs % 2 == 0 ))
}

# Advance index variable $1 past a single- or double-quoted value span that may
# have split across whitespace tokens. $2 is "attached" when the value started
# inside tok[$1] (with value prefix passed as $3), or "next" when the value
# starts at tok[$1 + 1].
_story_skip_value_span() {
    local _sv_var="$1" _sv_mode="$2" _sv_val="${3:-}" _sv_j="${!1}"
    if [[ "${_sv_mode}" == "next" ]]; then
        _sv_j=$((_sv_j + 1))
        if (( _sv_j >= ${#tok[@]} )); then
            printf -v "${_sv_var}" '%s' "${_sv_j}"
            return 0
        fi
        _sv_val="${tok[_sv_j]}"
    fi
    if [[ "${_sv_val}" == \"* ]]; then
        if [[ "${_sv_val}" == '"' ]] || ! _story_ends_unescaped_dquote "${_sv_val}"; then
            while (( _sv_j + 1 < ${#tok[@]} )); do
                _sv_j=$((_sv_j + 1))
                _story_ends_unescaped_dquote "${tok[_sv_j]}" && break
            done
        fi
    elif [[ "${_sv_val}" == \'* ]]; then
        if [[ "${_sv_val}" == "'" || "${_sv_val}" != *\' ]]; then
            while (( _sv_j + 1 < ${#tok[@]} )); do
                _sv_j=$((_sv_j + 1))
                [[ "${tok[_sv_j]}" == *\' ]] && break
            done
        fi
    fi
    printf -v "${_sv_var}" '%s' "${_sv_j}"
}

# Helper: if $1 (raw token) carries an attached quote after a short flag (e.g.
# `-I"{` or `-C"my`), advance $2 past the closing quote token.
_story_skip_attached_short_quote() { # $1 = raw token, $2 = index var name
    local _sq_raw="$1" _sq_var="$2" _sq_val _sq_re='^-[A-Za-z0-9]+(["'\''].*)$'
    if [[ "${_sq_raw}" =~ ${_sq_re} ]]; then
        _sq_val="${BASH_REMATCH[1]}"
        _story_skip_value_span "${_sq_var}" attached "${_sq_val}"
    fi
}

# Find the command a segment runs: walk past wrappers (and their value-taking
# flags), shell keywords, assignments, and duration/count arguments.
# $1 = unwrap_sudo (1 = unwrap sudo as in commit_guard, 0 = stop at sudo as in
# bash_gate). Reads tok[], sets ci (command index) and cmd0 (quote-stripped).
story_command_position() {
    local unwrap_sudo="${1:-1}" raw_t t base wrap="" need_dur=0
    ci=0
    cmd0=""
    while (( ci < ${#tok[@]} )); do
        # A quote pair can span tokens (`bash -c "git add -A"` splits as `"git`),
        # so each side strips on its own.
        raw_t="${tok[ci]}"
        t="${raw_t}"
        t="${t#\'}"; t="${t#\"}"; t="${t%\'}"; t="${t%\"}"
        if [[ -z "${t}" ]]; then
            ci=$((ci + 1))
            continue
        fi
        if [[ "${t}" == "--" ]]; then
            ci=$((ci + 1))
            case "${wrap}" in
                env|sudo) wrap="${wrap}_post" ;;
                *) wrap="" ;;
            esac
            continue
        fi

        # Wrapper-specific options that consume a following non-command token.
        case "${wrap}" in
            env)
                case "${t}" in
                    -u|--unset|-C|--chdir|-P|-a|--argv0)
                        _story_skip_value_span ci next; ci=$((ci + 1)); continue ;;
                    -S|--split-string)
                        # -S splits a string containing env/command tokens; keep
                        # scanning its tokens instead of skipping past them.
                        ci=$((ci + 1)); continue ;;
                    -[!-]*[uCPa])
                        if [[ "${t}" =~ ^-[iv0]*[uCPa]$ ]]; then
                            _story_skip_value_span ci next; ci=$((ci + 1))
                        else
                            _story_skip_attached_short_quote "${raw_t}" ci; ci=$((ci + 1))
                        fi
                        continue ;;
                    *=*)
                        _story_skip_value_span ci attached "${raw_t#*=}"; ci=$((ci + 1)); continue ;;
                    -*)
                        _story_skip_attached_short_quote "${raw_t}" ci; ci=$((ci + 1)); continue ;;
                esac ;;
            env_post)
                case "${t}" in
                    *=*) _story_skip_value_span ci attached "${raw_t#*=}"; ci=$((ci + 1)); continue ;;
                esac ;;
            xargs)
                case "${t}" in
                    -I|-J|-L|-n|-P|-d|-E|-a|-s|-R|-S|\
                    --replace|--max-lines|--max-args|--max-procs|--delimiter|\
                    --eof|--arg-file|--max-chars|--process-slot-var)
                        _story_skip_value_span ci next; ci=$((ci + 1)); continue ;;
                    -[!-]*[IJLnPdEasRS])
                        if [[ "${t}" =~ ^-[0rtpxo]*[IJLnPdEasRS]$ ]]; then
                            _story_skip_value_span ci next; ci=$((ci + 1))
                        else
                            _story_skip_attached_short_quote "${raw_t}" ci; ci=$((ci + 1))
                        fi
                        continue ;;
                    --*=*)
                        _story_skip_value_span ci attached "${raw_t#*=}"; ci=$((ci + 1)); continue ;;
                    -*)
                        _story_skip_attached_short_quote "${raw_t}" ci; ci=$((ci + 1)); continue ;;
                esac ;;
            timeout)
                case "${t}" in
                    -s|--signal|-k|--kill-after)
                        _story_skip_value_span ci next; ci=$((ci + 1)); continue ;;
                    -[!-]*[sk])
                        if [[ "${t}" =~ ^-[fv]*[sk]$ ]]; then
                            _story_skip_value_span ci next; ci=$((ci + 1))
                        else
                            _story_skip_attached_short_quote "${raw_t}" ci; ci=$((ci + 1))
                        fi
                        continue ;;
                    --*=*)
                        _story_skip_value_span ci attached "${raw_t#*=}"; ci=$((ci + 1)); continue ;;
                    -*)
                        _story_skip_attached_short_quote "${raw_t}" ci; ci=$((ci + 1)); continue ;;
                esac
                if (( need_dur )); then
                    need_dur=0
                    ci=$((ci + 1))
                    continue
                fi ;;
            nice)
                case "${t}" in
                    -n|--adjustment) _story_skip_value_span ci next; ci=$((ci + 1)); continue ;;
                    --*=*) _story_skip_value_span ci attached "${raw_t#*=}"; ci=$((ci + 1)); continue ;;
                    -*) _story_skip_attached_short_quote "${raw_t}" ci; ci=$((ci + 1)); continue ;;
                esac ;;
            ionice)
                case "${t}" in
                    -c|--class|-n|--classdata|-p|-P|-u) _story_skip_value_span ci next; ci=$((ci + 1)); continue ;;
                    --*=*) _story_skip_value_span ci attached "${raw_t#*=}"; ci=$((ci + 1)); continue ;;
                    -*) _story_skip_attached_short_quote "${raw_t}" ci; ci=$((ci + 1)); continue ;;
                esac ;;
            stdbuf)
                case "${t}" in
                    -i|--input|-o|--output|-e|--error) _story_skip_value_span ci next; ci=$((ci + 1)); continue ;;
                    --*=*) _story_skip_value_span ci attached "${raw_t#*=}"; ci=$((ci + 1)); continue ;;
                    -*) _story_skip_attached_short_quote "${raw_t}" ci; ci=$((ci + 1)); continue ;;
                esac ;;
            sudo)
                case "${t}" in
                    -u|--user|-g|--group|-C|--close-from|-D|--chdir|-h|--host|\
                    -p|--prompt|-r|--role|-t|--type|-T|--command-timeout|-U|--other-user)
                        _story_skip_value_span ci next; ci=$((ci + 1)); continue ;;
                    *=*) _story_skip_value_span ci attached "${raw_t#*=}"; ci=$((ci + 1)); continue ;;
                    -*) _story_skip_attached_short_quote "${raw_t}" ci; ci=$((ci + 1)); continue ;;
                esac ;;
            sudo_post)
                case "${t}" in
                    *=*) _story_skip_value_span ci attached "${raw_t#*=}"; ci=$((ci + 1)); continue ;;
                esac ;;
            time)
                case "${t}" in
                    -f|--format|-o|--output) _story_skip_value_span ci next; ci=$((ci + 1)); continue ;;
                    --*=*) _story_skip_value_span ci attached "${raw_t#*=}"; ci=$((ci + 1)); continue ;;
                    -*) _story_skip_attached_short_quote "${raw_t}" ci; ci=$((ci + 1)); continue ;;
                esac ;;
            caffeinate)
                case "${t}" in
                    -t|-w) _story_skip_value_span ci next; ci=$((ci + 1)); continue ;;
                    -*) _story_skip_attached_short_quote "${raw_t}" ci; ci=$((ci + 1)); continue ;;
                esac ;;
            exec)
                case "${t}" in
                    -a) _story_skip_value_span ci next; ci=$((ci + 1)); continue ;;
                    -*) _story_skip_attached_short_quote "${raw_t}" ci; ci=$((ci + 1)); continue ;;
                esac ;;
            shell)
                case "${t}" in
                    -o|+o) _story_skip_value_span ci next; ci=$((ci + 1)); continue ;;
                    -*) ci=$((ci + 1)); continue ;;
                esac ;;
        esac

        base="${t##*/}"
        case "${base}" in
            env)        wrap="env"; ci=$((ci + 1)) ;;
            xargs)      wrap="xargs"; ci=$((ci + 1)) ;;
            timeout)    wrap="timeout"; need_dur=1; ci=$((ci + 1)) ;;
            nice)       wrap="nice"; ci=$((ci + 1)) ;;
            ionice)     wrap="ionice"; ci=$((ci + 1)) ;;
            stdbuf)     wrap="stdbuf"; ci=$((ci + 1)) ;;
            time)       wrap="time"; ci=$((ci + 1)) ;;
            caffeinate) wrap="caffeinate"; ci=$((ci + 1)) ;;
            exec)       wrap="exec"; ci=$((ci + 1)) ;;
            sh|bash|zsh|dash|ksh) wrap="shell"; ci=$((ci + 1)) ;;
            sudo)
                if [[ "${unwrap_sudo}" == "1" ]]; then
                    wrap="sudo"; ci=$((ci + 1))
                else
                    cmd0="${t}"; break
                fi ;;
            command|nohup|setsid|eval|source|.|if|then|do|else|elif|while|until|'{'|'!')
                wrap=""; ci=$((ci + 1)) ;;
            *=*)
                _story_skip_value_span ci attached "${raw_t#*=}"; ci=$((ci + 1)) ;;
            -*)
                ci=$((ci + 1)) ;;
            *)
                if [[ ${t} =~ ^[0-9]+(\.[0-9]+)?[smhd]?$ ]]; then
                    ci=$((ci + 1))
                else
                    cmd0="${t}"; break
                fi ;;
        esac
    done
}

# Resolve $2 relative to $1 (quote-stripped, physical path); empty if absent.
story_resolve_dir() { # $1 = base directory, $2 = path as written
    local d="$2"
    d="${d#\'}"; d="${d#\"}"; d="${d%\'}"; d="${d%\"}"
    case "${d}" in
        "") return 0 ;;
        /*) ;;
        *) d="$1/${d}" ;;
    esac
    (cd -- "${d}" 2>/dev/null && pwd -P)
}

# Evaluate a shell command string against the STORY git safety policy.
# Callers must define story_guard_deny() before invoking this function.
# $1 = project root (physical), $2 = command string, $3 = optional payload cwd.
story_commit_guard_run() {
    local root="$1" cmd="$2" init_cwd="${3:-}"
    case "${cmd}" in
        *git*) ;;
        *) return 0 ;;
    esac

    local size_limit=$((10 * 1024 * 1024))
    local over_list="" over_seen="|"

    _story_add_over() { # $1 = path, $2 = size in bytes
        local name="$1" size="${2//[[:space:]]/}"
        case "${size}" in ''|*[!0-9]*) return 0 ;; esac
        (( size > size_limit )) || return 0
        # Reasons reach the agent as JSON: no quote, no backslash, no control byte.
        name="${name//\\/}"; name="${name//\"/}"; name="${name//[[:cntrl:]]/ }"
        case "${over_seen}" in
            *"|${name}|"*) return 0 ;;
        esac
        over_seen="${over_seen}${name}|"
        over_list="${over_list:+${over_list}, }${name} ($((size / 1024 / 1024)) MB)"
    }

    # Check staged blobs in O(1) git forks plus any pathspecs named on the
    # `git commit` command line.
    _story_oversize() { # $1 = checkout directory, $2... = pathspecs
        local dir="$1" f size meta path old_m new_m old_s new_s st idx
        local -a shas=() staged_paths=()
        shift
        over_list=""
        over_seen="|"
        while IFS= read -r -d '' meta && IFS= read -r -d '' path; do
            read -r old_m new_m old_s new_s st <<< "${meta}"
            [[ "${new_m}" == "160000" ]] && continue
            case "${new_s}" in
                ''|*[!0-9a-fA-F]*|0000000000000000000000000000000000000000*) continue ;;
            esac
            shas+=("${new_s}")
            staged_paths+=("${path}")
        done < <(git -C "${dir}" diff --cached --raw --no-renames --no-abbrev --diff-filter=d -z 2>/dev/null)
        if (( ${#shas[@]} > 0 )); then
            idx=0
            while IFS= read -r size; do
                (( idx < ${#staged_paths[@]} )) || break
                _story_add_over "${staged_paths[idx]}" "${size}"
                idx=$((idx + 1))
            done < <(printf '%s\n' "${shas[@]}" | git -C "${dir}" cat-file --batch-check='%(objectsize)' 2>/dev/null)
        fi
        for f in "$@"; do
            [[ -n "${f}" ]] || continue
            local target="${f}"
            case "${target}" in
                /*) ;;
                *)
                    while [[ "${target}" == ./* ]]; do target="${target#./}"; done
                    target="${dir}/${target}" ;;
            esac
            [[ -f "${target}" ]] || continue
            size="$(wc -c < "${target}" 2>/dev/null)" || continue
            _story_add_over "${target#"${dir}"/}" "${size}"
        done
    }

    local work_dir
    work_dir="$(story_resolve_dir "${root}" "${init_cwd:-.}")"
    [[ -n "${work_dir}" ]] || work_dir="${root}"

    local segment i j ci cmd0 next_dir git_dir sub arg cluster worktree dry after_dd val
    local -a tok=() paths=()
    while IFS= read -r segment; do
        read -ra tok <<< "${segment}"
        (( ${#tok[@]} > 0 )) || continue
        story_command_position 1

        if [[ "${cmd0}" == "cd" ]]; then
            i=$((ci + 1))
            while (( i < ${#tok[@]} )); do
                case "${tok[i]}" in
                    --) i=$((i + 1)); break ;;
                    -L|-P|-e|-@) i=$((i + 1)) ;;
                    *) break ;;
                esac
            done
            next_dir="$(story_resolve_dir "${work_dir}" "${tok[i]:-${HOME:-.}}")"
            [[ -n "${next_dir}" ]] && work_dir="${next_dir}"
            continue
        fi

        case "${cmd0##*/}" in
            git) ;;
            *) continue ;;
        esac

        # Walk past git's own options — `git -C dir add` names its subcommand third.
        git_dir="${work_dir}"
        i=$((ci + 1))
        while (( i < ${#tok[@]} )); do
            case "${tok[i]}" in
                -C)
                    next_dir="$(story_resolve_dir "${git_dir}" "${tok[i + 1]:-}")"
                    [[ -n "${next_dir}" ]] && git_dir="${next_dir}"
                    i=$((i + 2)) ;;
                -C*)
                    next_dir="$(story_resolve_dir "${git_dir}" "${tok[i]#-C}")"
                    [[ -n "${next_dir}" ]] && git_dir="${next_dir}"
                    i=$((i + 1)) ;;
                -c|--git-dir|--work-tree|--namespace|--exec-path) i=$((i + 2)) ;;
                -*) i=$((i + 1)) ;;
                *) break ;;
            esac
        done
        (( i < ${#tok[@]} )) || continue
        sub="${tok[i]}"; sub="${sub#\'}"; sub="${sub#\"}"; sub="${sub%\'}"; sub="${sub%\"}"

        case "${sub}" in
            add|stage)
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        -A|--all|-u|--update|--no-ignore-removal|.|./|:/|:/.|':/*'|'*'|'./*')
                            story_guard_deny "STORY git safety: a blanket add stages work this run did not do, and it sweeps in build litter, half-registered evidence, and the user's own uncommitted edits. Stage the paths this run wrote, by name." ;;
                        -f|--force)
                            story_guard_deny "STORY git safety: a force-add puts a git-ignored path — .env, a build under wkdrs/ — into history. Stage paths the ignore rules allow; evidence under mates/ that an ignore rule catches needs '!/mates/**' after the build-file rules in .gitignore, not a force-add." ;;
                        --*) ;;
                        -*[Auf]*)
                            story_guard_deny "STORY git safety: this flag cluster carries a blanket or forced add. Stage the paths this run wrote, by name." ;;
                    esac
                done
                ;;
            commit)
                paths=()
                after_dd=0
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    if (( after_dd )); then
                        arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                        [[ -n "${arg}" ]] && paths+=("${arg}")
                        continue
                    fi
                    # Strip one outer quote layer when scanning flags wrapped in `bash -c "..."`.
                    local raw_arg="${arg}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        --)
                            after_dd=1 ;;
                        -m|--message|-F|--file|-C|--reuse-message|-c|--reedit-message|\
                        -t|--template|--fixup|--squash|--author|--date|--cleanup|\
                        --trailer|--pathspec-from-file)
                            _story_skip_value_span j next ;;
                        --message=*|--file=*|--reuse-message=*|--reedit-message=*|\
                        --template=*|--fixup=*|--squash=*|--author=*|--date=*|\
                        --cleanup=*|--trailer=*|--pathspec-from-file=*)
                            val="${raw_arg#*=}"
                            _story_skip_value_span j attached "${val}" ;;
                        --amend)
                            story_guard_deny "STORY git safety: no history rewrites — the user owns the branch and the remote, and a freeze tag points at a commit that must not move. Make a new commit instead." ;;
                        --all)
                            story_guard_deny "STORY git safety: commit --all stages every tracked modification, including work this run did not do. Stage the paths this run wrote, by name, then commit without it." ;;
                        --*) ;;
                        -*)
                            # Only an `a` before the first value-taking letter is `-a`:
                            # `-uall` and `-Sabc` carry `a` inside their value.
                            cluster="${arg#-}"
                            local before_val="${cluster%%[uSCcmFt]*}"
                            [[ "${before_val}" == *a* ]] && \
                                story_guard_deny "STORY git safety: commit -a stages every tracked modification, including work this run did not do. Stage the paths this run wrote, by name, then commit without -a."
                            # If the cluster includes a value-taking letter (m/F/C/c/t),
                            # skip either its attached quote span or the next token.
                            if [[ "${cluster}" =~ ^[^uSCcmFt]*[mFCct]$ ]]; then
                                _story_skip_value_span j next
                            elif [[ "${cluster}" =~ ^[^uSCcmFt]*[mFCct](.+)$ ]]; then
                                local opt_head="${cluster%"${BASH_REMATCH[1]}"}"
                                val="${raw_arg#*"${opt_head}"}"
                                _story_skip_value_span j attached "${val}"
                            fi ;;
                        *)
                            [[ -n "${arg}" ]] && paths+=("${arg}") ;;
                    esac
                done
                _story_oversize "${git_dir}" ${paths[@]+"${paths[@]}"}
                [[ -n "${over_list}" ]] && \
                    story_guard_deny "STORY git safety: this commit records a file over 10 MB — ${over_list}. Builds and large assets belong in wkdrs/ or in mates/ by import, and clearing one back out of history needs a history rewrite, so leave it out of the commit."
                ;;
            rebase)
                story_guard_deny "STORY git safety: no history rewrites — the user owns the branch and the remote." ;;
            filter-branch|filter-repo)
                story_guard_deny "STORY git safety: no history rewrites — the user owns the branch and the remote." ;;
            reset)
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    [[ "${arg}" == --hard ]] && \
                        story_guard_deny "STORY git safety: reset --hard discards uncommitted work, including anything the user had in the tree."
                done
                ;;
            tag)
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        -d|--delete)
                            story_guard_deny "STORY git safety: a freeze tag is the immutable record of what was deposited — no skill deletes one." ;;
                        -f|--force)
                            story_guard_deny "STORY git safety: moving a tag rewrites what a deposit record points at. Leave the freeze tag where it is." ;;
                        --*) ;;
                        -*[df]*)
                            story_guard_deny "STORY git safety: this flag cluster deletes or moves a tag, and a freeze tag is the immutable record of what was deposited." ;;
                    esac
                done
                ;;
            update-ref)
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        --stdin)
                            story_guard_deny "STORY git safety: update-ref --stdin can move or delete a tag the guard cannot see, and a freeze tag is the immutable record of what was deposited. Leave the tag where it is." ;;
                        refs/tags/*)
                            story_guard_deny "STORY git safety: update-ref on a tag moves or deletes it outside git tag, and a freeze tag is the immutable record of what was deposited. Leave the tag where it is." ;;
                    esac
                done
                ;;
            branch)
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        -D|--delete-force)
                            story_guard_deny "STORY git safety: a force-deleted branch takes its unmerged commits with it, and the branch is the user's. A merged branch deletes with -d." ;;
                        -f|--force)
                            story_guard_deny "STORY git safety: forcing a branch onto another commit rewrites where its history points. Create a new branch instead." ;;
                        -M|-C)
                            story_guard_deny "STORY git safety: branch ${arg} force-overwrites an existing branch, rewriting where its history points. Use lowercase -m or -c, or pick a fresh branch name." ;;
                        --*) ;;
                        -*[DfMC]*)
                            story_guard_deny "STORY git safety: this flag cluster carries a forced branch delete, move, or copy. The user owns the branch." ;;
                    esac
                done
                ;;
            switch)
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        -C|--force-create)
                            story_guard_deny "STORY git safety: switch -C resets an existing branch to another commit — a history rewrite in effect. Pick a fresh branch name." ;;
                        -f|--force|--discard-changes)
                            story_guard_deny "STORY git safety: a forced switch discards uncommitted work, including anything the user had in the tree." ;;
                        --*) ;;
                        -*[Cf]*)
                            story_guard_deny "STORY git safety: this flag cluster carries a forced switch or a branch reset. Pick a fresh branch name, and keep uncommitted work." ;;
                    esac
                done
                ;;
            checkout)
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        -B)
                            story_guard_deny "STORY git safety: checkout -B resets an existing branch to another commit — a history rewrite in effect. Pick a fresh branch name." ;;
                        -f|--force)
                            story_guard_deny "STORY git safety: a forced checkout discards uncommitted work, including anything the user had in the tree." ;;
                        --*) ;;
                        -*[Bf]*)
                            story_guard_deny "STORY git safety: this flag cluster carries a forced checkout or a branch reset. Pick a fresh branch name, and keep uncommitted work." ;;
                        .|./|:/|:/.|':/*'|'*'|'./*')
                            story_guard_deny "STORY git safety: checking out a blanket pathspec discards every uncommitted change under it, including the user's own edits. Restore a named file instead." ;;
                    esac
                done
                ;;
            restore)
                worktree=true
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        -S|--staged) worktree=false ;;
                        -W*|--worktree|-[!-]*W*) worktree=true ;;
                    esac
                done
                if [[ "${worktree}" == true ]]; then
                    for ((j = i + 1; j < ${#tok[@]}; j++)); do
                        arg="${tok[j]}"
                        arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                        case "${arg}" in
                            .|./|:/|:/.|':/*'|'*'|'./*')
                                story_guard_deny "STORY git safety: restoring a blanket pathspec discards every uncommitted change under it, including the user's own edits. Restore a named file instead." ;;
                        esac
                    done
                fi
                ;;
            clean)
                dry=false
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        -n*|--dry-run|-[!-]*n*) dry=true ;;
                    esac
                done
                if [[ "${dry}" == false ]]; then
                    for ((j = i + 1; j < ${#tok[@]}; j++)); do
                        arg="${tok[j]}"
                        arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                        case "${arg}" in
                            -f|--force|-d|-x|-X)
                                story_guard_deny "STORY git safety: git clean deletes untracked files — unsaved drafts, unregistered evidence, the user's own scratch work — with no way back. Delete a named file instead." ;;
                            --*) ;;
                            -*[fdxX]*)
                                story_guard_deny "STORY git safety: this flag cluster forces a clean, deleting untracked files with no way back. Delete a named file instead." ;;
                        esac
                    done
                fi
                ;;
            stash)
                if (( i + 1 < ${#tok[@]} )); then
                    arg="${tok[i + 1]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        clear)
                            story_guard_deny "STORY git safety: stash clear deletes every stash, and each one is uncommitted work the user set aside. Leave the stash list to the user." ;;
                        drop)
                            story_guard_deny "STORY git safety: stash drop deletes a stash — uncommitted work the user set aside. Leave the stash list to the user." ;;
                    esac
                fi
                ;;
            push)
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        -f|--force|--force-with-lease|--force-with-lease=*|--force-if-includes|--mirror)
                            story_guard_deny "STORY git safety: a forced push rewrites the remote, and the remote's history is the user's too — a freeze tag must keep pointing at what was deposited. Leave the push to the user." ;;
                        -d|--delete|--prune)
                            story_guard_deny "STORY git safety: this push deletes a branch or a tag on the remote, and the remote is the user's — a freeze tag must keep pointing at what was deposited. Leave remote refs to the user." ;;
                        --*) ;;
                        -*[fd]*)
                            story_guard_deny "STORY git safety: this flag cluster carries a forced push or a remote delete, which rewrites the remote the user owns. Leave the push to the user." ;;
                        +*)
                            story_guard_deny "STORY git safety: a +refspec forces that update, which rewrites the remote the user owns. Leave the push to the user." ;;
                        :?*)
                            story_guard_deny "STORY git safety: a refspec with an empty source deletes that branch or tag on the remote, and the remote is the user's. Leave remote refs to the user." ;;
                    esac
                done
                ;;
        esac
    done < <(printf '%s\n' "${cmd}" | tr ';&|()`' '\n\n\n\n\n\n')
    return 0
}
