import 'dart:async';
import 'dart:io' show SocketException;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/work_fixtures.dart';
import 'review_waits_test.dart' show startOnChats;
import 'warm_chat_test.dart' show previewOf, rowOf;

// A review's ask waits on you until you look at it (A199; shell.md, *What
// waits rides on its chat's row*): its pane tells the server you opened it
// once it shows to you, its review read, outside a chat's preview, and
// again as another ask comes while it shows, or once the server is reached
// again after a tell that failed. A preview of its chat, or its card
// reading it ahead, follows it without opening it, so the ask stays on the
// row. It tells the server each time it comes on show, its agent's ask
// waiting or none, as the server looks at its folders then (S736): your own
// edit since shows.

/// Brief's review of "projects", its agent asking you to check its work
/// since [since]; with none, nothing waits on you there.
AgentPage briefsReview({DateTime? since}) => CodeWork.briefRow.copyWith(
  title: 'projects',
  waitsOnYou: () => since == null ? null : WorkWaits.ask,
  waitsOnYouSince: () => since,
);

/// Tells [backend]'s pages again with Brief's review as [review] has it,
/// as the server tells its row's change, and lets the rows move.
Future<void> tellBriefsReview(
  WidgetTester tester,
  FakeBackend backend,
  AgentPage review,
) async {
  backend.agentPages = [
    for (final page in backend.agentPages) page.id == review.id ? review : page,
  ];
  await letRowsGlide(tester);
}

/// Brief's row in Chats, how many there are, and its counts, as
/// [countsOn] reads them.
({int rows, String counts}) briefsRow(WidgetTester tester) => (
  rows: chatRowOf('Brief').evaluate().length,
  counts: countsOn(tester, 'Brief'),
);

/// Rests [mouse] on Brief's row until the card of what waits on it shows,
/// and clicks the review's entry in it: Brief opens with its review in its
/// Code door, beside the chat.
Future<void> openBriefsReviewFromItsCard(
  WidgetTester tester,
  TestGesture mouse,
) async {
  await mouse.moveTo(tester.getCenter(chatRowOf('Brief')));
  await tester.pump(Motion.hoverDelay);
  await tester.pump(motionLimit);
  await tester.tap(inRowsCard(find.text('Asks you to check its work')));
  await letPageSettle(tester);
}

