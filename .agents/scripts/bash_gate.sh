# shellcheck shell=bash
# Shared STORY bash-gate core. Sourced by Claude Code's and Devin's
# story_bash_gate.sh adapters at involve=low. Decides whether a shell command
# may skip the permission prompt; returns 0 to allow, 1 to stay silent (keep
# the normal permission prompt).
# Requires Bash 3.2 and POSIX awk (no jq or Python).
[ -n "${STORY_BASH_GATE_LIB:-}" ] && declare -F story_bash_gate_allow >/dev/null 2>&1 && return 0
STORY_BASH_GATE_LIB=1

source "$(dirname -- "${BASH_SOURCE[0]}")/involve_common.sh" || return 1
source "$(dirname -- "${BASH_SOURCE[0]}")/commit_guard.sh" || return 1

# Drop heredoc bodies (data, not commands) through their closing delimiter.
# Malformed/unclosed heredocs fall back to the raw command so nothing hides.
_story_strip_heredocs() { # $1 = command string
    local cmd_in="$1" line probe rest delim="" body=0 out=""
    while IFS= read -r line; do
        if (( body )); then
            [[ "${line}" == "${delim}" || "${line//$'\t'/}" == "${delim}" ]] && body=0
            continue
        fi
        out="${out}${line}"$'\n'
        probe="${line//<<</ }"
        [[ "${probe}" == *'<<'* ]] || continue
        rest="${probe##*<<}"
        rest="${rest#-}"
        read -r delim rest <<< "${rest}" || delim=""
        delim="${delim#\'}"; delim="${delim%\'}"; delim="${delim#\"}"; delim="${delim%\"}"
        case "${delim}" in
            [A-Za-z_]*[!A-Za-z0-9_]*) ;;
            [A-Za-z_]*) body=1 ;;
        esac
    done <<< "${cmd_in}"
    if (( body )); then printf '%s' "${cmd_in}"; else printf '%s' "${out}"; fi
}

