import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show chatsProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_on.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart'
    show IssueComment, IssueGlance;
import 'package:ruddr_flutter/src/model/pull_standing.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart' show UnitStatus;
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/project_work.dart'
    show ProjectWork, WorkRowTile;
import 'package:ruddr_flutter/src/shell/work_mark.dart';
import 'package:ruddr_flutter/src/widgets/checks_ring.dart';

import 'app.dart';
import 'calls.dart' show containerOf;
import 'captures.dart' show setDesktopDrawingSize;
import 'fixtures.dart';
import 'pages.dart' show FakePageWeb;
import 'painted_ring.dart';
import 'phone.dart' show setPhoneDrawingSize, setWindowSize;
import 'review_named.dart' show TwinReviews;

// harbor's Code as design page 161 draws it (*D's list, in Code*; A800): Tide
// tables, which works alone, and Harbor map, which leads a team. Every name and
// number in it is made up.

/// The chats of harbor, and what makes a row of its Code.
abstract final class HarborCode {
  /// When the page draws it, on Thursday, 19 November.
  static final now = DateTime(2026, 11, 19, 14);

  static const repository = 'harbor-dev/harbor';

  static Chat _chat(int id, String name, {ChatId? coordinator}) => Chat(
    id: ChatId(id),
    name: name,
    project: MadeUp.harbor.name,
    projectId: MadeUp.harbor.id,
    palette: MadeUp.harbor.palette,
    folder: MadeUp.harbor.folder,
    agentId: 't$id',
    latest: 'The checks run.',
    latestAt: DateTime(2026, 11, 19, 13, 55),
    coordinator: coordinator,
    memberName: coordinator == null ? null : name,
    seed: 'code$id',
  );

  static final tides = _chat(171, 'Tide tables');

  /// Its team: its coordinator, and its members.
  static final map = _chat(172, 'Harbor map');
  static final berths = _chat(173, 'berths', coordinator: map.id);
  static final builder = _chat(174, 'map-builder', coordinator: map.id);
  static final depths = _chat(175, 'depths', coordinator: map.id);

  static final chats = [tides, map, berths, builder, depths];

  /// The row of [chat]'s review of pull request [number] of [of], harbor's own
  /// repository unless given, titled [title], which stands as [pull] says and
  /// closes [closes]; [member]'s, in its coordinator's chat, where given.
  static WorkRow pull(
    int number,
    String title, {
    String of = repository,
    required Chat chat,
    Chat? member,
    required ReviewPull? pull,
    List<WorkIssue>? closes = const [],
    ReviewSize size = (files: 1, added: 12, removed: 3),
    ReviewGroup group = ReviewGroup.toReview,
    WorkWaits? waits,
    DateTime? at,
  }) => WorkRow(
    key: 'pr:$number',
    kind: WorkKind.pr,
    chat: chat.id,
    page: PageId(number),
    faces: [chat.id],
    folders: [WorkFolder(name: of, branch: 'work-$number')],
    title: title,
    files: size.files,
    added: size.added,
    removed: size.removed,
    at: at ?? now,
    group: group,
    waits: waits,
    pull: pull,
    closes: closes,
    member: member?.id,
  );

  /// Harbor map's team's own row, of [units] units in all, the ones on it being
  /// [shown].
  static WorkRow team({
    required List<WorkUnit> shown,
    required int units,
    int? inFlight,
    int? landedToday,
  }) => WorkRow(
    key: 'team:${map.id.value}',
    kind: WorkKind.team,
    chat: map.id,
    page: const PageId(700),
    faces: [map.id, builder.id],
    folders: const [WorkFolder(name: 'harbor', branch: 'map')],
    units: [for (var unit = 1; unit <= units; unit++) 'U$unit'],
    inFlight: inFlight,
    landedToday: landedToday,
    files: 61,
    added: 3100,
    removed: 240,
    at: now,
    group: ReviewGroup.toReview,
    closes: const [],
    unitRows: shown,
    moreUnits: units - shown.length,
  );

  /// harbor's issue [number], which a chat has been on since [at].
  static ChatIssue issue(
    int number,
    String? title, {
    bool? open = true,
    Chat? on,
    bool openedHere = false,
    bool linked = false,
    required DateTime at,
    DateTime? endedAt,
  }) => ChatIssue(
    repository: repository,
    number: number,
    title: title,
    open: open,
    onIt: on?.id,
    openedHere: openedHere,
    linked: linked,
    at: at,
    endedAt: endedAt,
  );

  /// harbor's pull request [number], which a chat is on, with no review yet.
  static ChatPull linkedPull(
    int number,
    String? title, {
    required ReviewPull? pull,
    bool waitsOnYou = false,
    bool linked = true,
    PageId? page,
    List<ChatIssue> issues = const [],
    required DateTime at,
  }) => ChatPull(
    repository: repository,
    number: number,
    title: title,
    page: page,
    pull: pull,
    waitsOnYou: waitsOnYou,
    linked: linked,
    issues: issues,
    at: at,
  );

