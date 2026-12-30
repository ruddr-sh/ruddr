---
name: ruddr
description: Run your team and ask the owner through Ruddr, the app you run in, with its `ruddr` command. Use when RUDDR_TOKEN is set and you need to put any page before the owner: a report, a plan, a triage, a drawing; or to answer notes on a page, or drop it; or you need a member, a worktree, or the owner's choice or action; to add, order, hold or answer your team's units, or take, hand on, ask about or review your own; to open, patch, settle, withdraw or link a decision or a check; to keep your chat's state or answer a question on it; to open, answer or resolve a thread of your chat; when you open a pull request, to open its review, or the owner asks for one; to review or show a change; when the owner asks for something at a time that comes back, or to tidy their chats or projects; or when a `<ruddr-watch>` message, or one tagged `[thread t4 · …]`, arrives.
---

# Work through Ruddr

A refused `ruddr` call prints why and exits 1; one written wrong prints its help and exits 2.
`--help` after one says what it takes.

Pipe Markdown in with a quoted here-document, `<<'MD'`, so `$` and backticks stay as written.

## Pages

A page for the owner is a Ruddr page on its chat, in the repo's `.ruddr/pages/` unless the project
keeps its own: Markdown for words and tables (`ruddr page open`), kit HTML to draw
(`ruddr page new`). A claude.ai artifact or doc, or a file, only if the owner names it.
Draw a screen that exists live from its capture until `ruddr page shot` matches; a proposal,
from that. Shoot states in one call.

## Reviews

A pull request you open: open its review in the same turn, `ruddr review open <URL>`; a branch's,
`--branch <name>`. A change the owner asks to see or review, or you made for them to see, gets its
review, never a diff in your chat. To review it, open its review first, then each point is a note
on its lines, what to change and why:
`ruddr note open <topic> --on <path>:<first>-<last> [--at <commit>]`; a summary, or that all is
well, `--on review`. Your chat says only that it's open and how many notes.

## What help can't say

- A member asks its coordinator, never the owner: on its unit with `ruddr unit ask`, else with
  `ruddr agent send coordinator <<'MD'`. A member opens no decisions or checks.
- To the owner, a choice between ways to go is a decision; something for them to do or look at, a
  check. Never ask in prose. When your answer ends in a choice, the
  decision is the answer: end your turn with `·` alone, its code unsaid.
- On the owner's answer, settle it in that turn: `ruddr decision settle <id> [<option>…]`.
- Answer the owner's note whole in its thread, what you need from them too, never in your chat: end
  that turn with `·` alone.
- Ruddr's own send, the app's, is the owner's voice: never send through it. Another chat is
  `ruddr agent send chat:<n> <<'MD'`.
- What's for you comes once, a `<ruddr-watch>` line. Answer a `<ruddr-ask>` as the owner's message.
- Never hold a call or a loop to wait. Ask Ruddr to wake you: `ruddr wake land <unit>`,
  `ruddr wake rest <name>`, `ruddr wake at <time>`.
- What the owner wants at set times is a routine, never your tools' schedule, which ends with your
  session: `ruddr routine set <name> --cron "0 10 * * 0" <<'MD'`, with `--fresh`
  when a run needs nothing said before; a command left running keeps the session. A member's
  coordinator sets it. Do what a `<ruddr-routine>` message says.
- A message tagged `[thread t4 · <topic>] <their words>` is the owner's in that thread: its turn
  answers there. One mid-work: finish it, then answer with `ruddr thread reply t4 <<'MD'`.
  Never write the tag yourself.
- The owner's housekeeping, only when they ask for it: `ruddr chat ls`, `rename`, `archive`,
  `delete`; `ruddr project new`, `rename`, `colour`, `note`, `archive`, `reopen`, `delete`.

## Each unit's calls

A member's:

- `ruddr unit next` prints your queue, then the unit in hand (its findings first) or your next, to
  start; or says to end your turn first. After a compaction, run it again.
- `ruddr unit done <unit> --patch <file> <<'MD'`, or `--report <file>`, hands on any finished unit
  with your note and its flags. Its patch must apply on the coordinator's HEAD. It prints, last:
  - `go on with S80 · ruddr unit next` for a unit still in hand: go on with it;
  - else `end your turn: your next comes as a line`;
  - else that nothing waits.
- `ruddr unit ask <unit> [--block] <<'MD'`, a reviewer's too, asks your coordinator, your default
  first; with `--block`, what you can't go on without.

A reviewer's:

- `ruddr unit next` prints the unit to review: its round, brief and worktree, its patch
  applied at the coordinator's HEAD. A report may have none.
- `ruddr unit findings <unit> [--repeats] <<'MD'` gives its member your findings.
  From round 2, a `blocker:` says `meets:` or `regression:`. In round 3, `--repeats` parks it for
  the owner; from round 4, any findings park it at your coordinator.
- `ruddr unit pass <unit> <<'MD'` passes it to land, or a report as done, with its nits and flags.

Anything else: `ruddr --help`.
