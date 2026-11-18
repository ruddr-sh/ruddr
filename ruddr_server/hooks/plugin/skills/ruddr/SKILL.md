---
name: ruddr
description: Run your team and ask the owner through Ruddr, the app you run in, with its `ruddr` command. Use when RUDDR_TOKEN is set and you need a member, a worktree, or the owner's choice or action; to add, order, hold or answer your team's units, or take, hand on, ask about or review your own; to open, patch, settle, withdraw or link a decision or a check; to put a page you draw before the owner, answer their notes on it, or drop it; to keep your chat's state or answer a question on it; to open, answer or resolve a thread of your chat; or when a `<ruddr-watch>` message, or one tagged `[thread t4 · …]`, arrives.
---

# Work through Ruddr

Ruddr, the app you run in, gave you `ruddr`. Each call prints one short line, ids and states, and
exits 0; a refused one prints why and exits 1. Pipe Markdown in with a quoted here-document,
`<<'MD'`, so `$` and backticks stay as written.

## Your team

- `ruddr agent start <role> [--name <name>] [--worktree <branch>] <<'MD'` starts a member in a
  role, such as `implementer` or `reviewer`, with the task you pipe in, and prints
  `started <name>, chat <id>`. Its name is `--name`, else the role, numbered when taken. With
  `--worktree`, it works in that branch's worktree, made if missing. Only a coordinator starts
  members.
- `ruddr agent send <name> <<'MD'` sends a member the message you pipe in. A member names its own
  coordinator `coordinator`, whatever that chat's role or name, and its siblings by their names. A paused member resumes for it,
  except while your team is pausing: then the message waits for the member's next resume. A
  member stopped at an action waiting to be allowed refuses it as `not sent`, and so does one
  that has ended. A member waiting on a decision of its own (`--waits`) takes the message as
  usual.
- To reach a chat outside your team, name it by its number: `ruddr agent send chat:<n> <<'MD'`.
  It goes in from your terminal, so that chat's agent reads it as from you, and Ruddr shows it as
  your chat's message. A paused chat resumes for it; one waiting on the owner refuses it as
  `not sent`. Ruddr's own send, the app's, is the owner's voice: never send through it.
- `ruddr agent ls` lists your team, one line each: name, role, agent, state, then, when known, its
  unit in hand, its queue after it and its context, then its latest message.
- `ruddr agent stop <name>` stops a member. Only a coordinator stops members.
- `ruddr agent detach <name>` makes a member a chat of its own, out of your team, in its own
  folder's project, with its session and history, and prints `detached <name>, chat <id>`. It
  goes on as it runs. Only a coordinator detaches members.
- `ruddr worktree add <branch>` makes the branch's worktree beside the repository and prints its
  path.

What your team sends you arrives in your chat as a message.

### Your members' asks

A member's asks come to you first, never straight to the owner: you have the context on what it
does. Each of its Allow?s, an action it waits for leave to take, and each of its stops arrive
once, as a `<ruddr-watch>` line: `<name> asks to use <tool>: <what> (approval <id>)`, or
`<name> stopped: <why> (stop <id>)`, then the commands that answer it, in full.

- Handle what you can yourself: tell the member another way with `agent send`, once it's free.
- `ruddr agent deny <name> <approval> <<'MD'` denies an Allow? with the reason you pipe in, which
  the member reads. It prints `denied <name>'s <approval>`, or `<approval> went: <its end>` when
  it went or another answer came first.
- `ruddr agent forward <name> <item> <<'MD'` puts the Allow? or the stop in the owner's Needs
  you, with the note you pipe in on why it needs them. It prints `forwarded <name>'s <item>`.
  Forward only what needs the owner.
- No one but the owner allows an action: there is no command for it.
- While you're paused or not running, your members' asks go to the owner on their own.

A member asks its coordinator, not the owner: send your question with
`ruddr agent send coordinator <<'MD'`, or one on your unit with `unit ask`. A member opens no
decisions or checks.

