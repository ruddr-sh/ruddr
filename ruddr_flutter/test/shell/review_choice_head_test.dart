import 'dart:async';

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show ChoiceHead;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, GitHubThreadFold;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;

import '../support/app.dart' show FakeFrame;
import '../support/keys.dart' show findTip;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/pull_standing.dart' show resolvedHere, tvaldezThread;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_github_threads_test.dart' show inGitHubCard;
import 'review_notes_test.dart'
    show ctrlClick, dragGutter, line42, line43, line44, newNote;

// The head of a PR's review's cards, GitHub's card of a thread and a new note's,
// as it runs short of room (L551): its lines read whole at every width, and what
// stands beside them, Ask Design pages or Note and Comment, beside Preview and
// Resolve; GitHub's tag gives way first, its mark saying it already, then On its
// way, which the mark's tip says instead; and where the lines can't stand whole
// beside it, that takes a row of its own under the head, as a view's switch does
// (L482).

/// tvaldez's thread on the picker's lines 42 to 43, his comment written the
/// day before the review opens, so that your Resolve comes after it.
final dayBefore = ReviewGitHubThread(
  id: 501,
  path: ReviewPage.picker,
  line: 43,
  startLine: 42,
  side: CodeSide.head,
  commit: ReviewPage.second,
  comments: [
    ReviewGitHubComment(
      id: 501,
      who: 'tvaldez',
      at: DateTime.utc(2026, 11, 5, 16),
      body: 'Why return when the model is picked already?',
    ),
  ],
);

/// PR #212's review with [threads] on GitHub.
FakeBackend reviewWith(List<ReviewGitHubThread> threads) =>
    PullReview.backend(github: PullReview.githubOf(threads: threads));

/// Opens the picker in the review docked in the side panel, kept [panel]
/// wide, in a [window].
Future<void> _openDocked(
  WidgetTester tester,
  FakeBackend backend, {
  required double panel,
  required Size window,
}) async {
  await startWithReview(
    tester,
    backend,
    size: window,
    frame: FakeFrame(sideWidths: SideWidths(panel: panel)),
  );
  await openReviewDockedOnFile(tester, 'picker.dart');
}

/// Clicks Resolve here on the thread's head, then the line it folds to, which
/// opens it again, resolved.
Future<void> _resolveAndOpen(WidgetTester tester) async {
  await tester.tap(inGitHubCard(find.bySemanticsLabel('Resolve here')));
  await letPageSettle(tester);
  await tester.tap(find.byType(GitHubThreadFold));
  await letPageSettle(tester);
}

/// The head of the thread's card, and of a new note's.
Finder get _threadHead => inGitHubCard(find.byType(ChoiceHead));
Finder get _newNoteHead =>
    find.descendant(of: newNote, matching: find.byType(ChoiceHead));

/// The words [head] shows, row by row from its top, each from its left,
/// with … after words its row cuts.
List<List<String>> headRowsOf(WidgetTester tester, Finder head) {
  final words = [
    for (final element
        in find
            .descendant(of: head, matching: find.byType(RichText))
            .evaluate())
      element.renderObject! as RenderParagraph,
  ];
  Offset centreOf(RenderParagraph words) =>
      words.localToGlobal(words.size.center(Offset.zero));
  final rows = <List<RenderParagraph>>[];
  for (final each
      in words..sort((a, b) => centreOf(a).dy.compareTo(centreOf(b).dy))) {
    final row = rows.lastOrNull;
    if (row != null &&
        centreOf(each).dy - centreOf(row.first).dy < each.size.height / 2) {
      row.add(each);
    } else {
      rows.add([each]);
    }
  }
  return [
    for (final row in rows)
      [
        for (final each
            in row..sort((a, b) => centreOf(a).dx.compareTo(centreOf(b).dx)))
          each.size.width < each.getMaxIntrinsicWidth(double.infinity) - .5
              ? '${each.text.toPlainText()}…'
              : each.text.toPlainText(),
      ],
  ];
}

/// Whether [head] shows each of [words] whole, on whichever row.
bool readsWhole(WidgetTester tester, Finder head, List<String> words) {
  final shown = {for (final row in headRowsOf(tester, head)) ...row};
  return words.every(shown.contains);
}

/// What the head of tvaldez's thread's card says at any width.
const _asks = ['Lines 42–43', 'Ask Design pages'];

/// The icon buttons that stand whole inside [head] where a click reaches
/// them, from its left.
List<String> headButtonsOf(WidgetTester tester, Finder head) {
  final within = tester.getRect(head).inflate(precisionErrorTolerance);
  return [
    for (final element
        in find
            .descendant(of: head, matching: find.byType(IconButtonGhost))
            .hitTestable()
            .evaluate())
      if (tester.getRect(find.byWidget(element.widget)) case final rect
          when rect.left >= within.left && rect.right <= within.right)
        (element.widget as IconButtonGhost).label,
  ];
}

/// How many marks in [head] say On its way in their tip.
int lateTipsOf(Finder head) => find
    .descendant(of: head, matching: findTip('On its way'))
    .evaluate()
    .length;

