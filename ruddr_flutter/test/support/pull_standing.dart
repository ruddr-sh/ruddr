import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart'
    show PageEntry, PageEntryKind;
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show ReviewGitHubThread, ReviewSource;
import 'package:ruddr_flutter/src/shell/find_field.dart' show FindField;
import 'package:ruddr_flutter/src/shell/pull_actions.dart';
import 'package:ruddr_flutter/src/widgets/github_face.dart' show GitHubFace;
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyph, GlyphData;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;

import 'chat_menu.dart' show inMenuToast;
import 'descendant.dart';
import 'pages.dart' show letPageSettle;
import 'pull_review_fixtures.dart';
import 'review_fixtures.dart' show ReviewPage;
import 'reviews.dart' show inReview;

// A pull request's own actions on GitHub (A787; review.md, *A pull request's
// own actions stand where each shows*; design page 156): its state's chip, its
// menu and Close's card, its reviewers and Ask for a review's card, for the
// desktop and the phone.

/// PR #212's review, standing on GitHub as [standing] says, you signed in there
/// as you-there, its [threads] on GitHub, tvaldez's alone unless given,
/// [thread] its page's thread, and its title its own unless given.
FakeBackend pullStands(
  PullStanding standing, {
  List<ReviewGitHubThread>? threads,
  List<PageEntry> thread = const [],
  String title = PullReview.title,
}) {
  final github = PullReview.githubOf(login: 'you-there', threads: threads);
  return PullReview.backend(github: github, thread: thread)..tellReview(
    ReviewPage.reviewOf(
      source: ReviewSource.pr,
      url: PullReview.url,
      title: title,
      github: github,
      state: ReviewPage.stateOf(),
    ).withPullStanding(standing),
  );
}

/// tvaldez's thread on the picker's lines 42 to 43, whether GitHub lets you
/// resolve it there, [canMove], and who [resolvedBy] there, nobody unless
/// given.
ReviewGitHubThread tvaldezThread({required bool canMove, String? resolvedBy}) =>
    ReviewGitHubThread(
      id: PullReview.thread.id,
      path: PullReview.thread.path,
      line: PullReview.thread.line,
      startLine: PullReview.thread.startLine,
      side: PullReview.thread.side,
      commit: PullReview.thread.commit,
      comments: PullReview.thread.comments,
      canMove: canMove,
      resolved: resolvedBy != null,
      resolvedBy: resolvedBy,
    );

/// A page's thread with tvaldez's thread resolved here alone, as ✓ did before
/// A787: your note begun in it with no words, and its resolve, both after
/// tvaldez's comment.
final resolvedHere = [
  PageEntry(
    kind: PageEntryKind.note,
    at: DateTime(2026, 11, 23, 11),
    id: 'n4',
    note: 'n4',
    words: '',
    path: '${ReviewPage.picker}:42-43',
    github: PullReview.thread.id,
  ),
  PageEntry(
    kind: PageEntryKind.resolve,
    at: DateTime(2026, 11, 23, 11, 1),
    note: 'n4',
    upTo: 4,
    byYou: true,
  ),
];

/// What a review whose page is on show says of its state on GitHub: its chip,
/// and the words of it.
Finder get pullChip => inReview(find.byType(PullStateChip));
String chipReads(WidgetTester tester) => tester
    .widget<PullStateMark>(
      descendant(of: pullChip, matching: find.byType(PullStateMark)),
    )
    .state
    .label;

/// Whether [words], in what [within] finds, are drawn whole, none cut off.
bool drawnWhole(WidgetTester tester, String words, {required Finder within}) {
  final line = tester.renderObject<RenderBox>(
    find.descendant(
      of: descendant(of: within, matching: find.textContaining(words)),
      matching: find.byType(RichText),
    ),
  );
  return line.size.width >= line.getMaxIntrinsicWidth(double.infinity).floor();
}

/// Presses the chip, which opens what you can do to it.
Future<void> openStateMenu(WidgetTester tester) async {
  await tester.tap(pullChip);
  await letPageSettle(tester);
}

/// The menu on show, a state's or a row's, and what it reads, line by line.
Finder get pullMenu => find.byType(MenuPanel);
List<String> menuReads(WidgetTester tester) => _wordsIn(tester, pullMenu);