## Units

A unit is one piece of work for a member: its brief, its reviewer and its rounds. Ruddr keeps each
member's queue, hands a member its next once it rests, takes a done to its reviewer and the
findings back, and wakes the coordinator only for what needs it: a pass, a light unit's done, a
question, a block, a third round, a repeat's park or a stall. Each step for you comes once, as
your notes do, a line of a `<ruddr-watch>` message, as
`unit S79 is yours: <its title> · ruddr unit next`.

The coordinator's:

- `ruddr unit add <member> [--review <member>] [--after <unit>] [--over <unit>]
  [--after-land <unit>] [--hold] [--item <item>] [--fix] <<'MD'` adds a unit for the member from
  the brief you pipe in, whose first line names it, as `- **S79. Its title**`. Its lane and
  reviewer are the team's settings', else `--review`. It's queued after the member's last, or the
  unit `--after` names, and starts when the one before it ends; `--after-land` starts it once that
  unit lands. `--over` builds it over a unit not landed yet, whose patch its review applies first;
  `--hold` holds it until released. `--fix` makes it a fix, a feature without it. `--item` puts
  it under your state's item: the first unit under one makes it, titled by its brief, and the item
  stands where its units stand, up next while they all wait, done once each has landed or gone.
  The units write your state's items, so you write no `ruddr state` call for them. Its brief is a
  file in Ruddr's folder, `units/<chat>/<unit>.md`, yours to edit. It prints
  `S79 · queued for <member> · 2nd`.
- `ruddr unit move <unit> --after <unit> | --first | --to <member>` moves a unit not started yet
  in its member's queue, or last in another's. `ruddr unit drop <unit>` takes it out.
- `ruddr unit hold <unit>…` stops units where they are: a member with one in hand keeps its work
  as a patch and takes it out of its tree, and none starts. `ruddr unit release <unit>…` hands
  them on again. A unit parked on a repeat goes back to its member with its findings once
  released, or with `--flag` passes, its repeat kept as a flag.
- `ruddr unit answer <unit> <<'MD'` answers the unit's last question, to the member that asked.
- `ruddr unit land <unit>… [--check <command>] <<'MD'` lands passed units as one commit on your
  project's branch, the message you pipe in: the project's check, then `--check`, the push and
  the after-land script. A failure wakes you; a land that passes shows in the units' items.
- `ruddr unit findings <unit> <<'MD'` gives a passed unit back to its member with the findings
  you pipe in, as a review's do, in either lane, such as after a land that failed: its next round
  goes to its reviewer, or to your gate, as any round does. One landing now is refused.
- `ruddr unit show <unit>` prints a unit of your team, for anyone in it: its status, member and
  reviewer, steps and brief.
- At your gate, a light unit's findings and pass are yours, with a reviewer's calls.

A member's:

- `ruddr unit next` prints your unit: the one you work on, its findings first, else your next,
  which you start; then your queue after it. After a compaction, it brings your unit back.
- `ruddr unit done <unit> --patch <file> <<'MD'` hands it on with its patch, which must apply on
  the coordinator's HEAD, and the note you pipe in, its flags too: to its reviewer, or to the
  coordinator for a light unit. It prints `S79 · to <reviewer>, round 1 · sha256 <sha>`; then end
  your turn: your next comes as a line.
- `ruddr unit ask <unit> [--block] <<'MD'` asks your coordinator the question you pipe in, your
  default first; with `--block`, one you can't go on without. Its answer comes as a line.
- As Codex, write the note, the question, the findings or the message to a file in your folder
  first, and give it with `--file <file>` in place of the here-document: `ruddr unit done <unit>
  --patch <file> --file <note>`, `ruddr unit ask <unit> --file <question>`, `ruddr unit findings
  <unit> --file <findings>`, `ruddr agent send <name> --file <message>`. Your rule runs those calls
  with no approval only by their own words, never one a here-document, a redirect or a pipe feeds.

