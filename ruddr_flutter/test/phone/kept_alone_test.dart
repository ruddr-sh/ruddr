import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/shell/pause.dart' show HeldLine;

import '../shell/box_lists_test.dart' show clickSend, typeOn;
import '../shell/kept_alone_test.dart'
    show editKept, openNewCodexChat, takeOut, triesOn;
import '../shell/mention_picker_test.dart' show fieldHolds;
import '../support/app.dart';
import '../support/kept_not_sent.dart' show keptMessage;
import '../support/mentions.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart';

// A command an agent's terminal keeps only typed alone says so on the phone
// too, and goes with words after it (A573, over S775), as on the desktop
// (shell/kept_alone_test).

void main() {
  readsSemantics();

  group(
    "Given app-reviewer open on the phone, Codex listing goal, and its terminal keeping goal typed alone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ShortcutsPage.codexListing(
          const ['goal'],
          keptAlone: const {'goal'},
        ),
      );

      testWidgets(
        'when /goal is written in its composer, '
        "then the list's place says goal is for Codex's terminal, and Send sends nothing until you change it (shortcuts/p2 A).",
        (tester) async {
          setPhoneDrawingSize(tester);
          await showReviewer(tester, backend);

          await typeInComposer(tester, '/goal');

          expect(linesListed(tester), [
            "goal is for Codex's terminal",
            'Open its terminal to run it. Send sends nothing until you change '
                'it.',
          ]);
        },
      );

      testWidgets(
        'when /goal and a space are written in its composer and ↑ tapped, '
        "then the line says goal is for Codex's terminal, and nothing is sent.",
        (tester) async {
          setPhoneDrawingSize(tester);
          await showReviewer(tester, backend);
          await typeInComposer(tester, '/goal ');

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
        'when Ship the beta is written after /goal in its composer and ↑ tapped, '
        'then Codex gets /goal Ship the beta, and the composer empties.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await showReviewer(tester, backend);
          await typeInComposer(tester, '/goal');
          await typeOn(tester, ' Ship the beta');

          await clickSend(tester);

          expect(
            (sent: backend.sent.single.$2, field: fieldHolds(tester)),
            (sent: '/goal Ship the beta', field: ''),
          );
        },
      );

      testWidgets(
        'when Ship the beta is written after /goal in its composer and taken out again, and ↑ tapped, '
        "then its line says goal is for Codex's terminal again, and nothing is sent.",
        (tester) async {
          setPhoneDrawingSize(tester);
          await showReviewer(tester, backend);
          await typeInComposer(tester, '/goal Ship the beta');

          await takeOut(tester, 'Ship the beta');
          await clickSend(tester);

          expect(
            (line: namesListed(tester).join(), sent: triesOn(backend)),
            (line: "goal is for Codex's terminal", sent: 0),
          );
        },
      );
    },
  );

  group(
    "Given your /goal Ship the beta left Not sent in app-reviewer, open on the phone, Codex's terminal keeping goal typed alone,",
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
        'when Edit is tapped, its words are taken out of the composer, and ↑ tapped, '
        "then the line says goal is for Codex's terminal, and nothing is sent.",
        (tester) async {
          setPhoneDrawingSize(tester);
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
        'when Edit is tapped, beta is made release in the composer, and ↑ tapped, '
        'then /goal Ship the release goes to Codex.',
        (tester) async {
          setPhoneDrawingSize(tester);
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
    "Given app-reviewer paused and open on the phone, Codex's terminal keeping goal typed alone,",
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = ShortcutsPage.codexListing(
          const ['goal'],
          keptAlone: const {'goal'},
        );
        await backend.pause(ShortcutsPage.appReviewer.id);
      });

      testWidgets('when /goal is written in its composer and ↑ tapped, '
          'then nothing is held for it, and the composer still holds /goal.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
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
        'when /goal Ship the beta is written in its composer and ↑ tapped, '
        'then it is held for it, and the composer empties.',
        (tester) async {
          setPhoneDrawingSize(tester);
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
    "Given a new chat on Codex open on the phone, Codex listing goal, and its terminal keeping goal typed alone,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ShortcutsPage.codexListing(
          const ['goal'],
          keptAlone: const {'goal'},
        ),
      );

      testWidgets(
        'when /goal is written in its box and ↑ tapped, '
        "then the line says goal is for Codex's terminal, no agent starts, and the box still holds /goal.",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);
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
        'when /goal Ship the beta is written in its box and ↑ tapped, '
        'then Codex starts with those words.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);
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
}
