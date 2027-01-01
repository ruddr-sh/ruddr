import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListButton;
import 'package:ruddr_flutter/src/shell/review_checks.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart' show GlideList;
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/turning.dart' show TurningRing;

import 'descendant.dart';
import 'pages.dart' show letPageSettle, pagesTime;
import 'pull_review_fixtures.dart';
import 'review_fixtures.dart';
import 'reviews.dart';

/// PR #212's checks as design page 98 draws them (S698; A488), every word of
/// them made up: fourteen on its last commit, one failed, one running, eleven
/// passed and one skipped.
abstract final class MadeChecks {
  static const failedName = 'App tests · 3 of 4';
  static const runningName = 'Server tests · 2 of 2';
  static const failedUrl =
      'https://github.com/acme/rocket-sled/actions/runs/9/job/3';

  /// App tests' third part, failed at Run the tests after 6 min 12 s.
  static final failed = _ended(
    'run/3',
    failedName,
    ReviewChecksState.failed,
    const Duration(minutes: 6, seconds: 12),
    url: failedUrl,
    step: 'Run the tests',
  );

  /// Server tests' second part, running for a little over 4 min as the tests'
  /// windows start.
  static final running = ReviewChecksRow(
    id: 'run/8',
    name: runningName,
    state: ReviewChecksState.running,
    startedAt: pagesTime.subtract(const Duration(minutes: 4, seconds: 10)),
    url: 'https://github.com/acme/rocket-sled/actions/runs/9/job/8',
  );

  /// The one that ran, once it passed, after 4 min 20 s.
  static final ranOut = _ended(
    running.id,
    runningName,
    ReviewChecksState.passed,
    const Duration(minutes: 4, seconds: 20),
  );

  static final skipped = ReviewChecksRow(
    id: 'run/14',
    name: 'Deploy a preview',
    state: ReviewChecksState.skipped,
    startedAt: pagesTime,
    endedAt: pagesTime,
  );

  /// A Linux build, cancelled after 2 min 5 s (S897).
  static const cancelledName = 'Linux build';
  static final cancelled = _ended(
    'run/15',
    cancelledName,
    ReviewChecksState.cancelled,
    const Duration(minutes: 2, seconds: 5),
  );

  /// The eleven that passed.
  static final passed = [
    for (final (id, name, took) in const [
      ('run/1', 'App tests · 1 of 4', Duration(minutes: 6, seconds: 4)),
      ('run/2', 'App tests · 2 of 4', Duration(minutes: 5, seconds: 51)),
      ('run/4', 'App tests · 4 of 4', Duration(minutes: 6, seconds: 20)),
      ('run/5', 'Analyze', Duration(minutes: 1, seconds: 48)),
      ('run/6', 'Format', Duration(seconds: 22)),
      ('run/7', 'Server tests · 1 of 2', Duration(minutes: 7, seconds: 32)),
      ('run/9', 'Client tests', Duration(minutes: 1, seconds: 9)),
      ('run/10', 'Windows build', Duration(minutes: 11, seconds: 2)),
      ('run/11', 'macOS build', Duration(minutes: 9, seconds: 44)),
      ('run/12', 'Changelog', Duration(seconds: 14)),
      ('run/13', 'Contributor agreement', Duration(seconds: 3)),
    ])
      _ended(id, name, ReviewChecksState.passed, took),
  ];

  /// A check that ended as [state], having taken [took].
  static ReviewChecksRow _ended(
    String id,
    String name,
    ReviewChecksState state,
    Duration took, {
    String? url,
    String? step,
  }) => ReviewChecksRow(
    id: id,
    name: name,
    state: state,
    startedAt: pagesTime.subtract(const Duration(minutes: 20)),
    endedAt: pagesTime.subtract(const Duration(minutes: 20)).add(took),
    url: url ?? 'https://github.com/acme/rocket-sled/actions/runs/9',
    step: step,
  );

  /// The checks of [head] holding [rows], counted as the lane counts them.
  static ReviewChecks of(
    List<ReviewChecksRow> rows, {
    String head = ReviewPage.second,
  }) {
    int standing(ReviewChecksState state) =>
        rows.where((row) => row.state == state).length;
    return ReviewChecks(
      head: head,
      checks: rows.length,
      runningChecks: standing(ReviewChecksState.running),
      failedChecks: standing(ReviewChecksState.failed),
      cancelledChecks: standing(ReviewChecksState.cancelled),
      failingCheck: [
        for (final state in const [
          ReviewChecksState.failed,
          ReviewChecksState.cancelled,
        ])
          for (final row in rows)
            if (row.state == state) row.name,
      ].firstOrNull,
      rows: rows,
    );
  }

