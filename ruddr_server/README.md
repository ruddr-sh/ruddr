# ruddr_server

Ruddr's server. It runs on the machine your agents run on: Linux, a Mac, or
Windows in WSL. The app, your phone and `ruddr`, the command your agents reach
you with, all talk to it. It's written in Dart, on Serverpod 4.2.0 with
SQLite.

## Install it from source

You need two tools:

- **Flutter,** at [the version our checks
  run](../.github/actions/setup/action.yml). Its Dart builds the server.
- **[cargo](https://rustup.rs),** to build iroh, which connects your phone from
  anywhere.

### Linux, and Windows in WSL

From this folder:

```sh
dart pub get
tool/build_iroh.sh         # about ten minutes, once
tool/install_service.sh
```

The last one builds the server and sets it up as a systemd service of your
own, with nothing to configure:

- It puts `ruddr` in `~/.local/bin`, and keeps the server and its data in
  `~/.local/share/ruddr`.
- It names what your machine still lacks, such as
  [herdr-core](https://herdr.dev/core), which runs the agents, or an agent's own
  CLI. It offers to install herdr-core, Claude Code and Codex with their makers'
  installers, and git, gh and Chromium from your system's packages.
- In a WSL without systemd, it offers to turn systemd on, and stops there.
  Restart WSL with `wsl.exe --shutdown` in Windows, which ends every program in
  it, and run the install again.

To update, `git pull` and run it again: your agents keep running.
`~/.local/share/ruddr/uninstall.sh` takes the server out and leaves your data.
One that Ruddr's app put in, or updated, runs it by itself a minute after you
uninstall the app.

### macOS

The Mac's app carries this server and sets it up, but only in a build signed
with an Apple Developer ID. Without one, install
[herdr-core](https://herdr.dev/core), then run the server by hand, from this
folder:

```sh
dart pub get
mkdir -p ~/.local/bin
(cd ../ruddr_client && dart compile exe bin/ruddr.dart -o ~/.local/bin/ruddr)
dart run bin/main.dart --apply-migrations
```

It serves while that terminal is open, and keeps its data in this folder. To
pair a phone with it, start it with a port for your Wi-Fi, and for Anywhere with
iroh's library ([below](#run-it-by-hand)).

Then build [the app](../ruddr_flutter/README.md), which finds the server by
itself.

## Run it by hand

From this folder:

```sh
dart run bin/main.dart --apply-migrations
```

A clean checkout needs `dart run`, which builds SQLite's library first: `dart
bin/main.dart` alone finds none.

The development run mode serves the API on 127.0.0.1 only, at the port it last
served on while that's free, else the first free one from 8740 to 8742 (see
*What it finds by itself*): `lib/src/loopback.dart` turns Serverpod's bind on
every interface into the loopback. Windows reaches it at that port on
`localhost`, as `http://localhost:8740`. `GET /readyz` answers 200 once the
server and its database are up. Its data folder is this one: the database is
`ruddr_dev.db`, next to `config/`. The server finds hc's core as the `hc` CLI
does (`HC_SOCKET`, else `$XDG_RUNTIME_DIR/herdr-core/<HC_SESSION>.sock`, else,
with no runtime folder, as on a Mac, `herdr-core/<HC_SESSION>/<HC_SESSION>.sock`
in `$XDG_STATE_HOME`, by default `~/.local/state`), and starts it when none
runs, but where `HC_SOCKET` names one (`hooks/start-core.sh`).

A server run by hand doesn't listen on your Wi-Fi unless you name a port for it,
so Pair a phone gives a QR with no way in. Name 8744, or another port where an
installed server runs here too, as it takes that one:

```sh
RUDDR_WIFI_PORT=8744 dart run bin/main.dart --apply-migrations
```

Anywhere needs that port, and iroh's library, which `tool/build_iroh.sh` builds
once, with cargo, and prints the path of:

```sh
RUDDR_IROH_LIBRARY="$(tool/build_iroh.sh)" RUDDR_WIFI_PORT=8744 \
  dart run bin/main.dart --apply-migrations
```

Every call takes a token: a paired app's, its scope `owner`, through Serverpod's
`requiredScopes` on the classes that are yours alone and `OwnerVoice.check` on
your calls in the others, or an agent's own `RUDDR_TOKEN`, which its `ruddr`
sends as each call's bearer, its scope `agent`. `ruddr.identify`,
`pairing.watch` and a claim with a code take none; from this machine alone,
neither do the open claim, `pairing.reset` and `ruddr.savings`: a loopback
socket with none of `X-Forwarded-For`, `X-Forwarded-Host` or `Forwarded`
(`fromThisMachine`), as `tailscale serve` adds the first two to each call it
forwards.

`--mode production` runs it as the service does, with `config/production.yaml`:
the same address, and `ruddr.db` in the system's data folder, whatever folder it
starts from.

## What it finds by itself

At each start, before anything else, the server finds what it needs of
this machine, once (`lib/src/machine/this_machine.dart`), and every
other part asks that:

- **Its data folder:** an installed server's is `$XDG_DATA_HOME/ruddr`, by
  default `~/.local/share/ruddr`, on Linux, and `~/Library/Application
  Support/Ruddr` on macOS (`../ruddr_client/lib/local_server.dart`). A
  development run's is the folder it runs from.
- **The port:** the first free one from 8740 to 8742, the one it served on last
  first, so a restart keeps the address each agent was given. It writes the one
  it serves on in its data folder's `port`, where the agents' CLI and the
  desktop app find it when no `RUDDR_SERVER` names one. An app that can't read
  the folder, as Windows' can't read WSL's, asks the three ports, and takes the
  one whose `ruddr.identify` answers `ruddr`.
- **Your login shell:** your own, as the system has it (`getent passwd` on
  Linux, `dscl` on macOS), else `SHELL`. Every agent and every land launches
  through it, as an interactive login shell, in its own form for bash, zsh and
  fish; any other goes through `/bin/bash`. Each agent's launch is given the
  server's address in `RUDDR_SERVER`, and the full paths of the agents' CLI and
  of hc in `RUDDR_CLI` and `RUDDR_HC`, which the hooks call. Where your profile
  leaves `ruddr` or `hc` off PATH, an alias or a function of its own aside, the
  launch adds its folder at PATH's end, never at its front. Its terminal keeps
  what it was given, as `ruddr.paths`; a server that starts with other paths, as
  on another port once its last is taken, relaunches each agent given the old at
  its next idle moment. A land is given none of them, the server's own
  environment's included, so its checks never see the server running.
- **The agents' CLI:** `~/.local/bin/ruddr`, where the install puts it.
- **Each tool:** hc, each agent's command (`claude`, `codex`, `agy` and `grok`),
  git, gh, orca, Chromium (or Chrome), dart and openssl, each by its full path:
  on your login shell's PATH, as an interactive login shell has it, the way
  agents launch; then in the usual places, `~/.local/bin`, Homebrew's
  (`/opt/homebrew/bin`, `/usr/local/bin`) on macOS, Linuxbrew's and snap's on
  Linux, and the system's own; then on the server's own PATH; then, on macOS, as
  an app in Applications.
- **Each language's server,** for Files' and reviews' definitions, hovers and
  colours, found as a tool is, `~/go/bin` and `~/.cargo/bin` looked in too:
  Dart's, by the dart found; Serverpod's `serverpod` for its model files;
  `yaml-language-server`, `vscode-json-language-server`,
  `typescript-language-server` (TypeScript and JavaScript),
  `pyright-langserver`, `gopls`, `rust-analyzer`, `clangd` (C, C++ and
  Objective-C), `sourcekit-lsp` and `bash-language-server`. One that isn't
  installed is left out quietly. Each starts with the PATH it was looked for on,
  so one that's a Node script finds `node` as your login shell does.

What it can't find, it names once in its log (`machine: …`) and in what the
app reads of the machine (`Machine.missing`), each with what that turns off.
A missing tool turns off only what needs it.

None of it needs setting. Where it finds something wrong, `settings.yaml` in
the data folder holds overrides alone, `~/` read as your home. A port you name
is one nothing else has: an installed server takes one of 8740 to 8742, 8743 for
the proxy and 8744 for your Wi-Fi, unless you name others.

```yaml
port: 8741
proxyPort: 8745 # for localhost links on Android, below
wifiPort: 8744 # where a phone on your Wi-Fi reaches it
name: Studio # what your phone calls this machine
cloud: https://api.ruddr.sh/ # where it signs in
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
`RUDDR_PROXY_PORT` for the proxy's, `RUDDR_WIFI_PORT` for the Wi-Fi's,
`RUDDR_CLOUD` for the cloud's address, `RUDDR_SHELL` for the shell, `RUDDR_CLI`
for the CLI, and `RUDDR_<TOOL>` for a tool, such as `RUDDR_GH` or `RUDDR_DART`,
which the service's unit sets, and Chromium's `CHROME_PATH` too.

**A localhost link, opened on Android,** goes through the server's proxy, which
an installed server runs on 127.0.0.1:8743 and a development run only where
`proxyPort` or `RUDDR_PROXY_PORT` names a port. The app's web view sends its
requests for localhost there, so a dev server here answers it with the page's
own address. Tailscale forwards it on the tailnet once you run `tailscale serve
--bg --tcp=8743 tcp://127.0.0.1:8743`, on Windows when the server is in WSL.
Only a paired app's token gets through, and only to this machine's localhost,
never 8741 or 8742.

## Run as a service

`ruddr-server.service` is a systemd user unit: the server built for production
(`--mode production`, `config/production.yaml`), on 127.0.0.1 at a free port
from 8740 to 8742, trying its last port first, with its migrations applied at
each start and restarted when it fails. The install asks systemd to keep it
running with no session of yours open (`loginctl enable-linger`), and says if
that fails. It gets the environment systemd gives it, never a shell's, and
reconnects to hc's core with backoff, so the two start in any order.

**In WSL, the server also keeps WSL up.** WSL stops 15 seconds after the last
`wsl.exe` on Windows ends, whatever still runs in it, services and lingering
included. So the server runs one of its own, with no window, that only waits:
`bash -c '…' ruddr-keeps-wsl-up` among your processes. It ends with the server.

Ruddr installs from its bundle, which needs no Dart or checkout where it goes.
`FOLDER` and `BACKUP` are yours to name:

```sh
tool/build_bundle.sh FOLDER          # or a file, as ruddr.tar.gz
FOLDER/install.sh                    # or install.sh with a folder or a file
~/.local/share/ruddr/uninstall.sh    # stop and remove it; your data stays
~/.local/share/ruddr/restore.sh BACKUP.tar.gz    # put a backup in place
```

A bundle holds the compiled server (`bundle/`), the agents' CLI (`ruddr`),
`config/` (`production.yaml` and `models.yaml`), `migrations/`, `hooks/`, Grok's
reader (`grok/`), the roles Ruddr ships (`roles/`), and `install.sh`,
`uninstall.sh` and `restore.sh`. Cursor's SDK, which that reader runs on, isn't
in it: its licence lets nobody else hand out copies, so the server fetches it
from npm's registry, on a machine that has Grok. When the checkout has a git
history, `config/changes.json` holds the build and changes baked from it;
`team.yaml` is included when the checkout has one. `NOTICES` holds the
copyright and licence of all of it that others wrote, Serverpod's with where
its source is. An archive holds the same in a folder named `ruddr`.
`build_bundle.sh` builds it beside where it goes and moves it there whole.

The server in it carries iroh's library beside it, which Anywhere's endpoint
loads. Build that first with `tool/build_iroh.sh`, once for each
iroh_quic version the lock pins. It needs cargo, and builds from the pinned
source into `~/.cache/ruddr/iroh/` (`~/Library/Caches/ruddr/iroh/` on a Mac).
A bundle takes the library from there alone, never iroh_quic's download.

Before it changes anything, `install.sh` makes sure of what the machine
needs, asking you first:

- **WSL without systemd,** which the service runs on: it offers to write `[boot]
  systemd=true` in `/etc/wsl.conf`, which takes sudo, and stops either way, with
  nothing else changed. WSL then needs a restart (`wsl.exe --shutdown` in
  Windows), which ends every program in it, so it never restarts WSL itself.
- **The tools,** as the server finds them at each start: the bundle's server run
  as its check (`bundle/bin/main --check`) names each one missing with what that
  turns off. Six are offered, one at a time: hc, Claude and Codex by their own
  scripts, and git, gh and Chromium from the system's packages, which takes sudo
  and says so. The install goes on without any you decline.
- **hc's core:** when nothing answers on its socket, `hc server start` runs in a
  login shell of yours with a clean environment, so an install run from an
  agent's session passes none of its variables to the core.

It ends with what's still missing, each with what it turns off, and with its
installer when it's one of the six. With no terminal to ask in, nothing is
offered, and that list is all it says.

From a checkout, the developer's way does both:

```sh
tool/install_service.sh   # build a bundle into build/bundle and install it
tool/remove_service.sh    # run this checkout's uninstall.sh
```

Only you run these: an agent never does. Run an install again with a newer
bundle to update in place: the agents running keep running, and the server
reconnects to them. An install copies the bundle's files into `build.new/`
beside the running service first, and stops the service only to swap the new set
in, then starts it. A failed copy or swap leaves the service as it was, the old
server running again, and says so. When what ran can't all be put back, it
starts nothing and says so, and the next start or install puts back the rest.
systemd can't run a program whose path holds a quote, a backslash or a control
character, so `install.sh` refuses such a folder before changing anything.

An update is done once the new server's whole start has gone through and it
answers, and until then the one before can come back whole, with your data:

- What the install replaced waits in `build.old/`, and the new server copies the
  database to `ruddr.db.way-back` before it migrates it. With no room for that
  copy, the install stops before it changes anything. When a migration fails,
  the server puts the copy back itself and ends, as the one in the Mac app does.
- The install waits up to 2 minutes for the new server to answer. If the server
  ends or doesn't answer in that time, the install puts everything back, starts
  the server from before, says why, and fails.
- Once the new server answers, `build.old/` goes. The copy stays as
  `ruddr.db.before-update` until the next update, one at most.
- An install cut short, by a restart of the machine too, is taken up at the
  service's next start, or by the next install. Either puts the whole old set
  back, or keeps the whole new one if its server had answered.

The service runs from its own folder, `$XDG_DATA_HOME/ruddr` (by default
`~/.local/share/ruddr`), the one the server finds as its data folder; when
the install's shell sets `XDG_DATA_HOME`, which systemd doesn't, the unit
names it, and `RUDDR_DART` too, which `install_service.sh` sets to the Dart
it built with. In that folder are the server in `bundle/`, `config/`,
`migrations/` and `hooks/`, the `uninstall.sh`, and what is yours, which
reinstalls and removal keep: the database, `ruddr.db`, and its copy from before
the last update, `ruddr.db.before-update`, the roles, `roles/`,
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
it out. Its log is the journal: `journalctl --user-unit=ruddr-server`.
`systemctl --user status ruddr-server` shows how it runs.

## Backups

The installed server backs up its own data every hour
(`lib/src/backups/backups.dart`): a consistent copy of `ruddr.db`, through
SQLite's online backup and checked with `PRAGMA integrity_check`, and what only
Ruddr holds in its folder: `decisions/`, `pages/`, `units/`, `state/`,
`images/`, `threads/`, `artifacts/`, `links/`, `roles/` and `roles.shipped`,
`teams/`, `team.yaml`, `after-land/`, `settings.yaml`, `star.json`, `config/`
and `logins/`, the login files of your subscriptions besides Main. What git or a
build brings back stays out: `reviews/`, `bundle/`, `hooks/`, `migrations/`,
`maps/`, `work/`, `call-times/` and `frame-times/`.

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
the journal, as `backups: …`. The server's stop cuts one under way at once,
whichever step it's at, and leaves nothing of it in that folder: the next
start takes it, and clears what it left in `backup.new/`. A development run
backs up nothing.

To put one back, run the `restore.sh` in the data folder with it: it
restores into the folder it's in. It copies it there, checks and unpacks it
first, stops the
service, sets aside what it replaces in `before-restore-<UTC time>/`, puts
the backup in place, and starts the service again; a swap that fails is
undone, move by move. What it set aside stays for you to remove. Around it,
as `restore.sh --help` says: Pause all first; after it, resume your agents,
as each resume gives its agent a token the restored data knows; and Bring
in the sessions newer than the backup, whose chats it doesn't hold. No
agent restores: there's no `ruddr` call for it.

## Generate and migrate

Use the project's own CLI, never a global `serverpod`:

```sh
dart run serverpod_cli --no-analytics generate
dart run serverpod_cli --no-analytics create-migration
```

Never edit `lib/src/generated/`, `test/integration/test_tools/` or
`../ruddr_client/lib/src/protocol/`: `generate` rewrites them.

A new database is made from the newest migration, the last by its name. When
`main` took one since you made yours, never merge the two by hand: delete
yours and make it again. `dart run tool/generated_check.dart`, from the
repository's root, says when the newest isn't what the models give.

## Test

```sh
dart test -x here
```

On Linux, this runs all but the tests that need the very machine Ruddr is made
on, which `dart test` runs too. The whole suite runs on Linux alone, as the
tests that start a server find its ports through `/proc`. Tests take free ports,
never 8080 to 8082 or 8740 to 8742.

The tests of Grok's reader (`test/grok`) read Grok's sessions through
Cursor's own SDK, by the Node reader beside the server (`grok/reader.mjs`).
They fetch the SDK from npm's registry themselves, as the server does: what
`grok/package-lock.json` locks, into `~/.cache/ruddr/grok-sdk`, once until the
lock changes, for all your checkouts. It takes no npm, and
`dart run tool/grok_sdk.dart` does it alone. When it can't come, those tests
fail, saying why. They run the reader on Grok's own Node, the newest runtime's
in your `~/.grok`; where there's none they fail too, never skip.

A test that starts the server as a process, here or in the app's `--tags server`
tests, runs one executable, which `tool/test_server.sh` builds with `dart build
cli` into `.dart_tool/test_server/`, through the repository's
`tool/test_build.sh`, which builds the agents' CLI for ruddr_client's tests the
same way, in that package's `.dart_tool/test_server/`. The server and its tests'
fixtures of a whole server are one program, compiled once: a new fixture is a
line in `test/fixtures/servers.dart`. The build is reused until
`lib/`, `bin/`, the entry point, the dependencies or the Dart that compiles
change, and test files running at once take turns under a lock, the server's
spawner under one of its own, as a test's first git run waits for it. Each one
reads the sources and the Dart once its turn comes, and a build whose sources or
Dart changed while it compiled is thrown away and built again. Every start and
restart of a build renews its mark, and a build goes once no test started it for
an hour. The first start after a change pays for the build, about 45 s; later
ones start in about a second. Each server binds a port of the system's choosing
(port 0), and the test reads the port from that process's own sockets in
`/proc`, so another test's server can never answer for it. A restart asks for
the same port again and checks the server got it.

`dart test -P service` runs the tests tagged `service`: the install script
built for real into scratch folders with fakes for `systemctl` and
`loginctl`, and the unit's command run as systemd would start it, on a free
port. The scripts' own tests use fakes for `dart`, `systemctl` and
`loginctl` and check the unit with an offline `systemd-analyze verify`;
the install's checks have stand-ins for the server's check, the
installers, `sudo`, the package managers, hc, `wsl.exe` and the login
shell. Nothing reaches your systemd, your login, your packages or your hc
core.

`dart test -P hc` also runs the tests tagged `hc`, which start a scratch hc core
of their own (the package's `ScratchCore`, `package:hc_client/testing.dart`):
their own `HC_SESSION` and XDG folders, a clean environment, and `hc server
stop` at the end. `HC_BIN` names the `hc` to use. They never touch yours. On
GitHub, each change to the server runs them, on the version `config/hc.txt`
names (`tool/ci/hc.sh`).

## hc

The server speaks to hc's core through the open-source
[`hc_client`](https://pub.dev/packages/hc_client) package: one connection to an
existing core, never starting one, its JSON-RPC calls, and a mirror of the
terminals labelled `app=ruddr`, rebuilt from a fresh snapshot at every reconnect
and core restart. The server scopes it to those terminals (`lib/server.dart`);
the package's defaults are every terminal, from any core. A change to the client
is a release of the package, which the server takes by its version. The tests'
fakes are the package's too (`package:hc_client/testing.dart`), through
`test/hc/support/fake_core.dart`, whose `terminalRecord` labels a terminal
`app=ruddr` unless told otherwise.

## Where things are

Each folder of `lib/src`, its rules in its files' own comments. The SPEC, the
design docs and the probes those comments name are private: the code and its
tests show what they rule.

| Folder | What it does |
| --- | --- |
| [`agents/`](lib/src/agents) | Starts and follows each chat's agent, and sends it messages. |
| [`transcripts/`](lib/src/transcripts) | Reads agents' sessions and turns them into chat history. |
| [`chats/`](lib/src/chats) | Builds chat lists, messages and the models the app watches. |
| [`claude/`](lib/src/claude), [`codex/`](lib/src/codex), [`grok/`](lib/src/grok), [`antigravity/`](lib/src/antigravity) | What's each agent's own: how it starts, what it's told and how its sessions are read. |
| [`team/`](lib/src/team) | Starts team members and carries messages between them. |
| [`roles/`](lib/src/roles) | Reads the roles and team templates agents can start in. |
| [`units/`](lib/src/units) | Keeps the team's units, reviews and lands. |
| [`approvals/`](lib/src/approvals) | Carries agents' requests for permission and their answers. |
| [`decisions/`](lib/src/decisions) | Keeps decisions and carries their answers and notes. |
| [`pages/`](lib/src/pages) | Serves pages and prepares their Markdown and pictures. |
| [`threads/`](lib/src/threads) | Keeps threads on chats, pages and code. |
| [`state/`](lib/src/state) | Keeps a chat's state, its changes and what has been read. |
| [`rows/`](lib/src/rows) | Keeps a project's rules and their progress as rows. |
| [`projects/`](lib/src/projects) | Keeps projects, their folders and their notes. |
| [`files/`](lib/src/files) | Reads and searches a project's files and code. |
| [`reviews/`](lib/src/reviews) | Reads code reviews, their files and changes. |
| [`github/`](lib/src/github) | Makes and keeps track of GitHub API requests. |
| [`languages/`](lib/src/languages) | Runs language servers for code in Files and reviews. |
| [`terminals/`](lib/src/terminals) | Starts and follows the terminals opened from a chat. |
| [`calls/`](lib/src/calls) | Tells the app when something needs your attention. |
| [`changes/`](lib/src/changes) | Reads the server build's version and changes. |
| [`account/`](lib/src/account) | Manages the machine's Ruddr account and plan. |
| [`pairing/`](lib/src/pairing) | Connects devices to this machine. |
| [`machine/`](lib/src/machine) | Finds the machine's tools, settings and services. |
| [`backups/`](lib/src/backups) | Backs up the server's data. |
| [`starts/`](lib/src/starts) | Starts the server's short-running commands. |
| [`timing/`](lib/src/timing) | Records how long server calls take. |
