import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/phone_decision.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'from_agents_test.dart' show tapLine;

/// Starts the app as a desktop drawing on [backend], and shows [chat]'s
/// thread, its cards with their decisions.
Future<void> showChatOn(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await readDecisions(tester);
  await showChat(tester, chat);
  await settle(tester);
}

/// Shows [chat]'s thread as the phone holds it, on [backend], its cards
/// with their decisions.
Future<void> showPhoneChatOn(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
) async {
  setPhoneDrawingSize(tester);
  await pumpFrame(tester, PhoneChat(chat: chat), backend: backend);
  await readDecisions(tester);
  await settle(tester);
}

/// The decision card in the open chat's thread.
Finder get decisionCard => find.byType(DecisionCardView);

/// The words the decision card draws, in reading order.
List<String> cardWords(WidgetTester tester) => wordsIn(tester, decisionCard);

/// How far the thread's piece that holds the decision card stands open: 1
/// while the card stands, less as it folds away, and none once it has.
double cardOpen(WidgetTester tester) {
  final piece = find.ancestor(
    of: decisionCard,
    matching: find.byType(FoldTransition),
  );
  if (piece.evaluate().isEmpty) return 0;
  return tester.widget<FoldTransition>(piece.first).sizeFactor.value;
}

/// How far the thread's piece that holds what [finder] finds stands open: 1
/// while it stands, less while it opens in or folds away.
double pieceOpen(WidgetTester tester, Finder finder) => tester
    .widget<FoldTransition>(
      find
          .ancestor(
            of: finder,
            matching: find.descendant(
              of: find.byType(ThreadView),
              matching: find.byType(FoldTransition),
            ),
          )
          .last,
    )
    .sizeFactor
    .value;

/// How far the thread's piece that holds P8's settled line stands open: 1
/// once it stands, less while it opens in.
double lineOpen(WidgetTester tester) =>
    pieceOpen(tester, find.byType(SettledCardLine));

/// The thread's information line for [item].
Finder lineFor(ThreadItem item) => find.byWidgetPredicate(
  (widget) => widget is InfoLine && widget.item.id == item.id,
);

/// Where the decision card's foot is, from the window's top.
double cardFoot(WidgetTester tester) => tester.getBottomLeft(decisionCard).dy;

/// The thread's information line that says [what], as `Settled P8`.
Finder infoLine(String what) => find.byWidgetPredicate(
  (widget) => widget is InfoLineRow && widget.what == what,
);

