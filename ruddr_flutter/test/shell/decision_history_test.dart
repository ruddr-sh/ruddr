import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_field.dart';
import 'package:ruddr_flutter/src/shell/decision_history.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'team_lines_test.dart' show clipboardOf;

/// P8's row at v2, its v2 seen.
final p8AtV2 = DecisionsPage.p8.copyWith(latestVersion: 2, seenVersion: 2);

/// P8's v2 with [blocks] and [thread], its captures as v1's.
DecisionView p8V2({
  required List<DecisionBlock> blocks,
  required List<DecisionEntry> thread,
}) => DecisionView(
  version: 2,
  blocks: blocks,
  captures: DecisionsPage.p8Captures,
  thread: thread,
);

/// P8's v3, B rewritten by its agent at 14:50.
DecisionView p8V3() => DecisionView(
  version: 3,
  blocks: [
    ...DecisionsPage.p8Thread.blocks.take(3),
    const DecisionBlock(
      id: 'B',
      title: 'Its own window, at its preset',
      text: 'Real size every time, at the preset you pick.',
    ),
  ],
  captures: DecisionsPage.p8Captures,
  thread: [
    ...DecisionsPage.p8Thread.thread,
    DecisionEntry(
      kind: DecisionEntryKind.patch,
      at: DateTime(2026, 11, 6, 14, 50),
      version: 3,
      block: 'B',
    ),
  ],
);

/// Whether every word of what [finder] finds in the panel's history is
/// drawn struck through, as an old title's or old words' are: each run's
/// style as it is drawn, merged down from its paragraph, so a run that sets
/// its own line, as a link does, is read as it shows.
bool struckThrough(WidgetTester tester, Finder finder) {
  final lines = <TextDecoration?>[];
  void read(InlineSpan span, TextStyle around) {
    if (span is! TextSpan) return;
    final style = around.merge(span.style);
    if ((span.text ?? '').trim().isNotEmpty) lines.add(style.decoration);
    for (final child in span.children ?? const <InlineSpan>[]) {
      read(child, style);
    }
  }

  for (final paragraph in tester.widgetList<RichText>(
    find.descendant(
      of: finder,
      matching: find.byType(RichText),
      matchRoot: true,
    ),
  )) {
    read(paragraph.text, const TextStyle());
  }
  return lines.isNotEmpty &&
      lines.every(
        (line) => line?.contains(TextDecoration.lineThrough) ?? false,
      );
}

