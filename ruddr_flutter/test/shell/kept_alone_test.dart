import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/shell/pause.dart' show HeldLine;

import '../support/app.dart';
import '../support/kept_not_sent.dart' show keptMessage;
import '../support/mentions.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart';
import 'agent_card_test.dart' show chooseAgent;
import 'box_lists_test.dart' show clickSend, typeOn;
import 'mention_picker_test.dart' show fieldHolds, press;

// A command an agent's terminal keeps only typed alone, as Codex's `/goal`,
// which opens a menu there, and sets a goal with words after it (A573, over
// S775; shortcuts.md, *Typed whole, a command the terminal keeps says so*).

/// Takes [words] out of what the open chat's composer holds, and lets what
/// that opens come to rest.
Future<void> takeOut(WidgetTester tester, String words) =>
    typeInComposer(tester, fieldHolds(tester).replaceFirst(words, ''));

/// Presses Edit under your message that wasn't sent, which brings it back
/// into the open chat's composer, and lets that come to rest.
Future<void> editKept(WidgetTester tester) async {
  await tester.tap(find.text('Edit'));
  await deliver(tester);
  await settle(tester);
}

/// How many messages came to [backend] from a box, those it refused too: one
/// Send holds back is none of them.
int triesOn(FakeBackend backend) =>
    backend.sent.length + backend.keptRefused.length;

