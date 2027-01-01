import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/review_arrival.dart';
import 'package:ruddr_flutter/src/shell/review_pane.dart';
import 'package:ruddr_flutter/src/shell/review_state.dart' show ReviewKey;
import 'package:ruddr_flutter/src/shell/review_steps.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart' show TabFaced, Tabs;
import 'package:ruddr_flutter/src/widgets/said_aloud.dart' show SaidAloud;
import 'package:ruddr_flutter/src/widgets/turning.dart' show TurningRing;
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart'
    show GlideScrollView;

import 'app.dart' show deliver;
import 'keys.dart' show shownTip;
import 'project_terminals.dart' show waitOutMotion;
import 'pull_asks.dart';
import 'pull_requests.dart' show faceIn, prRow;
import 'reviews.dart' show keysReadIn;

// A review as it comes, step by step (S875; A662; github.md, *Its steps stand
// in its list*; design page 138), PR #5602's unless a test names another: what
// its server tells of it before its files are in, and how its steps read.

/// A server that tells steps, harbor's PRs on it unless given another, review
/// [page] held until [comes] lets it in. Made in the test's own body, whose
/// pumps move it.
final class ComingReview {
  ComingReview({FakeBackend? backend, this.page = HarborAsk.page})
    : backend =
          backend ??
          HarborAsk.backend(review: HarborAsk.review.withChecks(checks)) {
    this.backend
      ..tellsReviewSteps = true
      ..reviewsHeld = _files.future;
  }

  /// The checks GitHub gives of it, all passed.
  static const checks = ReviewChecks(head: 'c2c2c2c', checks: 480);

  final FakeBackend backend;
  final PageId page;
  var _files = Completer<void>();
  var _arrival = const ReviewArrival();

  /// Its server says [said] of it, over what it said before.
  void tells({
    ReviewComing? coming,
    ReviewGitHub? github,
    ReviewChecks? checks,
  }) => backend.tellReviewArrival(
    page,
    _arrival = ReviewArrival(
      coming: coming ?? _arrival.coming,
      github: github ?? _arrival.github,
      checks: checks ?? _arrival.checks,
    ),
  );

  /// GitHub's conversation and checks of it come: two people's words, and 480
  /// checks passed.
  void talks() => tells(github: HarborAsk.review.github, checks: checks);

  /// Its files come.
  void comes() => _files.complete();

  /// The next reading of it is held as the first was, until [comes].
  void comesAgain() {
    _files = Completer();
    backend.reviewsHeld = _files.future;
  }

  /// Its reading fails with [error], and the next one is held as this one was.
  void fails(Object error) {
    comesAgain();
    backend.failReview(page, error);
  }
}

/// A fetch of PR #5602's code that git counts at [received] of 2,918 objects.
ReviewComing fetched(int received) =>
    ReviewComing(ReviewComingStep.fetch, received: received, objects: 2918);

/// PR #5602's seven packages, [prepared] of them so far.
ReviewComing packagesAt(int prepared) =>
    ReviewComing(ReviewComingStep.packages, prepared: prepared, packages: 7);

/// How wide design page 138's `#open` draws the panel, which holds a review's
/// list beside its conversation.
const besidePanel = 965.0;

/// [review] as design page 138 draws it after three seconds, from the click
/// [openComing] made: its conversation and checks in within the first, git at
/// 1,240 of 2,918 objects.
Future<void> comeAsDrawn(WidgetTester tester, ComingReview review) async {
  review.tells(coming: fetched(200));
  await after(tester, const Duration(milliseconds: 600));
  review.talks();
  await after(tester, const Duration(seconds: 2));
  review.tells(coming: fetched(1240));
  await waitOutMotion(tester);
}

/// PR #5602's seven packages, all tried, those of [why] not prepared, each by
/// its folder's path with why.
ReviewComing packagesFailed(Map<String, String> why) => ReviewComing(
  ReviewComingStep.ready,
  prepared: 7,
  packages: 7,
  failed: [...why.keys],
  whyFailed: why,
);

/// The folder PR #5602's packages are prepared in couldn't be made, for [why].
ReviewComing folderFailed(String why) =>
    ReviewComing(ReviewComingStep.ready, whyNoFolder: why);

/// PR #5602's seven packages, none prepared, as pallas-o wrote it, whose code
/// waits for your word (S961).
const packagesWait = ReviewComing(
  ReviewComingStep.ready,
  packages: 7,
  waitsFor: 'pallas-o',
);

/// The review in the panel, at the click or since.
Finder get reviewOpened => find.byWidgetPredicate(
  (widget) => widget is PullOpening || widget is ReviewPane,
);

/// What [finder] finds in it.
Finder inOpened(Finder finder) =>
    find.descendant(of: reviewOpened, matching: finder);

/// Clicks PR #5602's row beside whose lane its review opens, and lets what
/// that moves end: its steps' marks turn on, as long as they go.
Future<void> openComing(WidgetTester tester) async {
  await tester.tap(faceIn(prRow(5602)));
  await waitOutMotion(tester);
}

/// What the keys over its list read, at the click or since ([reviewKeysRead]).
List<String> openedKeys(WidgetTester tester) =>
    keysReadIn(tester, reviewOpened);