void main() {
  group(
    'Given P8 at v2 in the side panel, its agent having patched A after your note,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(p8AtV2),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
          versions: {(DecisionsPage.p8.id, 1): DecisionsPage.p8View},
        ),
      );

      testWidgets('when you click History, '
          "then the history shows in the decision's place.", (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await clickHistory(tester);

        expect(find.byType(DecisionHistory), findsOneWidget);
        expect(find.byType(DecisionPane), findsNothing);
      });

      testWidgets(
        'when you click History, '
        "then the history's header goes back as P8's does, its tip saying Back.",
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);

          await clickHistory(tester);

          expect(inHistory(find.byTooltip('Back')), findsOneWidget);
        },
      );

      testWidgets('when you click History, '
          'then its lines go newest first: v2, your note, then v1.', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await clickHistory(tester);

        final tops = [
          topInHistory(tester, 'Block A rewritten, after your note'),
          topInHistory(tester, 'Your note, on A'),
          topInHistory(tester, 'Opened'),
        ];
        expect(tops, orderedEquals([...tops]..sort()));
        expect(tops.toSet(), hasLength(3));
      });

      testWidgets('when you click History, '
          "then v2's line says A was rewritten after your note, at 14:38.", (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await clickHistory(tester);

        expect(
          inHistory(find.text('Block A rewritten, after your note')),
          findsOneWidget,
        );
        expect(inHistory(find.text('14:38')), findsOneWidget);
      });

      testWidgets('when you click History, '
          "then v2's line says the patch left q, ctx and B as they were.", (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await clickHistory(tester);

        expect(inHistory(find.text('q, ctx and B unchanged')), findsOneWidget);
      });

      testWidgets('when you click History, '
          "then A's old title shows struck through above its new one.", (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await clickHistory(tester);

        final old = inHistory(find.text('Docked, with Pop out'));
        final made = inHistory(find.text('Docked, with Expand'));
        expect(
          (struckThrough(tester, old), struckThrough(tester, made)),
          (true, false),
        );
        expect(tester.getTopLeft(old).dy, lessThan(tester.getTopLeft(made).dy));
      });

      testWidgets('when you click History, '
          "then A's old words show struck through above its new ones.", (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await clickHistory(tester);

        final old = inHistory(
          find.textContaining('Pop out gives it its own', findRichText: true),
        ).first;
        final made = inHistory(
          find.textContaining('Expand gives it the whole', findRichText: true),
        ).first;
        expect(
          (struckThrough(tester, old), struckThrough(tester, made)),
          (true, false),
        );
        expect(tester.getTopLeft(old).dy, lessThan(tester.getTopLeft(made).dy));
      });

      testWidgets('when you click History, '
          "then your note's line quotes your words.", (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await clickHistory(tester);

        expect(
          inHistory(
            find.text(
              '“Pop-out or the expand button that we have already added”',
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when you click History, '
          "then v1's line lists the blocks it opened with.", (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await clickHistory(tester);

        expect(inHistory(find.text('Blocks q, ctx, A and B')), findsOneWidget);
      });

      testWidgets('when you click History, '
          "then the coordinator's reply isn't listed.", (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await clickHistory(tester);

        expect(
          inHistory(
            find.textContaining('Expand covers it', findRichText: true),
          ),
          findsNothing,
        );
      });

      testWidgets('when you click History, '
          'then midway the history is fading in over the decision.', (
        tester,
      ) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await tester.tap(inPanel(find.byTooltip('History')));
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          opacityOf(tester, find.byType(DecisionHistory)),
          inExclusiveRange(0, 1),
        );
      });
    },
  );

  testWidgets('Given reduced motion, P8 at v2 in the side panel, '
      'when you click History, '
      'then one frame shows the history alone, and nothing moves.', (
    tester,
  ) async {
    setReducedMotion(tester);
    await showDecision(
      tester,
      DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8AtV2),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        versions: {(DecisionsPage.p8.id, 1): DecisionsPage.p8View},
      ),
      DecisionsPage.p8.id,
    );

    await tester.tap(inPanel(find.byTooltip('History')));
    await tester.pump();
    await tester.pump();

    expect(
      (
        find.byType(DecisionPane).evaluate().length,
        opacityOf(tester, find.byType(DecisionHistory)),
        tester.hasRunningAnimations,
      ),
      (0, 1.0, false),
    );
  });

  group("Given P8's history in the side panel, at v2,", () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8AtV2),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        versions: {(DecisionsPage.p8.id, 1): DecisionsPage.p8View},
      ),
    );

    testWidgets('when you press Escape, '
        'then the decision shows again in its place.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await settle(tester);

      expect(find.byType(DecisionPane), findsOneWidget);
      expect(find.byType(DecisionHistory), findsNothing);
    });

    testWidgets('when you click Show v1, '
        'then the panel shows A as v1 had it, its header at v1.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);

      await clickInHistory(tester, 'Show v1');

      expect(inPanel(find.text('Docked, with Pop out')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(DecisionHeader),
          matching: find.text('v1'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when you click Show v1, '
        'then v1 has no field at its foot.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);

      await clickInHistory(tester, 'Show v1');

      expect(inPanel(find.byType(DecisionFoot)), findsNothing);
    });

    testWidgets('when you click Show v1, '
        "then v1's options take no pick.", (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);

      await clickInHistory(tester, 'Show v1');

      expect(
        tester.getSemantics(optionOf('A. Docked, with Pop out')),
        isSemantics(hasEnabledState: true, isEnabled: false),
      );
    });

    testWidgets('when you click Show v1, '
        "then v1 shows no captures, since today's aren't v1's.", (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);

      await clickInHistory(tester, 'Show v1');

      expect(inPanel(find.text('Captures')), findsNothing);
      expect(inPanel(find.byType(Image)), findsNothing);
    });

    testWidgets('when you click Show v1, '
        "then v1's header goes back as P8's does, its tip saying Back.", (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);

      await clickInHistory(tester, 'Show v1');

      expect(inPanel(find.byTooltip('Back')), findsOneWidget);
    });

    testWidgets('when you click Show v1, '
        'then midway v1 is fading in over the history.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);

      await tester.tap(inHistory(find.text('Show v1')));
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        opacityOf(tester, find.byType(DecisionPane)),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets('when you click Show v2, its latest, '
        'then the decision itself shows, with its field.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);

      await clickInHistory(tester, 'Show v2');

      expect(inPanel(find.byType(DecisionFoot)), findsOneWidget);
    });

    testWidgets("when its agent's patch of B comes in its thread before v3, "
        'then no line shows for v3 yet.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);

      backend.tellView(
        DecisionsPage.p8.id,
        DecisionsPage.p8Thread.copyWith(
          thread: [
            ...DecisionsPage.p8Thread.thread,
            DecisionEntry(
              kind: DecisionEntryKind.patch,
              at: DateTime(2026, 11, 6, 14, 50),
              version: 3,
              block: 'B',
            ),
          ],
        ),
      );
      await deliver(tester);

      expect(inHistory(find.text('Block B rewritten')), findsNothing);
    });

    testWidgets(
      'when its agent replies, as the server marks it, and you close the panel, '
      'then the reply is not marked seen as the panel slides out.',
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await clickHistory(tester);
        backend.decisions = DecisionsPage.decisionsWith(
          p8AtV2.copyWith(replyUnseen: true),
        );
        await deliver(tester);

        await tester.tap(find.bySemanticsLabel('Close the panel'));
        await tester.pump();
        await settle(tester);

        expect(backend.seen, isEmpty);
      },
    );

    testWidgets('when you close the panel, '
        'then midway the history slides out as it was, P8 not fading in.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);

      await tester.tap(find.bySemanticsLabel('Close the panel'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(find.byType(DecisionHistory), findsOneWidget);
      expect(find.byType(DecisionPane), findsNothing);
    });
  });

  testWidgets("Given P8's history expanded over the window, "
      'when you close the panel, '
      'then midway the history slides out as it was, into no other layout.', (
    tester,
  ) async {
    await showDecision(
      tester,
      DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8AtV2),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        versions: {(DecisionsPage.p8.id, 1): DecisionsPage.p8View},
      ),
      DecisionsPage.p8.id,
      expanded: true,
    );
    await clickHistory(tester);

    await tester.tap(find.bySemanticsLabel('Close the panel'));
    await tester.pump();
    await tester.pump(midMotion);

    expect(opacityOf(tester, find.byType(DecisionHistory)), 1);
  });

  group("Given P8's history in the side panel, at v2, v2 kept,", () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8AtV2),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        versions: {
          (DecisionsPage.p8.id, 1): DecisionsPage.p8View,
          (DecisionsPage.p8.id, 2): DecisionsPage.p8Thread,
        },
      ),
    );

    testWidgets('when its agent patches B as v3, '
        "then v3's line shows at the top, above v2's.", (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);

      backend.patch(DecisionsPage.p8.id, p8V3());
      await deliver(tester);
      await deliver(tester);
      await settle(tester);

      expect(
        topInHistory(tester, 'Block B rewritten'),
        lessThan(topInHistory(tester, 'Block A rewritten, after your note')),
      );
    });

    testWidgets('when its agent patches B as v3, '
        "then midway v3's line is opening in.", (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);

      backend.patch(DecisionsPage.p8.id, p8V3());
      await deliver(tester);
      await deliver(tester);
      await tester.pump(midMotion);
      final line = inHistory(find.text('Block B rewritten'));
      final opening = foldShown(tester, line);
      await settle(tester);

      expect(opening, inExclusiveRange(0, foldShown(tester, line)));
    });
  });

  group("Given P8's v1 shown from its history, v2 the newest you had seen,", () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8AtV2),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        versions: {(DecisionsPage.p8.id, 1): DecisionsPage.p8View},
      ),
    );

    testWidgets('when its agent patches B as v3, '
        'then v3 is not marked seen while v1 shows.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);
      await clickInHistory(tester, 'Show v1');

      backend.patch(DecisionsPage.p8.id, p8V3());
      await deliver(tester);
      await deliver(tester);
      await settle(tester);

      expect(backend.seen, isNot(contains((DecisionsPage.p8.id, 3))));
    });

    testWidgets(
      'when its agent patches B as v3, and Escape goes back to P8 through the history, '
      'then v3 is marked seen as P8 shows it.',
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await clickHistory(tester);
        await clickInHistory(tester, 'Show v1');

        backend.patch(DecisionsPage.p8.id, p8V3());
        await deliver(tester);
        await deliver(tester);
        await settle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await settle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await settle(tester);

        expect(backend.seen, contains((DecisionsPage.p8.id, 3)));
      },
    );

    testWidgets('when its agent patches B as v3, and you close the panel, '
        'then v3 is not marked seen as the panel slides out.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);
      await clickHistory(tester);
      await clickInHistory(tester, 'Show v1');
      backend.patch(DecisionsPage.p8.id, p8V3());
      await deliver(tester);
      await deliver(tester);
      await settle(tester);

      await tester.tap(find.bySemanticsLabel('Close the panel'));
      await tester.pump();
      await settle(tester);

      expect(backend.seen, isNot(contains((DecisionsPage.p8.id, 3))));
    });
  });

  testWidgets(
    "Given P8 at v2, its agent having rewritten its context's link to its notes, "
    'when you click History, '
    'then the old link shows struck through, as the words around it.',
    (tester) async {
      final v1 = DecisionView(
        version: 1,
        blocks: [
          DecisionsPage.p8View.blocks.first,
          const DecisionBlock(
            id: 'ctx',
            text: 'As [the window notes](https://example.com/window) say.',
          ),
          ...DecisionsPage.p8View.blocks.skip(2),
        ],
      );
      await showDecision(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(p8AtV2),
          views: {
            DecisionsPage.p8.id: p8V2(
              blocks: [
                v1.blocks.first,
                const DecisionBlock(
                  id: 'ctx',
                  text: 'As the window notes say, docked first.',
                ),
                ...v1.blocks.skip(2),
              ],
              thread: [
                DecisionEntry(
                  kind: DecisionEntryKind.patch,
                  at: DateTime(2026, 11, 6, 14, 38),
                  version: 2,
                  block: 'ctx',
                ),
              ],
            ),
          },
          versions: {(DecisionsPage.p8.id, 1): v1},
        ),
        DecisionsPage.p8.id,
      );

      await clickHistory(tester);

      expect(
        struckThrough(
          tester,
          inHistory(
            find.textContaining('the window notes say.', findRichText: true),
          ),
        ),
        isTrue,
      );
    },
  );

  testWidgets('Given P8 at v2, its agent having patched A after your answer, '
      'when you click History, '
      "then v2's line says A was rewritten after your answer.", (tester) async {
    await showDecision(
      tester,
      DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8AtV2),
        views: {
          DecisionsPage.p8.id: p8V2(
            blocks: DecisionsPage.p8Thread.blocks,
            thread: [
              DecisionEntry(
                id: 'n1',
                kind: DecisionEntryKind.answer,
                at: DateTime(2026, 11, 6, 14, 36),
                version: 1,
                options: const ['A'],
              ),
              DecisionsPage.p8Patch,
            ],
          ),
        },
        versions: {(DecisionsPage.p8.id, 1): DecisionsPage.p8View},
      ),
      DecisionsPage.p8.id,
    );

    await clickHistory(tester);

    expect(
      inHistory(find.text('Block A rewritten, after your answer')),
      findsOneWidget,
    );
  });

  group('Given P8 at v2, its agent having added option C,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8AtV2),
        views: {
          DecisionsPage.p8.id: p8V2(
            blocks: [
              ...DecisionsPage.p8View.blocks,
              const DecisionBlock(
                id: 'C',
                title: 'Docked, never bigger',
                text: 'Scaled to fit the panel, always.',
              ),
            ],
            thread: [
              DecisionEntry(
                kind: DecisionEntryKind.patch,
                at: DateTime(2026, 11, 6, 14, 38),
                version: 2,
                block: 'C',
              ),
            ],
          ),
        },
        versions: {(DecisionsPage.p8.id, 1): DecisionsPage.p8View},
      ),
    );

    testWidgets('when you click History, '
        "then v2's line says option C was added.", (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await clickHistory(tester);

      expect(inHistory(find.text('Option C added')), findsOneWidget);
    });

    testWidgets('when you click History, '
        "then C's title and words show as they came, nothing struck through.", (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await clickHistory(tester);

      expect(inHistory(find.text('Docked, never bigger')), findsOneWidget);
      expect(
        inHistory(
          find.byWidgetPredicate(
            (widget) =>
                (widget is Text &&
                    widget.style?.decoration == TextDecoration.lineThrough) ||
                (widget is DefaultTextStyle &&
                    widget.style.decoration == TextDecoration.lineThrough),
          ),
        ),
        findsNothing,
      );
    });
  });

  testWidgets(
    'Given P8 at v2, its agent having rewritten the question, '
    'when you click History, '
    "then v2's line says the question was rewritten, its old words struck through.",
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(p8AtV2),
          views: {
            DecisionsPage.p8.id: p8V2(
              blocks: [
                const DecisionBlock(
                  id: 'q',
                  text: "Where does the live app's window go, docked?",
                ),
                ...DecisionsPage.p8View.blocks.skip(1),
              ],
              thread: [
                DecisionEntry(
                  kind: DecisionEntryKind.patch,
                  at: DateTime(2026, 11, 6, 14, 38),
                  version: 2,
                  block: 'q',
                ),
              ],
            ),
          },
          versions: {(DecisionsPage.p8.id, 1): DecisionsPage.p8View},
        ),
        DecisionsPage.p8.id,
      );

      await clickHistory(tester);

      expect(inHistory(find.text('The question rewritten')), findsOneWidget);
      expect(
        struckThrough(tester, inHistory(find.text(DecisionsPage.p8Question))),
        isTrue,
      );
    },
  );

  testWidgets(
    'Given P8 settled on A at 14:44, after your answer, '
    'when you click History, '
    'then its lines go newest first: the settle, your answer, v2, your note, then v1.',
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            p8AtV2.copyWith(state: DecisionState.settled),
          ),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
          versions: {(DecisionsPage.p8.id, 1): DecisionsPage.p8View},
        ),
        DecisionsPage.p8.id,
      );

      await clickHistory(tester);

      final tops = [
        topInHistory(tester, 'Settled on A'),
        topInHistory(tester, 'You answered A'),
        topInHistory(tester, 'Block A rewritten, after your note'),
        topInHistory(tester, 'Your note, on A'),
        topInHistory(tester, 'Opened'),
      ];
      expect(tops, orderedEquals([...tops]..sort()));
      expect(tops.toSet(), hasLength(5));
    },
  );

  testWidgets(
    'Given P8 settled on A at 14:44, after your answer, '
    'when you click History, '
    "then the settle's label and your answer's each keep one line, as v1's does.",
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            p8AtV2.copyWith(state: DecisionState.settled),
          ),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
          versions: {(DecisionsPage.p8.id, 1): DecisionsPage.p8View},
        ),
        DecisionsPage.p8.id,
      );

      await clickHistory(tester);

      final oneLine = tester.getSize(inHistory(find.text('v1'))).height;
      expect(
        [
          tester.getSize(inHistory(find.text('settle'))).height,
          tester.getSize(inHistory(find.text('answer'))).height,
        ],
        [oneLine, oneLine],
      );
    },
  );

  testWidgets('Given P8 at v1 in the side panel, '
      'when you click History, '
      'then its one line is v1, opened at 14:31.', (tester) async {
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

    await clickHistory(tester);

    expect(
      (
        inHistory(find.text('Opened')).evaluate().length,
        inHistory(find.text('14:31')).evaluate().length,
        inHistory(find.textContaining('rewritten')).evaluate().length,
      ),
      (1, 1, 0),
    );
  });

  testWidgets('Given P8 at v2 expanded over the window, '
      'when you click History, '
      'then the history shows over the window, the panel still expanded.', (
    tester,
  ) async {
    await showDecision(
      tester,
      DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8AtV2),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
        versions: {(DecisionsPage.p8.id, 1): DecisionsPage.p8View},
      ),
      DecisionsPage.p8.id,
      expanded: true,
    );

    await clickHistory(tester);

    expect(find.byType(DecisionHistory), findsOneWidget);
    expect(find.bySemanticsLabel('Collapse'), findsOneWidget);
  });

  testWidgets('Given P8 in the side panel, '
      'when you click Copy its id, '
      'then the clipboard holds shell/p8.', (tester) async {
    final copied = clipboardOf(tester);
    await showDecision(tester, DecisionsPage.backend(), DecisionsPage.p8.id);

    await tester.tap(inPanel(find.byTooltip('Copy its id')));
    await tester.pump();

    expect(copied, ['shell/p8']);
  });

  testWidgets(
    'Given P8 at v1, '
    'when it shows expanded over the window, '
    'then its header has History and Copy its id, which stays once it is expanded.',
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(),
        DecisionsPage.p8.id,
        expanded: true,
      );

      expect(
        (
          history: inPanel(find.byTooltip('History')).evaluate().length,
          copy: inPanel(find.byTooltip('Copy its id')).evaluate().length,
        ),
        (history: 1, copy: 1),
      );
    },
  );

  testWidgets('Given P8 expanded over the window, '
      'when you click Copy its id, '
      'then the clipboard holds shell/p8.', (tester) async {
    final copied = clipboardOf(tester);
    await showDecision(
      tester,
      DecisionsPage.backend(),
      DecisionsPage.p8.id,
      expanded: true,
    );

    await tester.tap(inPanel(find.byTooltip('Copy its id')));
    await tester.pump();

    expect(copied, ['shell/p8']);
  });
}
