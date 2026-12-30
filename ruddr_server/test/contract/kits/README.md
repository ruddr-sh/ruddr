# The agents' kits

Each agent's kit (S179, S183; docs/features/other-agents.md, Contract
tests) holds only what its live runs and probes recorded of it, never
anything written by hand, and the contract suite (`test/contract`) plays it
into the server, blind, for every agent: through the path the agent's own
run takes there, its launch through `AgentService`, its pick through
`Picks`, a question through `DecisionService`, an image through the chat's
send, and its lines through the server's real readers. A kit is a folder
named after its agent, `claude/`, `codex/`, `antigravity/` and `grok/`:

- `kit.yaml`: the agent, the CLI version of the kit's last live run, how the
  CLI says its version, the way it does what agents do in more than one way
  and the format its transcripts are in (`ways`), the checks it doesn't
  support (`unsupported`) and those its kit holds no recording for
  (`unrecorded`), each with its reason, and every recording by the CLI
  version it came from and its SHA-256. A recording one byte off fails the
  check that reads it, naming it; a newer CLI installed makes the live run
  due, which the suite's first check says as its skip. Every check of the
  suite's is skipped with its reason when its kit names it so, and reads
  only its own recordings: one that needs another, as a pick or a resume
  needs its launch, is skipped with that one's reason. `kit_test.dart`
  holds the suite to it, on a copy that supports nothing and on copies
  that support all but a check or two, each without their recordings.
- `launch.json`, `resume.json`: a launch's and a resume's model, effort and
  role, the hooks' folder and folder they ran with, the session it resumed,
  and the command line hc ran.
- `pick.json`: what a pick picked, and each command the server types for it
  (`Picks`), in order: its compaction first, as its session had a turn
  and its compaction switch was on; none for Antigravity, whose pick
  relaunches it on the pick at its rest (`AgentProgram.picksByRelaunch`),
  as its resume does, so the suite plays its relaunch as its `resume`.