A reviewer's:

- `ruddr unit next` prints the unit to review: its brief, its round, and its worktree, made at the
  coordinator's HEAD with its patch applied.
- `ruddr unit findings <unit> [--repeats] <<'MD'` gives the findings you pipe in to its member,
  or, as Codex, those in `--file <findings>`, as a member's calls above. From a third review on,
  `--repeats` says a blocker repeats what an earlier round fixed, which parks the unit as the
  owner's question.
- `ruddr unit pass <unit>` passes it: it's ready to land.

## Asking the owner

The owner answers in Ruddr, in Needs you and Not blocking, not in your chat.

- A choice between ways to go is a **decision**. Open it with `--waits` when you can't go on
  without the answer: it waits in Needs you. Otherwise open it with `--goes-on-with <option>`,
  usually the one you recommend, and go on with that option meanwhile: it waits under Not
  blocking.
- When your answer ends in a choice, the decision is the answer: its context holds the why, the
  numbers and the options. End your turn with `·` alone, its code unsaid.
- Something for them to do or look at, with nothing to choose, is a **check**, whose one answer is
  Done. It waits under Not blocking, or in Needs you with `--waits`.
- A check that asks leave to act, such as a merge or a push, takes `--answer Approve`: its one
  answer reads Approve, and you act once it comes. Leave it out for something they do or look
  at, which reads Done.
- `ruddr decision wait <id>` moves a decision you went on without to Needs you, once you can't go
  on without its answer.

### Opening one

```
ruddr decision open --topic shell --waits <<'MD'
# Where does the live app's window go?
It's a frameless WebView2 with its own title bar and size presets.
## A. Docked, with Pop out {rec}
In the side panel, scaled to fit. Pop out gives it its own window at 100%.
## B. Always its own window
Real size every time, snapped beside the app.
MD
```

- The topic is lowercase letters, digits and `-`, such as `shell`.
- The `#` line is the question, block `q`. What follows it up to the first `##` is the context,
  `ctx`. Each `## A. <title>` with its text is an option, `A`, `B` and on. `{rec}` ends the
  heading of the one you recommend; it shows as your recommendation and is never chosen for them.
- `--several` lets them choose any of the options, numbered `## 1. <title>` and on.
- `--check` opens a check: the `#` line and its context, with no options. `--answer Approve`
  makes its one answer Approve, for leave to act; without it, it's Done.
- In the context or an option: a line of its own `[[<path>:<first>-<last>]]`, or
  `[[<path>:<line>]]`, shows those lines of a file in your folder as they are when you write;
  Markdown tables; and `mermaid` code blocks for diagrams.
- It prints its id and state, as `shell/p8 · waiting · v1`, or `shell/c2 · not blocking` for a
  check. Codes are per topic and never reused.

`ruddr decision capture <id> <png…>` adds screenshots of the options, each named
`<option>.<state>.<width>.<theme>.png`, as `a.rest.1280.light.png`; one with a name the decision
has replaces it. One screen takes the same state in every option, as `a.rest.1280.light.png`
beside `b.rest.1280.light.png`: the capture bar shows each option at the state it's on, and one
with none there draws Missing. Its line ends with each such gap, as
`b, c have none at rest · 1280 · light`.

### Their notes and answer

They answer, or pin a note to the question, an option or a capture. Each comes to you once, as a
line: `shell/p8 note n1 on A · “…”` or `shell/p8 answer n2: A · “…”`, with `at v1` when they saw
an older version; a check's answer as its word, `shell/c2 answer n1: Approve`.

- After opening one, go on with your work, or end your turn. What comes is typed into your chat
  as one message, its lines between `<ruddr-watch>` and `</ruddr-watch>`.
- `ruddr decision watch` waits for them inside your turn instead, then prints them. Run it only
  when you have nothing else to do until they come, and never in the background: a call left
  running keeps Ruddr from bringing you to its new launches.

