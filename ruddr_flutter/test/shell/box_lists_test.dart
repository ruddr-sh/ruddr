import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Opacity;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/shortcuts.dart';
import 'mention_picker_test.dart' show fieldHolds, press;
import 'on_its_way_test.dart' show Unwritten;

// `$`, `/` and `#` in the box (shortcuts.md; design page 39, v2; A175): the
// list @ opens lists the chat's agent's skills, its commands at the
// message's start and the files, each pick a chip in your words, which the
// agent gets in its own form and your bubble draws back.

/// Writes [words] after what the open chat's composer holds, its chips
/// included, its caret at their end, and lets what it opens come to rest.
Future<void> typeOn(WidgetTester tester, String words) =>
    typeInComposer(tester, fieldHolds(tester) + words);

/// Presses Send in the open chat's composer, and lets what it moves end.
Future<void> clickSend(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(Composer),
      matching: find.bySemanticsLabel('Send'),
    ),
  );
  await settle(tester);
}

/// How opaque the open chat's Send is drawn.
double sendOpacity(WidgetTester tester) => tester
    .widget<Opacity>(
      find
          .descendant(
            of: find.byType(SendButton),
            matching: find.byType(Opacity),
          )
          .first,
    )
    .opacity;

void main() {
  group(
    "Given Ruddr Coordinator open on the desktop, Claude Code listing its own simplify, your test and dart-test-coverage-review, and the project's design-qa-coordinator as its skills,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ShortcutsPage.backend());

      testWidgets(
        r'when Use $te is written in its composer, '
        "then the list shows test and dart-test-coverage-review under Claude Code's skills, each with what it is and where it comes from.",
        (tester) async {
          await showCoordinator(tester, backend);

          await typeInComposer(tester, r'Use $te');

          expect(linesListed(tester), [
            "CLAUDE CODE'S SKILLS",
            'as it lists them',
            r'$',
            'test',
            'Use when writing or refactoring tests of any kind for Dart or '
                'Flutter',
            'yours',
            r'$',
            'dart-test-coverage-review',
            'Audit Dart or Flutter test coverage through a nested description',
            'yours',
          ]);
        },
      );

      testWidgets(
        r'when Use $te is written in its composer, '
        "then midway the list is on its way in, and by motion.md's limit it is whole.",
        (tester) async {
          await showCoordinator(tester, backend);

          await writeInComposer(tester, r'Use $te');
          await tester.pump();
          await tester.pump(midMotion);
          final midway = listGrown(tester);
          await tester.pump(motionLimit - midMotion);

          expect(
            (midway: midway > 0 && midway < 1, whole: listGrown(tester)),
            (midway: true, whole: 1.0),
          );
        },
      );

      testWidgets(r'when Use $te is written in its composer and Enter pressed, '
          'then the composer holds the test chip.', (tester) async {
        await showCoordinator(tester, backend);
        await typeInComposer(tester, r'Use $te');

        await press(tester, LogicalKeyboardKey.enter);

        expect(picksIn(tester, composerField), [r'$test']);
      });

      testWidgets(
        r'when the test chip is picked in Use $te, to pin written after it and the message sent, '
        r'then the server gets the words as you would type them, Use $test to pin, and the test chip where $test stands.',
        (tester) async {
          await showCoordinator(tester, backend);
          await typeInComposer(tester, r'Use $te');
          await press(tester, LogicalKeyboardKey.enter);
          await typeOn(tester, 'to pin');

          await clickSend(tester);

          expect(
            [backend.sent.last.$2, ...backend.chipsSent.last.$2],
            [
              r'Use $test to pin',
              const MessageChip(
                kind: ChipKind.skill,
                start: 4,
                end: 9,
                value: 'test',
              ),
            ],
          );
        },
      );

      testWidgets(
        r'when the test chip is picked in Use $te, the terminal docs file in to pin #docs/features/term, and the message sent, '
        'then your bubble draws both back as their chips, as Claude Code got them.',
        (tester) async {
          await showCoordinator(tester, backend);
          await typeInComposer(tester, r'Use $te');
          await press(tester, LogicalKeyboardKey.enter);
          await typeOn(tester, 'to pin #docs/features/term');
          await press(tester, LogicalKeyboardKey.enter);

          await clickSend(tester);

          expect(picksIn(tester, find.byType(ThreadView)), [
            r'$test',
            '#docs/features/terminal.md',
          ]);
        },
      );

      testWidgets(
        'when the terminal docs file is picked from Read #docs/features/term, '
        "then the composer's chip shows its path in ruddr, docs/features/terminal.md.",
        (tester) async {
          await showCoordinator(tester, backend);
          await typeInComposer(tester, 'Read #docs/features/term');

          await press(tester, LogicalKeyboardKey.enter);

          expect(picksIn(tester, composerField), [
            '#docs/features/terminal.md',
          ]);
        },
      );

      testWidgets(
        'when the terminal docs file is picked from Read #docs/features/term, to pin written after it, and the message sent, '
        "then the server gets its chip as its absolute path, in ruddr's worktree.",
        (tester) async {
          await showCoordinator(tester, backend);
          await typeInComposer(tester, 'Read #docs/features/term');
          await press(tester, LogicalKeyboardKey.enter);
          await typeOn(tester, 'to pin');

          await clickSend(tester);

          expect(
            backend.chipsSent.single.$2.single.value,
            '${ShortcutsPage.worktree}/docs/features/terminal.md',
          );
        },
      );

      testWidgets(
        r'when the test chip is picked in Use $te, then another chat is opened and this one again, '
        'then its composer holds the test chip again.',
        (tester) async {
          await showCoordinator(tester, backend);
          await typeInComposer(tester, r'Use $te');
          await press(tester, LogicalKeyboardKey.enter);

          await showChat(tester, ShortcutsPage.appReviewer.id);
          await showChat(tester, ShortcutsPage.coordinator.id);

          expect(picksIn(tester, composerField), [r'$test']);
        },
      );
    },
  );

  group(
    'Given Ruddr Coordinator open on the desktop, Claude Code listing compact, context, init, review and security-review as its commands, its terminal keeping config, and its card doing model,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ShortcutsPage.backend());

      testWidgets(
        'when / is written in its composer, '
        "then the list shows compact, context, init, review and security-review, each by its name, under Claude Code's commands.",
        (tester) async {
          await showCoordinator(tester, backend);

          await typeInComposer(tester, '/');

          expect(namesListed(tester), [
            'compact',
            'context',
            'init',
            'review',
            'security-review',
          ]);
        },
      );

      testWidgets(
        'when Run / is written in its composer, not at the message start, '
        'then no list shows.',
        (tester) async {
          await showCoordinator(tester, backend);

          await typeInComposer(tester, 'Run /');

          expect(mentionList, findsNothing);
        },
      );

      testWidgets(
        'when /con is written in its composer, '
        'then the list shows context alone, the command its terminal keeps left out.',
        (tester) async {
          await showCoordinator(tester, backend);

          await typeInComposer(tester, '/con');

          expect(namesListed(tester), ['context']);
        },
      );

      testWidgets(
        'when /config is written in its composer, '
        "then the list's place says config is for Claude Code's terminal, and Send sends nothing until you change it.",
        (tester) async {
          await showCoordinator(tester, backend);

          await typeInComposer(tester, '/config');

          expect(linesListed(tester), [
            "config is for Claude Code's terminal",
            'Open its terminal to run it. Send sends nothing until you change '
                'it.',
          ]);
        },
      );

      testWidgets(
        'when /config is written in its composer, '
        "then midway Send is fading, and by motion.md's limit it stands faded.",
        (tester) async {
          await showCoordinator(tester, backend);

          await writeInComposer(tester, '/config');
          await tester.pump();
          await tester.pump(midMotion);
          final midway = sendOpacity(tester);
          await tester.pump(motionLimit - midMotion);
          final faded = sendOpacity(tester);

          expect(
            (midway: midway < 1 && midway > faded, faded: faded < 1),
            (midway: true, faded: true),
          );
        },
      );

      testWidgets('when /config is written in its composer and Send clicked, '
          'then nothing is sent, and the composer still holds /config.', (
        tester,
      ) async {
        await showCoordinator(tester, backend);
        await typeInComposer(tester, '/config');

        await clickSend(tester);

        expect([backend.sent.length, fieldHolds(tester)], [0, '/config']);
      });

      testWidgets(
        'when /model is written in its composer and Send clicked, '
        "then the agent's card opens, nothing is sent, and the composer empties.",
        (tester) async {
          await showCoordinator(tester, backend);
          await typeInComposer(tester, '/model');

          await clickSend(tester);

          expect(
            [
              find.byType(AgentCard).evaluate().length,
              backend.sent.length,
              fieldHolds(tester),
            ],
            [1, 0, ''],
          );
        },
      );

      testWidgets(
        'when /config is written in its composer and Escape pressed, '
        "then its terminal's line closes, and the composer still holds /config.",
        (tester) async {
          await showCoordinator(tester, backend);
          await typeInComposer(tester, '/config');

          await press(tester, LogicalKeyboardKey.escape);

          expect(
            [mentionList.evaluate().length, fieldHolds(tester)],
            [0, '/config'],
          );
        },
      );

      testWidgets(
        'when compact is picked from /comp, Explain written ahead of it and to me after it, and the message sent, '
        'then the server gets the words as you wrote them, Explain /compact to me, with no command to run.',
        (tester) async {
          await showCoordinator(tester, backend);
          await typeInComposer(tester, '/comp');
          await press(tester, LogicalKeyboardKey.enter);
          await typeInComposer(tester, 'Explain ${fieldHolds(tester)}');
          await typeOn(tester, 'to me');

          await clickSend(tester);

          expect(
            [backend.sent.single.$2, backend.chipsSent.length],
            ['Explain /compact to me', 0],
          );
        },
      );
    },
  );

  group(
    "Given Ruddr Coordinator open on the desktop, ruddr's files and serverpod's folder on the machine,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ShortcutsPage.backend());

      testWidgets(
        'when Read #term is written in its composer, '
        "then the list shows ruddr's files whose paths hold term, those whose names hold it first, each with its extension.",
        (tester) async {
          await showCoordinator(tester, backend);

          await typeInComposer(tester, 'Read #term');

          expect(linesListed(tester), [
            'FILES',
            'ruddr',
            'docs/features/terminal.md',
            'md',
            'ruddr_flutter/lib/src/shell/live_terminal.dart',
            'dart',
            'ruddr_server/lib/src/agents/live_terminal.dart',
            'dart',
            'design/terminal/index.html',
            'html',
          ]);
        },
      );

      testWidgets(
        'when Compare with #~/code/serverpod/CON is written in its composer, '
        'then the list shows CODE_OF_CONDUCT.md and CONTRIBUTING.md of that folder, under Files on this machine.',
        (tester) async {
          await showCoordinator(tester, backend);

          await typeInComposer(
            tester,
            'Compare with #~/code/serverpod/CON',
          );

          expect(linesListed(tester), [
            'FILES',
            'on this machine',
            '~/code/serverpod/CODE_OF_CONDUCT.md',
            'md',
            '~/code/serverpod/CONTRIBUTING.md',
            'md',
          ]);
        },
      );

      testWidgets(
        'when #~/code/serverpod/do is written in its composer and Enter pressed on its docs folder, '
        'then the composer holds that folder, and the list shows what it holds, getting-started.md and upgrading.md.',
        (tester) async {
          await showCoordinator(tester, backend);
          await typeInComposer(tester, '#~/code/serverpod/do');

          await press(tester, LogicalKeyboardKey.enter);

          expect(
            [fieldHolds(tester), ...namesListed(tester)],
            [
              '#~/code/serverpod/docs/',
              '~/code/serverpod/docs/getting-started.md',
              '~/code/serverpod/docs/upgrading.md',
            ],
          );
        },
      );

      testWidgets(
        "when serverpod's README.md is picked from Compare with #~/code/serverpod/REA, "
        "then the composer's chip shows its whole path, as no project's worktree holds it.",
        (tester) async {
          await showCoordinator(tester, backend);
          await typeInComposer(
            tester,
            'Compare with #~/code/serverpod/REA',
          );

          await press(tester, LogicalKeyboardKey.enter);

          expect(picksIn(tester, composerField), [
            '#/home/you/code/serverpod/README.md',
          ]);
        },
      );

      testWidgets(
        "when serverpod's README.md is picked from Compare with #~/code/serverpod/REA, first written after it, and the message sent, "
        'then the server gets its chip as its whole path on the machine, /home/you/code/serverpod/README.md.',
        (tester) async {
          await showCoordinator(tester, backend);
          await typeInComposer(
            tester,
            'Compare with #~/code/serverpod/REA',
          );
          await press(tester, LogicalKeyboardKey.enter);
          await typeOn(tester, 'first');

          await clickSend(tester);

          expect(
            backend.chipsSent.single.$2.single.value,
            '/home/you/code/serverpod/README.md',
          );
        },
      );
    },
  );

  testWidgets(
    'Given Ruddr Coordinator open on the desktop, your home folder on the machine holding My Notes, which holds draft.md, '
    'when #~/My is written in its composer and Enter pressed on My Notes, '
    'then the list shows what My Notes holds, draft.md.',
    (tester) async {
      final backend = ShortcutsPage.backend()
        ..machineFolders['~/'] = [
          (
            name: 'My Notes',
            path: '~/My Notes',
            full: '/home/you/My Notes',
            folder: true,
          ),
        ]
        ..machineFolders['~/My Notes/'] = [
          (
            name: 'draft.md',
            path: '~/My Notes/draft.md',
            full: '/home/you/My Notes/draft.md',
            folder: false,
          ),
        ];
      await showCoordinator(tester, backend);
      await typeInComposer(tester, '#~/My');

      await press(tester, LogicalKeyboardKey.enter);

      expect(namesListed(tester), ['~/My Notes/draft.md']);
    },
  );

  testWidgets(
    "Given Ruddr Coordinator open on the desktop, ruddr's files with LICENSE at its root, "
    'when LICENSE is picked from Read #LIC and the message sent, '
    'then your bubble draws it back as its chip, as Claude Code got it.',
    (tester) async {
      final backend = ShortcutsPage.backend()
        ..tellFile(
          const FilesFile(
            worktree: ShortcutsPage.worktree,
            path: 'LICENSE',
            full: '${ShortcutsPage.worktree}/LICENSE',
          ),
        );
      await showCoordinator(tester, backend);
      await typeInComposer(tester, 'Read #LIC');
      await press(tester, LogicalKeyboardKey.enter);

      await clickSend(tester);

      expect(picksIn(tester, find.byType(ThreadView)), ['#LICENSE']);
    },
  );

  testWidgets(
    'Given Ruddr Coordinator open on the desktop, Claude Code listing your test skill, and a server that takes each message whose agent never writes it back, '
    r'when the test chip is picked in Use $te, to pin written after it, the message sent, and Send again clicked once its 10 s are up, '
    r'then the server gets it again as it went first, Use $test to pin with the test chip where $test stands.',
    (tester) async {
      final backend = Unwritten(
        chats: [ShortcutsPage.coordinator, ShortcutsPage.appReviewer],
      )..shortcuts = {ShortcutsPage.coordinator.id: ShortcutsPage.claudeLists};
      await showCoordinator(tester, backend);
      await typeInComposer(tester, r'Use $te');
      await press(tester, LogicalKeyboardKey.enter);
      await typeOn(tester, 'to pin');
      await clickSend(tester);
      await tester.pump(const Duration(seconds: 10));
      await settle(tester);

      await tester.tap(find.text('Send again'));
      await settle(tester);

      const chip = MessageChip(
        kind: ChipKind.skill,
        start: 4,
        end: 9,
        value: 'test',
      );
      expect(
        [
          for (final (_, text) in backend.sent) text,
          for (final (_, chips) in backend.chipsSent) ...chips,
        ],
        [r'Use $test to pin', r'Use $test to pin', chip, chip],
      );
    },
  );

  testWidgets(
    "Given Ruddr Coordinator open on the phone, ruddr's files, "
    'when Read #ruddr_server/lib/src/agents/live is written in its composer, '
    'then its row cuts the long path at its left, keeping live_terminal.dart.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await showCoordinator(tester, ShortcutsPage.backend());

      await typeInComposer(tester, 'Read #ruddr_server/lib/src/agents/live');

      expect(
        linesListed(tester)[1],
        allOf(startsWith('…'), endsWith('/agents/live_terminal.dart')),
      );
    },
  );
}
