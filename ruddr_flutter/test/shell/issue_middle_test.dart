import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueBox, IssueHeadline;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageMargin;
import 'package:ruddr_flutter/src/shell/read_selection.dart'
    show noteWordsLabel;

import '../support/captures.dart' show desktopDrawing;
import '../support/issue_threads.dart';
import '../support/motion.dart';
import '../support/pages.dart' show wideWindow;
import '../support/phone.dart' show setWindowSize;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart' show inIssue, issueView;
import '../support/selection.dart' show dragOver, inBar;

// An issue opened stands in the middle of its view (L612; design page 106's
// `.io-c`): its column and its box, as wide as each other, with as much room
// on each side. As its margin opens, they move only as far as it needs, so
// that the words you selected stay under your eyes, and go back as it
// closes.

/// How far apart two sides' rooms can stand and be alike: the column starts
/// on a whole pixel, and the view's own width needn't be even.
const alike = 2.0;

/// The room on each side of the issue's box in its view, up to its margin
/// where that stands beside it.
({double left, double right}) roomBeside(WidgetTester tester) {
  final view = tester.getRect(issueView);
  final box = boxRect(tester);
  final margin = find.byType(PageMargin);
  final end = margin.evaluate().isEmpty
      ? view.right
      : tester.getRect(margin).left;
  return (left: box.left - view.left, right: end - box.right);
}

/// Where the issue's box stands in the window.
Rect boxRect(WidgetTester tester) =>
    tester.getRect(inIssue(find.byType(IssueBox)));

/// Where the issue's column stands across the window, its head's sides.
({double left, double right}) columnSides(WidgetTester tester) {
  final head = tester.getRect(inIssue(find.byType(IssueHeadline)));
  return (left: head.left, right: head.right);
}

/// How far the issue's column and its box each start in the window, at each
/// frame until what moves them rests, from the one shown now.
Future<List<({double column, double box})>> startsAsItMoves(
  WidgetTester tester,
) async {
  final starts = [
    (column: columnSides(tester).left, box: boxRect(tester).left),
  ];
  const frame = Duration(milliseconds: 16);
  for (var past = Duration.zero; past < motionLimit; past += frame) {
    await tester.pump(frame);
    starts.add((column: columnSides(tester).left, box: boxRect(tester).left));
  }
  return starts;
}

/// The furthest the column moved from one of [starts] to the next.
double furthestStep(List<({double column, double box})> starts) => [
  for (final (at, start) in starts.indexed.skip(1))
    (start.column - starts[at - 1].column).abs(),
].reduce((most, each) => each > most ? each : most);

