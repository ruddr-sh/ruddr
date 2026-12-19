import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../shell/box_lists_notes_test.dart'
    show optimizerOnCodex, pickToAnswer, typeInNote;
import '../shell/files_test.dart' show ctrlClickLine, showKestrelFiles;
import '../shell/mention_picker_test.dart' show fieldHolds;
import '../support/calls.dart' show containerOf;
import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'package:ruddr_flutter/src/shell/files_state.dart';

// Captures of `$`, `/` and `#` in the box (A175), for the coordinator to
// hold to design page 39 (design/shortcuts/index.html, v2): `#menus` at its
// 1,280 by 800, each list and your message sent with its chips; `#lists`,
// a note's in Files, Claude's, Codex's and with no chat yet; and `#phone`
// at 412 by 915.

/// Ruddr's coordinator open in [brightness], on the desktop or the phone,
/// at the page's time.
Future<FakeBackend> showPage(
  WidgetTester tester,
  Brightness brightness, {
  bool phone = false,
}) async {
  setSystemBrightness(tester, brightness);
  phone ? setPhoneDrawingSize(tester) : setDesktopDrawingSize(tester);
  final backend = ShortcutsPage.backend();
  await showCoordinator(tester, backend);
  return backend;
}

/// The page's words for `#menus-f`: the test chip picked, then
/// `to pin the rules in #term`.
Future<void> typeTheFilesState(WidgetTester tester) async {
  await typeInComposer(tester, r'Use $te');
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await settle(tester);
  await typeInComposer(
    tester,
    '${fieldHolds(tester)}to pin the rules in #term',
  );
}

/// Sends, as the page's Sent state has it, the test chip and the terminal
/// docs file in your words, and lets them land.
Future<void> sendThePicks(WidgetTester tester) async {
  await typeInComposer(tester, r'Use $te');
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await settle(tester);
  await typeInComposer(
    tester,
    '${fieldHolds(tester)}to pin the rules in #docs/features/term',
  );
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await settle(tester);
  await tester.tap(
    find.descendant(
      of: find.byType(Composer),
      matching: find.bySemanticsLabel('Send'),
    ),
  );
  await settle(tester);
}

/// kestrel's Files with socket_path.dart open and a new note on its line 4,
/// Design pages answering on Claude Code, the Optimizer on Codex.
Future<void> showNote(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  final backend =
      CodeFiles.backend(
          chats: [
            for (final chat in CodeWork.chats)
              chat.id == optimizerOnCodex.id ? optimizerOnCodex : chat,
          ],
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        )
        ..shortcuts = {
          CodeWork.designPages.id: ShortcutsPage.claudeLists,
          optimizerOnCodex.id: ShortcutsPage.codexLists,
        };
  await showKestrelFiles(tester, backend);
  await openInTree(tester, ['ruddr_server', 'lib', 'hc', 'socket_path.dart']);
  await ctrlClickLine(
    tester,
    'String hcSocketPath(Map<String, String> environment) {',
  );
}

