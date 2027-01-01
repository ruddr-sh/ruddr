import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart' show Divider;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/agent_card.dart' show RoleValue;
import 'package:ruddr_flutter/src/shell/ask_agent.dart';
import 'package:ruddr_flutter/src/shell/review_pane.dart';
import 'package:ruddr_flutter/src/shell/review_post.dart' show PhoneReviewFoot;
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/folding_row.dart' show FoldingRow;

import 'fixtures.dart';
import 'keys.dart' show findTip;
import 'motion.dart';
import 'pull_requests.dart';
import 'pull_review_fixtures.dart';
import 'review_fixtures.dart';
import 'templates.dart' show pickInRole;

// A PR's review opened from its row, yours alone until Ask an agent gives
// it to one of the project's chats or a new reviewer (github-prs/p3 A;
// github.md, *Pull requests, Collaborators*; design page 98 v8; A392):
// harbor's PR #5602, its review as the fixture's PR's reads, made up.

abstract final class HarborAsk {
  /// The PR whose row opens it.
  static final pull = HarborPulls.tideTables;

  /// Its review's page, no chat holding it: the fixture review's own, as
  /// its review is the fixture PR's.
  static const page = ReviewPage.id;

  /// Its review's row, as the server opens it from the PR's row (S567): in
  /// harbor, no chat's, its notes going together.
  static final row = AgentPage(
    id: page,
    project: MadeUp.harbor.id,
    topic: 'pr-harbor-dev-harbor-5602',
    chat: null,
    file: '',
    latestVersion: 0,
    kind: PageKind.review,
    openedAt: HarborPulls.drawnAt,
    notes: PageNotes.together,
    title: pull.title,
  );

  /// Its review: the fixture PR's change and conversation, as harbor's
  /// PR #5602's.
  static final review = ReviewPage.reviewOf(
    source: ReviewSource.pr,
    url: 'https://github.com/harbor-dev/harbor/pull/5602',
    title: pull.title,
    github: PullReview.githubOf(),
  );

  /// Its review with none of GitHub's threads on its lines: the fixture
  /// PR's change, as harbor's PR #5602's.
  static final reviewWithNoThreads = ReviewPage.reviewOf(
    source: ReviewSource.pr,
    url: 'https://github.com/harbor-dev/harbor/pull/5602',
    title: pull.title,
  );

  /// harbor's other chat, a coordinator's, beside Docs pass.
  static final releaseNotes = Chat(
    id: const ChatId(74),
    name: 'Release notes',
    project: MadeUp.harbor.name,
    projectId: MadeUp.harbor.id,
    palette: MadeUp.harbor.palette,
    folder: MadeUp.harbor.folder,
    latest: 'The 3.2 notes are in.',
    latestAt: DateTime(2026, 11, 6, 14, 12),
    seed: 'ab78',
  );

  /// Your note on the picker's lines 42 to 43, waiting to go with the ask.
  static final note = ReviewPage.note;

  /// The made-up projects' chats at rest, Release notes among harbor's,
  /// harbor's open PRs, and PR #5602's review, [review] when given, else
  /// [HarborAsk.review], which its row opens held by [heldBy], no chat
  /// unless given, its thread [thread], none of your notes in it unless
  /// given. PR [alsoFrom]'s row opens it too, when given, as another row's
  /// review. Its page is titled [title], when given, else as the PR is. The
  /// chat [archived], when given, is in the archive.
  static FakeBackend backend({
    List<PageEntry> thread = const [],
    ChatId? heldBy,
    Review? review,
    int? alsoFrom,
    String? title,
    ChatId? archived,
  }) => FakeBackend(
    chats: [
      for (final chat in [...MadeUp.chats, releaseNotes])
        chat.id == archived
            ? chat.copyWith(archivedAt: HarborPulls.drawnAt)
            : chat,
    ],
    projects: [MadeUp.atlas, MadeUp.harborOnGitHub, MadeUp.tide],
    pullRequests: {MadeUp.harbor.id: HarborPulls.all},
    pullOpens: {
      for (final number in [pull.number, ?alsoFrom])
        (MadeUp.harbor.id, number): row.heldBy(heldBy).copyWith(title: title),
    },
    reviews: {page: review ?? HarborAsk.review},
    pageViews: {
      page: AgentPageView(page: page, version: 0, file: '', thread: thread),
    },
    reviewFiles: {
      (page, ReviewPage.picker, CodeSide.head): ReviewPage.pickerAtHead,
    },
  );
}