/// How many times the thread's head says On its way, in words or as a tip.
int _saysLate(WidgetTester tester) =>
    lateTipsOf(_threadHead) +
    (readsWhole(tester, _threadHead, ['On its way']) ? 1 : 0);

void main() {
  readsSemantics();

  group(
    "Given PR #212's review docked in the side panel at its least, tvaldez's thread on GitHub on the picker's lines 42 to 43,",
    () {
      const window = Size(1440, 900);
      late FakeBackend backend;

      setUp(() => backend = reviewWith([dayBefore]));

      testWidgets(
        'when it opens, '
        "then nothing overflows, its head reads its lines and Ask Design pages whole, and Preview and Resolve here stand in it.",
        (tester) async {
          await _openDocked(
            tester,
            backend,
            panel: SideWidths.panelLeast,
            window: window,
          );

          expect(tester.takeException(), isNull);
          expect(readsWhole(tester, _threadHead, _asks), isTrue);
          expect(headButtonsOf(tester, _threadHead), [
            'Preview',
            'Resolve here',
          ]);
        },
      );

      testWidgets(
        'when its Resolve here is clicked and it opens again, resolved, '
        'then nothing overflows, and its head reads its lines and Ask Design pages whole, beside Preview.',
        (tester) async {
          await _openDocked(
            tester,
            backend,
            panel: SideWidths.panelLeast,
            window: window,
          );

          await _resolveAndOpen(tester);

          expect(tester.takeException(), isNull);
          expect(readsWhole(tester, _threadHead, _asks), isTrue);
          expect(headButtonsOf(tester, _threadHead), ['Preview']);
        },
      );

      testWidgets(
        'when its Resolve here is clicked, the server holding it past its wait, and it opens again, '
        "then nothing overflows, its head reads its lines and Ask Design pages whole, and says On its way once, in words or as its mark's tip.",
        (tester) async {
          backend.notedAfter = Completer<void>().future;
          await _openDocked(
            tester,
            backend,
            panel: SideWidths.panelLeast,
            window: window,
          );

          await _resolveAndOpen(tester);
          await tester.pump(Acts.wait);
          await letPageSettle(tester);

          expect(tester.takeException(), isNull);
          expect(readsWhole(tester, _threadHead, _asks), isTrue);
          expect(_saysLate(tester), 1);
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review docked in the side panel at its least, tvaldez's thread, which you resolved here alone before Ruddr could on GitHub, "
    'when the line it folds to is clicked, '
    "then nothing overflows, and its head says Resolved here once, in words or as its mark's tip, ✓ beside Preview.",
    (tester) async {
      await _openDocked(
        tester,
        PullReview.backend(
          github: PullReview.githubOf(threads: [tvaldezThread(canMove: true)]),
          thread: resolvedHere,
        ),
        panel: SideWidths.panelLeast,
        window: const Size(1440, 900),
      );

      await tester.tap(find.byType(GitHubThreadFold));
      await letPageSettle(tester);

      expect(tester.takeException(), isNull);
      expect(
        find
                .descendant(of: _threadHead, matching: findTip('Resolved here'))
                .evaluate()
                .length +
            (readsWhole(tester, _threadHead, ['Resolved here']) ? 1 : 0),
        1,
      );
      expect(headButtonsOf(tester, _threadHead), [
        'Preview',
        'Resolve on GitHub too',
      ]);
    },
  );

  group(
    "Given PR #212's review docked in the side panel in a window 760 wide, tvaldez's thread on GitHub on the picker's lines 42 to 43,",
    () {
      const window = Size(760, 900);
      late FakeBackend backend;

      setUp(() => backend = reviewWith([dayBefore]));

      testWidgets(
        'when it opens, '
        "then nothing overflows, its head reads its lines and Ask Design pages whole, and Preview and Resolve here stand in it.",
        (tester) async {
          await _openDocked(
            tester,
            backend,
            panel: SideWidths.drawnPanel,
            window: window,
          );

          expect(tester.takeException(), isNull);
          expect(readsWhole(tester, _threadHead, _asks), isTrue);
          expect(headButtonsOf(tester, _threadHead), [
            'Preview',
            'Resolve here',
          ]);
        },
      );

      testWidgets(
        'when its Resolve here is clicked and it opens again, resolved, '
        'then nothing overflows, and its head reads its lines and Ask Design pages whole, beside Preview.',
        (tester) async {
          await _openDocked(
            tester,
            backend,
            panel: SideWidths.drawnPanel,
            window: window,
          );

          await _resolveAndOpen(tester);

          expect(tester.takeException(), isNull);
          expect(readsWhole(tester, _threadHead, _asks), isTrue);
          expect(headButtonsOf(tester, _threadHead), ['Preview']);
        },
      );

      testWidgets(
        'when its Resolve here is clicked, the server holding it past its wait, and it opens again, '
        "then nothing overflows, its head reads its lines and Ask Design pages whole, and says On its way once, in words or as its mark's tip.",
        (tester) async {
          backend.notedAfter = Completer<void>().future;
          await _openDocked(
            tester,
            backend,
            panel: SideWidths.drawnPanel,
            window: window,
          );

          await _resolveAndOpen(tester);
          await tester.pump(Acts.wait);
          await letPageSettle(tester);

          expect(tester.takeException(), isNull);
          expect(readsWhole(tester, _threadHead, _asks), isTrue);
          expect(_saysLate(tester), 1);
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review docked in the side panel as wide as it's drawn, tvaldez's thread on GitHub on the picker's lines 42 to 43, "
    'when it opens, '
    'then its head reads its lines and Ask Design pages whole, beside Preview and Resolve here.',
    (tester) async {
      await _openDocked(
        tester,
        reviewWith([dayBefore]),
        panel: SideWidths.drawnPanel,
        window: const Size(1440, 900),
      );

      expect(readsWhole(tester, _threadHead, _asks), isTrue);
      expect(headButtonsOf(tester, _threadHead), ['Preview', 'Resolve here']);
    },
  );

  testWidgets(
    "Given PR #212's review docked in the side panel 500 wide, tvaldez's thread on GitHub on the picker's lines 42 to 43, "
    'when its Resolve here is clicked, the server holding it past its wait, and it opens again, '
    "then its head reads its lines and Ask Design pages whole, and says On its way once, in words or as its mark's tip.",
    (tester) async {
      final backend = reviewWith([dayBefore])
        ..notedAfter = Completer<void>().future;
      await _openDocked(
        tester,
        backend,
        panel: 500,
        window: const Size(1440, 900),
      );

      await _resolveAndOpen(tester);
      await tester.pump(Acts.wait);
      await letPageSettle(tester);

      expect(readsWhole(tester, _threadHead, _asks), isTrue);
      expect(_saysLate(tester), 1);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43, "
    'when its Resolve here is clicked, the server holding it past its wait, and it opens again, '
    "then its head says its lines, GitHub's tag and On its way, before Ask Design pages, in one row.",
    (tester) async {
      final backend = reviewWith([dayBefore])
        ..notedAfter = Completer<void>().future;
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');

      await _resolveAndOpen(tester);
      await tester.pump(Acts.wait);
      await letPageSettle(tester);

      expect(headRowsOf(tester, _threadHead), [
        ['Lines 42–43', 'GitHub', 'On its way', 'Ask Design pages'],
      ]);
      expect(lateTipsOf(_threadHead), 0);
    },
  );

  group(
    "Given PR #212's review docked in the side panel at its least, no thread on it,",
    () {
      late FakeBackend backend;

      setUp(() => backend = reviewWith(const []));

      testWidgets(
        "when a note is begun on the picker's lines 42 to 43, "
        "then nothing overflows, its card's head reads the lines it notes on whole beside Preview, and Note and Comment stand on a row of their own.",
        (tester) async {
          await _openDocked(
            tester,
            backend,
            panel: SideWidths.panelLeast,
            window: const Size(1440, 900),
          );

          await dragGutter(tester, line42, line43);

          expect(tester.takeException(), isNull);
          expect(headRowsOf(tester, _newNoteHead), [
            ['On “picker.dart 42–43”'],
            ['Note', 'Comment'],
          ]);
          expect(headButtonsOf(tester, _newNoteHead), ['Preview']);
        },
      );

      testWidgets(
        "when a note is begun on the picker's line 44, "
        "then its card's head reads the line it notes on, then Note and Comment, in one row, as they fit there.",
        (tester) async {
          await _openDocked(
            tester,
            backend,
            panel: SideWidths.panelLeast,
            window: const Size(1440, 900),
          );

          await ctrlClick(tester, line44);

          expect(headRowsOf(tester, _newNoteHead), [
            ['On “picker.dart 44”', 'Note', 'Comment'],
          ]);
        },
      );

      testWidgets(
        "when a note is begun on the picker's lines 42 to 43 and Comment is clicked on its own row, "
        'then its box writes a comment for GitHub.',
        (tester) async {
          await _openDocked(
            tester,
            backend,
            panel: SideWidths.panelLeast,
            window: const Size(1440, 900),
          );
          await dragGutter(tester, line42, line43);

          await tester.tap(
            find.descendant(
              of: _newNoteHead,
              matching: find.text(BoxSwitch.commentLabel),
            ),
          );
          await letPageSettle(tester);

          expect(
            find.descendant(
              of: newNote,
              matching: find.text('Write a comment for GitHub'),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, "
    "when a note is begun on the picker's line 44, "
    "then its card's head reads the line it notes on, then Note and Comment, in one row.",
    (tester) async {
      await startWithReview(tester, reviewWith(const []));
      await openReviewOnFile(tester, 'picker.dart');

      await ctrlClick(tester, line44);

      expect(headRowsOf(tester, _newNoteHead), [
        ['On “picker.dart 44”', 'Note', 'Comment'],
      ]);
    },
  );
}