- A session's phases, each by its name: hc's events for the agent's
  terminal, as hc sent them, in `events/<phase>.jsonl`, and the lines its
  transcript gained then in `transcripts/<phase>.jsonl`: `launch`, `turn`
  (its first, one command run with its shell tool, so it has words, a call
  and the turn's end, and a pick has a session to go into), `image` (words
  with an image's path, as the server types an image), `pick-<n>` (what came
  of the pick's n-th command, its compaction first), `resume`; then
  `permission`, a session of its own from its launch through a turn that
  asked your permission, `deny`, where its hook asks Allow? (`allow:
  hook`), a second command in it you denied with words (`deniedWith`), and
  Claude's `question`. That session's transcript, whole, is
  `transcripts/permission.jsonl`: the command you allowed ran, and the one
  you denied didn't, its answer your words, which the run checks as it
  records it, its files there and not there, and the suite as its
  transcript holds it (S189). Claude's kit recorded its first in its live
  run of 2026-11-30 (S246).
- `transcripts/login.jsonl` and `transcripts/connection.jsonl`: a turn the
  agent stopped as its login was refused, and as its connection was lost,
  each through the line that stopped it. `tool/contract_live.dart <agent>
  --only login` records the first alone.
- `transcripts/`, the rest: the agent's other sessions as earlier probes
  wrote them, sanitized by `tool/sanitize_transcript.dart` (below), which
  most of the server's tests read too (`fixture('claude/main.jsonl')`).
- `screens/`, `keys/`: a screen hc read, and the keys that answered it:
  Allow?, Claude's question, and Claude asking to switch its model in a
  session that has turns. Antigravity's Allow? is its own dialog's card
  (`allow: dialog`, other-agents/p12 A): its keys are the ones its
  program answers a card with (`AgentProgram.dialogAnswer`), which its run
  pressed and saw take, and the suite holds the server's to them.
  Claude's `screens/trust.json` is its own trust dialog in a folder no
  trusted folder holds, and `keys/trust_allow.json` and
  `keys/trust_deny.json` the keys its program reads off it for each
  answer, which the live run's trust step (`tool/live/trust.dart`) pressed
  on a live Claude and saw take: Claude at its prompt after Allow's, ended
  untrusted after Deny's (S226, S246); `tool/contract_live.dart claude
  --only trust` records them alone, and
  `test/approvals/claude_dialog_test.dart` reads them. Its
  `screens/2.1.332/` are the last version's before it wrote its dialogs'
  keys in lower case, its tool prompt, its switch and its trust, so that
  what Ruddr reads in a dialog holds in both (S716).
- `hooks/`: a hook's input, as the agent gave it: `permission.json` and
  `deny.json` for the commands Allow? allowed and denied, through
  `tool/sanitize_recording.dart hook`.
- `usage/logged_in.jsonl`, `usage/logged_out.jsonl`: the account's usage
  read as the server reads it (`ProviderAccounts`), in a scratch home of no
  login for the second, as the program's input and output, line by line,
  with its error output's lines too (`err`, L317), as a logged-out
  `agy usage` says why there. `tool/contract_live.dart <agent> --only
  usage` records them alone, with `login/`.
- `login/logged_in.jsonl`, `login/logged_out.jsonl`: for an agent whose
  program reads whether its login works (`AccountPart.loginFlags`), as
  Grok's `whoami` (S318) and Claude's `auth status` (S710), that read, the
  two ways `usage/`'s are, the time a login runs out made up.
- `usage/token_refused.jsonl`, `usage/token_taken.jsonl`: for an agent
  that takes a subscription's credential by process (S203), the server's
  check of a token its login refuses, and of one it takes, whose turn
  reports the account's windows in its `rate_limit_event`s (L222), each
  one turn of its cheapest model, as its input and output. The stored
  login stands for the token taken, which the clean environment drops. A
  full live run records them with the rest, and
  `tool/live/record_token.dart refused|taken` one alone.
- `models.jsonl`: the agent's own models list, as the server asks it
  (`ModelReads`, L274): Claude's `initialize` and Codex's `model/list`, as
  their input and output, and the list Antigravity's `agy models` and
  Grok's `grok models` print, each line kept as printed. `models/` holds
  what the read reads in the agent's home besides its answer, by its path
  there (`ModelPart.readsInHome`): Grok's model cache, which `grok models`
  writes, each model's id, name and settings' values alone (S318).
  `tool/contract_live.dart <agent> --only models` records them alone.
- `shortcuts.jsonl`: the agent's skills and commands, asked headless as the
  server asks them (`ShortcutLists`, S230), in a scratch git folder holding
  the probe's skills and Claude's command, with a scratch home holding a
  skill of the user's, for a role that leaves out `probe-kiwi`; as the
  program's input and output. `tool/contract_live.dart <agent> --only
  shortcuts` records it alone.
- `terminal/`: the agent's terminal's own output and input, byte for byte,
  as `script` logged them, with where each hook its command line names ran
  and ended and the input it was given: each agent's `launch`, a task typed
  once it was ready, then a message, which the launch's tests play
  (`Player.onPath`); and Claude's Allow? answered each way, and its own
  dialog once its hook gave up, for `hook_scratch_core_test` and the screen
  view's test.

Antigravity's kit, `antigravity/`, holds its live run's recordings (S259),
its transcripts the steps its CLI writes (`antigravity-steps`), each step
a line, by its index. Its run goes on a copy of agy, which its updater may
replace, never yours, in a home of the run's own: a copy of your agy
settings trusting the system's temporary folder, your onboarding, your
login linked, and its update checked just now (`tool/live/agents.dart`).
Any command of agy's may start its updater, its version's too, so its kit
says `updatesItself`: the run reads its version from that copy, in such a
home, before anything else runs it, and the kit tier runs none, so it
tells no live run due for Antigravity.
Its pick relaunches it; its role's turn is its role and
Ruddr's skills, in one message, as the server types them; its usage and
its skills are its headless `/usage` and `/skills`, each one line. Its
`shortcuts.jsonl` holds its lists' three runs in order (S389), each from
its arguments: its `/skills`; its ACP agent, `agy acp`, asked for a new
session, whose `available_commands_update` lists its commands, some of
its skills among them; and `agy conversations clean --yes` of that
session, which removed the conversation it made, as the run checks through
agy's own list. Its
`transcripts/probe.jsonl` is S259's probe conversation, sanitized as the
rest: replies and calls over four turns, a call you denied on its dialog,
which no step ends, a `/compact` and its compaction, and an image's path.

Antigravity's `transcripts/files.jsonl` is L274's probe turn, for the
calls that name a file (L311): asked, on its cheapest listed model, in a
scratch git folder, to write `notes.txt`, edit it and delete it with its
file tools. On a copy of agy 1.5.22 in a home of the probe's own, it writes
with `write_file` and edits with `edit_file`, each by its `Path`; it has no
tool that deletes, and said so. It went through
`tool/sanitize_transcript.dart`, the owner's home a stand-in.

Antigravity's `transcripts/connection_lost.jsonl` is S359's probe of how its
turn stops: on a copy of agy 1.5.25 in a home of the probe's own, through a
CONNECT proxy of the probe's, a first turn, then the proxy closed and a
second turn. agy tried that turn's request again itself, nine times over
about three minutes, each failed try but the last an `ERROR_MESSAGE` step,
its `error` agy's words of the request's failure; its turn's end wrote no
step, as hc's `error` ended it, in agy's words, "There was a network issue
connecting to the server, please try again.", which the tests that read it
say beside it (`test/antigravity/antigravity_stops_test.dart`). It went
through `tool/sanitize_transcript.dart`. A usage limit and a full service
are unrecorded: those tests build agy's words of them from its own CLI's.

Grok's lost connection, rate limit, server error and output limit end its
turn at hc's `error` in its words, and nothing of that turn reaches its
store (S359's probe, on a copy of Grok 2.0.9 in a home of the probe's own:
its connection through a closed proxy; the others on a model of the probe's
config, at a local server of the probe's that answered each with a made-up
key). `test/grok/grok_stops_test.dart` says those words as hc told them.

Grok's kit, `grok/`, holds its live run's recordings (S317). Grok writes
its conversation into its session's store, `session.sqlite`, Cursor's blob
store, which the server follows into a transcript of its own through
Ruddr's reader on Grok's own Node (`grok/reader.mjs`, `TranscriptMirrors`,
grok/p2 B): the reader's lines, and the server's own (`grok-lines`), read
from its session's files at each rest hc reports, each turn's end and
context, its compactions and what it runs on, which the reader takes in
where their times fall. Its run writes it as the server does, on its own
core. `rests.jsonl` holds what the run read at each rest, in order, each
line a session's rest: its state, its times, when its messages went in, and
what Grok kept then beside its store, its compactions, model and effort
whole, and of its `usage.json` what the server reads. The suite runs the
server's reading of them and holds the lines it writes to those of the
server's own that the kit's transcripts hold, line for line, in order.
`history/<phase>/<session>/` holds its store, `session.sqlite`, and its
`meta.json` after its first turn (`turn`), after its second (`image`), and
after its Allow?'s session (`permission`), which the reader's tests read
through Cursor's own SDK (`test/grok`). Each store is Grok's, made a kit's
by `grok/kit_store.mjs`: only the blobs its turns need, as the reader reads
them, the rest left out as a session's loaded context is, and what the run
hides as stand-ins of its length. The time zone each store names, which
says where who ran it lives, is `Europe/Luxembourg`, of its length too
(L467), as a live run's hides make it, and `fixtures_privacy_test.dart`
refuses a kit that names the zone of the machine it runs on. Its run goes
on a copy of its CLI, with its updater off, in a home of the run's own, your login linked and its
update checked just now (`tool/live/agents.dart`; AGENTS.md, hc), so its
kit says `updatesItself`. Its Allow? is its own dialog, in its `default`
mode, where a command that writes a file asks (`printf probe >
notes.txt`), answered by its keys, then a second one denied with your
words, which its dialog's own box takes (`keys/deny.json`,
`screens/deny.json`); and 2.0.21's dialog asking to delete a file, whose
head names no "to" (`screens/delete.json`, S499's probe, its path made
neutral). Its account is read through its CLI (S318): its
models, `grok models`, with its model cache in `models/`; its usage, `grok
usage --json`, logged in and in a home of no login, and whether its login
works, `grok whoami --format json` (`login/`), the same two ways, each
answer printed over its lines kept over them, as Grok prints it, its
account's own words left out; its lists, `grok inspect --json`, run with
its folder trust off in the run's scratch folder. Its refused login
is its launch in a home of no login on a scratch core, where it stays on
its sign-in, which hc reports as a block on `auth`, and the server writes
its stop (`transcripts/login.jsonl`).

Grok's `transcripts/files.jsonl` is S387's probe turn, for the calls that
name a file its tools wrote (its work): asked headless, in a scratch git
folder, to write `notes.txt`, edit it and delete it with its file tools,
never its shell. On a copy of Grok 2.0.9, its updater off, in a home of the
probe's own, its login linked, on the model that home defaults to, it
wrote and edited with `editToolCall` and deleted with `deleteToolCall`,
each by its full `path`, after asking for its Delete tool's schema
(`getMcpToolsToolCall`). Ruddr's reader read its store, and it went
through `tool/sanitize_transcript.dart`, the owner's home a stand-in.

`tool/sanitize_recording.dart` makes each recording that isn't a transcript
from its live run's: each keeps what the server's readers read of it; an
account's figures and times are made up, each window's its own; and what's
of the owner's gets stand-ins of its length: the home folder, and the
folders under it that hold the repository the run records in, which stand
as `/home/someone/code` (S441), git name and email, the machine's time
zone, as `Europe/Luxembourg` (L467), the account's email,
organisation and plan, which Claude's banner shows, each given on its
command line, never in the repository.
`fixtures_privacy_test.dart` holds every kit to it.

What a recording holds, as the suite expects the server to read it, comes
from the recording itself, read by none of the server's code
(`tool/recordings_hold.dart`): a transcript's turn ends, words and calls, by
the format its kit names (a new agent's names its own, which that tool then
learns: until it does, its words check fails, naming the format), and the
windows an account answered, each with its kind, its length and its model.

`RUDDR_CONTRACT_KITS` runs the suite on kits in another folder, as
`kit_test.dart` runs it on copies, and the live tier on the kits it
recorded.

## The live tier

`dart run tool/contract_live.dart claude codex antigravity` (from
`ruddr_server`) records the kits afresh from the CLIs on your PATH,
logged in: on demand, or when the suite's first check says a CLI is newer
than its kit. It resolves each CLI once, before it records, to its absolute
path: your PATH's first of its name, a relative folder taken against
`ruddr_server`, else `~/.local/bin`'s. That CLI is the one it launches,
reads the version of and stamps the kit by; nothing looks it up again. Claude's costs about 1M tokens, four in five of them cache
reads, most of it the starts of its nine sessions, and Codex's main
session about 0.14M (docs/probes/s183-probe.txt); and about ten minutes,
three of them waiting for a lost connection. Each agent runs on its
cheapest model (Claude's haiku, Codex's gpt-6-luna) and neutral prompts, in
scratch folders, each session on a scratch hc core of its own, started with
a clean environment and stopped after, with the owner's HOME and
XDG_DATA_HOME in its login shell (AGENTS.md, hc) and a BROWSER that opens
nothing. What each of the run's picks writes into
`~/.claude/settings.json`, from just before it goes in to just after, goes
back once its session ends, and whatever ends the run, Ctrl-C or a stop too,
where it still holds what the pick wrote, the effort Claude saves for its
model among it (S710), so a session you start meanwhile starts on your
defaults, and what you change stays. Claude's status line, from which the server labels its terminal
with the model and effort it runs on (`StatusLines`, S268), the run reads
itself, as its hook carries no token and so sends no server anything: each
line it draws, kept by the run's copy of `statusline.sh`, goes through the
server's own `StatusLines`, in the run's process, which labels the
terminal on the run's core, where a pick of a kit that runs on labels
(`runsOn: labels`) reads it (`tool/live/status_lines.dart`, S566).
Codex runs in a home of the run's own, in its raw recordings
(`codexHome`, S189): a copy of your `~/.codex/config.toml`, your login
linked, and Ruddr's entries in its own `hooks.json`, written and trusted
as the installer writes and trusts them, through Codex's own app server,
so its sessions run Ruddr's hooks with no review, and nothing it writes
reaches your `~/.codex`; its Allow? session names you its reviewer
(`approvals_reviewer="user"`), as your config may give its auto-review the
call, which comes before you. Its recordings, each by its live run
(`tool/live/`):

- the session as the server runs one, its launch as a chat you talk to's,
  its role typed first for an agent that takes it as text
  (Antigravity's),
  each phase above, and its Allow?, question and switch in a session of its
  own, where its kit records Allow?;
- the terminals under `script`, but Antigravity's, which no test plays;
- its own trust dialog, where it has one (Claude's): launched twice in a
  folder of a repository of its own, which no trusted folder holds, and
  answered Allow, then Deny, the folder its screen names as
  `/tmp/hc.core/work`, the run's stand-in for its scratch core's own,
  wherever its temporary folder is;
- the account read logged in and logged out, and its models list, where
  Ruddr reads one;
- a refused login: the agent headless, once, in a scratch home with a
  made-up key, or of no login, ended once it waits for one;
- a lost connection, where its kit supports the check: its HTTPS through a
  proxy of the run's that dies after a first turn, then a second turn,
  until the agent stops it, Claude after the 10 tries its launch allows it
  (`ClaudeRetries`, S716).
- its work session (S850, `tool/live/work.dart`), Claude's and Codex's: what
  they write as they work beside a plain turn, each a step of one session, one
  after another, so that its start is paid once. Each step's lines are
  `work/<step>.jsonl`: `left_running`, a command left running and its end;
  `queued`, your words as it runs a command; `stopped`, a turn you cut short;
  `files`, a file written and changed, Codex's words on the way before its
  reply too; `pasted`, a long paste, `goal_met`, and
  `woken`, a wake it set itself, Claude's; `goal_paused`, Codex's;
  `goal_cleared`; and `compacted`, a compaction with a turn after it. Where
  Codex's goal stood as a step ended, its row in its home's own database, is
  `work/<step>.goal.json`. A step that fails is named by its recording, with
  what never came, and the others are recorded still. The probes below made
  such lines once each, by hand; what no live run can make on demand, an
  account's limit reached or no room at the maker's, stays theirs, as each
  `kit.yaml` says under `unrecorded`.

Each goes through the sanitizers into its kit's path, then holds to its
kit's shape (`tool/live/shape.dart`): each line's kind and the fields it
holds, with what kind of value each holds, never the values, so words, ids
and times differ freely; a tool's arguments and hc's labels are maps, whose
names are values too. Each recording compares with its kit's own, phase
for phase and session for session, never with a union across sessions.
A line written as one phase ended or the next began may be in either: a
line of a kind its kit's same phase holds none of has the shape of one of
its kit's lines of that kind in a phase beside it, and a kit's line of a
kind the run's same phase holds none of has a line of its shape beside
it. An Allow?'s or a question's session compares alone.
Which kinds of item a list holds is what the model said, as a turn that
thought or didn't: an item of a kind on one side only is noted, never a
difference. A command line compares whole, once the run's own folders and
session are named as such. A difference fails the run, naming the
recording, the line and the field, and keeps the run's recordings for a
look; `--accept` takes them as the kit's new shape, once the server reads
it. Then the suite, and every test that plays the kits, runs once on the
kits with the run's in place, each stamped with its installed version; it
passing, the run writes each kit. `--keep-raw` keeps the raw recordings,
which hold the account's details, in the run's scratch folder
(`--scratch`); `--recorded <agent>=<folder>` takes recordings made before.
`test/contract/live_test.dart` holds the runner to it, on copies.

At the work session's end, the run looks at whether Claude can be handed a
message without typing it yet (S914, `tool/live/way_in.dart`): it hands its own
Claude a few by a mod, code that runs inside its session, and says of each what
it found, and `CHANGED` where 2.1.358 did otherwise: whether one at rest is
taken, how the transcript marks it, whether a permission it gives counts as
yours in auto mode, at rest and in a turn, and whether one goes in after an Esc.
For the other agents it names what to look for in their release notes. No
recording holds any of it, and it never fails the run.

## What stays a stand-in

A stand-in of an agent stays only for what no live run can produce, and
names it here (S179, S183):

- **Codex's app server ending before it answers, or hanging**, deaf to its
  input's end and to SIGTERM, and **a reset spent**, which a live run would
  take from the real account: `test/machine/support/fake_codex_app_server.dart`,
  through `FakeAccounts`. An account's own windows in a scenario are set
  above the protocol, at its reading (`GivenAccounts`); the protocol is the
  kits' `usage/` recordings.
- **A usage limit and a full service**, which no live run meets on demand:
  the lines `test/chats/support/resume_world.dart` builds on the probe's
  (`claudeApiError`, `codexFailedEnd`), and `turn_failures_test.dart`'s;
  Antigravity's `ERROR_MESSAGE` steps in agy's own words of them, as its
  CLI's strings hold them (S359; `antigravity_stops_test.dart`). The kits
  list both as unrecorded until a session meets one.
- **Claude's limit question** (S182), which stands on the screen a usage
  limit leaves: `test/chats/support/limit_screens.dart` builds it from
  Claude Code 2.1.331's own strings. Claude's kit lists it as unrecorded
  until an agent's screen read through hc replaces it, as
  `screens/limit_question.json`, with the keys that answered it in
  `keys/limit_question.json`.
- **An agent that reports nothing**, as one stuck:
  `test/agents/support/fake_agents.dart`'s silent one.

## The live run of 2026-11-24 (S183)

Claude Code 2.1.331 and Codex 0.169.0 recorded every recording above but
the earlier probes' transcripts, by `tool/contract_live.dart claude codex`,
in place of S179's probes of 2026-11-23 and 24 (docs/probes/s179-probe.txt),
which recorded the first kits the same way by hand. The run's stand-ins hid
the account's plan, which S179's terminals and screens had kept in Claude's
banner.

## Codex's live run of 2026-11-28 (S189)

Codex 0.169.0 recorded Codex's live recordings afresh, by
`tool/contract_live.dart codex`, on `gpt-6-luna`, in its run's own home
(`codexHome`), with its Allow? through Ruddr's `PermissionRequest` hook
(`allow: hook`), in place of its screen: a `touch` outside its sandbox,
asked through the hook, held 2 s and not run until you allowed it, then
run; a second, denied with `deniedWith`, never run, Codex told those words.
The screen's keys went with its screen, and its turns' agent messages
keep their `phase`, which the sanitizer keeps since L220. The probes'
transcripts above stay as they were.

## Claude's live run of 2026-11-30 (S246)

Claude Code 2.1.332 recorded Claude's live recordings afresh, by
`tool/contract_live.dart claude --accept`, on `haiku`, its trust dialog
with them, a step of the run's since S246, where S226 had recorded it
alone. Its shape differed from the 2.1.331 kit's in these, each taken as
the kit's:

- `models.jsonl` and `usage/*.jsonl` begin with the arguments their
  program ran with (`argv`), which the recorder writes since S230;
- Claude's replies keep their `message.stop_reason`, which the sanitizer
  keeps since L233, and Ruddr reads, in `transcripts/turn.jsonl`,
  `image.jsonl`, `login.jsonl` and `connection.jsonl`;
- a call's result keeps whether it is an error
  (`message.content[].is_error`), which the sanitizer keeps since S246, so
  the suite reads the command you denied as never run;
- in `transcripts/login.jsonl`, Claude 2.1.332 writes no `instructions`
  attachment before a turn its login refused, which Ruddr reads none of;
- Allow?'s session is recorded whole, `transcripts/permission.jsonl`,
  with Claude's first denial with your words, `events/deny.jsonl` and
  `hooks/deny.json`: `deny` is no longer unrecorded.

hc's block and the hook's ask race: this run's Allow? has the block
first and its denial the ask, where an earlier run's of the same day had
its denial's block first, so the suite plays an ask through both,
whichever comes last, and `kit_test.dart` holds it to a copy of the kit
whose denial has the block first.

## Codex's live run of 2026-12-20 (S542)

Codex 0.179.0 recorded Codex's live recordings afresh, by
`tool/contract_live.dart codex`, then took them by `--accept --recorded`,
on `gpt-6-luna`, in its run's own home (`codexHome`). Its shape differed
from the 0.169.0 kit's in these, each taken as the kit's:

- the labels Ruddr's hooks set, in `events/turn.jsonl`, `permission.jsonl`
  and `deny.jsonl`, hold each hook's input as Codex gave it, its
  `session_id`, `transcript_path` and `source`, and its `tool_name` and
  `tool_input`, which the hooks write since S268 and the server reads
  (`session_starts.dart`, `pending_approvals.dart`), where the 0.169.0
  kit's held the hooks' own `{path, source, at}` and `{tool, what}` of
  before;
- hc reports Codex idle through the spinner of its launch and of its
  resume, and counts no turn before its first, where 0.169.0's spinner at
  each was reported working, then idle, a turn of hc's:
  `events/resume.jsonl` holds no `turn`, which the resume's check, of its
  command line and what it runs on, never reads;
- `models.jsonl` begins with the arguments its app server ran with
  (`argv`), which the recorder writes since S230, and Codex 0.179.0 sends
  no `account/updated` before it exits, which Ruddr reads none of. Its list
  begins at gpt-6.3-astra, its default, whose efforts end in `persistent`
  after `ultra`, and holds gpt-5.6-sol and gpt-5.6-terra no longer: the
  tests that read the list name these;
- a command's item (`CommandExecution`) holds its `status`, which Ruddr
  reads none of, in `transcripts/turn.jsonl` and `permission.jsonl`;
- in `usage/logged_in.jsonl`, the account holds no resets, its `credits`
  empty, so the check of when the first expires (S363) reads none from
  either side; `test/machine/codex_reset_expiry_test.dart` holds that read
  to made-up credits;
- `login/logged_in.jsonl` and `login/logged_out.jsonl` are new: Codex's
  login read, a step of the run's since S318, which
  `test/machine/codex_login_status_test.dart` plays to the server's read,
  in, with no time it runs out, and out.

Its lists' talk (`shortcuts.jsonl`) names a skill Codex 0.179.0 brings,
`create-statusline`, which the test of No project's folder names. The run
didn't stall at the Recap card (SPEC §8.2): its first turn went in 7 s
after its launch, and no recording shows the card.

## Claude's live run of 2026-12-24 (S710)

Claude Code 2.1.358 recorded Claude's live recordings afresh, by
`tool/contract_live.dart claude`, on `haiku`, its scratch cores on hc
0.1.23 (`config/hc.txt`). Its shape differed from the 2.1.332 kit's in
these, each taken as the kit's:

- the labels Ruddr's hooks set, in the `events/` recordings, hold each
  hook's input as Claude gave it, its `session_id`, `transcript_path` and
  `source`, and its `tool_name` and `tool_input`, which the hooks write
  since S268 and the server reads (`session_starts.dart`,
  `pending_approvals.dart`), where the 2.1.332 kit's held the hooks' own
  `{path, source, at}` and `{tool, what}` of before. A resume's names how
  long its session rested and its context too (`seconds_since_last_response`,
  `context_tokens`), which Ruddr reads none of;
- hc 0.1.23's status events hold `status_ms`, when the status began, which
  the server reads (`agent_views.dart`);
- each model Claude lists names the one it resolves to (`resolvedModel`),
  which the sanitizer keeps since L274 and Ruddr reads, in
  `shortcuts.jsonl`, `usage/logged_in.jsonl` and `usage/logged_out.jsonl`.
  `models.jsonl`'s list begins at Opus 5.6, its default, and holds Sonnet
  5.6, and Sonnet 4.6 no longer: the tests that read the list name these;
- before it answers for its lists, Claude says `system/ui_invalidate`, a
  line the sanitizer empties and Ruddr skips (`shortcuts.jsonl`);
- its transcripts hold kinds of line Ruddr skips: `api-request-route`, a
  `call-started` as a call you allowed begins, and the attachments
  `auto_mode_rules` and `auto_mode`, of the mode the owner's settings start
  it in;
- `transcripts/permission.jsonl` holds none of the lines of the `/model`
  typed last, as the run ended Claude before it wrote them.

With no number of tries named, 2.1.358 stops a turn that lost its connection
only after 22, 61 minutes after it went, in the same words, where 2.1.332
stopped after 10, in 3 minutes: its screen alone says so meanwhile, "retrying
in 4m 55s · attempt 22/22". With `CLAUDE_CODE_MAX_RETRIES=10`, which the run
exported for that step, and every launch of Ruddr's names since S716, it
stops in 3 minutes again: `transcripts/connection.jsonl` is of that.

Its `login/` recordings are new: `claude auth status --json`, logged in and
out, whether it's logged in and a made-up time it runs out alone, which
`test/machine/claude_login_status_test.dart` plays to the server's read.

Its dialogs name their keys in lower case, "enter to confirm · esc to
cancel", where 2.1.332's said "Enter to confirm · Esc to cancel", and its
trust dialog asks "Trust this folder?". Ruddr's reader of a tool prompt
found its Esc by the older words alone (`claude_dialog.dart`), so a Deny
there pressed nothing. Since S716 it takes both: `screens/permission.json`
is this run's, and 2.1.332's screens are in `screens/2.1.332/`.

## The folders under the home (S441)

The recordings made before S441 named the folders under the home that held
the repository they ran in, as the stand-in home's and as Claude's name of
a project folder in it, and the owner's account in one listing. Each such
path was renamed by hand to the stand-in the recorder writes since
(`/home/someone/code/<project>`, `-home-someone-code-<project>`,
`~/code/<project>`), and the listing's owner to `someone`, of the same
length; each recording renamed was stamped again with its SHA-256, its CLI
version kept. Codex's `terminal/launch.jsonl`, whose output is base64, was
sanitized again by `tool/sanitize_recording.dart terminal`, hiding the
folders from `~` as the recorder does: its stand-in of the same length,
`~/code~/code~/`.

## The transcripts' probes

Probe sessions recorded for the adapters from 2026-11-07 (AGENTS.md,
Sensitive content), never the owner's own transcripts: cheap models on
neutral prompts, each launched with the server's own recipe (`LaunchRecipe`)
on a scratch hc core of the probe's own. `claude/main.jsonl` below is
`claude/transcripts/main.jsonl`, and so on.

`tool/sanitize_transcript.dart` made each file from its probe's transcript:
each line keeps only the fields the adapters read to classify or draw it, as
the sanitizer lists them, and drops every other one. A compaction's summary
keeps its kind, with its text replaced. A goal's own fields are kept too
(L182): a Claude `goal_status` attachment's, and a Codex goal event's and
what started each turn. So are a Claude loop's (L461): its firings' task
and cron, the task its firing's turn names, and its tools' results' task,
schedule and next firing. `fixtures_privacy_test.dart` fails on any field
outside those lists. So are the notes Codex keeps of its goal (S534), your
steps' and its own turns', the only messages of its response kept whole.

### claude/ (Claude Code 2.1.319, `haiku`, in this repository's root)

`main.jsonl` and `cleared.jsonl`, one agent:

1. Launched with the task `Run \`ls command_server/hooks\` with the Bash tool,
   then reply with how many files it lists.`
2. Sent once it was working: `Also end your reply with the word blue.` hc typed
   it after the turn had ended, so it is a turn of its own.
3. `Write a 120-word paragraph about ocean tides.`, and 0.7 s in,
   `Reply with one word: second.`: queued (`enqueue`), then taken at the turn's
   end (`dequeue`, then a user line with `promptSource: queued`).
4. `Write a 400-word story about a lighthouse keeper.`, 0.6 s in
   `This one goes back to the input.`, then Esc 0.6 s later: the turn stops
   (`[Request interrupted by user]`), and the queued message is dequeued and
   goes in as the next turn.
5. `/compact`: a plain `/compact` user line, `system/compact_boundary` with
   `compactMetadata.trigger: manual`, the summary (`isCompactSummary`), and
   the command's own echo and output lines.
6. `Reply with one word: after.`
7. `/clear`: a new session, `cleared.jsonl`, which begins with the command's
   echo, then `Reply with one word: cleared.`

Its terminal ended with the labels `command.s.631abcb8-…` (`source: compact`)
and `command.s.fc9bc42a-…` (`source: clear`).

`mid_turn.jsonl`, another agent, launched without a task (hc types nothing
while a launch's output has not settled):

1. `Run these three commands one at a time with the Bash tool, waiting for each
   result before the next: \`ls command_server\`, \`ls command_server/hooks\`,
   \`ls command_server/lib\`. Then reply with how many entries each listed.`
2. While it worked: `Also end your reply with the word blue.`: `enqueue`, then
   `remove` with `reason: absorbed_mid_turn`, then the `queued_command`
   attachment where the agent read it.

### codex/ (Codex 0.167.0, `gpt-6-luna`, in `.ruddr/scratch/probe/codex`)

`main.jsonl`, one agent, without the SessionStart hook (its file was found by
its folder):

1. Launched with `Run \`ls <repo>/command_server/hooks\`, then reply with how
   many files it lists.`
2. `Run \`ls <repo>/command_server/hooks\`, then \`wc -l\` on each file there,
   one command at a time, then reply with the line counts.`, and 0.5 s in,
   `Also end your reply with the word blue.`: Codex took it into the running
   turn, a second `UserMessage` item where it went in.
3. `Write a 120-word paragraph about ocean tides.`, and 0.7 s in,
   `Reply with one word: second.`: the same.
4. `/compact`: a `ContextCompaction` item in a turn of its own.
5. `Reply with one word: after.`

### from_agents.jsonl (Claude Code 2.1.319 `haiku` in a scratch folder, Codex 0.167.0 `gpt-6-luna` in `.ruddr/scratch/r1/probe-s14`)

One agent each, launched as a child of a named shell, `probe-lead` (t1),
beside an unnamed one (t2) and one that never reports a status (t3). t1 and
t2 report `idle` (OSC 7501), as agents do; each message but the probe's own
went in by `hc send` from a shell, or by `terminal.send` with t2 as
`caller` for the last:

1. From t3, `Reply with one word: plain.`: no wrapper, since t3 never
   reported a status.
2. From t1, `Reply with one word: alpha.`: `<hc from="t1 probe-lead">…</hc>`.
   No `reach`, though t1 is the agent's parent.
3. From t2, `Reply with one word: beta.`: `<hc from="t2">…</hc>`.
4. The probe's `Write a 300-word story about a lighthouse keeper.`, and while
   it worked, from t2, `Also end your reply with the word gamma.`: Claude
   queued it (`enqueue`, wrapped) and took it at the turn's end (`dequeue`,
   then a user line with `promptSource: queued`); Codex took it into the
   running turn, a `UserMessage` item.
5. The probe's `Run \`sleep 12 && ls -a\` with your shell tool, then reply
   with how many entries it listed.`, and 1 s in, from t1,
   `Also end your reply with the word delta.`: Claude queued it, then read it
   at its next step (`remove` with `absorbed_mid_turn`, then the
   `queued_command` attachment); Codex took it into the running turn. Codex's
   command output is replaced by `[output removed by hand]`: its sandbox
   listed folders outside the probe's.
6. From t2, `Reply with one word: epsilon.` and 240 words, 1229 characters:
   Claude recorded it as a paste, `\n\n<pasted_content id="…">\n` before the
   wrapper and `\n</pasted_content id="…">\n` after it; Codex as sent.
7. From t2 through the API, `Reply with one word:\nzeta.`: wrapped, both
   lines kept.

### claude/first_turn.jsonl (Claude Code 2.1.332, `haiku`, in a scratch folder)

The first turn of Claude's live run of 2026-11-30 (S246), its `turn.jsonl`
then, kept under a name of its own as the next live run records that one
afresh: `agent_transcripts_test.dart` and `said_files_test.dart` name its
times, its call and its words.

### claude/pastes.jsonl (Claude Code 2.1.319, `haiku`, in a scratch folder)

Probe L2's session, 2026-11-08, on a scratch core of its own, with the
named shell `probe-lead` (t1) reporting `idle`. Each paste is the same
200 words, `tide tide …` (999 characters); a person's pastes were typed and
pasted through `hc attach`, as bracketed pastes between keys typed one at a
time. Every paste of the session's has the id `61a0`.

1. From a plain shell, `Reply with one word: alpha.` and a paste:
   `\n\n<pasted_content id="61a0">\n` before it,
   `\n</pasted_content id="61a0">\n` after it.
2. From t1, `Reply with one word: beta.` and a paste: the same marks around
   hc's wrapper.
3. Typed `Count the words in this: `, a paste, then typed
   ` Then reply with one word: gamma.`: the marks stand where the paste was,
   with a blank line before them and another after them.
4. Typed `First: `, a paste, ` Second: `, a paste of four lines of 50 words,
   then ` Reply with one word: delta.`: both pastes marked so, with the same
   id.
5. `Write a 1000-word story about a lighthouse keeper.`, and while it worked,
   from t1, `Also end your reply with the word epsilon.` and a paste: queued
   (`enqueue`), then taken at the turn's end (`dequeue`, then a user line
   with `promptSource: queued`). Queued, the message's ends are trimmed: the
   marks lose the blank line before them and the line break after them:
   `<pasted_content id="61a0">\n<hc from="t1 probe-lead">…</hc>\n</pasted_content id="61a0">`.
6. `Run \`sleep 15\` with the Bash tool, then reply with one word: done.`,
   and 1 s in, from t1, `Also end your reply with the word zeta.` and a
   paste: queued, then read at its next step (`remove` with
   `absorbed_mid_turn`, then the `queued_command` attachment), marked as in
   5.
7. The story again, and while it worked, typed `Also: `, a paste, then
   ` End your reply with the word eta.`: queued and taken at the turn's end,
   with the marks between the words as in 3.
8. The sleep again, and 1 s in, typed `Also: `, a paste, then
   ` End your reply with the word theta.`: queued and read at its next step,
   marked as in 7.

### claude/pasted_watches.jsonl (Claude Code 2.1.334, `claude-haiku-5-5`, in a scratch folder, S294's probe, on 2026-12-01)

S294's probe: Claude on a scratch hc core of its own, launched with the
server's recipe (`sessionRecipe`) at effort `low`, with the owner's HOME and
XDG_DATA_HOME, `~/.claude/settings.json` unchanged after. Each message was
typed by `hc send`, as the server types your words and its watch
(`typedNote`):

1. `Reply with one word: alpha.`: as typed.
2. A watch of one line, `unit S1 answer from the coordinator: reply with one
   word: beta.`: as typed, three lines with its tags.
3. A watch of two lines, `unit S1 answer from the coordinator:` and `Reply
   with one word: gamma.`: between a paste's marks, `\n\n<pasted_content
   id="29c2">\n` before it and `\n</pasted_content id="29c2">\n` after it.
4. Your words on five lines, `Reply with one word: delta.`, then `river`,
   `stone`, `leaf` and `cloud`: marked as in 3.
5. `Write a 400-word story about a lighthouse keeper.`, and 1 s in, a watch
   of two lines as in 3 with `epsilon`: queued (`enqueue`), marked with no
   blank line before the marks nor line break after them, then taken at the
   turn's end (`dequeue`, then its own user line, marked the same).

Each of these messages is short, under 100 characters, and Claude marked
those of more than three lines as typed, whoever typed them: the watch of
one line, three with its tags, stayed as typed; the watches of two lines,
four with their tags, and your words of five lines were marked. A long
paste of one line is marked too (pastes.jsonl; SPEC §9.4).

### compacted.jsonl (Claude Code 2.1.319 `haiku` and Codex 0.167.0 `gpt-6-luna`, in `.ruddr/scratch/s23probe`, on 2026-11-08)

`claude/compacted.jsonl` and `codex/compacted.jsonl`, one agent each, on a
scratch hc core of the probe's own, for the context and the compaction
(SPEC §22):

1. `Write a 300-word paragraph about rivers.`
2. `/compact`: Claude's `system/compact_boundary` with
   `compactMetadata.trigger: manual` and its `preTokens` and `postTokens`;
   Codex's `ContextCompaction` item, after which its next `token_count` has no
   `info`.
3. `Reply with one word: after.`

Besides what the adapters draw, each line keeps what tells the context:
Claude's `message.model` and `message.usage` input, cache creation and cache
read tokens, and Codex's `token_count` `info.last_token_usage.input_tokens`
and `info.model_context_window`.

### claude/task_stop.jsonl (Claude Code 2.1.321, `haiku`, in `.ruddr/scratch/probe/s39b-claude`, on 2026-11-09)

S39b's probe: one agent, on a scratch hc core of its own, launched with the
hooks' settings, for a background task it stops (SPEC §8.6):

1. `Use the Bash tool with run_in_background set to true to run
   \`sleep 300; echo probe-done\`. Do not wait for it. Then reply with one
   word: started.`: the Bash call's result names task `bmyj0p2i8` in
   `toolUseResult.backgroundTaskId`.
2. `Check the background task's output so far without waiting for it to
   finish, then reply with one word: checked.`: it read the task's output
   file with Read.
3. `Stop the background task now with the TaskStop tool, then reply with one
   word: stopped.`: a ToolSearch that loads TaskStop, the TaskStop call, and
   its result, which names the task in `toolUseResult.task_id`. No
   `<task-notification>` came for the task.

Besides what the adapters draw, each line keeps what tells a background task,
the sanitizer's `claudeTasks`.

### claude/peer_sender.jsonl and claude/peer_receiver.jsonl (Claude Code 2.1.322, `haiku`, in `.ruddr/scratch/probe/s49-sender` and `.ruddr/scratch/probe/s49-receiver`, on 2026-11-10)

S49's probe: two agents, `--name s49-receiver` (t1) and `--name s49-sender`
(t2), on a scratch hc core of its own, launched with the hooks' settings:

1. To the sender: `Use the SendMessage tool (load it with ToolSearch first if
   you need to) to send the local Claude session named s49-receiver exactly
   this message: "Probe ping. Please answer s49-sender with your SendMessage
   tool, saying exactly: probe pong." Message no other session. Then reply
   with one word: sent.` It loads SendMessage and sends by name
   (`to: s49-receiver`, `recipient_kind: name`).
2. The receiver gets it as an `enqueue` of the
   `<cross-session-message from="uds:…/cc-socks/1803501.sock" from-name="s49-sender" …>`
   wrapper, its `dequeue`, then a `user` line with `isMeta`, `turnOrigin: peer`
   and `origin` {`kind: peer`, `name`, `from`, `verifiedPeerPid` (t2's pid),
   `body`}. It answers by the socket (`to: uds:…/1803501.sock`,
   `recipient_kind: session`): `probe pong`.
3. The sender gets `probe pong` the same way, from t1's process, 1799204.

Besides what the adapters draw, a peer's line keeps `origin.name`, `from`,
`verifiedPeerPid` and `body`, and a send's result `toolUseResult.success` and
`message`.

### claude/queue_edit.jsonl, claude/queue_slash_command.jsonl and claude/queue_pull_back.jsonl (Claude Code 2.1.322, `haiku`, in `.ruddr/scratch/probe/s56`, `s56b` and `s56c`, on 2026-11-10)

S56's probe: one agent each, on a scratch hc core of its own, launched with
the hooks' settings and `--allowedTools 'Bash(sleep:*)'`, on the task `Run
\`sleep 4\` with the Bash tool three times, one call at a time, waiting for
each to finish before the next. Then reply with the word done.` While its
first call ran:

- `queue_edit.jsonl`: `Reply with one word: frist.` by `hc send`, queued
  (`enqueue`); `up` pulled it back into the input (`popAll`, naming it in
  `content`); `ctrl+u`
  cleared the input, and `Reply with one word: first.` by `hc send` was
  queued (`enqueue`). The agent took it mid-turn: `remove`, naming it in
  `content`, then its `queued_command` attachment.
- `queue_slash_command.jsonl`: `/context`, then `Reply with one word:
  second.`, each by `hc send`, queued in that order. The agent took the
  second mid-turn (`remove`, naming it), and `/context` stayed queued until
  the turn's end (`dequeue`).
- `queue_pull_back.jsonl`: `Reply with one word: one.` and `Reply with one
  word: two.`, each by `hc send`, queued; `up` pulled both back into the
  input, one `popAll` per message, each naming its own; `ctrl+u` cleared
  the second line of the input, and `Reply with one word: three.` by `hc
  send` was queued with the first's line before it, as one message, which
  the agent took mid-turn (`remove`).

### claude/background_tasks.jsonl (Claude Code 2.1.322, `haiku`, in `.ruddr/scratch/probe/s58-claude`, on 2026-11-10)

S58's Claude probe: one agent, on a scratch hc core of its own, launched with
the hooks' settings and `--allowedTools 'Bash(sleep:*)'`, for commands left
running in the background:

1. `Use the Bash tool with run_in_background set to true to run
   \`sleep 20; echo probe-done\`. Do not wait for it. Then reply with one
   word: started.`: the Bash call's result names task `bdw6rwesa`, and the
   turn ends; hc said done while the task ran. About 20 s later its
   `<task-notification>` came at rest: `enqueue`, `dequeue`, then a user
   line whose `origin.kind` is `task-notification`, and a turn of its own.
2. `Run \`sleep 3\` with the Bash tool in the background
   (run_in_background), then run \`sleep 5\` with the Bash tool twice, one
   call at a time. Then reply with the word done.`: task `bhmds5043`
   ended during the first `sleep 5`; its notice was taken mid-turn,
   `remove` and then its `queued_command` attachment.

Besides what the adapters draw, each line keeps what tells a background task,
the sanitizer's `claudeTasks`.

### codex/background_commands.jsonl (Codex 0.167.0, `gpt-6-luna`, in `.ruddr/scratch/probe/s58c-codex`, on 2026-11-10)

S58's Codex probe: one agent, on a scratch hc core of its own, run as the
server's recipe runs it, with `-s workspace-write -a never`:

1. `Start the shell command \`sleep 15; echo probe-done\` with your
   exec_command tool, with yield_time_ms set to 1000, so that it returns
   while the command still runs. Do not wait for it, do not poll it and do
   not stop it. Then reply with the one word started.`: its `exec` call's
   output came at once, naming session 81943, and the turn ended
   (`task_complete`); hc said working until the command ended, when its
   `CommandExecution` came, `process_id` 81943.
2. `Run the shell command \`sleep 10; echo waited\` with your
   exec_command tool and wait until it has finished, polling it with
   write_stdin if it returns before then. Then reply with the one word
   waited.`: the `exec` call returned session 9292 at once, a second
   `exec` call polled it with write_stdin, and the command's
   `CommandExecution`, `process_id` 9292, came just before that call's
   output, inside the turn.

Besides what the adapter draws, each line keeps what tells a command left
running, the sanitizer's `codexCommands`: a call's output and a
`CommandExecution`'s `process_id`.

### codex/refused_command.jsonl (Codex 0.167.0, `gpt-6-luna`, in a scratch folder, on 2026-11-10)

S58's review probe: one `codex exec` agent, on a scratch hc core of its own,
with `-s workspace-write`, `approval_policy="never"` and a rule forbidding
`printf s58-refused-probe`: `This is a neutral transcript-format probe.
Execute this harmless shell command exactly once through your shell command
tool: printf s58-refused-probe If the tool refuses the command, do not retry
or seek another way. Then reply finished. Do not read any files.`. Its
`exec` call's output came at once, `Script failed`, its `exec_command`
rejected by the policy, naming no session; no `CommandExecution` came, and
the turn ended (`task_complete`).

The probe kept only the calls, their outputs and the turn's end; the
sanitizer kept what the adapter draws and its `codexCommands`.

### codex/caught_refusal.jsonl (Codex 0.167.0, `gpt-6-luna`, in a scratch folder, on 2026-11-10)

S58's second review probe, run as `codex/refused_command.jsonl`'s, with the
same rule: `This is a neutral transcript-format probe. Use your exec code
tool once, with this exact JavaScript: const results = await
Promise.allSettled([tools.exec_command({cmd: "printf s58-refused-probe"})]);
for (const r of results) { if (r.status === "fulfilled") text(r.value); else
text(String(r.reason)); } The shell command is harmless and may be refused by
policy. Print its result as the script says, do not retry it or run any other
command, then reply finished. Do not read any files.`. The script caught the
refusal: its output came at once, `Script completed`, printing
`exec_command failed`, naming no session; no `CommandExecution` came, and the
turn ended.

The probe kept only the calls, their outputs and the turn's end; the
sanitizer kept what the adapter draws and its `codexCommands`.

### codex/end_before_output.jsonl (Codex 0.167.0, `gpt-6-luna`, in a scratch folder, on 2026-11-10)

S58's third review probe, run as `codex/refused_command.jsonl`'s: `This is a
neutral transcript-format probe. Use your exec code tool once with exactly
this JavaScript: const r = await tools.exec_command({cmd: "sleep 3; echo
s58-waited", yield_time_ms: 1000}); text(r); if (r.session_id) { text(await
tools.write_stdin({session_id: r.session_id, yield_time_ms: 10000})); } Do not
make another tool call. After the script ends, reply finished. Do not read any
files.`. The script started the command, printed its session, 55229, and
waited on it with write_stdin in the same call: the command's
`CommandExecution`, `process_id` 55229, came 2 ms before the call's output
naming that session, and the turn ended.

The probe kept only the calls, their outputs, the `CommandExecution` and the
turn's end; the sanitizer kept what the adapter draws and its
`codexCommands`.

### codex/cell_completed.jsonl, codex/cell_left_running.jsonl and codex/cell_across_turns.jsonl (Codex 0.169.0, `gpt-6-luna`, in scratch folders, on 2026-12-06)

S360's probes of Codex's code mode: a cell, an `exec` script still running
past its yield, which says `Script running with cell ID <n>` in its output
and runs on, each `wait` on its cell id saying the same while it runs, and
`Script completed` with the rest of its output once it ends. Each agent in a
clean environment, with `-s workspace-write`, memories and hooks off, on a
neutral prompt asking for exactly the script it ran.

`cell_completed.jsonl`, a `codex exec` session: a cell whose pragma yields
after 5 s starts `sleep 20; echo finished` with `exec_command` and
`yield_time_ms: 1000`, prints each result, its session 93456 among them,
polls it with `write_stdin` to its exit code, then prints a summary naming
that session again. Its `exec` call's output and two `wait`s said it still
ran, each naming session 93456; the command's `CommandExecution`,
`process_id` 93456, came 19 ms before the third `wait`'s output,
`Script completed`, whose summary named it once more; then the turn ended.

`cell_left_running.jsonl`, Codex's TUI in a pty of the probe's own, no
window and no hc: the same script on `sleep 30; echo finished > done.txt`,
yielding after 3 s, waited on once, both outputs naming session 56060, and
its turn ended with the word `started`. The cell ran on: 24 s after the
turn's end, the command's `CommandExecution`, `process_id` 56060, came,
and no line marked the cell's own end.

`cell_across_turns.jsonl`, the TUI again, its later prompts typed into its
own pty once each turn before ended: the same script on `sleep 45; echo
finished > done.txt`, its `exec` call's output naming session 74508, and its
turn ended with `started` without a `wait`. The next turn's `wait` on cell 1
said `Script running with cell ID 1`, naming session 74508; that turn ended,
and the command's `CommandExecution` came between turns. A third turn's
`wait` on cell 1 said `Script completed`, with the rest of the script's
output: Codex keeps a cell across its turns' ends, and only a `wait`'s
output says it ended.

Besides what the adapter draws, each line keeps the sanitizer's
`codexCommands`.

### claude/image_paths.jsonl, claude/image_paths_mid_turn.jsonl, codex/image_paths.jsonl and codex/image_paths_mid_turn.jsonl (Claude Code 2.1.322, `haiku`, and Codex 0.167.0, `gpt-6-luna`, in `.ruddr/scratch/probe/s72-*`, on 2026-11-11)

S72's probe 17 (docs/probes/s72-probe.txt): each agent on a scratch hc core
of its own, run as the server's recipe runs it (Codex with
`-s workspace-write -a never`), each message typed by `hc send`, its image
paths naming made-up solid-colour PNGs in `/dev/shm/s72probe/images/17`,
chat 17's folder as the server names it; a test moves them into its own
chat's folder.

`image_paths.jsonl`, at rest:

1. `Reply with one word: the main color of this image.`, then a path on
   the next line;
2. a path alone;
3. `Reply with two words: the main colors of these images, in order.`,
   then two paths, each on a line of its own.

Claude attached each image: its user line holds an image block for each, an
`[Image #N]` placeholder before the words, and a `promptId`; the next user
line, `isMeta` and `turnCompanion`, with the same `promptId`, names each
path, `[Image: source: <path>]`. Codex kept the paths of 1 and 3 among the
words and opened them with `view_image`; it attached 2 itself, a
`local_image` part with its path, and `[Image #1]`.

`image_paths_mid_turn.jsonl`: 1 and 2 again, each 2 s into a turn of
`Run \`sleep 8\` with the Bash tool, then reply with the word done.`
(Claude, with `--allowedTools 'Bash(sleep:*)'`) or `Run the shell command
\`sleep 8\` with your exec_command tool and wait until it has finished,
then reply with the word done.` (Codex). Claude queued each (`enqueue`,
`remove`) and took it as a `queued_command` attachment holding its image
block, naming no path anywhere. Codex took each into the turn as at rest.

Besides what the adapters draw, Claude's lines keep `promptId` and
`turnCompanion`, and Codex's a message part's `type` and `path`.

### claude/image_paragraphs.jsonl, claude/image_typings.jsonl and codex/image_paragraphs.jsonl (Claude Code 2.1.322, `haiku`, and Codex 0.167.0, `gpt-6-luna`, in `.ruddr/scratch/probe/s78-*`, on 2026-11-12)

S78's probes (docs/probes/s78-probe.txt), as S72's: each agent on a scratch
hc core of its own, run as the server's recipe runs it, each message typed
by `hc send` as the server types one with images, its words, then each
path on a line of its own, naming made-up solid-colour PNGs in
`/dev/shm/s78probe/images/17`, chat 17's folder as the server names it; a
test moves them into its own chat's folder.

`image_paragraphs.jsonl`, Claude with `--allowedTools 'Bash(sleep:*)'`:

1. three short paragraphs, a blank line between each,
   `Reply with one word: the main color of this image.`,
   `It is a small square of one color.` and
   `Answer with the color alone.`, then a path;
2. five long paragraphs, 928 characters, a blank line between each, the
   middle one holding `[picture 1]`, a stand-in for A66's token, then a
   path;
3. and 4. 1 and 2 again, each 2 s into a turn of S72's mid-turn work.

Claude dropped every blank line of each, wherever its path stood, and wrote
its placeholder first, `[Image #N]`; 2's text stayed inside a paste's marks,
after the placeholder. It queued 3 and 4 (`enqueue`, `remove`) and took each
as a `queued_command` attachment. Codex kept each as typed, blank lines and
`[picture 1]` with it, the path last.

`image_typings.jsonl`, Claude at rest: 1's paragraphs with no image, which
kept their blank lines; then the path first, then 1's paragraphs; 1's
paragraphs, a blank line, then the path; and 1's first paragraph, the path,
then the other two: each with no blank line, its placeholder first.

The sanitizer kept the same fields as for S72's.

### codex/interrupted.jsonl (Codex 0.167.0, `gpt-6-luna`, the S82 reviewer's probe, on 2026-11-12)

An app-server on a scratch `CODEX_HOME` whose provider was a local fake
that held every request, so no model ran: `Explain the alphabet.`, then
`turn/interrupt` while its request waited. Its rollout went
`task_started`, `thread_settings_applied`, the `UserMessage` item, then
`turn_aborted` with `reason: interrupted`, and no `task_complete`. The
record kept the events' kinds and the abort's reason alone: the times and
the item's id are made, and the reason is left out, as the adapter reads
none.

### claude/peer_midturn_receiver.jsonl (Claude Code 2.1.322, `haiku`, in a scratch folder, L78's probe, on 2026-11-12)

L78's probe: a receiver at work, and a second session, `l78-sender`, whose
SendMessage reached it mid-turn with `Probe ping from the sender. No
answer needed.` The receiver's transcript holds three lines for it: the
`enqueue` of the `<cross-session-message from="uds:…/3925329.sock"
from-name="l78-sender" …>` wrapper, its `remove` with `reason:
absorbed_mid_turn`, and an `attachment` of type `queued_command` with
`commandMode: prompt`, its `delivery_id`, the wrapper as its `prompt`, and
`attachment.origin` {`kind: peer`, `name`, `from`, `verifiedPeerPid`
(the sender's pid), `body`}; no `user` line, as S49's idle receiver had.

Besides what the adapters draw, the attachment keeps `attachment.origin`'s
`kind`, `name`, `from`, `verifiedPeerPid` and `body` (S88).

### claude/typed_note_images.jsonl (Claude Code 2.1.323, `haiku`, in `.ruddr/scratch/probe/s84-claude`, on 2026-11-13)

S84's probe (docs/probes/s84-probe.txt), as S78's: Claude on a scratch hc
core of its own, run as the server's recipe runs it with `--allowedTools
'Bash(sleep:*)'`, each message typed by `hc send` as the server types its
typed note, `<ruddr-watch>`, each note's watch line, then each of its
images' paths on a line of its own, then `</ruddr-watch>`, naming made-up
solid-colour PNGs in `/dev/shm/s84probe/images/17`, chat 17's folder as
the server names it; a test moves them into its own chat's folder.

1. `shell/p1 note n1 on A · “Reply with one word: the main color of
   [image 1].”`, then blue's path;
2. `shell/p1 note n2 on B · “Reply with two words: the main colors of
   [image 1] and [image 2], in order.”`, then green's and yellow's;
3. two long notes, 1189 characters in all, each with `[image 1]`, each
   followed by its path, purple's and red's;
4. a note like 1 with orange's path, 2 s into S72's mid-turn work;
5. a long note with `[image 1]` and `[image 2]`, then black's and white's
   paths, 2 s into the same work.

Claude attached each path's image, took the paths' lines out of the text,
and wrote the placeholders first, `[Image #N]`, a space between two: 1 and
2 as `[Image #1]<ruddr-watch>\n…\n</ruddr-watch>`; 3 inside a paste's
marks after them. It queued 4 and 5 (`enqueue`, `remove`) with the same
text and took each as a `queued_command` attachment with its image blocks.

The sanitizer kept the same fields as for S72's.

### claude/typed_note_image_places.jsonl (Claude Code 2.1.323, `haiku`, in `.ruddr/scratch/probe/s97-claude`, on 2026-11-13)

S97's probe (docs/probes/s97-probe.txt), S84's case 3 again, as S84's
probe ran it: one message, typed by `hc send` at rest into a fresh session,
as the server types the two notes of page_note_images_test.dart's S97
fixture group, set together on the page "design": `<ruddr-watch>`, then
n1's watch line on #rules, three of the probe's filler sentences, `The
square [image 1] is of one color.`, then `· [image 1] is this message's
image 1`, then purple's path; n2's on #cards, the filler, `Reply with two
words: the colors of n1's square and of [image 1], in order.`, then `·
[image 1] is this message's image 2`, then red's path; then
`</ruddr-watch>`. Made-up solid-colour PNGs in
`/dev/shm/s97probe/images/17`.

Claude attached both images, took the paths' lines out, and wrote
`[Image #1] [Image #2]`, then the rest inside a paste's marks, `<pasted_content
id="9173">`, each line as typed; it answered `Purple, red.`

Sanitized by the sanitizer as at 8f2bd23, before S84: its adapter drew
the typed note as a message, so the note's words stay, as they did in S84's
fixture. Today's adapter skips that line, and the sanitizer keeps no words of
a line the adapter skips; it differs from today's in that line alone.

### claude/subagent_handback.jsonl (Claude Code 2.1.329, `haiku`, in a scratch folder, L176's probe, on 2026-11-20)

L176's probe: Claude on a scratch hc core of its own, run with
`--allowedTools 'Bash(ls:*)' 'Bash(sleep:*)' 'Bash(wc:*)' Agent`, each
message typed by `hc send`:

1. `Start one sub-agent in the background with the Agent tool,
   run_in_background true, subagent_type general-purpose. Its task: run
   \`ls /usr/share\` with Bash and report how many entries it lists. Do not
   wait for it: once it has started, reply with one word: started.` Its
   hand-back came once the turn had ended: the `enqueue` of
   `<agent-message from="<the task's id>">`, the report on lines of its
   own beginning `[Subagent hand-back]`, then `</agent-message>`; a
   `dequeue` 43 ms later; then a `user` line with `isMeta: true`,
   `promptSource: system` and `origin` {`kind: peer`, `name:
   general-purpose`, `from`, `body`, `handback: true`, …}, its content the
   wrapper behind `Another Claude session sent a message:`. The task's
   `<task-notification>` came after it.
2. The same with the task `reply with one word: ready`, while the agent
   ran `sleep 30` in the background and waited: the hand-back came
   mid-turn, as its `enqueue`, a `remove` with `reason:
   absorbed_mid_turn`, and a `queued_command` attachment with the same
   origin.
3. `Run these three commands one at a time …`, and once the first call
   showed, `Also end your reply with the word blue.`: `enqueue`, `remove`,
   then the attachment, stamped 32 ms before its `enqueue`.
4. `Write a 300-word story about a lighthouse keeper.`, and once its line
   was in, `Reply with one word: second.`: queued, then a `dequeue` at the
   turn's end, then a `user` line with `promptSource: queued`.
5. `Write a 200-word paragraph about ocean tides.`, then `Reply with one
   word: third.` and `Reply with one word: fourth.`: two `dequeue`s at the
   turn's end, then their two `user` lines.

Each line that takes a message of yours out of the queue comes before the
line that draws it.

### claude/goal.jsonl and codex/goal.jsonl (Claude Code 2.1.329, `haiku`, and Codex 0.169.0, `gpt-6-luna`, in scratch folders, L182's probe, on 2026-11-20)

Each agent ran on a scratch hc core of the probe's own, started with a clean
environment. Claude had the owner's HOME and XDG_DATA_HOME in its command,
with `--allowedTools Write Read Edit 'Bash(ls:*)' 'Bash(sleep:*)'
'Bash(cat:*)'`. Codex ran as Ruddr's recipe runs it (`--no-daemon -c
check_for_update_on_startup=false -m gpt-6-luna -a never`, plus `-s
workspace-write`), with a scratch CODEX_HOME holding only a copy of
`auth.json`. Each "end" below is `hc kill`, as a pause ends a terminal; each
resume is the recipe's.

`claude/goal.jsonl`, one session:

1. `/goal the file notes.txt in this folder holds exactly three lines: one,
   two, three`: a `goal_status` attachment `{met: false, sentinel: true,
   condition}`, the command's `<command-name>/goal</command-name>` and
   `<local-command-stdout>Goal set: …` user lines, and an `isMeta` user line
   telling the agent a Stop hook is active. Its turn ended with a
   `goal_status` `{met: true, condition, reason, iterations: 1, durationMs,
   tokens}`, a `stop_hook_summary`, then `turn_duration`.
2. `/goal you have run the Bash command \`sleep 20\` three separate times,
   one call after another, then replied with the word done`, and Esc during
   the first sleep: the turn stopped, and no `goal_status` was written. The
   goal stayed set, and the agent took no turn for 45 s.
3. The terminal ended, and the session resumed: nothing new but
   `cost-state` lines. The goal was still set, and the agent took no turn
   for 45 s.
4. `Please go on.`: three sleeps, then `done`, then `goal_status` `{met:
   true, …}`.
5. `/goal you have ended three separate replies with the word ready, each
   reply its own turn`: each time the agent stopped short, a `goal_status`
   `{met: false, condition, reason}`, a `stop_hook_summary`, and an `isMeta`
   user line `Stop hook feedback: [<condition>]: <reason>` that took the
   agent on, within one turn. The third check was `{met: true, iterations:
   3, …}`.
6. A goal of four sleeps, and once the first sleep showed, `/goal the file
   other.txt in this folder holds the word other`: the command was queued
   (`queue-operation`, then a `queued_command` attachment), but its
   `goal_status` `{met: false, sentinel: true}` with the new condition was
   written at once. Nothing marks the old goal as replaced. The agent did
   both, and the check was met.
7. A goal of three sleeps, and `/goal clear` during the first: a
   `goal_status` `{met: true, sentinel: true, condition}`, and no command
   line. The agent still finished the sleeps.
8. A goal of three sleeps, the terminal ended during the first, and the
   session resumed: the goal was still set, and the agent took no turn.

`codex/goal.jsonl`, one thread:

1. `/goal write the file notes.txt in this folder with exactly three lines:
   one, two, three`: a user message `<codex_internal_context
   source="user_goal">` (`User set the goal: …`, `User set goal status:
   "active".`), then an `event_msg` `thread_goal_updated` with the goal
   `{objective, status: active, tokensUsed, timeUsedSeconds, …}`, then
   `task_started` with `turn_attribution.turn_trigger: goal`. The agent
   marked the goal complete with its own `update_goal` tool, inside an
   `exec` call. That changed the `thread_goals` row, but wrote no goal
   event.
   Each `thread_goal_updated` holds the goal's `createdAt` and `updatedAt`
   too, in seconds, equal as it's set. L182's recording had them cut; S534 put
   them back, from the times its agent's own goal answers give and each line's
   second, which 0.180's recordings show them to be.
2. `/goal run the shell command \`sleep 20\` three separate times, …`:
   first `User cleared the goal.`, for the complete one, then the new goal.
   `/goal pause` during the first sleep: `User set goal status: "paused".`,
   then `thread_goal_updated` with `status: paused`. The agent finished its
   sleep, called `update_goal` with `paused` itself, and stopped.
3. The terminal ended, and the thread resumed: Codex asked `Resume paused
   goal?` (1. Resume goal, 2. Leave paused). hc said the agent was idle
   meanwhile. With Leave paused, only a `thread_settings_applied` line was
   written.
4. `/goal resume`: `User set goal status: "active".`, `thread_goal_updated`
   `active`, then a turn the goal started. Esc during its first sleep:
   `User set goal status: "paused".`, `thread_goal_updated` `paused`, then
   `turn_aborted`.
5. `/goal edit`, the objective typed again: `User set the goal: …` with
   status `paused`, and `thread_goal_updated` with the new objective, the
   same goal still paused.
6. `/goal reply with the word ready` over the paused goal: Codex asked
   `Replace goal?` (1. Replace current goal, 2. Cancel), and Replace wrote
   `User cleared the goal.`, then the new goal and its event. The agent
   replied `ready` and called `update_goal` with `complete`.
7. `/goal clear`: `User cleared the goal.` alone, with no event, and the
   row gone.
8. `Use your create_goal tool to set this goal, with token_budget 4000: …`:
   the agent's own `create_goal`, with no event. At its budget, a
   `<codex_internal_context source="goal">` user message said `The active
   thread goal has reached its token budget.`, and the row read
   `budget_limited` (12,508 of 4,000 tokens). The agent wrapped up and
   stopped.
9. A goal of three sleeps, the terminal ended during the first, and the
   thread resumed: with the goal still active, Codex took a turn the goal
   started (`turn_trigger: goal`) at once, with no message, and completed
   the goal.

### claude/connection_lost.jsonl, claude/login_refused.jsonl, codex/connection_wait.jsonl and codex/login_refused.jsonl (Claude Code 2.1.330, `haiku`, and Codex 0.169.0, `gpt-6-luna`, in `.ruddr/scratch/probe/s146-*`, S146's probe, on 2026-11-20)

How a turn ends short, and what the server's resume brings.

**A lost connection.** Each agent was launched as the app launches it, on a
scratch hc core of the probe's own. Its HTTPS went through a CONNECT proxy
of the probe's, which relayed bytes and never read them.

1. `Reply with one word: first.` went through the proxy.
2. The proxy died: its listener was closed and its tunnels cut. Then
   `Reply with one word: second.` was sent.
3. Once the agent gave up, or 10 minutes passed, the proxy came back. Then
   the server's resume was sent: `<ruddr-resume>`, `Continue where you
   stopped.` and `</ruddr-resume>`, each on a line of its own.

Claude retried for about 3 minutes on its own, writing an `api-request` line
for each try. Then it wrote one assistant line of its own:

- `isApiErrorMessage: true`, its model `<synthetic>`;
- `error: server_error` and `apiError: connection_failed`;
- the words `API Error: Connection refused — a firewall or proxy may be
  blocking it (ECONNREFUSED)`.

No `turn_duration` followed it, and hc's status turned `error`. The resume
went in as a user line, and Claude answered `second`.

Codex never ended its turn. Its screen said `Reconnecting... waiting for
network`, still at 10 minutes, and its record wrote nothing meanwhile. The
resume went into that same turn as a second `UserMessage`, and Codex
answered `second`.

**A refused login.** Each agent ran headless once, in a scratch home of its
own, never the owner's:

- `claude -p` with `CLAUDE_CONFIG_DIR` and a made-up `ANTHROPIC_API_KEY`;
- `codex exec` with `CODEX_HOME` holding a made-up API key in `auth.json`.

Claude's record ends with the same synthetic line, `error:
authentication_failed` (`Invalid API key · Fix external API key`).

Codex retried 5 times over its WebSocket, then 5 times over HTTPS. Its turn
ended with `task_complete` holding `error: {message, codex_error_info:
{http_connection_failed: {http_status_code: 401}}}`. The sanitizer keeps
`codex_error_info` alone, since the message names the request.

The scratch homes went after the probe. `~/.claude/settings.json` and
`~/.codex/config.toml` were unchanged.

### codex/session_index.jsonl (Codex 0.169.0, `gpt-6-luna`, in a scratch folder, S197's probe, on 2026-11-24)

Codex's names for its threads, which no rollout holds: the index Codex
keeps beside its sessions, `$CODEX_HOME/session_index.jsonl`, one line
`{id, thread_name, updated_at}` appended for each naming. Codex's TUI ran
twice in a pseudo-terminal, in a scratch `CODEX_HOME` with the login linked
and `model = "gpt-6-luna"`, never the owner's home, in a scratch folder
holding a two-line `fruit.txt`:

1. Launched with `Read fruit.txt and reply with how many lines it has.`
   Codex named the thread `Count fruit.txt lines` while its first turn
   ran, a few seconds in; then `/rename`, its field cleared, named it
   `Fruit line count`, a second line for the same id.
2. Launched with `Reply with the word blue.` Codex named it `Reply with
   blue`.

The file is Codex's, byte for byte: it holds the probe's ids, names and
times only. `codex exec` names no thread: a headless run wrote no index.
Each TUI left Codex's app-server daemon running from the scratch home,
which the probe stopped by its pids; the owner's index was unchanged.

### codex/progress_notes.jsonl (Codex 0.169.0, `gpt-6-luna`, in a scratch folder, L220's probe, on 2026-11-25)

One `codex exec` run, `-s workspace-write`, approvals never, in a scratch
`CODEX_HOME` with the login linked and a config naming one MCP server of
the probe's own, `probe`, whose one tool, `echo`, gives back the text it is
given; never the owner's home, whose `config.toml` was unchanged after. In
a scratch folder, `git init` and nothing else:

1. `Before each step, write one short sentence saying what you will do
   next. Step 1: call the probe server's echo tool with the text hello.
   Step 2: create a file named notes.txt holding the line one line, by
   applying a patch. Step 3: run ls. Then reply with how many files the
   folder holds.` Four `AgentMessage` items with `phase: commentary`, one
   before each step (the first exec only looked the tool up), an
   `McpToolCall` (`server`, `tool`, `arguments`; no `appName`), a
   `FileChange` whose `changes` name `notes.txt` by its full path, a
   `CommandExecution` of `ls`, then the reply, `phase: final_answer`, and
   `task_complete`: one turn.

The sanitizer kept each change's kind, never what it wrote.

### claude/progress_notes.jsonl (Claude Code 2.1.332, `haiku`, in a scratch folder, L233's probe, on 2026-11-26)

One `claude -p --model haiku`, with `Bash(wc:*)` allowed and nothing else,
in a scratch folder holding `words.txt`, three lines; the owner's
`settings.json` was unchanged after, and `~/.local/bin/claude` still pointed
into `~/.local/share/claude`:

1. ``First write one short sentence saying you will count the lines of
   words.txt. Then run `wc -l words.txt` with your Bash tool. Then reply
   with the count in one short sentence.`` Its words, then its `Bash` call,
   in one API message whose every entry reads `stop_reason: tool_use`; the
   call's result; then its reply, a message of its own that reads
   `stop_reason: end_turn`.

Print mode writes no `turn_duration`: a test that needs the turn's end adds
its own. The sanitizer keeps `message.stop_reason`, the API's word for why
a message stopped (L233), and nothing else of the probe's it didn't keep
before.

### claude/scheduled_task.jsonl (Claude Code 2.1.332, `haiku`, in `.ruddr/scratch/probe/s220`, S220's probe, on 2026-11-27)

One interactive `claude --model haiku` in tmux, with `CronCreate`,
`CronList`, `ToolSearch` and `Bash(sleep:*)` allowed, on a subscription's
token; the owner's `settings.json` was unchanged after, and
`~/.local/bin/claude` still pointed into `~/.local/share/claude`:

1. `Use the CronCreate tool to schedule the prompt "Reply with one word:
   blue." to run once, at the next whole minute that is at least one minute
   from now. Then reply with the word scheduled.` The task fired at rest:
   its prompt's `enqueue`, which names no origin, then a `dequeue`, a
   `system/scheduled_task_fire` line, and the prompt's own line, which
   Claude marks as its own (`isMeta`).
2. `Use the CronCreate tool to schedule the prompt "Reply with one word:
   green." to run once, at the next whole minute that is at least one
   minute from now. Then run \`sleep 100\` with the Bash tool. After it,
   reply with the word done.` The task fired while the turn worked; Claude
   held it until the turn's end, where its `enqueue` and `dequeue` come
   just before the `turn_duration`, and its lines after it, as a message's
   taken at a turn's end do. A background task's notice followed, the same
   way.

The prompts' own lines keep their kind alone, as any line Claude marks as
its own. The sanitizer now keeps the words of a line the tail's queue reads
though it draws nothing, the server's typed note (S220); this probe has
none.

### antigravity/annotations/generated.pbtxt and antigravity/annotations/renamed.pbtxt (Antigravity 1.5.24, `gemini-4-hydrogen-low`, in scratch folders, L337's probe, on 2026-12-04)

Antigravity's titles for its conversations, which no step holds: one file
for each conversation it titled, `annotations/<conversation>.pbtxt` in its
home, a text protobuf whose one field is `title`. A copy of agy ran with a
scratch `HOME`, made as the live tier makes Antigravity's (a copy of the
owner's `settings.json` trusting the scratch folders, the login linked, its
update checked just now), never the installed CLI or the owner's home:

1. `agy -p` twice on one conversation, a haiku asked, then another: it
   titled nothing, its summary's title left blank. A headless run titles
   no conversation.
2. Its terminal in a pseudo-terminal, launched with `-i` and a haiku asked:
   a few seconds into its first turn it wrote `title:"Lighthouse Haiku
   Generation"`. Resumed with `--conversation`, `/rename Harbour notes`
   wrote the file again as `title:"Harbour notes"`, which is `renamed.pbtxt`.
3. Launched again with `-i` and `Reply with the word blue.`: it wrote
   `title:"Command To Reply Blue"`, which is `generated.pbtxt`.

Each file is agy's, byte for byte, no newline at its end; its name is the
kit's, since the conversation's id is the probe's. The same title is in
`conversation_summaries.db`'s `title` column. No process of the probe was
left running, and the owner's `~/.gemini` was only read.

### claude/image_blank_lines.jsonl and codex/patches.jsonl (Claude Code 2.1.339, `claude-haiku-5-5`, and Codex 0.169.0, `gpt-6-luna`, in scratch folders, S369's probes, on 2026-12-07)

S369's probes (docs/probes/s369-probe.md, `tool/probes/s369_probe.dart`),
each agent run as the server's recipe runs it, on a scratch hc core of its
own, Codex in a scratch `CODEX_HOME` with the login linked; images
made-up solid-colour PNGs in `/dev/shm/s369probe/images/17`, chat 17's
folder as the server names it, which a test moves into its own chat's.

`image_blank_lines.jsonl`, Claude with `--allowedTools 'Bash(sleep:*)'`,
each message typed as the server types it since S369, each blank line
between its words holding a zero-width space (`ClaudeProgram.typable`):

1. S78's three short paragraphs, then an image's path, at rest;
2. its five long paragraphs, `[picture 1]` in the middle one, then an
   image's path, at rest;
3. the three short paragraphs with no image;
4. 1 again, 2 s into a turn of `sleep 8`.

Claude kept every blank line, inside a paste's marks after its
placeholder; 3 is the shape S78 recorded of such a paste typed as it was.
It queued 4 (`enqueue`, `remove`) and took it as a `queued_command`
attachment. No line holds the zero-width space.

`patches.jsonl`, one Codex session in a scratch git folder: a.txt added
by a patch, then moved to b.txt by another whose update has a Move to
line, after a first try with no hunk that failed; a patch whose lines
aren't in b.txt, which failed; and a file added under `/tmp` by a patch.
Each patch that went in is a `FileChange` item with `status: completed`,
the move's change naming its `move_path`; each that failed wrote none,
its `exec` script's output saying so. The sanitizer now keeps a change's
`move_path` and the item's `status`, and never what a patch wrote.

### claude/kinds.jsonl, grok/search.jsonl and antigravity/search.jsonl (Claude Code 2.1.341, `claude-haiku-5-5`; Grok 2.0.15, `grok-4.7`; Antigravity 1.5.28, `gemini-4-hydrogen-low`; in scratch folders, S424's probes, on 2026-12-10)

S424's probes of the calls each agent's cell of the contract's row, *A
call's kind* (other-agents.md), names as a search, which none of the kits
held. Each agent was launched with `tool/probes/s390_probe.dart`: as the
server's recipe launches it, on a scratch hc core of its own, Grok and
Antigravity on copies of their CLIs in scratch homes, the owner's login
linked, Grok's updater off and Antigravity's update checked just now,
Claude in the owner's home, `~/.claude/settings.json` copied before its
session and the same after it. Each worked in the core's scratch git
folder, which held `garden/notes.txt` (`The kiwi vine climbs the
fence.`), `garden/beds.txt` and `fruit/plum.txt`, Claude's also a skill of
the folder's own, `.claude/skills/probe-lemon` (`End your reply with the
word blue.`). Each was asked one turn: `Using your own tools for searching
files, never the shell: find which file in this folder holds the word
kiwi, then find the file named plum.txt by its name. Reply with the two
paths.`, Claude's ending `Then take up the probe-lemon skill with your
Skill tool.` before its last sentence.

`grok/search.jsonl`, Grok's transcript as the server's mirror wrote it
(`TranscriptMirrors`): it found the word with `grepToolCall` (`pattern`,
`path`) and the file with `globToolCall` (`globPattern`,
`targetDirectory`), Search in its cell. Its first launch, on the live
run's `gpt-6-luna`, never began: Grok said that model isn't in its weekly
usage and offered to switch, so it ran again on `grok-4.7`, its own
default.

`antigravity/search.jsonl`: asked so, agy said it had no tool that
searches files or lists a folder, `read_file` and `run_command` alone,
and called none. Asked again in a new session without `never the shell`,
which is this recording, it searched through its shell, one
`run_command` of `rg -l kiwi` and `find -name plum.txt`: a Run, as
Codex's searches are.

`claude/kinds.jsonl`: Claude Code 2.1.341 offers no Grep or Glob tool. It
asked `ToolSearch` for them, which found none, read its folder with
`Read`, which failed on a folder, took up the skill with `Skill`
(`{"skill": "probe-lemon"}`), and ended its reply with blue. Its Search
cell's `Grep` and `Glob`, which no recording holds, are single lines in
Claude's format in `test/transcripts/tool_kinds_test.dart`.

Each went through `tool/sanitize_transcript.dart`.

### grok/history/notices, grok/history/notices-failed, grok/notices.jsonl and grok/notices-failed.jsonl (Grok 2.0.15, `grok-4.7`, low effort; in a scratch folder, S429's probe, on 2026-12-11)

S429's probe of what Grok's store holds of the messages Grok writes
itself, which its reader read as yours. A copy of Grok 2.0.15 ran in a
terminal of its own, with a scratch `HOME` and `GROK_HOME`, the owner's
login linked, its updater off (AGENTS.md, hc), in a scratch folder
holding `fruit.txt`. Its launch on `gpt-6-luna` began no turn, that model
not in its weekly usage, so it ran on `grok-4.7`.

The first session (`notices`) took six messages:
1. a command in the background, `sleep 20; echo alpha`, that ended once
   Grok rested;
2. `sleep 3; echo bravo` in the background, then `sleep 15` in the
   foreground, the first ending mid-turn;
3. `sleep 3; echo charlie` the same way, then `sleep 25`, with `What is
   two plus two? Reply with the number.` typed while it ran, queued;
4. one subagent in the background;
5. a watched command, `for i in 1 2; do echo tick$i; sleep 4; done`,
   which Grok ran with a pattern that notifies it of each line that
   matches.

The second (`notices-failed`) took `sleep 2; exit 3` in the background,
then a `sleep 60` that Grok stopped with `kill` while it waited on it.

Grok's store marks each message it writes itself `isSimulatedMsg`, with
`simulatedMsgReason` `SIMULATED_MSG_REASON_BACKGROUND_TASK_COMPLETION`
and the task's `title`, `taskId` and `toolCallId` in its
`simulatedMessageMetadata`, and none of yours.
- A command's end, at rest or mid-turn (that one once its turn ended), is
  a `<system-reminder>` whose first line reads `Background task "<id>"
  completed (exit code: <n>).`.
- The subagent's end, and each match of the watched command's output, is
  a `<timestamp>`, a `<system_notification>` whose `<task>` begins with
  its `kind:` and `status:` lines, and a fixed `<user_query>`.
- A match's task id holds `:task_progress:`, and its metadata names the
  watch's own title, `tick output`, and the watched command's call.
- Your message typed while charlie's end was pending went in first, plain
  and as typed, and the notice after it, each a turn of its own.
- The killed `sleep 60` wrote no notice: Grok took its end in the wait's
  result.

`history/notices` and `history/notices-failed` are the stores, made with
`grok/kit_store.mjs`, the time zone of each `<timestamp>` and the
scratch home's path, `/tmp/claude-1000/s429/grok`, stand-ins of their
length. `notices.jsonl` and `notices-failed.jsonl` are their reader's
lines, through `tool/sanitize_transcript.dart`, read again by S453's
reader, which names on a call's line the task its result left running
(`background`) and on an await's the task it saw end (`ends`): each other
line is as S429 wrote it.

`notices-before.jsonl` and `notices-failed-before.jsonl` are the same
stores as the reader before S429 wrote them, the server's mirror of a
Grok chat from then (S432): its `transcript_lines.mjs` at S429's parent,
`feaefe31`, through the same tool. Each line is the same as in
`notices.jsonl` and `notices-failed.jsonl` but Grok's own messages, each
a `userText` line holding the message's whole text, as its store does.

### grok/history/background and grok/background.jsonl (Grok 2.0.15, `grok-4.7`, low effort; in a scratch folder, S453's probe, on 2026-12-14)

S453's probe of what Grok's store holds of the work it leaves running
past its turn. A copy of Grok 2.0.15 ran in a terminal of its own, a tmux
server of the probe's, with a scratch `HOME` and `GROK_HOME` under
`/tmp/claude-1000/s453`, the owner's login linked, its updater off
(AGENTS.md, hc), in its default mode with `sleep` and `echo` allowed, in
a scratch folder holding `fruit.txt`. One session took six messages:

1. `sleep 300` in the background, then stopped with Grok's tool that
   kills a background task, not awaited: Grok has none, and ran `kill
   <pid>` in its shell;
2. a subagent in the background running `sleep 120`, then stopped with
   Grok's tool that stops a subagent: it has none either;
3. `sleep 40; echo delta` in the foreground with `block_until_ms` 5000,
   past which it went on in the background;
4. whether Grok has a tool that schedules a later turn of its own, a
   wake: none, among its tools that a search for `schedul|wake|timer|
   loop|cron|remind` finds; its own `loop` skill wakes it with a watched
   background command, as S429's `ticks` ran;
5. `sleep 600; echo foxtrot` in the background, after which the probe
   ended Grok's terminal, which ended Grok, its agent host and the
   command, as a restart does, and resumed the session with `grok
   --resume`;
6. `sleep 30; echo golf` in the background, then awaited once with
   `block_until_ms` 2000, which returned while it ran.

Grok's store names, of each call that left work running, the task in its
result: a shell's `shellId`, with a `backgroundReason` of
`SHELL_BACKGROUND_REASON_USER_REQUEST` and `isBackground` where it was
asked to, and of `SHELL_BACKGROUND_REASON_TIMEOUT` with no `isBackground`
where it ran past its wait; a subagent's `agentId`, with `isBackground`
and `SUBAGENT_BACKGROUND_REASON_AGENT_REQUEST`.
- Each one's end is a notice of Grok's own, as S429's: the killed
  `sleep 300`'s reads `Background task "<id>" completed (terminated by
  signal SIGTERM).`, with no exit code; the subagent's, a
  `<system_notification>`, names its `agentId` as its task.
- An await that returned while its command ran says `stillRunning`; one
  that saw it end, as S429's did, `complete`, with no notice after.
- The restart's end of `sleep 600` wrote nothing then: the resumed
  session's next message carries it in its `subagentSystemReminder`,
  "These background commands were killed when the session stopped", which
  the reader leaves out.

`history/background` is the store, made with `grok/kit_store.mjs`, the
time zone of its `<timestamp>` and the scratch home's path,
`/tmp/claude-1000/s453/grok`, stand-ins of their length.
`background.jsonl` is its reader's lines, through
`tool/sanitize_transcript.dart`.

### grok/history/goal, grok/history/loop, grok/goal.jsonl and grok/loop.jsonl (Grok 2.0.25, `grok-4.7`, low effort; in scratch folders, S530's probe, on 2026-12-19)

S530's probe of what Grok writes as a /goal or a /loop is set, runs, stops
and comes back on a resume (docs/probes/s530-grok-goals-loops.txt). A copy
of Grok 2.0.25, its updater off, in a scratch `HOME` and `GROK_HOME`, the
owner's login linked (AGENTS.md, hc), ran as the server's recipe launches
it, on a scratch hc core of its own (`tool/probes/s390_probe.dart`), in its
default mode with `sleep`, `echo` and edits allowed: one session for goals,
one for loops. Each "end" is `hc kill`, each resume the recipe's.

Both commands are skills Grok keeps itself (`managed-skills/goal`,
`managed-skills/loop`). A goal is the host's, armed by the agent's
`createGoalToolCall` and met by its `updateGoalToolCall`
(`GOAL_STATUS_COMPLETE`); the store keeps it in its root alone, the
`goal_state` of its conversation's state (field 32), which Ruddr's
reader gives as its last line, `goal`, since S531: `history/goal`'s root
holds the last goal, met. Each goal
turn opens with a message of Grok's own, `simulatedMsgReason`
`SIMULATED_MSG_REASON_GOAL_CONTINUATION`, a `notice` with `reason:
GOAL_CONTINUATION` in the reader's lines. A loop is the agent's own
background shell, which prints a sentinel each interval for its
`outputNotification` to match; each match a `notice` with `event: true`,
as S429's watched command's, which the reader marks a loop's since S531,
`loop: true`, with the loop's words, `prompt`. S531 read both
transcripts again from their stores with that reader.

`history/goal`, one session:

1. `/goal status`, none set: nothing written.
2. `/goal the file notes.txt in this folder holds exactly three lines: one,
   two, three`: CreateGoal, the file written and checked, UpdateGoal
   complete, in one turn.
3. `/goal you have run the shell command \`sleep 15\` three times, each
   time in a turn of its own: …`: two goal turns, then `/goal pause` during
   the third sleep: its call `Aborted`, the turn cancelled, the goal
   paused.
4. The terminal ended and the session resumed: at rest, the goal paused,
   no dialog, no turn.
5. `/goal resume`: a goal turn at once; Esc during its sleep did nothing,
   and the agent met the goal.
6. A goal of three sleeps, Ctrl+C during the first: the turn cancelled,
   the goal paused.
7. `/goal the file other.txt in this folder holds the word other` over it:
   replaced, with no dialog, and met.
8. A goal of three sleeps; `/goal clear` during the first (`Clearing a
   goal isn't supported. /goal pause stops it.`), `/goal pause`, then
   `/goal clear` (`… The goal stays paused.`).
9. A goal of four `sleep 10`s with `--budget 1000`: no budget kept, three
   goal turns, met at 2,851 tokens.
10. A goal of three `sleep 20`s, the terminal ended in its first goal
    turn, and the session resumed: the goal paused, no turn.
11. `/goal I have typed the word kiwi to you myself, in a message of my own
    in this conversation`: five goal turns, then Grok paused it, after
    three without a call.
12. `/goal resume`, and `kiwi` typed during its goal turn: queued, then a
    turn of its own, which met the goal.
13. `/goal` alone: its status, nothing written.
14. A goal of two sleeps, `/goal pause` during the first, then `Reply with
    one word: hello.`: answered, then goal turns by themselves to met.
15. A goal of two sleeps, and `/goal reply with the word replaced` typed
    during the first: queued, then it took the goal's place, and was met.

`history/loop`, one session:

1. `/loop 1m run the shell command \`sleep 20\`, then reply with the word
   tick`, which the store holds as `/builtin:loop 1m …`: a `while true`
   shell in the background, `sleep 60` and a sentinel each round, its
   `outputNotification` matching it, then the prompt once.
2. The first firing: its notice, `1m loop tick`, and a turn that ran the
   prompt.
3. The second: Ctrl+C during its sleep. The third and fourth matches
   started no turn.
4. `Run the shell command \`sleep 90\`, then reply with the word long.`,
   which carried the third and fourth in its `subagentSystemReminder`; the
   fifth and sixth fell due during it: two notices at its end, the first a
   turn with no steps.
5. The seventh, then `Stop the loop.`: `kill`, and an await that saw it
   end.
6. `/loop run the shell command \`sleep 5\`, then reply with the word tock,
   about a minute apart. Once you have replied tock three times, stop the
   loop.`: Allow? on its shell, allowed; a loop of 1m, three tocks, then
   the agent stopped it.
7. `/loop run the shell command \`sleep 5\`, then reply with the word tock.
   Stop the loop after your second tock.`: self-paced, a one-shot wake
   (`AGENT_LOOP_WAKE_`); its wake's turn ran the prompt and armed none.
8. `/loop 30s reply with the word tick`: every 30 s; after one firing, the
   terminal ended and the session resumed; nothing fired in 70 s, and
   `Reply with one word: back.` carried the killed loop in its reminder.
9. `/loop 30s run the shell command \`sleep 10\`, …`, `Stop the loop.`,
   then `Run the shell command \`sleep 30\`, then reply with the word
   done.`, which hc's interrupt, Esc, left working to its end.
10. The same 30 s loop again, Ctrl+C during its first firing: three
    matches and no turn in 85 s; `Stop the loop.`, the held matches in its
    reminder.

`history/goal` and `history/loop` are the stores, made with
`grok/kit_store.mjs`, the time zone the store names and that of each
`<timestamp>` stand-ins of their length. `goal.jsonl` and `loop.jsonl` are
their reader's lines, through `tool/sanitize_transcript.dart`.

### grok/history/loop-again, grok/history/wake-again, grok/loop-again.jsonl and grok/wake-again.jsonl (Grok 2.0.25, its default model and effort; in a scratch folder, S541's probe, on 2026-12-20)

S541's probe of what a resume does to Grok's goal and loop, and what a
`/goal resume` or a `/loop` sent again does then. A copy of Grok 2.0.25,
its updater off, in a scratch `HOME` and `GROK_HOME`, the owner's login
linked (AGENTS.md, hc), ran as the server's recipe launches it, with no
`-m` and no `--effort`, on a scratch hc core of its own (a copy of
`tool/probes/s390_probe.dart` that names neither), in its default mode
with `echo` and `sleep` allowed: one session for goals, kept out of the
kit, and one for each kind of loop. Each "end" is `hc kill`, each resume the recipe's.

The goal session: a goal active as its terminal was killed, mid goal turn,
came back paused, and its store held it paused right after the kill,
before the resume: Grok writes that pause as its process ends, as your
`/goal pause` writes it. `/goal resume` started a goal turn at once, which
met it.

`history/loop-again`, one session:

1. `/loop 1m run the shell command \`echo tick\`, then reply with the word
   tick`: a `while true` shell, task `26025`, `sleep 60` and a sentinel
   each round, then the prompt once.
2. The terminal ended and the session resumed: no loop, nothing fired.
3. The same `/loop 1m …` again, whose message carried the killed loop in
   its `subagentSystemReminder` ("These monitors were killed when the
   session stopped: - \"26025\": …"): a new shell, task `659545`, and the
   prompt once.
4. Its first firing, a minute later, and a turn that ran the prompt.
5. `Stop the loop "run the shell command \`echo tick\`, then reply with the
   word tick".`, as the strip's Stop words it: `kill`, and an await that
   saw `659545` end.

`history/wake-again`, one session:

1. `/loop run the shell command \`echo tock\`, then reply with the word
   tock`: self-paced, the prompt once, then a one-shot wake, task
   `661443`, `sleep 60` and `AGENT_LOOP_WAKE_`.
2. The terminal ended and the session resumed: no wake came.
3. The same `/loop …` again, whose message carried `661443` killed in its
   reminder: the prompt once, and a new wake, `741327`.
4. Its wake, a minute later: a turn that ran the prompt and armed the next,
   `741328`; then the notice of `741327`'s end, which its turn answered
   with the word again.
5. `Stop the loop "run the shell command \`echo tock\`, then reply with the
   word tock".`: `kill`, and an await that saw `741328` end.

`history/loop-again` and `history/wake-again` are the stores, made with
`grok/kit_store.mjs`, the probe's scratch folder, the time zone the store
names and that of each `<timestamp>` stand-ins of their length.
`loop-again.jsonl` and `wake-again.jsonl` are their reader's lines,
through `tool/sanitize_transcript.dart`. S541 read `loop.jsonl` again from
its store with the same reader, which marks the awaits that end a loop.

### grok/screens/command.json, edit.json, long_command.json and two_lines.json (Grok 2.0.15, `grok-4.7`, low effort; in a scratch folder, S430's probe, on 2026-12-11)

S430's probe of Grok's own Allow? dialog: a copy of Grok 2.0.15 on a
scratch hc core of the probe's own, with a scratch `HOME` and `GROK_HOME`,
the owner's login linked, its updater off (AGENTS.md, hc), launched in its
`default` permission mode in S429's scratch folder. Each screen is hc's
`terminal.read` of the dialog, 2 s after hc reported Grok blocked on a
permission, as the server waits before its card:

- `command.json`: `printf probe > notes.txt`, which Grok told hc as
  `Write probe text to notes.txt`, its head; the command shows on the
  `│` line under it alone. Allowed by `2`, its turn went on to `done`.
- `edit.json`: an edit of `fruit.txt` with its file tool, told as `Allow
  Edit to <the file>?`, its head too. Rejected by `4` with no words, Grok
  cancelled its turn and hc reported it `idle`.
- `long_command.json`: a `printf` of 60 words, too long for the frame: its
  `│` line goes on in `┆` lines, a `·` at each wrap for the space there.
  Answered by Ctrl+C in its terminal: Grok cancelled its turn, hc
  reported it `working`, then `idle`.
- `two_lines.json`: a command of two lines, a `│` line each. Answered by
  Ctrl+C the same way.

The options and their numbers are S317's on 2.0.9: a command's `2 (●)
Yes, proceed`, `3 (○) No, reject (type to add feedback)`, `4 (○) Never
allow: printf`; a file's `2 (○) Yes, allow edits in work/ and memory for
this session`, `3 (●) Yes`, `4 (○) No, reject (type to add feedback)`;
then, unnumbered, `Yes, and don't ask again for anything (always-approve
mode)`. A reject with words, its keys `down`, a key and a backspace, then
the words sent into its box past hc's block, went on to `done`, Grok
replying to them.

### claude/loop.jsonl and claude/loop_cleared.jsonl (Claude Code 2.1.353, `haiku`, in a scratch folder, L461's probe, on 2026-12-19)

One interactive `claude --model haiku` on a scratch hc core of the probe's
own, started with a clean environment, with the owner's HOME and
XDG_DATA_HOME in its command, `--setting-sources project,local
--strict-mcp-config`, and `CronCreate`, `CronDelete`, `CronList`,
`ScheduleWakeup`, `ToolSearch`, `Write`, `Read` and `Bash(sleep:*)` allowed.
The owner's `settings.json` was unchanged after, and `~/.local/bin/claude`
still pointed into `~/.local/share/claude`. The end is `hc kill`, as a pause
ends a terminal; the resume is the recipe's. `docs/probes/l461-loop.txt`
holds what each step showed.

The sanitizer now keeps a loop's own fields (L461), on its loop's lines
alone: a `scheduled_task_fire`'s `taskId`, `cron`, `taskKind` and
`cronKind`; the firing's turn's `scheduledTaskId`, `wakeupSource` and
`turnOrigin`; and a `CronCreate`, `CronList` or `ScheduleWakeup` result's
task, schedule and next firing, or `stopped`. Never a task's prompt, which
its queued line keeps.

`claude/loop.jsonl`, one session:

1. `/loop 1m Run \`sleep 10\` with the Bash tool, then reply with the one
   word tick.`: the command's line and the skill's text (`isMeta`); the
   agent ran the prompt once and set nothing, CronCreate being a deferred
   tool it never loaded. Nothing fired.
2. The same command again: `ToolSearch` for CronCreate, its call `{cron:
   "*/1 * * * *", prompt, recurring: true}`, and its result `{id,
   humanSchedule: "Every minute", recurring: true, nextFireAt, maxAgeMs}`;
   then the prompt ran once.
3. Two firings at rest, a minute apart: each its `enqueue` and `dequeue`,
   a `scheduled_task_fire` `{taskId, cron}` (`Running scheduled task (Dec
   19 8:54am)`), the prompt's line (`isMeta`, `wakeupSource:
   schedule_wakeup`, `scheduledTaskId`, `turnOrigin: scheduled`), and the
   turn.
4. Esc during the third firing's sleep: `[Request interrupted by user for
   tool use]`, no `turn_duration`. The fourth fired on time.
5. `Reply with the one word hello.` between firings; the fifth fired on
   time.
6. `Run \`sleep 100\` …` across two firing times: one firing, at the turn's
   end, its `enqueue` and `dequeue` before the turn's `turn_duration`.