# True when a command token names a path outside the involve-gate boundary:
# protected records (mates/, degree/, miles/*/feedback/), root dotfiles or
# dot-directories (.env, .git/, .claude/, .devin/, .agents/, .story/, etc.),
# `..` traversal, home/variable paths, or absolute paths outside the project.
_story_restricted_path() { # $1 = raw word, $2 = work_dir_rel, $3 = work_dir_outside (true|false), $4 = is_redirect (1|0)
    local p="$1" wd_rel="$2" wd_out="$3" is_redir="${4:-0}" rel=""
    [[ -n "${p}" ]] || return 1
    p="${p//\\/}"
    p="${p#\'}"; p="${p#\"}"; p="${p%\'}"; p="${p%\"}"
    p="${p##*>}"
    p="${p#<}"
    case "${p}" in
        ''|http://*|https://*|'&'[0-9-]*|/dev/null) return 1 ;;
    esac
    if (( ! is_redir )); then
        case "${p}" in
            *=*) p="${p#*=}" ;;
        esac
        p="${p#\'}"; p="${p#\"}"; p="${p%\'}"; p="${p%\"}"
        case "${p}" in
            ''|http://*|https://*|/dev/null) return 1 ;;
        esac
    fi
    while [[ "${p}" == *//* ]]; do p="${p//\/\///}"; done
    case "${p}" in
        '~'|'~/'*|'~'*/*|'$'*) return 0 ;;
    esac
    case "${p}" in
        /*)
            if [[ -n "${STORY_ROOT_PHYSICAL:-}" && "${p}" == "${STORY_ROOT_PHYSICAL}"/* ]]; then
                rel="${p#"${STORY_ROOT_PHYSICAL}"/}"
            elif [[ -n "${STORY_ROOT_LOGICAL:-}" && "${p}" == "${STORY_ROOT_LOGICAL}"/* ]]; then
                rel="${p#"${STORY_ROOT_LOGICAL}"/}"
            elif [[ "${p}" == "${STORY_ROOT_PHYSICAL:-}" || "${p}" == "${STORY_ROOT_LOGICAL:-}" ]]; then
                return 1
            else
                return 0
            fi ;;
        *)
            if [[ "${wd_out}" == true ]]; then
                case "${p}" in
                    -*) return 1 ;;
                    *) return 0 ;;
                esac
            fi
            rel="${wd_rel:+${wd_rel}/}${p}" ;;
    esac
    while [[ "${rel}" == ./* ]]; do rel="${rel#./}"; done
    [[ "${rel}" == "." ]] && return 1
    case "${rel}" in
        ..|../*|*/..|*/../*) return 0 ;;
        .*) return 0 ;;
        mates|mates/*|degree|degree/*|miles/*/feedback|miles/*/feedback/*) return 0 ;;
        */mates|*/mates/*|*/degree|*/degree/*|*/miles/*/feedback|*/miles/*/feedback/*) return 0 ;;
    esac
    return 1
}

# Commands that only read what they are given (no in-place or output-file flags).
_story_reads_only() { # $1 = index of command word in tok[], uses name and tok[]
    local j arg sub
    case "${name}" in
        cat|head|tail|more|wc|ls|file|stat|du|readlink|realpath|basename|dirname|\
        grep|egrep|fgrep|rg|diff|cmp|comm|cut|nl|od|strings|column|jq|echo|printf|test|'['|\
        shasum|sha1sum|sha256sum|sha512sum|md5|md5sum|cksum|b2sum|pdfinfo|pdffonts)
            return 0 ;;
        sed|awk|gawk)
            for ((j = $1 + 1; j < ${#tok[@]}; j++)); do
                arg="${tok[j]}"; arg="${arg#\'}"; arg="${arg#\"}"
                case "${arg}" in
                    --in-place*|-i*|-I*) return 1 ;;
                    --*) ;;
                    -[!-]*[iI]*) return 1 ;;
                esac
            done
            return 0 ;;
        find)
            for ((j = $1 + 1; j < ${#tok[@]}; j++)); do
                case "${tok[j]}" in -fprint*|-fls) return 1 ;; esac
            done
            return 0 ;;
        git)
            j=$(($1 + 1))
            while (( j < ${#tok[@]} )); do
                case "${tok[j]}" in
                    -C|-c|--git-dir|--work-tree|--namespace|--exec-path) j=$((j + 2)) ;;
                    -*) j=$((j + 1)) ;;
                    *) break ;;
                esac
            done
            sub="${tok[j]:-}"; sub="${sub#\'}"; sub="${sub#\"}"; sub="${sub%\'}"; sub="${sub%\"}"
            case "${sub}" in
                status|diff|log|show|blame|ls-files|ls-tree|grep|add|commit|rev-parse|cat-file|shortlog|describe|check-ignore)
                    for ((j = j + 1; j < ${#tok[@]}; j++)); do
                        arg="${tok[j]}"; arg="${arg#\'}"; arg="${arg#\"}"
                        case "${arg}" in --output|--output=*) return 1 ;; esac
                    done
                    return 0 ;;
            esac
            return 1 ;;
    esac
    return 1
}

# Return 0 when $1 (shell command) is safe to auto-approve at involve=low;
# return 1 when it crosses a red line or protected boundary (keep prompt).
# Requires story_involve_init_root to have been called first.
story_bash_gate_allow() { # $1 = command string
    local raw_cmd="$1" cmd
    [[ -n "${raw_cmd}" ]] || return 1
    cmd="$(_story_strip_heredocs "${raw_cmd}")"
    [[ -n "${cmd}" ]] || return 1

    local work_dir="${STORY_ROOT}" work_dir_rel="" work_dir_outside=false
    local segment k word target names_restricted ci cmd0 name i j sub nxt arg flags c method next_dir
    local -a tok=()

    while IFS= read -r segment; do
        read -ra tok <<< "${segment}"
        (( ${#tok[@]} > 0 )) || continue

        # Any redirection into a restricted/protected/outside/dot path keeps its
        # prompt regardless of command. Any other word naming one is weighed
        # against reads_only / sanctioned writers below.
        names_restricted=false
        for ((k = 0; k < ${#tok[@]}; k++)); do
            word="${tok[k]}"
            if [[ "${word}" != \'* && "${word}" != \"* && "${word}" == *'>'* ]]; then
                target="${word##*>}"
                [[ -n "${target}" ]] || target="${tok[k + 1]:-}"
                _story_restricted_path "${target}" "${work_dir_rel}" "${work_dir_outside}" 1 && return 1
            fi
            _story_restricted_path "${word}" "${work_dir_rel}" "${work_dir_outside}" 0 && names_restricted=true
        done

        # Unwrap wrappers (env -u, xargs -I, timeout -s, ionice, stdbuf, etc.)
        # while stopping at sudo (unwrap_sudo=0) so sudo keeps its prompt.
        story_command_position 0
        i="${ci}"
        if (( i >= ${#tok[@]} )); then
            [[ "${names_restricted}" == true ]] && return 1
            continue
        fi
        name="${cmd0##*/}"

        if [[ "${name}" == "cd" ]]; then
            j=$((i + 1))
            while (( j < ${#tok[@]} )); do
                case "${tok[j]}" in
                    --) j=$((j + 1)); break ;;
                    -L|-P|-e|-@) j=$((j + 1)) ;;
                    *) break ;;
                esac
            done
            next_dir="$(story_resolve_dir "${work_dir}" "${tok[j]:-${HOME:-.}}")"
            if [[ -n "${next_dir}" ]]; then
                work_dir="${next_dir}"
                if work_dir_rel="$(story_involve_cwd_rel "${work_dir}")"; then
                    work_dir_outside=false
                else
                    work_dir_rel=""
                    work_dir_outside=true
                fi
            else
                work_dir_rel=""
                work_dir_outside=true
            fi
            continue
        fi

        # Sanctioned writer execs/scpts/import.sh may read --source ../... and
        # write mates/; every other non-read-only command naming a restricted
        # path (protected record, root dot-path, `..`, or outside root) prompts.
        if [[ "${names_restricted}" == true ]]; then
            case "${cmd0}" in
                execs/scpts/import.sh|./execs/scpts/import.sh|"${STORY_ROOT_PHYSICAL}"/execs/scpts/import.sh|"${STORY_ROOT_LOGICAL}"/execs/scpts/import.sh) ;;
                *) _story_reads_only "${i}" || return 1 ;;
            esac
        fi

        case "${name}" in
            rm|rmdir|unlink|shred|srm|trash)
                return 1 ;;
            sudo|su|doas)
                return 1 ;;
            dd|mkfs*|fdisk|parted|diskutil|truncate)
                return 1 ;;
            shutdown|reboot|halt|poweroff|launchctl|systemctl|service)
                return 1 ;;
            kill|pkill|killall)
                return 1 ;;
            modprobe|insmod|kextload|kextunload)
                return 1 ;;
            apt|apt-get|aptitude|yum|dnf|pacman|zypper|brew|port|softwareupdate|installer|tlmgr|mpm)
                return 1 ;;
            crontab)
                return 1 ;;
            python|python[0-9]*|php|lua|Rscript|julia|osascript|pwsh|powershell)
                # Inline code execution or in-place flags cannot be safely
                # audited by a shell-line scanner; fall back to normal prompt.
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        --) break ;;
                        -c|-e|-E|--eval|-r|-i|-i*|--in-place*) return 1 ;;
                        --*) ;;
                        -[!-]*[ceEi]*) return 1 ;;
                    esac
                done
                ;;
            node|nodejs|deno|bun|perl|ruby)
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        --) break ;;
                        -c|-e|-E|--eval|-p|--print|-i|-i*|--in-place*) return 1 ;;
                        --*) ;;
                        -[!-]*[ceEpi]*) return 1 ;;
                    esac
                done
                ;;
            find)
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    case "${tok[j]}" in
                        -delete|-exec|-execdir|-ok|-okdir) return 1 ;;
                    esac
                done
                ;;
            git)
                j=$((i + 1))
                while (( j < ${#tok[@]} )); do
                    case "${tok[j]}" in
                        -C|-c|--git-dir|--work-tree|--namespace|--exec-path) j=$((j + 2)) ;;
                        -*) j=$((j + 1)) ;;
                        *) break ;;
                    esac
                done
                (( j < ${#tok[@]} )) || continue
                sub="${tok[j]}"; sub="${sub#\'}"; sub="${sub#\"}"; sub="${sub%\'}"; sub="${sub%\"}"
                case "${sub}" in
                    push|clean)
                        return 1 ;;
                    stash)
                        nxt="${tok[j + 1]:-}"; nxt="${nxt#\'}"; nxt="${nxt#\"}"; nxt="${nxt%\'}"; nxt="${nxt%\"}"
                        case "${nxt}" in drop|clear) return 1 ;; esac
                        ;;
                    restore|checkout)
                        for ((k = j + 1; k < ${#tok[@]}; k++)); do
                            arg="${tok[k]}"
                            arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                            case "${arg}" in
                                .|./|:/|:/.|':/*'|'*'|'./*') return 1 ;;
                            esac
                        done
                        ;;
                esac
                ;;
            gh|scp|sftp|ftp|rclone)
                return 1 ;;
            rsync)
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"; arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        -*) ;;
                        *:*) return 1 ;;
                    esac
                done
                ;;
            curl|wget)
                # Plain GET/HEAD fetches pass; any file upload, form, inline
                # data payload (-d/--data*/--json/--post-data/--body-data), or
                # mutating HTTP method (POST/PUT/PATCH/DELETE) keeps the prompt.
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"; arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    nxt="${tok[j + 1]:-}"; nxt="${nxt#\'}"; nxt="${nxt#\"}"; nxt="${nxt%\'}"; nxt="${nxt%\"}"
                    case "${arg}" in
                        --upload-file|--upload-file=*|--form|--form=*|--form-string|--form-string=*|\
                        --post-file|--post-file=*|--post-data|--post-data=*|\
                        --body-file|--body-file=*|--body-data|--body-data=*|\
                        --data|--data=*|--data-raw|--data-raw=*|--data-ascii|--data-ascii=*|\
                        --data-binary|--data-binary=*|--data-urlencode|--data-urlencode=*|\
                        --json|--json=*)
                            return 1 ;;
                        --request|--method)
                            case "${nxt}" in
                                [Gg][Ee][Tt]|[Hh][Ee][Aa][Dd]|[Oo][Pp][Tt][Ii][Oo][Nn][Ss]) ;;
                                *) return 1 ;;
                            esac ;;
                        --request=*|--method=*)
                            method="${arg#*=}"
                            case "${method}" in
                                [Gg][Ee][Tt]|[Hh][Ee][Aa][Dd]|[Oo][Pp][Tt][Ii][Oo][Nn][Ss]) ;;
                                *) return 1 ;;
                            esac ;;
                        --*) ;;
                        -*)
                            [[ "${name}" == "curl" ]] || continue
                            flags="${arg#-}"
                            while [[ -n "${flags}" ]]; do
                                c="${flags:0:1}"; flags="${flags:1}"
                                case "${c}" in
                                    T|F|d) return 1 ;;
                                    X)
                                        method="${flags:-${nxt}}"
                                        case "${method}" in
                                            [Gg][Ee][Tt]|[Hh][Ee][Aa][Dd]|[Oo][Pp][Tt][Ii][Oo][Nn][Ss]) ;;
                                            *) return 1 ;;
                                        esac
                                        break ;;
                                    [AbcCDeEHKmoPQrtuUwxYyZz]) break ;;
                                esac
                            done
                            ;;
                    esac
                done
                ;;
            mv|cp)
                for ((j = i + 1; j < ${#tok[@]}; j++)); do
                    arg="${tok[j]}"
                    arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                    case "${arg}" in
                        --) break ;;
                        -f|--force) return 1 ;;
                        --*) ;;
                        -*f*) return 1 ;;
                    esac
                done
                ;;
        esac
    done < <(printf '%s\n' "${cmd}" | tr ';&|()`' '\n\n\n\n\n\n')
    return 0
}