void main() {
  group(
    "Given the review of Design pages' work, its agent asking nothing of you, and its card on screen in the chat, which reads it ahead,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets('when it opens in the side panel, '
          'then the server is told you opened it, once.', (tester) async {
        await startWithReview(tester, backend);

        await openReviewDocked(tester);

        expect(backend.openedReviews, [ReviewPage.id]);
      });

      testWidgets(
        'when it opens in the side panel, the panel closes and it opens again, '
        'then the server is told you opened it each time.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewDocked(tester);
          await closeSidePanel(tester);
          await openReviewDocked(tester);

          expect(backend.openedReviews, [ReviewPage.id, ReviewPage.id]);
        },
      );

      testWidgets('when its chat shows and it stays closed, '
          'then the server is told of no open.', (tester) async {
        await startWithReview(tester, backend);

        await letPageSettle(tester);

        expect(
          [backend.watchedReviews, backend.openedReviews],
          [
            [ReviewPage.id],
            isEmpty,
          ],
        );
      });

      testWidgets(
        'and it open in the side panel, '
        'when its agent asks you to look at it, '
        'then the server is told you opened it once more, and the ask waits on you no longer.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewDocked(tester);

          backend.agentPages = [
            for (final page in backend.agentPages)
              page.id == ReviewPage.id
                  ? page.copyWith(
                      waitsOnYou: () => WorkWaits.ask,
                      waitsOnYouSince: () => DateTime(2026, 11, 6, 13, 50),
                    )
                  : page,
          ];
          await letPageSettle(tester);

          final review = backend.agentPages.singleWhere(
            (page) => page.id == ReviewPage.id,
          );
          expect(
            [...backend.openedReviews, review.waitsOnYou],
            [ReviewPage.id, ReviewPage.id, null],
          );
        },
      );
    },
  );

  group(
    'Given Brief, whose agent has asked you to check its work in its review of "projects" since 15:41, and nothing else waiting on Brief,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = CodeWork.backend(
          pages: [briefsReview(since: DateTime(2026, 11, 19, 15, 41))],
        );
      });

      testWidgets(
        "when the mouse rests on its row and the review's entry in the card is clicked, "
        "then once its review shows in Brief's Code door, Brief's row stands with no ring.",
        (tester) async {
          await startOnChats(tester, backend);
          final mouse = await mouseIn(tester);

          await openBriefsReviewFromItsCard(tester, mouse);
          await letRowsGlide(tester);

          expect(briefsRow(tester), (rows: 1, counts: ''));
        },
      );

      testWidgets(
        "and the server holding its review's snapshot, "
        "when the mouse rests on its row and the review's entry in the card is clicked, "
        "then while Brief's Code door reads its review, Brief's row still counts it in its ring, ring 1.",
        (tester) async {
          backend.reviewsHeld = Completer<void>().future;
          await startOnChats(tester, backend);
          final mouse = await mouseIn(tester);

          await openBriefsReviewFromItsCard(tester, mouse);
          await tester.pump(onItsWayAfter);
          await letRowsGlide(tester);

          expect(
            (
              reading: find
                  .textContaining('Reading the review')
                  .evaluate()
                  .length,
              row: briefsRow(tester),
            ),
            (reading: 1, row: (rows: 1, counts: 'ring 1')),
          );
        },
      );

      testWidgets(
        "and its review opened from its card, then Search opened from its row, and Brief's agent asking you again at 15:42, "
        "when Ctrl is held and the mouse rests on Brief's row until its preview shows, its review in its Code door, "
        "then Brief's row still counts the review in its ring, ring 1.",
        (tester) async {
          await startOnChats(tester, backend);
          final mouse = await mouseIn(tester);
          await openBriefsReviewFromItsCard(tester, mouse);
          await mouse.moveTo(tester.getCenter(rowOf(ChatState.search.id)));
          await mouse.down(tester.getCenter(rowOf(ChatState.search.id)));
          await mouse.up();
          await letPageSettle(tester);
          await tellBriefsReview(
            tester,
            backend,
            briefsReview(since: DateTime(2026, 11, 19, 15, 42)),
          );

          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await previewOf(tester, mouse, CodeWork.brief.id);
          await letRowsGlide(tester);

          expect(briefsRow(tester), (rows: 1, counts: 'ring 1'));
        },
      );

      testWidgets('and its review opened from its card, '
          "when Brief's agent asks you again at 15:42, while its review shows, "
          "then Brief's row stands with no ring.", (tester) async {
        await startOnChats(tester, backend);
        await openBriefsReviewFromItsCard(tester, await mouseIn(tester));

        await tellBriefsReview(
          tester,
          backend,
          briefsReview(since: DateTime(2026, 11, 19, 15, 42)),
        );
        await letRowsGlide(tester);

        expect(briefsRow(tester), (rows: 1, counts: ''));
      });

      testWidgets(
        'and its review opened from its card, the server slow to take your open, '
        "when Brief's agent asks you again at 15:42 before the server took it, and the server takes it, "
        "then Brief's row stands with no ring.",
        (tester) async {
          final slow = Completer<void>();
          backend.reviewOpenedHeld = slow.future;
          await startOnChats(tester, backend);
          await openBriefsReviewFromItsCard(tester, await mouseIn(tester));

          await tellBriefsReview(
            tester,
            backend,
            briefsReview(since: DateTime(2026, 11, 19, 15, 42)),
          );
          slow.complete();
          await letRowsGlide(tester);

          expect(briefsRow(tester), (rows: 1, counts: ''));
        },
      );

      testWidgets(
        'and its review opened from its card, its tell of your open failing as the server dropped, which it lost, '
        'when the server is reached again, '
        "then Brief's row stands with no ring.",
        (tester) async {
          backend.reviewOpenedFailure = const SocketException(
            'Connection reset by peer',
          );
          await startOnChats(tester, backend);
          await openBriefsReviewFromItsCard(tester, await mouseIn(tester));
          final reported = tester.takeException();
          backend.loseServer(after: const Duration(seconds: 3));
          await tester.pump();

          backend.reachServer();
          await letRowsGlide(tester);

          expect(
            (reported: reported is SocketException, row: briefsRow(tester)),
            (reported: true, row: (rows: 1, counts: '')),
          );
        },
      );
    },
  );
}
