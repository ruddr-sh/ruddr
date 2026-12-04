---
name: ruddr
description: Run your team and ask the owner through Ruddr, the app you run in, with its `ruddr` command. Use when RUDDR_TOKEN is set and you need to put any page before the owner: a report, a plan, a triage, a drawing; or to answer their notes on a page, or drop it; or you need a member, a worktree, or the owner's choice or action; to add, order, hold or answer your team's units, or take, hand on, ask about or review your own; to open, patch, settle, withdraw or link a decision or a check; to keep your chat's state or answer a question on it; to open, answer or resolve a thread of your chat; or when a `<ruddr-watch>` message, or one tagged `[thread t4 · …]`, arrives.
---

# Work through Ruddr

Ruddr, the app you run in, gave you `ruddr`. Each call prints one short line, ids and states, and
exits 0; a refused one prints why and exits 1. Pipe Markdown in with a quoted here-document,
`<<'MD'`, so `$` and backticks stay as written. What each call takes and prints is its help:
`ruddr <group> <command> --help`.

## Pages

A page for the owner is a Ruddr page, on its chat, its file in `.ruddr/pages/` at the repo root
unless the project keeps its own: Markdown for words and tables (`ruddr page open`), in the app's
look; HTML from the kit for anything drawn (`ruddr page new`). Make another kind, a claude.ai
artifact or a file, only when the owner asks for it by name: what a page holds stays on this
machine.

## What help can't say

- A member asks its coordinator, never the owner: a question on its unit with `ruddr unit ask`,
  anything else with `ruddr agent send coordinator <<'MD'`. A member opens no decisions or checks.
- To the owner, a choice between ways to go is a decision; something for them to do or look at,
  with nothing to choose, is a check. When your answer ends in a choice, the decision is the
  answer: end your turn with `·` alone, its code unsaid.
- On the owner's answer, settle it in that turn: `ruddr decision settle <id> [<option>…]`.
- Ruddr's own send, the app's, is the owner's voice: never send through it. Another chat is
  `ruddr agent send chat:<n> <<'MD'`.
- What comes for you, a unit's step, a note, an answer, a member's ask, comes once, as a line of a
  `<ruddr-watch>` message typed into your chat.
- Never hold a call or a loop to wait. Ask Ruddr to wake you once a unit's land ends, an agent
  rests or a time comes: `ruddr wake land <unit>`, `ruddr wake rest <name>`, `ruddr wake at <time>`.
- A message tagged `[thread t4 · <topic>] <their words>` is the owner's in that thread: the turn
  it starts answers there. One that comes while you work on something else is the thread's:
  finish that work, then answer with `ruddr thread reply t4 <<'MD'`. Never write the tag yourself.

## Each unit's calls

A member's:

- `ruddr unit next` prints your unit: the one you work on, its findings first, else your next,
  which you start; then your queue after it. After a compaction, it brings your unit back.
- `ruddr unit done <unit> --patch <file> <<'MD'` hands it on with its patch, which must apply on
  the coordinator's HEAD, and the note you pipe in, its flags too. It prints
  `S79 · to <reviewer>, round 1 · sha256 <sha>`, then:
  - `go on with S80 · ruddr unit next` for a unit still in hand: go on with it;
  - else `end your turn: your next comes as a line`;
  - else that nothing waits.
- `ruddr unit ask <unit> [--block] <<'MD'` asks your coordinator the question you pipe in, your
  default first; with `--block`, one you can't go on without. Its answer comes as a line.

A reviewer's:

- `ruddr unit next` prints the unit to review: its brief, its round, and its worktree, made at the
  coordinator's HEAD with its patch applied.
- `ruddr unit findings <unit> [--repeats] <<'MD'` gives the findings you pipe in to its member.
  From a third review on, `--repeats` says a blocker repeats what an earlier round fixed, which
  parks the unit as the owner's question.
- `ruddr unit pass <unit>` passes it: it's ready to land.
- `ruddr unit ask <unit> <<'MD'` asks your coordinator, as a member's does.

As Codex, write the note, the question, the findings or the message to a file in your folder
first, and give it with `--file <file>` in place of the here-document: `ruddr unit done <unit>
--patch <file> --file <note>`, `ruddr unit ask <unit> --file <question>`, `ruddr unit findings
<unit> --file <findings>`, `ruddr agent send <name> --file <message>`. Your rule runs those calls
with no approval only by their own words, never one a here-document, a redirect or a pipe feeds.

Anything else: `ruddr --help`.
