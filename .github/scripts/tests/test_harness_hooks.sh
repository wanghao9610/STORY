#!/usr/bin/env bash
# Run the nine harnesses' hooks in a disposable project with Python and jq
# blocked: every payload is read and every reply written through
# .agents/scripts/json.sh alone. Payload text is data and is never executed.
set -eu
p=story
repo=$(cd "$(dirname "$0")/../../.." && pwd -P)
source "$repo/.agents/scripts/json.sh"
sandbox=$(mktemp -d "${TMPDIR:-/tmp}/${p}-hook-tests.XXXXXX")
sandbox=$(cd "$sandbox" && pwd -P)
trap 'rm -rf "$sandbox"' EXIT
project=$sandbox/project
mkdir -p "$project" "$sandbox/bin" "$sandbox/tmp" "$sandbox/kimi"
export PROBE_LOG=$sandbox/probe.log
for executable in python python3 jq perl; do
    cat > "$sandbox/bin/$executable" <<'BLOCK'
#!/bin/sh
printf '%s\n' "$0 $*" >> "$PROBE_LOG"
exit 97
BLOCK
    chmod +x "$sandbox/bin/$executable"
done
export PATH="$sandbox/bin:$PATH"
export TMPDIR=$sandbox/tmp
export KIMI_CODE_HOME=$sandbox/kimi
export CLAUDE_PROJECT_DIR=$project QWEN_PROJECT_DIR=$project DEVIN_PROJECT_DIR=$project
git -C "$project" init -q
mkdir -p "$project/.agents"
cp -R "$repo/.agents/scripts" "$project/.agents/"
hosts='claude codex qwen dsh cursor kimi-code pi agy devin'
hook_dir() {
    case "$1" in
        pi) printf '.pi/extensions/%s-hooks' "$p" ;;
        agy) printf '.agy/hooks' ;;
        *) printf '.%s/hooks' "$1" ;;
    esac
}
for host in $hosts; do
    directory=$(hook_dir "$host")
    mkdir -p "$project/$directory"
    cp "$repo/$directory/"*.sh "$project/$directory/"
done
cases=0 assertions=0 name=setup data=''
case_() { cases=$((cases + 1)); name=$*; }
fail() { printf 'FAIL %s: %s\n%s\n' "$name" "$*" "$data" >&2; exit 1; }
assert_equal() { assertions=$((assertions + 1)); [ "$data" = "$1" ] || fail "expected: $1"; }
assert_contains() { assertions=$((assertions + 1)); case "$data" in *"$1"*) ;; *) fail "missing: $1" ;; esac; }
assert_json() {
    local expression=$1
    shift
    assertions=$((assertions + 1))
    printf '%s\n' "$data" | "${p}_json_eval" "$expression" "$@" >/dev/null || fail "$expression"
}
hook_path() { hook=$project/$(hook_dir "$1")/${p}_$2.sh; }
run() {
    local expected=$1 input=$2 script=$3 status=0
    shift 3
    data=$(cd "$project" && printf '%s' "$input" | "$BASH" "$script" "$@" 2> "$sandbox/stderr") || status=$?
    assertions=$((assertions + 1))
    [ "$status" -eq "$expected" ] || fail "exit $status, expected $expected: $(cat "$sandbox/stderr")"
}
write() { mkdir -p "$(dirname "$project/$1")"; printf '%s\n' "$2" > "$project/$1"; }
tool_input() { "${p}_json_new" 'r=object(); x=object(); put(x,a(1),string(a(2))); put(r,"tool_input",x); print json(r)' "$@"; }
agy_call() { "${p}_json_new" 'r=object(); tc=object(); args=object(); put(args,a(1),string(a(2))); put(tc,"args",args); put(r,"toolCall",tc); print json(r)' "$@"; }

# Model ids: each harness reads its own transcript shape.
write claude.jsonl '{"type":"assistant","message":{"model":"claude-old"}}
{"type":"assistant","message":{"model":"claude-current"}}
{"type":"assistant","isSidechain":true,"message":{"model":"delegate-other"}}
{"type":"assistant","message":{"model":"<synthetic>"}}'
hook_path claude model_id
case_ 'Claude live transcript wins over stale session model'
run 0 '' "$hook" --resolve "$project/claude.jsonl" claude-old
assert_equal claude-current
case_ 'Claude unreadable transcript uses exact session fallback'
run 0 '' "$hook" --resolve "$project/absent" 'claude-fallback[1m]'
assert_equal 'claude-fallback[1m]'
case_ 'Claude --subagent injects SubagentStart delegate provenance command'
payload=$("${p}_json_object" session_id 'sess' transcript_path "$project/claude.jsonl" agent_id 'a1')
run 0 "$payload" "$hook" --subagent
assert_json 'if(!(equal(at(r,".hookSpecificOutput.hookEventName"),parse("\"SubagentStart\"")) && index(val(at(r,".hookSpecificOutput.additionalContext")),"subagents/agent-a1.jsonl"))) exit 1'
model_literal='model "quoted" \ $(touch payload-executed)'
transcript_literal="$project/trace \"quoted\" \\ \$(touch payload-executed).jsonl"
for host in claude codex qwen dsh; do
    hook_path "$host" model_id
    case_ "$host payload extraction and JSON encoding"
    payload=$("${p}_json_object" model "$model_literal" transcript_path "$transcript_literal")
    run 0 "$payload" "$hook"
    assert_json 'if(!(equal(at(r,".hookSpecificOutput.hookEventName"),parse("\"SessionStart\"")) && (type(at(r,".hookSpecificOutput.additionalContext"))=="string"))) exit 1'
    case_ "$host absent model and transcript remain unrecorded"
    run 0 '{}' "$hook"
    assert_json 'if(!index(val(at(r,".hookSpecificOutput.additionalContext")),"unrecorded")) exit 1'
