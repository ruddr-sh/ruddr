import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart' show ModelPart;
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/state_today.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../phone/team_test.dart' show isCutShort, secondLineOf, sheetTextsOf;
import '../support/app.dart';
import '../support/motion.dart';
import '../support/phone.dart' show narrowPhone;
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import 'state_next_more_test.dart' show inMoreList, moreListed;

// The team's strip, a dot a unit (state.md, *The team's strip*; design page
// 8, A dot a unit; A92).

/// Opens Sync v2 on [backend] at the time page 8 was drawn, and its team's
/// strip from the header.
Future<void> openTeam(WidgetTester tester, FakeBackend backend) async {
  await showStatePage(tester, backend, StatePage.syncV2.id);
  await openTeamStrip(tester);
}

/// A server that told Sync v2's model but its state, which follows it.
FakeBackend stateToCome() =>
    StatePage.backend()..modelFollows[StatePage.syncV2.id] = {ModelPart.state};

/// Sync v2's state, on its way until now ([stateToCome]), comes as [state].
void stateComes(FakeBackend backend, StateView state) => backend
  ..writeState(StatePage.syncV2.id, state)
  ..partsCome(StatePage.syncV2.id, {ModelPart.state});

/// The palette the dot of the unit titled [title] is drawn in.
Palette paletteOf(WidgetTester tester, String title) =>
    Palette.of(tester.element(unitDotOf(title)));

/// The words of the strip's row of the member named [member], in their
/// order.
List<String?> wordsOn(WidgetTester tester, String member) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.widgetWithText(StripRow, member),
      matching: find.byType(Text),
    ),
  ))
    text.data ?? text.textSpan?.toPlainText(),
];

/// Sync v2's state with its implementer's only unit Schema export, [status]
/// after [steps].
StateView schemaOnly(UnitStatus status, List<UnitStep> steps) =>
    StatePage.team.copyWith(
      units: [
        StatePage.unit(
          StatePage.schemaUnit.name,
          StatePage.schemaUnit.title,
          status: status,
          place: StatePage.schemaUnit.place,
          item: StatePage.schemaUnit.item,
          steps: [...StatePage.schemaUnit.steps, ...steps],
        ),
      ],
    );

/// Sync v2's state with seven units for its implementer: Batch uploads in
/// hand, then Batch retries, Schema export, Offline banner wraps, Export to
/// CSV, Sync settings and Retry on a 503, in its order.
final sevenForImplementer = StatePage.team.copyWith(
  units: [
    StatePage.batchesUnit,
    StatePage.batchRetriesUnit,
    StatePage.schemaUnit,
    StatePage.offlineBannerUnit,
    StatePage.csvUnit,
    StatePage.unit('A9', 'Sync settings', status: UnitStatus.queued, place: 9),
    StatePage.unit(
      'A10',
      'Retry on a 503',
      kind: StateKind.fix,
      status: UnitStatus.queued,
      place: 10,
    ),
  ],
);

/// Schema export, started at 18:52.
final schemaStarted = schemaOnly(UnitStatus.working, [
  StatePage.step(UnitStepKind.started, 18, 52, 'implementer'),
]);

/// Schema export, dropped at 18:52.
final schemaDropped = schemaOnly(UnitStatus.dropped, [
  StatePage.step(UnitStepKind.dropped, 18, 52, 'coordinator'),
]);

