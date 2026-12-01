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

The files stay here: Ruddr doesn't collect them (see [Collecting](#collecting)).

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

Prints the pending entries of the app (`--for app`, those whose file landed in a commit that touched `ruddr_flutter`) or of the server (`--for server`, `ruddr_server` or `ruddr_client`) as JSON, the newest landing first. Each has its `file`, `unit`, `type` and `text`, the `commit` that added its file and its time `at`, both null for a file not committed yet, and `only`: `phone`, `windows`, `macOS` or `linux` when that commit changed what that platform alone ships, else null; `phone` is Android's. A server unit's entry bakes once, for the server, even when its commit changed the client the app uses too: the server's install is what brings it. A file added on its own, after its change landed, stands for that landing when its name's time is the second that landing's commit was made. The builds bundle it for What's new and the Changes timeline.

## Collecting

Ruddr keeps its entry files. The builds bake the pending files, so a collect would empty What's new and the Changes timeline: don't run it. The command stays, as the tool it was copied from has it:

```bash
dart run tool/changelog.dart collect --version <version>
```

It adds a `## <version>` section with all pending entries to the top of `CHANGELOG.md` and deletes the entry files. The script refuses to run if any entry file is invalid or if the version already has a section, so nothing is lost or left behind. Then edit the new section as needed.
