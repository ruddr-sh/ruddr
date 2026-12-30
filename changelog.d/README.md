# Changelog.d

This directory contains individual changelog files that each unit adds as it lands, for the app's What's new and its Changes timeline, which the builds bake from them. Files must be named like `<timestamp_yyyyMMddHHmmss>-<unit>.md`, the unit as its brief names it, such as `L82` or `S89`. And the content must contain a simple list of changes, as if they were changelog entries. Just the list of changes, with no additional description, since the unit's brief and its commit already contain any extra details.

Example:

```
20261112190638-L81.md
```

Content:

```markdown
- feat: The chat list follows when a chat last had something for you.
- fix: Find says when it finds nothing.
```

The files stay here until the install that brings them collects them into `CHANGELOG.md` (see [Collecting](#collecting)). What people outside get is a release, with lines of its own (see [Cutting a release](#cutting-a-release)).

## Why use a separate directory for changelog entries?

The main reason is to keep a message for the owner apart from the commits, since not every commit deserves an entry, without the conflicts that would arise on a single changelog file from entries added in concurrent units.

## Adding an entry

As the unit is done, run from the repository root:

```bash
dart run tool/changelog.dart add --unit L82 --entry 'feat: A chat can be pinned.' --entry 'fix: Find says when it finds nothing.'
```

The script creates the file with the current UTC timestamp. Running it again for the same unit appends to the existing file. Without `--entry` in a terminal, it asks for the entries instead, and for the unit without `--unit`. Put the file in the unit's patch, with the rest of its changes; the coordinator lands it with them.

Creating the file by hand is also fine, as long as it follows the rules below.

### Entries for one system

When what changed shows on one system alone, whatever file holds it, say so with `--only`:

```bash
dart run tool/changelog.dart add --unit L82 --only phone --entry 'fix: A long name wraps on the phone.'
```

It takes `phone`, `desktop` (Windows, Mac and Linux), `windows`, `mac` or `linux`, marks each entry it adds, and that entry shows there alone. In the file, the mark is a comment at the entry's end, on its last line when it's wrapped:

```markdown
- fix: A long name wraps on the phone. <!-- on phone -->
```

By hand, a Mac's is `<!-- on macOS -->`; the rest are as in the command. `check` refuses any other.

An entry with no mark shows where its commit's files say: on one system when all the app's files it changed are that system's own, such as `ruddr_flutter/lib/src/phone/`, and everywhere otherwise. So a phone's change in a file every system ships, as most are, needs the mark. An entry that names one system but shows on others too, such as one about pairing a phone from your desktop, takes none.

### Entry rules

- One entry per line, as a list item: `- <type>: <Description>`.
- `<type>` is one of `feat`, `fix`, `perf`, `refactor`, `docs` or `chore`. The other commit types (`build`, `ci`, `revert`, `style` and `test`) are always internal and are rejected.
- The description starts with an uppercase letter. Prefix breaking changes with `BREAKING.`, e.g. `- feat: BREAKING. The server needs macOS 14.`.
- Indented lines continue the previous entry.

To check the files, run `dart run tool/changelog.dart check`; every unit's validation runs it.

### Writing style

- Say what is so now, for the person who uses Ruddr or an agent that does, in a single sentence ending with a period. Avoid subjective or promotional wording (e.g. "great", "amazing", "much better") and implementation details that neither sees.
- Put the thing first, in the present tense: "Find says when it finds nothing." An entry needn't begin with "Adds" or "Fixes", as its type says so.
- Describe one change per entry. Split unrelated changes into separate entries.
- Wrap code identifiers, commands, files and options in backticks, e.g. `ruddr decision open`, `RUDDR_TOKEN`, `--blocking`.

For example:

```markdown
- feat: The chat list follows when a chat last had something for you, so a working agent's lines move no row.
- fix: The window stays active when a page takes a click.
- perf: Working avatars stand still while the window isn't focused.
- feat: An agent takes back a page or a question it opened by mistake, with `ruddr page drop` and `ruddr decision withdraw`.
```

### Noticed and internal changes

The changelog is for the owner using the app and for an agent using `ruddr`, so only changes one of them notices get an entry. A change is noticed when it changes either:

- What the owner sees and does in the app, on Windows or the phone: its screens, their words, their motion, what a click or a key does, what it keeps, and how fast and how smoothly it runs.
- What an agent meets in its session: the `ruddr` commands and their options, replies and errors, the skills, hooks and settings Ruddr gives it, and what reaches it from the owner.

Everything else is internal. A unit with only internal changes does not add a file, and a unit that mixes both only lists the noticed ones. Internal changes include:

- Build, test, formatting and revert changes (the `build`, `ci`, `test`, `style` and `revert` types).
- Fixes and improvements to the repository's own tooling only, such as `tool`, the team's skill and scripts in `.agents`, and the test infrastructure.
- The design pages and the documents only, such as `design`, `docs`, the briefs and doc comments.
- A server change no one meets until a later unit uses it, such as a field only the app reads: its entry comes with the unit that shows it.
- Refactors and dependency updates that change neither what the owner sees nor what an agent meets.
- Fixes to changes that did not land yet. Update the original entry instead, if needed.

When in doubt, anything the owner or an agent could notice after a Reopen is noticed.

## Previewing the pending changelog

```bash
dart run tool/changelog.dart preview
```

Prints the pending entries, the oldest first.

## Baking the entries into a build

```bash
dart run tool/changelog.dart bake --for app --out build/changes.json
```

Prints the entries of the app (`--for app`, those whose file landed in a commit that touched `ruddr_flutter`) or of the server (`--for server`, `ruddr_server` or `ruddr_client`) as JSON, the newest landing first: those `CHANGELOG.md`'s versions hold and the pending files'. Each has its `file`, `unit`, `type` and `text`, the `commit` that added its file and its time `at`, both null for a file not committed yet (a version's entry whose landing isn't in this repository's history is left out), `only`, where it shows alone: the entry's own mark (see [Entries for one system](#entries-for-one-system)), or with none `phone`, `windows`, `macOS` or `linux` when that commit changed what that platform alone ships, else null (`phone` is Android's and the iPhone's), and its `version`, the one of `CHANGELOG.md` that holds it, null while pending. A collected entry names its file after it, so the bake finds its landing in the history as it does a pending file's. A server unit's entry bakes once, for the server, even when its commit changed the client the app uses too: the server's install is what brings it. A file added on its own, after its change landed, stands for that landing when its name's time is the second that landing's commit was made, and so does a version's entry whose file no commit here added. The builds bundle it for What's new and the Changes timeline. A release's lines aren't in it, since an install has each change already; a release's own build bakes with `--release` (see [Baking a release](#baking-a-release)).

## Collecting

Every install is a version (changelog/p4 D). Before an install builds, the pending entries are collected into `CHANGELOG.md` as the next version:

```bash
dart run tool/changelog.dart collect
```

It takes the next version by semantic versioning from the version on top of `CHANGELOG.md` and the pending entries: a `feat` bumps the minor, fixes alone the patch, and a `BREAKING.` entry the major, or the minor while under 1.0.0; with no version yet, it is 0.1.0. Once a release is cut, it counts towards the next one instead: the number semver gives every change since the last release, and which install since then it is, so `1.1.0-14` is the fourteenth. The count goes on as the number rises, `1.0.1-3` then `1.1.0-4`. `--version <version>` names it instead. It adds a `## <version>` section with the pending entries to the top of `CHANGELOG.md`, its heading followed by the commit it is installed from as a comment of its first 8 characters, `<!-- at 1a2b3c4d -->`, HEAD's unless `--at <commit>` names another (L309: the last release is the newest version, which names the commit it was installed from), each entry on one line, its mark kept, naming its file as a comment, `- fix: Find says when it finds nothing. <!-- 20261112190638-L81.md -->`, deletes the entry files, and prints the version and the build number as `0.2.0+1212`. The build number counts the commits in the history of the commit it is installed from, raised by `tool/build_offset`'s number when that commit's tree holds the file. The install passes them to the build, as `flutter build … --build-name 0.2.0 --build-number 1212`, and leaves `ruddr_flutter/pubspec.yaml` as it is: a fold that touches only `changelog.d/` and `CHANGELOG.md` checks no part of the app in the land queue. The pubspec keeps the version the rebuild stamped, the base of a build run from the tree. The script refuses to run if any entry file is invalid, if there is none, or if the version already has a section, so nothing is lost or left behind. An install that brings no entry takes no version, though its build number still moves.

The install runs it through `release`, in the tree at the commit it builds (L334):

```bash
dart run tool/changelog.dart release --at <commit>
```

With pending entries, it collects them as `collect --at <commit>` does, naming that commit, and says on stderr that it folded them, for the install to land `CHANGELOG.md` and `changelog.d/` as `chore: Ruddr <version>`. With none, it keeps the newest version and says so. Either way its one line on stdout is the version and the build number to build with, as `0.2.0+1212`, or `1.1.0-14+2431` once a release is cut.

A build takes the version whole, in `--build-name` and in `--dart-define=RUDDR_VERSION=`, but for a Mac's and an iPhone's: Flutter keeps only the digits and dots of a `--build-name` for Apple's systems, which would make `1.1.0-14` into `1.1.014`. Give those `--build-name 1.1.0`, the version up to its `-`, and the whole in `RUDDR_VERSION`.

## Cutting a release

A release is what people outside get, once the owner approves it (first-release/c1). It's cut from a commit an install already runs, with nothing pending.

1. **Write its lines** in a file, one entry a line by the [entry rules](#entry-rules), in the order people read them: what matters to those who use Ruddr, as many as that takes. A line may end in either comment, or both:
   - `<!-- on desktop -->`, where it shows alone: `desktop`, `phone`, `windows`, `macOS` or `linux`. A line about keys is the desktop's; the phone counts it under the rest.
   - `<!-- tells 20270104100000-L80.md, 20270105100000-S89.md#2 -->`, the changes it tells, each by its entry's file, with its place in the file where that holds several, the first `#1`. The rest leaves them out.
2. **Cut it:**

   ```bash
   dart run tool/changelog.dart cut --at <commit> --lines <file>
   ```

   It writes the release's section on top of `CHANGELOG.md`, over the installs so far, which stay: `## 1.1.0`, `<!-- at 1a2b3c4d -->`, the commit it's cut from, `<!-- released 2027-01-19T14:20:00Z -->`, which is what makes it a release, and its lines. The version follows from every change since the last release, a `feat` the minor, fixes alone the patch, and `BREAKING.` the major, or the minor while under 1.0.0. `--version <version>` names it by hand, as the first release needs, with nothing to count from. Its one line on stdout is the version and that commit's build number, as `1.1.0+2431`.

   It refuses, changing nothing: while an entry is pending; at a commit that doesn't hold every install since the last release; with no line, or one that isn't an entry; for a change no install since the last release brought, or that two lines tell; and for a version that isn't after the newest.
3. **Land `CHANGELOG.md`** as `chore: Ruddr 1.1.0`. The release is built from that commit, and takes its build number, `dart run tool/changelog.dart number --at <that commit>`, which the server's bundle bakes too.
4. **Walk it,** on that commit, which the release is built from, with nothing else landing until step 6 is done: a day with it on every system it runs on:

   ```bash
   gh workflow run walks.yml --ref main
   ```

   The run's page says first what was walked, which has to be `main` as it is, then whether it holds, and each step of it in a table, a column a system. A step that failed has its picture's name there. The run makes packages of its own for it, on GitHub's machines (`ruddr_flutter/README.md`, *Its walks*).

   With GitHub's machines off, walk it on ours, and say with the draft which system was walked and how.
5. **Print what each place shows:**

   ```bash
   dart run tool/changelog.dart notes --version 1.1.0 --for github
   ```

   `github` has the lines, then the rest by kind, folded. `google-play` and `app-store` have the lines the phone shows, in order and in plain text, as many whole ones as fit 500 and 4,000 characters; what doesn't fit is named on stderr, and it refuses when not even the first does.
6. **Put it out,** once it holds, with nothing else landing until `release.yml`'s run is done:

   ```bash
   gh workflow run ci.yml --ref main   # every check, on that commit
   # Once they passed: Linux's app and Windows' package, and the Mac's.
   gh workflow run release.yml --ref main -f version=1.1.0
   ruddr_server/tool/build_iroh.sh     # on the Mac, once for each version of iroh
   RUDDR_RELEASE=1.1.0 ruddr_flutter/macos/release.sh <folder>
   tool/release.sh --run <id> --mac <folder> --key <key> --mac-key <key> <folder>
   tool/release.sh --publish 1.1.0     # once the owner approves the draft
   ```

   Each build is given the version it's for: it carries the releases' changes alone, and is refused when the changelog's newest release is another. The first call of `tool/release.sh` takes what `release.yml`'s run `<id>` built and what `macos/release.sh` made on a Mac, refuses files of two commits or of another version, signs Linux's with the first key and the Mac's next version with the second, in the feed it writes, `appcast.xml`, and puts Linux's and the Mac's in a draft of the GitHub Release, which nobody outside sees. Windows' package stays in `<folder>` as `Ruddr.msix`, for the Microsoft Store. The second makes that draft public as it is: nothing is built again. Its header has the rest.

   **With GitHub's machines off,** neither workflow runs. The checks then run on a PC of ours, every one of them on that commit, which gets the status `every-check` on GitHub. Linux's app and Windows' package are built on machines of ours too:

   ```bash
   # On Linux; <before> has the files of the release that's out, by `gh release download`.
   RUDDR_RELEASE=1.1.0 tool/ci/release_here.sh <webkit-commit> <before> <built>
   # On Windows, with <built>/server as its ruddr_flutter/server, and Partner Center's three names.
   RUDDR_RELEASE=1.1.0 tool/ci/release_windows.sh <folder>
   # Its Ruddr.msix then goes in <built>/windows, with its sum in <built>/done.
   tool/release.sh --built <built> --mac <folder> --key <key> --mac-key <key> <folder>
   ```

   The first walks what it built on fresh Linux systems before it hands it out, in some two hours: a first install, an update, a removal, and the systems that lack or refuse something. `<built>/walk/page.md` says what each came to, and `<built>/built` which systems held. Where one didn't, nothing is handed out; `release_here.sh --walk <before> <built>` walks it again.

   `tool/release.sh` holds these files to all it holds a run's to. It also asks GitHub what `release.yml` asks before it builds: that the commit is on `main`, and that every check passed on it.

   **With no package for Windows yet,** name `--no-windows` in that call, whichever way the files were built. The draft then has nothing for Windows, whose package is built later from the same commit.

### Baking a release

```bash
dart run tool/changelog.dart bake --for app --release --out build/changes.json
```

Prints the releases alone, the newest first, down to the first, as a release's build carries them, the same for the app and the server: each one's lines in their order, then the rest, what the installs since the release before it brought and no line tells, the app's and the server's, the newest landing first. The first release has no rest. Each entry has the fields of an install's, its `version` the release's, and:

- `release`: `line` or `rest`. An install's bake has no such field.
- `shows`: `desktop`, on a line for the desktop alone. One for the phone or for one system has that in `only`.

A line has its release's version as its `file`, an empty `unit`, and the release's commit and date as its `commit` and `at`. A change of the rest that the server's install brought too has no `only` but its entry's own mark, since it shows wherever that server runs.

## Rebuilding

`CHANGELOG.md` was built once from the installs before it (L282):

```bash
dart run tool/changelog.dart rebuild --installs <file>
```

`<file>` lists the installed commits in history order, one a line, each starting with its commit. Each entry file goes to the first install whose history holds its landing, the commit `bake` finds for it; the first install is 0.1.0, and each later one that brought an entry the next version semantic versioning gives its entries. What landed after the last install stays pending, and each version names its install's commit. It refuses a `CHANGELOG.md` that has a version already.

The versions it wrote before they named their commits were named once from the same list (L309):

```bash
dart run tool/changelog.dart installed --installs <file>
```

Each version that names none takes the first install whose history holds the landings of all its entries, 0.1.0 the first install. It refuses, writing nothing, a version whose entries no one install after the version before it brought, so a list unlike the one the versions were built from names nothing. `bake` and What's new skip the line.