/// Opens a new chat with + from where the app stands, has its Agent row
/// name Codex, and lets the chat come to rest.
Future<void> openNewCodexChat(WidgetTester tester) async {
  await chooseNewChat(tester);
  await settle(tester);
  await chooseAgent(tester, 'Codex');
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given app-reviewer open on the desktop, Codex listing goal and compact, and its terminal keeping goal typed alone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ShortcutsPage.codexListing(
          const ['goal', 'compact'],
          keptAlone: const {'goal'},
        ),
      );

      testWidgets(
        'when /goal is written in its composer, '
        "then the list's place says goal is for Codex's terminal, and Send sends nothing until you change it (shortcuts/p2 A).",
        (tester) async {
          await showReviewer(tester, backend);

          await typeInComposer(tester, '/goal');

          expect(linesListed(tester), [
            "goal is for Codex's terminal",
            'Open its terminal to run it. Send sends nothing until you change '
                'it.',
          ]);
        },
      );

      testWidgets('when /goal and a space are written in its composer, '
          "then the list's place says goal is for Codex's terminal.", (
        tester,
      ) async {
        await showReviewer(tester, backend);

        await typeInComposer(tester, '/goal ');

        expect(namesListed(tester), ["goal is for Codex's terminal"]);
      });

      testWidgets('when /goal is written in its composer and Send clicked, '
          'then nothing is sent, and the composer still holds /goal.', (
        tester,
      ) async {
        await showReviewer(tester, backend);
        await typeInComposer(tester, '/goal');

        await clickSend(tester);

        expect(
          (sent: triesOn(backend), field: fieldHolds(tester)),
          (sent: 0, field: '/goal'),
        );
      });

      testWidgets('when Ship the beta is written after /goal in its composer, '
          'then the line about its terminal closes.', (tester) async {
        await showReviewer(tester, backend);
        await typeInComposer(tester, '/goal');

        await typeOn(tester, ' Ship the beta');

        expect(mentionList, findsNothing);
      });

      testWidgets(
        'when /goal Ship the beta is written in its composer and Send clicked, '
        'then Codex gets those words, and the composer empties.',
        (tester) async {
          await showReviewer(tester, backend);
          await typeInComposer(tester, '/goal Ship the beta');

          await clickSend(tester);

          expect(
            (sent: backend.sent.single.$2, field: fieldHolds(tester)),
            (sent: '/goal Ship the beta', field: ''),
          );
        },
      );

      testWidgets(
        'when Ship the beta is written after /goal in its composer and taken out again, and Send clicked, '
        "then its line says goal is for Codex's terminal again, and nothing is sent.",
        (tester) async {
          await showReviewer(tester, backend);
          await typeInComposer(tester, '/goal Ship the beta');

          await takeOut(tester, 'Ship the beta');
          await clickSend(tester);

          expect(
            (
              line: namesListed(tester).join(),
              sent: triesOn(backend),
              field: fieldHolds(tester),
            ),
            (line: "goal is for Codex's terminal", sent: 0, field: '/goal '),
          );
        },
      );

      testWidgets(
        'when /goal is written in its composer, Escape pressed, and words written after /goal and taken out again, '
        "then its line closes at Escape, and says goal is for Codex's terminal again as the words go.",
        (tester) async {
          await showReviewer(tester, backend);
          await typeInComposer(tester, '/goal');

          await press(tester, LogicalKeyboardKey.escape);
          final atEscape = namesListed(tester).join();
          await typeOn(tester, ' Ship the beta');
          await takeOut(tester, ' Ship the beta');

          expect(
            (atEscape: atEscape, again: namesListed(tester).join()),
            (atEscape: '', again: "goal is for Codex's terminal"),
          );
        },
      );

      testWidgets(
        'when goal is picked from /go and Send clicked, '
        "then the line says goal is for Codex's terminal, nothing is sent, and the composer still holds its chip.",
        (tester) async {
          await showReviewer(tester, backend);
          await typeInComposer(tester, '/go');
          await press(tester, LogicalKeyboardKey.enter);

          await clickSend(tester);

          expect(
            (
              line: namesListed(tester).join(),
              sent: triesOn(backend),
              field: picksIn(tester, composerField).join(),
            ),
            (line: "goal is for Codex's terminal", sent: 0, field: '/goal'),
          );
        },
      );

      testWidgets(
        'when goal is picked from /go, Ship the beta written after it, and Send clicked, '
        'then Codex gets /goal Ship the beta, with goal as the command you picked and the space its chip keeps before it.',
        (tester) async {
          await showReviewer(tester, backend);
          await typeInComposer(tester, '/go');
          await press(tester, LogicalKeyboardKey.enter);
          await typeOn(tester, 'Ship the beta');

          await clickSend(tester);

          expect(
            [backend.sent.single.$2, ...backend.chipsSent.single.$2],
            [
              ' /goal Ship the beta',
              const MessageChip(
                kind: ChipKind.command,
                start: 1,
                end: 6,
                value: 'goal',
              ),
            ],
          );
        },
      );

      testWidgets('when /compact is written in its composer and Send clicked, '
          'then Codex gets it, as its terminal keeps goal alone.', (
        tester,
      ) async {
        await showReviewer(tester, backend);
        await typeInComposer(tester, '/compact');

        await clickSend(tester);

        expect(backend.sent.single.$2, '/compact');
      });
    },
  );

  group(
    "Given app-reviewer paused and open on the desktop, Codex's terminal keeping goal typed alone,",
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = ShortcutsPage.codexListing(
          const ['goal'],
          keptAlone: const {'goal'},
        );
        await backend.pause(ShortcutsPage.appReviewer.id);
      });

      testWidgets('when /goal is written in its composer and Send clicked, '
          'then nothing is held for it, and the composer still holds /goal.', (
        tester,
      ) async {
        await showReviewer(tester, backend);
        await typeInComposer(tester, '/goal');

        await clickSend(tester);

        expect(
          (
            held: find.byType(HeldLine).evaluate().length,
            sent: triesOn(backend),
            field: fieldHolds(tester),
          ),
          (held: 0, sent: 0, field: '/goal'),
        );
      });

      testWidgets(
        'when /goal Ship the beta is written in its composer and Send clicked, '
        'then it is held for it, and the composer empties.',
        (tester) async {
          await showReviewer(tester, backend);
          await typeInComposer(tester, '/goal Ship the beta');

          await clickSend(tester);

          expect(
            (
              held: find.byType(HeldLine).evaluate().length,
              field: fieldHolds(tester),
            ),
            (held: 1, field: ''),
          );
        },
      );
    },
  );

  group(
    "Given your /goal Ship the beta left Not sent in app-reviewer, open on the desktop, Codex's terminal keeping goal typed alone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            ShortcutsPage.codexListing(
              const ['goal'],
              keptAlone: const {'goal'},
            )..write(ShortcutsPage.appReviewer.id, [
              keptMessage('/goal Ship the beta', notSent: 'its agent ended'),
            ]),
      );

      testWidgets(
        'when Edit is clicked, its words are taken out of the composer, and Send clicked, '
        "then the line says goal is for Codex's terminal, and nothing is sent.",
        (tester) async {
          await showReviewer(tester, backend);
          await editKept(tester);

          await takeOut(tester, 'Ship the beta');
          await clickSend(tester);

          expect(
            (
              line: namesListed(tester).join(),
              sent: triesOn(backend),
              field: picksIn(tester, composerField).join(),
            ),
            (line: "goal is for Codex's terminal", sent: 0, field: '/goal'),
          );
        },
      );

      testWidgets(
        'when Edit is clicked, beta is made release in the composer, and Send clicked, '
        'then /goal Ship the release goes to Codex.',
        (tester) async {
          await showReviewer(tester, backend);
          await editKept(tester);
          await typeInComposer(
            tester,
            fieldHolds(tester).replaceFirst('beta', 'release'),
          );

          await clickSend(tester);

          expect(backend.sent.single.$2.trim(), '/goal Ship the release');
        },
      );
    },
  );

  group(
    "Given a new chat on Codex open on the desktop, Codex listing goal, and its terminal keeping goal typed alone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ShortcutsPage.codexListing(
          const ['goal'],
          keptAlone: const {'goal'},
        ),
      );

      testWidgets(
        'when /goal is written in its box and Send clicked, '
        "then the line says goal is for Codex's terminal, no agent starts, and the box still holds /goal.",
        (tester) async {
          await showReviewer(tester, backend);
          await openNewCodexChat(tester);
          await typeInComposer(tester, '/goal');

          await clickSend(tester);

          expect(
            (
              line: namesListed(tester).join(),
              started: backend.launched.length,
              field: fieldHolds(tester),
            ),
            (line: "goal is for Codex's terminal", started: 0, field: '/goal'),
          );
        },
      );

      testWidgets(
        'when /goal Ship the beta is written in its box and Send clicked, '
        'then Codex starts with those words.',
        (tester) async {
          await showReviewer(tester, backend);
          await openNewCodexChat(tester);
          await typeInComposer(tester, '/goal Ship the beta');

          await clickSend(tester);

          final (kind, _, words, _, _) = backend.launched.single;
          expect(
            (kind: kind, words: words),
            (kind: AgentKind.codex, words: '/goal Ship the beta'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given app-reviewer open on the desktop, Codex listing goal, from a server that doesn't say its terminal keeps it typed alone, "
    'when /goal is written in its composer and Send clicked, '
    'then /goal goes to Codex, as it did.',
    (tester) async {
      final backend = ShortcutsPage.codexListing(const [
        'goal',
      ], keptAlone: const {});
      await showReviewer(tester, backend);
      await typeInComposer(tester, '/goal');

      await clickSend(tester);

      expect(backend.sent.single.$2, '/goal');
    },
  );
}