  /// harbor with [rows] in its Code, its [chats], and each of [on] on what it says: each
  /// row's review and each issue there to open, and a review to come for each pull
  /// request with none.
  static FakeBackend backend({
    List<WorkRow> rows = const [],
    Map<Chat, ChatOn> on = const {},
    List<Chat>? chats,
  }) {
    final pulls = [
      for (final row in rows)
        if (row.kind == WorkKind.pr)
          if (row.page case final page?)
            (page: page, number: page.value, title: row.title, chat: row.chat),
    ];
    final issues = {
      for (final row in rows)
        for (final issue in row.closes ?? const <WorkIssue>[])
          issue.number: issue.title,
      for (final on in on.values) ...{
        for (final issue in on.issues) issue.number: issue.title,
        for (final pull in on.pulls)
          for (final issue in pull.issues) issue.number: issue.title,
      },
    };
    final unheld = [
      for (final MapEntry(key: chat, value: on) in on.entries)
        for (final pull in on.pulls)
          if (pull.page == null)
            (
              page: PageId(pull.number),
              number: pull.number,
              title: pull.title,
              chat: chat.id,
            ),
    ];
    final backend = FakeBackend(
      chats: chats ?? HarborCode.chats,
      projects: [MadeUp.harborOnGitHub],
      pages: [for (final pull in pulls) _listed(pull)],
      pageViews: {
        for (final pull in pulls)
          pull.page: AgentPageView(page: pull.page, version: 0, file: ''),
      },
      reviews: {
        for (final pull in [...pulls, ...unheld])
          pull.page: TwinReviews.reviewOf(
            pull.page,
            head: TwinReviews.harborHead,
            url: 'https://github.com/$repository/pull/${pull.number}',
            title: pull.title,
          ),
      },
      pullOpens: {
        for (final pull in unheld)
          (MadeUp.harbor.id, pull.number): _listed(pull),
      },
      issues: {
        for (final MapEntry(key: number, value: title) in issues.entries)
          (MadeUp.harbor.id, number): IssueGlance(
            number: number,
            title: title ?? '',
            url: 'https://github.com/$repository/issues/$number',
            post: IssueComment(
              id: number,
              login: 'tvaldez',
              at: DateTime(2026, 11, 18),
              body: 'It shows on every chart.',
            ),
            login: 'harbor-owner',
          ),
      },
      work: {MadeUp.harbor.id: rows},
    );
    on.forEach((chat, on) => backend.tellOn(chat.id, on));
    return backend;
  }

  /// The page of a review of harbor's, as its server lists it.
  static AgentPage _listed(
    ({PageId page, int number, String? title, ChatId chat}) pull,
  ) => AgentPage(
    id: pull.page,
    project: MadeUp.harbor.id,
    topic: 'pr-harbor-${pull.number}',
    chat: pull.chat,
    file: '',
    latestVersion: 0,
    kind: PageKind.review,
    openedAt: DateTime(2026, 11, 18),
    title: pull.title ?? '',
    reviewRepository: 'harbor',
    reviewPull: pull.number,
    notes: PageNotes.together,
  );
}

/// How a review's pull request stands on GitHub, by its checks: [passed], [failed]
/// and those [toGo].
ReviewPull pullOf(
  PullState state, {
  int passed = 0,
  int failed = 0,
  int toGo = 0,
  String? move,
  bool yours = false,
  bool approved = false,
}) => ReviewPull(
  state: state,
  checks: passed + failed + toGo == 0
      ? null
      : PullChecks(
          checks: passed + failed + toGo,
          failedChecks: failed,
          runningChecks: toGo,
          failingCheck: failed == 0 ? null : 'lint',
        ),
  move: move,
  yourMove: yours,
  approved: approved,
);

