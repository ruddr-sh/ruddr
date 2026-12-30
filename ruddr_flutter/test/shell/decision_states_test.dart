import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart' show MessageChip;
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/semantics.dart';

// A decision's states in round 2 of design page 2 (round2.html): waiting
// on you, answered and waiting on its agent with its options locked, back
// on you once its agent replies, and settled; as the side panel, the chat's
// card and Needs you say them.

/// 14:41, when you answer, as the round's drawing has it.
final at1441 = DateTime(2026, 11, 6, 14, 41);

/// The card state's backend with [decisions], telling the time of what it
/// takes as [at], and Design pages' thread with P8's card.
FakeBackend backendWith(List<Decision> decisions, {required DateTime at}) =>
    DecisionsPage.backend(
      decisions: decisions,
      clock: Clock.fixed(at),
      threads: {
        DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread,
      },
    );

/// The card state's chats on a backend with [decisions], their [views]
/// and [threads], which takes the first answer once [release] completes,
/// and refuses each other one once it took the first, as the server, which
/// takes one answer at a time, refuses a second until its agent replies.
class HeldAnswersBackend extends FakeBackend {
  HeldAnswersBackend({
    required super.decisions,
    required Map<DecisionId, DecisionView> views,
    required super.threads,
  }) : super(chats: DecisionsPage.chats, decisionViews: views);

  // Made as the test first needs them, in its fake time's zone, which
  // runs what waits on them: one made in setUp's would never run it.
  late final release = Completer<void>();
  late final _taken = Completer<void>();

  /// How many answers it was asked to take.
  var asked = 0;

  @override
  Future<DecisionEntry> answerDecision(
    DecisionId id, {
    required int version,
    required List<String> options,
    String? note,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    bool withNotes = false,
    String? sendId,
    DraftPlace? box,
  }) async {
    if (asked++ > 0) {
      await _taken.future;
      throw const Refused(
        'C1 is answered: it takes another answer once its agent replies',
      );
    }
    await release.future;
    final entry = await super.answerDecision(
      id,
      version: version,
      options: options,
      note: note,
      images: images,
      chips: chips,
      withNotes: withNotes,
      sendId: sendId,
      box: box,
    );
    _taken.complete();
    return entry;
  }
}

/// Observações's question and screen check, which its agent goes on
/// without, and [waiting], the decisions that wait on you.
List<Decision> onlyWaiting(List<Decision> waiting) => [
  DecisionsPage.observacoesQuestion,
  DecisionsPage.screenCheck,
  ...waiting,
];

/// Clicks P8's A in the side panel, then Answer A, and lets the server take
/// it and what it moves end.
Future<void> answerA(WidgetTester tester) async {
  await tester.tap(inPanel(find.text('Docked, with Pop out')));
  await settle(tester);
  await clickFoot(tester, 'Answer A');
  await settle(tester);
}

