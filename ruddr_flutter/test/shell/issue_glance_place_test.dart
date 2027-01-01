import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/material.dart' show MaterialApp;
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueGlanceOver, IssueTalk, issueGlanceProvider;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/review_conversation.dart' show TalkCard;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/shell/time.dart' show clockProvider;
import 'package:ruddr_flutter/src/theme/form_factor.dart' show onPhoneProvider;
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/glance.dart' show GlanceBox;

import '../support/app.dart' show FakeFrame, drawingClock;
import '../support/fixtures.dart' show MadeUp;
import '../support/issue_threads.dart' show glanceLocalDatabase, number;
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/pull_asks.dart' show openPullFromRow;
import '../support/pull_closes.dart';
import '../support/pull_requests.dart';

// Where an issue at a glance stands (A805; github.md, *An issue, opened*): in the
// middle of its view, as wide as it reads once opened, moved only as far as its
// side needs, and narrower where the view can't hold both; over Issues, over the
// PRs and over a review alike.

Finder get _over => find.byType(IssueGlanceOver).hitTestable();

/// How wide the view it stands over is, in the app's own points.
double _view(WidgetTester tester) => tester.getSize(_over).width;

/// Where the glance stands in that view, in the app's own points: its box, its
/// side's ✕, and the two of them whole.
({Rect box, Rect close, Rect whole}) _stands(WidgetTester tester) {
  final view = tester.renderObject<RenderBox>(_over);
  Rect within(Finder finder) {
    final box = tester.renderObject<RenderBox>(finder);
    return MatrixUtils.transformRect(
      box.getTransformTo(view),
      Offset.zero & box.size,
    );
  }

  return (
    box: within(inGlance(find.byType(GlanceBox))),
    close: within(buttonIn(issueGlance, IssueGlanceOver.closeLabel)),
    whole: within(issueGlance),
  );
}

/// How the glance stands in its view: how far its box's middle is from the
/// view's, how wide the box is, whether its side is beside it, and whether both
/// are whole in the view, as far in as they stand at the least; to the point.
({int off, int wide, bool beside, bool inside}) _placed(WidgetTester tester) {
  final (:box, :close, :whole) = _stands(tester);
  final view = _view(tester);
  return (
    off: (box.center.dx - view / 2).round(),
    wide: box.width.round(),
    beside: close.left > box.right,
    inside:
        whole.left >= IssueGlanceOver.inset.start - 0.5 &&
        whole.right <= view - IssueGlanceOver.inset.end + 0.5,
  );
}

/// Sizes the window so that the one view a glance stands over, or would, is
/// [width] wide, in the app's own points, all beside it as it was.
Future<void> _viewOf(WidgetTester tester, double width) async {
  final over = find.byType(IssueGlanceOver);
  final stands = tester.getSize(over).width;
  final zoom = tester.getRect(over).width / stands;
  final beside = tester.view.physicalSize.width - stands * zoom;
  setWindowSize(tester, Size(width * zoom + beside, 900));
  await settle(tester);
}

/// Starts on harbor's PRs, #5690's badge naming #3410, in a view [width] wide.
Future<void> _startOnPulls(WidgetTester tester, double width) async {
  await startOnHarbor(tester, backendWith([_long]));
  await _viewOf(tester, width);
}

/// Starts on harbor's PR #5602's review, closing #4007, its panel [width] wide
/// beside the PRs.
Future<void> _startOnReview(WidgetTester tester, double width) async {
  await startOnHarbor(
    tester,
    closingBackend(closes: [HarborPulls.issues[4007]!]),
    window: const Size(2600, 900),
    frame: FakeFrame(sideWidths: SideWidths(panel: width)),
  );
  await openPullFromRow(tester, 5602);
}

/// How wide each paragraph of the issue that shows is laid, and how tall it
/// stands there, by its words, of those that take lines.
Map<String, Size> _setOf(WidgetTester tester) => {
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    find.descendant(
      of: find.descendant(
        of: find.byType(IssueTalk).hitTestable(),
        matching: find.byType(TalkCard),
      ),
      matching: find.byType(RichText),
    ),
  ))
    if (paragraph.text.toPlainText().startsWith('Each harbor'))
      paragraph.text.toPlainText(): paragraph.size,
};

