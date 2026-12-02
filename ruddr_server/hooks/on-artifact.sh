#!/bin/sh
# PreToolUse hook on Artifact (L227; pages.md, Ruddr pages first): in an
# agent the server launched, a session's first publish to claude.ai is
# denied once with the ruddr skill's word, that a page goes on its chat;
# every later call of that session passes, for when the owner asked for a
# claude.ai artifact by name. A publish is a call whose action is absent or
# `publish`: reading, listing, opening and deleting pass. The once is kept
# per session id in Ruddr's data folder, the hooks folder's parent, so a
# resume keeps it. Anything it can't read or keep lets the call through.
# An agent started before the rename to Ruddr carries COMMAND_AGENT instead.
# Claude's alone, which names no RUDDR_AGENT_KIND (S187). What it reads of
# its input it reads with what POSIX sh has (json.sh; S268), as neither jq
# nor GNU's date is on every machine.
[ "${RUDDR_AGENT:-${COMMAND_AGENT:-}}" = 1 ] || { cat >/dev/null; exit 0; }
[ "${RUDDR_AGENT_KIND:-claude}" = claude ] || { cat >/dev/null; exit 0; }
j=$(cat)
. "${0%/*}/json.sh"
[ "$(field "$j" tool_name)" = Artifact ] || exit 0
action=$(field "$j" action) || action=publish
[ "$action" = publish ] || exit 0
sid=$(field "$j" session_id) || exit 0
case "$sid" in '' | *[!A-Za-z0-9_-]*) exit 0 ;; esac
hooks=${RUDDR_HOOKS:-${COMMAND_HOOKS:-}}
[ -n "$hooks" ] || exit 0
nudged="$hooks/../artifact-nudged"
mkdir -p "$nudged" 2>/dev/null || exit 0
# Made only if it wasn't there: the first publish alone is turned back.
( set -C; : >"$nudged/$sid" ) 2>/dev/null || exit 0
printf '%s\n' '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"In Ruddr, a page goes on its chat: `ruddr page open <file> --topic <topic>`, Markdown for words and tables, HTML for anything drawn. Publish on claude.ai only if the owner asked for a claude.ai artifact by name; if they did, call Artifact again."}}'
exit 0