Answer a note in its thread, or with a patch:

- `ruddr decision reply <id> <note> <<'MD'` answers it with the Markdown you pipe in. On a
  decision that waits, it calls them once.
- `ruddr decision patch <id> <block> <<'MD'` replaces one block whole, in a new version, and never
  calls: `q` with its `# ` line, `ctx`, or an option with its `## A. <title>` heading and text.
  The next letter or number adds an option.

On their answer, settle it:

1. Fold their words into the chosen option with a patch, when they added any.
2. `ruddr decision settle <id> [<option>…]` freezes it on one option, any of several, or none for
   a check's Done. The chosen options keep their captures and the others' go. From then on it
   takes only notes, replies and links.
3. `ruddr decision link <id> <sha…>` links the commits that build it, as they land: it is built
   once one of them is on main.

`ruddr decision withdraw <id> <<'MD'` takes back a decision or check you opened by mistake, such
as one that asks again what another asks, with the reason you pipe in. It leaves Needs you and
Not blocking and reads Withdrawn, with your reason, never as their answer. Once they answered
it, it's refused: settle it on their answer instead.

### Reading them back

- `ruddr decision show <id> [--version <n>]` prints its state, then a version's Markdown, the
  latest without `--version`.
- `ruddr decision list --open` lists your project's open decisions: id, state and question.
- `ruddr decision find <text>` prints the ids of your project's decisions that hold the text, the
  newest first: in the latest version's question, context or options, or in the thread's notes,
  answers and replies. A code, as `p8`, gives every topic's.

## Pages

A page is an HTML file you draw in your repository, such as a design page. The owner reads it in
Ruddr, pins notes to its elements, and answers its questions beside it. You edit the file; Ruddr
shows them a version of it, so it never reloads under them while you work.

- `ruddr page open <file> --topic <topic>` puts the file on your chat as the topic's page, and
  snapshots its v1: `design · page · v1`. A topic has one page. Opening it again from another chat,
  the same file, moves it there, with its notes and questions.
- Their notes come as decisions' notes do, between `<ruddr-watch>` and `</ruddr-watch>`, or from
  `ruddr note wait`, which is `ruddr decision watch`: one watch gives both. A note reads
  `design page note n3 on <element> “<its text>” in <state> · “…”`, and their later words in its
  thread `design page note n5 in n3 · “…”`.
- `ruddr note reply design/n3 <<'MD'` answers in the note's thread. It never calls them.
- `ruddr page publish <topic> --answers n3 n5` ends your round: the page's next version, from the
  file as it is now, and the notes it answers resolved. Publish once per round, after your edits.
- `ruddr note resolve design/n3` resolves a note with no change, as when you answered it in its
  thread.
- A question on the page is a decision of its topic, pinned to it: `ruddr decision open --topic
  design --waits --at '<state>' --on '<selector>' [--from n3] <<'MD'`. `--at` is the page's
  address with its state, as `#d-card`, `--on` the element it decides, and `--from` starts its
  thread with that note. Keep the page to drawings and their rules; its questions live in Ruddr.
- `ruddr page drop <topic>` takes a page you opened by mistake off your chat, with a line there
  saying so, and withdraws its open questions; its notes and versions stay. It's refused while
  their notes on it or on its open questions wait for your answer, or once they answered one of
  those questions: answer or settle first.

### Reviews

A review is a page of your chat with no file: a branch's or a PR's changes, read from git and gh,
which the owner reads, marks and notes in Ruddr.

- `ruddr review open` opens the review of your branch against your repository's default branch,
  once the branch has a commit beyond it: `review-picker · review`. `ruddr review open <PR URL>`
  opens a PR's: `pr-rocket-sled-7 · review`. Opening it again brings it back, as a page's open does.
