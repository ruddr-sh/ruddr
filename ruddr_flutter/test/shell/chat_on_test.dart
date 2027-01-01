import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/chat_on.dart';
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/work.dart' show WorkWaits;
import 'package:ruddr_flutter/src/shell/chat_menu.dart' show ChatMenuButton;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/project_work.dart' show CodeShows;
import 'package:ruddr_flutter/src/shell/review_pane.dart' show ReviewPane;
import 'package:ruddr_flutter/src/shell/work_mark.dart' show WorkMark;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart' show Tabs;
import 'package:ruddr_flutter/src/widgets/glide_column.dart' show GlideColumn;
import 'package:ruddr_flutter/src/widgets/hover_rest.dart';
import 'package:ruddr_flutter/src/widgets/whole_pixels.dart' show PixelLine;

import '../support/app.dart';
import '../support/chat_on.dart';
import '../support/issue_beside.dart' show barNames;
import '../support/key_stops.dart' show tabTo;
import '../support/keys.dart';
import '../support/motion.dart' show motionLimit;
import '../support/pages.dart';
import '../support/reviews.dart' show theReview;
import '../support/semantics.dart';
import 'chat_doors_test.dart' show doorRead;
import 'code_door_test.dart' show showDoorsFiles;
import 'project_code_test.dart' show codeWork;

// A chat's Code door says how its chat's pull request goes, and shows what the
// chat is on (A801; review.md, *The door says how its chat's pull request goes*;
// beside-chat/p1 D; design page 161, *D · On the Code door*).

/// What the Code door of the chat in front says to a screen reader.
String _doorSays(WidgetTester tester) => doorRead(tester, PanelKind.code).label;

/// The pull request #494, newer than those the page draws, waiting on tvaldez with
/// every check passed.
final _newer = ChartDepths.pull(
  494,
  'fix: Read a chart whose depths are in feet',
  pull: ReviewPull(
    state: PullState.open,
    checks: ChartDepths.checks(passed: 48),
    move: 'Waiting on tvaldez',
  ),
);

/// #490 out of draft, 3 of its checks failed, its changes yours to make.
final _yours = ChartDepths.pull(
  490,
  'feat: Depths for charts from before March',
  pull: ReviewPull(
    state: PullState.open,
    checks: ChartDepths.checks(passed: 45, failed: 3),
    move: 'Changes requested',
    yourMove: true,
  ),
  yours: true,
  leads: true,
  issues: [ChartDepths.noDepth],
);

/// #470, merged this morning.
final _merged = ChartDepths.pull(
  470,
  'fix: A chart keeps its depth at its edge',
  pull: const ReviewPull(state: PullState.merged),
  endedAt: DateTime(2026, 11, 6, 8),
);

/// harbor's #498, which Ferry fares' agent opened.
final _fare = ChartDepths.issue(
  498,
  'A fare is charged twice at the pier',
  openedHere: true,
);

/// How many rows of the Code beside the chat say [words], and how many switches
/// between its Work and its Files stand.
int _inCode(String words) => find
    .descendant(
      of: codeWork,
      matching: find.textContaining(words, findRichText: true),
    )
    .evaluate()
    .length;
int get _switches => find.byType(Tabs<CodeShows>).evaluate().length;

