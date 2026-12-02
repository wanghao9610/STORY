#!/usr/bin/env bash
source "$(dirname -- "${BASH_SOURCE[0]}")/../../.agents/scripts/json.sh" || { echo "${0##*/}: cannot load .agents/scripts/json.sh; run execs/update.sh" >&2; exit 1; }
# STORY PreToolUse hook (Devin) — decline the git commands that break the
# STORY git safety policy.
# It also prevents low-involvement runs from staging unrelated work.
# Blanket staging and history
# rewrites are what turn a cheap local commit into one that needs surgery to
# unpick.
#
# Declined: blanket or forced staging (add or stage -A / . / ./ / * / ./* / :/ / :/. / :/* / -u / -f,
# commit -a), the history rewrites named below (commit --amend, rebase,
# reset --hard, filter-branch, filter-repo), the forced branch operations named
# below (branch -D / -f / -M / -C, switch -C / -f / --discard-changes, checkout -B / -f),
# blanket discards of uncommitted work (checkout or restore of `.` / `:/` / `:/.` / `:/*`,
# a forced clean, stash clear / drop), forced pushes (push -f / --force* /
# --mirror, or a +refspec — the remote's history is the user's too), remote
# deletions (push -d / --delete / --prune, or a :dst refspec), any deletion or
# move of a tag (tag -d / -f, or update-ref on refs/tags/ or with --stdin — a
# freeze tag is the immutable record of what was deposited, and exactly one
# skill creates one),
# and a commit that would record a file over 10 MB, read in the checkout the
# commit runs in (the payload's working directory, a `cd`, or git's -C) — a build PDF, a raw figure
# export, or an evidence blob in history is costly to remove, since clearing it
# back out needs exactly those rewrites. A plain `push` stays
# absent: no rule here makes a skill likelier to push, and a user who asks for
# one directly should get it.
#
# Registered under PreToolUse matching ^exec$ in .devin/hooks.v1.json. One of
# nine copies — Claude, Codex, DSH, Kimi Code, Qwen Code and Antigravity carry
# the same guard on their own PreToolUse, Cursor on
# beforeShellExecution, Pi on its tool_call event — each differing only in how its
# harness names the command on the way in and the decision on the way out.
#
# A floor, not a proof. It reads one shell line at a time and cannot resolve
# quoting, so a flag written after a commit message (`commit -m x --amend`) is
# past where it stops reading. Silence means "no decision", so that case, an
# unfamiliar spelling, and a payload no branch below can read all fall through
# to the normal permission flow. What it declines is the user's to run.
#
# Devin treats any exit other than 0 and 2, and a timeout, as a logged error that
# does not block. So a missing .agents/scripts/json.sh (exit 1, non-blocking on
# purpose, so a broken install never stops every shell call) and a run past the
# 60 s timeout in .devin/hooks.v1.json let the command through. Without
# tool_input.workdir or cwd the size check reads the project root, where Devin
# starts each exec call, and a `cd` earlier on the same line moves it.
set -uo pipefail

# Every harness registers this script by its own path inside the project, so the
# project root is two levels up from the script itself — no environment variable
# and no payload field, which differ per harness.
root="$(cd -- "$(dirname -- "$0")/../.." 2>/dev/null && pwd -P)" || exit 0

input=$(cat)

# The shell command, from exec's tool_input.
command_text() { printf '%s' "$input" | story_json_field 'tool_input.command' 2>/dev/null; }
# The directory the command runs in: exec's tool_input.workdir, else the payload's cwd.
payload_cwd() { printf '%s' "$input" | story_json_eval 'x=at(r,"tool_input.workdir"); if(type(x)!="string") x=at(r,"cwd"); if(type(x)=="string") raw(x)' 2>/dev/null; }

cmd="$(command_text)"
case "${cmd}" in
    *git*) ;;
    *) exit 0 ;;
esac

