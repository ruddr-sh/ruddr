import '../model/chat.dart';
import '../model/files.dart' show fileLinesOf;
import '../model/page.dart';
import '../model/project.dart';
import '../model/review.dart';
import '../model/state.dart' show StateUnit, UnitStatus;
import '../model/work.dart';
import 'demo_files.dart';
import 'demo_world.dart';

/// What one commit of a review of the demo's holds, or what isn't committed
/// yet: each file it changed is its own alone. A team's is of a unit of its:
/// the commit that landed it, or, until one does, its patch.
typedef _Wrote = ({
  String sha,
  String subject,
  String author,
  DateTime at,
  bool uncommitted,
  StateUnit? unit,
  List<ReviewFile> files,
});

/// The demo's code work (A651; phone.md, *A demo*): the review of each chat
/// that changed code, and of Onboarding's team, and its row in its project's
/// Work, so that every project of the demo has one there. Search's is the
/// world's own ([DemoWorld.searchReview]); Map tiles' and Pricing table's hold
/// what they wrote and haven't committed yet; and the team's, as the server
/// makes one, the unit that landed and the patch of the one in review, by its
/// name (review.md, *A team's work is one review, on its coordinator*).
final class DemoWork {
  DemoWork(this._world);

  final DemoWorld _world;

  static const tilesReviewId = PageId(3);
  static const pricingReviewId = PageId(4);
  static const teamReviewId = PageId(5);

  static const _tilesBase = '9d4f0b2c7e1a5f8b3d6c0e9a2f4b7d1c5e8a3f60';
  static const _tilesNow = '2c8e5a1f9b4d7c0e3a6f8b2d5c1e9a4f7b0d3c68';
  static const _pricingBase = '7a0c3e6f9b2d5a8c1e4f7b0d3a6c9e2f5b8d1a47';
  static const _pricingNow = '4f1b8d5e2a9c6f3b0d7e4a1c8f5b2d9e6a3c0f71';
  static const _hintSha = 'b3e6a9d2c5f8b1e4a7d0c3f6b9e2a5d8c1f4b7e0';
  static const _samplesSha = '6d9c2f5b8e1a4d7c0f3b6e9a2d5c8f1b4e7a0d39';

  /// Each review, by its page.
  late final reviews = <PageId, Review>{
    for (final review in [_world.searchReview, _tiles, _team, _pricing])
      review.page: review,
  };

  /// The page of each review a chat's Code opens, by its chat.
  late final pages = <ChatId, AgentPage>{
    DemoWorld.searchId: _world.searchReviewRow,
    DemoWorld.mapTilesId: _pageOf(
      tilesReviewId,
      DemoWorld.atlas,
      DemoWorld.mapTilesId,
      topic: 'review-tiles',
      at: _tiles.commits.last.at,
    ),
    DemoWorld.onboardingId: _pageOf(
      teamReviewId,
      DemoWorld.atlas,
      DemoWorld.onboardingId,
      topic: 'team-onboarding',
      at: _team.commits.last.at,
    ),
    DemoWorld.pricingTableId: _pageOf(
      pricingReviewId,
      DemoWorld.tide,
      DemoWorld.pricingTableId,
      topic: 'review-pricing',
      at: _pricing.commits.last.at,
    ),
  };

  /// What a commit's card in History opens on: the files it changed.
  late final commitDiffs = <(PageId, String), ReviewCommitDiff>{
    for (final review in reviews.values)
      for (final commit in review.commits)
        (review.page, commit.key): ReviewCommitDiff(
          key: commit.key,
          sha: commit.sha,
          folderKey: commit.folderKey,
          parent: commit.parents.firstOrNull,
          files: [
            for (final file in review.files)
              if (commit.files.contains(file.path)) file,
          ],
        ),
  };

  /// Each file of the reviews made here as it stands now, as the code shows it
  /// whole.
  late final files = <(PageId, String, CodeSide), List<String>>{
    for (final review in [_tiles, _team, _pricing])
      for (final file in review.files)
        (review.page, file.path, CodeSide.head): _linesIn(
          review.path!,
          file.folderPath!,
        ),
  };

