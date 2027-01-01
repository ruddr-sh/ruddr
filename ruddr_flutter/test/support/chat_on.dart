import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_on.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart' show ProjectPalette;
import 'package:ruddr_flutter/src/model/pull_request.dart'
    show IssueComment, IssueGlance;
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewGroup;
import 'package:ruddr_flutter/src/model/review_checks.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/chat_on_frame.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show railProvider;
import 'package:ruddr_flutter/src/shell/rest_card.dart' show RestCardRow;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/checks_ring.dart';

import 'app.dart';
import 'calls.dart' show containerOf;
import 'captures.dart' show setDesktopDrawingSize;
import 'fixtures.dart';
import 'motion.dart' show settle;
import 'painted_ring.dart' show PaintedRing, paintedRing;
import 'pages.dart' show FakePageWeb, doorTo, letPageSettle;
import 'phone.dart' show setWindowSize;
import 'review_named.dart' show TwinReviews;

// What a chat is on, on GitHub (S1027; A801; design page 161, *D · On the Code
// door*): harbor's Chart depths on the pull requests and the issues that page
// draws, all of them made up.

/// Chart depths, and what it and harbor's other chats are on, at [drawnAt].
abstract final class ChartDepths {
  /// When the page draws it.
  static final drawnAt = DateTime(2026, 11, 6, 9, 55);

  static const repository = 'harbor-dev/harbor';

  static Chat _chat(int id, String name, {ChatId? coordinator}) => Chat(
    id: ChatId(id),
    name: name,
    project: MadeUp.harbor.name,
    projectId: MadeUp.harbor.id,
    palette: MadeUp.harbor.palette,
    folder: MadeUp.harbor.folder,
    latest: 'The older charts are in #490.',
    latestAt: DateTime(2026, 11, 6, 9, 41),
    coordinator: coordinator,
    memberName: coordinator == null ? null : name,
    seed: 'on$id',
  );

  static final chat = _chat(161, 'Chart depths');
  static final oldCharts = _chat(162, 'Old charts');

  /// On nothing.
  static final legend = _chat(163, 'Map legend');

  /// Harbor map's team: its coordinator and a member.
  static final map = _chat(164, 'Harbor map');
  static final berths = _chat(165, 'berths', coordinator: map.id);

  /// In no project.
  static final fares = Chat(
    id: const ChatId(166),
    name: 'Ferry fares',
    project: '',
    palette: ProjectPalette.noProject,
    folder: '/home/you/fares',
    latest: 'The issue is harbor#498.',
    latestAt: DateTime(2026, 11, 6, 9, 41),
    seed: 'on166',
  );

  static final chats = [chat, oldCharts, legend, map, berths, fares];

  /// [passed] checks, [failed] that didn't, and [toGo] that still run.
  static PullChecks checks({int passed = 0, int failed = 0, int toGo = 0}) =>
      PullChecks(
        checks: passed + failed + toGo,
        failedChecks: failed,
        runningChecks: toGo,
        failingCheck: failed == 0 ? null : 'lint',
      );

  /// Harbor's pull request [number], [title], standing as [pull] says; what waits
  /// on you when it's [yours], and the one the door wears the ring of when it
  /// [leads]; with a review unless it has [none]. Of [repository], as [issue] is.
  static ChatPull pull(
    int number,
    String? title, {
    ReviewPull? pull,
    bool yours = false,
    bool leads = false,
    bool none = false,
    ChatId? member,
    List<ChatIssue> issues = const [],
    DateTime? endedAt,
    String repository = repository,
  }) => ChatPull(
    repository: repository,
    number: number,
    title: title,
    page: none ? null : PageId(9000 + number),
    pull: pull,
    waitsOnYou: yours,
    leads: leads,
    member: member,
    issues: issues,
    at: drawnAt.subtract(Duration(minutes: 1000 - number)),
    endedAt: endedAt,
  );

  static ChatIssue issue(
    int number,
    String? title, {
    bool? open = true,
    ChatId? on,
    bool openedHere = false,
    DateTime? endedAt,
    String repository = repository,
  }) => ChatIssue(
    repository: repository,
    number: number,
    title: title,
    open: open,
    onIt: on,
    openedHere: openedHere,
    at: drawnAt.subtract(Duration(minutes: 1000 - number)),
    endedAt: endedAt,
  );

