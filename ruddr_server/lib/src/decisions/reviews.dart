part of 'decision_service.dart';

/// The reviews (S115; SPEC §27, D15; review.md, Built in Ruddr): Ruddr's
/// own, read from git and gh, no other tool run.
///
/// A review is a page of its chat, of the review kind ([PageKind.review]):
/// no file and no versions, its thread the page's, so its notes on lines,
/// their threads, Send notes and Resolve go as every page's do, and its
/// agent answers with `ruddr note reply`. Its row ([Review]) says what it
/// reads: a chat's work (S130; review.md, Round 3), each folder its agent
/// started in, wrote in or ran commands in ([_foldersOf]) that holds
/// changes of its own, on a branch of the project's repository, its
/// [ReviewFolder] rows, read in the folder itself, where nothing is
/// written; or a PR, its head, base
/// and commits through gh ([GitHubClient]), its code fetched into a clone
/// the server keeps under its data directory, one per repository, as
/// `reviews/github.com/acme/rocket-sled`, with a worktree per review at
/// its head ([ReviewWorktrees.prepareAt]), once it opened, as GitHub says
/// what the PR is (S712); or a coordinator's team's work
/// (S131; review.md, Round 3; [_readTeam]): each unit not landed with a
/// patch, its latest round as a commit over its base in the server's
/// store, and what landed on the coordinator's branch beyond its default
/// branch, Landed since main's lens, with its reviewer's findings as
/// threads on their lines ([_findingsIn]).
///
/// What it shows is read again from git each time its head moves, never
/// kept, in stages (S224; review.md, Code first): its list first, each
/// changed file with its changes, a hunk each, by their ids and counts
/// ([ReviewGit.diff]), and its commits, oldest first, each with the files
/// it changed; then each file's lines, both ends' line numbers on each,
/// each naming the commit that wrote it or removed it: the one commit that
/// changed the file, else by blame over the review's commits of that file
/// alone ([ReviewGit.blame]), as the file is asked ([changes]); and a
/// commit's changes, the review's own it wrote lines in, from its files'
/// reads as its row asks ([commitChanges]). Your
/// marks are kept in the database by each change's file and content
/// ([ReviewMark]): a new head keeps marked the changes it didn't touch,
/// and those it touched lose theirs.
///
/// A branch's head is followed by a watch on its ref and its base
/// branch's ([RefFollow]), a PR's by reading it every
/// [DecisionService.pullEvery]; a new head adds its line to the chat,
/// `Commit <sha> <subject>`, and a new head or base has every device's
/// [get] take the review read again, in place.
///
/// Its code is read by its languages' servers (S116; [ReviewServers]),
/// through one [LanguageServer] whichever the language: while a device
/// follows it, each file's tokens at both ends and its changes' enclosing
/// symbols at each head, and a position's definition and hover as asked.
/// They serve its head's folder and its base's, written for them under the
/// data directory ([_baseFolder]), and stop as its chat rests, the last
/// device closes it, or it's dropped.
///
/// Each review's reads and writes go one at a time ([_inReview]); none of
/// them waits inside the decisions' writes, which may wait for git. Its
/// code is read beside them, never in their turn.
final class ReviewService {
  ReviewService._(this._decisions);

  final DecisionService _decisions;

  /// How long a language's configuring runs in a head folder of the
  /// review's own before it's stopped (S162; [_HeadFolders]).
  static const configureWithin = Duration(minutes: 2);

  /// How long one that may download says nothing before it's stopped (L725):
  /// a slow one goes on, as git's do that go out (S895).
  static const configureQuietWithin = Duration(minutes: 2);

  /// The rows, by their pages' ids.
  final _rows = <int, Review>{};

  /// Each review as last read from git, by its page's id.
  final _read = <int, _ReadReview>{};

  /// The reviews that asked each language server, by its pid
  /// ([languageServers]).
  final _askedBy = <int, Set<int>>{};

  /// Each review's work, one at a time, by its page's id.
  final _queues = KeyedSerial<int>('reviews');

  /// Each review's events, as [get] streams them.
  final _views = TellsInOrder<({int pageId, ReviewEvent event})>();

  /// Each new head's view by what moved, as each stream that reads those
  /// is told it (S665): made once a head, whatever the devices.
  final _viewMoves = ReviewViewMoves();

  /// Each review whose card moved, by its page's id ([_keptRead]), for its
  /// page to be told again ([PageService.moved]; chat-open/p1 A).
  final _cards = TellsInOrder<int>();

  /// The reviews whose head is followed, by their pages' ids: those their
  /// chats hold.
  final _follows = <int, _HeadFollow>{};

  /// The reviews whose state waits to be told again, by their pages' ids.
  final _stateQueued = <int>{};

  /// Each clone's git work, one at a time, by its folder: what [_inClone] lets
  /// in, and an opening's fetch, which goes before it ([_asOpening]).
  final _clones = KeyedSerial<String>('clones');

  /// The work that waits to be let into each clone, by its folder, one at a
  /// time ([_inClone]).
  final _behind = KeyedSerial<String>('clones, behind openings');

  /// The openings that look for their PR's code in each clone, or bring it in,
  /// by its folder, each done once it did ([_asOpening]; S911).
  final _openings = <String, Set<Future<void>>>{};

  /// Where each note written on an older commit stands now, its lines
  /// carried to its folder's head or base, or outdated (S284), by its
  /// page's id, then by what it was read over ([_carriedKey]; S224), known
  /// without git once its read landed ([_readNotes]).
  final _carried = <int, Map<String, _Carried>>{};

  /// The commits each note's lines are on ([_commitsOfNote]), by its
  /// page's id, then by what they were read over ([_linesKey]), as its
  /// record keeps them ([ReviewNoteCommits]; S224): read from its rows
  /// once.
  final _noteCommits = <int, Future<Map<String, List<String>>>>{};

  /// Whether each note's commit is one an older base of its review was at
  /// ([_readNote]), by the review's page's id, then by what it was read
  /// over ([_olderKey]).
  final _olderBases = <int, Map<String, bool>>{};

  /// Each read of what a review's note needs of git ([_readNotes]; S224,
  /// team/p24 A; SPEC §12.5), by the review's page's id, the key of the
  /// note's folder and the note's id, at that folder's base and head: a
  /// read whose folder moved to another base or head lands none, though
  /// it come back, and a newer read of the note drops the one before it.
  late final _noteReads = KeyedReads<(int, String, String), _Ends?>(
    (key) => switch (_sourceNow(key.$1, key.$2)) {
      final now? => (base: now.base, head: now.at),
      null => null,
    },
  );

  /// Each review's reads of its notes, one after another, by its page's
  /// id ([_readNotes]): a read its key dropped stops its git there, so it
  /// holds the next back no more (S229).
  final _notesRead = KeyedSerial<int>('review notes');

  /// The language servers the reviews ask, Files' too (S161).
  LanguageServers get _servers => _decisions.servers;

  /// The texts of the reviews' files at their ends, by blob, each read
  /// from git once (S172).
  late final _texts = BlobTexts(_git);

  /// Where the links in the Markdown of some commits lead ([_linkedFilesOf]),
  /// each counted as one.
  final _linkedFiles = KeptBySize<String, Future<LinkedFiles>>(most: 8);

  /// The readers of the reviews' test files, one per language (S518).
  static const _testReaders = TestReaders.all;

  /// The reviews' files' reads (S224; review.md, Code first), each file's
  /// diff and the blame of its lines, read for that file alone as it's
  /// asked ([_readOfFile]), by its folder, the ends it was read at and its
  /// path in the review: the least recently asked go once those kept hold
  /// more than [_fileReadsMost] characters of their lines ([KeptBySize]),
  /// read again as they're asked next.
  final _fileReads = KeptBySize<String, _FileRead>(most: _fileReadsMost);

  /// The workers that read the reviews' lists' lines, [_listsAtOnce] at a
  /// time across the reviews (S606; [_listIn]).
  final _lists = Pool(_listsAtOnce);

  /// The most characters of the files' lines [_fileReads] keeps, as
  /// [BlobTexts] keeps of their texts.
  static const _fileReadsMost = 32 << 20;

  /// The blames of the files of the reviews' commits, each as History asks
  /// it at its commit ([blame]; S440), by its folder, its commit and its
  /// path, which no later head changes: the least recently asked go once
  /// those kept hold more than [_commitBlamesMost] characters, as the wire
  /// carries them ([KeptBySize]), read again as they're asked next.
  final _commitBlames = KeptBySize<String, Future<ReviewBlame>>(
    most: _commitBlamesMost,
  );

  /// The most characters of the blames [_commitBlames] keeps.
  static const _commitBlamesMost = 8 << 20;

  /// The files of the reviews' commits as their diffs list them
  /// ([_commitFileOf]; S440), by their folder, their commit and their
  /// path, which no later head changes: the least recently asked go once
  /// those kept hold more than [_commitFilesMost] characters of their
  /// keys and paths ([KeptBySize]), listed again as they're asked next.
  final _commitFiles = KeptBySize<String, _CommitFile>(
    most: _commitFilesMost,
  );

  /// The most characters [_commitFiles] keeps.
  static const _commitFilesMost = 1 << 20;

  /// What is read once for all the chats that work in a folder, as no later
  /// change moves it (S1001; [_once]): what the folder changed between two
  /// commits ([_numstatOf]), where its branch stood, and what it held then
  /// carried onto its base now ([_changedSince]). The least recently asked go
  /// once those kept hold more than [_workFilesMost] files or places.
  final _numstats = KeptBySize<String, Future<List<_FileCount>>>(
    most: _workFilesMost,
  );
  final _stood = KeptBySize<String, Future<List<GitStood>>>(
    most: _workFilesMost,
  );
  final _carriedOn =
      KeptBySize<String, Future<({String tree, List<String> conflicts})>>(
        most: _workFilesMost,
      );

  static const _workFilesMost = 1 << 14;

  /// Each review's read-aheads (S172; [definition], [hover]), by its
  /// page's id, its newest alone landing: a newer one drops the one before
  /// it (S185; [_askAhead]).
  final _aheads = KeyedReads<int, Null>((_) => null);

  /// Each device's read-aheads of a symbol's places as its cursor moves,
  /// and of Go to's symbols as you type (S198; [places], [symbolsNamed]),
  /// by the review's page's id and the key the device gives them, apart
  /// from Ctrl+hover's and from each other: a newer one drops only the one
  /// before it of its own and of its device, as a device's request is its
  /// own read (SPEC §12.5).
  final _placeAheads = KeyedReads<(int, String), Null>((_) => null);
  final _findAheads = KeyedReads<(int, String), Null>((_) => null);

  /// Each read of a review's folder's code ([code]), by the review's page's
  /// id and the folder's key, at its base and head and whether that base
  /// was exported as the read began, S161's one check of it (rule A): a
  /// read whose folder moved to another base or head, or whose base was
  /// exported meanwhile, lands none (S185).
  late final _codeReads = KeyedReads<(int, String), _CodeAt?>(
    (key) => switch (_sourceNow(key.$1, key.$2)) {
      final now? => (
        base: now.base,
        head: now.at,
        exported: _baseExported(key.$1, now),
      ),
      null => null,
    },
  );

  /// Each other read of a review's folder's files, its lines and its asks
  /// ([lines], [definition], [hover], [usages], [implementations]), by the
  /// review's page's id and the folder's key, at its base and head: a
  /// read whose folder moved to another lands none, nor puts its text in
  /// the folder's language server (S185; 9dee6aef).
  late final _endReads = KeyedReads<(int, String), _Ends?>(
    (key) => switch (_sourceNow(key.$1, key.$2)) {
      final now? => (base: now.base, head: now.at),
      null => null,
    },
  );

  /// The folders the languages read the reviews' heads in, made after what
  /// a review shows was read (S875).
  late final _heads = _HeadFolders(this);

  /// Whose code may be run (S961).
  late final _whose = _WhoseCode(this);

  /// The clones they're read in, once nobody needs them (S863).
  late final _atRest = _ClonesAtRest(this);

  /// Sees to the clones now, as the server does at rest: one nothing needed
  /// for 30 days goes, and one that holds many loose objects has them packed.
  Future<void> seeToClones() => _atRest.look();

  /// Sees to them ([seeToClones]) every hour from now on, until the reviews
  /// close.
  void seesToClonesAtRest() => _atRest.start();

  /// What git's fetch of each PR's code says it holds so far, by its
  /// review's page's id, while it's under way.
  final _fetching = <int, GitCount>{};

  /// How many of [get]'s streams follow each review, by its page's id.
  final _viewers = <int, int>{};

  /// How many of [get]'s streams wait for each review's snapshot, told
  /// meanwhile how far it came (S875), by its page's id.
  final _awaited = <int, int>{};

  /// Whether a device follows review [pageId], or waits for its snapshot, or
  /// looks at one of its checks (S970).
  bool _isFollowed(int pageId) =>
      _viewers.containsKey(pageId) ||
      _awaited.containsKey(pageId) ||
      _opened.isWatched(pageId);

  /// How many of [get]'s streams of apps before A199 follow each review,
  /// by its page's id: each such follow is your open (S130), so an ask
  /// while one follows waits on no one ([openFor]). An app since A199
  /// tells its open ([opened]), its follow none.
  final _openedBy = <int, int>{};

  /// Whether each chat rests, paused or ended, as last told, by its id.
  final _resting = <int, bool>{};

  /// Each review's base folder's work, one at a time, by its page's id
  /// ([_baseFolder]).
  final _bases = KeyedSerial<int>('review bases');

  /// The reads under way in each base folder, by its path ([_baseFolder]):
  /// one no longer its review's base goes once its last read ends.
  final _baseReads = <String, int>{};

  /// The start's clearing of what the reviews left on disk
  /// ([_clearLeftovers]).
  var _cleared = Future<void>.value();

  /// Completes once the start's clearing of what the reviews left on disk
  /// ended (S177): their old bases, and their units' worktrees. It begins
  /// as the start sets off what follows git (DecisionService.follow, S545);
  /// done before then.
  Future<void> get leftoversCleared => _cleared;

  /// The PRs' reviews an agent's open brought back, whose PR's next read
  /// takes its close and closes them no more (S291): that open answers
  /// before GitHub is read (S712).
  final _takesClose = <int>{};

  /// Each review's last keep of its head's documents, as its head moved
  /// ([_keepHead]): its readers wait for it.
  final _keeping = <int, Future<void>>{};

  /// The chats' moves, as their agents tell them: a review's language
  /// servers stop as its chat rests (S116).
  StreamSubscription<ChatChange>? _chatMoves;

  /// The agents' turns, as hc tells them: a chat's work is read again
  /// for a folder it wasn't in (S130).
  StreamSubscription<int>? _turns;

  /// Each chat's work's folders (S130), by its review's page's id, the
  /// one it started in first, then in the order they joined.
  final _folders = <int, List<ReviewFolder>>{};

  /// The folders that left each chat's work's review, kept for their
  /// return (S200; [ReviewFolder.away]), by its page's id, then by the
  /// folder.
  final _away = <int, Map<String, ReviewFolder>>{};

  /// The files each of a review's folders holds that aren't its chat's, which
  /// it leaves out ([_leftOutIn]), by its page's id, then by the folder: their
  /// paths in it, and the base they were read since.
  final _leftOut = <int, Map<String, ({String base, Set<String> files})>>{};

  /// What each review's chat's work held as its folders were last read,
  /// by its page's id (S130), and a local branch's, where it's checked out:
  /// what a look at them tells them apart by ([_look]).
  final _seenWork = <int, _WorkRead>{};

  /// The repository each folder is in, as git said, by the folder, one
  /// that's there; null for one in none (S130). Each stands while the
  /// nearest `.git` around the folder says what it did as git said it
  /// ([_dotGitOf]; S845).
  final _said = <String, ({String? dotGit, Repository? repository})>{};

  /// When each base a chat's work was read against was committed, by
  /// its sha (S130).
  final _committedAt = <String, DateTime?>{};

  /// Each team's review's units (S131; [_unitsNow]), by its page's id, in
  /// its units' order.
  final _units = <int, List<ReviewUnit>>{};

  /// Each review's force pushes (S200; [_keepPushes]), by its page's id and
  /// their folder's key, oldest first, read from their rows once, as that
  /// folder's are first asked ([_pushesIn]).
  final _pushes = <int, Map<String, Future<List<ReviewPush>>>>{};

  /// The units' moves (S131): a team's review reads its units again.
  StreamSubscription<TeamUnit>? _unitMoves;

  var _closed = false;

  /// The git the reviews read with: what the chats' folders don't commit
  /// is read as one commit over their heads, in the server's own store
  /// (S130; [_store]), its alternate.
  late final _git = ReviewGit(
    git: _decisions.git,
    environment: {
      ...?_decisions.environment,
      'GIT_ALTERNATE_OBJECT_DIRECTORIES': _store,
    },
    starts: _decisions._starts,
  );

  /// The git a PR's clone is fetched with, its objects its own alone.
  late final _clone = ReviewGit(
    git: _decisions.git,
    environment: _decisions.environment,
    starts: _decisions._starts,
  );

  /// The server's own store of what the chats' folders don't commit
  /// (S130; ReviewGit.notCommitted), under its data directory.
  String get _store => '${_decisions.directory}/reviews/objects';

  late final _worktrees = ReviewWorktrees(
    git: _decisions.git,
    environment: _decisions.environment,
    starts: _decisions._starts,
  );

  PageService get _pages => _decisions.pages;

  /// The projects' work, as Code's Work lists it (S130).
  late final _work = _WorkRows(this);

  /// A PR's own parts of its review (S258): its Conversation, GitHub's
  /// threads, your drafts for GitHub, and Post review.
  late final _github = _PullGitHub(this);

  /// The PRs' checks, their reviews' and their rows' (S698).
  late final _checks = _PullChecks(this);

  /// Those of them you opened, with their logs (S970).
  late final _opened = _OpenedChecks(this);

  /// The issues the PRs under review close (S980).
  late final _closes = _PullCloses(this);

  /// The projects' open PRs, as their PRs views list them (S556).
  late final _lanes = _PullLanes(this);

  /// What you do to a PR on GitHub, from its review or its row (S1006).
  late final _acts = _PullActs(this);

  /// What's known of each PR, whoever read it (S1022).
  late final _known = _KnownPulls(this);

  /// What the reviews' cards say beside their code (S1022).
  late final _cardSays = _ReviewCards(this);

  /// What each chat is on, on GitHub (S1027).
  late final _ons = _ChatOns(this);

  /// A PR's review held by no chat, and its gives (S567).
  late final _gives = _ReviewGives(this);

  /// Opens project [projectId]'s review of its PR #[number] from its row
  /// (S567; [_ReviewGives.openPull]): as it stands, or new, held by no
  /// chat. Returns its page.
  Future<Page> openPull(int projectId, int number) =>
      _gives.openPull(projectId, number);

  /// Keeps [ask] as PR review [pageId]'s ask, its box's words, for every
  /// device (S567; [_ReviewGives.setAsk]).
  Future<void> setAsk(int pageId, String ask) => _gives.setAsk(pageId, ask);

  /// Ask an agent: gives PR review [pageId] to chat [chatId] with [ask]
  /// (S567; [_ReviewGives.giveTo]), once for the app's [sendId] (S714), about
  /// its check [check] when given (S970). Returns its page.
  Future<Page> giveTo(
    int pageId,
    int chatId,
    String ask, {
    List<MessageChip> chips = const [],
    bool keepAsk = true,
    String? sendId,
    String? check,
  }) => _gives.giveTo(
    pageId,
    chatId,
    ask,
    chips: chips,
    keepAsk: keepAsk,
    sendId: sendId,
    check: check,
  );

  /// New reviewer: starts [request]'s chat and gives it PR review [pageId]
  /// (S567; [_ReviewGives.startReviewer]), once for the app's [sendId]
  /// (S591), about its check [check] when given (S970). Returns its agent.
  Future<AgentView> startReviewer(
    int pageId,
    LaunchRequest request, {
    bool keepAsk = true,
    String? sendId,
    String? check,
  }) => _gives.startReviewer(
    pageId,
    request,
    keepAsk: keepAsk,
    sendId: sendId,
    check: check,
  );

  /// Undo of a give: PR review [pageId] is yours again, a reviewer New
  /// reviewer started deleted (S567; [_ReviewGives.takeBack]). Returns its
  /// page.
  Future<Page> takeBack(int pageId) => _gives.takeBack(pageId);

  /// The issues their PRs close, at a glance, and your replies (S569).
  late final _glances = _IssueGlances(this);

  /// A project's open issues, from the server's copy of its repository's
  /// (S579).
  late final _issueLists = _IssueLists(this);

  /// Each issue's page, your notes on its words (S591).
  late final _issuePages = _IssuePages(this);

  /// How far you've read each issue, and the words in its box (S591).
  late final _issueBoxes = _IssueBoxes(this);

  /// Check [id] of PR review [pageId], as `reviews.watchCheck` streams it
  /// (S970; [_OpenedChecks.watch]).
  Stream<ReviewCheckEvent> watchCheck(int pageId, String id) =>
      _opened.watch(pageId, id);

  /// Lines [from] to [to] of check [id]'s log of PR review [pageId] (S970;
  /// [_OpenedChecks.lines]).
  Future<ReviewCheckLines> checkLines(
    int pageId,
    String id,
    int from,
    int to,
  ) => _opened.lines(pageId, id, from, to);

  /// The lines of check [id]'s log of PR review [pageId] that hold [words]
  /// (S970; [_OpenedChecks.find]).
  Future<ReviewCheckFound> checkFind(int pageId, String id, String words) =>
      _opened.find(pageId, id, words);

  /// The files that [paths], of check [id]'s log of PR review [pageId], name
  /// (S970; [_OpenedChecks.filesNamed]).
  Future<List<String?>> checkFiles(
    int pageId,
    String id,
    List<String> paths,
  ) => _opened.filesNamed(pageId, id, paths);

  /// What you haven't posted on GitHub (S709).
  late final _unposted = _Unposted(this);

  /// Which of a review's commits aren't on GitHub yet (S793).
  late final _onGitHub = _OnGitHub(this);

  /// What you haven't posted in project [projectId], or in every one with
  /// none, as `unposted.watch` streams it (S709; [_Unposted]): a snapshot
  /// of its rows, then each as it changes, comes or goes.
  Stream<UnpostedEvent> unposted(int? projectId) => _unposted.watch(projectId);

  /// Delete: takes away all that's kept here of unposted row [key] (S709;
  /// [_Unposted.drop]). Returns what [restoreUnposted] takes.
  Future<String> dropUnposted(String key) => _unposted.drop(key);

  /// Deletes the draft in note [note]'s thread of review [pageId] (A670;
  /// [_Unposted.dropDraft]). Returns what [restoreUnposted] takes.
  Future<String> dropDraft(int pageId, String note) =>
      _unposted.dropDraft(pageId, note);

  /// Deletes your reply to project [projectId]'s issue [number] (A670;
  /// [_Unposted.dropReply]). Returns what [restoreUnposted] takes.
  Future<String> dropIssueReply(
    int projectId,
    int number, {
    String? repository,
  }) => _unposted.dropReply(projectId, number, repository: repository);

  /// Undo of the [dropUnposted] that returned [dropped] (S709;
  /// [_Unposted.restore]).
  Future<void> restoreUnposted(String dropped) => _unposted.restore(dropped);

  /// Project [projectId]'s open PRs, as `pullRequests.watch` streams them
  /// (S556; [_PullLanes]): a snapshot of their rows, then each row as it
  /// changes, comes or goes, and `read` once they're read from GitHub.
  Stream<PullRequestEvent> pullRequests(int projectId) =>
      _lanes.watch(projectId);

  /// Pins project [projectId]'s open PR [number] after those pinned, or
  /// with [pinned] false unpins it, for every device (S556).
  Future<void> pinPullRequest(
    int projectId,
    int number, {
    required bool pinned,
  }) => _lanes.pin(projectId, number, pinned: pinned);

  /// Ignores project [projectId]'s open PR [number] until your review is
  /// asked for again, or with [ignored] false brings it back, for every
  /// device (S876).
  Future<void> ignorePullRequest(
    int projectId,
    int number, {
    required bool ignored,
  }) => _lanes.ignore(projectId, number, ignored: ignored);

  /// Does [act] to the PR at [on] on GitHub, as you, a close with its [word]
  /// (S1006; [_PullActs.act]). Returns how it stands then.
  Future<PullRequestStanding> pullAct(
    PullRequestPlace on,
    PullRequestAct act, {
    String? word,
  }) => _acts.act(on, act, word: word);

  /// Asks [people] and [teams] for their review of the PR at [on] (S1006;
  /// [_PullActs.ask]). Returns how it stands then.
  Future<PullRequestStanding> askForReview(
    PullRequestPlace on, {
    required List<String> people,
    required List<String> teams,
  }) => _acts.ask(on, people: people, teams: teams);

  /// Takes back the ask for a review of the PR at [on] from [people] and
  /// [teams] (S1006; [_PullActs.takeBack]). Returns how it stands then.
  Future<PullRequestStanding> takeAskBack(
    PullRequestPlace on, {
    required List<String> people,
    required List<String> teams,
  }) => _acts.takeBack(on, people: people, teams: teams);

  /// Whose review of the PR at [on] you can ask for, by [find] (S1006;
  /// [_PullActs.people]).
  Future<List<PullRequestPerson>> pullPeople(
    PullRequestPlace on,
    String find,
  ) => _acts.people(on, find);

  /// Project [projectId]'s Collaborators list, as
  /// `pullRequests.collaborators` streams it (S556): the list whole, then
  /// again as a login comes, goes or moves.
  Stream<CollaboratorsEvent> collaborators(int projectId) =>
      _lanes.collaborators(projectId);

  /// Adds [login] to project [projectId]'s Collaborators list, under Added
  /// by you, its PRs' rows moving to Collaborators (S556).
  Future<void> addCollaborator(int projectId, String login) =>
      _lanes.addLogin(projectId, login);

  /// Takes [login] off project [projectId]'s Collaborators list, a member
  /// from GitHub's or one you added, its PRs' rows moving to Community
  /// (S556).
  Future<void> removeCollaborator(int projectId, String login) =>
      _lanes.removeLogin(projectId, login);

  /// Project [projectId]'s issue [number] at a glance, as `issues.watch`
  /// streams it (S569; [_IssueGlances]): as GitHub has it, with your
  /// reply, then again as either moves.
  /// With its [repository], as every call of an issue here, it's that one's,
  /// whichever the project reads now (S709).
  Stream<IssueGlance> issue(int projectId, int number, {String? repository}) =>
      _glances.watch(projectId, number, repository: repository);

  /// Keeps [words] as your reply to project [projectId]'s issue [number],
  /// its one draft, for every device (S569), in place of the one that waits, or
  /// with [joins] under it (A620), and the draft of its box that it [takes]
  /// goes (A784): nothing reaches GitHub. It answers [words] as they were kept
  /// (A804; [_IssueGlances.reply]).
  Future<String> replyToIssue(
    int projectId,
    int number,
    String words, {
    String? repository,
    bool joins = false,
    int? takes,
  }) => _glances.reply(
    projectId,
    number,
    words,
    repository: repository,
    joins: joins,
    takes: takes,
  );

  /// The words in project [projectId]'s issue [number]'s box become your
  /// reply to it (S709; [_IssueGlances.replyFromBox]).
  Future<void> replyToIssueFromBox(
    int projectId,
    int number, {
    String? repository,
  }) => _glances.replyFromBox(projectId, number, repository: repository);

  /// Discards your reply to project [projectId]'s issue [number] (S569):
  /// it never reaches GitHub.
  Future<void> discardIssueReply(
    int projectId,
    int number, {
    String? repository,
  }) => _glances.discard(projectId, number, repository: repository);

  /// Post's sheet for your reply to project [projectId]'s issue [number],
  /// read again as it opens (S569).
  Future<IssuePostSheet> issuePostSheet(
    int projectId,
    int number, {
    String? repository,
  }) => _glances.sheet(projectId, number, repository: repository);

  /// Post: your reply to project [projectId]'s issue [number] goes to
  /// GitHub as your comment, once, while it reads [words] (S569).
  Future<void> postIssueReply(
    int projectId,
    int number, {
    required String words,
    String? repository,
  }) => _glances.post(
    projectId,
    number,
    words: words,
    repository: repository,
  );

  /// Project [projectId]'s open issues, as `issues.watchOpen` streams
  /// them (S579; [_IssueLists]): the copy's rows, with your looks, then
  /// each as it moves.
  Stream<IssuesEvent> openIssues(int projectId) =>
      _issueLists.watchOpen(projectId);

  /// You left [tab] of project [projectId]'s Issues view, shown what came
  /// up to [upTo]: its look moves there, never back (S579).
  Future<void> lookedAtIssues(int projectId, IssueTab tab, DateTime upTo) =>
      _issueLists.lookedAt(projectId, tab, upTo);

  /// Find in [tab] of project [projectId]'s Issues view, over the copy
  /// (S579).
  Future<List<IssueFound>> findIssues(
    int projectId,
    IssueTab tab,
    String words,
  ) => _issueLists.find(projectId, tab, words);

  /// Find in [tab] of project [projectId]'s Issues view, over the copy, with
  /// what matches in the others (S1020).
  Future<IssuesFound> findAllIssues(
    int projectId,
    IssueTab tab,
    String words,
  ) => _issueLists.findAll(projectId, tab, words);

  /// Start: project [projectId]'s issue [number] given to chat [chatId]
  /// with [ask] (S579) and its [chips] (S757), once for the app's [sendId]
  /// (S591).
  Future<void> giveIssueTo(
    int projectId,
    int number,
    int chatId,
    String ask, {
    List<MessageChip> chips = const [],
    String? sendId,
  }) => _issueLists.giveTo(
    projectId,
    number,
    chatId,
    ask,
    chips: chips,
    sendId: sendId,
  );

  /// Start on New coordinator: [request]'s chat started for project
  /// [projectId]'s issue [number], given it (S579), with your first [note]
  /// on it, once for the app's [sendId] (S591); returns its agent.
  Future<AgentView> startIssueCoordinator(
    int projectId,
    int number,
    LaunchRequest request, {
    FirstNote? note,
    String? sendId,
  }) => _issueLists.startCoordinator(
    projectId,
    number,
    request,
    note: note,
    sendId: sendId,
  );

  /// Opens project [projectId]'s issue [number]'s page (S591;
  /// [_IssuePages.open]): the one it has, or a new one. Returns it.
  Future<Page> openIssue(int projectId, int number, {String? repository}) =>
      _issuePages.open(projectId, number, repository: repository);

  /// Your first [note] on project [projectId]'s issue [number], and chat
  /// [chatId], which answers it (S591; [_IssuePages.noteTo]). Returns the
  /// note's entry.
  Future<PageEntry> noteIssueTo(
    int projectId,
    int number,
    int chatId,
    FirstNote note, {
    String? sendId,
  }) => _issuePages.noteTo(
    projectId,
    number,
    chatId,
    note,
    sendId: sendId,
  );

  /// The chat that holds project [projectId]'s issue [number]'s page; null
  /// for none.
  int? chatOfIssue(int projectId, int number) =>
      _issuePages.chatOf(projectId, number);

  /// Draft reply on project [projectId]'s issue [number], in note [note]'s
  /// thread, or for the whole issue with none (S591;
  /// [_IssuePages.askDraft]). Returns its entry.
  Future<PageEntry> askIssueDraft(
    int projectId,
    int number,
    String? note,
    String text, {
    List<MessageChip> chips = const [],
    String? repository,
    String? sendId,
    bool keepsDraft = false,
    int? takes,
  }) => _issuePages.askDraft(
    projectId,
    number,
    note,
    text,
    chips: chips,
    repository: repository,
    sendId: sendId,
    keepsDraft: keepsDraft,
    takes: takes,
  );

  /// You've read project [projectId]'s issue [number] up to [upTo] (S591;
  /// [_IssueBoxes.seen]).
  Future<void> seenIssue(
    int projectId,
    int number,
    int upTo, {
    String? repository,
  }) => _issueBoxes.seen(projectId, number, upTo, repository: repository);

  /// Replaces the words in project [projectId]'s issue [number]'s box
  /// (S591; [_IssueBoxes.setDraft]). Returns the draft stored.
  Future<ChatDraft> setIssueDraft(
    int projectId,
    int number,
    String text, {
    required bool note,
    String? repository,
    List<DraftImage>? images,
    List<MessageChip>? chips,
    String? extra,
    DraftTyped? typed,
  }) => _issueBoxes.setDraft(
    projectId,
    number,
    text,
    note: note,
    repository: repository,
    images: images,
    chips: chips,
    extra: extra,
    typed: typed,
  );

  /// The ids of the pictures the issues' boxes hold (S748;
  /// [_IssueBoxes.pictures]).
  Future<Set<String>> issuePictures() => _issueBoxes.pictures();

  /// Undo of Start: project [projectId]'s issue [number] linked to no chat
  /// (S579).
  Future<void> takeIssueBack(int projectId, int number) =>
      _issueLists.takeBack(projectId, number);

  /// The numbers of the issues started in chat [chatId], oldest first, as
  /// its row names them (S579).
  List<int> issuesOfChat(int chatId) => _issueLists.issuesOf(chatId);

  /// What you gave chat [chatId] last to work on, and when, as its row says
  /// it until someone writes there (S900; ChatList.givenOf): a review Ask an
  /// agent or New reviewer gave it, as its card does, or an issue Start did.
  /// Null for none, and once Undo took it back.
  ({DateTime at, String words})? givenTo(int chatId) {
    var newest = _issueLists._startedIn(chatId);
    for (final MapEntry(key: pageId, value: row) in _rows.entries) {
      final page = _pages._rows[pageId];
      if (row.givenBefore == null || page?.holder != chatId) continue;
      final at = page!.heldSince;
      if (newest == null || at.isAfter(newest.at)) {
        newest = (at: at, words: 'Review · ${row.title ?? page.topic}');
      }
    }
    return newest;
  }

  /// Project [projectId]'s work, as `reviews.work` streams it (S130;
  /// [_WorkRows]): a snapshot of its rows, then each row as it changes or
  /// goes.
  Stream<WorkEvent> work(int projectId) => _work.watch(projectId);

  /// What chat [chatId] is on, on GitHub, as `chat.watchOn` streams it (S1027;
  /// [_ChatOns]).
  Stream<ChatOn> chatOn(int chatId) => _ons.watch(chatId);

  /// × on what you linked in chat [chatId] (S1027; [_ChatOns.unlink]).
  Future<void> unlink(int chatId, String repository, int number) =>
      _ons.unlink(chatId, repository, number);

  /// Review [pageId] moved: its row of its project's work is read again
  /// (S130), and its page is told again once why it waits on you moved
  /// ([_waitsMoved]).
  void _workMoved(int pageId) {
    _work.moved(pageId);
    _waitsMoved(pageId);
  }

  /// Each review's page's tell of why it waits on you, under way, by its
  /// page: one after another, so the last tells it as it stands.
  final _waitsTold = <int, Future<void>>{};

  /// Tells review [pageId]'s page again, to every app following the pages,
  /// once why it waits on you, or since when, moved ([_waitsOf]; A188), as
  /// its row in Code's Work moves with it.
  void _waitsMoved(int pageId) {
    if (_closed) return;
    final told = (_waitsTold[pageId] ?? Future<void>.value())
        .then((_) async {
          final page = _pages._rows[pageId];
          if (_closed || page == null) return;
          final waits = await _pageWaitsOf(page);
          // Its card says where its row in Work stands, of one that has a row.
          if (_waitsCounted[pageId] != null) {
            _cardSays.waitsRead(pageId, waits: waits != null);
          }
          if (waits?.why == page.waits && waits?.since == page.waitsSince) {
            return;
          }
          await _decisions._write(() async {
            if (_pages._rows[pageId] case final page?) await _pages._told(page);
          });
        })
        .catchError((Object error) {
          _decisions._log('could not tell review $pageId\'s page: $error');
        });
    _waitsTold[pageId] = told;
    unawaited(
      told.whenComplete(() {
        if (_waitsTold[pageId] == told) _waitsTold.remove(pageId);
      }),
    );
  }

  /// How many files' blames run at once.
  static const _blamesAtOnce = 4;

  /// How many of a review's sources its read has under way at once
  /// ([_compute]).
  static const _sourcesAtOnce = 4;

  /// A change too long to show whole comes folded, with none of its lines
  /// ([ReviewFile.folded]; S202): past this many changed lines, as
  /// the first design's `GENERATED_MAX_LINES`, or past [foldPastBytes] bytes of
  /// its lines' text, 1 MB, each line's with its newline, as GitHub folds
  /// its large diffs.
  static const foldPastLines = 20000;
  static const foldPastBytes = 1000000;

  /// A PR's URL on GitHub: its owner, repository and number.
  static final _pullUrl = RegExp(
    r'^https://github\.com/([A-Za-z0-9_.-]+)/([A-Za-z0-9_.-]+)/pull/'
    r'([1-9][0-9]*)(?:[/?#].*)?$',
  );

  /// Takes the rows kept, [rows], their chats' work's [folders] and their
  /// teams' [units] (S131), as the decisions' start reads them.
  void _take(
    List<Review> rows,
    List<ReviewFolder> folders,
    List<ReviewUnit> units,
  ) {
    _rows
      ..clear()
      ..addEntries([for (final row in rows) MapEntry(row.pageId, row)]);
    _folders.clear();
    _away.clear();
    for (final folder in folders) {
      if (folder.away) {
        (_away[folder.pageId] ??= {})[folder.folder] = folder;
      } else {
        (_folders[folder.pageId] ??= []).add(folder);
      }
    }
    for (final pageId in _folders.keys.toList()) {
      _folders[pageId] = _ordered(pageId, _folders[pageId]!);
    }
    _units.clear();
    for (final unit in units) {
      (_units[unit.pageId] ??= []).add(unit);
    }
  }

  /// Lets go of what's held of review [pageId], whose project was deleted
  /// (S837).
  void _forgetPage(int pageId) {
    for (final Map<int, Object?> held in [
      _rows,
      _read,
      _askedBy,
      _carried,
      _olderBases,
      _viewers,
      _openedBy,
      _folders,
      _away,
      _leftOut,
      _seenWork,
      _units,
      _waitsCounted,
    ]) {
      held.remove(pageId);
    }
    _cardSays.forget(pageId);
    _noteCommits.remove(pageId)?.ignore();
    _pushes.remove(pageId)?.values.forEach((read) => read.ignore());
    _issuePages._places.remove(pageId);
  }

  /// Lets go of what's held of project [projectId]'s work, PRs and issues, and
  /// reads them no more, as it's deleted (S837).
  void _forgetProject(int projectId) {
    _work._rows.remove(projectId);
    _lanes._polls.remove(projectId)?.cancel();
    _lanes._projects.remove(projectId);
    _lanes._standings.remove(projectId);
    _issueLists._polls.remove(projectId)?.cancel();
    _issueLists._links.remove(projectId);
    _issueLists._shown.remove(projectId);
    _issueLists._repositories.remove(projectId);
    _issueLists._names.remove(projectId);
    _glances._replies.removeWhere((key, _) => key.projectId == projectId);
    _glances._read.removeWhere((key, _) => key.projectId == projectId);
    _glances._alone.removeWhere((key, _) => key.projectId == projectId);
    _issueBoxes._rows.removeWhere((key, _) => key.projectId == projectId);
    _unposted._forgetProject(projectId);
  }

  /// [folders], review [pageId]'s, in its order: the one its chat started
  /// in first, its row's, then by when each joined.
  List<ReviewFolder> _ordered(int pageId, List<ReviewFolder> folders) {
    final anchor = _rows[pageId]?.folder;
    return [
      ...folders.where((folder) => folder.folder == anchor),
      ...folders.where((folder) => folder.folder != anchor),
    ];
  }

  /// Follows the chats, the fleet and the units for the reviews, once the
  /// rows were read; their heads wait for [_followAll] (S545).
  void _start() {
    if (_decisions.agents case final agents?) {
      for (final chat in agents.chats.values) {
        _resting[chat.id!] = _rests(chat);
      }
      _chatMoves = agents.chatChanges.listen(_chatMoved);
      _turns = agents.followWhole(agents.turnsEnded, _turned);
      // The decisions start before the agents read their chats, as the
      // server starts: each review's page is summed again once they are.
      if (agents.isLoaded) {
        _issueLists.chatsLoaded();
      } else {
        unawaited(
          agents.loaded.then((_) {
            _waitsLoaded();
            _issueLists.chatsLoaded();
          }, onError: (_) {}),
        );
      }
    }
    _waitsLoaded();
    _unitMoves = _decisions.teamUnits?.changes.listen(_unitMoved);
  }

  /// Sweeps what the reviews left ([leftoversCleared]), then follows the
  /// head of each review its chat holds, not closed (S291): each reads its
  /// head as it starts, as it may have moved while the server was stopped.
  /// Once the server's start sets off what follows git
  /// (DecisionService.follow, S545).
  void _followAll() {
    _cleared = _clearLeftovers();
    // Read ahead of the first look at one of somebody else's pull requests.
    if (_rows.values.any(
      (row) => row.closed == null && !_whose.mayRun(row.pageId),
    )) {
      unawaited(_whose.learn());
    }
    for (final pageId in _rows.keys.toList()) {
      if (_pages._rows[pageId]?.droppedAt == null &&
          _rows[pageId]?.closed == null) {
        _follow(pageId);
      }
    }
    _cardSays.follow();
  }

  /// Ends what the reviews follow, then their work under way: a read has
  /// git write under the data directory what a folder doesn't commit
  /// ([_store]), so once this is done nothing of theirs writes there
  /// (S681).
  Future<void> _close() async {
    _closed = true;
    await _chatMoves?.cancel();
    await _turns?.cancel();
    await _unitMoves?.cancel();
    // Taken first: a drop's stop may take its own while these end.
    final follows = [..._follows.values];
    _follows.clear();
    for (final follow in follows) {
      await follow.stop();
    }
    await _whose.close();
    await _servers.close();
    await _work.close();
    await _heads.close();
    await _atRest.close();
    await _workEnded();
    await Future.wait([..._waitsTold.values]);
    await _github.close();
    await _checks.close();
    await _opened.close();
    await _closes.close();
    await _known.close();
    await _ons.close();
    await _lanes.close();
    await _glances.close();
    await _issueLists.close();
    await _issuePages.close();
    await _issueBoxes.close();
    await _unposted.close();
    await _onGitHub.close();
    await _views.close();
    await _cards.close();
  }

  /// Done once no work of the reviews is under way, the start's clearing
  /// among it, nor any it gave another of their queues as it ended.
  Future<void> _workEnded() async {
    await _cleared;
    final queues = [_notesRead, _queues, _bases, _behind, _clones];
    while (queues.any((queue) => !queue.isIdle)) {
      await Future.wait([for (final queue in queues) queue.idle]);
    }
  }

  /// Opens the review of chat [chatId]'s work on it, as its row in Code and
  /// its team's cards do (`reviews.open`; S130): every folder its agent worked
  /// in that holds changes of its own ([_foldersOf]), its branch's commits
  /// beyond its base and what isn't committed yet; a coordinator's with a
  /// team, its team's (S131; [_openTeam]). Its own, open already, is
  /// brought back, as a page's open does. Returns its page.
  ///
  /// Throws [AgentException]: `notFound` for no such chat; `invalid` for a
  /// chat in no project ([_inProject]), with no review yet and no folder
  /// holding its changes, or a team's coordinator on no branch.
  Future<Page> openForChat(int chatId) async {
    await _decisions._read.future;
    final chat = await _decisions._liveChat(chatId);
    final caller = _inProject(
      DecisionService._callerFor(chat),
      'chat $chatId is in no project',
    );
    final opened = await _openBranch(caller);
    return _pages._pageOf(caller.place, opened.topic)!;
  }

  /// [caller], while its chat is in a project. Throws [AgentException]
  /// `invalid` for one in none, whose folder no project's repository
  /// holds (S355), [which] naming it: a review reads a repository.
  static _Caller _inProject(_Caller caller, String which) {
    if (caller.projectId == null) {
      throw DecisionService._invalid(
        '$which: a review reads a project\'s repository, and its folder is in '
        'none',
      );
    }
    return caller;
  }

  /// Opens a review on the caller's chat, as `ruddr review open` does: of
  /// the PR at [url], or of the caller's work with none, as
  /// [openForChat]; with [branch] or [repo], of that local branch
  /// ([_openLocal]; S283), the CLI's folder [cwd] where a path is read
  /// from. Returns the CLI's line, as `review-picker · review`, with
  /// `· back` or `· moved here` as `ruddr page open` says them; a
  /// branch's ends with how to close it, which no PR's close does for it
  /// (S291; [closeFor]). Its agent asked you to look at it (S130): it
  /// waits on you until you open it, unless a device has it open.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` as [openForChat], for a [url] of no PR, a server that
  /// reads no GitHub, or a PR gh can't read, `unavailable` where another go
  /// may (what git can't read, its agent is told after: [_bringCodeIn]);
  /// `invalid` too for a [url] with a local branch's flags, a
  /// [base] with neither [branch] nor [repo], and as [_openLocal].
  Future<String> openFor(
    String token,
    String? url, {
    String? cwd,
    String? branch,
    String? repo,
    String? base,
  }) async {
    final caller = _inProject(
      await _decisions._callerOf(token),
      'your chat is in no project',
    );
    final pull = url?.trim() ?? '';
    final local = branch != null || repo != null;
    if (pull.isNotEmpty && (local || base != null)) {
      throw DecisionService._invalid(
        'a PR\'s URL takes no --branch, --repo or --base: a PR is read '
        'from GitHub',
      );
    }
    if (base != null && !local) {
      throw DecisionService._invalid(
        '--base names where a local branch\'s changes start: give it '
        '--branch <name> or --repo <path>',
      );
    }
    // Its ask written as the review is, waiting for none of its reads
    // (S606; [_openOn]).
    final opened = local
        ? await _openLocal(
            caller,
            cwd: cwd ?? caller.folder,
            branch: branch,
            repo: repo,
            base: base,
            asks: true,
          )
        : pull.isEmpty
        ? await _openBranch(caller, asks: true)
        : await _openPull(caller, pull, asks: true);
    final pageId = _pages._pageOf(caller.place, opened.topic)?.id;
    if (_rows[pageId]?.source case ReviewSource.branch || ReviewSource.local) {
      return '${opened.line} · close it with ruddr review close '
          '${opened.topic} once its work is done';
    }
    return opened.line;
  }

  /// Opens the review of [caller]'s work, on its chat (S130): its own,
  /// brought back, else a new one of its folders now, under
  /// `review-<branch>` of its first, numbered past the topics other pages
  /// hold, as each chat's work is its own.
  Future<({String topic, String line})> _openBranch(
    _Caller caller, {
    bool asks = false,
  }) async {
    await _decisions._read.future;
    // A coordinator's work is its team's (S131).
    if (!caller.member && await _leadsTeam(caller.chatId)) {
      return _openTeam(caller, asks: asks);
    }
    final anchor = await _topOf(caller.folder) ?? caller.folder;
    final held = _workOf(caller.chatId);
    final folders = held == null
        ? await _foldersOf(caller.chatId, anchor: anchor)
        : const <ReviewFolder>[];
    if (held == null && folders.isEmpty) {
      throw DecisionService._invalid(
        'no folder holds your work yet: a review opens once one you started '
        'in, wrote in or ran commands in holds a change of yours, on a '
        'branch of your project\'s repository; what stood there before your '
        'chat began is its branch\'s: `ruddr review open --branch <name>`',
      );
    }
    final Review review;
    final String topic;
    if (held != null) {
      review = _rows[held]!;
      topic = _pages._rows[held]!.topic;
    } else {
      final first = folders.first;
      topic = _freeTopic(caller.place, 'review-${_slugOf(first.branch)}');
      review = Review(
        pageId: 0,
        source: ReviewSource.branch,
        folder: anchor,
        branch: first.branch,
        baseBranch: first.baseBranch,
        base: first.base,
        head: first.uncommitted ?? first.head,
      );
    }
    return _openOn(
      caller,
      topic,
      review,
      folders: folders,
      asks: asks,
      same: (kept) async => kept.pageId == held,
    );
  }

  /// Whether chat [chatId] leads a team (S131): a member of its, not
  /// deleted.
  Future<bool> _leadsTeam(int chatId) async {
    if (_decisions.agents case final agents?) {
      return agents.chats.values.any(
        (chat) => chat.coordinatorChatId == chatId && chat.deletedAt == null,
      );
    }
    final members = await _decisions.withSession(
      (session) => Chat.db.count(
        session,
        where: (t) =>
            t.coordinatorChatId.equals(chatId) & t.deletedAt.equals(null),
      ),
    );
    return members > 0;
  }

  /// Opens the review of [caller]'s team's work, on its chat (S131;
  /// review.md, Round 3): its own, brought back, else a new one under
  /// `team-<its chat's name>`, numbered past the topics other pages hold,
  /// reading what landed on its place's branch beyond its default branch,
  /// and its units ([_readTeam]): its team's worktree when its settings
  /// name one (S134), else its folder ([_teamTopOf]).
  ///
  /// Throws [AgentException] `invalid` for a folder on no branch of a
  /// repository.
  Future<({String topic, String line})> _openTeam(
    _Caller caller, {
    bool asks = false,
  }) async {
    final held = _teamOf(caller.chatId);
    final Review review;
    final String topic;
    if (held != null) {
      review = _rows[held]!;
      topic = _pages._rows[held]!.topic;
    } else {
      final top = await _teamTopOf(caller.chatId, caller.folder);
      final landed = top == null ? null : await _landedIn(top);
      if (top == null || landed == null) {
        throw DecisionService._invalid(
          '${top ?? caller.folder} is on no branch of a repository: a team\'s review '
          'reads its units at its coordinator\'s HEAD there',
        );
      }
      final chat =
          _decisions.agents?.chat(caller.chatId) ??
          await _decisions.withSession(
            (session) => Chat.db.findById(session, caller.chatId),
          );
      topic = _freeTopic(
        caller.place,
        'team-${_slugOf(chat?.name ?? 'work')}',
      );
      review = Review(
        pageId: 0,
        source: ReviewSource.team,
        folder: top,
        title: 'The team\'s work',
        branch: landed.branch,
        baseBranch: landed.baseBranch,
        base: landed.base,
        head: landed.head,
      );
    }
    return _openOn(
      caller,
      topic,
      review,
      asks: asks,
      same: (kept) async => kept.pageId == held,
    );
  }

  /// The top of the working tree coordinator [chatId]'s team's units are
  /// checked at (S134; [TeamUnits.folderOf]), [folder]'s with no units to
  /// say; null for one in no repository.
  Future<String?> _teamTopOf(int chatId, String folder) async =>
      _topOf(await _decisions.teamUnits?.folderOf(chatId) ?? folder);

  /// The page of coordinator [chatId]'s team's review (S131), dropped or
  /// not; null for none.
  int? _teamOf(int chatId) {
    for (final MapEntry(key: pageId, value: row) in _rows.entries) {
      if (row.source == ReviewSource.team &&
          _pages._rows[pageId]?.holder == chatId) {
        return pageId;
      }
    }
    return null;
  }

  /// The page of chat [chatId]'s own review of its work (S130), dropped
  /// or not; null for none.
  int? _workOf(int chatId) {
    for (final MapEntry(key: pageId, value: row) in _rows.entries) {
      if (row.source == ReviewSource.branch &&
          _pages._rows[pageId]?.holder == chatId) {
        return pageId;
      }
    }
    return null;
  }

  /// [topic], or the first of `<topic>-2`, `<topic>-3` and on that no page
  /// of project [projectId] holds.
  String _freeTopic(int projectId, String topic) {
    if (_pages._pageOf(projectId, topic) == null) return topic;
    for (var n = 2; ; n++) {
      if (_pages._pageOf(projectId, '$topic-$n') == null) return '$topic-$n';
    }
  }

  /// Opens the review of the PR at [url] on [caller]'s chat: the one it
  /// has, brought back as its row stands, with no read of GitHub, which its
  /// follow reads after; else a new one, once GitHub said what the PR is
  /// ([_pullReview]). Its code is read after either way (S712;
  /// [_bringCodeIn]).
  Future<({String topic, String line})> _openPull(
    _Caller caller,
    String url, {
    bool asks = false,
  }) async {
    final address = _addressOf(url);
    if (address == null) {
      throw DecisionService._invalid(
        '"$url" is no PR\'s URL: one is '
        'https://github.com/<owner>/<repository>/pull/<number>',
      );
    }
    final topic = _pullTopicOf(address);
    _clone.askAgain();
    await _decisions._read.future;
    final held = _rows[_pages._pageOf(caller.place, topic)?.id];
    final (review: review, pull: pull) = held != null && held.url == address.url
        ? (review: held, pull: null)
        : await _pullReview(address);
    return _openOn(
      caller,
      topic,
      review,
      pull: pull,
      asks: asks,
      same: (held) async => held.url == address.url,
    );
  }

  /// The topic of the review of the PR at [address], in its place, as
  /// `pr-rocket-sled-7`.
  static String _pullTopicOf(_PullAddress address) =>
      'pr-${_slugOf(address.repository)}-${address.number}';

  /// The review of the PR at [address] as its row is first written (S712):
  /// what GitHub says it is, its title, its branches and its head, with
  /// the card that draws ([Review.card]), and none of its code, which its
  /// first read brings in ([_bringCodeIn]), by the PR as it was read here.
  ///
  /// Throws [AgentException] as [_pullOf] does.
  Future<({Review review, _Pull? pull})> _pullReview(
    _PullAddress address,
  ) async {
    final pull = await _pullOf(address);
    _known.read(pull);
    final review = Review(
      pageId: 0,
      source: ReviewSource.pr,
      folder: _cloneOf(address),
      branch: pull.headRef,
      baseBranch: pull.baseRef,
      url: address.url,
      title: pull.title,
      author: pull.description.who,
      avatarUrl: pull.description.avatarUrl,
      association: pull.association,
      byYou: pull.byYou,
      // Where they meet is git's to say, once its code is in.
      base: pull.headSha,
      head: pull.headSha,
      // A PR closed already closes its review no more (S291).
      pullClosedAt: pull.closed?.at,
      card: switch (pull.holds) {
        (:final commits, :final files) => ChatReview(
          source: ReviewSource.pr,
          title: pull.title,
          branch: pull.headRef,
          baseBranch: pull.baseRef,
          head: pull.headSha,
          folders: 1,
          files: files,
          units: 0,
          commits: commits,
        ),
        null => null,
      },
    );
    return (review: review, pull: pull);
  }

  /// Whether the code of [row]'s PR never came in (S712): its review was
  /// opened as GitHub said what the PR is, and its first read brings its
  /// code in ([_bringCodeIn]). A closed one has none to bring.
  static bool _awaitsCode(Review row) =>
      row.source == ReviewSource.pr &&
      row.worktree == null &&
      row.closed == null;

  /// Brings the code of PR's review [pageId] in, unless it came
  /// ([_awaitsCode]; S712): the head and base branch of [pull], its PR as gh
  /// just read it, read now with none, in the server's clone of its
  /// repository, which its row takes with its base, where the head leaves
  /// that branch, and with where its worktree stands, made at its head after
  /// what it shows was read ([_askHead]; S875). Whatever reads the review
  /// reads it once it's in ([_readNow]); a server that stops halfway brings
  /// it in as it starts, as it follows its head ([_readHead]). Runs in its
  /// review's work.
  ///
  /// Where the clone holds them as [pull] names them, as the PRs list's
  /// readings fetch those of each open PR ([_PullLanes]), what the review shows
  /// waits for no fetch, nor for the work under way in the clone (S911): they're
  /// taken as they are there, and fetched beside ([_fetchBeside]). Where it
  /// doesn't, they're fetched first, before the clone's other work goes on
  /// ([_asOpening]).
  ///
  /// Throws [AgentException] for code that can't come, in the words its
  /// review shows, once the agent that holds it was told
  /// ([UnreadReviews.unread]): `invalid` for a head that shares no commit
  /// with its base branch, which reading again can't change; `unavailable`
  /// for what gh or git can't read now.
  Future<void> _bringCodeIn(int pageId, [_Pull? pull]) async {
    final row = _rows[pageId];
    final page = _pages._rows[pageId];
    if (row == null || page == null || !_awaitsCode(row)) return;
    // The step under way, which is what failed once one throws.
    var step = UnreadCause.pull;
    final _Pull read;
    final bool there;
    try {
      read = pull ?? await _pullOf(_addressOf(row.url!)!);
      step = UnreadCause.fetch;
      final (:held, :head) = await _asOpening(row.folder, () async {
        final held = await _baseIn(row.folder, read);
        return (
          held: held,
          head: held != null
              ? read.headSha
              : await _fetched(row.folder, read, of: pageId),
        );
      });
      there = held != null;
      step = UnreadCause.apart;
      final base =
          held ??
          await _git.mergeBase(row.folder, _baseRef(read.address), head) ??
          (throw DecisionService._invalid(
            '${row.url} shares no commit with ${read.baseRef}',
          ));
      step = UnreadCause.worktree;
      final worktree = await _worktrees.pathAt(
        row.folder,
        _headNameOf(page.topic),
      );
      _rows[pageId] = await _updated(
        row.copyWith(
          worktree: worktree,
          head: head,
          base: base,
          baseBranch: read.baseRef,
        ),
        (t) => [t.worktree, t.head, t.base, t.baseBranch],
      );
    } on Object catch (error) {
      final unread = switch (error) {
        AgentException() => error,
        _ => refusal(
          AgentErrorKind.unavailable,
          '${row.url} can\'t be read: $error',
          says: 'This review\'s code couldn\'t be read. Try again.',
        ),
      };
      await _toldUnread(pageId, step, unread.message);
      throw unread;
    }
    _tellComing(pageId);
    await _holdFor(pageId, row.folder);
    // Work lists it from now on.
    _workMoved(pageId);
    if (there) unawaited(_fetchBeside(pageId, read));
  }

  /// Fetches the head and base branch of [pull] beside what its review [pageId]
  /// shows of them, as the clone held them (S911). Where the head moved, or where
  /// it leaves the base branch, the review reads its head again ([_moved]), and
  /// takes both as a push: by what GitHub says of the PR then, as it may go into
  /// another branch since, and from what this fetch brought where that's what
  /// GitHub names ([_pullHead]). Nothing where its follow read the PR first. A
  /// fetch that fails is logged: the review reads its head again each
  /// [DecisionService.pullEvery].
  Future<void> _fetchBeside(int pageId, _Pull pull) async {
    final folder = _cloneOf(pull.address);
    bool isAsOpened() => switch (_rows[pageId]) {
      final row? =>
        !_closed &&
            row.closed == null &&
            row.head == pull.headSha &&
            row.baseBranch == pull.baseRef,
      null => false,
    };
    try {
      final head = await _inClone(
        folder,
        () async => isAsOpened() ? await _fetchNow(folder, pull) : null,
      );
      if (head == null || !isAsOpened()) return;
      final base = await _git.mergeBase(folder, _baseRef(pull.address), head);
      final row = _rows[pageId];
      if (row?.head != head || row?.base != base) _moved(pageId);
    } on Object catch (error) {
      _decisions._log('review $pageId: not fetched beside: $error');
    }
  }

  /// The name of the worktree the review on [topic] reads its head's code in.
  static String _headNameOf(String topic) => 'review-$topic';

  /// Has the worktree review [pageId]'s languages read made at its head, and
  /// its packages prepared, beside its work ([_HeadFolders]): a PR's, or a
  /// local branch's that's checked out nowhere. A team's units' are made as
  /// each round is read ([_unitRead]): what a server before left of their
  /// packages goes on here. None for any other, nor for one closed or
  /// dropped. Nothing it shows waits for them. Returns whether the one it reads
  /// at its head begins to be ([_HeadFolders.ask]).
  bool _askHead(int pageId) {
    final row = _rows[pageId];
    final page = _pages._rows[pageId];
    if (row == null ||
        page == null ||
        page.droppedAt != null ||
        row.closed != null) {
      return false;
    }
    for (final unit
        in row.source == ReviewSource.team
            ? _units[pageId] ?? const <ReviewUnit>[]
            : const <ReviewUnit>[]) {
      if (_heads[unit.worktree] != null) continue;
      _heads.ask(
        unit.worktree,
        _HeadLayout(
          repository: row.folder,
          name: _unitTree(pageId, unit.unit),
          at: unit.head,
          head: unit.head,
          base: unit.base,
          what: ReviewWorktrees.reviewOf([unit.unit]),
          inClone: false,
          resumed: true,
        ),
        resumes: true,
      );
    }
    final worktree = row.worktree;
    if (worktree == null ||
        (row.source != ReviewSource.pr && row.source != ReviewSource.local)) {
      return false;
    }
    return _heads.ask(
      worktree,
      _HeadLayout(
        repository: row.folder,
        name: worktree.substring(worktree.lastIndexOf('/') + 1),
        at: row.head,
        head: row.head,
        base: row.base,
        what: ReviewWorktrees.reviewOf(const []),
      ),
    );
  }

  /// Done once what a language reads of the file at [path], from the top of
  /// [source], one of review [pageId]'s, is there (S875): the folder it reads
  /// it in, and the package that holds it, prepared before the others; with
  /// no [path], all of them. At once for a folder that isn't Ruddr's. Whether
  /// there's a folder to read: past [DecisionService.packageWithin], one whose
  /// packages go on still is read without them, as after a failed one, for an
  /// answer in time. No, at once, for one that waits for your word
  /// ([_WhoseCode]).
  Future<bool> _headReady(int pageId, _Source source, [String? path]) async {
    final worktree = source.worktree;
    if (worktree == null) return true;
    if (!await _whose.letsRun(pageId)) return false;
    // The server started since it was made, or halfway through it.
    if (_heads[worktree] == null) _askHead(pageId);
    await _heads
        .ready(worktree, path)
        .timeout(_decisions.packageWithin, onTimeout: () {});
    return _heads[worktree]?.made.isCompleted ?? true;
  }

  /// The folder at [path], a review's, came further ([_HeadFolders]): its
  /// devices are told, and where its code stands, once it's [whole] where none
  /// was.
  void _folderMoved(String path, {bool whole = false}) {
    for (final row in _rows.values) {
      if (row.worktree != path) continue;
      final pageId = row.pageId;
      _tellComing(pageId);
      if (!whole || !_viewers.containsKey(pageId)) continue;
      unawaited(
        _inReview(pageId, () async {
          final read = _read[pageId];
          if (_closed || read == null || !_viewers.containsKey(pageId)) return;
          _tell(
            pageId,
            ReviewEvent(
              kind: ReviewEventKind.head,
              view: await _located(pageId, read.view),
              state: await _stateOf(pageId),
            ),
          );
        }).catchError((Object error) {
          _decisions._log('review $pageId: where its code is not told: $error');
        }),
      );
    }
  }

  /// How far review [pageId]'s code came (S875; [ReviewComing]): git's fetch,
  /// with its own count, then its files, then the worktree its cards read,
  /// and its packages, or whose word they wait for (S961). Null for a review
  /// with none to bring.
  ReviewComing? _comingOf(int pageId) {
    final row = _rows[pageId];
    if (row == null || row.closed != null) return null;
    if (_awaitsCode(row)) {
      final count = _fetching[pageId];
      return ReviewComing(
        step: ReviewComingStep.fetch,
        received: count?.done,
        objects: count?.all,
      );
    }
    final worktree = row.worktree;
    if (worktree == null) return null;
    if (_read[pageId] == null) {
      return ReviewComing(step: ReviewComingStep.files);
    }
    final folder = _heads[worktree];
    if (folder == null || !folder.begun && !folder.ended) {
      // Not asked yet since the server started, or not looked at.
      return _heads.isThere(worktree)
          ? ReviewComing(
              step: ReviewComingStep.ready,
              waitsFor: _whose.waitsFor(pageId),
            )
          : ReviewComing(step: ReviewComingStep.folder);
    }
    if (folder.why case final why?) {
      return ReviewComing(step: ReviewComingStep.ready, whyNoFolder: why);
    }
    if (folder.waits || folder.ended) {
      if (_whose.waitsFor(pageId) case final who?) {
        return ReviewComing(step: ReviewComingStep.ready, waitsFor: who);
      }
    }
    final packages = folder.packages;
    return ReviewComing(
      step: folder.ended
          ? ReviewComingStep.ready
          : packages.isEmpty
          ? ReviewComingStep.folder
          : ReviewComingStep.packages,
      packages: packages.isEmpty ? null : packages.length,
      prepared: packages.isEmpty
          ? null
          : packages.where((each) => each.ended.isCompleted).length,
      preparing: [
        for (final each in packages)
          if (each.runs) each.dir,
      ],
      failed: [
        for (final each in packages)
          if (each.why != null) each.dir,
      ],
      whyFailed: packages.any((each) => each.why != null)
          ? {for (final each in packages) each.dir: ?each.why}
          : null,
    );
  }

  /// Try again, on what of review [pageId]'s code couldn't be prepared: its
  /// folder (S933), or the packages that weren't (L725), those alone, by what
  /// may download. Its devices hear how it goes. Nothing for a review with
  /// neither.
  void prepareAgain(int pageId) {
    final row = _rows[pageId];
    final worktree = row?.worktree;
    if (row == null || row.closed != null || worktree == null) return;
    _heads.again(worktree);
  }

  /// Prepare, on review [pageId] of a PR from somebody you don't work with
  /// ([_WhoseCode.prepare]; S961).
  Future<void> prepare(int pageId) => _whose.prepare(pageId);

  /// Tells the devices that follow review [pageId] how far its code came.
  void _tellComing(int pageId) {
    if (!_isFollowed(pageId) || _views.isClosed) return;
    if (_comingOf(pageId) case final coming?) {
      _views.add((
        pageId: pageId,
        event: ReviewEvent(kind: ReviewEventKind.coming, coming: coming),
      ));
    }
  }

  /// Waits for the code of review [pageId], a PR's just opened, to come in,
  /// as a note on its lines does right after its open (S712): at once for
  /// any other. Never inside the decisions' writes, nor its review's work,
  /// as it waits for that.
  ///
  /// Throws [AgentException] as [_bringCodeIn] does.
  Future<void> _codeCame(int pageId) async {
    final row = _rows[pageId];
    if (row == null || !_awaitsCode(row)) return;
    await _inReview(pageId, () => _bringCodeIn(pageId));
  }

  /// Tells the agent that holds PR's review [pageId] that its code can't be
  /// read, in the words [why] (S712), once for each [cause] since it last
  /// asked you to look at it: one dropped, or held by no chat, tells none.
  /// One that couldn't be told is logged.
  Future<void> _toldUnread(int pageId, UnreadCause cause, String why) async {
    final page = _pages._rows[pageId];
    final chatId = page?.holder;
    if (_closed || page == null || page.droppedAt != null || chatId == null) {
      return;
    }
    try {
      await _decisions.wakes?.unread(
        chatId,
        page.topic,
        why,
        cause: cause,
        since: _rows[pageId]?.askedAt,
      );
    } on Object catch (error) {
      _decisions._log('review $pageId: its agent not told why: $error');
    }
  }

  /// Opens the review of a local branch on [caller]'s chat (S283;
  /// review.md, Any branch opens as a review, from any chat): [branch] of
  /// the repository of [repo], else of [cwd], the CLI's folder, which a
  /// relative [repo] is read from; with no [branch], the one checked out
  /// at [repo], a worktree's included. Its base is where it leaves [base],
  /// a ref of its repository, else its default branch, as a chat's
  /// work's is (L240). One review keeps each branch of a repository, by
  /// its common git folder: the same call brings it back, from another
  /// chat too, as a PR's review moves, and a [base] given replaces the
  /// one it had, while none keeps it. It's read where it's checked out,
  /// with what isn't committed there, else in the server's own clone of
  /// its repository ([_localAt]): nothing is written in the repository,
  /// and nothing is pushed.
  ///
  /// Throws [AgentException] `invalid` for a folder that isn't there or is
  /// in no repository, one on no branch, a branch the repository doesn't
  /// have, a [base] it can't read, or one the branch shares no commit
  /// with, each named.
  Future<({String topic, String line})> _openLocal(
    _Caller caller, {
    required String cwd,
    String? branch,
    String? repo,
    String? base,
    bool asks = false,
  }) async {
    await _decisions._read.future;
    final folder = switch (repo) {
      null => cwd,
      final path when path.startsWith('/') => path,
      final path => '$cwd/$path',
    };
    if (!await Directory(folder).exists()) {
      throw DecisionService._invalid('$folder is no folder here');
    }
    final repository = await _repositoryAt(folder);
    if (repository == null) {
      throw DecisionService._invalid('$folder is in no git repository');
    }
    final common = repository.gitDir;
    final name =
        branch ??
        await _git.branchOf(folder) ??
        (throw DecisionService._invalid(
          '$folder is on no branch: its HEAD is detached; name one with '
          '--branch <name>',
        ));
    final held = _localHeld(caller.place, common, name);
    final kept = held == null ? null : _rows[held];
    final baseRef = base ?? kept?.baseRef;
    // Read before anything is written: a branch or a base it can't read
    // is refused, naming it.
    final now = await _localOf(common, name, baseRef: baseRef);
    if (held != null && kept != null) {
      // Its base taken from the next read ([_readLocal]), which sees the
      // branch it's against move, and reads the review again.
      if (base != null && base != kept.baseRef) {
        await _inReview(held, () async {
          final row = _rows[held];
          if (row == null) return;
          _rows[held] = await _updated(
            row.copyWith(baseRef: base),
            (t) => [t.baseRef],
          );
        });
      }
      return _openOn(
        caller,
        _pages._rows[held]!.topic,
        _rows[held]!,
        asks: asks,
        same: (kept) async => kept.pageId == held,
      );
    }
    final topic = _freeTopic(caller.place, 'review-${_slugOf(name)}');
    final review = await _localAt(
      Review(
        pageId: 0,
        source: ReviewSource.local,
        folder: common,
        branch: name,
        baseBranch: now.baseBranch,
        repository: common,
        baseRef: base,
        base: now.base,
        head: now.head,
      ),
      now,
      topic: topic,
    );
    return _openOn(
      caller,
      topic,
      review,
      asks: asks,
      same: (kept) async =>
          kept.source == ReviewSource.local &&
          kept.repository == common &&
          kept.branch == name,
    );
  }

  /// The page of project [projectId]'s review of branch [branch] of the
  /// repository whose common git folder is [common] (S283), dropped or
  /// not; null for none.
  int? _localHeld(int projectId, String common, String branch) {
    for (final MapEntry(key: pageId, value: row) in _rows.entries) {
      if (row.source == ReviewSource.local &&
          row.repository == common &&
          row.branch == branch &&
          _pages._rows[pageId]?.projectId == projectId) {
        return pageId;
      }
    }
    return null;
  }

  /// The working tree branch [branch] of the repository whose common git
  /// folder is [common] is checked out in now; null for none.
  Future<String?> _checkedOutAt(String common, String branch) async => [
    for (final worktree in await _git.worktreesOf(common))
      if (worktree.branch == branch) worktree.path,
  ].firstOrNull;

  /// Where branch [branch] of the repository whose common git folder is
  /// [common] stands now (S283): the worktree it's checked out in, if
  /// any, its head, and what isn't committed there, as a chat's folder's
  /// is written in the server's store ([ReviewGit.notCommitted]); its base,
  /// where it leaves [baseRef], a ref of its repository, read now, else
  /// its default branch, nearest its head of every copy of it (L240), and
  /// the branch it's against, [baseRef] as given or the default one. Git
  /// reads it where it's checked out, else in the repository's common
  /// folder, and writes nothing there.
  ///
  /// How that worktree stood as it was read goes in [read], when given
  /// (S736; [_look]).
  ///
  /// Throws [AgentException] `invalid` for a branch the repository doesn't
  /// have, a [baseRef] it can't read, or a base the branch shares no
  /// commit with; [ReviewGitException] for what else git can't read.
  Future<_LocalRead> _localOf(
    String common,
    String branch, {
    String? baseRef,
    _WorkRead? read,
  }) async {
    final name = _repositoryNameOf(common);
    final at = await _checkedOutAt(common, branch);
    if (at != null) read?.looks[at] = await _lookAt(at);
    final readIn = at ?? common;
    final refs = await _git.refsOf(readIn);
    final head =
        refs.commitOf('refs/heads/$branch') ??
        (throw DecisionService._invalid(
          '$name has no branch $branch: its branches are local ones, by '
          'their names, as `git branch` lists them',
        ));
    final String base;
    final String baseBranch;
    if (baseRef != null) {
      final against =
          await _git.commitOf(readIn, baseRef) ??
          (throw DecisionService._invalid(
            '$name has no $baseRef: --base names a branch, a remote\'s '
            'branch or a commit there, as upstream/main',
          ));
      base =
          await _git.mergeBase(readIn, against, head) ??
          (throw DecisionService._invalid(
            '$branch shares no commit with $baseRef',
          ));
      baseBranch = baseRef;
    } else {
      baseBranch = await refs.defaultBranch();
      base = branch == baseBranch
          ? head
          : (await refs.baseOf(head, baseBranch))?.base ??
                (throw DecisionService._invalid(
                  '$branch shares no commit with $baseBranch, $name\'s '
                  'default branch: name its base with --base <ref>',
                ));
    }
    return (
      at: at,
      head: head,
      base: base,
      baseBranch: baseBranch,
      uncommitted: at == null
          ? null
          : await _git.notCommitted(
              at,
              head,
              store: _store,
              paths: await _git.pathsOf(at),
            ),
    );
  }

  /// [row], a local branch's review (S283), where [now] found its branch:
  /// read in the worktree it's checked out in; else in the server's clone
  /// of its repository ([_localCloneOf]), which borrows the repository's
  /// objects, so nothing is fetched or written there, its head in a
  /// worktree of the clone's own named for [topic], as a PR's is, made once
  /// its row holds it ([_askHead]).
  Future<Review> _localAt(
    Review row,
    _LocalRead now, {
    required String topic,
  }) async {
    final moved = row.copyWith(
      head: now.head,
      base: now.base,
      baseBranch: now.baseBranch,
      uncommitted: now.uncommitted,
    );
    if (now.at case final at?) {
      return moved.copyWith(folder: at, worktree: null);
    }
    final common = row.repository!;
    final clone = _localCloneOf(common);
    if (row.folder == clone && row.worktree != null && row.head == now.head) {
      return moved;
    }
    final objects = (await _git.pathsOf(common))?.objects;
    if (objects == null) {
      throw ReviewGitException('$common is no repository\'s git folder');
    }
    // Its objects named as the repository's, whose objects it borrows.
    final format = await _git.objectFormatOf(common);
    await _inClone(
      clone,
      () => _clone.init(clone, borrows: objects, objectFormat: format),
    );
    return moved.copyWith(
      folder: clone,
      worktree: await _worktrees.pathAt(clone, _headNameOf(topic)),
    );
  }

  /// The server's own clone of the repository whose common git folder is
  /// [common] (S283), where a local branch checked out nowhere is read:
  /// `reviews/local/<key>/<repository's name>` in the data directory, its
  /// key of [common]'s path, so its name is the repository's.
  String _localCloneOf(String common) =>
      '${_decisions.directory}/reviews/local/'
      '${sha256.convert(utf8.encode(common)).toString().substring(0, 16)}/'
      '${_repositoryNameOf(common)}';

  /// The name of the repository whose common git folder is [common], as
  /// its folder's: the folder `.git` is in, or a bare one's, `.git` left
  /// off.
  static String _repositoryNameOf(String common) {
    final parts = common.split('/').where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return common;
    if (parts.last == '.git' && parts.length > 1) {
      return parts[parts.length - 2];
    }
    return parts.last.endsWith('.git')
        ? parts.last.substring(0, parts.last.length - '.git'.length)
        : parts.last;
  }

  /// Opens [review] under [topic] on [caller]'s chat, as a page's open
  /// does ([PageService._openOrTake]): a new page and its row, with a
  /// chat's work's [folders] beside it; else the topic's review, when
  /// [same] says it's this one, brought back or, a PR's, moved here. One
  /// brought back, dropped or closed, is open again (S291), in the write
  /// that brings it back ([_openRow]), then is read live again
  /// ([_readOpenQueued]); a PR closed already closes it no more, a PR's
  /// next read of GitHub taking that close (S712; [_takesClose]). Its head
  /// is followed, and read once
  /// more. The open waits for no read (S606), so it answers once the review
  /// is written. With [asks], as its agent's `ruddr review open` asks you
  /// to look at it (S130; [openFor]), its ask is written once the reads it
  /// starts are queued, beside its review's work, never behind them, and
  /// Code's Work counts it from what they read. With [pull], as GitHub just
  /// said what the PR of a new one is, its first read asks GitHub no more
  /// (S911).
  Future<({String topic, String line})> _openOn(
    _Caller caller,
    String topic,
    Review review, {
    List<ReviewFolder> folders = const [],
    _Pull? pull,
    bool asks = false,
    required Future<bool> Function(Review held) same,
  }) async {
    await _decisions._read.future;
    // Read before the decisions' write, which never waits on git.
    final held = _pages._pageOf(caller.place, topic);
    final heldReview = held == null ? null : _rows[held.id];
    if (heldReview != null && !await same(heldReview)) {
      throw DecisionService._invalid(
        '$topic is another review\'s, of ${heldReview.url ?? heldReview.branch}: '
        'one topic has one page',
      );
    }
    // Whether this open brought it back, in the decisions' write.
    var back = false;
    final line = await _pages._openOrTake(
      caller,
      topic,
      fresh: () async {
        await _pages._openReview(
          caller,
          topic,
          beside: (inserted) async {
            final pageId = inserted.id!;
            final (row, kept) = await _decisions.withSession(
              (session) async => (
                await Review.db.insertRow(
                  session,
                  review.copyWith(pageId: pageId),
                ),
                await ReviewFolder.db.insert(session, [
                  for (final folder in folders) folder.copyWith(pageId: pageId),
                ]),
              ),
            );
            _rows[pageId] = row;
            if (kept.isNotEmpty) _folders[pageId] = _ordered(pageId, kept);
          },
        );
        return '$topic · review';
      },
      check: (held) {
        final kept = _rows[held.id];
        if (held.kind != PageKind.review || kept == null) {
          throw DecisionService._invalid(
            '$topic\'s page is ${held.file}: one topic has one page',
          );
        }
        if (kept.source != review.source ||
            kept.url != review.url ||
            ((kept.source == ReviewSource.branch ||
                    kept.source == ReviewSource.team) &&
                held.chatId != caller.chatId)) {
          throw DecisionService._invalid(
            '$topic is another review\'s, of ${kept.url ?? kept.branch}: '
            'one topic has one page',
          );
        }
      },
      line: (_) => '$topic · review',
      taken: (_) async {},
      brought: (page) async {
        back = true;
        if (review.source == ReviewSource.pr) _takesClose.add(page.id!);
        await _openRow(page.id!, pullClosedAt: review.pullClosedAt);
      },
    );
    final page = _pages._pageOf(caller.place, topic)!;
    final pageId = page.id!;
    if (back) _readOpenQueued(pageId);
    _follow(pageId, pull: pull);
    // Once its reads are queued: Code's Work counts it again after them,
    // from what they read (S606).
    if (asks) await _askedNow(pageId);
    return (topic: topic, line: line);
  }

  /// Its agent asked you to look at review [pageId] (S130), now: its row
  /// keeps when, your open's too while a device has it open, and Code's
  /// Work is told. Beside its review's work, as a write of a row gives the
  /// row as it's stored, the columns its work wrote meanwhile with it.
  Future<void> _askedNow(int pageId) async {
    final row = _rows[pageId];
    if (row == null) return;
    final now = _decisions._now().toUtc();
    final open = (_openedBy[pageId] ?? 0) > 0;
    _rows[pageId] = await _updated(
      row.copyWith(askedAt: now, openedAt: open ? now : row.openedAt),
      (t) => [t.askedAt, t.openedAt],
    );
    _workMoved(pageId);
  }

  /// Reopen, on a closed review in the app (S334; review.md, A PR's review
  /// closes with its PR: "Opening it again brings it back"): review
  /// [pageId] open again, as its agent's `ruddr review open` brings one
  /// back ([_openOn]), on the chat that holds it ([_broughtBack]): its
  /// page back, its close cleared, the PR's close it took kept, so the
  /// next read of its PR closes it no more, then read live again and
  /// followed. An open one stays as it is, as one its agent's open brought
  /// back meanwhile. Returns its page.
  ///
  /// One no chat holds (S567) is refused: its PR's row opens it
  /// ([openPull]), and an app before S567, which reads [Page.chatId] as a
  /// chat's, is answered with no page that names none.
  ///
  /// Throws [AgentException]: `notFound` for no review [pageId], as a page
  /// that's no review; `invalid` for one no chat holds.
  Future<Page> reopen(int pageId) async {
    await _reviewOf(pageId);
    if (_pages._rows[pageId] case final page? when page.holder == null) {
      throw DecisionService._invalid(
        'review ${page.topic} is no chat\'s: its PR\'s row opens it',
      );
    }
    await _broughtBack(pageId);
    return _pages._rows[pageId]!;
  }

  /// Review [pageId] open again, as Reopen and its PR's row open one
  /// (S334, S567), when it closed, or its agent dropped it, as its agent's
  /// open brings one back ([_openOn]; S291: "A review closed comes back as
  /// a dropped page does"): in one decisions' write, its page comes back,
  /// with its thread's entry ([PageService._bringBack]), and its close is
  /// cleared, the PR's close it took kept ([_openRow]); then it's read
  /// live again ([_readOpenQueued]), never waited for, as its agent's open
  /// isn't (S606), and followed. An open one stays as it is.
  Future<void> _broughtBack(int pageId) async {
    _clone.askAgain();
    final back = await _decisions._write(() async {
      final page = _pages._rows[pageId];
      final row = _rows[pageId];
      if (page == null ||
          row == null ||
          (page.droppedAt == null && row.closed == null)) {
        return false;
      }
      await _pages._bringBack(page);
      await _openRow(pageId, pullClosedAt: row.pullClosedAt);
      return true;
    });
    if (back) {
      _readOpenQueued(pageId);
      _follow(pageId);
    }
  }

  /// Whether [url], a review's PR's, names the PR at [address], its owner
  /// and its repository read as GitHub reads them, whatever their case.
  static bool _samePull(String? url, _PullAddress address) {
    final named = _addressOf(url ?? '');
    return named != null &&
        named.number == address.number &&
        named.owner.toLowerCase() == address.owner.toLowerCase() &&
        named.repository.toLowerCase() == address.repository.toLowerCase();
  }

  /// Review [pageId], open again, read live again ([_readOpen]), queued in
  /// its review's work and never waited for (S606): whatever reads it next,
  /// a device's follow or Work's, comes after it. One that fails is logged,
  /// and the next read reads it anew.
  void _readOpenQueued(int pageId) => unawaited(
    _inReview(pageId, () => _readOpen(pageId)).catchError((Object error) {
      _decisions._log('could not read review $pageId again: $error');
    }),
  );

  /// Review [pageId]'s row open again, brought back as it was dropped or
  /// closed (S291): its close cleared, with [pullClosedAt] as the PR's
  /// close it took, so a PR closed already closes it no more. Runs in the
  /// decisions' write that brings its page back with its thread's entry
  /// ([PageService._bringBack]), as its close is written in its close's
  /// (S334; [_closeOn]): whoever sees that entry finds it open, and an
  /// open of it after, its agent's or yours, brings back nothing more.
  Future<void> _openRow(int pageId, {required DateTime? pullClosedAt}) async {
    final row = _rows[pageId];
    if (row == null) return;
    _rows[pageId] = await _updated(
      row.copyWith(closed: null, pullClosedAt: pullClosedAt),
      (t) => [t.closed, t.pullClosedAt],
    );
    _pageMoved(pageId);
  }

  /// Review [pageId], open again ([_openRow]), its code read live again
  /// (review/p7 A), once anything read it since the server started: a
  /// branch's where its head stands now, before Work reads its row, so one
  /// that moved while it was closed is read there alone, never at the head
  /// it closed on; one that didn't, or a PR's, whose head its follow reads,
  /// read again where it is. One nothing read is read as it's followed
  /// ([_cardNow]). Runs in its review's work.
  Future<void> _readOpen(int pageId) async {
    final row = _rows[pageId];
    if (row == null) return;
    final before = _read[pageId];
    if (row.source != ReviewSource.pr) {
      try {
        await _readHead(pageId);
      } on Object catch (error) {
        _decisions._log('could not read review $pageId\'s head: $error');
      }
    }
    // Unless its head's read read it.
    if (before != null && identical(_read[pageId], before)) {
      await _readAgain(pageId);
    }
    _workMoved(pageId);
  }

  /// Whether review [pageId] closed (S291).
  bool _isClosed(int pageId) => _rows[pageId]?.closed != null;

  /// Whether [folders], a chat's work's as read now, are each as its
  /// review [pageId] held it as it closed (S291): its head, and what
  /// wasn't committed. The work a closed review held is done, merged or
  /// landed however its branch went in, and only what moved since is new: one
  /// at that head with nothing of its own left that isn't committed holds
  /// nothing more, as where what it held of that stood there before its chat
  /// began (S1001).
  bool _heldAtClose(int pageId, List<ReviewFolder> folders) {
    if (!_isClosed(pageId)) return false;
    final held = {
      for (final folder in _folders[pageId] ?? const <ReviewFolder>[])
        folder.folder: folder,
    };
    return folders.every(
      (folder) => switch (held[folder.folder]) {
        final was? =>
          was.head == folder.head &&
              (folder.uncommitted == null ||
                  folder.uncommitted == was.uncommitted),
        null => false,
      },
    );
  }

  /// Closes the caller's review on [topic], as `ruddr review close` does
  /// (S291; review.md, A PR's review closes with its PR: "An agent closes
  /// a branch's review that's done"): a branch's that's done, its chat's
  /// work or a local branch's (S283), by the rule a PR's close closes its
  /// review by ([_closeOn]), its rows alone, with no read of its checkout,
  /// which may be gone (review/p7 A): a chat's work's folders, as its
  /// follow last read them, are what its work was ([_heldAtClose]). Returns
  /// the CLI's line, `<topic> · closed`.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `notFound` for no page on [topic]; `invalid` for a page of no
  /// branch's review, as a PR's, which closes with its PR, one another chat
  /// holds, one dropped or closed already, or while the owner's notes on
  /// it wait for your answer, or to be sent, as `ruddr page drop` refuses.
  Future<String> closeFor(String token, String topic) async {
    final caller = await _decisions._callerOf(token);
    await _decisions._read.future;
    final pageId = _pages._heldBy(caller, topic).id!;
    final source = _rows[pageId]?.source;
    switch (source) {
      case ReviewSource.branch || ReviewSource.local:
        break;
      case ReviewSource.pr:
        throw DecisionService._invalid(
          '$topic is a PR\'s review: it closes with its PR, once the PR '
          'merges or closes',
        );
      case null:
        throw DecisionService._invalid(
          '$topic is no review: `ruddr page drop` takes a page off your chat',
        );
      case _:
        throw DecisionService._invalid(
          '$topic is no branch\'s review: `ruddr review close` closes a '
          'branch\'s',
        );
    }
    return _inReview(pageId, () async {
      if (_isClosed(pageId)) {
        throw DecisionService._invalid(
          '$topic is closed already: `ruddr review open` brings it back',
        );
      }
      final waiting = await _closeOn(
        pageId,
        ReviewClose.closed,
        held: () => _pages._heldBy(caller, topic),
      );
      if (waiting != null) throw DecisionService._invalid(waiting);
      return '$topic · closed';
    });
  }

  /// Closes review [pageId] as [how] says (S291;
  /// [PageService._closeReview]): its thread's entry, its line in the
  /// chat, and, with no words of yours on it, its page dropped; then its
  /// row's close, with [pullClosedAt], its PR's close it took, when given;
  /// its head followed no more, it's read again as closed, its threads
  /// alone, for the devices that follow it ([_readAgain]), and its row of
  /// Work read again. Its rows alone change: no git, nor its checkout,
  /// which may be gone (review/p7 A). [url] is
  /// its PR's, when its PR's close closed it. The page is [held]'s when
  /// given, as the caller's chat holds it, else its row as it is; one
  /// dropped, or closed, closes no more, nor one whose PR is closed no more, by
  /// [still], as it's written. Runs in its review's work.
  /// Returns why it can't while your words on it wait, with nothing
  /// written; else null.
  Future<String?> _closeOn(
    int pageId,
    ReviewClose how, {
    String? url,
    DateTime? pullClosedAt,
    Page Function()? held,
    bool Function()? still,
  }) async {
    final waiting = await _decisions._write(() async {
      final page = held == null ? _pages._rows[pageId] : held();
      final row = _rows[pageId];
      if (_closed ||
          still?.call() == false ||
          page == null ||
          row == null ||
          page.droppedAt != null ||
          row.closed != null) {
        return null;
      }
      // Its row closed before its thread's entry is written, so whoever
      // sees that entry finds it closed: Post refuses it (S291).
      if (await _pages._closeReview(
            page,
            how,
            url: url,
            closing: () async {
              _rows[pageId] = await _updated(
                row.copyWith(
                  closed: how,
                  pullClosedAt: pullClosedAt ?? row.pullClosedAt,
                ),
                (t) => [t.closed, t.pullClosedAt],
              );
              _issueLists.reviewMoved(pageId);
            },
          )
          case final waiting?) {
        return waiting;
      }
      // Its head is followed no more, as a dropped one's (S115).
      unawaited(_unfollow(pageId));
      return null;
    });
    if (waiting == null) {
      await _readAgain(pageId);
      _workMoved(pageId);
      if (_isClosed(pageId)) _acts.reviewClosed(pageId, how);
    }
    return waiting;
  }

  /// Review [pageId] read again as it is now, open or closed (S291): what
  /// was read of it before is read no more, its card is told when it moved
  /// ([_tellPush]), and the devices that follow it get the new read, as a
  /// head's move tells them. A closed one's read is its threads alone, with
  /// no git ([_sourcesOf]). A read that fails leaves none, logged, for the
  /// next to read anew.
  Future<void> _readAgain(int pageId) async {
    try {
      final (read: reviewed, :cardMoved) = await _readNow(pageId);
      await _tellPush(pageId, cardMoved: cardMoved);
      _tell(
        pageId,
        ReviewEvent(
          kind: ReviewEventKind.head,
          view: reviewed.view,
          state: await _stateOf(pageId),
        ),
      );
    } on Object catch (error) {
      _read.remove(pageId);
      _decisions._log('could not read review $pageId again: $error');
    }
  }

  /// Review [pageId] as the app draws it, as `reviews.get` streams it: a
  /// snapshot first, its view and its state, then each new head, read
  /// again in place, and each move of its state: your marks, your Seen, and
  /// its notes and their threads. Taken among the review's work, so the
  /// snapshot and the events after it miss nothing and repeat nothing.
  /// An older app's follow is your open (S130): its row keeps when. With
  /// [tellsOpened], as an app since A199 follows it, it isn't: the app
  /// tells your open ([opened]) once the review shows outside a chat's
  /// preview, so a preview, or a card that reads it ahead, leaves its
  /// agent's ask waiting on you. Its snapshot reads git
  /// for its listing and the commits since your Seen alone (S224; review-
  /// open/p1 A, the list first, the rest after): what its notes need of
  /// git is read once it's sent and the stream follows the review's
  /// moves, and comes as a move of its state ([_readNotes]).
  ///
  /// Each file's code of a language follows its head's view (S116): read
  /// by its language's server, started for it as it's first needed, its
  /// files' codes told as each is read, and those read at that head
  /// already told at once. Once no device follows it, as × closed it, its
  /// servers stop.
  ///
  /// With [readsMoves], as an app since A462 follows it, its state is told
  /// whole in its snapshot and at each new head, and each move of it
  /// between them by what moved since the state this stream told before
  /// ([stateMoveOf]; S626): whole still where its rows' keys moved, and
  /// not at all for a move that moved nothing. Every event is told, in its
  /// order, however slowly the stream is read: each move holds only what
  /// moved since the one before it.
  ///
  /// With [readsViewMoves] too, as an app since A475 follows it, its view is
  /// told whole in its snapshot alone: each new head is told by what moved
  /// of its view since the one this stream told before ([ReviewViewMoves];
  /// S665), and of its state over the view's new rows ([headStateMoveOf]),
  /// whole still where places can't tell its view's move.
  ///
  /// With [readsSteps], as an app since S875's, it's told how far its code
  /// came ([ReviewComing]), before its snapshot too, and there, for a PR's,
  /// what GitHub says of it as it comes: its own parts and its checks wait
  /// for none of its code.
  ///
  /// The stream fails with [AgentException] `notFound` for no such review,
  /// `invalid` for one git can't read, or, for a PR's whose code isn't in,
  /// `unavailable` for what another read may bring ([_bringCodeIn]; S712).
  Stream<ReviewEvent> get(
    int pageId, {
    bool tellsOpened = false,
    bool readsMoves = false,
    bool readsViewMoves = false,
    bool readsSteps = false,
  }) {
    StreamSubscription<({int pageId, ReviewEvent event})>? changes;
    var cancelled = false;
    var viewing = false;
    var awaiting = false;
    void awaited() {
      if (!awaiting) return;
      awaiting = false;
      if ((_awaited[pageId] = _awaited[pageId]! - 1) == 0) {
        _awaited.remove(pageId);
      }
    }

    final movesState = readsMoves || readsViewMoves;
    // The state and the view this stream told last, which its next moves
    // are told from (S626, S665).
    ReviewState? told;
    ReviewView? toldView;
    // [event] as this stream tells it: a move of its state, by what moved,
    // to an app that reads moves, and a new head by what moved of its view
    // to one that reads those; null for a move that moved nothing.
    ReviewEvent? toldOf(ReviewEvent event) {
      if (event.kind == ReviewEventKind.coming && !readsSteps) return null;
      final state = event.state;
      if (!movesState || state == null) return event;
      final before = told;
      told = state;
      final view = event.view;
      final viewBefore = toldView;
      if (view != null) toldView = view;
      if (event.kind == ReviewEventKind.head &&
          readsViewMoves &&
          view != null &&
          viewBefore != null &&
          before != null) {
        return switch (_viewMoves.of(viewBefore, view)) {
          final viewMove? => ReviewEvent(
            kind: ReviewEventKind.headMoved,
            viewMove: viewMove,
            move: headStateMoveOf(before, state),
          ),
          null => event,
        };
      }
      if (event.kind != ReviewEventKind.state || before == null) return event;
      final move = stateMoveOf(before, state);
      if (move == null) return event;
      if (movesNothing(before, move)) return null;
      return ReviewEvent(kind: ReviewEventKind.moved, move: move);
    }

    late final StreamController<ReviewEvent> controller;
    controller = StreamController<ReviewEvent>(
      onListen: () async {
        void follow() => changes = _views.stream
            .where((told) => told.pageId == pageId)
            .listen((it) {
              // Until its snapshot, which holds the rest, what GitHub says of
              // it and how far its code came.
              if (told == null &&
                  it.event.kind != ReviewEventKind.coming &&
                  it.event.kind != ReviewEventKind.github &&
                  it.event.kind != ReviewEventKind.checks &&
                  it.event.kind != ReviewEventKind.closes &&
                  it.event.kind != ReviewEventKind.standing) {
                return;
              }
              if (toldOf(it.event) case final event?) controller.add(event);
            }, onDone: controller.close);
        try {
          await _reviewOf(pageId);
          // Whom its code waits for is said once it's known.
          if (readsSteps) await _whose.letsRun(pageId);
          if (readsSteps && !cancelled) {
            awaiting = true;
            _awaited[pageId] = (_awaited[pageId] ?? 0) + 1;
            follow();
            if (_comingOf(pageId) case final coming?) {
              controller.add(
                ReviewEvent(kind: ReviewEventKind.coming, coming: coming),
              );
            }
            _readBeside(pageId);
          }
          await _inReview(pageId, () async {
            final row = _rows[pageId]!;
            if (!tellsOpened) await _openNow(pageId);
            // Try again on code that didn't come opens it so too.
            if (_awaitsCode(row)) _clone.askAgain();
            final read = await _readOf(pageId);
            if (row.closed == null) await _closes.known(pageId);
            final snapshot = ReviewEvent(
              kind: ReviewEventKind.snapshot,
              view: await _located(pageId, read.view),
              state: await _stateOf(pageId, opens: true),
            );
            if (cancelled) return;
            told = snapshot.state;
            toldView = snapshot.view;
            // A PR's own parts (S258), its checks (S698) and the issues it
            // closes (S980) as last read, taken as it follows what's read
            // after them; none of a closed one's, its threads alone (S291,
            // review/p7 A), its PR's a click away on GitHub, and how that
            // stands, as one that's closed can open again (S1006).
            final open = row.closed == null;
            controller.add(
              snapshot.copyWith(
                github: open ? _github.readOf(pageId) : null,
                checks: open ? _checks.openedOf(pageId) : null,
                closes: open ? _closes.ownOf(pageId) : null,
                closesElsewhere: open ? _closes.elsewhereOf(pageId) : null,
                standing: _acts.known(pageId),
              ),
            );
            if (changes == null) follow();
            awaited();
            viewing = true;
            _viewers[pageId] = (_viewers[pageId] ?? 0) + 1;
            if (!tellsOpened) _openedBy[pageId] = (_openedBy[pageId] ?? 0) + 1;
            _look(pageId);
            _readNotes(pageId);
            _onGitHub.follow(pageId);
            if (row.source == ReviewSource.pr && row.closed == null) {
              _readBeside(pageId);
            }
            _acts.look(pageId);
          });
        } on Object catch (error, stack) {
          awaited();
          await changes?.cancel();
          controller.addError(error, stack);
          await controller.close();
        }
      },
      onCancel: () {
        cancelled = true;
        awaited();
        if (viewing) {
          viewing = false;
          // Its language servers stay warm, for their quiet (S161).
          if ((_viewers[pageId] = _viewers[pageId]! - 1) == 0) {
            _viewers.remove(pageId);
            _onGitHub.left(pageId);
          }
          if (!tellsOpened &&
              (_openedBy[pageId] = _openedBy[pageId]! - 1) == 0) {
            _openedBy.remove(pageId);
          }
        }
        return changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// You opened review [pageId] (A199), as an app since A199 tells it once
  /// the review shows outside a chat's preview, and again as its agent
  /// asks while it shows: its agent's ask no longer waits on you (S130),
  /// and its folders are looked at ([_look]). An app before S736 tells it
  /// only while an ask waits.
  ///
  /// Throws [AgentException] `notFound` for no such review.
  Future<void> opened(int pageId) async {
    await _reviewOf(pageId);
    _clone.askAgain();
    await _inReview(pageId, () => _openNow(pageId));
    _look(pageId);
  }

  /// Your open of review [pageId], now, taken among its review's work: its
  /// row keeps when, and its agent's ask no longer waits on you (S130). What
  /// you had seen of GitHub's comments as it opened stays what you've seen, as
  /// the app tells that itself ([seenGitHub]).
  Future<void> _openNow(int pageId) async {
    final row = _rows[pageId]!;
    _rows[pageId] = await _updated(
      row.copyWith(
        openedAt: _decisions._now().toUtc(),
        gitHubSeenAt: _gitHubSeenIn(row),
      ),
      (t) => [t.openedAt, t.gitHubSeenAt],
    );
    _workMoved(pageId);
  }

  /// When the newest of GitHub's comments on PR review [row]'s lines that
  /// you've had in front of you came (A763): the epoch for none, and null for a
  /// review of no PR. One opened before A763 kept it stands at your last open,
  /// so that only what came since is new to you.
  static DateTime? _gitHubSeenIn(Review row) => switch (row.source) {
    ReviewSource.pr =>
      row.gitHubSeenAt ??
          row.openedAt ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    _ => null,
  };

  /// You had GitHub's comments on PR review [pageId]'s lines in front of you,
  /// up to the one that came at [upTo], the newest drawn (A763): its row keeps
  /// it, never moved back, and every device following it is told its state
  /// ([ReviewState.gitHubSeenAt]). One that came as the app said so is after
  /// it, and new to you still.
  ///
  /// Throws [AgentException] `notFound` for no such review.
  Future<void> seenGitHub(int pageId, DateTime upTo) async {
    await _reviewOf(pageId);
    await _inReview(pageId, () async {
      final row = _rows[pageId]!;
      if (!(_gitHubSeenIn(row)?.isBefore(upTo) ?? false)) return;
      _rows[pageId] = await _updated(
        row.copyWith(gitHubSeenAt: upTo.toUtc()),
        (t) => [t.gitHubSeenAt],
      );
      // A review no device has read yet tells it in its first snapshot.
      if (_read[pageId] == null) return;
      _tell(
        pageId,
        ReviewEvent(kind: ReviewEventKind.state, state: await _stateOf(pageId)),
      );
    });
  }

  /// Your note in GitHub's thread [thread] of PR review [pageId], your
  /// first there beginning a note of its own; with [draft], Draft comment
  /// (S258; [_PullGitHub.noteOnThread]); with [sendId], taken once (S491).
  /// Returns its entry.
  Future<PageEntry> noteOnGitHub(
    int pageId,
    int thread,
    String text, {
    required bool draft,
    List<ChatImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
  }) => _github.noteOnThread(
    pageId,
    thread,
    text,
    draft: draft,
    images: images,
    chips: chips,
    sendId: sendId,
  );

  /// Draft comment in note [note]'s thread of PR review [pageId] (S258;
  /// [_PullGitHub.askDraft]), its [sendId] taken once (S491). Returns its
  /// entry.
  Future<PageEntry> askDraft(
    int pageId,
    String note,
    String text, {
    List<MessageChip> chips = const [],
    String? sendId,
  }) => _github.askDraft(pageId, note, text, chips: chips, sendId: sendId);

  /// Draft comment on your review of PR review [pageId], for its summary
  /// (S258; [_PullGitHub.askSummary]). Returns its entry.
  Future<PageEntry> askSummary(
    int pageId,
    String text, {
    List<MessageChip> chips = const [],
    String? sendId,
  }) => _github.askSummary(pageId, text, chips: chips, sendId: sendId);

  /// Your edit of the draft in note [note]'s thread of PR review [pageId]
  /// (S258; [_PullGitHub.editDraft]), its [sendId] taken once (S497), or your
  /// comment on its lines, whose words it [adds] to a draft that stands. Returns
  /// its entry.
  Future<PageEntry> editDraft(
    int pageId,
    String note,
    String text, {
    String? sendId,
    String? adds,
  }) => _github.editDraft(pageId, note, text, sendId: sendId, adds: adds);

  /// Comment in GitHub's thread [thread] of PR review [pageId]: your
  /// [text] as the thread's draft, yours, under one that stands where it
  /// [joins] that, telling its agent nothing (S492;
  /// [_PullGitHub.commentOnThread]), its [sendId] taken once (S497).
  /// Returns the draft's entry.
  Future<PageEntry> commentOnGitHub(
    int pageId,
    int thread,
    String text, {
    String? sendId,
    bool joins = false,
  }) => _github.commentOnThread(
    pageId,
    thread,
    text,
    sendId: sendId,
    joins: joins,
  );

  /// Start a review, or Add review comment once one waits, on [path]'s
  /// lines of PR review [pageId] at [address] (S516;
  /// [_PullGitHub.commentOnLines]): your [text] as your comment on GitHub,
  /// drafted into your review, which Post review sends, its [sendId]
  /// taken once. Returns the draft's entry.
  Future<PageEntry> commentOnLines(
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
  }) => _github.commentOnLines(pageId, path, address, text, sendId: sendId);

  /// Add single comment on [path]'s lines of PR review [pageId] at
  /// [address] (S516; [_PullGitHub.commentOnLinesNow]): your [text] as
  /// your comment on GitHub, posted now, alone, its [sendId] taken once.
  /// Returns its draft's entry.
  Future<PageEntry> commentOnLinesNow(
    int pageId,
    String path,
    String? address,
    String text, {
    String? sendId,
  }) => _github.commentOnLinesNow(pageId, path, address, text, sendId: sendId);

  /// Draft comment from a new note's card on [path]'s lines of PR review
  /// [pageId] at [address] (S516; [_PullGitHub.draftOnLines]): your note
  /// on them, its [text], [images] and [chips], asking its agent for your
  /// comment on GitHub, its [sendId] taken once; or, on the review itself, for
  /// your comment in its PR's Conversation, whose box's draft it [takes]
  /// (A784). Returns its entry.
  Future<PageEntry> draftOnLines(
    int pageId,
    String path,
    String? address,
    String text, {
    List<ChatImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    int? takes,
  }) => _github.draftOnLines(
    pageId,
    path,
    address,
    text,
    images: images,
    chips: chips,
    sendId: sendId,
    takes: takes,
  );

  /// Sets what review [pageId]'s GitHub threads' boxes write, [box] Note or
  /// Comment, as their switch does (S492; gh-reply/p1 A; page 88, rule 4:
  /// "The review keeps your last choice, so its next box starts there"):
  /// kept on its row, as a page keeps its notes' switch
  /// ([PageService.setNotes]), and every device following it told its
  /// state, which holds it ([ReviewState.box]). Nothing changes when it
  /// takes [box] already.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// [ReviewBox.unknown].
  Future<void> setBox(int pageId, ReviewBox box) async {
    if (box == ReviewBox.unknown) {
      throw DecisionService._invalid(
        'a review\'s box writes a note or a comment',
      );
    }
    await _reviewOf(pageId);
    await _inReview(pageId, () async {
      final row = _rows[pageId]!;
      if (row.box == box) return;
      _rows[pageId] = await _updated(row.copyWith(box: box), (t) => [t.box]);
      // A review no device has read yet tells its box in its first snapshot.
      if (_read[pageId] == null) return;
      _tell(
        pageId,
        ReviewEvent(kind: ReviewEventKind.state, state: await _stateOf(pageId)),
      );
    });
  }

  /// Make it the draft on its agent's reply [answer] in PR review
  /// [pageId] (S304; [_PullGitHub.makeDraft]). Returns its entry.
  Future<PageEntry> makeDraft(int pageId, String answer) =>
      _github.makeDraft(pageId, answer);

  /// Resolve on GitHub's thread [thread] of PR review [pageId], here alone
  /// (S304; [_PullGitHub.resolveHere]). Returns the resolve's entry.
  Future<PageEntry> resolveHere(int pageId, int thread, {String? sendId}) =>
      _github.resolveHere(pageId, thread, sendId: sendId);

  /// ✓ on GitHub's thread [thread] of PR review [pageId], on GitHub, or its
  /// opening again (S1006; [_PullGitHub.resolveThread]), your talk in it left
  /// as it is with [onGitHubAlone]. Returns the thread as it stands then.
  Future<ReviewGitHubThread> resolveThread(
    int pageId,
    int thread, {
    required bool resolved,
    bool onGitHubAlone = false,
  }) => _github.resolveThread(
    pageId,
    thread,
    resolved: resolved,
    onGitHubAlone: onGitHubAlone,
  );

  /// Your discard of the draft in note [note]'s thread of PR review
  /// [pageId] (S258; [_PullGitHub.discardDraft]). Returns its entry.
  Future<PageEntry> discardDraft(int pageId, String note) =>
      _github.discardDraft(pageId, note);

  /// Post's sheet of PR review [pageId], read again from GitHub (S258;
  /// [_PullGitHub.sheet]).
  Future<ReviewPostSheet> postSheet(int pageId) => _github.sheet(pageId);

  /// Post review of PR review [pageId], with your [verdict] and [summary],
  /// nothing sent when its sheet moved since [stamp] (S258;
  /// [_PullGitHub.post]).
  Future<ReviewPosted> post(
    int pageId,
    ReviewVerdict verdict,
    String summary,
    String stamp,
  ) => _github.post(pageId, verdict, summary, stamp);

  /// What review [pageId]'s card draws of it (S154), as the review keeps it
  /// from its last read ([Review.card]; chat-open/p1 A), so it waits for no
  /// git, nor for a push being read: that push's card is told once it's in
  /// ([PageService.moved]). With it goes how its PR stands, and where its row
  /// in Work does, as they're known now ([_ReviewCards]). One read for the first
  /// time waits for that read alone, the review's own, which keeps it for
  /// whoever asks next. Neither its open time nor its language servers move,
  /// unlike [get]'s. Null for no such review, and one git can't read.
  Future<ChatReview?> cardOf(int pageId) async {
    await _decisions._read.future;
    if (_rows[pageId] case final row?) {
      if (row.card case final card?) return _cardSays.asItStands(row, card);
    } else {
      return null;
    }
    try {
      final read = await _inReview(pageId, () => _readOf(pageId));
      final row = _rows[pageId];
      if (row == null) return null;
      return _cardSays.asItStands(row, row.card ?? _cardIn(read.view));
    } on AgentException catch (error) {
      _decisions._log(
        'review $pageId can\'t be read for its card: ${error.message}',
      );
      return null;
    }
  }

  /// What a card draws of [view]: its source, title, branches and head, how
  /// many folders, files, units and commits it holds, and how much it changes.
  static ChatReview _cardIn(ReviewView view) => ChatReview(
    source: view.source,
    title: view.title,
    branch: view.branch,
    baseBranch: view.baseBranch,
    head: view.head,
    folders: view.folders?.length ?? 0,
    files: view.files.length,
    units: view.units?.length ?? 0,
    commits: view.commits.length,
    size: _sizeOf(view.files),
  );

  /// How much [files] change, as Code's Work and a review's card count it
  /// (S159, S1022): generated code's left out (S160), and each file by its
  /// changes' counts, as a review's list holds none of their lines (S224), a
  /// folded one's as numstat counts them (S202).
  static ReviewSize _sizeOf(Iterable<ReviewFile> files) {
    var count = 0;
    var added = 0;
    var removed = 0;
    for (final file in files) {
      if (file.generated) continue;
      count++;
      for (final change in file.changes) {
        added += change.added;
        removed += change.removed;
      }
    }
    return ReviewSize(files: count, added: added, removed: removed);
  }

  /// Where what's at [start] of line [line], from 1, of the file at [path]
  /// is defined, at the review's [side]: as its language's server says,
  /// started for it when none runs. None for a file of no language, or
  /// one that end doesn't have. With [ahead], it's a read-ahead, as
  /// Ctrl+hover's ([_askAhead]): a newer one of the review answers it
  /// with none.
  ///
  /// Throws [AgentException] `notFound` for no such review.
  Future<List<ReviewPlace>> definition(
    int pageId,
    String path,
    ReviewSide side,
    int line,
    int start, {
    bool ahead = false,
  }) => _askAhead(
    ahead ? pageId : null,
    _aheads,
    none: const [],
    (cancel) => _placesAt(
      pageId,
      path,
      side,
      'definition',
      (server, uri) => server.definitionAt(
        uri,
        (line: line - 1, character: start),
        cancel: cancel,
      ),
      cancel: cancel,
    ),
  );

  /// What [ask] answers; with [key], a read-ahead (S172), as Ctrl+hover
  /// asks one, the newest of [among] by that key ([_aheads]): its order is
  /// its arrival's, set here, before any wait, and a newer one drops it,
  /// which answers [none] at once, wherever it is then: reading a text in
  /// git, waiting for its server's turn or answered there, or reading its
  /// places' lines. What it still does after goes unanswered, its
  /// [LspCancel] cancelled with it: one still waiting for its server's
  /// turn is never asked, and one asked is told to the server to cancel
  /// ([LspClient.request]). An ask with no key isn't ahead: it has no
  /// [LspCancel], and drops none.
  Future<T> _askAhead<T, K>(
    K? key,
    KeyedReads<K, Null> among,
    Future<T> Function(LspCancel? cancel) ask, {
    required T none,
  }) {
    if (key == null) return ask(null);
    final read = among.begin(key, at: null, newest: true);
    final cancel = LspCancel();
    final dropped = read.whenDropped.then((_) {
      cancel.cancel();
      return none;
    });
    final asked = ask(cancel).whenComplete(read.end);
    return Future.any([asked, dropped]);
  }

  /// Where what's declared at [start] of line [line], from 1, of the file
  /// at [path] is used, at the review's [side] (S162), its declaration
  /// left out, as [definition] asks it, in order ([LanguageServer.usagesAt]).
  ///
  /// Throws [AgentException] `notFound` for no such review.
  Future<List<ReviewPlace>> usages(
    int pageId,
    String path,
    ReviewSide side,
    int line,
    int start,
  ) => _placesAt(
    pageId,
    path,
    side,
    'usages',
    (server, uri) => server.usagesAt(uri, (line: line - 1, character: start)),
  );

  /// Where the class or the method at [start] of line [line], from 1, of
  /// the file at [path] is implemented, at the review's [side] (S162), as
  /// [usages] gives its places.
  ///
  /// Throws [AgentException] `notFound` for no such review.
  Future<List<ReviewPlace>> implementations(
    int pageId,
    String path,
    ReviewSide side,
    int line,
    int start,
  ) => _placesAt(
    pageId,
    path,
    side,
    'implementations',
    (server, uri) =>
        server.implementationsAt(uri, (line: line - 1, character: start)),
  );

  /// The places [ask] answers of the file at [path] at [side]
  /// ([_askingAt]), in their order, as the app shows them ([_placeOf]),
  /// their lines read at the ends it was asked at. None for a file of no
  /// language, one that end doesn't have or one that's generated, one
  /// [cancel] cancelled, one whose folder moved before its places' lines
  /// were read, or when its server can't answer, logged as no [what].
  Future<List<ReviewPlace>> _placesAt(
    int pageId,
    String path,
    ReviewSide side,
    String what,
    Future<List<CodePlace>> Function(LanguageServer server, String uri) ask, {
    LspCancel? cancel,
  }) async {
    try {
      return await _askingAt(
            pageId,
            path,
            side,
            ask,
            cancel: cancel,
            then: (source, folders, answer) async {
              final files = <String, Future<BlobText?>>{};
              return [
                for (final place in answer)
                  ?await _placeOf(
                    pageId,
                    source,
                    folders,
                    place,
                    files: files,
                  ),
              ];
            },
          ) ??
          const [];
    } on LspCancelled {
      return const [];
    } on LspException catch (error) {
      _decisions._log('review $pageId: no $what in $path: ${error.message}');
      return const [];
    }
  }

  /// The places of the symbol at [start] of line [line], from 1, of the
  /// file at [path], at the review's [side] (S198; review.md, Round 4, A
  /// cursor that reads): in that file, each with how it's used there, as
  /// its language's server marks them, in their order. Asked as
  /// [definition] asks; with [ahead], the key a device gives its
  /// read-aheads, read ahead as its cursor moves, a newer one of that key
  /// dropping the one before it, never another device's ([_placeAheads]).
  /// None for a file of no language, one that end doesn't have or one
  /// that's generated, or when its server can't answer, logged; nor while its
  /// code waits for your word, as it's asked with no click of yours (S961).
  ///
  /// Throws [AgentException] `notFound` for no such review.
  Future<List<ReviewSymbolPlace>> places(
    int pageId,
    String path,
    ReviewSide side,
    int line,
    int start, {
    String? ahead,
  }) => _askAhead(
    ahead == null ? null : (pageId, ahead),
    _placeAheads,
    none: const [],
    (cancel) async {
      await _codeReviewOf(pageId);
      if (!await _whose.letsRun(pageId)) return const [];
      try {
        return await _askingAt<List<CodeHighlight>, List<ReviewSymbolPlace>>(
              pageId,
              path,
              side,
              (server, uri) => server.placesAt(
                uri,
                (line: line - 1, character: start),
                cancel: cancel,
              ),
              cancel: cancel,
              then: (_, _, answer) async => reviewSymbolPlacesOf(answer),
            ) ??
            const [];
      } on LspCancelled {
        return const [];
      } on LspException catch (error) {
        _decisions._log(
          'review $pageId: no places in $path: ${error.message}',
        );
        return const [];
      }
    },
  );

  /// The symbols of review [pageId]'s repositories whose names match
  /// [words] (S198; review.md, Round 4, Go to), at the head, as the
  /// language servers running for its folders find them, none started for
  /// it, those of its folders alone, never the SDK's: the closest first,
  /// its name the words, case aside, then starting with them, then
  /// holding them, then the rest, each server's order kept among them; at
  /// most [mostSymbols], each declared at its place, as a definition's
  /// ([definition]), the lines of those alone read. With [ahead], the key
  /// a device gives its read-aheads, read ahead as you type, a newer one
  /// of that key dropping the one before it, never another device's
  /// ([_findAheads]). With [folder], a folder's key
  /// ([ReviewFolderView.key]), as a review a unit scopes asks (S459;
  /// review.md, *A unit scopes the review*), that folder's alone, the
  /// most counting its own. None for no words, when no server running
  /// can answer, logged, or when any folder it searches moved to another
  /// base or head as it searched, as only a read at the ends it began at
  /// lands (SPEC §12.5): the next search finds them where they are.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid`
  /// for a [folder] of none of its folders.
  Future<List<ReviewFoundSymbol>> symbolsNamed(
    int pageId,
    String words, {
    String? ahead,
    String? folder,
  }) => _askAhead(
    ahead == null ? null : (pageId, ahead),
    _findAheads,
    none: const [],
    (cancel) async {
      await _codeReviewOf(pageId);
      final asked = words.trim();
      if (asked.isEmpty) return const [];
      // The read as it stands, as [texts] takes it; read first when there's
      // none yet.
      final read =
          _read[pageId] ??
          await _inReview<_ReadReview>(pageId, () => _readOf(pageId));
      final searched = [
        for (final source in read.sources)
          if (folder == null || source.key == folder) source,
      ];
      if (folder != null && searched.isEmpty) {
        throw refusal(
          AgentErrorKind.invalid,
          'review $pageId has no folder "$folder"',
          says: 'This review has no folder "$folder".',
        );
      }
      // The ends of each folder it searches as the search begins, held
      // until it answers: a folder that moves meanwhile drops it, wherever
      // it is then.
      final ends = [
        for (final source in searched)
          (
            source: source,
            read: _endReads.begin(
              (pageId, source.key),
              at: (base: source.base, head: source.at),
            ),
          ),
      ];
      bool current() =>
          cancel?.cancelled != true && ends.every((each) => each.read.lands);
      if (cancel != null) {
        for (final each in ends) {
          unawaited(each.read.whenDropped.then((_) => cancel.cancel()));
        }
      }
      try {
        final found = <({CodeFound symbol, _Source source})>[];
        // Every folder's packages first, waited for at once (S875).
        final ready = await Future.wait([
          for (final (:source, read: _) in ends) _headReady(pageId, source),
        ]);
        if (!current()) return const [];
        for (final (at, (:source, read: _)) in ends.indexed) {
          final List<CodeFound> symbols;
          if (!ready[at]) continue;
          try {
            symbols = await _servers.symbolsNamed(
              source.root,
              asked,
              holder: _serversHolderOf(pageId),
              cancel: cancel,
              failed: (error) => _decisions._log(
                'review $pageId: no symbols named $asked: ${error.message}',
              ),
            );
          } on LspCancelled {
            return const [];
          }
          if (!current()) return const [];
          found.addAll([
            for (final symbol in symbols)
              // The repository's at its head alone: neither the SDK's, nor a
              // base's its workspace serves, which holds them as they were.
              if (inFolder(symbol.place.uri, source.root))
                (symbol: symbol, source: source),
          ]);
        }
        // The closest first, and only as many lines read as it gives.
        final files = <String, Future<BlobText?>>{};
        final placed = <ReviewFoundSymbol>[];
        for (final (:symbol, :source) in closestSymbols(
          found,
          asked,
          (each) => each.symbol.name,
        )) {
          if (placed.length == mostSymbols || !current()) break;
          final place = await _placeOf(
            pageId,
            source,
            (
              head: source.root,
              base: '${_baseSlotOf(pageId, source.key)}/${source.base}',
            ),
            symbol.place,
            files: files,
          );
          if (place == null) continue;
          placed.add(
            ReviewFoundSymbol(
              name: symbol.name,
              kind: symbol.kind,
              container: symbol.container,
              place: place,
            ),
          );
        }
        return current() ? placed : const [];
      } finally {
        for (final each in ends) {
          each.read.end();
        }
      }
    },
  );

  /// The most symbols [symbolsNamed] gives.
  static const mostSymbols = 50;

  /// What the language server of the file at [path] says of what's at
  /// [start] of its line [line], from 1, at the review's [side], as
  /// Markdown, as [definition] asks it, a read-ahead with [ahead] too;
  /// null for nothing. With [commit], one the review's history holds, by
  /// its key or its sha as [code] takes it, of the file as History opens
  /// it (S440; review.md, Commits): its base its first parent, for a
  /// removed line, and its head the commit itself, as [code] reads them.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a commit it doesn't have.
  Future<String?> hover(
    int pageId,
    String path,
    ReviewSide side,
    int line,
    int start, {
    bool ahead = false,
    String? commit,
  }) => _askAhead(ahead ? pageId : null, _aheads, none: null, (cancel) async {
    try {
      return await _askingAt<String?, String?>(
        pageId,
        path,
        side,
        (server, uri) => server.hoverAt(
          uri,
          (line: line - 1, character: start),
          cancel: cancel,
        ),
        commit: commit,
        cancel: cancel,
        then: (_, _, answer) async => answer,
      );
    } on LspCancelled {
      return null;
    } on LspException catch (error) {
      _decisions._log('review $pageId: no hover in $path: ${error.message}');
      return null;
    }
  });

  /// Marks [changes] of review [pageId] reviewed, or with [marked] false
  /// takes their marks back, for every device, by their ids at its head.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a change its head doesn't have.
  Future<void> mark(
    int pageId,
    List<String> changes, {
    required bool marked,
  }) => _marking(pageId, marked, (read) {
    for (final change in changes) {
      if (!read.pathOf.containsKey(change)) {
        throw DecisionService._invalid('the review has no change $change');
      }
    }
    return changes;
  });

  /// Marks each change of [path] in review [pageId], as [mark] does.
  ///
  /// Throws [AgentException] as [mark] does, `invalid` for a file it
  /// doesn't change.
  Future<void> markFile(
    int pageId,
    String path, {
    required bool marked,
  }) => _marking(pageId, marked, (read) {
    final file = read.view.files.where((file) => file.path == path).firstOrNull;
    if (file == null) {
      throw DecisionService._invalid('the review changes no file $path');
    }
    return [for (final change in file.changes) change.id];
  });

  /// Marks each change of review [pageId] that commit [sha] wrote lines
  /// in, as [mark] does; [sha] may be its first 7 characters or more. Its
  /// lens is read first when it wasn't (S224; [_lensOf]).
  ///
  /// Throws [AgentException] as [mark] does, `invalid` for a commit it
  /// doesn't have, and `unavailable` for a file of it git can't read.
  Future<void> markCommit(
    int pageId,
    String sha, {
    required bool marked,
  }) => _marking(pageId, marked, (read) async {
    final commit = _commitIn(read, sha);
    try {
      await _readFiles(read, {...commit.files});
      return await _lensOf(read, commit);
    } on ReviewGitException catch (error) {
      throw refusal(
        AgentErrorKind.unavailable,
        'the review can\'t be read: $error',
        says: 'This review\'s code couldn\'t be read. Try again.',
      );
    }
  });

  /// Review [pageId]'s tests as sentences (S518; review.md, *Tests as
  /// sentences*; review-tests/p1 A): each of its files a language's reader
  /// reads ([TestReaders]) that holds a test or a group at either end, in
  /// the review's order, its calls compared at both ends
  /// ([reviewTestFileOf]). None for a review whose files no reader reads.
  /// Its read as it stands, as [texts] takes it, read first when there's
  /// none yet; each file's read once with it ([_testsOf]).
  ///
  /// Throws [AgentException]: `notFound` for no such review.
  Future<ReviewTests> tests(int pageId) async {
    await _codeReviewOf(pageId);
    final read =
        _read[pageId] ??
        await _inReview<_ReadReview>(pageId, () => _readOf(pageId));
    final files = [
      for (final file in read.view.files) ?await _testsOf(pageId, read, file),
    ];
    _refuseClosed(pageId);
    return ReviewTests(
      head: read.sources.firstOrNull?.at ?? _rows[pageId]!.head,
      files: files,
    );
  }

  /// Marks the calls [calls] of the test file at [path] in review [pageId]
  /// reviewed, by their keys ([ReviewTestCall.key]), or with [marked]
  /// false takes their marks back (S518): each call's parts of the
  /// review's changes, and those of every call it holds
  /// ([ReviewTestCall.parts]). A change wholly theirs is marked as [mark]
  /// marks it; a part of one that runs across calls is kept
  /// ([ReviewPartMark]), and its change is marked once each of its parts
  /// is: its rows outside every call ([ReviewTestFile.outside]) too, which
  /// a call's mark never marks, but a file's or the change's left marked
  /// when a call's mark was taken back from it. An agent's process is
  /// refused.
  ///
  /// Throws [AgentException] as [mark] does, `invalid` for a file whose
  /// tests the review doesn't read, or a call it doesn't have.
  Future<void> markTests(
    int pageId,
    String path,
    List<String> calls, {
    required bool marked,
  }) {
    late final ReviewTestFile tested;
    late final Set<int> under;
    Future<void> readTests(_ReadReview read) async {
      final file =
          read.view.files.where((file) => file.path == path).firstOrNull ??
          (throw DecisionService._invalid('the review changes no file $path'));
      tested =
          await _testsOf(pageId, read, file) ??
          (throw DecisionService._invalid(
            'the review reads no tests in $path',
          ));
      try {
        under = reviewTestCallsUnder(tested, calls);
      } on ArgumentError catch (error) {
        throw DecisionService._invalid(
          '$path has no test call ${error.invalidValue}',
        );
      }
    }

    final parts = <String>{};
    return _marking(
      pageId,
      marked,
      (read) async {
        await readTests(read);
        for (final at in under) {
          parts.addAll(tested.calls[at].parts);
        }
        return [
          for (final part in parts)
            if (!part.contains('@')) part,
        ];
      },
      partsOf: (read) async {
        final split = [
          for (final part in parts)
            if (part.split('@') case [final change, final rows])
              (change: change, rows: rows),
        ];
        // Every part of each change across calls, its rows outside every
        // call too, which no call's mark marks: such a change is marked
        // whole through its calls only once those rows stood marked, as
        // taking a call's mark back from it marked whole leaves them.
        final all = <String, List<String>>{};
        for (final part in [
          for (final call in tested.calls) ...call.parts,
          ...tested.outside,
        ]) {
          if (part.split('@') case [final change, final rows]) {
            (all[change] ??= []).add(rows);
          }
        }
        return (
          marked: split,
          all: {
            for (final (:change, rows: _) in split) change: ?all[change],
          },
        );
      },
    );
  }

  /// The test file [file] of [read], review [pageId]'s read, compared as
  /// sentences (S518; [reviewTestFileOf]): null for one no reader reads, a
  /// binary, generated or folded one, one with no test or group at either
  /// end, and one git can't read, logged. Its ends' texts are read as
  /// [texts] reads them, its changes' lines as its code's
  /// ([_linesRead]), and both ends' outlines and their comparison off the
  /// server's own isolate, each once with [read].
  Future<ReviewTestFile?> _testsOf(
    int pageId,
    _ReadReview read,
    ReviewFile file,
  ) => read.tests[file.path] ??= () async {
    final reader = _testReaders.of(file.path);
    if (reader == null || file.binary || file.generated || file.folded) {
      return null;
    }
    final source = read.sources
        .where((source) => source.key == file.folder)
        .firstOrNull;
    if (source == null) return null;
    try {
      final texts = await _texts.textsOf({
        for (final blob in [?file.oldBlob, ?file.newBlob]) blob: source.folder,
      });
      final changes = await _linesRead(read, source, file);
      return await reviewTestFileRead(
        reader: reader,
        path: file.path,
        was: file.oldBlob == null ? '' : texts[file.oldBlob] ?? '',
        now: file.newBlob == null ? '' : texts[file.newBlob] ?? '',
        changes: changes,
      );
    } on ReviewGitException catch (error) {
      _decisions._log('review $pageId: ${file.path}\'s tests not read: $error');
      // Read again as it's asked next.
      unawaited(Future(() => read.tests.remove(file.path)));
      return null;
    }
  }();

  /// [changes] of [read], with every change that makes the same change as
  /// one of them (S201; [ReviewChange.same]): a mark is the same change's,
  /// wherever it's made from, and so is taking it back.
  static List<String> _withSameIn(_ReadReview read, List<String> changes) {
    final sameOf = <String, String>{};
    final bySame = <String, List<String>>{};
    for (final file in read.view.files) {
      for (final change in file.changes) {
        if (change.same case final same?) {
          sameOf[change.id] = same;
          (bySame[same] ??= []).add(change.id);
        }
      }
    }
    return {
      for (final change in changes) ...bySame[sameOf[change]] ?? [change],
    }.toList();
  }

  /// Marks the changes [changesOf] names, or with [marked] false takes
  /// their marks back, with the changes that make the same change as one
  /// of them ([_withSameIn]), writes its record of the commits read
  /// reviewed whole ([_keepReviewed]; S224), then tells every device the
  /// review's state. Taking a change's mark back takes back the parts of
  /// it marked through a test call's mark too (S518).
  ///
  /// With [partsOf], the parts of changes that run across a test file's
  /// calls that a call's mark reaches ([_TestParts]), marked or taken back
  /// with those changes: a change each of whose parts is marked is marked
  /// whole, and taking a part back takes its change's mark back.
  Future<void> _marking(
    int pageId,
    bool marked,
    FutureOr<List<String>> Function(_ReadReview read) changesOf, {
    Future<_TestParts> Function(_ReadReview read)? partsOf,
  }) async {
    await _codeReviewOf(pageId);
    await _inReview(pageId, () async {
      // One that closed while it waited has no code to mark (S291).
      _refuseClosed(pageId);
      final read = await _readOf(pageId);
      final asked = await changesOf(read);
      final parted = await partsOf?.call(read);
      final now = _decisions._now().toUtc();
      // Its marks and its parts written together, so that a server stopped
      // between them leaves neither a part marked nor its change.
      final changes = await _decisions.withSession(
        (session) => session.db.transaction((transaction) async {
          final split =
              parted?.marked ?? const <({String change, String rows})>[];
          if (marked) {
            await ReviewPartMark.db.insert(
              session,
              [
                for (final (:change, :rows) in split)
                  ReviewPartMark(pageId: pageId, change: change, rows: rows),
              ],
              ignoreConflicts: true,
              transaction: transaction,
            );
            // A change each of whose parts is marked now is marked whole.
            final whole = [...asked];
            if (parted != null && split.isNotEmpty) {
              final kept = {
                for (final part in await ReviewPartMark.db.find(
                  session,
                  where: (t) =>
                      t.pageId.equals(pageId) &
                      t.change.inSet({for (final part in split) part.change}),
                  transaction: transaction,
                ))
                  '${part.change}@${part.rows}',
              };
              for (final MapEntry(key: change, value: rows)
                  in parted.all.entries) {
                if (rows.every((rows) => kept.contains('$change@$rows'))) {
                  whole.add(change);
                }
              }
            }
            final changes = _withSameIn(read, whole);
            await ReviewMark.db.insert(
              session,
              [
                for (final change in changes)
                  ReviewMark(
                    pageId: pageId,
                    path: read.pathOf[change]!,
                    change: change,
                    markedAt: now,
                  ),
              ],
              ignoreConflicts: true,
              transaction: transaction,
            );
            return changes;
          }
          // A part taken back takes its change's mark, and the same
          // change's, with it; the change's other parts stay, those of a
          // change marked whole, as its file's mark marks it, marked now
          // each as a part.
          final changes = _withSameIn(read, [
            ...asked,
            for (final part in split) part.change,
          ]);
          if (changes.isEmpty) return changes;
          final wholly = _withSameIn(read, asked).toSet();
          final parting = {
            for (final (:change, rows: _) in split)
              if (!wholly.contains(change)) change,
          };
          final wasWhole = parting.isEmpty
              ? const <String>{}
              : {
                  for (final mark in await ReviewMark.db.find(
                    session,
                    where: (t) =>
                        t.pageId.equals(pageId) & t.change.inSet(parting),
                    transaction: transaction,
                  ))
                    mark.change,
                };
          await ReviewMark.db.deleteWhere(
            session,
            where: (t) =>
                t.pageId.equals(pageId) & t.change.inSet(changes.toSet()),
            transaction: transaction,
          );
          if (wholly.isNotEmpty) {
            await ReviewPartMark.db.deleteWhere(
              session,
              where: (t) => t.pageId.equals(pageId) & t.change.inSet(wholly),
              transaction: transaction,
            );
          }
          final takenBack = {
            for (final (:change, :rows) in split) '$change@$rows',
          };
          await ReviewPartMark.db.insert(
            session,
            [
              for (final change in wasWhole)
                for (final rows in parted?.all[change] ?? const <String>[])
                  if (!takenBack.contains('$change@$rows'))
                    ReviewPartMark(pageId: pageId, change: change, rows: rows),
            ],
            ignoreConflicts: true,
            transaction: transaction,
          );
          for (final (:change, :rows) in split) {
            await ReviewPartMark.db.deleteWhere(
              session,
              where: (t) =>
                  t.pageId.equals(pageId) &
                  t.change.equals(change) &
                  t.rows.equals(rows),
              transaction: transaction,
            );
          }
          return changes;
        }),
      );
      await _keepReviewed(
        pageId,
        read,
        unmarked: marked ? const {} : await _writersOf(read, changes),
      );
      _tell(
        pageId,
        ReviewEvent(kind: ReviewEventKind.state, state: await _stateOf(pageId)),
      );
      _workMoved(pageId);
    });
  }

  /// The commits of [read] that wrote [changes], by their keys, from their
  /// files' reads ([_changesRead]), a folded file's one change's those that
  /// changed it (S224): those a taken-back mark makes no longer reviewed
  /// whole ([_keepReviewed]). Read for those files alone, as a mark's taking
  /// back asks of them; a file git can't read gives none, logged.
  Future<Set<String>> _writersOf(
    _ReadReview read,
    List<String> changes,
  ) async {
    final asked = changes.toSet();
    final writers = <String>{};
    for (final file in read.view.files) {
      if (!file.changes.any((change) => asked.contains(change.id))) continue;
      final source = read.sources
          .where((source) => source.key == file.folder)
          .firstOrNull;
      if (source == null) continue;
      final List<ReviewChange> its;
      if (file.folded) {
        its = [
          file.changes.single.copyWith(
            commits: read.touching[file.path] ?? const [],
          ),
        ];
      } else {
        try {
          its = await _changesRead(read, source, file);
        } on ReviewGitException catch (error) {
          _decisions._log('${file.path}\'s changes not read: $error');
          continue;
        }
      }
      for (final change in its) {
        if (!asked.contains(change.id)) continue;
        for (final sha in change.commits) {
          writers.add(source.commitKey(sha));
        }
      }
    }
    return writers;
  }

  /// Seen on review [pageId]: its head is the one you last looked at, for
  /// every device, so what's since your review starts there; a chat's
  /// work's, each folder's head, or what wasn't committed in it then
  /// (S130); each with this Seen's time, as its History's flag says it
  /// (S200, S459). With [folder], a folder's key ([ReviewFolderView.key]),
  /// as a review a unit scopes sees it (S459; review.md, *A unit scopes
  /// the review*), that folder's alone: the others keep where and when you
  /// last looked, so what came since in them still waits. The review's own
  /// time moves with a whole Seen, or one of its own line alone: a PR's, a
  /// local branch's, or what landed on a team's branch.
  ///
  /// With [heads], the head the app had drawn of each folder by its key,
  /// each is seen there, so what came since is new still, and a folder or a
  /// unit it hadn't drawn is left (S830; [_lookedAt]). None says them all,
  /// as they stand now, as an app from before does.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a [folder] of none of its folders, or a head that's no commit's id.
  Future<void> seen(
    int pageId, {
    String? folder,
    Map<String, String>? heads,
  }) async {
    if (heads?.values.where((head) => !_commitId.hasMatch(head)).firstOrNull
        case final head?) {
      throw DecisionService._invalid('"$head" is no commit\'s id');
    }
    await _reviewOf(pageId);
    await _inReview(pageId, () async {
      if (folder != null && _sourceNow(pageId, folder) == null) {
        throw refusal(
          AgentErrorKind.invalid,
          'review $pageId has no folder "$folder"',
          says: 'This review has no folder "$folder".',
        );
      }
      // Each folder this Seen looks at, by its key, at the head it was seen.
      final at = {
        for (final source in _sourcesOf(pageId))
          if (folder == null || source.key == folder)
            source.key: ?await _lookedAt(source, heads),
      };
      bool sees(String key) => at.containsKey(key);
      final row = _rows[pageId]!;
      // When, History's flag's time (S200).
      final now = _decisions._now().toUtc();
      if (row.source == ReviewSource.pr || row.source == ReviewSource.local) {
        // A local branch's, what wasn't committed where it's checked out
        // (S283).
        final head = at[''];
        if (head == null || row.seenHead == head) return;
        _rows[pageId] = await _updated(
          row.copyWith(seenHead: head, seenAt: now),
          (t) => [t.seenHead, t.seenAt],
        );
      } else if (row.source == ReviewSource.team) {
        // What landed, its row's, keyed empty, and each unit's round,
        // keyed by its name (S131).
        final units = _units[pageId] ?? const <ReviewUnit>[];
        final looked = [
          for (final unit in units)
            if (sees(unit.unit)) unit,
        ];
        if ((!sees('') || row.seenHead == at['']) &&
            looked.every((unit) => unit.seenHead == at[unit.unit])) {
          return;
        }
        if (sees('')) {
          _rows[pageId] = await _updated(
            row.copyWith(seenHead: at[''], seenAt: now),
            (t) => [t.seenHead, t.seenAt],
          );
        }
        final seen = {
          for (final unit in units)
            if (sees(unit.unit))
              unit.unit: unit.copyWith(seenHead: at[unit.unit], seenAt: now)
            // One this Seen leaves, seen before S459 with no time of its
            // own, keeps the review's, which this Seen moves.
            else if (sees('') && _timeless(unit.seenHead, unit.seenAt))
              unit.unit: unit.copyWith(seenAt: row.seenAt),
        };
        if (seen.isNotEmpty) {
          await _decisions.withSession(
            (session) => ReviewUnit.db.update(
              session,
              [...seen.values],
              columns: (t) => [t.seenHead, t.seenAt],
            ),
          );
        }
        _units[pageId] = [for (final unit in units) seen[unit.unit] ?? unit];
      } else {
        final folders = _folders[pageId] ?? const <ReviewFolder>[];
        final looked = [
          for (final each in folders)
            if (sees(_keyOf(row.folder, each.folder))) each,
        ];
        if (looked.every(
          (each) => each.seenHead == at[_keyOf(row.folder, each.folder)],
        )) {
          return;
        }
        final seen = {
          for (final each in looked)
            each.folder: each.copyWith(
              seenHead: at[_keyOf(row.folder, each.folder)],
              seenAt: now,
            ),
        };
        await _decisions.withSession(
          (session) => ReviewFolder.db.update(
            session,
            [...seen.values],
            columns: (t) => [t.seenHead, t.seenAt],
          ),
        );
        _folders[pageId] = [
          for (final each in folders) seen[each.folder] ?? each,
        ];
        if (folder == null) {
          // One away as you see it whole, seen before S459 with no time of
          // its own, keeps the review's, which this Seen moves, for its
          // return.
          final away = _away[pageId] ?? const <String, ReviewFolder>{};
          final timed = [
            for (final each in away.values)
              if (_timeless(each.seenHead, each.seenAt))
                each.copyWith(seenAt: row.seenAt),
          ];
          if (timed.isNotEmpty) {
            await _decisions.withSession(
              (session) => ReviewFolder.db.update(
                session,
                timed,
                columns: (t) => [t.seenAt],
              ),
            );
            _away[pageId] = {
              ...away,
              for (final each in timed) each.folder: each,
            };
          }
          _rows[pageId] = await _updated(
            row.copyWith(seenAt: now),
            (t) => [t.seenAt],
          );
        }
      }
      await _readOf(pageId);
      _tell(
        pageId,
        ReviewEvent(kind: ReviewEventKind.state, state: await _stateOf(pageId)),
      );
      _workMoved(pageId);
    });
  }

  /// The head a Seen whose app had drawn [heads] looked at of [source]
  /// (S830): its own now, where the app says none; else the one drawn, which
  /// leaves what came since new. Null for one it hadn't drawn, and for one
  /// before what you've seen since, as a Seen that comes late says: it
  /// takes nothing back.
  Future<String?> _lookedAt(_Source source, Map<String, String>? heads) async {
    final now = source.uncommitted ?? source.head;
    final drawn = heads == null ? now : heads[source.key];
    final seen = source.seenHead;
    if (drawn == null || drawn == now || seen == null || seen == drawn) {
      return drawn;
    }
    if (seen == now) return null;
    final met = await _git.mergeBase(source.folder, drawn, seen);
    return met == drawn ? null : drawn;
  }

  /// A commit's id, as git writes one in full.
  static final _commitId = RegExp(r'^[0-9a-f]{40}(?:[0-9a-f]{24})?$');

  /// Whether a folder's or a unit's line at [seenHead] and [seenAt] was
  /// seen before S459 kept each one's own time: it stands at its review's
  /// time, which it keeps as a Seen moves the review's own.
  static bool _timeless(String? seenHead, DateTime? seenAt) =>
      seenHead != null && seenAt == null;

  /// The entry's fields of a note on [path], review [page]'s lines at the
  /// commit [address] names, its folder's head when null, what isn't
  /// committed there when there is that (S130), as [PageService.note]
  /// keeps them: the file and lines as `lib/picker.dart:58-60`, or `:58`
  /// for one, a path carrying its folder ([ReviewFile.path]); those lines'
  /// text there, as `element`; the commit in full, as `address`.
  ///
  /// Given [held], as its agent's own note asks (S333), the commit is one
  /// the review holds in the file's own folder ([_heldCommits]): one only
  /// another folder holds is refused, naming the same lines there, as the
  /// review lists them. A PR's review just opened is waited for till its
  /// code came in (S712; [_codeCame]), so never inside the decisions'
  /// writes.
  ///
  /// Throws [AgentException] `invalid` for a [path] of no file's lines, or
  /// of none of its folders', a commit its folder's repository lacks, or
  /// one not [held] in that folder, or lines its file doesn't have there;
  /// and as [_codeCame] does.
  Future<Map<String, Object?>> _linesOf(
    Page page, {
    required String path,
    String? address,
    Map<String, Set<String>>? held,
  }) async {
    final review = _rows[page.id];
    if (review == null) {
      throw DecisionService._notFound('no review ${page.id}');
    }
    final named = fileLinesOf(path);
    if (named == null) {
      throw DecisionService._invalid(
        '"$path" names no lines: a review\'s note is on <file>:<first>-<last>, '
        'its first line before its last, as lib/src/sync_streams.dart:58-60',
      );
    }
    final (path: file, :first, :last) = named;
    await _codeCame(page.id!);
    final found = _sourceFor(page.id!, file);
    if (found == null) {
      throw DecisionService._invalid(
        '$file is in none of the review\'s folders',
      );
    }
    final (:source, :local) = found;
    final at = address == null || address.isEmpty ? source.at : address;
    final commit = await _git.commitOf(source.folder, at);
    if (commit == null) {
      throw DecisionService._invalid('the review has no commit $at');
    }
    if (held != null && !(held[source.key]?.contains(commit) ?? false)) {
      // A commit another folder holds: the same file there, as the review
      // lists it.
      final other = held.entries
          .where(
            (each) => each.key != source.key && each.value.contains(commit),
          )
          .firstOrNull
          ?.key;
      if (other != null) {
        final there = _pathOfLines(
          other.isEmpty ? local : '$other/$local',
          first,
          last,
        );
        throw DecisionService._invalid(
          '${_short(commit)} is a commit of '
          '${other.isEmpty ? 'the folder you started in' : other}, not of '
          '$file\'s: name its lines as the review lists them there, $there',
        );
      }
      final folder = source.key.isEmpty ? '' : ' in ${source.key}';
      throw DecisionService._invalid(
        'the review holds no commit ${_short(commit)}$folder: its changes '
        'there run from ${_short(source.base)} to ${_short(source.at)}, with '
        'the commits force pushes replaced',
      );
    }
    var own = file;
    var text = await _git.show(source.folder, commit, local);
    if (text == null) {
      // Named as another commit of the review has it (A730).
      if (await _nameAt(source, local, commit) case final there?) {
        own = source.pathOf(there);
        text = await _git.show(source.folder, commit, there);
      }
    }
    if (text == null) {
      throw DecisionService._invalid('$file isn\'t at ${_short(commit)}');
    }
    final lines = _linesIn(text);
    if (last > lines.length) {
      throw DecisionService._invalid(
        '$own has ${lines.length} ${lines.length == 1 ? 'line' : 'lines'} at '
        '${_short(commit)}',
      );
    }
    return {
      'path': _pathOfLines(own, first, last),
      'element': lines.sublist(first - 1, last).join('\n'),
      'address': commit,
    };
  }

  /// What the file [local] of [source]'s folder, which [commit] doesn't have,
  /// is called there: a rename git finds from there to the review's head
  /// gave it this name, or one from the base by then took it (A730). Null for
  /// neither.
  Future<String?> _nameAt(_Source source, String local, String commit) async {
    try {
      Future<List<DiffFile>> renamedIn(String from, String to) async => [
        for (final file in await _git.diff(
          source.folder,
          from,
          to,
          hunks: false,
        ))
          if (file.status == 'R') file,
      ];
      for (final file in await renamedIn(commit, source.at)) {
        if (file.path == local) return file.from;
      }
      for (final file in await renamedIn(source.base, commit)) {
        if (file.from == local) return file.path;
      }
      return null;
    } on ReviewGitException {
      return null;
    }
  }

  /// The commits review [pageId] holds (S333), by sha, by the key of the
  /// folder that holds them ([ReviewCommit.folder]): each folder's base and
  /// head, what isn't committed over it, and each commit it lists there,
  /// those a force push replaced too ([_historyOf]), as [commitDiff] serves
  /// one. A commit two folders share is held in each that lists it. It
  /// waits for the review's read alone, so never inside the decisions'
  /// writes.
  ///
  /// Throws [AgentException] `notFound` for no such review.
  Future<Map<String, Set<String>>> _heldCommits(int pageId) async {
    await _reviewOf(pageId);
    final read = await _inReview(pageId, () => _readOf(pageId));
    final held = <String, Set<String>>{
      for (final source in read.sources)
        source.key: {source.base, source.head, source.at},
    };
    for (final commit in _historyOf(read)) {
      (held[commit.folder] ??= {}).add(commit.sha);
    }
    return held;
  }

  /// The commits [read], a review's, shows in History (S200): its own,
  /// then those each force push replaced ([ReviewView.pushes]).
  static List<ReviewCommit> _historyOf(_ReadReview read) => [
    ...read.view.commits,
    for (final push in read.view.pushes ?? const <ReviewPushView>[])
      ...push.replaced,
  ];

  /// [file]'s lines [first] to [last], as a note names them: as
  /// `lib/picker.dart:58-60`, or `:58` for one.
  static String _pathOfLines(String file, int first, int last) =>
      first == last ? '$file:$first' : '$file:$first-$last';

  /// [text]'s lines, its last newline ending its last line ([linesIn]).
  static List<String> _linesIn(String text) => linesIn(text);

  /// [sha] as the CLI's lines print a commit: its first 7 characters.
  static String _short(String sha) =>
      sha.length > 7 ? sha.substring(0, 7) : sha;

  /// The lines a review's note [entry] is on, as its watch line shows them
  /// after its words ([linesShown]): a line each, numbered, at most
  /// [shownLines], then how many more; none for an entry with no lines.
  static String _linesShown(Map<String, Object?> entry) {
    final named = fileLinesOf('${entry['path'] ?? ''}');
    final text = entry['element'];
    if (named == null || text is! String) return '';
    return linesShown(named.first, text.split('\n'));
  }

  /// Review [pageId]'s thread moved: a note, a reply, a read or another
  /// entry came. Its state is told again, once for all that came meanwhile,
  /// to every device that follows it.
  void _threadMoved(int pageId) {
    // Its notes' answers move its row of the work list (S130).
    if (!_closed) _workMoved(pageId);
    // Its drafts move its PR's row in its lanes (S567).
    if (!_closed && _rows[pageId]?.source == ReviewSource.pr) {
      _lanes.draftsMoved(pageId);
      _unposted.pageMoved(pageId);
    }
    _stateMoved(pageId);
  }

  /// Review [pageId]'s state moved: it's told again, once for all that came
  /// meanwhile, to every device that follows it.
  void _stateMoved(int pageId) {
    if (_closed || !_views.hasListener || !_stateQueued.add(pageId)) return;
    unawaited(
      _inReview(pageId, () async {
        _stateQueued.remove(pageId);
        if (_read[pageId] == null || _rows[pageId] == null) return;
        _tell(
          pageId,
          ReviewEvent(
            kind: ReviewEventKind.state,
            state: await _stateOf(pageId),
          ),
        );
      }).catchError((Object error) {
        _decisions._log('could not tell review $pageId\'s state: $error');
      }),
    );
  }

  /// Follows review [pageId]'s head, unless it is followed already; either
  /// way, reads it now ([_moved]), by [pull] when given, its PR as GitHub just
  /// said it is. A chat's work's folders are each followed as its reads find
  /// them ([_followFolders]).
  void _follow(int pageId, {_Pull? pull}) {
    final row = _rows[pageId];
    if (_closed || row == null) return;
    if (_follows.containsKey(pageId)) return _moved(pageId);
    final follow = _follows[pageId] = _HeadFollow()..pull = pull;
    if (row.source == ReviewSource.pr) {
      _known.follows();
      follow.timer = Timer.periodic(
        _decisions.pullEvery,
        (_) => _moved(pageId),
      );
    }
    _moved(pageId);
  }

  /// Reads review [pageId], followed, when its card is of no read of its
  /// sources as they are now ([Review.cardEnds]): a new one's, one's from
  /// before its review kept it (chat-open/p1 A), or one whose push's read
  /// failed, or was cut by the server's stop; and a PR's, from before it said
  /// how much that changes (S1022). Each of its head's checks
  /// asks it ([_moved]), so a read that failed is read again at the next,
  /// git back.
  Future<void> _cardNow(int pageId) async {
    final row = _rows[pageId];
    if (_closed || row == null || !_follows.containsKey(pageId)) return;
    // One whose code its head's check couldn't bring in has none to read.
    if (_awaitsCode(row)) return;
    final isSized =
        row.source != ReviewSource.pr ||
        row.closed != null ||
        row.card?.size != null;
    if (isSized && row.cardEnds == _endsOf(_shownOf(pageId))) return;
    await _readAgain(pageId);
  }

  /// Follows each folder of the repository review [pageId]'s chat worked
  /// in, as its work was last read, its own or not yet, that isn't
  /// followed yet, and stops following those it left (S130; [_followOne]):
  /// a folder that gains a commit or an add joins as it does. What's
  /// written there without moving them is read at its agent's turn's end,
  /// your next open, or as its head or index moves ([_look]).
  Future<void> _followFolders(int pageId) async {
    final follow = _follows[pageId];
    final row = _rows[pageId];
    if (follow == null || row == null || _closed) return;
    if (row.source == ReviewSource.local) return _followLocal(pageId, follow);
    // A team's, its coordinator's folder (S131).
    final folders = row.source == ReviewSource.team
        ? {row.folder}
        : {
            for (final folder in _folders[pageId] ?? const <ReviewFolder>[])
              folder.folder,
            ...?_seenWork[pageId]?.followed,
          };
    for (final gone in [
      for (final path in follow.byFolder.keys)
        if (!folders.contains(path)) path,
    ]) {
      for (final ref in follow.byFolder.remove(gone)!) {
        await ref.stop();
      }
    }
    // Its batches of folders it no longer reads go too (S205).
    for (final gone in [
      for (final path in follow.holds.keys)
        if (!folders.contains(path)) path,
    ]) {
      await follow.release(gone);
    }
    for (final path in folders) {
      if (follow.byFolder.containsKey(path)) continue;
      final refs = follow.byFolder[path] = await _followOne(
        path,
        moved: () => _moved(pageId),
        failed: (error) =>
            _decisions._log('could not watch $path for review $pageId: $error'),
      );
      if (_follows[pageId] != follow || _closed) {
        for (final ref in refs) {
          await ref.stop();
        }
        return;
      }
    }
  }

  /// Follows local branch's review [pageId] (S283) by [follow]: its
  /// branch's ref and its base's, and where it's checked out, that
  /// worktree's index, as a chat's folder is followed ([_followOne]); where
  /// it's checked out nowhere, the refs in its repository's common git
  /// folder. A move of where it's read, or of the ref its base is read
  /// from, stops what it followed before, and its batch goes with it.
  Future<void> _followLocal(int pageId, _HeadFollow follow) async {
    final row = _rows[pageId]!;
    final checkedOut = row.worktree == null;
    final path = checkedOut ? row.folder : row.repository!;
    var against = const <String>[];
    try {
      final refs = await _git.refsOf(path);
      against = switch (row.baseRef) {
        // The ref it names, as git reads a short one; none for a commit.
        final ref? => [
          ?[
            ref,
            'refs/heads/$ref',
            'refs/remotes/$ref',
          ].where((full) => refs.commitOf(full) != null).firstOrNull,
        ],
        // Every copy of its default branch, as a move of any may make
        // another's the nearest (L240).
        null => refs.defaultRefs(row.baseBranch),
      };
    } on ReviewGitException catch (error) {
      _decisions._log('could not read $path for review $pageId: $error');
    }
    final key = [path, ...against].join('\n');
    for (final gone in [
      for (final followed in follow.byFolder.keys)
        if (followed != key) followed,
    ]) {
      for (final ref in follow.byFolder.remove(gone)!) {
        await ref.stop();
      }
    }
    for (final gone in [
      for (final held in follow.holds.keys)
        if (held != row.folder) held,
    ]) {
      await follow.release(gone);
    }
    if (follow.byFolder.containsKey(key) || _closed) return;
    final refs = follow.byFolder[key] = await _followOne(
      path,
      moved: () => _moved(pageId),
      failed: (error) =>
          _decisions._log('could not watch $path for review $pageId: $error'),
      branch: row.branch,
      against: against,
      index: checkedOut,
    );
    if (_follows[pageId] != follow || _closed) {
      for (final ref in refs) {
        await ref.stop();
      }
    }
  }

  /// Holds the batch of [folder]'s repository for review [pageId] while
  /// its head is followed (S205; [ReviewGit.hold]): its reads there start
  /// no git each, and its unfollow lets it go. Nothing for a review not
  /// followed, as one only opened, or a folder it holds already.
  Future<void> _holdFor(int pageId, String folder) async {
    final follow = _follows[pageId];
    if (follow == null || follow.stopped || follow.holds.containsKey(folder)) {
      return;
    }
    follow.holds[folder] = null;
    try {
      final release = await _git.hold(folder);
      // Stopped, or let go, as it was asked.
      if (follow.stopped || !follow.holds.containsKey(folder)) {
        await release();
        return;
      }
      follow.holds[folder] = release;
    } on ReviewGitException catch (error) {
      follow.holds.remove(folder);
      _decisions._log('review $pageId reads $folder with no batch: $error');
    }
  }

  /// Follows the folder at [path], a working tree's top (S130): its index,
  /// which a commit, an add or a checkout moves, its branch's ref, and its
  /// default branch's, as main taking some of its commits moves its base.
  /// A local branch's review (S283) names its [branch], the refs its base
  /// is read from, [against], each followed, and, for one checked out
  /// nowhere, followed in its repository's common git folder, no [index].
  /// [moved] is called for each move, not for the follows' first calls,
  /// and once they've all started: what moved between the read before
  /// them and their start is read then. Given [since], when that read
  /// began, only when what they follow was written since (S159; Code's
  /// Work): a ref packed away, or one git keeps in no file, counts as
  /// written.
  Future<List<RefFollow>> _followOne(
    String path, {
    required void Function() moved,
    required void Function(Object error) failed,
    DateTime? since,
    String? branch,
    List<String>? against,
    bool index = true,
  }) async {
    final refs = <RefFollow>[];
    final files = <String>[];
    var gitDir = '';
    var started = false;
    void each() {
      if (started) moved();
    }

    try {
      // Its common git folder and its index, then its refs, each in one
      // read (S205).
      final watched = await _git.watchedOf(path);
      gitDir = watched.common;
      final heads = await _git.refsOf(path);
      final followed = branch ?? heads.branch;
      final baseBranch = await heads.defaultBranch();
      // The copy of its default branch its base is read from (L240), or
      // the ref named in its place (S283).
      final head = heads.head;
      final bases =
          against ??
          [
            (head == null ? null : await heads.baseRefOf(head, baseBranch)) ??
                heads.defaultRefs(baseBranch).firstOrNull ??
                'refs/remotes/origin/$baseBranch',
          ];
      if (index) {
        files.add(watched.index);
        refs.add(
          await RefFollow.file(
            path: watched.index,
            every: _decisions.mainEvery,
            moved: each,
            failed: failed,
            watch: _decisions.folderWatch,
          ),
        );
      }
      for (final ref in {
        if (followed != null) 'refs/heads/$followed',
        ...bases,
      }) {
        files.add('$gitDir/$ref');
        refs.add(
          await RefFollow.start(
            gitDir: gitDir,
            ref: ref,
            every: _decisions.mainEvery,
            moved: each,
            failed: failed,
            watch: _decisions.folderWatch,
          ),
        );
      }
    } on Object catch (error) {
      failed(error);
    }
    started = true;
    if (refs.isNotEmpty &&
        (since == null || await _writtenSince(files, gitDir, since))) {
      moved();
    }
    return refs;
  }

  /// Whether any of [files], a folder's index and refs in its common git
  /// folder [gitDir], was written at or after [since], to the millisecond
  /// a file's time keeps (S159): a ref with no file of its own by its
  /// `packed-refs`, and one with neither as written.
  static Future<bool> _writtenSince(
    List<String> files,
    String gitDir,
    DateTime since,
  ) async {
    final from = DateTime.fromMillisecondsSinceEpoch(
      since.millisecondsSinceEpoch,
    );
    for (final file in files) {
      var stat = await FileStat.stat(file);
      if (stat.type == FileSystemEntityType.notFound) {
        stat = await FileStat.stat('$gitDir/packed-refs');
      }
      if (stat.type == FileSystemEntityType.notFound ||
          !stat.modified.isBefore(from)) {
        return true;
      }
    }
    return false;
  }

  /// Stops following review [pageId]'s head, as its agent dropped it: its
  /// bases' folders leave their language servers, which stay warm for
  /// their quiet (S161), and are removed, as its checks' logs are (S970).
  Future<void> _unfollow(int pageId) async {
    await _opened.forget(pageId);
    await _follows.remove(pageId)?.stop();
    // Its packages leave the line, and go on once it's open again (S875), but
    // for those of a folder that another review reads on, as one of the same
    // pull request in another project does (S1003).
    for (final worktree in [
      ?_rows[pageId]?.worktree,
      for (final unit in _units[pageId] ?? const <ReviewUnit>[]) unit.worktree,
    ]) {
      if (_follows.keys.any((each) => _rows[each]?.worktree == worktree)) {
        continue;
      }
      unawaited(_heads.leave(worktree));
    }
    await _inBase(pageId, () async {
      final bases = Directory(_basesOf(pageId));
      if (!await bases.exists()) return;
      await _leaveBases(bases.path);
      await bases.delete(recursive: true);
    });
    await _basesMoved(pageId);
  }

  /// Review [pageId]'s exported bases moved, one written or its folders
  /// gone: every device following it is told its state, which names them
  /// (S161, rule A; [ReviewState.resolvedBases]).
  Future<void> _basesMoved(int pageId) async {
    if (_read[pageId] == null ||
        _rows[pageId] == null ||
        _pages._rows[pageId] == null) {
      return;
    }
    try {
      _tell(
        pageId,
        ReviewEvent(kind: ReviewEventKind.state, state: await _stateOf(pageId)),
      );
    } on Object catch (error) {
      _decisions._log('review $pageId: its bases not told: $error');
    }
  }

  /// Review [pageId]'s head may have moved: read once, and once more for
  /// all that came during it; then its card, when it's of no read of its
  /// sources as they are now ([_cardNow]).
  void _moved(int pageId, {String? unit}) {
    final follow = _follows[pageId];
    if (follow == null) return;
    // What its next read takes of a team's units' findings (S605): those
    // told moved, or all once a move named none.
    if (unit == null) {
      follow.units = null;
    } else {
      follow.units?.add(unit);
    }
    if (follow.queued) return;
    follow.queued = true;
    unawaited(
      _inReview(pageId, () async {
        follow.queued = false;
        final units = follow.units;
        follow.units = {};
        await _readHead(pageId, units: units);
        await _cardNow(pageId);
      }).catchError((Object error) {
        _decisions._log('could not read review $pageId\'s head: $error');
      }),
    );
  }

  /// Reads what a PR's review [pageId] says of its PR beside its code, as a
  /// device follows it: its own parts (S258), its checks (S698) and the issues
  /// it closes (S980).
  void _readBeside(int pageId) {
    _github.read(pageId);
    _checks.read(pageId);
    _closes.read(pageId);
  }

  /// Reads review [pageId]'s head and base, and takes them when either
  /// moved ([_headIs]): its PR through gh, fetched, its base retargeted to
  /// another branch or moved under it; a chat's work's folders read again
  /// ([_readFolders]). A PR found merged or closed since its review last
  /// took a close closes it (S291; [_closeOn]), once its head is taken,
  /// unless your words on it wait: then it goes on following its head, and
  /// a later read closes it, once they no longer do.
  Future<void> _readHead(int pageId, {Set<String>? units}) async {
    final row = _rows[pageId];
    final page = _pages._rows[pageId];
    if (_closed ||
        row == null ||
        page == null ||
        page.droppedAt != null ||
        row.closed != null) {
      return;
    }
    if (row.source == ReviewSource.team) {
      return _readTeam(pageId, told: units);
    }
    if (row.source == ReviewSource.local) return _readLocal(pageId);
    if (row.source != ReviewSource.pr) return _readFolders(pageId);
    final awaits = _awaitsCode(row);
    if (!awaits) await _holdFor(pageId, row.folder);
    final follow = _follows[pageId];
    final read = follow?.pull;
    follow?.pull = null;
    final now = await _pullNow(row, read);
    if (now == null) return;
    var closed = now.closed;
    if (_takesClose.remove(pageId) && closed != null) {
      _rows[pageId] = await _updated(
        _rows[pageId]!.copyWith(pullClosedAt: closed.at),
        (t) => [t.pullClosedAt],
      );
      closed = null;
    }
    if (!awaits) {
      if (await _pullHead(row, now.pull) case final read?
          when read.head != row.head ||
              read.base != row.base ||
              read.baseBranch != row.baseBranch) {
        await _headIs(pageId, read.head, baseBranch: read.baseBranch);
      }
    } else if (closed == null) {
      // What GitHub says of it waits for none of its code (S875).
      if (_isFollowed(pageId)) {
        _readBeside(pageId);
      }
      // Its code never came in (S712): it comes at its head as it is now.
      try {
        await _bringCodeIn(pageId, now.pull);
      } on AgentException catch (error) {
        _decisions._log('review $pageId: ${error.message}');
      }
    }
    if (_isFollowed(pageId)) _readBeside(pageId);
    // Closed at the head it last read (S291).
    String? waiting;
    if (closed != null) {
      waiting = await _closeOn(
        pageId,
        closed.how,
        url: row.url,
        pullClosedAt: closed.at,
        // Unless you opened it again since it was read (S1006).
        still: () =>
            _acts.closeOf(
              now.pull.address,
              closed,
              asked: now.pull.asked,
              at: now.pull.updatedAt,
            ) !=
            null,
      );
    }
    // What its card and its row say of the PR, once with what its code moved,
    // and a close's with the close (S1022).
    _known.stood(pageId, now.pull.address, stays: waiting != null);
  }

  /// Reads review [pageId]'s chat's work's folders again ([_foldersOf]) and
  /// takes what moved (S130): a folder that now holds changes of its own
  /// joins, with its line in the chat, `Folder <name> · <branch>`; one with
  /// none left goes; one whose head, base or what isn't committed moved
  /// takes them, a new head with its line, `Commit <sha> <subject>`, as a
  /// branch's did; one away whose branch's head moved stands where it's
  /// read, a force push it took kept then (S691). Then, as for a new head
  /// ([_headIs]), the review is read again in place, the marks of changes
  /// it no longer has go, and every device is told. Its row takes its
  /// first folder's branch and ends, which title it; with no folder left,
  /// those of the folder the chat started in as they are now, which its
  /// code is read in then.
  Future<void> _readFolders(int pageId) async {
    final row = _rows[pageId]!;
    final page = _pages._rows[pageId]!;
    final before = _folders[pageId] ?? const <ReviewFolder>[];
    final away = _away[pageId] ?? const <String, ReviewFolder>{};
    final sourcesBefore = _sourcesOf(pageId);
    final seen = _seenWork[pageId] = _WorkRead();
    final read = await _foldersOf(
      page.chatId,
      anchor: row.folder,
      pageId: pageId,
      read: seen,
    );
    final was = {for (final folder in before) folder.folder: folder};
    final now = {for (final folder in read) folder.folder: folder};
    final joined = [
      for (final folder in read)
        if (!was.containsKey(folder.folder)) folder,
    ];
    final gone = [
      for (final folder in before)
        if (!now.containsKey(folder.folder)) folder,
    ];
    // Each that left kept away, at where it stands now when it was read
    // (S200): a rebase paused on a conflict, its branch let go, isn't.
    final left = [
      for (final folder in gone)
        (seen.folders[folder.folder] ?? folder).copyWith(
          id: folder.id,
          seenHead: folder.seenHead,
          seenAt: folder.seenAt,
          away: true,
        ),
    ];
    // Those that come back, from where they stood as they left.
    final back = [
      for (final folder in joined)
        if (away.containsKey(folder.folder)) folder,
    ];
    final fresh = [
      for (final folder in joined)
        if (!away.containsKey(folder.folder)) folder,
    ];
    // Those that stay away, at where their branch stands now once its head
    // moved (S691): a reset writes its files and its index before it moves
    // the branch, so a folder read between the two left at the head it had.
    // One on another branch stays where it stood, for its return.
    final shifted = [
      for (final MapEntry(key: path, value: folder) in away.entries)
        if (!now.containsKey(path))
          if (seen.folders[path] case final at?
              when at.branch == folder.branch && at.head != folder.head)
            at.copyWith(
              id: folder.id,
              seenHead: folder.seenHead,
              seenAt: folder.seenAt,
              away: true,
            ),
    ];
    final moved = [
      for (final folder in read)
        if (was[folder.folder] case final old? when _differs(old, folder))
          folder.copyWith(
            id: old.id,
            seenHead: old.seenHead,
            seenAt: old.seenAt,
          ),
    ];
    // The folder it started in, read with nothing of its own, once no
    // folder is left.
    final bare = read.isEmpty ? seen.anchor : null;
    if (joined.isEmpty &&
        gone.isEmpty &&
        moved.isEmpty &&
        shifted.isEmpty &&
        (bare == null || !_mirrorMoves(row, bare))) {
      return _followFolders(pageId);
    }
    final inserted = await _decisions.withSession((session) async {
      if ([...left, ...moved, ...back, ...shifted] case final kept
          when kept.isNotEmpty) {
        await ReviewFolder.db.update(session, kept);
      }
      return fresh.isEmpty
          ? <ReviewFolder>[]
          : await ReviewFolder.db.insert(session, fresh);
    });
    final updated = {for (final folder in moved) folder.folder: folder};
    _folders[pageId] = _ordered(pageId, [
      for (final folder in before)
        if (now.containsKey(folder.folder)) updated[folder.folder] ?? folder,
      ...back,
      ...inserted,
    ]);
    final standing = {for (final folder in shifted) folder.folder: folder};
    _away[pageId] = {
      for (final MapEntry(key: path, value: folder) in away.entries)
        if (!now.containsKey(path)) path: standing[path] ?? folder,
      for (final folder in left) folder.folder: folder,
    };
    final first = _folders[pageId]!.firstOrNull ?? bare;
    final renamed = first != null && first.branch != row.branch;
    if (first != null && _mirrorMoves(row, first)) {
      _rows[pageId] = await _updated(
        row.copyWith(
          branch: first.branch,
          baseBranch: first.baseBranch,
          base: first.base,
          head: first.uncommitted ?? first.head,
        ),
        (t) => [t.branch, t.baseBranch, t.base, t.head],
      );
    }
    _keepHead(pageId);
    // A folder that came back, or one away that moved, from where it
    // stood as last read; one that left, or moved away, at where it stands
    // now: so the head it's told at is the one it keeps (S691).
    await _keepPushes(
      pageId,
      [
        ...sourcesBefore,
        for (final folder in [...back, ...shifted])
          _sourceOf(row, away[folder.folder]!),
      ],
      left: [
        for (final folder in [...left, ...shifted]) _sourceOf(row, folder),
      ],
    );
    final lines = <(String, String?)>[
      for (final folder in moved)
        if (was[folder.folder]!.head != folder.head)
          (folder.folder, folder.head),
      for (final folder in [...back, ...inserted]) (folder.folder, null),
    ];
    // Each folder's line: a new head's, its subject as [read] lists its
    // commit, else as git names it, and one that joined.
    Future<List<_Add>> addsOf(_ReadReview? read) async {
      final adds = <_Add>[];
      for (final (path, head) in lines) {
        final folder = now[path]!;
        if (head == null) {
          final text = '${_nameOf(path)} · ${folder.branch}';
          adds.add((page) => _pages._addFolder(page, text));
          continue;
        }
        final subject =
            read?.view.commits
                .where((commit) => commit.sha == head)
                .firstOrNull
                ?.subject ??
            await _git.subjectOf(path, head);
        adds.add((page) => _pages._addCommit(page, head, subject));
      }
      return adds;
    }

    final (read: reviewed, :cardMoved) = await _readNow(
      pageId,
      renamed: renamed,
      addsOf: addsOf,
    );
    // A folder that left, or a base that moved, leaves its bases (S177).
    _keepBases(pageId);
    await _keepOnly(pageId, reviewed);
    await _tellPush(
      pageId,
      cardMoved: cardMoved,
      renamed: renamed,
      adds: await addsOf(reviewed),
    );
    _tell(
      pageId,
      ReviewEvent(
        kind: ReviewEventKind.head,
        view: reviewed.view,
        state: await _stateOf(pageId),
      ),
    );
    await _followFolders(pageId);
    _workMoved(pageId);
  }

  /// Reads team's review [pageId] again (S131; review.md, Round 3): its
  /// place, which its team's settings may move (S134; [_teamTopOf]); what
  /// landed on its branch beyond its default branch, its row's
  /// ([_landedIn]); and its units ([_unitsNow]). When
  /// either moved, as for a new head ([_headIs]), it's read again in
  /// place, the marks of changes it no longer has go, and every device is
  /// told; when only where its units stand moved, every device is told
  /// that. What moves every part, its place or its base, as a land moves
  /// it, reads it whole, once; a unit's round read again or joining reads
  /// that unit's part alone, the others' as its last read read them, and
  /// one that leaves takes its part out, the others' kept, so a land whose
  /// base moved before its unit left reads no part twice (S605;
  /// [_compute]). The findings of the units [told] moved, and of those
  /// that left, all when [told] is null or the read is whole, become
  /// threads on their lines, and resolve ([_findingsIn]). Its folder is followed as a chat's folders are
  /// ([_followFolders]): its branch, its default branch and its index.
  Future<void> _readTeam(int pageId, {Set<String>? told}) async {
    await _decisions.teamUnits?.whole;
    var row = _rows[pageId]!;
    final page = _pages._rows[pageId]!;
    final sourcesBefore = _sourcesOf(pageId);
    final units =
        _decisions.teamUnits?.unitsOf(page.chatId) ?? const <TeamUnit>[];
    // What moves every part: its place or its base.
    var whole = false;
    var renamed = false;
    if (await _teamTopOf(page.chatId, row.folder) case final top?
        when top != row.folder) {
      row = _rows[pageId] = await _updated(
        row.copyWith(folder: top),
        (t) => [t.folder],
      );
      whole = true;
    }
    await _holdFor(pageId, row.folder);
    if (await _landedIn(row.folder) case final landed?
        when landed.branch != row.branch ||
            landed.baseBranch != row.baseBranch ||
            landed.base != row.base ||
            landed.head != row.head) {
      _rows[pageId] = await _updated(
        row.copyWith(
          branch: landed.branch,
          baseBranch: landed.baseBranch,
          base: landed.base,
          head: landed.head,
        ),
        (t) => [t.branch, t.baseBranch, t.base, t.head],
      );
      renamed = row.branch != landed.branch;
      whole = true;
    }
    final (:moved, :left) = await _unitsNow(pageId, units);
    // Its findings before what it tells, which counts their threads.
    await _findingsIn(
      pageId,
      units,
      only: whole || told == null ? null : {...told, ...left},
    );
    final read = _read[pageId];
    // One no device read since the server started keeps its card, of its
    // sources as they are: nothing moved, nothing is read (chat-open/p1 A).
    if (whole || moved || left.isNotEmpty) {
      _keepHead(pageId);
      await _keepPushes(pageId, sourcesBefore);
      final (read: reviewed, :cardMoved) = await _readNow(
        pageId,
        renamed: renamed,
        keep: whole ? const {} : read?.parts ?? const {},
      );
      // A unit that left, or a base that moved, leaves its bases (S177).
      _keepBases(pageId);
      await _keepOnly(pageId, reviewed);
      await _tellPush(pageId, cardMoved: cardMoved, renamed: renamed);
      _tell(
        pageId,
        ReviewEvent(
          kind: ReviewEventKind.head,
          view: reviewed.view,
          state: await _stateOf(pageId),
        ),
      );
    } else if (_unitViews(pageId) case final views
        when read != null && jsonEncode(views) != jsonEncode(read.view.units)) {
      final now = _ReadReview(
        view: read.view.copyWith(units: views),
        pathOf: read.pathOf,
        childOf: read.childOf,
        sources: read.sources,
        generated: read.generated,
        touching: read.touching,
        blaming: read.blaming,
        lenses: read.lenses,
        parts: read.parts,
      );
      await _tellPush(pageId, cardMoved: await _keptRead(pageId, now));
      _tell(
        pageId,
        ReviewEvent(
          kind: ReviewEventKind.head,
          view: now.view,
          state: await _stateOf(pageId),
        ),
      );
    }
    await _followFolders(pageId);
    _workMoved(pageId);
  }

  /// What landed on the branch of [top], a working tree's top, beyond its
  /// default branch (S131): its branch, the default one, where it left it
  /// and its HEAD; null for a folder on no branch, or one git can't read.
  Future<({String branch, String baseBranch, String base, String head})?>
  _landedIn(String top) async {
    try {
      return await _git.landedOn(top);
    } on ReviewGitException catch (error) {
      _decisions._log('$top can\'t be read for its team\'s review: $error');
      return null;
    }
  }

  /// Takes team's review [pageId]'s [units] as they are now (S131): each
  /// not landed or dropped whose latest round left a patch is read at its
  /// round's base, its place's HEAD as the round is first read (S134; its
  /// team's worktree, or its coordinator's folder), with the patches of
  /// the units it's built over applied, its own patch over
  /// that, both commits in the server's store ([ReviewGit.patched]), and
  /// in a worktree of its own under `.ruddr/` holding its head's files
  /// ([_unitTree]), where its code is read; at the commit its round was
  /// handed in on once its patches no longer apply at HEAD ([_roundRead]).
  /// A new round reads it again, the head you last looked at kept, as does
  /// a pass with its reviewer's tests, which changes the patch it lands as
  /// ([ReviewUnit.patchSha]; S513); one whose patches apply at
  /// neither keeps the round before. A land of another unit doesn't move
  /// it.
  /// Those landed, dropped or gone leave, their worktrees removed. Returns
  /// whether any joined or moved, and the names of those that left.
  Future<({bool moved, Set<String> left})> _unitsNow(
    int pageId,
    List<TeamUnit> units,
  ) async {
    final row = _rows[pageId]!;
    final teamUnits = _decisions.teamUnits;
    final kept = {
      for (final unit in _units[pageId] ?? const <ReviewUnit>[])
        unit.unit: unit,
    };
    final now = <ReviewUnit>[];
    var moved = false;
    for (final unit in units) {
      if (teamUnits == null ||
          unit.status == UnitStatus.landed ||
          unit.status == UnitStatus.dropped ||
          unit.round < 1 ||
          !await File(teamUnits.patchOf(unit, unit.round)).exists()) {
        continue;
      }
      final was = kept[unit.name];
      // Its round's patch as it lands, the one with its reviewer's tests
      // once it passed with them (S513): read again once that changes. One
      // read before S513, which kept no sha, was its member's patch, and
      // stands until it passes.
      if (was != null &&
          was.round == unit.round &&
          switch (was.patchSha) {
            null => unit.status != UnitStatus.passed,
            final sha => sha == unit.patchSha,
          }) {
        now.add(was);
        continue;
      }
      final read = await _unitRead(row, unit, was);
      if (read != null) moved = true;
      if (read ?? was case final taken?) now.add(taken);
    }
    final gone = [
      for (final unit in kept.values)
        if (!now.any((each) => each.unit == unit.unit)) unit,
    ];
    if (gone.isNotEmpty) {
      await _decisions.withSession(
        (session) => ReviewUnit.db.delete(session, gone),
      );
      for (final unit in gone) {
        try {
          await _heads.leave(unit.worktree, forgets: true);
          await _worktrees.removeAt(
            row.folder,
            _unitTree(pageId, unit.unit),
            what: ReviewWorktrees.reviewOf([unit.unit]),
          );
        } on Object catch (error) {
          _decisions._log(
            'review $pageId: ${unit.unit}\'s worktree not removed: $error',
          );
        }
      }
    }
    _units[pageId] = now;
    return (moved: moved, left: {for (final unit in gone) unit.unit});
  }

  /// Removes team's review [row]'s worktrees in its folder's `.ruddr/`
  /// that nothing reads (S177): each of a unit not among its units, as its
  /// leave takes it ([_unitsNow]), and, its page dropped, of one landed,
  /// dropped or gone from its team since, which its review reads no more;
  /// that one's row stays, so its return reads it again and takes it out of
  /// what it shows. One of another review's is that one's to judge, unless
  /// that review is gone.
  Future<void> _sweepTrees(Review row) {
    final pageId = row.pageId;
    final page = _pages._rows[pageId];
    final teamUnits = _decisions.teamUnits;
    final standing = page?.droppedAt == null || teamUnits == null
        ? null
        : {
            for (final unit in teamUnits.unitsOf(page!.chatId))
              if (unit.status != UnitStatus.landed &&
                  unit.status != UnitStatus.dropped)
                unit.name,
          };
    final read = {
      for (final unit in _units[pageId] ?? const <ReviewUnit>[])
        if (standing?.contains(unit.unit) ?? true) _unitTree(pageId, unit.unit),
    };
    return _worktrees.sweep(row.folder, (found) {
      // Its note goes with it ([_HeadFolders]).
      final name = found.endsWith(_HeadFolders.making)
          ? found.substring(0, found.length - _HeadFolders.making.length)
          : found;
      final page = int.tryParse(_unitTreeName.firstMatch(name)?[1] ?? '');
      if (page == null) return false;
      if (page != pageId) return _rows[page] == null;
      return !read.contains(name);
    });
  }

  /// [unit]'s latest round read for team's review [row] (S131), as
  /// [_unitsNow] says, its row written, its round before [was]'s; null
  /// when its patches apply neither at its place's HEAD nor where its
  /// round was handed in ([_roundRead]), or git can't write it.
  Future<ReviewUnit?> _unitRead(
    Review row,
    TeamUnit unit,
    ReviewUnit? was,
  ) async {
    try {
      final round = await _roundRead(
        row.folder,
        unit,
        unit.round,
        of: 'review ${row.pageId}',
      );
      if (round == null) return null;
      final (:at, :base, :head, :patches) = round;
      final name = _unitTree(row.pageId, unit.name);
      final what = ReviewWorktrees.reviewOf([unit.name]);
      final generators = await _decisions.teamUnits!.generatorsOf(
        unit.coordinatorChatId,
      );
      // No package of its round before runs there as it's laid out anew.
      await _heads.leave(await _worktrees.pathAt(row.folder, name));
      final worktree = await _worktrees.prepareAt(
        row.folder,
        name,
        at,
        patches: patches,
        generators: generators,
        what: what,
      );
      _heads.ask(
        worktree,
        _HeadLayout(
          repository: row.folder,
          name: name,
          at: at,
          base: base,
          head: head,
          patches: patches,
          generators: generators,
          what: what,
          inClone: false,
        ),
        made: true,
      );
      final read = ReviewUnit(
        id: was?.id,
        pageId: row.pageId,
        unit: unit.name,
        round: unit.round,
        base: base,
        head: head,
        worktree: worktree,
        seenHead: was?.seenHead,
        seenAt: was?.seenAt,
        patchSha: unit.patchSha,
      );
      return await _decisions.withSession(
        (session) => was == null
            ? ReviewUnit.db.insertRow(session, read)
            : ReviewUnit.db.updateRow(session, read),
      );
    } on ReviewGitException catch (error) {
      _decisions._log(
        'review ${row.pageId}: ${unit.name}\'s round ${unit.round} can\'t be '
        'read: $error',
      );
      return null;
    } on ReviewWorktreeException catch (error) {
      _decisions._log(
        'review ${row.pageId}: ${unit.name}\'s round ${unit.round} has no '
        'worktree: $error',
      );
      return null;
    }
  }

  /// [unit]'s round [round] read at [at], a commit of its team's
  /// repository, whose working tree's top is [folder] (S131): its base,
  /// the patches of the units it's built over, [over], each at its round,
  /// as the patch of its [sha] when given, else as it lands
  /// ([TeamUnits.landingPatchOf]), the one with its reviewer's tests when
  /// it passed with them (S513), applied at [at], and its head, its own
  /// patch of [round] as it lands over
  /// that, both commits in the server's store ([ReviewGit.patched]); with
  /// the patches applied, in order.
  ///
  /// Throws [ReviewGitException] when a patch doesn't apply there.
  Future<_RoundRead> _roundAt(
    String folder,
    TeamUnit unit,
    int round,
    String at,
    List<({TeamUnit unit, int round, String? sha})> over,
  ) async {
    final teamUnits = _decisions.teamUnits!;
    final under = [
      for (final (unit: each, :round, :sha) in over)
        await teamUnits.landingPatchOf(each, round, sha: sha),
    ];
    final own = await teamUnits.landingPatchOf(unit, round);
    final generators = await teamUnits.generatorsOf(unit.coordinatorChatId);
    final base = over.isEmpty
        ? at
        : await _git.patched(
            folder,
            at,
            under,
            generators: generators,
            store: _store,
            message:
                '${wordList([for (final (unit: each, round: _, sha: _) in over) each.name])}, '
                'which ${unit.name} is built over',
            author: unit.member,
          );
    final head = await _git.patched(
      folder,
      base,
      [own],
      generators: generators,
      store: _store,
      message: '${unit.name} round $round: ${unit.title}',
      author: unit.member,
    );
    return (at: at, base: base, head: head, patches: [...under, own]);
  }

  /// Where [unit]'s round [round] is read in its team's [folder] (S131),
  /// for its review or its Work row ([of], who reads it, for the log), as
  /// [_roundAt] reads it: at its place's HEAD now, over the latest
  /// rounds of the units it's built over, as the round is first read;
  /// else, its patches no longer applying there, as it was checked when it
  /// was handed in ([TeamUnits.checkedOf]): at HEAD over those units'
  /// rounds then, as one of them took a new round since, then at the
  /// commit it was checked on, so a unit handed in before HEAD or the
  /// units under it moved on stays. Null when they apply at none, why
  /// logged.
  Future<_RoundRead?> _roundRead(
    String folder,
    TeamUnit unit,
    int round, {
    required String of,
  }) async {
    final teamUnits = _decisions.teamUnits!;
    final now = await _git.commitOf(folder, 'HEAD');
    final latest = [
      for (final each in teamUnits.overOf(unit))
        (unit: each, round: each.round, sha: each.patchSha),
    ];
    final checked = await teamUnits.checkedOf(unit, round);
    final tries = [
      if (now != null) (at: now, over: latest),
      if (now != null && checked != null) (at: now, over: checked.over),
      if (checked != null) (at: checked.base, over: checked.over),
    ];
    Object why = 'its place has no HEAD';
    final tried = <String>{};
    for (final (:at, :over) in tries) {
      final named = [
        at,
        for (final (unit: each, :round, :sha) in over)
          '${each.name}:$round:$sha',
      ].join(' ');
      if (!tried.add(named)) continue;
      try {
        return await _roundAt(folder, unit, round, at, over);
      } on ReviewGitException catch (error) {
        why = error;
      }
    }
    _decisions._log('$of: ${unit.name}\'s round $round can\'t be read: $why');
    return null;
  }

  /// The name of team's review [pageId]'s unit [unit]'s worktree under
  /// `.ruddr/` (S131), never a reviewer's `review-<unit>`.
  static String _unitTree(int pageId, String unit) =>
      'team-$pageId-${unit.toLowerCase()}';

  /// A team's review's unit's worktree, as [_unitTree] names it, with its
  /// review's page.
  static final _unitTreeName = RegExp(r'^team-([0-9]+)-[a-z0-9]+$');

  /// What the reviews left on disk goes as the server starts (S177), by
  /// the rules that take it as they run, no read being under way yet:
  /// each review's bases but its folders' bases as they are now
  /// ([_basesKept]); all the bases of a review dropped or gone, as its
  /// drop takes them ([_unfollow]), and its checks' logs (S970); and a
  /// team's review's worktree of a unit no longer among its units, as its
  /// leave takes it ([_unitsNow]), a dropped one's units judged as they
  /// stand ([_sweepTrees]).
  /// What fails is logged, and left for the next start.
  Future<void> _clearLeftovers() async {
    try {
      final bases = Directory('${_decisions.directory}/reviews/bases');
      if (await bases.exists()) {
        await for (final entry in bases.list(followLinks: false)) {
          final pageId = int.tryParse(
            entry.path.substring(bases.path.length + 1),
          );
          if (_closed) return;
          if (entry is! Directory || pageId == null) continue;
          final gone = await _inBase(pageId, () async {
            if (_rows[pageId] != null &&
                _pages._rows[pageId]?.droppedAt == null) {
              return _basesKept(pageId);
            }
            await _leaveBases(entry.path);
            await entry.delete(recursive: true);
            return true;
          });
          if (gone) await _basesMoved(pageId);
        }
      }
      await _opened.clearLeftovers();
      // Each team's review's in turn with its reads, which make them.
      for (final row in [..._rows.values]) {
        if (_closed) return;
        if (row.source != ReviewSource.team) continue;
        final pageId = row.pageId;
        await _inReview(pageId, () => _sweepTrees(row));
      }
    } on Object catch (error) {
      _decisions._log('the reviews\' leftovers not all cleared: $error');
    }
  }

  /// Team's review [pageId]'s units as the app draws them (S131), each
  /// where it stands now; null for another review.
  List<ReviewUnitView>? _unitViews(int pageId) {
    if (_rows[pageId]?.source != ReviewSource.team) return null;
    final chatId = _pages._rows[pageId]!.chatId;
    final units = {
      for (final unit
          in _decisions.teamUnits?.unitsOf(chatId) ?? const <TeamUnit>[])
        unit.name: unit,
    };
    return [
      for (final kept in _units[pageId] ?? const <ReviewUnit>[])
        if (units[kept.unit] case final unit?)
          ReviewUnitView(
            key: kept.unit,
            name: unit.name,
            title: unit.title,
            member: unit.member,
            reviewer: unit.reviewer,
            status: unit.status,
            goesInWith: unit.status == UnitStatus.passed
                ? unit.goesInWith
                : null,
            round: kept.round,
            unitRound: unit.round,
            base: kept.base,
            head: kept.head,
          ),
    ];
  }

  /// Writes the findings of team's review [pageId]'s [units] that name a
  /// file's lines as threads on them (S131; review.md, Round 3), by their
  /// reviewer: the open ones alone, a unit's latest findings while it's
  /// neither passed, landed nor dropped. Each is on the lines of its
  /// round's head, the unit's name before the path, as
  /// `S131/lib/x.dart:12`: the round the review reads, or the one before,
  /// read for it ([_roundRead]), as round 1's findings stay open while its
  /// round 2 waits for its review. A line naming several files' lines
  /// takes the first whose file that head has, with those lines
  /// ([_namedIn]); one naming none there, as a probe's file's, stays its
  /// findings' text alone. Each is written once, by its step and its place
  /// among the step's, so a stop between two writes leaves the rest to the
  /// next read; a review stopped writes none. A finding resolves once its
  /// unit's next findings come, or it passed, landed or was dropped: a
  /// round's findings are the ones still open. With [only], the findings
  /// of the units it names alone are read (S605), those a move told: the
  /// others' threads stand as they are.
  Future<void> _findingsIn(
    int pageId,
    List<TeamUnit> units, {
    Set<String>? only,
  }) async {
    final teamUnits = _decisions.teamUnits;
    final page = _pages._rows[pageId];
    if (teamUnits == null || page == null || page.droppedAt != null) return;
    final thread = await _pages._threadOf(page);
    final resolved = {
      for (final entry in thread)
        if (entry['kind'] == 'resolve') entry['note'],
    };
    // Each finding written, by its step and its place among the step's.
    final written = <String>{};
    final open = <String, ({String unit, int round})>{};
    for (final entry in thread) {
      if (entry case {
        'kind': 'finding',
        'id': final String id,
        'path': final String path,
        'round': final int round,
      } when path.contains('/')) {
        final unit = path.substring(0, path.indexOf('/'));
        if (entry case {'step': final int step, 'finding': final int at}) {
          written.add('$step/$at');
        }
        if (!resolved.contains(id)) open[id] = (unit: unit, round: round);
      }
    }
    final row = _rows[pageId]!;
    final kept = {
      for (final unit in _units[pageId] ?? const <ReviewUnit>[])
        unit.unit: unit,
    };
    final latest = <String, int>{};
    // A unit it doesn't show is landed, dropped or gone: its threads
    // resolve by that alone.
    for (final unit in units) {
      final source = kept[unit.name];
      if (source == null) continue;
      if (only != null && !only.contains(unit.name)) continue;
      final found = await teamUnits.findingsOf(unit);
      if (found.isEmpty) continue;
      final round = found.last.round;
      latest[unit.name] = round;
      if (unit.status == UnitStatus.passed) continue;
      // Its round's head, read once a finding needs it.
      var headRead = false;
      String? head;
      for (final step in found) {
        if (step.round != round) continue;
        for (final (at, finding) in _findingsOf(step.text ?? '').indexed) {
          if (_closed) return;
          if (written.contains('${step.id}/$at')) continue;
          if (!headRead) {
            headRead = true;
            head = round == source.round
                ? source.head
                : (await _roundRead(
                    row.folder,
                    unit,
                    round,
                    of: 'review ${row.pageId}',
                  ))?.head;
          }
          final address = head;
          if (address == null) break;
          final named = await _namedIn(row.folder, address, finding.names);
          if (named == null) continue;
          final (:path, :first, :last, :lines) = named;
          await _decisions._write(() async {
            final page = _pages._rows[pageId];
            if (_closed || page == null || page.droppedAt != null) return;
            await _pages._addToThread(page, {
              'kind': 'finding',
              'id': 'n${nextEntryNumber(await _pages._threadOf(page))}',
              'path':
                  '${unit.name}/$path:'
                  '${first == last ? '$first' : '$first-$last'}',
              'element': lines,
              'address': address,
              'text': finding.text,
              'by': step.by,
              'round': step.round,
              'step': step.id,
              'finding': at,
            });
          });
        }
      }
    }
    final byName = {for (final unit in units) unit.name: unit};
    for (final MapEntry(key: id, value: (:unit, :round)) in open.entries) {
      if (only != null && !only.contains(unit)) continue;
      final now = byName[unit];
      if (now != null &&
          now.status != UnitStatus.passed &&
          now.status != UnitStatus.landed &&
          now.status != UnitStatus.dropped &&
          (latest[unit] ?? 0) <= round) {
        continue;
      }
      await _decisions._write(() async {
        final page = _pages._rows[pageId];
        if (_closed || page == null || page.droppedAt != null) return;
        await _pages._resolveIn(page, id, upTo: entryNumberOf(id));
      });
    }
  }

  /// The first of [names], each a file's lines, whose file [head] has in
  /// [folder]'s repository, with those lines (S131): its path, its lines
  /// and their text; null for none.
  Future<({String path, int first, int last, String lines})?> _namedIn(
    String folder,
    String head,
    List<_LinesNamed> names,
  ) async {
    for (final (:path, :first, :last) in names) {
      final String? text;
      try {
        text = await _git.show(folder, head, path);
      } on ReviewGitException {
        continue;
      }
      if (text == null) continue;
      final all = _linesIn(text);
      if (last > all.length) continue;
      return (
        path: path,
        first: first,
        last: last,
        lines: all.sublist(first - 1, last).join('\n'),
      );
    }
    return null;
  }

  /// What a finding names of a file's lines (S131): `path:line` or
  /// `path:first-last`, its path from the repository's top, as
  /// `ruddr_server/lib/x.dart:12` or `Dockerfile:1`. Whether it's a file's
  /// is the head's to say ([_namedIn]).
  static final _namedLines = RegExp(
    r'(?<![\w./@+-])((?:[\w.@+-]+/)*[\w.@+-]+):([1-9][0-9]*)'
    r'(?:-([1-9][0-9]*))?',
  );

  /// The findings of [text], a round's, that name a file's lines (S131):
  /// a line each that names some ([_namedLines]), its names in order, its
  /// words the line's.
  static List<({List<_LinesNamed> names, String text})> _findingsOf(
    String text,
  ) {
    final findings = <({List<_LinesNamed> names, String text})>[];
    for (final line in text.split('\n')) {
      final names = <_LinesNamed>[
        for (final match in _namedLines.allMatches(line))
          if ((
                path: match.group(1)!,
                first: int.parse(match.group(2)!),
                last: int.parse(match.group(3) ?? match.group(2)!),
              )
              case final named when named.last >= named.first)
            named,
      ];
      if (names.isNotEmpty) findings.add((names: names, text: line.trim()));
    }
    return findings;
  }

  /// [unit] moved (S131): its coordinator's team's review is read again
  /// while it's followed, and, dropped, lets the worktrees go of its units
  /// that landed or went ([_sweepTrees]); and its row of its project's
  /// work.
  void _unitMoved(TeamUnit unit) {
    if (_closed) return;
    final pageId = _teamOf(unit.coordinatorChatId);
    if (pageId != null && _follows.containsKey(pageId)) {
      _moved(pageId, unit: unit.name);
    } else if (pageId != null && _pages._rows[pageId]?.droppedAt != null) {
      unawaited(
        _inReview(pageId, () => _sweepTrees(_rows[pageId]!)).catchError((
          Object error,
        ) {
          _decisions._log('review $pageId: its worktrees not let go: $error');
        }),
      );
    }
    _work.unitMoved(unit.coordinatorChatId);
  }

  /// Whether [row] moves to mirror [folder]: whether its branch, its base
  /// branch, its base or its head isn't [folder]'s, its head what isn't
  /// committed once there's some.
  static bool _mirrorMoves(Review row, ReviewFolder folder) =>
      row.branch != folder.branch ||
      row.baseBranch != folder.baseBranch ||
      row.base != folder.base ||
      row.head != (folder.uncommitted ?? folder.head);

  /// Whether [now], a folder as read again, moved from [was].
  static bool _differs(ReviewFolder was, ReviewFolder now) =>
      was.branch != now.branch ||
      was.baseBranch != now.baseBranch ||
      was.base != now.base ||
      was.head != now.head ||
      was.uncommitted != now.uncommitted;

  /// [path]'s own name, its last part.
  static String _nameOf(String path) =>
      path.substring(path.lastIndexOf('/') + 1);

  /// The folders of chat [chatId]'s work as they are now (S130; review.md,
  /// Round 3), those of review [pageId] when given keeping their ids and
  /// Seen: each its agent started in (its row's folder), wrote in with its
  /// own tools, or ran commands in, as its transcripts tell
  /// ([DecisionService.chatWork]), taken to the top of its working tree,
  /// [anchor]'s first. One joins only on a branch of its project's
  /// repository (the same common git folder), outside Ruddr's own
  /// `.ruddr/` and any folder the working tree around it ignores
  /// ([_ignoredIn]), and holding a change of its own ([_ownIn]), made since
  /// the chat began (S1001):
  /// scratchpads and temp folders, outside the repository, a detached
  /// worktree, one made in an ignored folder and one whose changes were
  /// dropped stay out, the one the chat started in too. What isn't
  /// committed is read only where some of it is its own. Its base is
  /// where its branch left its repository's default branch, its head on
  /// that branch itself; what isn't committed is one commit over its head
  /// in the server's store ([ReviewGit.notCommitted]). What it read of
  /// the work goes in [read], when given, [anchor]'s folder as read there
  /// too, its own or not.
  Future<List<ReviewFolder>> _foldersOf(
    int chatId, {
    required String anchor,
    int? pageId,
    _WorkRead? read,
  }) async {
    final chat =
        _decisions.agents?.chat(chatId) ??
        await _decisions.withSession(
          (session) => Chat.db.findById(session, chatId),
        );
    if (chat == null) return const [];
    final work = await _decisions.chatWork?.call(chatId) ?? ChatWork.none();
    read?.began = await _decisions.chatBegan?.call(chatId);
    final common = await _commonOf(chat, anchor);
    if (common == null) return const [];
    final tops = <String>{};
    for (final folder in {
      anchor,
      chat.cwd,
      for (final path in work.wrote.keys)
        path.substring(0, path.lastIndexOf('/')),
      ...work.worked.keys,
    }) {
      if (await _topOf(folder) case final top?) tops.add(top);
    }
    read?.tops.addAll(tops);
    // Those that left too, as one coming back keeps its row and its Seen
    // (S200).
    final kept = {
      ...?_away[pageId],
      for (final folder in _folders[pageId] ?? const <ReviewFolder>[])
        folder.folder: folder,
    };
    final folders = <ReviewFolder>[];
    for (final top in tops) {
      if (top.split('/').contains('.ruddr')) continue;
      // Where its git keeps its refs, its index and its objects, read once
      // for the folder (S205).
      final paths = await _git.pathsOf(top);
      if (paths == null || paths.common != common || await _ignoredIn(top)) {
        continue;
      }
      read?.followed.add(top);
      if (pageId != null) await _holdFor(pageId, top);
      // Before what it reads there: what moves meanwhile moved since.
      read?.looks[top] = await _lookAt(top);
      try {
        // Its branches and its HEAD's, in one read (S205).
        final refs = await _git.refsOf(top);
        final (branch, head) = (refs.branch, refs.head);
        if (branch == null || head == null) continue;
        final baseBranch = await refs.defaultBranch();
        final base = branch == baseBranch
            ? head
            : (await refs.baseOf(head, baseBranch))?.base;
        if (base == null) continue;
        var uncommitted = await _git.notCommitted(
          top,
          head,
          store: _store,
          paths: paths,
        );
        final leftOut = await _leftOutIn(
          chatId,
          chat.projectId,
          (
            folder: top,
            branch: branch,
            base: base,
            head: head,
            uncommitted: uncommitted,
          ),
          work,
        );
        if (pageId != null) {
          (_leftOut[pageId] ??= {})[top] = (base: base, files: leftOut);
        }
        // What isn't committed counts only where some of it is its own.
        if (uncommitted != null &&
            !await _ownIn(top, head, uncommitted, leftOut)) {
          uncommitted = null;
        }
        final folder = ReviewFolder(
          id: kept[top]?.id,
          pageId: pageId ?? 0,
          folder: top,
          branch: branch,
          baseBranch: baseBranch,
          base: base,
          head: head,
          uncommitted: uncommitted,
          seenHead: kept[top]?.seenHead,
          seenAt: kept[top]?.seenAt,
        );
        if (top == anchor) read?.anchor = folder;
        read?.folders[top] = folder;
        if (!await _ownIn(top, base, uncommitted ?? head, leftOut)) continue;
        folders.add(folder);
      } on ReviewGitException catch (error) {
        // Read again at the next look.
        read?.looks[top] = null;
        _decisions._log('chat $chatId\'s folder $top can\'t be read: $error');
      }
    }
    return folders;
  }

  /// The common git folder of the repository [chat]'s work is in: its
  /// team's folder's, where its project's `teams:` name its team, a
  /// member's its coordinator's, as a team's units land there, in another
  /// repository too (S571; [TeamUnits.folderOf]); else its project's
  /// folder's; else [anchor]'s; null for none in a repository, as
  /// [_repositoryAt] says each. One that's gone is passed over.
  Future<String?> _commonOf(Chat chat, String anchor) async {
    final projectId = chat.projectId;
    final project = projectId == null
        ? null
        : await _decisions.withSession(
            (session) => Project.db.findById(session, projectId),
          );
    // Its team's place, where `teams:` give it one, its coordinator's
    // folder too.
    final team = await _decisions.teamUnits?.teamFolderOf(
      chat.coordinatorChatId ?? chat.id!,
    );
    for (final folder in [?team, ?project?.folder, anchor]) {
      if (!await Directory(folder).exists()) continue;
      if (await _repositoryAt(folder) case final repository?) {
        return repository.gitDir;
      }
    }
    return null;
  }

  /// Whether [top], a working tree's top, is in a folder the working
  /// tree around it ignores (S130; [ReviewGit.inIgnored]): what's there is
  /// left out of that tree, and of a review.
  Future<bool> _ignoredIn(String top) async {
    try {
      return await _git.inIgnored(top);
    } on ReviewGitException {
      return false;
    }
  }

  /// The top of the working tree a chat in [folder] works in
  /// ([_repositoryAt]); null for one in no repository.
  Future<String?> _topOf(String folder) async =>
      (await _repositoryAt(folder))?.worktree;

  /// The repository a chat in [folder] works in, or in the nearest folder
  /// above it that's there, as a file's folder may have gone; null for one
  /// in none ([DecisionService._repositoryIn]). What git said is kept
  /// ([_said]); whose the folder is, asked each time, as a project may be
  /// made of it since. Its caller takes all it needs of the repository from
  /// this one answer, never from git beside it.
  Future<Repository?> _repositoryAt(String folder) async {
    final at = await _thereOf(folder);
    if (at == null) return null;
    return _decisions._repositoryIn(at, (at) async {
      final dotGit = await _dotGitOf(await Repositories.realPath(at));
      if (_said[at] case final held? when held.dotGit == dotGit) {
        return held.repository;
      }
      final repository = await _pages._repositories.saidOf(at);
      _said[at] = (dotGit: dotGit, repository: repository);
      return repository;
    });
  }

  /// What the nearest `.git` around [folder] says: where it leads, as a folder,
  /// or, as the file a linked worktree has, the repository it names. So one made
  /// nearer, one moved away, and another repository's worktree in its place each
  /// say something else. Null for none.
  static Future<String?> _dotGitOf(String folder) async {
    final top = await NamedFiles.topAround(folder);
    if (top == null) return null;
    final dotGit = '$top/.git';
    final leads = await Repositories.realPath(dotGit);
    return await FileSystemEntity.isFile(dotGit)
        ? '$leads\n${await File(dotGit).readAsString()}'
        : leads;
  }

  /// [folder], or the nearest folder above it that's there, as one an agent
  /// worked in may have gone; null for none but the root.
  static Future<String?> _thereOf(String folder) async {
    var at = folder;
    while (at.length > 1 && !await Directory(at).exists()) {
      at = at.substring(0, at.lastIndexOf('/'));
      if (at.isEmpty) return null;
    }
    return at;
  }

  /// Whether [folder] holds a change of its own from [base] to [at], its
  /// head or what isn't committed: one of a file not [leftOut].
  Future<bool> _ownIn(
    String folder,
    String base,
    String at,
    Set<String> leftOut,
  ) async {
    if (base == at) return false;
    for (final file in await _numstatOf(folder, base, at)) {
      if (!leftOut.contains(file.path) &&
          (file.from == null || !leftOut.contains(file.from))) {
        return true;
      }
    }
    return false;
  }

  /// The files [folder] changes from [base] to [at], two commits or trees, with
  /// their lines ([ReviewGit.numstat]).
  Future<List<_FileCount>> _numstatOf(String folder, String base, String at) =>
      _once(
        _numstats,
        [folder, base, at],
        () => _git.numstat(folder, base, at),
        (files) => files.length,
      );

  /// What [read] gives, kept in [kept] by all it's read [of], [sizeOf] it big,
  /// and never read twice while it's kept.
  static Future<T> _once<T>(
    KeptBySize<String, Future<T>> kept,
    List<String> of,
    Future<T> Function() read,
    int Function(T) sizeOf,
  ) {
    final key = of.join('\x00');
    if (kept.asked(key) case final held?) return held;
    final reading = read();
    kept.keep(key, reading, reading.then((told) => sizeOf(told) + 1));
    return reading;
  }

  /// The files at [ends] that aren't the work of chat [chatId], whose work is
  /// [mine], by their paths in the folder:
  /// - those another chat of project [projectId] wrote with its tools since
  ///   the base was committed, and this one didn't (S130);
  /// - those that stood there, committed or not, as the chat began, and
  ///   nothing changed since ([_stoodIn]; S1001).
  ///
  /// Every other change there counts as [chatId]'s own, a command's, a
  /// generator's and a `git mv`'s among them, and yours too.
  Future<Set<String>> _leftOutIn(
    int chatId,
    int? projectId,
    _FolderEnds ends,
    ChatWork mine,
  ) async {
    final chatWork = _decisions.chatWork;
    if (chatWork == null || projectId == null) return {};
    final folder = ends.folder;
    final base = ends.base;
    final since = _committedAt.containsKey(base)
        ? _committedAt[base]
        : _committedAt[base] = await _git.committedAt(folder, base);
    final left = <String>{};
    for (final other in await _decisions._chatsOf(projectId)) {
      if (other.id == chatId) continue;
      final theirs = await chatWork(other.id!);
      for (final MapEntry(key: path, value: at) in theirs.wrote.entries) {
        if (path.startsWith('$folder/') &&
            !mine.wrote.containsKey(path) &&
            (since == null || at.isAfter(since))) {
          left.add(path.substring(folder.length + 1));
        }
      }
    }
    return left..addAll(await _stoodIn(chatId, ends, mine));
  }

  /// The files at [ends] that stood there, as they stand, before chat
  /// [chatId], whose work is [mine], began (S1001; the owner, 2026-12-29:
  /// "Why two?", of 197 files weeks older than their chat): none of its tools
  /// wrote them, the branch holds them as it did then ([_changedSince]), and
  /// where they aren't committed, nothing touched them on the disk since. One
  /// changed before and since is its own, whole. So is one that nothing tells
  /// of. None where the chat's start isn't known ([DecisionService.chatBegan]).
  Future<Set<String>> _stoodIn(
    int chatId,
    _FolderEnds ends,
    ChatWork mine,
  ) async {
    final began = await _decisions.chatBegan?.call(chatId);
    if (began == null) return const {};
    final (:folder, branch: _, :base, :head, :uncommitted) = ends;
    final at = uncommitted ?? head;
    final loose = uncommitted == null
        ? const <_FileCount>[]
        : await _numstatOf(folder, head, uncommitted);
    final touched = loose.isEmpty
        ? const <String, DateTime?>{}
        : await _git.touchedAt(folder, {
            for (final file in loose) ...[file.path, ?file.from],
          });
    bool isSince(String path) => switch (touched[path]) {
      final at? => !at.isBefore(began),
      // The disk tells nothing of it.
      null => true,
    };
    final changed = {
      ...await _changedSince(ends, began),
      for (final (:path, :from, added: _, removed: _) in loose)
        if (isSince(path) || from != null && isSince(from)) ...[path, ?from],
    };
    final stood = <String>{};
    final own = <String>{};
    for (final (:path, :from, added: _, removed: _) in [
      if (base != at) ...await _numstatOf(folder, base, at),
      ...loose,
    ]) {
      final isOwn =
          changed.contains(path) ||
          changed.contains(from) ||
          mine.wrote.containsKey('$folder/$path');
      (isOwn ? own : stood).addAll([path, ?from]);
    }
    // One of its own that was renamed keeps the name it had.
    return stood.difference(own);
  }

  /// The files that [ends]'s branch holds otherwise than it did before [began]
  /// (S1001), by each name of one renamed: what it held then is carried onto
  /// its base now, as a clean rebase or a merge of its default branch does
  /// ([ReviewGit.carriedOnto]), and compared with its head. So what counts is
  /// what stands there now, however it came: a commit, one amended, dropped or
  /// brought in since. One that git can't carry with no conflict counts.
  Future<Set<String>> _changedSince(_FolderEnds ends, DateTime began) async {
    final (:folder, :branch, :base, :head, uncommitted: _) = ends;
    if (base == head) return const {};
    // Git keeps whole seconds.
    final second = DateTime.fromMillisecondsSinceEpoch(
      began.millisecondsSinceEpoch ~/ 1000 * 1000,
      isUtc: true,
    );
    final stood = await _once(
      _stood,
      // A branch that left its head and came back to it stood elsewhere since.
      [folder, branch, base, head, await _git.reflogOf(folder, branch)],
      () => _git.stoodAs(folder, branch, base: base, head: head),
      (stood) => stood.length,
    );
    final was =
        stood.where((it) => it.at.isBefore(second)).firstOrNull?.head ?? base;
    if (was == head) return const {};
    final (:tree, :conflicts) = await _once(
      _carriedOn,
      [folder, base, was],
      () => _git.carriedOnto(folder, base, was, store: _store),
      (carried) => carried.conflicts.length,
    );
    return {
      ...conflicts,
      for (final file in await _numstatOf(folder, tree, head)) ...[
        file.path,
        ?file.from,
      ],
    };
  }

  /// Chat [chatId]'s agent ended a turn (S130), as the chats' list tells it
  /// ([AgentService.turnsEnded]; S896), a command it left running or not: the
  /// folders of the reviews it holds are looked at ([_look]), and what it's on,
  /// in front of a device, is read again (S1027).
  void _turned(int chatId) {
    _ons.turned(chatId);
    for (final pageId in _rows.keys.toList()) {
      if (_pages._rows[pageId]?.holder == chatId) _look(pageId);
    }
  }

  /// Looks at the folders review [pageId], followed, reads, a chat's work's
  /// or a local branch's where it's checked out, and reads it again where
  /// they moved since its last read took them, whatever wrote there
  /// (S736; [_workMovedSince]): as its agent's turn ends, and as you open
  /// it, which never waits for it. One whose folders stand as they stood
  /// reads nothing more. A PR's and a team's hold commits alone, which
  /// their follows tell ([_follow]).
  void _look(int pageId) {
    final follow = _follows[pageId];
    final row = _rows[pageId];
    // A read that waits to run reads them as they are then.
    if (_closed ||
        follow == null ||
        follow.queued ||
        follow.looks ||
        (row?.source != ReviewSource.branch &&
            row?.source != ReviewSource.local)) {
      return;
    }
    follow.looks = true;
    unawaited(
      _inReview(pageId, () async {
        follow.looks = false;
        if (_closed || _follows[pageId] != follow) return;
        final seen = _seenWork[pageId];
        final moved = row!.source == ReviewSource.local
            ? await _localMovedSince(seen, row)
            : await _workMovedSince(
                _pages._rows[pageId]!.chatId,
                seen,
                await _decisions.chatWork?.call(
                      _pages._rows[pageId]!.chatId,
                    ) ??
                    ChatWork.none(),
              );
        if (moved) _moved(pageId);
      }).catchError((Object error) {
        _decisions._log.couldNot('look at review $pageId\'s folders', error);
      }),
    );
  }

  /// Whether what chat [chatId] works on moved since [seen], what a read of its
  /// folders took: when it began (S1001), a folder of [work] it didn't know, or
  /// one that doesn't stand as it stood ([_lookAt]), or couldn't be read. True
  /// for no read yet.
  Future<bool> _workMovedSince(
    int chatId,
    _WorkRead? seen,
    ChatWork work,
  ) async {
    if (seen == null) return true;
    if (await _decisions.chatBegan?.call(chatId) != seen.began) return true;
    for (final folder in {
      for (final path in work.wrote.keys)
        path.substring(0, path.lastIndexOf('/')),
      ...work.worked.keys,
    }) {
      final top = await _topOf(folder);
      if (top != null && !seen.tops.contains(top)) return true;
    }
    return _standsApart(seen);
  }

  /// Whether local branch's review [row] moved since [seen], what its last
  /// read took ([_readLocal]): its branch checked out elsewhere, now or
  /// then nowhere, or its worktree not as it stood. True for no read yet.
  Future<bool> _localMovedSince(_WorkRead? seen, Review row) async {
    if (seen == null) return true;
    final at = await _checkedOutAt(row.repository!, row.branch);
    return at != seen.looks.keys.firstOrNull || await _standsApart(seen);
  }

  /// Whether a folder [seen] took doesn't stand as it stood then
  /// ([_lookAt]), or couldn't be read.
  Future<bool> _standsApart(_WorkRead seen) async {
    for (final MapEntry(key: top, value: stood) in seen.looks.entries) {
      if (stood == null || await _lookAt(top) != stood) return true;
    }
    return false;
  }

  /// How [top], a working tree's top, stands now ([ReviewGit.lookAt]);
  /// null for one git can't tell, which is read again then.
  Future<String?> _lookAt(String top) async {
    try {
      return await _git.lookAt(top);
    } on ReviewGitException catch (error) {
      _decisions._log('$top can\'t be looked at: $error');
      return null;
    }
  }

  /// Takes [head] as review [pageId]'s head, a PR's on [baseBranch] when
  /// given: its base read again, a PR's worktree moved to it, the review
  /// read again in place, the marks of changes it no longer has gone, and
  /// every device told; a new head's line in the chat, as
  /// `Commit <sha> <subject>`, and none when its base alone moved.
  Future<void> _headIs(int pageId, String head, {String? baseBranch}) async {
    final row = _rows[pageId]!;
    final sourcesBefore = _sourcesOf(pageId);
    final String? metAt;
    if (row.source == ReviewSource.pr) {
      metAt = await _git.mergeBase(
        row.folder,
        _baseRef(_addressOf(row.url!)!),
        head,
      );
    } else {
      final refs = await _git.refsOf(row.folder);
      metAt = (await refs.baseOf(head, row.baseBranch))?.base;
    }
    final base = metAt ?? row.base;
    _rows[pageId] = await _updated(
      row.copyWith(
        head: head,
        base: base,
        baseBranch: baseBranch ?? row.baseBranch,
      ),
      (t) => [t.head, t.base, t.baseBranch],
    );
    await _tookHead(pageId, row, sourcesBefore);
  }

  /// Review [pageId] took its row as it is now, from [was], what it read
  /// as [sourcesBefore] ([_headIs]; a local branch's, [_readLocal]): read
  /// again in place, the marks of changes it no longer has gone, and every
  /// device told; a new head's line in the chat, as
  /// `Commit <sha> <subject>`, and none when its base, or what isn't
  /// committed, alone moved.
  Future<void> _tookHead(
    int pageId,
    Review was,
    List<_Source> sourcesBefore,
  ) async {
    final moved = _rows[pageId]!;
    final head = moved.head;
    if (head != was.head ||
        moved.uncommitted != was.uncommitted ||
        moved.folder != was.folder ||
        moved.worktree != was.worktree) {
      // Its documents take the worktree's text once it's at that head.
      _askHead(pageId);
      _keepHead(pageId);
    }
    await _keepPushes(pageId, sourcesBefore);
    // Its new head's line, its subject as [read] lists its commit, else as
    // git names it.
    Future<List<_Add>> addsOf(_ReadReview? read) async {
      if (head == was.head) return const [];
      final subject =
          read?.view.commits
              .where((commit) => commit.sha == head)
              .firstOrNull
              ?.subject ??
          await _git.subjectOf(moved.folder, head);
      return [(page) => _pages._addCommit(page, head, subject)];
    }

    final (:read, :cardMoved) = await _readNow(pageId, addsOf: addsOf);
    // A base that moved leaves its bases (S177).
    _keepBases(pageId);
    await _keepOnly(pageId, read);
    await _tellPush(pageId, cardMoved: cardMoved, adds: await addsOf(read));
    _tell(
      pageId,
      ReviewEvent(
        kind: ReviewEventKind.head,
        view: read.view,
        state: await _stateOf(pageId),
      ),
    );
  }

  /// Reads local branch's review [pageId] again (S283; [_localOf]): where
  /// its branch is checked out now, its head, its base and what isn't
  /// committed there; when any moved, it takes them ([_localAt]), as a
  /// new head is taken ([_tookHead]), its line in the chat for a new
  /// commit. A branch or a base gone since is logged, and the review
  /// stays as it was read last. Then its refs are followed
  /// ([_followFolders]).
  Future<void> _readLocal(int pageId) async {
    final row = _rows[pageId]!;
    final page = _pages._rows[pageId]!;
    try {
      await _holdFor(pageId, row.folder);
      final now = await _localOf(
        row.repository!,
        row.branch,
        baseRef: row.baseRef,
        read: _seenWork[pageId] = _WorkRead(),
      );
      if (now.head != row.head ||
          now.base != row.base ||
          now.baseBranch != row.baseBranch ||
          now.uncommitted != row.uncommitted ||
          (now.at ?? row.folder) != row.folder ||
          (now.at == null) != (row.worktree != null)) {
        final sourcesBefore = _sourcesOf(pageId);
        final moved = await _localAt(row, now, topic: page.topic);
        _rows[pageId] = await _updated(
          moved,
          (t) => [
            t.folder,
            t.worktree,
            t.head,
            t.base,
            t.baseBranch,
            t.uncommitted,
          ],
        );
        await _tookHead(pageId, row, sourcesBefore);
        _workMoved(pageId);
      }
    } on AgentException catch (error) {
      _decisions._log('review $pageId not read again: ${error.message}');
    } on ReviewGitException catch (error) {
      _decisions._log('review $pageId not read again: $error');
    }
    await _followFolders(pageId);
  }

  /// [path], a path carrying [source]'s key, as its path in [source].
  static String _localIn(_Source source, String path) =>
      source.key.isEmpty || !path.startsWith('${source.key}/')
      ? path
      : path.substring(source.key.length + 1);

  /// [local], a path in [source], carrying its key, as [_localIn] takes it off.
  static String _pathIn(_Source source, String local) =>
      source.key.isEmpty ? local : '${source.key}/$local';

  /// The code of the file at [path] in review [pageId], a path carrying
  /// its folder ([ReviewFile.path]), at the ends its folder was read at
  /// (S161): every line's tokens, by their numbers at each end, from one
  /// read of each end, so a fold's lines and the whole file's colour as a
  /// change's do (S410; review.md, Round 5), each change's enclosing
  /// symbol, the symbols it declares at each end, as a tree, and the parts
  /// its server lacks (S198), read by its language's server only as a
  /// device shows it, and kept by each end's blob
  /// ([LanguageServers.codeOf]), so a file shown again in a folder
  /// that didn't move since is read from memory. A base is read once a
  /// definition or a hover there wrote its folder ([_baseFolder]); until
  /// then its lines take the grammar's colours alone, and a removal's
  /// symbol is the head's where its lines went. Its changes' lines are its
  /// read's, as [changes] reads them for it alone, never blamed for this
  /// (S224): a change too long to show whole ([ReviewFile.folded]; S202),
  /// which the app asks once its fold opened, has its diff read now. Null
  /// for a binary or generated file, or one of no
  /// language at either end, one moved into or out of plain text having
  /// the other end's colours alone (S410); and for none yet, the app
  /// asking again as it shows the file next: its server can't read it, its
  /// head wasn't read, as while Pause all holds, or its folder's base or
  /// head moved as it was read. A server that can't start, or one this
  /// machine lacks ([Languages.unservedAt]), gives the file no tokens and
  /// no symbols, every part lacking, at the base's state as it was asked.
  ///
  /// With [commit], one the review's history holds, by its key or its sha
  /// as [commitDiff] takes it, the file as that commit changed it, its
  /// changes [commitDiff]'s with their lines, at its first parent and at
  /// itself (S410): both ends read in its folder's head's, as the head's
  /// own reads put a text in its document, so a blob the head holds too is
  /// the same read kept; S161's rule A is the review's base's alone, and
  /// the parent's tokens come with no hover asked.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a file it doesn't hold, a commit it doesn't have, or one that didn't
  /// change [path].
  Future<ReviewCode?> code(int pageId, String path, {String? commit}) async {
    await _codeReviewOf(pageId);
    final read = await _inReview(pageId, () => _readOf(pageId));
    final ReviewFile file;
    final _Source? source;
    ({String parent, String commit})? ends;
    if (commit == null) {
      file =
          read.view.files.where((file) => file.path == path).firstOrNull ??
          (throw DecisionService._invalid('the review holds no file $path'));
      source = read.sources
          .where((source) => source.key == file.folder)
          .firstOrNull;
    } else {
      // A commit's file as History opens it, its lines read (S410).
      final diff = await commitDiff(pageId, commit, path: path);
      file =
          diff.files.where((file) => file.path == path).firstOrNull ??
          (throw DecisionService._invalid(
            'commit $commit changed no file $path',
          ));
      source = read.sources
          .where((source) => source.key == diff.folder)
          .firstOrNull;
      ends = (parent: diff.parent ?? _emptyTree, commit: diff.sha);
    }
    if (source == null || file.binary || file.generated) return null;
    // A language with no server to read it lacks every part of its code
    // (S198), so the app asks none of this file, its evidence the base's
    // state as it was asked, as [_codeOf]'s, so the app keeps it.
    final exported = ends != null || _baseExported(pageId, source);
    ReviewCode lackingAll() => ReviewCode(
      base: ends?.parent ?? source!.base,
      head: ends?.commit ?? source!.at,
      path: file.path,
      oldTokens: const [],
      newTokens: const [],
      symbols: const {},
      lacks: reviewPartsOf(CodePart.values.toSet()),
      baseResolved: exported,
    );
    // A file with a language at either end has code: a move into plain
    // text keeps its parent's colours, as one out of it its own (S410).
    final languages = _decisions.languages;
    final named = [file.path, ?file.from];
    if (named.every((path) => languages.of(path) == null)) {
      return named.any(languages.unservedAt) ? lackingAll() : null;
    }
    try {
      // Its changes' lines from its read, as its changes show (S224); a
      // commit's from its diff.
      return await _codeOf(
        pageId,
        source,
        ends != null
            ? file
            : file.copyWith(changes: await _linesRead(read, source, file)),
        commit: ends,
      );
    } on LspUnstarted catch (error) {
      _decisions._log('review $pageId: $path\'s code can\'t be read: $error');
      return lackingAll();
    } on LspException catch (error) {
      _decisions._log('review $pageId: $path\'s code can\'t be read: $error');
      return null;
    } on ReviewGitException catch (error) {
      _decisions._log('review $pageId: $path can\'t be read: $error');
      return null;
    }
  }

  /// The blame of the file at [path] in review [pageId], a path carrying
  /// its folder ([ReviewFile.path]), at its folder's head (S199; review.md,
  /// Round 4, Blame on the cursor's line): each line's commit, who wrote
  /// it, when, and its subject, one Ruddr's team landed naming its units,
  /// and one not committed yet as such ([reviewBlameOf]). Read as a device
  /// asks, in the folder its path's key names, else the one the chat
  /// started in ([_sourceFor]), at that folder's ends now: null when they
  /// moved as it read, the app asking again at its new head. No lines for
  /// a file git can't blame there, as one its head removed.
  ///
  /// With [commit], one the review's history holds, by its key or its sha
  /// as [code] takes it, the file as History opens it (S440; review.md,
  /// Commits): blamed at that commit, each line's commit as of it, in its
  /// folder, a line of what isn't committed as such; [ReviewBlame.head]
  /// is that commit, and it's never null, as no head moves it. Kept by
  /// its folder, its commit and its path ([_commitBlames]), so a file
  /// shown again is read from memory.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a commit it doesn't have.
  Future<ReviewBlame?> blame(int pageId, String path, {String? commit}) async {
    await _codeReviewOf(pageId);
    if (commit != null) return _blameAt(pageId, path, commit);
    final found = _sourceFor(pageId, path);
    if (found == null) {
      return ReviewBlame(path: path, commits: const [], lines: const []);
    }
    final (:source, :local) = found;
    final ends = _endReads.begin(
      (pageId, source.key),
      at: (base: source.base, head: source.at),
    );
    try {
      final blamed = await _git.blameOf(source.folder, local, at: source.at);
      if (!ends.lands) return null;
      final blame = await reviewBlameOf(
        blamed,
        path: path,
        local: local,
        head: source.at,
        uncommitted: {?source.uncommitted},
        units: _decisions.teamUnits,
        git: _git,
        folder: source.folder,
        yours: source.yours,
      );
      return ends.lands ? blame : null;
    } finally {
      ends.end();
    }
  }

  /// The blame of the file at [path] of review [pageId] at [commit], as
  /// [blame] reads it with one: kept in [_commitBlames], each read once,
  /// but for one git couldn't give, as while a file its configuration
  /// names is missing, or for a file the commit doesn't hold, read again
  /// as it's asked next.
  Future<ReviewBlame> _blameAt(int pageId, String path, String commit) async {
    // The read as it stands, as [texts] takes it; read first when there's
    // none yet.
    final read =
        _read[pageId] ??
        await _inReview<_ReadReview>(pageId, () => _readOf(pageId));
    final (:found, :source) = _commitFound(read, commit);
    final key = '${source.folder}\n${found.sha}\n$path';
    if (_commitBlames.asked(key) case final kept?) return kept;
    final local = _localIn(source, path);
    final gave = _git.blameOf(source.folder, local, at: found.sha);
    final blamed = gave.then(
      (gave) => reviewBlameOf(
        gave,
        path: path,
        local: local,
        head: found.sha,
        uncommitted: {if (found.uncommitted) found.sha},
        units: _decisions.teamUnits,
        git: _git,
        folder: source.folder,
        yours: source.yours,
      ),
    );
    _commitBlames.keep(
      key,
      blamed,
      // None kept for no blame from git.
      gave.then(
        (gave) async =>
            gave == null ? null : jsonEncode((await blamed).toJson()).length,
      ),
    );
    return blamed;
  }

  /// The texts of [blobs] in review [pageId] (S172; review-speed/p1, 5),
  /// as its files name them at their ends ([ReviewFile.oldBlob],
  /// [ReviewFile.newBlob]): those its last read holds, in the order asked,
  /// each once; any other, as an older head's, is left out unread, the
  /// next view naming the new ones. Each is read from git once, then from
  /// memory, together with the others missing ([BlobTexts]). It waits for
  /// the review's read alone: never for its language servers, a code read,
  /// a base's export, its head's keep, nor Pause all. None when git can't
  /// read them, logged. With [commit], as [code] takes it, those its
  /// first parent's and its own trees hold instead, as History's files
  /// name them ([ReviewCommitDiff.files]; S410).
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a commit it doesn't have.
  Future<List<ReviewText>> texts(
    int pageId,
    List<String> blobs, {
    String? commit,
  }) async {
    await _codeReviewOf(pageId);
    // The read as it stands, never waiting behind the review's other work,
    // as its counts; read first when there's none yet.
    final read =
        _read[pageId] ??
        await _inReview<_ReadReview>(pageId, () => _readOf(pageId));
    final Map<String, String> texts;
    try {
      final held = <String, String>{};
      if (commit != null) {
        // A commit's ends' trees', each listed once ([BlobTexts]).
        final (:found, :source, :parent) = await _commitEnds(read, commit);
        for (final at in [?parent, found.sha]) {
          for (final blob in (await _texts.blobsAt(source.folder, at)).values) {
            held[blob] ??= source.folder;
          }
        }
      } else {
        for (final file in read.view.files) {
          final source = read.sources
              .where((source) => source.key == file.folder)
              .firstOrNull;
          if (source == null) continue;
          for (final blob in [?file.oldBlob, ?file.newBlob]) {
            held[blob] ??= source.folder;
          }
        }
      }
      texts = await _texts.textsOf({
        for (final blob in blobs) blob: ?held[blob],
      });
    } on ReviewGitException catch (error) {
      _decisions._log('review $pageId: its texts can\'t be read: $error');
      return const [];
    }
    // In the order asked, as [BlobTexts.textsOf] gives them.
    _refuseClosed(pageId);
    return [
      for (final MapEntry(key: blob, value: text) in texts.entries)
        ReviewText(blob: blob, text: text),
    ];
  }

  /// Where a link to [address], written in the Markdown file at [from] of review
  /// [pageId], leads (S946; review.md, *A Markdown file reads as its page*), as its
  /// repository was at [at], the commit of the end shown: the file's path there, as
  /// [from] is one, carrying its folder's key ([ReviewFile.path]), and the heading
  /// it names, with the text it's named in. Null for none ([LinkedFiles.linkOf]).
  /// An address that's a `#…` alone is [from] itself, whatever its kind: so a file
  /// that a check's log names is read as it was when the check ran (S970).
  ///
  /// The caller says which commit, as the review may have read a newer one while
  /// the page is still drawn at this one.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for an [at]
  /// that isn't a commit's id; `unavailable` where git can't read it.
  Future<ReviewLinked?> linked(
    int pageId,
    String from,
    String at,
    String address,
  ) => _linkedAt(pageId, from, at, (files, source, local) async {
    final found = await files.linkOf(address, from: local);
    if (found == null) return null;
    final (:path, :heading) = found;
    final blob = files.blobs[path];
    return ReviewLinked(
      path: _pathIn(source, path),
      heading: heading,
      text: heading == null || blob == null
          ? null
          : await _texts.shownOf(source.folder, blob),
    );
  });

  /// The picture at [address], written in the Markdown file at [from] of review
  /// [pageId], as its repository was at [at], as [linked] takes them (S946): its
  /// type by its name, and its bytes, but for one of more than Files reads of a
  /// file, or whose blob the caller [has]. Null for none
  /// ([LinkedFiles.pictureOf]).
  ///
  /// Throws [AgentException] as [linked] does.
  Future<ReviewPicture?> picture(
    int pageId,
    String from,
    String at,
    String address, {
    String? has,
  }) => _linkedAt(pageId, from, at, (files, source, local) async {
    final path = await files.pictureOf(address, from: local);
    final blob = files.blobs[path];
    if (path == null || blob == null) return null;
    final read = await _texts.bytesOf(source.folder, blob);
    if (read == null) return null;
    final (:size, :bytes) = read;
    return ReviewPicture(
      path: _pathIn(source, path),
      blob: blob,
      type: contentTypeOf(path).mimeType,
      size: size,
      bytes: bytes == null || blob == has ? null : ByteData.sublistView(bytes),
    );
  });

  /// What [take] makes of the files of commit [at] in the folder of review
  /// [pageId] that [from] is in, and of [from]'s path there; null where it's in
  /// none.
  ///
  /// Throws [AgentException] as [linked] does.
  Future<T?> _linkedAt<T>(
    int pageId,
    String from,
    String at,
    Future<T?> Function(LinkedFiles files, _Source source, String local) take,
  ) async {
    await _codeReviewOf(pageId);
    if (!_commitId.hasMatch(at)) {
      throw DecisionService._invalid('$at is no commit\'s id');
    }
    // Its folders as they stand, as [texts] takes its read.
    final read =
        _read[pageId] ??
        await _inReview<_ReadReview>(pageId, () => _readOf(pageId));
    final placed = _sourceIn(read.sources, from);
    if (placed == null) return null;
    final (:source, :local) = placed;
    try {
      final made = await take(
        await _linkedFilesOf(source.folder, at),
        source,
        local,
      );
      _refuseClosed(pageId);
      return made;
    } on ReviewGitException catch (error) {
      throw refusal(
        AgentErrorKind.unavailable,
        'the review can\'t be read: $error',
        says: 'This review\'s code couldn\'t be read. Try again.',
      );
    }
  }

  /// The files of [commit] in [folder], as the links of its Markdown find them:
  /// kept with the pages' addresses they read, those of the commits most recently
  /// asked.
  Future<LinkedFiles> _linkedFilesOf(String folder, String commit) {
    final key = '$folder\n$commit';
    if (_linkedFiles.asked(key) case final kept?) return kept;
    final reading = _texts
        .filesAt(folder, commit)
        .then(
          (files) => LinkedFiles(files, GitCommitReads(_git, folder, commit)),
        );
    _linkedFiles.keep(key, reading, reading.then((_) => 1));
    return reading;
  }

  /// [file]'s code at both ends of [source], review [pageId]'s folder it's
  /// in, as [code] reads it: a read of [_codeReads], none once [source]
  /// moved to another base or head, or its base was exported, as it read.
  /// With [commit], a commit's file, at its parent and at itself, both read
  /// in its head's folder, every line's tokens at each (S410): S161's rule
  /// A is the review's base's alone.
  Future<ReviewCode?> _codeOf(
    int pageId,
    _Source source,
    ReviewFile file, {
    ({String parent, String commit})? commit,
  }) async {
    final local = _localIn(source, file.path);
    final basePath = _localIn(source, file.from ?? file.path);
    bool adds(ReviewChange change) =>
        change.lines.any((line) => line.kind == ReviewLineKind.added);
    const none = (
      tokens: <CodeToken>[],
      symbols: <CodeSymbol>[],
      lacks: <CodePart>{},
    );
    // The base's state as the read begins, which the response carries as
    // its evidence (S161, rule A): the base is read only once exported.
    final read = _codeReads.begin(
      (pageId, source.key),
      at: (
        base: source.base,
        head: source.at,
        exported: _baseExported(pageId, source),
      ),
    );
    try {
      // A commit's parent is read as it stands, waiting for nothing.
      final resolved = commit != null || read.at!.exported;
      bool current() => read.lands;
      final ends = commit == null
          ? (base: source.base, head: source.at)
          : (base: commit.parent, head: commit.commit);
      // An end whose path has no language has nothing to colour, read as
      // such, as an added file's base (S410): a move into or out of plain
      // text keeps the other end's colours.
      bool unnamed(String path) => _decisions.languages.of(path) == null;
      // Its package first, waited for once for both ends (S875).
      final ready = await Future.wait([
        for (final path in {local, basePath})
          if (!unnamed(path)) _headReady(pageId, source, path),
      ]);
      if (ready.contains(false) || !read.lands) return null;
      final headless =
          file.status == ReviewFileStatus.removed || unnamed(local);
      final atNew = headless
          ? none
          : await _endCode(
              pageId,
              source,
              local,
              commit: ends.head,
              atBase: false,
              symbols: true,
              current: current,
            );
      final atOld = file.status == ReviewFileStatus.added
          ? none
          : !resolved
          ? null
          : unnamed(basePath)
          ? none
          : await _endCode(
              pageId,
              source,
              basePath,
              commit: ends.base,
              // A commit's parent in its head's folder, as its own end.
              atBase: commit == null,
              symbols: true,
              current: current,
            );
      if (!read.lands) return null;
      // An end not read, as while Pause all holds, is no code yet: the app
      // asks again (S161). An unresolved base is read at no end.
      if (atNew == null || (resolved && atOld == null)) return null;
      final head = atNew;
      final oldComments = _commentLines(atOld?.tokens ?? const []);
      final newComments = _commentLines(head.tokens);
      final symbols = <String, String>{};
      for (final change in file.changes) {
        final onHead = adds(change);
        final symbol = onHead || atOld != null
            ? _symbolOf(
                change,
                onHead: onHead,
                symbols: onHead ? head.symbols : atOld!.symbols,
                comments: onHead ? newComments : oldComments,
              )
            // A base not read: the head's symbol where its lines went.
            : _innermost(head.symbols, change.newStart, change.newStart)?.name;
        if (symbol != null) symbols[change.id] = symbol;
      }
      return ReviewCode(
        base: ends.base,
        head: ends.head,
        path: file.path,
        // Every line's, from the one read of each end, as Files' are
        // (S410): a fold's and the whole file's colour as a change's.
        oldTokens: reviewTokensOf(atOld?.tokens ?? const []),
        newTokens: reviewTokensOf(head.tokens),
        symbols: symbols,
        newSymbols: file.status == ReviewFileStatus.removed
            ? null
            : reviewSymbolsOf(head.symbols),
        oldSymbols: atOld == null || file.status == ReviewFileStatus.added
            ? null
            : reviewSymbolsOf(atOld.symbols),
        lacks: reviewPartsOf(
          headless ? atOld?.lacks ?? const {} : head.lacks,
        ),
        baseResolved: resolved,
      );
    } finally {
      read.end();
    }
  }

  /// The code of the file at [path] in [source], review [pageId]'s folder,
  /// at [commit], its text and its version, its blob, there as git holds
  /// it ([_textAt]), read in its base's folder with [atBase], else in its
  /// head's, as a commit's ends are too (S410); its symbols too with
  /// [symbols]: as the pool keeps it ([LanguageServers.codeOf]), else read
  /// now in its server for [source]'s folder, a code read of its one
  /// queue, the document at its path in that end's folder holding its text
  /// as it's read, and the working tree's after ([_leftAt]). Null for an
  /// end with no such file, a base not written yet ([_baseExported]), or a
  /// read that's [current] no more as its text would go in, its keyed
  /// read's ([KeyedRead.lands]): one the pool shares with another asker's
  /// read of the same code is current while either is
  /// ([LanguageServers.codeOf]).
  ///
  /// Throws [LspException] when its server can't read it, and
  /// [ReviewGitException] when git can't.
  Future<CodeRead?> _endCode(
    int pageId,
    _Source source,
    String path, {
    required String commit,
    required bool atBase,
    required bool symbols,
    required bool Function() current,
  }) async {
    await _keeping[pageId];
    final side = atBase ? ReviewSide.base : ReviewSide.head;
    final String folder;
    if (atBase) {
      if (!_baseExported(pageId, source)) return null;
      try {
        folder = await _baseFolder(pageId, source, source.base, [path]);
      } on Exception catch (error) {
        _decisions._log('review $pageId: its base can\'t be read: $error');
        return null;
      }
    } else {
      folder = source.root;
    }
    try {
      // Kept by its blob, its text read only for a read.
      final blob = await _texts.blobAt(source.folder, commit, path);
      if (blob == null) return null;
      return await _servers.codeOf(
        folder,
        path,
        blob,
        symbols: symbols,
        current: current,
        read: (current) async {
          final read = await _texts.textOf(source.folder, blob);
          if (read == null) return null;
          final uri = Uri.file('$folder/$path').toString();
          return _asking<CodeRead?>(
            pageId,
            source.root,
            path,
            also: [if (atBase) folder],
            (server) => server.reading(
              uri,
              read,
              () => readCode(
                server,
                uri,
                symbols: symbols,
                failed: (error) => _decisions._log(
                  'review $pageId: no symbols in $path at its $side: '
                  '${error.message}',
                ),
              ),
              leaving: () =>
                  _leftAt(pageId, source.key, side, path, commit, read),
              current: current,
              code: true,
            ),
          );
        },
      );
    } finally {
      if (atBase) _leftBase(pageId, source.key, folder);
    }
  }

  /// Whether review [pageId]'s folder [source]'s base is written, as a
  /// definition or a hover there writes it ([_baseFolder]): the one check
  /// of it (S161, rule A), one look at its folder, made where a read asks
  /// whether it's current ([_codeReads]) as its server takes its text.
  bool _baseExported(int pageId, _Source source) => Directory(
    '${_baseSlotOf(pageId, source.key)}/${source.base}',
  ).existsSync();

  /// The base folders under [bases], review [pageId]'s, leave the language
  /// servers ([_baseGone]), as they go.
  Future<void> _leaveBases(String bases) async {
    await for (final entry in Directory(bases).list()) {
      if (entry is! Directory) continue;
      if (entry.path.substring(bases.length + 1).startsWith(_slotMark)) {
        await for (final inner in entry.list()) {
          if (inner is Directory) await _servers.leave(inner.path);
        }
      } else {
        await _servers.leave(entry.path);
      }
    }
  }

  /// Base [folder] goes: its documents close and it leaves the language
  /// servers' workspaces it joined ([LanguageServers.leave]), then it's
  /// removed.
  Future<void> _baseGone(String folder) async {
    await _servers.leave(folder);
    final gone = Directory(folder);
    if (await gone.exists()) await gone.delete(recursive: true);
  }

  /// The changes of the file at [path] in review [pageId], a path carrying
  /// its folder ([ReviewFile.path]), with their lines and the commits that
  /// wrote them (S224; review.md, Code first): read for that file alone as
  /// it shows, or as its fold opens ([ReviewFile.folded]; S160, S202), at
  /// the ends the review was read at ([_readOfFile]); the view's changes
  /// carry none of them. It waits behind none of the review's other work,
  /// as [texts] doesn't. With [bare] (S517), their lines alone, never
  /// waiting for the blame that gives their commits ([changeCommits]): a
  /// folded file's one change, and one with no lines, with the commits
  /// `git log` gave with the list, which no blame reads. Null when its
  /// folder moved as it read, asked again at its new head.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a file it doesn't hold; `unavailable` for one git can't read.
  Future<ReviewChanges?> changes(
    int pageId,
    String path, {
    bool bare = false,
  }) => _readOfChanges(
    pageId,
    path,
    (read, source, file) async {
      // It shows: its package is prepared before the others (S875).
      if (source.worktree case final worktree?) {
        _heads.first(worktree, _localIn(source, path));
      }
      return ReviewChanges(
        base: source.base,
        head: source.at,
        path: path,
        changes: bare
            ? await _linesRead(read, source, file)
            : await _changesRead(read, source, file),
      );
    },
  );

  /// The commits that wrote the lines of the changes of the file at
  /// [path] in review [pageId] (S517; review.md, Code first), as a device
  /// asks them once its lines came bare ([changes]): each of its lines',
  /// from the blame its commit's lens reads too ([_changesRead]), read once
  /// for its ends. Null when its folder moved as it read, asked again at
  /// its new head.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a file it doesn't hold, or one git refuses to blame, whose lines'
  /// commits no one can tell; `unavailable` for one git can't read.
  Future<ReviewChangeCommits?> changeCommits(int pageId, String path) =>
      _readOfChanges(pageId, path, (read, source, file) async {
        final changes = await _changesRead(read, source, file);
        if (_readOfFile(source, file).refused) {
          throw DecisionService._invalid('git can\'t blame $path');
        }
        return ReviewChangeCommits(
          base: source.base,
          head: source.at,
          path: path,
          changes: [
            for (final change in changes)
              ReviewChangeWriters(
                id: change.id,
                lines: [for (final line in change.lines) line.commit],
              ),
          ],
        );
      });

  /// What [reading] reads of the file at [path] in review [pageId] ([changes],
  /// [changeCommits]): the review's read, its file's folder and its file,
  /// read at the ends the review was read at; null when its folder moved
  /// as it read.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a file it doesn't hold; `unavailable` for one git can't read.
  Future<T?> _readOfChanges<T>(
    int pageId,
    String path,
    Future<T> Function(_ReadReview read, _Source source, ReviewFile file)
    reading,
  ) async {
    await _codeReviewOf(pageId);
    final read =
        _read[pageId] ??
        await _inReview<_ReadReview>(pageId, () => _readOf(pageId));
    final file = read.view.files.where((file) => file.path == path).firstOrNull;
    final source = read.sources
        .where((source) => source.key == file?.folder)
        .firstOrNull;
    if (file == null || source == null) {
      throw DecisionService._invalid('the review holds no file $path');
    }
    final ends = _endReads.begin(
      (pageId, source.key),
      at: (base: source.base, head: source.at),
    );
    try {
      final made = await reading(read, source, file);
      if (!ends.lands) return null;
      return made;
    } on ReviewGitException catch (error) {
      throw refusal(
        AgentErrorKind.unavailable,
        '$path can\'t be read: $error',
        says: '$path couldn\'t be read. Try again.',
      );
    } finally {
      ends.end();
    }
  }

  /// The lenses of [commits] of review [pageId], each by its key or its
  /// sha, or its first 7 characters or more (S224; review.md, Code first):
  /// the ids of the changes each wrote lines in ([_lensOf]), from the reads
  /// of its files alone, those several commits changed blamed and no other
  /// (S625), in the review's order, at the ends its folder was read at.
  /// Then every device is told the review's state, its rows
  /// counted. Those it doesn't hold, and those whose folder moved as they
  /// were read, are left out.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `unavailable`
  /// for a file git can't read.
  Future<List<ReviewCommitChanges>> commitChanges(
    int pageId,
    List<String> commits,
  ) async {
    await _codeReviewOf(pageId);
    final read =
        _read[pageId] ??
        await _inReview<_ReadReview>(pageId, () => _readOf(pageId));
    final asked = <String, ReviewCommit>{};
    for (final commit in commits) {
      if (_commitAmong(read.view.commits, commit) case final found?) {
        asked[found.key ?? found.sha] = found;
      }
    }
    final answered = <ReviewCommitChanges>[];
    // Those whose lenses this read reads, which every device is told.
    final unread = [
      for (final commit in asked.values)
        if (!read.lenses.containsKey(commit.key ?? commit.sha)) commit,
    ];
    try {
      // Every asked commit's files that need a blame read together, as many
      // at once as blames run, the reads their lenses share.
      await _readFiles(read, {
        for (final commit in unread) ...commit.files,
      });
      for (final MapEntry(key: key, value: commit) in asked.entries) {
        final source = read.sources
            .where((source) => source.key == commit.folder)
            .firstOrNull;
        if (source == null) continue;
        final ends = _endReads.begin(
          (pageId, source.key),
          at: (base: source.base, head: source.at),
        );
        try {
          final lens = await _lensOf(read, commit);
          if (!ends.lands) continue;
          answered.add(
            ReviewCommitChanges(
              commit: key,
              base: source.base,
              head: source.at,
              changes: lens,
            ),
          );
        } finally {
          ends.end();
        }
      }
    } on ReviewGitException catch (error) {
      throw refusal(
        AgentErrorKind.unavailable,
        'the review can\'t be read: $error',
        says: 'This review\'s code couldn\'t be read. Try again.',
      );
    }
    if (unread.isNotEmpty) _lensesRead(pageId, read);
    _refuseClosed(pageId);
    return answered;
  }

  /// Review [pageId]'s lenses read on [read], as [commitChanges] reads
  /// them: in its turn, with [read] its read still, its record of what's
  /// reviewed whole is written ([_keepReviewed]), and every device told its
  /// state, those commits' rows counted.
  void _lensesRead(int pageId, _ReadReview read) => unawaited(
    _inReview(pageId, () async {
      if (!identical(_read[pageId], read)) return;
      await _keepReviewed(pageId, read);
      _tell(
        pageId,
        ReviewEvent(kind: ReviewEventKind.state, state: await _stateOf(pageId)),
      );
    }).catchError((Object error) {
      _decisions._log('review $pageId: its state not told: $error');
    }),
  );

  /// The lens of [commit] of [read] (S224): the ids of the changes it
  /// wrote lines in, of the files it changed ([ReviewCommit.files]), in the
  /// review's order. A file it alone changed is its whole, and one another
  /// alone changed none of its, neither read for it ([_writerOf]; S625); a
  /// folded file's one change is its when it changed the file, as `git log`
  /// said with the list ([_ReadReview.touching]), its diff never read for
  /// it; any other file is read alone ([_changesRead]). Kept in
  /// [read], so its state counts its row ([_ReadReview.lenses]). A commit
  /// that changed none of the review's files has none, known with the
  /// list.
  ///
  /// Throws [ReviewGitException] when git can't read a file.
  Future<List<String>> _lensOf(_ReadReview read, ReviewCommit commit) {
    final key = commit.key ?? commit.sha;
    if (read.lenses[key] case final lens?) return Future.value(lens);
    return read.lensing[key] ??= () async {
      try {
        final changes = <String>[];
        final shown = commit.files.toSet();
        for (final file in read.view.files) {
          if (!shown.contains(file.path)) continue;
          if (file.folded) {
            if (read.touching[file.path]?.contains(commit.sha) ?? false) {
              changes.add(file.changes.single.id);
            }
            continue;
          }
          final source = read.sources
              .where((source) => source.key == file.folder)
              .firstOrNull;
          if (source == null) continue;
          final writer = _writerOf(read, file, await _forkedIn(read, source));
          if (writer != null) {
            if (writer == commit.sha) {
              changes.addAll([for (final change in file.changes) change.id]);
            }
            continue;
          }
          for (final change in await _changesRead(read, source, file)) {
            if (change.commits.contains(commit.sha)) changes.add(change.id);
          }
        }
        return read.lenses[key] = changes;
      } finally {
        unawaited(read.lensing.remove(key));
      }
    }();
  }

  /// Reads the files at [paths] of [read] ([_changesRead]) as lenses read
  /// them ([_lensOf]), those neither folded nor one commit's alone
  /// ([_writerOf]), as many at once as blames run ([_blamesAtOnce]), so the
  /// lenses that read them after find them read.
  ///
  /// Throws [ReviewGitException] when git can't read one.
  Future<void> _readFiles(_ReadReview read, Set<String> paths) async {
    final files = <(ReviewFile, _Source)>[];
    for (final file in read.view.files) {
      if (!paths.contains(file.path) || file.folded) continue;
      final source = read.sources
          .where((source) => source.key == file.folder)
          .firstOrNull;
      if (source == null) continue;
      if (_writerOf(read, file, await _forkedIn(read, source)) != null) {
        continue;
      }
      files.add((file, source));
    }
    for (var start = 0; start < files.length; start += _blamesAtOnce) {
      await Future.wait([
        for (final (file, source) in files.skip(start).take(_blamesAtOnce))
          _changesRead(read, source, file),
      ]);
    }
  }

  /// The commit that wrote every line [file]'s changes add or remove in
  /// [read], told with no blame (S625): the only one of its folder's
  /// commits that changed it, as `git log` lists them
  /// ([_ReadReview.touching]). Null for a file several changed, whose lines
  /// blame alone tells apart, and for one of [forked], its folder's
  /// ([_forkedIn]): a merge that keeps one side's file as it was changes
  /// none by `git log`, yet undoes there what the other side, the review's
  /// base, had made of it, and those lines aren't the only commit's.
  static String? _writerOf(
    _ReadReview read,
    ReviewFile file,
    Set<String> forked,
  ) => switch (read.touching[file.path]) {
    [final only]
        when !forked.contains(file.path) && !forked.contains(file.from) =>
      only,
    _ => null,
  };

  /// The files of [source], a folder of [read], that stood otherwise than
  /// at the review's base where a side its commits merge set out from
  /// (S625): each commit that one of them follows, its base and its own
  /// commits aside. By their paths in the review. None, and git never
  /// asked, for commits that follow the base one after another. Read once
  /// ([_ReadReview.forked]).
  ///
  /// Throws [ReviewGitException] when git can't read them.
  Future<Set<String>> _forkedIn(_ReadReview read, _Source source) =>
      read.forked[source.key] ??= () async {
        final own = read.blaming[source.key]!.shas;
        try {
          return {
            for (final path in await _git.differing(
              source.folder,
              source.base,
              [
                for (final parent in read.childOf[source.key]!.keys)
                  if (parent != source.base && !own.contains(parent)) parent,
              ],
            ))
              source.pathOf(path),
          };
        } on Object {
          // Read again as it's asked next.
          unawaited(read.forked.remove(source.key));
          rethrow;
        }
      }();

  /// [file]'s read in [source], a review's folder it's in (S224): kept in
  /// [_fileReads] by its folder, the ends it was read at and its path, its
  /// diff read for it alone as it's first asked ([_foldedDiffOf]), as the
  /// review's list keeps none (S606), folded as its list tells it, and its
  /// blame once asked ([_changesRead]).
  _FileRead _readOfFile(_Source source, ReviewFile file) => _diffReadOf(
    null,
    source,
    path: file.path,
    from: file.from,
    folded: file.folded,
  );

  /// The key [_fileReads] keeps the read of the file at [path], a path
  /// carrying [source]'s key, by: its folder, [source]'s ends and its path.
  static String _fileReadKey(_Source source, String path) =>
      [source.folder, source.base, source.at, path].join('\x00');

  /// The read of the file at [path], a path carrying [source]'s key, once
  /// [from], between [source]'s ends: kept in [_fileReads] by its folder,
  /// those ends and its path, its diff [held] when given, as a list's read
  /// gave it, else read now for it alone ([_foldedDiffOf]); [folded] as
  /// its list tells it, else whether none was [held]. A review's file's
  /// ([_readOfFile]), and a commit's as History opens it (S410;
  /// [commitDiff]): its list's read keeps each of its files' diffs, so its
  /// file and its code read none again.
  _FileRead _diffReadOf(
    DiffFile? held,
    _Source source, {
    required String path,
    String? from,
    bool? folded,
  }) {
    final key = _fileReadKey(source, path);
    if (_fileReads.asked(key) case final kept?) return kept;
    final diff = held != null
        ? Future.value(held)
        : _foldedDiffOf(source, path: path, from: from);
    final made = _FileRead(diff, folded: folded ?? held == null);
    _fileReads.keep(
      key,
      made,
      diff.then(
        (diff) => diff == null
            ? 0
            : [
                for (final hunk in diff.hunks)
                  for (final line in hunk.lines) line.text.length + 1,
              ].fold<int>(0, (all, each) => all + each),
      ),
    );
    return made;
  }

  /// [file]'s changes in [source], review [read]'s folder it's in, with
  /// their lines, never blamed: what its code and its places read of it
  /// ([code], [_changedAt]), and its bare lines ([changes]). None of their
  /// commits, but a folded file's one change's, and one's with no lines,
  /// as `git log` said with the list ([_ReadReview.touching]).
  ///
  /// Throws [ReviewGitException] when git can't read it.
  Future<List<ReviewChange>> _linesRead(
    _ReadReview read,
    _Source source,
    ReviewFile file,
  ) async => _changesWith(
    file,
    await _readOfFile(source, file).diff,
    blame: null,
    order: const [],
    touching: read.touching[file.path] ?? const [],
  );

  /// [file]'s changes in [source], review [read]'s folder it's in, with
  /// their lines and the commits that wrote them (S224), as [changes]
  /// gives them: the one commit's that alone changed it ([_writerOf];
  /// S625), else its added lines' by blame over its folder's range, its
  /// removed lines' the commit after the last each was in, by blame in
  /// reverse ([_blameOf]), each change's those of its lines; a change with
  /// no lines', as a binary file's or a bare rename's, and a folded file's
  /// one change's, the commits that changed it ([_ReadReview.touching]).
  /// Generated code is never blamed. Read once, then from [_fileReads].
  ///
  /// Throws [ReviewGitException] when git can't read it.
  Future<List<ReviewChange>> _changesRead(
    _ReadReview read,
    _Source source,
    ReviewFile file,
  ) {
    final kept = _readOfFile(source, file);
    return kept.changes ??= () async {
      try {
        final diff = await kept.diff;
        final (:shas, :order) = read.blaming[source.key]!;
        final _Blamed? blame;
        if (diff == null || file.generated || diff.hunks.isEmpty) {
          blame = null;
        } else if (_writerOf(read, file, await _forkedIn(read, source))
            case final writer?) {
          blame = _writtenBy(writer, diff);
        } else {
          blame = await _blameOf(
            source.folder,
            source.range,
            diff,
            shas,
            read.childOf[source.key] ?? const {},
          );
        }
        kept.refused = blame?.refused ?? false;
        return _changesWith(
          file,
          diff,
          blame: blame,
          order: order,
          touching: read.touching[file.path] ?? const [],
        );
      } on Object {
        // Read again as it's asked next.
        kept.changes = null;
        rethrow;
      }
    }();
  }

  /// [file]'s changes, the view's, with the lines of [diff], its diff, each
  /// with the commit [blame] gives it, and the commits of [order], its
  /// folder's, oldest first, that wrote them; a folded file's one change
  /// with every hunk's lines, in order, and one with no lines, with the
  /// commits of [touching] that changed it. None of their commits with no
  /// [blame], but [touching]'s; a diff git no longer gives, none of their
  /// lines.
  static List<ReviewChange> _changesWith(
    ReviewFile file,
    DiffFile? diff, {
    required _Blamed? blame,
    required List<String> order,
    required List<String> touching,
  }) {
    final hunks = diff?.hunks ?? const <DiffHunk>[];
    if (file.folded || hunks.isEmpty) {
      return [
        file.changes.single.copyWith(
          lines: [
            for (final hunk in hunks)
              for (final line in hunk.lines) _reviewLineOf(line, blame),
          ],
          commits: touching,
        ),
      ];
    }
    // Each hunk as the list made its change, its id and its same change
    // kept.
    return [
      for (final (at, hunk) in hunks.indexed)
        _changeOfHunk(
          hunk,
          id: file.changes[at].id,
          blame: blame,
          order: order,
        ).copyWith(same: file.changes[at].same),
    ];
  }

  /// [hunk] as a change of a review's file, by [id] (S115, S224): its
  /// lines, each with the commit [blame] gives it ([_reviewLineOf]), the
  /// commits of [order], oldest first, that wrote them, none with no
  /// [blame], and the lines it removes and adds. What the list makes of a
  /// hunk ([_reviewFileOf]), and a file's read ([_changesWith]).
  static ReviewChange _changeOfHunk(
    DiffHunk hunk, {
    required String id,
    required _Blamed? blame,
    required List<String> order,
  }) {
    final lines = [for (final line in hunk.lines) _reviewLineOf(line, blame)];
    final by = {for (final line in lines) ?line.commit};
    return ReviewChange(
      id: id,
      oldStart: hunk.oldStart,
      oldCount: hunk.oldCount,
      newStart: hunk.newStart,
      newCount: hunk.newCount,
      lines: lines,
      commits: [
        for (final commit in order)
          if (by.contains(commit)) commit,
      ],
      removed: lines
          .where((line) => line.kind == ReviewLineKind.removed)
          .length,
      added: lines.where((line) => line.kind == ReviewLineKind.added).length,
    );
  }

  /// The diff of the file at [path], a path carrying [source]'s key, once
  /// [from], at [source]'s ends (S160, S202): read now, for it alone, its
  /// hunks with the three lines around each, as the list's read keeps none
  /// of its files' lines (S606), a folded file's never read. What its read
  /// takes ([_diffReadOf]). Null for one git no longer gives.
  ///
  /// Throws [ReviewGitException] when git can't read it.
  Future<DiffFile?> _foldedDiffOf(
    _Source source, {
    required String path,
    String? from,
  }) async {
    String localOf(String path) =>
        source.key.isEmpty ? path : path.substring(source.key.length + 1);
    final local = localOf(path);
    final diff = await _git.diff(
      source.folder,
      source.base,
      source.at,
      paths: [
        for (final each in [local, if (from != null) localOf(from)])
          ':(top,literal)$each',
      ],
    );
    return diff.where((each) => each.path == local).firstOrNull;
  }

  /// The lines of [file], folded in [source], as its read gives them
  /// ([_diffReadOf]), each with the commit that wrote it, of [blamed]'s
  /// shas over [source]'s range, a removed line's the one after the last
  /// it was in, by its childOf: what Only its changes shows of a folded
  /// file asked by its path ([commitDiff]).
  ///
  /// Throws [ReviewGitException] when git can't read it.
  Future<List<ReviewLine>> _foldedLinesOf(
    _Source source,
    ReviewFile file, {
    required ({Set<String> shas, Map<String, String> childOf}) blamed,
  }) async {
    final read = await _diffReadOf(
      null,
      source,
      path: file.path,
      from: file.from,
    ).diff;
    if (read == null) return const [];
    final blame = read.hunks.isEmpty
        ? null
        : await _blameOf(
            source.folder,
            source.range,
            read,
            blamed.shas,
            blamed.childOf,
          );
    return [
      for (final hunk in read.hunks)
        for (final line in hunk.lines) _reviewLineOf(line, blame),
    ];
  }

  /// The lines [from] to [to], from 1, of the file at [path] in review
  /// [pageId]'s folder it's in, a path carrying its folder
  /// ([ReviewFile.path]), from its top, at its [side] (S117): its text
  /// there as git holds it, a range past its end cut there; a renamed
  /// file's base by its path there, as [ReviewFile.from]. Their tokens are
  /// [ReviewCode]'s, from its language's server, started for it when none
  /// runs; none for a file of no language, one its server can't read, or
  /// one read at a base or head the folder left as it waited. It names the
  /// base and head it was read at, its folder's. A definition outside the
  /// repository, as the SDK's, has none: its [ReviewPlace.text] is its one
  /// line.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a path outside its folders, absolute or through `..` past its
  /// folder's key, a file that end doesn't hold, or lines that aren't a
  /// range.
  Future<ReviewLines> lines(
    int pageId,
    String path,
    ReviewSide side,
    int from,
    int to,
  ) async {
    await _codeReviewOf(pageId);
    if (side == ReviewSide.unknown) {
      throw DecisionService._invalid('a review\'s end is its base or its head');
    }
    if (from < 1 || to < from) {
      throw DecisionService._invalid(
        'lines $from to $to aren\'t a file\'s: its first is 1, and a range '
        'ends no sooner than it starts',
      );
    }
    final found = _sourceFor(pageId, path);
    final parts = found?.local.split('/') ?? const <String>[];
    if (found == null ||
        found.local.startsWith('/') ||
        parts.any((part) => part.isEmpty || part == '.' || part == '..')) {
      throw DecisionService._invalid(
        '"$path" isn\'t a path in the review\'s repository: a file is named '
        'from its top, as lib/main.dart, never absolute or through ..',
      );
    }
    final (:source, :local) = found;
    final atBase = side == ReviewSide.base;
    final commit = atBase ? source.base : source.at;
    final held = await _textAt(source, commit, local);
    // Begun open, it's dropped once the review closed (S291).
    _refuseClosed(pageId);
    if (held == null) {
      throw DecisionService._invalid(
        '$path isn\'t a file at the review\'s ${side.name}, ${_short(commit)}',
      );
    }
    final shown = await held.lines(from, to);
    var tokens = const <ReviewToken>[];
    // A generated file's are never asked of its server (S160), and before its
    // package is there, they show with none (S875).
    if (shown.isNotEmpty &&
        await _whose.letsRun(pageId) &&
        switch (source.worktree) {
          final worktree? => _heads.isReady(worktree, local),
          null => true,
        } &&
        _decisions.languages.of(path) != null &&
        !await _generatedAt(pageId, source, path, local, held)) {
      // Kept by its blob (S161, S172); a base not written yet has none. Its
      // text goes in its server only while its folder is at the ends it
      // was taken at; its answer names them.
      final at = _endReads.begin(
        (pageId, source.key),
        at: (base: source.base, head: source.at),
      );
      try {
        final read = await _endCode(
          pageId,
          source,
          local,
          commit: commit,
          atBase: atBase,
          symbols: false,
          current: () => at.lands,
        );
        if (read != null) {
          tokens = reviewTokensOf(
            tokensOnLines(read.tokens, from, from + shown.length - 1),
          );
        }
      } on LspException catch (error) {
        _decisions._log('review $pageId: no tokens in $path: ${error.message}');
      } finally {
        at.end();
      }
    }
    _refuseClosed(pageId);
    return ReviewLines(
      base: source.base,
      head: source.at,
      path: path,
      side: side,
      first: from,
      lines: shown,
      tokens: tokens,
    );
  }

  /// What [then] makes of what [ask] asks, for [definition], [hover],
  /// [usages] and [implementations], of the file at [path], a path
  /// carrying its folder, at [side], its text there ([_textAt]), from
  /// memory once read, in its server at its path in that end's folder
  /// ([_readingAt]), a renamed file's base by its old path; with the folder
  /// and the folders it was read in. All of it is one read of that folder
  /// at its base and head ([_endReads]), from its text to what [then]
  /// reads of its answer, as a definition's lines: one whose folder moved
  /// meanwhile lands none, and a read-ahead's [cancel] is cancelled as it
  /// moves, so its server is told to cancel it at once. Null for a file of
  /// no language, one that end doesn't have, a read-ahead [cancel]
  /// cancelled, or a folder that moved. With [commit], at that commit's
  /// ends instead ([_commitEndOf]; S440), its text in the document at its
  /// path in its folder's head's, as [code] reads a commit's ends.
  ///
  /// Throws [LspException] when its server can't answer, and
  /// [AgentException]: `invalid` for a [commit] the review doesn't have, or
  /// one git can't read; `unprepared` while its code waits for your word
  /// ([_WhoseCode]; S961).
  Future<R?> _askingAt<T, R>(
    int pageId,
    String path,
    ReviewSide side,
    Future<T> Function(LanguageServer server, String uri) ask, {
    String? commit,
    LspCancel? cancel,
    required Future<R> Function(_Source source, _Folders folders, T answer)
    then,
  }) async {
    await _codeReviewOf(pageId);
    final atBase = side == ReviewSide.base;
    final _Source source;
    final String named;
    final String? at;
    // Whether the file is generated code, as its commit's diff lists it;
    // null for the review's, as its view and its folder's rules tell it.
    bool? generated;
    if (commit == null) {
      named = atBase
          ? _read[pageId]?.view.files
                    .where((file) => file.path == path)
                    .firstOrNull
                    ?.from ??
                path
          : path;
      if (_decisions.languages.of(named) == null) return null;
      final found = _sourceFor(pageId, named);
      if (found == null) return null;
      source = found.source;
      at = atBase ? source.base : source.at;
    } else {
      (:source, :named, :at, :generated) = await _commitEndOf(
        pageId,
        commit,
        path,
        atBase: atBase,
      );
      if (_decisions.languages.of(named) == null) return null;
    }
    final local = _localIn(source, named);
    final read = _endReads.begin(
      (pageId, source.key),
      at: (base: source.base, head: source.at),
    );
    if (cancel != null) {
      unawaited(read.whenDropped.then((_) => cancel.cancel()));
    }
    try {
      final BlobText? held;
      try {
        held = at == null ? null : await _textAt(source, at, local);
      } on ReviewGitException {
        return null;
      }
      if (held == null) return null;
      // A generated file's server is never asked about it (S160): a
      // commit's file as that commit's diff lists it.
      if (generated ?? await _generatedAt(pageId, source, named, local, held)) {
        return null;
      }
      if (!await _whose.letsRun(pageId)) throw _whose.refused(pageId);
      final asked = await _readingAt(
        pageId,
        source,
        local,
        // A commit's ends are both read in its head's folder.
        commit == null ? side : ReviewSide.head,
        await held.text(),
        ask,
        read: read,
        cancel: cancel,
      );
      if (asked == null) return null;
      final made = await then(source, asked.folders, asked.answer);
      return read.lands ? made : null;
    } finally {
      read.end();
    }
  }

  /// Whether the file at [path] of review [pageId], a path carrying its
  /// folder, [local] in [source], holding [text], is generated code
  /// (S160): as the review's file of that path at either end says, else by
  /// its folder's rules and its header, the rules every repository takes
  /// before the review's first read. Null for a file with no [text] to read.
  Future<bool> _generatedAt(
    int pageId,
    _Source source,
    String path,
    String local,
    BlobText? text,
  ) async {
    final read = _read[pageId];
    for (final file in read?.view.files ?? const <ReviewFile>[]) {
      if (file.path == path || file.from == path) return file.generated;
    }
    return (read?.generated[source.key] ?? GeneratedCode.always).holds(
          local,
        ) ||
        (text != null && GeneratedCode.headed(await text.top()));
  }

  /// What [ask] asks of [text], the file at [path] in [source] at its
  /// [side], in the pool's server of its language for that folder, started
  /// for it when none runs (S161): the document at its path in that end's
  /// folder holds [text] while it asks ([LanguageServer.reading]), so a
  /// read at another head meanwhile keeps its own, and the working tree's
  /// after ([_leftAt]); with the folders. A head's ask needs no base: one
  /// at the base writes its folder first ([_baseFolder]), which its
  /// server serves from then on. Null for a file of no language, while
  /// Pause all holds, a base git can't write, or a [source] no longer its
  /// folder's, its base or head moved since, its [read] of [_endReads]
  /// dropped: what's read at it is never put in its servers, whose
  /// documents the current one's resolve through, and its answer lands
  /// none. That's asked in the document's turn, as its text would go in,
  /// whatever the read awaited before ([LanguageServer.reading]'s
  /// `current`), and as it's answered; asked first too, the base folder's
  /// guard, so a read at a base that moved before it began writes none
  /// ([_baseFolder]). A read-ahead [cancel] cancelled answers null, asked
  /// of no server once that came first ([LanguageServer.reading]).
  ///
  /// Throws [LspException] when its server can't read it or answer.
  Future<({_Folders folders, T answer})?> _readingAt<T>(
    int pageId,
    _Source source,
    String path,
    ReviewSide side,
    String text,
    Future<T> Function(LanguageServer server, String uri) ask, {
    required KeyedRead<(int, String), _Ends?> read,
    LspCancel? cancel,
  }) async {
    if (!await _headReady(pageId, source, path)) return null;
    await _keeping[pageId];
    if (!read.lands) return null;
    if (cancel?.cancelled ?? false) return null;
    final atBase = side == ReviewSide.base;
    String? written;
    if (atBase) {
      try {
        written = await _baseFolder(pageId, source, source.base, [path]);
      } on Exception catch (error) {
        _decisions._log('review $pageId: its base can\'t be read: $error');
        return null;
      }
    }
    final _Folders folders = (
      head: source.root,
      base: written ?? '${_baseSlotOf(pageId, source.key)}/${source.base}',
    );
    try {
      final uri = Uri.file(
        '${atBase ? folders.base : folders.head}/$path',
      ).toString();
      final commit = atBase ? source.base : source.at;
      var asked = false;
      final answer = await _asking<T?>(
        pageId,
        source.root,
        path,
        also: [?written],
        (server) => server.reading(
          uri,
          text,
          () {
            asked = true;
            return ask(server, uri);
          },
          leaving: () => _leftAt(pageId, source.key, side, path, commit, text),
          current: () => read.lands,
          cancel: cancel,
        ),
      );
      if (!read.lands || !asked || (cancel?.cancelled ?? false)) return null;
      return (folders: folders, answer: answer as T);
    } finally {
      if (written != null) _leftBase(pageId, source.key, written);
    }
  }

  /// What the document of [path] at [side] of review [pageId]'s folder
  /// [key], read at [commit] holding [text], holds once its read ends: at
  /// the base, [text] while [commit] is the base still, else none, closed,
  /// its folder going; at the head, the file as the working tree holds it
  /// now (S161), as Files' documents do, or none for a file it lacks, so a
  /// head behind the tree never leaves its own text for the documents
  /// that read it.
  Future<String?> _leftAt(
    int pageId,
    String key,
    ReviewSide side,
    String path,
    String commit,
    String text,
  ) async {
    final now = _sourceNow(pageId, key);
    if (now == null) return null;
    if (side == ReviewSide.base) return now.base == commit ? text : null;
    return _treeTextNow(pageId, key, path);
  }

  /// The text of the file at [path] in [source], from its
  /// folder's top, at [commit], its base or its head (S172): every text of
  /// a review's end comes from here, its asks', its places', its folds'
  /// and its code reads', so each commit's blobs are listed once and each
  /// blob is read once, then kept ([BlobTexts]). Null for a commit that
  /// holds no such file.
  ///
  /// Throws [ReviewGitException] when git can't read it.
  Future<BlobText?> _textAt(
    _Source source,
    String commit,
    String path,
  ) => _texts.textAt(source.folder, commit, path);

  /// The text of [path] in review [pageId]'s folder [key]'s working tree
  /// now (S161), as Files reads it; null for a file it lacks, or one that
  /// isn't text.
  Future<String?> _treeTextNow(int pageId, String key, String path) async {
    final now = _sourceNow(pageId, key);
    if (now == null) return null;
    try {
      return await File('${now.root}/$path').readAsString();
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// Review [pageId]'s heads may have moved: in each of its folders whose
  /// head moved since the review was last read, each document its servers
  /// hold there is given the working tree's text now, or closed for a file
  /// it lacks ([LanguageServer.keep]), once the reads of it before ended,
  /// so the documents of the new head resolve through it, never through an
  /// older head's; and its code kept is read again at its next need
  /// (S161). A folder whose head stayed keeps its code, and so does one
  /// the review didn't hold then, whose code it never read. Its readers
  /// wait for it.
  void _keepHead(int pageId) {
    String headOf(_Source source) => '${source.root} ${source.at}';
    final read = {
      for (final source in _read[pageId]?.sources ?? const <_Source>[])
        source.key: headOf(source),
    };
    Future<void> keep() async {
      if (_rows[pageId] == null) return;
      for (final source in _sourcesOf(pageId)) {
        final root = source.root;
        final was = read[source.key];
        if (was == null || was == headOf(source)) continue;
        await _heads.made(root);
        _servers.moved(root);
        for (final server in _servers.serving(root)) {
          for (final uri in server.opened) {
            final file = Uri.parse(uri).toFilePath();
            if (!file.startsWith('$root/')) continue;
            final path = file.substring(root.length + 1);
            try {
              await server.keep(
                uri,
                () => _treeTextNow(pageId, source.key, path),
              );
            } on Exception catch (error) {
              _decisions._log(
                'review $pageId: $path not kept at its head: $error',
              );
            }
          }
        }
      }
    }

    _keeping[pageId] = (_keeping[pageId] ?? Future<void>.value()).then(
      (_) => keep(),
    );
  }

  /// Keeps the force pushes review [pageId]'s folders took since [before],
  /// its folders as it last took them (S200; review.md, Round 4, Commits):
  /// each shown then, and there now, as the review reads it or, for one
  /// that left it, its changes all gone, as [left] has it, on the same
  /// branch in the same folder, whose head moved to a commit that doesn't
  /// hold the one before, as a rebase, an amend or a reset pushed, with
  /// the commits the review listed there that the new head doesn't, its
  /// replaced ones, when it listed any ([_listedIn]): a chat's work's
  /// without those that wrote only another chat's files; when, by the
  /// review's clock; and where its two heads last met. A folder git can't
  /// read keeps none, logged.
  Future<void> _keepPushes(
    int pageId,
    List<_Source> before, {
    List<_Source> left = const [],
  }) async {
    final was = {
      for (final source in before)
        if (source.shown) source.key: source,
    };
    final now = <String, _Source>{};
    for (final source in [...left, ..._sourcesOf(pageId)]) {
      now.putIfAbsent(source.key, () => source);
    }
    // The review as it was last read, at [before].
    final last = _read[pageId];
    final pushes = <ReviewPush>[];
    for (final old in was.values) {
      final source = now[old.key];
      if (source == null ||
          old.head == source.head ||
          old.folder != source.folder ||
          old.branch != source.branch) {
        continue;
      }
      try {
        if ((await _git.notIn(source.folder, source.head, [
          old.head,
        ])).isEmpty) {
          continue;
        }
        final held = [
          for (final commit in await _listedIn(pageId, last, old))
            if (!commit.uncommitted) commit,
        ];
        final gone = (await _git.notIn(source.folder, source.head, [
          for (final commit in held) commit.sha,
        ])).toSet();
        if (gone.isEmpty) continue;
        pushes.add(
          ReviewPush(
            pageId: pageId,
            folder: old.key,
            at: _decisions._now().toUtc(),
            was: old.head,
            head: source.head,
            onto: await _git.mergeBase(source.folder, old.head, source.head),
            replaced: [
              for (final commit in held)
                if (gone.contains(commit.sha))
                  commit.copyWith(files: const [], changes: const []),
            ],
          ),
        );
      } on ReviewGitException catch (error) {
        _decisions._log(
          'review $pageId: ${old.folder}\'s push not kept: ${error.message}',
        );
      } on AgentException catch (error) {
        _decisions._log(
          'review $pageId: ${old.folder}\'s push not kept: ${error.message}',
        );
      }
    }
    if (pushes.isEmpty) return;
    final folders = {for (final push in pushes) push.folder};
    await _pushesIn(pageId, folders);
    final inserted = await _decisions.withSession(
      (session) => ReviewPush.db.insert(session, pushes),
    );
    // None once its page was forgotten meanwhile.
    _pushes[pageId]?.updateAll(
      (folder, read) => !folders.contains(folder)
          ? read
          : read.then(
              (kept) => [
                ...kept,
                for (final push in inserted)
                  if (push.folder == folder) push,
              ],
            ),
    );
  }

  /// The commits review [pageId] listed in [source], one of its folders
  /// as it was read (S200): those of [last], its last read, when that one
  /// read it there, else as the review lists them ([_computeIn]), as after
  /// a restart.
  Future<List<ReviewCommit>> _listedIn(
    int pageId,
    _ReadReview? last,
    _Source source,
  ) async {
    if (last != null &&
        last.sources.any(
          (each) =>
              each.key == source.key &&
              each.base == source.base &&
              each.head == source.head,
        )) {
      return [
        for (final commit in last.view.commits)
          if (commit.folder == source.key) commit,
      ];
    }
    final read = await _computeIn(pageId, _rows[pageId]!, source);
    return (await _withLanded([
      (source: source, commits: read.commits, emails: read.emails),
    ], Pool(1))).single;
  }

  /// Review [pageId]'s force pushes in [folders], by their keys, oldest
  /// first (S200): each folder's are read from their rows once, as it's first
  /// asked. The other folders' stay unread (S859): a team's review keeps
  /// those of every unit it ever had, and shows the open ones'.
  Future<List<ReviewPush>> _pushesIn(int pageId, Set<String> folders) async {
    final held = _pushes[pageId] ??= {};
    final unread = {
      for (final folder in folders)
        if (!held.containsKey(folder)) folder,
    };
    if (unread.isNotEmpty) {
      final read = _decisions
          .withSession(
            (session) => ReviewPush.db.find(
              session,
              where: (t) => t.pageId.equals(pageId) & t.folder.inSet(unread),
              orderBy: (t) => t.id,
            ),
          )
          .then((pushes) {
            final byFolder = <String, List<ReviewPush>>{};
            for (final push in pushes) {
              (byFolder[push.folder] ??= []).add(push);
            }
            return byFolder;
          });
      for (final folder in unread) {
        held[folder] = read.then((pushes) => pushes[folder] ?? const []);
      }
    }
    final each = await Future.wait([
      for (final folder in folders) held[folder]!,
    ]);
    return [for (final pushes in each) ...pushes]
      ..sort((a, b) => a.id!.compareTo(b.id!));
  }

  /// What commit [commit] of review [pageId] alone changed (S200;
  /// review.md, Round 4, Commits): Only its changes, and its files' diffs
  /// as History opens them, from its first parent to it, as its folder's
  /// changes are read ([_diffIn]) and listed ([_reviewFileOf]), a chat's
  /// work's without another chat's files, and a folded file's one change
  /// ([ReviewFile.folded]), generated code's or one too long to show
  /// whole, counting what it removes and adds. Its list comes first, each
  /// change's line counts before its lines, as the review's own does
  /// (S410; review.md, Round 5, Loading): no change has its lines. With
  /// [path], a path carrying its folder ([ReviewFile.path]), that file
  /// alone, its diff read for it alone, with its changes' lines, a folded
  /// one's read as its fold opening reads them ([changes]). [commit] is one the review lists, or one a force
  /// push replaced ([ReviewView.pushes]): its key ([ReviewCommit.key]),
  /// else its sha, or that sha's first 7 characters or more, as
  /// [markCommit] takes it. Its changes' ids are read as the review's are;
  /// each added or removed line is the commit's own. It waits for the
  /// review's read alone.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid`
  /// for a commit it doesn't have; `unavailable` for one git can't read.
  Future<ReviewCommitDiff> commitDiff(
    int pageId,
    String commit, {
    String? path,
  }) async {
    await _codeReviewOf(pageId);
    final read = await _inReview(pageId, () => _readOf(pageId));
    final row = _rows[pageId]!;
    try {
      final (:found, :source, :parent) = await _commitEnds(read, commit);
      // From its parent, else from nothing.
      final own = _Source(
        key: source.key,
        folder: source.folder,
        worktree: source.worktree,
        branch: source.branch,
        baseBranch: source.baseBranch,
        base: parent ?? _emptyTree,
        head: found.uncommitted ? source.head : found.sha,
        uncommitted: found.uncommitted ? found.sha : null,
        started: source.started,
        // Another chat's files, as its review leaves them out.
        leftOutBase: source.base,
      );
      final local = path == null ? null : _localIn(source, path);
      // Its list's read keeps each file's diff, which its file's read and
      // its code's take (S410).
      final diffs = await _diffIn(
        pageId,
        row,
        own,
        only: local,
        keepsFiles: local == null,
      );
      final apart = {for (final file in diffs.apart) file.path};
      final files = <ReviewFile>[];
      for (final file in diffs.files) {
        if (local != null && file.path != local && file.from != local) {
          continue;
        }
        final listed = _reviewFileOf(
          own,
          file,
          ids: await _changeIdsIn(own, file),
          // Each line it adds or removes is its own.
          blame: _writtenBy(found.sha, file),
          commits: [found.sha],
          touching: [found.sha],
          folded: diffs.folded[file.path],
          generated: apart.contains(file.path),
          uncommitted: found.uncommitted,
        );
        // The list, none of its changes' lines (S410); a folded file asked
        // for by its path, its lines read as its fold opening reads them
        // ([changes]).
        files.add(
          local == null
              ? listed.copyWith(
                  changes: [
                    for (final change in listed.changes)
                      change.copyWith(lines: const []),
                  ],
                )
              : !listed.folded
              ? listed
              : listed.copyWith(
                  changes: [
                    listed.changes.single.copyWith(
                      lines: await _foldedLinesOf(
                        own,
                        listed,
                        blamed: (
                          shas: {found.sha},
                          childOf: {own.base: found.sha},
                        ),
                      ),
                    ),
                  ],
                ),
        );
      }
      // Each file as it lists it, for the hovers at it ([_commitFileOf]).
      for (final file in files) {
        _keepCommitFile(_commitFileKey(own, found.sha, file.path), (
          parent: parent,
          from: file.from,
          generated: file.generated,
        ));
      }
      _refuseClosed(pageId);
      return ReviewCommitDiff(
        key: found.key ?? found.sha,
        sha: found.sha,
        folder: found.folder,
        parent: parent,
        files: files,
      );
    } on ReviewGitException catch (error) {
      throw refusal(
        AgentErrorKind.unavailable,
        '$commit can\'t be read: $error',
        says: 'This commit couldn\'t be read. Try again.',
      );
    }
  }

  /// Git's id of the empty tree, which a commit with no parent's diff runs
  /// from.
  static const _emptyTree = '4b825dc642cb6eb9a060e54bf8d69288fbee4904';

  /// The ends of [commit], one [read]'s history holds ([_historyOf]), as
  /// [commitDiff] takes it: the commit, its folder, and its first parent,
  /// null for one with none; what isn't committed runs over its folder's
  /// head. What [commitDiff], [code] and [texts] read a commit's file
  /// between (S200, S410).
  ///
  /// Throws [AgentException] `invalid` for a commit the review doesn't
  /// have, and [ReviewGitException] when git can't read its parent.
  Future<({ReviewCommit found, _Source source, String? parent})> _commitEnds(
    _ReadReview read,
    String commit,
  ) async {
    final (:found, :source) = _commitFound(read, commit);
    return (
      found: found,
      source: source,
      parent: found.uncommitted
          ? source.head
          : await _git.commitOf(source.folder, '${found.sha}^'),
    );
  }

  /// The end of the file at [path] of [commit], review [pageId]'s, as
  /// [code] reads a commit's ends (S410, S440): with [atBase], its first
  /// parent, the file by the path it was renamed from, none for a commit
  /// with no parent; else the commit itself. With the commit's folder, the
  /// path there carrying its key, and whether the commit's diff sets the
  /// file apart as generated code, null for a file it didn't change: as
  /// its diff lists them ([_commitFileOf]).
  ///
  /// Throws [AgentException] `invalid` for a commit the review doesn't
  /// have, or one git can't read.
  Future<({_Source source, String named, String? at, bool? generated})>
  _commitEndOf(
    int pageId,
    String commit,
    String path, {
    required bool atBase,
  }) async {
    // The read as it stands, as [texts] takes it; read first when there's
    // none yet.
    final read =
        _read[pageId] ??
        await _inReview<_ReadReview>(pageId, () => _readOf(pageId));
    final (:found, :source) = _commitFound(read, commit);
    final file = await _commitFileOf(pageId, source, found, commit, path);
    return (
      source: source,
      named: atBase ? file.from ?? path : path,
      at: atBase ? file.parent : found.sha,
      generated: file.generated,
    );
  }

  /// The file at [path] of [found], review [pageId]'s commit in [source]
  /// that [commit] names, as its diff lists it ([commitDiff]): its parent,
  /// the path it was renamed from, and whether it's generated code, null
  /// for a file it didn't change. Kept in [_commitFiles] as [commitDiff]
  /// lists it, else listed for it alone and kept, as a commit's list never
  /// changes: so a hover at that commit lists nothing again (S440;
  /// review.md, Round 5, Loading).
  ///
  /// Throws [AgentException] `invalid` for a commit git can't read.
  Future<_CommitFile> _commitFileOf(
    int pageId,
    _Source source,
    ReviewCommit found,
    String commit,
    String path,
  ) async {
    final key = _commitFileKey(source, found.sha, path);
    if (_commitFiles.asked(key) case final kept?) return kept;
    final diff = await commitDiff(pageId, commit, path: path);
    if (_commitFiles.asked(key) case final kept?) return kept;
    // One it didn't change.
    final unchanged = (parent: diff.parent, from: null, generated: null);
    _keepCommitFile(key, unchanged);
    return unchanged;
  }

  /// [_commitFiles]' key of the file at [path], carrying its folder's key,
  /// of commit [sha] in [source].
  static String _commitFileKey(_Source source, String sha, String path) =>
      '${source.folder}\n$sha\n$path';

  /// Keeps [file] as [key]'s in [_commitFiles].
  void _keepCommitFile(String key, _CommitFile file) => _commitFiles.keep(
    key,
    file,
    Future.value(key.length + (file.from?.length ?? 0)),
  );

  /// [commit], one [read]'s history holds ([_historyOf]), as [commitDiff]
  /// takes it, and its folder: what [_commitEnds] reads its parent from,
  /// and [blame] blames a commit's file in (S440).
  ///
  /// Throws [AgentException] `invalid` for a commit the review doesn't
  /// have.
  ({ReviewCommit found, _Source source}) _commitFound(
    _ReadReview read,
    String commit,
  ) {
    final found =
        _commitAmong(_historyOf(read), commit) ??
        (throw DecisionService._invalid('the review has no commit $commit'));
    final source =
        read.sources
            .where((source) => source.key == found.folder)
            .firstOrNull ??
        (throw DecisionService._invalid('the review has no commit $commit'));
    return (found: found, source: source);
  }

  /// [read]'s commit [commit] names ([_commitAmong]).
  ///
  /// Throws [AgentException] `invalid` for none.
  static ReviewCommit _commitIn(_ReadReview read, String commit) =>
      _commitAmong(read.view.commits, commit) ??
      (throw DecisionService._invalid('the review has no commit $commit'));

  /// The commit of [commits] [commit] names: by its key, as a commit two
  /// folders share is one of each (S130), else by its sha, or its first 7
  /// characters or more, the folder the chat started in first; null for
  /// none.
  static ReviewCommit? _commitAmong(
    List<ReviewCommit> commits,
    String commit,
  ) =>
      commits.where((each) => each.key == commit).firstOrNull ??
      commits
          .where(
            (each) =>
                each.sha == commit ||
                (commit.length >= 7 && each.sha.startsWith(commit)),
          )
          .firstOrNull;

  /// [file] of [source]'s diff as the review lists it (S115, S200), its
  /// path carrying [source]'s key: its changes, by [ids], each line with
  /// the commit [blame] gives it ([_reviewLineOf]), and each change with
  /// those of [commits], in their order, that wrote its lines, none with
  /// no [blame], and the lines it removes and adds; a file with no hunks,
  /// one folded ([folded], what it adds and removes, as numstat counts
  /// them; S160, S202), binary or a bare rename, with one change with no
  /// lines, whose commits are [touching], those that changed it; whether
  /// it's generated code ([generated]; S160), and whether what isn't
  /// committed changed it ([uncommitted]; S130). With [lines] false, as a
  /// review's list makes it (S606), its changes hold none of their lines
  /// nor their commits ([_listedChangeOf]).
  static ReviewFile _reviewFileOf(
    _Source source,
    DiffFile file, {
    required List<String> ids,
    required _Blamed? blame,
    required List<String> commits,
    required List<String> touching,
    required ({int added, int removed})? folded,
    required bool generated,
    required bool uncommitted,
    bool lines = true,
  }) {
    final changes = <ReviewChange>[
      // A folded file's one change, marked whole, holds the lines it
      // removes and adds, as numstat counts them (S160, S202).
      if (file.hunks.isEmpty)
        ReviewChange(
          id: ids.single,
          oldStart: 0,
          oldCount: folded?.removed ?? 0,
          newStart: 0,
          newCount: folded?.added ?? 0,
          lines: const [],
          commits: lines ? touching : const [],
          removed: folded?.removed ?? 0,
          added: folded?.added ?? 0,
        ),
      for (final (at, hunk) in file.hunks.indexed)
        lines
            ? _changeOfHunk(hunk, id: ids[at], blame: blame, order: commits)
            : _listedChangeOf(hunk, id: ids[at]),
    ];
    final ends = (
      base: _noBlob.hasMatch(file.oldBlob) ? null : file.oldBlob,
      head: _noBlob.hasMatch(file.newBlob) ? null : file.newBlob,
    );
    return ReviewFile(
      path: source.pathOf(file.path),
      folder: source.key,
      // Said once where it's its path (S626), as an app reads it.
      folderPath: source.key.isEmpty ? null : file.path,
      uncommitted: uncommitted,
      status: _statusOf(file.status),
      from: file.status == 'R' ? source.pathOf(file.from!) : null,
      generated: generated,
      folded: folded != null,
      binary: file.binary,
      // A binary file's have no text to give (S172).
      oldBlob: file.binary ? null : ends.base,
      newBlob: file.binary ? null : ends.head,
      changes: changes,
    );
  }

  /// [hunk] as a change of a review's list (S606): by [id], what it removes
  /// and adds, and none of its lines nor their commits, as [_changeOfHunk]
  /// makes it but for them.
  static ReviewChange _listedChangeOf(DiffHunk hunk, {required String id}) {
    var removed = 0;
    var added = 0;
    for (final line in hunk.lines) {
      if (line.kind == ReviewLineKind.removed) removed++;
      if (line.kind == ReviewLineKind.added) added++;
    }
    return ReviewChange(
      id: id,
      oldStart: hunk.oldStart,
      oldCount: hunk.oldCount,
      newStart: hunk.newStart,
      newCount: hunk.newCount,
      lines: const [],
      commits: const [],
      removed: removed,
      added: added,
    );
  }

  /// [line] of a diff as the review lists it, with the commit [blame]
  /// gives it: an added line's by its number at the head, a removed
  /// line's by its number at the base; none for a line around a change,
  /// or with no [blame].
  static ReviewLine _reviewLineOf(DiffLine line, _Blamed? blame) => ReviewLine(
    kind: line.kind,
    oldLine: line.oldLine,
    newLine: line.newLine,
    text: line.text,
    commit: switch (line.kind) {
      ReviewLineKind.added => blame?.added[line.newLine],
      ReviewLineKind.removed => blame?.removed[line.oldLine],
      _ => null,
    },
  );

  /// [status], git's letter for what happened to a file, as the review
  /// names it.
  static ReviewFileStatus _statusOf(String status) => switch (status) {
    'A' || 'C' => ReviewFileStatus.added,
    'D' => ReviewFileStatus.removed,
    'R' => ReviewFileStatus.renamed,
    _ => ReviewFileStatus.changed,
  };

  /// [place] as the app shows it: one in [folders]' base as its file at
  /// the base, one in their head as its file at the head, each by its path
  /// carrying [source]'s key; one outside both, as an SDK's, by its full
  /// path. Its line's text is its file's at that end, else on disk, each
  /// file read once into [files]. It's changed on a
  /// line review [pageId] adds, at the head, or removes, at the base, as
  /// its file's read gives them ([_changedAt]), and generated in a file
  /// the review sets apart (S160, S162). Null for no file's.
  Future<ReviewPlace?> _placeOf(
    int pageId,
    _Source source,
    _Folders folders,
    CodePlace place, {
    required Map<String, Future<BlobText?>> files,
  }) async {
    final uri = Uri.tryParse(place.uri);
    if (uri == null || !uri.isScheme('file')) return null;
    final full = uri.toFilePath();
    final atBase = full.startsWith('${folders.base}/');
    final atHead = !atBase && full.startsWith('${folders.head}/');
    final local = atBase
        ? full.substring(folders.base.length + 1)
        : atHead
        ? full.substring(folders.head.length + 1)
        : full;
    final held = await (files[full] ??= _placeTextOf(
      source,
      full,
      local,
      atHead: atHead,
    ));
    final side = atBase ? ReviewSide.base : ReviewSide.head;
    final (:start, :end) = place.range;
    final path = atBase || atHead ? source.pathOf(local) : full;
    final line = await held?.lines(start.line + 1, start.line + 1);
    return ReviewPlace(
      path: path,
      side: side,
      line: start.line + 1,
      start: start.character,
      length: end.line == start.line ? end.character - start.character : 0,
      text: line?.firstOrNull ?? '',
      changed:
          (atBase || atHead) &&
          await _changedAt(pageId, path, side, start.line),
      generated: await _generatedAt(pageId, source, path, local, held),
    );
  }

  /// The text of the file at [full], [local] in [source]: at its head as
  /// git holds it, for one [atHead] ([_textAt]), else, or when git lacks
  /// it, on disk. Null for none.
  Future<BlobText?> _placeTextOf(
    _Source source,
    String full,
    String local, {
    required bool atHead,
  }) async {
    if (atHead) {
      try {
        if (await _textAt(source, source.at, local) case final held?) {
          return held;
        }
      } on ReviewGitException {
        // Read on disk, below.
      }
    }
    try {
      return await BlobText.on(File(full));
    } on FileSystemException {
      return null;
    }
  }

  /// Whether line [line], from 0, of the file at [path] of review
  /// [pageId], a path carrying its folder, is one of its changes' lines at
  /// [side]: one added, at the head, or one removed, at the base, as its
  /// read gives them, for it alone (S224; [_linesRead]); unchanged when git
  /// can't read it, logged.
  Future<bool> _changedAt(
    int pageId,
    String path,
    ReviewSide side,
    int line,
  ) async {
    final atBase = side == ReviewSide.base;
    final read = _read[pageId];
    if (read == null) return false;
    for (final file in read.view.files) {
      if ((atBase ? file.from ?? file.path : file.path) != path) continue;
      final source = read.sources
          .where((source) => source.key == file.folder)
          .firstOrNull;
      if (source == null) return false;
      final List<ReviewChange> changes;
      try {
        changes = await _linesRead(read, source, file);
      } on ReviewGitException catch (error) {
        _decisions._log(
          'review $pageId: $path\'s changes not read: ${error.message}',
        );
        return false;
      }
      return changes.any(
        (change) => change.lines.any(
          (at) => atBase
              ? at.kind == ReviewLineKind.removed && at.oldLine == line + 1
              : at.kind == ReviewLineKind.added && at.newLine == line + 1,
        ),
      );
    }
    return false;
  }

  /// The folder of review [pageId]'s bases' files, in the server's data
  /// directory (S116).
  String _basesOf(int pageId) =>
      '${_decisions.directory}/reviews/bases/$pageId';

  /// The folder of the bases of review [pageId]'s folder [key] (S130):
  /// [_basesOf] itself for the one the chat started in, as a review's
  /// were, so those written before stay its own; another's, a folder in
  /// it, `folder-` and a hash of its key.
  String _baseSlotOf(int pageId, String key) => key.isEmpty
      ? _basesOf(pageId)
      : '${_basesOf(pageId)}/$_slotMark'
            '${sha256.convert(utf8.encode(key)).toString().substring(0, 12)}';

  /// What the name of another folder's bases' folder starts with, never
  /// a base's.
  static const _slotMark = 'folder-';

  /// The folder [source]'s base [base] is read from (S116), so its files'
  /// imports are the base's: its files as git has them, written as
  /// `reviews/bases/<page>/<base>` in the server's data directory, another
  /// folder's than the one the chat started in under its own ([_baseSlotOf]),
  /// the first time it's needed ([ReviewGit.exportTo]), the folders of its
  /// other bases removed then: all but the folder's base as it is at that
  /// moment, whichever [base] the read carried in, and those a read is
  /// under way in, each of which goes once its last read ends
  /// ([_leftBase]). For each of [paths], what its language's server
  /// reads in its folder or one above it that git keeps none of
  /// ([Language.untracked]) is taken from [source]'s head's folder when
  /// there, as its language moves it. Nothing is written in the review's
  /// repository. One review's at a time. Its read is under way until its
  /// reader calls [_leftBase].
  ///
  /// Throws [ReviewGitException] when git can't write it.
  Future<String> _baseFolder(
    int pageId,
    _Source source,
    String base,
    List<String> paths,
  ) => _inBase(pageId, () async {
    final bases = _baseSlotOf(pageId, source.key);
    final folder = '$bases/$base';
    if (!await Directory(folder).exists()) {
      final part = Directory('$folder.part');
      if (await part.exists()) await part.delete(recursive: true);
      await _git.exportTo(source.folder, base, part.path);
      await part.rename(folder);
      // Every device hears its base exported (S161, rule A).
      unawaited(_basesMoved(pageId));
      // Its bases now stay, and those a read is under way in, this one's
      // as it's read; the rest go (S177).
      await _basesKept(pageId, reading: folder);
    }
    final head = source.root;
    for (final path in paths) {
      final language = _decisions.languages.of(path);
      if (language == null) continue;
      String up(String path) =>
          path.contains('/') ? path.substring(0, path.lastIndexOf('/')) : '';
      var dir = up(path);
      while (true) {
        for (final MapEntry(key: name, value: moved)
            in language.untracked.entries) {
          final at = dir.isEmpty ? name : '$dir/$name';
          final from = File('$head/$at');
          final to = File('$folder/$at');
          if (!await to.exists() && await from.exists()) {
            await to.parent.create(recursive: true);
            await to.writeAsString(
              moved(
                await from.readAsString(),
                from: from.path,
                head: head,
                base: folder,
              ),
            );
          }
        }
        if (dir.isEmpty) break;
        dir = up(dir);
      }
    }
    _baseReads[folder] = (_baseReads[folder] ?? 0) + 1;
    return folder;
  });

  /// A read in review [pageId]'s folder [key]'s base [folder], given by
  /// [_baseFolder], ended: once none is under way in a folder no longer its
  /// base's, it goes ([_basesKept]).
  void _leftBase(int pageId, String key, String folder) {
    final left = (_baseReads[folder] ?? 1) - 1;
    if (left > 0) {
      _baseReads[folder] = left;
      return;
    }
    _baseReads.remove(folder);
    _keepBases(pageId);
  }

  /// Review [pageId]'s bases as its folders and its reads keep them
  /// ([_basesKept]), after its base's work before; its devices told when
  /// any went.
  void _keepBases(int pageId) => unawaited(
    _inBase(pageId, () => _basesKept(pageId))
        .then((gone) async {
          if (gone) await _basesMoved(pageId);
        })
        .catchError((Object error) {
          _decisions._log('review $pageId: its bases not cleared: $error');
        }),
  );

  /// Removes from review [pageId]'s bases' folder ([_basesOf]) each base
  /// nothing reads (S177): each of its folders' bases as it is now
  /// ([_sourcesOf]) stays, and so does one a read is under way in, its
  /// own's [reading] too, till its last read ends ([_leftBase]); the rest
  /// go, a folder's that left the review with all its bases, as a unit's
  /// once it's landed, and so does an export a stop cut off. Run within
  /// [_inBase], so no export is under way. Returns whether any went.
  Future<bool> _basesKept(int pageId, {String? reading}) async {
    final root = Directory(_basesOf(pageId));
    if (!await root.exists()) return false;
    final sources = _rows[pageId] == null
        ? const <_Source>[]
        : _sourcesOf(pageId);
    final slots = {
      for (final source in sources) _baseSlotOf(pageId, source.key),
    };
    final kept = {
      for (final source in sources)
        '${_baseSlotOf(pageId, source.key)}/${source.base}',
      ?reading,
      ..._baseReads.keys,
    };
    var gone = false;
    Future<void> clear(Directory slot) async {
      await for (final entry in slot.list(followLinks: false)) {
        final name = entry.path.substring(slot.path.length + 1);
        if (slot.path == root.path && name.startsWith(_slotMark)) continue;
        if (kept.contains(entry.path)) continue;
        if (entry is Directory && !name.endsWith('.part')) {
          await _baseGone(entry.path);
        } else {
          await entry.delete(recursive: true);
        }
        gone = true;
      }
    }

    await clear(root);
    await for (final entry in root.list(followLinks: false)) {
      final name = entry.path.substring(root.path.length + 1);
      if (entry is! Directory || !name.startsWith(_slotMark)) continue;
      await clear(entry);
      if (!slots.contains(entry.path) && await entry.list().isEmpty) {
        await entry.delete();
        gone = true;
      }
    }
    return gone;
  }

  /// Runs [work] after review [pageId]'s base's work before it.
  Future<T> _inBase<T>(int pageId, Future<T> Function() work) =>
      _bases.run(pageId, work);

  /// The lines, from 1, whose tokens are all comments.
  static Set<int> _commentLines(List<CodeToken> tokens) {
    final comments = <int, bool>{};
    for (final token in tokens) {
      comments[token.line + 1] =
          (comments[token.line + 1] ?? true) && token.type == 'comment';
    }
    return {
      for (final MapEntry(key: line, value: comment) in comments.entries)
        if (comment) line,
    };
  }

  /// [change]'s enclosing symbol's name: the innermost of [symbols] that
  /// holds its changed lines, its added lines [onHead], else its removed
  /// ones, leaving out the blank and [comments] lines while it has others.
  static String? _symbolOf(
    ReviewChange change, {
    required bool onHead,
    required List<CodeSymbol> symbols,
    required Set<int> comments,
  }) {
    final kind = onHead ? ReviewLineKind.added : ReviewLineKind.removed;
    final changed = [
      for (final line in change.lines)
        if (line.kind == kind)
          if ((onHead ? line.newLine : line.oldLine) case final number?)
            (number: number, text: line.text),
    ];
    final telling = [
      for (final line in changed)
        if (line.text.trim().isNotEmpty && !comments.contains(line.number))
          line.number,
    ];
    final numbers = telling.isNotEmpty
        ? telling
        : [for (final line in changed) line.number];
    if (numbers.isEmpty) return null;
    return _innermost(symbols, numbers.first, numbers.last)?.name;
  }

  /// The innermost of [symbols], or of those they hold, holding lines
  /// [first] to [last], from 1.
  static CodeSymbol? _innermost(
    List<CodeSymbol> symbols,
    int first,
    int last,
  ) {
    for (final symbol in symbols) {
      final (:start, :end) = symbol.range;
      // A span that ends at a line's start ends with the line before it.
      final endLine = end.character == 0 && end.line > start.line
          ? end.line
          : end.line + 1;
      if (start.line + 1 <= first && last <= endLine) {
        return _innermost(symbol.children, first, last) ?? symbol;
      }
    }
    return null;
  }

  /// Whether chat [chatId] stands: it's neither archived nor deleted. Code's
  /// Work lists what one that does holds, one whose agent exited too, and it's
  /// on the issues that brings (S1020).
  bool _stands(int chatId) {
    final agents = _decisions.agents;
    final chat = agents?.chat(chatId);
    return agents != null &&
        chat != null &&
        chat.deletedAt == null &&
        agents.rowOf(chatId)?.archivedAt == null;
  }

  /// The chat that holds project [projectId]'s open review of PR [number] of
  /// [repository], as `owner/name` (S1020); null for none, as a PR has one
  /// review in a project, by its topic, and a review one chat.
  int? _reviewerOf(int projectId, String repository, int number) {
    final address = _addressOf('https://github.com/$repository/pull/$number');
    if (address == null) return null;
    final page = _pages._pageOf(projectId, _pullTopicOf(address));
    final row = _rows[page?.id];
    if (page == null ||
        row == null ||
        page.droppedAt != null ||
        row.closed != null ||
        !_samePull(row.url, address)) {
      return null;
    }
    return page.holder;
  }

  /// Review [pageId]'s page moved, its holder, its drop or its review's close
  /// among that: what you haven't posted on its PR is read again (S709), the
  /// issues that PR closes are told who's on them (S1020), and the chats in front
  /// what they're on (S1027).
  void _pageMoved(int pageId) {
    _unposted.pageMoved(pageId);
    _issueLists.reviewMoved(pageId);
    _ons.moved();
  }

  /// Whether [chat] rests: paused, ended or archived, as its record has
  /// it (S169), or deleted.
  bool _rests(Chat chat) {
    final row = _decisions.agents?.rowOf(chat.id!);
    return chat.deletedAt != null ||
        (row != null &&
            (row.pausedAt != null ||
                row.endedAt != null ||
                row.archivedAt != null));
  }

  /// [chat] moved: as it comes to rest, each language server only the
  /// reviews it holds then held stops at once (S161; review.md: pausing the
  /// chat gives back the memory), who holds each review read at that
  /// moment (S567), those Files or another review holds staying.
  void _chatMoved(ChatChange change) {
    final chat = change.chat;
    final chatId = chat.id!;
    _waitsRecounted(chat);
    _issueLists.chatMoved(chat);
    // A deleted chat's servers go as a paused one's do (S161).
    final rests = change.gone || _rests(chat);
    final rested = _resting[chatId] ?? false;
    _resting[chatId] = rests;
    if (!rests || rested) return;
    final held = [
      for (final MapEntry(key: pageId, value: page) in _pages._rows.entries)
        if (page.holder == chatId && _rows.containsKey(pageId)) pageId,
    ];
    unawaited(
      Future.wait([
        for (final pageId in held) _servers.pause(_serversHolderOf(pageId)),
      ]).catchError((Object error) {
        _decisions._log(
          'could not stop chat $chatId\'s language servers: $error',
        );
        return const <void>[];
      }),
    );
  }

  /// The row of Work each review's page was last summed with
  /// ([_pageWaitsOf]), by its page: none for one Work lists no row of, as
  /// a member's, or every one while the chats aren't read yet.
  final _waitsCounted = <int, String?>{};

  /// Whether each review's page was summed with the chats read
  /// ([_waitsLoaded]).
  var _summedLoaded = false;

  /// Whether each review's page is told as Work lists its row: summed with
  /// the chats read, and none being told again ([_waitsTold]).
  bool get _waitsSettled => _summedLoaded && _waitsTold.isEmpty;

  /// Once the chats are read, sums each review's page again, once: the
  /// decisions start before the agents read their chats, as the server
  /// starts, and Work lists no row of a review until they are
  /// ([_WorkRows._keyOfReview]). Whichever comes first does it: the chats
  /// read, or the pages taken for an app ([PageService.watch]).
  void _waitsLoaded() {
    if (_summedLoaded || _closed) return;
    if (!(_decisions.agents?.isLoaded ?? true)) return;
    _summedLoaded = true;
    _waitsRecounted();
  }

  /// Tells again the page of each review of [chat]'s, or of its project,
  /// whose row in Work isn't the one it was summed with ([_waitsCounted];
  /// A188), as a chat's team, project, archive or delete moves it; every
  /// review's for no [chat] ([_waitsLoaded]).
  void _waitsRecounted([Chat? chat]) {
    for (final MapEntry(key: pageId, value: page) in _pages._rows.entries) {
      if (page.kind != PageKind.review) continue;
      if (chat != null &&
          page.holder != chat.id &&
          page.projectId != chat.projectId) {
        continue;
      }
      if (_work._keyOfReview(pageId) != _waitsCounted[pageId]) {
        _waitsMoved(pageId);
      }
    }
  }

  /// Who review [pageId] is among its language servers' holders: the
  /// review itself, always, whichever chat holds it (S567): no give and no
  /// Undo moves a hold, and the pause of the chat that holds it then gives
  /// it back ([_chatMoved]).
  static String _serversHolderOf(int pageId) => 'review:$pageId';

  /// What [ask] asks for review [pageId] of the server of [path]'s
  /// language serving [root], with [also] in its workspace, held by the
  /// review itself ([_serversHolderOf], [LanguageServers.asking]): the
  /// server it asked kept as one of the review's, by its pid, once the ask
  /// started its process. Null, with none started, while its code waits for
  /// your word: every ask of a review's comes by here ([_WhoseCode]; S961).
  Future<T?> _asking<T>(
    int pageId,
    String root,
    String path,
    Future<T> Function(LanguageServer server) ask, {
    List<String> also = const [],
  }) async => !await _whose.letsRun(pageId)
      ? null
      : await _servers.asking<T?>(
          root,
          path,
          holder: _serversHolderOf(pageId),
          also: also,
          (server) async {
            try {
              return await ask(server);
            } finally {
              if (server.pid case final pid?) {
                (_askedBy[pid] ??= {}).add(pageId);
              }
            }
          },
        );

  /// The language servers running that a review asked, by their pid: the
  /// topics of the pages of the reviews that asked each, whichever chat
  /// holds the review now (S163; machine.md, Server and hc's parts). One no
  /// review asked, as one Files started, isn't among them, whatever
  /// reviews read its folder. A server's that no longer runs is forgotten.
  Map<int, List<String>> get languageServers {
    final running = _servers.running;
    _askedBy.removeWhere((pid, _) => !running.containsKey(pid));
    return {
      for (final MapEntry(key: pid, value: pages) in _askedBy.entries)
        if ([
              for (final pageId in pages)
                if (_pages._rows[pageId] case final page?
                    when _rows.containsKey(pageId))
                  page.topic,
            ]
            case final topics when topics.isNotEmpty)
          pid: topics,
    };
  }

  /// Review [pageId]'s row, once the rows kept were read.
  ///
  /// Throws [AgentException] `notFound` for no such review.
  Future<Review> _reviewOf(int pageId) async {
    await _decisions._read.future;
    final row = _rows[pageId];
    if (row == null) throw DecisionService._notFound('no review $pageId');
    return row;
  }

  /// Review [pageId]'s row, for a read of its code: refused once it closed
  /// (S291, review/p7 A), as it keeps its threads, not its code.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a closed one.
  Future<Review> _codeReviewOf(int pageId) async {
    final row = await _reviewOf(pageId);
    _refuseClosed(pageId);
    return row;
  }

  /// Throws [AgentException] `invalid` once review [pageId] closed: a read
  /// of its code begun before it closed is dropped as it ends (S291).
  void _refuseClosed(int pageId) {
    if (!_isClosed(pageId)) return;
    throw refusal(
      AgentErrorKind.invalid,
      'review $pageId is closed: it keeps its threads, not its code; '
      '`ruddr review open` brings its code back',
      says:
          'This review is closed. Ask its agent to open it again to see its code.',
    );
  }

  /// Review [pageId] as last read, read now when it wasn't since the
  /// server started.
  Future<_ReadReview> _readOf(int pageId) async {
    if (_read[pageId] case final read?) return read;
    final (:read, :cardMoved) = await _readNow(pageId);
    await _tellPush(pageId, cardMoved: cardMoved);
    return read;
  }

  /// Review [pageId] read from git now ([_compute]), but for the parts of
  /// [keep] whose sources didn't move (S605), and kept ([_keptRead]),
  /// with whether its card moved, which its reader tells ([_tellPush]), as it
  /// does its name when its branch moved ([renamed]) and the lines its push
  /// adds to its thread ([addsOf], given the read): told at once when git
  /// can't read it, the lines as git names their commits, so the chat holds
  /// what its push took, and its card comes once its sources are read again
  /// ([_cardNow]). Runs in its review's work.
  ///
  /// A PR's whose code never came in has it brought in first (S712;
  /// [_bringCodeIn]).
  ///
  /// Throws [AgentException] as [_compute] and [_bringCodeIn] do.
  Future<({_ReadReview read, bool cardMoved})> _readNow(
    int pageId, {
    bool renamed = false,
    Future<List<_Add>> Function(_ReadReview? read)? addsOf,
    Map<String, _Part> keep = const {},
  }) async {
    await _bringCodeIn(pageId);
    final _ReadReview read;
    try {
      read = await _compute(pageId, keep: keep);
    } on Object {
      var adds = const <_Add>[];
      try {
        adds = await addsOf?.call(null) ?? const [];
      } on Object catch (error) {
        _decisions._log('review $pageId: its push\'s lines not told: $error');
      }
      await _tellPush(pageId, cardMoved: false, renamed: renamed, adds: adds);
      rethrow;
    }
    final cardMoved = await _keptRead(pageId, read);
    // What it shows is read: what its languages read comes after (S875). Its
    // devices are told where that stands, by the folder's own moves, or here
    // where asking for it began none, as another review of the same head had it
    // made (S1003).
    if (!_askHead(pageId)) _tellComing(pageId);
    return (read: read, cardMoved: cardMoved);
  }

  /// Keeps [read] as review [pageId]'s last, and on its row the card it
  /// gives and the ends it was read at ([Review.card]; chat-open/p1 A), so
  /// that no chat's read of the card reads git. Returns whether the card
  /// moved.
  ///
  /// A closed review's read is of its threads alone (S291), so it says nothing
  /// of its code: its card keeps the commits, the files and the lines it had
  /// as it closed (review-card/p1 A; S1022), of no ends, so that it's read anew
  /// once it's open again ([_cardNow]).
  Future<bool> _keptRead(int pageId, _ReadReview read) async {
    _read[pageId] = read;
    final row = _rows[pageId];
    if (row == null) return false;
    final card = _cardSays.kept(row, switch (row) {
      Review(closed: _?, card: final kept?) => kept,
      Review(closed: _?) => _cardIn(read.view).copyWith(size: null),
      _ => _cardIn(read.view),
    });
    final ends = _endsOf(read.sources);
    final moved = jsonEncode(row.card) != jsonEncode(card);
    if (moved || row.cardEnds != ends) {
      _rows[pageId] = await _updated(
        row.copyWith(card: card, cardEnds: ends),
        (t) => [t.card, t.cardEnds],
      );
    }
    return moved;
  }

  /// What [sources] are read as, a line each: each one's key, branch, the
  /// branch it's against and the ends it's read between, as
  /// `<key> <branch> <base branch> <base>..<head>`; what a review's card is
  /// of ([Review.cardEnds]), its names with it, as a PR retargeted to a
  /// branch at the same commit moves those alone.
  static String _endsOf(List<_Source> sources) => [
    for (final source in sources)
      '${source.key} ${source.branch} ${source.baseBranch} ${source.range}',
  ].join('\n');

  /// Tells what review [pageId]'s read moved of its page: its card, when
  /// [cardMoved]; what it [adds] to its thread, unless its agent dropped it
  /// meanwhile; and its name, when its branch moved with it ([renamed]).
  /// All in one of the decisions' writes, which a read of the page waits
  /// for ([PageService.standing]), so a chat that points at it is told it
  /// once, with all of it (chat-open/p1 A). None once the server stopped,
  /// as a team's findings add none then: a read the stop cut is read again
  /// as the server starts, which adds its lines (S527).
  Future<void> _tellPush(
    int pageId, {
    required bool cardMoved,
    bool renamed = false,
    List<_Add> adds = const [],
  }) async {
    void tellCard() =>
        _decisions._inOrder.tell(() => _cardSays.toldNow(pageId));
    // Its card alone waits for no write.
    if (!renamed && adds.isEmpty) {
      if (cardMoved) tellCard();
      return;
    }
    await _decisions._write(() async {
      if (_closed) return;
      if (_pages._rows[pageId] case final page? when renamed) {
        await _pages._told(page);
      }
      for (final add in adds) {
        final page = _pages._rows[pageId];
        if (page == null || page.droppedAt != null) break;
        await add(page);
      }
      if (cardMoved) tellCard();
    });
  }

  /// What review [pageId] reads now, folder by folder ([_Source]): a PR's
  /// clone, from its row; a local branch's worktree, with what isn't
  /// committed there, or its clone (S283), from its row too; a chat's work's folders, the one it started in
  /// first (S130), each keyed by its path from there; a team's, what landed
  /// on its coordinator's branch, key empty, then each unit's round, keyed
  /// by its name, read in its coordinator's folder, its code in its
  /// worktree (S131). With none left, the
  /// one it started in, as its row mirrors it ([_readFolders]), not shown,
  /// where its code is read. None for a closed one: it keeps its threads,
  /// not its code (S291, review/p7 A), so nothing of it reads git, and
  /// a reader of its code finds none, as a read begun before it closed
  /// does as it ends ([_sourceNow]).
  List<_Source> _sourcesOf(int pageId) {
    final row = _rows[pageId]!;
    if (row.closed != null) return const [];
    // A local branch's (S283): where it's checked out, with what isn't
    // committed there, else the server's clone, its head in its worktree.
    if (row.source == ReviewSource.pr || row.source == ReviewSource.local) {
      return [
        _Source(
          key: '',
          folder: row.folder,
          worktree: row.worktree,
          // A local branch's, read in the server's clone, its head in a
          // worktree of the clone's own ([_localAt]).
          repository: row.source == ReviewSource.local && row.worktree != null
              ? row.repository
              : null,
          branch: row.branch,
          baseBranch: row.baseBranch,
          base: row.base,
          head: row.head,
          uncommitted: row.uncommitted,
          seenHead: row.seenHead,
          seenAt: row.seenAt,
          started: true,
        ),
      ];
    }
    if (row.source == ReviewSource.team) {
      // What landed on its coordinator's branch, then each unit's round
      // (S131).
      return [
        _Source(
          key: '',
          folder: row.folder,
          branch: row.branch,
          baseBranch: row.baseBranch,
          base: row.base,
          head: row.head,
          seenHead: row.seenHead,
          seenAt: row.seenAt,
          started: true,
        ),
        for (final unit in _units[pageId] ?? const <ReviewUnit>[])
          _Source(
            key: unit.unit,
            folder: row.folder,
            worktree: unit.worktree,
            branch: row.branch,
            baseBranch: row.branch,
            base: unit.base,
            head: unit.head,
            seenHead: unit.seenHead,
            seenAt: unit.seenAt,
          ),
      ];
    }
    final folders = _folders[pageId] ?? const <ReviewFolder>[];
    if (folders.isEmpty) {
      return [
        _Source(
          key: '',
          folder: row.folder,
          branch: row.branch,
          baseBranch: row.baseBranch,
          base: row.base,
          head: row.head,
          seenHead: row.seenHead,
          seenAt: row.seenAt,
          started: true,
          shown: false,
        ),
      ];
    }
    return [for (final folder in folders) _sourceOf(row, folder)];
  }

  /// The sources of review [pageId] its read reads ([_compute]).
  List<_Source> _shownOf(int pageId) => [
    for (final source in _sourcesOf(pageId))
      if (source.shown) source,
  ];

  /// Where [folder]'s changes run from and to.
  static _FolderEnds _folderEndsOf(ReviewFolder folder) => (
    folder: folder.folder,
    branch: folder.branch,
    base: folder.base,
    head: folder.head,
    uncommitted: folder.uncommitted,
  );

  /// [folder] of a chat's work, as its review [row] reads it.
  static _Source _sourceOf(Review row, ReviewFolder folder) => _Source(
    key: _keyOf(row.folder, folder.folder),
    folder: folder.folder,
    branch: folder.branch,
    baseBranch: folder.baseBranch,
    base: folder.base,
    head: folder.head,
    uncommitted: folder.uncommitted,
    seenHead: folder.seenHead,
    seenAt: folder.seenAt,
    started: folder.folder == row.folder,
  );

  /// Where review [pageId]'s folder whose key is [key]
  /// ([ReviewFolderView.key]) holds its code at its head, as its language
  /// servers serve it ([_Source.root]): a chat's folder, a team's unit's
  /// worktree, or a PR's worktree at its head, never its clone (S209:
  /// Files' find in a review's code). A key names only the review's own
  /// folders.
  ///
  /// Throws [AgentException]: `notFound` for no such review; `invalid` for
  /// a key of none of its folders.
  Future<String> codeFolderOf(int pageId, String key) async {
    await _codeReviewOf(pageId);
    final source = _sourceNow(pageId, key);
    if (source == null) {
      throw refusal(
        AgentErrorKind.invalid,
        'review $pageId has no folder "$key"',
        says: 'This folder is no longer in the review.',
      );
    }
    if (source.worktree case final worktree?) {
      if (_heads[worktree] == null) _askHead(pageId);
      await _heads.made(worktree);
    }
    return source.root;
  }

  /// Review [pageId]'s folder now whose key is [key]; null for none.
  _Source? _sourceNow(int pageId, String key) {
    if (_rows[pageId] == null) return null;
    return _sourcesOf(pageId).where((source) => source.key == key).firstOrNull;
  }

  /// The folder of review [pageId] [path] is in, a path carrying its
  /// folder ([ReviewFile.path]), with its path there; the longest key
  /// that starts it, else the folder the chat started in. Null for none.
  ({_Source source, String local})? _sourceFor(int pageId, String path) =>
      _sourceIn(_sourcesOf(pageId), path);

  /// The folder of [sources], a review's, [path] is in, as [_sourceFor]
  /// finds it.
  static ({_Source source, String local})? _sourceIn(
    List<_Source> sources,
    String path,
  ) {
    _Source? found;
    for (final source in sources) {
      final fits = source.key.isEmpty || path.startsWith('${source.key}/');
      if (fits && (found == null || source.key.length > found.key.length)) {
        found = source;
      }
    }
    if (found == null) return null;
    return (
      source: found,
      local: found.key.isEmpty ? path : path.substring(found.key.length + 1),
    );
  }

  /// [folder]'s path from [anchor], the folder the chat started in, as
  /// `../kestrel-optimizer`, `.claude/worktrees/x`, or empty for itself.
  static String _keyOf(String anchor, String folder) {
    if (folder == anchor) return '';
    final from = anchor.split('/').where((part) => part.isNotEmpty).toList();
    final to = folder.split('/').where((part) => part.isNotEmpty).toList();
    var same = 0;
    while (same < from.length && same < to.length && from[same] == to[same]) {
      same++;
    }
    return [
      for (var up = same; up < from.length; up++) '..',
      ...to.skip(same),
    ].join('/');
  }

  /// Review [pageId] read from git, folder by folder ([_computeIn]), as
  /// its list (S224; review.md, Code first): its files and their changes,
  /// none of their lines nor their commits, which are read for each file
  /// alone as it's asked ([changes]), and its commits, none of their
  /// lenses read ([commitChanges]) but those of a commit that changed none
  /// of its files, none; a chat's work's folders each a group, its files'
  /// paths carrying their folder's key. No file is blamed. With [keep], a
  /// team's review's parts as its last read read them, a part whose source
  /// is as it was then is that read's, and the others alone are read
  /// (S605): a unit's change costs what it changed. Its same changes are
  /// told over all its parts, read now or kept.
  ///
  /// Throws [AgentException] `unavailable` when git can't read it.
  Future<_ReadReview> _compute(
    int pageId, {
    Map<String, _Part> keep = const {},
  }) async {
    if (_rows[pageId]!.source == ReviewSource.team) {
      await _decisions.teamUnits?.whole;
    }
    final row = _rows[pageId]!;
    final sources = _shownOf(pageId);
    final files = <ReviewFile>[];
    final commits = <ReviewCommit>[];
    final pathOf = <String, String>{};
    final childOf = <String, Map<String, String>>{};
    final generated = <String, GeneratedCode>{};
    final touching = <String, List<String>>{};
    final blaming = <String, ({Set<String> shas, List<String> order})>{};
    // Its sources in one batch, never one after another (chat-open/p1 A).
    final batch = Pool(_sourcesAtOnce);
    final kept = [
      for (final source in sources)
        switch (keep[source.key]) {
          final part? when _readAlike(part.source, source) => part,
          _ => null,
        },
    ];
    final fresh = [
      for (final (index, source) in sources.indexed)
        if (kept[index] == null) source,
    ];
    final reads = await Future.wait([
      for (final source in fresh)
        batch.withResource(() => _computeIn(pageId, row, source)),
    ]);
    // What landed of the commits of every part read now, asked once for
    // the whole read (S597); a kept part's are as it was read.
    final landed = await _withLanded([
      for (final (index, read) in reads.indexed)
        (source: fresh[index], commits: read.commits, emails: read.emails),
    ], batch);
    final parts = <String, _Part>{};
    var next = 0;
    for (final (index, source) in sources.indexed) {
      final part = kept[index] ?? _partOf(source, reads[next], landed[next++]);
      parts[source.key] = part;
      files.addAll(part.files);
      commits.addAll(part.commits);
      pathOf.addAll(part.pathOf);
      childOf[source.key] = part.childOf;
      generated[source.key] = part.generated;
      touching.addAll(part.touching);
      blaming[source.key] = (shas: part.order.toSet(), order: part.order);
    }
    final first = sources.firstOrNull;
    final where = await _whereOf(row);
    final shown = {for (final source in sources) source.key};
    return _ReadReview(
      view: ReviewView(
        pageId: row.pageId,
        source: row.source,
        url: row.url,
        title: row.title,
        branch: first?.branch ?? row.branch,
        baseBranch: first?.baseBranch ?? row.baseBranch,
        base: first?.base ?? row.base,
        head: first?.at ?? row.head,
        // The same change in several places, one (S201), over all its
        // parts.
        files: withSameOf(files, [for (final part in parts.values) part.same]),
        commits: commits,
        pushes: [
          for (final push in await _pushesIn(pageId, shown))
            ReviewPushView(
              folder: push.folder,
              at: push.at,
              was: push.was,
              head: push.head,
              onto: push.onto,
              replaced: push.replaced,
            ),
        ],
        path: where.path,
        wslDistro: where.wslDistro,
        units: _unitViews(pageId),
        folders: [
          for (final source in sources)
            ReviewFolderView(
              key: source.key,
              // A team's unit's, its worktree and its name (S131).
              path: row.source == ReviewSource.team
                  ? source.root
                  : source.folder,
              name: row.source == ReviewSource.team && source.key.isNotEmpty
                  ? source.key
                  : _nameOf(source.folder),
              branch: source.branch,
              baseBranch: source.baseBranch,
              base: source.base,
              head: source.head,
              uncommitted: source.uncommitted,
              started: source.started,
            ),
        ],
      ),
      pathOf: pathOf,
      childOf: childOf,
      sources: sources,
      generated: generated,
      touching: touching,
      blaming: blaming,
      // A team's alone is read again in part ([_readTeam]); another's
      // holds no second copy of its files.
      parts: row.source == ReviewSource.team ? parts : const {},
      lenses: {
        // A commit that changed none of its files wrote none of its changes.
        for (final commit in commits)
          if (commit.files.isEmpty) commit.key ?? commit.sha: const <String>[],
      },
    );
  }

  /// Where review [row]'s code lives on disk now (S184; [ReviewView.path]):
  /// the folder its files' paths run from, a chat's or a team's, the one it
  /// started in, a PR's worktree at its head, or a local branch's worktree
  /// or its clone's at its head (S283), and the WSL distro the server runs
  /// in; neither when that folder isn't there, or not made yet (S875), nor
  /// for a closed review, which has no code (S291).
  Future<({String? path, String? wslDistro})> _whereOf(Review row) async {
    if (row.closed != null) return (path: null, wslDistro: null);
    final folder = switch (row.source) {
      ReviewSource.pr => row.worktree,
      // A local branch's worktree, or its clone's at its head (S283).
      ReviewSource.local => row.worktree ?? row.folder,
      _ => row.folder,
    };
    if (folder == null ||
        !_heads.isThere(folder) ||
        !await Directory(folder).exists()) {
      return (path: null, wslDistro: null);
    }
    return (path: folder, wslDistro: _decisions.wslDistro);
  }

  /// [view], review [pageId]'s as last read, with where its code lives now
  /// ([_whereOf]). A read is kept until its head moves, while its folder
  /// can go, as a worktree removed once its work is done: so a snapshot
  /// looks again, and copies the view only when where its code lives moved
  /// since; a new head's view is read as it's told.
  Future<ReviewView> _located(int pageId, ReviewView view) async {
    final row = _rows[pageId];
    if (row == null) return view;
    final where = await _whereOf(row);
    if ((view.path, view.wslDistro) == (where.path, where.wslDistro)) {
      return view;
    }
    return view.copyWith(path: where.path, wslDistro: where.wslDistro);
  }

  /// [source]'s part of review [pageId], [row], as its list (S224;
  /// review.md, Code first): its files and their changes, with none of
  /// their lines nor their commits, which are read for each file alone as
  /// it's asked ([_readOfFile]), and what each change changes, by which its
  /// same changes are told over all the review's parts (S201, S605), as
  /// one read of its diff, off the main isolate, makes them ([_listIn];
  /// S606); its commits, what isn't committed last as its own (S130), each
  /// keyed by [source]'s key, oldest first, their shas in [order], with
  /// the files each changed, by every name each had, as one `git log` lists
  /// them ([ReviewGit.changedIn]), and none of their lenses; each file's
  /// commits that changed it, by its path in the review; and what its
  /// repository sets apart as generated code (S160), each file's
  /// [ReviewFile.generated], and the files that come folded
  /// ([ReviewFile.folded]; S202). A chat's work leaves out the files another
  /// chat's tools wrote there ([_leftOutIn]), and then the commits that
  /// changed none of the others.
  Future<_PartRead> _computeIn(int pageId, Review row, _Source source) async {
    final folder = source.folder;
    final List<GitCommit> commits;
    final _Listed listed;
    try {
      // What each commit changed, by its paths in [folder], and the renames
      // it made, by which a file's names over the range are known (S224).
      final changed = await _git.changedIn(folder, source.range);
      // A PR's as gh lists them, with its authors' names there, those
      // base..head holds alone: a list from before its base moved keeps
      // commits the base took.
      final told = {
        if (row.source == ReviewSource.pr)
          for (final commit in await _pullCommits(row) ?? const <GitCommit>[])
            commit.sha: commit,
      };
      commits = [
        for (final commit in await _git.commits(
          folder,
          source.base,
          source.head,
        ))
          told[commit.sha] ?? commit,
        if (source.uncommitted case final uncommitted?)
          (
            sha: uncommitted,
            parents: [source.head],
            author: '',
            email: '',
            at: _decisions._now().toUtc(),
            subject: 'Not committed',
            message: '',
          ),
      ];
      listed = await _listIn(
        pageId,
        row,
        source,
        changed: changed,
        order: [for (final commit in commits) commit.sha],
      );
    } on ReviewGitException catch (error) {
      throw refusal(
        AgentErrorKind.unavailable,
        'the review can\'t be read: $error',
        says: 'This review\'s code couldn\'t be read. Try again.',
      );
    }
    final order = [for (final commit in commits) commit.sha];
    // A removed line's commit is the one after the last it was in.
    final childOf = <String, String>{};
    for (final commit in commits) {
      for (final parent in commit.parents) {
        childOf.putIfAbsent(parent, () => commit.sha);
      }
    }
    final touching = listed.touching;
    return (
      files: listed.files,
      same: listed.same,
      // Where another chat's files are left out, so are the commits that
      // changed none of this one's.
      commits: [
        for (final commit in commits)
          if ([
                for (final file in listed.files)
                  if (touching[file.path]!.contains(commit.sha)) file.path,
              ]
              case final changed
              when listed.leftOut.isEmpty || changed.isNotEmpty)
            ReviewCommit(
              sha: commit.sha,
              key: source.commitKey(commit.sha),
              folder: source.key,
              uncommitted: commit.sha == source.uncommitted,
              subject: commit.subject,
              author: commit.author,
              at: commit.at,
              files: changed,
              // Its lens, read as it's asked; one that changed none of the
              // files wrote none of their changes.
              changes: changed.isEmpty ? const [] : null,
              parents: commit.parents,
              message: commit.sha == source.uncommitted ? null : commit.message,
            ),
      ],
      pathOf: listed.pathOf,
      childOf: childOf,
      generated: listed.generated,
      touching: touching,
      order: order,
      emails: {for (final commit in commits) commit.sha: commit.email},
    );
  }

  /// [source]'s files in review [pageId], [row], as its list reads them
  /// (S606): one `git diff` of its range, its files and their counts first
  /// ([ReviewGit.listedPatch]), what its repository sets apart as generated
  /// code told from them as its patch begins ([_apartIn]), then its patch,
  /// its files' lines read off the main isolate, by workers that each take
  /// a run of its files of about [_listPartMost] bytes of patch as it comes,
  /// [_listsAtOnce] at a time, git waiting while they're all at work
  /// ([_listPart]): each file's changes by their ids, their counts and what
  /// each changes, none of their lines kept. A chat's work leaves out
  /// another chat's files ([_leftOutOf]). Those that come folded are
  /// generated code's and those whose change is too long to show whole,
  /// past [foldPastLines] changed lines or [foldPastBytes] bytes of its
  /// lines' text, with the lines each adds and removes, as numstat counts
  /// them (S160, S202), their patch never read. Each file's commits that
  /// changed it are those of [order] that [changed] names, by every name it
  /// had (S224), none without [changed]. A file whose two changes are alike
  /// reads its lines at its end for their ids ([_changeIdsIn]), on the
  /// main isolate, as few do.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<_Listed> _listIn(
    int pageId,
    Review row,
    _Source source, {
    ({Map<String, List<String>> touched, List<(String, String)> renamed})?
    changed,
    List<String> order = const [],
  }) async {
    final folder = source.folder;
    final leftOut = await _leftOutOf(pageId, row, source);
    bool kept(DiffFile file) =>
        !leftOut.contains(file.path) &&
        (file.from == null || !leftOut.contains(file.from));
    final changersOf = changed == null ? null : _changersIn(changed);
    final indexOf = {for (final (at, sha) in order.indexed) sha: at};
    // Its files as git lists them, with their counts, before their patch.
    var listed = const <DiffFile>[];
    var counted = const <String, ({int added, int removed})>{};
    // What sets generated code apart, told from the files as git lists
    // them: its failure the list's, kept for it, as one that fails first is
    // never left with nothing listening.
    late final Future<
      ({
        ({GeneratedCode generated, Set<String> apart})? told,
        (Object, StackTrace)? failed,
      })
    >
    apartRead;
    ({GeneratedCode generated, Set<String> apart})? apart;
    Future<({GeneratedCode generated, Set<String> apart})> apartOf() async =>
        apart ??= switch (await apartRead) {
          (told: final told?, failed: _) => told,
          (told: _, failed: (final error, final stack)?) =>
            Error.throwWithStackTrace(error, stack),
          _ => throw StateError('no generated code told'),
        };
    // Each file's commits, by its path in the review.
    final touching = <String, List<String>>{};
    // The run of files a worker takes next, and the workers' reads, in
    // order, none failing: the first one's failure is kept for the list,
    // as one that fails while git still streams is never left with nothing
    // listening, and it stops git, whose rest no list needs.
    var part = _ListPartMade();
    final reads = <Future<_PartListed?>>[];
    (Object, StackTrace)? failed;
    final stop = Completer<void>();
    Future<void> send() async {
      if (part.files.isEmpty) return;
      final taken = part;
      part = _ListPartMade();
      final worker = await _lists.request();
      reads.add(
        _listOff((
              source: source,
              files: taken.files,
              blocks: taken.blocks,
              counted: taken.counted,
              apart: taken.apart,
              uncommitted: taken.uncommitted,
            ))
            .whenComplete(worker.release)
            .then<_PartListed?>(
              (listed) => listed,
              onError: (Object error, StackTrace stack) {
                failed ??= (error, stack);
                if (!stop.isCompleted) stop.complete();
                return null;
              },
            ),
      );
    }

    // The next listed file whose blocks come, and the blocks of it come so
    // far: a type change's two.
    var fileAt = 0;
    final blocksOf = <Uint8List?>[];
    Future<void> add(DiffFile file, List<Uint8List?> blocks) async {
      if (!kept(file)) return;
      final told = await apartOf();
      final count = counted[file.path] ?? (added: 0, removed: 0);
      // Generated code's, and a change past [foldPastLines], are never
      // read.
      final unread =
          told.apart.contains(file.path) ||
          count.added + count.removed > foldPastLines;
      final path = source.pathOf(file.path);
      final by = changersOf?.call(file.path, file.from) ?? const <String>{};
      touching[path] = [
        for (final sha in by)
          if (indexOf.containsKey(sha)) sha,
      ]..sort((a, b) => indexOf[a]!.compareTo(indexOf[b]!));
      part.files.add(file);
      for (final block in blocks) {
        part.blocks.add(unread ? null : block);
        part.bytes += unread ? 0 : block?.length ?? 0;
      }
      if (counted[file.path] case final count?) part.counted[file.path] = count;
      if (told.apart.contains(file.path)) part.apart.add(file.path);
      if (source.uncommitted case final uncommitted?
          when touching[path]!.contains(uncommitted)) {
        part.uncommitted.add(file.path);
      }
      if (part.bytes >= _listPartMost) await send();
    }

    try {
      await _git.listedPatch(
        folder,
        source.base,
        source.at,
        fileMost: foldPastBytes,
        stop: stop.future,
        onListed: (files, counts) {
          listed = files;
          counted = counts;
          apartRead =
              _apartIn(
                folder,
                base: source.base,
                at: source.at,
                paths: [
                  for (final file in files)
                    if (kept(file)) file.path,
                ],
                // Every file the whole diff lists switches its adapters
                // on, a removed schema's too.
                others: [
                  for (final file in files)
                    if (kept(file)) ?file.from,
                ],
              ).then(
                (told) => (told: told, failed: null),
                onError: (Object error, StackTrace stack) =>
                    (told: null, failed: (error, stack)),
              );
        },
        onBlocks: (blocks) async {
          for (final block in blocks) {
            if (fileAt >= listed.length) break;
            blocksOf.add(block);
            final file = listed[fileAt];
            if (blocksOf.length < (file.status == 'T' ? 2 : 1)) continue;
            fileAt++;
            final taken = [...blocksOf];
            blocksOf.clear();
            await add(file, taken);
          }
        },
      );
      // Those whose patch git gave none of.
      for (; fileAt < listed.length; fileAt++) {
        await add(listed[fileAt], [...blocksOf]);
        blocksOf.clear();
      }
      await send();
    } on ReviewGitStopped {
      // Stopped by a worker's failure, which is the list's, below.
      if (failed == null) rethrow;
    }
    final listedParts = await Future.wait(reads);
    if (failed case (final error, final stack)?) {
      Error.throwWithStackTrace(error, stack);
    }
    final told = await apartOf();
    final listedFiles = <ReviewFile>[];
    final same = <String, String>{};
    final pathOf = <String, String>{};
    for (final (:entries, same: kept) in listedParts.nonNulls) {
      same.addAll(kept);
      for (final (:file, :alike) in entries) {
        var listedFile = file;
        if (alike != null) {
          // Its changes alike, their ids take its lines at its end.
          final path = source.pathOf(alike.path);
          final withLines = _reviewFileOf(
            source,
            alike,
            ids: await _changeIdsIn(source, alike),
            blame: null,
            commits: order,
            touching: touching[path]!,
            folded: null,
            generated: told.apart.contains(alike.path),
            uncommitted:
                source.uncommitted != null &&
                touching[path]!.contains(source.uncommitted),
          );
          same.addAll(sameChangesIn([withLines]));
          listedFile = withLines.copyWith(
            changes: [
              for (final change in withLines.changes)
                change.copyWith(lines: const [], commits: const []),
            ],
          );
        }
        for (final change in listedFile!.changes) {
          pathOf[change.id] = listedFile.path;
        }
        listedFiles.add(listedFile);
      }
    }
    return (
      files: listedFiles,
      same: same,
      pathOf: pathOf,
      touching: touching,
      generated: told.generated,
      leftOut: leftOut,
    );
  }

  /// How many workers read review files' lines at once ([_listIn]), as
  /// many as blames run.
  static const _listsAtOnce = 4;

  /// About how many bytes of patch a worker of [_listIn] takes: a small
  /// review's are read by one, a large one's by many, each one's lines
  /// held by one worker at a time.
  static const _listPartMost = 4 << 20;

  /// [part], read by a worker of its own ([_listPart]). A static's, so the
  /// worker takes [part] alone.
  static Future<_PartListed> _listOff(_ListPart part) =>
      Isolate.run(() => _listPart(part));

  /// [part]'s files, as a worker of [_listIn] reads them, in order: each
  /// with its changes, none of their lines nor their commits, by their
  /// ids, and the lines each adds and removes, or one whose two changes are
  /// alike with its diff instead, its lines kept, as its ids take its lines
  /// at its end, which git reads on the main isolate; and what each change
  /// changes, by its id ([sameChangeOfDiff]). Each file's lines are read
  /// from its blocks as it's reached, and gone once it's past
  /// ([diffFilesOf]).
  static _PartListed _listPart(_ListPart part) {
    final source = part.source;
    ({int added, int removed}) countOf(DiffFile file) =>
        part.counted[file.path] ?? (added: 0, removed: 0);
    // Generated code's, and a change past [foldPastLines], are never read.
    bool unreadAt(DiffFile file) =>
        part.apart.contains(file.path) ||
        countOf(file).added + countOf(file).removed > foldPastLines;
    final entries = <({ReviewFile? file, DiffFile? alike})>[];
    final same = <String, String>{};
    for (final file in diffFilesOf(
      part.files,
      part.blocks,
      read: (file) => !unreadAt(file),
    )) {
      // Its patch past [foldPastBytes], cut as it was read, comes folded
      // too.
      final folded = unreadAt(file) || file.cut;
      final path = source.pathOf(file.path);
      final ids = changeIdsUnlessAlike(
        DiffFile(
          status: file.status,
          path: path,
          from: file.from == null ? null : source.pathOf(file.from!),
          oldBlob: file.oldBlob,
          newBlob: file.newBlob,
          binary: file.binary,
          hunks: file.hunks,
        ),
      );
      if (ids == null) {
        entries.add((file: null, alike: file));
        continue;
      }
      entries.add((
        file: _reviewFileOf(
          source,
          file,
          ids: ids,
          blame: null,
          commits: const [],
          touching: const [],
          folded: folded ? countOf(file) : null,
          generated: part.apart.contains(file.path),
          uncommitted: part.uncommitted.contains(file.path),
          lines: false,
        ),
        alike: null,
      ));
      for (final (at, hunk) in file.hunks.indexed) {
        if (sameChangeOfDiff(path, hunk.lines) case final key?) {
          same[ids[at]] = key;
        }
      }
    }
    return (entries: entries, same: same);
  }

  /// The commits of [reads], each a part of a review read from its
  /// source ([_computeIn]), with the units of Ruddr's team that landed
  /// them (S199), asked once for all of the parts (S597), and your email,
  /// which tells a land you made (S374): read once in each repository one
  /// of whose commits landed, all at once, [batch] at a time, as the parts
  /// are read.
  Future<List<List<ReviewCommit>>> _withLanded(
    List<
      ({_Source source, List<ReviewCommit> commits, Map<String, String> emails})
    >
    reads,
    Pool batch,
  ) async {
    // A read that keeps all its parts asks nothing (S605).
    if (reads.isEmpty) return const [];
    final landed =
        await _decisions.teamUnits?.landedIn({
          for (final read in reads)
            for (final commit in read.commits)
              if (!commit.uncommitted) commit.sha,
        }) ??
        const <String, List<({TeamUnit unit, String patch})>>{};
    if (landed.isEmpty) return [for (final read in reads) read.commits];
    final folders = {
      for (final read in reads)
        if (read.commits.any((commit) => landed.containsKey(commit.sha)))
          read.source.yours,
    }.toList();
    // All at once, each failure the read's, as one that fails first is
    // never left with nothing listening.
    final emails = await Future.wait([
      for (final folder in folders)
        batch.withResource(() => _git.userEmail(folder)),
    ]);
    final yours = {
      for (final (index, folder) in folders.indexed) folder: emails[index],
    };
    return [
      for (final read in reads)
        [
          for (final commit in read.commits)
            switch (landed[commit.sha]) {
              final units? when units.isNotEmpty => commit.copyWith(
                landed: [
                  for (final (:unit, patch: _) in units)
                    reviewLandedOf(
                      unit,
                      email: read.emails[commit.sha],
                      you: yours[read.source.yours],
                    ),
                ],
              ),
              _ => commit,
            },
        ],
    ];
  }

  /// [read], [source]'s part of a review read now ([_computeIn]), as the
  /// review keeps it (S605; [_Part]): its [commits], with the units of
  /// Ruddr's team that landed them ([_withLanded]); what each of its
  /// changes changes, by which its same changes are told over all the
  /// review's parts (S201); and its files' changes, with none of their
  /// lines nor their commits, which are read for each file alone as it's
  /// asked (S606).
  _Part _partOf(
    _Source source,
    _PartRead read,
    List<ReviewCommit> commits,
  ) => (
    source: source,
    files: read.files,
    same: read.same,
    commits: commits,
    pathOf: read.pathOf,
    childOf: read.childOf,
    generated: read.generated,
    touching: read.touching,
    order: read.order,
  );

  /// Whether a part read from [was] reads as one of [now] would (S605):
  /// the same folder, worktree and clone, on the same branches, between
  /// the same ends, with the same uncommitted and started; a team unit's
  /// round read again takes another head. A Seen moves none of what git
  /// reads of it, only the state, read as it's told ([_stateOf]).
  static bool _readAlike(_Source was, _Source now) =>
      was.key == now.key &&
      was.folder == now.folder &&
      was.worktree == now.worktree &&
      was.repository == now.repository &&
      was.branch == now.branch &&
      was.baseBranch == now.baseBranch &&
      was.base == now.base &&
      was.head == now.head &&
      was.uncommitted == now.uncommitted &&
      was.started == now.started &&
      was.shown == now.shown &&
      was.leftOutBase == now.leftOutBase;

  /// The commits of [changed], one `git log`'s of a range
  /// ([ReviewGit.changedIn]), that changed each file, by every name it had
  /// over the range, as blame follows a rename (S224): one read of a
  /// range's commits for a review's list and Code's Work count alike: of
  /// the file at a path in the range's folder, once renamed from another.
  static Set<String> Function(String path, String? from) _changersIn(
    ({Map<String, List<String>> touched, List<(String, String)> renamed})
    changed,
  ) {
    final namesOf = _namesOver(changed.renamed);
    return (path, from) => {
      for (final name in {...namesOf(path), if (from != null) ...namesOf(from)})
        ...?changed.touched[name],
    };
  }

  /// The names a file had over a range, by any one of them, as [renamed],
  /// the range's renames, each from a path to the one it took, link them
  /// (S224): a file renamed and renamed back has both, as blame follows it
  /// through both. A name no rename touched is its own alone.
  static Set<String> Function(String path) _namesOver(
    List<(String, String)> renamed,
  ) {
    final linked = <String, Set<String>>{};
    for (final (from, to) in renamed) {
      linked.putIfAbsent(from, () => {}).add(to);
      linked.putIfAbsent(to, () => {}).add(from);
    }
    return (path) {
      final names = {path};
      final next = [path];
      while (next.isNotEmpty) {
        for (final name in linked[next.removeLast()] ?? const <String>{}) {
          if (names.add(name)) next.add(name);
        }
      }
      return names;
    };
  }

  /// [source]'s files in review [pageId], [row] (S160; S159), as its diff
  /// lists them: a chat's work's without another chat's ([_leftOutIn]),
  /// those it left out; what its repository sets apart as generated code
  /// ([_apartIn]), and those files; those that come folded, none of their
  /// lines kept ([ReviewFile.folded]; S202), generated code's and those
  /// whose change is too long to show whole, past [foldPastLines] changed
  /// lines or [foldPastBytes] bytes of its lines' text, with the lines
  /// each adds and removes, as numstat counts them; and the others with
  /// their hunks. Neither generated code's nor a change past
  /// [foldPastLines] has its patch read, and no more than [foldPastBytes]
  /// of another's text is held as it's read ([PatchBlocks]). What [_computeIn] blames, and Code's Work
  /// counts ([_workCountOf]). With [only], a path in [source]'s folder,
  /// that file alone, by its path or the one it was renamed from, its
  /// diff as its read keeps it ([_diffReadOf]), the one its list's read
  /// kept, else read for it alone as the list reads it and kept (S410): a
  /// commit's file as History opens it, folded as its list tells it, and
  /// its generated code told by every file the whole diff lists. With [keepsFiles], each file whose diff it read is
  /// kept so: a commit's list's.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<
    ({
      List<DiffFile> files,
      Set<String> leftOut,
      GeneratedCode generated,
      List<DiffFile> apart,
      Map<String, ({int added, int removed})> folded,
    })
  >
  _diffIn(
    int pageId,
    Review row,
    _Source source, {
    String? only,
    bool keepsFiles = false,
  }) async {
    final folder = source.folder;
    final leftOut = await _leftOutOf(pageId, row, source);
    bool kept(DiffFile file) =>
        !leftOut.contains(file.path) &&
        (file.from == null || !leftOut.contains(file.from));
    // Its files first, none of their lines: a folded one's diff is read
    // only as it opens ([changes]).
    // Its files and their counts, in one read (S205).
    final whole = await _git.listed(folder, source.base, source.at);
    final all = [
      for (final file in whole.files)
        if (kept(file)) file,
    ];
    final listed = [
      for (final file in all)
        if (only == null || file.path == only || file.from == only) file,
    ];
    final (:generated, :apart) = await _apartIn(
      folder,
      base: source.base,
      at: source.at,
      paths: [for (final file in listed) file.path],
      // Every file the whole diff lists switches its adapters on, as for
      // the list, a removed schema's too.
      others: [
        for (final file in all)
          if (only == null) ?file.from else ...[file.path, ?file.from],
      ],
    );
    final counted = whole.counted;
    ({int added, int removed}) countOf(DiffFile file) =>
        counted[file.path] ?? (added: 0, removed: 0);
    // Generated code's, and a change past [foldPastLines], are never read.
    bool unreadAt(DiffFile file) =>
        apart.contains(file.path) ||
        countOf(file).added + countOf(file).removed > foldPastLines;
    final unread = [
      for (final file in listed)
        if (unreadAt(file)) file,
    ];
    _FileRead readOf(DiffFile file, {DiffFile? held}) => _diffReadOf(
      held,
      source,
      path: source.pathOf(file.path),
      from: file.from == null ? null : source.pathOf(file.from!),
    );
    // Those whose patch a kept read tells folded ([_FileRead.folded]).
    final cut = <String>{};
    // [only]'s diff: kept, as its list's read or an earlier one kept it,
    // else read as the list reads it, past [foldPastBytes] cut, so it
    // comes folded as its list tells it (S410), then kept.
    Future<DiffFile?> onlyRead(DiffFile file) async {
      final path = source.pathOf(file.path);
      if (_fileReads.asked(_fileReadKey(source, path)) case final kept?) {
        if (!kept.folded) return kept.diff;
        cut.add(file.path);
        return null;
      }
      final read = (await _git.diff(
        folder,
        source.base,
        source.at,
        paths: [
          for (final each in [file.path, ?file.from]) ':(top,literal)$each',
        ],
        fileMost: foldPastBytes,
      )).where((each) => each.path == file.path).firstOrNull;
      if (read != null && !read.cut) readOf(file, held: read);
      return read;
    }

    final read = only != null
        ? {
            for (final file in listed)
              if (!unreadAt(file)) file.path: ?await onlyRead(file),
          }
        : {
            for (final file in await _git.diff(
              folder,
              source.base,
              source.at,
              paths: unread.isEmpty
                  ? null
                  : [
                      ':/',
                      for (final file in unread)
                        for (final path in [file.path, ?file.from])
                          ':(exclude,top,literal)$path',
                    ],
              fileMost: foldPastBytes,
              // The same files as listed, with none left out.
              raw: unread.isEmpty ? whole.raw : null,
            ))
              file.path: file,
          };
    if (keepsFiles) {
      for (final file in read.values) {
        if (!file.cut) readOf(file, held: file);
      }
    }
    final folded = <String, ({int added, int removed})>{};
    final files = <DiffFile>[];
    for (final file in listed) {
      final whole = read[file.path];
      // Its patch past [foldPastBytes], cut as it was read, comes folded
      // too.
      if (unreadAt(file) || cut.contains(file.path) || (whole?.cut ?? false)) {
        folded[file.path] = countOf(file);
        files.add(file);
      } else if (whole != null) {
        files.add(whole);
      }
    }
    return (
      files: files,
      leftOut: leftOut,
      generated: generated,
      apart: [
        for (final file in listed)
          if (apart.contains(file.path)) file,
      ],
      folded: folded,
    );
  }

  /// The files of [source], review [pageId]'s, [row], that aren't its chat's
  /// ([_leftOutIn]), by their paths in its folder: only a chat's work leaves
  /// any out, another chat's written since its base was committed and those
  /// that stood there before it began, as read with its folders, when they
  /// were read at that base; none for another review's.
  Future<Set<String>> _leftOutOf(int pageId, Review row, _Source source) async {
    if (row.source != ReviewSource.branch) return const <String>{};
    final since = source.leftOutBase ?? source.base;
    final cached = _leftOut[pageId]?[source.folder];
    if (cached != null && cached.base == since) return cached.files;
    final chatId = _pages._rows[pageId]!.chatId;
    // By its folder whole, of which a commit's own changes are a part.
    final whole = [
      ...?_folders[pageId],
      ...?_away[pageId]?.values,
    ].where((it) => it.folder == source.folder && it.base == since).firstOrNull;
    return _leftOutIn(
      chatId,
      (await _decisions.withSession(
        (session) => Chat.db.findById(session, chatId),
      ))?.projectId,
      whole != null
          ? _folderEndsOf(whole)
          : (
              folder: source.folder,
              branch: source.branch,
              base: since,
              head: source.head,
              uncommitted: source.uncommitted,
            ),
      await _decisions.chatWork?.call(chatId) ?? ChatWork.none(),
    );
  }

  /// Which of [paths], changed in [folder] from [base] to [at], are
  /// generated code (S160): by the adapters the files at [at] switch on,
  /// what every repository sets apart, its `.review.yaml` there and what
  /// its `.gitattributes` there marks `linguist-generated` (S556)
  /// ([GeneratedCode]), or by the header their generator wrote in their
  /// first lines ([GeneratedCode.headed]), read at [at], or at [base] for
  /// one [at] doesn't hold ([_headedIn]). [others], as renamed files' paths
  /// at [base], switch adapters on too. A PR's row in its project's PRs view
  /// sets its files apart here too (S556), so a row's load and its review's
  /// count the same.
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<({GeneratedCode generated, Set<String> apart})> _apartIn(
    String folder, {
    required String base,
    required String at,
    required List<String> paths,
    List<String> others = const [],
  }) async {
    final held = await _git.blobsAt(folder, at);
    final generated = GeneratedCode.of(
      [...held.keys, ...paths, ...others],
      review: await _git.show(folder, at, '.review.yaml'),
      attributed: await _git.attributedGenerated(folder, at, paths),
    );
    final rest = [
      for (final path in paths)
        if (!generated.holds(path)) path,
    ];
    final gone = [
      for (final path in rest)
        if (!held.containsKey(path)) path,
    ];
    final headed = {
      ...await _headedIn(folder, at, held, rest),
      if (gone.isNotEmpty)
        ...await _headedIn(
          folder,
          base,
          await _git.blobsAt(folder, base),
          gone,
        ),
    };
    return (
      generated: generated,
      apart: {
        for (final path in paths)
          if (generated.holds(path) || headed.contains(path)) path,
      },
    );
  }

  /// Which of [paths] carry the header their generator wrote in their first
  /// lines ([GeneratedCode.headed]) in [commit], whose [blobs] they are, by
  /// their paths; none for one it doesn't hold. What a blob holds never
  /// changes, so git is asked of each once ([_headed]): a folder's new commit
  /// costs what that commit changed, never all that its branch did (S868).
  ///
  /// Throws [ReviewGitException] with what git said.
  Future<Set<String>> _headedIn(
    String folder,
    String commit,
    Map<String, String> blobs,
    List<String> paths,
  ) async {
    final carries = {
      for (final path in paths)
        if (blobs[path] case final blob?) blob: ?_headed[blob],
    };
    final asked = [
      for (final path in paths)
        if (blobs[path] case final blob? when !carries.containsKey(blob)) path,
    ];
    final found = await _git.headedAt(
      folder,
      commit,
      asked,
      pattern: GeneratedCode.headerPattern,
      within: GeneratedCode.headerLines,
    );
    for (final path in asked) {
      carries[blobs[path]!] = found.contains(path);
    }
    // The last asked stay the longest.
    carries.keys.forEach(_headed.remove);
    _headed.addAll(carries);
    while (_headed.length > _headedMost) {
      _headed.remove(_headed.keys.first);
    }
    return {
      for (final path in paths)
        if (carries[blobs[path]] ?? false) path,
    };
  }

  /// Whether each blob asked so far carries a generator's header, by its id
  /// ([_headedIn]), the least recently asked first, which go past
  /// [_headedMost], the files of a few of the largest branches.
  final _headed = <String, bool>{};
  static const _headedMost = 20000;

  /// The ids of [file]'s changes, read in [source]'s folder, by its path
  /// carrying its folder's key: the same change in two folders is two
  /// ([changeIdsOf]). Changes alike take the file's lines to tell them
  /// apart, read at its end.
  Future<List<String>> _changeIdsIn(_Source source, DiffFile file) async =>
      changeIdsOf(
        DiffFile(
          status: file.status,
          path: source.pathOf(file.path),
          from: file.from == null ? null : source.pathOf(file.from!),
          oldBlob: file.oldBlob,
          newBlob: file.newBlob,
          binary: file.binary,
          hunks: file.hunks,
        ),
        lines: hasAlikeChanges(file)
            ? _linesIn(
                await _git.show(
                      source.folder,
                      file.status == 'D' ? source.base : source.at,
                      file.path,
                    ) ??
                    '',
              )
            : null,
      );

  /// What Code's Work counts of review [pageId] (S159): its files,
  /// generated code's left out (S160), and the lines they add and remove,
  /// a folded change's as numstat counts them (S202);
  /// whether a change of theirs is left to mark, or a commit came since
  /// your review; and why it waits on you ([_waitsOf]). From the review
  /// as it was last read; else from its diffs and your marks, never blamed,
  /// as blame stays for the review's own reading, and kept nowhere.
  ///
  /// Throws [AgentException] `unavailable` when git can't read it.
  Future<_WorkCount> _workCountOf(int pageId) => _inReview(pageId, () async {
    final count = await _countNow(pageId);
    if (!_isClosed(pageId)) _cardSays.leftIs(pageId, left: count.left);
    return count;
  });

  Future<_WorkCount> _countNow(int pageId) async {
    final waits = await _waitsOf(_pages._rows[pageId]!);
    var files = 0;
    var added = 0;
    var removed = 0;
    // A file by the lines it adds and removes: a folded file's one change,
    // which holds none of its lines, and any file of the review's list
    // (S224).
    void countLines(({int added, int removed}) counted) {
      files++;
      added += counted.added;
      removed += counted.removed;
    }

    // A closed review keeps its threads, not its code (S291, review/p7
    // A): nothing left to mark, only why it waits on you, and the files and
    // lines it had as it closed (review-card/p1 A), none for one that closed
    // before they were kept.
    if (_isClosed(pageId)) {
      final size = _rows[pageId]!.card?.size;
      return (
        files: size?.files ?? 0,
        added: size?.added ?? 0,
        removed: size?.removed ?? 0,
        left: false,
        leftIn: const <String>{},
        waits: waits,
      );
    }
    if (_read[pageId] case final read?) {
      final size = _sizeOf(read.view.files);
      final state = await _stateOf(pageId);
      return (
        files: size.files,
        added: size.added,
        removed: size.removed,
        left: _isLeft(state),
        leftIn: {
          for (final file in state.files)
            if (file.group == ReviewGroup.toReview) file.key.split('/').first,
          for (final commit in state.since) commit.split('@').first,
        },
        waits: waits,
      );
    }
    final row = _rows[pageId]!;
    final marked = {
      for (final mark in await _decisions.withSession(
        (session) =>
            ReviewMark.db.find(session, where: (t) => t.pageId.equals(pageId)),
      ))
        mark.change,
    };
    // Each of a team's units is told apart (S1027).
    final isTeams = row.source == ReviewSource.team;
    final leftIn = <String>{};
    try {
      for (final source in _sourcesOf(pageId)) {
        if (!source.shown) continue;
        // Its list as the review's read reads it, off the main isolate,
        // keeping none of its lines (S606).
        final listed = await _listIn(pageId, row, source);
        for (final file in listed.files) {
          if (file.generated) continue;
          countLines((
            added: file.changes.fold(0, (all, change) => all + change.added),
            removed: file.changes.fold(
              0,
              (all, change) => all + change.removed,
            ),
          ));
          if (file.changes.any((change) => !marked.contains(change.id))) {
            leftIn.add(source.key);
          }
        }
        final seen = _sourceNow(pageId, source.key)?.seenHead;
        if (seen == null ||
            (isTeams ? leftIn.contains(source.key) : leftIn.isNotEmpty)) {
          continue;
        }
        var shas = [
          for (final commit in await _git.commits(
            source.folder,
            source.base,
            source.head,
          ))
            commit.sha,
          ?source.uncommitted,
        ];
        // Where another chat's files are left out, so are the commits
        // that changed none of its own.
        if (listed.leftOut.isNotEmpty) {
          // By the same read of the range as its review's (S224).
          final changersOf = _changersIn(
            await _git.changedIn(source.folder, source.range),
          );
          final own = {
            for (final file in listed.files)
              ...changersOf(
                _localIn(source, file.path),
                switch (file.from) {
                  final from? => _localIn(source, from),
                  null => null,
                },
              ),
          };
          shas = [
            for (final sha in shas)
              if (own.contains(sha)) sha,
          ];
        }
        if ((await _git.notIn(source.folder, seen, shas)).isNotEmpty) {
          leftIn.add(source.key);
        }
      }
    } on ReviewGitException catch (error) {
      throw refusal(
        AgentErrorKind.unavailable,
        'the review can\'t be read: $error',
        says: 'This review\'s code couldn\'t be read. Try again.',
      );
    }
    return (
      files: files,
      added: added,
      removed: removed,
      left: leftIn.isNotEmpty,
      leftIn: leftIn,
      waits: waits,
    );
  }

  /// Whether anything of a review that stands as [state] is left to review: a
  /// change you haven't marked, or a commit since your review.
  static bool _isLeft(ReviewState state) =>
      state.since.isNotEmpty ||
      state.files.any((file) => file.group == ReviewGroup.toReview);

  /// Each line [file], a diff's with hunks, adds or removes as commit
  /// [sha]'s, as [_blameOf] gives them, with no blame: a commit's own diff
  /// ([commitDiff]), or a file it alone changed ([_writerOf]).
  static _Blamed _writtenBy(String sha, DiffFile file) => (
    added: {
      for (final hunk in file.hunks)
        for (final line in hunk.lines)
          if (line.kind == ReviewLineKind.added) line.newLine!: sha,
    },
    removed: {
      for (final hunk in file.hunks)
        for (final line in hunk.lines)
          if (line.kind == ReviewLineKind.removed) line.oldLine!: sha,
    },
    refused: false,
  );

  /// Which of [shas] wrote [file]'s lines over [range], [file] a diff's
  /// with hunks: its added lines' by their numbers at the head, by blame;
  /// its removed lines' by their numbers at the base, the commit after the
  /// last each was in, by blame in reverse; and whether git refused either
  /// blame, whose lines then have none ([_Blamed]).
  Future<_Blamed> _blameOf(
    String folder,
    String range,
    DiffFile file,
    Set<String> shas,
    Map<String, String> childOf,
  ) async {
    bool has(ReviewLineKind kind) =>
        file.hunks.any((hunk) => hunk.lines.any((line) => line.kind == kind));
    var refused = false;
    final added = <int, String>{};
    if (has(ReviewLineKind.added)) {
      final blamed = await _git.blameOf(folder, file.path, at: range);
      if (blamed == null) refused = true;
      for (final MapEntry(key: line, value: sha)
          in (blamed?.lines ?? const <int, String>{}).entries) {
        if (shas.contains(sha)) added[line] = sha;
      }
    }
    final removed = <int, String>{};
    if (has(ReviewLineKind.removed)) {
      final blamed = await _git.blameOf(
        folder,
        file.from ?? file.path,
        at: range,
        reverse: true,
      );
      if (blamed == null) refused = true;
      for (final MapEntry(key: line, value: last)
          in (blamed?.lines ?? const <int, String>{}).entries) {
        if (childOf[last] case final child? when shas.contains(child)) {
          removed[line] = child;
        }
      }
    }
    return (added: added, removed: removed, refused: refused);
  }

  /// Review [pageId]'s state now: your marks on its changes at its head,
  /// the commits since your review, where its notes' lines stand now and
  /// which changed since their commits, and each file's and commit's
  /// group, generated code apart and left out of a commit's count (S160);
  /// a chat's work's per folder (S130), its commits by their keys.
  ///
  /// It reads nothing of git beyond its listing and the commits since your
  /// Seen (S224; review-open/p1 A, the list first, the rest after), and
  /// starts no read: what its notes need of git, the commits a waiting
  /// note is on and where a note's lines stand now, is taken as read
  /// before, from the notes' record. What isn't is read once it's told
  /// ([_readNotes]); until then a note stands as its thread puts it, one
  /// written on an older commit in no place.
  ///
  /// Which of its commits GitHub lacks ([_OnGitHub]) is counted for a device
  /// alone: one that views it, or one it [opens] for.
  Future<ReviewState> _stateOf(int pageId, {bool opens = false}) async {
    final read = _read[pageId]!;
    final kept = await _decisions.withSession(
      (session) =>
          ReviewMark.db.find(session, where: (t) => t.pageId.equals(pageId)),
    );
    final marked = {
      for (final mark in kept)
        if (read.pathOf.containsKey(mark.change)) mark.change,
    };
    // The parts of changes marked through a test call's mark (S518), those
    // not marked whole.
    final parts = [
      for (final part in await _decisions.withSession(
        (session) => ReviewPartMark.db.find(
          session,
          where: (t) => t.pageId.equals(pageId),
          orderBy: (t) => t.id,
        ),
      ))
        if (read.pathOf.containsKey(part.change) &&
            !marked.contains(part.change))
          '${part.change}@${part.rows}',
    ];
    final (:notes, :findings, :waiting, :waitingFiles) = await _notesNow(
      pageId,
    );
    final waitingOn = <String>{
      for (final note in waiting) ...?await _commitsOfNote(pageId, note),
    };
    // A finding's too, as its unit's next round moves its lines (S131).
    final lined = [...notes, ...findings];
    final placed = _placesOf(pageId, lined);
    final fileOf = {for (final note in lined) note.id: note.file};
    final since = <String>[];
    // Where your last review stood on each folder's line (S200).
    final stood = <ReviewSeen>[];
    for (final source in read.sources) {
      final now = _sourceNow(pageId, source.key);
      final seen = now?.seenHead;
      if (seen == null) continue;
      final shas = [
        for (final commit in read.view.commits)
          if (commit.folder == source.key) commit.sha,
      ];
      final later = await _git.notIn(source.folder, seen, shas);
      for (final sha in later) {
        since.add(source.commitKey(sha));
      }
      final replaced = {
        for (final push in read.view.pushes ?? const <ReviewPushView>[])
          if (push.folder == source.key)
            for (final commit in push.replaced) commit.sha,
      };
      stood.add(
        ReviewSeen(
          folder: source.key,
          head: seen,
          after: shas.contains(seen) || replaced.contains(seen)
              ? seen
              : shas.where((sha) => !later.contains(sha)).lastOrNull,
          // Its own time (S459), the review's standing for one seen before.
          at: now?.seenAt,
        ),
      );
    }
    final generated = _generatedIn(read);
    List<String> countedOf(List<String> changes) =>
        _countedOf(changes, generated);
    ReviewGroup groupOf(List<String> changes, bool waits) => _groupOf(
      changes,
      waits: waits,
      marked: marked,
      generated: generated,
    );
    // Where a commit whose lens isn't read stands from the list's first
    // moment (S224): as the review last read it reviewed whole, or of
    // generated code alone by the files it changed.
    final recorded = {
      for (final kept in await _decisions.withSession(
        (session) => ReviewedCommit.db.find(
          session,
          where: (t) => t.pageId.equals(pageId),
        ),
      ))
        kept.commit,
    };
    final generatedFiles = {
      for (final file in read.view.files)
        if (file.generated) file.path,
    };
    ReviewGroup unreadGroupOf(ReviewCommit commit, bool waits) {
      if (waits) return ReviewGroup.waitingOnYou;
      if (recorded.contains(commit.key ?? commit.sha)) {
        return ReviewGroup.reviewed;
      }
      if (commit.files.isNotEmpty &&
          commit.files.every(generatedFiles.contains)) {
        return ReviewGroup.generated;
      }
      return ReviewGroup.toReview;
    }

    // The bases exported now, by their folders' commit keys, from the disk
    // (S161, rule A).
    final resolvedBases = [
      for (final source in read.sources)
        if (_baseExported(pageId, source)) source.commitKey(source.base),
    ];
    final first = read.sources.firstOrNull;
    final state = ReviewState(
      pageId: pageId,
      resolvedBases: resolvedBases,
      head: first?.at ?? _rows[pageId]!.head,
      seenHead: first == null
          ? _rows[pageId]!.seenHead
          : _sourceNow(pageId, first.key)?.seenHead,
      seenAt: _rows[pageId]!.seenAt,
      seen: stood,
      box: _rows[pageId]!.box,
      ask: _rows[pageId]!.ask,
      gitHubSeenAt: _gitHubSeenIn(_rows[pageId]!),
      marked: [
        for (final file in read.view.files)
          for (final change in file.changes)
            if (marked.contains(change.id)) change.id,
      ],
      parts: parts,
      since: since,
      notOnGitHub: opens || _viewers.containsKey(pageId)
          ? await _onGitHub.lackedIn(pageId, read)
          : null,
      files: [
        for (final file in read.view.files)
          if ([for (final change in file.changes) change.id] case final changes)
            ReviewRow(
              key: file.path,
              // A generated file stands apart whatever its marks or notes.
              group: file.generated
                  ? ReviewGroup.generated
                  : groupOf(
                      changes,
                      waitingFiles.contains(file.path) ||
                          waitingFiles.contains(file.from),
                    ),
              changes: changes.length,
              marked: changes.where(marked.contains).length,
            ),
      ],
      // A commit's counted once its lens is read (S224): until then, none.
      commits: [
        for (final commit in read.view.commits)
          if (commit.key ?? commit.sha case final key)
            if (read.lenses[key] case final lens?)
              ReviewRow(
                key: key,
                group: groupOf(lens, waitingOn.contains(key)),
                changes: countedOf(lens).length,
                marked: countedOf(lens).where(marked.contains).length,
              )
            else
              ReviewRow(
                key: key,
                group: unreadGroupOf(commit, waitingOn.contains(key)),
              ),
      ],
      // As an app before S284 reads them: outdated, or carried to another
      // file, which it can't follow.
      changed: [
        for (final lines in placed)
          if (lines.path case final path
              when path == null ||
                  fileLinesOf(path)?.path != fileOf[lines.note])
            lines.note,
      ],
      lines: placed,
    );
    if (!_isClosed(pageId)) _cardSays.leftIs(pageId, left: _isLeft(state));
    return state;
  }

  /// Review [pageId]'s notes on lines, its findings, and those of its
  /// notes that wait on you: unread, its agent's word their last; and the
  /// files that hold a note that waits so, one in GitHub's thread too (A717).
  Future<
    ({
      List<_LinesNote> notes,
      List<_LinesNote> findings,
      List<_LinesNote> waiting,
      Set<String> waitingFiles,
    })
  >
  _notesNow(int pageId) async {
    final page = _pages._rows[pageId]!;
    final thread = await _pages._threadOf(page);
    final notes = _notesIn(thread);
    final unread = PageService._unreadIn(thread, page).toSet();
    final stands = standsIn(thread);
    bool waits(String note) =>
        unread.contains(note) && (stands[note]?.agentsLast ?? false);
    final waiting = [
      for (final note in notes)
        if (waits(note.id)) note,
    ];
    return (
      notes: notes,
      findings: _notesIn(thread, kinds: const {'finding'}),
      waiting: waiting,
      waitingFiles: {
        for (final note in waiting) note.file,
        for (final note in _notesOnGitHubIn(thread))
          if (waits(note.id)) note.file,
      },
    );
  }

  /// Reads what review [pageId]'s notes need of git that no record holds
  /// (S224, team/p24 A; review-open/p1 A, the list first, the rest after),
  /// once its state was sent, as [get]'s snapshot or as [_tell] tells it,
  /// and only while a device follows it: the commits a waiting note's
  /// lines are on, and where a note's or a finding's lines written on an
  /// older commit stand now (S284).
  ///
  /// Its read and its folders are taken as it's called, as its state was
  /// told from them, and each note's read runs over them alone: its range,
  /// its commits and its record's key, never what a later head holds. Each
  /// is its own read ([_noteReads]; SPEC §12.5), for its folder at the base
  /// and head taken: one whose folder moved, or that a newer read of its
  /// note replaced, starts no more git and lands none, and the git it runs
  /// then is stopped (S229; [KeyedRead.whenDropped]). The review's reads
  /// run one after another, outside its turn; those begun together land in
  /// its turn, into its record, and its state is told once for them, as a
  /// lens's read is.
  void _readNotes(int pageId) {
    final read = _read[pageId];
    // A closed review's notes are read of nothing but its thread (S291).
    if (_closed ||
        read == null ||
        !_viewers.containsKey(pageId) ||
        _isClosed(pageId)) {
      return;
    }
    final sources = _sourcesOf(pageId);
    unawaited(
      _notesRead
          .run(pageId, () => _readNotesOver(pageId, read, sources))
          .catchError((Object error) {
            _decisions._log('review $pageId: its notes\' reads failed: $error');
          }),
    );
  }

  /// Reads review [pageId]'s notes as [_readNotes] does, over [read] and
  /// [sources], its read and its folders as its state was told.
  Future<void> _readNotesOver(
    int pageId,
    _ReadReview read,
    List<_Source> sources,
  ) async {
    final (:notes, :findings, :waiting, waitingFiles: _) = await _notesNow(
      pageId,
    );
    final waits = {for (final note in waiting) note.id};
    final recorded = await _noteCommitsOf(pageId);
    final carried = _carried[pageId] ?? const <String, _Carried>{};
    final begun = <KeyedRead<(int, String, String), _Ends?>>[];
    final found = <(KeyedRead<(int, String, String), _Ends?>, _NoteRead)>[];
    try {
      for (final note in [...notes, ...findings]) {
        final placed = _sourceIn(sources, note.file);
        if (placed == null) continue;
        final (:source, :local) = placed;
        final lines = _linesKey(source, local, note);
        final since = _carriedKey(source, note);
        final readsCommits =
            waits.contains(note.id) && !recorded.containsKey(lines);
        final readsCarried = since != null && !carried.containsKey(since);
        if (!readsCommits && !readsCarried) continue;
        final reading = _noteReads.begin(
          (pageId, source.key, note.id),
          at: (base: source.base, head: source.at),
          newest: true,
        );
        begun.add(reading);
        try {
          if (await _readNote(
                pageId,
                read,
                source,
                local,
                note,
                reading,
                lines: readsCommits ? lines : null,
                since: readsCarried ? since : null,
              )
              case final noted?) {
            found.add((reading, noted));
          }
        } on ReviewGitStopped {
          // Dropped as its git ran: it lands none, and the next goes on.
        } on ReviewGitException catch (error) {
          _decisions._log('review $pageId: ${note.id} not read: $error');
        }
      }
      if (found.isEmpty) return;
      await _inReview(pageId, () async {
        final landed = [
          for (final (reading, noted) in found)
            if (reading.lands) noted,
        ];
        if (_closed || landed.isEmpty) return;
        await _keepNotesRead(pageId, landed);
        _tell(
          pageId,
          ReviewEvent(
            kind: ReviewEventKind.state,
            state: await _stateOf(pageId),
          ),
        );
      });
    } finally {
      for (final reading in begun) {
        reading.end();
      }
    }
  }

  /// What [note] of review [pageId] needs of git, read over [read] and
  /// [source], its folder there, where [local] is its file, for [reading]:
  /// with [lines], its record's key, the commits its lines are on; with
  /// [since], where they stand now (S284). Null once [reading]
  /// lands no more: it starts no more git, and the git it runs as it's
  /// dropped is stopped ([KeyedRead.whenDropped]; S229).
  ///
  /// Its commits are those of its folder that wrote its lines, as they
  /// were at its commit, by blame over its folder's commits to it; for a
  /// note at its folder's base, on lines the review removed, the commits
  /// that removed them, the one after the last each line was in, by blame
  /// in reverse from the base to the head. A note at an older base, which
  /// the base holds since it moved, is on lines the review removed too,
  /// found the same way from its own commit (L147). Each blames the note's
  /// lines alone, never its whole file.
  ///
  /// Its lines are carried to its folder's head by the diff from its
  /// commit to there, of its file, a rename followed ([_linesOn]): their
  /// numbers moved by what changed above them, or outdated when a change
  /// touches them or the file goes. A note at an older base is carried to
  /// the base, as the base's side is what it's on (L147).
  ///
  /// Throws [ReviewGitException] when git can't read its file, and
  /// [ReviewGitStopped] once its git was stopped.
  Future<_NoteRead?> _readNote(
    int pageId,
    _ReadReview read,
    _Source source,
    String local,
    _LinesNote note,
    KeyedRead<(int, String, String), _Ends?> reading, {
    String? lines,
    String? since,
  }) async {
    // What stops its git, its read dropped.
    final stop = reading.whenDropped;
    bool? older;
    Future<bool> atOlderBase() async {
      if (note.address == source.base) return false;
      return older ??=
          _olderBases[pageId]?[_olderKey(source, note)] ??
          (await _git.notIn(source.folder, source.base, [
            note.address,
          ], stop: stop)).isEmpty;
    }

    List<String>? commits;
    if (lines != null) {
      if (!reading.lands) return null;
      // On lines at the base's side, its own or an older one's, the
      // commits that removed them, from its commit to the head.
      final removed = note.address == source.base || await atOlderBase();
      if (!reading.lands) return null;
      final blamed = await _git.blame(
        source.folder,
        removed
            ? '${note.address}..${source.at}'
            : '${source.base}..${note.address}',
        local,
        reverse: removed,
        lines: (first: note.first, last: note.last),
        stop: stop,
      );
      final childOf = read.childOf[source.key] ?? const <String, String>{};
      commits = [
        for (final commit in read.view.commits)
          if (commit.folder == source.key &&
              blamed.values.any(
                (sha) =>
                    removed ? childOf[sha] == commit.sha : sha == commit.sha,
              ))
            commit.sha,
      ];
    }
    _Carried? carried;
    if (since != null) {
      if (!reading.lands) return null;
      final base = await atOlderBase();
      if (!reading.lands) return null;
      final now = await _linesOn(
        source,
        local,
        note,
        base ? source.base : source.at,
        stop: stop,
      );
      carried = (
        path: switch (now) {
          null => null,
          (:final file, :final first, :final last) => _pathOfLines(
            source.pathOf(file),
            first,
            last,
          ),
        },
        side: base ? ReviewSide.base : ReviewSide.head,
      );
    }
    return (
      note: note,
      source: source,
      older: older,
      lines: lines,
      commits: commits,
      since: since,
      carried: carried,
    );
  }

  /// Keeps what review [pageId]'s notes' reads [landed] found, in its turn,
  /// its folders still where they were read: the commits each note's lines
  /// are on in its record ([ReviewNoteCommits]), where they stand now,
  /// and whether its commit is one an older base was at, each by
  /// what it was read over.
  Future<void> _keepNotesRead(int pageId, List<_NoteRead> landed) async {
    final rows = [
      for (final read in landed)
        if ((read.lines, read.commits) case (final lines?, final commits?))
          ReviewNoteCommits(pageId: pageId, lines: lines, commits: commits),
    ];
    if (rows.isNotEmpty) {
      await _decisions.withSession(
        (session) =>
            ReviewNoteCommits.db.insert(session, rows, ignoreConflicts: true),
      );
    }
    final recorded = await _noteCommitsOf(pageId);
    final carried = _carried[pageId] ??= {};
    final older = _olderBases[pageId] ??= {};
    for (final read in landed) {
      if ((read.lines, read.commits) case (final lines?, final commits?)) {
        recorded[lines] = commits;
      }
      if ((read.since, read.carried) case (final since?, final now?)) {
        carried[since] = now;
      }
      if (read.older case final value?) {
        older[_olderKey(read.source, read.note)] = value;
      }
    }
  }

  /// The ids of [read]'s changes of generated code, which no count holds
  /// (S160).
  static Set<String> _generatedIn(_ReadReview read) => {
    for (final file in read.view.files)
      if (file.generated)
        for (final change in file.changes) change.id,
  };

  /// [changes], a commit's, outside generated code, [generated]'s ids.
  static List<String> _countedOf(
    List<String> changes,
    Set<String> generated,
  ) => [
    for (final change in changes)
      if (!generated.contains(change)) change,
  ];

  /// The group of a file's or a read commit's [changes] in its review's
  /// list, by your [marked] changes: Waiting on you while a note of yours
  /// on it [waits], else To review while a change of its outside
  /// [generated] code isn't marked, else Reviewed. One of generated code
  /// alone stands apart until each of its changes is marked: you never
  /// looked at it.
  static ReviewGroup _groupOf(
    List<String> changes, {
    required bool waits,
    required Set<String> marked,
    required Set<String> generated,
  }) {
    if (waits) return ReviewGroup.waitingOnYou;
    final counted = _countedOf(changes, generated);
    if (counted.isEmpty && changes.isNotEmpty) {
      return changes.every(marked.contains)
          ? ReviewGroup.reviewed
          : ReviewGroup.generated;
    }
    return counted.any((change) => !marked.contains(change))
        ? ReviewGroup.toReview
        : ReviewGroup.reviewed;
  }

  /// Writes review [pageId]'s record of the commits it read reviewed whole
  /// ([ReviewedCommit]; S224), from [read], its read now, and your marks:
  /// each commit whose lens is read joins it once each change it counts is
  /// marked, and leaves it otherwise. One whose lens isn't read stays as it
  /// was, till its lens's read tells it again, unless it's of [unmarked],
  /// by their keys: it wrote a change whose mark was taken back.
  Future<void> _keepReviewed(
    int pageId,
    _ReadReview read, {
    Set<String> unmarked = const {},
  }) => _decisions.withSession((session) async {
    final marked = {
      for (final mark in await ReviewMark.db.find(
        session,
        where: (t) => t.pageId.equals(pageId),
      ))
        mark.change,
    };
    final kept = {
      for (final row in await ReviewedCommit.db.find(
        session,
        where: (t) => t.pageId.equals(pageId),
      ))
        row.commit,
    };
    final generated = _generatedIn(read);
    final whole = <String>{};
    final not = <String>{};
    for (final commit in read.view.commits) {
      final key = commit.key ?? commit.sha;
      if (read.lenses[key] case final lens?) {
        (_groupOf(lens, waits: false, marked: marked, generated: generated) ==
                    ReviewGroup.reviewed
                ? whole
                : not)
            .add(key);
      } else if (unmarked.contains(key)) {
        not.add(key);
      }
    }
    await ReviewedCommit.db.insert(session, [
      for (final commit in whole.difference(kept))
        ReviewedCommit(pageId: pageId, commit: commit),
    ], ignoreConflicts: true);
    if (not.intersection(kept) case final gone when gone.isNotEmpty) {
      await ReviewedCommit.db.deleteWhere(
        session,
        where: (t) => t.pageId.equals(pageId) & t.commit.inSet(gone),
      );
    }
  });

  /// What review [pageId] keeps beside [read], its new read, of a head it
  /// no longer holds: your marks of changes it doesn't have, and of their
  /// parts (S518), its record of commits it doesn't hold reviewed whole
  /// ([ReviewedCommit]), and the commits its notes' lines were read on over
  /// ends none of its folders is at now ([ReviewNoteCommits]), go.
  Future<void> _keepOnly(
    int pageId,
    _ReadReview read,
  ) => _decisions.withSession((session) async {
    await ReviewMark.db.deleteWhere(
      session,
      where: (t) =>
          t.pageId.equals(pageId) & t.change.notInSet(read.pathOf.keys.toSet()),
    );
    await ReviewPartMark.db.deleteWhere(
      session,
      where: (t) =>
          t.pageId.equals(pageId) & t.change.notInSet(read.pathOf.keys.toSet()),
    );
    await ReviewedCommit.db.deleteWhere(
      session,
      where: (t) =>
          t.pageId.equals(pageId) &
          t.commit.notInSet({
            for (final commit in read.view.commits) commit.key ?? commit.sha,
          }),
    );
    // A note's lines read over its folder's base to its commit, or from its
    // commit to its folder's head ([_linesKey]).
    bool current(String lines) => read.sources.any(
      (source) =>
          lines.startsWith('${source.key}:${source.base}:') &&
          lines.contains('..${source.at}:'),
    );
    final stale = [
      for (final row in await ReviewNoteCommits.db.find(
        session,
        where: (t) => t.pageId.equals(pageId),
      ))
        if (!current(row.lines)) row.id!,
    ];
    if (stale.isNotEmpty) {
      await ReviewNoteCommits.db.deleteWhere(
        session,
        where: (t) => t.id.inSet(stale.toSet()),
      );
      _noteCommits.remove(pageId)?.ignore();
    }
  });

  /// Why the review of [page] waits on you, and since when, as its row in
  /// Code's Work and its page both say it (S130; A188): its agent asked
  /// you to look (`ruddr review open`) later than you last opened it, from
  /// its ask; else a note holds its agent's answer you haven't read, its
  /// lines in the review now or not, one on the review itself (S206), or
  /// one in a thread of GitHub's (A717), from the oldest such answer. A closed one's threads alone, as its ask
  /// was to look at code it no longer holds (S291, review/p7 A). Null while
  /// nothing waits, and for a page with no review.
  Future<_Waits?> _waitsOf(Page page) async {
    final review = _rows[page.id];
    if (review == null) return null;
    if (review.askedAt case final asked?
        when review.closed == null &&
            (review.openedAt == null || asked.isAfter(review.openedAt!))) {
      return (why: WorkWaits.ask, since: asked);
    }
    final thread = await _pages._threadOf(page);
    final unread = PageService._unreadIn(thread, page).toSet();
    final stands = standsIn(thread);
    DateTime? since;
    for (final note in [
      for (final note in _notesIn(thread)) note.id,
      ..._notesOnItselfIn(thread),
      for (final note in _notesOnGitHubIn(thread)) note.id,
    ]) {
      if (!unread.contains(note)) continue;
      if (!(stands[note]?.agentsLast ?? false)) continue;
      if (_answeredAt(thread, note) case final at?
          when since == null || at.isBefore(since)) {
        since = at;
      }
    }
    return since == null ? null : (why: WorkWaits.answer, since: since);
  }

  /// The units of the team's review of [page] that wait on you (S1027), by their
  /// names, which their files' paths start with: a note on lines of theirs holds
  /// its agent's answer you haven't read.
  Future<Set<String>> _unitsWaitingIn(Page page) async {
    final thread = await _pages._threadOf(page);
    final unread = PageService._unreadIn(thread, page).toSet();
    final stands = standsIn(thread);
    return {
      for (final note in _notesIn(thread))
        if (unread.contains(note.id) && (stands[note.id]?.agentsLast ?? false))
          note.file.split('/').first,
    };
  }

  /// Why the review of [page] waits on you, as its page says it
  /// ([_waitsOf]; A188), while Work lists a row of it
  /// ([_WorkRows._keyOfReview]): a member's review, or a dropped one, waits
  /// on no one, as Work and a chat's Code door count none.
  Future<_Waits?> _pageWaitsOf(Page page) async {
    final key = _work._keyOfReview(page.id!);
    _waitsCounted[page.id!] = key;
    return key == null ? null : await _waitsOf(page);
  }

  /// When its agent last said its word in [note]'s thread, as [thread]
  /// holds it: its reply, its draft for GitHub (S258), or its own note
  /// that starts it (S333); null for none.
  static DateTime? _answeredAt(
    List<Map<String, Object?>> thread,
    String note,
  ) {
    final gone = deletedIn(thread);
    DateTime? at;
    for (final entry in thread) {
      final said =
          (entry['kind'] == 'agentNote' && entry['id'] == note) ||
          (entry['note'] == note && PageService._agentSaid(entry));
      if (gone.contains(entry['id']) || !said) continue;
      if (entry['at'] case final String said) at = DateTime.parse(said);
    }
    return at;
  }

  /// The ids of the notes on the review itself of a review's [thread]
  /// (S206), on no lines, those you deleted aside, in its order.
  static List<String> _notesOnItselfIn(List<Map<String, Object?>> thread) {
    final gone = deletedIn(thread);
    return [
      for (final entry in thread)
        if (entry case {
          'id': final String id,
        } when PageService._onItself(entry) && !gone.contains(id))
          id,
    ];
  }

  /// Your notes in GitHub's threads (S304) of a review's [thread], each with
  /// the file its thread is on, those you deleted aside, in its order. Each
  /// is on GitHub's lines, and so names no commit of the review's.
  static List<({String id, String file})> _notesOnGitHubIn(
    List<Map<String, Object?>> thread,
  ) {
    final gone = deletedIn(thread);
    return [
      for (final entry in thread)
        if (entry case {
          'kind': 'note',
          'id': final String id,
          'path': final String path,
          'github': int _,
        } when !gone.contains(id))
          (id: id, file: fileLinesOf(path)?.path ?? path),
    ];
  }

  /// The notes on lines of a review's [thread], yours and its agent's own
  /// (S333), those you deleted aside, in its order; with [kinds]
  /// `finding`, its reviewers' findings (S131).
  static List<_LinesNote> _notesIn(
    List<Map<String, Object?>> thread, {
    Set<String> kinds = const {'note', 'agentNote'},
  }) {
    final gone = deletedIn(thread);
    return [
      for (final entry in thread)
        if (entry case {
          'kind': final String entryKind,
          'id': final String id,
          'path': final String path,
          'address': final String address,
        } when kinds.contains(entryKind) && !gone.contains(id))
          if (fileLinesOf(path) case (
            path: final file,
            :final first,
            :final last,
          ))
            (
              id: id,
              file: file,
              first: first,
              last: last,
              address: address,
            ),
    ];
  }

  /// The commits of review [pageId] that [note] is on, by their keys, as
  /// its read found them ([_readNote]) and the review's record keeps them
  /// ([ReviewNoteCommits]; S224), found by its folder's base, its commit
  /// and its folder's head with no read of git: none for a note in none of
  /// its folders, null for one not read over them yet.
  Future<Set<String>?> _commitsOfNote(int pageId, _LinesNote note) async {
    final found = _sourceFor(pageId, note.file);
    if (found == null) return const {};
    final (:source, :local) = found;
    final commits = (await _noteCommitsOf(
      pageId,
    ))[_linesKey(source, local, note)];
    if (commits == null) return null;
    return {for (final sha in commits) source.commitKey(sha)};
  }

  /// What [note]'s commits are read over in [source], its folder, where
  /// [local] is its file: its folder's base, its commit, its folder's
  /// head, its file and its lines, its record's key
  /// ([ReviewNoteCommits.lines]).
  static String _linesKey(_Source source, String local, _LinesNote note) =>
      '${source.key}:${source.base}:${note.address}..${source.at}:$local:'
      '${note.first}-${note.last}';

  /// What where [note]'s lines stand now is read over in [source], its
  /// folder: its folder's base and head; null for a note written at its
  /// head or its base, whose lines don't move.
  static String? _carriedKey(_Source source, _LinesNote note) =>
      note.address == source.at || note.address == source.base
      ? null
      : '${note.id}@${source.key}:${source.base}:${source.at}';

  /// What whether [note]'s commit is one an older base of [source], its
  /// folder, was at is read over: its folder, its commit and the base.
  static String _olderKey(_Source source, _LinesNote note) =>
      '${source.key}:${note.address}@${source.base}';

  /// Review [pageId]'s record of the commits its notes' lines are on
  /// ([ReviewNoteCommits]; S224), by what each was read over, read from its
  /// rows once, then kept as they're read.
  Future<Map<String, List<String>>> _noteCommitsOf(int pageId) =>
      _noteCommits[pageId] ??= _decisions.withSession(
        (session) async => {
          for (final row in await ReviewNoteCommits.db.find(
            session,
            where: (t) => t.pageId.equals(pageId),
          ))
            row.lines: row.commits,
        },
      );

  /// Where each of [notes] stands now (S284), as their reads found it
  /// ([_readNote]; S224), with no read of git: one written on its folder's
  /// base on the base's lines as written, one written at its head, or on
  /// what isn't committed there, on the head's; one written on another
  /// commit carried to the head, or outdated: its lines changed since, its
  /// file gone, as a change of the diff from its commit to there, of its
  /// file or where a rename moved it, finds. One at an older base, on the
  /// base's side as one at the base is, is carried to the base, by what
  /// the base changed since its commit (L147). One not read over its
  /// folder's base and head yet, and one in none of the review's folders,
  /// has no place. A closed review's are each outdated (S291).
  List<ReviewNoteLines> _placesOf(int pageId, List<_LinesNote> notes) {
    // A closed review's, each as an outdated one is (L294), its lines'
    // text as its note keeps it: it has no code to place them in (S291).
    if (_rows[pageId] case final row? when row.closed != null) {
      return [
        for (final note in notes)
          ReviewNoteLines(
            note: note.id,
            path: null,
            side: note.address == row.base ? ReviewSide.base : ReviewSide.head,
          ),
      ];
    }
    final known = _carried[pageId] ?? const <String, _Carried>{};
    ReviewNoteLines written(_LinesNote note, ReviewSide side) =>
        ReviewNoteLines(
          note: note.id,
          path: _pathOfLines(note.file, note.first, note.last),
          side: side,
        );
    return [
      for (final note in notes)
        if (_sourceFor(pageId, note.file) case (:final source, local: _))
          if (note.address == source.base)
            written(note, ReviewSide.base)
          else if (note.address == source.at)
            written(note, ReviewSide.head)
          else if (known[_carriedKey(source, note)] case final carried?)
            ReviewNoteLines(
              note: note.id,
              path: carried.path,
              side: carried.side,
            ),
    ];
  }

  /// Where [note]'s lines of [file], its path in [source]'s folder, are at
  /// [to], when the diff from its commit doesn't touch them: in [file], or
  /// in the file a rename git finds moved it to (S284), their numbers moved
  /// by what the changes above them added or took away (S258's review).
  /// Null when a change touches them, the file goes with no rename git
  /// finds, git reads it as binary or another kind of thing there, or git
  /// can't read it. Its git is ended by [stop] ([ReviewGitStopped]).
  Future<({String file, int first, int last})?> _linesOn(
    _Source source,
    String file,
    _LinesNote note,
    String to, {
    Future<void>? stop,
  }) async {
    try {
      Future<List<DiffFile>> diffOf(List<String> paths) => _git.diff(
        source.folder,
        note.address,
        to,
        paths: paths,
        context: 0,
        stop: stop,
      );
      // Its file's own record: under its path, or renamed from it, as a
      // diff of its path finds a move into a folder of its name.
      DiffFile? ownIn(List<DiffFile> files) => files
          .where((diffed) => (diffed.from ?? diffed.path) == file)
          .firstOrNull;
      var own = ownIn(await diffOf([file]));
      if (own == null) return (file: file, first: note.first, last: note.last);
      if (own.status == 'D') {
        // Gone from its path: a rename git finds over the whole diff, its
        // records alone, takes it on, then the two paths' hunks.
        final moved = (await _git.diff(
          source.folder,
          note.address,
          to,
          hunks: false,
          stop: stop,
        )).where((diffed) => diffed.status == 'R' && diffed.from == file);
        final renamed = moved.firstOrNull?.path;
        if (renamed == null) return null;
        own = ownIn(await diffOf([file, renamed]));
        if (own == null || own.status != 'R') return null;
      }
      // Its lines can't stand in a file git reads as binary now, nor in
      // one made another kind of thing, as a link.
      if (own.binary || (own.status != 'M' && own.status != 'R')) {
        return null;
      }
      var by = 0;
      for (final hunk in own.hunks) {
        // A hunk that only adds lines adds them after its old start.
        final touches = hunk.oldCount == 0
            ? hunk.oldStart >= note.first && hunk.oldStart < note.last
            : hunk.oldStart <= note.last &&
                  hunk.oldStart + hunk.oldCount - 1 >= note.first;
        if (touches) return null;
        final above = hunk.oldCount == 0
            ? hunk.oldStart < note.first
            : hunk.oldStart + hunk.oldCount - 1 < note.first;
        if (above) by += hunk.newCount - hunk.oldCount;
      }
      return (file: own.path, first: note.first + by, last: note.last + by);
    } on ReviewGitException {
      return null;
    }
  }

  /// Tells [get]'s streams of review [pageId] [event], what it is now:
  /// each read of its folders under way whose base or head moved, or whose
  /// base was exported, is dropped first, for good (S185; [_codeReads],
  /// [_endReads], [_noteReads]), though it come back to where it was
  /// before the read ends. Once a state is told, what its notes need of
  /// git that no record holds is read ([_readNotes]; S224).
  void _tell(int pageId, ReviewEvent event) {
    bool its((int, String) key) => key.$1 == pageId;
    _codeReads.changed(its);
    _endReads.changed(its);
    _noteReads.changed((key) => key.$1 == pageId);
    if (_views.isClosed) return;
    _views.add((pageId: pageId, event: event));
    if (event.state != null) _readNotes(pageId);
  }

  /// Writes [row]'s [columns] and returns it.
  Future<Review> _updated(
    Review row,
    List<Column> Function(ReviewTable t) columns,
  ) => _decisions.withSession(
    (session) => Review.db.updateRow(session, row, columns: columns),
  );

  /// Runs [work] after review [pageId]'s work before it.
  Future<T> _inReview<T>(int pageId, Future<T> Function() work) =>
      _queues.run(pageId, work);

  /// Runs [work] after the git work before it in the clone at [folder], and once
  /// no opening looks for its PR's code there or brings it in, which goes first
  /// (S911; [_asOpening]): one piece at a time waits in the clone's own line, so
  /// an opening waits for no more than the one under way.
  Future<T> _inClone<T>(String folder, Future<T> Function() work) =>
      _behind.run(folder, () async {
        while (_openings.containsKey(folder)) {
          await Future.wait([..._openings[folder]!]);
        }
        return _clones.run(folder, work);
      });

  /// Runs [work], by which an opening looks for its PR's code in the clone at
  /// [folder], and brings it in where it isn't there (S911): from its start to
  /// its end, nothing else is let into the clone ([_inClone]). Openings go
  /// beside each other, so one whose code is there waits for none.
  Future<T> _asOpening<T>(String folder, Future<T> Function() work) async {
    final ended = Completer<void>();
    final openings = (_openings[folder] ??= {})..add(ended.future);
    try {
      return await work();
    } finally {
      openings.remove(ended.future);
      if (openings.isEmpty) _openings.remove(folder);
      ended.complete();
    }
  }

  /// Where the head of [pull] leaves its base branch, in the clone at [folder],
  /// where it holds its code as GitHub names it (S911): the head, and the commit
  /// GitHub says the PR is against, which leaves the head where the base branch
  /// fetched last does. Null where it doesn't, or the two leave it apart, as
  /// once the PR was retargeted, or its base branch rewound: the fetch says
  /// which is so.
  Future<String?> _baseIn(String folder, _Pull pull) async {
    final against = pull.baseSha;
    if (against == null) return null;
    final head = pull.headSha;
    try {
      if (await _git.commitOf(folder, _headRef(pull.address)) != head) {
        return null;
      }
      final named = await _git.mergeBase(folder, against, head);
      if (named == null) return null;
      final fetched = await _git.mergeBase(
        folder,
        _baseRef(pull.address),
        head,
      );
      return fetched == named ? named : null;
    } on ReviewGitException {
      // What git can't read now, the fetch says.
      return null;
    }
  }

  /// [name] as a topic's words: lowercase letters and digits, each run of
  /// anything else one `-`, as `feature-picker-2` for `feature/Picker_2`.
  static String _slugOf(String name) {
    final slug = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return slug.isEmpty ? 'branch' : slug;
  }

  /// The PR [url] names, as GitHub's URL of it; null for no PR's URL.
  static _PullAddress? _addressOf(String url) {
    final match = _pullUrl.firstMatch(url.trim());
    if (match == null) return null;
    final (owner, repository, number) = (
      match.group(1)!,
      match.group(2)!,
      int.parse(match.group(3)!),
    );
    return (
      owner: owner,
      repository: repository,
      number: number,
      url: 'https://github.com/$owner/$repository/pull/$number',
    );
  }

  /// What names review [row] beside others (L752): its PR's repository, as
  /// its URL has it, and its number; or a local branch's repository alone
  /// ([_repositoryNameOf]). Null for a chat's work and a team's, which read
  /// several folders.
  static ({String repository, int? pull})? _namesOf(Review row) {
    if (_addressOf(row.url ?? '') case final address?) {
      return (repository: address.repository, pull: address.number);
    }
    return switch (row) {
      Review(source: ReviewSource.local, repository: final common?) => (
        repository: _repositoryNameOf(common),
        pull: null,
      ),
      _ => null,
    };
  }

  /// The folder of the server's clone of [address]'s repository.
  String _cloneOf(_PullAddress address) =>
      '${_decisions.directory}/reviews/github.com/'
      '${address.owner.toLowerCase()}/${address.repository.toLowerCase()}';

  /// The ref the clone keeps [address]'s head in.
  static String _headRef(_PullAddress address) =>
      'refs/ruddr/pull/${address.number}/head';

  /// The ref the clone keeps [address]'s base branch in.
  static String _baseRef(_PullAddress address) =>
      'refs/ruddr/pull/${address.number}/base';

  /// The PR at [address] as gh reads it: its head, its base branch and
  /// its repository's clone URL, its title, and, once it merged or closed,
  /// how and when (S291).
  ///
  /// Throws [AgentException] with what GitHub said, `invalid` for what
  /// reading it again can't change ([_PullLanes._lasting]), as a PR that
  /// isn't there, or with no GitHub; else `unavailable`, as with GitHub out
  /// of reach.
  Future<_Pull> _pullOf(_PullAddress address) async {
    final github = _decisions.github;
    if (github == null) {
      throw DecisionService._noGitHub(
        'the server reads no GitHub: a PR\'s review needs gh',
      );
    }
    // Beside it, as GitHub gives it once for the server's whole run.
    final you = _yourLogin(github);
    final asked = _acts.asks();
    try {
      final read = await github.read(
        '/repos/${address.owner}/${address.repository}/pulls/${address.number}',
      );
      final pull = read.json as Map<String, Object?>;
      final head = pull['head'] as Map<String, Object?>;
      final base = pull['base'] as Map<String, Object?>;
      final repository = base['repo'] as Map<String, Object?>;
      final author = pull['user'];
      final login = await you;
      return (
        address: address,
        headSha: head['sha'] as String,
        headRef: head['ref'] as String,
        baseRef: base['ref'] as String,
        baseSha: base['sha'] as String?,
        headBranch: _PullLanes._headBranchOf(
          '${address.owner}/${address.repository}',
          pull,
        ),
        cloneUrl: repository['clone_url'] as String,
        title: pull['title'] as String?,
        holds: switch (pull) {
          {'commits': final int commits, 'changed_files': final int files} => (
            commits: commits,
            files: files,
          ),
          _ => null,
        },
        draft: pull['draft'] == true,
        people: _PullLanes._peopleAsked(pull),
        teams: _PullLanes._teamsAsked(pull),
        closed: _acts.closeOf(
          address,
          switch (pull) {
            {'state': 'closed', 'closed_at': final String at} => (
              how: pull['merged_at'] is String || pull['merged'] == true
                  ? ReviewClose.merged
                  : ReviewClose.closed,
              at: DateTime.parse(at).toUtc(),
            ),
            _ => null,
          },
          asked: asked,
          at: pull['updated_at'] as String?,
        ),
        asked: asked,
        updatedAt: pull['updated_at'] as String?,
        changed: read.changed,
        association: pull['author_association'] as String?,
        byYou: switch (author) {
          {'login': final String who} when login != null =>
            who.toLowerCase() == login.toLowerCase(),
          _ => null,
        },
        description: (
          who: switch (author) {
            {'login': final String login} => login,
            _ => null,
          },
          avatarUrl: switch (author) {
            {'avatar_url': final String url} => url,
            _ => null,
          },
          at: switch (pull['created_at']) {
            final String at => DateTime.tryParse(at)?.toUtc(),
            _ => null,
          },
          body: pull['body'] as String?,
          url: pull['html_url'] as String?,
        ),
      );
    } on GitHubException catch (error) {
      final words = 'GitHub can\'t read ${address.url}: ${error.message}';
      throw _PullLanes._lasting(error)
          ? DecisionService._invalid(words)
          : DecisionService._unavailable(words);
    }
  }

  /// Your login on GitHub; null when it can't be read, logged.
  Future<String?> _yourLogin(GitHubClient github) async {
    try {
      return await github.login();
    } on GitHubException catch (error) {
      _decisions._log('your login on GitHub not read: ${error.message}');
      return null;
    }
  }

  /// Fetches [pull]'s head and base branch into the clone at [folder], after
  /// the work before it there, and returns the head's commit ([_fetchNow]). With
  /// [of], the review whose code it brings in as it opens, it goes before what
  /// [_inClone] lets in, and fetches nothing where the work before it brought
  /// them, as a reading of the PRs list does (S911).
  ///
  /// Throws [AgentException] as [_fetchNow] does.
  Future<String> _fetched(String folder, _Pull pull, {int? of}) => of == null
      ? _inClone(folder, () => _fetchNow(folder, pull))
      : _clones
            .run(
              folder,
              () async => await _baseIn(folder, pull) != null
                  ? pull.headSha
                  : await _fetchNow(folder, pull, of: of),
            )
            .whenComplete(() => _fetching.remove(of));

  /// Fetches [pull]'s head and base branch into the clone at [folder], made
  /// as it's first needed, and returns the head's commit, in the clone's turn.
  /// With [of], the review whose code it brings in, its devices are told git's
  /// count as it goes ([_comingOf]).
  ///
  /// Throws [AgentException] `unavailable` with what git said, as it may
  /// read them another time; `invalid` for a PR with no head.
  Future<String> _fetchNow(String folder, _Pull pull, {int? of}) async {
    try {
      await _clone.init(folder);
      await _clone.fetch(
        folder,
        pull.cloneUrl,
        [
          '+refs/pull/${pull.address.number}/head:${_headRef(pull.address)}',
          '+refs/heads/${pull.baseRef}:${_baseRef(pull.address)}',
        ],
        gh: _decisions.github?.gh ?? 'gh',
        counted: of == null
            ? null
            : (count) {
                _fetching[of] = count;
                _tellComing(of);
              },
      );
      _ClonesAtRest.neededAgain(folder);
    } on ReviewGitException catch (error) {
      throw refusal(
        AgentErrorKind.unavailable,
        '${pull.address.url} can\'t be fetched: $error',
        says: 'This pull request\'s code couldn\'t be fetched. Try again.',
      );
    }
    final head = await _git.commitOf(folder, _headRef(pull.address));
    if (head == null) {
      throw DecisionService._invalid('${pull.address.url} has no head');
    }
    return head;
  }

  /// [row]'s PR as gh reads it now, its new title kept, and its close, once
  /// it merged or closed since [row] last took one (S291;
  /// [Review.pullClosedAt]); null when GitHub can't be read, logged. [read]
  /// is what gh just read of it, when it did.
  Future<({_Pull pull, _PullClose? closed})?> _pullNow(
    Review row, [
    _Pull? read,
  ]) async {
    final _Pull pull;
    try {
      pull = read ?? await _pullOf(_addressOf(row.url!)!);
    } on AgentException catch (error) {
      _decisions._log('review ${row.pageId}: ${error.message}');
      return null;
    }
    _github.took(row.pageId, pull);
    _known.read(pull, row: row);
    final (:who, :avatarUrl, at: _, body: _, url: _) = pull.description;
    // One whose login couldn't be read now is whose it was.
    final byYou = pull.byYou ?? (who == row.author ? row.byYou : null);
    final whose =
        who != row.author ||
        pull.association != row.association ||
        byYou != row.byYou;
    if (whose || pull.title != row.title || avatarUrl != row.avatarUrl) {
      _rows[row.pageId] = await _updated(
        row.copyWith(
          title: pull.title,
          author: who,
          avatarUrl: avatarUrl,
          association: pull.association,
          byYou: byYou,
        ),
        (t) => [t.title, t.author, t.avatarUrl, t.association, t.byYou],
      );
      if (whose) _whose.moved();
      await _decisions._write(() async {
        if (_pages._rows[row.pageId] case final page?) await _pages._told(page);
      });
    }
    return (
      pull: pull,
      closed: switch (pull.closed) {
        final closed?
            when row.pullClosedAt?.isAtSameMomentAs(closed.at) != true =>
          closed,
        _ => null,
      },
    );
  }

  /// The head of [pull], [row]'s PR as gh just read it, its base branch and
  /// its base, where the head leaves that branch. Its head and base branch
  /// are fetched each time the PR changed, as a new head or a retarget does,
  /// or its base branch's tip on GitHub isn't the one fetched last, as when
  /// it took some of the PR's commits. Null when they can't be fetched, as
  /// once its branches are gone, logged.
  Future<({String head, String baseBranch, String base})?> _pullHead(
    Review row,
    _Pull pull,
  ) async {
    final address = pull.address;
    // A PR's own read leaves its base branch's moves out: its tip is read
    // too, as GitHub has it now.
    final tip = await _branchTipOf(address, pull.baseRef);
    final isTip =
        tip != null &&
        tip == await _git.commitOf(row.folder, _baseRef(address));
    final stands =
        !pull.changed &&
        pull.headSha == row.head &&
        pull.baseRef == row.baseBranch;
    final String head;
    if (stands && (tip == null || isTip) ||
        isTip &&
            await _git.commitOf(row.folder, _headRef(address)) ==
                pull.headSha) {
      // Nothing to fetch: it stands as it was, or the clone holds both as
      // GitHub names them now, as a fetch beside its opening brought them
      // (S911; [_fetchBeside]).
      head = pull.headSha;
    } else {
      try {
        head = await _fetched(row.folder, pull);
      } on AgentException catch (error) {
        _decisions._log('review ${row.pageId}: ${error.message}');
        return null;
      }
    }
    final base =
        await _git.mergeBase(row.folder, _baseRef(address), head) ?? row.base;
    return (head: head, baseBranch: pull.baseRef, base: base);
  }

  /// The commit [address]'s repository's branch [branch] is at, as gh
  /// reads it with its ETag, so an unchanged read costs none of the rate
  /// limit; null when GitHub can't be read.
  Future<String?> _branchTipOf(_PullAddress address, String branch) async {
    final github = _decisions.github;
    if (github == null) return null;
    try {
      final read = await github.read(
        '/repos/${address.owner}/${address.repository}/git/ref/heads/$branch',
      );
      return switch (read.json) {
        {'object': {'sha': final String sha}} => sha,
        _ => null,
      };
    } on GitHubException {
      return null;
    }
  }

  /// A commit in GitHub's shape, [item], as a PR's commits or a compare
  /// lists it (S374), as git's log would give it: its sha, its parents,
  /// its author's name and email, when they wrote it, and its message;
  /// null for one with no author.
  static GitCommit? gitHubCommitOf(Object? item) {
    if (item case {
      'sha': final String sha,
      'commit': {'author': final Map<String, Object?> author} && final commit,
    }) {
      final message = commit['message'];
      return (
        sha: sha,
        parents: [
          for (final parent in (item['parents'] as List? ?? const []))
            if (parent case {'sha': final String sha}) sha,
        ],
        author: '${author['name'] ?? ''}',
        email: '${author['email'] ?? ''}',
        at: DateTime.parse(author['date'] as String).toUtc(),
        subject: '${message ?? ''}'.split('\n').first,
        message: ReviewGit.messageOf('${message ?? ''}'),
      );
    }
    return null;
  }

  /// [row]'s PR's commits as gh lists them, the oldest first; null when
  /// GitHub can't be read, or its list doesn't end at [row]'s head.
  Future<List<GitCommit>?> _pullCommits(Review row) async {
    final github = _decisions.github;
    final address = _addressOf(row.url ?? '');
    if (github == null || address == null) return null;
    try {
      final pages = await github.readPages(
        '/repos/${address.owner}/${address.repository}/pulls/'
        '${address.number}/commits?per_page=100',
      );
      final commits = [
        for (final item in pages.items) ?gitHubCommitOf(item),
      ];
      return commits.isNotEmpty && commits.last.sha == row.head
          ? commits
          : null;
    } on GitHubException catch (error) {
      _decisions._log(
        'review ${row.pageId}: GitHub can\'t list its commits: '
        '${error.message}',
      );
      return null;
    }
  }
}

/// The parts of changes that run across a test file's calls that a call's
/// mark reaches (S518; [ReviewService.markTests]): those [marked], each its
/// change's id and its rows, and every part of each of their changes, by
/// the change's id, their rows outside every call among them.
typedef _TestParts = ({
  List<({String change, String rows})> marked,
  Map<String, List<String>> all,
});

/// A review as last read from git, its list (S224): what the app draws,
/// what its state reads from it, and what its files' reads take.
final class _ReadReview {
  _ReadReview({
    required this.view,
    required this.pathOf,
    required this.childOf,
    required this.sources,
    required this.generated,
    required this.touching,
    required this.blaming,
    required this.lenses,
    this.parts = const {},
  });

  final ReviewView view;

  /// Each change's file, by the change's id.
  final Map<String, String> pathOf;

  /// Each folder's first commit after each of its commits' parents, by its
  /// key: the one that removed a line, after the last commit the line was
  /// in.
  final Map<String, Map<String, String>> childOf;

  /// The folders it was read in, as they were then.
  final List<_Source> sources;

  /// What each folder's repository sets apart as generated code (S160), by
  /// the folder's key.
  final Map<String, GeneratedCode> generated;

  /// The commits that changed each file, oldest first, by its path in the
  /// review, by every name it had over the range, as `git log` lists them
  /// ([ReviewGit.changedIn]).
  final Map<String, List<String>> touching;

  /// What each folder's changes are blamed over, by its key: its commits'
  /// shas, and the same oldest first.
  final Map<String, ({Set<String> shas, List<String> order})> blaming;

  /// The lenses read ([ReviewService._lensOf]), each commit's changes, by
  /// its key: those read as asked, and those of the commits that changed
  /// none of its files, none, known with the list.
  final Map<String, List<String>> lenses;

  /// Its parts as read, by their sources' keys (S605): those a read of it
  /// again in part keeps ([ReviewService._compute]), a team's review's
  /// alone, none for another's.
  final Map<String, _Part> parts;

  /// The lenses being read, by their commits' keys.
  final lensing = <String, Future<List<String>>>{};

  /// The files of each folder that stood otherwise than at its base where
  /// a side its commits merge set out from ([ReviewService._forkedIn];
  /// S625), by its key, read once as asked.
  final forked = <String, Future<Set<String>>>{};

  /// Each test file's tests as sentences ([ReviewService._testsOf]; S518),
  /// by its path in the review, read once as asked.
  final tests = <String, Future<ReviewTestFile?>>{};

  /// Which of its commits GitHub lacks ([_OnGitHub.lackedIn]; S793), counted
  /// once as asked; null until then, and once what says so moved.
  Future<_Lacked>? lacked;
}

/// A file's read in a review (S224; [ReviewService._readOfFile]): its diff,
/// and its changes with their lines and commits, once asked.
final class _FileRead {
  _FileRead(this.diff, {required this.folded});

  /// Its diff, the list's, or a folded file's read for it; null for one
  /// git no longer gives.
  final Future<DiffFile?> diff;

  /// Whether its file is folded, as its list tells it ([ReviewFile.folded]),
  /// [diff] read whole for it alone ([ReviewService._foldedDiffOf]): one its
  /// list tells folded stays so (S410).
  final bool folded;

  /// Its changes with their lines and commits, as they're read; null until
  /// asked, and after a read that failed.
  Future<List<ReviewChange>>? changes;

  /// Whether git refused the blame [changes] were read with, once they
  /// are (S517; [ReviewService.changeCommits]): their lines then carry
  /// none of its commits.
  bool refused = false;
}

/// git's id of no blob: zeros.
final _noBlob = RegExp(r'^0+$');

/// What a read of a chat's work's folders took of it (S130): the tops of
/// the folders it worked in, and those of its repository it follows; or
/// what one of a local branch took of the worktree it's checked out in.
final class _WorkRead {
  final tops = <String>{};
  final followed = <String>{};

  /// When the chat had begun, as told then (S1001): by its row until its first
  /// session's first line is there, which moves what stood before it.
  DateTime? began;

  /// How each folder it read stood just before, by its top (S736;
  /// [ReviewGit.lookAt]): null for one that couldn't be read.
  final looks = <String, String?>{};

  /// The folder the chat started in as read, its own or not; null when
  /// it's on no branch, or in no repository.
  ReviewFolder? anchor;

  /// Each folder as read, its own or not, by its top (S200): where one
  /// that left the review, its changes all gone, stands now.
  final folders = <String, ReviewFolder>{};
}

/// A folder a review reads (S130): one of a chat's work's, or a PR's
/// clone, as it was at a read.
final class _Source {
  const _Source({
    required this.key,
    required this.folder,
    required this.branch,
    required this.baseBranch,
    required this.base,
    required this.head,
    this.worktree,
    this.uncommitted,
    this.seenHead,
    this.seenAt,
    this.started = false,
    this.shown = true,
    this.leftOutBase,
    this.repository,
  });

  /// What its files' paths start with ([ReviewFolderView.key]).
  final String key;

  /// Where git reads it: a chat's folder, or a PR's clone.
  final String folder;

  /// A local branch's repository, its common git folder (S283), for one
  /// read in the server's clone of it; null for any other.
  final String? repository;

  /// Where your Git identity is read, which tells a land you made (S374):
  /// [folder], else, for a local branch read in the server's clone, its
  /// repository, whose own `user.email` the clone doesn't have.
  String get yours => repository ?? folder;

  /// A PR's worktree at its head.
  final String? worktree;

  final String branch;
  final String baseBranch;
  final String base;

  /// The commit its branch is at.
  final String head;

  /// What isn't committed in it, over [head]; null for nothing.
  final String? uncommitted;

  final String? seenHead;

  /// When you last looked at it (S459), its own Seen's time; null where
  /// the review's stands for it ([Review.seenAt]).
  final DateTime? seenAt;

  /// Whether the chat started in it.
  final bool started;

  /// Whether the review shows it: the folder the chat started in, with
  /// none left, is read for its code alone.
  final bool shown;

  /// The base whose commit another chat's files it leaves out count from
  /// ([ReviewService._leftOutIn]), when it isn't its own [base]: a
  /// commit's own changes count them as their review does (S200).
  final String? leftOutBase;

  /// What its changes run to.
  String get at => uncommitted ?? head;

  /// The folder of its head its language servers serve.
  String get root => worktree ?? folder;

  /// What its changes run over.
  String get range => '$base..$at';

  /// [local], a path in it, as the review names it.
  String pathOf(String local) => key.isEmpty ? local : '$key/$local';

  /// The key of its commit [sha] in the review's state.
  String commitKey(String sha) => key.isEmpty ? sha : '$key@$sha';
}

/// Where the changes of a folder a chat works in run from and to: its base,
/// its [branch]'s head, and what isn't committed over it, null for nothing.
typedef _FolderEnds = ({
  String folder,
  String branch,
  String base,
  String head,
  String? uncommitted,
});

/// A file a diff changes, with its lines ([ReviewGit.numstat]).
typedef _FileCount = ({String path, String? from, int added, int removed});

/// The folders a review's language servers serve (S116): its head's, a
/// PR's worktree or the chat's folder, and its base's, written for it.
typedef _Folders = ({String head, String base});

/// [ReviewService._computeIn]'s read of a part of a review: its files,
/// their changes with none of their lines; what each change changes, by
/// its id, as same changes are told; its commits; each change's file; each
/// commit's child; its generated code; the commits that touched each file;
/// its commits' shas, oldest first; and each commit's author's email.
typedef _PartRead = ({
  List<ReviewFile> files,
  Map<String, String> same,
  List<ReviewCommit> commits,
  Map<String, String> pathOf,
  Map<String, String> childOf,
  GeneratedCode generated,
  Map<String, List<String>> touching,
  List<String> order,
  Map<String, String> emails,
});

/// A part of a review's files as its list reads them ([ReviewService._listIn];
/// S606): its files, their changes with none of their lines; what each
/// change changes, by its id ([sameChangeOfDiff]); each change's file;
/// the commits that touched each file; its generated code; and those
/// another chat's tools wrote, left out.
typedef _Listed = ({
  List<ReviewFile> files,
  Map<String, String> same,
  Map<String, String> pathOf,
  Map<String, List<String>> touching,
  GeneratedCode generated,
  Set<String> leftOut,
});

/// What a worker of [ReviewService._listIn] reads ([ReviewService._listPart]):
/// [files], a run of a diff's as git lists them, those left out gone, with
/// their [blocks] of its patch, none for those never read; the lines each
/// adds and removes; those that are generated code; and those what isn't
/// committed changed.
typedef _ListPart = ({
  _Source source,
  List<DiffFile> files,
  List<Uint8List?> blocks,
  Map<String, ({int added, int removed})> counted,
  Set<String> apart,
  Set<String> uncommitted,
});

/// A run of files [ReviewService._listIn] makes for a worker
/// ([_ListPart]), as their blocks come, and how many bytes of patch it
/// holds.
final class _ListPartMade {
  final files = <DiffFile>[];
  final blocks = <Uint8List?>[];
  final counted = <String, ({int added, int removed})>{};
  final apart = <String>{};
  final uncommitted = <String>{};
  var bytes = 0;
}

/// A worker's read of [_ListPart]'s files ([ReviewService._listPart]): each
/// file listed, or its diff with its lines when its ids take its lines at
/// its end; and what each change changes, by its id.
typedef _PartListed = ({
  List<({ReviewFile? file, DiffFile? alike})> entries,
  Map<String, String> same,
});

/// A part of a review as its read keeps it (S605;
/// [ReviewService._partOf]), read from [source] as it was then, so a read
/// of the review again in part keeps those whose source didn't move: its
/// files, their changes with none of their lines; what each change
/// changes, as its same changes are told; its commits, with the units
/// that landed them; each change's file; each commit's child; its
/// generated code; the commits that touched each file; and its commits'
/// shas, oldest first.
typedef _Part = ({
  _Source source,
  List<ReviewFile> files,
  Map<String, String> same,
  List<ReviewCommit> commits,
  Map<String, String> pathOf,
  Map<String, String> childOf,
  GeneratedCode generated,
  Map<String, List<String>> touching,
  List<String> order,
});

/// A line a review's push adds to its page's thread ([_tellPush]).
typedef _Add = Future<PageEntry> Function(Page page);

/// A file of a review's commit as its diff lists it (S440;
/// [ReviewService._commitFileOf]): the commit's first parent, null for
/// none; the path it was renamed from, carrying its folder's key; and
/// whether it's generated code, null for a file the commit didn't change.
typedef _CommitFile = ({String? parent, String? from, bool? generated});

/// Where a local branch stands as a read found it (S283;
/// [ReviewService._localOf]): the worktree it's checked out in, null for
/// none, its head, its base and the branch it's against, and what isn't
/// committed where it's checked out.
typedef _LocalRead = ({
  String? at,
  String head,
  String base,
  String baseBranch,
  String? uncommitted,
});

/// A review's folder's base and head, as a read of its files is for them
/// ([ReviewService._endReads]).
typedef _Ends = ({String base, String head});

/// What a read of a review's note found ([ReviewService._readNote]): the
/// note and its folder as read, whether its commit is one an older base
/// was at, when it was asked, and with its record's key ([lines]), the
/// commits its lines are on, and with what it's read over ([since]),
/// where they stand now ([carried]; S284).
typedef _NoteRead = ({
  _LinesNote note,
  _Source source,
  bool? older,
  String? lines,
  List<String>? commits,
  String? since,
  _Carried? carried,
});

/// Where a review's note written on an older commit stands now (S284;
/// [ReviewNoteLines]): its file and lines at [side]'s end, its path
/// carrying its folder, or null for one outdated.
typedef _Carried = ({String? path, ReviewSide side});

/// A review's folder's base and head, and whether that base was exported,
/// as a read of its code is for them ([ReviewService._codeReads]).
typedef _CodeAt = ({String base, String head, bool exported});

/// How a review's head is followed: a chat's work's folders' refs and
/// indexes, or a PR's reads, and whether a read waits to run, or a look.
final class _HeadFollow {
  /// A chat's work's folders' refs and indexes (S130), by the folder.
  final byFolder = <String, List<RefFollow>>{};

  /// The releases of the batches its folders' repositories are held by
  /// (S205; [ReviewGit.hold]), by the folder: null while one is asked.
  final holds = <String, Future<void> Function()?>{};

  Timer? timer;
  var queued = false;

  /// Its PR as GitHub said it is as it was opened, until its first read takes
  /// it (S911).
  _Pull? pull;

  /// Whether a look at its folders waits to run (S736;
  /// [ReviewService._look]).
  var looks = false;

  /// The units of a team's review told moved since its read last began
  /// (S605; [ReviewService._unitMoved]), whose findings its next read
  /// reads; null once a move named none, as its folder's, when it reads
  /// every unit's.
  Set<String>? units = {};

  /// Whether it was stopped: what starts after holds nothing.
  var stopped = false;

  /// Stops its refs, those of the folders it follows as it's called: one
  /// starting meanwhile stops its own, its review no longer followed
  /// ([ReviewService._followFolders]); and lets its batches go, so a
  /// review no longer followed keeps no git running.
  Future<void> stop() async {
    stopped = true;
    timer?.cancel();
    for (final ref in [for (final refs in byFolder.values) ...refs]) {
      await ref.stop();
    }
    for (final folder in [...holds.keys]) {
      await release(folder);
    }
  }

  /// Lets go of [folder]'s batch, if it holds it.
  Future<void> release(String folder) async {
    if (holds.remove(folder) case final release?) await release();
  }
}

/// What blame gave of a file's lines: the commit of each added line by its
/// number at the head, and of each removed line by its number at the base;
/// and whether git refused a blame it was asked (S517), as of a file it
/// can't blame, whose lines then have none of that blame's commits.
typedef _Blamed = ({
  Map<int, String> added,
  Map<int, String> removed,
  bool refused,
});

/// What Code's Work counts of a review (S159; [ReviewService._workCountOf]):
/// its files and their lines added and removed, generated code's left out;
/// whether a change is left to mark or a commit came since your review, and in
/// which of its folders, or of a team's units, by their keys (S1027);
/// and why it waits on you ([ReviewService._waitsOf]).
typedef _WorkCount = ({
  int files,
  int added,
  int removed,
  bool left,
  Set<String> leftIn,
  _Waits? waits,
});

/// Why a review waits on you, and since when (A188;
/// [ReviewService._waitsOf]).
typedef _Waits = ({WorkWaits why, DateTime since});

/// A note on a review's lines, as its thread keeps it.
typedef _LinesNote = ({
  String id,
  String file,
  int first,
  int last,
  String address,
});

/// A PR on GitHub, as its URL names it.
typedef _PullAddress = ({
  String owner,
  String repository,
  int number,
  String url,
});

/// A PR as gh reads it, and whether it changed since gh's last read of it; the
/// branch it comes from with its repository, as a list's row has it
/// ([PullCopy.headBranch]; S1027);
/// how many commits it holds and files it changes, which its card draws
/// before its code is in (S712), null where GitHub counts none; whether it's a
/// draft, and the [people] and the [teams] whose review is asked for, which say
/// whose move it is with its timeline (S1022); what its
/// author is to its repository, by GitHub's word, and whether that's you,
/// null while your login can't be read (S961); its description as its
/// Conversation starts with it (S258); and when it was [asked]
/// ([_PullActs.asks]), and last moved, its `updated_at` as GitHub wrote it
/// (S1006).
typedef _Pull = ({
  _PullAddress address,
  String headSha,
  String headRef,
  String baseRef,
  String? baseSha,
  String? headBranch,
  String cloneUrl,
  String? title,
  ({int commits, int files})? holds,
  bool draft,
  List<String> people,
  List<String> teams,
  _PullClose? closed,
  int asked,
  String? updatedAt,
  bool changed,
  String? association,
  bool? byYou,
  _PullDescription description,
});

/// A PR's close as gh reads it (S291): merged or closed, and when, as
/// GitHub's `closed_at` has it.
typedef _PullClose = ({ReviewClose how, DateTime at});

/// A PR's description (S258): its author's login and face, when it was
/// opened, its Markdown and its page on GitHub, each as gh gave it.
typedef _PullDescription = ({
  String? who,
  String? avatarUrl,
  DateTime? at,
  String? body,
  String? url,
});

/// A file's lines a finding names (S131): its path, and its first and
/// last line, from 1.
typedef _LinesNamed = ({String path, int first, int last});

/// A team's unit's round as its review reads it (S131): the commit it's
/// read at, its base and its head, and the patches applied, in order.
typedef _RoundRead = ({
  String at,
  String base,
  String head,
  List<String> patches,
});