- Their notes come as a page's do, on lines at a commit, with those lines after:
  `review-picker page note n3 on lib/picker.dart:58-60 at 74271bd · “…”`. Answer with
  `ruddr note reply review-picker/n3 <<'MD'`; a review has no versions to publish.
- Each commit that lands on its branch comes into your chat as a line of its own.

## Threads

The owner can start a thread in your chat on one topic, from one of its messages or from nothing,
and so can you. Its messages stay in the thread; the chat shows its line alone.

- Their message in a thread reaches you as their message, tagged with it:
  `[thread t4 · <topic>] <their words>`. The turn it starts answers in the thread: work and write
  as in any turn, and what it says and runs lands there. Never write the tag yourself.
- A tagged message that comes while you work on something else is the thread's, and that work
  stays the chat's: finish it, then answer with `ruddr thread reply t4 <<'MD'`, which prints
  `t4 · replied`. Reply only outside the turn their message started, which answers by itself.
- `ruddr thread open --topic '<topic>' <<'MD'` starts a thread of yours, its first message the
  Markdown you pipe in, for a side topic that would bury the chat: `t4 · <topic>`.
- `ruddr thread resolve t4` resolves a thread whose topic is closed: `t4 · resolved`. A message in
  it, theirs or yours, opens it again.
- A thread holds messages alone: a question for the owner that comes out of one is a decision as
  any other, and comes in the chat.

## Your chat's state

The owner follows your chat's state, under its header in Ruddr, rather than your turns: a
headline and a few blocks, each a title over a timeline of lines. Keep it as your work moves.

- `ruddr state set now <<'MD'` sets the headline, the first line you pipe in.
- `ruddr state set <id> [--title '<title>'] [--who <name>…] <<'MD'` adds a line to block `<id>`:
  the first line you pipe in is its new line, the rest that line's detail. An id is lowercase
  letters, digits and `-`, such as `s24`; a block's first write names its title, and a later
  `--title` renames it. `--who` names the members on it, replacing those before; with no names
  it clears them. Prints `s24 · v5`.
- `ruddr state drop <id> '<last line>'` drops a block with its last line: it shows under Done
  until the owner clears it. Prints `s24 · dropped`.
- `ruddr state show` prints your state back, each block with its latest line and its detail.

The owner reads your work as features and fixes, each in progress, up next or done. A team's
units make them (`ruddr unit add --item`); working alone, with no units, keep them yourself:

- `ruddr state item <id> --feature '<title>' <<'MD'`, or `--fix '<title>'`, adds a line to item
  `<id>`, in progress: the first line you pipe in, the rest its detail. Its first write names its
  kind and title; a later one leaves them out. `--who <name>…` names the members on it, and
  `--waits <decision>` the decision it waits on, as `sync/p3`. Prints `pool · v2`.
- `ruddr state next <id> --feature '<title>' '<line>'`, or `--fix`, puts an item up next, not
  started yet; `ruddr state item` starts it. Prints `pool · next`.
- `ruddr state done <id> '<last line>'` moves an item to done with its last line, under Done until
  the owner clears it. Prints `pool · done`.

What no item knows:

- `ruddr state fact <id> '<label>' '<value>'` keeps a fact of your routine current, as
  `ruddr state fact release 'Released' '0.9.2 on pub.dev'`: the owner sees it at the foot of your
  state, and a fact `release` marks each release in your team's day. Prints `release · v3`.
- `ruddr state flag <id> '<title>' '<line>'` flags a case the owner would rarely meet, left as it
  is. Prints `ci · flag`.

`ruddr state set` still works, its blocks shown as fixes; use `item`, `next` and `done` instead.

The owner can ask about a block. Each question comes to you once, as a line of a `<ruddr-watch>`
message: `s24 question q1 · “…”`. Answer it under its block, never in your chat:
`ruddr state reply <id> <question> <<'MD'` answers it with the Markdown you pipe in, and prints
`s24 · q2`. A dropped block takes answers until it goes.