  /// The issue that [older] closes.
  static final noDepth = issue(
    488,
    'Charts from before March show no depth',
    on: chat.id,
    openedHere: true,
  );

  /// Its draft, whose checks still run: 31 of 48 are done, unless [checks] says
  /// otherwise.
  static ChatPull older({PullChecks? checks}) => pull(
    490,
    'feat: Depths for charts from before March',
    pull: ReviewPull(
      state: PullState.draft,
      checks: checks ?? ChartDepths.checks(passed: 31, toGo: 17),
    ),
    leads: true,
    issues: [noDepth],
  );

  /// Its approved one, the one before.
  static ChatPull beside({bool leads = false}) => pull(
    476,
    'feat: Depths beside each `chart`',
    pull: ReviewPull(
      state: PullState.open,
      checks: checks(passed: 48),
      move: 'Approved · tvaldez',
      approved: true,
    ),
    leads: leads,
  );

  /// An issue it opened, which Old charts is on.
  static final feet = issue(
    497,
    'Depths in feet are rounded twice',
    on: oldCharts.id,
    openedHere: true,
  );

  /// All of it, as the page draws it.
  static final all = ChatOn(pulls: [older(), beside()], issues: [feet]);

  /// harbor with Chart depths on [on], every one of these unless given, and with
  /// [work] in its Code, none unless given; the review of each pull request that
  /// has one, and each issue, there to open; the review of each number [waits]
  /// names waiting on you for what it says.
  static FakeBackend backend({
    ChatOn? on,
    List<WorkRow> work = const [],
    Map<ChatId, ChatOn> others = const {},
    Map<int, WorkWaits> waits = const {},
  }) {
    final held = {chat.id: on ?? all, ...others};
    final pulls = [for (final on in held.values) ...on.pulls];
    final issues = [
      for (final on in held.values) ...[
        ...on.issues,
        for (final pull in on.pulls) ...pull.issues,
      ],
    ];
    final reviewed = [
      for (final pull in pulls)
        if (pull.page case final page?) (page, pull),
    ];
    final backend = FakeBackend(
      chats: chats,
      projects: [MadeUp.harborOnGitHub],
      threads: {chat.id: _talk},
      pages: [
        for (final (page, pull) in reviewed)
          _reviewRow(page, pull, waits: waits[pull.number]),
      ],
      pageViews: {
        for (final (page, _) in reviewed)
          page: AgentPageView(page: page, version: 0, file: ''),
      },
      reviews: {
        for (final (page, pull) in reviewed)
          page: TwinReviews.reviewOf(
            page,
            head: '74271bd0a1b2c3d4e5f60718293a4b5c6d7e8f90',
            url: 'https://github.com/$repository/pull/${pull.number}',
            title: pull.title,
          ),
      },
      pullOpens: {
        for (final pull in pulls)
          (MadeUp.harbor.id, pull.number): _reviewRow(
            PageId(9000 + pull.number),
            pull,
          ),
      },
      issues: {
        for (final issue in issues)
          (MadeUp.harbor.id, issue.number): IssueGlance(
            number: issue.number,
            title: issue.title ?? '',
            url: 'https://github.com/$repository/issues/${issue.number}',
            post: IssueComment(
              id: issue.number,
              login: 'tvaldez',
              at: issue.at,
              body: 'It shows on every chart.',
            ),
            login: 'harbor-owner',
          ),
      },
      work: {MadeUp.harbor.id: work},
    );
    held.forEach(backend.tellOn);
    return backend;
  }

  static AgentPage _reviewRow(PageId page, ChatPull pull, {WorkWaits? waits}) =>
      AgentPage(
        id: page,
        project: MadeUp.harbor.id,
        topic: 'pr-harbor-dev-harbor-${pull.number}',
        chat: pull.member ?? chat.id,
        file: '',
        latestVersion: 0,
        kind: PageKind.review,
        openedAt: pull.at,
        title: pull.title ?? '',
        reviewRepository: 'harbor',
        reviewPull: pull.number,
        waitsOnYou: waits,
        waitsOnYouSince: waits == null ? null : pull.at,
        notes: PageNotes.together,
      );

