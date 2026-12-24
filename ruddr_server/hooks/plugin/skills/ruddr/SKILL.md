---
name: ruddr
description: Run your team and ask the owner through Ruddr, the app you run in, with its `ruddr` command. Use when RUDDR_TOKEN is set and you need to put any page before the owner: a report, a plan, a triage, a drawing; or to answer notes on a page, or drop it; or you need a member, a worktree, or the owner's choice or action; to add, order, hold or answer your team's units, or take, hand on, ask about or review your own; to open, patch, settle, withdraw or link a decision or a check; to keep your chat's state or answer a question on it; to open, answer or resolve a thread of your chat; when you open a pull request, to open its review, or the owner asks for one; to review or show a change; when the owner asks for something at a time that comes back, or to tidy their chats or projects; or when a `<ruddr-watch>` message, or one tagged `[thread t4 · …]`, arrives.
---

# Work through Ruddr

Each `ruddr` call prints one short line, ids and states, and exits 0; a refused one prints why
and exits 1. Each call's help says what it takes and prints: `ruddr <group> <command> --help`.

Pipe Markdown in with a quoted here-document, `<<'MD'`, so `$` and backticks stay as written.

## Pages

A page for the owner is a Ruddr page, on its chat, its file in `.ruddr/pages/` at the repo root
unless the project keeps its own: Markdown for words and tables (`ruddr page open`), in the app's
look; HTML from the kit for anything drawn (`ruddr page new`). Make another kind, a claude.ai
artifact or doc, or a file, only when the owner asks for it by name: what a page holds stays on
this machine.

## Reviews

A pull request you open: open its review in the same turn, `ruddr review open <URL>`; a branch's,
`--branch <name>`. A change the owner asks to see or review, or you made for them to see, gets its
review, never a diff in your chat. To review it, open its review first, then each point is a note
on its lines, what to change and why:
`ruddr note open <topic> --on <path>:<first>-<last> [--at <commit>]`; a summary, or that all is
well, `--on review`. Your chat says only that it's open and how many notes; you answer the owner's
in their threads.

## What help can't say

- A member asks its coordinator, never the owner: a question on its unit with `ruddr unit ask`,
  anything else with `ruddr agent send coordinator <<'MD'`. A member opens no decisions or checks.
- To the owner, a choice between ways to go is a decision; something for them to do or look at,
  with nothing to choose, is a check. When your answer ends in a choice, the decision is the
  answer: end your turn with `·` alone, its code unsaid.
- On the owner's answer, settle it in that turn: `ruddr decision settle <id> [<option>…]`.
- Ruddr's own send, the app's, is the owner's voice: never send through it. Another chat is
  `ruddr agent send chat:<n> <<'MD'`.
- What comes for you, a unit's step, a note, an answer, a member's ask, comes once, as a
  `<ruddr-watch>` line.
- Never hold a call or a loop to wait. Ask Ruddr to wake you once a unit's land ends, an agent
  rests or a time comes: `ruddr wake land <unit>`, `ruddr wake rest <name>`, `ruddr wake at <time>`.
- What the owner wants at a time that comes back is a routine, never your tools' schedule, which
  ends with your session: `ruddr routine set <name> --cron "0 10 * * 0" <<'MD'`. Do what a
  `<ruddr-routine>` message says.
- A message tagged `[thread t4 · <topic>] <their words>` is the owner's in that thread: the turn
  it starts answers there. One that comes mid-work: finish it, then answer with
  `ruddr thread reply t4 <<'MD'`. Never write the tag yourself.
- The owner's housekeeping, only when they ask for it: `ruddr chat ls`, `rename`, `archive`,
  `delete`; `ruddr project new`, `rename`, `colour`, `note`.

## Each unit's calls

A member's:

- `ruddr unit next` prints your unit, the one you work on (its findings first) or your next,
  which you start, then your queue. After a compaction, it brings your unit back.
- `ruddr unit done <unit> --patch <file> <<'MD'` hands on any unit of yours once it's finished,
  whichever you have in hand, with its patch, which must apply on the coordinator's HEAD, and your
  note, its flags too. It prints where it went, then:
  - `go on with S80 · ruddr unit next` for a unit still in hand: go on with it;
  - else `end your turn: your next comes as a line`;
  - else that nothing waits.
- `ruddr unit ask <unit> [--block] <<'MD'` asks your coordinator a question, your default first;
  with `--block`, one you can't go on without. Its answer comes as a line.

A reviewer's:

- `ruddr unit next` prints the unit to review: its brief, its round, and its worktree at the
  coordinator's HEAD, its patch applied.
- `ruddr unit findings <unit> [--repeats] <<'MD'` gives your findings to its member.
  From round 2, a `blocker:` says `meets:` or `regression:`; from round 3, `--repeats` parks it
  for the owner.
- `ruddr unit pass <unit> <<'MD'` passes it to land, with its nits and flags.
- `ruddr unit ask <unit> <<'MD'` asks your coordinator, as a member's does.

Anything else: `ruddr --help`.
