#!/usr/bin/env bash
# fmt.sh keeps a reformat only when the typeset text is unchanged, and what
# latexindent does to a sentence beside a brace is behavior a grep cannot pin,
# so this runs it: fmt.sh and the repository's .latexindent.yaml are copied
# into a scratch repository, and fixture chapters are checked, reformatted, and
# refused there. A newline before a closing brace is a space the PDF prints, so
# a sentence that ends a group has to keep its `}` or `]` on the same line, and
# a rewrite that would add or drop that space has to be refused, never copied
# over the source. Each case compares the typeset text before and after under
# a whitespace normalization of its own, not fmt.sh's. Without latexindent
# there is nothing to run, and it skips.
# check_consistency.sh runs it, so pre-push and CI both do.
set -uo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd -P)"

if ! command -v latexindent >/dev/null 2>&1; then
    printf 'skip  fmt: latexindent is not installed, so the reformat guard is not exercised\n'
    exit 0
fi

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/story-fmt.XXXXXX")" || exit 1
trap 'rm -rf "${WORK_DIR}"' EXIT
FAILURES=0

fail() { printf 'FAIL  fmt: %s\n' "$*"; FAILURES=$((FAILURES + 1)); }

mkdir -p "${WORK_DIR}/execs/scpts" "${WORK_DIR}/manus/chaps" "${WORK_DIR}/orig" "${WORK_DIR}/indent"
cp "${ROOT_DIR}/execs/scpts/fmt.sh" "${WORK_DIR}/execs/scpts/fmt.sh"
cp "${ROOT_DIR}/execs/scpts/inputs.sh" "${WORK_DIR}/execs/scpts/inputs.sh"
cp "${ROOT_DIR}/.latexindent.yaml" "${WORK_DIR}/.latexindent.yaml"

