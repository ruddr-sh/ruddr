# ruddr_server

The app's server (SPEC §5.3): Serverpod 4.1.1 with SQLite (D7). Its generated
client is `../ruddr_client`.

## Run

By hand, from this folder:

```sh
dart bin/main.dart --apply-migrations
```

The development run mode serves the API on 127.0.0.1 only (SPEC §14), at
the first free port from 8740 to 8742 (see *What it finds by itself*):
`lib/src/loopback.dart` turns Serverpod's bind on every interface into the
loopback. Windows reaches it as `http://localhost:8740`. `GET /readyz` answers
200 once the server and its database are up. Its data folder is this one:
the database is `ruddr_dev.db`, next to `config/`. The server finds hc's
core as the `hc` CLI does (`HC_SOCKET`, else
`$XDG_RUNTIME_DIR/herdr-core/<HC_SESSION>.sock`), and never starts one
(§9.1).

Every call takes a token (S446; SPEC §15): a paired app's, its scope
`owner`, through Serverpod's `requiredScopes` on the classes that are yours
alone and `OwnerVoice.check` on your calls in the others, or an agent's own
`RUDDR_TOKEN`, which its `ruddr` sends as each call's bearer, its scope
`agent`. `ruddr.identify`, `pairing.watch` and a claim with a code take
none; from this machine alone, neither do the open claim, `pairing.reset`
and `ruddr.savings`: a loopback socket with none of `X-Forwarded-For`,
`X-Forwarded-Host` or `Forwarded` (`fromThisMachine`), as `tailscale serve`
adds the first two to each call it forwards.

`--mode production` runs it as the service does, with
`config/production.yaml`: the same address, and `ruddr.db` in the
system's data folder, whatever folder it starts from.

## What it finds by itself

At each start, before anything else, the server finds what it needs of
this machine, once (S137, `lib/src/machine/this_machine.dart`), and every
other part asks that:

- **Its data folder:** an installed server's is `$XDG_DATA_HOME/ruddr`, by
  default `~/.local/share/ruddr`, on Linux, and
  `~/Library/Application Support/Ruddr` on macOS
  (`../ruddr_client/lib/local_server.dart`). A development run's is the
  folder it runs from.
- **The port:** the first free one from 8740 to 8742, the one it served
  on last first, so a restart keeps the address each agent was given. It
  writes the one it serves on in its data folder's `port`, where the
  agents' CLI and the desktop app find it when no `RUDDR_SERVER` names one. An app that can't
  read the folder, as Windows' can't read WSL's, asks the three ports, and
  takes the one whose `ruddr.identify` answers `ruddr`.
- **Your login shell:** your own, as the system has it (`getent passwd` on
  Linux, `dscl` on macOS), else `SHELL`. Every agent and every land
  launches through it (S267), as an interactive login shell, in its own
  form for bash, zsh and fish; any other goes through `/bin/bash`. Each
  agent's launch is given the server's address in `RUDDR_SERVER`, and the
  full paths of the agents' CLI and of hc in `RUDDR_CLI` and `RUDDR_HC`,
  which the hooks call. Where your profile leaves `ruddr` or `hc` off PATH,
  an alias or a function of its own aside, the launch adds its folder at
  PATH's end, never at its front. Its terminal keeps what it was given, as
  `ruddr.paths`; a server that starts with other paths, as on another port
  once its last is taken, relaunches each agent given the old at its next
  idle moment (SPEC §8.6). A land is given none of them, the server's own
  environment's included, so its checks never see the server running.
- **The agents' CLI:** `~/.local/bin/ruddr`, where the install puts it.
- **Each tool:** hc, claude, codex, git, gh, orca, Chromium (or Chrome) and
  dart, each by its full path: on your login shell's PATH, as an
  interactive login shell has it, the way agents launch; then in the usual
  places, `~/.local/bin`, Homebrew's (`/opt/homebrew/bin`,
  `/usr/local/bin`) on macOS, Linuxbrew's and snap's on Linux, and the
  system's own; then on the server's own PATH; then, on macOS, as an app in
  Applications.
- **Each language's server** (S149), for Files' and reviews' definitions,
  hovers and colours, found as a tool is, `~/go/bin` and `~/.cargo/bin`
  looked in too: Dart's, by the dart found; `yaml-language-server`,
  `vscode-json-language-server`, `typescript-language-server` (TypeScript
  and JavaScript), `pyright-langserver`, `gopls`, `rust-analyzer`, `clangd`
  (C, C++ and Objective-C), `sourcekit-lsp` and `bash-language-server`.
  One that isn't installed is left out quietly. Each starts with the PATH
  it was looked for on, so one that's a Node script finds `node` as your
  login shell does.

What it can't find, it names once in its log (`machine: …`) and in what the
app reads of the machine (`Machine.missing`), each with what that turns off.
A missing tool turns off only what needs it.

None of it needs setting. Where it finds something wrong, `settings.yaml` in
the data folder holds overrides alone, `~/` read as your home:

```yaml
port: 8741
proxyPort: 8744
shell: /usr/bin/zsh
cli: ~/bin/ruddr
tools:
  gh: ~/bin/gh
  chromium: /opt/google/chrome/chrome
languages:
  lua:                        # another language, by its id
    extensions: [.lua]
    command: lua-language-server
  python:                     # a usual one's server replaced
    command: [~/.venv/bin/pylsp]
```

A language's `command` is a list, or one line split at its spaces; a
program named alone is found as a tool is. A language of an id of its own
comes before the usual ones, so it can take one of their extensions.

A variable still wins over it: `SERVERPOD_API_SERVER_PORT` for the port,
`RUDDR_PROXY_PORT` for the proxy's, `RUDDR_SHELL` for the shell, `RUDDR_CLI` for the CLI, and `RUDDR_<TOOL>`
for a tool, such as `RUDDR_GH` or `RUDDR_DART`, which the service's unit
sets, and Chromium's `CHROME_PATH` too.

**A localhost link on the phone** (S375; SPEC §14) goes through the
server's proxy, which an installed server runs on 127.0.0.1:8743 and a
development run only where `proxyPort` or `RUDDR_PROXY_PORT` names a port.
The phone's web view sends its requests for localhost there, so a dev
server here answers it with the page's own address. Tailscale forwards it
on the tailnet once you run, on Windows, `tailscale serve --bg --tcp=8743
tcp://127.0.0.1:8743`. Only a paired app's token gets through, and only to
this machine's localhost, never 8741 or 8742.

## Run as a service

`ruddr-server.service` is a systemd user unit (SPEC §16): the server built
for production (`--mode production`, `config/production.yaml`), on
127.0.0.1 at the first free port from 8740, its migrations applied at each
start, restarted when it fails, and kept running with no session of yours
open, as the install turns lingering on (`loginctl enable-linger`). It gets
the environment systemd gives it, never a shell's (§9.1), and reconnects to
hc's core with backoff, so the two start in any order.

Ruddr installs from its bundle (S138), which needs no Dart or checkout where
it goes:

```sh
tool/build_bundle.sh <folder>          # or <file>.tar.gz
<folder>/install.sh                    # or install.sh <folder> | <file>.tar.gz
~/.local/share/ruddr/uninstall.sh      # stop and remove it; your data stays
~/.local/share/ruddr/restore.sh <backup>.tar.gz   # put a backup in place
```

