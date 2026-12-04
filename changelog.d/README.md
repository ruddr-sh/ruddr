# Changelog.d

This directory contains individual changelog files that each unit adds as it lands, for the app's What's new and its Changes timeline, which the builds bake from them. Files must be named like `<timestamp_yyyyMMddHHmmss>-<unit>.md`, the unit as its brief names it, such as `L82` or `S89`. And the content must contain a simple list of changes, as if they were changelog entries. Just the list of changes, with no additional description, since the unit's brief and its commit already contain any extra details.

Example:

```
20261112190638-L81.md
```

Content:

```markdown
- feat: Orders the chat list by when a chat last had something for you.
- fix: Fixes ...
```

The files stay here until the install that brings them collects them into `CHANGELOG.md` (see [Collecting](#collecting)).

## Why use a separate directory for changelog entries?

The main reason is to keep a message for the owner apart from the commits, since not every commit deserves an entry, without the conflicts that would arise on a single changelog file from entries added in concurrent units.

## Adding an entry

As the unit is done, run from the repository root:

```bash
dart run tool/changelog.dart add --unit L82 --entry 'feat: Adds X' --entry 'fix: Fixes Y'
```

The script creates the file with the current UTC timestamp. Running it again for the same unit appends to the existing file. Without `--entry` in a terminal, it asks for the entries instead, and for the unit without `--unit`. Put the file in the unit's patch, with the rest of its changes; the coordinator lands it with them.

Creating the file by hand is also fine, as long as it follows the rules below.

### Entry rules

- One entry per line, as a list item: `- <type>: <Description>`.
- `<type>` is one of `feat`, `fix`, `perf`, `refactor`, `docs` or `chore`. The other commit types (`build`, `ci`, `revert`, `style` and `test`) are always internal and are rejected.
- The description starts with an uppercase letter. Prefix breaking changes with `BREAKING.`, e.g. `- feat: BREAKING. Removes ...`.
- Indented lines continue the previous entry.

To check the files, run `dart run tool/changelog.dart check`; every unit's validation runs it.

### Writing style

- Be objective: state what changed and its effect for the owner or an agent, in a single sentence ending with a period. Avoid subjective or promotional wording (e.g. "great", "amazing", "much better") and implementation details that neither sees.
- Start with a verb in the present tense, third person: "Adds", "Fixes", "Removes", "Allows", "Prevents", "Improves". Not "Add", "Added" or "Adding".
- Describe one change per entry. Split unrelated changes into separate entries.
- Wrap code identifiers, commands, files and options in backticks, e.g. `ruddr decision open`, `RUDDR_TOKEN`, `--blocking`.

For example:

```markdown
- feat: Orders the chat list by when a chat last had something for you, so a working agent's lines move no row.
- fix: Keeps the window active when a page takes a click.
- perf: Steps working avatars 20 times a second, and holds them still while the window isn't focused.
- feat: Lets an agent take back a page or a question it opened by mistake, with `ruddr page drop` and `ruddr decision withdraw`.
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

Prints the entries of the app (`--for app`, those whose file landed in a commit that touched `ruddr_flutter`) or of the server (`--for server`, `ruddr_server` or `ruddr_client`) as JSON, the newest landing first: those `CHANGELOG.md`'s versions hold and the pending files'. Each has its `file`, `unit`, `type` and `text`, the `commit` that added its file and its time `at`, both null for a file not committed yet, `only`: `phone`, `windows`, `macOS` or `linux` when that commit changed what that platform alone ships, else null (`phone` is Android's), and its `version`, the one of `CHANGELOG.md` that holds it, null while pending. A collected entry names its file after it, so the bake finds its landing in the history as it does a pending file's. A server unit's entry bakes once, for the server, even when its commit changed the client the app uses too: the server's install is what brings it. A file added on its own, after its change landed, stands for that landing when its name's time is the second that landing's commit was made. The builds bundle it for What's new and the Changes timeline.
||||||| /tmp/claude-1000/-home-you-code-command-light/1f89bc73-0a86-4ad7-89cb-a9cdf10a0a99/scratchpad/rb-work/base
Prints the pending entries of the app (`--for app`, those whose file landed in a commit that touched `ruddr_flutter`) or of the server (`--for server`, `ruddr_server` or `ruddr_client`) as JSON, the newest landing first. Each has its `file`, `unit`, `type` and `text`, the `commit` that added its file and its time `at`, both null for a file not committed yet, and `only`: `phone` or `windows` when that commit changed what that platform alone ships, else null. A server unit's entry bakes once, for the server, even when its commit changed the client the app uses too: the server's install is what brings it. A file added on its own, after its change landed, stands for that landing when its name's time is the second that landing's commit was made. The builds bundle it for What's new and the Changes timeline.

## Collecting

Every install is a version (changelog/p4 D). Before an install builds, the pending entries are collected into `CHANGELOG.md` as the next version:

```bash
dart run tool/changelog.dart collect
```

It takes the next version by semantic versioning from the version on top of `CHANGELOG.md` and the pending entries: a `feat` bumps the minor, fixes alone the patch, and a `BREAKING.` entry the major, or the minor while under 1.0.0; with no version yet, it is 0.1.0. `--version <version>` names it instead. It adds a `## <version>` section with the pending entries to the top of `CHANGELOG.md`, its heading followed by the commit it is installed from as a comment of its first 8 characters, `<!-- at 1a2b3c4d -->`, HEAD's unless `--at <commit>` names another (L309: the last release is the newest version, which names the commit it was installed from), each entry on one line naming its file as a comment, `- fix: Fixes Y. <!-- 20261112190638-L81.md -->`, deletes the entry files, and prints the version and the build number, the commit count of `projects`, as `0.2.0+1212`. The install passes them to the build, as `flutter build … --build-name 0.2.0 --build-number 1212`, and leaves `ruddr_flutter/pubspec.yaml` as it is: a fold that touches only `changelog.d/` and `CHANGELOG.md` checks no part of the app in the land queue. The pubspec keeps the version the rebuild stamped, the base of a build run from the tree. The script refuses to run if any entry file is invalid, if there is none, or if the version already has a section, so nothing is lost or left behind. An install that brings no entry takes no version, though its build number still moves.

The install runs it through `release`, in the tree at the commit it builds (L334):

```bash
dart run tool/changelog.dart release --at <commit>
```

With pending entries, it collects them as `collect --at <commit>` does, naming that commit, and says on stderr that it folded them, for the install to land `CHANGELOG.md` and `changelog.d/` as `chore: Ruddr <version>`. With none, it keeps the newest version and says so. Either way its one line on stdout is the version and the build number to build with, as `0.2.0+1212`.

`CHANGELOG.md` was built once from the installs before it (L282):

```bash
dart run tool/changelog.dart rebuild --installs <file>
```

`<file>` lists the installed commits in `projects`' history order, one a line, each starting with its commit. Each entry file goes to the first install whose history holds its landing, the commit `bake` finds for it; the first install is 0.1.0, and each later one that brought an entry the next version semantic versioning gives its entries. What landed after the last install stays pending, and each version names its install's commit. It refuses a `CHANGELOG.md` that has a version already.

The versions it wrote before they named their commits were named once from the same list (L309):

```bash
dart run tool/changelog.dart installed --installs <file>
```

Each version that names none takes the first install whose history holds the landings of all its entries, 0.1.0 the first install. It refuses, writing nothing, a version whose entries no one install after the version before it brought, so a list unlike the one the versions were built from names nothing. `bake` and What's new skip the line.