done
write codex.jsonl '{"type":"turn_context","payload":{"model":"gpt-old"}}
{"type":"assistant","message":{"model":"ignored"}}
{"type":"turn_context","payload":{"model":"gpt-current"}}'
hook_path codex model_id
case_ 'Codex live turn_context overrides stale session model'
run 0 '' "$hook" --resolve "$project/codex.jsonl" gpt-old
assert_equal gpt-current
write qwen.jsonl '{"type":"assistant","model":"qwen-old"}
{"type":"user","model":"ignored"}
{"type":"assistant","model":"qwen-current"}'
hook_path qwen model_id
case_ 'Qwen uses last assistant model'
run 0 '' "$hook" --resolve "$project/qwen.jsonl" qwen-start
assert_equal qwen-current
write dsh.jsonl '{"type":"request/context","data":{"provider":"old","model":"old"}}
packed non-json chunk
{"type":"request/header","data":{"header":{"config":{"provider":"deepseek","model":"deepseek-new"}}}}
partial tail'
hook_path dsh model_id
case_ 'DSH last route handles header shape and invalid lines'
run 0 '' "$hook" --resolve "$project/dsh.jsonl"
assert_equal deepseek/deepseek-new
hook_path cursor model_id
case_ 'Cursor model_id takes precedence and is JSON-encoded'
run 0 '{"model_id":"cursor \"exact\"","model":"cursor-generic"}' "$hook"
assert_json 'if(!index(val(at(r,".additional_context")),"cursor \"exact\"") || index(val(at(r,".additional_context")),"cursor-generic")) exit 1'
case_ 'Cursor missing model remains unrecorded'
run 0 '{}' "$hook"
assert_json 'if(!index(val(at(r,".additional_context")),"unrecorded")) exit 1'
printf '%s\n' 'default_model = "kimi-test-model" # fixture' > "$KIMI_CODE_HOME/config.toml"
hook_path kimi-code model_id
case_ 'Kimi configured model injects plain provenance'
run 0 '{"session_id":"model-session"}' "$hook"
assert_contains kimi-test-model
case_ 'Kimi model injection deduplicates the session'
run 0 '{"session_id":"model-session"}' "$hook"
assert_equal ''
printf "%s\n" "default_model = 'kimi-single' # literal TOML string" > "$KIMI_CODE_HOME/config.toml"
case_ 'Kimi strips single quotes from literal TOML default_model and sanitizes session_id'
run 0 '{"session_id":"a/b/../single-session"}' "$hook"
assert_contains 'id is kimi-single,'
case_ 'Kimi deduplicates sanitized session_id containing slashes'
run 0 '{"session_id":"a/b/../single-session"}' "$hook"
assert_equal ''
hook_path pi model_id
case_ 'Pi preserves runtime model text'
run 0 '' "$hook" "$model_literal"
assert_contains "$model_literal"
hook_path agy model_id
write agy.jsonl '{"step_index":0,"type":"USER_INPUT","content":"hi"}
{"step_index":1,"type":"PLANNER_RESPONSE","model":"gemini-old"}
{"step_index":2,"type":"PLANNER_RESPONSE","model":"gemini-current"}
{"step_index":3,"type":"PLANNER_RESPONSE","model":"auto"}'
case_ 'Antigravity --resolve reads the latest concrete PLANNER_RESPONSE model'
run 0 '' "$hook" --resolve "$project/agy.jsonl" gemini-old
assert_equal gemini-current
case_ 'Antigravity --resolve recovers concrete model when session started as auto'
run 0 '' "$hook" --resolve "$project/agy.jsonl" auto
assert_equal gemini-current
case_ 'Antigravity --resolve falls back to concrete session model when transcript is unreadable'
run 0 '' "$hook" --resolve "$project/absent" gemini-fallback
assert_equal gemini-fallback
case_ 'Antigravity --resolve stays empty for auto fallback when transcript is unreadable'
run 0 '' "$hook" --resolve "$project/absent" auto
assert_equal ''
case_ 'Antigravity SessionStart with transcriptPath injects shell-quoted --resolve command'
payload=$("${p}_json_object" modelName "$model_literal" transcriptPath "$transcript_literal")
run 0 "$payload" "$hook"
printf -v quoted_transcript '%q' "$transcript_literal"
printf -v quoted_model '%q' "$model_literal"
assert_json 'if(!index(val(at(r,".injectSteps[0].systemMessage.systemMessage")),a(1) " " a(2))) exit 1' "$quoted_transcript" "$quoted_model"
case_ 'Antigravity SessionStart with auto modelName and transcriptPath still injects --resolve'
payload=$("${p}_json_object" modelName auto transcriptPath "$project/agy.jsonl")
run 0 "$payload" "$hook"
assert_json 'if(!index(val(at(r,".injectSteps[0].systemMessage.systemMessage")),"--resolve")) exit 1; if(index(val(at(r,".injectSteps[0].systemMessage.systemMessage"))," auto ")) exit 1'
case_ 'Antigravity injects a concrete modelName via injectSteps when no transcriptPath'
run 0 '{"modelName":"gemini-2.5-pro"}' "$hook"
assert_json 'if(!index(val(at(r,".injectSteps[0].systemMessage.systemMessage")),"gemini-2.5-pro")) exit 1'
case_ 'Antigravity treats auto modelName without transcriptPath as unrecorded'
run 0 '{"modelName":"auto"}' "$hook"
assert_json 'if(!index(val(at(r,".injectSteps[0].systemMessage.systemMessage")),"unrecorded")) exit 1'
hook_path devin model_id
case_ 'Devin SessionStart without model stays unrecorded'
run 0 '{"source":"startup","session_id":"devin-s1"}' "$hook"
assert_json 'if(!(equal(at(r,".hookSpecificOutput.hookEventName"),parse("\"SessionStart\"")) && index(val(at(r,".hookSpecificOutput.additionalContext")),"unrecorded"))) exit 1'

# Memory: every copy derives the project root from its own path.
for host in $hosts; do
    hook_path "$host" memory
    case_ "$host empty memory is silent"
    run 0 '{}' "$hook"
    assert_equal ''