/// The key [name] over its list.
Finder openedKey(String name) => inOpened(
  find.byWidgetPredicate((widget) => widget is TabFaced && widget.name == name),
);

/// Presses the key [name] over its list, and lets what that moves end.
Future<void> pressOpenedKey(WidgetTester tester, String name) async {
  await tester.tap(openedKey(name));
  await waitOutMotion(tester);
}

/// What its list shows: the key it's on, and whether its Conversation's row, its
/// steps, and Find a check stand in it.
({String key, bool conversation, bool steps, bool find}) openedList(
  WidgetTester tester,
) {
  final keys = inOpened(find.byType(Tabs<ReviewKey>));
  final list = find
      .ancestor(of: keys, matching: find.byType(GlideScrollView))
      .first;
  bool holds(Finder finder) =>
      find.descendant(of: list, matching: finder).evaluate().isNotEmpty;
  return (
    key: tester.widget<Tabs<ReviewKey>>(keys).chosen.label,
    conversation: holds(find.text('Conversation')),
    steps: holds(find.byType(ReviewSteps)),
    find: inOpened(find.text('Find a check')).evaluate().isNotEmpty,
  );
}

/// Its steps, wherever they stand.
Finder get reviewSteps => find.byType(ReviewSteps);

/// Each of its steps as a screen reader reads it: its name, where it stands,
/// and what it counts. None while they don't stand.
List<String> stepsSay(WidgetTester tester) => [
  for (final semantics in tester.widgetList<Semantics>(
    find.descendant(
      of: reviewSteps,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            ReviewStep.values.any(
              (step) =>
                  widget.properties.label?.startsWith('${step.name}, ') ??
                  false,
            ),
      ),
    ),
  ))
    semantics.properties.label!,
];

/// Whether its steps are in sight, whole or on their way in.
bool stepsStand(WidgetTester tester) => stepsSeen(tester) > 0;

/// How much of its steps is seen, as they fade in or out: 1 for whole, 0 for
/// none of them.
double stepsSeen(WidgetTester tester) => switch (tester
    .widgetList<Opacity>(
      find.descendant(of: reviewSteps, matching: find.byType(Opacity)),
    )
    .firstOrNull) {
  // What fades them in as a whole, over their own marks'.
  final whole? => whole.opacity,
  null => 0,
};

/// The line its packages go on in, at its list's foot, by its words; null
/// while there's none.
String? packagesSay(WidgetTester tester) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byType(ReviewPackagesLine),
        matching: find.byType(Text),
      ),
    )
    .map((text) => text.data)
    .nonNulls
    .firstOrNull;

/// What that line draws cut short, in its width or its height: nothing where it
/// reads whole.
List<String> packagesCut(WidgetTester tester) => [
  for (final words in tester.renderObjectList<RenderParagraph>(
    find.descendant(
      of: find.byType(ReviewPackagesLine),
      matching: find.byType(RichText),
    ),
  ))
    if (words.didExceedMaxLines ||
        words.size.height < words.getMaxIntrinsicHeight(words.size.width))
      words.text.toPlainText(),
];

/// Try again, at the end of that line.
Finder get packagesAgain => find.descendant(
  of: find.byType(ReviewPackagesLine),
  matching: find.text('Try again'),
);

/// Turn on, at the end of that line while they wait for your word.
Finder get packagesTurnOn => find.descendant(
  of: find.byType(ReviewPackagesLine),
  matching: find.text('Turn on'),
);

/// The lines the tip on show says; none while there's none.
List<String> tipSays(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: shownTip, matching: find.byType(Text)),
  ))
    ...(text.textSpan?.toPlainText() ?? text.data!).split('\n'),
];

/// What a screen reader was told last of its steps; null for nothing yet.
String? stepsSaid(WidgetTester tester) => tester
    .widgetList<SaidAloud>(
      find.descendant(
        of: find.byType(ReviewStepsSaid),
        matching: find.byType(SaidAloud),
      ),
    )
    .map((said) => said.words)
    .nonNulls
    .firstOrNull;

/// Lets [time] go by, and what it changes be drawn.
Future<void> after(WidgetTester tester, Duration time) async {
  await tester.pump(time);
  await deliver(tester);
}

/// Lets what its server just gave reach the window, and what that moves end.
Future<void> letCome(WidgetTester tester) async {
  await deliver(tester);
  await waitOutMotion(tester);
}

/// Whether the ring of any of its steps turns.
bool stepsTurn(WidgetTester tester) => tester
    .widgetList<TurningRing>(
      find.descendant(of: reviewSteps, matching: find.byType(TurningRing)),
    )
    .any((ring) => ring.turning);

/// Every word its steps show, in their order, their times among them.
List<String> stepsRead(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: reviewSteps, matching: find.byType(Text)),
  ))
    ?text.data,
];

/// Its server goes out of reach, and the window hears it.
Future<void> loseReach(WidgetTester tester, ComingReview review) async {
  review.backend.loseServer(after: const Duration(minutes: 1));
  await waitOutMotion(tester);
}

/// Its server answers again.
Future<void> regainReach(WidgetTester tester, ComingReview review) async {
  review.backend.reachServer();
  await waitOutMotion(tester);
}
