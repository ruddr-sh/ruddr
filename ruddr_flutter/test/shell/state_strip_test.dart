import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/quiet_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import 'projects_rail_test.dart' show viewLink;

/// S25 as [QuietPage.atRest] has it, landed and dropped at 17:12, its drop
/// a version S23's last line has too.
final s25Dropped = StateBlock(
  id: QuietPage.s25.id,
  title: QuietPage.s25.title,
  members: QuietPage.s25.members,
  lines: [QuietPage.line(4, 17, 12, 'S25 landed'), ...QuietPage.s25.lines],
  changedAt: QuietPage.at(17, 12),
  droppedAt: QuietPage.at(17, 12),
  thread: QuietPage.s25.thread,
);

/// Round 2's CI flag, dropped at 16:00, after S23 was done: out of the
/// panel.
final ciFlagDropped = StateBlock(
  id: 'ci',
  title: 'Windows CI is twice as slow',
  lines: [
    QuietPage.line(1, 15, 30, "Since Monday's runner image; nothing fails"),
  ],
  changedAt: QuietPage.at(16, 0),
  droppedAt: QuietPage.at(16, 0),
  kind: StateKind.flag,
);

void main() {
  group('Given Round 2 at rest, S24 and A24 changed as it showed,', () {
    late FakeBackend backend;

    setUp(
      () => backend = QuietPage.backend(
        state: QuietPage.beforeRest,
        chats: QuietPage.chatsAtRest,
      ),
    );

    testWidgets('when it shows, '
        "then its strip reads its headline, Landing round 2: in bold.", (
      tester,
    ) async {
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      expect(
        (stripWords(tester), stripBold(tester)),
        (QuietPage.headline, 'Landing round 2:'),
      );
    });

    testWidgets('when it shows, '
        'then its strip counts 2 new.', (tester) async {
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      expect(onStrip(find.text('2 new')), findsOneWidget);
    });

    testWidgets('when it shows, '
        'then its strip lies under its header and over its thread.', (
      tester,
    ) async {
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      final strip = tester.getRect(stateStrip);
      expect(
        strip.top,
        greaterThanOrEqualTo(tester.getRect(find.byType(TeamButton)).bottom),
      );
      expect(
        strip.bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(ThreadView)).top),
      );
    });

    testWidgets(
      'when you click its strip, '
      'then its state shows from the strip down over the thread, which stays where it was.',
      (tester) async {
        await showRound2(tester, backend);
        await tellRound2(tester, backend, QuietPage.atRest);
        final thread = tester.getRect(find.byType(ThreadView));

        await openState(tester);

        expect(
          tester.getTopLeft(find.byType(StatePanel)).dy,
          moreOrLessEquals(tester.getRect(stateStrip).bottom, epsilon: 1),
        );
        expect(tester.getRect(find.byType(ThreadView)), thread);
      },
    );

    testWidgets(
      'when you click its strip, '
      'then its blocks show in the order each was first written, Done last.',
      (tester) async {
        await showRound2(tester, backend);
        await tellRound2(tester, backend, QuietPage.atRest);

        await openState(tester);

        final tops = topsInState(tester, [
          'S24 · Pause one agent',
          'A24 · Pause, in the app',
          'S25 · Projects and notes',
          'A25 · Projects view',
          'Installed',
          'Done',
        ]);
        expect(tops, [...tops]..sort());
      },
    );

    testWidgets(
      'when you click its strip, '
      'then the server is told you opened its state, seen up to 17:02, its newest version.',
      (tester) async {
        await showRound2(tester, backend);
        await tellRound2(tester, backend, QuietPage.atRest);

        await openState(tester);

        expect(backend.statesSeen, [
          (QuietPage.round2.id, QuietPage.at(17, 2), opened: true),
        ]);
      },
    );

    testWidgets('when you click its strip, '
        "then S24's and A24's dots show, and S25's doesn't.", (tester) async {
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      await openState(tester);

      expect(
        [
          opacityOf(tester, dotOf('S24 · Pause one agent')),
          opacityOf(tester, dotOf('A24 · Pause, in the app')),
          opacityOf(tester, dotOf('S25 · Projects and notes')),
        ],
        [1, 1, 0],
      );
    });

    testWidgets('when you click its strip, '
        'then its strip counts nothing new.', (tester) async {
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      await openState(tester);

      expect(onStrip(find.text('2 new')), findsNothing);
    });

    testWidgets('when you click its strip, '
        'then S24 shows its latest line alone, and 4 earlier.', (tester) async {
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      await openState(tester);

      expect(
        inState(find.text('Review round 3 · server-reviewer')),
        findsOneWidget,
      );
      expect(
        inState(find.text('Fixed for round 3, through the gate')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: blockRow('S24 · Pause one agent'),
          matching: find.text('4 earlier'),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'when you click its strip, '
      'then midway its state is growing down from the strip, and its chevron turning.',
      (tester) async {
        await showRound2(tester, backend);
        await tellRound2(tester, backend, QuietPage.atRest);

        await tester.tap(stateStrip);
        await tester.pump();
        await tester.pump(midMotion);
        final height = stateHeight(tester);
        final turns = tester
            .widget<RotationTransition>(
              onStrip(find.byType(RotationTransition)),
            )
            .turns
            .value;
        await letMotionEnd(tester);

        expect(height, inExclusiveRange(0, stateHeight(tester)));
        expect(turns, inExclusiveRange(0, .5));
      },
    );

    testWidgets('when you click its strip, '
        'then its state slides down into its place under the strip, '
        'above it a frame later and there once open.', (tester) async {
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      await tester.tap(stateStrip);
      await tester.pump();
      final starting = tester.getRect(find.byType(StatePanel)).top;
      final placeStarting = tester.getRect(statePlace).top;
      await letMotionEnd(tester);
      final open = tester.getRect(find.byType(StatePanel)).top;

      expect(starting, lessThan(placeStarting));
      expect(open, moreOrLessEquals(tester.getRect(stateStrip).bottom));
    });

    testWidgets('when you click its strip, '
        'then midway its count is folding away.', (tester) async {
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);

      await tester.tap(stateStrip);
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        openedOf(tester, onStrip(find.text('2 new'))),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets(
      'when you click its run, '
      'then its lines read Updated A24 and Updated S24, each with its line.',
      (tester) async {
        await showRound2(tester, backend);
        await tellRound2(tester, backend, QuietPage.atRest);

        await tapAndLetEnd(tester, inThread(find.text(QuietPage.restingLine)));

        expect(
          [
            inThread(find.text('Updated A24')),
            inThread(find.text('Approved · lands with S24')),
            inThread(find.text('Updated S24')),
            inThread(find.text(QuietPage.restingLine)),
          ].map((finder) => finder.evaluate().length),
          [1, 1, 1, 1],
        );
      },
    );

    testWidgets(
      "when you click its team's button, "
      'then the team strip takes the place under the header, and the state strip folds away.',
      (tester) async {
        await showRound2(tester, backend);
        await tellRound2(tester, backend, QuietPage.atRest);

        await tapAndLetEnd(tester, find.byType(TeamButton));

        expect(find.byType(TeamStrip), findsOneWidget);
        expect(tester.getSize(stateStrip).height, 0);
      },
    );

    testWidgets("when you click its team's button, "
        'then midway the state strip is folding away.', (tester) async {
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);
      final shown = tester.getSize(stateStrip).height;

      await tester.tap(find.byType(TeamButton));
      await tester.pump();
      await tester.pump(midMotion);

      expect(tester.getSize(stateStrip).height, inExclusiveRange(0, shown));
    });

    testWidgets("when you click its team's button twice, "
        'then the state strip is back under the header.', (tester) async {
      await showRound2(tester, backend);
      await tellRound2(tester, backend, QuietPage.atRest);
      final shown = tester.getSize(stateStrip).height;

      await tapAndLetEnd(tester, find.byType(TeamButton));
      await tapAndLetEnd(tester, find.byType(TeamButton));

      expect(tester.getSize(stateStrip).height, shown);
    });
  });

  group("Given Round 2's state open,", () {
    late FakeBackend backend;

    setUp(() => backend = QuietPage.backend(chats: QuietPage.chatsAtRest));

    testWidgets('when you click its strip again, '
        'then the state folds back into the strip and goes.', (tester) async {
      await showRound2(tester, backend);
      await openState(tester);

      await openState(tester);

      expect(find.byType(StatePanel), findsNothing);
    });

    testWidgets('when you click its strip again, '
        'then midway the state is folding back into the strip.', (
      tester,
    ) async {
      await showRound2(tester, backend);
      await openState(tester);
      final open = stateHeight(tester);

      await tester.tap(stateStrip);
      await tester.pump();
      await tester.pump(midMotion);

      expect(stateHeight(tester), inExclusiveRange(0, open));
    });

    testWidgets('when you click its strip again, '
        'then midway the state slides up under the strip, above its place.', (
      tester,
    ) async {
      await showRound2(tester, backend);
      await openState(tester);
      final open = tester.getRect(find.byType(StatePanel));

      await tester.tap(stateStrip);
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        tester.getRect(find.byType(StatePanel)).top,
        inExclusiveRange(open.top - open.height, open.top),
      );
    });

    testWidgets('when you press Escape, '
        'then the state closes.', (tester) async {
      await showRound2(tester, backend);
      await openState(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await letMotionEnd(tester);

      expect(find.byType(StatePanel), findsNothing);
    });

    testWidgets('when you click its thread under it, '
        'then the state closes.', (tester) async {
      await showRound2(tester, backend);
      await openState(tester);

      await tapAndLetEnd(tester, inThread(find.text(QuietPage.restingLine)));

      expect(find.byType(StatePanel), findsNothing);
    });

    testWidgets('when you open Search and come back to Round 2, '
        'then its state shows closed.', (tester) async {
      await showRound2(tester, backend);
      await openState(tester);

      await showChat(tester, ChatState.search.id);
      await showChat(tester, QuietPage.round2.id);
      await letMotionEnd(tester);

      expect(find.byType(StatePanel), findsNothing);
    });

    testWidgets('when you open Projects and come back to Chats, '
        'then its state shows closed.', (tester) async {
      await showRound2(tester, backend);
      await openState(tester);

      await tapAndLetEnd(tester, viewLink('Projects'));
      await tapAndLetEnd(tester, viewLink('Chats'));

      expect(find.byType(StatePanel), findsNothing);
    });

    testWidgets('when you close it and open it again, '
        'then the server is told you opened it twice, each up to 17:02.', (
      tester,
    ) async {
      await showRound2(tester, backend);
      await openState(tester);

      await openState(tester);
      await openState(tester);

      expect(backend.statesSeen, [
        (QuietPage.round2.id, QuietPage.at(17, 2), opened: true),
        (QuietPage.round2.id, QuietPage.at(17, 2), opened: true),
      ]);
    });

    testWidgets(
      'when you click its strip again and again midway as it folds back, '
      'then the server is told you opened it twice, each up to 17:02.',
      (tester) async {
        await showRound2(tester, backend);
        await openState(tester);

        await tester.tap(stateStrip);
        await tester.pump();
        await tester.pump(midMotion);
        await tapAndLetEnd(tester, stateStrip);

        expect(backend.statesSeen, [
          (QuietPage.round2.id, QuietPage.at(17, 2), opened: true),
          (QuietPage.round2.id, QuietPage.at(17, 2), opened: true),
        ]);
      },
    );

    testWidgets('when you close it and open it again, '
        'then no block shows a dot.', (tester) async {
      await showRound2(tester, backend);
      await openState(tester);

      await openState(tester);
      await openState(tester);

      expect(
        [
          opacityOf(tester, dotOf('S24 · Pause one agent')),
          opacityOf(tester, dotOf('A24 · Pause, in the app')),
        ],
        [0, 0],
      );
    });

    testWidgets(
      'when S25 gets a new line, '
      "then S25's dot shows, and the server is told you saw it up to that line.",
      (tester) async {
        await showRound2(tester, backend);
        await openState(tester);

        await tellRound2(
          tester,
          backend,
          QuietPage.atRestWith(QuietPage.s25Moved),
        );

        expect(opacityOf(tester, dotOf('S25 · Projects and notes')), 1);
        expect(backend.statesSeen.last, (
          QuietPage.round2.id,
          QuietPage.at(17, 10),
          opened: false,
        ));
      },
    );

    testWidgets(
      'when S25 gets a new line, '
      'then the server is told you opened it once, up to 17:02, and saw that line after, not as an open.',
      (tester) async {
        await showRound2(tester, backend);
        await openState(tester);

        await tellRound2(
          tester,
          backend,
          QuietPage.atRestWith(QuietPage.s25Moved),
        );

        expect(backend.statesSeen, [
          (QuietPage.round2.id, QuietPage.at(17, 2), opened: true),
          (QuietPage.round2.id, QuietPage.at(17, 10), opened: false),
        ]);
      },
    );

    testWidgets('when S25 gets a new line, '
        "then midway S25's dot is fading in.", (tester) async {
      await showRound2(tester, backend);
      await openState(tester);

      backend.tellState(
        QuietPage.round2.id,
        QuietPage.atRestWith(QuietPage.s25Moved),
      );
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        opacityOf(tester, dotOf('S25 · Projects and notes')),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets('when S25 gets a new line, '
        'then midway the new line is opening in at the top of its timeline.', (
      tester,
    ) async {
      await showRound2(tester, backend);
      await openState(tester);

      backend.tellState(
        QuietPage.round2.id,
        QuietPage.atRestWith(QuietPage.s25Moved),
      );
      await deliver(tester);
      await tester.pump(midMotion);
      final line = find
          .ancestor(
            of: inState(find.text('Rebased on S24, through the gate')),
            matching: find.byType(FoldTransition),
          )
          .first;
      final midway = tester.getSize(line).height;
      await letMotionEnd(tester);

      expect(midway, inExclusiveRange(0, tester.getSize(line).height));
    });

    testWidgets('when you click S24, '
        'then its five lines show, the newest first, with no count.', (
      tester,
    ) async {
      await showRound2(tester, backend);
      await openState(tester);

      await tapAndLetEnd(tester, inState(find.text('S24 · Pause one agent')));

      final tops = topsInState(tester, [
        'Review round 3 · server-reviewer',
        'Fixed for round 3, through the gate',
        'Round 2: fix four, accept three in SPEC §21',
        'Round 1: twelve changes asked',
        'Through the gate, in review',
      ]);
      expect(tops, [...tops]..sort());
      expect(
        find.descendant(
          of: blockRow('S24 · Pause one agent'),
          matching: find.text('4 earlier'),
        ),
        findsNothing,
      );
    });

    testWidgets('when you click S24, '
        'then midway its earlier lines are opening under its latest.', (
      tester,
    ) async {
      await showRound2(tester, backend);
      await openState(tester);

      await tester.tap(inState(find.text('S24 · Pause one agent')));
      await tester.pump();
      await tester.pump(midMotion);
      final earlier = find
          .ancestor(
            of: inState(find.text('Fixed for round 3, through the gate')),
            matching: find.byType(FoldTransition),
          )
          .first;
      final midway = tester.getSize(earlier).height;
      await letMotionEnd(tester);

      expect(midway, inExclusiveRange(0, tester.getSize(earlier).height));
    });

    testWidgets('when you click S24 twice, '
        'then S24 shows its latest line alone again.', (tester) async {
      await showRound2(tester, backend);
      await openState(tester);

      await tapAndLetEnd(tester, inState(find.text('S24 · Pause one agent')));
      await tapAndLetEnd(tester, inState(find.text('S24 · Pause one agent')));

      expect(
        inState(find.text('Fixed for round 3, through the gate')),
        findsNothing,
      );
    });

    testWidgets(
      'when it shows, '
      "then S25's question and its answer lie under its latest line, S25 folded.",
      (tester) async {
        await showRound2(tester, backend);

        await openState(tester);

        final tops = [
          tester
              .getTopLeft(
                inState(find.text('Approved · lands after S24, on its tree')),
              )
              .dy,
          tester
              .getTopLeft(
                inState(
                  find.text('Why does S25 wait for S24?', findRichText: true),
                ),
              )
              .dy,
          tester
              .getTopLeft(
                inState(
                  find.textContaining(
                    "Its migration rebuilds chat with S24's new columns",
                    findRichText: true,
                  ),
                ),
              )
              .dy,
        ];
        expect(tops, [...tops]..sort());
      },
    );

    testWidgets("when you click the server-reviewer's avatar on S24, "
        "then the server-reviewer's chat opens.", (tester) async {
      await showRound2(tester, backend);
      await openState(tester);

      await tapAndLetEnd(
        tester,
        find.descendant(
          of: blockRow('S24 · Pause one agent'),
          matching: find.byType(MemberAvatar),
        ),
      );

      expect(find.text('Message Review S24…'), findsOneWidget);
    });

    testWidgets('when you click Done, '
        'then S23 shows as a block, its title over its last line.', (
      tester,
    ) async {
      await showRound2(tester, backend);
      await openState(tester);

      await tapAndLetEnd(tester, inState(find.text('Done')));

      expect(
        tester.getTopLeft(inState(find.text('S23 · Members strip'))).dy,
        lessThan(
          tester
              .getTopLeft(inState(find.text('S23 and A23 · landed as a7e19eb')))
              .dy,
        ),
      );
    });

    testWidgets('when you click Done, '
        'then midway S23 is opening in as a block.', (tester) async {
      await showRound2(tester, backend);
      await openState(tester);

      await tester.tap(inState(find.text('Done')));
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        openedOf(tester, inState(find.text('S23 · Members strip'))),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets("when you click Done's Clear all, "
        "then the server is asked to clear Round 2's Done.", (tester) async {
      await showRound2(tester, backend);
      await openState(tester);

      await tapAndLetEnd(tester, inState(find.text('Clear all')));

      expect(backend.donesCleared, [QuietPage.round2.id]);
    });

    testWidgets("when you click Done's Clear all, "
        'then Done goes from the state as the server answers, S23 with it.', (
      tester,
    ) async {
      await showRound2(tester, backend);
      await openState(tester);

      await tapAndLetEnd(tester, inState(find.text('Clear all')));

      expect(inState(find.text('Done')), findsNothing);
      expect(
        inState(find.text('S23 and A23 · landed as a7e19eb')),
        findsNothing,
      );
    });

    testWidgets('when S25 is dropped, '
        'then S25 moves under Done, its last line its drop.', (tester) async {
      await showRound2(tester, backend);
      await openState(tester);

      await tellRound2(tester, backend, QuietPage.atRestWith(s25Dropped));

      expect(inState(find.text('S25 · Projects and notes')), findsNothing);
      expect(
        tester.getTopLeft(inState(find.text('S25 landed'))).dy,
        greaterThan(tester.getTopLeft(inState(find.text('Done'))).dy),
      );
    });

    testWidgets('when S25 is dropped, '
        'then midway S25 is folding away from the open blocks.', (
      tester,
    ) async {
      await showRound2(tester, backend);
      await openState(tester);

      backend.tellState(QuietPage.round2.id, QuietPage.atRestWith(s25Dropped));
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        openedOf(tester, inState(find.text('S25 · Projects and notes'))),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets('when S25 is dropped, '
        'then midway its drop is opening in under Done.', (tester) async {
      await showRound2(tester, backend);
      await openState(tester);

      backend.tellState(QuietPage.round2.id, QuietPage.atRestWith(s25Dropped));
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        openedOf(tester, inState(find.text('S25 landed'))),
        inExclusiveRange(0, 1),
      );
    });
  });

  group(
    "Given Round 2's state open, its CI flag dropped after S23 was done,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = QuietPage.backend(
          state: QuietPage.atRest.copyWith(
            blocks: [...QuietPage.atRest.blocks, ciFlagDropped],
          ),
          chats: QuietPage.chatsAtRest,
        ),
      );

      testWidgets('when you click Done, '
          'then it lists S23 alone, the flag nowhere in the state.', (
        tester,
      ) async {
        await showRound2(tester, backend);
        await openState(tester);

        await tapAndLetEnd(tester, inState(find.text('Done')));

        expect(inState(find.text('S23 · Members strip')), findsOneWidget);
        expect(inState(find.text('Windows CI is twice as slow')), findsNothing);
        expect(
          inState(find.text("Since Monday's runner image; nothing fails")),
          findsNothing,
        );
      });

      testWidgets("when you click Done's Clear all, "
          'then Done goes from the state, nothing left under it.', (
        tester,
      ) async {
        await showRound2(tester, backend);
        await openState(tester);

        await tapAndLetEnd(tester, inState(find.text('Clear all')));

        expect(inState(find.text('Done')), findsNothing);
        expect(
          inState(find.text("Since Monday's runner image; nothing fails")),
          findsNothing,
        );
      });
    },
  );

  group(
    'Given Round 2 opened with four blocks changed since you looked at 17:02,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = QuietPage.backend(
          state: QuietPage.since,
          thread: QuietPage.threadSince,
          chats: QuietPage.chatsAtRest,
        ),
      );

      testWidgets(
        'when it shows, '
        'then its strip reads Since you looked: and their newest lines, in the order they changed.',
        (tester) async {
          await showRound2(tester, backend, at: QuietPage.sinceAt);

          expect(
            (stripWords(tester), stripBold(tester)),
            (
              'Since you looked: S24 and A24 landed · S25 landed · Windows and '
                  'phone at 5d2c0db · server at d982a2d · A25 waits for the reset',
              'Since you looked:',
            ),
          );
        },
      );

      testWidgets('when it shows, '
          'then its strip counts 4 new.', (tester) async {
        await showRound2(tester, backend, at: QuietPage.sinceAt);

        expect(onStrip(find.text('4 new')), findsOneWidget);
      });

      testWidgets('when A24 gets a new line as it shows, '
          'then its strip keeps its words, and counts 5 new.', (tester) async {
        await showRound2(tester, backend, at: QuietPage.sinceAt);
        final words = stripWords(tester);

        await tellRound2(
          tester,
          backend,
          QuietPage.since.copyWith(
            blocks: [
              for (final block in QuietPage.since.blocks)
                block.id == QuietPage.a24.id
                    ? StateBlock(
                        id: block.id,
                        title: block.title,
                        members: block.members,
                        lines: [
                          QuietPage.line(5, 18, 52, 'Landed with S24'),
                          ...block.lines,
                        ],
                        changedAt: QuietPage.at(18, 52),
                      )
                    : block,
            ],
          ),
        );

        expect(stripWords(tester), words);
        expect(onStrip(find.text('5 new')), findsOneWidget);
      });

      testWidgets('when A25, among them, gets a new line as it shows, '
          'then its strip keeps its words, and counts 4 new.', (tester) async {
        await showRound2(tester, backend, at: QuietPage.sinceAt);
        final words = stripWords(tester);

        await tellRound2(
          tester,
          backend,
          QuietPage.since.copyWith(
            blocks: [
              for (final block in QuietPage.since.blocks)
                block.id == QuietPage.a25.id
                    ? StateBlock(
                        id: block.id,
                        title: block.title,
                        members: block.members,
                        lines: [
                          QuietPage.line(
                            3,
                            18,
                            52,
                            'A25 starts after the reset',
                          ),
                          ...block.lines,
                        ],
                        changedAt: QuietPage.at(18, 52),
                      )
                    : block,
            ],
          ),
        );

        expect(stripWords(tester), words);
        expect(onStrip(find.text('4 new')), findsOneWidget);
      });

      testWidgets('when you open its state, '
          'then its strip reads its headline.', (tester) async {
        await showRound2(tester, backend, at: QuietPage.sinceAt);

        await openState(tester);

        expect(stripWords(tester), QuietPage.laterHeadline);
      });

      testWidgets('when you open its state, '
          'then midway the headline is fading in over what changed.', (
        tester,
      ) async {
        await showRound2(tester, backend, at: QuietPage.sinceAt);

        await tester.tap(stateStrip);
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          opacityOf(tester, onStrip(find.text(QuietPage.laterHeadline))),
          inExclusiveRange(0, 1),
        );
      });
    },
  );

  group('Given Round 2 with nothing changed since you looked,', () {
    late FakeBackend backend;

    setUp(
      () => backend = QuietPage.backend(
        state: QuietPage.beforeRest,
        chats: QuietPage.chatsAtRest,
      ),
    );

    testWidgets('when it shows, '
        'then its strip reads its headline and counts nothing new.', (
      tester,
    ) async {
      await showRound2(tester, backend);

      expect(stripWords(tester), QuietPage.headline);
      expect(onStrip(find.textContaining('new')), findsNothing);
    });
  });

  testWidgets('Given Round 2 whose state is its headline alone, '
      'when it shows, '
      'then its strip reads its headline.', (tester) async {
    await showRound2(
      tester,
      QuietPage.backend(
        state: StateView(blocks: [QuietPage.now], seenAt: QuietPage.lookedAt),
        chats: QuietPage.chatsAtRest,
      ),
    );

    expect(stripWords(tester), QuietPage.headline);
  });

  testWidgets('Given Round 2 with no state, '
      'when it shows, '
      'then nothing shows under its header.', (tester) async {
    await showRound2(
      tester,
      QuietPage.backend(state: const StateView(), chats: QuietPage.chatsAtRest),
    );

    expect(tester.getSize(stateStrip).height, 0);
  });

  testWidgets(
    'Given Round 2 whose run ends on S24 dropped and its headline written, '
    'when you click its run, '
    'then its lines read Dropped S24 and Updated the headline, each with its line.',
    (tester) async {
      await showRound2(
        tester,
        QuietPage.backend(
          chats: QuietPage.chatsAtRest,
          thread: [
            ...QuietPage.thread,
            StateChange(
              id: 'quiet-drop',
              at: QuietPage.at(17, 3),
              block: 's24',
              line: 'S24 and A24 landed',
              dropped: true,
            ),
            StateChange(
              id: 'quiet-headline',
              at: QuietPage.at(17, 4),
              block: StateBlock.now,
              line: 'Landing round 2: S25 next',
            ),
          ],
        ),
      );

      await tapAndLetEnd(
        tester,
        inThread(find.text('Landing round 2: S25 next')),
      );

      expect(
        [
          inThread(find.text('Dropped S24')),
          inThread(find.text('S24 and A24 landed')),
          inThread(find.text('Updated the headline')),
          inThread(find.text('Landing round 2: S25 next')),
        ].map((finder) => finder.evaluate().length),
        [1, 1, 1, 1],
      );
    },
  );

  group("Given Round 2's state open, S25 unfolded,", () {
    late FakeBackend backend;

    setUp(() => backend = QuietPage.backend(chats: QuietPage.chatsAtRest));

    testWidgets('when you ask Why not first? about it, '
        'then the server takes your question on S25.', (tester) async {
      await showRound2(tester, backend);
      await openState(tester);
      await tapAndLetEnd(
        tester,
        inState(find.text('S25 · Projects and notes')),
      );

      await tester.enterText(
        inState(find.byType(EditableText)),
        'Why not first?',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await deliver(tester);

      final (chat, block, entry) = backend.questions.single;
      expect(
        (chat, block, entry.text),
        (QuietPage.round2.id, 's25', 'Why not first?'),
      );
    });

    testWidgets('when you ask Why not first? about it, '
        "then your question shows last in S25's thread.", (tester) async {
      await showRound2(tester, backend);
      await openState(tester);
      await tapAndLetEnd(
        tester,
        inState(find.text('S25 · Projects and notes')),
      );

      await tester.enterText(
        inState(find.byType(EditableText)),
        'Why not first?',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await deliver(tester);
      await letMotionEnd(tester);

      expect(
        tester
            .getTopLeft(
              inState(find.text('Why not first?', findRichText: true)),
            )
            .dy,
        greaterThan(
          tester
              .getTopLeft(
                inState(
                  find.textContaining(
                    "Its migration rebuilds chat",
                    findRichText: true,
                  ),
                ),
              )
              .dy,
        ),
      );
    });

    testWidgets(
      'when you ask Why not first? about it, '
      "then midway your question is opening in at the foot of S25's thread.",
      (tester) async {
        await showRound2(tester, backend);
        await openState(tester);
        await tapAndLetEnd(
          tester,
          inState(find.text('S25 · Projects and notes')),
        );

        await tester.enterText(
          inState(find.byType(EditableText)),
          'Why not first?',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await deliver(tester);
        await tester.pump(midMotion);

        expect(
          openedOf(
            tester,
            inState(find.text('Why not first?', findRichText: true)),
          ),
          inExclusiveRange(0, 1),
        );
      },
    );

    testWidgets(
      'when you ask Why not first? and write And A25? in its place while it is on its way, '
      'then And A25? stays in the field once the server takes your question.',
      (tester) async {
        final taken = Completer<void>();
        backend.questionsAfter = taken.future;
        await showRound2(tester, backend);
        await openState(tester);
        await tapAndLetEnd(
          tester,
          inState(find.text('S25 · Projects and notes')),
        );

        await tester.enterText(
          inState(find.byType(EditableText)),
          'Why not first?',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.enterText(inState(find.byType(EditableText)), 'And A25?');
        taken.complete();
        await deliver(tester);
        await letMotionEnd(tester);

        expect(
          tester
              .widget<EditableText>(inState(find.byType(EditableText)))
              .controller
              .text,
          'And A25?',
        );
      },
    );

    testWidgets(
      'when you ask Why not first? and the server has yet to take it, '
      'then the field is empty while your question is on its way.',
      (tester) async {
        final taken = Completer<void>();
        backend.questionsAfter = taken.future;
        await showRound2(tester, backend);
        await openState(tester);
        await tapAndLetEnd(
          tester,
          inState(find.text('S25 · Projects and notes')),
        );

        await tester.enterText(
          inState(find.byType(EditableText)),
          'Why not first?',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(
          tester
              .widget<EditableText>(inState(find.byType(EditableText)))
              .controller
              .text,
          isEmpty,
        );
      },
    );

    testWidgets(
      'when you ask Why not first? and the connection drops on its way, '
      "then your words stay in the field, with Not sent: the server didn't take it under them.",
      (tester) async {
        backend.questionFailures[QuietPage.round2.id] = const SocketException(
          'Connection reset',
        );
        await showRound2(tester, backend);
        await openState(tester);
        await tapAndLetEnd(
          tester,
          inState(find.text('S25 · Projects and notes')),
        );

        await tester.enterText(
          inState(find.byType(EditableText)),
          'Why not first?',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await deliver(tester);
        final reported = tester.takeException();
        await letMotionEnd(tester);

        expect(reported, isA<SocketException>());
        expect(
          tester
              .widget<EditableText>(inState(find.byType(EditableText)))
              .controller
              .text,
          'Why not first?',
        );
        expect(
          inState(find.text("Not sent: the server didn't take it")),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when you ask Why not first? and the connection drops on its way, '
      'then the failure is reported.',
      (tester) async {
        backend.questionFailures[QuietPage.round2.id] = const SocketException(
          'Connection reset',
        );
        await showRound2(tester, backend);
        await openState(tester);
        await tapAndLetEnd(
          tester,
          inState(find.text('S25 · Projects and notes')),
        );

        await tester.enterText(
          inState(find.byType(EditableText)),
          'Why not first?',
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await deliver(tester);
        final reported = tester.takeException();

        expect(reported, isA<SocketException>());
      },
    );

    testWidgets('when you ask with a server that refuses it, '
        'then your words stay in the field, with why under them.', (
      tester,
    ) async {
      backend.questionRefusals[QuietPage.round2.id] = 'the agent is gone';
      await showRound2(tester, backend);
      await openState(tester);
      await tapAndLetEnd(
        tester,
        inState(find.text('S25 · Projects and notes')),
      );

      await tester.enterText(
        inState(find.byType(EditableText)),
        'Why not first?',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await deliver(tester);

      expect(
        tester
            .widget<EditableText>(inState(find.byType(EditableText)))
            .controller
            .text,
        'Why not first?',
      );
      expect(inState(find.text('Not sent: the agent is gone')), findsOneWidget);
    });

    testWidgets('when you ask with a server that refuses it, '
        'then midway why is opening in under your words.', (tester) async {
      backend.questionRefusals[QuietPage.round2.id] = 'the agent is gone';
      await showRound2(tester, backend);
      await openState(tester);
      await tapAndLetEnd(
        tester,
        inState(find.text('S25 · Projects and notes')),
      );

      await tester.enterText(
        inState(find.byType(EditableText)),
        'Why not first?',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        openedOf(tester, inState(find.text('Not sent: the agent is gone'))),
        inExclusiveRange(0, 1),
      );
    });
  });

  testWidgets('Given reduced motion and Round 2 at rest, '
      'when you click its strip, '
      'then its state is open on the next frame.', (tester) async {
    setReducedMotion(tester);
    final backend = QuietPage.backend(chats: QuietPage.chatsAtRest);
    await showRound2(tester, backend);

    await tester.tap(stateStrip);
    await tester.pump();
    await tester.pump();
    final height = stateHeight(tester);
    await letMotionEnd(tester);

    expect(height, stateHeight(tester));
  });
}