done
summary='Use "quoted" paths and \ separators; $(touch payload-executed) stays text.'
write ".$p/memory/new.md" "---
type: decision
scope: project
verified: 2099-01-01
summary: $summary
---
Owned body."
write ".$p/memory/old.md" '---
type: env
scope: machine:test
verified: 2000-01-01
summary: Old environment
---'
write ".$p/memory/local/local.md" '---
type: pitfall
scope: machine:test
verified: 2098-01-01
---
Fallback body sentence.'
mkdir -p "$project/.$p/memory/00_dir.md"
ln -s /nonexistent/broken "$project/.$p/memory/01_broken.md"
printf -- '---\r\ntype: insight\r\nscope: global\r\nverified: 2099-01-02\r\nsummary: CRLF parses cleanly\r\n---\r\n' > "$project/.$p/memory/02_crlf.md"
index=''
for host in $hosts; do
    hook_path "$host" memory
    case_ "$host lists shared and local memory with stale flags (tolerating dirs/broken symlinks and stripping CRLF)"
    run 0 '' "$hook" --list
    assert_contains "Shared (.$p/memory/):"
    assert_contains "Machine-local (.$p/memory/local/):"
    assert_contains "$summary"
    assert_contains 'Fallback body sentence.'
    assert_contains '[stale: verify before relying on it]'
    assert_contains 'CRLF parses cleanly'
    case "$data" in *$'\r'*) fail 'left raw CR byte in listed memory' ;; esac
    if [ -z "$index" ]; then index=$data; else assert_equal "$index"; fi
    case_ "$host injects memory in its native output format"
    run 0 '{"session_id":"memory-session"}' "$hook"
    case "$host" in
        cursor) assert_json 'if(!index(val(at(r,".additional_context")),a(1))) exit 1' "$summary" ;;
        agy) assert_json 'if(!index(val(at(r,".injectSteps[0].systemMessage.systemMessage")),a(1))) exit 1' "$summary" ;;
        kimi-code|pi) assert_contains "$summary" ;;
        *) assert_json 'if(!(equal(at(r,".hookSpecificOutput.hookEventName"),parse("\"SessionStart\"")))) exit 1; if(!index(val(at(r,".hookSpecificOutput.additionalContext")),a(1))) exit 1' "$summary" ;;
    esac
done
hook_path claude memory
case_ 'Claude memory --subagent emits SubagentStart event'
run 0 '{}' "$hook" --subagent
assert_json 'if(!(equal(at(r,".hookSpecificOutput.hookEventName"),parse("\"SubagentStart\"")) && index(val(at(r,".hookSpecificOutput.additionalContext")),a(1)))) exit 1' "$summary"

# Involve level: the typed command's token, never discussion or a sidechain.
cat > "$sandbox/level.sh" <<LEVEL
#!/usr/bin/env bash
. "\$1"
${p}_involve_level "\$2" "\$3"
LEVEL
write .env 'INVOLVE=high'
level_helper=$project/.claude/hooks/${p}_involve_level.sh
level_payload=$("${p}_json_object" transcript_path "$project/involve.jsonl")
case_ 'Involve defaults to project environment'
run 0 '' "$sandbox/level.sh" "$level_helper" '{}' "$project"
assert_equal high
write involve.jsonl "{\"type\":\"user\",\"message\":{\"content\":\"<command-name>/$p-auto</command-name><command-args>goal involve=low</command-args>\"}}
{\"type\":\"user\",\"message\":{\"content\":\"Discussion about involve=high\"}}
{\"type\":\"user\",\"isSidechain\":true,\"message\":{\"content\":\"<command-name>/$p-auto</command-name><command-args>goal involve=high</command-args>\"}}"
case_ 'Involve uses the typed token and ignores discussion and sidechain'
run 0 '' "$sandbox/level.sh" "$level_helper" "$level_payload" "$project"
assert_equal low
printf '%s\n' "{\"type\":\"assistant\",\"message\":{\"content\":[{\"type\":\"tool_use\",\"name\":\"Skill\",\"input\":{\"skill\":\"$p-flow-status\",\"args\":\"\"}}]}}" >> "$project/involve.jsonl"
case_ 'Involve tokenless Skill does not reset the user level'
run 0 '' "$sandbox/level.sh" "$level_helper" "$level_payload" "$project"
assert_equal low
printf '%s\n' "{\"type\":\"assistant\",\"message\":{\"content\":[{\"type\":\"tool_use\",\"name\":\"Skill\",\"input\":{\"skill\":\"$p-flow-status\",\"args\":\"x involve=medium\"}}]}}" >> "$project/involve.jsonl"
case_ 'Involve follows a forwarded Skill token'
run 0 '' "$sandbox/level.sh" "$level_helper" "$level_payload" "$project"
assert_equal medium
printf '%s\n' "{\"type\":\"user\",\"message\":{\"content\":\"<command-name>/$p-flow-status</command-name>\"}}" >> "$project/involve.jsonl"
case_ 'Involve next typed command without a token restores the environment'
run 0 '' "$sandbox/level.sh" "$level_helper" "$level_payload" "$project"
assert_equal high
printf '%s\n' "{\"type\":\"assistant\",\"message\":{\"content\":[{\"type\":\"tool_use\",\"name\":\"Skill\",\"input\":{\"skill\":\"$p-chap-drafter\",\"args\":\"3 involve=low\"}}]}}" >> "$project/involve.jsonl"
case_ 'Involve Skill call never lowers below user/env level (Skill-only-escalate)'
run 0 '' "$sandbox/level.sh" "$level_helper" "$level_payload" "$project"
assert_equal high

# Edit gates allow ordinary project files at low involvement only.
write .env 'INVOLVE=low'
mkdir -p "$project/manus" "$project/mates"
ln -s "$project/mates" "$project/manus/link_mates"
ln -s "$sandbox" "$project/manus/link_out"
for host in claude qwen devin agy; do
    hook_path "$host" involve_gate
    for edited in "$project/src/quoted file.txt" "$project/.env" "$project/src/../outside" \
        "$project/mates/x.csv" "$project/Mates/x.csv" "$project/degree/profile.tex" "$project/Degree/profile.tex" \
        "$project/miles/m1/feedback/r.md" "$project/Miles/m1/Feedback/r.md" \
        "$project/manus/link_mates/x.csv" "$project/manus/link_out/escape.tex" \
        "$project//mates/x.csv" "$project//degree/profile.tex" "$project//.git/config" "$sandbox/outside"; do
        if [ "$host" = agy ]; then payload=$(agy_call TargetFile "$edited"); else payload=$(tool_input file_path "$edited"); fi
        run 0 "$payload" "$hook"
        if [ "$edited" = "$project/src/quoted file.txt" ]; then
            case_ "$host edit gate allows an ordinary project file"
            case "$host" in
                agy) assert_json 'if(!(equal(at(r,".decision"),parse("\"auto_approve\"")) && equal(at(r,".reason"),parse("\"involve=low\"")))) exit 1' ;;
                devin) assert_json 'if(!equal(at(r,".decision"),parse("\"approve\""))) exit 1' ;;
                *) assert_json 'if(!(equal(at(r,".hookSpecificOutput.permissionDecision"),parse("\"allow\"")) && equal(at(r,".hookSpecificOutput.permissionDecisionReason"),parse("\"involve=low\"")))) exit 1' ;;
            esac
        else
            case_ "$host edit gate leaves $edited undecided"
            assert_equal ''
        fi
    done
