import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/files.dart'
    show FilesFile, FilesWorktree;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart' show UnitStatus;
import 'package:ruddr_flutter/src/model/thread.dart' show ThreadItem;
import 'package:ruddr_flutter/src/model/work.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart' show WindowFrame;

import 'app.dart';
import 'captures.dart' show desktopDrawing;
import 'decision_fixtures.dart';
import 'fixtures.dart';
import 'pages.dart' show FakePageWeb;
import 'phone.dart' show setPhoneDrawingSize;
import 'pull_review_fixtures.dart';
import 'review_fixtures.dart';

/// Starts the app as a desktop drawing on [backend], telling the time by
/// Code's drawing ([CodeWork.now]), with kestrel open in Projects on its
/// Overview, in a window of [frame] when given, its pages on [web], else
/// on a stand-in's, with any other [overrides].
Future<void> startOnKestrel(
  WidgetTester tester,
  FakeBackend backend, {
  WindowFrame? frame,
  PageWeb? web,
  List<Override> overrides = const [],
}) async {
  tester.view
    ..physicalSize = desktopDrawing
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: drawingClock(CodeWork.now),
    overrides: [
      pageWebProvider.overrideWithValue(web ?? FakePageWeb()),
      ...overrides,
    ],
  );
  await showProject(tester, Projects.kestrel.id);
}

/// Starts the app on the phone, at its drawing's size, on [backend],
/// telling the time by Code's drawing, with Home in Projects on kestrel, its
/// pages on [web], else on one of its own.
Future<void> startOnKestrelPhone(
  WidgetTester tester,
  FakeBackend backend, {
  PageWeb? web,
  List<Override> overrides = const [],
}) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(CodeWork.now),
    overrides: [
      pageWebProvider.overrideWithValue(web ?? FakePageWeb()),
      ...overrides,
    ],
  );
  await showProject(tester, Projects.kestrel.id, page: null);
}

/// kestrel's Code as round 3 of design page 4 draws it (`#d-code`): this
/// repository's own work, the Optimizer chat made up. Optimizer asks you to
/// check its work in two folders; Design pages' team, its coordinator and
/// app-implementer, holds four units, its review open; Brief has written in
/// kestrel, not committed, with no review yet; and app-implementer-2, which
/// ended, has nothing left beyond main. Each but app-implementer-2 runs.
abstract final class CodeWork {
  /// When the page draws it: the phone's 15:42.
  static final now = DateTime(2026, 11, 19, 15, 42);

  static final designPages = DecisionsPage.designPages.copyWith(agentId: 't3');
  static final brief = DecisionsPage.brief.copyWith(agentId: 't9');

  static final optimizer = Chat(
    id: const ChatId(31),
    name: 'Optimizer',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: '~/code/kestrel-optimizer',
    latest: 'Could you look before I merge it?',
    latestAt: DateTime(2026, 11, 19, 15, 40),
    seed: 'a4k2',
    agentId: 't31',
  );

  /// Design pages' member.
  static final implementer = Chat(
    id: const ChatId(32),
    name: 'app-implementer',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: '~/code/kestrel',
    coordinator: designPages.id,
    memberName: 'app-implementer',
    seed: 'a8pp',
    agentId: 't32',
  );

  static final implementer2 = Chat(
    id: const ChatId(33),
    name: 'app-implementer-2',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: '~/code/kestrel-app2',
    latest: 'A106 landed; nothing left.',
    latestAt: DateTime(2026, 11, 17, 18, 5),
    hadTerminal: true,
    seed: 'a2ap',
  );

  /// Optimizer's work, which it asked you to check: its worktree's branch
  /// and what kestrel holds of it, not committed.
  static final optimizerWork = WorkRow(
    key: 'chat:31',
    closes: const [],
    kind: WorkKind.chat,
    chat: optimizer.id,
    page: const PageId(41),
    faces: [optimizer.id],
    folders: const [
      WorkFolder(name: 'kestrel-optimizer', branch: 'measure-tokens'),
      WorkFolder(name: 'kestrel', branch: 'projects', uncommitted: true),
    ],
    files: 4,
    added: 219,
    removed: 1,
    at: DateTime(2026, 11, 19, 15, 40),
    group: ReviewGroup.waitingOnYou,
    waits: WorkWaits.ask,
  );