/// Page 161's *The face in its ring*: Tide tables' own Code.
abstract final class TidesCode {
  static final rows = [
    HarborCode.pull(
      479,
      'docs: `wasm` in Safari',
      chat: HarborCode.tides,
      pull: pullOf(
        PullState.open,
        passed: 45,
        failed: 3,
        move: 'Changes requested',
        yours: true,
      ),
      closes: const [
        WorkIssue(
          number: 472,
          title: 'Safari shows no tides at all',
          open: true,
        ),
      ],
      group: ReviewGroup.waitingOnYou,
      waits: WorkWaits.answer,
      at: DateTime(2026, 11, 19, 9, 12),
    ),
    WorkRow(
      key: 'chat:${HarborCode.tides.id.value}',
      kind: WorkKind.chat,
      chat: HarborCode.tides.id,
      faces: [HarborCode.tides.id],
      folders: const [
        WorkFolder(name: 'harbor', branch: 'main', uncommitted: true),
      ],
      files: 2,
      added: 14,
      removed: 3,
      at: DateTime(2026, 11, 19, 13, 55),
      group: ReviewGroup.toReview,
      closes: const [],
    ),
    WorkRow(
      key: 'branch:700',
      kind: WorkKind.branch,
      chat: HarborCode.tides.id,
      page: const PageId(701),
      faces: [HarborCode.tides.id],
      folders: const [WorkFolder(name: 'harbor', branch: 'feat/tide-alarms')],
      files: 4,
      added: 96,
      removed: 8,
      at: DateTime(2026, 11, 19, 13, 42),
      group: ReviewGroup.toReview,
      closes: const [],
    ),
    HarborCode.pull(
      481,
      'feat: A week of tides with no network',
      chat: HarborCode.tides,
      pull: pullOf(PullState.draft, passed: 31, toGo: 17, move: 'No reviewer'),
      closes: const [
        WorkIssue(number: 468, title: 'No tides without a signal', open: true),
      ],
      size: (files: 14, added: 530, removed: 71),
      at: DateTime(2026, 11, 19, 13, 30),
    ),
    HarborCode.pull(
      476,
      'feat: Depths beside each `chart`',
      chat: HarborCode.tides,
      pull: pullOf(
        PullState.open,
        passed: 48,
        move: 'Approved · tvaldez',
        approved: true,
      ),
      size: (files: 9, added: 412, removed: 96),
      group: ReviewGroup.reviewed,
      at: DateTime(2026, 11, 18, 16),
    ),
    HarborCode.pull(
      470,
      'fix: Read a tide table with an hour missing',
      chat: HarborCode.tides,
      pull: pullOf(PullState.merged),
      size: (files: 6, added: 218, removed: 48),
      group: ReviewGroup.reviewed,
      at: DateTime(2026, 11, 16, 11),
    ),
  ];

  static final on = ChatOn(
    issues: [
      HarborCode.issue(
        484,
        'Tide times ignore summer time',
        openedHere: true,
        at: DateTime(2026, 11, 19, 13, 48),
      ),
      HarborCode.issue(
        477,
        'Two berths share one number',
        on: HarborCode.map,
        at: DateTime(2026, 11, 18, 17),
      ),
    ],
  );

  static FakeBackend backend() =>
      HarborCode.backend(rows: rows, on: {HarborCode.tides: on});
}

/// Page 161's *With a team, in units*: Harbor map's own Code.
abstract final class MapCode {
  static final units = [
    WorkUnit(
      name: 'A110',
      title: 'The map keeps its place',
      member: HarborCode.builder.id,
      status: UnitStatus.review,
    ),
    WorkUnit(
      name: 'S125',
      title: 'Depths come with their chart',
      member: HarborCode.depths.id,
      status: UnitStatus.passed,
      checks: const PullChecks(checks: 48, runningChecks: 17),
    ),
    WorkUnit(
      name: 'L167',
      title: 'Words for an empty map',
      member: HarborCode.berths.id,
      status: UnitStatus.passed,
    ),
  ];

  static final rows = [
    HarborCode.pull(
      493,
      'fix: Two boats can’t share a berth',
      chat: HarborCode.map,
      member: HarborCode.berths,
      pull: pullOf(
        PullState.open,
        passed: 45,
        failed: 3,
        move: 'Changes requested',
        yours: true,
      ),
      closes: const [
        WorkIssue(
          number: 477,
          title: 'Two berths share one number',
          open: true,
        ),
      ],
      size: (files: 4, added: 61, removed: 12),
      group: ReviewGroup.waitingOnYou,
      at: DateTime(2026, 11, 19, 11, 52),
    ),
    HarborCode.team(shown: units, units: 5, inFlight: 62, landedToday: 145),
    HarborCode.pull(
      485,
      'feat: Zoom keeps the harbor in sight',
      chat: HarborCode.map,
      member: HarborCode.builder,
      pull: pullOf(
        PullState.open,
        passed: 48,
        move: 'Approved · tvaldez',
        approved: true,
      ),
      size: (files: 9, added: 412, removed: 96),
      group: ReviewGroup.reviewed,
      at: DateTime(2026, 11, 18, 16),
    ),
    HarborCode.pull(
      461,
      'feat: The harbor from above',
      chat: HarborCode.map,
      member: HarborCode.builder,
      pull: pullOf(PullState.merged),
      group: ReviewGroup.reviewed,
      at: DateTime(2026, 11, 16, 11),
    ),
  ];

