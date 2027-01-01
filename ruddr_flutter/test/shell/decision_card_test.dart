import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';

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

/// How far the decision card's head, which reads [head] after its kind,
/// stands open: 1 while it stands, less as it folds away.
double headOpen(WidgetTester tester, String head) => tester
    .widget<SizeTransition>(
      find.ancestor(
        of: find.descendant(of: decisionCard, matching: find.text(head)),
        matching: find.descendant(
          of: decisionCard,
          matching: find.byWidgetPredicate(
            (widget) => widget is SizeTransition,
          ),
        ),
      ),
    )
    .sizeFactor
    .value;

/// Where the decision card's foot is, from the window's top.
double cardFoot(WidgetTester tester) => tester.getBottomLeft(decisionCard).dy;

/// The thread's runs and its decision card from the top, as `card` and
/// `run:` then each of its lines' ids.
List<String> runsAndCard(WidgetTester tester) {
  final pieces = [
    for (final element
        in find
            .descendant(
              of: find.byType(ThreadView),
              matching: find.byWidgetPredicate(
                (widget) => widget is InfoRun || widget is DecisionCardView,
              ),
            )
            .evaluate())
      (
        top: (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
        words: switch (element.widget) {
          InfoRun(:final run) =>
            'run: ${run.lines.map((line) => line.id).join(' ')}',
          _ => 'card',
        },
      ),
  ]..sort((a, b) => a.top.compareTo(b.top));
  return [for (final piece in pieces) piece.words];
}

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
  group(
    "Given Design pages' thread with P8's card, P8 waiting at v2, its agent's reply to your note in its thread,",
    () {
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
        'then the card reads its kind, topic and time, its question and its options with their captures, over Waits on you · Design pages replied and Open decision.',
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
            'Waits on you · Design pages replied',
            'Open decision',
          ]);
        },
      );

      testWidgets('when the chat shows, '
          "then the card's corners are those of a box in the page.", (
        tester,
      ) async {
        await showChatOn(tester, backend, DecisionsPage.designPages.id);

        final ground = tester.widget<DecoratedBox>(
          find
              .descendant(of: decisionCard, matching: find.byType(DecoratedBox))
              .first,
        );
        expect(
          (ground.decoration as BoxDecoration).borderRadius,
          BorderRadius.circular(Radii.card),
        );
      });

      testWidgets(
        'when you open the run under its card, which rests on the patch, '
        'then its lines read your note on A with its words, and the patch to v2 of A.',
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);

          await tapLine(tester, 'Patched Shell P8');

          expect(lineWords(tester), [
            'Your note on Shell P8 · A',
            'Pop-out or the expand button that we have already added',
            'Patched Shell P8',
            'v2 · A',
          ]);
        },
      );

      testWidgets('when Open decision is clicked, '
          'then P8 opens in the side panel.', (tester) async {
        await showChatOn(tester, backend, DecisionsPage.designPages.id);

        await tester.tap(
          find.descendant(
            of: decisionCard,
            matching: find.text('Open decision'),
          ),
        );
        await settle(tester);

        expect(
          wordsIn(tester, find.byType(DecisionPane)),
          contains(DecisionsPage.p8Question),
        );
      });

      testWidgets("when P8's question on its card is clicked, "
          'then P8 opens in the side panel.', (tester) async {
        await showChatOn(tester, backend, DecisionsPage.designPages.id);

        await tester.tap(
          find.descendant(
            of: decisionCard,
            matching: find.text(DecisionsPage.p8Question),
          ),
        );
        await settle(tester);

        expect(
          wordsIn(tester, find.byType(DecisionPane)),
          contains(DecisionsPage.p8Question),
        );
      });

      testWidgets(
        'when you open the run under its card and click Shell P8 in its patch\'s line, '
        'then P8 opens in the side panel.',
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);

          await tapLine(tester, 'Patched Shell P8');
          await tester.tapOnText(
            find.textRange
                .ofSubstring(
                  'Shell P8',
                  descendentOf: find.byType(DecisionLineView),
                )
                .last,
          );
          await settle(tester);

          expect(
            wordsIn(tester, find.byType(DecisionPane)),
            contains(DecisionsPage.p8Question),
          );
        },
      );

      testWidgets(
        'when you click Shell P8 in the line its run rests on, the patch\'s, '
        'then the run opens, and P8 stays closed.',
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);

          await tester.tapOnText(
            find.textRange.ofSubstring(
              'P8',
              descendentOf: find.byType(DecisionLineView),
            ),
          );
          await settle(tester);

          expect(
            [
              find.byType(DecisionPane).evaluate().length,
              find.byType(DecisionLineView).evaluate().length,
            ],
            [0, 2],
          );
        },
      );

      testWidgets(
        "when P8's agent settles it on A, its row naming A as chosen, "
        'then once it has shrunk, the card reads its question and Settled · A · Docked, with Expand.',
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);

          backend
            ..tellView(DecisionsPage.p8.id, DecisionsPage.p8Settled)
            ..decisions = DecisionsPage.decisionsWith(
              DecisionsPage.p8.copyWith(
                state: DecisionState.settled,
                chosen: const [TitledOption('A', 'Docked, with Expand')],
              ),
            );
          await deliver(tester);
          await settle(tester);

          expect(cardWords(tester), [
            "Where does the live app's window go?",
            'Settled · A · Docked, with Expand',
          ]);
        },
      );

      testWidgets("when P8's agent settles it on A, "
          "then halfway through, the card's head has partly folded away.", (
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

        expect(headOpen(tester, 'topic: Shell · P8'), inExclusiveRange(0, 1));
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
    },
  );

  testWidgets(
    "Given reduced motion, Design pages' thread with P8's card, P8 waiting at v2, "
    "when P8's agent settles it on A, its row naming A as chosen, "
    'then one frame shrinks the card to its question and Settled · A · Docked, with Expand, and nothing moves.',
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
          DecisionsPage.p8.copyWith(
            state: DecisionState.settled,
            chosen: const [TitledOption('A', 'Docked, with Expand')],
          ),
        );
      await deliver(tester);

      expect(cardWords(tester), [
        "Where does the live app's window go?",
        'Settled · A · Docked, with Expand',
      ]);
      expect(tester.hasRunningAnimations, isFalse);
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
        'then its card keeps its foot as it starts shrinking.', (tester) async {
      await showChatOn(tester, backend, DecisionsPage.designPages.id);
      final before = cardFoot(tester);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.p8.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);

      expect(cardFoot(tester), moreOrLessEquals(before));
    });

    testWidgets("when P8's agent settles it on A, "
        'then once it has shrunk, its card keeps its foot.', (tester) async {
      await showChatOn(tester, backend, DecisionsPage.designPages.id);
      final before = cardFoot(tester);

      backend.decisions = DecisionsPage.decisionsWith(
        DecisionsPage.p8.copyWith(state: DecisionState.settled),
      );
      await deliver(tester);
      await settle(tester);

      expect(cardFoot(tester), moreOrLessEquals(before));
    });
  });

  testWidgets(
    "Given reduced motion and P8's waiting card alone in Design pages' thread, "
    "when P8's agent settles it on A, "
    'then one frame shrinks its card, its foot where it stood, and nothing moves.',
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

      expect(cardWords(tester), [
        "Where does the live app's window go?",
        'Settled',
      ]);
      expect(cardFoot(tester), moreOrLessEquals(before));
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    "Given P8's waiting card in Design pages' thread above the coordinator's reply and your answer's line, "
    "when P8's agent settles it on A, "
    'then its card keeps its foot as it starts shrinking.',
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
          'then its card keeps its foot as it starts shrinking.', (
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
        "then once it has shrunk, its card still stands between the two runs, the word to the prototyper's and your note's and the patch's.",
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);

          backend.decisions = DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(state: DecisionState.settled),
          );
          await deliver(tester);
          await settle(tester);

          expect(runsAndCard(tester), [
            'run: ${DecisionsPage.toPrototyper.id}',
            'card',
            'run: ${DecisionsPage.p8NoteLine.id} ${DecisionsPage.p8PatchLine.id}',
          ]);
        },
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
      'Waits on you',
      'Open decision',
    ]);
  });

  testWidgets(
    "Given Design pages' thread once P8 settled on your answer of A, "
    "when you open the run under its card, which rests on the coordinator's words on the settle, "
    "then your answer's line reads You answered Shell P8, with A's title.",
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
        'Your note on Shell P8 · A',
        'Pop-out or the expand button that we have already added',
        'Patched Shell P8',
        'v2 · A',
        'You answered Shell P8',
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
        "then P8's card reads its question and Settled · A · Docked, with Expand.",
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);

          expect(cardWords(tester), [
            "Where does the live app's window go?",
            'Settled · A · Docked, with Expand',
          ]);
        },
      );

      testWidgets(
        'when the chat shows, '
        "then P8's card stands once, between the run of the word to the prototyper and the run under it, which holds your note and your answer as its lines and rests on the coordinator's words on the settle.",
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);

          expect(runsAndCard(tester), [
            'run: ${DecisionsPage.toPrototyper.id}',
            'card',
            'run: ${DecisionsPage.p8NoteLine.id} ${DecisionsPage.p8PatchLine.id} '
                '${DecisionsPage.p8AnswerLine.id} settled-p8',
          ]);
        },
      );

      testWidgets(
        "when you open the run under P8's card and click Shell P8 in your answer's line, "
        'then P8 opens in the side panel.',
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);
          await tapLine(
            tester,
            "Settled P8 on A. B's captures are gone, and the implementer builds A "
            'next.',
          );

          await tester.tapOnText(
            find.textRange.ofSubstring(
              'P8',
              descendentOf: find.byWidgetPredicate(
                (widget) =>
                    widget is DecisionLineView &&
                    widget.line.id == DecisionsPage.p8AnswerLine.id,
              ),
            ),
          );
          await settle(tester);

          expect(
            wordsIn(tester, find.byType(DecisionPane)),
            contains(DecisionsPage.p8Question),
          );
        },
      );

      testWidgets("when you click P8's card, "
          'then P8 opens in the side panel.', (tester) async {
        await showChatOn(tester, backend, DecisionsPage.designPages.id);

        await tester.tap(decisionCard);
        await settle(tester);

        expect(
          wordsIn(tester, find.byType(DecisionPane)),
          contains(DecisionsPage.p8Question),
        );
      });
    },
  );

  testWidgets(
    "Given Design pages' thread once P8 settled on your answer of A, the run under P8's card closed and resting on your answer's line, its row naming A as chosen, "
    "when you click Shell P8 in your answer's line, "
    'then P8 opens in the side panel.',
    (tester) async {
      final backend = DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(
            state: DecisionState.settled,
            chosen: const [TitledOption('A', 'Docked, with Expand')],
          ),
        ),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
        threads: {
          DecisionsPage.designPages.id: [
            ...DecisionsPage.designPagesThread,
            DecisionsPage.p8AnswerLine,
          ],
        },
      );
      await showChatOn(tester, backend, DecisionsPage.designPages.id);

      await tester.tapOnText(
        find.textRange.ofSubstring(
          'P8',
          descendentOf: find.byWidgetPredicate(
            (widget) =>
                widget is DecisionLineView &&
                widget.line.id == DecisionsPage.p8AnswerLine.id &&
                widget.resting,
          ),
        ),
      );
      await settle(tester);

      expect(
        wordsIn(tester, find.byType(DecisionPane)),
        contains(DecisionsPage.p8Question),
      );
    },
  );

  testWidgets(
    "Given Design pages' thread once P8 was built on A, its row naming A as chosen, "
    'when the chat shows, '
    "then P8's card reads its question and Built · A · Docked, with Expand.",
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

      expect(cardWords(tester), [
        "Where does the live app's window go?",
        'Built · A · Docked, with Expand',
      ]);
    },
  );

  testWidgets(
    "Given Observações's thread with its list's check card among its agent's calls, the check done, "
    'when the chat shows, '
    "then the card reads the check's question and Done.",
    (tester) async {
      await showChatOn(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
          ),
          threads: {
            ChatState.observacoes.id: [
              ToolCall(
                id: 'run',
                at: DateTime(2026, 11, 6, 14, 5),
                name: 'Bash',
                summary: 'flutter run -d windows',
              ),
              DecisionsPage.screenCheckCard,
              ToolCall(
                id: 'wait',
                at: DateTime(2026, 11, 6, 14, 7),
                name: 'Bash',
                summary: 'ruddr decision wait c1',
              ),
              ToolCall(
                id: 'status',
                at: DateTime(2026, 11, 6, 14, 10),
                name: 'Bash',
                summary: 'git status',
              ),
            ],
          },
        ),
        ChatState.observacoes.id,
      );

      expect(cardWords(tester), ['Observações screen', 'Done']);
    },
  );

  group(
    "Given the phone, Design pages' thread once P8 settled on your answer of A, its row naming A as chosen,",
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
        "then P8's card reads its question and Settled · A · Docked, with Expand, as on the desktop.",
        (tester) async {
          await showPhoneChatOn(tester, backend, DecisionsPage.designPages.id);

          expect(cardWords(tester), [
            "Where does the live app's window go?",
            'Settled · A · Docked, with Expand',
          ]);
        },
      );

      testWidgets("when you tap P8's card, "
          'then P8 opens on its own screen.', (tester) async {
        await showPhoneChatOn(tester, backend, DecisionsPage.designPages.id);

        await tester.tap(decisionCard);
        await tester.pump();

        expect(
          ProviderScope.containerOf(
            tester.element(find.byType(PhoneChat)),
          ).read(sidePanelProvider).decisionShown,
          DecisionsPage.p8.id,
        );
      });
    },
  );

  group(
    "Given the phone, Design pages' thread with P8's card, P8 waiting at v2, its agent's reply to your note in its thread,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
          threads: {
            DecisionsPage.designPages.id: DecisionsPage.designPagesThread,
          },
        ),
      );

      testWidgets("when you tap P8's question on its card, "
          'then P8 opens on its own screen.', (tester) async {
        await showPhoneChatOn(tester, backend, DecisionsPage.designPages.id);

        await tester.tap(
          find.descendant(
            of: decisionCard,
            matching: find.text(DecisionsPage.p8Question),
          ),
        );
        await tester.pump();

        expect(
          ProviderScope.containerOf(
            tester.element(find.byType(PhoneChat)),
          ).read(sidePanelProvider).decisionShown,
          DecisionsPage.p8.id,
        );
      });

      testWidgets(
        'when you open the run under its card and tap P8 in its patch\'s line, '
        'then P8 opens on its own screen.',
        (tester) async {
          await showPhoneChatOn(tester, backend, DecisionsPage.designPages.id);

          await tapLine(tester, 'Patched Shell P8');
          await tester.tapOnText(
            find.textRange
                .ofSubstring(
                  'Shell P8',
                  descendentOf: find.byType(DecisionLineView),
                )
                .last,
          );
          await tester.pump();

          expect(
            ProviderScope.containerOf(
              tester.element(find.byType(PhoneChat)),
            ).read(sidePanelProvider).decisionShown,
            DecisionsPage.p8.id,
          );
        },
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
          ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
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
          'Observações screen',
          'Ready to check in the live app.',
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
            DecisionsPage.screenCheck.id,
            DecisionEntryKind.answer,
            <String>[],
            1,
            null,
          ],
        ],
      );
    });

    testWidgets('when its question is clicked, '
        'then the check opens in the side panel.', (tester) async {
      await showChatOn(tester, backend, ChatState.observacoes.id);

      await tester.tap(
        find.descendant(
          of: decisionCard,
          matching: find.text('Observações screen'),
        ),
      );
      await settle(tester);

      expect(
        wordsIn(tester, find.byType(DecisionPane)),
        contains('Observações screen'),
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

  group(
    "Given Observações's thread with its release's check card, a check asking for a go,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(DecisionsPage.releaseCheck),
          threads: {
            ChatState.observacoes.id: [DecisionsPage.releaseCheckCard],
          },
        ),
      );

      testWidgets(
        'when the chat shows, '
        'then the card reads Check, its topic and time, its question and its context, over Approve and Note.',
        (tester) async {
          await showChatOn(tester, backend, ChatState.observacoes.id);

          expect(cardWords(tester), [
            'CHECK',
            'topic: Observacoes · C2',
            '14:08',
            'Release Observações screen',
            'It goes to the live app once you approve.',
            'Approve',
            'Note',
          ]);
        },
      );

      testWidgets('when Approve is clicked, '
          'then its foot reads Approved · waits on Observações.', (
        tester,
      ) async {
        await showChatOn(tester, backend, ChatState.observacoes.id);

        await tester.tap(
          find.descendant(of: decisionCard, matching: find.text('Approve')),
        );
        await deliver(tester);
        await settle(tester);

        expect(
          find.descendant(
            of: decisionCard,
            matching: find.text('Approved · waits on Observações'),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when its agent settles it, '
        'then once it has shrunk, the card reads its question and Approved.',
        (tester) async {
          await showChatOn(tester, backend, ChatState.observacoes.id);

          backend
            ..tellView(
              DecisionsPage.releaseCheck.id,
              DecisionsPage.releaseCheckSettledView,
            )
            ..decisions = DecisionsPage.decisionsWith(
              DecisionsPage.releaseCheck.copyWith(state: DecisionState.settled),
            );
          await deliver(tester);
          await settle(tester);

          expect(cardWords(tester), ['Release Observações screen', 'Approved']);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages' thread with a patch of Shell P8 and then one of Decisions page P8, two topics' decisions of one code, "
    'when you open the run they stand in, '
    'then each line names its own: Patched Shell P8, and Patched Decisions page P8.',
    (tester) async {
      final pageP8 = Decision(
        id: const DecisionId(80),
        project: DecisionsPage.p8.project,
        topic: 'decisions-page',
        code: 'p8',
        chat: DecisionsPage.designPages.id,
        state: DecisionState.waiting,
        kind: DecisionKind.one,
        latestVersion: 2,
        openedAt: DateTime(2026, 11, 6, 14, 31),
      );
      await showChatOn(
        tester,
        DecisionsPage.backend(
          decisions: [...DecisionsPage.decisions, pageP8],
          threads: {
            DecisionsPage.designPages.id: [
              DecisionLine(
                id: 'decision:8:patch',
                at: DateTime(2026, 11, 6, 14, 38),
                decision: DecisionsPage.p8.id,
                entry: DecisionEntry(
                  kind: DecisionEntryKind.patch,
                  at: DateTime(2026, 11, 6, 14, 38),
                  version: 2,
                  block: 'A',
                ),
              ),
              DecisionLine(
                id: 'decision:80:patch',
                at: DateTime(2026, 11, 6, 14, 39),
                decision: pageP8.id,
                entry: DecisionEntry(
                  kind: DecisionEntryKind.patch,
                  at: DateTime(2026, 11, 6, 14, 39),
                  version: 2,
                  block: 'q',
                ),
              ),
            ],
          },
        ),
        DecisionsPage.designPages.id,
      );

      await tapLine(tester, 'Patched Decisions page P8');

      expect(lineWords(tester), [
        'Patched Shell P8',
        'v2 · A',
        'Patched Decisions page P8',
        'v2 · the question',
      ]);
    },
  );

  testWidgets(
    "Given Observações's thread with its release's check card, a check asking for a go, and your approval of it at 14:41, "
    'when the chat shows, '
    'then its line reads You answered Observacoes C2, Approved.',
    (tester) async {
      final approval = DecisionEntry(
        id: 'n1',
        kind: DecisionEntryKind.answer,
        at: DateTime(2026, 11, 6, 14, 41),
        version: 1,
      );
      await showChatOn(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(DecisionsPage.releaseCheck),
          threads: {
            ChatState.observacoes.id: [
              DecisionsPage.releaseCheckCard,
              DecisionLine(
                id: 'decision:32:n1',
                at: approval.at,
                decision: DecisionsPage.releaseCheck.id,
                entry: approval,
              ),
            ],
          },
        ),
        ChatState.observacoes.id,
      );

      expect(lineWords(tester), ['You answered Observacoes C2', 'Approved']);
    },
  );

  testWidgets(
    "Given Observações's thread with its list's check card and your Done on it at 14:10, "
    'when the chat shows, '
    'then its line reads You answered Observacoes C1, Done.',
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
              DecisionsPage.screenCheckCard,
              DecisionLine(
                id: 'decision:31:n1',
                at: done.at,
                decision: DecisionsPage.screenCheck.id,
                entry: done,
              ),
            ],
          },
        ),
        ChatState.observacoes.id,
      );

      expect(lineWords(tester), ['You answered Observacoes C1', 'Done']);
    },
  );

  testWidgets(
    "Given the phone, Design pages' thread with P8's card, its agent's reply to your note in its thread, "
    'when the chat shows, '
    'then the card ends in Waits on you · Design pages replied and Open decision, as on the desktop.',
    (tester) async {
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
        'Waits on you · Design pages replied',
        'Open decision',
      ]);
    },
  );

  testWidgets(
    "Given the phone, Observações's thread with its list's check card, "
    'when the chat shows, '
    'then the card offers Done and Note, as on the desktop.',
    (tester) async {
      await showPhoneChatOn(
        tester,
        DecisionsPage.backend(
          threads: {
            ChatState.observacoes.id: [DecisionsPage.screenCheckCard],
          },
        ),
        ChatState.observacoes.id,
      );

      expect(cardWords(tester), [
        'CHECK',
        'topic: Observacoes · C1',
        '14:06',
        'Observações screen',
        'Ready to check in the live app.',
        'Done',
        'Note',
      ]);
    },
  );

  testWidgets(
    "Given the phone, Observações's thread with its release's check card, a check asking for a go, "
    'when the chat shows, '
    'then the card offers Approve and Note, as on the desktop.',
    (tester) async {
      await showPhoneChatOn(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(DecisionsPage.releaseCheck),
          threads: {
            ChatState.observacoes.id: [DecisionsPage.releaseCheckCard],
          },
        ),
        ChatState.observacoes.id,
      );

      expect(cardWords(tester), [
        'CHECK',
        'topic: Observacoes · C2',
        '14:08',
        'Release Observações screen',
        'It goes to the live app once you approve.',
        'Approve',
        'Note',
      ]);
    },
  );

  group(
    "Given Design pages open, its thread P8's card, and then your message that starts a turn of its own, the chat paged one message at a time,",
    () {
      final next = YourMessage(
        id: 'next-turn',
        at: DateTime(2026, 11, 6, 14, 40),
        text: 'Next task.',
      );
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: DecisionsPage.chats,
          projects: Projects.all,
          threads: {
            DecisionsPage.designPages.id: [DecisionsPage.p8Card],
          },
          decisions: DecisionsPage.decisions,
          decisionViews: DecisionsPage.views,
          pageSize: 1,
        );
      });

      testWidgets('when its turn moves on to your message, '
          "then P8's card still asks its question.", (tester) async {
        await showChatOn(tester, backend, DecisionsPage.designPages.id);
        backend.write(DecisionsPage.designPages.id, [next]);
        await deliver(tester);
        await settle(tester);

        backend.turnMoves(DecisionsPage.designPages.id);
        await deliver(tester);
        await settle(tester);

        expect(
          cardWords(tester),
          contains("Where does the live app's window go?"),
        );
      });

      testWidgets(
        'when the stream drops and comes back with its turn at your message, '
        "then P8's card still asks its question.",
        (tester) async {
          await showChatOn(tester, backend, DecisionsPage.designPages.id);
          backend.write(DecisionsPage.designPages.id, [next]);
          await deliver(tester);
          await settle(tester);

          await backend.dropModels();
          await deliver(tester);
          await settle(tester);

          expect(
            cardWords(tester),
            contains("Where does the live app's window go?"),
          );
        },
      );
    },
  );
}