/// The words the decision lines in the open chat's thread draw, line by
/// line from the top, as the thread reads them.
List<String> lineWords(WidgetTester tester) {
  final lines = [
    for (final element in find.byType(DecisionLineView).evaluate())
      (
        top: (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
        line: element,
      ),
  ]..sort((a, b) => a.top.compareTo(b.top));
  return [
    for (final (top: _, :line) in lines)
      ...wordsIn(tester, find.byElementPredicate((each) => each == line)),
  ];
}

void main() {
  group("Given Design pages' thread with P8's card, P8 waiting at v2,", () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
        },
      ),
    );

    testWidgets(
      'when the chat shows, '
      'then the card reads its kind, topic and time, its question and its options with their captures, over Open decision.',
      (tester) async {
        await showChatOn(tester, backend, DecisionsPage.designPages.id);

        expect(cardWords(tester), [
          'DECISION',
          'topic: Shell · P8',
          '14:31',
          "Where does the live app's window go?",
          'A',
          'Docked, with Expand',
          '8 captures',
          'B',
          'Always its own window',
          '8 captures',
          'Open decision',
        ]);
      },
    );

    testWidgets(
      'when you open the run under its card, which rests on the patch, '
      'then its lines read your note on A with its words, and the patch to v2 of A.',
      (tester) async {
        await showChatOn(tester, backend, DecisionsPage.designPages.id);

        await tapLine(tester, 'Patched P8');

        expect(lineWords(tester), [
          'Your note on P8 · A',
          'Pop-out or the expand button that we have already added',
          'Patched P8',
          'v2 · A',
        ]);
      },
    );

    testWidgets('when Open decision is clicked, '
        'then P8 opens in the side panel.', (tester) async {
      await showChatOn(tester, backend, DecisionsPage.designPages.id);

      await tester.tap(
        find.descendant(of: decisionCard, matching: find.text('Open decision')),
      );
      await settle(tester);

      expect(
        wordsIn(tester, find.byType(DecisionPane)),
        contains(DecisionsPage.p8Question),
      );
    });

    testWidgets("when P8's agent settles it on A, "
        'then once its card has folded away, none is left in the thread.', (
      tester,
    ) async {
      await showChatOn(tester, backend, DecisionsPage.designPages.id);

      backend
        ..tellView(DecisionsPage.p8.id, DecisionsPage.p8Settled)
        ..decisions = DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(state: DecisionState.settled),
        );
      await deliver(tester);
      await settle(tester);

      expect(decisionCard, findsNothing);
    });

    testWidgets("when P8's agent settles it on A, "
        'then halfway through its card has partly folded away.', (
      tester,
    ) async {
      await showChatOn(tester, backend, DecisionsPage.designPages.id);

      backend
        ..tellView(DecisionsPage.p8.id, DecisionsPage.p8Settled)
        ..decisions = DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(state: DecisionState.settled),
        );
      await deliver(tester);
      await tester.pump(midMotion);

      expect(cardOpen(tester), inExclusiveRange(0, 1));
    });

    testWidgets("when P8's agent settles it on A, "
        "then nothing moves any more within motion.md's limit.", (
      tester,
    ) async {
      await showChatOn(tester, backend, DecisionsPage.designPages.id);

      backend
        ..tellView(DecisionsPage.p8.id, DecisionsPage.p8Settled)
        ..decisions = DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(state: DecisionState.settled),
        );
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets(
    "Given reduced motion, Design pages' thread with P8's card, P8 waiting at v2, "
    "when P8's agent settles it on A, "
    'then one frame folds its card away whole, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      final backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
        },
      );
      await showChatOn(tester, backend, DecisionsPage.designPages.id);

      backend
        ..tellView(DecisionsPage.p8.id, DecisionsPage.p8Settled)
        ..decisions = DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(state: DecisionState.settled),
        );
      await deliver(tester);

      expect((cardOpen(tester), tester.hasRunningAnimations), (0.0, false));
    },
  );

  group("Given P8's waiting card alone in Design pages' thread,", () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: [DecisionsPage.p8Card],
        },
      ),
    );

    testWidgets("when P8's agent settles it on A, "
        'then its card keeps its foot as it starts folding away.', (
      tester,
    ) async {
      await showChatOn(tester, backend, DecisionsPage.designPages.id);
      final before = cardFoot(tester);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.p8.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);

      expect(cardFoot(tester), moreOrLessEquals(before));
    });

    testWidgets("when P8's agent settles it on A, "
        'then halfway through, its line has partly opened in.', (tester) async {
      await showChatOn(tester, backend, DecisionsPage.designPages.id);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.p8.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);
      await tester.pump(midMotion);

      expect(lineOpen(tester), inExclusiveRange(0, 1));
    });

    testWidgets("when P8's agent settles it on A, "
        'then once its card has folded away, its line stands whole.', (
      tester,
    ) async {
      await showChatOn(tester, backend, DecisionsPage.designPages.id);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.p8.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);
      await settle(tester);

      expect((lineOpen(tester), decisionCard.evaluate().length), (1.0, 0));
    });
  });

  testWidgets(
    "Given reduced motion and P8's waiting card alone in Design pages' thread, "
    "when P8's agent settles it on A, "
    'then one frame shows its line whole where its card stood, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      final backend = DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: [DecisionsPage.p8Card],
        },
      );
      await showChatOn(tester, backend, DecisionsPage.designPages.id);
      final before = cardFoot(tester);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.p8.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);

      expect(lineOpen(tester), 1);
      expect(
        tester.getBottomLeft(find.byType(SettledCardLine)).dy,
        moreOrLessEquals(before),
      );
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    "Given P8's waiting card in Design pages' thread above the coordinator's reply and your answer's line, "
    "when P8's agent settles it on A, "
    'then its card keeps its foot as it starts folding away.',
    (tester) async {
      final backend = DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: [
            DecisionsPage.p8Card,
            AgentMessage(
              id: 'waits',
              at: DateTime(2026, 11, 6, 14, 32),
              text: 'I will wait for your answer.',
            ),
            DecisionsPage.p8AnswerLine,
          ],
        },
      );
      await showChatOn(tester, backend, DecisionsPage.designPages.id);
      final before = cardFoot(tester);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.p8.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);

      expect(cardFoot(tester), moreOrLessEquals(before));
    },
  );

  group(
    "Given P8's waiting card in Design pages' thread between two runs, the coordinator's word to the prototyper above it and the lines for your note and the patch below it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
          threads: {
            DecisionsPage.designPages.id: DecisionsPage.designPagesRunsThread,
          },
        ),
      );

      testWidgets("when P8's agent settles it on A, "
          'then its card keeps its foot as it starts folding away.', (
        tester,
      ) async {
        await showChatOn(tester, backend, DecisionsPage.designPages.id);
        final before = cardFoot(tester);

        backend.decisions = DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(state: DecisionState.settled),
        );
        await deliver(tester);

        expect(cardFoot(tester), moreOrLessEquals(before));
      });

      testWidgets(
        "when P8's agent settles it on A, "
        'then halfway through, the run above it has partly folded away into the one below.',
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);

          backend.decisions = DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(state: DecisionState.settled),
          );
          await deliver(tester);
          await tester.pump(midMotion);

          expect(
            pieceOpen(tester, lineFor(DecisionsPage.toPrototyper)),
            inExclusiveRange(0, 1),
          );
        },
      );

      testWidgets(
        "when P8's agent settles it on A, "
        "then once its card has folded away, one run holds the word to the prototyper, P8's line, and the lines for your note and the patch.",
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);

          backend.decisions = DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(state: DecisionState.settled),
          );
          await deliver(tester);
          await settle(tester);

          expect(
            [
              for (final run in find.byType(InfoRun).evaluate())
                (run.widget as InfoRun).run.lines,
            ],
            [
              [
                isA<TeamCall>().having(
                  (line) => line.id,
                  'id',
                  DecisionsPage.toPrototyper.id,
                ),
                isA<SettledCard>().having(
                  (line) => line.card.id,
                  'card',
                  DecisionsPage.p8Card.id,
                ),
                isA<DecisionLine>().having(
                  (line) => line.id,
                  'id',
                  DecisionsPage.p8NoteLine.id,
                ),
                isA<DecisionLine>().having(
                  (line) => line.id,
                  'id',
                  DecisionsPage.p8PatchLine.id,
                ),
              ],
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion and P8's waiting card in Design pages' thread between two runs, the coordinator's word to the prototyper above it and the lines for your note and the patch below it, "
    "when P8's agent settles it on A, "
    'then a frame later one run stands where the three did, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      final backend = DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesRunsThread,
        },
      );
      await showChatOn(tester, backend, DecisionsPage.designPages.id);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.p8.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);
      await tester.pump();

      expect(
        (
          find.byType(InfoRun).evaluate().length,
          decisionCard.evaluate().length,
          tester.hasRunningAnimations,
        ),
        (1, 0, false),
      );
    },
  );

  testWidgets("Given P8's waiting card in Design pages' thread, "
      "when Search's own decision changes its question, "
      "then Design pages' thread isn't built again.", (tester) async {
    final backend = DecisionsPage.backend(
      threads: {
        DecisionsPage.designPages.id: [DecisionsPage.p8Card],
      },
    );
    await showChatOn(tester, backend, DecisionsPage.designPages.id);
    final thread = tester.element(find.byType(ThreadView));
    final hook = debugOnRebuildDirtyWidget;
    addTearDown(() => debugOnRebuildDirtyWidget = hook);
    var built = 0;
    debugOnRebuildDirtyWidget = (element, builtOnce) {
      if (element == thread) built++;
      hook?.call(element, builtOnce);
    };

    backend.decisions = DecisionsPage.decisionsWith(
      DecisionsPage.search.copyWith(question: 'Which empty state wins?'),
    );
    await deliver(tester);
    debugOnRebuildDirtyWidget = hook;

    expect(built, 0);
  });

  testWidgets("Given Design pages' thread with P8's card, P8 waiting at v1, "
      'when its agent patches A, as v2, '
      "then the card reads A's new title.", (tester) async {
    final backend = DecisionsPage.backend(
      threads: {DecisionsPage.designPages.id: DecisionsPage.designPagesThread},
    );
    await showChatOn(tester, backend, DecisionsPage.designPages.id);

    backend.tellView(DecisionsPage.p8.id, DecisionsPage.p8Patched);
    await deliver(tester);
    await settle(tester);

    expect(cardWords(tester), [
      'DECISION',
      'topic: Shell · P8',
      '14:31',
      "Where does the live app's window go?",
      'A',
      'Docked, with Expand',
      '8 captures',
      'B',
      'Always its own window',
      '8 captures',
      'Open decision',
    ]);
  });

  testWidgets(
    "Given Design pages' thread once P8 settled on your answer of A, "
    "when you open the run where its card stood, which rests on the coordinator's words on the settle, "
    "then your answer's line reads You answered P8, with A's title.",
    (tester) async {
      await showChatOn(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(state: DecisionState.settled),
          ),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
          threads: {
            DecisionsPage.designPages.id:
                DecisionsPage.designPagesSettledThread,
          },
        ),
        DecisionsPage.designPages.id,
      );

      await tapLine(
        tester,
        "Settled P8 on A. B's captures are gone, and the implementer builds A "
        'next.',
      );

      expect(lineWords(tester), [
        'Your note on P8 · A',
        'Pop-out or the expand button that we have already added',
        'Patched P8',
        'v2 · A',
        'You answered P8',
        'A · Docked, with Expand',
      ]);
    },
  );

  group(
    "Given Design pages' thread once P8 settled on your answer of A, its row naming A as chosen,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(
              state: DecisionState.settled,
              chosen: const [TitledOption('A', 'Docked, with Expand')],
            ),
          ),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
          threads: {
            DecisionsPage.designPages.id:
                DecisionsPage.designPagesSettledThread,
          },
        ),
      );

      testWidgets(
        'when the chat shows, '
        "then no card stands for P8, whose line is folded in the run where the card stood, resting on the coordinator's words.",
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);

          expect(
            (
              decisionCard.evaluate().length,
              infoLine('Settled P8').evaluate().length,
              find
                  .textContaining("Settled P8 on A. B's captures are gone")
                  .evaluate()
                  .length,
            ),
            (0, 0, 1),
          );
        },
      );

      testWidgets(
        'when you open the run where its card stood, in full, '
        "then its first line reads Settled P8, then A with its title, above your note's.",
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);

          await tapLine(
            tester,
            "Settled P8 on A. B's captures are gone, and the implementer "
            'builds A next.',
          );
          await tapLine(tester, '1 more');

          expect(wordsIn(tester, infoLine('Settled P8')), [
            'Settled P8',
            'A · Docked, with Expand',
          ]);
          expect(
            tester.getTopLeft(infoLine('Settled P8')).dy,
            lessThan(tester.getTopLeft(infoLine('Your note on P8 · A')).dy),
          );
        },
      );

      testWidgets('with the run where its card stood open in full, '
          "when you click P8's line, "
          'then P8 opens in the side panel.', (tester) async {
        await showChatOn(tester, backend, DecisionsPage.designPages.id);
        await tapLine(
          tester,
          "Settled P8 on A. B's captures are gone, and the implementer "
          'builds A next.',
        );
        await tapLine(tester, '1 more');

        await tester.tap(infoLine('Settled P8'));
        await settle(tester);

        expect(
          wordsIn(tester, find.byType(DecisionPane)),
          contains(DecisionsPage.p8Question),
        );
      });
    },
  );

  testWidgets(
    "Given Design pages' thread once P8 was built on A, its row naming A as chosen, "
    'when you open the run where its card stood, in full, '
    'then its first line reads Built P8, then A with its title.',
    (tester) async {
      await showChatOn(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(
              state: DecisionState.built,
              chosen: const [TitledOption('A', 'Docked, with Expand')],
            ),
          ),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
          threads: {
            DecisionsPage.designPages.id:
                DecisionsPage.designPagesSettledThread,
          },
        ),
        DecisionsPage.designPages.id,
      );

      await tapLine(
        tester,
        "Settled P8 on A. B's captures are gone, and the implementer builds A "
        'next.',
      );
      await tapLine(tester, '1 more');

      expect(wordsIn(tester, infoLine('Built P8')), [
        'Built P8',
        'A · Docked, with Expand',
      ]);
    },
  );

  testWidgets(
    "Given Observações's thread with its list's check card, the check done, its row naming its question, "
    'when the chat shows, '
    "then the card is a line that reads Done, then the check's question.",
    (tester) async {
      await showChatOn(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.listCheck.copyWith(
              state: DecisionState.settled,
              question: 'Observações list',
            ),
          ),
          threads: {
            ChatState.observacoes.id: [DecisionsPage.listCheckCard],
          },
        ),
        ChatState.observacoes.id,
      );

      expect(decisionCard, findsNothing);
      expect(wordsIn(tester, infoLine('Done')), ['Done', 'Observações list']);
    },
  );

  testWidgets(
    "Given the phone, Design pages' thread once P8 settled on your answer of A, the run where its card stood open in full, "
    "when you tap P8's line, "
    'then P8 opens on its own screen.',
    (tester) async {
      await showPhoneChatOn(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(
              state: DecisionState.settled,
              chosen: const [TitledOption('A', 'Docked, with Expand')],
            ),
          ),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
          threads: {
            DecisionsPage.designPages.id:
                DecisionsPage.designPagesSettledThread,
          },
        ),
        DecisionsPage.designPages.id,
      );
      await tapLine(
        tester,
        "Settled P8 on A. B's captures are gone, and the implementer builds A "
        'next.',
      );
      await tapLine(tester, '1 more');

      await tester.tap(infoLine('Settled P8'));
      await tester.pump();

      expect(
        ProviderScope.containerOf(
          tester.element(find.byType(PhoneChat)),
        ).read(phoneDecisionProvider),
        DecisionsPage.p8.id,
      );
    },
  );

  testWidgets(
    "Given Design pages' thread with P17's card, Design pages going on with A, "
    'when the chat shows, '
    "then the card's head says it goes on with A, in place of its time.",
    (tester) async {
      await showChatOn(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(DecisionsPage.p17),
          threads: {
            DecisionsPage.designPages.id: [
              DecisionCard(
                id: 'decision:17',
                at: DateTime(2026, 11, 6, 14, 31),
                decision: DecisionsPage.p17.id,
              ),
            ],
          },
        ),
        DecisionsPage.designPages.id,
      );

      expect(cardWords(tester).take(3), [
        'DECISION',
        'topic: Shell · P17',
        'Not blocking · goes on with A',
      ]);
    },
  );

  testWidgets("Given Brief's thread with P3's card, of several choices, "
      'when the chat shows, '
      "then the card's head says it takes several.", (tester) async {
    await showChatOn(
      tester,
      DecisionsPage.backend(
        threads: {DecisionsPage.brief.id: DecisionsPage.briefThread},
      ),
      DecisionsPage.brief.id,
    );

    expect(cardWords(tester).take(3), [
      'DECISION',
      'topic: Prototypes · P3 · several',
      '10:24',
    ]);
  });

  group("Given Observações's thread with its list's check card,", () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        threads: {
          ChatState.observacoes.id: [DecisionsPage.listCheckCard],
        },
      ),
    );

    testWidgets(
      'when the chat shows, '
      'then the card reads Check, its topic and time, its question and its context, over Done and Note.',
      (tester) async {
        await showChatOn(tester, backend, ChatState.observacoes.id);

        expect(cardWords(tester), [
          'CHECK',
          'topic: Observacoes · C1',
          '14:06',
          'Observações list',
          'The list is ready to check in the live app.',
          'Done',
          'Note',
        ]);
      },
    );

    testWidgets('when Done is clicked, '
        'then your answer goes at once, with no note.', (tester) async {
      await showChatOn(tester, backend, ChatState.observacoes.id);

      await tester.tap(
        find.descendant(of: decisionCard, matching: find.text('Done')),
      );
      await deliver(tester);

      expect(
        [
          for (final (decision, entry) in backend.decided)
            [decision, entry.kind, entry.options, entry.version, entry.text],
        ],
        [
          [
            DecisionsPage.listCheck.id,
            DecisionEntryKind.answer,
            <String>[],
            1,
            null,
          ],
        ],
      );
    });

    testWidgets('when Note is clicked, '
        'then the check opens in the side panel, its field taking your keys.', (
      tester,
    ) async {
      await showChatOn(tester, backend, ChatState.observacoes.id);

      await tester.tap(
        find.descendant(of: decisionCard, matching: find.text('Note')),
      );
      await settle(tester);

      expect(
        tester.widget<EditableText>(decisionWords).focusNode.hasFocus,
        isTrue,
      );
    });
  });

  testWidgets(
    "Given Observações's thread with its list's check card and your Done on it at 14:10, "
    'when the chat shows, '
    'then its line reads You answered C1, Done.',
    (tester) async {
      final done = DecisionEntry(
        id: 'n1',
        kind: DecisionEntryKind.answer,
        at: DateTime(2026, 11, 6, 14, 10),
        version: 1,
      );
      await showChatOn(
        tester,
        DecisionsPage.backend(
          threads: {
            ChatState.observacoes.id: [
              DecisionsPage.listCheckCard,
              DecisionLine(
                id: 'decision:31:n1',
                at: done.at,
                decision: DecisionsPage.listCheck.id,
                entry: done,
              ),
            ],
          },
        ),
        ChatState.observacoes.id,
      );

      expect(lineWords(tester), ['You answered C1', 'Done']);
    },
  );

  testWidgets("Given the phone, Design pages' thread with P8's card, "
      'when the chat shows, '
      'then the card ends in Open decision, as on the desktop.', (
    tester,
  ) async {
    await showPhoneChatOn(
      tester,
      DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        threads: {
          DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
        },
      ),
      DecisionsPage.designPages.id,
    );

    expect(cardWords(tester), [
      'DECISION',
      'topic: Shell · P8',
      '14:31',
      "Where does the live app's window go?",
      'A',
      'Docked, with Expand',
      '8 captures',
      'B',
      'Always its own window',
      '8 captures',
      'Open decision',
    ]);
  });

  testWidgets(
    "Given the phone, Observações's thread with its list's check card, "
    'when the chat shows, '
    'then the card offers Done and Note, as on the desktop.',
    (tester) async {
      await showPhoneChatOn(
        tester,
        DecisionsPage.backend(
          threads: {
            ChatState.observacoes.id: [DecisionsPage.listCheckCard],
          },
        ),
        ChatState.observacoes.id,
      );

      expect(cardWords(tester), [
        'CHECK',
        'topic: Observacoes · C1',
        '14:06',
        'Observações list',
        'The list is ready to check in the live app.',
        'Done',
        'Note',
      ]);
    },
  );
}