  /// The fourteen of them, in no order the review lists them in.
  static final drawn = of([...passed, skipped, running, failed]);

  /// Three of them (S897): one failed, one cancelled and one passed.
  static final withCancelled = of([passed.first, cancelled, failed]);

  /// PR #212's review with [checks], as the fake holds it; none for a server
  /// that never read them.
  static Review reviewOf(ReviewChecks? checks) =>
      PullReview.reviewOf().withChecks(checks);

  /// PR #212's review and its page, with [checks].
  static FakeBackend backend(ReviewChecks? checks) =>
      PullReview.backend()..tellReview(reviewOf(checks));
}

/// Checks' key in the review's list, and what it reads, its mark first, ○ for the
/// ring of them, then how many are left or failed, as `✕ 1`; nothing where the
/// review has none.
Finder get checksKey => reviewKey('Checks');
String checksKeyRead(WidgetTester tester) => [
  for (final key in reviewKeysRead(tester))
    if (key.startsWith('Checks')) key.substring('Checks'.length).trim(),
].join();

/// How a mark that turns, a ring, reads beside ✕, ✓ and –; and one that doesn't, of
/// a check that waits its turn.
const _ring = '◌';
const _still = '○';

/// Presses Checks' key over the review's list, whose list is the checks then, and
/// waits out what that moves.
Future<void> openChecks(WidgetTester tester) =>
    pressReviewKey(tester, 'Checks');

/// The same where the server is from before logs, once it has said that it reads
/// none.
Future<void> openChecksAlone(WidgetTester tester) async {
  await openChecks(tester);
  await letPageSettle(tester);
}

/// A check's log in the code's place, or on its own screen on the phone.
Finder get checksView => find.byType(ReviewChecksView);

/// What [finder] finds among the rows of the review's list, on its Checks.
Finder inChecks(Finder finder) =>
    descendant(of: inReviewList(find.byType(GlideList)), matching: finder);

/// The row of the check named [name].
Finder checkLine(String name) => inChecks(
  find.byWidgetPredicate(
    (widget) => switch (widget) {
      CheckLine(:final row) => row.name == name,
      ListButton(:final label?) => label.startsWith('$name, '),
      _ => false,
    },
  ),
);

/// Each line of the checks' list, from the top down, as it reads from its
/// start: its marks, ◌ for the ring, ○ for one that waits, and its words, its
/// buttons and its squares left out.
List<String> checksRead(WidgetTester tester) {
  final words = <(Offset, String)>[
    for (final element in inChecks(find.byType(RichText)).evaluate())
      if (element.widget case final RichText text
          when !text.text.toPlainText().contains('\u{fffc}'))
        (_middleOf(element), text.text.toPlainText().trim()),
    for (final element in inChecks(find.byType(TurningRing)).evaluate())
      (
        _middleOf(element),
        (element.widget as TurningRing).turning ? _ring : _still,
      ),
    for (final element in inChecks(
      find.byWidgetPredicate(
        (widget) => widget is Glyph && widget.data == Glyphs.check,
      ),
    ).evaluate())
      (_middleOf(element), '✓'),
  ]..sort((a, b) => a.$1.dy.compareTo(b.$1.dy));
  final lines = <List<(Offset, String)>>[];
  for (final word in words) {
    if (word.$2.isEmpty) continue;
    if (lines.lastOrNull?.last case final last?
        when (word.$1.dy - last.$1.dy).abs() < 6) {
      lines.last.add(word);
    } else {
      lines.add([word]);
    }
  }
  return [
    for (final line in lines)
      [
        for (final (_, words)
            in line..sort((a, b) => a.$1.dx.compareTo(b.$1.dx)))
          words,
      ].join(' | '),
  ];
}

Offset _middleOf(Element element) {
  final box = element.renderObject! as RenderBox;
  return box.localToGlobal(box.size.center(Offset.zero));
}

/// The button labelled [label] of the check named [name], built whether its
/// row shows it or not.
Finder checkButton(String name, String label) => find.descendant(
  of: checkLine(name),
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == label,
  ),
);

/// Which of the check named [name]'s two buttons its row shows.
List<String> checkButtonsShown(WidgetTester tester, String name) => [
  for (final button in tester.widgetList<IconButtonGhost>(
    find.descendant(
      of: checkLine(name),
      matching: find.byType(IconButtonGhost),
    ),
  ))
    if (button.shown ?? true) button.label,
];

/// Rests a mouse on the check named [name], clicks its Ask an agent and takes
/// the mouse away, letting its sheet open.
Future<void> askFromCheck(WidgetTester tester, String name) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(checkLine(name)));
  await letPageSettle(tester);
  await tester.tap(checkButton(name, 'Ask an agent'));
  await mouse.removePointer();
  await letPageSettle(tester);
}