void main() {
  readsSemantics();

  testWidgets(
    'Given Ruddr Coordinator in the light theme, '
    r'when Use $te is typed and the window captured, '
    "then the capture shows Claude Code's skills test and dart-test-coverage-review over the box.",
    (tester) async {
      await showPage(tester, Brightness.light);
      await typeInComposer(tester, r'Use $te');

      await captureWindow(tester, 'shortcuts-s.light');

      expect(namesListed(tester), ['test', 'dart-test-coverage-review']);
    },
  );

  testWidgets(
    'Given Ruddr Coordinator in the dark theme, '
    r'when Use $te is typed and the window captured, '
    "then the capture shows Claude Code's skills test and dart-test-coverage-review over the box.",
    (tester) async {
      await showPage(tester, Brightness.dark);
      await typeInComposer(tester, r'Use $te');

      await captureWindow(tester, 'shortcuts-s.dark');

      expect(namesListed(tester), ['test', 'dart-test-coverage-review']);
    },
  );

  testWidgets('Given Ruddr Coordinator in the light theme, '
      'when / is typed and the window captured, '
      "then the capture shows Claude Code's five commands by name.", (
    tester,
  ) async {
    await showPage(tester, Brightness.light);
    await typeInComposer(tester, '/');

    await captureWindow(tester, 'shortcuts-c.light');

    expect(namesListed(tester), [
      'compact',
      'context',
      'init',
      'review',
      'security-review',
    ]);
  });

  testWidgets(
    'Given Ruddr Coordinator in the light theme, '
    'when /config is typed and the window captured, '
    "then the capture shows the line saying config is for Claude Code's terminal.",
    (tester) async {
      await showPage(tester, Brightness.light);
      await typeInComposer(tester, '/config');

      await captureWindow(tester, 'shortcuts-t.light');

      expect(namesListed(tester), ["config is for Claude Code's terminal"]);
    },
  );

  testWidgets(
    'Given Ruddr Coordinator in the light theme, '
    'when the test chip is picked, to pin the rules in #term typed after it, and the window captured, '
    "then the capture shows ruddr's four files whose paths hold term.",
    (tester) async {
      await showPage(tester, Brightness.light);
      await typeTheFilesState(tester);

      await captureWindow(tester, 'shortcuts-f.light');

      expect(namesListed(tester), [
        'docs/features/terminal.md',
        'ruddr_flutter/lib/src/shell/live_terminal.dart',
        'ruddr_server/lib/src/agents/live_terminal.dart',
        'design/terminal/index.html',
      ]);
    },
  );

  testWidgets('Given Ruddr Coordinator in the light theme, '
      'when Compare with #~/code/basalt/CON is typed and the window captured, '
      "then the capture shows basalt's two files on this machine.", (
    tester,
  ) async {
    await showPage(tester, Brightness.light);
    await typeInComposer(tester, 'Compare with #~/code/basalt/CON');

    await captureWindow(tester, 'shortcuts-fa.light');

    expect(namesListed(tester), [
      '~/code/basalt/CODE_OF_CONDUCT.md',
      '~/code/basalt/CONTRIBUTING.md',
    ]);
  });

  testWidgets(
    'Given Ruddr Coordinator in the light theme, '
    'when Ask @app is typed and the window captured, '
    "then the capture shows the chat's team, app-reviewer, in the one list.",
    (tester) async {
      await showPage(tester, Brightness.light);
      await typeInComposer(tester, 'Ask @app');

      await captureWindow(tester, 'shortcuts-m.light');

      expect(namesListed(tester), ['app-reviewer']);
    },
  );

  testWidgets(
    'Given Ruddr Coordinator in the light theme, '
    'when your message with the test chip and the terminal docs file is sent and the window captured, '
    'then the capture shows your bubble drawing both as their chips.',
    (tester) async {
      await showPage(tester, Brightness.light);
      await sendThePicks(tester);

      await captureWindow(tester, 'shortcuts-sent.light');

      expect(picksIn(tester, find.byType(ThreadView)), [
        r'$test',
        '#docs/features/terminal.md',
      ]);
    },
  );

  testWidgets(
    'Given Ruddr Coordinator in the dark theme, '
    'when your message with the test chip and the terminal docs file is sent and the window captured, '
    'then the capture shows your bubble drawing both as their chips.',
    (tester) async {
      await showPage(tester, Brightness.dark);
      await sendThePicks(tester);

      await captureWindow(tester, 'shortcuts-sent.dark');

      expect(picksIn(tester, find.byType(ThreadView)), [
        r'$test',
        '#docs/features/terminal.md',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's Files in the light theme, a new note on socket_path.dart 4 that Design pages answers on Claude Code, "
    r'when $ is typed in it and the window captured, '
    "then the capture shows Claude Code's skills over the note's box.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNote(tester);
      await typeInNote(tester, r'Check this with $');

      await captureWindow(tester, 'shortcuts-lists-claude.light');

      expect(namesListed(tester), [
        'simplify',
        'test',
        'dart-test-coverage-review',
        'design-qa-coordinator',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's Files in the light theme, a new note on socket_path.dart 4, "
    r'when the simplify chip is picked in it, the Optimizer on Codex picked to answer, $ typed after the chip, and the window captured, '
    "then the capture shows Codex's skills, the simplify chip muted.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNote(tester);
      await typeInNote(tester, r'Check this with $sim');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await settle(tester);
      await pickToAnswer(tester, 'Optimizer');
      final field = tester.widget<EditableText>(newNoteBox).controller.text;
      await typeInNote(tester, '${field}and \$');

      await captureWindow(tester, 'shortcuts-lists-codex.light');

      expect(
        [namesListed(tester), picksMutedIn(tester, newNoteCard)],
        [
          ['review-agent', 'skill-creator', 'test'],
          [(r'$simplify', true)],
        ],
      );
    },
  );

  testWidgets(
    "Given kestrel's Files in the light theme on Ruddr's review of A117, which no chat answers, "
    r'when $ is typed in a new note on socket_path.dart 4 and the window captured, '
    'then the capture shows the skills waiting for the chat that answers.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setDesktopDrawingSize(tester);
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: [
          CodeFiles.dart(
            CodeFiles.socketPath,
            CodeFiles.socketPathText,
            worktree: CodeFiles.review,
          ),
        ],
      );
      await showKestrelFiles(tester, backend);
      containerOf(tester)
          .read(
            filesPlaceProvider((
              project: Projects.kestrel.id,
              chat: null,
            )).notifier,
          )
          .pick(CodeFiles.review);
      await letPageSettle(tester);
      await openFileInFiles(tester, CodeFiles.socketPath);
      await ctrlClickLine(
        tester,
        'String hcSocketPath(Map<String, String> environment) {',
      );
      await typeInNote(tester, r'Check this with $');

      await captureWindow(tester, 'shortcuts-lists-project.light');

      expect(namesListed(tester), ['They come with the chat that answers']);
    },
  );

  testWidgets('Given Ruddr Coordinator on the phone in the light theme, '
      r'when Use $te is typed and the window captured, '
      'then the capture shows the skills over the box, as wide as it.', (
    tester,
  ) async {
    await showPage(tester, Brightness.light, phone: true);
    await typeInComposer(tester, r'Use $te');

    await captureWindow(tester, 'shortcuts-phone-s.light');

    expect(namesListed(tester), ['test', 'dart-test-coverage-review']);
  });

  testWidgets(
    'Given Ruddr Coordinator on the phone in the light theme, '
    'when Read #term is typed and the window captured, '
    "then the capture shows ruddr's files whose paths hold term, the long ones cut at their left.",
    (tester) async {
      await showPage(tester, Brightness.light, phone: true);
      await typeInComposer(tester, 'Read #term');

      await captureWindow(tester, 'shortcuts-phone-f.light');

      expect(
        linesListed(tester).where((line) => line.startsWith('…')),
        isNotEmpty,
      );
    },
  );
}