done
# Antigravity CLI passes Path on write_file/edit_file, and resolves per-invocation
# involve= from transcriptPath with .env fallback.
hook_path agy involve_gate
for tool in write_file edit_file; do
    case_ "Antigravity involve gate auto-approves CLI $tool via Path at INVOLVE=low"
    payload=$("${p}_json_new" 'r=object(); tc=object(); args=object(); put(args,"Path",string(a(1))); put(tc,"name",string(a(2))); put(tc,"args",args); put(r,"toolCall",tc); print json(r)' "$project/src/quoted file.txt" "$tool")
    run 0 "$payload" "$hook"
    assert_json 'if(!equal(at(r,".decision"),parse("\"auto_approve\""))) exit 1'
done
for edited in "$project/.env" "$project/src/../outside" "$project/mates/x.csv" "$project/degree/profile.tex" "$project/miles/m1/feedback/r.md" "$sandbox/outside"; do
    case_ "Antigravity involve gate leaves protected or outside Path undecided: $edited"
    run 0 "$(agy_call Path "$edited")" "$hook"
    assert_equal ''
done
write .env 'INVOLVE=medium'
write agy-involve-low.jsonl "{\"type\":\"USER_INPUT\",\"content\":\"<USER_REQUEST>\n/$p-chap-drafter 3 involve=low\n</USER_REQUEST>\n<ADDITIONAL_METADATA>x</ADDITIONAL_METADATA>\"}"
case_ 'Antigravity involve gate honors per-invocation involve=low over INVOLVE=medium in .env'
payload=$("${p}_json_new" 'r=object(); tc=object(); args=object(); put(args,"Path",string(a(1))); put(tc,"args",args); put(r,"toolCall",tc); put(r,"transcriptPath",string(a(2))); print json(r)' "$project/src/example.sh" "$project/agy-involve-low.jsonl")
run 0 "$payload" "$hook"
assert_json 'if(!equal(at(r,".decision"),parse("\"auto_approve\""))) exit 1'
write agy-involve-chat.jsonl "{\"type\":\"USER_INPUT\",\"content\":\"<USER_REQUEST>\nplease explain /$p-auto involve=low\n</USER_REQUEST>\"}"
case_ 'Antigravity involve gate ignores non-leading slash mention in plain chat'
payload=$("${p}_json_new" 'r=object(); tc=object(); args=object(); put(args,"Path",string(a(1))); put(tc,"args",args); put(r,"toolCall",tc); put(r,"transcriptPath",string(a(2))); print json(r)' "$project/src/example.sh" "$project/agy-involve-chat.jsonl")
run 0 "$payload" "$hook"
assert_equal ''
write agy-involve-reset.jsonl "{\"type\":\"USER_INPUT\",\"content\":\"<USER_REQUEST>\n/$p-chap-drafter 3 involve=low\n</USER_REQUEST>\"}
{\"type\":\"USER_INPUT\",\"content\":\"<USER_REQUEST>\n/$p-flow-status\n</USER_REQUEST>\"}"
case_ 'Antigravity involve gate falls back to .env after a later bare command'
payload=$("${p}_json_new" 'r=object(); tc=object(); args=object(); put(args,"Path",string(a(1))); put(tc,"args",args); put(r,"toolCall",tc); put(r,"transcriptPath",string(a(2))); print json(r)' "$project/src/example.sh" "$project/agy-involve-reset.jsonl")
run 0 "$payload" "$hook"
assert_equal ''
write agy-involve-goal.jsonl "{\"type\":\"USER_INPUT\",\"content\":\"<USER_REQUEST>\n/goal /$p-auto finish chapter 3 involve=low\n</USER_REQUEST>\"}"
case_ 'Antigravity involve gate honors wrapped /goal /story-auto involve=low over .env medium'
payload=$("${p}_json_new" 'r=object(); tc=object(); args=object(); put(args,"Path",string(a(1))); put(tc,"args",args); put(r,"toolCall",tc); put(r,"transcriptPath",string(a(2))); print json(r)' "$project/src/example.sh" "$project/agy-involve-goal.jsonl")
run 0 "$payload" "$hook"
assert_json 'if(!equal(at(r,".decision"),parse("\"auto_approve\""))) exit 1'
printf '%s\n' "{\"type\":\"USER_INPUT\",\"content\":\"<USER_REQUEST>\n/goal /$p-flow-status\n</USER_REQUEST>\"}" >> "$project/agy-involve-goal.jsonl"
case_ 'Antigravity involve gate falls back to .env after a later wrapped bare /goal /story-flow-status'
run 0 "$payload" "$hook"
assert_equal ''
write agy-involve-swarm.jsonl "{\"type\":\"USER_INPUT\",\"content\":\"<USER_REQUEST>\n/swarm draft chapter 3 involve=low\n</USER_REQUEST>\"}"
case_ 'Antigravity involve gate honors standalone /swarm involve=low over .env medium'
payload=$("${p}_json_new" 'r=object(); tc=object(); args=object(); put(args,"Path",string(a(1))); put(tc,"args",args); put(r,"toolCall",tc); put(r,"transcriptPath",string(a(2))); print json(r)' "$project/src/example.sh" "$project/agy-involve-swarm.jsonl")
run 0 "$payload" "$hook"
assert_json 'if(!equal(at(r,".decision"),parse("\"auto_approve\""))) exit 1'
for prot in "$project/mates/x.csv" "$project/degree/profile.tex" "$project/miles/m1/feedback/r.md" "$project/.env"; do
    case_ "Antigravity involve gate still blocks protected path under /swarm involve=low: $prot"
    prot_payload=$("${p}_json_new" 'r=object(); tc=object(); args=object(); put(args,"Path",string(a(1))); put(tc,"args",args); put(r,"toolCall",tc); put(r,"transcriptPath",string(a(2))); print json(r)' "$prot" "$project/agy-involve-swarm.jsonl")
    run 0 "$prot_payload" "$hook"
    assert_equal ''
done
printf '%s\n' '{"type":"USER_INPUT","content":"<USER_REQUEST>\nplease use swarm involve=high\n</USER_REQUEST>"}' >> "$project/agy-involve-swarm.jsonl"
case_ 'Antigravity involve gate ignores non-command swarm prose'
run 0 "$payload" "$hook"
assert_json 'if(!equal(at(r,".decision"),parse("\"auto_approve\""))) exit 1'
printf '%s\n' '{"type":"USER_INPUT","content":"<USER_REQUEST>\n/swarm start next chapter\n</USER_REQUEST>"}' >> "$project/agy-involve-swarm.jsonl"
case_ 'Antigravity involve gate resets to .env medium on tokenless /swarm'
run 0 "$payload" "$hook"
assert_equal ''
printf '%s\n' '{"type":"USER_INPUT","content":"<USER_REQUEST>\n/teamwork audit chapter 3 involve=low\n</USER_REQUEST>"}' >> "$project/agy-involve-swarm.jsonl"
case_ 'Antigravity involve gate honors standalone /teamwork involve=low over .env medium'
run 0 "$payload" "$hook"
assert_json 'if(!equal(at(r,".decision"),parse("\"auto_approve\""))) exit 1'
printf '%s\n' "{\"type\":\"USER_INPUT\",\"content\":\"<USER_REQUEST>\n/swarm /$p-auto draft ch3 stop=mentions involve=low here\n</USER_REQUEST>\"}" >> "$project/agy-involve-swarm.jsonl"
case_ 'Antigravity involve gate respects stop= boundary in /swarm /story-auto and resets to .env medium'
run 0 "$payload" "$hook"
assert_equal ''
printf '%s\n' "{\"type\":\"USER_INPUT\",\"content\":\"<USER_REQUEST>\n/swarm /$p-auto draft ch3 involve=low\n</USER_REQUEST>\"}" >> "$project/agy-involve-swarm.jsonl"
case_ 'Antigravity involve gate honors wrapped /swarm /story-auto involve=low over .env medium'
run 0 "$payload" "$hook"
assert_json 'if(!equal(at(r,".decision"),parse("\"auto_approve\""))) exit 1'
write .env 'INVOLVE=low'
write agy-involve-high.jsonl "{\"type\":\"USER_INPUT\",\"content\":\"<USER_REQUEST>\n/$p-chap-drafter 3 involve=high\n</USER_REQUEST>\"}"
case_ 'Antigravity involve gate honors per-invocation involve=high over INVOLVE=low in .env'
payload=$("${p}_json_new" 'r=object(); tc=object(); args=object(); put(args,"Path",string(a(1))); put(tc,"args",args); put(r,"toolCall",tc); put(r,"transcriptPath",string(a(2))); print json(r)' "$project/src/example.sh" "$project/agy-involve-high.jsonl")
run 0 "$payload" "$hook"
assert_equal ''
hook_path codex involve_gate
case_ 'Codex patch gate allows an ordinary multiline patch'
run 0 "$(tool_input command '*** Begin Patch
*** Update File: src/example.sh
@@
-old
+new
*** End Patch')" "$hook"
assert_json 'if(!equal(at(r,".hookSpecificOutput.decision.behavior"),parse("\"allow\""))) exit 1'
for bad_patch in '*** Begin Patch
*** Delete File: src/example.sh
*** End Patch' '*** Begin Patch
*** Update File: src/example.sh
*** Move to: src/moved.sh
*** End Patch'; do
    case_ 'Codex patch gate leaves Delete File and Move to undecided'
    run 0 "$(tool_input command "$bad_patch")" "$hook"
    assert_equal ''
done
write codex-involve-high.jsonl '{"type":"event_msg","payload":{"type":"user_message","message":"$story-chap-drafter 3 involve=high"}}'
case_ 'Codex patch gate honors transcript involve=high over .env low'
payload=$("${p}_json_new" 'r=object(); x=object(); put(x,"command",string(a(1))); put(r,"tool_input",x); put(r,"transcript_path",string(a(2))); print json(r)' '*** Begin Patch
*** Update File: src/example.sh
@@
-old
+new
*** End Patch' "$project/codex-involve-high.jsonl")
run 0 "$payload" "$hook"
assert_equal ''
write qwen-involve-high.jsonl '{"type":"user","message":{"role":"user","parts":[{"text":"/story-chap-drafter 3 involve=high"}]}}'
hook_path qwen involve_gate
case_ 'Qwen edit gate honors transcript involve=high over .env low'
payload=$("${p}_json_new" 'r=object(); x=object(); put(x,"file_path",string(a(1))); put(r,"tool_input",x); put(r,"transcript_path",string(a(2))); print json(r)' "$project/src/example.sh" "$project/qwen-involve-high.jsonl")
run 0 "$payload" "$hook"
assert_equal ''

# Symlinked project root works across all five edit gates.
link_project="$sandbox/link-project"
ln -s "$project" "$link_project"
for host in claude qwen devin agy codex; do
    case_ "$host edit gate allows ordinary file under symlinked project root"
    case "$host" in
        agy)
            run 0 "$(agy_call Path "$project/src/example.sh")" "$link_project/.agy/hooks/${p}_involve_gate.sh"
            assert_json 'if(!equal(at(r,".decision"),parse("\"auto_approve\""))) exit 1' ;;
        codex)
            run 0 "$(tool_input command '*** Begin Patch