/// Opens decision [id] in the side panel again, once an answer took the
/// panel back (L180), and waits out what it moves.
Future<void> openAgain(WidgetTester tester, DecisionId id) async {
  openDecision(tester, id);
  await tester.pump();
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given P8 the one decision waiting on you, in the side panel, at 14:41,',
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = backendWith(onlyWaiting([DecisionsPage.p8]), at: at1441),
      );

      testWidgets('when you answer A and open it again, '
          'then its pill reads Answered · waits on Design pages.', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await answerA(tester);
        await openAgain(tester, DecisionsPage.p8.id);

        expect(
          inPanel(find.text('Answered · waits on Design pages')),
          findsOneWidget,
        );
      });

      testWidgets(
        'when you answer A and open it again, '
        'then its band says your answer locks its options until Design pages replies.',
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);

          await answerA(tester);
          await openAgain(tester, DecisionsPage.p8.id);

          expect(
            inPanel(
              find.text(
                'You answered A at 14:41, so its options are locked until '
                'Design pages settles it or replies. You can still add notes.',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when you answer A and open it again, '
          'then A is ticked and B is not.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await answerA(tester);
        await openAgain(tester, DecisionsPage.p8.id);

        expect(
          [
            for (final label in [
              'A. Docked, with Pop out',
              'B. Always its own window',
            ])
              tester.getSemantics(optionOf(label)),
          ],
          [isSemantics(isChecked: true), isSemantics(isChecked: false)],
        );
      });

      testWidgets('when you answer A and open it again, '
          'then A says it is your answer, at 14:41.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await answerA(tester);
        await openAgain(tester, DecisionsPage.p8.id);

        expect(
          inOption('A. Docked, with Pop out', 'Your answer, at 14:41'),
          findsOneWidget,
        );
      });

      testWidgets('when you answer A, open it again and click B, '
          'then B stays unpicked.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerA(tester);
        await openAgain(tester, DecisionsPage.p8.id);

        await tester.tap(inPanel(find.text('Always its own window')));
        await settle(tester);

        expect(
          tester.getSemantics(optionOf('B. Always its own window')),
          isSemantics(isChecked: false),
        );
        expect(footButton('Answer B'), findsNothing);
      });

      testWidgets('when you answer A and open it again, '
          'then the field asks for a note for Design pages.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await answerA(tester);
        await openAgain(tester, DecisionsPage.p8.id);

        expect(
          inFoot(find.text('Add a note for Design pages')),
          findsOneWidget,
        );
      });

      testWidgets(
        'when you answer A, open it again, and then write a note and send it, '
        'then the server takes the note.',
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);
          await answerA(tester);
          await openAgain(tester, DecisionsPage.p8.id);

          await writeInDecision(tester, "At the panel's width.");
          await clickFoot(tester, 'Send');

          final (id, note) = backend.decided.last;
          expect(id, DecisionsPage.p8.id);
          expect(note.kind, DecisionEntryKind.note);
          expect(note.text, "At the panel's width.");
        },
      );

      testWidgets('when you answer A, '
          "then Design pages' row no longer counts it, gold 1 before.", (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        final before = countsOn(tester, 'Design pages');

        await answerA(tester);

        expect(
          (
            before: before,
            rows: chatRowOf('Design pages').evaluate().length,
            after: countsOn(tester, 'Design pages'),
          ),
          (before: 'gold 1', rows: 1, after: ''),
        );
      });

      testWidgets('when you answer A, '
          "then midway Design pages' gold count is folding away.", (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await tester.tap(inPanel(find.text('Docked, with Pop out')));
        await settle(tester);

        await clickFoot(tester, 'Answer A');
        await tester.pump(midMotion);

        expect(goldOpen(tester, 'Design pages'), inExclusiveRange(0, 1));
      });

      testWidgets('when you send a note alone, '
          'then its pill reads Waits on Design pages.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await writeInDecision(tester, 'Which preset?');
        await clickFoot(tester, 'Send');
        await settle(tester);

        expect(inPanel(find.text('Waits on Design pages')), findsOneWidget);
      });

      testWidgets('when you send a note alone, and then click A, '
          'then the field offers Answer A.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await writeInDecision(tester, 'Which preset?');
        await clickFoot(tester, 'Send');
        await settle(tester);

        // The note sent shows at the foot, A over what's in sight.
        await tester.ensureVisible(inPanel(find.text('Docked, with Pop out')));
        await settle(tester);
        await tester.tap(inPanel(find.text('Docked, with Pop out')));
        await settle(tester);

        expect(footButton('Answer A'), findsOneWidget);
      });
    },
  );

  group(
    'Given P8 the one decision waiting on you, answered A in the side panel at 14:41 and opened there again,',
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = backendWith(onlyWaiting([DecisionsPage.p8]), at: at1441),
      );

      testWidgets('when Design pages replies to it, '
          'then its band says it waits on you again.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerA(tester);
        await openAgain(tester, DecisionsPage.p8.id);

        backend.replyToDecision(DecisionsPage.p8.id, 'At which width?');
        await deliver(tester);
        await settle(tester);

        expect(
          inPanel(
            find.text(
              'Design pages replied to your answer, so it waits on you again.',
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when Design pages replies to it, '
          'then its pill reads Waits on you.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerA(tester);
        await openAgain(tester, DecisionsPage.p8.id);

        backend.replyToDecision(DecisionsPage.p8.id, 'At which width?');
        await deliver(tester);
        await settle(tester);

        expect(inPanel(find.text('Waits on you')), findsOneWidget);
      });

      testWidgets('when Design pages replies to it, and you click B, '
          'then the field offers Answer B.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await answerA(tester);
        await openAgain(tester, DecisionsPage.p8.id);
        backend.replyToDecision(DecisionsPage.p8.id, 'At which width?');
        await deliver(tester);
        await settle(tester);

        await tester.tap(inPanel(find.text('Always its own window')));
        await settle(tester);

        expect(footButton('Answer B'), findsOneWidget);
      });
    },
  );

  testWidgets('Given P8 settled on A, as you answered, '
      'when it shows in the side panel, '
      'then its band says it settled on A as you answered.', (tester) async {
    final backend = DecisionsPage.backend(
      decisions: DecisionsPage.decisionsWith(
        DecisionsPage.p8.copyWith(
          state: DecisionState.settled,
          latestVersion: 2,
        ),
      ),
      views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
    );

    await showDecision(tester, backend, DecisionsPage.p8.id);

    expect(
      inPanel(find.textContaining('Settled on A at 14:44, as you answered')),
      findsOneWidget,
    );
  });

  group(
    "Given Observações's screen, a check, in the side panel, nothing else on you, at 14:41,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendWith([DecisionsPage.screenCheck], at: at1441),
      );

      testWidgets('when you click Done and open it again, '
          'then its pill reads Done · waits on Observações.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.screenCheck.id);

        await clickFoot(tester, 'Done');
        await settle(tester);
        await openAgain(tester, DecisionsPage.screenCheck.id);

        expect(
          inPanel(find.text('Done · waits on Observações')),
          findsOneWidget,
        );
      });

      testWidgets('when you click Done and open it again, '
          'then its band says it waits on Observações.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.screenCheck.id);

        await clickFoot(tester, 'Done');
        await settle(tester);
        await openAgain(tester, DecisionsPage.screenCheck.id);

        expect(
          inPanel(
            find.text(
              'You answered Done at 14:41, so it waits on Observações until '
              'it settles it or replies. You can still add notes.',
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when you click Done and open it again, '
          'then the field offers Done no more.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.screenCheck.id);

        await clickFoot(tester, 'Done');
        await settle(tester);
        await openAgain(tester, DecisionsPage.screenCheck.id);

        expect(footButton('Done'), findsNothing);
      });
    },
  );

  group(
    "Given Observações's release, a check asking for a go, in the side panel, nothing else on you, at 14:41,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendWith([DecisionsPage.releaseCheck], at: at1441),
      );

      testWidgets('when it shows, '
          'then its field offers Approve, and no Done.', (tester) async {
        await showDecision(tester, backend, DecisionsPage.releaseCheck.id);

        expect(
          [
            footButton('Approve'),
            footButton('Done'),
          ].map((button) => button.evaluate().length),
          [1, 0],
        );
      });

      testWidgets('when you click Approve and open it again, '
          'then its pill reads Approved · waits on Observações.', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.releaseCheck.id);

        await clickFoot(tester, 'Approve');
        await settle(tester);
        await openAgain(tester, DecisionsPage.releaseCheck.id);

        expect(
          inPanel(find.text('Approved · waits on Observações')),
          findsOneWidget,
        );
      });

      testWidgets('when you click Approve and open it again, '
          'then its band says you approved it and it waits on Observações.', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.releaseCheck.id);

        await clickFoot(tester, 'Approve');
        await settle(tester);
        await openAgain(tester, DecisionsPage.releaseCheck.id);

        expect(
          inPanel(
            find.text(
              'You approved at 14:41, so it waits on Observações until it '
              'settles it or replies. You can still add notes.',
            ),
          ),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    "Given Observações's release, a check asking for a go, approved at 14:41 and settled at 14:44, "
    'when it shows in the side panel, '
    'then its pill reads Approved and its band Approved at 14:44.',
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.releaseCheck.copyWith(
              state: DecisionState.settled,
              settledAt: DateTime(2026, 11, 6, 14, 44),
            ),
          ),
          views: {
            DecisionsPage.releaseCheck.id:
                DecisionsPage.releaseCheckSettledView,
          },
          clock: Clock.fixed(DateTime(2026, 11, 6, 14, 50)),
        ),
        DecisionsPage.releaseCheck.id,
      );

      expect(
        [
          inPanel(find.widgetWithText(DecisionPill, 'Approved')),
          inPanel(find.text('Approved at 14:44')),
        ].map((words) => words.evaluate().length),
        [1, 1],
      );
    },
  );

  group(
    "Given Design pages' thread with P8's card, P8 the one decision waiting on you, open in the side panel at 14:41,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = backendWith(onlyWaiting([DecisionsPage.p8]), at: at1441),
      );

      Future<void> showCardAndPanel(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await readDecisions(tester);
        await showChat(tester, DecisionsPage.designPages.id);
        openDecision(tester, DecisionsPage.p8.id);
        await tester.pump();
        await settle(tester);
      }

      testWidgets('when you answer A, '
          'then the card says Answered A · waits on Design pages.', (
        tester,
      ) async {
        await showCardAndPanel(tester);

        await answerA(tester);

        expect(
          find.descendant(
            of: find.byType(DecisionCardView),
            matching: find.text('Answered A · waits on Design pages'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when you answer A, '
          "then the card's Open decision is no longer its main button.", (
        tester,
      ) async {
        await showCardAndPanel(tester);

        await answerA(tester);

        expect(
          tester
              .widget<Button>(
                find.descendant(
                  of: find.byType(DecisionCardView),
                  matching: find.widgetWithText(Button, 'Open decision'),
                ),
              )
              .look,
          isNot(ButtonLook.primary),
        );
      });
    },
  );

  group(
    "Given Observações's screen check on its card in the chat and in the side panel, its answers on their way until the server takes them,",
    () {
      late HeldAnswersBackend backend;

      setUp(
        () => backend = HeldAnswersBackend(
          decisions: [DecisionsPage.screenCheck],
          views: {DecisionsPage.screenCheck.id: DecisionsPage.screenCheckView},
          threads: {
            ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
          },
        ),
      );

      Future<void> showCheck(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await readDecisions(tester);
        await showChat(tester, ChatState.observacoes.id);
        openDecision(tester, DecisionsPage.screenCheck.id);
        await tester.pump();
        await settle(tester);
      }

      Finder cardsDone() => find.descendant(
        of: find.byType(DecisionCardView),
        matching: find.text('Done'),
      );

      testWidgets(
        "when the panel's Done is clicked, "
        "then in the next frame the panel's Done stands as it gave it, taking no click again (A425; L197).",
        (tester) async {
          await showCheck(tester);

          await tester.tap(footButton('Done'));
          await tester.pump();

          expect(tester.widget<Button>(footButton('Done')).onPressed, isNull);
        },
      );

      testWidgets(
        "when the card's Done is clicked, "
        "then in the next frame the panel's Done stands as it gave it, taking no click again (A425; L197).",
        (tester) async {
          await showCheck(tester);

          await tester.tap(cardsDone());
          await tester.pump();

          expect(tester.widget<Button>(footButton('Done')).onPressed, isNull);
        },
      );

      testWidgets(
        "when the card's Done is clicked twice before the server takes the first, "
        'then the server is asked for one answer.',
        (tester) async {
          await showCheck(tester);

          await tester.tap(cardsDone());
          await tester.pump();
          await tester.tap(cardsDone());
          await tester.pump();
          backend.release.complete();
          await deliver(tester);
          await settle(tester);

          expect(backend.asked, 1);
        },
      );

      testWidgets(
        "when the card's Done is clicked, the server takes it, and the check opened again, "
        'then the server was asked for one answer, and the panel shows no Not sent line.',
        (tester) async {
          await showCheck(tester);

          await tester.tap(cardsDone());
          await tester.pump();
          backend.release.complete();
          await deliver(tester);
          await settle(tester);
          await openAgain(tester, DecisionsPage.screenCheck.id);

          expect(
            (
              asked: backend.asked,
              notSent: inPanel(
                find.textContaining('Not sent'),
              ).evaluate().length,
            ),
            (asked: 1, notSent: 0),
          );
        },
      );
    },
  );
}