  /// Optimizer's work once you opened it, to review.
  static final optimizerToReview = WorkRow(
    key: optimizerWork.key,
    closes: const [],
    kind: WorkKind.chat,
    chat: optimizer.id,
    page: optimizerWork.page,
    faces: optimizerWork.faces,
    folders: optimizerWork.folders,
    files: 4,
    added: 219,
    removed: 1,
    at: optimizerWork.at,
    group: ReviewGroup.toReview,
  );

  /// Brief's work once its agent answered your note on it.
  static final briefAnswered = WorkRow(
    key: briefWork.key,
    closes: const [],
    kind: WorkKind.chat,
    chat: brief.id,
    page: briefReview,
    faces: briefWork.faces,
    folders: briefWork.folders,
    files: 2,
    added: 14,
    removed: 3,
    at: DateTime(2026, 11, 19, 15, 41),
    group: ReviewGroup.waitingOnYou,
    waits: WorkWaits.answer,
  );

  /// Design pages' team's work once every one of its units landed.
  static final teamLanded = WorkRow(
    key: teamWork.key,
    closes: const [],
    kind: WorkKind.team,
    chat: designPages.id,
    page: ReviewPage.id,
    faces: teamWork.faces,
    folders: teamWork.folders,
    units: teamWork.units,
    at: teamWork.at,
    group: ReviewGroup.reviewed,
    landed: true,
  );

  /// Design pages' team's work as [teamWork], [inFlight] of its units in
  /// flight and [landedToday] landed today, as the server counts them
  /// (S374).
  static WorkRow teamCounting({
    required int inFlight,
    required int landedToday,
  }) => WorkRow(
    key: teamWork.key,
    closes: const [],
    kind: WorkKind.team,
    chat: designPages.id,
    page: ReviewPage.id,
    faces: teamWork.faces,
    folders: teamWork.folders,
    units: teamWork.units,
    unitRows: teamWork.unitRows,
    moreUnits: teamWork.moreUnits,
    inFlight: inFlight,
    landedToday: landedToday,
    files: teamWork.files,
    added: teamWork.added,
    removed: teamWork.removed,
    at: teamWork.at,
    group: teamWork.group,
  );

  /// The three of Design pages' team's units that its row shows, all its member's:
  /// one in review, one passed and one it fixes.
  static final teamUnits = [
    WorkUnit(
      name: 'A110',
      title: 'Cards',
      member: implementer.id,
      status: UnitStatus.review,
    ),
    WorkUnit(
      name: 'S125',
      title: 'Roles',
      member: implementer.id,
      status: UnitStatus.passed,
    ),
    WorkUnit(
      name: 'S128',
      title: 'Clocks',
      member: implementer.id,
      status: UnitStatus.fixing,
    ),
  ];

  /// Design pages' team's work, its review open ([ReviewPage]).
  static final teamWork = WorkRow(
    key: 'team:${designPages.id.value}',
    closes: const [],
    kind: WorkKind.team,
    chat: designPages.id,
    page: ReviewPage.id,
    faces: [designPages.id, implementer.id],
    folders: const [WorkFolder(name: 'kestrel', branch: 'projects')],
    units: const ['A110', 'S125', 'S128', 'L167'],
    unitRows: teamUnits,
    moreUnits: 1,
    files: 61,
    added: 3100,
    removed: 240,
    at: DateTime(2026, 11, 19, 15, 42),
    group: ReviewGroup.toReview,
  );