void main() {
  readsSemantics();

  group('Given Chart depths on nothing, with no work in Code,', () {
    late FakeBackend backend;

    setUp(() => backend = ChartDepths.backend(on: ChatOn.nothing));

    testWidgets('when it shows, '
        'then it has no Code door.', (tester) async {
      await startOnChat(tester, backend);

      expect(theCodeDoor, findsNothing);
    });

    testWidgets(
      'when its agent opens an issue, '
      'then its Code door stands, with no ring and nothing to count, and says that issue.',
      (tester) async {
        await startOnChat(tester, backend);

        backend.tellOn(ChartDepths.chat.id, ChatOn(issues: [ChartDepths.feet]));
        await letPageSettle(tester);

        expect(_doorSays(tester), 'Code. Issue #497: with Old charts');
        expect(ringOn(tester, theCodeDoor), isNull);
      },
    );

    testWidgets('when a pull request of its merges, beside an open issue, '
        'then its Code door says the issue, the first in its list.', (
      tester,
    ) async {
      await startOnChat(tester, backend);

      backend.tellOn(
        ChartDepths.chat.id,
        ChatOn(pulls: [_merged], issues: [ChartDepths.feet]),
      );
      await letPageSettle(tester);

      expect(_doorSays(tester), 'Code. Issue #497: with Old charts');
    });

    testWidgets('when a pull request of its merges, the only thing it is on, '
        'then its Code door says it merged.', (tester) async {
      await startOnChat(tester, backend);

      backend.tellOn(ChartDepths.chat.id, ChatOn(pulls: [_merged]));
      await letPageSettle(tester);

      expect(_doorSays(tester), 'Code. #470: Merged');
    });
  });

  group(
    'Given Chart depths on a draft with 31 of its 48 checks done and on an approved one,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ChartDepths.backend());

      testWidgets("when it shows, "
          "then its Code door wears the draft's ring, and says how it goes.", (
        tester,
      ) async {
        await startOnChat(tester, backend);

        expect(ringOn(tester, theCodeDoor), (passed: 31, failed: 0, toGo: 17));
        expect(_doorSays(tester), 'Code. #490: Draft · 31 of 48 checks done');
      });

      testWidgets('when two more of its checks fail, '
          'then the ring has them.', (tester) async {
        await startOnChat(tester, backend);

        backend.tellOn(
          ChartDepths.chat.id,
          ChatOn(
            pulls: [
              ChartDepths.older(
                checks: ChartDepths.checks(passed: 31, failed: 2, toGo: 15),
              ),
            ],
          ),
        );
        await letPageSettle(tester);

        expect(ringOn(tester, theCodeDoor), (passed: 31, failed: 2, toGo: 15));
      });

      testWidgets('when both merge, '
          'then the door has no ring, in the place it had.', (tester) async {
        await startOnChat(tester, backend);
        final stood = (
          tester.getRect(theCodeDoor),
          tester.getRect(find.byType(ChatMenuButton).hitTestable()),
        );

        backend.tellOn(ChartDepths.chat.id, ChatOn(pulls: [_merged]));
        await letPageSettle(tester);

        expect(ringOn(tester, theCodeDoor), isNull);
        expect((
          tester.getRect(theCodeDoor),
          tester.getRect(find.byType(ChatMenuButton).hitTestable()),
        ), stood);
      });

      testWidgets('when another chat opens in its place, '
          'then nothing of what it is on is asked for.', (tester) async {
        await startOnChat(tester, backend);
        final before = backend.watchingOn[ChartDepths.chat.id];

        await showChat(tester, ChartDepths.legend.id);
        await letPageSettle(tester);

        expect(before, 1);
        expect(backend.watchingOn[ChartDepths.chat.id], 0);
      });

      testWidgets(
        'when another chat opens in its place, its draft is done meanwhile, and it comes back, '
        'then its door wears the ring as it is now.',
        (tester) async {
          await startOnChat(tester, backend);
          await showChat(tester, ChartDepths.legend.id);
          await letPageSettle(tester);
          backend.tellOn(
            ChartDepths.chat.id,
            ChatOn(
              pulls: [
                ChartDepths.older(checks: ChartDepths.checks(passed: 48)),
              ],
            ),
          );

          await showChat(tester, ChartDepths.chat.id);
          await letPageSettle(tester);

          expect(ringOn(tester, theCodeDoor), (passed: 48, failed: 0, toGo: 0));
        },
      );
    },
  );

  group(
    'Given #490 waiting on you beside a newer one, and the work it is of waiting on you in Code,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ChartDepths.backend(
          on: ChatOn(pulls: [_newer, _yours, _merged]),
          work: [ChartDepths.workRow(waits: true)],
        ),
      );

      testWidgets("when the chat shows, "
          "then its door wears #490's ring, and counts what waits as before.", (
        tester,
      ) async {
        await startOnChat(tester, backend);

        expect(ringOn(tester, theCodeDoor), (passed: 45, failed: 3, toGo: 0));
        expect(
          _doorSays(tester),
          'Code, 1 waits on you. #490: Changes requested',
        );
      });

      testWidgets('when the pointer rests on the door, '
          'then #490 comes first, and the merged one last, its title alone.', (
        tester,
      ) async {
        await startOnChat(tester, backend);

        await restOnCode(tester);

        expect(frameReads(tester), [
          'feat: Depths for charts from before March / #490 / Changes requested / '
              'Charts from before March show no depth  #488',
          'fix: Read a chart whose depths are in feet / #494 / Waiting on tvaldez',
          'fix: A chart keeps its depth at its edge',
        ]);
      });
    },
  );

  group('Given Chart depths on two pull requests and an open issue,', () {
    late FakeBackend backend;

    setUp(() => backend = ChartDepths.backend());

    testWidgets(
      'when the pointer rests on its Code door, '
      'then it lists them, the issue the draft closes under it, and who is on the other.',
      (tester) async {
        await startOnChat(tester, backend);

        await restOnCode(tester);

        expect(frameReads(tester), [
          'feat: Depths for charts from before March / #490 / '
              'Draft · 31 of 48 checks done / '
              'Charts from before March show no depth  #488',
          'feat: Depths beside each chart / #476 / Approved · tvaldez',
          'Open issues',
          'Depths in feet are rounded twice / #497 / with Old charts',
        ]);
      },
    );

    testWidgets(
      'when the pointer rests on its Code door, '
      'then a line across the list parts one pull request from the other, and them from the open issues.',
      (tester) async {
        await startOnChat(tester, backend);

        await restOnCode(tester);

        final lines = [
          // Among its rows: its scroll has one of its own at its head.
          for (final line
              in find
                  .descendant(
                    of: inFrame(find.byType(GlideColumn)).first,
                    matching: find.byType(PixelLine),
                  )
                  .evaluate())
            tester.getRect(
              find.descendant(
                of: find.byWidget(line.widget),
                matching: find.byWidgetPredicate(
                  (widget) => widget is DecoratedBox || widget is ColoredBox,
                ),
              ),
            ),
        ];
        final title = tester.getRect(
          inFrame(
            find.textContaining('Depths beside each', findRichText: true),
          ),
        );
        expect(lines, hasLength(2));
        expect(lines.first.bottom, lessThan(title.top));
        expect(lines.last.top, greaterThan(title.bottom));
        for (final line in lines) {
          expect(line.right, greaterThanOrEqualTo(title.right));
          expect(line.left, lessThan(title.left));
        }
      },
    );

    testWidgets('when the pointer passes over the door, '
        'then nothing opens under it.', (tester) async {
      await startOnChat(tester, backend);
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(theCodeDoor));
      await tester.pump(Motion.hoverDelay ~/ 2);
      await mouse.moveTo(Offset.zero);
      await tester.pump(Motion.hoverDelay);
      await letPageSettle(tester);

      expect(onFrame, findsNothing);
    });

    testWidgets('when the pointer rests on the door and goes into its list, '
        'then the list stays.', (tester) async {
      await startOnChat(tester, backend);
      final mouse = await mouseIn(tester);

      await restOnCode(tester, mouse: mouse);
      await mouse.moveTo(tester.getCenter(onFrame));
      await tester.pump(HoverRest.leaveAfter);
      await letPageSettle(tester);

      expect(onFrame, findsOneWidget);
    });

    testWidgets('when the pointer rests on the door and leaves, '
        'then the list goes.', (tester) async {
      await startOnChat(tester, backend);
      final mouse = await mouseIn(tester);

      await restOnCode(tester, mouse: mouse);
      await mouse.moveTo(Offset.zero);
      await tester.pump(HoverRest.leaveAfter);
      await letPageSettle(tester);

      expect(onFrame, findsNothing);
    });

    testWidgets('when the pointer rests on the door and clicks it, '
        'then Code opens beside the chat, and the list goes.', (tester) async {
      await startOnChat(tester, backend);
      final mouse = await mouseIn(tester);
      await restOnCode(tester, mouse: mouse);

      await mouse.down(tester.getCenter(theCodeDoor));
      await mouse.up();
      await letPageSettle(tester);

      expect(codeWork, findsOneWidget);
      expect(onFrame, findsNothing);
    });

    testWidgets('when the pointer rests on the door and Ctrl+4 is pressed, '
        'then Code opens beside the chat, and the list goes.', (tester) async {
      await startOnChat(tester, backend);
      await restOnCode(tester);

      await pressKey(tester, LogicalKeyboardKey.digit4, ctrl: true);
      await letPageSettle(tester);

      expect(codeWork, findsOneWidget);
      expect(onFrame, findsNothing);
    });

    testWidgets('when Code stands open and the pointer rests on its door, '
        'then nothing opens under it.', (tester) async {
      await startOnChat(tester, backend);
      await goThrough(tester, PanelKind.code);

      await restOnCode(tester);

      expect(onFrame, findsNothing);
    });

    testWidgets(
      "when Code stands open at the chat's Files and the pointer rests on its door, "
      'then the list opens under it.',
      (tester) async {
        await startOnChat(tester, backend);
        await goThrough(tester, PanelKind.code);
        await showDoorsFiles(tester);

        await restOnCode(tester);

        expect(onFrame, findsOneWidget);
      },
    );

    testWidgets(
      "when the list opens beside the chat's Files and Ctrl+4 closes Code, "
      'then the list goes too.',
      (tester) async {
        await startOnChat(tester, backend);
        await goThrough(tester, PanelKind.code);
        await showDoorsFiles(tester);
        await restOnCode(tester);

        await pressKey(tester, LogicalKeyboardKey.digit4, ctrl: true);
        await letPageSettle(tester);

        expect(onFrame, findsNothing);
      },
    );

    testWidgets(
      'when a review of its stands open and the pointer rests on its door, '
      'then the list opens under it, beside the review.',
      (tester) async {
        await startOnChat(tester, backend);
        final mouse = await mouseIn(tester);
        await restOnCode(tester, mouse: mouse);
        await clickInFrame(tester, frameRow('Depths beside each'));
        await mouse.moveTo(Offset.zero);
        await tester.pump(HoverRest.leaveAfter);

        await restOnCode(tester, mouse: mouse);

        expect(theReview, findsOneWidget);
        expect(onFrame, findsOneWidget);
      },
    );

    testWidgets('when Tab comes on the door and stays, '
        'then the list shows as under the pointer.', (tester) async {
      await startOnChat(tester, backend);

      await tabTo(tester, theCodeDoor);
      await tester.pump(Motion.hoverDelay);
      await letPageSettle(tester);

      expect(onFrame, findsOneWidget);
    });

    testWidgets('when Tab comes on the door, stays, and Enter is pressed, '
        'then Code opens beside the chat, and the list goes.', (tester) async {
      await startOnChat(tester, backend);
      await tabTo(tester, theCodeDoor);
      await tester.pump(Motion.hoverDelay);
      await letPageSettle(tester);

      await pressKey(tester, LogicalKeyboardKey.enter);
      await letPageSettle(tester);

      expect(codeWork, findsOneWidget);
      expect(onFrame, findsNothing);
    });

    testWidgets('when Tab comes on the door and Enter is pressed at once, '
        'then no list shows once its wait is over.', (tester) async {
      await startOnChat(tester, backend);
      await tabTo(tester, theCodeDoor);

      await pressKey(tester, LogicalKeyboardKey.enter);
      await tester.pump(Motion.hoverDelay);
      await letPageSettle(tester);

      expect(onFrame, findsNothing);
    });

    testWidgets(
      'when Tab comes on the door and the pointer crosses it before the wait is over, '
      'then the list shows once it is.',
      (tester) async {
        await startOnChat(tester, backend);
        final mouse = await mouseIn(tester);
        await tabTo(tester, theCodeDoor);

        await mouse.moveTo(tester.getCenter(theCodeDoor));
        await tester.pump();
        await mouse.moveTo(Offset.zero);
        await tester.pump(Motion.hoverDelay);
        await letPageSettle(tester);

        expect(onFrame, findsOneWidget);
      },
    );

    testWidgets(
      'when Tab comes on the door, the list shows, and the pointer crosses the door, '
      'then the list stays.',
      (tester) async {
        await startOnChat(tester, backend);
        final mouse = await mouseIn(tester);
        await tabTo(tester, theCodeDoor);
        await tester.pump(Motion.hoverDelay);
        await letPageSettle(tester);

        await mouse.moveTo(tester.getCenter(theCodeDoor));
        await tester.pump();
        await mouse.moveTo(Offset.zero);
        await tester.pump(HoverRest.leaveAfter);
        await letPageSettle(tester);

        expect(onFrame, findsOneWidget);
      },
    );

    testWidgets(
      'when the pointer rests on the door, and Tab comes on it and goes on, '
      'then the list stays while the pointer does.',
      (tester) async {
        await startOnChat(tester, backend);
        await restOnCode(tester);
        await tabTo(tester, theCodeDoor);

        await pressKey(tester, LogicalKeyboardKey.tab);
        await tester.pump(HoverRest.leaveAfter);
        await letPageSettle(tester);

        expect(onFrame, findsOneWidget);
      },
    );

    testWidgets(
      'when the pointer is in the list, and Tab comes on the door and goes on, '
      'then the list stays while the pointer does.',
      (tester) async {
        await startOnChat(tester, backend);
        final mouse = await mouseIn(tester);
        await restOnCode(tester, mouse: mouse);
        await mouse.moveTo(tester.getCenter(onFrame));
        await tester.pump();
        await tabTo(tester, theCodeDoor);

        await pressKey(tester, LogicalKeyboardKey.tab);
        await tester.pump(HoverRest.leaveAfter);
        await letPageSettle(tester);

        expect(onFrame, findsOneWidget);
      },
    );

    testWidgets('when Tab comes on the door, the list shows, and Tab goes on, '
        'then the list goes.', (tester) async {
      await startOnChat(tester, backend);
      await tabTo(tester, theCodeDoor);
      await tester.pump(Motion.hoverDelay);
      await letPageSettle(tester);

      await pressKey(tester, LogicalKeyboardKey.tab);
      await tester.pump(HoverRest.leaveAfter);
      await letPageSettle(tester);

      expect(onFrame, findsNothing);
    });

    testWidgets(
      'when Tab comes on the door, Escape puts the list away, and the pointer crosses the door, '
      'then no list shows.',
      (tester) async {
        await startOnChat(tester, backend);
        final mouse = await mouseIn(tester);
        await tabTo(tester, theCodeDoor);
        await tester.pump(Motion.hoverDelay);
        await letPageSettle(tester);
        await pressKey(tester, LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        await mouse.moveTo(tester.getCenter(theCodeDoor));
        await tester.pump();
        await mouse.moveTo(Offset.zero);
        await tester.pump(Motion.hoverDelay);
        await letPageSettle(tester);

        expect(onFrame, findsNothing);
      },
    );

    testWidgets('when the pointer rests on the door and another chat opens, '
        'then the list goes with its chat.', (tester) async {
      await startOnChat(tester, backend);
      await restOnCode(tester);

      await showChat(tester, ChartDepths.legend.id);
      await letPageSettle(tester);

      expect(onFrame, findsNothing);
    });

    testWidgets('when the pointer rests on the door and its draft merges, '
        'then its row goes to the foot of the list, its title alone.', (
      tester,
    ) async {
      await startOnChat(tester, backend);
      await restOnCode(tester);

      backend.tellOn(
        ChartDepths.chat.id,
        ChatOn(
          pulls: [
            ChartDepths.pull(
              490,
              'feat: Depths for charts from before March',
              pull: const ReviewPull(state: PullState.merged),
              endedAt: ChartDepths.drawnAt,
            ),
            ChartDepths.beside(leads: true),
          ],
          issues: [ChartDepths.feet],
        ),
      );
      await letPageSettle(tester);

      expect(
        frameReads(tester).last,
        'feat: Depths for charts from before March',
      );
    });

    testWidgets(
      'when the pointer rests on the door and the chat is on nothing any more, '
      'then the list goes.',
      (tester) async {
        await startOnChat(tester, backend);
        await restOnCode(tester);

        backend.tellOn(ChartDepths.chat.id, ChatOn.nothing);
        await letPageSettle(tester);

        expect(onFrame, findsNothing);
      },
    );

    testWidgets('when the approved one is clicked in the list, '
        'then its review opens beside the chat, and the list goes.', (
      tester,
    ) async {
      await startOnChat(tester, backend);
      await restOnCode(tester);

      await clickInFrame(tester, frameRow('Depths beside each'));

      expect(
        tester.widget<ReviewPane>(theReview).page,
        ChartDepths.beside().page,
      );
      expect(onFrame, findsNothing);
    });

    testWidgets('when the issue under the draft is clicked in the list, '
        'then that issue opens beside the chat.', (tester) async {
      await startOnChat(tester, backend);
      await restOnCode(tester);

      await clickInFrame(
        tester,
        inFrame(find.textContaining('show no depth', findRichText: true)),
      );

      expect(barNames(tester), contains('#488'));
    });

    testWidgets('when the open issue is clicked in the list, '
        'then that issue opens beside the chat.', (tester) async {
      await startOnChat(tester, backend);
      await restOnCode(tester);

      await clickInFrame(tester, frameRow('rounded twice'));

      expect(barNames(tester), contains('#497'));
    });

    testWidgets('when the pointer rests on its Code door, '
        'then a screen reader hears what each is, and how it goes, once.', (
      tester,
    ) async {
      await startOnChat(tester, backend);

      await restOnCode(tester);

      expect(_heard(tester, 'Depths for charts'), [
        'feat: Depths for charts from before March',
        '#490',
        'Draft · 31 of 48 checks done',
        'Pull request',
      ]);
      expect(_heard(tester, 'Depths beside each'), [
        'feat: Depths beside each chart',
        '#476',
        'Approved · tvaldez',
        'Pull request, Open, 48 checks passed',
      ]);
    });
  });

  testWidgets('Given a draft whose agent asks you to check its work, '
      'when the pointer rests on the Code door, '
      'then its row says that it waits on you, and what for.', (tester) async {
    final draft = ChartDepths.pull(
      490,
      'Depths for charts from before March',
      pull: ReviewPull(
        state: PullState.draft,
        checks: ChartDepths.checks(passed: 31, toGo: 17),
      ),
      yours: true,
      leads: true,
    );
    await startOnChat(
      tester,
      ChartDepths.backend(
        on: ChatOn(pulls: [draft]),
        waits: {490: WorkWaits.ask},
      ),
    );

    await restOnCode(tester);

    expect(frameReads(tester), [
      'Depths for charts from before March / #490 / Waiting on you / '
          'asks you to check its work',
    ]);
    expect(_heard(tester, 'Depths for charts'), [
      'Depths for charts from before March',
      '#490',
      'Waiting on you',
      'asks you to check its work',
      'Pull request, Draft, 31 of 48 checks done',
    ]);
  });

  testWidgets(
    'Given a pull request with changes requested whose agent answered your note, '
    'when the pointer rests on the Code door, '
    'then its row says both.',
    (tester) async {
      await startOnChat(
        tester,
        ChartDepths.backend(
          on: ChatOn(pulls: [_yours]),
          waits: {490: WorkWaits.answer},
        ),
      );

      await restOnCode(tester);

      expect(frameReads(tester), [
        'feat: Depths for charts from before March / #490 / Changes requested / '
            'answered your note / Charts from before March show no depth  #488',
      ]);
    },
  );

  testWidgets('Given a pull request the chat linked that no chat reviews, '
      'when it is clicked in the list, '
      'then its review opens beside the chat.', (tester) async {
    final linked = ChartDepths.pull(476, 'Depths beside each', none: true);
    await startOnChat(tester, ChartDepths.backend(on: ChatOn(pulls: [linked])));
    await restOnCode(tester);

    await clickInFrame(tester, frameRow('Depths beside each'));

    expect(theReview, findsOneWidget);
  });

  testWidgets('Given a pull request and an issue whose titles nobody has read, '
      'when the pointer rests on the Code door, '
      'then each is named by its address.', (tester) async {
    await startOnChat(
      tester,
      ChartDepths.backend(
        on: ChatOn(
          pulls: [ChartDepths.pull(476, null)],
          issues: [ChartDepths.issue(497, null, open: null)],
        ),
      ),
    );

    await restOnCode(tester);

    expect(frameReads(tester), ['harbor#476', 'Open issues', 'harbor#497']);
  });

  group(
    "Given a chat of harbor's on a draft of harbor_docs's that closes harbor's #488, and on an issue of harbor_docs's,",
    () {
      const docs = 'harbor-dev/harbor_docs';
      late FakeBackend backend;

      setUp(
        () => backend = ChartDepths.backend(
          on: ChatOn(
            pulls: [
              ChartDepths.pull(
                73,
                'docs: How a chart shows its depths',
                pull: const ReviewPull(state: PullState.draft),
                leads: true,
                repository: docs,
                issues: [ChartDepths.noDepth],
              ),
            ],
            issues: [
              ChartDepths.issue(
                71,
                'Say which charts have depths',
                openedHere: true,
                repository: docs,
              ),
            ],
          ),
        ),
      );

      testWidgets('when it shows, '
          'then its Code door names the draft by its repository.', (
        tester,
      ) async {
        await startOnChat(tester, backend);

        expect(_doorSays(tester), 'Code. harbor_docs#73: Draft');
      });

      testWidgets('when the pointer rests on its Code door, '
          'then its list names each of another repository by it.', (
        tester,
      ) async {
        await startOnChat(tester, backend);

        await restOnCode(tester);

        expect(frameReads(tester), [
          'docs: How a chart shows its depths / harbor_docs#73 / Draft / '
              'Charts from before March show no depth  harbor#488',
          'Open issues',
          'Say which charts have depths / harbor_docs#71 / opened here',
        ]);
      });
    },
  );

  group('Given a chat on eight issues it opened,', () {
    late FakeBackend backend;

    setUp(
      () => backend = ChartDepths.backend(
        on: ChatOn(
          issues: [
            for (var at = 0; at < 8; at++)
              ChartDepths.issue(
                500 + at,
                'Berth $at drifts after a tide',
                openedHere: true,
              ),
          ],
        ),
      ),
    );

    testWidgets('when the pointer rests on its Code door, '
        'then it lists five, and says there are three more.', (tester) async {
      await startOnChat(tester, backend);

      await restOnCode(tester);

      expect(frameReads(tester), [
        'Open issues',
        'Berth 0 drifts after a tide / #500 / opened here',
        'Berth 1 drifts after a tide / #501 / opened here',
        'Berth 2 drifts after a tide / #502 / opened here',
        'Berth 3 drifts after a tide / #503 / opened here',
        'Berth 4 drifts after a tide / #504 / opened here',
        '3 more',
      ]);
    });

    testWidgets('when the three more are clicked in the list, '
        'then Code opens beside the chat.', (tester) async {
      await startOnChat(tester, backend);
      await restOnCode(tester);

      await clickInFrame(tester, frameRow('3 more'));

      expect(codeWork, findsOneWidget);
    });

    testWidgets(
      "when Code stands open at the chat's Files and the three more are clicked in the list, "
      'then Code stays open, at its Work.',
      (tester) async {
        await startOnChat(tester, backend);
        await goThrough(tester, PanelKind.code);
        await showDoorsFiles(tester);
        await restOnCode(tester);

        await clickInFrame(tester, frameRow('3 more'));

        expect(codeWork, findsOneWidget);
      },
    );

    testWidgets(
      'when Code was left at its Files and closed, and the three more are clicked in the list, '
      'then Code opens at its Work.',
      (tester) async {
        await startOnChat(tester, backend);
        await goThrough(tester, PanelKind.code);
        await showDoorsFiles(tester);
        await pressKey(tester, LogicalKeyboardKey.digit4, ctrl: true);
        await letPageSettle(tester);
        await restOnCode(tester);

        await clickInFrame(tester, frameRow('3 more'));

        expect(codeWork, findsOneWidget);
      },
    );
  });

  group('Given a chat in no project,', () {
    late FakeBackend backend;

    setUp(() => backend = ChartDepths.backend(on: ChatOn.nothing));

    testWidgets('when it shows, on nothing, '
        'then it has no Code door.', (tester) async {
      await startOnChat(tester, backend, chat: ChartDepths.fares);

      expect(theCodeDoor, findsNothing);
    });

    testWidgets("when its agent opens an issue of harbor's, "
        'then its Code door stands, and says the issue by its repository.', (
      tester,
    ) async {
      await startOnChat(tester, backend, chat: ChartDepths.fares);

      backend.tellOn(ChartDepths.fares.id, ChatOn(issues: [_fare]));
      await letPageSettle(tester);

      expect(_doorSays(tester), 'Code. Issue harbor#498: opened here');
    });
  });

  group(
    "Given a chat in no project, on harbor's #498, which its agent opened,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ChartDepths.backend(
          on: ChatOn.nothing,
          others: {
            ChartDepths.fares.id: ChatOn(issues: [_fare]),
          },
        ),
      );

      testWidgets('when the pointer rests on its Code door, '
          'then its list has the issue.', (tester) async {
        await startOnChat(tester, backend, chat: ChartDepths.fares);

        await restOnCode(tester);

        expect(frameReads(tester), [
          'Open issues',
          'A fare is charged twice at the pier / harbor#498 / opened here',
        ]);
      });

      testWidgets('when its Code door is clicked, '
          'then Code lists the issue beside it, with no switch to files.', (
        tester,
      ) async {
        await startOnChat(tester, backend, chat: ChartDepths.fares);

        await goThrough(tester, PanelKind.code);

        expect(
          (lists: _inCode(_fare.title!), switches: _switches),
          (lists: 1, switches: 0),
        );
      });

      testWidgets('when its Code door is clicked, then the issue in Code, '
          'then the issue opens beside the chat.', (tester) async {
        await startOnChat(tester, backend, chat: ChartDepths.fares);
        await goThrough(tester, PanelKind.code);

        await tester.tap(
          find.descendant(
            of: codeWork,
            matching: find.textContaining(_fare.title!, findRichText: true),
          ),
        );
        await letPageSettle(tester);

        expect(barNames(tester), contains('#498'));
      });
    },
  );

  testWidgets(
    "Given a team's chat on its member's pull request, "
    'when the pointer rests on its Code door, '
    "then the pull request wears the member's face, and its line starts with the member's name.",
    (tester) async {
      final backend = ChartDepths.backend(
        on: ChatOn.nothing,
        others: {
          ChartDepths.map.id: ChatOn(
            pulls: [
              ChartDepths.pull(
                493,
                "fix: Two boats can't share a berth",
                pull: ReviewPull(
                  state: PullState.open,
                  checks: ChartDepths.checks(passed: 48),
                  move: 'Waiting on tvaldez',
                ),
                leads: true,
                member: ChartDepths.berths.id,
              ),
            ],
          ),
        },
      );
      await startOnChat(tester, backend, chat: ChartDepths.map);

      await restOnCode(tester);

      expect(_facesInFrame(tester), [ChartDepths.berths.id]);
      expect(frameReads(tester), [
        "fix: Two boats can't share a berth / #493 / berths / Waiting on tvaldez",
      ]);
    },
  );

  testWidgets(
    'Given a chat made compact by the issue beside it, in a full-HD window, '
    'when the pointer rests on its Code door, '
    'then the list stands whole inside the window.',
    (tester) async {
      const window = Size(1745, 860);
      await startOnChat(tester, ChartDepths.backend(), window: window);
      final mouse = await mouseIn(tester);
      await _openIssueFromFrame(tester, mouse);

      await restOnCode(tester, mouse: mouse);

      final frame = tester.getRect(onFrame);
      expect((Offset.zero & window).contains(frame.topLeft), isTrue);
      expect((Offset.zero & window).contains(frame.bottomRight), isTrue);
    },
  );

  testWidgets(
    'Given the list of what a chat is on under its door, under reduced motion, '
    'when the pointer leaves, '
    'then the list is gone in the next frame.',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await startOnChat(tester, ChartDepths.backend());
      final mouse = await mouseIn(tester);
      await restOnCode(tester, mouse: mouse);

      await mouse.moveTo(Offset.zero);
      await tester.pump(HoverRest.leaveAfter);
      await tester.pump();

      expect(onFrame, findsNothing);
    },
  );
}

/// Whose face each mark of the list wears, from the top.
List<ChatId?> _facesInFrame(WidgetTester tester) => [
  for (final mark in tester.widgetList<WorkMark>(
    inFrame(find.byType(WorkMark)),
  ))
    mark.face,
];

/// What a screen reader hears of the list's row whose title says [words], line by
/// line.
List<String> _heard(WidgetTester tester, String words) => tester
    .getSemantics(inFrame(find.textContaining(words, findRichText: true)).first)
    .label
    .split('\n');

/// Opens the open issue beside the chat with [mouse], from the list under its door,
/// and takes the pointer away.
Future<void> _openIssueFromFrame(WidgetTester tester, TestGesture mouse) async {
  await restOnCode(tester, mouse: mouse);
  await clickInFrame(tester, frameRow('rounded twice'));
  await mouse.moveTo(Offset.zero);
  await tester.pump(motionLimit);
}