/// Presses [label] in the menu on show, and lets it go and the card it opens
/// come in its place.
Future<void> pickInMenu(WidgetTester tester, String label) async {
  await tester.tap(descendant(of: pullMenu, matching: find.text(label)));
  await letPageSettle(tester);
  await letPageSettle(tester);
}

/// Close's card, and what [finder] finds in it.
Finder get closeCard => find.byType(PullCloseCard);
Finder inCloseCard(Finder finder) =>
    descendant(of: closeCard, matching: finder);

/// Writes [word] in Close's card.
Future<void> writeWord(WidgetTester tester, String word) async {
  await tester.enterText(inCloseCard(find.byType(EditableText)), word);
  await letPageSettle(tester);
}

/// The word Close's card holds.
String wordKept(WidgetTester tester) => tester
    .widget<EditableText>(inCloseCard(find.byType(EditableText)))
    .controller
    .text;

/// Presses [label], Cancel or Close, in Close's card.
Future<void> pressInCloseCard(WidgetTester tester, String label) async {
  await tester.tap(inCloseCard(find.text(label)));
  await letPageSettle(tester);
}

/// Each reviewer whose face shows in what [within] finds, in order: who, and
/// the mark at its corner, a glyph, or none for a dot and for a ring, each told
/// from the other by whether its review is still [asked] for.
List<({String name, bool asked, GlyphData? mark})> facesIn(
  WidgetTester tester,
  Finder within,
) => [
  for (final face in descendant(
    of: within,
    matching: find.byType(ReviewerFace),
  ).evaluate())
    (
      name: (face.widget as ReviewerFace).reviewer.name,
      asked: (face.widget as ReviewerFace).reviewer.asked,
      mark: tester
          .widgetList<Glyph>(
            find.descendant(of: itself(face), matching: find.byType(Glyph)),
          )
          .firstOrNull
          ?.data,
    ),
];

/// A review's reviewers and Ask for a review, where they stand.
Finder get reviewersShown => inReview(find.byType(PullReviewers));

/// Presses Ask for a review at its reviewers' end, and lets its card come.
Future<void> openAsk(WidgetTester tester) async {
  await tester.tap(
    descendant(
      of: reviewersShown,
      matching: find.bySemanticsLabel(PullReviewers.askLabel),
    ),
  );
  await letPageSettle(tester);
}

/// Ask for a review's card, what [finder] finds in it, and what it reads, line
/// by line: its field, its faces' initials and the room kept for whom GitHub
/// suggests left out.
Finder get askCard => find.byType(PullAskCard);
Finder inAskCard(Finder finder) => descendant(of: askCard, matching: finder);
List<String> askReads(WidgetTester tester) => _wordsIn(tester, askCard);

/// Writes [words] in the card's Find, and waits until GitHub was asked and its
/// answer stands.
Future<void> findPeople(WidgetTester tester, String words) async {
  await tester.enterText(inAskCard(find.byType(EditableText)), words);
  await letPageSettle(tester);
  await letPageSettle(tester);
}

/// Presses [name]'s row in the card, which ticks it, or takes its tick away: by the
/// row's own words, as its Find may read the same.
Future<void> tick(WidgetTester tester, String name) async {
  await tester.tap(
    inAskCard(
      find.byWidgetPredicate((widget) => widget is Text && widget.data == name),
    ),
  );
  await letPageSettle(tester);
}

/// Presses the button reading [label] in the card.
Future<void> pressInAskCard(WidgetTester tester, String label) async {
  await tester.tap(inAskCard(find.text(label)));
  await letPageSettle(tester);
}

/// What the toast of words reads: its head, the line under it, its button.
List<String> toastReads(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(inMenuToast(find.byType(Text))))
    text.data ?? '',
];

/// The words of [within], in reading order: none out of sight, and no face's
/// initials.
List<String> _wordsIn(WidgetTester tester, Finder within) => [
  for (final text in descendant(
    of: within,
    matching: find.byType(Text),
  ).evaluate())
    if (!_isApart(text)) (text.widget as Text).data ?? '',
];

bool _isApart(Element text) {
  var apart = false;
  text.visitAncestorElements((above) {
    apart = switch (above.widget) {
      GitHubFace() || FindField() => true,
      Visibility(:final visible) => !visible,
      _ => false,
    };
    return !apart && above.widget is! MenuPanel && above.widget is! PullAskCard;
  });
  return apart;
}