*** Update File: src/example.sh
@@
-old
+new
*** End Patch')" "$link_project/.codex/hooks/${p}_involve_gate.sh"
            assert_json 'if(!equal(at(r,".hookSpecificOutput.decision.behavior"),parse("\"allow\""))) exit 1' ;;
        devin)
            DEVIN_PROJECT_DIR="$link_project" run 0 "$(tool_input file_path "$project/src/example.sh")" "$project/.devin/hooks/${p}_involve_gate.sh"
            assert_json 'if(!equal(at(r,".decision"),parse("\"approve\""))) exit 1' ;;
        claude)
            CLAUDE_PROJECT_DIR="$link_project" run 0 "$(tool_input file_path "$project/src/example.sh")" "$project/.claude/hooks/${p}_involve_gate.sh"
            assert_json 'if(!equal(at(r,".hookSpecificOutput.permissionDecision"),parse("\"allow\""))) exit 1' ;;
        qwen)
            QWEN_PROJECT_DIR="$link_project" run 0 "$(tool_input file_path "$project/src/example.sh")" "$project/.qwen/hooks/${p}_involve_gate.sh"
            assert_json 'if(!equal(at(r,".hookSpecificOutput.permissionDecision"),parse("\"allow\""))) exit 1' ;;
    esac
done