  /// Map tiles' fix: the cache's key, over two lines.
  late final _tiles = _reviewOf(
    page: tilesReviewId,
    project: DemoWorld.atlas,
    base: _tilesBase,
    wrote: [
      _notCommitted(
        _tilesNow,
        by: 'Map tiles',
        at: _ago(5),
        files: [
          ReviewFile(
            path: DemoFiles.cacheFile,
            folderPath: DemoFiles.cacheFile,
            uncommitted: true,
            changes: [_cacheChange()],
          ),
        ],
      ),
    ],
  );

  /// Onboarding's team's: the empty map's hint, which landed, and the sample
  /// layers' patch, in review. The sign-up hint, at work still, has none.
  late final _team = _reviewOf(
    page: teamReviewId,
    project: DemoWorld.atlas,
    base: _tilesBase,
    title: "The team's work",
    wrote: [
      (
        sha: _hintSha,
        subject: 'feat: The empty map says how to start',
        author: 'coordinator',
        at: _ago(128),
        uncommitted: false,
        unit: _unitNamed('A1'),
        files: _new(DemoWorld.atlas, _hintSha, const [
          DemoFiles.emptyMapHintFile,
        ]),
      ),
      (
        sha: _samplesSha,
        subject: 'A2 round 1: ${_unitNamed('A2').title}',
        author: _unitNamed('A2').member,
        at: _ago(40),
        uncommitted: false,
        unit: _unitNamed('A2'),
        files: _new(DemoWorld.atlas, _samplesSha, const [
          DemoFiles.samplesFile,
          DemoFiles.samplesTestFile,
        ], of: 'A2'),
      ),
    ],
  );

  StateUnit _unitNamed(String name) =>
      _world.onboardingState.units.firstWhere((unit) => unit.name == name);

  /// Pricing table's two layouts, each a file of its own.
  late final _pricing = _reviewOf(
    page: pricingReviewId,
    project: DemoWorld.tide,
    base: _pricingBase,
    wrote: [
      _notCommitted(
        _pricingNow,
        by: 'Pricing table',
        at: _world.pricingTable.latestAt!,
        files: _new(DemoWorld.tide, _pricingNow, const [
          DemoFiles.cardsFile,
          DemoFiles.tableFile,
        ], uncommitted: true),
      ),
    ],
  );

  /// The reviews that hold an answer of an agent's you haven't read, by
  /// their pages, as the demo last told them.
  late final unread = <PageId, bool>{
    DemoWorld.searchReviewId: _world.searchReviewView.unread.isNotEmpty,
  };

  /// Each review as it stands now, by its page.
  late final _now = {...reviews};

  /// The reviews opened, by their pages: Search's was as the demo opened.
  final _opened = {DemoWorld.searchReviewId};

  /// Takes the review at [page] as opened; whether it wasn't yet.
  bool opens(PageId page) => _opened.add(page);

  /// Each project's rows as they stood as the demo opened, by its project.
  late final rows = <ProjectId, List<WorkRow>>{
    for (final page in pages.values) page.project: _rowsOf(page.project),
  };

  /// The rows of the project [review] is of, as it moved.
  ({ProjectId project, List<WorkRow> rows}) movedBy(Review review) {
    _now[review.page] = review;
    final project = pages.values
        .firstWhere((page) => page.id == review.page)
        .project;
    return (project: project, rows: _rowsOf(project));
  }

  List<WorkRow> _rowsOf(ProjectId project) => [
    for (final page in pages.values)
      if (page.project == project) _rowOf(_now[page.id]!),
  ];

