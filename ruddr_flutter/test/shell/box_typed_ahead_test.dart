import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/shortcuts.dart';
import 'box_lists_test.dart' show clickSend;

// A box takes what you typed, not what its list showed a moment before
// (L699): a key goes by the words it holds as the key is pressed, drawn yet
// or not, and /model and /effort are Ruddr's own, which wait for no list.

/// Writes [words] in the open chat's composer and presses [keys] after them,
/// one after another, all before the next frame.
Future<void> typeAhead(
  WidgetTester tester,
  String words,
  List<LogicalKeyboardKey> keys,
) async {
  await tester.enterText(composerField, words);
  for (final key in keys) {
    await tester.sendKeyEvent(key);
  }
  await deliver(tester);
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given Ruddr Coordinator's box on the desktop, its agent listing simplify, test and dart-test-coverage-review,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ShortcutsPage.backend());

      testWidgets(
        r'when you type $te, which lists test, go on to $simplify and press Enter before the next frame, '
        'then simplify is picked, and nothing is sent.',
        (tester) async {
          await showCoordinator(tester, backend, frame: FakeFrame());
          await typeInComposer(tester, r'$te');

          await typeAhead(tester, r'$simplify', [LogicalKeyboardKey.enter]);

          expect(
            (picksIn(tester, composerField).join(), backend.sent.length),
            (r'$simplify', 0),
          );
        },
      );

      testWidgets(
        r'when you type $simplify in the empty box and press Enter before the next frame, '
        'then simplify is picked, and nothing is sent.',
        (tester) async {
          await showCoordinator(tester, backend, frame: FakeFrame());

          await typeAhead(tester, r'$simplify', [LogicalKeyboardKey.enter]);

          expect(
            (picksIn(tester, composerField).join(), backend.sent.length),
            (r'$simplify', 0),
          );
        },
      );

      testWidgets(
        r'when you type $te, which lists test, go on to $tez, which finds nothing, and press Enter before the next frame, '
        r'then your words go as you typed them, $tez.',
        (tester) async {
          await showCoordinator(tester, backend, frame: FakeFrame());
          await typeInComposer(tester, r'$te');

          await typeAhead(tester, r'$tez', [LogicalKeyboardKey.enter]);

          expect(backend.sent.single.$2, r'$tez');
        },
      );

      testWidgets(
        r'when you type $simplify, go back to $te and press ↓ and Enter before the next frame, '
        r'then the second that $te finds is picked, dart-test-coverage-review.',
        (tester) async {
          await showCoordinator(tester, backend, frame: FakeFrame());
          await typeInComposer(tester, r'$simplify');

          await typeAhead(tester, r'$te', [
            LogicalKeyboardKey.arrowDown,
            LogicalKeyboardKey.enter,
          ]);

          expect(
            picksIn(tester, composerField).join(),
            r'$dart-test-coverage-review',
          );
        },
      );

      testWidgets(
        'when you type /con, which lists context, go on to /init and press Enter before the next frame, '
        'then init is picked.',
        (tester) async {
          await showCoordinator(tester, backend, frame: FakeFrame());
          await typeInComposer(tester, '/con');

          await typeAhead(tester, '/init', [LogicalKeyboardKey.enter]);

          expect(picksIn(tester, composerField).join(), '/init');
        },
      );

      testWidgets(
        'when you type #term, which lists terminal.md, go on to #shortcuts and press Enter before the next frame, '
        'then shortcuts.md is picked.',
        (tester) async {
          await showCoordinator(tester, backend, frame: FakeFrame());
          await typeInComposer(tester, '#term');

          await typeAhead(tester, '#shortcuts', [LogicalKeyboardKey.enter]);

          expect(
            picksIn(tester, composerField).join(),
            contains('shortcuts.md'),
          );
        },
      );

      testWidgets(
        'when you type @x, which finds no one, go back to @app and press Enter before the next frame, '
        'then app-reviewer is mentioned.',
        (tester) async {
          await showCoordinator(tester, backend, frame: FakeFrame());
          await typeInComposer(tester, '@x');

          await typeAhead(tester, '@app', [LogicalKeyboardKey.enter]);

          expect(
            mentionsIn(tester, composerField).join(),
            contains('app-reviewer'),
          );
        },
      );
    },
  );

  group(
    "Given Ruddr Coordinator's box on the desktop, its agent's lists still on their way,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ShortcutsPage.backend()..shortcuts = {});

      testWidgets('when you type /model and send it, '
          "then its agent's card opens, and nothing is sent.", (tester) async {
        await showCoordinator(tester, backend, frame: FakeFrame());
        await typeInComposer(tester, '/model');

        await clickSend(tester);

        expect(
          (find.byType(AgentCard).evaluate().length, backend.sent.length),
          (1, 0),
        );
      });

      testWidgets('when you type /model and press Enter before the next frame, '
          "then its agent's card opens, and nothing is sent.", (tester) async {
        await showCoordinator(tester, backend, frame: FakeFrame());

        await typeAhead(tester, '/model', [LogicalKeyboardKey.enter]);

        expect(
          (find.byType(AgentCard).evaluate().length, backend.sent.length),
          (1, 0),
        );
      });

      testWidgets('when you type /effort and send it, '
          "then its agent's card opens, and nothing is sent.", (tester) async {
        await showCoordinator(tester, backend, frame: FakeFrame());
        await typeInComposer(tester, '/effort');

        await clickSend(tester);

        expect(
          (find.byType(AgentCard).evaluate().length, backend.sent.length),
          (1, 0),
        );
      });

      testWidgets('when you type /models and send it, '
          "then it goes to its agent, as it's no command of Ruddr's.", (
        tester,
      ) async {
        await showCoordinator(tester, backend, frame: FakeFrame());
        await typeInComposer(tester, '/models');

        await clickSend(tester);

        expect(backend.sent.single.$2, '/models');
      });
    },
  );
}
