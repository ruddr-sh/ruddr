import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show EditableText, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart';

import 'app.dart';
import 'fixtures.dart';
import 'motion.dart';

// The box's `$`, `/` and `#` as design page 39 draws them
// (`design/shortcuts/index.html`, v2; A175): Ruddr's coordinator on Claude
// Code, its reviewer on Codex, each with the skills and commands its agent
// lists, ruddr's own files, and a folder on the machine. The skills and
// files are this repository's own; the chats and their words made up.

/// Design page 39's states, in its own words.
abstract final class ShortcutsPage {
  /// When the page draws its chat: 23:21.
  static final drawnAt = DateTime(2026, 11, 28, 23, 21);

  /// ruddr, the project the page's box writes in.
  static const ruddr = Project(
    id: ProjectId(6),
    name: 'ruddr',
    folder: '~/code/ruddr',
    palette: ProjectPalette.teal,
  );

  /// ruddr's worktree, where its coordinator and its reviewer work.
  static const worktree = '/home/you/code/ruddr';

  /// Ruddr's coordinator, on Claude Code, and its reviewer, on Codex.
  static final _coordinator = Chat(
    id: const ChatId(3),
    name: 'Ruddr Coordinator',
    project: ruddr.name,
    projectId: ruddr.id,
    palette: ruddr.palette,
    folder: ruddr.folder,
    seed: 'aa53',
    role: 'coordinator',
    agentId: 't70',
    runsOn: const RunsOn('Opus', 'max'),
    latest: 'A175 is yours: \$, / and # in the box.',
    latestAt: DateTime(2026, 11, 28, 23, 2),
  );

  static final appReviewer = TeamState.member(
    id: 92,
    name: 'app-reviewer',
    of: _coordinator,
    kind: AgentKind.codex,
    seed: 'app-rev',
    agentId: 't72',
    word: 'idle',
  );

  static final coordinator = Chat(
    id: _coordinator.id,
    name: _coordinator.name,
    project: _coordinator.project,
    projectId: _coordinator.projectId,
    palette: _coordinator.palette,
    folder: _coordinator.folder,
    seed: _coordinator.seed,
    role: _coordinator.role,
    agentId: _coordinator.agentId,
    runsOn: _coordinator.runsOn,
    latest: _coordinator.latest,
    latestAt: _coordinator.latestAt,
    members: [Member(chat: appReviewer.id, name: 'app-reviewer')],
  );

  /// The skills Claude Code lists in ruddr: its own simplify, your test and
  /// dart-test-coverage-review, and the project's design-qa-coordinator.
  static const claudeSkills = [
    Shortcut(
      name: 'simplify',
      description:
          'Review the changed code for reuse, simplification, efficiency',
    ),
    Shortcut(
      name: 'test',
      description:
          'Use when writing or refactoring tests of any kind for Dart or '
          'Flutter',
      source: ShortcutSource.user,
    ),
    Shortcut(
      name: 'dart-test-coverage-review',
      description:
          'Audit Dart or Flutter test coverage through a nested description',
      source: ShortcutSource.user,
    ),
    Shortcut(
      name: 'design-qa-coordinator',
      description:
          'Base prompt for a branch run by its design and QA coordinator',
      source: ShortcutSource.project,
    ),
  ];

  /// The commands Claude Code lists there, all its own.
  static const claudeCommands = [
    Shortcut(
      name: 'compact',
      description: 'Free up context by summarizing the conversation so far',
    ),
    Shortcut(name: 'context', description: 'Show what fills the context'),
    Shortcut(
      name: 'init',
      description:
          'Initialize a new CLAUDE.md file with codebase documentation',
    ),
    Shortcut(name: 'review', description: 'Review a pull request'),
    Shortcut(
      name: 'security-review',
      description:
          'Complete a security review of the pending changes on the current '
          'branch',
    ),
  ];

