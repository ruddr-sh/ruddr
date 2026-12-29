import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'decision_goes_back_test.dart' show p8Alone;
import 'decision_origin_test.dart' show showDesignPages;
import 'decision_passing_test.dart' show p8A;
import 'up_one_level_test.dart' show openP8FromItsCard;

// Done and Answer take your press in its own frame (the owner, 2026-11-21:
// "Clicking "Done" on a decision is still not immediate, which invites
// clicking again"; L197): the button reads as taken in the frame you press
// it and takes no other press until the server takes it or refuses it; a
// check's card folds as answered in that frame (A425). A check's card says
// why its Done didn't go.

/// Opens P8 from its card in Design pages' chat, and picks A.
Future<void> openP8AndPickA(WidgetTester tester, FakeBackend backend) async {
  await showDesignPages(tester, backend);
  await openP8FromItsCard(tester);
  await tester.tap(inPanel(find.text(p8A)));
  await settle(tester);
}

/// Starts the desktop on [backend] and shows Observações's chat.
Future<void> showObservacoes(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, overrides: overrides);
  await readDecisions(tester);
  await showChat(tester, ChatState.observacoes.id);
}

/// The Done on the check's card in the chat.
final cardDone = find.descendant(
  of: find.byType(DecisionCardView),
  matching: find.widgetWithText(Button, 'Done'),
);

/// Whether [button] takes a press.
bool takesPress(WidgetTester tester, Finder button) =>
    tester.widget<Button>(button).onPressed != null;

/// How many of your notes and answers to decision [decision] the server
/// took.
int takenFor(FakeBackend backend, DecisionId decision) =>
    backend.decided.where((each) => each.$1 == decision).length;

void main() {
  group(
    "Given P8's card in Design pages' thread, P8 the one decision on you there, "
    'and the server slow to take answers,',
    () {
      late FakeBackend backend;
      late Completer<void> takes;

      setUp(() {
        // Sync, as it is made outside the test's clock: it hands on as it
        // completes.
        takes = Completer.sync();
        backend = p8Alone()..decidedAfter = takes.future;
      });

      testWidgets(
        'when P8 is opened from its card, A picked and Answer A clicked, '
        'then in the next frame Answer A reads as taken, taking no press.',
        (tester) async {
          await openP8AndPickA(tester, backend);

          await tester.tap(footButton('Answer A'));
          await tester.pump();

          expect(takesPress(tester, footButton('Answer A')), isFalse);
        },
      );

      testWidgets(
        'when P8 is opened from its card, A picked, Answer A clicked twice and the server takes it, '
        'then the server took the one answer.',
        (tester) async {
          await openP8AndPickA(tester, backend);
          final answer = tester.getCenter(footButton('Answer A'));

          await tester.tapAt(answer);
          await tester.pump();
          await tester.tapAt(answer);
          await tester.pump();
          takes.complete();
          await tester.pump();
          await settle(tester);

          expect(takenFor(backend, DecisionsPage.p8.id), 1);
        },
      );
    },
  );

  group("Given Observações's screen check's card in its chat, waiting on you, "
      'and the server slow to take answers,', () {
    late FakeBackend backend;
    late Completer<void> takes;

    setUp(() {
      // Sync, as it is made outside the test's clock: it hands on as it
      // completes.
      takes = Completer.sync();
      backend = DecisionsPage.backend(
        threads: {
          ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
        },
      )..decidedAfter = takes.future;
    });

    testWidgets(
      'when its Done is clicked, '
      'then in the next frame its card reads Done · waits on Observações, as answered (A425).',
      (tester) async {
        await showObservacoes(tester, backend);

        await tester.tap(cardDone);
        await tester.pump();

        expect(
          find.descendant(
            of: find.byType(DecisionCardView),
            matching: find.text('Done · waits on Observações'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('when its Done is clicked twice and the server takes it, '
        'then the server took the one answer.', (tester) async {
      await showObservacoes(tester, backend);

      await tester.tap(cardDone);
      await tester.pump();
      await tester.tap(cardDone, warnIfMissed: false);
      await tester.pump();
      takes.complete();
      await tester.pump();
      await settle(tester);

      expect(takenFor(backend, DecisionsPage.screenCheck.id), 1);
    });
  });

  group("Given Observações's screen check's card in its chat, waiting on you, "
      'and the server refusing answers to it, as it settled meanwhile,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        threads: {
          ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
        },
      )..refusals[DecisionsPage.screenCheck.id] = 'C1 is settled already',
    );

    testWidgets('when its Done is clicked, '
        'then the card says why it was not sent.', (tester) async {
      await showObservacoes(tester, backend);

      await tester.tap(cardDone);
      await settle(tester);

      expect(
        find.descendant(
          of: find.byType(DecisionCardView),
          matching: find.text('Not sent · C1 is settled already'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when its Done is clicked, '
        'then its Done takes a press again.', (tester) async {
      await showObservacoes(tester, backend);

      await tester.tap(cardDone);
      await settle(tester);

      expect(takesPress(tester, cardDone), isTrue);
    });
  });
}