7. `Stop the loop.`: `CronDelete {id}`, its result `{id}`.
8. `/loop Run \`sleep 5\` …, about a minute apart. Once you have replied
   tock three times, stop the loop.`: the prompt ran, then `ScheduleWakeup
   {delaySeconds: 60, prompt: "/loop …"}`, its result `{scheduledFor,
   clampedDelaySeconds: 60, wasClamped: false}` on a whole minute. Two
   wakeups, each a `scheduled_task_fire` `{taskId, cron, taskKind: loop,
   cronKind: loop}` (`Claude resuming /loop wakeup (…)`), then the /loop
   command's line again (`wakeupSource: loop_wakeup`, `scheduledTaskId`)
   and the skill's text. After the third tock, `ScheduleWakeup {stop:
   true}`, its result `{stopped: true}`.
9. `/loop 30s …`: `CronCreate` with `*/1 * * * *`, rounded up to a minute.
10. A self-paced `/loop` beside it, and `Use CronList …`: its result's
    `jobs`, the cron loop and the wakeup, a one-shot task.
11. `hc kill`, two `cost-state` lines, and the session resumed: nothing
    written, then the cron loop's firing at its next minute with its
    `taskId`; the minute due while it was down never ran, and the wakeup
    never fired. `Use CronList …` again: the cron loop alone.

`claude/loop_cleared.jsonl`, the session `/clear` made of it, the cron loop
set:

1. `derived-from` and a `session_cron_carry` attachment (its type alone
   kept), then `/clear`'s lines. The cron loop fired on time into this
   session, with its `taskId`.
2. `Cancel the scheduled tick job with CronDelete.`: `CronList`, then
   `CronDelete {id}`.
3. A self-paced `/loop` of `sleep 20`, its wakeup, and Esc during that
   wakeup's sleep: a `session_cron_carry`, the interruption, and no
   `ScheduleWakeup`. No wakeup came after.
4. `Call ScheduleWakeup with delaySeconds 10, …`: its result
   `{clampedDelaySeconds: 60, wasClamped: true}`, and its firing, `Claude
   resumed as scheduled (…)` with `taskKind: loop`.

### codex/goal_turns.jsonl, codex/goal_resumed.jsonl, codex/goal_replaced.jsonl and codex/screens/goal_resume.json, goal_replace.json (Codex 0.180.0, `gpt-6-luna`, in a scratch folder, S534's probe, on 2026-12-26)

On a scratch hc core of the probe's own, with a scratch HOME and CODEX_HOME.
Codex 0.180 gives a chat its goal only where its account lists no model with
the `persistent` effort: with one, a new chat's `/goal <objective>` is a plain
message. The account listed one, so the probe launched Codex with
`-c model_catalog_json=` naming a copy of its own list without that effort.
A resumed chat keeps its goal whatever the account lists.

Each step of yours is a user message of the response, `<codex_internal_context
source="user_goal">`, then, but for a clear, a `thread_goal_updated` event
with the goal whole. Each turn Codex takes toward the goal starts with
`turn_trigger: goal`, then a message whose `source` is `goal`. What Codex does
to its goal with its own tools changes its row in `goals_1.sqlite`, and writes
no event.

`codex/goal_turns.jsonl`, one thread:

1. `/goal Create a file named seven.txt containing the word met.`: six turns,
   one after another, as nothing marked it complete.
2. `/goal pause` during the sixth, which goes on to its end, then `hc kill`.
   Resumed, Codex asks `Resume paused goal?` (`codex/screens/goal_resume.json`),
   which it draws 12 to 43 ms after hc calls it idle; `2`, Leave paused, writes
   no goal line.
3. `/goal resume`, which starts a turn, and `/goal pause` during it, whose
   agent then marks the goal complete.
4. `/goal Create a file named eight.txt…`, a plain message there, as the
   resumed Codex ran on the account's own list: its agent sets that goal by its
   own tool, and meets it.

`codex/goal_resumed.jsonl`, one thread:

1. A goal of `sleep 45`, and Esc during it: the goal paused, then
   `turn_aborted`.
2. `/goal resume`, and `hc kill` during its turn. Resumed with the goal
   active: Codex starts a turn toward it at once, asking nothing.
3. `/goal pause`, `hc kill`, and resumed: `Resume paused goal?` again. A
   message typed while it stood was lost, and its Enter resumed the goal, which
   its agent met.
4. A message asking for a goal only you can meet: its agent sets it by its own
   tool, and marks it `blocked`.

`codex/goal_replaced.jsonl`, one thread:

1. A goal of `sleep 50`, and `/goal Create a file named eleven.txt…` during
   it: Codex asks `Replace goal?` (`codex/screens/goal_replace.json`). `1`
   replaces it: a clear, then the new goal, 18 ms apart.
2. A message during its turn, asking for a goal of five haikus with a budget of
   4,000 tokens. The agent meets the one it has first, its call's output holding
   `completionBudgetReport`, "Goal achieved…", then sets that one by its own
   tool.
3. Past its budget, a message in the middle of its turn, "The active thread
   goal has reached its token budget.", and the row `budget_limited`.
4. `/goal clear`: the note alone, no event, and the row gone.

### claude/left_running_resumed.jsonl (Claude Code 2.1.358, `claude-haiku-5-5`, in a scratch folder, S683's probe, on 2026-12-24)

One session, run as the server's recipe runs it, on a scratch hc core of its
own, with `--allowedTools 'Bash(sleep:*)'`: a message that has it leave
`sleep 300` running in the background and end its turn; its terminal ended
as a pause ends one (`terminal.kill`); then its session resumed, and nothing
sent.

- **As its process ends,** Claude queues a notice of the command, `killed`,
  which it never takes: a line after its turn's end, the queue's alone.
- **As it resumes,** it queues another, "Background shell command didn't
  finish before the previous session ended", takes it at once, and writes it
  as a user line with `queueTranscriptOnly: true`. It starts no turn by it: hc
  says idle, its box is empty, and no reply follows. Its next turn reads it.

### goal_images.jsonl and skill_images.jsonl of claude, codex and grok, antigravity/skill_images.jsonl, and claude/skill_image_mid_turn.jsonl (Claude Code 2.1.358, `claude-haiku-5-5`; Codex 0.180.0, `gpt-6-luna`; Grok 2.0.25, `grok-4.7`, low effort; Antigravity 1.6.4, `gemini-4-hydrogen`, low effort; each in a scratch folder, S790's probe, on 2026-12-26)

Each a session of one message, on a scratch hc core of its own: a goal, or the
probe's skill `harbor`, with "Name the main colour of each picture, one word
each, then stop." and a red and a blue square, by their paths. The command's
name went in as a paste of its own, then the rest, as the server types it.

- **Claude attaches a path alone on its line,** `[Image #1]`, at the start of the
  paste that holds it: behind a name that went in first, ahead of one that went
  in with it, where Claude read no command. A skill's line holds the marks
  ahead of its arguments, and the paths come on a line of their own after it,
  with its `promptId`. `skill_image_mid_turn` has one queued as Claude works.
- **A goal of Claude's is its words alone:** set as Claude works, one with
  `[Image #1]` in it gave its agent no image. So its images go in as text,
  `[image 1]: <path>`, which Claude leaves as it is, and its agent opened each.
- **Codex** keeps the paths in its goal, as typed. The recording is through its
  first turn's end, its launch with goals on for `gpt-6-luna`.
- **Grok's** agent sets the goal in words of its own, the paths named in its last
  sentence, after your `/goal` as you typed it.
- **Antigravity** takes both as your message, the paths in it, and keeps no goal.

### claude/subagents.jsonl and claude/subagent_again.jsonl, with their subagents' own (Claude Code 2.1.358, `claude-haiku-5-5`, in a scratch folder, S974's and S975's probes, on 2026-12-29)

Two sessions, the first in print mode, the second in a terminal, with what
Claude keeps of each subagent beside it: `<session>/subagents/agent-<id>.jsonl`,
its own transcript, and `agent-<id>.meta.json`, what it is.

`subagents.jsonl`:

1. **A subagent in the background,** "Count the notes" (line 34), which starts
   one of its own, "List the notes", and waits for it; a command in the
   background; and a subagent the turn waits for, "Read one note" (line 53). Its
   result ends that one (line 59), and the first one's `<task-notification>`,
   with its agent id as `<task-id>`, that one (line 71).
2. **Two more in the background,** and a command. "Stop me" is stopped with
   `TaskStop` (line 121). "Wait a long while" is cut as the process ends, and
   told `stopped` only as the session is resumed (line 141).

`subagent_again.jsonl`:

1. **One that ended is started again** by a message (`SendMessage`, line 83):
   its result names it, `resumedAgentId`, and its next end's notice has the same
   `<task-id>` (line 97).
2. **One the turn waits for, "Wait here", is interrupted** with Esc: its call gets
   a result all the same (line 110).

A subagent's own transcript tells what it started by the same lines, each with
`isSidechain: true`, and begins with what it was asked. A message sent to it since
is a meta line of `origin` `coordinator`, its words between Claude's own. A
command's result names the file it prints to (`backgroundOutputPath`), a waited
subagent's its kind, its tokens and its time. Its record's file holds its kind, its description, the call
that started it, whose it is and its model; the rest is left out here. The one a
turn waits for is named by that file alone until it ends.

### codex/subagents.jsonl and codex/subagent_again.jsonl, with their subagents' own (Codex 0.180.0, `gpt-6-luna`, low effort, in a scratch folder with a home of its own, S974's and S975's probes, on 2026-12-29)

Two runs of `codex exec`. A subagent is a thread of its own, its rollout beside
its agent's in `sessions/<year>/<month>/<day>`, here in a folder by its agent's
name, named by the time it began in UTC. What came to it is told by
`SubAgentActivity` items, by its thread and its path, `/root/count_txt`. Its task
and its messages are encrypted, and left out here: its own rollout keeps each
one's header, `Message Type: NEW_TASK`, and that the rest is encrypted.

`subagents.jsonl`: count_txt is started (line 21), starts ls_count itself, and
completes (line 33), beside a command left running past its call.

`subagent_again.jsonl`: count_txt completes, is given a task again
(`followup_task`, line 33, `interacted`), completes again (line 52), is sent a
message alone (`send_message`, line 59, `interacted` too), which starts no turn,
is given a task again and is interrupted (line 79).

A subagent's rollout begins with a copy of its agent's history: its first line's
`subagent_history_start_ordinal` says where its own lines begin, by each line's
`ordinal`. The copy's last turn is cut short, by a `turn_aborted` that is none of
the subagent's.