  /// What Ruddr's coordinator's box lists: Claude Code's skills and
  /// commands, its terminal keeping /config, /model, /effort, /exit, /color
  /// and /focus, the card doing /model's and /effort's.
  static const claudeLists = ChatShortcuts(
    agent: AgentKind.claude,
    skills: claudeSkills,
    commands: claudeCommands,
    kept: {'config', 'model', 'effort', 'exit', 'color', 'focus'},
    card: {'model', 'effort'},
  );

  /// What app-reviewer's box lists: Codex's own review-agent and
  /// skill-creator, and your test.
  static const codexLists = ChatShortcuts(
    agent: AgentKind.codex,
    skills: [
      Shortcut(
        name: 'review-agent',
        description:
            'Perform a read-only, defect-first review of a specified code '
            'change',
      ),
      Shortcut(
        name: 'skill-creator',
        description:
            'Create or update a Codex skill with appropriately scoped '
            'instructions',
      ),
      Shortcut(
        name: 'test',
        description:
            'Use when writing or refactoring tests of any kind for Dart or '
            'Flutter',
        source: ShortcutSource.user,
      ),
    ],
    kept: {'model'},
    card: {'model'},
  );

  /// ruddr's files the page's `#term` finds, and two more.
  static const paths = [
    'docs/features/shortcuts.md',
    'docs/features/terminal.md',
    'design/terminal/index.html',
    'ruddr_server/lib/src/agents/live_terminal.dart',
    'ruddr_flutter/lib/src/shell/live_terminal.dart',
    'README.md',
  ];

  /// The home folder on the machine the server runs on.
  static const home = '/home/you';

  /// What basalt's folder on the machine holds, as `#~/` lists it.
  static const basaltFolder = '~/code/basalt/';
  static const basalt = <FilesEntry>[
    (
      name: 'docs',
      path: '~/code/basalt/docs',
      full: '$home/code/basalt/docs',
      folder: true,
    ),
    (
      name: 'CODE_OF_CONDUCT.md',
      path: '~/code/basalt/CODE_OF_CONDUCT.md',
      full: '$home/code/basalt/CODE_OF_CONDUCT.md',
      folder: false,
    ),
    (
      name: 'CONTRIBUTING.md',
      path: '~/code/basalt/CONTRIBUTING.md',
      full: '$home/code/basalt/CONTRIBUTING.md',
      folder: false,
    ),
    (
      name: 'README.md',
      path: '~/code/basalt/README.md',
      full: '$home/code/basalt/README.md',
      folder: false,
    ),
  ];

  /// What basalt's docs folder holds, as `#~/` lists it once its row
  /// goes into it.
  static const basaltDocsFolder = '~/code/basalt/docs/';
  static const basaltDocs = <FilesEntry>[
    (
      name: 'getting-started.md',
      path: '~/code/basalt/docs/getting-started.md',
      full: '$home/code/basalt/docs/getting-started.md',
      folder: false,
    ),
    (
      name: 'upgrading.md',
      path: '~/code/basalt/docs/upgrading.md',
      full: '$home/code/basalt/docs/upgrading.md',
      folder: false,
    ),
  ];

  /// The page's world: ruddr's coordinator and its reviewer, each with
  /// what its agent lists, ruddr's files, and basalt's folder with its
  /// docs.
  static FakeBackend backend() =>
      FakeBackend(
          clock: drawingClock(drawnAt),
          chats: [coordinator, appReviewer],
          projects: const [ruddr],
          worktrees: {
            ruddr.id: [
              FilesWorktree(
                path: worktree,
                name: 'ruddr',
                branch: 'projects',
                main: true,
                chats: [coordinator.id, appReviewer.id],
                answers: coordinator.id,
              ),
            ],
          },
          files: [
            for (final path in paths)
              FilesFile(
                worktree: worktree,
                path: path,
                full: '$worktree/$path',
              ),
          ],
        )
        ..shortcuts = {coordinator.id: claudeLists, appReviewer.id: codexLists}
        ..machineFolders[basaltFolder] = basalt
        ..machineFolders[basaltDocsFolder] = basaltDocs;