# The typeset text, as TeX reads the source: a whitespace run is one space, a
# blank line ends a paragraph, a space at a group edge is kept, and a `%` drops
# the rest of its line, the line end, and the next line's indent.
typeset_text() {
    perl -0777 -ne 's/(?<!\\)%.*\n[ \t]*(?=\n)/\n/g; s/(?<!\\)%.*\n?[ \t]*//g;
        print join "\n\n", map { s/\s+/ /g; s/^ | $//g; $_ } split /\n[ \t]*\n\s*/, $_' "$1"
}

# A fixture chapter from stdin, with a pristine copy to compare against.
fixture() {
    cat > "${WORK_DIR}/manus/chaps/$1.tex"
    cp "${WORK_DIR}/manus/chaps/$1.tex" "${WORK_DIR}/orig/$1.tex"
}

# fmt.sh on one fixture from the scratch repository root; its exit code in RC.
RC=0
run_fmt() {
    local log="$1"
    shift
    RC=0
    (cd "${WORK_DIR}" && bash execs/scpts/fmt.sh "$@") > "${log}" 2>&1 || RC=$?
}

show_log() { sed 's/^/      /' "$1"; }

# --check reports the drift and writes nothing; the rewrite then keeps the
# typeset text, carries the expected line, leaves no closer at a line start, and
# is itself clean.
expect_reformat() {
    local name="$1" want="$2"
    local file="${WORK_DIR}/manus/chaps/${name}.tex" log="${WORK_DIR}/${name}.log"

    run_fmt "${log}" --check "manus/chaps/${name}.tex"
    if (( RC != 1 )) || ! grep -qF 'are not one sentence per line' "${log}"; then
        fail "${name}: --check did not report drift (exit ${RC})"
        show_log "${log}"
    fi
    cmp -s "${WORK_DIR}/orig/${name}.tex" "${file}" || fail "${name}: --check wrote to the file"

    run_fmt "${log}" "manus/chaps/${name}.tex"
    if (( RC != 0 )) || ! grep -qF 'reformatted 1 file(s)' "${log}"; then
        fail "${name}: fmt.sh did not reformat it (exit ${RC})"
        show_log "${log}"
        return
    fi
    grep -qF -- "${want}" "${file}" || { fail "${name}: the result has no line with '${want}'"; show_log "${file}"; }
    if grep -qE '^[[:space:]]*[]}]' "${file}"; then
        fail "${name}: a closing brace or bracket was moved to a line of its own"
        show_log "${file}"
    fi
    [[ "$(typeset_text "${WORK_DIR}/orig/${name}.tex")" == "$(typeset_text "${file}")" ]] || \
        fail "${name}: the kept reformat changed the typeset text"

    run_fmt "${log}" --check "manus/chaps/${name}.tex"
    (( RC == 0 )) || { fail "${name}: the reformatted file is not clean on --check (exit ${RC})"; show_log "${log}"; }
}

# latexindent's rewrite really does change the typeset text, so the refusal is
# for the right reason; fmt.sh then refuses it with the hand-fix hint (the line
# that carries the given phrase), in both modes, and the source keeps every byte.
expect_refused() {
    local name="$1" hint="${2:-alone on its line}"
    local file="${WORK_DIR}/manus/chaps/${name}.tex" log="${WORK_DIR}/${name}.log"
    local cand="${WORK_DIR}/indent/${name}.tex"

    cp "${file}" "${cand}"
    if ! latexindent -m -l="${WORK_DIR}/.latexindent.yaml" -s -w -c "${WORK_DIR}/indent" \
        -g "${WORK_DIR}/indent/indent.log" "${cand}" >/dev/null 2>&1; then
        fail "${name}: latexindent failed on the fixture"
        return
    fi
    if [[ "$(typeset_text "${file}")" == "$(typeset_text "${cand}")" ]]; then
        fail "${name}: latexindent's rewrite keeps the typeset text, so this case no longer exercises the guard"
        return
    fi

    for mode in --check write; do
        if [[ "${mode}" == write ]]; then
            run_fmt "${log}" "manus/chaps/${name}.tex"
        else
            run_fmt "${log}" --check "manus/chaps/${name}.tex"
        fi
        if (( RC != 2 )) || ! grep -qF 'REFUSED: 1 file(s)' "${log}"; then
            fail "${name}: fmt.sh ${mode} did not refuse a rewrite that changes the typeset text (exit ${RC})"
            show_log "${log}"
        fi
        grep -qF -- "${hint}" "${log}" || fail "${name}: the refusal does not give the hand fix ('${hint}')"
        cmp -s "${WORK_DIR}/orig/${name}.tex" "${file}" || fail "${name}: fmt.sh ${mode} wrote to a refused file"
    done
}

# For fixtures where older latexindent (e.g. 3.24.4 in TeX Live 2025) drops a
# space after a closing brace and must be refused, while newer latexindent (in
# TeX Live 2026+) preserves the typeset text and formats cleanly: enforce the
# exact refusal contract whenever latexindent alters typeset text, and enforce
# safe typeset-preserving formatting when latexindent preserves it.
expect_refused_or_safe_reformat() {
    local name="$1" hint="${2:-alone on its line}"
    local file="${WORK_DIR}/manus/chaps/${name}.tex" log="${WORK_DIR}/${name}.log"
    local cand="${WORK_DIR}/indent/${name}.tex"

    cp "${file}" "${cand}"
    if ! latexindent -m -l="${WORK_DIR}/.latexindent.yaml" -s -w -c "${WORK_DIR}/indent" \
        -g "${WORK_DIR}/indent/indent.log" "${cand}" >/dev/null 2>&1; then
        fail "${name}: latexindent failed on the fixture"
        return
    fi

    if [[ "$(typeset_text "${file}")" != "$(typeset_text "${cand}")" ]]; then
        for mode in --check write; do
            if [[ "${mode}" == write ]]; then
                run_fmt "${log}" "manus/chaps/${name}.tex"
            else
                run_fmt "${log}" --check "manus/chaps/${name}.tex"
            fi
            if (( RC != 2 )) || ! grep -qF 'REFUSED: 1 file(s)' "${log}"; then
                fail "${name}: fmt.sh ${mode} did not refuse a rewrite that changes the typeset text (exit ${RC})"
                show_log "${log}"
            fi
            grep -qF -- "${hint}" "${log}" || fail "${name}: the refusal does not give the hand fix ('${hint}')"
            cmp -s "${WORK_DIR}/orig/${name}.tex" "${file}" || fail "${name}: fmt.sh ${mode} wrote to a refused file"
        done
        return
    fi

    run_fmt "${log}" --check "manus/chaps/${name}.tex"
    if (( RC != 0 && RC != 1 )); then
        fail "${name}: fmt.sh --check unexpectedly exited ${RC} on a typeset-preserving rewrite"
        show_log "${log}"
    fi
    cmp -s "${WORK_DIR}/orig/${name}.tex" "${file}" || fail "${name}: --check wrote to the file"

    run_fmt "${log}" "manus/chaps/${name}.tex"
    if (( RC != 0 )); then
        fail "${name}: fmt.sh write unexpectedly exited ${RC} on a typeset-preserving rewrite"
        show_log "${log}"
        return
    fi
    if grep -qE '^[[:space:]]*[]}]' "${file}"; then
        fail "${name}: a closing brace or bracket was moved to a line of its own"
        show_log "${file}"
    fi
    [[ "$(typeset_text "${WORK_DIR}/orig/${name}.tex")" == "$(typeset_text "${file}")" ]] || \
        fail "${name}: the kept reformat changed the typeset text"

    run_fmt "${log}" --check "manus/chaps/${name}.tex"
    (( RC == 0 )) || { fail "${name}: the reformatted file is not clean on --check (exit ${RC})"; show_log "${log}"; }
}

# A file already one sentence per line: --check passes it and writes nothing.
# Given the refused fixture it hand-fixes, it also typesets exactly as that one
# does, so a hint whose fix changes the text fails here.
expect_clean() {
    local name="$1" refused="${2:-}"
    local file="${WORK_DIR}/manus/chaps/${name}.tex" log="${WORK_DIR}/${name}.log"

    run_fmt "${log}" --check "manus/chaps/${name}.tex"
    if (( RC != 0 )) || ! grep -qF 'ok: 1 file(s)' "${log}"; then
        fail "${name}: the file is not clean on --check (exit ${RC})"
        show_log "${log}"
    fi
    cmp -s "${WORK_DIR}/orig/${name}.tex" "${file}" || fail "${name}: --check wrote to the file"
    if [[ -n "${refused}" ]] && \
        [[ "$(typeset_text "${WORK_DIR}/orig/${refused}.tex")" != "$(typeset_text "${file}")" ]]; then
        fail "${name}: the hand fix for ${refused} changes the typeset text"
    fi
}

# 1. A sentence that ends a group keeps the group's closer on its line: the
#    defect-review reproductions, a single sentence in a group after a sentence
#    break, a multi-sentence caption, and an optional argument.
fixture emph <<'EOF'
We counted. \emph{Two things. Three things.} and More.
EOF
expect_reformat emph 'Three things.} and More.'

fixture emph_single <<'EOF'
We found it. Some text \emph{One thing.} and more.
EOF
expect_reformat emph_single 'Some text \emph{One thing.} and more.'

fixture table_title <<'EOF'
\textbf{Table 1. Main results.}
EOF
expect_reformat table_title 'Main results.}'

fixture caption <<'EOF'
\begin{figure}
    \centering
    \caption{Accuracy on the test set. Higher is better.}
    \label{fig:accuracy}
\end{figure}
EOF
expect_reformat caption 'Higher is better.}'

fixture short_title <<'EOF'
\section[Short. Title.]{Long title. Here.}
EOF
expect_reformat short_title 'Title.]{Long title.'

# 2. A closer already alone on its line, as an earlier fmt.sh left a sentence
#    and its `}`, or as an argument spelled over several lines, holds a space
#    the rewrite would drop: refused, and untouched.
fixture split_closer <<'EOF'
\textbf{Table 1.
    Main results.
}
EOF
expect_refused split_closer

fixture split_options <<'EOF'
\includegraphics[
    width=\linewidth
]{figs/accuracy.pdf}
EOF
expect_refused split_options

# 3. The hand fixes the refusal names are clean and typeset as the refused file
#    does. A `{%` wrapper's closer takes the place of the bare `%` above it: that
#    `%` only ate the line end before the `}`, while the line end after it is a
#    space, here between two boxes, that a `%` kept after the `}` would eat. A
#    `{%` group around running prose goes on one line without the `%`, and a
#    sentence that follows a closing brace on its line, which latexindent would
#    join to what precedes it without a space, goes on a line of its own.
fixture wrapper <<'EOF'
\begin{table}
    \centering
    \resizebox{0.4\linewidth}{!}{%
        \begin{tabular}{l}
            a \\
        \end{tabular}%
    }
    \resizebox{0.4\linewidth}{!}{%
        \begin{tabular}{l}
            b \\
        \end{tabular}%
    }
\end{table}
EOF
expect_refused wrapper 'in place of the bare %'

fixture wrapper_fixed <<'EOF'
\begin{table}
    \centering
    \resizebox{0.4\linewidth}{!}{%
        \begin{tabular}{l}
            a \\
        \end{tabular}}
    \resizebox{0.4\linewidth}{!}{%
        \begin{tabular}{l}
            b \\
        \end{tabular}}
\end{table}
EOF
expect_clean wrapper_fixed wrapper

# A closer whose own line ends in `%` keeps that `%` after it.
fixture wrapper_kept <<'EOF'
\begin{figure}
    \centering
    \resizebox{0.4\linewidth}{!}{%
        \begin{tabular}{l}
            a \\
        \end{tabular}%
    }%
    \hfill
\end{figure}
EOF

fixture wrapper_kept_fixed <<'EOF'
\begin{figure}
    \centering
    \resizebox{0.4\linewidth}{!}{%
        \begin{tabular}{l}
            a \\
        \end{tabular}}%
    \hfill
\end{figure}
EOF
expect_clean wrapper_kept_fixed wrapper_kept

fixture prose_group <<'EOF'
The box \mbox{%
the first result%
}
and more.
EOF
expect_refused prose_group 'write it on one line without the %'

fixture prose_group_fixed <<'EOF'
The box \mbox{the first result} and more.
EOF
expect_clean prose_group_fixed prose_group

fixture todo_sentence <<'EOF'
We know. \todo{Fill in the value.} The end.
EOF
expect_refused_or_safe_reformat todo_sentence 'goes on a line of its own'

fixture todo_sentence_fixed <<'EOF'
We know.
\todo{Fill in the value.}
The end.
EOF
expect_clean todo_sentence_fixed todo_sentence

fixture group_sentence <<'EOF'
We see \emph{One thing.} here. The end.
EOF
expect_refused_or_safe_reformat group_sentence 'goes on a line of its own'

fixture group_sentence_fixed <<'EOF'
We see \emph{One thing.} here.
The end.
EOF
expect_clean group_sentence_fixed group_sentence

# A `%` glued to a sentence end, after a command or not, eats the space before
# the next line's sentence, and the split puts it back: refused. Its hand fix,
# the comment on a line of its own, is the one that does not typeset as the
# refused file does: it adds exactly that space, as the hint says.
fixture glued_comment <<'EOF'
The results hold.\footnote{See the log.}% keep tight
More here.
EOF
expect_refused glued_comment "a '%' glued to the end of a sentence"

fixture glued_comment_plain <<'EOF'
The results hold.% keep tight
More here.
EOF
expect_refused glued_comment_plain "a '%' glued to the end of a sentence"

fixture glued_comment_fixed <<'EOF'
The results hold.\footnote{See the log.}
% keep tight
More here.
EOF
expect_clean glued_comment_fixed
[[ "$(typeset_text "${WORK_DIR}/orig/glued_comment_fixed.tex")" == \
    "$(typeset_text "${WORK_DIR}/orig/glued_comment.tex" | sed 's/}More/} More/')" ]] || \
    fail "glued_comment_fixed: the hand fix does more than add the space the glued % ate"

# 4. A period glued to a footnote, a citation, or a label ends its sentence after
#    the command, and one before an escaped or thin space ends none: a break
#    between the period and what follows it would add a space. Such a sentence
#    stays whole on its own line: a sentence after it is split off, and a line
#    that continues it in lowercase is joined to it.
fixture glued <<'EOF'
The results are good.\footnote{See the appendix.}
The value rose by 3.\cite[p.~4]{x}
As shown in the table.\label{tab:x}
We cite Smith et al.\cite{x} and more.
We cite Smith et al.\cite{x}, and more.
We follow Smith et al.\ The results hold.
EOF
expect_clean glued

fixture glued_footnote <<'EOF'
It works well.\footnote{See the appendix.} It is fast.
EOF
expect_reformat glued_footnote 'It works well.\footnote{See the appendix.}'

fixture glued_wrapped <<'EOF'
We cite Smith et al.\cite{x}
and more work.
EOF
expect_reformat glued_wrapped 'We cite Smith et al.\cite{x} and more work.'

fixture glued_thin <<'EOF'
See Fig.\,3 for more. It holds.
EOF
expect_reformat glued_thin 'See Fig.\,3 for more.'

# 5. Protected trees (manus/stys/, manus/figs/srcs/, miles/*/template/) are
#    refused when named explicitly (even via `.` or `..` spellings) and skipped
#    when formatting a wider directory such as `.` or `manus/..`. Default mode
#    formats top-level manus/figs/*.tex while leaving manus/figs/srcs/*.tex alone.
mkdir -p "${WORK_DIR}/manus/stys" "${WORK_DIR}/manus/figs/srcs" "${WORK_DIR}/miles/m1/template"
printf 'First sentence. Second sentence.\n' > "${WORK_DIR}/manus/stys/tpl.tex"
printf 'First sentence. Second sentence.\n' > "${WORK_DIR}/manus/figs/srcs/01_fig.tex"
printf 'First sentence. Second sentence.\n' > "${WORK_DIR}/miles/m1/template/tpl.tex"
printf '\\begin{figure}\n    \\caption{First sentence. Second sentence.}\n\\end{figure}\n' > "${WORK_DIR}/manus/figs/01_fig.tex"
cp "${WORK_DIR}/manus/stys/tpl.tex" "${WORK_DIR}/orig/stys_tpl.tex"
cp "${WORK_DIR}/manus/figs/srcs/01_fig.tex" "${WORK_DIR}/orig/srcs_fig.tex"
cp "${WORK_DIR}/miles/m1/template/tpl.tex" "${WORK_DIR}/orig/miles_tpl.tex"

for bad_target in manus/stys manus/stys/. manus/figs/srcs miles/m1/template; do
    run_fmt "${WORK_DIR}/protected.log" --check "${bad_target}"
    if (( RC != 3 )); then
        fail "protected target ${bad_target}: expected exit 3, got ${RC}"
        show_log "${WORK_DIR}/protected.log"
    fi
done

for wide_target in . manus/..; do
    run_fmt "${WORK_DIR}/wide.log" --check "${wide_target}"
    for leak in manus/stys/tpl.tex manus/figs/srcs/01_fig.tex miles/m1/template/tpl.tex; do
        if grep -qF "${leak}" "${WORK_DIR}/wide.log"; then
            fail "wide target ${wide_target} leaked protected file ${leak}"
            show_log "${WORK_DIR}/wide.log"
        fi
    done
done

# Default run formats top-level manus/figs/01_fig.tex and leaves protected files untouched.
rm -rf "${WORK_DIR}/manus/chaps"
mkdir -p "${WORK_DIR}/manus/chaps"
run_fmt "${WORK_DIR}/default_figs.log"
if (( RC != 0 )) || ! grep -qF 'reformatted 1 file(s)' "${WORK_DIR}/default_figs.log"; then
    fail "default run did not format top-level manus/figs/01_fig.tex (exit ${RC})"
    show_log "${WORK_DIR}/default_figs.log"
fi
grep -qF 'Second sentence.}' "${WORK_DIR}/manus/figs/01_fig.tex" || fail "manus/figs/01_fig.tex was not split into one sentence per line"
cmp -s "${WORK_DIR}/orig/stys_tpl.tex" "${WORK_DIR}/manus/stys/tpl.tex" || fail "manus/stys/tpl.tex was modified"
cmp -s "${WORK_DIR}/orig/srcs_fig.tex" "${WORK_DIR}/manus/figs/srcs/01_fig.tex" || fail "manus/figs/srcs/01_fig.tex was modified"
cmp -s "${WORK_DIR}/orig/miles_tpl.tex" "${WORK_DIR}/miles/m1/template/tpl.tex" || fail "miles/m1/template/tpl.tex was modified"

# 6. Verbatim environments (Verbatim, lstlisting, minted) and hand-split CJK
#    paragraphs (even starting with an ASCII capital like ResNet and containing
#    a period) stay byte-for-byte untouched while English paragraphs still split.
fixture verbatim_and_cjk <<'EOF'
\begin{Verbatim}
  keep   exact   spaces
  First. Second. % literal percent
\end{Verbatim}

ResNet 在 ImageNet 数据集上取得了 76.1\% 的准确率 (He et al. 2016)。
该方法在消融实验中表现出较好的稳定性。
EOF
expect_clean verbatim_and_cjk

fixture mixed_en_cjk <<'EOF'
First English sentence. Second English sentence.

ResNet 在实验上有效。
第二句中文不合并。
EOF
run_fmt "${WORK_DIR}/mixed_en_cjk.log" manus/chaps/mixed_en_cjk.tex
if (( RC != 0 )) || ! grep -qxF 'First English sentence.' "${WORK_DIR}/manus/chaps/mixed_en_cjk.tex" || \
    ! grep -qxF 'ResNet 在实验上有效。' "${WORK_DIR}/manus/chaps/mixed_en_cjk.tex" || \
    ! grep -qxF '第二句中文不合并。' "${WORK_DIR}/manus/chaps/mixed_en_cjk.tex"; then
    fail "mixed_en_cjk: expected English split and CJK lines preserved"
    show_log "${WORK_DIR}/manus/chaps/mixed_en_cjk.tex"
fi

# 7. --check-equiv verifies comment-only anchor changes (for story-chap-drafter trace)
#    and rejects prose, paragraph-break, glued-comment, or verbatim-block changes.
cat > "${WORK_DIR}/equiv_orig.tex" <<'EOF'
Our method reaches 94.2\% accuracy on \url{https://example.org/a%20b}.
Next sentence stays in the same paragraph.

\begin{Verbatim}
  code   spacing
\end{Verbatim}
EOF
cat > "${WORK_DIR}/equiv_traced.tex" <<'EOF'
% src: mates/exp1/results.csv#acc
Our method reaches 94.2\% accuracy on \url{https://example.org/a%20b}.
% src: mates/exp1/results.csv#note
Next sentence stays in the same paragraph.

\begin{Verbatim}
  code   spacing
\end{Verbatim}
EOF
cat > "${WORK_DIR}/equiv_bad_prose.tex" <<'EOF'
% src: mates/exp1/results.csv#acc
Our method reaches 94.3\% accuracy on \url{https://example.org/a%20b}.
Next sentence stays in the same paragraph.

\begin{Verbatim}
  code   spacing
\end{Verbatim}
EOF
cat > "${WORK_DIR}/equiv_bad_par.tex" <<'EOF'
% src: mates/exp1/results.csv#acc
Our method reaches 94.2\% accuracy on \url{https://example.org/a%20b}.

Next sentence stays in the same paragraph.

\begin{Verbatim}
  code   spacing
\end{Verbatim}
EOF
cat > "${WORK_DIR}/equiv_bad_verb.tex" <<'EOF'
Our method reaches 94.2\% accuracy on \url{https://example.org/a%20b}.
Next sentence stays in the same paragraph.

\begin{Verbatim}
  code spacing
\end{Verbatim}
EOF
run_fmt "${WORK_DIR}/eq_ok.log" --check-equiv "${WORK_DIR}/equiv_orig.tex" "${WORK_DIR}/equiv_traced.tex"
(( RC == 0 )) || { fail "--check-equiv rejected comment-only anchor addition (exit ${RC})"; show_log "${WORK_DIR}/eq_ok.log"; }
for bad_eq in equiv_bad_prose equiv_bad_par equiv_bad_verb; do
    run_fmt "${WORK_DIR}/${bad_eq}.log" --check-equiv "${WORK_DIR}/equiv_orig.tex" "${WORK_DIR}/${bad_eq}.tex"
    (( RC == 1 )) || { fail "--check-equiv did not catch ${bad_eq} (exit ${RC})"; show_log "${WORK_DIR}/${bad_eq}.log"; }
done

# 8. Symlink bypass into a protected directory or outside the repository is refused (exit 3).
ln -s ../stys/tpl.tex "${WORK_DIR}/manus/chaps/99_symlink_prot.tex"
run_fmt "${WORK_DIR}/sym_prot.log" --check manus/chaps/99_symlink_prot.tex
if (( RC != 3 )); then
    fail "symlink into manus/stys/ was not refused with exit 3 (got ${RC})"
    show_log "${WORK_DIR}/sym_prot.log"
fi
cmp -s "${WORK_DIR}/orig/stys_tpl.tex" "${WORK_DIR}/manus/stys/tpl.tex" || fail "symlink target manus/stys/tpl.tex was modified"
rm -f "${WORK_DIR}/manus/chaps/99_symlink_prot.tex"

# 9. line_shape() indent-only bypass: a file whose line breaks are already right
#    (e.g. 2-space indent instead of 4-space) is reported clean and keeps its bytes.
fixture indent_only <<'EOF'
\begin{itemize}
  \item First sentence.
  Second sentence.
\end{itemize}
EOF
expect_clean indent_only
run_fmt "${WORK_DIR}/indent_only_write.log" manus/chaps/indent_only.tex
if (( RC != 0 )) || ! grep -qF 'ok: 1 file(s)' "${WORK_DIR}/indent_only_write.log"; then
    fail "indent_only: write mode should report clean without rewriting (exit ${RC})"
    show_log "${WORK_DIR}/indent_only_write.log"
fi
cmp -s "${WORK_DIR}/orig/indent_only.tex" "${WORK_DIR}/manus/chaps/indent_only.tex" || \
    fail "indent_only: write mode rewrote indentation-only file"

# 10. Merged .latexindent.yaml: tabular/align* stay verbatim-exempt (abbreviations
#     and % src: beside \end{tabular} untouched), prose does not merge into
#     \begin{tabular}, and sentence-opening macros/quotes/inline math split cleanly.
fixture exempt_table_math <<'EOF'
Lead sentence before the table.
\begin{table}
    \centering
    \begin{tabular}{ll}
        Smith et al. & 94.2\% \\
        Lee et al.   & 95.1\% \\
    \end{tabular}%
    \caption{First caption sentence.
    Second caption sentence.}
\end{table}

\begin{align*}
    x &= a + b, \\
    y &= c + d.
\end{align*}
After math sentence.
EOF
expect_clean exempt_table_math

fixture macro_openers <<'EOF'
We measure accuracy. \citet{smith2024} report higher scores. \chapref{chap:eval} shows the ablation. ``Direct quote'' applies here. $x > 0$ holds throughout.
EOF
run_fmt "${WORK_DIR}/macro_openers.log" manus/chaps/macro_openers.tex
if (( RC != 0 )) || ! grep -qxF 'We measure accuracy.' "${WORK_DIR}/manus/chaps/macro_openers.tex" || \
    ! grep -qxF '\citet{smith2024} report higher scores.' "${WORK_DIR}/manus/chaps/macro_openers.tex" || \
    ! grep -qxF '\chapref{chap:eval} shows the ablation.' "${WORK_DIR}/manus/chaps/macro_openers.tex" || \
    ! grep -qxF '``Direct quote'\'''\'' applies here.' "${WORK_DIR}/manus/chaps/macro_openers.tex" || \
    ! grep -qxF '$x > 0$ holds throughout.' "${WORK_DIR}/manus/chaps/macro_openers.tex"; then
    fail "macro_openers: expected sentence-opening macros/quotes/math to split onto their own lines"
    show_log "${WORK_DIR}/manus/chaps/macro_openers.tex"
fi
[[ "$(typeset_text "${WORK_DIR}/orig/macro_openers.tex")" == "$(typeset_text "${WORK_DIR}/manus/chaps/macro_openers.tex")" ]] || \
    fail "macro_openers: reformat changed typeset text"
run_fmt "${WORK_DIR}/macro_openers_check.log" --check manus/chaps/macro_openers.tex
(( RC == 0 )) || { fail "macro_openers: not clean after reformat (exit ${RC})"; show_log "${WORK_DIR}/macro_openers_check.log"; }

# 11. Exit code 4 on latexindent execution failure (distinct from exit 2 refusal,
#     and taking precedence over exit 2 when both occur in the same invocation).
fixture fail_indent <<'EOF'
First sentence. Second sentence.
EOF
fixture ref_plus_fail <<'EOF'
\textbf{Table 1.
    Main results.
}
EOF
STUB_BIN="${WORK_DIR}/stub-bin"
mkdir -p "${STUB_BIN}"
REAL_LATEXINDENT="$(command -v latexindent)"
cat > "${STUB_BIN}/latexindent" <<EOF
#!/usr/bin/env bash
for arg in "\$@"; do
    case "\${arg}" in
        *fail_indent.tex) exit 1 ;;
    esac
done
exec "${REAL_LATEXINDENT}" "\$@"
EOF
chmod +x "${STUB_BIN}/latexindent"

RC=0
(cd "${WORK_DIR}" && PATH="${STUB_BIN}:${PATH}" bash execs/scpts/fmt.sh --check manus/chaps/fail_indent.tex) > "${WORK_DIR}/fail_indent_only.log" 2>&1 || RC=$?
if (( RC != 4 )) || ! grep -qF 'warn: latexindent failed on 1 file(s)' "${WORK_DIR}/fail_indent_only.log"; then
    fail "fail_indent: expected exit 4 on latexindent failure (got ${RC})"
    show_log "${WORK_DIR}/fail_indent_only.log"
fi
cmp -s "${WORK_DIR}/orig/fail_indent.tex" "${WORK_DIR}/manus/chaps/fail_indent.tex" || fail "fail_indent: source was modified on failure"

RC=0
(cd "${WORK_DIR}" && PATH="${STUB_BIN}:${PATH}" bash execs/scpts/fmt.sh --check manus/chaps/fail_indent.tex manus/chaps/ref_plus_fail.tex) > "${WORK_DIR}/fail_plus_refused.log" 2>&1 || RC=$?
if (( RC != 4 )) || ! grep -qF 'warn: latexindent failed on 1 file(s)' "${WORK_DIR}/fail_plus_refused.log" || \
    ! grep -qF 'REFUSED: 1 file(s)' "${WORK_DIR}/fail_plus_refused.log"; then
    fail "fail_plus_refused: expected exit 4 precedence over exit 2 refusal (got ${RC})"
    show_log "${WORK_DIR}/fail_plus_refused.log"
fi
cmp -s "${WORK_DIR}/orig/ref_plus_fail.tex" "${WORK_DIR}/manus/chaps/ref_plus_fail.tex" || fail "ref_plus_fail: source was modified"

if (( FAILURES > 0 )); then
    printf '%d fmt fixture failure(s).\n' "${FAILURES}"
    exit 1
fi
printf 'ok    fmt: group closers, --check, glued commands, refusal guard, exit-4 precedence, line_shape indent bypass, tabular/align* & macro-opener rules, protected trees & symlink-bypass refusal, Verbatim and CJK paragraph preservation, and --check-equiv all verified\n'