# Shell gates: ordinary reads pass, red lines keep their prompt.
for host in claude devin; do
    hook_path "$host" bash_gate
    case_ "$host shell gate allows ordinary inspection"
    run 0 "$(tool_input command 'rg --files src')" "$hook"
    case "$host" in
        devin) assert_json 'if(!equal(at(r,".decision"),parse("\"approve\""))) exit 1' ;;
        *) assert_json 'if(!equal(at(r,".hookSpecificOutput.permissionDecision"),parse("\"allow\""))) exit 1' ;;
    esac
    for command_text in 'rm old-file' 'git push origin main' 'sudo make install' 'find . -delete' \
        'if true; then git push origin main; fi' '{ rm -rf build; }' '! rm -rf build' \
        'xargs -I {} rm -rf {}' 'env -u HOME rm -rf manus' 'FOO="bar baz" rm -rf manus' \
        'echo x > .env' 'cp a .claude/settings.json' 'echo x > ../outside' 'git restore ./*' \
        'curl -d "k=v" https://example.org/' 'curl -X POST https://example.org/' \
        'python3 -c "open(\"x\",\"w\")"' 'echo "use cat <<EOF here"
rm -rf wkdrs/old'; do
        case_ "$host shell gate leaves $command_text undecided"
        run 0 "$(tool_input command "$command_text")" "$hook"
        assert_equal ''
    done
done

# Commit guards: every envelope declines the same commands and permits the same.
guard_payload() { # $1 = host, $2 = command
    case "$1" in
        cursor) "${p}_json_object" command "$2" ;;
        agy) agy_call CommandLine "$2" ;;
        *) tool_input command "$2" ;;
    esac
}
for host in $hosts; do
    hook_path "$host" commit_guard
    for command_text in 'git add -A' 'git stage -A' 'git add ./*' 'git rebase main' 'git reset --hard' \
        'git branch -D draft' 'env git add -A' 'env -u FOO git reset --hard' 'env -C "my dir" git reset --hard' \
        'env -S "FOO=1 git reset --hard"' 'bash -ce "git reset --hard"' 'bash -c -e "git reset --hard"' 'bash -c -- "git reset --hard"' \
        'FOO="bar baz" git reset --hard' 'xargs -I {} git add -A' 'timeout -s KILL 30 git push --force' \
        'git commit -m "msg" --amend' '{ git add -A; }' 'if true; then git add -A; fi' \
        'echo x | xargs git add -A' 'GIT_DIR=.git git commit --amend' 'time git rebase main' 'git add ./' \
        'git checkout -fB main origin/main' 'git switch -fC topic' 'git tag -d freeze/v1'; do
        case_ "$host guard declines $command_text"
        case "$host" in cursor|devin) expected=2 ;; pi) expected=1 ;; *) expected=0 ;; esac
        if [ "$host" = pi ]; then run "$expected" '' "$hook" "$command_text"
        else run "$expected" "$(guard_payload "$host" "$command_text")" "$hook"; fi
        case "$host" in
            cursor) assert_json 'if(!(equal(at(r,".permission"),parse("\"deny\"")) && length(val(at(r,".agent_message")))>0)) exit 1' ;;
            pi) assert_contains declined ;;
            agy) assert_json 'if(!(equal(at(r,".decision"),parse("\"deny\"")) && length(val(at(r,".reason")))>0)) exit 1' ;;
            devin) assert_json 'if(!(equal(at(r,".decision"),parse("\"block\"")) && length(val(at(r,".reason")))>0)) exit 1' ;;
            *) assert_json 'if(!equal(at(r,".hookSpecificOutput.permissionDecision"),parse("\"deny\""))) exit 1' ;;
        esac
    done
    for command_text in 'git add src/example.sh; touch payload-executed' 'git add :/docs/example.md' \
        'git commit -uall -m message' 'git commit -Sabc123 -m message'; do
        case_ "$host guard permits $command_text without executing it"
        if [ "$host" = pi ]; then run 0 '' "$hook" "$command_text"
        else run 0 "$(guard_payload "$host" "$command_text")" "$hook"; fi
        assert_equal ''
    done
done
# The size check reads the checkout the commit runs in.
big_tree=$sandbox/big
git init -q "$big_tree"
dd if=/dev/zero of="$big_tree/big.bin" bs=1048576 count=11 2>/dev/null
git -C "$big_tree" add big.bin
hook_path devin commit_guard
case_ 'Devin guard sizes the commit in tool_input.workdir'
run 2 "$("${p}_json_new" 'r=object(); x=object(); put(x,"command",string(a(1))); put(x,"workdir",string(a(2))); put(r,"tool_input",x); print json(r)' 'git commit -m big' "$big_tree")" "$hook"
assert_json 'if(!(equal(at(r,".decision"),parse("\"block\"")) && index(val(at(r,".reason")),"10 MB"))) exit 1'
# Antigravity CLI passes top-level cwd; IDE surfaces may pass toolCall.args.Cwd.
hook_path agy commit_guard
case_ 'Antigravity guard sizes the commit in toolCall.args.Cwd'
run 0 "$("${p}_json_new" 'r=object(); tc=object(); args=object(); put(args,"CommandLine",string(a(1))); put(args,"Cwd",string(a(2))); put(tc,"args",args); put(r,"toolCall",tc); print json(r)' 'git commit -m big' "$big_tree")" "$hook"
assert_json 'if(!(equal(at(r,".decision"),parse("\"deny\"")) && index(val(at(r,".reason")),"10 MB"))) exit 1'
case_ 'Antigravity guard sizes the commit in top-level cwd when Cwd is absent'
run 0 "$("${p}_json_new" 'r=object(); tc=object(); args=object(); put(args,"CommandLine",string(a(1))); put(tc,"args",args); put(r,"toolCall",tc); put(r,"cwd",string(a(2))); print json(r)' 'git commit -m big' "$big_tree")" "$hook"
assert_json 'if(!(equal(at(r,".decision"),parse("\"deny\"")) && index(val(at(r,".reason")),"10 MB"))) exit 1'
case_ 'Antigravity guard without Cwd or cwd reads the project root'
run 0 "$(agy_call CommandLine 'git commit -m big')" "$hook"
assert_equal ''
hook_path claude commit_guard
case_ 'Claude guard sizes the commit a cd moves into'
run 0 "$(tool_input command "cd $big_tree && git commit -m big")" "$hook"
assert_json 'if(!index(val(at(r,".hookSpecificOutput.permissionDecisionReason")),"10 MB")) exit 1'
case_ 'Claude guard sizes the commit a cd -- moves into'
run 0 "$(tool_input command "cd -P -- $big_tree && git commit -m big")" "$hook"
assert_json 'if(!index(val(at(r,".hookSpecificOutput.permissionDecisionReason")),"10 MB")) exit 1'
case_ 'Claude guard sizes the commit git -C names'
run 0 "$(tool_input command "git -C $big_tree commit -m big")" "$hook"
assert_json 'if(!index(val(at(r,".hookSpecificOutput.permissionDecisionReason")),"10 MB")) exit 1'
case_ 'Claude guard sizes the commit attached git -C<dir> names'
run 0 "$(tool_input command "git -C$big_tree commit -m big")" "$hook"
assert_json 'if(!index(val(at(r,".hookSpecificOutput.permissionDecisionReason")),"10 MB")) exit 1'
case_ 'Claude guard without a cwd reads the project root'
run 0 "$(tool_input command 'git commit -m big')" "$hook"
assert_equal ''
# All nine harnesses catch staged >10 MB commits (and Pi accepts ctx.cwd as $2).
for host in $hosts; do
    hook_path "$host" commit_guard
    case_ "$host guard catches >10 MB staged commit in big_tree"
    case "$host" in cursor|devin) expected=2 ;; pi) expected=1 ;; *) expected=0 ;; esac
    if [ "$host" = pi ]; then
        run "$expected" '' "$hook" 'git commit -m big' "$big_tree"
    elif [ "$host" = devin ]; then
        run "$expected" "$("${p}_json_new" 'r=object(); x=object(); put(x,"command",string(a(1))); put(x,"workdir",string(a(2))); put(r,"tool_input",x); print json(r)' 'git commit -m big' "$big_tree")" "$hook"
    elif [ "$host" = agy ]; then
        run "$expected" "$("${p}_json_new" 'r=object(); tc=object(); args=object(); put(args,"CommandLine",string(a(1))); put(tc,"args",args); put(r,"toolCall",tc); put(r,"cwd",string(a(2))); print json(r)' 'git commit -m big' "$big_tree")" "$hook"
    elif [ "$host" = cursor ]; then
        run "$expected" "$("${p}_json_object" command 'git commit -m big' cwd "$big_tree")" "$hook"
    else
        run "$expected" "$("${p}_json_new" 'r=object(); x=object(); put(x,"command",string(a(1))); put(r,"tool_input",x); put(r,"cwd",string(a(2))); print json(r)' 'git commit -m big' "$big_tree")" "$hook"
    fi
    assert_contains '10 MB'