void main() {
  group("Given harbor's #6150 opened in a window 1280 wide,", () {
    late FakeBackend backend;

    setUp(() {
      backend = backendOn(chat: HarborAsk.releaseNotes.id);
    });

    testWidgets('when it opens, '
        'then its box has as much room on its left as on its right.', (
      tester,
    ) async {
      await openLocalDatabase(tester, backend, window: desktopDrawing);

      final (:left, :right) = roomBeside(tester);
      expect(left, moreOrLessEquals(right, epsilon: alike));
    });

    testWidgets('when it opens, '
        'then its column stands over its box, as wide as it.', (tester) async {
      await openLocalDatabase(tester, backend, window: desktopDrawing);

      final box = boxRect(tester);
      final (:left, :right) = columnSides(tester);
      expect(left, moreOrLessEquals(box.left, epsilon: 1e-6));
      expect(right, moreOrLessEquals(box.right, epsilon: 1e-6));
    });

    testWidgets(
      'when a note on socket path is too long opens its margin, '
      "then its box takes what the margin leaves, with a view's side on each side.",
      (tester) async {
        await openLocalDatabase(tester, backend, window: desktopDrawing);
        final before = roomBeside(tester);

        await noteOnWords(tester, 'socket path is too long');

        final (:left, :right) = roomBeside(tester);
        expect(left, moreOrLessEquals(right, epsilon: alike));
        expect(left, lessThan(before.left));
      },
    );

    testWidgets(
      'when a note on socket path is too long opens its margin, '
      'then its column and its box glide there together, a little each frame.',
      (tester) async {
        await openLocalDatabase(tester, backend, window: desktopDrawing);
        final before = boxRect(tester).left;
        await dragOver(tester, commentText, 'socket path is too long');
        await settle(tester);

        await tester.tap(inBar(noteWordsLabel));
        await tester.pump();
        final starts = await startsAsItMoves(tester);

        final moved = before - boxRect(tester).left;
        expect(starts.first.box, moreOrLessEquals(before, epsilon: 1e-6));
        expect(furthestStep(starts), lessThan(moved / 3));
        expect([
          for (final start in starts)
            if ((start.column - start.box).abs() > 1e-6) start,
        ], isEmpty);
      },
    );

    testWidgets(
      'when its margin is opened and closed, '
      'then its column glides back to its middle, a little each frame, its last one too.',
      (tester) async {
        await openLocalDatabase(tester, backend, window: desktopDrawing);
        final before = boxRect(tester);
        await tester.tap(threadsInHead);
        await settle(tester);
        final moved = before.left - boxRect(tester).left;

        await tester.tap(threadsInHead);
        await tester.pump();
        final starts = await startsAsItMoves(tester);

        expect(furthestStep(starts), lessThan(moved / 3));
        expect(boxRect(tester), rectMoreOrLessEquals(before, epsilon: 1e-6));
      },
    );
  });

  group("Given harbor's #6150 opened in a window 1920 wide,", () {
    late FakeBackend backend;

    setUp(() {
      backend = backendOn(chat: HarborAsk.releaseNotes.id);
    });

    testWidgets('when it opens, '
        'then its box has as much room on its left as on its right.', (
      tester,
    ) async {
      await openLocalDatabase(tester, backend, window: wideWindow);

      final (:left, :right) = roomBeside(tester);
      expect(left, moreOrLessEquals(right, epsilon: alike));
    });

    testWidgets(
      'when a note on socket path is too long opens its margin, '
      'then its box, as wide as it was, moves only as far as leaves its side before the margin.',
      (tester) async {
        await openLocalDatabase(tester, backend, window: desktopDrawing);
        await tester.tap(threadsInHead);
        await settle(tester);
        final side = roomBeside(tester).right;
        await tester.tap(threadsInHead);
        await settle(tester);
        setWindowSize(tester, wideWindow);
        await settle(tester);
        final before = boxRect(tester);

        await noteOnWords(tester, 'socket path is too long');

        final after = boxRect(tester);
        expect(after.width, moreOrLessEquals(before.width, epsilon: 1e-6));
        expect(after.left, lessThan(before.left));
        expect(
          roomBeside(tester).right,
          moreOrLessEquals(side, epsilon: alike),
        );
      },
    );

    testWidgets(
      'when its margin is opened and closed, '
      'then its column glides back to its middle, a little each frame, its last one too.',
      (tester) async {
        await openLocalDatabase(tester, backend, window: wideWindow);
        final before = boxRect(tester);
        await tester.tap(threadsInHead);
        await settle(tester);
        final moved = before.left - boxRect(tester).left;

        await tester.tap(threadsInHead);
        await tester.pump();
        final starts = await startsAsItMoves(tester);

        expect(furthestStep(starts), lessThan(moved / 3));
        expect(boxRect(tester), rectMoreOrLessEquals(before, epsilon: 1e-6));
      },
    );
  });

  testWidgets(
    "Given harbor's #6150 opened in a window so wide that its margin fits beside its column in the middle, "
    'when a note on socket path is too long opens its margin, '
    'then its box stays where it was.',
    (tester) async {
      await openLocalDatabase(
        tester,
        backendOn(chat: HarborAsk.releaseNotes.id),
        window: const Size(2560, 1440),
      );
      final before = boxRect(tester);

      await noteOnWords(tester, 'socket path is too long');

      expect(find.byType(PageMargin), findsOneWidget);
      expect(boxRect(tester), rectMoreOrLessEquals(before, epsilon: 1e-6));
    },
  );
}
