import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../support/app.dart';
import '../support/decision_panel.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/quiet_fixtures.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import '../support/keys.dart';

// The one list, for a chat with no units (A91; state.md, *One list*,
// *Markers*, *Reading what's new*, *An item's history*, *Done stays until
// you clear it*, *Flags fold below Done*, *The routine is pills*; design
// page 8's A).

/// Sync v2's state with [change] made to its item [id], as the server
/// tells it.
StateView comingWith(String id, StateBlock Function(StateBlock) change) =>
    StateView(
      blocks: [
        for (final block in StatePage.coming.blocks)
          block.id == id ? change(block) : block,
      ],
      seenAt: StatePage.coming.seenAt,
    );

/// [backend]'s state of Sync v2 now, with [change] made to its item [id].
StateView stateWith(
  FakeBackend backend,
  String id,
  StateBlock Function(StateBlock) change,
) {
  final now = backend.stateOf(StatePage.syncV2.id);
  return now.copyWith(
    blocks: [
      for (final block in now.blocks) block.id == id ? change(block) : block,
    ],
  );
}

/// [block] finished at 18:52, its [version] its finishing line, new to you.
StateBlock finished(StateBlock block, int version) {
  final line = StatePage.line(version, 18, 52, 'Finished');
  return StateBlock(
    id: block.id,
    title: block.title,
    kind: block.kind,
    members: block.members,
    lines: [line, ...block.lines],
    changedAt: line.at,
    droppedAt: line.at,
    version: version,
    news: StateNews(finished: true, lines: [line]),
  );
}

/// What a connection dropped before a read reached the server reads as.
class LostRead implements Exception {
  const LostRead();
}

/// A server whose reads are lost on their way while [losing].
class LosingReads extends FakeBackend {
  LosingReads()
    : super(
        chats: [
          StatePage.syncV2,
          StatePage.reviewer,
          StatePage.implementer,
          StatePage.flaky,
        ],
        projects: Projects.all,
        states: {StatePage.syncV2.id: StatePage.coming},
      );

  var losing = true;

  @override
  Future<void> readState(ChatId chat, String block, int version) async {
    if (losing) throw const LostRead();
    await super.readState(chat, block, version);
  }

  @override
  Future<void> seeState(
    ChatId chat,
    DateTime at, {
    required bool opened,
  }) async {
    if (losing) throw const LostRead();
    await super.seeState(chat, at, opened: opened);
  }
}

/// The marker on the row of the item titled [title].
StateMarker markerOf(WidgetTester tester, String title) => tester.widget(
  find.descendant(of: blockRow(title), matching: find.byType(StateMarker)),
);

/// How far the core of the marker on the row titled [title] has filled its
/// ring, across: 0 empty, 1 whole.
double coreOf(WidgetTester tester, String title) => tester
    .widget<Transform>(
      find.descendant(
        of: find.descendant(
          of: blockRow(title),
          matching: find.byType(StateMarker),
        ),
        matching: find.byType(Transform),
      ),
    )
    .transform
    .entry(0, 0);

/// The count on the head of the fold titled [title], as Done's.
Finder foldCount(String title, String count) => find.descendant(
  of: find.ancestor(of: inState(find.text(title)), matching: find.byType(Row)),
  matching: find.text(count),
);

/// Opens Sync v2's state on [backend].
Future<void> openSyncV2(WidgetTester tester, FakeBackend backend) async {
  await showStatePage(tester, backend, StatePage.syncV2.id);
  await openState(tester);
}