/// The review that stands beside the lane.
Finder get pullReview => find.byType(ReviewPane);

/// Clicks PR [number]'s row, on its author's face, as an issue's badge on
/// it is its own click, and lets its review open beside the lane.
Future<void> openPullFromRow(WidgetTester tester, int number) async {
  await tester.tap(faceIn(prRow(number)));
  await settle(tester);
}

/// Ask an agent's sheet, while it shows.
Finder get askSheet => find.byType(AskAgentSheet);

/// What [finder] finds in Ask an agent's sheet.
Finder inAskSheet(Finder finder) =>
    find.descendant(of: askSheet, matching: finder);

/// How many lines run across Ask an agent's sheet under [words] in it.
int sheetLinesUnder(WidgetTester tester, String words) {
  final foot = tester.getRect(inAskSheet(find.text(words))).bottom;
  return inAskSheet(find.byType(Divider))
      .evaluate()
      .map((line) => tester.getRect(find.byWidget(line.widget)))
      .where((line) => line.top >= foot)
      .length;
}

/// Whether [words] in a field of Ask an agent's sheet read whole, on as many
/// lines as they take, none of them out of its room.
bool readsWhole(WidgetTester tester, String words) =>
    tester
        .state<EditableTextState>(inAskSheet(find.text(words)))
        .renderEditable
        .maxScrollExtent ==
    0;

/// The lane's scroll, by how far down it stands.
double laneScrolled(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: prsLane, matching: find.byType(Scrollable)).first,
    )
    .position
    .pixels;

/// Ask an agent in PR [number]'s hover: its words, or its icon alone where
/// the title needs their room (L712).
Finder askOnRow(int number) => find.descendant(
  of: prRow(number),
  matching: find.byWidgetPredicate(
    (widget) => switch (widget) {
      Button(:final label) ||
      IconButtonGhost(:final label) => label == 'Ask an agent',
      _ => false,
    },
  ),
);

/// Rests a mouse on PR [number]'s row, clicks Ask an agent in its hover,
/// and takes the mouse away, letting its sheet open.
Future<void> askFromRow(WidgetTester tester, int number) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(prRow(number)));
  await settle(tester);
  await tester.tap(askOnRow(number));
  await mouse.removePointer();
  await settle(tester);
}

/// The review's own tools: in its head on the desktop, at its foot on the
/// phone.
Finder get _reviewTools => find.descendant(
  of: pullReview,
  matching: find.byWidgetPredicate(
    (widget) => widget is FoldingRow || widget is PhoneReviewFoot,
  ),
);

/// Ask an agent among the review's own tools: its words, or its icon alone
/// where the panel is too narrow for them, as beside the lane, with how many
/// notes wait.
Finder get askInHead =>
    find.descendant(of: _reviewTools, matching: find.byType(AskAgentButton));

/// Clicks Ask an agent in the review's head, or its item in ⋯ where the head
/// has no room for its icon, letting its sheet open.
Future<void> askFromReview(WidgetTester tester) async {
  if (askInHead.evaluate().isEmpty) {
    await tester.tap(
      find.descendant(of: _reviewTools, matching: findTip('More')),
    );
    await settle(tester);
    await tester.tap(find.text('Ask an agent'));
  } else {
    await tester.tap(askInHead);
  }
  await settle(tester);
}

/// Clicks [words] in Ask an agent's sheet, and lets what it does end.
Future<void> clickInSheet(WidgetTester tester, String words) async {
  await tester.tap(inAskSheet(find.text(words)));
  await settle(tester);
}

/// Picks the role that reads [label], or No role, in the card of an ask's
/// sheet's New chat, which stands open: Ask an agent's or Start's.
Future<void> pickRoleInAsk(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byType(AskSheet),
      matching: find.byType(RoleValue),
    ),
  );
  await settle(tester);
  await pickInRole(tester, label);
}

/// What [chat], which [backend] started, runs as and on, as its row has them.
({String? role, AgentKind? agent, String? runsOn}) startedOn(
  FakeBackend backend,
  ChatId chat,
) {
  final started = backend.chats.firstWhere((each) => each.id == chat);
  return (
    role: started.role,
    agent: started.kind,
    runsOn: started.runsOn?.label,
  );
}
