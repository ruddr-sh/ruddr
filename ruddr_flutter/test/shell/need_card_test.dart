import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/hover_rest.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/system.dart';

// The card of what waits on you in a chat, beside its row as the mouse
// rests on it (needs-you/p2 E, the page's `#list-ah`; round 2 of design page
// 2, rlist 2 and 8): Needs you's entries, the newest first, each with its
// age, a page's questions under its line, with Open page, then Not
// blocking's. It grows from the row and goes once the mouse leaves both
// (motion.md, sheets, menus and popovers).

/// The chat's row whose first line reads [line].
Finder needOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(ChatRow));

/// What [finder] finds in the card beside a row.
Finder inCard(Finder finder) =>
    find.descendant(of: find.byType(NeedCard), matching: finder);

/// Where the card's content ends on the right: its heading's right edge.
double innerEdgeOf(WidgetTester tester) => tester
    .getRect(
      find
          .ancestor(
            of: inCard(find.textContaining('need')),
            matching: find.byType(Row),
          )
          .first,
    )
    .right;

/// The window the test draws in, in its own pixels.
Rect windowOf(WidgetTester tester) =>
    Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;

/// Brings the mouse onto the row that reads [line] and keeps it there as
/// long as a row takes to show its card, which then starts growing.
Future<TestGesture> restOn(WidgetTester tester, String line) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(needOf(line)));
  await tester.pump(Motion.hoverDelay);
  return mouse;
}

/// Design pages' row.
const designPagesRow = 'Design pages · kestrel';