  /// The row of [review]'s chat in its project's Work, or of its team where it
  /// leads one, as the review stands now: one that holds an answer you haven't
  /// read waits on you; with none, it's to review until every file is. It
  /// names its review's page once that is open, as the server's does: until
  /// then, a press on it opens one ([DemoBackend.openReview]).
  WorkRow _rowOf(Review review) {
    final unread = this.unread[review.page] ?? false;
    final MapEntry(key: chat, value: page) = pages.entries.firstWhere(
      (each) => each.value.id == review.page,
    );
    final folder = _world.chats.firstWhere((each) => each.id == chat).project;
    final members = [
      for (final each in _world.chats)
        if (each.coordinator == chat) each.id,
    ];
    final team = members.isNotEmpty;
    final started = [
      if (team)
        for (final unit in _world.states[chat]!.units)
          if (unit.status != UnitStatus.queued) unit,
    ];
    final landed = [
      for (final unit in started)
        if (unit.status == UnitStatus.landed) unit,
    ];
    final landedToday = [
      for (final unit in landed)
        if (_isToday(unit.steps.last.at)) unit,
    ];
    final lines = ReviewFile.linesOf([
      for (final file in review.files) ...file.changes,
    ]);
    return WorkRow(
      key: '${team ? 'team' : 'chat'}:${chat.value}',
      kind: team ? WorkKind.team : WorkKind.chat,
      chat: chat,
      page: _opened.contains(page.id) ? page.id : null,
      faces: [chat, ...members],
      folders: [
        WorkFolder(
          name: folder,
          branch: review.branch,
          uncommitted: review.files.any((file) => file.uncommitted),
        ),
      ],
      units: [for (final unit in review.units) unit.name],
      inFlight: team ? started.length - landed.length : null,
      landedToday: team ? landedToday.length : null,
      files: review.files.length,
      added: lines.added,
      removed: lines.removed,
      at: review.commits.last.at,
      group: unread
          ? ReviewGroup.waitingOnYou
          : review.state.files.every((row) => row.group == ReviewGroup.reviewed)
          ? ReviewGroup.reviewed
          : ReviewGroup.toReview,
      waits: unread ? WorkWaits.answer : null,
      closes: const [],
    );
  }

  static AgentPage _pageOf(
    PageId id,
    Project project,
    ChatId chat, {
    required String topic,
    required DateTime at,
  }) => AgentPage(
    id: id,
    project: project.id,
    topic: topic,
    chat: chat,
    file: '',
    latestVersion: 0,
    kind: PageKind.review,
    openedAt: at,
  );

  DateTime _ago(int minutes) => _world.now.subtract(Duration(minutes: minutes));

  bool _isToday(DateTime at) {
    final today = _world.now.toLocal();
    final day = at.toLocal();
    return (day.year, day.month, day.day) ==
        (today.year, today.month, today.day);
  }

  /// [files], which [by] wrote and hasn't committed, as they stood at [at],
  /// [sha] standing for them.
  static _Wrote _notCommitted(
    String sha, {
    required String by,
    required DateTime at,
    required List<ReviewFile> files,
  }) => (
    sha: sha,
    subject: 'Not committed yet',
    author: by,
    at: at,
    uncommitted: true,
    unit: null,
    files: files,
  );

  /// The unit whose patch [wrote] is, which hasn't landed; null for what is on
  /// its branch, committed or not.
  static StateUnit? _patchOf(_Wrote wrote) =>
      wrote.unit?.status == UnitStatus.landed ? null : wrote.unit;

  /// The review of what was [wrote] in [project]'s folder over [base], oldest
  /// first: what is on its branch, what isn't committed the last, then each
  /// patch of a unit's over it, a folder of its own by the unit's name, as the
  /// server reads one. One of units is their team's, by its [title].
  static Review _reviewOf({
    required PageId page,
    required Project project,
    required String base,
    required List<_Wrote> wrote,
    String? title,
  }) {
    final branch = DemoFiles.git[project.folder]!.branch;
    final own = [
      for (final each in wrote)
        if (_patchOf(each) == null) each,
    ];
    final patches = [
      for (final each in wrote)
        if (_patchOf(each) case final unit?) (unit: unit, wrote: each),
    ];
    final head = own.where((each) => !each.uncommitted).lastOrNull?.sha ?? base;
    final now = own.lastOrNull?.sha ?? base;
    final files = [for (final each in wrote) ...each.files];
    List<String> changesOf(_Wrote each) => [
      for (final file in each.files)
        for (final change in file.changes) change.id,
    ];
    String keyOf(_Wrote each) => switch (_patchOf(each)) {
      final unit? => '${unit.name}@${each.sha}',
      null => each.sha,
    };
    return Review(
      page: page,
      source: wrote.any((each) => each.unit != null)
          ? ReviewSource.team
          : ReviewSource.branch,
      title: title,
      branch: branch,
      baseBranch: 'main',
      base: base,
      head: now,
      path: project.folder,
      folders: [
        ReviewFolder(
          key: '',
          name: project.name,
          branch: branch,
          base: base,
          head: head,
          uncommitted: now == head ? null : now,
          started: true,
          path: project.folder,
        ),
        for (final (:unit, :wrote) in patches)
          ReviewFolder(
            key: unit.name,
            name: unit.name,
            branch: branch,
            base: head,
            head: wrote.sha,
            path: project.folder,
          ),
      ],
      units: [
        for (final (:unit, wrote: _) in patches)
          ReviewUnit(
            key: unit.name,
            name: unit.name,
            title: unit.title,
            member: unit.member,
            reviewer: unit.reviewer,
            status: unit.status,
            round: unit.steps.last.round,
          ),
      ],
      files: files,
      commits: [
        for (final each in wrote)
          ReviewCommit(
            key: keyOf(each),
            sha: each.sha,
            folderKey: _patchOf(each)?.name ?? '',
            subject: each.subject,
            author: each.author,
            at: each.at,
            uncommitted: each.uncommitted,
            files: [for (final file in each.files) file.path],
            changes: changesOf(each),
            parents: [
              if (_patchOf(each) != null)
                head
              else if (own.indexOf(each) case final at when at > 0)
                own[at - 1].sha
              else
                base,
            ],
            landed: [
              if (each.unit case final unit?
                  when unit.status == UnitStatus.landed)
                CodeLanded(
                  unit: unit.name,
                  member: unit.member,
                  round: unit.steps.last.round,
                  title: unit.title,
                  coordinator: DemoWorld.onboardingId,
                ),
            ],
          ),
      ],
      state: ReviewState(
        head: now,
        files: [
          for (final file in files)
            ReviewRow(
              key: file.path,
              group: ReviewGroup.toReview,
              changes: file.changes.length,
            ),
        ],
        commits: [
          for (final each in wrote)
            ReviewRow(
              key: keyOf(each),
              group: ReviewGroup.toReview,
              changes: changesOf(each).length,
            ),
        ],
      ),
    );
  }

