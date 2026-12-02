# shellcheck shell=bash
# Portable JSON operations for STORY scripts. Requires Bash 3.2 and POSIX awk.
STORY_JSON_LIB="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)/json.awk"
# The arguments travel as environment variables, exported in a subshell so they
# never stay behind in the caller's shell for its later commands to inherit.
story_json_awk() (
    program=$1 index=0
    shift
    for value in "$@"; do
        index=$((index + 1))
        export "STORY_JSON_ARG_$index=$value"
    done
    LC_ALL=C STORY_JSON_ARG_COUNT=$index exec awk -f "$STORY_JSON_LIB" -f <(printf '%s\n' "$program")
)
story_json_eval() { local program=$1; shift; story_json_awk "END { r = document(); $program }" "$@"; }
story_json_new() { local program=$1; shift; story_json_awk "END { $program }" "$@" </dev/null; }
story_json_get() { story_json_eval 'raw(at(r,a(1)))' "$1"; }
story_json_object() {
    story_json_new 'r=object(); for(i=1;i<=ENVIRON["STORY_JSON_ARG_COUNT"]+0;i+=2) put(r,a(i),string(a(i+1))); print json(r)' "$@"
}
story_json_field() { story_json_eval 'x=at(r,a(1)); if(type(x)=="string") raw(x)' "$1"; }
story_json_context() {
    story_json_new 'r=object(); if(a(1)=="cursor") put(r,"additional_context",string(a(3))); else if(a(1)=="agy") { s=object(); put(s,"systemMessage",string(a(3))); m=object(); put(m,"systemMessage",s); arr=array(); add(arr,m); put(r,"injectSteps",arr) } else { x=object(); put(x,"hookEventName",string(a(2))); put(x,"additionalContext",string(a(3))); put(r,"hookSpecificOutput",x) }; print json(r)' "$@"
}
story_json_models() {
    story_json_awk '
    BEGIN { streaming=1 }
    # Only a line naming a "model" key can carry one; skipping the rest before the
    # parse keeps a long transcript cheap.
    index($0, "\"model\"") == 0 { next }
    { reset_json(); r=tryparse($0); if(!r) next; x=0
      if(a(1)=="claude" && field(r,"type")=="assistant" && (a(2)=="true" || field(r,"isSidechain")!="true")) x=at(r,"message.model")
      if(a(1)=="codex" && field(r,"type")=="turn_context") x=at(r,"payload.model")
      if(a(1)=="qwen" && field(r,"type")=="assistant") x=get(r,"model")
      if(a(1)=="agy" && field(r,"type")=="PLANNER_RESPONSE") x=get(r,"model")
      if(a(1)=="dsh") {
          d=0; if(field(r,"type")=="request/context") d=get(r,"data")
          else if(field(r,"type")=="request/header") d=at(r,"data.header.config")
          x=get(d,"model"); if(type(x)=="string") { p=field(d,"provider"); if(p!="") x=string(p "/" val(x)) }
      }
      if(type(x)=="string" && val(x)!="" && val(x)!="<synthetic>" && val(x)!="auto") last=val(x)
    }
    END { if(last!="") print last }' "$@"
}
# Every STORY invocation in a Claude Code transcript, oldest first, one per line:
# `T<tab><args>` for a command the user typed — a /story* <command-name>, or a
# wrapper whose <command-args> open with one — its <command-args> (empty for a
# bare command), and `S<tab><args>` for a Skill call dispatching a story skill
# whose args carry a token. With `agy`, prints only the argument text of the
# last Antigravity USER_INPUT whose <USER_REQUEST> opens with /story* (directly
# or wrapped by a leading slash command such as /goal). Whitespace runs collapse
# to one space. Sidechain and meta entries are skipped, and so is a line that
# does not parse.
story_json_invocations() {
    story_json_awk '
    BEGIN { streaming=1; agy=(a(1)=="agy") }
    # Only a command line or a Skill tool call can carry an invocation; this runs
    # on every gated tool call, so the rest of the transcript is not parsed.
    agy && (index($0, "\"USER_INPUT\"") == 0 || index($0, "/story") == 0) { next }
    !agy && index($0, "<command-") == 0 && index($0, "\"Skill\"") == 0 { next }
    { reset_json(); r=tryparse($0); if(!r) next
      if(agy) {
          if(field(r,"type")!="USER_INPUT") next
          text=field(r,"content")
          if(match(text, /<USER_REQUEST>[[:space:]]*/)) {
              text=substr(text, RSTART+RLENGTH)
              end=index(text, "</USER_REQUEST>")
              if(end) text=substr(text, 1, end-1)
          }
          sub(/^[[:space:]]+/, "", text)
          sub(/[[:space:]]+$/, "", text)
          if(match(text, /^(\/[a-z0-9_-]+[[:space:]]+)?\/story(-[a-z0-9-]+)?([[:space:]]+|$)/)) {
              args=substr(text, RSTART+RLENGTH)
              gsub(/[[:space:]]+/, " ", args)
              last=args; found=1
          }
          next
      }
      if(field(r,"isSidechain")=="true") next
      c=at(r,"message.content")
      if(field(r,"type")=="user") {
          if(field(r,"isMeta")=="true") next
          text=""; if(type(c)=="string") text=val(c)
          else if(type(c)=="array") { for(i=0;i<size(c);i++) { x=get(c,i); if(field(x,"type")=="text") text=text (text!="" ? " " : "") field(x,"text") } }
          else next
          if(text !~ /^[[:space:]]*<command-(name|message)>/) next
          name=""; if(match(text,/<command-name>[^<]*<\/command-name>/)) name=substr(text,RSTART+14,RLENGTH-29)
          args=""; if(match(text,/<command-args>/)) { rest=substr(text,RSTART+RLENGTH); end=index(rest,"</command-args>"); if(end) args=substr(rest,1,end-1) }
          if(name ~ /^\/story(-[a-z0-9-]+)?$/ || args ~ /^[[:space:]]*\/story(-[a-z0-9-]+)?([[:space:]]|$)/) { gsub(/[[:space:]]+/," ",args); print "T\t" args }
      } else if(field(r,"type")=="assistant" && type(c)=="array") for(i=0;i<size(c);i++) {
          x=get(c,i); args=field(get(x,"input"),"args")
          if(field(x,"type")=="tool_use" && field(x,"name")=="Skill" && field(get(x,"input"),"skill") ~ /^story(-|$)/ && args ~ /involve=(low|medium|high)/) { gsub(/[[:space:]]+/," ",args); print "S\t" args }
      }
    }
    END { if(agy && found) print last }' "$@"
}
