# AGENTS.md

Ruddr is a workspace for coding agents, built around decisions. This
repository holds:

- `ruddr_flutter`, the app, for Windows, macOS, Android and iOS;
- `ruddr_server`, the server it talks to, which runs the agents;
- `ruddr_client`, the wire between them, and the agents' `ruddr` command;
- `tool` and `.github`, the checks and the changelog's tool.

Comments cite what's behind a rule: the unit of work that built it, as
`A129`, a decision, as `review/p5 D`, or a design doc, as `review.md`. None
of those is public. A comment says the rule itself, so read it without them.

## Words

- The app is Ruddr, and its agents' command `ruddr`. In prose, "the app"
  reads best.
- "The owner" is the person whose agents Ruddr runs.

## What never goes in

- **Fixtures and goldens are made up:** projects are named atlas, harbor or
  tide, and nothing holds a real path of a home folder, a host, an address or
  a key.
- **Transcripts are private.** Nothing an agent's session wrote on a real
  machine goes in a fixture, a test, a log or a commit. An adapter's fixtures
  come from sessions run for them, on neutral prompts, in a scratch folder.
- **Captures of the app show fixture data.**

## Processes, ports and hc

- Stop only the processes you started, by their pid, never by a pattern.
- The server uses ports 8740 to 8742. Tests take free ports.
- Never stop, restart or update the machine's own hc core. A test that needs
  hc runs its own, with its own `HC_SESSION` and scratch XDG folders, and
  stops it when done.
- A test that starts a server gives it a scratch `HOME`, XDG folders and
  `PATH` (`serverEnvironment`), so it reaches none of the machine's agents.
- Tests run agents as stand-ins. A live run (`ruddr_server/tool/live`) runs
  real ones on a core of its own, and leaves each agent's settings, sign-in
  and updates as it found them.
- Flutter tests run in `flutter-tester`, never as a desktop app. An Android
  test names an emulator as its device (`-d emulator-5554`), never a phone:
  a debug build installed over a phone's Ruddr can take its pairing with it.

## Code

- **Find it before you build it.** Extend the piece that does it or nearly
  does, or lift it to where both can reach it. A second widget, parser or
  store beside an existing one needs a reason.
- **Chats, threads and messages share one core:** one way a message is
  written, one way it's drawn, one thread that scrolls and marks what's new.
  A new place to talk is that core in another place, never a second one.
- **Fix a bug at its source,** never with a patch over its symptom. A cache, a
  retry or a heuristic beside the path it fixes says why the path itself can't
  be fixed.
- **Agents survive every change** with nothing for their owner to do. A change
  that needs something new in an agent's session brings the running ones
  along, and a resume comes back as the session ran, on the same model and
  effort.
- **The wire only grows.** An older app reads what a newer server sends:
  `tool/wire_check.dart` checks it against the last release.
- **Generated code is the generator's:** `tool/generated_check.dart` fails on
  a hand edit.
- **Transitions share their durations and curves,** in
  `ruddr_flutter/lib/src/theme/motion.dart`.

## Tests

- Tests pin behaviour through real code, named *Given…, when…, then…*.
- A test that a fix breaks is a regression: the fix holds both behaviours.
- `.github/workflows/ci.yml` runs each part's tests, with the part's own
  script in `tool/ci`, which runs the same on your Linux. On a Mac, run the
  tests with `flutter test` in the app and `dart test` in the others.
  `runner.sh` there sets up GitHub's runner alone.

## Changelog

A change that someone who runs Ruddr can notice adds an entry:

```sh
dart run tool/changelog.dart add --unit L82 --entry 'feat: Adds X'
```

`changelog.d/README.md` has its rules. A change nobody notices adds none.

## Commits

Conventional and concise, with no attribution lines.