void main() {
  group("Given Sync v2's team with its units, its strip open,", () {
    late FakeBackend backend;

    setUp(() => backend = StatePage.backend(state: StatePage.team));

    testWidgets(
      'when it shows, '
      "then the reviewer's row carries the dots of Conflict resolution, Crash on an empty table and Export to CSV, in that order.",
      (tester) async {
        await openTeam(tester, backend);

        expect(dotsOn(tester, 'reviewer'), [
          'Conflict resolution',
          'Crash on an empty table',
          'Export to CSV',
        ]);
      },
    );

    testWidgets(
      'when it shows, '
      "then the implementer's row carries the dots of Batch uploads and Schema export, in that order.",
      (tester) async {
        await openTeam(tester, backend);

        expect(dotsOn(tester, 'implementer'), [
          'Batch uploads',
          'Schema export',
        ]);
      },
    );

    testWidgets(
      'when it shows, '
      "then Conflict resolution's dot is filled in ink, and Crash on an empty table's only ringed, in the ring's ink.",
      (tester) async {
        await openTeam(tester, backend);

        final palette = paletteOf(tester, 'Conflict resolution');
        final waiting = dotLookOf(tester, 'Crash on an empty table');
        final ring = (waiting.border! as Border).top;
        expect(
          (
            underWay: dotLookOf(tester, 'Conflict resolution').color,
            fill: waiting.color?.a,
            ring: ring.color,
            ringed: ring.width > 0,
          ),
          (underWay: palette.ink3, fill: 0, ring: palette.ink4, ringed: true),
        );
      },
    );

    testWidgets('when it shows, '
        "then Batch uploads' dot is filled in the accent.", (tester) async {
      await openTeam(tester, backend);

      expect(
        dotLookOf(tester, 'Batch uploads').color,
        paletteOf(tester, 'Batch uploads').accent,
      );
    });

    testWidgets(
      'when it shows, '
      "then Crash on an empty table's dot is a diamond, and Conflict resolution's a circle.",
      (tester) async {
        await openTeam(tester, backend);

        bool turned(String title) => find
            .descendant(of: unitDotOf(title), matching: find.byType(Transform))
            .evaluate()
            .isNotEmpty;
        expect(
          (
            fix: (
              dotLookOf(tester, 'Crash on an empty table').shape,
              turned('Crash on an empty table'),
            ),
            feature: (
              dotLookOf(tester, 'Conflict resolution').shape,
              turned('Conflict resolution'),
            ),
          ),
          (fix: (BoxShape.rectangle, true), feature: (BoxShape.circle, false)),
        );
      },
    );

    testWidgets(
      'when it shows, '
      "then the implementer's row reads waits on you, and Batch uploads with its item's question.",
      (tester) async {
        await openTeam(tester, backend);

        expect(wordsOn(tester, 'implementer'), [
          'implementer',
          'Claude',
          'waits on you',
          'Batch uploads: 500 or 1000 per batch?',
        ]);
      },
    );

    testWidgets("when the mouse rests on Crash on an empty table's dot, "
        "then its card shows only once a hover's wait has passed.", (
      tester,
    ) async {
      await openTeam(tester, backend);

      final shown = await restMouseReading(
        tester,
        unitDotOf('Crash on an empty table'),
        () => onCard(find.text('Crash on an empty table')).evaluate().length,
      );

      expect(shown, (halfway: 0, rested: 1));
    });

    testWidgets(
      "when the mouse rests on Crash on an empty table's dot, "
      "then its card shows it, a fix in review, first in the reviewer's order.",
      (tester) async {
        await openTeam(tester, backend);

        await restMouseOn(tester, unitDotOf('Crash on an empty table'));

        expect(
          [
            for (final words in [
              'Crash on an empty table',
              'In review · a fix',
              "First in the reviewer's order",
            ])
              onCard(find.text(words)).evaluate().length,
          ],
          [1, 1, 1],
        );
      },
    );

    testWidgets(
      "when you click Conflict resolution's dot, "
      "then the state opens, its item's row under Today and Next, its history open.",
      (tester) async {
        await openTeam(tester, backend);

        await tapAndLetEnd(tester, unitDotOf('Conflict resolution'));

        expect(
          (
            under:
                tester.getTopLeft(blockRow('Conflict resolution')).dy >=
                tester.getBottomLeft(find.byType(TodayAndNext)).dy,
            history: openedOf(tester, find.byType(StateHistory)),
          ),
          (under: true, history: 1),
        );
      },
    );

    testWidgets("when you click Conflict resolution's dot, "
        "then the team's strip folds away.", (tester) async {
      await openTeam(tester, backend);

      await tapAndLetEnd(tester, unitDotOf('Conflict resolution'));

      expect(find.byType(TeamStrip), findsNothing);
    });

    testWidgets("when you click Conflict resolution's dot, "
        'then Conflict resolution is read.', (tester) async {
      await openTeam(tester, backend);

      await tapAndLetEnd(tester, unitDotOf('Conflict resolution'));

      expect(
        [for (final (_, item, _) in backend.statesRead) item],
        ['conflicts'],
      );
    });
  });

  testWidgets(
    "Given Sync v2's team with Batch uploads parked, its strip open, "
    'when it shows, '
    "then Batch uploads' dot is filled in the accent, and the implementer's row reads waits on you.",
    (tester) async {
      final parked = StatePage.unit(
        StatePage.batchesUnit.name,
        StatePage.batchesUnit.title,
        status: UnitStatus.parked,
        place: StatePage.batchesUnit.place,
        item: StatePage.batchesUnit.item,
        steps: [
          StatePage.step(UnitStepKind.added, 9, 5, 'coordinator'),
          StatePage.step(UnitStepKind.started, 17, 50, 'implementer'),
          StatePage.step(UnitStepKind.parked, 18, 38, 'reviewer'),
        ],
      );
      await openTeam(
        tester,
        StatePage.backend(
          state: StatePage.team.copyWith(
            units: [StatePage.conflictsUnit, parked, StatePage.schemaUnit],
          ),
        ),
      );

      expect(
        (
          dot: dotLookOf(tester, 'Batch uploads').color,
          word: wordsOn(tester, 'implementer')[2],
        ),
        (dot: paletteOf(tester, 'Batch uploads').accent, word: 'waits on you'),
      );
    },
  );

  testWidgets(
    "Given Sync v2's implementer saying what it does, with Batch uploads waiting on you and no question on its item, its strip open, "
    'when it shows, '
    "then the implementer's row reads waits on you, and what it says it does.",
    (tester) async {
      await openTeam(
        tester,
        StatePage.backend(
          state: StatePage.team.copyWith(
            blocks: [
              for (final block in StatePage.team.blocks)
                if (block.id == StatePage.batches.id)
                  StateBlock(
                    id: block.id,
                    title: block.title,
                    kind: block.kind,
                    members: block.members,
                    lines: block.lines,
                    changedAt: block.changedAt,
                  )
                else
                  block,
            ],
          ),
          chats: [
            StatePage.syncV2,
            StatePage.reviewer,
            StatePage.implementer.copyWith(
              status: 'Asked the coordinator for the batch size',
            ),
            StatePage.flaky,
          ],
        ),
      );

      expect(wordsOn(tester, 'implementer'), [
        'implementer',
        'Claude',
        'waits on you',
        'Asked the coordinator for the batch size',
      ]);
    },
  );

  testWidgets(
    "Given Sync v2's implementer waiting on an Allow?, with Batch uploads waiting on you, its strip open, "
    'when it shows, '
    "then the implementer's row reads its Allow?'s word, not waits on you.",
    (tester) async {
      await openTeam(
        tester,
        StatePage.backend(
          state: StatePage.team,
          chats: [
            StatePage.syncV2,
            StatePage.reviewer,
            StatePage.implementer.copyWith(
              word: 'blocked',
              approvals: [
                Approval(
                  id: 'push-batches',
                  summary: 'git push origin batch-uploads',
                  requestedAt: StatePage.at(18, 45),
                  tool: 'Bash',
                ),
              ],
            ),
            StatePage.flaky,
          ],
        ),
      );

      expect(wordsOn(tester, 'implementer')[2], 'blocked');
    },
  );

  testWidgets(
    "Given Sync v2's implementer with seven units, its strip open, "
    "when the mouse rests on its row's +3, "
    'then it lists Export to CSV, Sync settings and Retry on a 503, in their order.',
    (tester) async {
      await openTeam(tester, StatePage.backend(state: sevenForImplementer));

      await restMouseOn(
        tester,
        find.descendant(
          of: find.widgetWithText(StripRow, 'implementer'),
          matching: find.text('+3'),
        ),
      );

      expect(moreListed(tester), [
        'Export to CSV',
        'Sync settings',
        'Retry on a 503',
      ]);
    },
  );

  testWidgets(
    "Given Sync v2's implementer with seven units, its strip open, "
    "when the mouse rests on its row's +3 and you click Export to CSV there, "
    "then the state opens, its item's row under Today and Next, its history open, as a click on its dot does.",
    (tester) async {
      await openTeam(tester, StatePage.backend(state: sevenForImplementer));

      await restMouseOn(
        tester,
        find.descendant(
          of: find.widgetWithText(StripRow, 'implementer'),
          matching: find.text('+3'),
        ),
      );
      await tapAndLetEnd(tester, inMoreList(find.text('Export to CSV')));

      expect(
        (
          under:
              tester.getTopLeft(blockRow('Export to CSV')).dy >=
              tester.getBottomLeft(find.byType(TodayAndNext)).dy,
          history: openedOf(tester, find.byType(StateHistory)),
        ),
        (under: true, history: 1),
      );
    },
  );

  testWidgets("Given Sync v2's team with no units, its strip open, "
      'when it shows, '
      'then its rows carry no dots.', (tester) async {
    await openTeam(tester, StatePage.backend());

    expect(find.byType(UnitDot), findsNothing);
  });

  testWidgets(
    "Given Sync v2's implementer with seven units, its strip open in a window 650 wide, "
    "when the mouse rests on its row's +n, "
    'then it lists the units its dots leave out, Retry on a 503 the last.',
    (tester) async {
      await showStatePage(
        tester,
        StatePage.backend(state: sevenForImplementer),
        StatePage.syncV2.id,
        window: const Size(650, 900),
      );
      await openTeamStrip(tester);

      await restMouseOn(
        tester,
        find.descendant(
          of: find.widgetWithText(StripRow, 'implementer'),
          matching: find.byWidgetPredicate(
            (widget) => widget is Text && (widget.data ?? '').startsWith('+'),
          ),
        ),
      );

      final dots = dotsOn(tester, 'implementer').length;
      expect(
        (listed: moreListed(tester).length, last: moreListed(tester).last),
        (listed: 7 - dots, last: 'Retry on a 503'),
      );
    },
  );

  group("Given Sync v2's team with its units, on the phone,", () {
    late FakeBackend backend;

    setUp(() => backend = StatePage.backend(state: StatePage.team));

    testWidgets(
      'when its team sheet opens, '
      "then the implementer's row reads waits on you, and on its second line Batch uploads with its item's question.",
      (tester) async {
        await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);

        await openTeamStrip(tester);

        expect(sheetTextsOf(tester, 'implementer'), [
          'implementer',
          'Claude',
          'waits on you',
          'Batch uploads: 500 or 1000 per batch?',
        ]);
        expect(secondLineOf(tester, 'implementer'), isNotNull);
      },
    );

    testWidgets(
      'when its team sheet opens on a phone 412 wide, '
      "then the implementer's name, Claude and waits on you each stand whole.",
      (tester) async {
        await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);

        await openTeamStrip(tester);

        expect(
          [
            for (final words in ['implementer', 'Claude', 'waits on you'])
              isCutShort(tester, 'implementer', words),
          ],
          [false, false, false],
        );
      },
    );

    testWidgets('when its team sheet opens on a phone 360 wide, '
        'then waits on you stands whole.', (tester) async {
      await showStatePageOnPhone(
        tester,
        backend,
        StatePage.syncV2.id,
        window: narrowPhone,
      );

      await openTeamStrip(tester);

      expect(isCutShort(tester, 'implementer', 'waits on you'), isFalse);
    });
  });

  testWidgets(
    "Given Sync v2's team sheet open on the phone, with no units, "
    'when Batch uploads comes to wait on you, '
    "then the implementer's row says so, its name and Claude where they stood.",
    (tester) async {
      final backend = StatePage.backend();
      await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);
      await openTeamStrip(tester);
      List<double> lefts() => [
        for (final words in ['implementer', 'Claude'])
          tester
              .getRect(
                find.descendant(
                  of: find.widgetWithText(StripRow, 'implementer'),
                  matching: find.text(words),
                ),
              )
              .left,
      ];

      final stood = (word: wordsOn(tester, 'implementer')[2], lefts: lefts());
      backend.tellState(StatePage.syncV2.id, StatePage.team);
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(stood.word, isNot('waits on you'));
      expect(sheetTextsOf(tester, 'implementer').skip(2), [
        'waits on you',
        'Batch uploads: 500 or 1000 per batch?',
      ]);
      expect(lefts(), stood.lefts);
    },
  );

  testWidgets("Given Sync v2's team with its units, on the phone, "
      'when its team sheet opens, '
      'then its rows carry no dots.', (tester) async {
    await showStatePageOnPhone(
      tester,
      StatePage.backend(state: StatePage.team),
      StatePage.syncV2.id,
    );

    await openTeamStrip(tester);

    expect(
      (
        rows: find.byType(StripRow).evaluate().length,
        dots: find.byType(UnitDot).evaluate().length,
      ),
      (rows: 2, dots: 0),
    );
  });

  group(
    "Given Sync v2's team with Schema export the implementer's only unit, queued, its strip open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: schemaOnly(UnitStatus.queued, const []),
        ),
      );

      testWidgets('when the mouse rests on its dot and it starts at 18:52, '
          "then the card that shows says it's under way since 18:52 (A738).", (
        tester,
      ) async {
        await openTeam(tester, backend);

        await restMouseOn(tester, unitDotOf('Schema export'));
        backend.tellState(StatePage.syncV2.id, schemaStarted);
        await deliver(tester);

        expect(
          onCard(find.text('Under way since 18:52 · a feature')),
          findsOneWidget,
        );
      });

      testWidgets('when it starts and half a short motion passes, '
          'then its dot is filling.', (tester) async {
        await openTeam(tester, backend);

        backend.tellState(StatePage.syncV2.id, schemaStarted);
        await deliver(tester);
        await tester.pump(midMotion);

        expect(
          dotLookOf(tester, 'Schema export').color?.a,
          inExclusiveRange(0, paletteOf(tester, 'Schema export').ink3.a),
        );
      });

      testWidgets("when it starts and motion.md's limit passes, "
          'then its dot is filled in ink.', (tester) async {
        await openTeam(tester, backend);

        backend.tellState(StatePage.syncV2.id, schemaStarted);
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(
          dotLookOf(tester, 'Schema export').color,
          paletteOf(tester, 'Schema export').ink3,
        );
      });

      testWidgets('when it is dropped and half a short motion passes, '
          'then its dot is folding away in its place.', (tester) async {
        await openTeam(tester, backend);

        backend.tellState(StatePage.syncV2.id, schemaDropped);
        await deliver(tester);
        await tester.pump(midMotion);

        expect(
          openedOf(tester, unitDotOf('Schema export')),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets("when it is dropped and motion.md's limit passes, "
          'then its dot is gone.', (tester) async {
        await openTeam(tester, backend);

        backend.tellState(StatePage.syncV2.id, schemaDropped);
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(unitDotOf('Schema export'), findsNothing);
      });
    },
  );

  group(
    "Given reduced motion and Sync v2's team with Schema export the implementer's only unit, queued, its strip open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = StatePage.backend(
          state: schemaOnly(UnitStatus.queued, const []),
        ),
      );

      testWidgets('when it starts and a frame passes, '
          'then its dot is filled in ink at once.', (tester) async {
        setReducedMotion(tester);
        await openTeam(tester, backend);

        backend.tellState(StatePage.syncV2.id, schemaStarted);
        await deliver(tester);
        await tester.pump();

        expect(
          dotLookOf(tester, 'Schema export').color,
          paletteOf(tester, 'Schema export').ink3,
        );
      });

      testWidgets('when it is dropped and a frame passes, '
          'then its dot is gone at once.', (tester) async {
        setReducedMotion(tester);
        await openTeam(tester, backend);

        backend.tellState(StatePage.syncV2.id, schemaDropped);
        await deliver(tester);
        await tester.pump();

        expect(unitDotOf('Schema export'), findsNothing);
      });
    },
  );

  group("Given Sync v2's team with no units yet, its strip open,", () {
    late FakeBackend backend;

    setUp(
      () => backend = StatePage.backend(
        state: StatePage.team.copyWith(units: const []),
      ),
    );

    testWidgets('when Schema export is queued and half a short motion passes, '
        'then its dot is opening in at its place.', (tester) async {
      await openTeam(tester, backend);

      backend.tellState(
        StatePage.syncV2.id,
        schemaOnly(UnitStatus.queued, const []),
      );
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        openedOf(tester, unitDotOf('Schema export')),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets("when Schema export is queued and motion.md's limit passes, "
        'then its dot stands whole.', (tester) async {
      await openTeam(tester, backend);

      backend.tellState(
        StatePage.syncV2.id,
        schemaOnly(UnitStatus.queued, const []),
      );
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(openedOf(tester, unitDotOf('Schema export')), 1);
    });
  });

  testWidgets(
    "Given reduced motion and Sync v2's team with no units yet, its strip open, "
    'when Schema export is queued and a frame passes, '
    'then its dot stands whole at once.',
    (tester) async {
      setReducedMotion(tester);
      final backend = StatePage.backend(
        state: StatePage.team.copyWith(units: const []),
      );
      await openTeam(tester, backend);

      backend.tellState(
        StatePage.syncV2.id,
        schemaOnly(UnitStatus.queued, const []),
      );
      await deliver(tester);
      await tester.pump();

      expect(openedOf(tester, unitDotOf('Schema export')), 1);
    },
  );

  group(
    "Given Sync v2's team strip open while its first state is still to come,",
    () {
      late FakeBackend backend;

      setUp(() => backend = stateToCome());

      testWidgets(
        'when it comes with Schema export queued and half a short motion passes, '
        'then its dot is opening in at its place.',
        (tester) async {
          await openTeam(tester, backend);

          stateComes(backend, schemaOnly(UnitStatus.queued, const []));
          await deliver(tester);
          await tester.pump(midMotion);

          expect(
            openedOf(tester, unitDotOf('Schema export')),
            inExclusiveRange(0, 1),
          );
        },
      );

      testWidgets(
        "when it comes with Schema export queued and motion.md's limit passes, "
        'then its dot stands whole.',
        (tester) async {
          await openTeam(tester, backend);

          stateComes(backend, schemaOnly(UnitStatus.queued, const []));
          await deliver(tester);
          await tester.pump(motionLimit);

          expect(openedOf(tester, unitDotOf('Schema export')), 1);
        },
      );
    },
  );

  testWidgets(
    "Given reduced motion and Sync v2's team strip open while its first state is still to come, "
    'when it comes with Schema export queued and a frame passes, '
    'then its dot stands whole at once.',
    (tester) async {
      setReducedMotion(tester);
      final backend = stateToCome();
      await openTeam(tester, backend);

      stateComes(backend, schemaOnly(UnitStatus.queued, const []));
      await deliver(tester);
      await tester.pump();

      expect(openedOf(tester, unitDotOf('Schema export')), 1);
    },
  );
}