  /// [paths] in [project]'s folder, each new whole in [sha], the patch of the
  /// unit named [of] when given, whose name its path in the review starts with.
  static List<ReviewFile> _new(
    Project project,
    String sha,
    List<String> paths, {
    bool uncommitted = false,
    String of = '',
  }) => [
    for (final (index, path) in paths.indexed)
      ReviewFile(
        path: of.isEmpty ? path : '$of/$path',
        folderKey: of,
        folderPath: path,
        status: ReviewFileStatus.added,
        uncommitted: uncommitted,
        changes: [
          _added(
            '${sha.substring(0, 7)}-${index + 1}',
            project.folder,
            path,
            sha,
          ),
        ],
      ),
  ];

  static List<String> _linesIn(String folder, String path) =>
      fileLinesOf(DemoFiles.texts[folder]![path]!);

  /// The cache's change in its file: the two lines the key was made by gone,
  /// the two it's made by in their place, a line around them on each side.
  static ReviewChange _cacheChange() {
    final lines = _linesIn(DemoWorld.atlas.folder, DemoFiles.cacheFile);
    final from = lines.indexOf(DemoFiles.cacheKeyNow.first) + 1;
    ReviewLine around(int number) => ReviewLine(
      kind: ReviewLineKind.context,
      oldLine: number,
      newLine: number,
      text: lines[number - 1],
    );
    return ReviewChange(
      id: 'c1',
      oldStart: from - 1,
      oldCount: 4,
      newStart: from - 1,
      newCount: 4,
      commits: const [_tilesNow],
      lines: [
        around(from - 1),
        for (final (index, line) in DemoFiles.cacheKeyWas.indexed)
          ReviewLine(
            kind: ReviewLineKind.removed,
            oldLine: from + index,
            text: line,
            commit: _tilesNow,
          ),
        for (final (index, line) in DemoFiles.cacheKeyNow.indexed)
          ReviewLine(
            kind: ReviewLineKind.added,
            newLine: from + index,
            text: line,
            commit: _tilesNow,
          ),
        around(from + 2),
      ],
    );
  }

  /// The whole of [path] in [folder] as the change [id] of [sha] that added
  /// it.
  static ReviewChange _added(
    String id,
    String folder,
    String path,
    String sha,
  ) {
    final lines = _linesIn(folder, path);
    return ReviewChange(
      id: id,
      newStart: 1,
      newCount: lines.length,
      commits: [sha],
      lines: [
        for (final (index, line) in lines.indexed)
          ReviewLine(
            kind: ReviewLineKind.added,
            newLine: index + 1,
            text: line,
            commit: sha,
          ),
      ],
    );
  }
}