  /// The page's world, Codex listing [commands] for app-reviewer and for a
  /// new chat, its terminal keeping [keptAlone] of them with no words after
  /// them.
  static FakeBackend codexListing(
    List<String> commands, {
    required Set<String> keptAlone,
  }) {
    final lists = ChatShortcuts(
      agent: AgentKind.codex,
      commands: [for (final name in commands) Shortcut(name: name)],
      keptAlone: keptAlone,
    );
    return backend()
      ..shortcuts = {appReviewer.id: lists}
      ..shortcutsFor = {AgentKind.codex: lists};
  }
}

/// Has [backend] list [project]'s one worktree, which holds the file at
/// [path] alone.
void holdFile(FakeBackend backend, Project project, String path) {
  final worktree = '/home/you/code/${project.name}';
  backend
    ..tellWorktrees(project.id, [
      FilesWorktree(
        path: worktree,
        name: project.name,
        branch: 'main',
        main: true,
        chats: const [],
        answers: null,
      ),
    ])
    ..tellFile(
      FilesFile(worktree: worktree, path: path, full: '$worktree/$path'),
    );
}

/// Starts the app on [backend] at the page's time, and opens Ruddr's
/// coordinator; in a desktop's window, whose Enter sends, given its [frame].
Future<void> showCoordinator(
  WidgetTester tester,
  FakeBackend backend, {
  FakeFrame? frame,
}) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: drawingClock(ShortcutsPage.drawnAt),
  );
  await showChat(tester, ShortcutsPage.coordinator.id);
}

/// Starts the app on [backend] at the page's time, and opens app-reviewer.
Future<void> showReviewer(WidgetTester tester, FakeBackend backend) async {
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(ShortcutsPage.drawnAt),
  );
  await showChat(tester, ShortcutsPage.appReviewer.id);
}

/// Writes [text] in the open chat's composer, its caret at its end, and
/// lets what it opens come to rest.
Future<void> typeInComposer(WidgetTester tester, String text) async {
  await writeInComposer(tester, text);
  await settle(tester);
}

/// Writes [words] after what the box [field] holds, its chips included, its
/// caret at their end, and lets what it opens come to rest.
Future<void> writeAfter(WidgetTester tester, Finder field, String words) async {
  final holds = tester.widget<EditableText>(field).controller.text;
  await tester.enterText(field, holds + words);
  await settle(tester);
}

/// Types [text] in the box whose field is [field], its caret at its end, and
/// lets what it opens come to rest.
Future<void> typeIn(WidgetTester tester, Finder field, String text) async {
  await tester.enterText(field, text);
  await settle(tester);
}

/// Presses [key] in the box with the cursor, and lets what that moves come
/// to rest.
Future<void> pressIn(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await deliver(tester);
  await settle(tester);
}

/// The agents you mentioned that [where] draws as chips, by the names the
/// chips hold, in their order.
List<String> mentionsIn(WidgetTester tester, Finder where) => [
  for (final chip in tester.widgetList<MentionChip>(
    find.descendant(of: where, matching: find.byType(MentionChip)),
  ))
    chip.mention.name,
];

/// The skills, commands and files you picked that [where] draws as chips,
/// each as its chip reads, its mark then its name or its path, in their
/// order.
List<String> picksIn(WidgetTester tester, Finder where) => [
  for (final chip in tester.widgetList<ShortcutChipView>(
    find.descendant(of: where, matching: find.byType(ShortcutChipView)),
  ))
    _chipReads(tester, chip),
];

/// The same, each with whether it's drawn muted, as one the box's agent
/// doesn't list.
List<(String, bool)> picksMutedIn(WidgetTester tester, Finder where) => [
  for (final chip in tester.widgetList<ShortcutChipView>(
    find.descendant(of: where, matching: find.byType(ShortcutChipView)),
  ))
    (_chipReads(tester, chip), chip.off),
];

/// What [chip] reads: its words, in their order.
String _chipReads(WidgetTester tester, ShortcutChipView chip) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: find.byWidget(chip), matching: find.byType(Text)),
  ))
    text.data,
].join();