  /// Brief's work, in kestrel, not committed, with no review yet.
  static final briefWork = WorkRow(
    key: 'chat:9',
    closes: const [],
    kind: WorkKind.chat,
    chat: brief.id,
    faces: [brief.id],
    folders: const [
      WorkFolder(name: 'kestrel', branch: 'projects', uncommitted: true),
    ],
    files: 2,
    added: 14,
    removed: 3,
    at: DateTime(2026, 11, 19, 14, 20),
    group: ReviewGroup.toReview,
  );

  /// Brief's work, committed on [branch] of kestrel, with no review yet.
  static WorkRow briefOn(String branch) => WorkRow(
    key: briefWork.key,
    closes: const [],
    kind: WorkKind.chat,
    chat: brief.id,
    faces: briefWork.faces,
    folders: [WorkFolder(name: 'kestrel', branch: branch)],
    files: briefWork.files,
    added: briefWork.added,
    removed: briefWork.removed,
    at: briefWork.at,
    group: ReviewGroup.toReview,
  );

  /// app-implementer-2's work, nothing left beyond main.
  static final implementer2Work = WorkRow(
    key: 'chat:33',
    closes: const [],
    kind: WorkKind.chat,
    chat: implementer2.id,
    faces: [implementer2.id],
    folders: const [WorkFolder(name: 'kestrel-app2', branch: 'app2')],
    at: DateTime(2026, 11, 17, 18, 5),
    group: ReviewGroup.reviewed,
  );

  /// Every row, in no order, as the server sends them.
  static final rows = [implementer2Work, briefWork, optimizerWork, teamWork];

  /// Design pages' own work, beside its team's, in its worktree
  /// kestrel-pages on branch pages, to review, written at 15:30.
  static final designPagesWork = WorkRow(
    key: 'chat:${designPages.id.value}',
    closes: const [],
    kind: WorkKind.chat,
    chat: designPages.id,
    faces: [designPages.id],
    folders: const [WorkFolder(name: 'kestrel-pages', branch: 'pages')],
    files: 3,
    added: 40,
    removed: 2,
    at: DateTime(2026, 11, 19, 15, 30),
    group: ReviewGroup.toReview,
  );

  /// Design pages' review of kestrel's branch [branch], with no PR, of four
  /// files, to review unless [group] says else, its agent last writing at 13:42;
  /// closed as [closed] says, when given, with no file as an older server left
  /// one, and with what isn't [committed] yet.
  static WorkRow branchReview(
    String branch, {
    bool committed = true,
    ReviewGroup group = ReviewGroup.toReview,
    ReviewClose? closed,
  }) => WorkRow(
    key: 'branch:78',
    closes: const [],
    kind: WorkKind.branch,
    chat: designPages.id,
    page: const PageId(78),
    faces: [designPages.id],
    folders: [
      WorkFolder(name: 'kestrel', branch: branch, uncommitted: !committed),
    ],
    files: closed == null ? 4 : 0,
    added: closed == null ? 96 : 0,
    removed: closed == null ? 8 : 0,
    at: DateTime(2026, 11, 19, 13, 42),
    group: group,
    closed: closed,
  );

  /// Design pages' review of PR #77, "Picker keeps its place", from
  /// rocket-sled's branch picker, to review, its agent last writing at
  /// 15:10.
  static final designPagesPull = pullToReview(title: 'Picker keeps its place');

  /// The same review, its PR titled [title].
  static WorkRow pullToReview({required String title}) => WorkRow(
    key: 'pr:77',
    closes: const [],
    kind: WorkKind.pr,
    chat: designPages.id,
    faces: [designPages.id],
    folders: const [WorkFolder(name: 'rocket-sled', branch: 'picker')],
    title: title,
    files: 5,
    added: 60,
    removed: 8,
    at: DateTime(2026, 11, 19, 15, 10),
    group: ReviewGroup.toReview,
  );