void main() {
  testWidgets(
    "Given Design pages' review of the topic P9 and P10 are asked in, both waiting on you, on the desktop, "
    'when the mouse rests on its row, '
    "then the review's line over them says Open review, under a review's sign (L719).",
    (tester) async {
      final backend = PagesPage.backend(
        row: AgentPage(
          id: PagesPage.id,
          project: PagesPage.page.project,
          topic: PagesPage.page.topic,
          chat: PagesPage.chat.id,
          file: '',
          latestVersion: 0,
          kind: PageKind.review,
          openedAt: PagesPage.page.openedAt,
        ),
        questions: [PagesPage.p10, PagesPage.p9],
      );
      await startWithPage(tester, backend, FakePageWeb());

      await restOn(tester, designPagesRow);
      await settle(tester);

      expect(
        [
          inCard(find.text('Open review')).evaluate().length,
          inCard(find.text('Open page')).evaluate().length,
          inCard(
            find.byWidgetPredicate(
              (widget) => widget is Glyph && widget.data == Glyphs.review,
            ),
          ).evaluate().length,
        ],
        [1, 0, 1],
      );
    },
  );

  group(
    "Given Design pages waiting on you with P8 and the decisions page's P9 and P10, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p10, PagesPage.p9],
        ),
      );

      testWidgets(
        'when the mouse rests on its row, '
        "then a card beside it says Design pages, and that 3 need you there, P8 and each of the page's questions.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await restOn(tester, designPagesRow);
          await settle(tester);

          expect(
            [
              inCard(find.text('Design pages')),
              inCard(find.text('3 need you')),
            ].map((found) => found.evaluate().length),
            [1, 1],
          );
        },
      );

      testWidgets('when the mouse rests on its row, '
          'then the card lists P8, the newest, and then the page.', (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());

        await restOn(tester, designPagesRow);
        await settle(tester);

        expect(
          tester.getTopLeft(inCard(find.text(DecisionsPage.p8Question))).dy,
          lessThan(tester.getTopLeft(inCard(find.text('Decisions page'))).dy),
        );
      });

      testWidgets('when the mouse rests on its row, '
          "then the page's entry offers Open page.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await restOn(tester, designPagesRow);
        await settle(tester);

        expect(inCard(find.text('Open page')), findsOneWidget);
      });

      testWidgets('when the mouse rests on its row, '
          "then the page's questions stand under its line, in page order.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());

        await restOn(tester, designPagesRow);
        await settle(tester);

        double topOf(String text) =>
            tester.getTopLeft(inCard(find.text(text))).dy;
        final (page, p9, p10) = (
          topOf('Decisions page'),
          topOf(PagesPage.p9Question),
          topOf(PagesPage.p10Question),
        );
        expect(page < p9 && p9 < p10, isTrue);
      });

      testWidgets('when the mouse rests on its row, '
          "then P8's age, now, ends its line, after its question.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());

        await restOn(tester, designPagesRow);
        await settle(tester);

        final age = tester.getRect(inCard(find.text('now')));
        expect(
          (
            after:
                age.left >=
                tester
                    .getRect(inCard(find.text(DecisionsPage.p8Question)))
                    .right,
            edge: age.right,
          ),
          (after: true, edge: innerEdgeOf(tester)),
        );
      });

      testWidgets(
        'when the mouse rests on its row, '
        "then the page's Open page ends its entry, at the card's inner edge.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await restOn(tester, designPagesRow);
          await settle(tester);

          expect(
            tester.getRect(inCard(find.text('Open page'))).right,
            innerEdgeOf(tester),
          );
        },
      );

      testWidgets(
        'when the mouse rests on its row, '
        "then the card stands past the rail's edge, level with the row's top.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await restOn(tester, designPagesRow);
          await settle(tester);

          final row = tester.getRect(needOf(designPagesRow));
          final card = tester.getRect(find.byType(NeedCard));
          expect((card.left > row.right, card.top), (true, row.top));
        },
      );

      testWidgets('when the mouse passes over its row without resting, '
          'then no card shows.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        addTearDown(mouse.removePointer);
        await mouse.addPointer(location: Offset.zero);

        await mouse.moveTo(tester.getCenter(needOf(designPagesRow)));
        await tester.pump(Motion.hoverDelay ~/ 2);
        await mouse.moveTo(Offset.zero);
        await tester.pump(Motion.hoverDelay);
        await settle(tester);

        expect(find.byType(NeedCard), findsNothing);
      });

      testWidgets(
        'when the mouse rests on its row and then leaves it, '
        "then midway after the card's wait the card is folding back to the row.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          final mouse = await restOn(tester, designPagesRow);
          await settle(tester);

          await mouse.moveTo(Offset.zero);
          await tester.pump(HoverRest.leaveAfter);
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            grownOf(tester, find.byType(NeedCard)),
            inExclusiveRange(0, 1),
          );
        },
      );

      testWidgets(
        'when the mouse rests on its row and then leaves it, '
        "then within motion.md's limit after the card's wait the card is gone.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          final mouse = await restOn(tester, designPagesRow);
          await settle(tester);

          await mouse.moveTo(Offset.zero);
          await tester.pump(HoverRest.leaveAfter);
          await tester.pump();
          await tester.pump(motionLimit);

          expect(find.byType(NeedCard), findsNothing);
        },
      );

      testWidgets(
        'when the mouse rests on its row with reduced motion and then leaves it, '
        "then the card is gone in the frame after the card's wait.",
        (tester) async {
          setReducedMotion(tester);
          await startWithPage(tester, backend, FakePageWeb());
          final mouse = await restOn(tester, designPagesRow);
          await tester.pump();

          await mouse.moveTo(Offset.zero);
          await tester.pump(HoverRest.leaveAfter);
          await tester.pump();

          expect(find.byType(NeedCard), findsNothing);
        },
      );

      testWidgets(
        'when the mouse rests on its row and then moves onto the card, '
        'then the card stays.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          final mouse = await restOn(tester, designPagesRow);
          await settle(tester);

          await mouse.moveTo(tester.getCenter(find.byType(NeedCard)));
          await tester.pump(HoverRest.leaveAfter * 2);
          await settle(tester);

          expect(find.byType(NeedCard), findsOneWidget);
        },
      );

      testWidgets(
        'when the mouse rests on its row and P8 is clicked in the card, '
        'then P8 opens in the side panel.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await restOn(tester, designPagesRow);
          await settle(tester);

          await tester.tap(inCard(find.text(DecisionsPage.p8Question)));
          await letPageSettle(tester);

          expect(
            find.byWidgetPredicate(
              (widget) =>
                  widget is DecisionPane && widget.id == DecisionsPage.p8.id,
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when the mouse rests on its row and the page's Open page is clicked in the card, "
        'then the page opens with P9, its first question, beside it.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await restOn(tester, designPagesRow);
          await settle(tester);

          await tester.tap(inCard(find.text('Open page')));
          await letPageSettle(tester);

          final panel = ProviderScope.containerOf(
            tester.element(find.byType(RuddrApp)),
          ).read(sidePanelProvider);
          expect(
            (panel.agentPage, panel.pageShows),
            (PagesPage.id, PageQuestionShows(PagesPage.p9.id)),
          );
        },
      );

      testWidgets('when the mouse rests on its row, '
          'then midway the card is growing from the row.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await restOn(tester, designPagesRow);
        await tester.pump();
        await tester.pump(midMotion);

        expect(grownOf(tester, find.byType(NeedCard)), inExclusiveRange(0, 1));
      });

      testWidgets('when the mouse rests on its row, '
          "then the card is whole within motion.md's limit.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await restOn(tester, designPagesRow);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(grownOf(tester, find.byType(NeedCard)), moreOrLessEquals(1));
      });

      testWidgets('when the mouse rests on its row with reduced motion, '
          'then the card is whole in the next frame.', (tester) async {
        setReducedMotion(tester);
        await startWithPage(tester, backend, FakePageWeb());

        await restOn(tester, designPagesRow);
        await tester.pump();

        expect(grownOf(tester, find.byType(NeedCard)), moreOrLessEquals(1));
      });
    },
  );

  testWidgets(
    "Given Observações's question and screen check going on without you, on the desktop, "
    'when the mouse rests on its row, '
    "then a card beside it lists them under Not blocking.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: DecisionsPage.backend());
      await readDecisions(tester);

      await restOn(tester, 'Observações · field_notebook');
      await settle(tester);

      expect(
        [
          inCard(find.text('2 not blocking')),
          inCard(find.text('NOT BLOCKING')),
          inCard(find.text('Observações: which way?')),
          inCard(find.text('Observações screen')),
        ].map((found) => found.evaluate().length),
        [1, 1, 1, 1],
      );
    },
  );

  testWidgets(
    "Given Observações's question and screen check going on without you, on the desktop, "
    'when the screen check is clicked in the card beside its row, '
    'then the screen check opens in the side panel.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: DecisionsPage.backend());
      await readDecisions(tester);
      await restOn(tester, 'Observações · field_notebook');
      await settle(tester);

      await tester.tap(inCard(find.text('Observações screen')));
      await settle(tester);

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is DecisionPane &&
              widget.id == DecisionsPage.screenCheck.id,
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given Design pages named Review authentication and invitation handling across desktop and phone, P8 waiting there, '
    'when the mouse rests on its row, '
    "then the card's heading keeps how many wait whole, within the card.",
    (tester) async {
      const name =
          'Review authentication and invitation handling across desktop and phone';
      final backend = DecisionsPage.backend(decisions: [DecisionsPage.p8])
        ..chats = [
          for (final chat in DecisionsPage.chats)
            chat.id == DecisionsPage.designPages.id
                ? chat.copyWith(name: name)
                : chat,
        ];
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);

      await restOn(tester, '$name · kestrel');
      await settle(tester);

      expect(
        tester.getRect(inCard(find.text('1 needs you'))).right,
        lessThanOrEqualTo(tester.getRect(find.byType(NeedCard)).right),
      );
    },
  );

  testWidgets(
    'Given P8 asking a question longer than the card, waiting on you in Design pages, '
    'when the mouse rests on its row, '
    "then P8's age shows whole after the cut question, at the card's inner edge.",
    (tester) async {
      const question =
          "Where does the live app's window go: docked in the side panel, "
          'scaled to fit, or popped out into its own window at 100%, '
          'beside the app on your primary screen?';
      final backend = DecisionsPage.backend(
        decisions: [DecisionsPage.p8],
        views: {
          DecisionsPage.p8.id: DecisionView(
            version: 1,
            blocks: const [DecisionBlock(id: 'q', text: question)],
          ),
        },
      );
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);

      await restOn(tester, designPagesRow);
      await settle(tester);

      final age = tester.getRect(inCard(find.text('now')));
      expect(
        (
          after: age.left > tester.getRect(inCard(find.text(question))).right,
          edge: age.right,
        ),
        (after: true, edge: innerEdgeOf(tester)),
      );
    },
  );

  group(
    'Given P8 and twelve more decisions, P101 to P112, waiting on you in Design pages, in a window 600 high,',
    () {
      late FakeBackend backend;

      setUp(() {
        final more = [
          for (var n = 1; n <= 12; n++)
            Decision(
              id: DecisionId(100 + n),
              project: DecisionsPage.p8.project,
              topic: 'shell',
              code: 'p${100 + n}',
              chat: DecisionsPage.designPages.id,
              state: DecisionState.waiting,
              kind: DecisionKind.one,
              latestVersion: 1,
              openedAt: DateTime(2026, 11, 6, 14, n),
            ),
        ];
        backend = DecisionsPage.backend(
          decisions: [...DecisionsPage.decisions, ...more],
          views: {
            for (final decision in more)
              decision.id: DecisionView(
                version: 1,
                blocks: [
                  DecisionBlock(id: 'q', text: 'Question ${decision.code}'),
                ],
              ),
          },
        );
      });

      Future<void> start(WidgetTester tester) async {
        setWindowSize(tester, const Size(1280, 600));
        await pumpApp(tester, backend: backend);
        await readDecisions(tester);
      }

      testWidgets('when the mouse rests on its row, '
          'then the card stands within the window.', (tester) async {
        await start(tester);

        await restOn(tester, designPagesRow);
        await settle(tester);

        expect(
          tester.getRect(find.byType(NeedCard)).bottom,
          lessThanOrEqualTo(windowOf(tester).bottom),
        );
      });

      testWidgets(
        'when the mouse rests on its row and the card scrolls to its foot, '
        'then P8, its last, shows within the window.',
        (tester) async {
          await start(tester);

          await restOn(tester, designPagesRow);
          await settle(tester);
          await tester.drag(
            inCard(find.text('Question p101')),
            const Offset(0, -600),
          );
          await settle(tester);

          expect(
            tester.getRect(inCard(find.text(DecisionsPage.p8Question))).bottom,
            lessThanOrEqualTo(windowOf(tester).bottom),
          );
        },
      );

      testWidgets(
        'when the mouse rests on its row, '
        "then midway the card's top is rising from its row's top to where it rests.",
        (tester) async {
          await start(tester);
          final row = tester.getRect(needOf(designPagesRow));

          await restOn(tester, designPagesRow);
          await tester.pump();
          await tester.pump(midMotion);
          final rising = tester.getRect(find.byType(NeedCard)).top;
          await settle(tester);

          expect(
            rising,
            inExclusiveRange(
              tester.getRect(find.byType(NeedCard)).top,
              row.top,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    'Given P8 waiting on you in Design pages, in a desktop window 650 wide, '
    'when the mouse rests on its row, '
    "then the card's right edge stays within the window.",
    (tester) async {
      final backend = DecisionsPage.backend(decisions: [DecisionsPage.p8]);
      setWindowSize(tester, const Size(650, 800));
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);

      await restOn(tester, designPagesRow);
      await settle(tester);

      expect(
        tester.getRect(find.byType(NeedCard)).right,
        lessThanOrEqualTo(windowOf(tester).right),
      );
    },
  );

  testWidgets(
    "Given P3 waiting on you in Brief, before P8 in Design pages, and Design pages' card open, the mouse just inside its top, "
    "when P3 is settled and Brief's row moves down, "
    "then the card stays level with Design pages' row.",
    (tester) async {
      final backend = DecisionsPage.backend(
        decisions: [DecisionsPage.p3, DecisionsPage.p8],
      );
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      final mouse = await restOn(tester, designPagesRow);
      await settle(tester);
      await mouse.moveTo(
        tester.getRect(find.byType(NeedCard)).topCenter + const Offset(0, 1),
      );
      await tester.pump();

      backend.decisions = [
        DecisionsPage.p3.copyWith(state: DecisionState.settled),
        DecisionsPage.p8,
      ];
      await readDecisions(tester);
      await settle(tester);

      expect(
        tester.getRect(find.byType(NeedCard)).top,
        tester.getRect(needOf(designPagesRow)).top,
      );
    },
  );
}