  /// Chart depths' own work in harbor's Code, waiting on you when it [waits].
  static WorkRow workRow({required bool waits}) => WorkRow(
    key: 'chat:${chat.id.value}',
    kind: WorkKind.chat,
    chat: chat.id,
    faces: [chat.id],
    folders: const [WorkFolder(name: 'harbor', branch: 'older-charts')],
    files: 5,
    added: 164,
    removed: 12,
    at: DateTime(2026, 11, 6, 9, 41),
    group: waits ? ReviewGroup.waitingOnYou : ReviewGroup.toReview,
    waits: waits ? WorkWaits.ask : null,
  );

  static final _talk = <ThreadItem>[
    YourMessage(
      id: 'm1',
      at: DateTime(2026, 11, 6, 9, 14),
      text: 'Yes, and open an issue for it first.',
    ),
    AgentMessage(
      id: 'm2',
      at: DateTime(2026, 11, 6, 9, 41),
      text:
          'The issue is #488. The older charts are in #490, a draft that closes '
          "it once it's merged.",
    ),
  ];
}

/// Starts the app on [backend] in a [window] so big, else a desktop drawing's,
/// with [chat] open, Chart depths unless given.
Future<void> startOnChat(
  WidgetTester tester,
  FakeBackend backend, {
  Chat? chat,
  Size? window,
  List<Override> overrides = const [],
}) async {
  if (window == null) {
    setDesktopDrawingSize(tester);
  } else {
    setWindowSize(tester, window);
  }
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(ChartDepths.drawnAt),
    overrides: [pageWebProvider.overrideWithValue(FakePageWeb()), ...overrides],
  );
  containerOf(tester).read(railProvider.notifier).showChats();
  await showChat(tester, (chat ?? ChartDepths.chat).id);
  await letPageSettle(tester);
}

/// The Code door of the chat in front, and what a screen reader hears of it.
Finder get theCodeDoor => doorTo(PanelKind.code).hitTestable();

/// The ring [holder] wears, as it's painted: how many of its checks passed, failed
/// and are to go; null for none.
PaintedRing? ringOn(WidgetTester tester, Finder holder) => paintedRing(
  tester,
  find.descendant(of: holder, matching: find.byType(ChecksRing)),
);

/// What the chat is on, under its Code door, while it shows, and what [finder]
/// finds in it.
Finder get onFrame => find.byType(ChatOnFrame);
Finder inFrame(Finder finder) => find.descendant(of: onFrame, matching: finder);

/// Rests [mouse], or one that comes for it, on the Code door for as long as what a
/// hover opens waits, and waits out what that opens.
Future<void> restOnCode(WidgetTester tester, {TestGesture? mouse}) async {
  await (mouse ?? await mouseIn(tester)).moveTo(tester.getCenter(theCodeDoor));
  await tester.pump();
  await tester.pump(Motion.hoverDelay);
  await letPageSettle(tester);
}

/// The row of the frame that says [words].
Finder frameRow(String words) => inFrame(
  find.ancestor(
    of: find.textContaining(words, findRichText: true),
    matching: find.byType(RestCardRow),
  ),
);

/// The frame as it reads, from the top: each row's words, and its heading.
List<String> frameReads(WidgetTester tester) => [
  for (final part in inFrame(
    find.byWidgetPredicate(
      (widget) =>
          widget is RestCardRow ||
          widget is Text && widget.data == 'Open issues',
    ),
  ).evaluate())
    if (part.widget case Text(:final data?))
      data
    else
      [
        for (final words
            in find
                .descendant(
                  of: find.byWidget(part.widget),
                  matching: find.byType(RichText),
                )
                .evaluate())
          (words.widget as RichText).text.toPlainText(),
      ].join(' / '),
];

/// Clicks what [finder] finds in the frame, and waits out what it opens.
Future<void> clickInFrame(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await letPageSettle(tester);
  await settle(tester);
}