  static final on = ChatOn(
    issues: [
      HarborCode.issue(
        497,
        'Depths in feet are rounded twice',
        on: HarborCode.depths,
        at: DateTime(2026, 11, 19, 9, 52),
      ),
      HarborCode.issue(
        499,
        'The legend shows no unit',
        openedHere: true,
        at: DateTime(2026, 11, 19, 9, 40),
      ),
    ],
  );

  static FakeBackend backend() =>
      HarborCode.backend(rows: rows, on: {HarborCode.map: on});
}

/// Starts the app as a desktop drawing on [backend], in a window [size] when
/// given, at [HarborCode.now], with harbor open on its Overview.
Future<void> startOnHarbor(
  WidgetTester tester,
  FakeBackend backend, {
  Size? size,
}) async {
  if (size == null) {
    setDesktopDrawingSize(tester);
  } else {
    setWindowSize(tester, size);
  }
  await _start(tester, backend);
  await showProject(tester, MadeUp.harbor.id);
}

/// A desktop window as wide as a drawing, and tall enough for every row of Tide
/// tables' work, or of Harbor map's, to stand in it at once.
const wholeWork = Size(1280, 960);

/// Starts the app on the phone, at its drawing's size, as [startOnHarbor] does.
Future<void> startOnHarborPhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  setPhoneDrawingSize(tester);
  await _start(tester, backend);
  await showProject(tester, MadeUp.harbor.id, page: null);
}

Future<void> _start(WidgetTester tester, FakeBackend backend) => pumpApp(
  tester,
  backend: backend,
  clock: drawingClock(HarborCode.now),
  overrides: [pageWebProvider.overrideWithValue(FakePageWeb())],
);

/// The row of Work that says [words], and what [finder] finds in it.
Finder rowSaying(String words) => find.ancestor(
  of: find.descendant(
    of: find.byType(ProjectWork),
    matching: find.textContaining(words),
  ),
  matching: find.byType(WorkRowTile),
);
Finder inRow(String words, Finder finder) =>
    find.descendant(of: rowSaying(words), matching: finder);

/// How many checks passed, failed and are to go, as a ring paints them; null where
/// none is painted.
typedef Ring = PaintedRing?;

/// What leads the row of Work that says [words]: whose [face] it wears, by the
/// chat's name, null for none; the [ring] of its checks; and what [isA] at its
/// corner.
({String? face, Ring ring, WorkIs? isA}) markOf(
  WidgetTester tester,
  String words,
) {
  final mark = inRow(
    words,
    find.byWidgetPredicate(
      (widget) => widget is WorkMark && widget.size != WorkMarkSize.ofUnit,
    ),
  );
  return _read(tester, tester.widget<WorkMark>(mark), mark);
}

/// Each unit that hangs from the row that says [words]: its words, whose face it
/// wears, and the ring of its checks.
List<({String says, String? face, Ring ring})> unitsOf(
  WidgetTester tester,
  String words,
) {
  final hung = inRow(words, find.byType(HangsUnder));
  return [
    for (var i = 0; i < hung.evaluate().length; i++)
      if (find.descendant(of: hung.at(i), matching: find.byType(WorkMark))
          case final mark)
        if (mark.evaluate().isEmpty)
          (says: _saidIn(tester, hung.at(i)), face: null, ring: null)
        else
          switch (_read(tester, tester.widget<WorkMark>(mark), mark)) {
            (:final face, :final ring, isA: _) => (
              says: _saidIn(tester, hung.at(i)),
              face: face,
              ring: ring,
            ),
          },
  ];
}

/// The faces of the team's own row that says [words], by their chats' names, and
/// what [isA] at their corner.
({String faces, WorkIs? isA}) teamMarkOf(WidgetTester tester, String words) {
  final mark = tester.widget<TeamMark>(inRow(words, find.byType(TeamMark)));
  return (
    faces: [for (final chat in mark.faces) chat.name].join(' '),
    isA: mark.isA,
  );
}

/// What each thing that hangs from the row that says [words] says.
List<String> hungFrom(WidgetTester tester, String words) => [
  for (final unit in unitsOf(tester, words)) unit.says,
];

String _saidIn(WidgetTester tester, Finder finder) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: finder, matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
].join(' / ');

({String? face, Ring ring, WorkIs? isA}) _read(
  WidgetTester tester,
  WorkMark mark,
  Finder at,
) => (
  face: switch (mark.face) {
    final face? => containerOf(
      tester,
    ).read(chatsProvider).value!.singleWhere((chat) => chat.id == face).name,
    null => null,
  },
  ring: _ringIn(tester, at),
  isA: mark.isA,
);

Ring _ringIn(WidgetTester tester, Finder mark) {
  final ring = find.descendant(of: mark, matching: find.byType(ChecksRing));
  return ring.evaluate().isEmpty ? null : paintedRing(tester, ring);
}