done
# Commit pathspec oversize after -m, ./ deduplication, and git add 10MB pre-check.
hook_path claude commit_guard
case_ 'Claude guard catches git commit -m msg ./big.bin and deduplicates'
run 0 "$("${p}_json_new" 'r=object(); x=object(); put(x,"command",string(a(1))); put(r,"tool_input",x); put(r,"cwd",string(a(2))); print json(r)' 'git commit -m "add" ./big.bin' "$big_tree")" "$hook"
assert_contains 'big.bin (11 MB)'
case "$data" in *'./big.bin'*) fail 'unnormalized ./big.bin in reason' ;; esac
git -C "$big_tree" -c user.name=t -c user.email=t@t commit -qm big
git -C "$big_tree" rm -q --cached big.bin
case_ 'Claude guard lets a staged deletion of a large file through'
run 0 "$(tool_input command "git -C $big_tree commit -m drop")" "$hook"
assert_equal ''
dd if=/dev/zero of="$big_tree/big2.bin" bs=1048576 count=11 2>/dev/null
case_ 'Claude guard catches oversize >10 MB file at git add time'
run 0 "$("${p}_json_new" 'r=object(); x=object(); put(x,"command",string(a(1))); put(r,"tool_input",x); put(r,"cwd",string(a(2))); print json(r)' 'git add big2.bin' "$big_tree")" "$hook"
assert_contains '10 MB'

# Devin UserPromptSubmit records per-session involve level atomically under TMPDIR.
write .env 'INVOLVE=medium'
hook_path devin involve_record
case_ 'Devin UserPromptSubmit records /story-auto involve=low over .env medium'
run 0 "$("${p}_json_object" prompt '/story-auto chapter 3 involve=low' session_id 'dv-s1')" "$hook"
hook_path devin involve_gate
run 0 "$("${p}_json_new" 'r=object(); x=object(); put(x,"file_path",string(a(1))); put(r,"tool_input",x); put(r,"session_id",string(a(2))); print json(r)' "$project/src/example.sh" 'dv-s1')" "$hook"
assert_json 'if(!equal(at(r,".decision"),parse("\"approve\""))) exit 1'
hook_path devin involve_record
case_ 'Devin UserPromptSubmit bare command restores .env medium'
run 0 "$("${p}_json_object" prompt '/story-flow-status' session_id 'dv-s1')" "$hook"
hook_path devin involve_gate
run 0 "$("${p}_json_new" 'r=object(); x=object(); put(x,"file_path",string(a(1))); put(r,"tool_input",x); put(r,"session_id",string(a(2))); print json(r)' "$project/src/example.sh" 'dv-s1')" "$hook"
assert_equal ''
hook_path devin involve_record
case_ 'Devin UserPromptSubmit records /swarm involve=low and /teamwork involve=low and resets on tokenless /swarm'
run 0 "$("${p}_json_object" prompt '/swarm draft ch3 involve=low' session_id 'dv-s1')" "$hook"
hook_path devin involve_gate
run 0 "$("${p}_json_new" 'r=object(); x=object(); put(x,"file_path",string(a(1))); put(r,"tool_input",x); put(r,"session_id",string(a(2))); print json(r)' "$project/src/example.sh" 'dv-s1')" "$hook"
assert_json 'if(!equal(at(r,".decision"),parse("\"approve\""))) exit 1'
hook_path devin involve_record
run 0 "$("${p}_json_object" prompt '/swarm next task' session_id 'dv-s1')" "$hook"
hook_path devin involve_gate
run 0 "$("${p}_json_new" 'r=object(); x=object(); put(x,"file_path",string(a(1))); put(r,"tool_input",x); put(r,"session_id",string(a(2))); print json(r)' "$project/src/example.sh" 'dv-s1')" "$hook"
assert_equal ''
hook_path devin involve_record
run 0 "$("${p}_json_object" prompt '/teamwork /story-auto ch3 involve=low' session_id 'dv-s1')" "$hook"
hook_path devin involve_gate
run 0 "$("${p}_json_new" 'r=object(); x=object(); put(x,"file_path",string(a(1))); put(r,"tool_input",x); put(r,"session_id",string(a(2))); print json(r)' "$project/src/example.sh" 'dv-s1')" "$hook"
assert_json 'if(!equal(at(r,".decision"),parse("\"approve\""))) exit 1'
write .env 'INVOLVE=low'