/// #3410, its post a paragraph that takes several lines at any width.
final _long = saidAgain(
  HarborPulls.glances[3410]!,
  List.filled(
    12,
    'Each harbor keeps its tables in a schema of its own, by its name.',
  ).join(' '),
);

/// How wide its box is where the view has the room.
final _whole = IssueGlanceOver.width.round();

void main() {
  testWidgets(
    "Given harbor's #6150 at a glance over Issues, "
    'when its view is 1,636 wide, '
    'then its box stands in the middle, as wide as an opened issue reads, its side beside it (A805).',
    (tester) async {
      await glanceLocalDatabase(tester, HarborIssues.backend());

      await _viewOf(tester, 1636);

      expect(_placed(tester), (
        off: 0,
        wide: _whole,
        beside: true,
        inside: true,
      ));
    },
  );

  testWidgets(
    "Given harbor's #6150 at a glance over Issues, "
    'when its view is 1,008 wide, '
    'then its box stands in the middle, as wide as an opened issue reads, its side beside it (A805).',
    (tester) async {
      await glanceLocalDatabase(tester, HarborIssues.backend());

      await _viewOf(tester, 1008);

      expect(_placed(tester), (
        off: 0,
        wide: _whole,
        beside: true,
        inside: true,
      ));
    },
  );

  testWidgets(
    "Given harbor's #6150 at a glance over Issues, "
    'when its view is 700 wide, '
    'then its box is narrower, whole in the view with its side beside it (A805).',
    (tester) async {
      await glanceLocalDatabase(tester, HarborIssues.backend());

      await _viewOf(tester, 700);

      final placed = _placed(tester);
      expect(
        (
          narrower: placed.wide < _whole,
          beside: placed.beside,
          inside: placed.inside,
        ),
        (narrower: true, beside: true, inside: true),
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 at a glance over Issues, "
    'when its view has the room for its box and its side, but not with the box in the middle, '
    'then the box is as wide as in a wider view, moved only as far as its side needs (A805).',
    (tester) async {
      await glanceLocalDatabase(tester, HarborIssues.backend());

      await _viewOf(tester, IssueGlanceOver.width + 100);

      final (:box, close: _, :whole) = _stands(tester);
      expect(
        (
          wide: box.width.round(),
          moved: box.center.dx < _view(tester) / 2,
          end: (_view(tester) - whole.right).round(),
        ),
        (wide: _whole, moved: true, end: IssueGlanceOver.inset.end.round()),
      );
    },
  );

  testWidgets(
    "Given harbor's PRs in a view 1,636 wide, #5690 closing #3410, "
    "when #5690's badge of #3410 is clicked, "
    'then its box stands in the middle, as wide as an opened issue reads, its side beside it (A805).',
    (tester) async {
      await _startOnPulls(tester, 1636);

      await clickBadge(tester, 3410);
      await settle(tester);

      expect(_placed(tester), (
        off: 0,
        wide: _whole,
        beside: true,
        inside: true,
      ));
    },
  );

  testWidgets(
    "Given harbor's PRs in a view 1,008 wide, #5690 closing #3410, "
    "when #5690's badge of #3410 is clicked, "
    'then its box stands in the middle, as wide as an opened issue reads, its side beside it (A805).',
    (tester) async {
      await _startOnPulls(tester, 1008);

      await clickBadge(tester, 3410);
      await settle(tester);

      expect(_placed(tester), (
        off: 0,
        wide: _whole,
        beside: true,
        inside: true,
      ));
    },
  );

  testWidgets(
    "Given harbor's PRs in a view 700 wide, #5690 closing #3410, "
    "when #5690's badge of #3410 is clicked, "
    'then its box is narrower, whole in the view with its side beside it (A805).',
    (tester) async {
      await _startOnPulls(tester, 700);

      await clickBadge(tester, 3410);
      await settle(tester);

      final placed = _placed(tester);
      expect(
        (
          narrower: placed.wide < _whole,
          beside: placed.beside,
          inside: placed.inside,
        ),
        (narrower: true, beside: true, inside: true),
      );
    },
  );

  testWidgets(
    "Given PR #5602's review, 1,636 wide, closing #4007, "
    "when #4007 is shown at a glance from the review's bar, "
    'then its box stands in the middle, as wide as an opened issue reads, its side beside it (A805).',
    (tester) async {
      await _startOnReview(tester, 1636);

      await clickBarBadge(tester, 4007, glance: true);

      expect(_placed(tester), (
        off: 0,
        wide: _whole,
        beside: true,
        inside: true,
      ));
    },
  );

  testWidgets(
    "Given PR #5602's review, 1,008 wide, closing #4007, "
    "when #4007 is shown at a glance from the review's bar, "
    'then its box stands in the middle, as wide as an opened issue reads, its side beside it (A805).',
    (tester) async {
      await _startOnReview(tester, 1008);

      await clickBarBadge(tester, 4007, glance: true);

      expect(_placed(tester), (
        off: 0,
        wide: _whole,
        beside: true,
        inside: true,
      ));
    },
  );

  testWidgets(
    "Given PR #5602's review, 700 wide, closing #4007, "
    "when #4007 is shown at a glance from the review's bar, "
    'then its box is narrower, whole in the view with its side beside it (A805).',
    (tester) async {
      await _startOnReview(tester, 700);

      await clickBarBadge(tester, 4007, glance: true);

      final placed = _placed(tester);
      expect(
        (
          narrower: placed.wide < _whole,
          beside: placed.beside,
          inside: placed.inside,
        ),
        (narrower: true, beside: true, inside: true),
      );
    },
  );

  testWidgets(
    'Given #3410 at a glance over the PRs in a view 1,636 wide, its post a paragraph of several lines, '
    'when Open the issue is clicked, '
    'then no word of the post moves to another line (A805).',
    (tester) async {
      await _startOnPulls(tester, 1636);
      await clickBadge(tester, 3410);
      await settle(tester);
      final atGlance = _setOf(tester);

      await clickInPlace(tester);
      await settle(tester);

      final opened = _setOf(tester);
      expect(
        (posts: atGlance.length, same: '$opened' == '$atGlance'),
        (posts: 1, same: true),
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 at a glance over Issues in a view 1,636 wide, "
    'when the window narrows its view to 1,100, '
    'then its box keeps the middle, as wide as it was (A805).',
    (tester) async {
      await glanceLocalDatabase(tester, HarborIssues.backend());
      await _viewOf(tester, 1636);

      await _viewOf(tester, 1100);

      expect(_placed(tester), (
        off: 0,
        wide: _whole,
        beside: true,
        inside: true,
      ));
    },
  );

  testWidgets(
    "Given harbor's Issues in a language read from the right, in a view as wide as an issue's box and 100 more, "
    'when #6150 is shown at a glance, '
    'then its side stands at its left, and its box moves to the right only as far as that needs (A805).',
    (tester) async {
      setWindowSize(tester, const Size(IssueGlanceOver.width + 100, 900));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            backendProvider.overrideWithValue(HarborIssues.backend()),
            clockProvider.overrideWithValue(drawingClock(HarborIssues.drawnAt)),
            onPhoneProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: IssueGlanceOver(
                project: MadeUp.harbor.id,
                over: ProjectPage.issues,
              ),
            ),
          ),
        ),
      );

      ProviderScope.containerOf(tester.element(find.byType(IssueGlanceOver)))
          .read(issueGlanceProvider(MadeUp.harbor.id).notifier)
          .open(number, null, over: ProjectPage.issues);
      await settle(tester);

      final (:box, :close, :whole) = _stands(tester);
      expect(
        (
          side: close.right < box.left,
          moved: box.center.dx > _view(tester) / 2,
          end: whole.left.round(),
        ),
        (side: true, moved: true, end: IssueGlanceOver.inset.end.round()),
      );
    },
  );
}