# The reason reaches the agent as JSON, so it carries no quote and no backslash.
# Exit 2 is Devin's documented block, which holds whatever story_bash_gate.sh
# answers on the same call. The reason goes to stderr too, where Devin reads an
# exit-2 block's reason.
deny() { # $1 = one-line reason
    printf '{"decision":"block","reason":"%s (declined by .devin/hooks/story_commit_guard.sh — hand it to the user to run)"}\n' "$1"
    printf '%s (declined by .devin/hooks/story_commit_guard.sh — hand it to the user to run)\n' "$1" >&2
    exit 2
}

# 10 MB. No tex source, note, or bibliography comes near it; a build PDF or a
# raw figure export clears it easily.
# ==== STORY shared guard core. Everything from here to the end of the file is
# byte-identical across the nine harness copies, and
# .github/scripts/check_consistency.sh diffs it against the .claude copy — edit
# it once, then propagate. ====
size_limit=$((10 * 1024 * 1024))

# Append one path to over_list when its size exceeds the limit.
add_over() { # $1 = path, $2 = size in bytes
    local name="$1" size="${2//[[:space:]]/}"
    case "${size}" in ''|*[!0-9]*) return 0 ;; esac
    (( size > size_limit )) || return 0
    # Reasons reach the agent as JSON: no quote, no backslash, no control byte.
    name="${name//\\/}"; name="${name//\"/}"; name="${name//[[:cntrl:]]/ }"
    over_list="${over_list:+${over_list}, }${name} ($((size / 1024 / 1024)) MB)"
}

# Paths over the limit that a commit run in $1 would record, left in over_list:
# the staged blobs (a staged deletion records nothing, and an LFS pointer is
# sized as the pointer it is), plus each pathspec named on the commit line,
# whose working-tree content is what such a commit records.
oversize() { # $1 = checkout directory, $2… = pathspecs from the commit line
    local dir="$1" f size
    shift
    over_list=""
    while IFS= read -r -d '' f; do
        size="$(git -C "${dir}" cat-file -s ":${f}" 2>/dev/null)" || continue
        add_over "${f}" "${size}"
    done < <(git -C "${dir}" diff --cached --name-only --diff-filter=d -z 2>/dev/null)
    for f in "$@"; do
        case "${f}" in /*) ;; *) f="${dir}/${f}" ;; esac
        [[ -f "${f}" ]] || continue
        size="$(wc -c < "${f}" 2>/dev/null)" || continue
        add_over "${f#"${dir}"/}" "${size}"
    done
}

# A directory named relative to another, quote-stripped and resolved; empty when
# it does not exist.
resolve_dir() { # $1 = base directory, $2 = path as written
    local d="$2"
    d="${d#\'}"; d="${d#\"}"; d="${d%\'}"; d="${d%\"}"
    case "${d}" in /*) ;; *) d="$1/${d}" ;; esac
    (cd -- "${d}" 2>/dev/null && pwd -P)
}

# The command a segment runs: past wrappers, shell keywords, assignments,
# options, and a timeout's duration or a nice's count. Sets ci (its index, or
# the token count when there is none) and cmd0 (its quote-stripped form).
command_position() {
    local t
    ci=0; cmd0=""
    while [[ ${ci} -lt ${#tok[@]} ]]; do
        # A quote pair can span tokens (`bash -c "git add -A"` splits as `"git`),
        # so each side strips on its own.
        t="${tok[ci]}"
        t="${t#\'}"; t="${t#\"}"; t="${t%\'}"; t="${t%\"}"
        case "${t##*/}" in
            env|command|exec|nohup|setsid|time|nice|caffeinate|stdbuf|timeout|sudo|xargs|eval|source|.|if|then|do|else|elif|while|until|'{'|'!'|sh|bash|zsh)
                ci=$((ci + 1)) ;;
            --*|*=*|-*)
                ci=$((ci + 1)) ;;
            *)
                # Durations and counts are wrapper arguments, not the command.
                if [[ ${t} =~ ^[0-9]+(\.[0-9]+)?[smhd]?$ ]]; then ci=$((ci + 1)); else cmd0="${t}"; break; fi ;;
        esac
    done
}

