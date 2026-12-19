import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart' show CustomPaint;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart'
    show ScrollThumbPainter;

import '../support/files_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import '../widgets/quiet_scrollbar_test.dart' show bandOf;
import 'code_wrap_test.dart' show wrapButton;
import 'files_test.dart' show showKestrelFiles;

// The bar along the code's foot tells how far it scrolls sideways, and
// never how far down (L294): scrolling the code down leaves it where it
// stood, scrolling across moves it, and with no line wider than the view
// there's nothing across to show. In Files and in the review alike, which
// share the one sideways scroll ([CodeSideways]).

/// A file's [count] lines, each [line] of its number.
String linesOf(int count, String Function(int n) line) =>
    [for (var n = 1; n <= count; n++) line(n)].join('\n');

/// A line far wider than the code's view: forty quoted names in a list.
String wide(int n) =>
    '  final row$n = [${[for (var k = 1; k <= 40; k++) "'w${n}_$k'"].join(', ')}];';

/// A line far narrower than the code's view.
String narrow(int n) => '  // line $n';

/// The bar across the foot of [code], the review's or Files', as it's
/// drawn.
ScrollThumbPainter acrossIn(WidgetTester tester, Finder code) => tester
    .widgetList<CustomPaint>(bandOf(code))
    .map((band) => band.painter! as ScrollThumbPainter)
    .singleWhere((bar) => !bar.down);

/// Scrolls what's under the middle of [code] by [by], as a trackpad's
/// swipe does, and waits out what it moves.
Future<void> swipe(WidgetTester tester, Finder code, Offset by) async {
  final trackpad = TestPointer(2, PointerDeviceKind.trackpad);
  await tester.sendEventToBinding(trackpad.hover(tester.getCenter(code)));
  await tester.sendEventToBinding(trackpad.scroll(by));
  await letPageSettle(tester);
}

/// Kestrel's Files holding [path], reading [text].
FakeBackend filesWith(String path, String text) => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: [...CodeFiles.files, CodeFiles.dart(path, text)],
);

/// The review of a branch that adds [path] alone, its lines [lines].
FakeBackend reviewOfAdded(String path, List<String> lines) =>
    ReviewPage.backend(
      review: ReviewPage.reviewOf(
        files: [
          ReviewFile(
            path: path,
            status: ReviewFileStatus.added,
            changes: [
              ReviewChange(
                id: path,
                newStart: 1,
                newCount: lines.length,
                commits: const [ReviewPage.second],
                lines: [
                  for (final (at, text) in lines.indexed)
                    ReviewLine(
                      kind: ReviewLineKind.added,
                      newLine: at + 1,
                      text: text,
                      commit: ReviewPage.second,
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );

/// Opens [path] in kestrel's Files, on [backend], and turns Wrap off.
Future<void> openUnwrappedInFiles(
  WidgetTester tester,
  FakeBackend backend,
  String path,
) async {
  await showKestrelFiles(tester, backend);
  await openFileInFiles(tester, path);
  await tester.tap(wrapButton);
  await letPageSettle(tester);
}

/// Opens the review given the window, on [backend], and turns Wrap off.
Future<void> openUnwrappedReview(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await tester.tap(inReview(wrapButton));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  const path = 'ruddr_server/lib/src/hc/rows.dart';

  group(
    "Given kestrel's Files on the desktop, Wrap off, on a file of 120 lines each wider than the code's view,",
    () {
      late FakeBackend backend;

      setUp(() => backend = filesWith(path, linesOf(120, wide)));

      testWidgets('when the code is scrolled 600 down, '
          'then the bar across its foot stands at its start.', (tester) async {
        await openUnwrappedInFiles(tester, backend, path);

        await swipe(tester, filesCode, const Offset(0, 600));

        expect(acrossIn(tester, filesCode).place.at, 0);
      });

      testWidgets('when the code is scrolled 300 across, '
          'then the bar across its foot stands 300 in.', (tester) async {
        await openUnwrappedInFiles(tester, backend, path);

        await swipe(tester, filesCode, const Offset(300, 0));

        expect(acrossIn(tester, filesCode).place.at, 300);
      });
    },
  );

  testWidgets(
    "Given kestrel's Files on the desktop, Wrap off, on a file of 120 lines each narrower than the code's view, "
    'when the code is scrolled 600 down, '
    'then the bar across its foot has nothing to scroll.',
    (tester) async {
      await openUnwrappedInFiles(
        tester,
        filesWith(path, linesOf(120, narrow)),
        path,
      );

      await swipe(tester, filesCode, const Offset(0, 600));

      expect(acrossIn(tester, filesCode).scrolls, isFalse);
    },
  );

  group(
    'Given the review given the window, Wrap off, of a branch adding a file of 120 lines each wider than the code\'s view,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = reviewOfAdded(path, [
          for (var n = 1; n <= 120; n++) wide(n),
        ]),
      );

      testWidgets('when the code is scrolled 600 down, '
          'then the bar across its foot stands at its start.', (tester) async {
        await openUnwrappedReview(tester, backend);

        await swipe(tester, reviewCode, const Offset(0, 600));

        expect(acrossIn(tester, reviewCode).place.at, 0);
      });

      testWidgets('when the code is scrolled 300 across, '
          'then the bar across its foot stands 300 in.', (tester) async {
        await openUnwrappedReview(tester, backend);

        await swipe(tester, reviewCode, const Offset(300, 0));

        expect(acrossIn(tester, reviewCode).place.at, 300);
      });
    },
  );

  testWidgets(
    "Given the review given the window, Wrap off, of a branch adding a file of 120 lines each narrower than the code's view, "
    'when the code is scrolled 600 down, '
    'then the bar across its foot has nothing to scroll.',
    (tester) async {
      await openUnwrappedReview(
        tester,
        reviewOfAdded(path, [for (var n = 1; n <= 120; n++) narrow(n)]),
      );

      await swipe(tester, reviewCode, const Offset(0, 600));

      expect(acrossIn(tester, reviewCode).scrolls, isFalse);
    },
  );
}