void main() {
  group('Given Sync v2 coming back, read at 16:30, its state open,', () {
    late FakeBackend backend;

    setUp(() => backend = StatePage.backend());

    testWidgets(
      'when it shows, '
      "then its features under way come first, followed by its fix, what's up next, Done's fold, Flags' fold and the pills.",
      (tester) async {
        await openSyncV2(tester, backend);

        final tops = topsInState(tester, [
          'Conflict resolution',
          'Batch uploads',
          'Crash on an empty table',
          'Schema export',
          'DONE',
          'Retry backoff caps at 30 s',
          'FLAGS',
          'Windows CI is twice as slow',
          'Released 0.9.2 on pub.dev',
        ]);
        expect(tops, [...tops]..sort());
      },
    );

    testWidgets(
      'when it shows, '
      'then a feature under way takes two lines, and the fix and what is up next one each.',
      (tester) async {
        await openSyncV2(tester, backend);

        final feature = tester.getSize(blockRow('Conflict resolution')).height;
        final fix = tester.getSize(blockRow('Crash on an empty table')).height;
        final next = tester.getSize(blockRow('Schema export')).height;
        expect(
          (longer: feature > fix, same: next == fix),
          (longer: true, same: true),
        );
      },
    );

    testWidgets('when it shows, '
        'then it says 4 new since you read it at 16:30.', (tester) async {
      await openSyncV2(tester, backend);

      expect(
        inState(find.text('4 new since you read it at 16:30')),
        findsOneWidget,
      );
    });

    testWidgets(
      'when it shows, '
      'then the four items new to you show their dots, and the fix under way none.',
      (tester) async {
        await openSyncV2(tester, backend);

        expect(
          [
            opacityOf(tester, dotOf('Conflict resolution')),
            opacityOf(tester, dotOf('Batch uploads')),
            opacityOf(tester, dotOf('Retry backoff caps at 30 s')),
            opacityOf(tester, dotOf('Windows CI is twice as slow')),
            opacityOf(tester, dotOf('Crash on an empty table')),
          ],
          [1, 1, 1, 1, 0],
        );
      },
    );

    testWidgets('when it shows, '
        'then Done counts 3 and Flags 2, each folded to what is new to you.', (
      tester,
    ) async {
      await openSyncV2(tester, backend);

      expect(
        (
          done: foldCount('DONE', '3').evaluate().length,
          flags: foldCount('FLAGS', '2').evaluate().length,
          doneBefore: inState(
            find.text('Deltas for long lists'),
          ).evaluate().length,
          flagBefore: inState(
            find.text('A test leaves a temp folder'),
          ).evaluate().length,
        ),
        (done: 1, flags: 1, doneBefore: 0, flagBefore: 0),
      );
    });

    testWidgets('when it shows, '
        "then each row's marker says what its item is and where it stands.", (
      tester,
    ) async {
      await openSyncV2(tester, backend);

      expect(
        [
          for (final title in [
            'Conflict resolution',
            'Crash on an empty table',
            'Schema export',
            'Retry backoff caps at 30 s',
            'Windows CI is twice as slow',
          ])
            (markerOf(tester, title).kind, markerOf(tester, title).stand),
        ],
        [
          (StateKind.feature, Stand.on),
          (StateKind.fix, Stand.on),
          (StateKind.feature, Stand.next),
          (StateKind.fix, Stand.done),
          (StateKind.flag, Stand.on),
        ],
      );
    });

    testWidgets(
      'when it shows, '
      'then the ring of a feature under way is filled, and that of one up next empty.',
      (tester) async {
        await openSyncV2(tester, backend);

        expect(
          (
            on: coreOf(tester, 'Conflict resolution'),
            next: coreOf(tester, 'Schema export'),
          ),
          (on: 1.0, next: 0.0),
        );
      },
    );

    testWidgets('when it shows, '
        'then Batch uploads says it waits on you, and for what.', (
      tester,
    ) async {
      await openSyncV2(tester, backend);

      expect(
        find.descendant(
          of: blockRow('Batch uploads'),
          matching: find.text('Waits on you: 500 or 1000 per batch? ›'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when it shows, '
        'then the routine reads as pills at its foot.', (tester) async {
      await openSyncV2(tester, backend);

      expect(
        [
          'Released 0.9.2 on pub.dev',
          'Example app 0.9.2 on your phone and Windows',
          'CI on main passing',
        ].map((pill) => inState(find.text(pill)).evaluate().length),
        [1, 1, 1],
      );
    });

    testWidgets('when you click what Batch uploads waits on, '
        'then its decision opens in the side panel.', (tester) async {
      await openSyncV2(tester, backend);

      await tapAndLetEnd(
        tester,
        inState(find.text('Waits on you: 500 or 1000 per batch? ›')),
      );

      expect(
        inPanel(
          find.textContaining('500 or 1000 per batch?', findRichText: true),
        ),
        findsWidgets,
      );
    });

    testWidgets('when you click what Batch uploads waits on, '
        'then Batch uploads is read, as a click on its row reads it.', (
      tester,
    ) async {
      await openSyncV2(tester, backend);

      await tapAndLetEnd(
        tester,
        inState(find.text('Waits on you: 500 or 1000 per batch? ›')),
      );

      expect(backend.statesRead.singleOrNull, (
        StatePage.syncV2.id,
        'batches',
        2,
      ));
    });

    testWidgets(
      'when you read Conflict resolution, it finishes, Done is cleared and a new item comes under its id, '
      'then the new item shows its dot.',
      (tester) async {
        await openSyncV2(tester, backend);

        await tapAndLetEnd(tester, ackOf('Conflict resolution'));
        backend.tellState(
          StatePage.syncV2.id,
          stateWith(backend, 'conflicts', (block) => finished(block, 6)),
        );
        await deliver(tester);
        await letMotionEnd(tester);
        await tapAndLetEnd(tester, inState(find.text('Clear all')));
        backend.tellState(
          StatePage.syncV2.id,
          backend
              .stateOf(StatePage.syncV2.id)
              .copyWith(
                blocks: [
                  ...backend.stateOf(StatePage.syncV2.id).blocks,
                  StateBlock(
                    id: 'conflicts',
                    title: 'Conflicts after the next release',
                    kind: StateKind.feature,
                    lines: [StatePage.line(1, 18, 53, 'Looking into a report')],
                    changedAt: StatePage.at(18, 53),
                    version: 1,
                    news: StateNews(
                      lines: [
                        StatePage.line(1, 18, 53, 'Looking into a report'),
                      ],
                    ),
                  ),
                ],
              ),
        );
        await deliver(tester);
        await letMotionEnd(tester);

        expect(opacityOf(tester, dotOf('Conflicts after the next release')), 1);
      },
    );

    testWidgets("when the pointer rests on Batch uploads' ✓, "
        'then its tip says Read.', (tester) async {
      await openSyncV2(tester, backend);

      await restMouseOn(tester, ackOf('Batch uploads'));

      expect(tipSays(ackOf('Batch uploads'), 'Read'), findsOneWidget);
    });

    testWidgets("when you click Batch uploads' ✓, "
        'then its dot goes, and the server reads it up to its version.', (
      tester,
    ) async {
      await openSyncV2(tester, backend);

      await tapAndLetEnd(tester, ackOf('Batch uploads'));

      expect(
        (
          dot: opacityOf(tester, dotOf('Batch uploads')),
          read: backend.statesRead.singleOrNull,
        ),
        (dot: 0.0, read: (StatePage.syncV2.id, 'batches', 2)),
      );
    });

    testWidgets("when you click Batch uploads' ✓, "
        'then the strip and the panel count 3 new.', (tester) async {
      await openSyncV2(tester, backend);

      await tapAndLetEnd(tester, ackOf('Batch uploads'));

      expect(
        (
          strip: onStrip(find.text('3 new')).evaluate().length,
          panel: inState(
            find.text('3 new since you read it at 16:30'),
          ).evaluate().length,
        ),
        (strip: 1, panel: 1),
      );
    });

    testWidgets(
      "when you click Batch uploads' ✓ and half a short motion passes, "
      'then its dot is fading, neither shown nor gone.',
      (tester) async {
        await openSyncV2(tester, backend);

        await tester.tap(ackOf('Batch uploads'));
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          opacityOf(tester, dotOf('Batch uploads')),
          inExclusiveRange(0, 1),
        );
      },
    );

    testWidgets("when you click Batch uploads' ✓, "
        "then its dot is gone within motion.md's limit.", (tester) async {
      await openSyncV2(tester, backend);

      await tester.tap(ackOf('Batch uploads'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(opacityOf(tester, dotOf('Batch uploads')), 0);
    });

    testWidgets('when the mouse rests on Batch uploads for a second, '
        'then it is read: its dot goes, and the server reads it.', (
      tester,
    ) async {
      await openSyncV2(tester, backend);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(blockRow('Batch uploads')));
      await tester.pump(StatePanel.restFor);
      await letMotionEnd(tester);

      expect(
        (
          dot: opacityOf(tester, dotOf('Batch uploads')),
          read: backend.statesRead.singleOrNull,
        ),
        (dot: 0.0, read: (StatePage.syncV2.id, 'batches', 2)),
      );
    });

    testWidgets(
      'when the mouse passes over Batch uploads, resting half a second, '
      'then nothing is read.',
      (tester) async {
        await openSyncV2(tester, backend);

        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(blockRow('Batch uploads')));
        await tester.pump(StatePanel.restFor ~/ 2);
        await mouse.moveTo(Offset.zero);
        await tester.pump(StatePanel.restFor);
        await letMotionEnd(tester);

        expect(
          (
            dot: opacityOf(tester, dotOf('Batch uploads')),
            read: backend.statesRead.length,
          ),
          (dot: 1.0, read: 0),
        );
      },
    );

    testWidgets('when you click Conflict resolution, '
        'then its history shows its five steps, the latest first.', (
      tester,
    ) async {
      await openSyncV2(tester, backend);

      await tapAndLetEnd(tester, inState(find.text('Conflict resolution')));

      final tops = [
        for (final step in [
          'Re-review of the two fixes, by the reviewer',
          "Review asked for two: a merge that drops a field, and a test that "
              "can't fail",
          'Moved to review: the server half passed its checks, the app half '
              'is wired',
          'Built: last-writer-wins per field, with the losing values kept',
          'Designed: per-field merges, as you chose',
        ])
          tester
              .getTopLeft(inStateHistory(find.text(step, findRichText: true)))
              .dy,
      ];
      expect(tops, [...tops]..sort());
    });

    testWidgets(
      'when you click Conflict resolution, '
      'then it is read: its dot goes, and the server reads it up to its version.',
      (tester) async {
        await openSyncV2(tester, backend);

        await tapAndLetEnd(tester, inState(find.text('Conflict resolution')));

        expect(
          (
            dot: opacityOf(tester, dotOf('Conflict resolution')),
            read: backend.statesRead.singleOrNull,
          ),
          (dot: 0.0, read: (StatePage.syncV2.id, 'conflicts', 5)),
        );
      },
    );

    testWidgets(
      'when you click Conflict resolution and half a short motion passes, '
      'then its history is opening under its row, neither shut nor whole.',
      (tester) async {
        await openSyncV2(tester, backend);

        await tester.tap(inState(find.text('Conflict resolution')));
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          openedOf(tester, find.byType(StateHistory)),
          inExclusiveRange(0, 1),
        );
      },
    );

    testWidgets('when you click Conflict resolution, '
        "then its history is whole within motion.md's limit.", (tester) async {
      await openSyncV2(tester, backend);

      await tester.tap(inState(find.text('Conflict resolution')));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(openedOf(tester, find.byType(StateHistory)), 1);
    });

    testWidgets(
      'when you click Conflict resolution, '
      'then the field under its history names it by its title, as its row does.',
      (tester) async {
        await openSyncV2(tester, backend);

        await tapAndLetEnd(tester, inState(find.text('Conflict resolution')));

        expect(
          inState(find.text('Ask about Conflict resolution…')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when you click Conflict resolution and Batch uploads after it, '
      "then Batch uploads' history alone shows.",
      (tester) async {
        await openSyncV2(tester, backend);

        await tapAndLetEnd(tester, inState(find.text('Conflict resolution')));
        await tapAndLetEnd(tester, inState(find.text('Batch uploads')));

        expect(
          (
            histories: find.byType(StateHistory).evaluate().length,
            batches: inStateHistory(
              find.text('Started on the server half', findRichText: true),
            ).evaluate().length,
          ),
          (histories: 1, batches: 1),
        );
      },
    );

    testWidgets('when you click Mark all read, '
        "then no row shows a dot, and the line of what's new goes.", (
      tester,
    ) async {
      await openSyncV2(tester, backend);

      await tapAndLetEnd(tester, inState(find.text('Mark all read')));

      expect(
        (
          conflicts: opacityOf(tester, dotOf('Conflict resolution')),
          batches: opacityOf(tester, dotOf('Batch uploads')),
          since: inState(
            find.textContaining('new since you read it'),
          ).evaluate().length,
        ),
        (conflicts: 0.0, batches: 0.0, since: 0),
      );
    });

    testWidgets(
      'when you click Mark all read, '
      'then the server is told you read it all up to 18:40, its newest line, not as an open.',
      (tester) async {
        await openSyncV2(tester, backend);

        await tapAndLetEnd(tester, inState(find.text('Mark all read')));

        expect(backend.statesSeen.singleOrNull, (
          StatePage.syncV2.id,
          StatePage.at(18, 40),
          opened: false,
        ));
      },
    );

    testWidgets('when you click Mark all read, '
        'then the strip counts nothing new.', (tester) async {
      await openSyncV2(tester, backend);

      await tapAndLetEnd(tester, inState(find.text('Mark all read')));

      expect(onStrip(find.textContaining(' new')), findsNothing);
    });

    testWidgets("when you click Retry backoff's ✓, "
        'then it folds away from under Done, which stays folded.', (
      tester,
    ) async {
      await openSyncV2(tester, backend);

      await tapAndLetEnd(tester, ackOf('Retry backoff caps at 30 s'));

      expect(
        (
          backoff: inState(
            find.text('Retry backoff caps at 30 s'),
          ).evaluate().length,
          done: foldCount('DONE', '3').evaluate().length,
        ),
        (backoff: 0, done: 1),
      );
    });

    testWidgets('when you click Done, '
        'then its three items show, the latest done first.', (tester) async {
      await openSyncV2(tester, backend);

      await tapAndLetEnd(tester, inState(find.text('DONE')));

      final tops = topsInState(tester, [
        'Retry backoff caps at 30 s',
        'Deltas for long lists',
        'Clock skew guard',
      ]);
      expect(tops, [...tops]..sort());
    });

    testWidgets('when you click Flags, '
        'then both flags show, in the order each was raised.', (tester) async {
      await openSyncV2(tester, backend);

      await tapAndLetEnd(tester, inState(find.text('FLAGS')));

      final tops = topsInState(tester, [
        'A test leaves a temp folder',
        'Windows CI is twice as slow',
      ]);
      expect(tops, [...tops]..sort());
    });

    testWidgets(
      'when the server tells Conflict resolution read on another device, '
      'then its dot goes, and the strip counts 3 new.',
      (tester) async {
        await openSyncV2(tester, backend);

        backend.tellState(
          StatePage.syncV2.id,
          comingWith('conflicts', (block) => block.copyWith(news: null)),
        );
        await deliver(tester);
        await letMotionEnd(tester);

        expect(
          (
            dot: opacityOf(tester, dotOf('Conflict resolution')),
            strip: onStrip(find.text('3 new')).evaluate().length,
          ),
          (dot: 0.0, strip: 1),
        );
      },
    );

    testWidgets('when Schema export starts and half a short motion passes, '
        'then its ring is filling, neither empty nor whole.', (tester) async {
      await openSyncV2(tester, backend);

      backend.tellState(
        StatePage.syncV2.id,
        comingWith('schema', (block) => block.copyWith(upNext: false)),
      );
      await deliver(tester);
      await tester.pump(midMotion);

      expect(coreOf(tester, 'Schema export'), inExclusiveRange(0, 1));
    });

    testWidgets('when Schema export starts, '
        "then its ring is filled within motion.md's limit.", (tester) async {
      await openSyncV2(tester, backend);

      backend.tellState(
        StatePage.syncV2.id,
        comingWith('schema', (block) => block.copyWith(upNext: false)),
      );
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(coreOf(tester, 'Schema export'), 1);
    });
  });

  group(
    'Given Sync v2 coming back, its state open, on a server whose reads are lost on their way,',
    () {
      late LosingReads backend;

      setUp(() => backend = LosingReads());

      testWidgets("when you click Conflict resolution's ✓, "
          'then the loss is reported, and its dot shows again.', (
        tester,
      ) async {
        await openSyncV2(tester, backend);

        await tapAndLetEnd(tester, ackOf('Conflict resolution'));
        final reported = tester.takeException();

        expect(
          (
            lost: reported is LostRead,
            dot: opacityOf(tester, dotOf('Conflict resolution')),
          ),
          (lost: true, dot: 1.0),
        );
      });

      testWidgets(
        "when you click Conflict resolution's ✓, and its row once reads reach the server again, "
        'then the first read is lost, and the server reads the second.',
        (tester) async {
          await openSyncV2(tester, backend);

          await tapAndLetEnd(tester, ackOf('Conflict resolution'));
          final reported = tester.takeException();
          backend.losing = false;
          await tapAndLetEnd(tester, inState(find.text('Conflict resolution')));

          expect(
            (lost: reported is LostRead, read: backend.statesRead.singleOrNull),
            (lost: true, read: (StatePage.syncV2.id, 'conflicts', 5)),
          );
        },
      );

      testWidgets(
        'when you click Mark all read, '
        'then the loss is reported, and the strip counts 4 new again, Mark all read offered.',
        (tester) async {
          await openSyncV2(tester, backend);

          await tapAndLetEnd(tester, inState(find.text('Mark all read')));
          final reported = tester.takeException();

          expect(
            (
              lost: reported is LostRead,
              strip: onStrip(find.text('4 new')).evaluate().length,
              markAll: inState(find.text('Mark all read')).evaluate().length,
            ),
            (lost: true, strip: 1, markAll: 1),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Sync v2 whose release is written with bold and code, '
    'when its state opens, '
    'then its pill reads Released 0.9.2 on pub.dev, as a bubble draws it, no mark as written.',
    (tester) async {
      final backend = StatePage.backend(
        state: toldOf(
          StateView(
            blocks: [
              StatePage.headline,
              StateBlock(
                id: 'released',
                title: 'Released',
                kind: StateKind.fact,
                lines: [StatePage.line(1, 18, 45, '**0.9.2** on `pub.dev`')],
                changedAt: StatePage.at(18, 45),
              ),
            ],
            seenAt: StatePage.readAt,
          ),
        ),
      );
      await showStatePage(tester, backend, StatePage.syncV2.id);

      await openState(tester);

      expect(inState(find.text('Released 0.9.2 on pub.dev')), findsOneWidget);
    },
  );

  group('Given reduced motion and Sync v2 coming back, its state open,', () {
    late FakeBackend backend;

    setUp(() => backend = StatePage.backend());

    testWidgets("when you click Batch uploads' ✓ and a frame passes, "
        'then its dot is gone at once.', (tester) async {
      setReducedMotion(tester);
      await openSyncV2(tester, backend);

      await tester.tap(ackOf('Batch uploads'));
      await tester.pump();
      await tester.pump();

      expect(opacityOf(tester, dotOf('Batch uploads')), 0);
    });

    testWidgets('when you click Conflict resolution and a frame passes, '
        'then its history is whole at once.', (tester) async {
      setReducedMotion(tester);
      await openSyncV2(tester, backend);

      await tester.tap(inState(find.text('Conflict resolution')));
      await tester.pump();
      await tester.pump();

      expect(openedOf(tester, find.byType(StateHistory)), 1);
    });

    testWidgets('when Schema export starts and a frame passes, '
        'then its ring is filled at once.', (tester) async {
      setReducedMotion(tester);
      await openSyncV2(tester, backend);

      backend.tellState(
        StatePage.syncV2.id,
        comingWith('schema', (block) => block.copyWith(upNext: false)),
      );
      await deliver(tester);
      await tester.pump();

      expect(coreOf(tester, 'Schema export'), 1);
    });
  });

  testWidgets('Given Flaky test, one agent on one fix, read at 15:40, '
      'when its state opens, '
      'then it shows its fix, new to you, and Done folded, with no Flags.', (
    tester,
  ) async {
    await showStatePage(tester, StatePage.backend(), StatePage.flaky.id);

    await openState(tester);

    expect(
      (
        fix: opacityOf(tester, dotOf('Why the pool test flakes')),
        since: inState(
          find.text('1 new since you read it at 15:40'),
        ).evaluate().length,
        done: foldCount('DONE', '1').evaluate().length,
        flags: inState(find.text('FLAGS')).evaluate().length,
      ),
      (fix: 1.0, since: 1, done: 1, flags: 0),
    );
  });

  group('Given Sync v2 on the phone, coming back, its state open,', () {
    late FakeBackend backend;

    setUp(() => backend = StatePage.backend());

    Future<void> openOnPhone(WidgetTester tester) async {
      await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);
      await openState(tester);
    }

    testWidgets('when it shows, '
        'then a fix takes two lines too, its title over its line.', (
      tester,
    ) async {
      await openOnPhone(tester);

      expect(
        tester.getTopLeft(inState(find.text('Crash on an empty table'))).dy,
        lessThan(
          tester
              .getTopLeft(
                inState(
                  find.text(
                    'Next for the reviewer: a guard, and a test that fails '
                    'without it',
                  ),
                ),
              )
              .dy,
        ),
      );
    });

    testWidgets('when it shows, '
        'then its rows show no avatars, which stay in the app bar.', (
      tester,
    ) async {
      await openOnPhone(tester);

      expect(inState(find.byType(MemberAvatar)), findsNothing);
    });

    testWidgets('when it shows, '
        'then it says 4 new since 16:30.', (tester) async {
      await openOnPhone(tester);

      expect(inState(find.text('4 new since 16:30')), findsOneWidget);
    });

    testWidgets("when Batch uploads' ✓ is pressed long just above it, "
        'then its tip says Read.', (tester) async {
      await openOnPhone(tester);

      await tester.longPressAt(justAbove(tester, ackOf('Batch uploads')));
      await tester.pump();

      expect(tipSays(ackOf('Batch uploads'), 'Read'), findsOneWidget);
    });

    testWidgets('when you tap Batch uploads, '
        'then its history opens, and it is read.', (tester) async {
      await openOnPhone(tester);

      await tapAndLetEnd(tester, inState(find.text('Batch uploads')));

      expect(
        (
          history: inStateHistory(
            find.text('Started on the server half', findRichText: true),
          ).evaluate().length,
          read: backend.statesRead.singleOrNull,
        ),
        (history: 1, read: (StatePage.syncV2.id, 'batches', 2)),
      );
    });
  });
}