# Kimi /tmp markers isolate by UID + project-path hash across projects.
project2=$sandbox/project2
mkdir -p "$project2/.agents" "$project2/.kimi-code/hooks" "$project2/.$p/memory"
cp -R "$repo/.agents/scripts" "$project2/.agents/"
cp "$repo/.kimi-code/hooks/"*.sh "$project2/.kimi-code/hooks/"
printf -- '---\ntype: insight\nscope: global\nverified: 2099-01-01\nsummary: Second project memory\n---\n' > "$project2/.$p/memory/p2.md"
case_ 'Kimi memory hook isolates same session_id across two projects'
run 0 '{"session_id":"memory-session"}' "$project2/.kimi-code/hooks/${p}_memory.sh"
assert_contains 'Second project memory'
case_ 'Kimi memory hook deduplicates second prompt in same project'
run 0 '{"session_id":"memory-session"}' "$project2/.kimi-code/hooks/${p}_memory.sh"
assert_equal ''

# DSH & Kimi installers: bridge coexistence, idempotency, .story-bak preservation.
dsh_home=$sandbox/dsh-home
mkdir -p "$dsh_home"
printf '%s\n' '- insert:' '    - id: star-hooks' "      name: '@deepseek-ai/dsh-hooks-claude-code'" '      config:' '        configPath: ./.dsh/star-hooks.json' > "$dsh_home/cordis.patch.yml"
case_ 'DSH install.sh adds ./.dsh/hooks.json even when STAR bridge exists and writes timestamped backup'
DSH_HOME="$dsh_home" run 0 '' "$repo/.dsh/hooks/install.sh"
grep -qF 'configPath: ./.dsh/hooks.json' "$dsh_home/cordis.patch.yml" || fail 'missing ./.dsh/hooks.json'
compgen -G "$dsh_home/cordis.patch.yml.story-bak-*" >/dev/null || fail 'missing timestamped DSH backup'
dsh_lines=$(wc -l < "$dsh_home/cordis.patch.yml" | tr -d ' ')
case_ 'DSH install.sh is idempotent on rerun'
DSH_HOME="$dsh_home" run 0 '' "$repo/.dsh/hooks/install.sh"
[ "$(wc -l < "$dsh_home/cordis.patch.yml" | tr -d ' ')" = "$dsh_lines" ] || fail 'DSH install.sh duplicated entry'

kimi_inst_home=$sandbox/kimi-inst
mkdir -p "$kimi_inst_home"
printf 'default_model = "m1"\n# command = ".kimi-code/hooks/story_commit_guard.sh"\n' > "$kimi_inst_home/config.toml"
case_ 'Kimi install.sh installs hooks with 60s commit-guard timeout, ignores comments, and writes timestamped backups'
KIMI_CODE_HOME="$kimi_inst_home" run 0 '' "$repo/.kimi-code/hooks/install.sh"
grep -qF 'timeout = 60' "$kimi_inst_home/config.toml" || fail 'Kimi install.sh missing timeout = 60'
compgen -G "$kimi_inst_home/config.toml.story-bak-*" >/dev/null || fail 'missing timestamped Kimi backup'
printf 'KEEP_ME\n' > "$kimi_inst_home/config.toml.story-bak"
grep -v 'story_commit_guard.sh' "$kimi_inst_home/config.toml" > "$kimi_inst_home/config.toml.tmp" && mv "$kimi_inst_home/config.toml.tmp" "$kimi_inst_home/config.toml"
KIMI_CODE_HOME="$kimi_inst_home" run 0 '' "$repo/.kimi-code/hooks/install.sh"
[ "$(cat "$kimi_inst_home/config.toml.story-bak")" = 'KEEP_ME' ] || fail 'Kimi install.sh overwrote .story-bak'

# Registrations point at each harness's own copies on the documented matchers.
case_ 'Antigravity hooks.json registers both CLI and IDE file tools under .agy'
assertions=$((assertions + 1))
grep -qF '"matcher": "write_file|edit_file|write_to_file|replace_file_content|multi_replace_file_content"' "$repo/.agents/hooks.json" || fail 'agy involve gate matcher'
grep -qF "../.agy/hooks/${p}_commit_guard.sh" "$repo/.agents/hooks.json" || fail 'agy guard registration'
case_ 'Devin hooks.v1.json anchors its matchers and registers UserPromptSubmit'
assertions=$((assertions + 1))
grep -qF '"matcher": "^exec$"' "$repo/.devin/hooks.v1.json" || fail 'devin exec matcher'
grep -qF '"matcher": "^(edit|write|notebook_edit)$"' "$repo/.devin/hooks.v1.json" || fail 'devin edit matcher'
grep -qF ".devin/hooks/${p}_commit_guard.sh" "$repo/.devin/hooks.v1.json" || fail 'devin guard registration'
grep -qF ".devin/hooks/${p}_involve_record.sh" "$repo/.devin/hooks.v1.json" || fail 'devin UserPromptSubmit registration'
case_ 'Claude settings.json registers SubagentStart and Qwen anchors matchers'
assertions=$((assertions + 1))
grep -qF 'story_model_id.sh --subagent' "$repo/.claude/settings.json" || fail 'claude SubagentStart model_id'
grep -qF 'story_memory.sh --subagent' "$repo/.claude/settings.json" || fail 'claude SubagentStart memory'
grep -qF '"matcher": "^(edit|write_file|notebook_edit)$"' "$repo/.qwen/settings.json" || fail 'qwen anchored edit matcher'
grep -qF '"matcher": "^run_shell_command$"' "$repo/.qwen/settings.json" || fail 'qwen anchored shell matcher'

case_ 'Payload commands were never executed'
assertions=$((assertions + 1))
[ ! -e "$project/payload-executed" ] || fail 'a hook executed payload text'
case_ 'No Python, jq, or perl was invoked'
assertions=$((assertions + 1))
[ ! -e "$PROBE_LOG" ] || fail "invoked: $(cat "$PROBE_LOG")"
printf 'PASS: %s cases, %s assertions\n' "$cases" "$assertions"
