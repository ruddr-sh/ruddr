#!/bin/sh
# PreToolUse hook on Artifact and the claude.ai Docs connector (L227, L376;
# pages.md, Ruddr pages first): in an agent the server launched, a
# session's first publish to claude.ai is denied once with the ruddr
# skill's word, that a page goes on its chat; every later call of that
# session passes, for when the owner asked for a claude.ai artifact or doc
# by name. A publish is an Artifact call whose action is absent or
# `publish`, or a Docs call whose input's "container" object holds a
# "create", a doc's birth, as the input's own keys, never a doc's text,
# whose quotes are escaped: an edit names the container by its "id".
# Reading, listing, opening and deleting artifacts pass, and the
# Docs connector's reads, guides, updates and comments. The one nudge is
# the session's, whichever kind comes first. The once is kept per session
# id in Ruddr's data folder, the hooks folder's parent, so a resume keeps
# it. Anything it can't read or keep lets the call through.
# An agent started before the rename to Ruddr carries COMMAND_AGENT instead.
# Claude's alone, which names no RUDDR_AGENT_KIND (S187). What it reads of
# its input it reads with what POSIX sh has (json.sh; S268), as neither jq
# nor GNU's date is on every machine.
[ "${RUDDR_AGENT:-${COMMAND_AGENT:-}}" = 1 ] || { cat >/dev/null; exit 0; }
[ "${RUDDR_AGENT_KIND:-claude}" = claude ] || { cat >/dev/null; exit 0; }
j=$(cat)
. "${0%/*}/json.sh"
case $(field "$j" tool_name) in
  Artifact)
    action=$(field "$j" action) || action=publish
    [ "$action" = publish ] || exit 0
    ;;
  mcp__claude_ai_Claude_Docs__*)
    # Its container's own object names "create" before any nested brace,
    # its quotes unescaped: the input's key, never a doc's text.
    printf '%s\n' "$j" |
      grep -Eq '"container"[[:space:]]*:[[:space:]]*\{[^{}]*"create"[[:space:]]*:' ||
      exit 0
    ;;
  *) exit 0 ;;
esac
sid=$(field "$j" session_id) || exit 0
case "$sid" in '' | *[!A-Za-z0-9_-]*) exit 0 ;; esac
hooks=${RUDDR_HOOKS:-${COMMAND_HOOKS:-}}
[ -n "$hooks" ] || exit 0
nudged="$hooks/../artifact-nudged"
mkdir -p "$nudged" 2>/dev/null || exit 0
# Made only if it wasn't there: the first publish alone is turned back.
( set -C; : >"$nudged/$sid" ) 2>/dev/null || exit 0
printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"In Ruddr, a page goes on its chat: `ruddr page open <file> --topic <topic>`, Markdown for words and tables, HTML for anything drawn. Publish on claude.ai, as an artifact or a doc, only if the owner asked for one by name; if they did, call it again."}}'
exit 0