A bundle holds the server compiled (`bundle/`), the agents' CLI (`ruddr`),
`config/` (`production.yaml`, `models.yaml`, and `changes.json`, its build
and changes baked from the checkout's git), `migrations/`, `hooks/`, the
roles Ruddr ships (`roles/`), `team.yaml`, and `install.sh`,
`uninstall.sh` and `restore.sh`. An archive holds the same in a folder named
`ruddr`.
`build_bundle.sh` builds it beside where it goes and moves it there whole.

The server in it carries iroh's library beside it, which Anywhere's endpoint
loads (S479). Build that first with `tool/build_iroh.sh`, once for each
iroh_quic version the lock pins. It needs cargo, and builds from the pinned
source into `~/.cache/ruddr/iroh/` (`~/Library/Caches/ruddr/iroh/` on a Mac).
A bundle takes the library from there alone, never iroh_quic's download.

Before it changes anything, `install.sh` makes sure of what the machine
needs (S139), asking you first:

- **WSL without systemd,** which the service runs on: it offers to write
  `[boot] systemd=true` in `/etc/wsl.conf`, which takes sudo, and stops
  either way, with nothing else changed. WSL then needs a restart
  (`wsl.exe --shutdown` in Windows), which ends every program in it, so it
  never restarts WSL itself.
- **The tools,** as the server finds them at each start: the bundle's
  server run as its check (`bundle/bin/main --check`) names each one
  missing with what that turns off. Each is offered with its own installer,
  one at a time: hc's, Claude's and Codex's own scripts, and git, gh and
  Chromium from the system's packages, which takes sudo and says so. The
  install goes on without any you decline.
- **hc's core:** when nothing answers on its socket, `hc server start` runs
  in a login shell of yours with a clean environment, so an install run
  from an agent's session passes none of its variables to the core.

It ends with what's still missing, each with what it turns off and its
installer. With no terminal to ask in, nothing is offered: each is named
with its installer instead.

From a checkout, the developer's way does both:

```sh
tool/install_service.sh   # build a bundle into build/bundle and install it
tool/remove_service.sh    # the installed uninstall.sh
```

Only you run these, or the coordinator with your OK; agents never do. Run an
install again with a newer bundle to update in place: the agents running keep
running, and the server reconnects to them (SPEC §8.6). An install copies the
bundle's files into `build.new/` beside the running service first, and stops
the service only to swap the new set in, then starts it. What it replaced
waits in `build.old/` until the new server has started: a failed copy, swap
or start leaves the service as it was, the old server running again, and
says so. When what ran can't all be put back, it starts nothing and says so,
and the next install puts back the rest. An install cut short is taken up by the next one, or by
`install_service.sh` before it builds, which first puts the whole old set
back and starts it. systemd can't run a program whose path holds a
quote, a backslash or a control character, so `install.sh` refuses such a
folder before changing anything.

The service runs from its own folder, `$XDG_DATA_HOME/ruddr` (by default
`~/.local/share/ruddr`), the one the server finds as its data folder; when
the install's shell sets `XDG_DATA_HOME`, which systemd doesn't, the unit
names it, and `RUDDR_DART` too, which `install_service.sh` sets to the Dart
it built with. In that folder are the server in `bundle/`, `config/`,
`migrations/` and `hooks/`, the `uninstall.sh`, and what is yours, which
reinstalls and removal keep: the database, `ruddr.db`, the roles, `roles/`,
the team's workflow, `team.yaml`, the units' briefs and queues in `units/`,
and `settings.yaml`. An install copies in a role the bundle ships that the
folder hasn't, and updates one you haven't edited since it was shipped:
`roles.shipped` records each one's hash as shipped. One you have edited
stays as it is, and so does one from before that record, unless it is the
bundle's. Each goes in whole or not at all, and the record takes in an
update before the role changes, so a role that fails to copy, or an install
cut short, is left for the next install to update. `team.yaml` is copied in only
when the folder has none. The install puts the agents' CLI on PATH as
`~/.local/bin/ruddr`, the one file it writes there, whole or not at all: a
failed move there leaves the server running and says so, and removal takes
it out. Its log is the journal: `journalctl --user -u ruddr-server`.
`systemctl --user status ruddr-server` shows how it runs.

## Backups

The installed server backs up its own data every hour (S176;
`lib/src/backups/backups.dart`): a consistent copy of `ruddr.db`, through
SQLite's online backup and checked with `PRAGMA integrity_check`, and what
only Ruddr holds in its folder: `decisions/`, `pages/`, `units/`, `state/`,
`images/`, `threads/`, `artifacts/`, `links/`, `roles/` and
`roles.shipped`, `teams/`, `team.yaml`, `after-land/`, `settings.yaml` and
`config/`. What git or a build brings back stays out: `reviews/`,
`bundle/`, `hooks/`, `migrations/`, `maps/`, `work/` and `call-times/`.

Each backup is one archive, `ruddr-<UTC time>.tar.gz`, made in
`backup.new/` in the data folder: the database's copy, then each folder's,
each file copied whole while the server writes on (one that changes each
time it's copied fails the backup), archived from there and read back
whole, then moved whole into `%LOCALAPPDATA%\ruddr\backups` on Windows,
beside the app's own settings and outside WSL's disk, or the data folder's
`backups/` with no Windows beside it. On WSL with Windows' folder not found,
none is taken: backups never go on WSL's disk, and each one looks again. The
folder keeps two, the newest and the one before: the oldest goes only once a
new one is there, whole. A failure keeps the last good one and is said in
the journal, as `backups: …`. A development run backs up nothing.

To put one back, run the `restore.sh` in the data folder with it: it
restores into the folder it's in. It unpacks and checks it first, stops the
service, sets aside what it replaces in `before-restore-<UTC time>/`, puts
the backup in place, and starts the service again; a swap that fails is
undone, move by move. What it set aside stays for you to remove. Around it,
as `restore.sh --help` says: Pause all first; after it, resume your agents,
as each resume gives its agent a token the restored data knows; and Bring
in the sessions newer than the backup, whose chats it doesn't hold. No
agent restores: there's no `ruddr` call for it.

## From before the rename

Until the rename to Ruddr (2026-11-08) the service was `command-server`, run
from `$XDG_DATA_HOME/command` with its database, `command.db`; the server
labelled its terminals `app=command` and `command.*`, and its agents carried
`COMMAND_AGENT` and `COMMAND_HOOKS`. What that left keeps working:

- The first `tool/install_service.sh` after the rename stopped
  `command-server`, moved `command.db`, with its `-wal` and `-shm`, into
  `$XDG_DATA_HOME/ruddr` as `ruddr.db`, and its `roles/`, made the former
  folder's `hooks/` a link to the new `hooks/`, for the agents running then,
  and removed `command-server`'s unit and build. Installs from a bundle
  (S138) no longer carry that move: the one install that needed it made it
  on 2026-11-08, and the link stays where it put it.
- Serverpod records a database's migrations under the server package's name:
  the live one's are under `command`. At each start, before Serverpod
  migrates, the server renames that record `ruddr` if it has no `ruddr` one
  (`lib/src/former_migrations.dart`), so no migration runs twice.
- The terminals labelled `app=command` and `command.*` were followed under
  their new names until the server's hc client became the `hc_client`
  package (S135, 2026-11-20), when none was left on the core: it reads each
  label by its own name now.
- The hooks read `COMMAND_AGENT` and `COMMAND_HOOKS` when the `RUDDR_*` ones
  are missing (`hooks/README.md`).
- Codex's `SessionStart` entry from before the rename runs
  `$COMMAND_HOOKS/on-session-start.sh`: `dart run bin/install_codex_hooks.dart`
  turns it into the new command in place, and Codex asks you to trust it again
  ("Hooks need review") at its next start.

To bring back the server from before the rename, stop `ruddr-server` first
(`tool/remove_service.sh`), move `ruddr.db` (and its `-wal` and `-shm`) and
`roles/` back as `command.db` and `roles/`, rename the record back with
`sqlite3 command.db "UPDATE serverpod_migrations SET module = 'command' WHERE
module = 'ruddr'"`, and label its terminals back, then install it:

```sh
hc ls --all --json --label app=ruddr | jq -r '.terminals[].address' |
  while read -r t; do
    if hc get "$t" | jq -e '.labels["command.chat"]' >/dev/null; then
      hc label "$t" app=command
    fi
  done
```

It doesn't know the `ruddr.*` labels: the sessions a terminal from before
began after the switch, and the agents the renamed server launched, stay out
of its chats.

## Generate and migrate

Use the project's own CLI, never a global `serverpod`:

```sh
dart run serverpod_cli --no-analytics generate
dart run serverpod_cli --no-analytics create-migration
```

Never edit `lib/src/generated/`, `test/integration/test_tools/` or
`../ruddr_client/lib/src/protocol/`: `generate` rewrites them.

## Test

```sh
dart test
```

Tests take free ports, never 8080 to 8082 or 8740 to 8742.

The tests of Grok's reader (`test/grok`) read Grok's sessions through
Cursor's own SDK, by the Node reader beside the server (`grok/reader.mjs`,
S317). `tool/grok_sdk.sh` installs the SDK beside it, as `dart pub get`
gets the server's packages: what `grok/package-lock.json` locks, with `npm
ci`, into `grok/node_modules`, once until the lock changes, with the npm on
your PATH or nvm's newest. `tool/test_server.sh` runs it too. Without it
those tests fail, naming it. They run the reader on Grok's own Node, the
newest runtime's in your `~/.grok`; where there's none they fail too, never
skip.

A test that starts the server as a process, here or in the app's
`--tags server` tests, runs one executable, which `tool/test_server.sh`
builds with `dart build cli` into `.dart_tool/test_server/`, through the
repository's `tool/test_build.sh`, which builds the agents' CLI for
ruddr_client's tests the same way, in that package's
`.dart_tool/test_server/` (S486). The build is
reused until `lib/`, `bin/`, the entry point, the dependencies or the Dart
that compiles change, and test files running at once take turns under a
lock. Each one reads the sources and the Dart once its turn comes, and a
build whose sources or Dart changed while it compiled is thrown away and
built again. Every start and restart of a build renews its mark, and a
build goes once no test started it for an hour. The first start after a
change pays for the build, about 45 s; later ones start in about a second.
Each server binds a port of the system's choosing (port 0), and the test
reads the port from that process's own sockets in `/proc`, so another
test's server can never answer for it. A restart asks for the same port
again and checks the server got it.

`dart test -P service` runs the tests tagged `service`: the install script
built for real into scratch folders with fakes for `systemctl` and
`loginctl`, and the unit's command run as systemd would start it, on a free
port. The scripts' own tests use fakes for `dart`, `systemctl` and
`loginctl` and check the unit with an offline `systemd-analyze verify`;
the install's checks have stand-ins for the server's check, the
installers, `sudo`, the package managers, hc, `wsl.exe` and the login
shell. Nothing reaches your systemd, your login, your packages or your hc
core.

`dart test -P hc` also runs the tests tagged `hc`, which start a scratch hc
core of their own (the package's `ScratchCore`,
`package:hc_client/testing.dart`): their own
`HC_SESSION` and XDG folders, a clean environment, and `hc server stop` at the
end. `HC_BIN` names the `hc` to use. They never touch the owner's core.

## hc

The HcGateway is the open-source `hc_client` package's (SPEC §5.3, §7,
Appendix B), by git at a release's tag (`pubspec.yaml`): one framed
connection to an existing core, never starting one, the JSON-RPC calls of
§7.2, and a mirror of the terminals labelled `app=ruddr`, rebuilt from a
fresh snapshot at every reconnect, core restart and `missed`. The server
scopes it to those terminals and requires `status` of the core
(`lib/server.dart`); the package's defaults are every terminal, from any
core. A change to the client is a release of the package, which the server
takes by its tag. The tests' fakes are the package's too
(`package:hc_client/testing.dart`), through `test/hc/support/fake_core.dart`,
whose `terminalRecord` labels a terminal `app=ruddr` unless told otherwise.

## Agents

`lib/src/agents/` launches each chat's Claude or Codex in hc through a login
shell (SPEC §8, D12), with the labels `app=ruddr`, `ruddr.agent` and
`ruddr.chat`, `RUDDR_AGENT=1`, and Claude's hooks from
`hooks/claude-settings.json`. The `agents` endpoint streams the fleet and
sends, interrupts and stops (SPEC §9.6, §12.3); a call on an agent before
hc's first snapshot reaches the server, as while it starts, fails as
unavailable, never as an agent it lacks, and the fleet's stream begins
with that snapshot, never an empty one that isn't true. An agent with no status 20 s
after launch counts as stopped (`AgentStop.noStatus`, SPEC §8.3). A launch's
first task isn't in argv: the server types it with `terminal.send` at the
agent's first `idle`, trying again while hc says it's still starting, for
up to those 20 s, so hc never refuses what you send next. It goes only into
the chat's own agent, and waits with a chat a lost launch kept (below) until
its terminal joins it. Until then it waits on disk as any waiting message
does (below, Pause and resume): a refusal sends it back to waiting for the
agent's next readiness, and a lost answer is settled.

Only hc's refusal removes a launch's chat row (SPEC §12.3): an error
answer, or a call that never left for want of a connection. When hc's answer
is lost (a timeout, a dropped connection), hc may have run the agent, so the
row stays: the launch returns the agent hc already reported, or fails naming
the chat, and the terminal hc reports with its `ruddr.chat` label joins
it, live or after a restart, once its row records the address. The rail
shows a kept chat at once; one whose terminal hasn't come 20 s later ends,
shown stopped as an agent that never reported, and comes back if it does.

A launch's folder is absolute, or starts with `~`, the server's home, as the
app's "Another folder…" may type it; one that isn't there fails the launch as
`invalid`, naming it. The chat row keeps the avatar seed the app drew
(`LaunchRequest.avatarSeed`), or one the server draws as the app does, `a`
and three letters or digits, and every rail row gives it. Chats from before
seeds were kept have `chat <id>`, the seed the app drew them with then.

The screen view (SPEC §12.3) reads an agent's screen as text with
`agents.screen`, and presses one key per call with `agents.keys`: a
character, or `enter`, `esc`, `tab`, `shift+tab` (Claude's mode cycle),
`backspace`, `up`, `down`, `left`, `right` or `ctrl+c`. hc reads a letter as its key whatever its case, so a
capital goes as `shift+` and the letter, and a space as `space`; it can't type
`?`, `!`, `"`, `~` or `+`, which are refused. Each press reaches the chat's
watchers as an information line, live only. Every item only the live tail
brings, these lines and Claude's queued messages, has an id starting with
`live:` (`live:key:…`, `live:task:…`, `live:bring:…`, `live:q:…`), which
tells the app that no page brings it back (SPEC §12.3).

Every launch passes the model and effort it's given: Claude's `--model` and
`--effort`, Codex's `-m` and `-c model_reasoning_effort=`.

### Roles

A new chat can start in a role (SPEC §19): a Markdown file in the server's
`roles/` folder, the checkout's when it runs from there, the service's when
installed, `<name>.md` with its name an hc name, 1 to 32 of `a-z 0-9 - _`.
It is shaped like an hc template, frontmatter, then the body:

```md
---
agent: claude
model: opus
effort: max
---
You coordinate this chat's work…
```

`agent` is `claude` or `codex`, and `model` and `effort` may be left out.
`roles.list()` gives them by name, for New chat's role chip; a file that
isn't a role, by its name or what it holds, is left out and logged. A launch
names one with `LaunchRequest.role` (null for none; a coordinator is the
default in the app only), and `kind` is Runs on: the role's model and effort
apply only on its own agent, and the request's win. Its agent gets the body
as its own instructions, through its own setting for them (Claude's
`--append-system-prompt`, Codex's `developer_instructions`), at every launch
of the chat: the first, and each one after it, as a replay. Your first
message goes in alone, as in a chat with no role, so no message carries the
body: the agents record it only as their own instructions (Claude's prompt
snapshot, Codex's developer message), which the thread never shows, and it
outlasts a compaction. The chat keeps the body it was launched with
(`chat.role`, `chat.roleBody`); each later launch, a resume's, a relaunch's
or a Start fresh's, reads the file again, its project's own first, and keeps
what it gives (S101; agents.md, A role: an edit reaches who runs in the role
at their next launch), else gives the body it kept when the file can't be
read. A stuck launch's replay gives the body it was launched with, and a
resumed Codex session keeps its first instructions, as it holds them.
Refused as invalid: a role with no file or one that can't be read, and a
session coming in with a role. The files are read at each
list and launch, so an edit counts from the next one. The checkout ships
`coordinator`, `implementer` and `reviewer`, whose words are yours to
change.

A role's frontmatter can also say what its agents leave out on Claude
(S121; `LeftOut`): `skills-off:` names skills, comma-separated, each turned
off in Claude's `skillOverrides`; `tools-off:` names tools, denied in its
`permissions.deny`; and `connectors: off` sets
`ENABLE_CLAUDEAI_MCP_SERVERS=false`. A role without them leaves out
nothing, and so does a chat in no role; a Codex launch ignores them. Claude
takes one `--settings`, the last, so such a launch, a member's or not,
reads `hooks/claude-settings.json` and passes it whole with the role's
skills and tools merged in, as one JSON in the file's place: nothing is
kept on disk, and the hooks, the allow rules and the status line stay in
the one file. Every launch reads the role again, a brought-in member's the
one it's recorded in, and the chat keeps a hash of what it left out
(`chat.skillsHash`, Codex's skills' hash on a Codex chat): a change to the
three keys relaunches its agent at its idle moment (§8.6), on its own
session with its model and effort, and one to the body alone waits for its
next launch. A role the server writes, as Roles and teams saves, duplicates
or moves it, has its running agents looked at at once (`Roles.written`), so
one already idle relaunches then; a hand edit of its file reaches them
within a minute (`Relaunches.roleLooks`). An agent working when its role
changed relaunches at its turn's end, as an agent behind the launch does. A launch that can't read the
hooks' settings leaves out the connectors alone, and its hash says so: once
the file reads again, the agent relaunches for the rest. The app shows none
of the three yet; it carries them as it reads them into what it writes, a
duplicate's too, and a role written with one null keeps its file's.

Roles live in two places (S101; agents.md, Templates): yours everywhere, in
`roles/`, and a project's own, in its repository's `.agents/roles/`, beside
the skills its agents share (not `.ruddr/`, which every repository's
`info/exclude` leaves out). In its project, the project's takes the place of
yours of the same name: a launch there reads it first, a member's in its
coordinator's project, and `roles.list(projectId:)` lists both, each with
its `place` and `path`, yours of that name marked `replaced`. Team templates
are alike, in `teams/` and `.agents/teams/`: `<name>.md` with frontmatter
naming its `coordinator` (a map) and its `members` (a list), each with `role`
(each member has one), and `name`, `agent`, `model` and `effort` when the
template gives its own, then a line on what the team is for:

```md
---
coordinator:
  role: coordinator
members:
  - name: app-implementer
    role: implementer
    model: opus
  - role: reviewer
---
Builds the app.
```

The `roles` endpoint reads, saves and moves each (`role`, `save`, `move`,
`teams`, `team`, `saveTeam`, `moveTeam`): moving one between the two moves
its file. `agents.startTeam(cwd, template)` starts the coordinator, then
each member, idle, in its role, on its role's agent, model and effort unless
the template gives its own, named as it names it, else after its role,
numbered when taken; every role is read before anything starts.
`roles.saveTeamFrom(chatId, name, place)`, Save as a template, writes a
running team's: its coordinator's role and what it runs on, then each member
that hasn't ended and has a role, by its name, role and what it runs on.

### Models

What a chat's card lists to pick its agent's model and effort (S85;
docs/features/picker.md) is `config/models.yaml`: per agent, its models in
the card's order, each `<name>: <id>`, the name the card shows and the id
the agent takes, in its launch and in its own `/model`, at its latest
version only, then its efforts. A new model is one line. It is read again
whenever it changed, so an edit counts with no restart; an install copies
it with `config/production.yaml`. `agents.models()` gives each agent's
lists, any model a role names that none of them is after them, by its id,
and its own default (S98, `AgentModels.own`): what a session started with
no model or effort named runs on, its model by its name. Each of the two is
what the agent's own settings name, read only and again whenever they
change (Claude's `model` and `effortLevel` in its `settings.json`, the file
its auto-compact windows come from too; Codex's top-level `model` and
`model_reasoning_effort` in its `config.toml`), else what the latest
session started with it unnamed first named, as its status line's labels or
its thread settings told it, kept in `session_default` across a restart;
none while either is unknown. `roles.list()` gives each role's model by its
name too, so the app keeps no copy of that rule.
`agents.pick(chatId, model, effort)`, your voice alone, takes a model by
its name, and the pick is typed as you would type it (picker.md, p9 D;
docs/probes/s85-probe.txt): at its agent's idle moment, at once for an idle
one and at its turn's end for a working one, the session is compacted,
then Claude is typed `/model <id>` and `/effort <level>`, its "Switch
model?" answered, and Codex `/model <id> --reasoning=<level>`, nothing else
typed between them; a message that went in while it compacted has its
whole turn first. A paused one takes it at its resume, in its command. The
newest choice wins: one made while a pick goes in goes in after it.
What the session runs is what its agent names (Claude's status line,
Codex's thread settings, which a pause's handover reads too), kept for its
row and every later resume; once it names the pick, its chat's line says it
there (`runsOn`). One the agent refuses changes nothing, in its own words
on its screen. A launch takes a model by its name too.

### The team

An agent the app started runs its team with `ruddr` (SPEC §20), through the
`team` endpoint:

```sh
ruddr agent start <role> [--name <name>] [--worktree <branch>] <<'MD'
The task, its first message.
MD
ruddr agent send <name> <<'MD'
A message for the member, or for `coordinator`.
MD
ruddr agent ls                # the team: name, role, agent, state, message
ruddr agent stop <name>
ruddr worktree add <branch>   # <repository>-<branch>, beside it
```

Each launch, a replay's too, gets a token of its own in `RUDDR_TOKEN`,
made with a secret its chat row keeps (`chat.tokenSecret`, from the row's
insert, or the server's first load of an older row), so each token a chat's
launches got works for it; the row keeps the latest's SHA-256 as well
(`chat.tokenHash`). A call works while its chat's agent is live, never once
the chat ends; anything else is refused as `unauthorized`. A start makes a member of the caller's team: a chat with
`coordinatorChatId` and `memberName`, launched as a child of its
coordinator's terminal that outlives it, in the role's agent, model and
effort, the role's body its own instructions and the task its first message
(§19), typed as the coordinator's mail, from its terminal, as a send is
(S120): its chat draws it as the coordinator's, and its answer is none to you.
A chat you start keeps its first message as yours. A migration counted the
answers members held from before as seen, once: each member's `seenAt` its
`answeredAt` where it was older. It starts in the coordinator's folder or the
branch's worktree. Its name is
`--name`, else the role, numbered when taken (`implementer-2`), unique in the
team, a start still pending included, and one whose answer hc lost until
hc shows its terminal. Teams are one level: a member starts
none, and names its coordinator `coordinator`. A send types into the
member's agent as from the caller's terminal, so hc marks where it came
from. `chats.watchList`'s rows carry each coordinator's members
(`ChatListRow.members`), and the information lines (`startedAgent`,
`toAgent`, `madeWorktree`) come from the coordinator's transcript, where its
agent ran the command, never from the database (§6): only the forms above,
anything around them leaving the plain tool call, a branch by git's own rule
(`check-ref-format --branch`'s), which the server checks too. The CLI prints
one line and exits 0, prints why and exits 1 when refused, and exits 2 for a
wrong command line. A start prints `started <name>, chat <id>` and a send
`sent to <name>, chat <id>`: a start's or a send's line takes its chat from
that output only, a chat of the caller's team, so it has none before the
output comes, and the live stream sends it again, with its chat, once it
does.

### Units

A coordinator's work goes to its team as units (S79; design page 10, The
team through Ruddr), through the `units` endpoint:

```sh
ruddr unit add <member> [--review <member>] [--after <unit>] [--over <unit>] \
  [--after-land <unit>] [--hold] [--item <item>] [--fix] <<'MD'
- **S79. Its title**
The brief.
MD
ruddr unit move <unit> --after <unit> | --first | --to <member> | --out
ruddr unit drop <unit>
ruddr unit hold <unit>…  /  ruddr unit release <unit>… [--flag] [--decision <topic/pN>] [<<'MD']
ruddr unit answer <unit> <<'MD'
ruddr unit show <unit>
ruddr unit next                     # a member's unit, or the one to review
ruddr unit done <unit> --patch <file> <<'MD'
ruddr unit ask <unit> [--block] <<'MD'
ruddr unit findings <unit> [--repeats] <<'MD'
ruddr unit pass <unit>
```

A unit's brief is a file in the data directory,
`units/<coordinator's chat>/<unit>.md`, named by its first line, its text
alone, which the coordinator may edit and any worktree reads, and which
stays there once it lands; beside it, each done's patch as the server copied
it, `<unit>.r<round>.patch`. Its status, place, rounds, patch sha and times
are its `team_unit` row's, its steps `unit_step` rows, and no file copies
them (team/p7 C): a member reads its queue through `ruddr unit next`, which
lists it after the unit in hand, and `ruddr unit show`. The coordinator's
item a unit names (`--item`) gets its line in the same transaction as the
unit's row, its Markdown set aside until it commits and kept by the next
start if a stop came between, so a restart finds the item saying what the
rows say, and a member's line goes only once its item says it. The first
unit under an item makes it, titled by its brief, a fix with `--fix` and a
feature without, as the unit's `kind` is, and the item stands where its
units stand: up next while each waits to start, done once each has landed
or gone, else under way (S102). The coordinator's state stream
(`state.watch`) carries its units, those open and those landed or dropped
in the last week, each with its steps, their times and who took them but
not their text or patch, and tells each again as it's written (a `unit`
event): what the app draws its Today and Next from, with no call of its
own. A Codex
member runs its verbs, `ruddr unit next`, `show`, `done`, `ask`, `findings`
and `pass`, its sends, and the navigator its `ruddr rows add`, `mark` and
`ls` (S372), with no approval and outside its sandbox by one rule,
`$CODEX_HOME/rules/ruddr.rules`, which the server writes beside the
owner's rules as it starts, whole and only when it differs (S107). Codex
reads its rules only as it starts, so a Codex launched before them is
relaunched (launch 18), and matches a command's own words only, so `done`,
`ask` and `findings` read their text from `--file` too: a command fed by a
here-document, a redirect or a pipe is off the rule
(`docs/probes/s107-probe.txt`). A member is handed its next unit once it rests with
none in hand, its transcript marking its turn's end after all the server
typed (§22), whatever hc says: compacted first when the workflow says so
(`/compact`, recorded as the idle rule's), then its line; `unit next`
within its turn hands none it would compact before. A done goes to its
reviewer the same way, once its patch applies on the coordinator's HEAD:
its worktree, `<repository>/.ruddr/review-<unit>`, kept out of git's status
by `info/exclude`, is made or reset there, detached, with the patches of
the units it's built over (`--over`, the whole chain not landed yet)
applied first. In a lane whose `tests` is `reviewer`, its line and `unit
next` tell the reviewer it rewrites the unit's tests. Findings go back to
the member at once. A pass, a light unit's done, a question, a block, a
third round and each after it, a repeat's park (`findings --repeats`, from
a third review) and a stall wake the coordinator; the wakes that come
within a minute of the first go as one. A parked unit goes on with `unit
release`: back to its member with its findings, or, with `--flag`, passed
with its repeat kept as a flag. Its ruling (L205), the words piped in,
the settled decision `--decision` names (its question, the option chosen
and your notes), or both, goes ahead of the findings in the same line,
standing where a finding disagrees; it's the release's step, which `unit
show` lists and each later `unit next` of its member's and its reviewer's
prints, and with `--flag` the pass's reason. The coordinator's `findings`
give a passed unit back to its member the same way, in either lane, as
after a land
that failed (S110): its next round goes to its reviewer, or to the
coordinator's gate, as any round does; one landing now, or landed, is
refused. Each line is a `unit_line` row, written in
one transaction with its unit's row and steps, and given as your notes are
(`OwedLines`): through a watch that waits, else typed in as a line of the
`<ruddr-watch>` message, once, across a restart too.
`ruddr agent ls` adds each member's unit in hand, its queue and its
context.

`ruddr team report [--since <date>]` (S357) gives the team's units added in
the last day, or since the date, each with its rounds and its findings by
kind (`findingsIn`), then a line for each round with its findings and its
tokens by member. A member's request goes to the unit it held as it was
made, by the unit's steps: its builder's from its start, or a round's
findings, to its done, and its reviewer's from a done to its findings or
pass; of two held at once, the one with findings, as `unit next` hands it.
Each chat's requests are a kept reading of its transcripts, as its links
and work are (`ChatTokensReader`, `tokens/<chat>.json` in the server's
folder): each one's time and tokens, input, cache and output together,
numbers alone.

The workflow is `team.yaml` beside the roles (`TeamSettings`): its lanes,
who reviews in each and what wakes the coordinator, each member's lane and
reviewer, the compaction before a unit, and the stall. It's read again
whenever it changes; a file it can't parse, or read at all, is refused with
its line or its reason, logged, and the last good one stays; with none, our workflow holds, with no
member's defaults. The checkout's is ours.

`ruddr unit land <unit>… [--check <command>]` lands passed units as one
commit, its message piped in, as the settings' `projects` say for the
coordinator's project (S80): its `branch`, the branches its remote takes
the commit as (`push`), the `guard` its check runs under, handed `<log>
<command…>`, its own `check`, before `--check`'s, and the `after` script,
handed the commit and the units. The call returns once the units are found
ready; the land runs on in `<repository>/.ruddr/land-<units>`, a worktree
of the branch's tip with each unit's patch, the one its pass names,
applied to its index. The commit is made there, as your git makes one, and
the branch moves to it only from the tip it checked; the index of the tree
that has the branch then takes the commit's files, and its working tree is
the after-land script's to bring up to date. Commands run through a login
shell, as agents launch. A check that fails keeps the worktree and its
log, `land-<units>.log`; it, a branch that moved, an index that didn't take
the commit's files, a push that failed and an after-land script that failed
wake the coordinator with their last lines, and once committed, what
follows the failure doesn't run. A land that committed nothing leaves its
units passed, and its line says `ruddr unit findings <unit> gives it back`.
A unit added `--after-land` one of them
starts once the after-land script is done, and is held, for you to
release, when the land fails after its commit. A land that passes shows in
the units' items alone. The server's install, and the after-land script,
stay yours.

### Bringing a session in

A session that ran outside the app comes in by resuming it under the app's
launch (SPEC §8.5): `--resume <session>` for Claude, `resume <thread id>`
for Codex, in its folder, as a new chat named after its first message, with
no first message of its own. The app's way in is its Bring in (below);
an agent brings a session of its project in as a member of its team, with
its own token, by `ruddr agent start <role> --name <name> --session
<session>`. The script that brought one in with no token,
`ruddr_client/bin/bring_in.dart`, went with S446, as every call to the
server takes a token.

Bringing a session in again is safe, as often as it's asked, should one
get stuck (SPEC §8.5). The chat that holds it answers for it, and a repeat
names that chat's folder and kind: one naming another folder or kind is
refused as a session whose transcript isn't in that folder is, whether the
hold is live or stuck. When hc reports the chat's agent running, the call
returns that chat and its live agent and does nothing else; a terminal the
chat was still waiting on, or a late one live after its own ended, becomes
its own first. When that chat's launch is unanswered
(`Chat.launchUnanswered`) and nothing tells it ran (no terminal in hc's
snapshot for the chat or the session, and for Claude no live process's
record naming the session), the same chat launches again, with the same
labels, and holds the session through it: never a second chat. An end of
that chat being written as hc runs it, its wait for the first terminal run
out, lands first, and the chat comes back live after it; a terminal that
ends or goes before the revival is written ends the chat again. Anything
else is refused, as below.

Never two agents on one chat or session. When two of the app's terminals
are one chat's, as a first launch running late after a replay, the chat
keeps its own: the other is left out of the fleet, stopped and removed as
Stop does, and the chat gets a line, "A second agent started on this
session and was stopped: this chat keeps its own". The transcript it labels
never moves the chat's stream or rail row, and its removal ends only what
was its own: the chat's stream, pages and rail row follow the agent it keeps
as before. When two report one
session (`ruddr.session`), whatever their chats, the one that had it
first keeps it (by its `ruddr.s.<session>` label's time, else by when
the server first saw it report the session): the other, its own chat's
agent, is left out of the fleet and ended, its chat with it, which gets the
line "A second agent started on this session and was stopped: chat N keeps
the session". Whichever of the two reports the session last, the later
holder is the second. Each second is stopped once, one kill and one line,
and stays stopped until its terminal is gone, reported removed or left out
of a resync's snapshot, which is the whole truth: a resync drops what the
server kept for each terminal it doesn't list, and a replay whose terminal
it leaves out ends its chat. A replay knows a terminal from every source it
learns one from: the mirror as it starts, each added or changed event, each
resync's snapshot, and the run's reply. A second on a chat that ends
ends nothing, and a terminal no chat of this server launched is never
stopped: it stays out of the fleet, as strangers do.

The server reads the agents' homes, never writes them: `CLAUDE_CONFIG_DIR`,
else `~/.claude`, and `CODEX_HOME`, else `~/.codex`; tests give it scratch
ones. Claude keeps a folder's sessions in `projects/<folder>`, the folder
with every character but an ASCII letter or digit as `-` (as its
directories' names show), and the server checks the transcript's own `cwd`;
Codex's rollouts are under `sessions/`, the folder in their `session_meta`.

Never two agents on one session. Refused: a session with a first message;
one a chat holds (`invalid`): a `ruddr.s.<session>` label in hc, a chat's
transcript row, or the row of the chat that brings it in, which names it
(`Chat.sessionId`) from the request on, across restarts, until that chat
ends without its agent having run, though one whose launch hc has yet to
answer (`Chat.launchUnanswered`, set before `terminal.run`) holds it,
across restarts, until hc answers or reports its terminal, since hc may
still run it (upgrade the service with no bring-in running: a launch in
flight across an upgrade isn't held, its row coming in with the flag
unset); one whose transcript isn't in the folder
(`notFound`); and a Claude session that runs (`running`). The labels are
read again with nothing awaited before the launch, so one that came while
the server looked still refuses it. While the server starts,
a launch waits for the chat rows and for hc's first
snapshot, which holds the labels a terminal got while the server was away,
so a held session is never free and no process is signalled before both
are read; when hc's first try gives no snapshot, it fails as unavailable. It runs while a record in
`~/.claude/sessions/<pid>.json` names it and a process whose start, from
`/proc/<pid>/stat`, is the record's `procStart`, so a reused pid doesn't
count. A live process whose record can't be read, or doesn't say which
session it runs, makes every session's state unknown, and the server
refuses rather than guess. A rollout or transcript that doesn't read as
expected is left out of the list.

With `--stop`, the chat exists from the request on and its stream says it
waits (a `live:bring:` line, in its `resync` too). The server reads the
record anew each time, and once it says `idle` reads it again, with nothing
awaited, right before it sends SIGTERM to that pid only, never by pattern,
so a turn that started meanwhile keeps its process. It waits for the
process to go (10 s), then launches. The terminal it ran in stays yours. A
process that doesn't end leaves the chat ended, with the reason, and the
session free. A shown chat whose session didn't come in, its stop or its
launch refused, ends with the reason as a line. A chat's end is written
first and only then shows anywhere, the line, the launch's failure, the
rail and a reopened chat alike. A restart during the wait takes it up
again (S100): the chat's row keeps how its session is coming
(`Chat.comingIn`), so the server's next start, at hc's first snapshot,
reads where the session runs anew, waits again, and then launches it in
that chat, with its labels and choices; one whose transcript went, or that
can't be told, ends with the reason. Its agent joins the fleet only once it
has loaded the session, the row coming in (`loading`) until then; one that
doesn't load ends the chat with the reason, its terminal stopped and
removed and off its row, so the session can be brought in again. Codex
keeps no record, so the script
and `ruddr agent start` refuse a Codex agent another process holds: you
stop it where it runs first. A probe on Claude Code 2.1.319 (`haiku`, a scratch folder, a
core of its own) showed an idle session ended so keeps its transcript whole,
adds its exit lines, and resumes with `source=resume`, the same id and file,
and its history.

#### The app's Bring in

`agents.found()` (S100; `lib/src/agents/found_agents.dart`) lists every
session the agents' homes hold that no chat holds and whose folder is still
there, in any folder, running or not, by repository (`FoundRepository`): a
worktree's under its repository by git's common folder, a clone's under the
repository of its remote, any of its remotes matching the other's or naming
its folder, as a local clone's does (`git@github.com:me/app.git`,
`ssh://…` and `https://github.com/me/app.git` read alike;
`lib/src/projects/repositories.dart`), each under its project's folder,
else the main top its project would get; a folder in no repository under
the project holding it, else alone. Each session (`FoundAgent`) says how
its folder stands (`FoundVia`: main, worktree, clone, folder), its title,
Claude's first `ai-title` in its start else its first message, how it
stands (`SessionState`, `open` for a Codex thread a process holds), and
where it runs, read from its process (`FoundPlace`): under one of hc's
terminals the app didn't launch (`terminal.list`, beyond the mirror),
herdr's, by its name; a thread a `codex app-server` holds, Codex
Desktop's; a folder `orca worktree list --json` names, Windows'
`\\wsl.localhost\<distro>\…` read as the path inside, Orca's, by the
worktree's name; else a terminal of yours. A terminal of your own in an
Orca worktree reads as Orca's. Its face's seed is drawn from its id, so
every listing shows the same, and its chat takes it. The running come
first, then the latest written; each transcript's start is read once while
its size and time stay.

`agents.bringInFound(request)`, yours alone as it stops what runs
elsewhere, brings one in by the path a launch with a session takes, and
answers once its chat stands (`BringInStart`: what it came to, its chat,
how it's coming), the rest going on: the chat's row says how its session is
coming (`ChatListRow.comingIn`) until its agent is in, and its line why when
it doesn't come in. It never refuses a session that runs elsewhere: an idle
Claude session stops there, a busy one after its turn, and a Codex thread
open elsewhere comes in once no process holds it, read as the lock's
holders, never by taking it. `LaunchRequest.name` names its chat, else its
first message names it; with `.coordinatorChatId`, the chat you dropped it
onto, it comes in as that chat's member, from that chat's project only
(S67), named after its name as an hc name, numbered when taken, with no
role, a child of that chat's agent once it's in, which it waits for.

Codex reads its hooks from `~/.codex/hooks.json` only:
`dart run bin/install_codex_hooks.dart` adds the SessionStart entry and the
PermissionRequest one (S189), for `Bash`, its timeout an hour, and is run
only with the owner's OK (`hooks/README.md`); the members' rule beside them
is the server's own to write (S107). Codex runs a hook only once it trusts
it: the installer has Codex's own app server trust the PermissionRequest
entry, which writes its hash under `[hooks.state]` in `config.toml`, so no
Codex start asks to review it. Each entry runs its hook in `$RUDDR_HOOKS`,
which the launch sets, so it reaches the service's copy or a checkout's
alike, and does nothing in a Codex the server didn't launch. Codex reads
its hooks only as it starts, so each Codex launch carries whether its home
had the PermissionRequest entry then (the `ruddr.home` label, S189): once
the installer adds it, each Codex launched without it is behind its home,
and relaunches on its session, model and effort at its next idle moment,
found by the minute's look (SPEC §8.6), whenever the installer runs.
Codex runs the hook before its own reviewer, so the hook asks you only
where that reviewer is you, as the newest turn context in Codex's
transcript names it; where your config gives Codex's auto-review the
call, the hook gives no decision and auto-review decides, as without it
(other-agents/p12 A). What auto-review leaves to you, a tool other than
its shell, and a wait past the hook's own 3500 s keep Codex's own screen,
forwarded to you.

## Transcripts

`lib/src/transcripts/` reads what each chat's agent wrote (SPEC §9). The
SessionStart hook's `ruddr.s.<session>` labels become `chat_transcript`
rows, brought back in line at every hc snapshot, so a `/clear` made while the
server was away is found again. The Claude and Codex adapters turn each line
into at most one chat item with a stable id; pages read newest first in
windows from the end; the live tail follows the current transcript and moves
with `ruddr.transcript`.

Claude writes a `frame-link` during each publish of an artifact, between
the call and its result, with no uuid (S105): its `frameUrl`, `title` and
`path` draw the artifact's chip where it went by. Its id is `frame-link:`,
the address and its line's place, `@<session>@<offset>`, as a line too
large to read names its stub: the pages and the live tail give a line the
same id, and a chat draws a chip at each publish, none of which moves
however its pages are read. The publish's call and result stay as they
are. A `frame-link` with no address, only the session's `artifactCount`,
draws nothing.

What another agent sends through hc reaches the agent wrapped, as
`<hc from="t7 review">…</hc>` (or `from="t7"` from a terminal with no
name), and the adapters read it as its own item, `fromAgent`, never your
message (SPEC §9.4): the sender's terminal, its name, the text inside the
wrapper, and `fromChatId`, the chat whose agent ran in that terminal when the
app's did. It is never queued: Claude's queue keeps its place, so yours leave
in order, but only where the agent takes it does it show. It is never the
rail's latest message either. hc wraps only what a program that reports its
status sends, so a plain shell's `hc send` stays yours, and so does a line
that only looks like a wrapper: one that goes on after `</hc>`, or names no
sender. Claude records a send over about 800 characters as a paste,
`<pasted_content id="…">` around it, so the Claude adapter reads every
message, yours too, by the text inside it, hc's wrapper included.

When a background task ends, Claude Code gives its agent a
`<task-notification>` as a message of its own (SPEC §9.4). It is never your
message: the Claude adapter reads it as a `notice` whose text is the
notification's `<summary>`, such as `Background command "…" completed (exit
code 0)`. At rest it comes as a user line whose `origin.kind` is
`task-notification`, and mid-turn as a queued command whose `commandMode` is
`task-notification`, at its `delivery_id`. Its `enqueue` names no origin, so
an enqueue that is wholly one `<task-notification>` block, with nothing
outside it and no second block in it, holds its place in the queue but never
shows queued, like one from another agent. Anything else is yours: a message
that only contains the tag, or your words between two examples of it.

The adapters' fixtures are the agents' kits' transcripts, in
`test/contract/kits/<agent>/transcripts/`: probe sessions cut down by
`dart run tool/sanitize_transcript.dart` (the kits' README says how they
were recorded). Never run it on the owner's own transcripts.

## Contract tests

`test/contract` runs one suite, blind, on each agent's kit (S179;
docs/features/other-agents.md, Contract tests): what Ruddr reads of an
agent, its launch and resume, its words, tools and turns, its status, an
Allow? and its answer, a question, a pick, an image, a stop's cause, a
login refused, its models and its usage, each played byte for byte from
the kit's recordings through the server's real readers. A kit
(`test/contract/kits/<agent>/kit.yaml`) says the way its agent does each
thing, and why it skips what it doesn't support; the suite never reads the
agent's name. `dart test test/contract` runs it; its first check says when
a newer CLI is installed than the kit was recorded from, so its live run
is due. `dart run tool/contract_live.dart claude codex` is that live run
(S183): it records each kit afresh from the CLI on your PATH, logged in,
on its cheapest model in scratch folders and scratch hc cores, fails on a
recording whose shape differs from its kit's, naming the recording, the
line and the field, and writes the kits once the suite, and every test
that plays them, passes on them (test/contract/kits/README.md, The live
tier).

## Chats

`lib/src/chats/` serves the app's chat calls (SPEC §12.3, §12.4):
`chat.page` and `chat.watch`, whose `resync` holds the agent's status, its
pending approvals and the messages queued now, and `chats.watchList`, the
rail's rows, kept in memory from each transcript's end and a live tail per
live agent. A row's transcripts are read once, at most 4 MiB of them; a
snapshot reads again only those whose length or modification time changed,
and an ended chat's once per server start. A row's name is yours, else
the agent's latest title (`ai-title`), else none, which the app shows as
New chat (SPEC §19). `chats.rename(chatId, name)` sets yours, its whitespace
runs as one space and trimmed, on every device's rail; a title the agent
writes after never replaces it, and a null or blank name clears it, so the
latest title shows again. A session brought in takes its name from its
first message. The last rename wins: a chat's renames are written one at a
time in the order they came, and no other write of its row puts back an
older name. A chat watched before its agent comes (a session waiting to stop
outside, a launch whose answer hc lost) has its stream end when the agent
comes, so the app watches it again with its agent; so does one that began
with no live agent to follow, or whose tail ended, once its chat's agent is
live, so every open stream follows its transcript or ends. A watch
cancelled while it opens leaves nothing running. The server serves before
its start has read the chat rows: a `chat.page`, `chat.watch` or
`chats.watchList` then waits for them, so no chat the database has is
refused as not found or left out of the list while the server starts; the
list's first snapshot waits for hc's first snapshot too, as the fleet's
does, so a row never says its chat has no agent before hc has told. If
the server stops before then, a page fails as unavailable, and a stream
ends with no error, as when its connection drops, since the app opens a
stream that ends again but takes an error as final; a read of the rows
that fails some other way fails the page and the watch alike.

`chat.map(chatId)` is the chat's map (S119; scroll.md, Build notes), which
the thread's scrollbar measures the whole chat by and its line of days
places every day with, before the history is read. The history comes in
stretches of about a page, the oldest first. Each stretch gives when it ran,
what the thread draws of it, and the cursor `chat.page` reads the page that
holds it with. What the thread draws is its bubbles, its folded runs and its
lines that stand alone, folded as the app's `entriesOf` folds them, with the
turn carried forward (`ThreadFold`, beside `TurnReader` in
`lib/src/transcripts/page_lead.dart`). The map also gives where each day
starts, by the server's local clock: the stretch, and its first item the
thread draws. Opening the thread at a stretch, or at a day, is `chat.page`
with that stretch's cursor.

A stretch is cut once, at the page edges the history reads then. After
that, each read cuts only what the transcripts gained, down to where they
were cut. Until that holds a page's worth of items it is the newest stretch,
with no cursor, read again as it grows. A page whose call still runs waits
uncut until the call ends, since a Codex call's line goes as its output
comes. So do the pages after it, each a stretch with its own cursor, read
again each time. Only the current transcript's calls hold the cut so, and a
call that twenty pages' worth of items came after never ends. The map is
kept across restarts, one file a chat in the server's
`maps/` (`lib/src/transcripts/chat_map.dart`), as links are. It is cut anew
when a transcript it was cut from goes or is written anew. It is also cut
anew when the threads' spans it left out differ, as when it was read before
the threads loaded. Each `chat.watch` brings a `map` event with what changed
since its stream began, from the first stretch that changed on. It comes
each time items, an Allow?'s line or a switch of transcript come.

`lib/src/chats/history_expiry.dart` tells each Claude chat when Claude
starts deleting its history (SPEC §9.1): the soonest of its transcripts'
last writes plus `cleanupPeriodDays`, which the server reads from
`~/.claude/settings.json` (30 days when unset or unreadable) at start and
whenever the file changes, and never writes. A transcript already gone
doesn't count, and Codex chats have no date. `chat.watch`'s `resync` holds
it, and a `historyExpiry` event follows each move: a setting changed at
once, a transcript written or deleted within 30 s, as the followed chats'
files are looked at again. Tests give the server a scratch `HOME`.

`chat.links(chatId)` is what the chat's Pages lists after its open pages
(S103; live.md, The chat's Pages), read from all its transcripts through
its agent's adapter (`lib/src/transcripts/chat_links.dart`): its artifacts,
as Claude's publishes tell them (`toolUseResult`'s `url`, `title`, `path`
and `seq`, its number among the address's publishes, the app's `v3`), or as
its messages or its calls' lines link one; then every link that went by,
once each by its address, the newest first. A link goes by only in a
message its agent ends a turn with (L142): its last words before your next
message or its turn's end (Claude's `turn_duration`, Codex's
`task_complete`), where the bubble links it (GitHub's flavour of Markdown,
none in code), or as a local address the flavour doesn't link
(`http://localhost:3000/`, a bare `localhost:5173`, read as http). Its
words between its calls, its calls, what they print or give back, words an
interrupt stopped, another agent's messages and yours list none; words of a
turn still under way list theirs once it ends.
Each carries its last time, the words of its latest Markdown link, and
whether it's local: localhost and *.localhost, 127.0.0.0/8, 0.0.0.0, ::1,
10/8, 172.16/12, 192.168/16, *.local and the tailnet's 100.64.0.0/10 and
*.ts.net (`from` stays null). Each transcript is read once, then only what
was added to it, and what its chat's transcripts told is kept in
`links/<chat>.json` in the server's folder, by its rule, written whole and
then put in place, so a restart reads on from where it was (a first read of
a long record is slow: about 10 s for 1.4 GB); one that can't be read, or
was kept by an earlier rule, is read anew from the record, which the
background read after a start does once for every chat. `chat.removeLink(chatId, url)`, in your voice
alone, keeps the address on the chat's row (`removedLinks`) with the
server's time, so neither app lists it, across restarts, until it goes by
again after that.

A chat's Pages door shows for its artifacts alone too (S113; pages/p2 A):
its rail row's `hasArtifacts` says whether its record holds one, from that
same reading. After a start, the rail reads every chat's record once in the
background, the most recently active first, one chat at a time, and each
chat made or brought in after it, and again as a chat's tail starts or
moves to another transcript, whose earlier lines a tail never tells, or
ends with its agent, whose last lines it may not have read (S171)
(`ChatList.readArtifacts`), so a kept reading reads only what was added;
then a row turns true, told as a `changed`, as its first artifact goes by
in its tail, read by the same rules (`tellsArtifact`), a queued message
not until it goes in. A listing reads no record. A stretch over 1 MiB is
read in an isolate, two at once at most with the background commands'
reads (S91's `readApart`). `chat.artifactPicture(chatId, url, dark)` is the
artifact's file, as the chat's listing names it last published, pictured by
the pages' Chromium (`PagePictures`), its folder served as the artifact's
own files are, light and dark at 1,280 by 800; kept in
`artifacts/<its address's path>/v<N>/` in the server's folder, taken the
first time it's asked for; null once its file has gone, and for one that
can't be pictured. `projects.artifacts(projectId)` is every artifact the
project's chats list, each with its `chatId`, the newest first, answered
from what the server keeps (S171; `ChatArtifacts`): each chat's artifacts
as the rail's reads above last read them, a chat never read read first, and
read again, that chat's alone, as its tail tells one. A chat's go with it,
out of the project it leaves and into the one it joins, and out as it's
deleted; an Undo of a Start fresh takes the fresh session's out as its tail
starts on the earlier one. A restart builds them once from what each chat's
reading kept. `projects.watchArtifacts(projectId)` sends a `snapshot` of
them at once, then a `changed` for each chat whose artifacts change, its
`chatId` with all of them in the project, none once it has none there; a
line that tells none sends nothing. The app follows it, never asking again
as a chat's line comes (S113 asked on every one, 12 to 55 times a minute in
a busy project, each reading every chat: a p95 of 66 s).

The same watch carries the project's pages (S173; `ProjectPages`), for the
fold of its others under a chat's Pages and for Projects' Pages count:
every page of the project its agent hasn't dropped, an archived chat's too,
each as a chat's model holds it (`PageService.standing`: its row, its
latest version, its thread and its notes with a reply you haven't read),
and the questions asked on them as a chat's model holds them
(`DecisionService.standing`). The snapshot has them in `pages` and
`questions`, in the order the pages were opened; then a `page` event tells
one as it moves, and a `question` one as a question does, before the page
that first lists it. A page its agent drops is told once more, its row
saying so, and leaves. A project's pages are read the first time a watch
asks for them, then kept as each page and question moves
(`PageService.moved`, `DecisionService.moved`), each told only when it
changed. The app counts them as it counts a chat's model's pages, with no
page's own view read.

The server keeps no queue for a live agent with nothing waiting (§9.6):
`agents.send` types the message at once with `terminal.send`, and with
`interrupt` presses the stop key first, with no wait. Claude Code queues
what arrives mid-turn, and the chat shows that queue from the transcript. A
send hc refuses, for a blocked agent or a launch still starting, fails as not
sent. While a message waits for the agent in the database (below, Pause and
resume), a new one waits after it. A tool's text in a chat item is cut at
4 KB, with `truncated` set.

Everything the server types into an agent, a send, a waiting message and
`/compact`, goes through one lane per agent (§22, One way in), in order: each
call is written to hc as it is asked for, never held back for hc's answer to
an earlier one, Interrupt and send's stop key included, and the lane counts
those hc hasn't answered. A send hc refuses was never typed, and starts no
turn to wait for; another send still waiting keeps its own.

### Context and compaction

Each row tells its agent's context (SPEC §22), from its transcripts:
`contextTokens`, Claude's last assistant line's `message.usage` (input, cache
creation and cache read tokens) or Codex's last `token_count`
(`last_token_usage.input_tokens`), or what a compaction after it left;
`contextWindow`, for Claude the `modelSettings.<model>.autoCompactWindow` of
`~/.claude/settings.json` for the model its last reading names, else the
file's top-level `autoCompactWindow`, else none, and for Codex its
`model_context_window`; `lastTurnEndedAt`; and `cacheWarmUntil`, an hour
after it, for Claude only. The server reads the settings again whenever the
file's size or modification time changes, and never writes or copies them.
`chat.watch`'s `resync` holds the same four, and a `context` event follows
each change. A compaction line tells `contextBefore` and `contextAfter`
(Codex's before is its last reading, its after unknown) and
`compactionCause`.

`lib/src/chats/compactions.dart` sends `/compact`. `chats.compact(chatId)`
sends it for you; `chats.setAutoCompact(chatId, on)` turns the idle rule on
or off for a chat, on by default for Claude and off for Codex. The rule
sends it 50 minutes after a turn's end when the context is over 150k tokens,
at most once per idle stretch, timed from each row's last turn's end, so a
restart times it again from the transcripts, and an overdue one fires at
once; an idle record in the stretch, from before the restart too, means it
ran, and so does a dropped attempt, which the table keeps as a row of its
own (`dropped`, at the stretch's start) that names no line. A Compact you
asked for that became ready while another `/compact` of its chat was going
in tries again once that one is done. Either goes in only when the agent's last turn has ended and
nothing waits: hc tells it idle or done, hc has answered all the lane typed,
Claude's own queue is empty, and the transcript ended a turn after the last
thing the server typed that starts one. Yours waits until then; the rule's
is dropped until the next idle stretch. Just before it goes in, the whole
rule is checked again. Before it goes in, the server records it in the
`compaction` table (chat, cause, time), and drops the record when it
doesn't go in after all. Claude's own compaction (`trigger: auto`) is the
full window's: the server's `/compact` always reads `manual`. Any other line
takes the cause of the newest record at or before it within 15 minutes;
without one, Claude's is yours, typed in the terminal, and Codex's, which
marks no trigger, is its own, the full window's. A page reads a Codex
compaction's before as the stream does, from the lines before it, past the
page's start too. A settings file that can't be read is named in the log,
never quoted. Each row's `compactsAt` is the rule's own answer, when it will
send `/compact`, and null whenever it won't: with no live agent, below the
threshold, with the rule off, or once it ran or was dropped in the stretch.

## Projects and notes

`lib/src/projects/` keeps the projects and their notes (SPEC §19). A folder
is its real path, `..` and links read. A chat in a git repository joins its
main repository's project, found by its common git directory, wherever
that is kept (`git rev-parse --git-common-dir`), and made at its main
worktree's top, so each worktree of it joins too; a chat in a clone of no
project's joins the project of the repository it was cloned from, a remote
of one naming the other's folder or a remote of it (S100), the earliest
project first, while a clone with a project of its own keeps it. A
project's remotes are read again once its repository's `config` changed,
and a project made of a folder in no repository counts once that folder
is a repository's top, keeping its git directory from then on (S106); a chat
outside git joins the project whose folder holds its own, the deepest;
else it makes one of its folder. A member always takes
its coordinator's. A project is named after its folder, and takes the
palette key the fewest projects hold, earliest of warm, green, purple,
blue, teal, whatever its name, and keeps it (L408). Two chats in one new
folder make one project. A chat from before projects gets its own when
the server starts, coordinators first. Each row tells its chat's
`projectId`, so the app builds the Overview from the rows it has.

New project (S106; agents.md, A project of your own) makes one before any
agent runs there. `projects.make(folder, name, color?)` takes a folder,
absolute or under `~` (the server's `HOME`): one a project holds already,
as a chat's start would find it, its repository's, a worktree's or a
clone's, answers that project as it is; any other becomes a project at its
repository's main worktree's top, or at itself outside git, named `name`,
the folder's when blank, in `color`, `#rrggbb` kept in lower case, or
none. Its palette is taken as a chat's start takes it, so an app from
before draws it. `projects.setColor(projectId, color)` gives one a colour
later. Both are the app's alone (SPEC §20, Only the app speaks for you).
`projects.folders()` offers the repositories Bring in finds with no
project yet, by its name and its folder, in Bring in's order, without
reading where the running ones run; a folder in no repository comes
through `projects.complete(typed)`, which answers the folders in what you
typed's own folder starting with its last part, by name, at most 30, a
`.` one only once that part starts with `.`, each written as you typed it.
`projects.watch()` sends every project, then each one made, by a chat's
start too, and each colour picked, to every device at once; its snapshot
is taken between two of them, in the queue that finds and makes projects.

Every call waits until the projects kept are read, as one that comes while
the server starts may. `projects.list()` gives the projects in the order
they were made, each with
its count of notes. `notes.list(projectId)` gives a project's notes, the
last updated first; `notes.save(note)` creates or overwrites one by its id,
a UUID v4 the app makes, the last save winning and its time the server's; a
note stays in its project. `notes.delete(id)` keeps the id, its words gone,
so a later save of it is refused as `gone` and the id never comes back.

### Pause and resume

`lib/src/chats/pauses.dart` pauses an agent (SPEC §21): `agents.pause(chatId,
now)` answers once the pause is under way, its refusals at once, and the
chat's row says `pausing` from the request until the agent is paused; a
pause that can't finish leaves the row as it was, and the server's log says
why. The pause waits for its turn's end (with `now`, presses the stop key
instead; Pause now joins a pause that waits, which then presses it),
compacts it when its context is over 150k (the compaction line's cause is
`pause`), after Pause now's interruption too, then marks the chat `pausing`
with its session, in its lane, as `/compact` would go in, and ends its
terminal; its end pauses the chat (`pausedAt`), never ends it. A message
typed before the mark sends the pause back to its turn's end; from the mark
on, nothing is typed. An agent with no session a minute after its terminal
started stops as Stop does, even while the pause waits for its turn. A
coordinator's pause refuses new starts from it, lets those it accepted end,
pauses its members, then itself; meanwhile another agent's message to one of
its team waits for that one's next resume and resumes nobody. After a week
without a turn, a chat's agents pause on their own, looked at every hour,
unless one is in a turn; a turn but the pause's own `/compact` ends it. A
restart finishes a pause it cut short, and a chat whose terminal hc no
longer has (WSL restarted) reads as paused when it had a session; one hc
kept finished then goes, as a pause's own end removes its terminal. A
chat's row takes only its own terminal, or one launching for it: a paused
chat reads paused whatever finished terminals of its label hc kept.

`agents.resume(chatId)` marks the chat `resuming`, which its row shows, and
relaunches its agent with its session in its folder; the mark goes when a
terminal joins the chat. Its revival is a bring-in's: a terminal that ends
while the row is written ends the chat, and a late one is a second, stopped.
A second Resume while it stands, or the server or its connection coming
back, replays it as a bring-in does: the terminal hc reports for the chat or
its session joins it, or the launch runs again. Resuming a coordinator
brings back only itself.

`agents.pauseAll(now)`, the handbrake (S95; shell.md), is refused while any
running agent is blocked, on an Allow? (a member's with its coordinator
too) or on its own dialog, its message naming each. Otherwise it marks each
running chat `inPauseAll`, which its row shows, and pauses every agent at
once, each as above, a coordinator beside its members rather than after
them, then answers. Its rows tell the steps: `pausing`, `compactingSince`
and `pausedAt`, and `sessionSince`, the first time its newest transcript
tells, for how long it ran. With `now`, each turn is interrupted, and a Pause all that waits
joins in. Another agent's message to a chat it holds waits and wakes
nobody, and a relaunch (§8.6) leaves such a chat to its resume.
`agents.resumeAll()`, which is also Pause all's Cancel, lets go of every
chat it holds at once, calls off each pause short of its mark, whose agent
runs on, and resumes every agent it stopped, a coordinator before its
members, each once its pause has ended, a restart's end of one marked
before it included; one that can't come back stays paused. It answers those
chats at once, for the app to reopen their panels. A chat's own resume lets
go of it once its agent is back.

Each Pause all, Resume all, and pause or resume of one chat (yours, an
auto-pause, a waking message's) is an operation on the chats' marks
(S161): it takes the mark of each chat it acts on, `pauseMarkBy`, owed
(`pauseMarkOwed`) until its step there ends, paused, back, called off or
failed for good, and acts only while it still owns it, so the latest wins:
an older Resume all leaves a chat a newer Pause all took, and a chat you
paused after Resume all brought it back stays paused. A restart takes up
only the steps still owed: each pause marked before it finishes first, a
Pause all's pause goes on for each chat still running, and each owed resume
comes back once its pause has ended, a coordinator before its members.

What comes for an agent that isn't ready waits in the `held_message` table:
a new chat's first message, or one hc refuses as still starting, which
takes its place as it is sent to an agent that never reported, so what comes
meanwhile waits behind it, whatever came since its refusal; a message
for a paused, pausing or resuming agent (`agents.sendToChat` resumes a
paused one for it); and yours naming paused members of the chat's team with
an `@`, which resumes each of them and waits until the first is ready, or
its chat ends. Yours wakes an ended chat, and an ended member it names, as
a paused one (S111): paused at its end, with a pause line there, on the
session it ran last, its newest transcript's whose file is there, else its
row's, on the model and effort its row keeps, and its finished terminal
goes from hc. Yours takes its place in the chat's line as it comes, so what
comes after it waits behind it while they wake, and goes in after it. An
ended chat with no such session refuses yours, saying so,
and an ended member with none is passed over; an archived chat, and
another agent's message, find an ended chat refused as before. They go in once each, in the order the server received them
(`seq`, after a restart too), each taking its place before its insert
lands: marked `going` before hc types one, `typed`
once hc answers, back to `waiting` on a refusal, and deleted once the
transcript holds it. Each transcript line takes one, in the order they were
typed, and the chat keeps the last that did (`heldLineId`, server only),
so a line read again, after a restart too, takes none. An enqueue in
Claude's queue takes one, and the chat keeps it (`heldDequeues`, server
only) until its dequeued line comes, which takes none, a restart between
them too. One
left going after a lost answer or a restart is settled once its agent is
idle 10 s after the server or its connection came back, its transcript read
back as far as the oldest one typed or going: one the transcript holds by
then goes, the rest wait again. `agents.cancel(chatId, messageId)` deletes
one not yet going. A chat's
resync lists them as queued items marked `held`, an `@`'s naming the member
it waits for (`toName`, `toChatId`), and `removedIds` tells when one goes.
Each pause is a row of `chat_pause`, so a chat's pages show its "Paused at"
and "Resumed at" lines (`paused`, `resumed`), a coordinator's its members'
too, after a restart as well; a server that starts writes the record a
failed write lost.

`agents.startFresh(chatId)`, Start fresh (S101; agents.md), starts a new
session in the same chat, its name, face, folder, role, model and effort
kept, from its role's instructions as its file holds them now (as it last
launched with them when the file can't be read). A live agent is marked
`freshing` and as a relaunch is (§8.6), with its session, and ends at once,
mid-turn too; its end launches the new session; a paused or ended chat's
launches from there, an ended one's keeping the session it ran last, as its
newest transcript has it, and what it ran on last, as detach reads them. Once its agent is in, a row of `chat_fresh` records it,
and its line (`startedFresh`) shows in its chat, and in its coordinator's
for a member, who stays in its team and whose coordinator is owed the
watch's line `<name> started fresh: it has its role's instructions alone`,
as your notes are. The chat keeps the session it left (`freshFrom`) until
its next Start fresh: `agents.undoFresh(chatId)` ends the fresh agent,
takes its line and its transcript's row away (`removedIds` tells the line's
going), and resumes that session, once. The CLI's `ruddr agent fresh
<name>` starts a coordinator's member fresh.

`agents.archive(chatId)` marks the chat `archivedAt`, a coordinator's
members with it, which their rows carry for the list's foot, and pauses
each running one as Pause does, a coordinator's members first.
`agents.reopen(chatId)` clears the marks and resumes each paused one, the
coordinator before its members, one whose pause is still under way once
it's paused. `chats.delete(chatId)` forgets the chat, a coordinator's
members first (`ChatDeletes`): each live agent ends, its session untouched;
its transcripts' rows, pauses, picks, Start freshes, held messages,
compactions, Allow? lines, units' lines and asks, a coordinator's units and
their files go, then its images, but those its decisions' and pages'
threads name, then its threads, and state blocks with their folders; the
list tells `removed`. Its row stays as its id's alone (`deletedAt`, with its
folder and project and nothing of yours), which no server reads, so no
later chat takes the id its kept decisions and pages name, as SQLite would
give a deleted newest row's to the next. Its decisions and pages stay with
the project, as do the times its state was opened, counts with no text, for
`ruddr savings`. An agent's process is refused.

## Pages

A page is an agent's HTML or Markdown file, put on its chat by `ruddr page
open` (`lib/src/decisions/pages.dart`; SPEC §25). Each version keeps the
file and what it loads; a Markdown file's also keeps the page the server
draws of it (`lib/src/pages/markdown_page.dart`), which the app opens:
the chat's Markdown look (GitHub's flavour, as flutter_markdown_plus
parses it) in both themes, at a reading width, its first heading its title.

One chat holds a page (navigation/p6 A). An open of it by another chat's
agent moves it there, and says so in both (S114): its thread gets a `move`
entry at the open's moment, naming the chat it left (`fromChatId`) and the
one it came to (`toChatId`), and keeping when the chat it left took it.
Its line comes into the chat it came to with the page's card, at the same
moment, and into the chat it left where its card stood there, at that
time, both chats' streams told; the card itself stands in that chat no
longer.
An open by the chat that holds it moves nothing and writes nothing.

Each version is pictured as it's opened or published, light and dark, its
top at 1,280 by 800, kept as `picture-light.webp` and `picture-dark.webp`
beside its `files/` (`lib/src/pages/page_pictures.dart`), and
`pages.picture` gives them to the app; a version from before is pictured
as it's first asked for. Headless Chromium takes them, the engine of the
app's WebView2: `CHROME_PATH`, else `chromium`, `chromium-browser` or
`google-chrome` on the service's `PATH`, else the snap's
`/snap/bin/chromium`. One browser per version, both themes, one version at
a time, within 30 s, stopped by its pid once done, its profile a folder
under your home removed after; nothing stays running between them. With
no Chromium, pages have no pictures, logged once.

`pages.style` and `pages.setStyle` keep the style of your lists of pages, a
list, pictures or a gallery, one for the desktop and one for the phone, in
`pages_style_choice`.

## Reviews

A review is a page of its chat of the review kind, with no file and no
versions, and a `review` row beside it (S115; SPEC §27, D15;
`lib/src/decisions/reviews.dart`). Ruddr's server reads it itself; no
other tool runs. `reviews.open(chatId)`, the chat's Review, opens the review
of the chat's branch against its repository's default branch (`origin`'s
HEAD, else `main` or `master`), once the branch has a commit beyond it, read
in the chat's own folder, where nothing is written; `ruddr review open
[<PR URL>]` opens it, or a PR's, on the agent's own chat, as
`review-<branch>` or `pr-<repository>-<number>`. Opening one that's open
brings it back or moves it, as a page's open does.

A PR is read through gh (`lib/src/github/github_client.dart`): its head,
base and commits; its code is fetched from its repository's clone URL,
`refs/pull/<n>/head` and its base branch, into the server's clone,
`reviews/github.com/<owner>/<repository>` in the data directory, one per
repository, gh giving git its credentials, with a worktree per review at
its head in the clone's `.ruddr/` (`ReviewWorktrees.prepareAt`).

Any local branch opens as a review too, from any chat, with nothing pushed
(S283; review.md, Any branch opens as a review, from any chat): `ruddr
review open --branch <name>` of the repository the CLI runs in, the folder
it sends, or of `--repo <path>`'s; `--repo` alone takes the branch checked
out at that path, a worktree's included. Its row is of the `local` source,
kept by its repository's common git folder and the branch, so the same call
brings it back, and moves it from another chat, as a PR's review moves.
Where the branch is checked out, it's read in that worktree, what isn't
committed there written in the server's store, as a chat's folder's is;
where it isn't, in the server's clone, `reviews/local/<key>/<repository>`,
which borrows the repository's objects through git's alternates, with a
worktree at its head in the clone's `.ruddr/`. Its base is where it leaves
`--base <ref>`, read again at each read, or its default branch, as a chat's
work's (L240); a call's `--base` replaces the one it had, and none keeps
it. Its branch's ref and its base's are followed, and its worktree's index
where it's checked out; nothing is written in the repository. Code's Work
lists it as `branch:<page>`, drawn as a chat's work.

`reviews.get(pageId)` streams the review: its files in git's order, each
with its status and its changes, a hunk each with three lines around it
and both ends' numbers on every line, generated code marked
(`lib/src/reviews/review_generated.dart`, S160); its commits, oldest
first. Each
added line names the commit that wrote it, by `git blame` over base..head,
and each removed line the commit after the last it was in, by blame in
reverse, so a commit's changes are the review's own it wrote lines in, its
lens. Then its state as it moves: your marks (`reviews.mark`, `markFile`,
`markCommit`), kept in `review_mark` by each change's id, a hash of its
file and its lines with the three around it, never their numbers, and for
two alike in those, as many lines above them as tell them apart, so a new
head keeps marked what it didn't touch, and no mark passes to a change
alike; the commits since the head you last looked at, none before
your first `reviews.seen`; your notes whose lines a later head changed;
and each file's and commit's group, Waiting on you, To review, Reviewed or
Generated.

Generated code stands apart, folded and not counted (S160), as the review's
first design's adapters set it apart. A file is generated by the patterns of the adapters
its repository's files switch on: Serverpod's `**/generated/**` and
`**/migrations/**` with a `.spy.yaml` model; build_runner's `*.g.dart`,
`*.freezed.dart`, `*.gr.dart`, `*.config.dart` and `*.mocks.dart` with a
part it generated; protobuf's `*.pb*.dart` with a `.proto`. Every
repository sets apart `pubspec.lock`, a `generated/` folder's files, a
`*.g.dart` and a `*.freezed.dart`. A `.review.yaml` at the head's top adds
patterns under `generated` and turns an adapter on or off under
`adapters`. A file whose first five lines carry its generator's header,
as Serverpod's client's "AUTOMATICALLY GENERATED CODE", is generated too.
Its diff is never read up front, nor blamed: the review lists its files
first (`git diff --raw`), sets the generated ones apart, and reads the
others' hunks alone. A generated file has one change, marked whole, keyed
by its paths and blobs as a change with no lines is, counting the lines it
removes and adds (numstat), its commits those that changed it (`git log
--name-only`); `reviews.generatedChange` reads its lines as its fold
opens. Its language's server is never asked about it: no tokens, symbols,
hover or definition, at either end; `reviews.lines` gives its text alone.
A generated file's row stands Generated whatever its marks; a commit's
row counts its changes outside generated code, and one of generated code
alone stands Generated until each of its changes is marked.

`reviews.work(projectId)` streams Code's Work (S130): a row for each chat's
work, each team's and each PR's review. Each project's rows are kept from
their first read, in memory and in `work_kept` (S159). A watch sends them
at once, the first after a restart too, then reads each again behind them,
four at a time, tells each that changed, and says `read` once done; a
project never read sends an empty snapshot, then its rows one by one.
Leaving a project stops its folders' follows and keeps its rows. A review's
row is counted from its diffs and your marks, never blamed, generated code
left out, as a chat's or a team's with no review is from numstat. A
folder's follow, as it starts, reads its rows again only when its index or
refs were written since their read began.

Notes on a review's lines are the page's (`pages.note`, Send notes,
Resolve): a note's `path` is its file and lines, as
`lib/src/sync_streams.dart:58-60`, its `address` the commit, and the
server keeps those lines' text there; its agent is given them with the
note, and answers with `ruddr note reply`. A branch's head is followed by a
watch on its ref and its base branch's (`lib/src/decisions/ref_follow.dart`,
as a project's main is), a PR's by reading it every minute with its ETag,
its head and base branch fetched when it changed; a new head adds a
`commit` entry to the page's thread, whose line, `Commit <sha> <subject>`,
comes into the chat, and a new head or base, as main taking some of the
review's commits, has every device told the review read again.

A review's code is read by its languages' servers over LSP (S116;
`lib/src/languages/`): one `LanguageServer` the review asks, whichever the
language, for a document's semantic tokens, its symbols, and a position's
definition, hover, usages and implementations, spoken to by `LspClient`,
JSON-RPC over the server's stdin and stdout. `Languages` maps a file's
extension to its server's command and initialization options: Dart's
`dart language-server --protocol=lsp` first, analyzing only the packages
of the files open;
another language is one entry more, and a file of none gets nothing.
Files and the reviews ask one pool of servers (`LanguageServers`, S161),
one for each language and worktree, started the first time it's needed
and kept warm whoever asked: a server stops once nothing was asked of it
for ten minutes, as a chat it alone served pauses, or as Pause all holds,
none starting while any chat is held by it, read from the chats' marks at
every change of a chat, its deletion included, and at a restart; closing a review or leaving
Files stops nothing. At most four run, the least recently used idle one
stopped beside a new one, never waited for; with every one busy the pool
goes one over, and an ask beyond that waits for the first to go idle. Each
is stopped by its pid, its shutdown and exit asked first, and one that
died starts again at the next need. Each server takes what it's told in
one queue (S172): its documents' opens, readings, keeps and closes, and
the folders it serves or leaves, one at a time, whatever their document,
so no document changes while another's ask is answered. They go in the
order they came, but an ask goes before the code reads, a file's tokens
and symbols, that haven't begun ahead of it, and only those: never before
an earlier ask or change, and a change never goes before a code read, as a
document's close before the read that opens it again. A reading of the
text its document holds already sends none and leaves it as it was. A
review's base is written only once a definition or a hover is asked there:
the base's files as git has them, by `git archive` into
`reviews/bases/<page>/<base>` in the data directory, with what the
language reads that git keeps none of, as Dart's
`.dart_tool/package_config.json`, taken from the head's folder, its roots
in the repository moved to the base's and every other named whole, so the
base's imports resolve to the base's files; that folder joins its
worktree's server's workspace then (`didChangeWorkspaceFolders`), and leaves
it as it goes. Nothing is written in the review's repository.
`reviews.code` gives a file's code as the app shows it: the tokens of the
lines its changes show at each end, as the app's highlight kinds, and each
change's enclosing symbol, the innermost holding its changed lines. It's
kept by the pool per folder, generation, path and blob, so a file shown
again is read from memory, until its folder moves (a new head, a file
written there through Files, or its package configuration, as Dart's
`pubspec.lock`, written). Until its base is written, a file's base lines
take the grammar's colours, and a removal's symbol is the head's where its
lines went.
Every text of a review's end, an ask's, a place's line, a fold's and a
code read's, comes from one store (`BlobTexts`, S172): each commit's blobs
listed once (`git ls-tree`), each blob's text read once
(`git cat-file --batch`, together with the others missing), then kept by
blob, the least recently asked going past 32 MB, so an ask reads no git
once its text was read. A review's files name their blobs at both ends
(`oldBlob`, `newBlob`; none for a binary file), and `reviews.texts` gives
their texts by blob, those the review holds, for the app to show a file's
lines before their colours: it waits for the review's read alone, never
for a language's server.
`reviews.definition` and `reviews.hover` ask a position of either end, and
so do `reviews.usages`, a declaration's usages, its own place left out
(`textDocument/references`), and `reviews.implementations`, a class's or a
method's (`textDocument/implementation`), by their paths, lines and
columns (S162). A definition or a hover with `ahead` is a read-ahead, as
Ctrl+hover's (S172): a newer one of the review cancels the one before it,
which answers none, never asked when it still waited for its server's
turn, else cancelled there (`$/cancelRequest`). With `commit`, a hover
asks a commit's file as History opens it (S440): its base at the commit's
first parent, a removed line's, and its head at the commit itself, the
text in the document at its path in the head's folder as it asks, as
`reviews.code` reads a commit's ends; `reviews.blame` with `commit` blames
the file at that commit, kept by its folder, commit and path, as no head
moves it. Files asks the same of a worktree's files as they stand
(`files.definition`, `files.hover`, `files.usages` and
`files.implementations`). Each place carries its line's text, whether the
review changes that line, added at the head or removed at the base, and
whether its file is generated, as S160 sets a file apart, a generated
file's change read from its diff. The review never asks about a generated
file, while Files does, as you edit there. Dart's server finds the usages
in files not open only in a package it resolves, its
`.dart_tool/package_config.json` written by `pub get`. A head folder the
review makes of its own, as a PR's worktree in the server's clone or a
unit's round, gets it as it's prepared: a language's entry names the
command that writes its configuration (`Configuring`), and Dart's,
`dart pub get --offline`, runs once at the package root of each file the
review changes, unless that root holds its configuration itself. Then the
head is put back as it was prepared, the PR's commit or the round's
patches, taken before the first run: every file git tracks or doesn't
ignore that the runs changed or removed is written back, and every one they
made is removed, so only what git ignores stays, which the server reads.
Nothing guesses where Pub writes. It uses no network, and a failure, or a
run past two minutes, is logged, the server answering from the files it
opens. A head that can't be put back isn't used: it's made again as
prepared, with nothing run there.
`reviews.lines` gives a file's lines at either end, as git holds them
there and never the working tree, a range past its end cut at it (S117):
the lines folded between two changes, or those around a definition, with
their tokens when its language has a server, and the base and head they
were read at. A path outside the repository, absolute or through `..`, or
a file that end doesn't hold, is refused, so a definition in the SDK keeps
its one line. A server's document holds one text at a time, so each read
of it, a file's code, lines, definition or hover, has it hold its own text
until it ends, one after another (`LanguageServer.reading`): a read at an
older head never gives a later one's its tokens. And since a server reads
every other file through the documents open, those in the head's folder
hold the head's text: a read at a base or head no longer the review's
never reaches its servers, a head's document is left holding the working
tree's text, as Files' are, and a new head gives each document open the
tree's text, or closes one it lacks (`LanguageServer.keep`), before the
next read, so a file's imports resolve to the head's. The service's unit names the Dart its install built it with as
`RUDDR_DART`, systemd's PATH having no SDK's; run from a shell, the server
takes `dart` on its PATH.

## Approvals

`lib/src/approvals/` holds the Allow? cards (SPEC §10). An agent's pending
approvals are read from its terminal: one per `ruddr.ask.<id>` the hook
set, and, for Claude only, its own dialog while hc reports it blocked on a
permission with no ask, 2 s after it blocked (hc names the action before the
hook's ask lands). A dialog's id is `dialog:<terminal>:<turn>`. A Codex
agent blocked on a permission needs you through its screen instead.

`approvals.answer` answers each at most once. Before hc's first snapshot
reaches the server, as while it starts, it fails as unavailable. The
request must exist: an answer to one that's gone is expired. Then the first answer writes the
reply, taken from the moment the write goes to hc (one whose reply is lost
may have landed, so only hc's refusal frees it, and it stays until hc's
label for it comes or the approval ends, as it does with its terminal),
and a later one gets
`alreadyAnswered` with the first. It is `done`
once the hook's ack names it, and `expired` when the hook gave up or the ask
is gone; an ask gone with no ack takes its unconfirmed reply with it. A dialog is answered with Enter or Esc, only while hc still reports
it blocked at its turn, and its answer goes in `ruddr.dialog.<turn>` before
the key, so a second answer to that turn finds it; the turn and the
terminal's chat are checked again after that write, right before the key,
and a dialog that moved on, or a terminal no longer this server's, gets no
key, its answer expired. The labels hold the
state, so a restarted server finds it again.

The server removes an ack once recorded (an answer's once Claude moved on
from it), a reply whose ask is gone, a dialog's answer once the turn
changed, and an ask the agent moved past, with its reply: once the agent has
been out of `blocked` for 2 s with no ack, the request expires, as when an
answer typed in Claude's TUI kills the hook.

The chat stream sends each card as `approval` and its end as
`approvalResolved`; Claude's own dialog brings its screen's text, and so does
`needsAttention`, for any other block.