  /// Design pages' review of PR #212 ([PullReview]), on its review's page,
  /// titled [title], as its row stands once the review closed as [closed]
  /// says, with your thread on it (S291): under Reviewed, with no changes,
  /// as a closed review keeps none, waiting on you as [waits] says, when
  /// given. Its PR's head branch is picker; its agent last wrote at 15:10.
  static WorkRow pullClosed(
    ReviewClose closed, {
    required String title,
    WorkWaits? waits,
  }) => WorkRow(
    key: 'pr:${ReviewPage.id.value}',
    closes: const [],
    kind: WorkKind.pr,
    chat: designPages.id,
    page: ReviewPage.id,
    faces: [designPages.id],
    folders: const [WorkFolder(name: 'rocket-sled', branch: 'picker')],
    title: title,
    at: DateTime(2026, 11, 19, 15, 10),
    group: ReviewGroup.reviewed,
    closed: closed,
    waits: waits,
  );

  /// The review Brief's row opens, which the server opens on Brief.
  static const briefReview = PageId(42);
  static final briefRow = AgentPage(
    id: briefReview,
    project: Projects.kestrel.id,
    topic: 'review-brief',
    chat: brief.id,
    file: '',
    latestVersion: 0,
    kind: PageKind.review,
    openedAt: DateTime(2026, 11, 19, 15, 41),
  );

  /// The chats kestrel's work names, with the others of the card state.
  static final chats = [
    for (final chat in DecisionsPage.chats)
      chat.id == designPages.id
          ? designPages
          : chat.id == brief.id
          ? brief
          : chat,
    optimizer,
    implementer,
    implementer2,
  ];

  /// The backend with kestrel's [work] and the chats it names, Design pages'
  /// review listed, its code the team's unless [review] gives it, its
  /// thread empty unless [view] gives it, and Brief's opening, its thread
  /// empty, with any other [pages] listed; kestrel's [worktrees] and their
  /// [files] for Files; the [projects], as the server tells them; and the
  /// chats' [threads].
  static FakeBackend backend({
    List<WorkRow>? work,
    Review? review,
    AgentPageView? view,
    List<AgentPage> pages = const [],
    List<FilesWorktree> worktrees = const [],
    List<FilesFile> files = const [],
    List<Project> projects = Projects.all,
    Map<ChatId, List<ThreadItem>> threads = const {},
  }) {
    final team = ReviewPage.reviewOf();
    return FakeBackend(
      chats: chats,
      projects: projects,
      threads: threads,
      pages: [ReviewPage.row, ...pages],
      pageViews: {
        ReviewPage.id: view ?? ReviewPage.viewOf(),
        briefReview: const AgentPageView(
          page: briefReview,
          version: 0,
          file: '',
          thread: [],
        ),
      },
      reviews: {
        ReviewPage.id: review ?? team,
        briefReview: Review(
          page: briefReview,
          branch: 'projects',
          baseBranch: 'main',
          base: team.base,
          head: team.head,
          files: team.files,
          commits: team.commits,
          state: team.state,
        ),
      },
      reviewOpens: {brief.id: briefRow},
      work: {Projects.kestrel.id: work ?? rows},
      worktrees: {Projects.kestrel.id: worktrees},
      files: files,
      clock: drawingClock(now),
    );
  }
}

/// A project's much work, as a long list's tests hold it (L236), every word
/// made up.
abstract final class ManyWork {
  /// [count] PRs of Optimizer's to review, "Work 1" the newest, at 15:00 on
  /// Code's day, each after it a minute older.
  static List<WorkRow> toReview(int count) => [
    for (var n = 1; n <= count; n++)
      WorkRow(
        key: 'pr:${1000 + n}',
        closes: const [],
        kind: WorkKind.chat,
        chat: CodeWork.optimizer.id,
        faces: [CodeWork.optimizer.id],
        title: 'Work $n',
        files: 3,
        added: 20,
        removed: 2,
        at: DateTime(2026, 11, 19, 15).subtract(Duration(minutes: n - 1)),
        group: ReviewGroup.toReview,
      ),
  ];
}

/// [chats], each coordinator [members] names holding those members.
List<Chat> withMembers(List<Chat> chats, Map<ChatId, List<Member>> members) => [
  for (final chat in chats)
    if (members[chat.id] case final its?) chat.copyWith(members: its) else chat,
];
