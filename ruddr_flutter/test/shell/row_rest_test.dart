import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart'
    show ChangedLines, ListRowGround;
import 'package:ruddr_flutter/src/shell/project_work.dart' show WorkRowTile;
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewFileCounts;

import '../support/motion.dart' show settle;
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/work_fixtures.dart';
import 'long_lists_test.dart' show codeWork;
import 'project_code_test.dart' show openCode;

// A list's row that moves under a still pointer isn't rested on until the
// pointer moves, as a margin's card isn't (threads.md; the owner,
// 2026-12-16: "We should only show the diff +- on hover while not
// scrolling. Otherwise, we create this phantom effect that is terrible";
// L431): every list on a list's row's ground ([ListRowGround]), the
// review's tree and Code's work alike.

/// The review of the branch "stages", whose one commit adds 40 files,
/// lib/file_01.dart to lib/file_40.dart, a line each.
FakeBackend _fortyFiles() {
  final ids = [for (var n = 1; n <= 40; n++) 'c$n'];
  return ReviewPage.backend(
    review: reviewInFolders(
      page: ReviewPage.id,
      folders: const [
        ReviewFolder(
          key: '',
          name: 'stages',
          branch: 'stages',
          base: ReviewPage.base,
          head: ReviewPage.second,
        ),
      ],
      files: [
        for (final (at, id) in ids.indexed)
          addedFile('lib/file_${'${at + 1}'.padLeft(2, '0')}.dart', id, [
            'final line = ${at + 1};',
          ], by: ReviewPage.second),
      ],
      commits: [stagesCommit(ReviewPage.second, 'feat: Adds the files', ids)],
    ),
  );
}

/// A mouse resting on [at], brought there by a move.
Future<TestPointer> _mouseOn(WidgetTester tester, Offset at) async {
  final mouse = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(mouse.hover(at));
  await letPageSettle(tester);
  return mouse;
}

/// Turns [mouse]'s wheel where it stands, [by] down, and waits out the
/// scroll's glide and what its end moves, as the row it leaves fading.
Future<void> _wheel(WidgetTester tester, TestPointer mouse, double by) async {
  await tester.sendEventToBinding(mouse.scroll(Offset(0, by)));
  await settle(tester);
}

/// Moves [mouse] [by] from where it stands, and waits out what that moves.
Future<void> _move(WidgetTester tester, TestPointer mouse, Offset by) async {
  await tester.sendEventToBinding(mouse.hover(mouse.location! + by));
  await letPageSettle(tester);
}

/// The review tree's rows on screen that show their lines added and
/// removed, as rested on: a row scrolled away keeps its fade where it
/// stood.
int _linesShown() => find
    .descendant(
      of: find.byType(ReviewFileCounts),
      matching: find.byType(ChangedLines),
    )
    .hitTestable()
    .evaluate()
    .length;

/// Code's work's rows on screen on the hover's ground, as rested on: a
/// row scrolled away keeps its fade where it stood.
int _groundsShown(WidgetTester tester) => [
  for (final element
      in find
          .descendant(
            of: find.descendant(
              of: codeWork,
              matching: find.byType(WorkRowTile),
            ),
            matching: find.byType(ListRowGround),
          )
          .hitTestable()
          .evaluate())
    if (_groundOf(tester, element) > 0) element,
].length;

/// How much of the hover's ground the row ground [element] shows.
double _groundOf(WidgetTester tester, Element element) {
  final container = tester.widget<Container>(
    find
        .descendant(
          of: find.byElementPredicate((each) => each == element),
          matching: find.byType(Container),
        )
        .first,
  );
  return (container.decoration! as BoxDecoration).color?.a ?? 0;
}

void main() {
  group(
    "Given the review of 40 files given the window, the pointer resting on lib/file_05.dart's row,",
    () {
      late TestPointer mouse;

      Future<void> start(WidgetTester tester) async {
        await startWithReview(tester, _fortyFiles());
        await openReviewExpanded(tester);
        mouse = await _mouseOn(
          tester,
          tester.getCenter(inReviewList(find.text('file_05.dart'))),
        );
      }

      testWidgets(
        'when the wheel scrolls its list 120 down under the still pointer, '
        'then no row of its tree shows its lines added and removed.',
        (tester) async {
          await start(tester);

          await _wheel(tester, mouse, 120);

          expect(_linesShown(), 0);
        },
      );

      testWidgets(
        'when the wheel scrolls its list 120 down under the still pointer, and the pointer then moves 2 across, '
        'then the row under it shows its lines added and removed, alone.',
        (tester) async {
          await start(tester);

          await _wheel(tester, mouse, 120);
          await _move(tester, mouse, const Offset(2, 0));

          expect(_linesShown(), 1);
        },
      );
    },
  );

  group(
    "Given kestrel's 150 rows of work to review in its Code, the pointer resting on its third row,",
    () {
      late TestPointer mouse;

      Future<void> start(WidgetTester tester) async {
        await startOnKestrel(
          tester,
          CodeWork.backend(work: ManyWork.toReview(150)),
        );
        await openCode(tester);
        mouse = await _mouseOn(
          tester,
          tester.getCenter(
            find
                .descendant(of: codeWork, matching: find.byType(WorkRowTile))
                .at(2),
          ),
        );
      }

      testWidgets('when the wheel scrolls it 200 down under the still pointer, '
          'then no row of it stands on the hover\'s ground.', (tester) async {
        await start(tester);

        await _wheel(tester, mouse, 200);

        expect(_groundsShown(tester), 0);
      });

      testWidgets(
        'when the wheel scrolls it 200 down under the still pointer, and the pointer then moves 2 across, '
        'then the row under it stands on the hover\'s ground, alone.',
        (tester) async {
          await start(tester);

          await _wheel(tester, mouse, 200);
          await _move(tester, mouse, const Offset(2, 0));

          expect(_groundsShown(tester), 1);
        },
      );
    },
  );
}
