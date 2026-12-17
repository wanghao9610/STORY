# shellcheck shell=bash
# Portable JSON operations for STORY scripts. Requires Bash 3.2 and POSIX awk.
[ -n "${STORY_JSON_LIB:-}" ] && declare -F story_json_awk >/dev/null 2>&1 && return 0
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
# Extract one or more string fields in a single JSON parse. Each argument is a
# dotted path or `|`-separated fallback chain; output is line-count-framed so
# values with newlines, quotes, tabs, or trailing spaces survive losslessly.
story_json_fields() {
    story_json_eval '
    n=ENVIRON["STORY_JSON_ARG_COUNT"]+0
    for(i=1;i<=n;i++) {
        m=split(a(i), alts, "|"); v=""
        for(j=1;j<=m;j++) {
            x=at(r, alts[j])
            if(type(x)=="string" && val(x)!="") { v=val(x); break }
        }
        if(v=="") { print 0 }
        else { k=split(v, lines, "\n"); print k; for(j=1;j<=k;j++) print lines[j] }
    }' "$@"
}
# Single-pass multi-field reader into named shell variables (Bash 3.2 safe).
# Usage: story_json_read "$json" var1 'path1' var2 'path2a|path2b' ...
story_json_read() {
    local _sjr_in="$1"
    shift
    local -a _sjr_vars=() _sjr_paths=()
    while (( $# >= 2 )); do
        _sjr_vars+=("$1")
        _sjr_paths+=("$2")
        printf -v "$1" '%s' ""
        shift 2
    done
    (( ${#_sjr_vars[@]} > 0 )) || return 0
    local _sjr_idx=0 _sjr_count _sjr_i _sjr_line _sjr_val
    while (( _sjr_idx < ${#_sjr_vars[@]} )); do
        IFS= read -r _sjr_count || break
        case "${_sjr_count}" in ''|*[!0-9]*) break ;; esac
        _sjr_val=""
        for ((_sjr_i = 0; _sjr_i < _sjr_count; _sjr_i++)); do
            IFS= read -r _sjr_line || _sjr_line=""
            if (( _sjr_i == 0 )); then _sjr_val="${_sjr_line}"; else _sjr_val="${_sjr_val}"$'\n'"${_sjr_line}"; fi
        done
        printf -v "${_sjr_vars[_sjr_idx]}" '%s' "${_sjr_val}"
        _sjr_idx=$((_sjr_idx + 1))
    done < <(printf '%s' "${_sjr_in}" | story_json_fields "${_sjr_paths[@]}" 2>/dev/null)
}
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
# Extract STORY command invocations from a harness transcript JSONL.
# $1 = mode: claude (default/empty), agy, codex, or qwen.
# $2 = skip_first: "1" when reading from a mid-file tail chunk (drops NR==1).
# Output:
# - claude: oldest first, `T<tab><args>` for each typed STORY command and
#   `S<tab><args>` for each Skill call dispatching a story skill with an
#   involve= token.
# - agy / codex / qwen: at most one line, `T<tab><args>` for the last matching
#   typed STORY command (empty args for a bare command).
story_json_invocations() {
    story_json_awk '
    function join_text(node,    out,i,x,t) {
        if(type(node)=="string") return val(node)
        if(type(node)!="array") return ""
        out=""
        for(i=0;i<size(node);i++) {
            x=get(node,i); t=field(x,"type")
            if(t=="text" || t=="input_text" || (t=="" && has(x,"text"))) {
                t=field(x,"text")
                if(t!="") out=out (out!="" ? " " : "") t
            }
        }
        return out
    }
    BEGIN {
        streaming=1
        mode=a(1); if(mode=="") mode="claude"
        skip_first=(a(2)=="1")
    }
    skip_first && NR == 1 { next }
    # Pre-filter lines before parsing JSON so long transcripts stay cheap.
    mode=="claude" && index($0, "<command-") == 0 && index($0, "\"Skill\"") == 0 { next }
    mode=="agy" && (index($0, "\"USER_INPUT\"") == 0 || index($0, "/story") == 0) { next }
    mode=="codex" && (index($0, "story") == 0 || (index($0, "\"event_msg\"") == 0 && index($0, "\"response_item\"") == 0 && index($0, "\"user\"") == 0)) { next }
    mode=="qwen" && (index($0, "\"user\"") == 0 || (index($0, "/story") == 0 && index($0, "<command-") == 0 && index($0, ".agents/commands/story") == 0)) { next }
    { reset_json(); r=tryparse($0); if(!r) next
      if(mode=="agy") {
          if(field(r,"type")!="USER_INPUT") next
          text=field(r,"content")
          if(match(text, /<USER_REQUEST>[[:space:]]*/)) {
              text=substr(text, RSTART+RLENGTH)
              end=index(text, "</USER_REQUEST>")
              if(end) text=substr(text, 1, end-1)
          }
          sub(/^[[:space:]]+/, "", text); sub(/[[:space:]]+$/, "", text)
          if(match(text, /^(\/[a-z0-9_-]+[[:space:]]+)?\/story(-[a-z0-9-]+)?([[:space:]]+|$)/)) {
              args=substr(text, RSTART+RLENGTH); gsub(/[[:space:]]+/, " ", args)
              last=args; found=1
          }
          next
      }
      if(mode=="codex") {
          rt=field(r,"type"); text=""
          if(rt=="event_msg") {
              p=get(r,"payload")
              if(field(p,"type")!="user_message") next
              text=field(p,"message")
          } else if(rt=="response_item") {
              p=get(r,"payload")
              if(field(p,"type")!="message" || field(p,"role")!="user") next
              text=join_text(get(p,"content"))
          } else if(rt=="user") {
              if(field(r,"isSidechain")=="true" || field(r,"isMeta")=="true") next
              m=get(r,"message")
              if(type(m)=="string") text=val(m)
              else if(type(m)=="object") text=join_text(get(m,"content"))
              else text=join_text(get(r,"content"))
          } else next
          sub(/^[[:space:]]+/, "", text); sub(/[[:space:]]+$/, "", text)
          if(match(text, /^(\/[a-z0-9_-]+[[:space:]]+)?[$\/]story(-[a-z0-9-]+)?([[:space:]]+|$)/)) {
              args=substr(text, RSTART+RLENGTH); gsub(/[[:space:]]+/, " ", args)
              last=args; found=1
          }
          next
      }
      if(mode=="qwen") {
          if(field(r,"type")!="user" || field(r,"isSidechain")=="true" || field(r,"isMeta")=="true") next
          m=get(r,"message"); text=""
          if(type(m)=="string") text=val(m)
          else if(type(m)=="object") {
              pts=get(m,"parts")
              if(type(pts)=="array") text=join_text(pts)
              else text=join_text(get(m,"content"))
          } else text=join_text(get(r,"content"))
          sub(/^[[:space:]]+/, "", text); sub(/[[:space:]]+$/, "", text)
          if(text ~ /^<command-(name|message)>/) {
              name=""; if(match(text,/<command-name>[^<]*<\/command-name>/)) name=substr(text,RSTART+14,RLENGTH-29)
              args=""; if(match(text,/<command-args>/)) { rest=substr(text,RSTART+RLENGTH); end=index(rest,"</command-args>"); if(end) args=substr(rest,1,end-1) }
              if(name ~ /^\/story(-[a-z0-9-]+)?$/ || args ~ /^[[:space:]]*\/story(-[a-z0-9-]+)?([[:space:]]|$)/) { gsub(/[[:space:]]+/," ",args); last=args; found=1 }
          } else if(match(text, /^(\/[a-z0-9_-]+[[:space:]]+)?\/story(-[a-z0-9-]+)?([[:space:]]+|$)/)) {
              args=substr(text, RSTART+RLENGTH); gsub(/[[:space:]]+/, " ", args)
              last=args; found=1
          } else if(match(text, /^Read `\.agents\/commands\/story(-auto)?\.md`[^\[\n]*\[/)) {
              rest=substr(text, RSTART+RLENGTH)
              end=index(rest, "]")
              if(end) {
                  args=substr(rest, 1, end-1); gsub(/[[:space:]]+/, " ", args)
                  sub(/^[[:space:]]+/, "", args); sub(/[[:space:]]+$/, "", args)
                  last=args; found=1
              }
          }
          next
      }
      if(field(r,"isSidechain")=="true") next
      c=at(r,"message.content")
      if(field(r,"type")=="user") {
          if(field(r,"isMeta")=="true") next
          if(type(c)!="string" && type(c)!="array") next
          text=join_text(c)
          if(text !~ /^[[:space:]]*<command-(name|message)>/) next
          name=""; if(match(text,/<command-name>[^<]*<\/command-name>/)) name=substr(text,RSTART+14,RLENGTH-29)
          args=""; if(match(text,/<command-args>/)) { rest=substr(text,RSTART+RLENGTH); end=index(rest,"</command-args>"); if(end) args=substr(rest,1,end-1) }
          if(name ~ /^\/story(-[a-z0-9-]+)?$/ || args ~ /^[[:space:]]*\/story(-[a-z0-9-]+)?([[:space:]]|$)/) { gsub(/[[:space:]]+/," ",args); print "T\t" args }
      } else if(field(r,"type")=="assistant" && type(c)=="array") for(i=0;i<size(c);i++) {
          x=get(c,i); args=field(get(x,"input"),"args")
          if(field(x,"type")=="tool_use" && field(x,"name")=="Skill" && field(get(x,"input"),"skill") ~ /^story(-|$)/ && args ~ /involve=(low|medium|high)/) { gsub(/[[:space:]]+/," ",args); print "S\t" args }
      }
    }
    END { if(mode!="claude" && found) print "T\t" last }' "$@"
}