# The checkout the line's git commands run in, moved by each `cd` before them.
work_dir="$(payload_cwd)"
work_dir="$(resolve_dir "${root}" "${work_dir:-.}")"
[[ -n "${work_dir}" ]] || work_dir="${root}"

# One shell line can carry several commands, so each is read on its own: `cd x &&
# git add -A` is the add it looks like.
while IFS= read -r segment; do
    read -ra tok <<< "${segment}"
    [[ ${#tok[@]} -gt 0 ]] || continue
    command_position

    if [[ "${cmd0}" == cd ]]; then
        i=$((ci + 1))
        while [[ ${i} -lt ${#tok[@]} ]]; do
            case "${tok[i]}" in
                --) i=$((i + 1)); break ;;
                -L|-P|-e|-@) i=$((i + 1)) ;;
                *) break ;;
            esac
        done
        next_dir="$(resolve_dir "${work_dir}" "${tok[i]:-${HOME:-.}}")"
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
    while [[ ${i} -lt ${#tok[@]} ]]; do
        case "${tok[i]}" in
            -C)
                next_dir="$(resolve_dir "${git_dir}" "${tok[i + 1]:-}")"
                [[ -n "${next_dir}" ]] && git_dir="${next_dir}"
                i=$((i + 2)) ;;
            -C*)
                next_dir="$(resolve_dir "${git_dir}" "${tok[i]#-C}")"
                [[ -n "${next_dir}" ]] && git_dir="${next_dir}"
                i=$((i + 1)) ;;
            -c|--git-dir|--work-tree|--namespace|--exec-path) i=$((i + 2)) ;;
            -*) i=$((i + 1)) ;;
            *) break ;;
        esac
    done
    [[ ${i} -lt ${#tok[@]} ]] || continue
    sub="${tok[i]}"; sub="${sub#\'}"; sub="${sub#\"}"; sub="${sub%\'}"; sub="${sub%\"}"

    case "${sub}" in
        add|stage)
            for ((j = i + 1; j < ${#tok[@]}; j++)); do
                # `git add "."` and `bash -c "git add ."` leave quotes on one or
                # both sides of a word, so each side strips on its own.
                arg="${tok[j]}"
                arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                case "${arg}" in
                    -A|--all|-u|--update|--no-ignore-removal|.|./|:/|:/.|':/*'|'*'|'./*')
                        deny "STORY git safety: a blanket add stages work this run did not do, and it sweeps in build litter, half-registered evidence, and the user's own uncommitted edits. Stage the paths this run wrote, by name." ;;
                    -f|--force)
                        deny "STORY git safety: a force-add puts a git-ignored path — .env, a build under wkdrs/ — into history. Stage paths the ignore rules allow; evidence under mates/ that an ignore rule catches needs '!/mates/**' after the build-file rules in .gitignore, not a force-add." ;;
                    --*) ;;
                    -*[Auf]*)
                        deny "STORY git safety: this flag cluster carries a blanket or forced add. Stage the paths this run wrote, by name." ;;
                esac
            done
            ;;
        commit)
            paths=()
            for ((j = i + 1; j < ${#tok[@]}; j++)); do
                arg="${tok[j]}"
                arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                case "${arg}" in
                    -m|--message|-F|--file|-t|--template|--fixup|--squash|-C|--reuse-message|--reedit-message|-m*|--message=*|--file=*)
                        break ;;
                    --amend)
                        deny "STORY git safety: no history rewrites — the user owns the branch and the remote, and a freeze tag points at a commit that must not move. Make a new commit instead." ;;
                    --all)
                        deny "STORY git safety: commit --all stages every tracked modification, including work this run did not do. Stage the paths this run wrote, by name, then commit without it." ;;
                    --*) ;;
                    -*)
                        # Only an a before the first value-taking letter is -a:
                        # -uall and -Sabc carry the letter inside their value.
                        cluster="${arg#-}"; cluster="${cluster%%[uSCcmFt]*}"
                        [[ "${cluster}" == *a* ]] && \
                            deny "STORY git safety: commit -a stages every tracked modification, including work this run did not do. Stage the paths this run wrote, by name, then commit without -a." ;;
                    *) paths+=("${arg}") ;;
                esac
            done
            oversize "${git_dir}" ${paths[@]+"${paths[@]}"}
            [[ -n "${over_list}" ]] && \
                deny "STORY git safety: this commit records a file over 10 MB — ${over_list}. Builds and large assets belong in wkdrs/ or in mates/ by import, and clearing one back out of history needs a history rewrite, so leave it out of the commit."
            ;;
        rebase)
            deny "STORY git safety: no history rewrites — the user owns the branch and the remote." ;;
        filter-branch|filter-repo)
            deny "STORY git safety: no history rewrites — the user owns the branch and the remote." ;;
        reset)
            for ((j = i + 1; j < ${#tok[@]}; j++)); do
                arg="${tok[j]}"
                arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                [[ "${arg}" == --hard ]] && \
                    deny "STORY git safety: reset --hard discards uncommitted work, including anything the user had in the tree."
            done
            ;;
        tag)
            for ((j = i + 1; j < ${#tok[@]}; j++)); do
                arg="${tok[j]}"
                arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                case "${arg}" in
                    -d|--delete)
                        deny "STORY git safety: a freeze tag is the immutable record of what was deposited — no skill deletes one." ;;
                    -f|--force)
                        deny "STORY git safety: moving a tag rewrites what a deposit record points at. Leave the freeze tag where it is." ;;
                    --*) ;;
                    -*[df]*)
                        deny "STORY git safety: this flag cluster deletes or moves a tag, and a freeze tag is the immutable record of what was deposited." ;;
                esac
            done
            ;;
        update-ref)
            # The plumbing spelling of `tag -f` and `tag -d`. A freeze tag is
            # created with `git tag -a`, so no skill needs this on a tag, and
            # none needs --stdin, whose refs arrive where this cannot read them.
            for ((j = i + 1; j < ${#tok[@]}; j++)); do
                arg="${tok[j]}"
                arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                case "${arg}" in
                    --stdin)
                        deny "STORY git safety: update-ref --stdin can move or delete a tag the guard cannot see, and a freeze tag is the immutable record of what was deposited. Leave the tag where it is." ;;
                    refs/tags/*)
                        deny "STORY git safety: update-ref on a tag moves or deletes it outside git tag, and a freeze tag is the immutable record of what was deposited. Leave the tag where it is." ;;
                esac
            done
            ;;
        branch)
            for ((j = i + 1; j < ${#tok[@]}; j++)); do
                arg="${tok[j]}"
                arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                case "${arg}" in
                    -D|--delete-force)
                        deny "STORY git safety: a force-deleted branch takes its unmerged commits with it, and the branch is the user's. A merged branch deletes with -d." ;;
                    -f|--force)
                        deny "STORY git safety: forcing a branch onto another commit rewrites where its history points. Create a new branch instead." ;;
                    -M|-C)
                        deny "STORY git safety: branch ${arg} force-overwrites an existing branch, rewriting where its history points. Use lowercase -m or -c, or pick a fresh branch name." ;;
                    --*) ;;
                    -*[DfMC]*)
                        deny "STORY git safety: this flag cluster carries a forced branch delete, move, or copy. The user owns the branch." ;;
                esac
            done
            ;;
        switch)
            for ((j = i + 1; j < ${#tok[@]}; j++)); do
                arg="${tok[j]}"
                arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                case "${arg}" in
                    -C|--force-create)
                        deny "STORY git safety: switch -C resets an existing branch to another commit — a history rewrite in effect. Pick a fresh branch name." ;;
                    -f|--force|--discard-changes)
                        deny "STORY git safety: a forced switch discards uncommitted work, including anything the user had in the tree." ;;
                    --*) ;;
                    -*[Cf]*)
                        deny "STORY git safety: this flag cluster carries a forced switch or a branch reset. Pick a fresh branch name, and keep uncommitted work." ;;
                esac
            done
            ;;
        checkout)
            for ((j = i + 1; j < ${#tok[@]}; j++)); do
                arg="${tok[j]}"
                arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                case "${arg}" in
                    -B)
                        deny "STORY git safety: checkout -B resets an existing branch to another commit — a history rewrite in effect. Pick a fresh branch name." ;;
                    -f|--force)
                        deny "STORY git safety: a forced checkout discards uncommitted work, including anything the user had in the tree." ;;
                    --*) ;;
                    -*[Bf]*)
                        deny "STORY git safety: this flag cluster carries a forced checkout or a branch reset. Pick a fresh branch name, and keep uncommitted work." ;;
                    # A blanket pathspec — bare or after `--` — discards every
                    # uncommitted change under it, the user's own edits included.
                    .|./|:/|:/.|':/*'|'*'|'./*')
                        deny "STORY git safety: checking out a blanket pathspec discards every uncommitted change under it, including the user's own edits. Restore a named file instead." ;;
                esac
            done
            ;;
        restore)
            # restore --staged only unstages — content survives, so it passes.
            # Anything that touches the worktree with a blanket pathspec is the
            # same discard `checkout -- .` is.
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
                            deny "STORY git safety: restoring a blanket pathspec discards every uncommitted change under it, including the user's own edits. Restore a named file instead." ;;
                    esac
                done
            fi
            ;;
        clean)
            # git honors -n over -f: a dry run stays a dry run, so it passes.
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
                            deny "STORY git safety: git clean deletes untracked files — unsaved drafts, unregistered evidence, the user's own scratch work — with no way back. Delete a named file instead." ;;
                        --*) ;;
                        -*[fdxX]*)
                            deny "STORY git safety: this flag cluster forces a clean, deleting untracked files with no way back. Delete a named file instead." ;;
                    esac
                done
            fi
            ;;
        stash)
            # The subcommand is always the first argument; a later `clear` or
            # `drop` is message text.
            if (( i + 1 < ${#tok[@]} )); then
                arg="${tok[i + 1]}"
                arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                case "${arg}" in
                    clear)
                        deny "STORY git safety: stash clear deletes every stash, and each one is uncommitted work the user set aside. Leave the stash list to the user." ;;
                    drop)
                        deny "STORY git safety: stash drop deletes a stash — uncommitted work the user set aside. Leave the stash list to the user." ;;
                esac
            fi
            ;;
        push)
            for ((j = i + 1; j < ${#tok[@]}; j++)); do
                arg="${tok[j]}"
                arg="${arg#\'}"; arg="${arg#\"}"; arg="${arg%\'}"; arg="${arg%\"}"
                case "${arg}" in
                    -f|--force|--force-with-lease|--force-with-lease=*|--force-if-includes|--mirror)
                        deny "STORY git safety: a forced push rewrites the remote, and the remote's history is the user's too — a freeze tag must keep pointing at what was deposited. Leave the push to the user." ;;
                    -d|--delete|--prune)
                        deny "STORY git safety: this push deletes a branch or a tag on the remote, and the remote is the user's — a freeze tag must keep pointing at what was deposited. Leave remote refs to the user." ;;
                    --*) ;;
                    -*[fd]*)
                        deny "STORY git safety: this flag cluster carries a forced push or a remote delete, which rewrites the remote the user owns. Leave the push to the user." ;;
                    # A refspec is src:dst. A leading + forces that one update, and
                    # an empty src deletes dst; a bare : is the matching push and
                    # passes.
                    +*)
                        deny "STORY git safety: a +refspec forces that update, which rewrites the remote the user owns. Leave the push to the user." ;;
                    :?*)
                        deny "STORY git safety: a refspec with an empty source deletes that branch or tag on the remote, and the remote is the user's. Leave remote refs to the user." ;;
                esac
            done
            ;;
    esac
done < <(printf '%s\n' "${cmd}" | tr ';&|()`' '\n\n\n\n\n\n')

exit 0
