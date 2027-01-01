import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:crypto/crypto.dart' show sha256;
import 'package:pool/pool.dart';
import 'package:ruddr_client/asks.dart' show checkAsks, issueAsks, reviewAsk;
import 'package:ruddr_client/github_lines.dart';
import 'package:ruddr_client/message_words.dart'
    show startedNameOf, titleTextsOf;
import 'package:ruddr_client/content_types.dart';
import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_client/page_files.dart';
import 'package:ruddr_client/page_kit.dart';
import 'package:ruddr_client/refusal_words.dart' show sentenceOf;
import 'package:ruddr_client/review_notes.dart';
import 'package:ruddr_client/standing.dart';
import 'package:ruddr_client/waits_for_post.dart';
import 'package:serverpod/serverpod.dart'
    show Column, Session, Transaction, Uuid;
import '../agents/agent_machine.dart' show ForYouKind;
import '../agents/agent_service.dart'
    show AgentService, ChatChange, WithSession;
import '../agents/message_chips.dart';
import '../agents/owner_voice.dart';
import '../agents/send_once.dart' show SendAttempt;
import '../agents/yours_owed.dart';
import '../chats/box_drafts.dart';
import '../chats/chat_images.dart';
import '../chats/chat_place.dart';
import '../disk_turns.dart';
import '../files/named_files.dart' show NamedFiles;
import '../files_at_once.dart';
import '../generated/protocol.dart';
import '../github/check_end.dart';
import '../github/github_client.dart';
import '../github/github_pictures.dart';
import '../github/github_thing.dart';
import '../github/github_words.dart';
import '../github/notified.dart';
import '../github/job_log.dart';
import '../github/pull_facts.dart';
import '../github/pull_questions.dart';
import '../github/pull_standing.dart';
import '../github/unanswered.dart';
import '../github/whose_move.dart';
import '../image_bytes.dart';
import '../languages/language_server.dart';
import '../languages/languages.dart';
import '../machine/disk_writes.dart' show DiskWrites;
import '../machine/libc.dart' show LinkFile, hardLink;
import '../projects/project_feed.dart';
import '../projects/project_pages.dart';
import '../projects/project_service.dart';
import '../projects/repositories.dart';
import '../projects/repository_marks.dart';
import '../projects/ruddr_folder.dart';
import '../pages/kept_files.dart';
import '../pages/markdown_page.dart';
import '../pages/markdown_save.dart';
import '../pages/page_pictures.dart';
import '../pages/page_shot.dart';
import '../pages/save_lines.dart';
import '../kept_by_size.dart';
import '../kept_then_told.dart';
import '../reviews/blob_texts.dart';
import '../reviews/kept_log.dart';
import '../reviews/linked_files.dart';
import '../reviews/review_blame.dart';
import '../reviews/review_checks_moves.dart';
import '../reviews/review_diff.dart';
import '../reviews/review_generated.dart';
import '../reviews/review_git.dart';
import '../reviews/review_same.dart';
import '../reviews/review_state_moves.dart';
import '../reviews/review_view_moves.dart';
import '../reviews/review_symbols.dart';
import '../reviews/review_test_files.dart';
import '../reviews/review_tokens.dart';
import '../reviews/test_outline.dart';
import '../languages/language_servers.dart';
import '../server_clock.dart';
import '../sleeps.dart';
import '../tells_in_order.dart';
import '../units/review_worktrees.dart';
import '../units/team_settings.dart' show LandGenerator;
import '../units/team_units.dart';
import '../team/member_asks.dart';
import 'ask_sent.dart';
import 'owed_lines.dart';
import '../team/team_service.dart';
import '../transcripts/adapter.dart' show typedNote;
import '../transcripts/chat_addresses.dart';
import '../transcripts/chat_work.dart';
import '../threads/words_quoted.dart';
import 'asked_questions.dart';
import 'code_lines.dart';
import 'decision_markdown.dart';
import 'held_page.dart';
import 'given_yours.dart';
import 'ref_follow.dart';
import 'thread_file.dart';
import 'thread_rules.dart';
import 'topic_rows.dart';
import '../keyed_reads.dart';
import '../numbered_rows.dart';
import '../one_line.dart';
import '../reads_aside.dart' show CouldNot, LoopTurns, ReadsOver;
import '../refusals.dart';
import '../serial.dart';
import '../shell_word.dart';
import '../starts/starts.dart';
import '../timing/call_timing.dart';
import '../units/unit_rows.dart';
import '../reviews/blob_text.dart';
import '../git_runs.dart';
import '../process_tree.dart';
import '../languages/fault_line.dart';
import '../said_time.dart';
import '../whole_file.dart';
import '../word_list.dart';

part 'answers.dart';
part 'chat_ons.dart';
part 'clones_at_rest.dart';
part 'forgets.dart';
part 'head_folders.dart';
part 'issue_glances.dart';
part 'issue_lists.dart';
part 'issue_pages.dart';
part 'known_pulls.dart';
part 'note_reads.dart';
part 'on_github.dart';
part 'opened_checks.dart';
part 'pages.dart';
part 'pull_acts.dart';
part 'pull_checks.dart';
part 'pull_closes.dart';
part 'pull_github.dart';
part 'pull_lanes.dart';
part 'review_cards.dart';
part 'review_gives.dart';
part 'reviews.dart';
part 'start_reads.dart';
part 'unposted.dart';
part 'whose_code.dart';
part 'work.dart';

/// The decisions (SPEC §25; decisions.md): the agent opens one through the
/// agents' CLI and reads it back, and the app follows them and reads their
/// versions.
///
/// A decision is its folder, `decisions/<project>/<topic>/<code>/` in the
/// server's data directory, with each version as `v<N>.md`, the Markdown
/// as sent, and one pointer row ([Decision]). Every write is taken whole,
/// one at a time, in the order the server takes it: a version is written
/// once and never changed, and the row follows the folder, never ahead of
/// it, so a folder left without one still holds its code, and a code is
/// never given twice in a topic. Nothing goes into the project's
/// repository.
///
/// Beside its versions, the folder keeps the decision's captures, one per
/// name, a new one replacing the old, so an older version shows today's;
/// and `thread.jsonl`, its thread: a JSON line for each of your notes and
/// answers, its agent's replies, each patch, the settle and each link,
/// the file written whole each time. A settled decision takes only notes,
/// replies and links. One opened by mistake its agent withdraws, with its
/// reason (S83): it waits on no one, and takes only notes and replies.
///
/// An open decision waits on you as it opens, on its agent once you answer
/// it or write a note, and on you again once its agent replies; a patch
/// leaves it as it was (design page 2's round 2). Whom it waits on, and
/// your answer while it waits on its agent, are read from its thread each
/// time its row is sent, and told to every device as they move. Answered,
/// it takes no other answer until that reply.
///
/// A caller of the CLI acts in its chat's project: a decision's id there is
/// `<topic>/<code>`, as `shell/p8`.
///
/// Each of your notes and answers reaches its agent once, typed in as a
/// line of a `<ruddr-watch>` message (SPEC §21's lanes; decisions.md;
/// S157: no agent holds a call to wait for them). And
/// the decision's chat shows its card, where its agent opened it, and a
/// line for each of your notes and answers and each patch, from its
/// records, never a copy of the talk.
final class DecisionService implements YoursOwed {
  DecisionService({
    required this.directory,
    required this.withSession,
    required this.team,
    this.agents,
    this.asks,
    this.units,
    this.teamUnits,
    this.freshes,
    this.handovers,
    this.notSent,
    this.wakes,
    this.saves,
    this.notSeen,
    this.notStarted,
    this.runs,
    this.images,
    this.pictures,
    this.git = 'git',
    this.environment,
    this.github,
    this.gitHubPictures,
    this.languages = Languages.none,
    LanguageServers? servers,
    this.wslDistro,
    this.projects,
    this.folderWatch,
    Duration? mainEvery,
    Duration? pullEvery,
    Duration? packageWithin,
    this.quietWatch = Stopwatch.new,
    DiskTurns? disk,
    Pool? files,
    DateTime Function()? now,
    Timer Function(Duration after, void Function() callback)? timer,
    void Function(String message)? log,
    Starts? starts,
    this.linkFile = hardLink,
    this.linesPace,
    TopicRows<Decision>? held,
    TopicRows<Page>? heldPages,
  }) : servers = servers ?? LanguageServers(languages: languages),
       mainEvery = mainEvery ?? const Duration(minutes: 1),
       pullEvery = pullEvery ?? const Duration(minutes: 1),
       packageWithin = packageWithin ?? const Duration(seconds: 12),
       disk = disk ?? DiskTurns(),
       _files = files ?? filesBound(),
       _now = now ?? serverNow,
       _timer = timer ?? serverTimer,
       _log = log ?? ((_) {}),
       _starts = starts ?? Starts.here,
       _rows = held ?? rowsByTopic(),
       _pageRows = heldPages ?? PageService.rowsByTopic();

  /// No decisions yet, to hold each by its project, its topic and its chat.
  static TopicRows<Decision> rowsByTopic() => TopicRows(
    topicOf: (row) => (row.projectId, row.topic),
    chatOf: (row) => row.chatId,
  );

  /// The server's data directory: the decisions' folders are under its
  /// `decisions/`.
  final String directory;
  final WithSession withSession;

  /// Gives the file at a path one more name, as the pages' versions share
  /// theirs (S788; [KeptFiles]).
  final LinkFile linkFile;

  /// What a chat's lines wait for between one record's and the next's as they're
  /// made ([_makeLinesOf]): the loop's turn, once they held it ([LoopTurns]),
  /// without it.
  final Future<void> Function()? linesPace;

  /// Who calls, from the token a call of the CLI carries (§20).
  final TeamService team;

  /// A chat's work, as its transcripts tell it (S130;
  /// TranscriptService.work): what a chat's review reads its folders
  /// from. Set once the transcripts are; without it, a chat's work is
  /// the folder it started in alone.
  Future<ChatWork> Function(int chatId)? chatWork;

  /// When a chat began (S1001; TranscriptService.beganAt): what stood in a
  /// folder by then isn't its work. Set once the transcripts are; without it,
  /// or null for a chat, all that changed there counts.
  Future<DateTime?> Function(int chatId)? chatBegan;

  /// The pull requests and issues a chat's words name by their addresses (S1027;
  /// TranscriptService.addresses). Set once the transcripts are; without it, a
  /// chat's words name none.
  Future<ChatAddresses> Function(int chatId)? chatAddresses;

  /// A line that may name one came into chat [chatId] (S1027).
  void chatNamed(int chatId) => reviews._ons.said(chatId);

  /// Delete, which forgets a chat (S101; ChatDeletes), as Undo of New
  /// reviewer deletes the chat it started (S567). Set once the deletes
  /// are, which need the decisions; without it, that chat stays.
  Future<void> Function(int chatId)? deleteChat;

  /// Forgets the chats [chatIds], deleted (S101): the issues started in
  /// them are linked to none (S579), their rows told.
  Future<void> forgetChats(List<int> chatIds) {
    reviews._ons.forgetChats(chatIds);
    return reviews._issueLists.forgetChats(chatIds);
  }

  /// Forgets project [projectId], deleted (S837): its decisions, its pages
  /// and its reviews, their threads and pictures with them, and what it kept
  /// of GitHub's. Every watcher is told what's left.
  Future<void> forgetProject(int projectId) =>
      _Forgets(this).project(projectId);

  /// The ids of project [projectId]'s decisions and of its pages, its reviews'
  /// among them.
  Future<({Set<int> decisions, Set<int> pages})> idsOf(int projectId) async {
    await _read.future;
    return (
      decisions: {
        for (final row in _rows.values)
          if (row.projectId == projectId) row.id!,
      },
      pages: {
        for (final page in pages._rows.values)
          if (page.projectId == projectId) page.id!,
      },
    );
  }

  /// How many decisions and pages of project [projectId] a delete of it takes
  /// along (S837): those its lists hold, a dropped page and a review aside.
  Future<({int decisions, int pages})> countOf(int projectId) async {
    await _read.future;
    return (
      decisions: _rows.values.where((row) => row.projectId == projectId).length,
      pages: pages._rows.values
          .where(
            (page) =>
                page.projectId == projectId &&
                page.kind == PageKind.file &&
                page.droppedAt == null,
          )
          .length,
    );
  }

  /// Tells the chats' list that chat [chatId]'s issues moved, as Start
  /// links one to it or Undo takes the link back (S579;
  /// [ChatListRow.issues]), or that a review was given to it or taken back
  /// (S900; [ReviewService.givenTo]): its row is sent again.
  void Function(int chatId)? chatIssuesMoved;

  /// A chat's name, as its row in the list shows it: whose draft an
  /// issue's reply is (S591). Null until the server sets it, and for a chat
  /// it doesn't have.
  String? Function(int chatId)? chatName;

  /// The chats the devices show now, as the server's start sets it
  /// (StartReads.shown): the cards of the PRs in them are kept up from GitHub
  /// (S1022). Null for none known.
  Iterable<int> Function()? chatsShown;

  /// A device shows a chat it didn't: its cards say how their PRs stand now
  /// (S1022).
  void chatShown() => reviews._known.cameInFront();

  /// The agents your notes and answers are typed into, and whose chats
  /// are told their decisions' and pages' events for you (S89, S211;
  /// AgentService.forYou);
  /// without it, none is typed, and none is told.
  final AgentService? agents;

  /// The members' asks (S55), whose lines their coordinators are owed as
  /// your notes are; none without it.
  final MemberAsks? asks;

  /// The units' lines (S79): the work handed on to the members of a
  /// coordinator's team, and what wakes the coordinator, owed as your notes
  /// are; none without it.
  final OwedLines? units;

  /// The coordinators' teams' units (S131): what a team's review reads,
  /// each unit's latest patch and its reviewer's findings; with none, a
  /// team's review reads what landed on its coordinator's branch alone.
  final TeamUnits? teamUnits;

  /// The members' Start freshes (S101; FreshLines): each coordinator is
  /// owed a line of each of its members', as your notes are; none without
  /// it.
  final OwedLines? freshes;

  /// The members' moves to another agent (S650; HandoverLines): each
  /// coordinator is owed a line of each of its members', moved or failed,
  /// as your notes are; none without it.
  final OwedLines? handovers;

  /// The agents' messages that never went in (S766; NotSentLines): each
  /// sender is owed its line; none without it.
  final OwedLines? notSent;

  /// The agents' asks to be woken (S157; Wakes): each fired one's line is
  /// owed as your notes are, and so is that a review's code can't be read
  /// (S712); none without it.
  final UnreadReviews? wakes;

  /// The lines your saves of a Markdown page owe its chat (S408), as a
  /// wake's are, never held with your notes; none without it.
  final SaveLines? saves;

  /// The members' compactions their coordinators asked that weren't seen
  /// (S483; NotSeenLines): each coordinator is owed a line of each, as
  /// your notes are; none without it.
  final OwedLines? notSeen;

  /// The members New team couldn't start (L698; NotStartedLines): each
  /// coordinator is owed a line of each, as your notes are; none without it.
  final OwedLines? notStarted;

  /// The runs of the routines an agent set (S682; Routines), owed as a
  /// wake's line is, each a message of its own, once nothing else is owed;
  /// none without it.
  final OwedRuns? runs;

  /// Your questions on the chats' state (S893), typed in with your notes.
  /// The state sets itself here as it starts, before the decisions do;
  /// without it, none is.
  OwedQuestions? questions;

  /// The sources of lines owed beside your notes: [asks], [units],
  /// [freshes], [handovers], [notSent], [wakes], [saves],
  /// [notSeen] and [notStarted].
  late final List<OwedLines> _lineSources = [
    ?asks,
    ?units,
    ?freshes,
    ?handovers,
    ?notSent,
    ?wakes,
    ?saves,
    ?notSeen,
    ?notStarted,
  ];

  /// Those of [_lineSources] that keep their lines on disk, each by the name a
  /// chat's record knows it by ([_Gives]): a line kept in memory alone went with
  /// the server that owed it, and its id is another's in the next.
  late final Map<String, OwedLines> _keptSources = {
    'asks': ?asks,
    'units': ?units,
    'freshes': ?freshes,
    'handovers': ?handovers,
    'notSent': ?notSent,
    'wakes': ?wakes,
    'saves': ?saves,
  };

  /// The chats' images (S72): your notes' and answers' images, and your
  /// writes' on pages, are kept with those of the decision's or the
  /// page's chat (S84). Without it, one that carries images is refused.
  final ChatImages? images;

  /// The pages' pictures (S93): each version's, taken as it's opened or
  /// published. Without it, a page has none.
  final PagePictures? pictures;

  /// The git executable that reads the projects' commits, and the
  /// environment it runs in.
  final String git;
  final Map<String, String>? environment;

  /// What starts its git runs (S546), its reviews' and pages' too: the
  /// server's own spawner unless given.
  final Starts _starts;

  /// Its git (S895).
  late final _gitRuns = GitRuns(
    git: git,
    environment: environment,
    starts: _starts,
  );

  /// How often a repository's main is read when its ref can't be watched,
  /// as one that keeps its refs in a reftable, while a settled decision has
  /// commits of it linked, none on main yet; and a
  /// review's branch, so (S115).
  final Duration mainEvery;

  /// GitHub, read as your gh login, for a PR's review (S115); without it,
  /// a review is of a chat's branch alone.
  final GitHubClient? github;

  /// The pictures in the words said there (S1037), which go with the copy's issues
  /// and PRs; null for none kept.
  final GitHubPictures? gitHubPictures;

  /// How often an open PR review reads its PR for a new head (S115), with
  /// its ETag, so an unchanged read costs none of the rate limit.
  final Duration pullEvery;

  /// Whether what last came back from GitHub, at [cameBack], may be asked for
  /// again, by whoever wants it: once every [pullEvery] (S986). Null for none
  /// that did.
  bool _isDue(DateTime? cameBack) =>
      cameBack == null || !_now().isBefore(cameBack.add(pullEvery));

  /// How long a card, a definition or a search in a review waits for its
  /// package to be prepared (S875): an app gives a call up after 20 s, its
  /// language's server's start and its answer among them.
  final Duration packageWithin;

  /// What times how long a package's download says nothing
  /// ([ReviewService.configureQuietWithin]).
  final Stopwatch Function() quietWatch;

  /// The tidying's turn with a backup and a land: it never runs beside either
  /// (S863).
  final DiskTurns disk;

  /// The languages a review's code is read in, each by its server (S116);
  /// with none, a review has no tokens, symbols, definitions or hovers.
  final Languages languages;

  /// The WSL distro the server runs in (S141), which a review names beside
  /// its folder (S184; [ReviewView.wslDistro]); null outside WSL.
  final String? wslDistro;

  /// The projects, which answer each one's repository (S212): Work's read
  /// of a project takes it from them, so a folder that became one's top
  /// is adopted as Work reads it (S106), and the app told so.
  final ProjectService? projects;

  /// Words as GitHub gets them in a post for project [projectId]
  /// ([ProjectService.gitHubWords]; L645): a draft for GitHub is kept so
  /// as it's written, and goes through the same again as it's posted.
  GitHubWords _gitHubWordsOf(int projectId) =>
      (words) async => switch (projects) {
        final projects? => await projects.gitHubWords(projectId, words),
        null => words,
      };

  /// The language servers the reviews ask, and Files with them (S161):
  /// one pool, stopped as the reviews close; [languages]' own unless given,
  /// as a test's that notes what they're given (S172).
  final LanguageServers servers;

  /// What the reviews' follows, and the mains' ([_followMains]), watch a
  /// folder with, an index's or a ref's
  /// (S130; [RefFollow]): [Directory.watch] unless given, as by a test
  /// that holds a watch's end.
  final FolderWatch? folderWatch;

  final DateTime Function() _now;

  /// What makes the timers of what waits for a time of day, as Code's Work
  /// waits for your day to turn (S374): [serverTimer]'s, unless a test holds
  /// them.
  final Timer Function(Duration after, void Function() callback) _timer;
  final void Function(String message) _log;

  /// The pointer rows, by id, in the order they were opened, and by their
  /// project, their topic and their chat: new ones, unless given.
  final TopicRows<Decision> _rows;

  /// The pages', which [pages] holds.
  final TopicRows<Page> _pageRows;

  final _changes = TellsInOrder<DecisionEvent>();

  /// Each decision's changes, as [get] streams them.
  final _views = TellsInOrder<({int decisionId, DecisionViewEvent event})>();

  /// Each chat's cards and lines, as each comes ([chatLines]).
  final _chatLines = TellsInOrder<({int chatId, ChatItem line})>();

  /// Each card that left its chat ([linesGone]).
  final _linesGone = TellsInOrder<({int chatId, String id})>();

  /// The order the decisions' and the pages' watchers are told in, and
  /// join in (S155): after your reply, as the writes stored it.
  late final _inOrder = ToldInOrder(log: _log);

  /// The chats whose notes go into their agent typed, until hc answers.
  final _typing = <int>{};

  /// Each chat's notes going in, until hc's answer is kept ([_typing]).
  final _goingIn = KeyedSerial<int>('notes going in');

  /// Each chat as its notes' typing ends, hc's answer kept, and as its agent is
  /// asked nothing of them any more ([_asking]).
  final _typingEnded = TellsInOrder<int>();

  /// The checks and decisions the server opened itself (S146, AutoResume;
  /// S222, PlanQuestions), by their rows' ids, as their rows say
  /// ([Decision.byServer]), across restarts too: your answer settles each,
  /// and your notes on them, and your answers but a check's Done, are
  /// typed into their chat's coordinator, as its own decisions' are
  /// ([_heardIn]).
  final _serverChecks = <int>{};

  /// Each of the server's own checks and decisions as your answer settles
  /// it, with the titles of the options you picked, none for a check.
  final _serverAnswers = StreamController<ServerAnswer>.broadcast();

  /// The pages (S52), whose writes go with the decisions', and whose notes
  /// reach the agents with them.
  late final pages = PageService._(this, _pageRows);

  /// Every page of the projects watched, for each project's kept list
  /// (S173): as its list reads them, for a watch that takes cards (S1007),
  /// and [wholeProjectPages]' whole, with their questions' commits, for one
  /// that takes none, read apart (S545).
  late final projectPages = ProjectPages(this, cards: true, log: _log);
  late final wholeProjectPages = ProjectPages(this, cards: false, log: _log);

  /// The reviews (S115), each a page of its chat, whose notes are the
  /// page's.
  late final reviews = ReviewService._(this);

  /// The threads where each chat's agent answered words of yours, and you
  /// haven't read its answer (S356).
  late final _answers = _Answers(this);

  /// The latest of your notes and answers in each decision's thread, by its
  /// row's id: as 3 for n3.
  final _lastNoted = <int, int>{};

  /// Each decision's card and lines in its chat ([chatLinesOf]), by its
  /// row's id, with the row and the thread they were made of, and whether
  /// its page's notes went together then (S527): made again for it alone
  /// once one of those moved.
  final _lines =
      <
        int,
        ({
          Decision row,
          List<Map<String, Object?>> thread,
          bool together,
          List<_Placed> lines,
        })
      >{};

  /// The order the server took your notes, answers and writes in since it
  /// started, from 1, by their chat lines' ids, as `decision:4:n2` or
  /// `page:1:n3`: delivery orders those of the same time by it (S81).
  final _takenOrder = <String, int>{};

  /// Each Send whose entry its thread couldn't keep, by that thread's file
  /// ([_sendEntryIn]): what it sent still goes in as sent ([_sendsOf]; S967).
  final _sendsUnkept = <String, List<_Send>>{};

  /// The chats whose agent was ready again while their notes went in.
  final _readyMeanwhile = <int>{};

  /// The chats whose agent took no typing as their notes were owed
  /// (S236): what waited goes in at its next ready ([AgentService.
  /// readyChats]), as one back from its login or a limit goes in after
  /// "Continue where you stopped." at its next rest, never pushed in
  /// before it by a later note.
  final _waitsReady = <int>{};

  /// The agents ready again, as [agents] tells them.
  StreamSubscription<int>? _ready;

  /// The chats back on their agent, paused or ended, after a move to
  /// another failed (S650; [AgentService.handedBack]), as [agents] tells
  /// them.
  StreamSubscription<int>? _handedBack;

  /// The chats whose agent is asked now whether one of yours moves it to
  /// another agent ([_yoursCame]; S650), each with how many asks run: none
  /// of their notes is typed until each is answered ([_typeOwed]), so none
  /// goes into the agent it would leave.
  final _asking = <int, int>{};

  /// The chats owed a member's ask or a unit's line, as [asks] and [units]
  /// tell them.
  final _linesOwed = <StreamSubscription<int>>[];

  /// The writes of the decisions', the pages' and the reviews' records, one
  /// at a time, in the order the server took them. None of them waits for
  /// git, for an agent's typing, for a file but its own record's (S600), or
  /// for another service's lock, as the units' ([_linesGiven]; L589):
  /// what a write needs of those is read, or made, before it, so your
  /// answer waits for no publish and no agent's `decision show`.
  final _writes = Serial(lockName);

  /// What its writes' lock is called in a call's record ([Serial.name]), by
  /// which a model's build tells its wait for it (BuildPart.lock).
  static const lockName = 'decisions';

  /// What keeps that the lines of others typed into the agents went in
  /// ([_lineSources], [runs]), one chat's after another's: each source
  /// writes it under its own lock, as the units', which the writes never
  /// wait for (L589).
  final _linesGiven = Serial('lines given');

  /// The files made for a page or a decision before the write that names
  /// them (S600), one piece of work at a time for each, by its folder: a
  /// page's next version, and a decision's captures. It's held across that
  /// write, so versions are named in the order they were made; no write
  /// ever waits for it.
  final _making = KeyedSerial<String>('page files');

  /// The reads of the projects' mains as they move, one at a time
  /// ([_mainMoved]), beside the writes.
  final _mainReads = Serial('main reads');

  /// The server's bound on the files it reads at once (S352;
  /// [filesAtOnce]), which its state shares: the start reads each
  /// decision's and page's within it.
  final Pool _files;

  /// Each decision's and page's thread, by its file's path (S527;
  /// chat-open/p2 A): read as the server starts, and changed by each of
  /// its writes, so no stream, page of history or project's list reads it
  /// again.
  late final _threads = HeldThreads(
    (lines) => _PullGitHub.postedOnce(_edited(lines)),
    log: _log,
  );

  /// Each decision's latest version's Markdown, by its folder's path
  /// (S527): as the start reads it, and as each version is written, which
  /// takes the place of the one before. An older one is read from its file.
  final _markdowns = <String, ({int version, String markdown})>{};

  /// Each decision's latest version's code references' lines, by its
  /// folder's path, null for a version that kept none (S527): as
  /// [_markdowns] are.
  final _codes = <String, ({int version, List<DecisionCode>? lines})>{};

  /// Each decision's captures, by its folder (S527): as the start lists
  /// them, and listed again as a capture or a settle moves them.
  final _captures = <String, _Captures>{};

  /// The commits linked to decisions, each read once for the server's
  /// life, by its sha as linked, those of each repository together (S352,
  /// S527, S702): a commit's subject and date never change. The start reads
  /// those linked, in the background, and a link reads its new ones.
  /// Their places in their repository's main give their order (L611).
  late final _linked = _LinkedTogether(_commitsRead, _mainRead);

  /// Whether the rows kept were read: every call waits for it.
  final _read = Completer<void>();
  var _isRead = false;

  /// [loaded]'s: completed at once, its listeners told before [start]
  /// returns; never for a start that failed.
  final _loaded = Completer<void>.sync();

  /// Whether [close] ran: nothing follows a main after it.
  var _closed = false;

  /// The repositories whose main the decisions follow, by their git
  /// directories, while a settled decision has commits of theirs linked,
  /// none on main yet: one watch each, however many decisions and projects
  /// ask (S702).
  final _mains = <String, _MainFollow>{};

  /// The git directory of each project's own repository, by the project's
  /// id, while a decision [_followMains] follows for has commits of it.
  final _ownGitDirs = <int, String>{};

  /// What [_followMains] does, one at a time, each by the rows as its turn
  /// finds them: the writes and the start's [follow] both ask it.
  final _following = Serial('mains followed');

  /// A topic: lowercase letters, digits and `-`.
  static final _topic = RegExp(r'^[a-z0-9-]+$');

  /// A decision's code, as find takes it: `p8`, or `c1` for a check.
  static final _code = RegExp(r'^[pc][1-9][0-9]*$');

  /// A decision's id in its project: its topic, then its code.
  static final _id = RegExp(r'^([a-z0-9-]+)/([pc][1-9][0-9]*)$');

  /// A capture's name: its option, state, width and theme.
  static final _captureName = RegExp(
    r'^([A-Za-z]|[1-9][0-9]*)\.([^./]+)\.([1-9][0-9]*)\.([^./]+)\.png$',
  );

  /// A commit, as `link` takes it: 7 to 40 hex digits.
  static final _commit = RegExp(r'^[0-9a-f]{7,40}$');

  /// The read [readAhead] began, for [start] to take.
  Future<_StartReads>? _ahead;

  /// Begins the start's read of the decisions' and pages' folders
  /// ([_StartReads]; S723), as the server's first services start, so it runs
  /// beside theirs: [start] takes it, and its error, and reads them itself
  /// with none begun.
  Future<void> readAhead() => _ahead ??= _readFolders()..ignore();

  Future<_StartReads> _readFolders() async {
    final (rows, pageRows) = await withSession(
      (session) async => (
        await Decision.db.find(session),
        await Page.db.find(session),
      ),
    );
    return _StartReads.of(directory, rows, pageRows);
  }

  /// Reads the rows kept, their pages and their reviews. What follows git,
  /// the projects' mains and the reviews' heads, waits for [follow].
  Future<void> start() async {
    try {
      // One read for the decisions, their pages and the reviews.
      final (
        rows,
        pageRows,
        reviewRows,
        folderRows,
        unitRows,
        issueChats,
        notePlaces,
        logins,
        prepared,
      ) = await withSession(
        (session) async => (
          await Decision.db.find(session, orderBy: (t) => t.id),
          await Page.db.find(session, orderBy: (t) => t.id),
          await Review.db.find(session, orderBy: (t) => t.id),
          await ReviewFolder.db.find(session, orderBy: (t) => t.id),
          await ReviewUnit.db.find(session, orderBy: (t) => t.id),
          await IssueChat.db.find(session, orderBy: (t) => t.id),
          await IssueNotePlace.db.find(session, orderBy: (t) => t.id),
          await CollaboratorLogin.db.find(session, orderBy: (t) => t.id),
          await PullRequestPrepared.db.find(session),
        ),
      );
      // A review's page is titled by its review's row (S115).
      reviews._take(reviewRows, folderRows, unitRows);
      // Each chat's row names the issues started in it (S579).
      reviews._issueLists._take(issueChats);
      // Where each issue's notes' words stand now (S591).
      reviews._issuePages._take(notePlaces);
      // Whose code may be run (S961).
      reviews._lanes._take(logins);
      reviews._whose._take(prepared);
      final read = await (_ahead ?? _StartReads.of(directory, rows, pageRows));
      _ahead = null;
      _threads.hold(read.threads);
      // The pages first: whom a page's question waits on reads whether its
      // page's notes go together (S81).
      await pages._start(pageRows, read);
      _rows.clear();
      _serverChecks
        ..clear()
        ..addAll([
          for (final row in rows)
            if (row.byServer == true) row.id!,
        ]);
      // Every decision's standing, read once and held from now on (S527): as
      // the folders' read has it, else by its own.
      await _eachRead([
        for (final row in rows)
          if (!_take(row, read)) row,
      ], _hold);
      for (final row in rows) {
        final thread = await _threadOf(row);
        _answers.decisionRead(row.id!, thread);
        _rows[row.id!] = await _summed(
          await _closedRecovered(await _sentRecovered(row, thread), thread),
          read: read,
        );
      }
      for (final row in _rows.values.toList()) {
        _lastNoted[row.id!] = latestOfYours(await _threadOf(row));
      }
      // A member's ask and a unit's line are owed as a note is.
      for (final source in [..._lineSources, ?runs]) {
        _linesOwed.add(source.owed.listen(_noteCame));
      }
      agents
        ?..workWaits = _workWaits
        ..yoursOwed = this;
      // What a paused agent was owed goes in once it's ready.
      _ready = agents?.readyChats.listen((chatId) {
        _waitsReady.remove(chatId);
        if (_typing.contains(chatId)) {
          _readyMeanwhile.add(chatId);
        } else {
          unawaited(_typeOwed(chatId));
        }
      });
      // Yours that waited for a move that failed wakes the agent it left,
      // as with none picked (the coordinator's ruling, point 5).
      _handedBack = agents?.handedBack.listen((chatId) {
        if (_owesYours(chatId)) _yoursCame(chatId);
      });
      _isRead = true;
      if (!_read.isCompleted) _read.complete();
      // Each chat's threads where its agent answered you (S356).
      _answers.moved();
      // What the reviews follow of the chats, the fleet and the units;
      // their heads once the server's start sets off [follow].
      reviews._start();
      if (!_loaded.isCompleted) _loaded.complete();
    } on Object catch (error, stack) {
      if (!_read.isCompleted) _read.completeError(error, stack);
      rethrow;
    }
  }

  /// Sets off what follows git, which no first snapshot reads (S545;
  /// docs/probes/s544-start-ready.md): builds each settled decision one of
  /// whose linked commits reached main meanwhile ([_buildOnMain]), follows
  /// the main of each repository with one still waiting for that, looks for
  /// those in the project's other repositories ([_lookAgain]), reads the
  /// commits linked, and has each review its
  /// chat holds follow its head again, which may have moved meanwhile
  /// (S115), its leftovers swept first. Beside them, the files the pages'
  /// versions keep twice are joined ([KeptFiles.join]; S788). The server's
  /// start calls it once, after [start], as its list can serve the first
  /// snapshots: a decision built and a card read meanwhile come as changes.
  Future<void> follow() async {
    unawaited(pages._keptFiles.join());
    await _buildOnMain(_rows.values.toList());
    if (_closed) return;
    await _followMains();
    if (_closed) return;
    unawaited(_mainReads.run(_lookAgain));
    unawaited(_readLinked());
    reviews._followAll();
  }

  /// Stops following the projects' mains, waits for the work under way of
  /// the reviews, the pages and the decisions, whose writes go under the
  /// data directory (S681), then ends the decisions' streams.
  Future<void> close() async {
    _closed = true;
    // Taken out before any is waited for: a look under way ([_followMains])
    // finds its own gone, and ends what it began (S930).
    final mains = [..._mains.values];
    _mains.clear();
    for (final follow in mains) {
      await follow.stop();
    }
    await _ready?.cancel();
    await _handedBack?.cancel();
    for (final subscription in _linesOwed) {
      await subscription.cancel();
    }
    _linesOwed.clear();
    await reviews._close();
    // What goes in now is kept as given before the next start owes it again
    // (S750): the agents' own stop, meanwhile, ends the wait for hc.
    await _goingIn.idle.timeout(
      const Duration(seconds: 10),
      onTimeout: () => const [],
    );
    await _mainReads.idle;
    await _following.idle;
    await _making.idle;
    await _writes.idle;
    await _linesGiven.idle;
    await pages._close();
    await _changes.close();
    await _views.close();
    await projectPages.close();
    await wholeProjectPages.close();
    await _chatLines.close();
    await _linesGone.close();
    await _typingEnded.close();
    await _serverAnswers.close();
    await _answers.close();
  }

  /// Opens a decision in [topic] of the caller's project, its version 1
  /// [markdown] (decisionBlocks), as `ruddr decision open` does: one its
  /// agent waits for with [waits], else one it goes on meanwhile with
  /// [goesOnWith], one of its options; a check, [DecisionKind.check], is
  /// either waited for or not blocking. Its code is the topic's next:
  /// `pN`, or `cN` for a check. Its code references' lines are read from
  /// the caller's folder as it opens ([codeLinesOf]) and kept with v1.
  /// Returns the CLI's line, as `shell/p8 · waiting · v1`, or
  /// `round2/c1 · not blocking` for a check.
  ///
  /// A page's question (decisions.md, A page in the app) is pinned to the
  /// page of its topic, which the caller's chat holds: to the state its
  /// address names, [pageAt], kept as the address's fragment, its `#`
  /// added when it was given without (L255), and the element [pageOn]
  /// selects, kept as given; with [fromNote], one of the page's notes, as `n3`, its
  /// thread starts with that note, copied in as its first, already given
  /// to its agent.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `invalid` for a topic that isn't lowercase letters, digits and
  /// `-`, [waits] and [goesOnWith] together,
  /// neither for a decision, [goesOnWith] for a check or naming none of its
  /// options, Markdown decisionBlocks refuses, or a pin on a page another
  /// chat holds; `notFound` for a pin with no page on the topic, or a
  /// [fromNote] that is no note on it.
  ///
  /// A check's one answer says [checkAnswer] (S86), its case aside: Done,
  /// the default, for something you do or look at; Approve, for a go its
  /// agent acts on once it comes. Throws `invalid` for another word, or
  /// one for a decision, whose answer is its options.
  ///
  /// Its options name the page's states they're drawn in (S181;
  /// decisionBlocks' addresses), as an agent writes them from S181 on;
  /// without [addresses], as Claude's AskUserQuestion labels open ([ask]),
  /// its headings read as written, as every decision's before S181 do.
  Future<String> open(
    String token, {
    required String topic,
    required DecisionKind kind,
    required bool waits,
    String? goesOnWith,
    required String markdown,
    String? pageAt,
    String? pageOn,
    String? fromNote,
    String? checkAnswer,
    bool addresses = true,
  }) async {
    final caller = await _callerOf(token);
    final asked = await _asked(
      caller,
      topic: topic,
      kind: kind,
      waits: waits,
      goesOnWith: goesOnWith,
      markdown: markdown,
      pageAt: pageAt,
      pageOn: pageOn,
      fromNote: fromNote,
      checkAnswer: checkAnswer,
      addresses: addresses,
    );
    final row = await _openAsked(caller, asked);
    final line = '${_idOf(row)} · ${_openedState(row)}';
    return kind == DecisionKind.check ? line : '$line · v${row.latestVersion}';
  }

  /// The decision [caller] asks, as [open] takes it, checked before it's
  /// written: its row to write, with its pins, its v1 [markdown] and the
  /// lines of its code references, read from the caller's folder now
  /// ([codeLinesOf]), read with its options' [addresses] or without. A
  /// page's publish asks its question so too (S181; [PageService.publish]).
  /// Throws as [open] does, but for its page, which [_pinned] checks as it's
  /// written.
  Future<_Asked> _asked(
    _Caller caller, {
    required String topic,
    required DecisionKind kind,
    required bool waits,
    String? goesOnWith,
    required String markdown,
    String? pageAt,
    String? pageOn,
    String? fromNote,
    String? checkAnswer,
    bool addresses = true,
  }) async {
    if (caller.member) {
      throw _invalid(
        'a member opens no decisions: ask your coordinator '
        '(ruddr agent send coordinator)',
      );
    }
    if (!_topic.hasMatch(topic)) {
      throw _invalid(
        'topic "$topic": a topic is lowercase letters, digits and -',
      );
    }
    if (kind == DecisionKind.unknown) throw _invalid('no such kind');
    if (waits && goesOnWith != null) {
      throw _invalid('--waits and --goes-on-with don\'t go together');
    }
    if (kind == DecisionKind.check && goesOnWith != null) {
      throw _invalid('a check has no option to go on with');
    }
    if (kind != DecisionKind.check && !waits && goesOnWith == null) {
      throw _invalid(
        'a decision is waited for (--waits) or goes on with an option '
        '(--goes-on-with)',
      );
    }
    final answers = _checkAnswerOf(kind, checkAnswer);
    final blocks = decisionBlocks(
      markdown,
      kind,
      answer: _wordOf(answers),
      addresses: addresses,
      written: true,
    );
    if (goesOnWith != null &&
        !blocks.skip(2).any((block) => block.id == goesOnWith)) {
      throw _invalid('no option "$goesOnWith" to go on with');
    }
    final code = [
      for (final block in blocks.skip(1))
        ...await codeLinesOf(block, caller.folder),
    ];
    return (
      draft: Decision(
        projectId: caller.place,
        topic: topic,
        code: '',
        chatId: caller.chatId,
        state: waits ? DecisionState.waiting : DecisionState.notBlocking,
        kind: kind,
        checkAnswer: answers,
        latestVersion: 1,
        goesOnWith: goesOnWith,
        folder: '',
        pageAt: _fragmentOf(pageAt),
        pageOn: _pinOf(pageOn),
      ),
      markdown: markdown,
      blocks: blocks,
      code: code,
      from: _pinOf(fromNote),
      addresses: addresses,
    );
  }

  /// [asked], once its pins are checked in the write that opens it: a
  /// page's question's page is one the caller's chat holds; the note it's
  /// from, `--from`, one of the page's, copied in as its thread's first;
  /// and each state its address and its options' name, one of [states],
  /// those the page has (S254; [PageService._statesFor]), in the version a
  /// publish has just written for it, else the page's latest. Returns its
  /// row to write, opened now, and that note.
  ///
  /// Throws [AgentException]: `invalid` for a page another chat holds, one
  /// its agent dropped, or one without a state it names; `notFound` for no
  /// page on its topic, or a note that is no note on it.
  Future<({Decision draft, Map<String, Object?>? copied})> _pinned(
    _Caller caller,
    _Asked asked, {
    required List<String>? states,
  }) async {
    final topic = asked.draft.topic;
    Map<String, Object?>? copied;
    if (isOnPage(asked.draft) || asked.from != null) {
      await _read.future;
      final page = pages._heldBy(caller, topic);
      if (asked.from case final from?) {
        final id = PageService._bareId(topic, from);
        copied = (await pages._threadOf(page))
            .where((entry) => entry['kind'] == 'note' && entry['id'] == id)
            .firstOrNull;
        if (copied == null) throw _notFound('$topic has no note $from');
      }
      PageService._drawsIn(page, asked, states);
    }
    return (
      draft: asked.draft.copyWith(
        openedAt: _now().toUtc(),
        openedIn: agents?.placeNow(asked.draft.chatId).toString(),
        fromNote: copied?['id'] as String?,
      ),
      copied: copied,
    );
  }

  /// Opens [asked] for [caller], in a write, once [_pinned] checked it: its
  /// page's states read before that write (S600), and again when the page
  /// got a version meanwhile.
  Future<Decision> _openAsked(_Caller caller, _Asked asked) async {
    await _read.future;
    Page? page() => pages._pageOf(caller.place, asked.draft.topic);
    while (true) {
      final on = page();
      final states = on == null
          ? null
          : await pages._statesFor(on, asked, on.latestVersion);
      final opened = await _write(() async {
        if (page()?.latestVersion != on?.latestVersion) return null;
        final pinned = await _pinned(caller, asked, states: states);
        return _open(
          pinned.draft,
          asked.markdown,
          asked.code,
          copied: pinned.copied,
          addresses: asked.addresses,
        );
      });
      if (opened != null) return opened;
    }
  }

  /// Opens the server's own check in chat [chatId] (S146; AutoResume), in
  /// [topic] of its project, [markdown] its v1: one that waits for you in
  /// Needs you, answered Done, as `ruddr decision open --check --waits`
  /// opens one for its agent; with [waits] false, one under Not blocking
  /// (S371), as a login's that runs out within days. Your answer settles
  /// it ([serverChecksAnswered]), typed into no agent, and your notes on it
  /// are typed into the chat's coordinator ([_heardIn]). [day] is the one
  /// [markdown] names, for an app to write its reader's (S846). Returns its
  /// row's id.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `invalid` for Markdown decisionBlocks refuses.
  Future<int> openServerCheck(
    int chatId, {
    required String topic,
    required String markdown,
    bool waits = true,
    SaidDay? day,
  }) => openServerDecision(
    chatId,
    topic: topic,
    markdown: markdown,
    waits: waits,
    day: day,
  );

  /// The server's own checks of [topic] still open, waiting or under Not
  /// blocking (S371): each its row's id, the chat it's in and its
  /// question, its v1's `#` line, which tells one login's check from
  /// another's, as AutoResume names them.
  Future<List<({int id, int chatId, String question})>> openServerChecks(
    String topic,
  ) async {
    await _read.future;
    return [
      for (final row in _rows.values)
        if (_serverChecks.contains(row.id) &&
            row.kind == DecisionKind.check &&
            row.topic == topic &&
            (row.state == DecisionState.waiting ||
                row.state == DecisionState.notBlocking))
          if (row.question case final question?)
            (id: row.id!, chatId: row.chatId, question: question),
    ];
  }

  /// The server's own decisions of [topic], whatever they stand at (S222;
  /// A383): each its row's id, its question, its v1's `#` line, and when it
  /// opened, null for one opened before that was kept, as PlanQuestions
  /// links its questions to their subscriptions again after an upgrade.
  Future<List<({int id, String question, DateTime? openedAt})>>
  serverDecisionsOf(String topic) async {
    await _read.future;
    return [
      for (final row in _rows.values)
        if (_serverChecks.contains(row.id) && row.topic == topic)
          if (row.question case final question?)
            (id: row.id!, question: question, openedAt: row.openedAt),
    ];
  }

  /// Opens the server's own decision of [kind] in chat [chatId] (S222;
  /// PlanQuestions), as [openServerCheck] opens its check: [markdown] its
  /// v1, with its options, one marked `{rec}` where the server has a pick.
  /// It waits for you in Needs you, or with [waits] false sits under Not
  /// blocking; your answer settles it on the options you picked
  /// ([serverAnswers]), and your notes and answer on it are typed into the
  /// chat's coordinator ([_heardIn]). Returns its row's id.
  ///
  /// Throws [AgentException] as [openServerCheck] does.
  Future<int> openServerDecision(
    int chatId, {
    required String topic,
    required String markdown,
    DecisionKind kind = DecisionKind.check,
    bool waits = true,
    SaidDay? day,
  }) async {
    final chat = agents?.chat(chatId);
    if (chat == null) throw _notFound('no chat $chatId');
    if (!_topic.hasMatch(topic)) throw _invalid('topic "$topic"');
    final check = kind == DecisionKind.check;
    decisionBlocks(markdown, kind, answer: _wordOf(null));
    final row = await _write(
      () => _open(
        Decision(
          projectId: chat.place,
          topic: topic,
          code: '',
          chatId: chatId,
          state: waits ? DecisionState.waiting : DecisionState.notBlocking,
          kind: kind,
          checkAnswer: check ? CheckAnswer.done : null,
          latestVersion: 1,
          folder: '',
          openedAt: _now().toUtc(),
          openedIn: agents?.placeNow(chatId).toString(),
          byServer: true,
        ),
        markdown,
        const [],
        day: day,
      ),
    );
    _serverChecks.add(row.id!);
    return row.id!;
  }

  /// Settles the server's own check [decisionId] (S146): Done, while it's
  /// open; nothing for one settled, withdrawn or gone.
  Future<void> settleServerCheck(int decisionId) => _write(() async {
    await _read.future;
    final row = _rows[decisionId];
    if (row == null ||
        (row.state != DecisionState.waiting &&
            row.state != DecisionState.notBlocking)) {
      return;
    }
    await _settleOwn(row);
  });

  /// Withdraws the server's own decision [decisionId] with [reason] (S222),
  /// as one its asker no longer needs, such as a plan you set on its row
  /// meanwhile: nothing for one settled, withdrawn or gone.
  Future<void> withdrawServerDecision(int decisionId, String reason) =>
      _write(() async {
        await _read.future;
        final row = _rows[decisionId];
        if (row == null ||
            !_serverChecks.contains(row.id) ||
            (row.state != DecisionState.waiting &&
                row.state != DecisionState.notBlocking)) {
          return;
        }
        await _withdraw(row, reason: reason);
      });

  /// Each of the server's own checks and decisions as your answer settles
  /// it (S146, S222): its row's id, and the titles of the options you
  /// picked, none for a check.
  Stream<ServerAnswer> get serverAnswers => _serverAnswers.stream;

  /// [row], the server's own check or decision, settled: Done for a check,
  /// on [options] for a decision.
  Future<void> _settleOwn(
    Decision row, [
    List<String> options = const [],
  ]) async {
    await _addToThread(row, {'kind': 'settle', 'options': options});
    await _update(
      row.copyWith(state: DecisionState.settled, goesOnWith: null),
      (t) => [t.state, t.goesOnWith],
    );
  }

  /// The word a check of [kind] opened with [word], `--answer`, says its
  /// answer with (S86): Done without one; null for a decision.
  ///
  /// Throws [AgentException] `invalid` for a word that is neither Done nor
  /// Approve, its case aside, or one for a decision.
  static CheckAnswer? _checkAnswerOf(DecisionKind kind, String? word) {
    if (kind != DecisionKind.check) {
      if (word == null) return null;
      throw _invalid(
        '--answer is a check\'s: a decision\'s answer is its options',
      );
    }
    return switch (word?.trim().toLowerCase()) {
      null || 'done' => CheckAnswer.done,
      'approve' => CheckAnswer.approve,
      _ => throw _invalid('a check\'s answer is Done or Approve, not "$word"'),
    };
  }

  /// The word [row], a check, says its answer with (S86): Done for one
  /// opened before it kept one.
  static String _answerWordOf(Decision row) => _wordOf(row.checkAnswer);

  /// The word a check's [answer] says (S86): Done for none.
  static String _wordOf(CheckAnswer? answer) => switch (answer) {
    CheckAnswer.approve => 'Approve',
    _ => 'Done',
  };

  /// [row], a check, settled, as its state says it (S86): `approved` for
  /// Approve, else `done`.
  static String _settledWordOf(Decision row) => switch (row.checkAnswer) {
    CheckAnswer.approve => 'approved',
    _ => 'done',
  };

  /// Opens the decisions Claude's AskUserQuestion call asks (S66; quiet.md,
  /// Nothing in the state calls you), [input] being the call's input as the
  /// chat's PreToolUse hook sends it ([askedDecisions]): each waits for your
  /// answer, in Needs you, in the caller's project, as [open] opens one.
  /// Returns what the hook tells the agent as it denies the call
  /// ([askedReason]): the decisions, where their answers come, and that it
  /// asks nothing again. None opens unless all can.
  ///
  /// Throws [AgentException] as [askedDecisions] and [open] do, each logged,
  /// and the hook then lets Claude's own dialog through: a member's, among
  /// them, which goes to its coordinator as its stop (S55).
  Future<String> ask(String token, String input) async {
    try {
      final asked = askedDecisions(input);
      final ids = <String>[];
      for (final decision in asked) {
        // Claude's labels stay as it wrote them (quiet.md).
        final line = await open(
          token,
          topic: decision.topic,
          kind: decision.kind,
          waits: true,
          markdown: decision.markdown,
          addresses: false,
        );
        ids.add(line.split(' · ').first);
      }
      return askedReason(ids);
    } on AgentException catch (error) {
      _log(
        'an AskUserQuestion left to its dialog, no decision opened: '
        '${error.message}',
      );
      rethrow;
    }
  }

  /// Runs [write] after the writes before it, in the order the server
  /// took them. It waits for no read: no stream reads a decision's or a
  /// page's files, which the server holds (S527; chat-open/p2 A).
  Future<T> _write<T>(Future<T> Function() write) => _writes.run(write);

  /// [read] of each of [rows], in their order, at once within the
  /// server's bound on the files read ([_files]; S352), as the start reads
  /// the standings it holds. Read one after another, they waited at each
  /// read for whatever else the server's loop ran meanwhile (S91).
  Future<List<T>> _eachRead<R, T>(
    List<R> rows,
    Future<T> Function(R row) read,
  ) => Future.wait([
    for (final row in rows) _files.withResource(() => read(row)),
  ]);

  /// Writes [draft]'s folder with [markdown] as its v1.md, its code
  /// references' [lines] before it, and the page's note [copied] as its
  /// thread's first note, already given, its images with it (S84), the
  /// chat's that holds the page and so the question, under the topic's
  /// next code; then its row ([_written]), and tells the watchers
  /// ([_announced]).
  Future<Decision> _open(
    Decision draft,
    String markdown,
    List<DecisionCode> lines, {
    Map<String, Object?>? copied,
    bool addresses = false,
    SaidDay? day,
  }) async => _announced(
    await _written(
      draft,
      markdown,
      lines,
      copied: copied,
      addresses: addresses,
      day: day,
    ),
  );

  /// Writes [draft] as [_open] does, its folder, then its row, and tells no
  /// one of it: a page's publish (S181) tells of its question once its
  /// version is written too ([_announced]), and takes it back when that
  /// fails ([_unwritten]). With [addresses], its folder holds
  /// [_addressesMark] first, and so its [day], in [_dayFile]. Returns its
  /// row.
  Future<Decision> _written(
    Decision draft,
    String markdown,
    List<DecisionCode> lines, {
    Map<String, Object?>? copied,
    bool addresses = false,
    SaidDay? day,
  }) async {
    await _read.future;
    final prefix = draft.kind == DecisionKind.check ? 'c' : 'p';
    final topicFolder = 'decisions/${draft.projectId}/${draft.topic}';
    final code = '$prefix${await _lastNumber(draft, prefix, topicFolder) + 1}';
    final folder = '$topicFolder/$code';
    await Directory('$directory/$folder').create(recursive: true);
    // Its options name their states from v1 on (S181).
    if (addresses) {
      await _writeOnce('$directory/$folder/$_addressesMark', '');
    }
    _addressed[folder] = addresses;
    if (day != null) {
      await _writeOnce('$directory/$folder/$_dayFile', jsonEncode(day));
    }
    // A new decision has no captures to list (S527).
    _captures[folder] = _noCaptures;
    await _writeCode('$directory/$folder', 1, lines);
    await _writeVersion('$directory/$folder', 1, markdown);
    if (copied != null) {
      final note = {
        'kind': 'note',
        'at': copied['at'],
        'id': 'n1',
        'pin': 'q',
        'version': 1,
        'text': copied['text'],
        'chips': ?copied['chips'],
        if (_imagesIn(copied) case final images when images.isNotEmpty)
          'images': images,
      };
      await ThreadFile(
        '$directory/$folder/thread.jsonl',
        held: _threads,
      ).add(note, _now());
    }
    return withSession(
      (session) => NumberedRows.insertRow(
        session,
        draft.copyWith(
          code: code,
          folder: folder,
          watchedUpTo: copied == null ? 0 : 1,
        ),
        numbered: (row, id) => row.copyWith(id: id),
      ),
    );
  }

  /// Keeps [inserted], a decision [_written] wrote, and tells the watchers
  /// of it, its chat its card. Returns its row.
  Future<Decision> _announced(Decision inserted) async {
    _lastNoted[inserted.id!] = inserted.watchedUpTo;
    final row = await _told(inserted);
    if (_cardOf(row) case final card?) _tellChat(row, card);
    // Its open is no event for you: it comes to wait on you, and calls,
    // once its agent's turn ends (S211; CallService).
    return row;
  }

  /// Takes back [inserted], a decision [_written] wrote and told no one of,
  /// as a page's publish that failed after it does (S181): its row, then
  /// its folder, so that its code is the topic's next again. What can't be
  /// taken back is logged: a row left reads as opened once the server
  /// starts again.
  Future<void> _unwritten(Decision inserted) async {
    try {
      await withSession(
        (session) => Decision.db.deleteRow(session, inserted),
      );
      await Directory(
        '$directory/${inserted.folder}',
      ).delete(recursive: true);
      _addressed.remove(inserted.folder);
      _letGo(inserted.folder);
      _lines.remove(inserted.id);
    } on Object catch (error) {
      _log('${_idOf(inserted)} could not be taken back: $error');
    }
  }

  /// The highest number [prefix]'s codes took in [draft]'s topic, by its
  /// rows and by the folders in [topicFolder], those left without a row
  /// included; 0 for none.
  Future<int> _lastNumber(
    Decision draft,
    String prefix,
    String topicFolder,
  ) async {
    final code = RegExp('^$prefix([1-9][0-9]*)\$');
    var last = 0;
    void take(String name) {
      final number = int.tryParse(code.firstMatch(name)?.group(1) ?? '');
      if (number != null && number > last) last = number;
    }

    for (final row in _rows.on(draft.projectId, draft.topic)) {
      take(row.code);
    }
    final folder = Directory('$directory/$topicFolder');
    if (await folder.exists()) {
      await for (final entry in folder.list(followLinks: false)) {
        take(_nameOf(entry));
      }
    }
    return last;
  }

  /// Writes [text] to [path] whole, through a part file beside it, once:
  /// a version already there is never changed.
  static Future<void> _writeOnce(String path, String text) =>
      CallTiming.timed(CallPart.files, () async {
        if (await File(path).exists()) {
          throw StateError('$path is written already');
        }
        await writeFileWhole(path, text, makesFolder: false);
      });

  /// Writes version [version]'s [markdown], as `v<N>.md` in [folder], once
  /// ([_writeOnce]), and holds it as the latest ([_markdowns]).
  Future<void> _writeVersion(
    String folder,
    int version,
    String markdown,
  ) async {
    await _writeOnce('$folder/v$version.md', markdown);
    _markdowns[folder] = (version: version, markdown: markdown);
  }

  /// Writes the [lines] of version [version]'s code references, as
  /// `v<N>.code.json` in [folder], whole, before its `v<N>.md`: one a
  /// version never written left is replaced. Holds them as the latest's
  /// ([_codes]).
  Future<void> _writeCode(
    String folder,
    int version,
    List<DecisionCode> lines,
  ) async {
    final path = _codePath(folder, version);
    await writeFileWhole(
      path,
      jsonEncode([for (final code in lines) code.toJson()]),
      makesFolder: false,
    );
    _codes[folder] = (version: version, lines: List.unmodifiable(lines));
  }

  /// Lets go of what's held of the decision in [folder], its path from the
  /// data directory, as its folder goes.
  void _letGo(String folder) {
    _threads.forget('$directory/$folder');
    _markdowns.remove('$directory/$folder');
    _codes.remove('$directory/$folder');
    _captures.remove(folder);
  }

  /// Version [version] of the caller's decision [id], the latest when
  /// null, as `ruddr decision show` prints it: a line with its id, its
  /// state, whom it waits on while it's open, `on the owner`, or its agent:
  /// `on you` for the caller's own chat's, `on chat:<n>` for another's; an
  /// open check's answer's word (S86), as `answer Approve`; and the
  /// version's number, as `shell/p8 · waiting · on you · v2`; then the
  /// version's Markdown as sent. A
  /// settled one is built first when one of its linked commits is on main
  /// now.
  ///
  /// Throws [AgentException]: `unauthorized` as [open]; `invalid` for an
  /// id that isn't `<topic>/<code>`; `notFound` for no such decision in the
  /// caller's project, or no such version of it.
  Future<String> show(String token, String id, {int? version}) async {
    final caller = await _callerOf(token);
    // As the writes before it leave it; git asked beside them (S600).
    final row = await _followMain(
      await _write(() async => _rowOf(caller, id)),
    );
    final number = version ?? row.latestVersion;
    final markdown = await _versionOf(row, number);
    return '${await _standingLineOf(caller, row)} · v$number\n$markdown';
  }

  /// Where [row] stands, as `ruddr decision show` starts, and `ruddr note
  /// show` of one of its notes (S979): its id, its state, and whom it waits on,
  /// as [show] says.
  Future<String> _standingLineOf(_Caller caller, Decision row) async {
    final whom = switch (row.waitsOn) {
      DecisionWaitsOn.you => ' · on the owner',
      // Its own chat's agent is you; another chat's reads whose it is.
      DecisionWaitsOn.agent when row.chatId == caller.chatId => ' · on you',
      DecisionWaitsOn.agent => ' · on chat:${row.chatId}',
      // Your answer that waits with its page's notes (S136) isn't its
      // agent's yet: it reads as waiting on you.
      null when row.answered != null => ' · on the owner',
      _ => '',
    };
    final answers =
        row.kind == DecisionKind.check &&
            (row.state == DecisionState.waiting ||
                row.state == DecisionState.notBlocking)
        ? ' · answer ${_answerWordOf(row)}'
        : '';
    return '${_idOf(row)} · ${await _stateOf(row)}$whom$answers';
  }

  /// The caller's settled decision [id] as a ruling (L205), as `ruddr
  /// unit release --decision` carries it to a parked unit's member: a
  /// line with its id, what it was settled on and its question, as
  /// `cloud/p9, settled on A: <its question>`; then each option it was
  /// settled on, its heading and its text, as its latest version has
  /// them; then your notes and answers in its thread with words, each
  /// with what it was pinned to or the options it answered, those you
  /// took back left out.
  ///
  /// Throws [AgentException]: as [show] for the caller and [id]; `invalid`
  /// for one not settled, saying what's open on it.
  Future<String> ruling(String token, String id) async {
    final caller = await _callerOf(token);
    final row = _rowOf(caller, id);
    if (row.state != DecisionState.settled &&
        row.state != DecisionState.built) {
      throw _invalid(_openOn(row));
    }
    final blocks = await _blocksOf(row, row.latestVersion);
    final settled = await _settledOn(row);
    final thread = await _threadOf(row);
    final gone = deletedIn(thread);
    final notes = [
      for (final entry in thread)
        if (entry
            case {
              'kind': final String kind,
              'id': final String number,
              'text': final String text,
            }
            when (kind == 'note' || kind == 'answer') &&
                !gone.contains(number) &&
                text.trim().isNotEmpty)
          switch (kind) {
            'answer' =>
              '- $number, with their answer '
                  '${_answeredWordOf(row, (entry['options'] as List?)?.cast<String>() ?? const [])}: '
                  '${text.trim()}',
            _ =>
              '- $number on ${_pinWordOf(entry['pin'] as String?)}: '
                  '${text.trim()}',
          },
    ];
    final on = row.kind == DecisionKind.check
        ? _settledWordOf(row)
        : 'settled on ${settled.isEmpty ? 'none' : settled.join(', ')}';
    return [
      '${_idOf(row)}, $on: ${blocks.first.text}',
      for (final block in blocks.skip(2))
        if (settled.contains(block.id)) ...[
          '${block.id}. ${block.title ?? ''}',
          if (block.text.trim().isNotEmpty) block.text.trim(),
        ],
      if (notes.isNotEmpty) ...["The owner's notes:", ...notes],
    ].join('\n');
  }

  /// What's open on [row], not settled, as a ruling's refusal says it
  /// (L205): withdrawn, waiting on your answer, answered for its agent to
  /// settle, or waiting on its agent's reply to your note.
  static String _openOn(Decision row) {
    final id = _idOf(row);
    if (row.state == DecisionState.withdrawn) {
      return '$id is withdrawn: a ruling is a settled decision';
    }
    final answered = row.answered;
    return switch (row.waitsOn) {
      DecisionWaitsOn.agent when answered != null =>
        "$id isn't settled: the owner answered "
            '${_answeredWordOf(row, [for (final option in answered) option.id])}'
            ', for its agent to settle',
      DecisionWaitsOn.agent =>
        "$id isn't settled: it waits on its agent's reply to the owner's "
            'note',
      _ => "$id isn't settled: it waits on the owner's answer",
    };
  }

  /// The options [options] of an answer to [row], as `A` or `1, 3`: for a
  /// check, its answer's word; `none` for several choices answered with
  /// none.
  static String _answeredWordOf(Decision row, List<String> options) =>
      row.kind == DecisionKind.check
      ? _answerWordOf(row)
      : options.isEmpty
      ? 'none'
      : options.join(', ');

  /// A note's [pin] in words: `the question` for `q`, else the option's
  /// id or the capture's name.
  static String _pinWordOf(String? pin) => switch (pin) {
    'q' || null => 'the question',
    final option => option,
  };

  /// Replaces block [block] of the caller's decision [id] whole with
  /// [markdown], or appends it as the next option, as `ruddr decision
  /// patch` does (patchedDecision): a new version, written once, one more
  /// than the last written. The block's code references are read from the
  /// caller's folder ([codeLinesOf]); the other blocks keep theirs as the
  /// version before kept them, none for one written before they were. It
  /// leaves whom the decision waits on as it was: answered, it still waits
  /// on its agent, which settles it next.
  /// Returns the CLI's line, as `shell/p8 · v2 · block A`.
  ///
  /// Throws [AgentException]: as [show] for the caller and [id]; `invalid`
  /// for a settled decision, and as patchedDecision.
  Future<String> patch(
    String token,
    String id,
    String block,
    String markdown,
  ) async {
    final caller = await _callerOf(token);
    while (true) {
      // Its lines of code read before the write (S600), and again when the
      // decision got a version meanwhile.
      final from = _openRowOf(caller, id);
      final (:patched, :code) = await _patchedOf(
        from,
        block,
        markdown,
        folder: caller.folder,
      );
      final line = await _write(() async {
        final row = _openRowOf(caller, id);
        if (row.latestVersion != from.latestVersion) return null;
        final version = await _nextVersion(row);
        await _writeCode('$directory/${row.folder}', version, code);
        await _writeVersion('$directory/${row.folder}', version, patched);
        final added = await _addToThread(row, {
          'kind': 'patch',
          'block': block,
          'version': version,
        });
        await _update(
          row.copyWith(latestVersion: version),
          (t) => [t.latestVersion],
        );
        // Patched while it waits on you, it's an event for you (S89, S211).
        if (row.waitsOn == DecisionWaitsOn.you) {
          unawaited(
            agents?.forYou(row.chatId, ForYouKind.decision, added.at),
          );
        }
        return '${_idOf(row)} · v$version · block $block';
      });
      if (line != null) return line;
    }
  }

  /// [row]'s latest version with [block] as [markdown] has it
  /// ([patchedDecision]), and its code references' lines: the block's read
  /// from [folder] now, the others' as that version keeps them.
  Future<({String patched, List<DecisionCode> code})> _patchedOf(
    Decision row,
    String block,
    String markdown, {
    required String folder,
  }) async {
    final addresses = await _hasAddresses(row);
    final patched = patchedDecision(
      await _versionOf(row, row.latestVersion),
      row.kind,
      block,
      markdown,
      addresses: addresses,
    );
    final kept = await _codeOf(row, row.latestVersion) ?? const [];
    return (
      patched: patched,
      code: [
        for (final written in decisionBlocks(
          patched,
          row.kind,
          addresses: addresses,
        ).skip(1))
          if (written.id == block)
            ...await codeLinesOf(written, folder)
          else
            ...kept.where((code) => code.block == written.id),
      ],
    );
  }

  /// Copies the PNGs at [paths], absolute, into the caller's decision
  /// [id]'s captures, as `ruddr decision capture` does: each under its own
  /// name, `<option>.<state>.<width>.<theme>.png`, its option one of the
  /// latest version's in either case, kept in lower case; one of a name
  /// already there replaces it. Returns the CLI's line, as `16 captures:
  /// a, b × phone, desktop × 2560, 1920 × light, dark`, or `8 captures
  /// replaced on a`, then each screen one option has and another lacks
  /// across all its captures, as `· b has none at phone · 2560 · light`.
  ///
  /// Throws [AgentException]: as [show] for the caller and [id]; `invalid`
  /// for a settled decision, a check, no paths, a path that isn't absolute,
  /// a name not so, an option the decision hasn't, or a file that is no
  /// PNG. Nothing is copied then.
  Future<String> addCaptures(
    String token,
    String id,
    List<String> paths,
  ) async {
    final caller = await _callerOf(token);
    if (paths.isEmpty) throw _invalid('capture needs the PNGs to add');
    final folder = '$directory/${_openRowOf(caller, id).folder}/captures';
    return _making.run(folder, () async {
      final from = _openRowOf(caller, id);
      final named = await _capturesNamed(from, paths);
      // Copied beside the captures there before the write (S600), which
      // puts each in its place.
      final parts = <String, File>{};
      try {
        await Directory(folder).create();
        for (final MapEntry(key: name, value: path) in named.entries) {
          parts[name] = await File(path).copy('$folder/$name.part');
        }
        return await _write(() async {
          final row = _openRowOf(caller, id);
          final added = <String>[];
          final replaced = <String>[];
          for (final name in named.keys) {
            final target = '$folder/$name';
            (await File(target).exists() ? replaced : added).add(name);
            await parts.remove(name)!.rename(target);
          }
          await _tellCaptures(row);
          final gaps = _gapsOf(
            await _optionsOf(row),
            (await _capturesOf(row)).names,
          );
          final line = _capturedLine(added, replaced);
          return gaps.isEmpty ? line : '$line · $gaps';
        });
      } finally {
        for (final part in parts.values) {
          await part.delete();
        }
      }
    });
  }

  /// The options of [row]'s latest version, in lower case, as its captures
  /// name them.
  Future<List<String>> _optionsOf(Decision row) async => [
    for (final block in (await _blocksOf(row, row.latestVersion)).skip(2))
      block.id.toLowerCase(),
  ];

  /// The PNGs at [paths] by the name each takes among [row]'s captures
  /// ([addCaptures]).
  ///
  /// Throws [AgentException] `invalid`, as [addCaptures] does.
  Future<Map<String, String>> _capturesNamed(
    Decision row,
    List<String> paths,
  ) async {
    if (row.kind == DecisionKind.check) {
      throw _invalid('a check has no options to capture');
    }
    final options = await _optionsOf(row);
    final named = <String, String>{};
    for (final path in paths) {
      if (!path.startsWith('/')) throw _invalid('$path is no absolute path');
      final name = path.substring(path.lastIndexOf('/') + 1);
      final match = _captureName.firstMatch(name);
      if (match == null) {
        throw _invalid(
          '"$name" is no capture\'s name: one is '
          '<option>.<state>.<width>.<theme>.png',
        );
      }
      final option = match.group(1)!.toLowerCase();
      if (!options.contains(option)) {
        throw _invalid('"$name" is of no option of ${_idOf(row)}');
      }
      if (!await _holdsPng(path)) throw _invalid('$path is no PNG');
      named['$option${name.substring(option.length)}'] = path;
    }
    return named;
  }

  /// Puts the caller's decision [id], not blocking, in Needs you, as
  /// `ruddr decision wait` does: its agent waits for your answer now.
  /// Returns the CLI's line, `shell/p17 · waiting · in Needs you`, for one
  /// waiting already too.
  ///
  /// Throws [AgentException]: as [show] for the caller and [id]; `invalid`
  /// for a settled decision.
  Future<String> wait(String token, String id) async {
    final caller = await _callerOf(token);
    return _write(() async {
      final row = _openRowOf(caller, id);
      if (row.state == DecisionState.notBlocking) {
        await _update(
          row.copyWith(state: DecisionState.waiting, goesOnWith: null),
          (t) => [t.state, t.goesOnWith],
        );
      }
      return '${_idOf(row)} · waiting · in Needs you';
    });
  }

  /// Settles the caller's decision [id] on [options], as `ruddr decision
  /// settle` does: one option of one choice, any of several, none for a
  /// check's Done. The chosen options' captures are kept and the rest
  /// deleted, and one with a linked commit on main now is built. Returns
  /// the CLI's line, as `shell/p8 · settled on A · 8
  /// captures kept, 8 deleted`, or `round2/c1 · done` for a check.
  ///
  /// Throws [AgentException]: as [show] for the caller and [id]; `invalid`
  /// for a settled decision, an option the latest version hasn't, or a
  /// count of options its kind doesn't take.
  Future<String> settle(String token, String id, List<String> options) async {
    final caller = await _callerOf(token);
    while (true) {
      // Whether it's built as it settles, git asked before the write
      // (S600), and again when commits were linked to it meanwhile.
      final from = _openRowOf(caller, id);
      final commits = await _commitsOf(from);
      final onMain = await _anyOnMain(from.projectId, commits);
      final line = await _write(() async {
        final row = _openRowOf(caller, id);
        if ((await _commitsOf(row)).length != commits.length) return null;
        return _settle(row, options, onMain: onMain);
      });
      if (line != null) return line;
    }
  }

  /// [settle]'s write of [row], built too when one of its commits is
  /// [onMain]. Returns the CLI's line.
  Future<String> _settle(
    Decision row,
    List<String> options, {
    required bool onMain,
  }) async {
    final chosen = await _chosenOf(
      row,
      row.latestVersion,
      options,
      forCheck:
          'a check settles on no option: its one answer is '
          '${_answerWordOf(row)}',
    );
    if (row.kind == DecisionKind.one && chosen.length != 1) {
      throw _invalid('${_idOf(row)} settles on one option');
    }
    await _addToThread(row, {'kind': 'settle', 'options': chosen});
    var kept = 0;
    var deleted = 0;
    for (final name in (await _capturesOf(row)).names) {
      final option = name.substring(0, name.indexOf('.'));
      if (chosen.any((id) => id.toLowerCase() == option)) {
        kept++;
      } else {
        await File('$directory/${row.folder}/captures/$name').delete();
        deleted++;
      }
    }
    if (deleted > 0) await _tellCaptures(row);
    final settled = await _update(
      row.copyWith(state: DecisionState.settled, goesOnWith: null),
      (t) => [t.state, t.goesOnWith],
    );
    // One whose linked commit is on main already is built in this same
    // write, as a link builds it, so that no read sees it settled between
    // (S545).
    if (onMain) {
      await _tellOrder(settled);
      await _built(settled);
    }
    if (row.kind == DecisionKind.check) {
      return '${_idOf(row)} · ${_settledWordOf(row)}';
    }
    return '${_idOf(row)} · settled on '
        '${chosen.isEmpty ? 'none' : chosen.join(', ')} · '
        '${_count(kept, 'capture')} kept, $deleted deleted';
  }

  /// Takes back the caller's chat's decision [id], opened by mistake, with
  /// [reason], as `ruddr decision withdraw` does (S83): an entry of its
  /// thread with the reason, then its row withdrawn, which tells every
  /// device it waits on no one ([_turnIn]). It reads Withdrawn from then
  /// on, never settled and never as your answer, and takes only notes and
  /// replies. Returns the CLI's line, as `shell/p8 · withdrawn`.
  ///
  /// Throws [AgentException]: as [show] for the caller and [id]; `invalid`
  /// for no [reason], a decision another chat opened, as [reply] refuses
  /// it, a settled or withdrawn one, or one you answered, even once its
  /// agent replied to that answer.
  Future<String> withdraw(String token, String id, String reason) async {
    final caller = await _callerOf(token);
    final text = trimmedMarkdown(reason);
    if (text.isEmpty) throw _invalid('withdraw needs its reason');
    return _write(() async {
      final row = _openRowOf(caller, id);
      if (row.chatId != caller.chatId) {
        throw _invalid(
          '${_idOf(row)} is another chat\'s decision: only its own agent '
          'withdraws it',
        );
      }
      if (_answerIn(await _threadOf(row)) case final answer?) {
        throw _invalid(
          '${_idOf(row)} was answered, $answer: one the owner answered is '
          'never withdrawn; settle it on their answer',
        );
      }
      await _withdraw(row, reason: text);
      return '${_idOf(row)} · withdrawn';
    });
  }

  /// Withdraws [row], open, with [reason], none for its page's drop
  /// ([PageService.drop]): its thread's entry, then its row, every device
  /// told; a start writes the row a stop between them left behind
  /// ([_closedRecovered]).
  Future<Decision> _withdraw(Decision row, {String? reason}) async {
    await _addToThread(row, {'kind': 'withdraw', 'text': ?reason});
    return _update(
      row.copyWith(state: DecisionState.withdrawn, goesOnWith: null),
      (t) => [t.state, t.goesOnWith],
    );
  }

  /// The id of your first answer in [thread], as `n2`, one you took back
  /// while it waited aside (S136); null for none. Unlike your answer while
  /// it waits on its agent ([_turnIn]), one stays once its agent replied.
  static String? _answerIn(List<Map<String, Object?>> thread) {
    final gone = deletedIn(thread);
    return [
      for (final entry in thread)
        if (entry case {
          'kind': 'answer',
          'id': final String id,
        } when !gone.contains(id))
          id,
    ].firstOrNull;
  }

  /// Links [commits] to the caller's decision [id], as `ruddr decision
  /// link` does, and tells [get]'s streams of it its commits now. Each is
  /// of the first repository that holds it (S702): the project's own; that
  /// of [folder], where the command ran, which a CLI built before it
  /// doesn't say; then those of the folders of the project's chats
  /// ([_gitDirsOfChats]). A settled one is built once one of the commits
  /// linked to it is on its repository's main branch ([_mainOf]), as this
  /// link, a restart or a read of it finds it. Returns the CLI's line, as
  /// `search/p2 · built · 3 commits`, or `shell/p8 · settled on A · 3
  /// commits, none on main yet`, by that branch's name.
  ///
  /// Throws [AgentException]: as [show] for the caller and [id]; `invalid`
  /// for a chat in no project, whose folder no project's repository holds
  /// (S355), no commits, one that isn't 7 to 40 hex digits, a project with
  /// no git repository, or a commit none of them has.
  Future<String> link(
    String token,
    String id,
    List<String> commits, {
    String? folder,
  }) async {
    final caller = await _callerOf(token);
    if (caller.projectId == null) {
      throw _invalid(
        'your chat is in no project: no repository holds the commits to link',
      );
    }
    if (commits.isEmpty) throw _invalid('link needs the commits');
    for (final commit in commits) {
      if (!_commit.hasMatch(commit)) {
        throw _invalid('"$commit" is no commit: one is 7 to 40 hex digits');
      }
    }
    final from = _rowOf(caller, id);
    final own = await _gitDirOrNull(from.projectId);
    final here = folder == null ? null : await _gitDirIn(folder);
    late final ofChats = _gitDirsOfChats(from.projectId);
    final elsewhere = <String, String>{};
    for (final commit in commits) {
      final gitDir =
          await _holderOf(commit, {?own, ?here}) ??
          await _holderOf(commit, await ofChats);
      if (gitDir == null) {
        throw _notHeld(commit, own: own, others: {?here, ...await ofChats});
      }
      if (gitDir != own) elsewhere[commit] = gitDir;
    }
    final row = await _link(from, commits, elsewhere: elsewhere);
    final count = _count((await _commitsOf(row)).length, 'commit');
    return switch (row.state) {
      DecisionState.built => '${_idOf(row)} · built · $count',
      DecisionState.settled =>
        '${_idOf(row)} · ${await _stateOf(row)} · $count, '
            'none on ${await _mainNamesOf(row)} yet',
      _ => '${_idOf(row)} · ${await _stateOf(row)} · $count',
    };
  }

  /// The refusal of [commit], which neither the project's [own] repository
  /// holds nor one of [others], each looked in, named by its folder.
  static AgentException _notHeld(
    String commit, {
    required String? own,
    required Set<String> others,
  }) {
    final looked = [
      if (own != null) 'the project\'s repository',
      for (final gitDir in others)
        if (gitDir != own)
          _nameOfPath(
            gitDir.endsWith('/.git')
                ? gitDir.substring(0, gitDir.length - '/.git'.length)
                : gitDir,
          ),
    ];
    return _invalid(
      looked.isEmpty
          ? 'your project has no git repository'
          : 'no commit $commit in ${looked.join(', nor in ')}',
    );
  }

  /// Links [commits] to [from], in a write of its own: a line of its
  /// thread, [at] when given, which names by its git directory the
  /// repository of each commit held [elsewhere] than its project's (S702);
  /// [get]'s streams told its commits now; and its row, built when it's
  /// settled and one is on its repository's `main`.
  Future<Decision> _link(
    Decision from,
    List<String> commits, {
    required Map<String, String> elsewhere,
    DateTime? at,
  }) async {
    final entry = {
      'kind': 'link',
      'at': ?at?.toUtc().toIso8601String(),
      'commits': commits,
      if (elsewhere.isNotEmpty) 'repositories': elsewhere,
    };
    // What git says of them, before the write (S600): whether one linked
    // is on main, and their subjects, which the write tells.
    final all = _commitsIn([...await _threadOf(from), entry]);
    final onMain =
        from.state == DecisionState.settled &&
        await _anyOnMain(from.projectId, all);
    await _linked.of(from.projectId, all, again: true);
    final linked = await _write(() async {
      final row =
          _rows[from.id!] ??
          (throw _notFound('no decision ${_idOf(from)} in your project'));
      await _addToThread(row, entry);
      _tell(
        row,
        DecisionViewEvent(
          kind: DecisionViewEventKind.commits,
          commits: await _linkedCommitsOf(row),
        ),
      );
      // Its commits: on its row as it is built, else told on their own.
      return onMain && row.state == DecisionState.settled
          ? _built(row)
          : _told(row);
    });
    // One settled while git was asked is built as any settled one is.
    return from.state == DecisionState.settled ? linked : _followMain(linked);
  }

  /// Replies to your note or answer [note] in the thread of the caller's
  /// decision [id] with [markdown], as `ruddr decision reply` does, in any
  /// state, settled included. A reply on a decision its agent waits for
  /// calls you, once; any reply marks the decision's row until the app
  /// shows it to you (decisions.md, A reply calls once, on a waiting
  /// decision). On an open one it waits on you again, and takes your
  /// answer. Returns the CLI's line: the reply's id, as `n2`.
  ///
  /// Throws [AgentException]: as [show] for the caller and [id]; `invalid`
  /// for blank [markdown], or a decision another chat opened: only its own
  /// agent replies, and on the server's own, the agent your notes on it
  /// reach ([_heardIn]); `notFound` for no note or answer [note] in it.
  Future<String> reply(
    String token,
    String id,
    String note,
    String markdown,
  ) async {
    final caller = await _callerOf(token);
    final text = trimmedMarkdown(markdown);
    if (text.isEmpty) throw _invalid('reply needs its Markdown');
    return _write(() async {
      final row = _rowOf(caller, id);
      if (_heardIn(row) != caller.chatId) {
        throw _invalid(
          '${_idOf(row)} is another chat\'s decision: only its own agent '
          'replies',
        );
      }
      final thread = await _threadOf(row);
      if (!thread.any(
        (entry) =>
            entry['id'] == note &&
            (entry['kind'] == 'note' || entry['kind'] == 'answer'),
      )) {
        throw _notFound('${_idOf(row)} has no note or answer $note');
      }
      final added = await _addToThread(row, {
        'kind': 'reply',
        'id': 'n${nextEntryNumber(thread)}',
        'replyTo': note,
        'text': text,
        'calls': row.state == DecisionState.waiting,
      });
      if (!row.replyUnseen) {
        await _update(row.copyWith(replyUnseen: true), (t) => [t.replyUnseen]);
      } else {
        await _toldIfMoved(row);
      }
      // Its agent's reply, which puts it back to you, is an event for you
      // (S89, S211), as its call is when it calls.
      unawaited(agents?.forYou(row.chatId, ForYouKind.reply, added.at));
      return added.id!;
    });
  }

  /// Types into chat [chatId]'s agent your notes and answers it is owed, on
  /// its own decisions, and your [questions] on its state (S893): in one
  /// message ([typedNote]), a line each, oldest first, at once and through its
  /// lane, as a message is typed ([AgentService.typeFor]). Once hc takes them
  /// they count as given, so none goes twice. What hc doesn't take stays owed,
  /// and goes in once the agent is ready again ([AgentService.readyChats]), as
  /// does what a paused agent, or one with no terminal, is owed once it's back
  /// and ready: yours wake it as they go ([_yoursCame]; S462), the rest wait
  /// for it. One that pauses takes yours alone, up to its mark, and the rest
  /// once it's back (S685). One that waits on you, on an Allow? or a question,
  /// takes them all once you answered, at work too (S916). What found its agent
  /// taking no typing waits for that ready, and a later note goes with it then,
  /// never before it (S236). Yours that you wrote before a message held for that
  /// agent goes in ahead of it, by that message's own line ([typeBefore]; S967),
  /// and what you wrote after it here, once none is held.
  ///
  /// A routine's run goes by itself, a message whole, once nothing else is
  /// owed (S682): one at each of its agent's rests, as each opens a turn;
  /// never into one that pauses, as it isn't yours (S685). One whose
  /// routine starts its chat fresh does so first, and goes in once the new
  /// session is ready (S705; [OwedRuns.textOf]).
  Future<void> _typeOwed(int chatId) async {
    final agents = this.agents;
    if (agents == null ||
        !_free(chatId) ||
        _waitsReady.contains(chatId) ||
        _asking.containsKey(chatId) ||
        !_owes(chatId)) {
      return;
    }
    try {
      if (agents.recordOf(chatId) != null) {
        await _rememberOnce(chatId);
      }
      // Whether it pauses, and takes yours alone (S685).
      var yoursAlone = false;
      final going = await _write<_Going?>(
        () async {
          if (!_free(chatId) ||
              _waitsReady.contains(chatId) ||
              _asking.containsKey(chatId)) {
            return null;
          }
          // One moving to another agent takes it once that one is in,
          // and the one it leaves none (S650).
          final takes = agents.takesTyping(chatId);
          if (!takes && !agents.takesTyping(chatId, yours: true)) {
            _waitsReady.add(chatId);
            return null;
          }
          yoursAlone = !takes;
          final owed = await _owedTo(chatId, yoursAlone: yoursAlone);
          final run = owed.lines.isEmpty && !yoursAlone
              ? _runFor(chatId)
              : null;
          if (owed.lines.isEmpty) {
            // Only the server's own Done is past what went in, its notes
            // before it given: given now, typed into no agent (S236).
            await _given(owed.upTo, const {});
            if (run == null) return null;
          }
          _typing.add(chatId);
          _readyMeanwhile.remove(chatId);
          return run ?? _goingOf(owed);
        },
      );
      if (going == null) return;
      final taken = await _goIn(
        chatId,
        going,
        (text, gives) => agents.typeFor(
          chatId,
          text,
          yours: yoursAlone,
          gives: gives,
        ),
      );
      // Marked as they went, its agent takes them once it's back, woken for
      // yours as a paused one is (S685).
      if (!taken && yoursAlone) unawaited(_wakeFor(chatId));
      // What came while they went in goes next; what hc didn't take, once
      // the agent is ready again, as it may have been meanwhile.
      if (_readyMeanwhile.remove(chatId) || taken) await _typeOwed(chatId);
    } on Object catch (error) {
      _log('could not type chat $chatId\'s notes: $error');
    }
  }

  /// What goes in of [owed] ([_owedTo]), one message, and what counts as given
  /// once it did.
  _Going _goingOf(_Owed owed) => (
    text: () async => typedNote(owed.lines),
    gives: _Gives(
      upTo: owed.upTo,
      pagesUpTo: owed.pagesUpTo,
      drafts: owed.drafts,
      questionsUpTo: owed.questionsUpTo,
      lines: {
        for (final MapEntry(key: name, value: source) in _keptSources.entries)
          name: ?owed.asked[source],
      },
    ),
    given: () => _given(owed.upTo, owed.pagesUpTo, owed.drafts),
    linesGiven: () async {
      await questions?.given(owed.questionsUpTo);
      for (final MapEntry(key: source, value: ids) in owed.asked.entries) {
        await source.given(ids);
      }
    },
  );

  /// Has [type] type [going] into chat [chatId]'s agent, whose notes are held
  /// from others meanwhile ([_typing]), and keeps it given where that says it went
  /// in. Returns whether it did.
  Future<bool> _goIn(
    int chatId,
    _Going going,
    Future<bool> Function(String text, String gives) type,
  ) => _goingIn.run(chatId, () async {
    var taken = false;
    try {
      if (await going.text() case final text?) {
        taken = await type(text, going.gives.written);
      }
    } on Object catch (error) {
      _log('chat $chatId\'s agent didn\'t take its notes: $error');
    }
    try {
      if (taken) {
        Future<void>? linesGiven;
        await _write(() async {
          await going.given();
          linesGiven = _linesGiven.run(going.linesGiven);
        });
        // Beside the writes, which wait for no other lock (L589): until
        // it's kept, the chat is typed nothing more, so no line goes
        // twice.
        await linesGiven;
        agents!.marked(chatId, going.gives.written);
      }
    } finally {
      _typing.remove(chatId);
      if (!_typingEnded.isClosed) _typingEnded.add(chatId);
    }
    return taken;
  });

  @override
  bool owesYours(int chatId) => _owesYours(chatId);

  /// As a message you sent waits for chat [chatId]'s agent, what you wrote before
  /// it goes in ahead of it (S967): typed by the line that message stands in,
  /// where [_typeOwed] would wait for that line to be empty. It holds what
  /// [_typeOwed] does meanwhile, so nothing of yours goes twice. None goes in as
  /// the server stops, and that message waits with it for the next start.
  @override
  Future<bool?> typeBefore(
    int chatId, {
    required DateTime? before,
    required Future<bool> Function(String text, String gives) type,
  }) async {
    await _rememberOnce(chatId);
    while (true) {
      await _freed(chatId);
      if (_closed) return false;
      final (:free, :going) = await _write(() async {
        if (!_isFreed(chatId)) return (free: false, going: null);
        final owed = await _owedTo(chatId, yoursAlone: true, before: before);
        if (owed.lines.isEmpty) return (free: true, going: null);
        _typing.add(chatId);
        _readyMeanwhile.remove(chatId);
        return (free: true, going: _goingOf(owed));
      });
      if (!free) continue;
      if (going == null) return null;
      final taken = await _goIn(chatId, going, type);
      // What came while they went in goes next.
      if (_readyMeanwhile.remove(chatId)) unawaited(_typeOwed(chatId));
      return taken;
    }
  }

  /// The run chat [chatId]'s agent is owed next ([runs]); none for none
  /// owed.
  _Going? _runFor(int chatId) {
    final next = runs?.owedTo(chatId).firstOrNull;
    if (next == null) return null;
    return (
      text: () => runs!.textOf(next.id),
      gives: _Gives(run: (id: next.id, due: next.at)),
      given: () async {},
      linesGiven: () => runs!.given([next.id]),
    );
  }

  /// Marks given what a server before typed into chat [chatId]'s agent and was
  /// killed before it marked (S853; [AgentService.givesOf]): it's its ask's from
  /// there, whose line tells whether it went in, and which goes in again if it
  /// didn't. So nothing is typed as owed a second time.
  Future<void> _remember(int chatId) async {
    final agents = this.agents!;
    for (final written in agents.givesOf(chatId)) {
      final gives = _Gives.read(written);
      if (gives == null) continue;
      Future<void>? linesGiven;
      await _write(() async {
        // None of a decision or a page deleted since.
        await _given(
          {...gives.upTo}..removeWhere((id, _) => !_rows.containsKey(id)),
          {...gives.pagesUpTo}
            ..removeWhere((id, _) => !pages._rows.containsKey(id)),
          gives.drafts,
        );
        linesGiven = _linesGiven.run(() async {
          await questions?.given(gives.questionsUpTo);
          for (final MapEntry(key: name, value: ids) in gives.lines.entries) {
            await _keptSources[name]?.given(ids);
          }
          if (gives.run case (:final id, :final due)) {
            await runs?.given([id], due: due);
          }
        });
      });
      await linesGiven;
      agents.marked(chatId, written);
      _log(
        'marked given what chat $chatId\'s agent was typed before the start',
      );
    }
  }

  /// [_remember] of chat [chatId], once in this server's life; one that failed,
  /// as on a full disk, again before the next typing.
  Future<void> _rememberOnce(int chatId) async {
    final remembering = _remembered[chatId] ??= _remember(chatId);
    try {
      await remembering;
    } on Object {
      _remembered.removeWhere((_, it) => identical(it, remembering));
      rethrow;
    }
  }

  /// Each chat's [_remember] under way, or done.
  final _remembered = <int, Future<void>>{};

  /// Whether nothing stands before typing chat [chatId]'s notes: none of
  /// them goes in now.
  bool _free(int chatId) => !_typing.contains(chatId);

  /// Whether lines go into chat [chatId]'s agent typed now, hc's answer
  /// not yet kept: once not, those typed in count as given, if hc took
  /// them.
  bool typingInto(int chatId) => _typing.contains(chatId);

  /// Whether chat [chatId]'s agent is owed anything: one of yours
  /// ([_owesYours]), or a line of the server's, a member's ask or a unit's.
  bool _owes(int chatId) =>
      _owesYours(chatId) ||
      _lineSources.any((source) => source.owes(chatId)) ||
      (runs?.owes(chatId) ?? false);

  /// Whether what chat [chatId]'s agent is owed is work (S783), or a unit
  /// it's to be handed next. It starts one at rest with no process.
  bool _workWaits(int chatId) =>
      _owesYours(chatId) ||
      _lineSources.any((source) => source.owes(chatId)) ||
      (runs?.owes(chatId) ?? false) ||
      (teamUnits?.handsNext(chatId) ?? false);

  /// Whether chat [chatId]'s agent is owed one of yours: a note or an
  /// answer on its decisions, one not typed in yet, that doesn't wait to
  /// be sent with its page's notes (S81), a note or a write on its page
  /// or review, or a question on its state (S893).
  bool _owesYours(int chatId) =>
      _rows.values.any(
        (row) => _heardIn(row) == chatId && _givenOf(row).owesAny,
      ) ||
      pages._owes(chatId) ||
      (questions?.owes(chatId) ?? false);

  /// What chat [chatId]'s agent is owed came, a member's ask or a unit's
  /// line, or yours ([_yoursCame]): it's typed in.
  void _noteCame(int chatId) => _inOrder.tell(() {
    if (_workWaits(chatId)) agents?.startsForWork(chatId);
    unawaited(_typeOwed(chatId));
  });

  /// You asked chat [chatId]'s agent one of [questions], known as [key]
  /// among yours, as `state:4:q2`: it goes in as your note does, in its
  /// place in the order the server took them ([takenAt]).
  void questionAsked(int chatId, String key) {
    _took(key);
    _yoursCame(chatId);
  }

  /// The place of the one of yours known as [key] in the order the server
  /// took them since it started, 0 for one from before.
  int takenAt(String key) => _takenOrder[key] ?? 0;

  /// One of yours went to chat [chatId]'s agent, a note or an answer on its
  /// decision, a note or a write on its page or review, or a question on its
  /// state: it's typed in, and an agent asleep, paused or ended, wakes for it
  /// as your message wakes it ([AgentService.wakeForNote]; S462, SPEC §21),
  /// taking it once it's ready. Only yours wake it: an agent's lines and the
  /// server's never do. With another agent picked to take the chat over, it's asked first
  /// whether that one takes it, and typed once that's answered, as a line
  /// owed meanwhile waits for it too ([_asking]; S650, the coordinator's
  /// ruling): a yes moves the chat, and it goes into that agent alone.
  void _yoursCame(int chatId) {
    _asking.update(chatId, (asks) => asks + 1, ifAbsent: () => 1);
    _inOrder.tell(() {
      unawaited(
        _wakeFor(chatId).whenComplete(() {
          final asks = _asking[chatId]! - 1;
          if (asks == 0) {
            _asking.remove(chatId);
            if (!_typingEnded.isClosed) _typingEnded.add(chatId);
          } else {
            _asking[chatId] = asks;
          }
          _noteCame(chatId);
        }),
      );
    });
  }

  /// Wakes chat [chatId]'s agent for yours ([_yoursCame]): why it wakes
  /// nothing, as for an archived chat, is logged, and so is its failure.
  Future<void> _wakeFor(int chatId) async {
    try {
      if (await agents?.wakeForNote(chatId) case final why?) {
        _log('your note waits for chat $chatId, waking nothing: $why');
      }
    } on Object catch (error) {
      _log('could not wake chat $chatId for your note: $error');
    }
  }

  /// The chat whose agent your notes and answers on [row] are typed into:
  /// its own, for a decision its agent opened; for the server's own (S146,
  /// S222), the coordinator of the chat it's in, or that chat itself where
  /// it has none, as a coordinator's (S236): the one its question asks
  /// for. That agent replies in its thread; your answer settles the
  /// server's own all the same.
  int _heardIn(Decision row) => _serverChecks.contains(row.id)
      ? agents?.chat(row.chatId)?.coordinatorChatId ?? row.chatId
      : row.chatId;

  /// Whether [entry] is your Done on [row], the server's own check: the
  /// server acts on it (S146), and types it into no agent (S236).
  bool _isServersDone(Decision row, Map<String, Object?> entry) =>
      entry['kind'] == 'answer' &&
      row.kind == DecisionKind.check &&
      _serverChecks.contains(row.id);

  /// How far [row]'s agent was given your notes and answers on it: while
  /// it's a page's question whose notes go together, each waits for Send
  /// notes or your answer.
  GivenYours _givenOf(Decision row) => GivenYours(
    latest: _lastNoted[row.id] ?? 0,
    given: row.watchedUpTo,
    sent: () => pages._isQuestionWithNotesTogether(row) ? row.sentUpTo : null,
  );

  /// Keeps that yours numbered [wentIn] on [row] went into its agent.
  Future<void> _wentIn(Decision row, Iterable<int> wentIn) async {
    if (_givenOf(row).movedBy(wentIn) case final last?) {
      await _update(row.copyWith(watchedUpTo: last), (t) => [t.watchedUpTo]);
    }
  }

  /// Your Done [number] on [row], the server's own check, taken by the
  /// server: given at once, unless your notes before it wait for its
  /// coordinator, or go in now: it's given with them once they're in
  /// ([_typeOwed]), or after them when it came as they went.
  Future<void> _takenByServer(Decision row, int number) async {
    final thread = await _threadOf(row);
    final gone = deletedIn(thread);
    final given = _givenOf(row);
    final waits = thread.any((entry) {
      if (entry['kind'] != 'note' || gone.contains(entry['id'])) return false;
      final noted = entryNumberOf(entry['id']);
      return given.isNew(noted) && noted < number;
    });
    if (!waits) await _wentIn(row, [number]);
  }

  /// Whether chat [chatId]'s notes may be typed now: none go in, and its agent is
  /// asked nothing of them ([_asking]).
  bool _isFreed(int chatId) => _free(chatId) && !_asking.containsKey(chatId);

  /// Done once chat [chatId]'s notes may be typed ([_isFreed]), or the server
  /// stops.
  Future<void> _freed(int chatId) async {
    while (!_closed && !_isFreed(chatId)) {
      await _typingEnded.stream.firstWhere(
        (ended) => ended == chatId,
        orElse: () => chatId,
      );
    }
  }

  /// Done once no notes go into chat [chatId]'s agent typed, hc's answer
  /// kept.
  Future<void> _typedInto(int chatId) async {
    while (_typing.contains(chatId)) {
      await _typingEnded.stream.firstWhere((ended) => ended == chatId);
    }
  }

  /// The lines chat [chatId] takes from its own decisions, the pages it holds
  /// and the issues Start gave it. Its decisions', those its agent opened
  /// (decisions.md, Thread and patch): each one's card, at its open
  /// time, then a line for each of your notes and answers and each of its
  /// patches, at its time, never a copy of the talk; none for the settle,
  /// a link or a reply. By time, and a Send's, at its one time, at the
  /// places its send entries keep, the order its agent was given them
  /// ([_inChatOrder]; S494); else the decisions in the order they were
  /// opened, each one's in its thread's order, then the pages'.
  ///
  /// Each decision's and page's are held as they were made (S527;
  /// chat-open/p2 A), and made again for that record alone once it moved:
  /// a chat's are merged from them at each ask, none of their threads
  /// read. Those not made yet, as after a start, are made one record's after
  /// another, the others' work let in between ([_makeLinesOf]; S1008); then all
  /// are taken at one moment, each record's as it stands there, so that whoever
  /// asked is told the rest by [chatLines].
  Future<List<ChatItem>> chatLinesOf(int chatId) async {
    await _read.future;
    // Again for those that moved as the rest were made, however many: a page's
    // questions all do as its notes go at once, no more together.
    while (true) {
      await _makeLinesOf(chatId);
      if (_madeLinesOf(chatId) case final lines?) return lines;
    }
  }

  /// Makes the lines of each record of chat [chatId] that aren't held as it
  /// stands ([_linesOf]), in parts the loop never feels ([LoopTurns]).
  Future<void> _makeLinesOf(int chatId) async {
    final turns = LoopTurns();
    Future<void>? turn() => linesPace?.call() ?? turns.due;
    for (final id in [for (final row in _rows.inChat(chatId)) row.id!]) {
      // A new one's thread is held from its first read, or its first write.
      if (_rows[id] case final row? when !_threads.holds(_threadPathOf(row))) {
        await _threadOf(row);
      }
      if (_rows[id] case final row?) _linesOf(row);
      if (turn() case final due?) await due;
    }
    for (final id in pages._idsIn(chatId)) {
      if (pages._rows[id] case final row?
          when !_threads.holds(pages._threadPathOf(row))) {
        await pages._threadOf(row);
      }
      if (pages._rows[id] case final row?) pages._linesOf(row, chatId);
      if (turn() case final due?) await due;
    }
  }

  /// Chat [chatId]'s lines ([chatLinesOf]), of each of its records as it stands
  /// now, none made for it; null while one's aren't held.
  List<ChatItem>? _madeLinesOf(int chatId) {
    final placed = <_Placed>[];
    for (final row in _rows.inChat(chatId)) {
      final lines = _heldLinesOf(row);
      if (lines == null) return null;
      placed.addAll(lines);
    }
    for (final id in pages._idsIn(chatId)) {
      final row = pages._rows[id];
      if (row == null) continue;
      final lines = pages._heldLinesOf(row, chatId);
      if (lines == null) return null;
      placed.addAll(lines);
    }
    for (final card in reviews._issueLists._cardsIn(chatId)) {
      placed.add((line: card, place: null));
    }
    return [
      for (final (:line, place: _) in _inChatOrder(placed, (each) => each))
        line,
    ];
  }

  /// [row]'s card and lines in its chat ([chatLinesOf]) as held ([_lines]), made
  /// of its row and its thread as they stand, and of whether its page's notes go
  /// together; null once one of those moved, or for none made.
  List<_Placed>? _heldLinesOf(Decision row) => switch (_lines[row.id!]) {
    final held?
        when identical(held.row, row) &&
            identical(held.thread, _threads.now(_threadPathOf(row))) &&
            held.together == pages._isQuestionWithNotesTogether(row) =>
      held.lines,
    _ => null,
  };

  /// [row]'s card and lines in its chat, as held ([_heldLinesOf]), else made
  /// now, and held.
  List<_Placed> _linesOf(Decision row) {
    if (_heldLinesOf(row) case final held?) return held;
    final thread = _threads.now(_threadPathOf(row));
    final together = pages._isQuestionWithNotesTogether(row);
    final lines = <_Placed>[];
    if (_cardOf(row) case final card?) lines.add((line: card, place: null));
    final gone = deletedIn(thread);
    final sends = _sendsIn(thread);
    for (final line in thread) {
      // Most of a thread is talk, which has no line.
      if (!_linedKinds.contains(line['kind'])) continue;
      if (gone.contains(line['id'])) continue;
      final entry = _entryOf(line);
      // A note that waited with its page's comes in as it was sent, and
      // one that waits not yet (S81); so does an answer (S136).
      _Send? send;
      if (entry.kind == DecisionEntryKind.note ||
          entry.kind == DecisionEntryKind.answer) {
        final number = entryNumberOf(entry.id);
        send = _sendOf(sends, number);
        if (send == null && pages._questionWaits(row, number)) continue;
      }
      if (_lineOf(row, entry, at: send?.at) case final item?) {
        lines.add((line: item, place: send?.places[entry.id]));
      }
    }
    _lines[row.id!] = (
      row: row,
      thread: thread,
      together: together,
      lines: List.unmodifiable(lines),
    );
    return lines;
  }

  /// Each chat's cards and lines ([chatLinesOf]), as each comes: a card as
  /// its decision opens, a line as its entry is added, and a note's that
  /// waited with its page's as it's sent (S81).
  Stream<({int chatId, ChatItem line})> get chatLines => _chatLines.stream;

  /// Each of [chatLines] that left its chat, by its id: an issue's card, as
  /// Undo takes the issue back (A688).
  Stream<({int chatId, String id})> get linesGone => _linesGone.stream;

  /// Each new entry of every decision's thread, as it is taken (S51's
  /// calls).
  Stream<({int decisionId, DecisionEntry entry})> get entries => _views.stream
      .where((told) => told.event.kind == DecisionViewEventKind.entry)
      .map((told) => (decisionId: told.decisionId, entry: told.event.entry!));

  /// Each decision or check as an answer of yours to it is taken (S642).
  Stream<int> get yourAnswers => entries
      .where((told) => told.entry.kind == DecisionEntryKind.answer)
      .map((told) => told.decisionId);

  /// Decision [decisionId]'s thread, its entries in order; none for no
  /// such decision (S51's calls).
  Future<List<DecisionEntry>> entriesOf(int decisionId) async {
    await _read.future;
    final row = _rows[decisionId];
    if (row == null) return const [];
    return [for (final line in await _threadOf(row)) _entryOf(line)];
  }

  /// The caller's project's open decisions, waited for or not blocking,
  /// in the order they were opened, as `ruddr decision list --open` prints
  /// them: one line each, its id, its state and its question.
  ///
  /// Throws [AgentException] `unauthorized` as [open].
  Future<String> listOpen(String token) async {
    final caller = await _callerOf(token);
    final lines = <String>[];
    for (final row in _rows.values.toList()) {
      if (row.projectId != caller.place) continue;
      if (row.state != DecisionState.waiting &&
          row.state != DecisionState.notBlocking) {
        continue;
      }
      final question = (await _blocksOf(row, row.latestVersion)).first.text;
      lines.add('${_idOf(row)} · ${_listedState(row)} · $question');
    }
    return lines.isEmpty ? 'no open decisions' : lines.join('\n');
  }

  /// The ids of the caller's project's decisions that [text] finds, as
  /// [search] finds them, the newest first, as `ruddr decision find` prints
  /// them: on one line, or `none found`.
  ///
  /// Throws [AgentException]: `unauthorized` as [open]; `invalid` for
  /// blank [text].
  Future<String> find(String token, String text) async {
    final caller = await _callerOf(token);
    final found = await _matching(text, projectId: caller.place);
    if (found.isEmpty) return 'none found';
    return [for (final match in found) _idOf(_rows[match.decisionId]!)].join(
      ' · ',
    );
  }

  /// The decisions [text] finds, its case aside, in project [projectId],
  /// or in every project when it is null, none of a chat in no project's
  /// among them ([_matching]; S355), or, given chat [chatId], where that
  /// chat's are kept ([ChatPlace.place]), as its Decisions' Find looks: its
  /// project's, or a chat in no project's own. The newest opened come
  /// first, as the app's Find shows them (S46; the decisions page's find
  /// state). A code
  /// jumps: [text] that is a code, as `p8`, finds that code's decisions in
  /// every topic, and an id, as `shell/p8`, its decision, each by its code
  /// with no line, and nothing else. A text that names a topic, as `scroll`,
  /// or as the app writes it, `Review page` for `review-page`, finds that
  /// topic's decisions first, each by its code with no line (decisions/p4
  /// A, L164), then the others that hold it. Any other text, and that one
  /// past its topic, finds each decision by
  /// the first line that holds it, in reading order: its latest version's
  /// question, its context, each option's title then its text, then the
  /// notes, answers and replies of its thread, in the order they came.
  ///
  /// Throws [AgentException]: `notFound` for a [chatId] of no chat, or of
  /// one deleted; `invalid` for blank [text].
  Future<List<DecisionMatch>> search(
    String text, {
    int? projectId,
    int? chatId,
  }) async {
    await _read.future;
    if (chatId == null) return _matching(text, projectId: projectId);
    final chat = await _liveChat(chatId);
    return _matching(text, projectId: chat.place);
  }

  /// Chat [chatId]'s row. Throws [AgentException] `notFound` for an id of
  /// no chat, or of one deleted.
  Future<Chat> _liveChat(int chatId) async {
    final chat = await withSession(
      (session) => Chat.db.findById(session, chatId),
    );
    if (chat == null || chat.deletedAt != null) {
      throw _notFound('no chat $chatId');
    }
    return chat;
  }

  /// The decisions [text] finds in project [projectId], a chat in no
  /// project's place among them ([ChatPlace.place]), or in every project
  /// when it is null, as [search] finds them: never a chat in no project's
  /// then, which shows in its chat alone (S355; agents.md, Chats with no
  /// project).
  Future<List<DecisionMatch>> _matching(
    String text, {
    required int? projectId,
  }) async {
    final wanted = text.trim().toLowerCase();
    if (wanted.isEmpty) throw _invalid('find needs the text to look for');
    final rows = [
      for (final row in _rows.values.toList().reversed)
        if (projectId == null
            ? isProjectPlace(row.projectId)
            : row.projectId == projectId)
          row,
    ];
    DecisionMatch byItsCode(Decision row) =>
        DecisionMatch(decisionId: row.id!, where: MatchedIn.code);
    if (_code.hasMatch(wanted) || _id.hasMatch(wanted)) {
      return [
        for (final row in rows)
          if (row.code == wanted || _idOf(row) == wanted) byItsCode(row),
      ];
    }
    // A topic's name finds its decisions first, by their codes, as no chip
    // narrows the view to a topic (decisions/p4 A, L164).
    final topic = wanted.replaceAll(RegExp(r'\s+'), '-');
    final found = [
      for (final row in rows)
        if (row.topic == topic) byItsCode(row),
    ];
    for (final row in rows) {
      if (row.topic == topic) continue;
      if (await _matchIn(row, wanted) case final match?) found.add(match);
    }
    return found;
  }

  /// Where [row] holds [wanted], in lower case, first, as [search] finds
  /// text that is no code; null for nowhere.
  Future<DecisionMatch?> _matchIn(Decision row, String wanted) async {
    DecisionMatch matched(
      MatchedIn where, {
      String? option,
      required String line,
    }) => DecisionMatch(
      decisionId: row.id!,
      where: where,
      option: option,
      line: line,
    );
    for (final block in await _blocksOf(row, row.latestVersion)) {
      final line =
          _lineHolding(block.title, wanted) ?? _lineHolding(block.text, wanted);
      if (line == null) continue;
      return switch (block.id) {
        'q' => matched(MatchedIn.question, line: line),
        'ctx' => matched(MatchedIn.context, line: line),
        final option => matched(MatchedIn.option, option: option, line: line),
      };
    }
    final thread = await _threadOf(row);
    final gone = deletedIn(thread);
    for (final entry in thread) {
      if (gone.contains(entry['id'])) continue;
      final where = switch (entry['kind']) {
        'note' => MatchedIn.note,
        'answer' => MatchedIn.answer,
        'reply' => MatchedIn.reply,
        _ => null,
      };
      if (where == null) continue;
      if (_lineHolding(entry['text'] as String?, wanted) case final line?) {
        return matched(where, line: line);
      }
    }
    return null;
  }

  /// The first line of [text] that holds [wanted], in lower case, its case
  /// aside, with its ends trimmed; null for none.
  static String? _lineHolding(String? text, String wanted) {
    for (final line in (text ?? '').split('\n')) {
      if (line.toLowerCase().contains(wanted)) return line.trim();
    }
    return null;
  }

  /// Project [projectId]'s decision [id], as `shell/p8`, as it stands now,
  /// with what a row of the Decisions view shows of it; null for none, for
  /// what is no decision's id, or before [start] read the rows.
  Decision? decisionIn(int projectId, String id) {
    final match = _id.firstMatch(id);
    if (match == null) return null;
    return _rows
        .on(projectId, match.group(1)!)
        .where((row) => row.code == match.group(2))
        .firstOrNull;
  }

  /// Done once [start] read the decisions, [decisionIn] giving them from
  /// then on: its listeners are told at once, before [start] returns, so
  /// what they do comes before anything that follows the start. Never done
  /// for a start that failed.
  Future<void> get loaded => _loaded.future;

  /// Each decision's row as it changes, as [watch] tells it, at once: a
  /// listener reads [decisionIn] as it now stands.
  Stream<Decision> get rowChanges =>
      _changes.stream.expand((event) => [?event.decision]);

  /// Every decision's row, then each change, as `decisions.watch` streams
  /// them: each row with what a row of the Decisions view shows of it, as
  /// its folder has it then (S46), and told again as it opens, as its
  /// pointer changes, and as commits are linked to it.
  Stream<DecisionEvent> watch() {
    StreamSubscription<DecisionEvent>? changes;
    var cancelled = false;
    late final StreamController<DecisionEvent> controller;
    void follow() {
      controller.add(
        DecisionEvent(
          kind: DecisionEventKind.snapshot,
          decisions: _rows.values.toList(),
        ),
      );
      changes = _changes.stream.listen(
        controller.add,
        onDone: controller.close,
      );
    }

    controller = StreamController<DecisionEvent>(
      onListen: () async {
        if (_isRead) return follow();
        try {
          await _read.future;
        } on Object catch (error, stack) {
          controller.addError(error, stack);
          await controller.close();
          return;
        }
        if (!cancelled) follow();
      },
      onCancel: () {
        cancelled = true;
        return changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// Decision [decisionId] as the app shows it, as `decisions.get` streams
  /// it: a snapshot first, of version [version], the latest when null,
  /// with its blocks, its code references' lines as kept with it, the
  /// decision's captures' names and its commits with their subjects and
  /// dates, and the thread; then each new entry of the thread, the
  /// captures' names each time they change, a capture replaced included,
  /// and the commits each time some are linked. Taken between two writes, so
  /// the snapshot and the changes after it miss nothing and repeat nothing.
  /// A settled decision is built first when one of its linked commits is
  /// on main now.
  ///
  /// The stream fails with [AgentException] `notFound` for no such
  /// decision, or no such version of it.
  Stream<DecisionViewEvent> get(int decisionId, {int? version}) {
    StreamSubscription<DecisionViewEvent>? changes;
    var cancelled = false;
    late final StreamController<DecisionViewEvent> controller;
    // Its snapshot, in its turn among the writes; or false, with none told
    // yet, for one with commits linked, unless git was [asked] of them.
    Future<bool> told({required bool asked}) => _write(() async {
      final row = await _decisionOf(decisionId);
      if (!asked && (await _commitsOf(row)).isNotEmpty) return false;
      final number = version ?? row.latestVersion;
      final captures = await _capturesOf(row);
      final snapshot = DecisionViewEvent(
        kind: DecisionViewEventKind.snapshot,
        version: DecisionVersion(
          decisionId: decisionId,
          version: number,
          blocks: await _blocksOf(row, number),
          day: await _dayOf(row),
          captures: captures.names,
          captureSizes: captures.sizes,
          code: await _codeOf(row, number),
          commits: await _linkedCommitsOf(row),
        ),
        thread: [
          for (final entry in await _threadOf(row)) _entryOf(entry),
        ],
        seenVersion: row.seenVersion,
      );
      // In the order its watchers are told (S155): what a write
      // before its snapshot tells is in the snapshot, never told it.
      _inOrder.tell(() {
        if (cancelled) return;
        controller.add(snapshot);
        changes = _views.stream
            .where((told) => told.decisionId == decisionId)
            .map((told) => told.event)
            .listen(controller.add, onDone: controller.close);
      });
      return true;
    });
    controller = StreamController<DecisionViewEvent>(
      onListen: () async {
        try {
          if (await told(asked: false)) return;
          // Whether it's built by now, and its commits' subjects, which are
          // held from then on: git is asked with no write waiting (S600).
          await _linkedCommitsOf(
            await _followMain(await _decisionOf(decisionId)),
            again: true,
          );
          await told(asked: true);
        } on Object catch (error, stack) {
          controller.addError(error, stack);
          await controller.close();
        }
      },
      onCancel: () {
        cancelled = true;
        return changes?.cancel();
      },
    );
    return controller.stream;
  }

  /// The decisions of project [projectId], as [watch] has them now, once the
  /// rows kept were read, as [PageService.ofProject] has its pages.
  Future<List<Decision>> ofProject(int projectId) async {
    await _read.future;
    return [
      for (final row in _rows.values)
        if (row.projectId == projectId) row,
    ];
  }

  /// Whose turn [row] is (S621), as the app reads it ([decisionTurnOf]).
  static DecisionTurn? turnOf(Decision row) => decisionTurnOf(
    open:
        row.state == DecisionState.waiting ||
        row.state == DecisionState.notBlocking,
    waitsOn: switch (row.waitsOn) {
      DecisionWaitsOn.you => WaitsOn.you,
      DecisionWaitsOn.agent => WaitsOn.agent,
      DecisionWaitsOn.unknown || null => null,
    },
    answered: row.answered != null,
  );

  /// Whether [question]'s page counts it, on its card and in the lists it's
  /// in (S1007): while it's open, or holds words of yours its agent wasn't
  /// given, which may wait to be sent. Any other is read as it's opened.
  bool isCounted(Decision question) =>
      turnOf(question) != null ||
      _givenOf(question).isNew(_lastNoted[question.id] ?? 0);

  /// Decision [decisionId]'s row as [watch] has it now; null for none
  /// (S154).
  Decision? rowOf(int decisionId) => _rows[decisionId];

  /// What [card], a decision's or a page's in its chat, is named by, as its
  /// row has it (S758): a decision's question, and its code; a page's title,
  /// else its topic. Null for one it doesn't have.
  ({String name, String? code})? cardNameOf(ChatItem card) =>
      switch (card.kind) {
        ChatItemKind.decisionCard => switch (_rows[card.decisionId]) {
          final row? => (name: row.question ?? row.topic, code: row.code),
          null => null,
        },
        ChatItemKind.pageCard => switch (pages.rowOf(card.pageId!)) {
          final page? => (name: page.title ?? page.topic, code: null),
          null => null,
        },
        ChatItemKind.issueCard => switch (card.issue) {
          final issue? => (name: issue.title, code: '#${issue.number}'),
          null => null,
        },
        _ => null,
      };

  /// Decision [decisionId] as a chat's model holds it (S154): its row as
  /// [watch] has it, its latest version as [get]'s snapshot has it, and its
  /// thread, all of them as the server holds them (S527; chat-open/p2 A),
  /// its row taken once the writes given before it are done, as [get]'s
  /// snapshot is. Nothing of it is read again for it: its thread, its
  /// version, its code references and its captures were read as the
  /// server started, or as it was written since; the subjects and dates of
  /// the commits linked to it, once for the server's life ([_linked]),
  /// which a standing asked while the start's read of them is under way
  /// waits for. Without [commits], as its card reads it (RecordCards), its
  /// version holds none of them, and it waits for no read of them (S545):
  /// as the server starts, that read comes after the first snapshots, and
  /// what reads the decision whole, with them, waits for it alone. Null
  /// for no such decision, and one whose latest version can't be read.
  Future<ChatDecision?> standing(int decisionId, {bool commits = true}) async {
    await _read.future;
    // Between two writes: after those given before it, its row as they
    // left it, never read half written (S352).
    await _writes.idle;
    final row = _rows[decisionId];
    if (row == null) return null;
    final read = await _standingRead(row);
    if (read == null) return null;
    return ChatDecision(
      decision: row,
      version: commits
          ? read.version.copyWith(
              commits: await _linked.of(row.projectId, read.linked),
            )
          : read.version,
      thread: read.thread,
    );
  }

  /// [row]'s standing as held ([standing]): its latest version but its
  /// commits' subjects and dates, its thread, and the commits linked to
  /// it; null for one whose files couldn't be read.
  Future<
    ({
      DecisionVersion version,
      List<DecisionEntry> thread,
      List<_LinkedCommit> linked,
    })?
  >
  _standingRead(Decision row) async {
    try {
      final thread = await _threadOf(row);
      final captures = await _capturesOf(row);
      return (
        version: DecisionVersion(
          decisionId: row.id!,
          version: row.latestVersion,
          blocks: await _blocksOf(row, row.latestVersion),
          day: await _dayOf(row),
          captures: captures.names,
          captureSizes: captures.sizes,
          code: await _codeOf(row, row.latestVersion),
          commits: const [],
        ),
        thread: [for (final entry in thread) _entryOf(entry)],
        linked: _commitsIn(thread),
      );
    } on FileSystemException catch (error) {
      _log(
        'decision ${_idOf(row)} can\'t be read for its chat: '
        '${error.message}',
      );
      return null;
    }
  }

  /// The threads where chat [chatId]'s agent answered words of yours, and
  /// you haven't read its answer (S356; threads.md, *A reply to your note
  /// says where it is*), the newest answer first: each note's on a page or
  /// a review the chat holds, undropped, whose thread's latest words of its
  /// agent's came after a note or a write of yours there, and which you
  /// haven't read (pages.read); and each decision its agent replied in,
  /// to your note or answer, that you haven't seen since
  /// ([Decision.replyUnseen]; decisions.seen). None before the rows kept
  /// were read.
  List<AnsweredThread> answeredIn(int chatId) => _answers.of(chatId);

  /// Each chat whose threads where its agent answered you ([answeredIn])
  /// moved, by id, as they move (S356): its decisions' and pages' rows and
  /// threads, and as the rows kept are read, each chat with one.
  Stream<int> get answeredMoved => _answers.moves;

  /// Each decision whose [standing] may have moved, by id, as it moves
  /// (S154): its row told again, a new entry of its thread, its captures
  /// and its commits.
  Stream<int> get moved {
    late final TellsInOrder<int> controller;
    final subscriptions = <StreamSubscription<Object?>>[];
    controller = TellsInOrder<int>(
      onListen: () => subscriptions.addAll([
        _changes.stream.listen((event) {
          if (event.decision?.id case final id?) controller.add(id);
        }),
        _views.stream.listen((told) => controller.add(told.decisionId)),
      ]),
      onCancel: () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
        subscriptions.clear();
      },
    );
    return controller.stream;
  }

  /// Your note on decision [decisionId], pinned to [pin]: `q` for the
  /// question, one of the options of [version], the version you saw, or
  /// one of the decision's captures. It takes the decision's next id, as
  /// `n1`, and is typed into its agent, as a line of a `<ruddr-watch>`
  /// message; on a page's question whose page's notes go together, after
  /// Send notes (S81). An open
  /// decision then waits on its agent, until it replies; an answered one
  /// still takes notes. A settled or withdrawn one takes notes too. Returns
  /// the
  /// entry.
  ///
  /// A note on a page's question from its page (S64) keeps the element
  /// clicked, as a page's note does ([PageService.note]): the one [path]
  /// finds on [pageVersion], the version of its topic's page you saw,
  /// showing [element], at the page's [address] with its state, null for
  /// none, and the [words] you selected in it (S409; docs.md, A note on
  /// words), null for the whole element. A note with no [path] has none.
  ///
  /// Its [images] are kept with the decision's chat's (S84), as a
  /// message's are: [text] holds `[image 1]` where each stood, and its
  /// agent gets each one's path after the words. A note of images alone
  /// has no words. Its [chips], the skills and files you picked in it, are
  /// kept as you picked them, as a page's note's are (S757; [_yours]).
  ///
  /// With [sendId], the app's id for it, it's taken once (S491): a note of
  /// an id taken before writes nothing, and is answered with the entry
  /// that one took ([entrySentAs]).
  ///
  /// On a settled, built or withdrawn decision it reopens it (A383): it
  /// waits on its agent then, as after a note on an open one, keeping its
  /// thread and the commits linked to it, until its agent settles it
  /// again, patches, withdraws or links as on any open one. One that waits
  /// with its page's notes reopens it once they're sent.
  ///
  /// Throws [AgentException]: `notFound` as [get], or for a [pageVersion]
  /// its topic's page hasn't; `invalid` for blank [text] with no image, an
  /// image or a chip refused, a [pin] that is none of those, or a blank
  /// [path] or one with no [pageVersion].
  Future<DecisionEntry> note(
    int decisionId, {
    required int version,
    required String pin,
    required String text,
    String? path,
    String? element,
    String? address,
    int? pageVersion,
    QuotedWords? words,
    List<ChatImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    if (text.trim().isEmpty && images.isEmpty) {
      throw _invalid('a note needs its text');
    }
    _checkImages(images);
    MessageChips.refuseCommands(chips);
    if (path != null && path.trim().isEmpty) {
      throw _invalid('a note\'s element needs its path');
    }
    if (path != null && pageVersion == null) {
      throw _invalid('a note\'s element needs the page\'s version you saw');
    }
    return _write(() async {
      final row = await _decisionOf(decisionId);
      final thread = await _threadOf(row);
      if (entrySentAs(thread, sendId) case final sent?) return _entryOf(sent);
      final pins = [
        'q',
        for (final block in (await _blocksOf(row, version)).skip(2)) block.id,
        ...(await _capturesOf(row)).names,
      ];
      if (!pins.contains(pin)) {
        throw _invalid(
          '"$pin" is no pin of ${_idOf(row)} v$version: a note pins to q, '
          'an option or a capture',
        );
      }
      if (path != null && pageVersion != null) {
        final page = pages._pageOf(row.projectId, row.topic);
        if (page == null) throw _notFound('no page on ${row.topic}');
        if (pageVersion < 1 || pageVersion > page.latestVersion) {
          throw _notFound('${row.topic} has no v$pageVersion');
        }
      }
      final yours = _yours(_heardIn(row), text, chips);
      // Yours on a closed decision reopens it (A383), the note marked so:
      // a restart between it and its row's write reopens it all the same
      // ([_closedRecovered]), and no note from before it reopens one.
      final reopens = _isClosed(row);
      final added = await _addWithImages(row, images, {
        'kind': 'note',
        'id': 'n${nextEntryNumber(thread)}',
        'pin': pin,
        'version': version,
        if (path != null) ...{
          'path': path,
          'element': element ?? '',
          if (address != null && address.isNotEmpty) 'address': address,
          'pageVersion': pageVersion,
          'words': ?wordsKept(words),
        },
        ...yours,
        'sendId': ?sendId,
        if (reopens) 'reopens': true,
      });
      // It reopens as its agent gets it: at once, or, while it waits with
      // its page's notes, as they're sent ([PageService._letGo]).
      if (reopens && !pages._questionWaits(row, entryNumberOf(added.id))) {
        await _reopen(_rows[row.id]!);
        await _toldAfter(row.id!);
      } else {
        await _toldAfter(row.id!, ifMoved: true);
      }
      return added;
    });
  }

  /// Your answer to decision [decisionId]: [options] of [version], the
  /// version you saw, counted as its kind takes them (one option of one
  /// choice; any of several, none included; none for a check's Done), with
  /// [note] or none. It takes the decision's next id and waits for its
  /// agent's next watch, which settles on it: at once, even while its
  /// page's notes go together, taking the notes on it that wait with it
  /// (S81). The decision is answered
  /// then, and waits on its agent: it takes no other answer until its
  /// agent replies, and one after the reply stands in its place. Its
  /// note's [images] and [chips] are kept as a note's are ([this.note],
  /// S84, S757). Returns the entry.
  ///
  /// With [withNotes], as the app answers a page's question (S136), on a
  /// page whose notes go together it waits with them instead, as a note
  /// does, until Send notes or the switch to at once sends them all: its
  /// agent and its chat get it then. Meanwhile the decision is answered
  /// and waits on no one ([_turnIn]); another answer replaces it, and
  /// [delete] takes it back. Elsewhere it goes at once as without.
  ///
  /// With [sendId], the app's id for it, it's taken once (S491): an answer
  /// of an id taken before writes nothing, and is answered with the entry
  /// that one took, though that one settled the decision ([entrySentAs]).
  ///
  /// Throws [AgentException]: `notFound` as [get]; `invalid` for a settled
  /// decision, an answered one, an option [version] hasn't, a count of
  /// options its kind doesn't take, or an image or a chip refused.
  Future<DecisionEntry> answer(
    int decisionId, {
    required int version,
    required List<String> options,
    String? note,
    List<ChatImage> images = const [],
    List<MessageChip> chips = const [],
    bool withNotes = false,
    String? sendId,
  }) => _write(() async {
    _checkImages(images);
    MessageChips.refuseCommands(chips);
    final found = await _decisionOf(decisionId);
    final thread = await _threadOf(found);
    // Taken already, though it settled the server's own since (S491).
    if (entrySentAs(thread, sendId) case final sent?) return _entryOf(sent);
    final row = _unsettled(found);
    final waiting = _waitingAnswerIn(row, thread);
    if (waiting == null && _turnIn(row, thread).answered != null) {
      throw refusal(
        AgentErrorKind.invalid,
        '${_idOf(row)} is answered: it takes another answer once its agent '
        'replies',
        says:
            "It's already answered. It takes another answer once its agent "
            'replies.',
      );
    }
    final chosen = await _chosenOf(
      row,
      version,
      options,
      forCheck:
          'a check is answered with no option: its one answer is '
          '${_answerWordOf(row)}',
    );
    if (row.kind == DecisionKind.one && chosen.length != 1) {
      throw _invalid('${_idOf(row)} is answered with one option');
    }
    final yours = _yours(_heardIn(row), note ?? '', chips);
    final number = nextEntryNumber(thread);
    final together = pages._isQuestionWithNotesTogether(row);
    // Its images first, then one entry: an answer that replaces yours that
    // waits names it as gone with it (S136), so what can't be kept or
    // written leaves that one as it was.
    final kept = _keepImages(row.chatId, images);
    final DecisionEntry added;
    try {
      // An answer goes at once, and the notes on a page's question that
      // wait with its page's go before it (S81), unless it waits with them,
      // or replaces yours that waits, sent after it (S136).
      if (waiting == null && !withNotes && together && number > row.sentUpTo) {
        await _sendNotesOf(row, number);
      }
      added = await _addToThread(_rows[row.id]!, {
        'kind': 'answer',
        'id': 'n$number',
        'version': version,
        'options': chosen,
        if (row.kind == DecisionKind.check)
          'checkAnswer': (row.checkAnswer ?? CheckAnswer.done).name,
        if (yours['text'] != '') ...yours,
        if (kept.isNotEmpty) 'images': kept,
        if (waiting != null) 'deletes': waiting['id'],
        'sendId': ?sendId,
      });
    } on FileSystemException {
      _dropImages(row.chatId, kept);
      rethrow;
    }
    if (waiting != null) {
      _dropImages(row.chatId, _imagesIn(waiting));
      // Given at once, it goes now, with what waited before it.
      if (!withNotes && together) {
        await _sendNotesOf(_rows[row.id]!, number);
        _yoursCame(_heardIn(row));
      }
    }
    // The server's own check or decision (S146, S222): your answer settles
    // it. A decision's reaches its chat's coordinator as a line, as its own
    // decisions' answers do (S236); a check's Done is the server's alone.
    if (_serverChecks.contains(row.id)) {
      final blocks = await _blocksOf(row, version);
      await _settleOwn(_rows[row.id]!, chosen);
      if (row.kind == DecisionKind.check) {
        await _takenByServer(_rows[row.id]!, number);
      }
      if (!_serverAnswers.isClosed) {
        _serverAnswers.add((
          id: row.id!,
          options: [
            for (final id in chosen)
              blocks.firstWhere((block) => block.id == id).title ?? id,
          ],
        ));
      }
      return added;
    }
    await _toldAfter(row.id!);
    return added;
  });

  /// Deletes your [note], as `n3`, on decision [decisionId], a page's
  /// question, while it waits to be sent with its page's notes (S81), or
  /// your answer while it waits with them (S136): an entry of its thread,
  /// which every device's [get] streams take. It never reaches its agent,
  /// nor its chat, which a waiting note's line reaches only once it's
  /// sent. Its images go (S84). An answer taken back leaves the decision
  /// unanswered, waiting on you again.
  ///
  /// Throws [AgentException]: `notFound` as [get], or for no such note or
  /// answer of yours on it; `invalid` for one that doesn't wait.
  Future<void> delete(int decisionId, String note) => _write(() async {
    final row = await _decisionOf(decisionId);
    final thread = await _threadOf(row);
    final yours = thread
        .where(
          (entry) =>
              entry['id'] == note &&
              (entry['kind'] == 'note' || entry['kind'] == 'answer'),
        )
        .firstOrNull;
    if (yours == null || deletedIn(thread).contains(note)) {
      throw _notFound('${_idOf(row)} has no note or answer $note');
    }
    if (!pages._questionWaits(row, entryNumberOf(note))) {
      throw refusal(
        AgentErrorKind.invalid,
        '${_idOf(row)} $note went to its agent: only one that waits is deleted',
        says: _sentUndeletable,
      );
    }
    await _takeBack(row, yours);
    await _toldAfter(row.id!, ifMoved: true);
  });

  /// Edits your [note], as `n3`, on decision [decisionId], a page's
  /// question, while it waits to be sent with its page's notes (S136):
  /// [text], [images] and [chips] in place of its words, images and picks,
  /// an entry of its thread that every device's [get] streams take. Its
  /// agent and its chat
  /// get the note as edited once it's sent, never its earlier words; its
  /// earlier images go (S84). Returns the entry.
  ///
  /// With [sendId], the app's id for it, it's taken once (S497): an edit
  /// of an id taken before changes nothing, and is answered with the edit
  /// that one made, though its note went or was edited again since
  /// ([entrySentAs]).
  ///
  /// Throws [AgentException]: `notFound` as [get], or for no such note of
  /// yours on it; `invalid` for blank [text] with no image, an image
  /// refused, or a note that doesn't wait.
  Future<DecisionEntry> edit(
    int decisionId,
    String note, {
    required String text,
    List<ChatImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    if (text.trim().isEmpty && images.isEmpty) {
      throw _invalid('an edit needs its text');
    }
    _checkImages(images);
    MessageChips.refuseCommands(chips);
    return _write(() async {
      final row = await _decisionOf(decisionId);
      final thread = await _threadOf(row);
      if (entrySentAs(thread, sendId) case final sent?) return _entryOf(sent);
      final yours = thread
          .where((entry) => entry['id'] == note && entry['kind'] == 'note')
          .firstOrNull;
      if (yours == null || deletedIn(thread).contains(note)) {
        throw _notFound('${_idOf(row)} has no note $note');
      }
      if (!pages._questionWaits(row, entryNumberOf(note))) {
        throw refusal(
          AgentErrorKind.invalid,
          '${_idOf(row)} $note went to its agent: only one that waits is '
          'edited',
          says: _sentUneditable,
        );
      }
      final added = await _addWithImages(row, images, {
        'kind': 'edit',
        'edits': note,
        ..._yours(_heardIn(row), text, chips),
        'sendId': ?sendId,
      });
      final kept = added.images ?? const <String>[];
      _dropImages(row.chatId, [
        for (final id in _imagesIn(yours))
          if (!kept.contains(id)) id,
      ]);
      return added;
    });
  }

  /// Takes back your [entry] on [row], a note or an answer that waits to
  /// be sent with its page's notes (S81, S136): a delete in its thread,
  /// which every device's [get] streams take, and its images gone.
  Future<void> _takeBack(Decision row, Map<String, Object?> entry) async {
    await _addToThread(row, {'kind': 'delete', 'deletes': entry['id']});
    _dropImages(row.chatId, _imagesIn(entry));
    _lastNoted[row.id!] = latestOfYours(await _threadOf(row));
  }

  /// How many of your notes and answers on [row], a page's question, wait
  /// to be sent with its page's notes (S81, S136;
  /// [PageService._questionWaits]), those you took back aside.
  Future<int> _toSendOn(Decision row) async {
    final thread = await _threadOf(row);
    final gone = deletedIn(thread);
    return thread
        .where(
          (entry) =>
              (entry['kind'] == 'note' || entry['kind'] == 'answer') &&
              !gone.contains(entry['id']) &&
              pages._questionWaits(row, entryNumberOf(entry['id'])),
        )
        .length;
  }

  /// Your answer in [thread] that waits with [row]'s page's notes (S136),
  /// one you took back aside; null for none.
  Map<String, Object?>? _waitingAnswerIn(
    Decision row,
    List<Map<String, Object?>> thread,
  ) {
    final gone = deletedIn(thread);
    return thread
        .where(
          (entry) =>
              entry['kind'] == 'answer' &&
              !gone.contains(entry['id']) &&
              pages._questionWaits(row, entryNumberOf(entry['id'])),
        )
        .lastOrNull;
  }

  /// Clears decision [decisionId]'s mark for a reply you haven't seen, as
  /// the app does once it shows you the decision, and with [version], the
  /// version it showed, keeps the newest version you've seen on the row,
  /// for every device, never moved back. A call without [version], from an
  /// app built before the row kept it, only clears the mark. With [upTo],
  /// the number of the latest entry of its thread the app had drawn, 0 for
  /// none, a reply that came since keeps it (S830).
  ///
  /// Throws [AgentException] `notFound` for no such decision, or a
  /// [version] it doesn't have.
  Future<void> seen(
    int decisionId, {
    int? version,
    int? upTo,
  }) => _write(() async {
    final row = await _decisionOf(decisionId);
    if (version != null && (version < 1 || version > row.latestVersion)) {
      throw _notFound('${_idOf(row)} has no v$version');
    }
    final seenVersion = version != null && version > row.seenVersion
        ? version
        : row.seenVersion;
    final replyUnseen =
        row.replyUnseen &&
        upTo != null &&
        _lastReplyIn(await _threadOf(row)) > upTo;
    if (row.replyUnseen != replyUnseen || seenVersion != row.seenVersion) {
      await _update(
        row.copyWith(replyUnseen: replyUnseen, seenVersion: seenVersion),
        (t) => [t.replyUnseen, t.seenVersion],
      );
    }
  });

  /// The number of its agent's latest reply in [thread], as 5 for n5; 0 for
  /// none.
  static int _lastReplyIn(List<Map<String, Object?>> thread) => thread.fold(
    0,
    (last, entry) => entry['kind'] == 'reply'
        ? math.max(last, entryNumberOf(entry['id']))
        : last,
  );

  /// The bytes of decision [decisionId]'s capture [name], as the app shows
  /// it.
  ///
  /// Throws [AgentException] `notFound` for no such decision, or no such
  /// capture of it.
  Future<ByteData> capture(int decisionId, String name) async {
    await _read.future;
    final row = _rows[decisionId];
    if (row == null) throw _notFound('no decision $decisionId');
    if (!(await _capturesOf(row)).names.contains(name)) {
      throw _notFound('${_idOf(row)} has no capture $name');
    }
    final bytes = await File(
      '$directory/${row.folder}/captures/$name',
    ).readAsBytes();
    return ByteData.sublistView(bytes);
  }

  /// The caller's chat, its project, its place and the folder it runs in,
  /// where its code references are read. Throws [AgentException]
  /// `unauthorized` for a [token] of no live chat.
  Future<_Caller> _callerOf(String token) async {
    final chat = await team.callerOf(token);
    await _read.future;
    return _callerFor(chat);
  }

  /// [chat] as a caller.
  static _Caller _callerFor(Chat chat) => (
    chatId: chat.id!,
    projectId: chat.projectId,
    place: chat.place,
    folder: chat.cwd,
    member: chat.coordinatorChatId != null,
  );

  /// [caller]'s project's decision [id].
  Decision _rowOf(_Caller caller, String id) {
    if (!_id.hasMatch(id)) {
      throw _invalid(
        '"$id" is no decision\'s id: one is <topic>/<code>, as shell/p8',
      );
    }
    return decisionIn(caller.place, id) ??
        (throw _notFound('no decision $id in your project'));
  }

  /// [caller]'s project's decision [id], while it isn't settled or
  /// withdrawn: a settled decision takes only notes, replies and links, a
  /// withdrawn one only notes and replies.
  Decision _openRowOf(_Caller caller, String id) =>
      _unsettled(_rowOf(caller, id));

  /// [row], while it isn't settled or withdrawn.
  static Decision _unsettled(Decision row) {
    if (row.state == DecisionState.withdrawn) {
      throw _invalid(
        '${_idOf(row)} is withdrawn: it takes only notes and replies',
      );
    }
    if (row.state == DecisionState.settled ||
        row.state == DecisionState.built) {
      throw _invalid(
        '${_idOf(row)} is settled: it takes only notes, replies and links',
      );
    }
    return row;
  }

  /// Decision [decisionId]'s row, once the rows kept were read.
  Future<Decision> _decisionOf(int decisionId) async {
    await _read.future;
    final row = _rows[decisionId];
    if (row == null) throw _notFound('no decision $decisionId');
    return row;
  }

  /// The options of [row]'s version [version] that [options] name, their
  /// case aside, each once, in the order named. Throws [AgentException]
  /// `invalid` for one that names none: [forCheck] for a check's.
  Future<List<String>> _chosenOf(
    Decision row,
    int version,
    List<String> options, {
    required String forCheck,
  }) async {
    final known = [
      for (final block in (await _blocksOf(row, version)).skip(2)) block.id,
    ];
    final chosen = <String>[];
    for (final option in options) {
      final match = known
          .where((id) => id.toLowerCase() == option.toLowerCase())
          .firstOrNull;
      if (match == null) {
        throw _invalid(
          row.kind == DecisionKind.check
              ? forCheck
              : '${_idOf(row)} has no option "$option"',
        );
      }
      if (!chosen.contains(match)) chosen.add(match);
    }
    return chosen;
  }

  /// Your notes and answers on chat [chatId]'s decisions, your notes and
  /// writes on the pages it holds, and your [questions] on its state, none
  /// typed in yet, with its members' asks (S55), its units' lines (S79) and
  /// its wakes' (S157) it wasn't given: their lines, as they're typed in,
  /// in the order you sent them ([_inGivenOrder]), by decision, by page and by
  /// block the latest of them, and
  /// by source the ids of its lines, for those with any; with [yoursAlone],
  /// yours alone (S685), and with [before], what you wrote or sent before then
  /// ([_owesBefore]; S967). Read in the write that types them, so it reads the
  /// threads of only those rows whose latest of yours is past what their agent
  /// was given ([_lastNoted], [PageService._lastYours]; S491): any other has
  /// none, and a chat of hundreds held every write while it read them all, one
  /// after another.
  Future<_Owed> _owedTo(
    int chatId, {
    required bool yoursAlone,
    DateTime? before,
  }) async {
    final onPages = await pages._owedTo(chatId, before: before);
    final asked = {
      if (!yoursAlone)
        for (final source in _lineSources) source: source.owedTo(chatId),
    };
    final onState = questions?.owedTo(chatId, before: before);
    final owed = <OwedOfYours>[
      ...onPages.lines,
      ...?onState?.lines,
      for (final lines in asked.values)
        for (final ask in lines)
          (
            stand: (sent: ask.at, place: -1, wrote: ask.at, taken: 0),
            line: ask.line,
            paths: const <String>[],
            then: null,
            below: null,
          ),
    ];
    final upTo = <int, int>{};
    for (final row in _rows.values.toList()) {
      if (_heardIn(row) != chatId) continue;
      final given = _givenOf(row);
      if (!given.owesAny) continue;
      final thread = await _threadOf(row);
      final owes = _yoursIn(
        row,
        thread,
        _owesBefore(
          given,
          _sendsOf(_threadFileOf(row), thread),
          thread,
          before,
        ),
      );
      for (final yours in owes) {
        if (!_isServersDone(row, yours.entry)) {
          owed.add((
            stand: yours.stand,
            line: _watchedLineOf(row, _asGiven(chatId, yours.entry)),
            paths: _pathsOf(row.chatId, yours.entry),
            then: _settleOf(row, yours.entry),
            below: null,
          ));
        }
      }
      if (given.movedBy(_numbersOf(owes)) case final last?) {
        upTo[row.id!] = last;
      }
    }
    // Each one's images by their place among the message's (S97).
    final lines = <String>[];
    var first = 1;
    for (final note in _inGivenOrder(owed, (note) => note.stand)) {
      lines.add(
        ChatImages.watchLineWith(
          note.line,
          note.paths,
          first,
          then: note.then,
          below: note.below,
        ),
      );
      first += note.paths.length;
    }
    return (
      lines: lines,
      upTo: upTo,
      pagesUpTo: onPages.upTo,
      drafts: onPages.drafts,
      questionsUpTo: onState?.upTo ?? const {},
      asked: {
        for (final MapEntry(key: source, value: lines) in asked.entries)
          if (lines.isNotEmpty) source: [for (final line in lines) line.id],
      },
    );
  }

  /// Keeps in each row [upTo] names the latest of your notes and answers
  /// its agent had, by its id, and in each page's row [pagesUpTo] names,
  /// the latest of your notes and writes, with the [drafts] that went in
  /// under them (S979).
  Future<void> _given(
    Map<int, int> upTo,
    Map<int, int> pagesUpTo, [
    Map<int, List<DraftGiven>> drafts = const {},
  ]) async {
    for (final MapEntry(key: id, value: last) in upTo.entries) {
      await _wentIn(_rows[id]!, [last]);
    }
    await pages._given(pagesUpTo, drafts);
  }

  /// The number of each of [yours], as 3 for n3.
  static List<int> _numbersOf(List<_Yours> yours) => [
    for (final each in yours) entryNumberOf(each.entry['id']),
  ];

  /// The sends in [thread], a decision's or a page's (S81): each the
  /// numbers of yours it sent, after `from` up to `upTo`, its time, and
  /// the place of each of them in the order its agent was given the Send's
  /// batch, by its id, as `n3` (S494); none for one from before.
  static List<_Send> _sendsIn(List<Map<String, Object?>> thread) => [
    for (final entry in thread)
      if (entry case {
        'kind': 'send',
        'from': final int from,
        'upTo': final int upTo,
        'at': final String at,
      })
        (
          from: from,
          upTo: upTo,
          at: DateTime.parse(at),
          places: switch (entry['places']) {
            final Map<String, Object?> places => {
              for (final MapEntry(:key, :value) in places.entries)
                if (value case final int place) key: place,
            },
            _ => const <String, int>{},
          },
        ),
  ];

  /// The sends of [thread], which [file] keeps ([_sendsIn]), and those it
  /// couldn't keep ([_sendsUnkept]): where yours stand among all their agent is
  /// given goes by each ([_standOf]).
  List<_Send> _sendsOf(ThreadFile file, List<Map<String, Object?>> thread) => [
    ..._sendsIn(thread),
    ...?_sendsUnkept[file.path],
  ];

  /// The one of [sends] that sent your note or write numbered [number];
  /// null for none: it never waited, or waits still.
  static _Send? _sendOf(List<_Send> sends, int number) => sends
      .where((send) => number > send.from && number <= send.upTo)
      .firstOrNull;

  /// Whether the agent is owed the one of yours in [thread], which [sends] sent
  /// from, numbered as asked, as [given] has it, and with [before], up to the
  /// first you wrote after then, or sent, where it waited for your Send (S81):
  /// its row keeps one mark for all of them, so none goes in past one that waits
  /// (S967).
  static bool Function(int number) _owesBefore(
    GivenYours given,
    List<_Send> sends,
    List<Map<String, Object?>> thread,
    DateTime? before,
  ) {
    if (before == null) return given.owes;
    final gone = deletedIn(thread);
    int? after;
    for (final entry in thread) {
      if (entry case {
        'kind': 'note' || 'answer' || 'write',
        'id': final Object id,
      } when !gone.contains(id)) {
        final number = entryNumberOf(id);
        if (!given.owes(number)) continue;
        if (_standOf(sends, entry, 0).sent.isBefore(before)) continue;
        after = number;
        break;
      }
    }
    return (number) => given.owes(number) && (after == null || number < after);
  }

  /// Where [entry], yours, of a thread that [sends] sent from, stands among all
  /// its agent is given, the server having [taken] it in that order: with the
  /// Send it waited for, at its place in it (S81), else as you wrote it.
  static YoursStand _standOf(
    List<_Send> sends,
    Map<String, Object?> entry,
    int taken,
  ) {
    final wrote = DateTime.parse(entry['at'] as String);
    final send = _sendOf(sends, entryNumberOf(entry['id']));
    return (
      sent: send?.at ?? wrote,
      place: send?.places[entry['id']] ?? -1,
      wrote: wrote,
      taken: taken,
    );
  }

  /// When the one of [sends] that sent your note or write numbered
  /// [number] did ([_sendOf]); null for none.
  static DateTime? _sentAt(List<_Send> sends, int number) =>
      _sendOf(sends, number)?.at;

  /// Keeps that the server took your note, answer or write whose chat
  /// line's id is [key] now, after every other it took since it started.
  void _took(String key) => _takenOrder[key] = _takenOrder.length + 1;

  /// Your notes and answers on [row] its [thread] holds whose numbers
  /// [owes] names, none deleted, in its thread's order, each as a batch of
  /// yours is ordered by ([_inGivenOrder]): its agent's message's
  /// ([_owedTo]) and a Send's ([_sendNotesOf], [PageService._letGo]).
  List<_Yours> _yoursIn(
    Decision row,
    List<Map<String, Object?>> thread,
    bool Function(int number) owes,
  ) {
    final gone = deletedIn(thread);
    final sends = _sendsOf(_threadFileOf(row), thread);
    return [
      for (final entry in thread)
        if ((entry['kind'] == 'note' || entry['kind'] == 'answer') &&
            owes(entryNumberOf(entry['id'])) &&
            !gone.contains(entry['id']))
          (
            id: 'decision:${row.id}:${entry['id']}',
            stand: _standOf(
              sends,
              entry,
              _takenOrder['decision:${row.id}:${entry['id']}'] ?? 0,
            ),
            entry: entry,
          ),
    ];
  }

  /// [yours], each with where it stands ([standOf]), in the order its agent is
  /// given them: by when you sent it, so what waited for a Send stands where you
  /// pressed that, among what went at once and your messages (S967); of one
  /// Send, by its places; else by when you wrote it, at the same time in the
  /// order the server took them (S81), and else in the order collected, a page's
  /// before its questions', each thread's in its order. A Send's places have a
  /// review's notes on itself first ([PageService._itselfFirst]; S206). The one
  /// order of a batch of yours: its agent's message is in it ([_owedTo]), and so
  /// is a Send's, whose places its chat reads, as they come and opened again
  /// ([_placesOf]; S494).
  static List<T> _inGivenOrder<T>(
    List<T> yours,
    YoursStand Function(T) standOf,
  ) {
    final ordered = yours.indexed.toList()
      ..sort((a, b) {
        final (first, second) = (standOf(a.$2), standOf(b.$2));
        final bySending = first.sent.compareTo(second.sent);
        if (bySending != 0) return bySending;
        final byPlace = first.place.compareTo(second.place);
        if (byPlace != 0) return byPlace;
        final byWriting = first.wrote.compareTo(second.wrote);
        if (byWriting != 0) return byWriting;
        final byTaking = first.taken.compareTo(second.taken);
        return byTaking != 0 ? byTaking : a.$1.compareTo(b.$1);
      });
    return [for (final (_, one) in ordered) one];
  }

  /// The place of each of [batch], a Send's, by its line's id, in the
  /// order its agent is given them ([_inGivenOrder]), from 0.
  static Map<String, int> _placesOf(List<_Yours> batch) => {
    for (final (place, yours) in _inGivenOrder(
      batch,
      (yours) => yours.stand,
    ).indexed)
      yours.id: place,
  };

  /// The places of [yours], the part of a Send's batch one thread holds,
  /// among [places], the batch's ([_placesOf]), by their ids in that
  /// thread, as its send entry keeps them.
  static Map<String, int> _placesIn(
    List<_Yours> yours,
    Map<String, int> places,
  ) => {for (final one in yours) one.entry['id'] as String: places[one.id]!};

  /// [items], each a line of a chat with its place in its Send's batch,
  /// if one sent it ([placedOf]): by the time each line shows at, and a
  /// Send's, at its one time, by their places, the order its agent was
  /// given them ([_placesOf]; S494), so they read in it as they come and
  /// in the chat opened again; else, and before them, in the order given.
  static List<T> _inChatOrder<T>(
    List<T> items,
    _Placed Function(T) placedOf,
  ) {
    final ordered = items.indexed.toList()
      ..sort((a, b) {
        final (first, second) = (placedOf(a.$2), placedOf(b.$2));
        final byTime = first.line.at.compareTo(second.line.at);
        if (byTime != 0) return byTime;
        final byPlace = (first.place ?? -1).compareTo(second.place ?? -1);
        return byPlace != 0 ? byPlace : a.$1.compareTo(b.$1);
      });
    return [for (final (_, item) in ordered) item];
  }

  /// [row], a decision's, with the mark of the latest send its [thread]
  /// holds, written, when its row is behind it, as a stop between a send's
  /// entry and its row's write leaves it (S81); else [row] as it is.
  Future<Decision> _sentRecovered(
    Decision row,
    List<Map<String, Object?>> thread,
  ) async {
    final sent = _sendsIn(thread).lastOrNull?.upTo ?? 0;
    if (sent <= row.sentUpTo) return row;
    return withSession(
      (session) => Decision.db.updateRow(
        session,
        row.copyWith(sentUpTo: sent),
        columns: (t) => [t.sentUpTo],
      ),
    );
  }

  /// [row], a decision's, as the latest close or reopening its [thread]
  /// holds left it ([_closingIn]), written when its row is behind it, as a
  /// stop between that entry and its row's write leaves it: withdrawn, for
  /// a withdrawal its row doesn't have (S83); waiting, for your note that
  /// reopened it while its row is still closed (A383). Else [row] as it is.
  Future<Decision> _closedRecovered(
    Decision row,
    List<Map<String, Object?>> thread,
  ) async {
    final state = switch (_closingIn(
      thread,
      (number) => pages._questionWaits(row, number),
    )) {
      _Closing.withdraw when row.state != DecisionState.withdrawn =>
        DecisionState.withdrawn,
      _Closing.reopen when _isClosed(row) => DecisionState.waiting,
      _ => null,
    };
    if (state == null) return row;
    return withSession(
      (session) => Decision.db.updateRow(
        session,
        row.copyWith(state: state, goesOnWith: null),
        columns: (t) => [t.state, t.goesOnWith],
      ),
    );
  }

  /// The latest of [thread]'s settles, withdrawals and your notes that
  /// reopened its decision (A383) that counts, null for none: a note that
  /// reopened it counts once its agent gets it, never while it [waits]
  /// with its page's notes by its number, nor once you deleted it there.
  static _Closing? _closingIn(
    List<Map<String, Object?>> thread,
    bool Function(int number) waits,
  ) {
    final gone = deletedIn(thread);
    _Closing? last;
    for (final entry in thread) {
      switch (entry) {
        case {'kind': 'settle'}:
          last = _Closing.settle;
        case {'kind': 'withdraw'}:
          last = _Closing.withdraw;
        case {'kind': 'note', 'reopens': true, 'id': final String id}
            when !gone.contains(id) && !waits(entryNumberOf(id)):
          last = _Closing.reopen;
      }
    }
    return last;
  }

  /// Whether [row] is closed: settled, built or withdrawn.
  static bool _isClosed(Decision row) =>
      row.state == DecisionState.settled ||
      row.state == DecisionState.built ||
      row.state == DecisionState.withdrawn;

  /// Writes [row], closed, open again, waiting (A383): your note reopened
  /// it. It's kept so, and told by its caller once it's summed: its thread
  /// says whom it waits on.
  Future<void> _reopen(Decision row) async {
    final open = row.copyWith(state: DecisionState.waiting, goesOnWith: null);
    await withSession(
      (session) => Decision.db.updateRow(
        session,
        open,
        columns: (t) => [t.state, t.goesOnWith],
      ),
    );
    _rows[row.id!] = open;
  }

  /// Lets go of what waits of your notes on [question], a page's question
  /// whose page's notes went together (S81), and of your answer that
  /// waits with them (S136), as a Send lets go of its page's
  /// ([PageService._letGo]): its thread read, when some waited, before
  /// anything moves; then its sentUpTo moved to [upTo], which sends them;
  /// then a send entry in its thread at this time, its record of that and
  /// of their places in the order its agent is given them ([_placesOf],
  /// [_sendEntryIn]); then every device told whom it waits on now, and
  /// their lines in the chat at it, at those places ([_inChatOrder]).
  /// Returns whether any waited.
  Future<bool> _sendNotesOf(Decision question, int upTo) async {
    final from = _sentFrom(question);
    final last = _lastNoted[question.id] ?? 0;
    final thread = last > from ? await _threadOf(question) : null;
    final batch = thread == null
        ? const <_Yours>[]
        : _yoursIn(
            question,
            thread,
            (number) => number > from && number <= last,
          );
    final places = _placesOf(batch);
    final moved = await withSession(
      (session) => Decision.db.updateRow(
        session,
        question.copyWith(sentUpTo: upTo),
        columns: (t) => [t.sentUpTo],
      ),
    );
    final at = _now().toUtc();
    final send = thread == null
        ? null
        : await _sendEntryIn(
            _threadFileOf(question),
            _idOf(question),
            from,
            last,
            at,
            _placesIn(batch, places),
          );
    await _told(moved, thread: thread == null ? null : [...thread, ?send]);
    if (send != null) _toldAdded(question, send);
    final lines = _inChatOrder([
      for (final yours in batch)
        if (_lineOf(question, _entryOf(yours.entry), at: at) case final line?)
          (line: line, place: places[yours.id]),
    ], (placed) => placed);
    for (final (:line, place: _) in lines) {
      _tellChat(question, line);
    }
    return thread != null;
  }

  /// The number of yours on [question] after which what's yours waits to
  /// be sent with its page's notes (S81): the last sent, or given its
  /// agent, whichever came later.
  static int _sentFrom(Decision question) =>
      question.sentUpTo > question.watchedUpTo
      ? question.sentUpTo
      : question.watchedUpTo;

  /// Writes a Send's entry in the thread [file] keeps, [what]'s (S81,
  /// S494): yours after [from] up to [upTo], let go of at [at], and the
  /// [places] of those it holds in the order its agent is given the
  /// Send's batch, by their ids ([_placesIn]), which its chat reads them
  /// in. It's written once what it records is sent, its rows moved, so a
  /// thread never holds a send that wasn't; one that can't be written is
  /// logged and left out, and what was sent stays sent, going in as sent
  /// ([_sendsUnkept]), its lines reading at their own times in its chat's
  /// history. Returns the entry as kept; none for one left out.
  Future<Map<String, Object?>?> _sendEntryIn(
    ThreadFile file,
    String what,
    int from,
    int upTo,
    DateTime at,
    Map<String, int> places,
  ) async {
    try {
      return await file.add({
        'kind': 'send',
        'from': from,
        'upTo': upTo,
        'places': places,
      }, at);
    } on FileSystemException catch (error) {
      _log(
        '$what: its send of yours after n$from up to n$upTo is sent, and its '
        'thread can\'t keep it: ${error.message}',
      );
      (_sendsUnkept[file.path] ??= []).add(
        (from: from, upTo: upTo, at: at, places: places),
      );
      return null;
    }
  }

  /// [entry], a note or an answer on [row], as a watch prints it. A note
  /// from a page's question's element (S64) names it as a page's note
  /// does: `state/p4 note n1 on the question, at #flags > div “Flags 2” in
  /// #d-anew · “…”`, and on words in it (S409), `…, at the words “Flags”
  /// in #flags > div “Flags 2” in #d-anew · “…”`.
  static String _watchedLineOf(Decision row, Map<String, Object?> entry) {
    final said = switch (entry['text']) {
      final String text when text.isNotEmpty => ' · “$text”',
      _ => '',
    };
    return entry['kind'] == 'note'
        ? '${_idOf(row)} note ${entry['id']} ${_pinnedOf(row, entry)}$said'
        : '${_idOf(row)} answer ${entry['id']}: ${_pickedOf(row, entry)}$said';
  }

  /// What [entry], your note on [row], is on, as its line says it: `on the
  /// question at v1`.
  static String _pinnedOf(Decision row, Map<String, Object?> entry) {
    final clicked = entry['path'] == null
        ? ''
        : ', at ${PageService._clickedOf(entry)}';
    return 'on ${_pinWordOf(entry['pin'] as String)}${_seenOf(row, entry)}'
        '$clicked';
  }

  /// What [entry], your answer to [row], picked, as its line says it: `A`.
  static String _pickedOf(Decision row, Map<String, Object?> entry) =>
      '${_answeredWordOf(row, (entry['options'] as List).cast<String>())}'
      '${_seenOf(row, entry)}';

  /// The version of [row] you saw as you wrote [entry], ` at v1`, when it
  /// isn't its latest.
  static String _seenOf(Decision row, Map<String, Object?> entry) {
    final version = entry['version'] as int;
    return version < row.latestVersion ? ' at v$version' : '';
  }

  /// The command that settles [row] on [entry], your answer, as its watch
  /// line ends with it (L332), as a unit's lines end with their next
  /// command, so that an answer acted on is settled too: `ruddr decision
  /// settle shell/p1 A`, the options you chose, each, or none for a check,
  /// whose one answer settles it. Null for a note.
  static String? _settleOf(Decision row, Map<String, Object?> entry) {
    if (entry['kind'] != 'answer') return null;
    return [
      'ruddr decision settle ${_idOf(row)}',
      if (row.kind != DecisionKind.check)
        ...(entry['options'] as List).cast<String>(),
    ].join(' ');
  }

  /// Your [text], your note's, answer's, write's or edit's on a decision or
  /// a page of chat [chatId]'s, as its thread keeps it: trimmed as every
  /// note is, a picture's space kept (A343), with its [chips] as they fall
  /// in it then, none kept for none (S230, S757). They're checked as that
  /// chat's agent would take them now ([AgentService.withChips]), but
  /// written in an agent's form only as it's given them ([_asGiven]). With
  /// no [chatId], as on a page no chat holds, they're only kept.
  ///
  /// Throws [AgentException] `invalid` for a chip [MessageChips.write]
  /// refuses.
  Map<String, Object?> _yours(
    int? chatId,
    String text,
    List<MessageChip> chips,
  ) {
    if (chatId != null) agents?.withChips(chatId, text, chips);
    final kept = MessageChips.trimmed(text, chips);
    return {
      'text': kept.text,
      'chips': ?MessageChips.kept(kept.chips),
    };
  }

  /// [entry], your note, answer or write, as chat [chatId]'s agent is given
  /// it: its words with your picks in that agent's own form (S230, S757),
  /// whichever agent would have taken them when you wrote it.
  Map<String, Object?> _asGiven(int? chatId, Map<String, Object?> entry) =>
      switch ((MessageChips.of(entry), entry['text'], agents, chatId)) {
        (final chips?, final String text, final agents?, final chatId?) => {
          ...entry,
          'text': agents.withChips(chatId, text, chips),
        },
        _ => entry,
      };

  /// Refuses [list], the images of your note, answer or write, as a
  /// message's are refused (S72, S84), before anything is kept.
  ///
  /// Throws [AgentException] `invalid` for one refused, or with no
  /// [images] store.
  void _checkImages(List<ChatImage> list) => ChatImages.checkIn(images, list);

  /// Keeps [list], checked ([_checkImages]), with chat [chatId]'s images,
  /// the chat of the decision or page your words are on (S84), and
  /// returns their ids, in order; none for none.
  List<String> _keepImages(int chatId, List<ChatImage> list) =>
      images?.keep(chatId, list) ?? const [];

  /// Adds [entry], your note or answer, to [row]'s thread, as
  /// [_addToThread] does, with [images] kept with the decision's chat's
  /// (S84): none stays when the thread wasn't written.
  Future<DecisionEntry> _addWithImages(
    Decision row,
    List<ChatImage> images,
    Map<String, Object?> entry,
  ) async {
    final kept = _keepImages(row.chatId, images);
    try {
      return await _addToThread(row, {
        ...entry,
        if (kept.isNotEmpty) 'images': kept,
      });
    } on FileSystemException {
      _dropImages(row.chatId, kept);
      rethrow;
    }
  }

  /// Removes chat [chatId]'s images [ids], kept for words of yours that
  /// never reached their thread, or that you deleted while they waited
  /// (S84).
  void _dropImages(int chatId, List<String> ids) =>
      images?.dropIds(chatId, ids);

  /// The ids of chat [chatId]'s images that its decisions' and pages'
  /// threads name (S84): what stays with them when the chat is deleted
  /// (S101; agents.md, Delete: its pages and decisions stay).
  Future<Set<String>> imagesOf(int chatId) async {
    await _read.future;
    return {
      for (final row in _rows.inChat(chatId))
        for (final entry in await _threadOf(row)) ..._imagesIn(entry),
      for (final page in pages._rows.inChat(chatId))
        for (final entry in await pages._threadOf(page)) ..._imagesIn(entry),
    };
  }

  /// Moves the images of [thread]'s entries, a decision's or a page's, from
  /// chat [from]'s folder to chat [to]'s, as the thread moves there (S84),
  /// so its watch's paths and the app's reads find them where it is.
  void _moveImages(int from, int to, List<Map<String, Object?>> thread) =>
      images?.move(from, to, [for (final entry in thread) ..._imagesIn(entry)]);

  /// The paths of the images [entry], a line of a thread on a decision or a
  /// page of chat [chatId], carried, in order (S84); none with no [images]
  /// store.
  List<String> _pathsOf(int chatId, Map<String, Object?> entry) {
    final store = images;
    if (store == null) return const [];
    return [for (final id in _imagesIn(entry)) store.pathOf(chatId, id)];
  }

  /// Where page [row]'s notes' images are kept (S84): with the chat that
  /// holds it, or in its own folder while none does (S567).
  static ImageFolder _imagesFolderOf(Page row) => switch (row.holder) {
    final chatId? => ImageFolder.chat(chatId),
    null => ImageFolder.page(row.id!),
  };

  /// Keeps [list], checked ([_checkImages]), where page [row]'s notes'
  /// images are ([_imagesFolderOf]), and returns their ids, in order; none
  /// for none.
  List<String> _keepPageImages(Page row, List<ChatImage> list) {
    final store = images;
    if (store == null || list.isEmpty) return const [];
    if (row.holder case final chatId?) return _keepImages(chatId, list);
    final folder = _imagesFolderOf(row);
    return [
      for (final path in store.saveIn(folder, list)) store.idIn(folder, path)!,
    ];
  }

  /// Removes page [row]'s notes' images [ids], as [_dropImages] removes a
  /// chat's.
  void _dropPageImages(Page row, List<String> ids) {
    final store = images;
    if (store == null || ids.isEmpty) return;
    if (row.holder case final chatId?) return _dropImages(chatId, ids);
    final folder = _imagesFolderOf(row);
    store.dropIn(folder, [for (final id in ids) store.pathIn(folder, id)]);
  }

  /// The paths of the images [entry], a line of page [row]'s thread,
  /// carried, in order, where they're kept ([_imagesFolderOf]); none with
  /// no [images] store.
  List<String> _pagePathsOf(Page row, Map<String, Object?> entry) {
    final store = images;
    if (store == null) return const [];
    final folder = _imagesFolderOf(row);
    return [for (final id in _imagesIn(entry)) store.pathIn(folder, id)];
  }

  /// Takes the images of [thread], page [row]'s, along as it goes from the
  /// chat that holds it, or none, to chat [to], or none (S84, S567): from
  /// a chat to a chat, or from its own folder into a chat's, they move;
  /// given back to you, they're copied into its own, the chat's staying
  /// for the message that named them there.
  void _movePageImages(Page row, int? to, List<Map<String, Object?>> thread) {
    final store = images;
    if (store == null) return;
    final ids = [for (final entry in thread) ..._imagesIn(entry)];
    final from = _imagesFolderOf(row);
    switch (to) {
      case final chatId?:
        store.moveIn(from, ImageFolder.chat(chatId), ids);
      case null:
        store.copyIn(from, ImageFolder.page(row.id!), ids);
    }
  }

  /// The ids of the images [entry], a line of a thread, carried (S84).
  static List<String> _imagesIn(Map<String, Object?> entry) =>
      (entry['images'] as List?)?.cast<String>() ?? const [];

  /// [markdown] without its blank lines at either end.
  static String trimmedMarkdown(String markdown) {
    final lines = markdown.split('\n');
    var start = 0;
    var end = lines.length;
    while (start < end && lines[start].trim().isEmpty) {
      start++;
    }
    while (end > start && lines[end - 1].trim().isEmpty) {
      end--;
    }
    return lines.sublist(start, end).join('\n').trimRight();
  }

  /// Tells [get]'s streams of [row] [event].
  void _tell(Decision row, DecisionViewEvent event) => _inOrder.tell(() {
    if (!_views.isClosed) _views.add((decisionId: row.id!, event: event));
  });

  /// Tells [get]'s streams of [row] its captures now.
  Future<void> _tellCaptures(Decision row) async {
    // Held as its folder has them now (S527).
    final captures = _captures[row.folder] = await _capturesListed(row);
    _tell(
      row,
      DecisionViewEvent(
        kind: DecisionViewEventKind.captures,
        captures: captures.names,
        captureSizes: captures.sizes,
      ),
    );
  }

  /// Tells [get]'s streams of [row], about to be built, its commits in the
  /// order main gives them now (L611); nothing for fewer than two, nor while
  /// git reads them still, as at a start: its write waits for no git, and
  /// what shows them waits for that read.
  Future<void> _tellOrder(Decision row) async {
    final linked = await _commitsOf(row);
    if (linked.length < 2 || !_linked.holds(row.projectId, linked)) return;
    _tell(
      row,
      DecisionViewEvent(
        kind: DecisionViewEventKind.commits,
        commits: await _linkedCommitsOf(row),
      ),
    );
  }

  /// Writes [row]'s [columns], keeps it, and tells the watchers.
  Future<Decision> _update(
    Decision row,
    List<Column> Function(DecisionTable t) columns,
  ) async => _told(
    await withSession(
      (session) => Decision.db.updateRow(session, row, columns: columns),
    ),
  );

  /// Keeps row [id] with what its folder holds now, and tells the
  /// watchers of it ([_told]), or, [ifMoved], only when that moved it
  /// ([_toldIfMoved]): after your reply, in the writes' turn, when the
  /// write is yours (S155; OwnerVoice.afterReply), else now; either way
  /// from the row as it is then, which a later write may have kept since,
  /// as an agent's patch.
  Future<void> _toldAfter(int id, {bool ifMoved = false}) =>
      OwnerVoice.afterReply(() async {
        final row = _rows[id];
        if (row == null) return;
        if (ifMoved) {
          await _toldIfMoved(row);
        } else {
          await _told(row);
        }
      }, serial: _writes);

  /// Keeps [row] with what its folder holds now ([_summed]), and tells the
  /// watchers of it.
  Future<Decision> _told(
    Decision row, {
    List<Map<String, Object?>>? thread,
  }) async => _kept(await _summed(row, thread: thread));

  /// Keeps [row] with what its folder holds now ([_summed]), and tells the
  /// watchers of it when whom it waits on, since when, or your answer,
  /// moved.
  Future<Decision> _toldIfMoved(Decision row) async {
    final summed = await _summed(row);
    String? answerOf(Decision row) => switch (row.answered) {
      final options? => [for (final option in options) option.id].join(','),
      null => null,
    };
    if (summed.waitsOn == row.waitsOn &&
        summed.waitsSince == row.waitsSince &&
        answerOf(summed) == answerOf(row)) {
      return row;
    }
    return _kept(summed);
  }

  /// Keeps [summed], and tells the watchers of it ([_keptAll]).
  Future<Decision> _kept(Decision summed) async {
    await _keptAll([summed]);
    return summed;
  }

  /// Keeps each of [summed], and tells the watchers of them back to back,
  /// with nothing read or written between, so a Send's rows reach every
  /// device at once (S494); then its chats' threads where their agents
  /// answered you are worked out again (S356).
  Future<void> _keptAll(List<Decision> summed) async {
    for (final row in summed) {
      _rows[row.id!] = row;
      if (!_changes.isClosed) {
        _changes.add(
          DecisionEvent(kind: DecisionEventKind.changed, decision: row),
        );
      }
    }
    if (summed.isEmpty) return;
    _answers.moved();
    await _followMains();
  }

  /// [row] with what a row of the Decisions view shows of it (S46), read
  /// from its folder: its latest version's question, the options it
  /// recommends, and the title of the one it goes on with; and from its
  /// thread, the options it was settled on and when, how many commits are
  /// linked to it and when it last got some, when and why it was withdrawn
  /// (S83), whom it waits on and since
  /// when it waits on you, and your answer while it waits on its agent
  /// ([_turnIn]). A row whose latest
  /// version can't be read, its folder gone from under it, goes without
  /// them, as a server before S46 sent it. Its version is [read]'s, the
  /// start's of the folders, where that's the one it's at.
  Future<Decision> _summed(
    Decision row, {
    List<Map<String, Object?>>? thread,
    _StartReads? read,
  }) async {
    final List<DecisionBlock> blocks;
    try {
      blocks = switch (read?.decisions['$directory/${row.folder}']) {
        // In blocks already, as the start read it (S723).
        final held? when held.version == row.latestVersion => held.blocks,
        _ => await _blocksOf(row, row.latestVersion),
      };
    } on FileSystemException catch (error) {
      _log(
        'decision ${_idOf(row)}: its latest version can\'t be read: '
        '${error.message}',
      );
      return row;
    }
    final titles = {
      for (final block in blocks.skip(2)) block.id: block.title ?? '',
    };
    final entries = thread ?? await _threadOf(row);
    // A reopened one's settle and withdrawal stay in its thread, and say
    // nothing of it while it's open (A383).
    final settled =
        row.state == DecisionState.settled || row.state == DecisionState.built;
    final settle = settled
        ? entries.where((entry) => entry['kind'] == 'settle').lastOrNull
        : null;
    final link = entries.where((entry) => entry['kind'] == 'link').lastOrNull;
    final withdraw = row.state == DecisionState.withdrawn
        ? entries.where((entry) => entry['kind'] == 'withdraw').lastOrNull
        : null;
    final turn = _turnIn(row, entries);
    return row.copyWith(
      question: blocks.first.text,
      day: await _dayOf(row),
      recommended: [
        for (final block in blocks.skip(2))
          if (block.recommended)
            TitledOption(id: block.id, title: titles[block.id]!),
      ],
      goesOnTitle: switch (row.goesOnWith) {
        final option? => titles[option],
        null => null,
      },
      chosen: [
        for (final id
            in (settle?['options'] as List? ?? const []).cast<String>())
          TitledOption(id: id, title: titles[id] ?? ''),
      ],
      commits: _commitsIn(entries).length,
      settledAt: switch (settle?['at']) {
        final String at => DateTime.parse(at),
        _ => null,
      },
      linkedAt: switch (link?['at']) {
        final String at => DateTime.parse(at),
        _ => null,
      },
      withdrawnAt: switch (withdraw?['at']) {
        final String at => DateTime.parse(at),
        _ => null,
      },
      withdrawnReason: withdraw?['text'] as String?,
      waitsOn: turn.waitsOn,
      waitsSince: turn.waitsSince,
      answered: switch (turn.answered) {
        final ids? => [
          for (final id in ids) TitledOption(id: id, title: titles[id] ?? ''),
        ],
        null => null,
      },
    );
  }

  /// Whom [row] waits on by [thread] (design page 2's round 2), since when
  /// it waits on you (S82), and the options of your answer while it waits
  /// on its agent with one: you as it opens, since [Decision.openedAt], and
  /// again after its agent's reply, since that reply, one while it waits
  /// on you already leaving it; its agent after your note or answer since,
  /// a patch leaving it as it was; no one once it's settled or withdrawn
  /// (S83). The page's
  /// note its thread starts with ([Decision.fromNote]) came before it
  /// opened. A note that waits with its page's, or that you deleted, counts
  /// for nothing: its agent hasn't had it; one that waited counts where its
  /// send stands, as its agent got it (S81). Your answer that waits with
  /// them (S136) stands until it's sent, whatever came before it: answered,
  /// on no one, since what waits is your Send; once sent, it counts where
  /// its send stands too, so a reply its agent gave meanwhile to an earlier
  /// note leaves it.
  ({DecisionWaitsOn? waitsOn, DateTime? waitsSince, List<String>? answered})
  _turnIn(Decision row, List<Map<String, Object?>> thread) {
    if (row.state == DecisionState.settled ||
        row.state == DecisionState.built ||
        row.state == DecisionState.withdrawn) {
      return (waitsOn: null, waitsSince: null, answered: null);
    }
    var waitsOn = DecisionWaitsOn.you;
    var waitsSince = row.openedAt?.toUtc();
    List<String>? answered;
    List<String>? waiting;
    final gone = deletedIn(thread);
    final sends = _sendsIn(thread);
    // Your answers by number, those you took back aside.
    final answers = {
      for (final entry in thread)
        if (entry case {
          'kind': 'answer',
          'id': final String id,
        } when !gone.contains(id))
          entryNumberOf(id): (entry['options'] as List).cast<String>(),
    };
    for (final entry in thread) {
      if (gone.contains(entry['id'])) continue;
      switch (entry['kind']) {
        // Its agent settled on your answer: a reopened one's next note
        // waits on it with that answer taken (A383).
        case 'settle':
          answered = null;
        case 'reply':
          if (waitsOn != DecisionWaitsOn.you) {
            waitsSince = switch (entry['at']) {
              final String at => DateTime.parse(at).toUtc(),
              _ => null,
            };
          }
          waitsOn = DecisionWaitsOn.you;
          answered = null;
        case 'answer'
            when pages._questionWaits(row, entryNumberOf(entry['id'])):
          waiting = (entry['options'] as List).cast<String>();
        // One that waited counts where its send stands (S136).
        case 'answer' when _sentAt(sends, entryNumberOf(entry['id'])) != null:
          break;
        case 'answer':
          waitsOn = DecisionWaitsOn.agent;
          waitsSince = null;
          answered = (entry['options'] as List).cast<String>();
        // A note that waited counts where its send stands, and one that
        // waits not yet (S81).
        case 'note'
            when !(row.fromNote != null && entry['id'] == 'n1') &&
                _sentAt(sends, entryNumberOf(entry['id'])) == null &&
                !pages._questionWaits(row, entryNumberOf(entry['id'])):
          waitsOn = DecisionWaitsOn.agent;
          waitsSince = null;
        // A send holds at least one of your notes, its latest, and the
        // answer that waited with them, if any (S136).
        case 'send':
          waitsOn = DecisionWaitsOn.agent;
          waitsSince = null;
          if (entry case {'from': final int from, 'upTo': final int upTo}) {
            for (final MapEntry(key: number, value: options)
                in answers.entries) {
              if (number > from && number <= upTo) answered = options;
            }
          }
      }
    }
    if (waiting != null) {
      return (waitsOn: null, waitsSince: null, answered: waiting);
    }
    return (waitsOn: waitsOn, waitsSince: waitsSince, answered: answered);
  }

  /// The number [row]'s next version takes: one more than the last its
  /// folder holds, one its row never came to point at included.
  Future<int> _nextVersion(Decision row) async {
    final version = RegExp(r'^v([1-9][0-9]*)\.md$');
    var last = row.latestVersion;
    await for (final entry in Directory(
      '$directory/${row.folder}',
    ).list(followLinks: false)) {
      final number = int.tryParse(
        version.firstMatch(_nameOf(entry))?.group(1) ?? '',
      );
      if (number != null && number > last) last = number;
    }
    return last + 1;
  }

  /// [row]'s thread, `thread.jsonl`: its entries in order, each of your
  /// notes as your last edit of it left it (S136, [_edited]), as held
  /// ([_threads]).
  Future<List<Map<String, Object?>>> _threadOf(Decision row) =>
      _threads.read(_threadPathOf(row));

  /// [row]'s thread's file, `thread.jsonl` in its folder, its writes held
  /// ([_threads]).
  ThreadFile _threadFileOf(Decision row) =>
      ThreadFile(_threadPathOf(row), held: _threads);

  /// The path of [row]'s thread's file.
  String _threadPathOf(Decision row) => '$directory/${row.folder}/thread.jsonl';

  /// [thread], a decision's or a page's, with each of your notes and
  /// writes as your last edit of it left it (S136): the edit's words,
  /// images and picks (S230) in place of its own, the edit kept where it
  /// came. A thread with no edit is [thread] itself.
  static List<Map<String, Object?>> _edited(
    List<Map<String, Object?>> thread,
  ) {
    if (!thread.any((entry) => entry['kind'] == 'edit')) return thread;
    final edited = [...thread];
    final at = <String, int>{};
    for (final (index, entry) in thread.indexed) {
      if (entry case {'kind': 'edit', 'edits': final String id}) {
        final target = at[id];
        if (target == null) continue;
        edited[target] = {
          for (final MapEntry(:key, :value) in edited[target].entries)
            if (key != 'text' && key != 'images' && key != 'chips') key: value,
          'text': entry['text'],
          if (entry['images'] case final List images when images.isNotEmpty)
            'images': images,
          if (entry['chips'] case final List chips when chips.isNotEmpty)
            'chips': chips,
        };
      } else if (entry['id'] case final String id) {
        at[id] = index;
      }
    }
    return edited;
  }

  /// Adds [entry], stamped with the time, to [row]'s thread, the file
  /// written whole, then tells of it ([_toldAdded]). Your note or answer
  /// comes after its agent's replies, which are new to you no more
  /// ([Decision.replyUnseen]). Returns the entry.
  Future<DecisionEntry> _addToThread(
    Decision row,
    Map<String, Object?> entry,
  ) async {
    final added = _toldAdded(row, await _threadFileOf(row).add(entry, _now()));
    if (added.kind == DecisionEntryKind.note ||
        added.kind == DecisionEntryKind.answer) {
      if (_rows[row.id] case final now? when now.replyUnseen) {
        await _update(now.copyWith(replyUnseen: false), (t) => [t.replyUnseen]);
      }
    }
    return added;
  }

  /// Tells [get]'s streams of [stamped], an entry just kept in [row]'s
  /// thread, and for a note or an answer that doesn't wait to be sent with
  /// its page's notes (S81, S136), the watches of [row]'s chat. Returns
  /// the entry.
  DecisionEntry _toldAdded(Decision row, Map<String, Object?> stamped) {
    final added = _entryOf(stamped);
    _tell(
      row,
      DecisionViewEvent(kind: DecisionViewEventKind.entry, entry: added),
    );
    // Its agent's reply answers you there until you've seen it (S356).
    if (added.kind == DecisionEntryKind.reply) {
      _answers
        ..replied(row.id!, added)
        ..moved();
    }
    // A note or an answer that waits comes into the chat only once it's
    // sent (S81, S136).
    final waits =
        (added.kind == DecisionEntryKind.note ||
            added.kind == DecisionEntryKind.answer) &&
        pages._questionWaits(row, entryNumberOf(added.id));
    if (!waits) {
      if (_lineOf(row, added) case final line?) _tellChat(row, line);
    }
    if (added.kind == DecisionEntryKind.note ||
        added.kind == DecisionEntryKind.answer) {
      _took('decision:${row.id}:${added.id}');
      _lastNoted[row.id!] = entryNumberOf(added.id);
      if (waits) return added;
      // Your Done on the server's own check goes into no agent (S236).
      if (_isServersDone(row, stamped)) {
        _noteCame(_heardIn(row));
      } else {
        _yoursCame(_heardIn(row));
      }
    }
    return added;
  }

  /// [row]'s card in its chat, at its open time; none for a row opened
  /// before the server kept that.
  static ChatItem? _cardOf(Decision row) => switch (row.openedAt) {
    final at? => ChatItem(
      id: 'decision:${row.id}',
      kind: ChatItemKind.decisionCard,
      truncated: false,
      running: false,
      queued: false,
      decisionId: row.id,
      at: at,
    ),
    null => null,
  };

  /// The kinds of an entry that has a line of its own in the chat ([_lineOf]),
  /// as a thread's lines name them.
  static final _linedKinds = {
    DecisionEntryKind.note.name,
    DecisionEntryKind.answer.name,
    DecisionEntryKind.patch.name,
  };

  /// [entry]'s line in [row]'s chat, at its time, or [at], the time it was
  /// sent, for a note that waited with its page's notes (S81): your
  /// note's, your answer's or a patch's; none for the settle, a link or a
  /// reply.
  static ChatItem? _lineOf(
    Decision row,
    DecisionEntry entry, {
    DateTime? at,
  }) {
    final key = switch (entry.kind) {
      DecisionEntryKind.note || DecisionEntryKind.answer => entry.id,
      DecisionEntryKind.patch => 'v${entry.version}',
      _ => null,
    };
    // A page's note it started from has its own line, the page's.
    if (key == null || (row.fromNote != null && entry.id == 'n1')) return null;
    return ChatItem(
      id: 'decision:${row.id}:$key',
      kind: ChatItemKind.decisionLine,
      truncated: false,
      running: false,
      queued: false,
      decisionId: row.id,
      entry: entry,
      at: at ?? entry.at,
    );
  }

  /// Tells [chatLines] [line], of [row]'s chat.
  void _tellChat(Decision row, ChatItem line) => _tellLine(row.chatId, line);

  /// Tells [chatLines] [line], of chat [chatId].
  void _tellLine(int chatId, ChatItem line) => _inOrder.tell(() {
    if (!_chatLines.isClosed) _chatLines.add((chatId: chatId, line: line));
  });

  /// Tells [linesGone] that line [id] left chat [chatId].
  void _lineWent(int chatId, String id) => _inOrder.tell(() {
    if (!_linesGone.isClosed) _linesGone.add((chatId: chatId, id: id));
  });

  /// A line of a thread, as the app gets it.
  static DecisionEntry _entryOf(Map<String, Object?> line) => DecisionEntry(
    id: line['id'] as String?,
    kind: DecisionEntryKind.fromJson('${line['kind']}'),
    at: DateTime.parse(line['at'] as String),
    pin: line['pin'] as String?,
    path: line['path'] as String?,
    element: line['element'] as String?,
    address: line['address'] as String?,
    pageVersion: line['pageVersion'] as int?,
    words: wordsIn(line),
    version: line['version'] as int?,
    text: line['text'] as String?,
    chips: MessageChips.of(line),
    images: (line['images'] as List?)?.cast<String>(),
    options: (line['options'] as List?)?.cast<String>(),
    checkAnswer: switch (line['checkAnswer']) {
      final String word => CheckAnswer.fromJson(word),
      _ => null,
    },
    block: line['block'] as String?,
    replyTo: line['replyTo'] as String?,
    deletes: line['deletes'] as String?,
    edits: line['edits'] as String?,
    calls: line['calls'] as bool?,
    commits: (line['commits'] as List?)?.cast<String>(),
    sendId: line['sendId'] as String?,
  );

  /// The options [row] was settled on, by its thread's last settle.
  Future<List<String>> _settledOn(Decision row) async {
    final settles = [
      for (final entry in await _threadOf(row))
        if (entry['kind'] == 'settle') entry,
    ];
    return settles.isEmpty
        ? []
        : (settles.last['options'] as List).cast<String>();
  }

  /// The commits linked to [row], each once, in the order they were.
  Future<List<_LinkedCommit>> _commitsOf(Decision row) async =>
      _commitsIn(await _threadOf(row));

  /// The commits [thread]'s links linked, each once, in the order they
  /// were, each of the repository its latest link names.
  static List<_LinkedCommit> _commitsIn(List<Map<String, Object?>> thread) {
    final commits = <String, String?>{};
    for (final entry in thread) {
      if (entry['kind'] != 'link') continue;
      final elsewhere = entry['repositories'] as Map? ?? const {};
      for (final commit in (entry['commits'] as List).cast<String>()) {
        commits[commit] = elsewhere[commit] as String?;
      }
    }
    return [
      for (final MapEntry(key: sha, value: gitDir) in commits.entries)
        (sha: sha, gitDir: gitDir),
    ];
  }

  /// The commits linked to [row], each once, the newest last
  /// ([_LinkedTogether.of]), each with its subject and its author's date as
  /// its repository has them, as held ([_linked]); none for one it doesn't
  /// hold. [again], main is asked again of those not on it.
  Future<List<DecisionCommit>> _linkedCommitsOf(
    Decision row, {
    bool again = false,
  }) async => _linked.of(row.projectId, await _commitsOf(row), again: again);

  /// Holds [row]'s standing as [read] has it (S723), when nothing was
  /// written in its folder since: it's of the version [row] is at now, and
  /// its thread was held. Whether it did.
  bool _take(Decision row, _StartReads read) {
    final folder = '$directory/${row.folder}';
    final held = read.decisions[folder];
    if (held == null ||
        held.version != row.latestVersion ||
        !_threads.holds(_threadPathOf(row))) {
      return false;
    }
    _markdowns.putIfAbsent(
      folder,
      () => (version: held.version, markdown: held.markdown),
    );
    _codes.putIfAbsent(
      folder,
      () => (version: held.version, lines: held.code),
    );
    _addressed.putIfAbsent(row.folder, () => held.addresses);
    _captures.putIfAbsent(row.folder, () => held.captures);
    return true;
  }

  /// Holds [row]'s standing, read from its folder (S527): its thread, its
  /// latest version and its code references, and its captures, as
  /// the start reads each decision's once. One whose files can't be read
  /// is left to what reads it, which says so.
  Future<void> _hold(Decision row) async {
    try {
      await _threadOf(row);
      final folder = '$directory/${row.folder}';
      final version = row.latestVersion;
      final markdown = await _versionOf(row, version);
      final lines = await _codeRead(row, version);
      // One written meanwhile is the newer.
      _markdowns.putIfAbsent(
        folder,
        () => (version: version, markdown: markdown),
      );
      _codes.putIfAbsent(folder, () => (version: version, lines: lines));
      await _capturesOf(row);
    } on Object {
      return;
    }
  }

  /// Reads the subjects and dates of every commit linked to a decision,
  /// in the background, one run of git for each repository, and holds them
  /// ([_linked]; S527): a standing asked meanwhile waits for them.
  Future<void> _readLinked() async {
    final linked = <int, Set<_LinkedCommit>>{};
    for (final row in [..._rows.values]) {
      if ((row.commits ?? 0) == 0) continue;
      (linked[row.projectId] ??= {}).addAll(await _commitsOf(row));
    }
    for (final MapEntry(key: projectId, value: commits) in linked.entries) {
      unawaited(
        _linked
            .of(projectId, commits)
            .then<void>(
              (_) {},
              onError: (Object error) => _log(
                'could not read the commits linked to project $projectId\'s '
                'decisions: $error',
              ),
            ),
      );
    }
  }

  /// Commits [shas], linked to decisions, by each sha, read in one run of
  /// git (S352): each with its subject and its author's date as its
  /// repository, [of], has them; one it doesn't hold, or of a project with
  /// none, with its sha alone, and the others as they are. Each held one's
  /// whole sha too, by its sha as linked. And whether its repository
  /// answered: one it said it doesn't hold is held so, as the others are
  /// (S527).
  Future<_CommitsRead> _commitsRead(
    _RepositoryOf of,
    Iterable<String> shas,
  ) async {
    final gitDir = shas.isEmpty ? null : await _gitDirOf(of);
    final held = gitDir == null ? null : await _subjectsAndDates(gitDir, shas);
    return (
      commits: {
        for (final sha in shas)
          sha: switch (held?[sha]) {
            (_, final subject, final at) => DecisionCommit(
              sha: sha,
              subject: subject,
              at: at,
            ),
            null => DecisionCommit(sha: sha),
          },
      },
      whole: {
        for (final MapEntry(key: sha, value: (whole, _, _))
            in (held ?? const {}).entries)
          sha: whole,
      },
      answered: held != null,
    );
  }

  /// The main branch of the repository [gitDir] now, as a review's base has it
  /// (S894; [GitRefs.defaultBranch]), where the repository has that branch as its
  /// own, else its own `main` or `master`: a remote that renamed its main is
  /// still named here by the old one, as a fetch leaves `origin/HEAD` as it was.
  /// Its ref, and the commit it's at, null for a repository with none of them.
  Future<_MainBranch> _mainOf(String gitDir) async {
    final refs = await reviews._git.refsOf(gitDir);
    final named = 'refs/heads/${await refs.defaultBranch()}';
    final ref = [named, 'refs/heads/main', 'refs/heads/master'].firstWhere(
      (ref) => refs.commitOf(ref) != null,
      orElse: () => named,
    );
    return (ref: ref, at: refs.commitOf(ref));
  }

  /// The names of the main branches of the repositories [row]'s commits are of,
  /// as `main`, or `main or trunk`.
  Future<String> _mainNamesOf(Decision row) async {
    final own = await _gitDirOrNull(row.projectId);
    final gitDirs = {
      for (final (sha: _, :gitDir) in await _commitsOf(row)) ?(gitDir ?? own),
    };
    final names = {
      for (final gitDir in gitDirs)
        (await _mainOf(gitDir)).ref.substring('refs/heads/'.length),
    };
    return names.join(' or ');
  }

  /// The whole shas of the commits on the main branch of repository [of], the
  /// newest last, each after its parents whatever their dates (L611), as
  /// [_asLanded] orders them. Where it went on from [past], as last read,
  /// those past it alone, which [_MainRead.goesOn] says: they come after the
  /// ones read before, as a read of them all gives them. Null when it's as
  /// [past] has it, and when git tells none, as for a repository with no
  /// such branch.
  Future<_MainRead?> _mainRead(_RepositoryOf of, {_MainAt? past}) async {
    final gitDir = await _gitDirOf(of);
    if (gitDir == null) return null;
    final (:ref, at: tip) = await _mainOf(gitDir);
    if (tip == null) return null;
    final at = (tip: tip, cutAt: await _cutAt(gitDir));
    if (at == past) return null;
    // One whose clone was deepened may have more behind the same commits.
    if (past != null && at.cutAt == past.cutAt) {
      final gained = await _parentsOf(gitDir, [tip, '^${past.tip}']);
      if (gained != null && _goesOn(gained, tip, past.tip)) {
        return (shas: _asLanded(gained, tip), goesOn: true, at: at);
      }
    }
    final all = await _parentsOf(gitDir, [tip]);
    return all == null
        ? null
        : (shas: _asLanded(all, tip), goesOn: false, at: at);
  }

  /// Where the clone [gitDir] is cut, as git keeps it in its `shallow`: the
  /// commits whose parents it doesn't hold. Empty for a whole one.
  static Future<String> _cutAt(String gitDir) async {
    try {
      return await File('$gitDir/shallow').readAsString();
    } on PathNotFoundException {
      return '';
    }
  }

  /// The parents of each commit of the repository [gitDir] that [asked], as
  /// `rev-list` takes it, names, by its whole sha; null when git failed.
  Future<Map<String, List<String>>?> _parentsOf(
    String gitDir,
    List<String> asked,
  ) async {
    final listed = await _gitRuns.run(gitDir, [
      'rev-list',
      '--parents',
      ...asked,
      '--',
    ], isGitDir: true);
    if (listed.exitCode != 0) return null;
    return {
      for (final line in LineSplitter.split((listed.stdout as String).trim()))
        if (line.split(' ') case [final sha, ...final parents]) sha: parents,
    };
  }

  /// Whether main, now at [tip], went on from [past]: [past] is behind it by
  /// first parents alone, through the commits it [gained]. Not one written
  /// anew, nor one moved to a branch that main was merged into, whose own
  /// line is another.
  static bool _goesOn(
    Map<String, List<String>> gained,
    String tip,
    String past,
  ) {
    var sha = tip;
    while (sha != past) {
      final parents = gained[sha];
      if (parents == null || parents.isEmpty) return false;
      sha = parents.first;
    }
    return true;
  }

  /// The commits of [parents], each with its parents' shas, that [tip] is or
  /// comes from, as they landed: a merge right after those it brought in,
  /// and they after all that main had before it. So main as it was at any
  /// commit of its own line begins its order at every one after, whichever
  /// read gives it.
  static List<String> _asLanded(Map<String, List<String>> parents, String tip) {
    final landed = <String>{};
    final ahead = [tip];
    while (ahead.isNotEmpty) {
      final before = parents[ahead.last]!
          .where((sha) => parents.containsKey(sha) && !landed.contains(sha))
          .firstOrNull;
      if (before == null) {
        landed.add(ahead.removeLast());
      } else {
        ahead.add(before);
      }
    }
    return [...landed];
  }

  /// The git directory of repository [of]; null for a project with none.
  Future<String?> _gitDirOf(_RepositoryOf of) async =>
      of.gitDir ?? await _gitDirOrNull(of.projectId!);

  /// Commits [shas]' whole shas, subjects and authors' dates, in UTC, by
  /// each sha as given, as the repository [gitDir] has them, read in one run
  /// of git: one it doesn't hold, or that isn't a commit, has none, and the
  /// others theirs (S352). Null when git failed.
  Future<Map<String, (String, String, DateTime)>?> _subjectsAndDates(
    String gitDir,
    Iterable<String> shas,
  ) async {
    final asked = [...shas];
    final result = await _gitRuns.run(gitDir, [
      'log',
      '--no-walk=unsorted',
      '--ignore-missing',
      '--format=%H%x00%s%x00%aI',
      for (final sha in asked) '$sha^{commit}',
      '--',
    ], isGitDir: true);
    if (result.exitCode != 0) return null;
    final read = <String, (String, String, DateTime)>{};
    for (final line in LineSplitter.split(result.stdout as String)) {
      if (line.split('\x00') case [
        final full,
        final subject,
        final date,
      ]) {
        final at = DateTime.parse(date).toUtc();
        // Each sha as linked, a short one included.
        for (final sha in asked) {
          if (full.startsWith(sha.toLowerCase())) {
            read[sha] = (full, subject, at);
          }
        }
      }
    }
    return read;
  }

  /// [row], built when it is settled and one of the commits linked to it
  /// is on its repository's main now, as [mains] has them when given; else as
  /// it is: git is asked with no write waiting on it (S545, S600), then it's
  /// built in a write of its own, as it stands then: one that a write left
  /// unsettled meanwhile stays as it is.
  Future<Decision> _followMain(Decision row, {_MainBranches? mains}) async {
    if (!await _onMain(row, mains: mains)) return _rows[row.id!] ?? row;
    return _write(() async {
      final now = _rows[row.id!] ?? row;
      if (now.state != DecisionState.settled || _closed) return now;
      await _tellOrder(now);
      return _built(now);
    });
  }

  /// Whether [row] is settled and one of the commits linked to it is on its
  /// repository's main now, as git tells.
  Future<bool> _onMain(Decision row, {_MainBranches? mains}) async =>
      row.state == DecisionState.settled &&
      await _anyOnMain(row.projectId, await _commitsOf(row), mains: mains);

  /// Whether one of [commits], linked to a decision of project [projectId],
  /// is on its repository's main now, as git tells: never asked in a
  /// write, which would hold every other. Once one is, the places of those
  /// read are read as main has them now, for the write that builds it to
  /// tell (L611); it waits for no read of the commits themselves.
  Future<bool> _anyOnMain(
    int projectId,
    List<_LinkedCommit> commits, {
    _MainBranches? mains,
  }) async {
    if (commits.isEmpty) return false;
    final each = mains ?? _MainBranches(_mainOf);
    final own = await _gitDirOrNull(projectId);
    for (final (:sha, :gitDir) in commits) {
      final its = gitDir ?? own;
      if (its != null && await _isOnMain(its, sha, each)) {
        await _linked.placeAgain(projectId, commits);
        return true;
      }
    }
    return false;
  }

  /// Whether [commit] is on the main of the repository [gitDir] now, the
  /// branch [mains] names.
  Future<bool> _isOnMain(
    String gitDir,
    String commit,
    _MainBranches mains,
  ) async {
    final (:ref, :at) = await mains.of(gitDir);
    return at != null &&
        await _gitHolds(gitDir, ['merge-base', '--is-ancestor', commit, ref]);
  }

  /// Whether the repository [gitDir] has [commit].
  Future<bool> _has(String gitDir, String commit) =>
      _gitHolds(gitDir, ['cat-file', '-e', '$commit^{commit}']);

  /// The first of the repositories [gitDirs] that has [commit]; null for
  /// none.
  Future<String?> _holderOf(String commit, Set<String> gitDirs) async {
    for (final gitDir in gitDirs) {
      if (await _has(gitDir, commit)) return gitDir;
    }
    return null;
  }

  /// [row], built.
  Future<Decision> _built(Decision row) =>
      _update(row.copyWith(state: DecisionState.built), (t) => [t.state]);

  /// Builds each of [rows] settled one of whose linked commits is on its
  /// repository's main now: git asked of each with no write waiting on it,
  /// so that no standing waits for git (S545), and each built in a write
  /// of its own, as it stands then: one that a write left unsettled
  /// meanwhile stays as it is.
  Future<void> _buildOnMain(Iterable<Decision> rows) async {
    final mains = _MainBranches(_mainOf);
    for (final row in rows) {
      if (_closed) return;
      await _followMain(row, mains: mains);
    }
  }

  /// Looks again, once as the server starts, for the commits linked to each
  /// decision still settled, none on its repository's main (S702): one
  /// linked as its project's that another repository its chats work in has
  /// on main, and one that the repository it was linked in no longer has.
  /// A link of those found, of the time of its last, names their
  /// repositories, so the next start knows them.
  Future<void> _lookAgain() async {
    final ofChats = <int, Future<Set<String>>>{};
    final mains = _MainBranches(_mainOf);
    for (final row in _waitingOnMain()) {
      if (_closed) return;
      try {
        final own = await _gitDirOrNull(row.projectId);
        final others = await (ofChats[row.projectId] ??= _gitDirsOfChats(
          row.projectId,
        ));
        final found = <String, String>{};
        for (final (:sha, :gitDir) in await _commitsOf(row)) {
          final its = gitDir ?? own;
          final held = its != null && await _has(its, sha);
          if (held && gitDir != null) continue;
          if (await _elsewhere(sha, {?own, ...others}, mains, held: held)
              case final other? when other != its) {
            found[sha] = other;
          }
        }
        // Built meanwhile, as its main moved, it waits for none.
        if (found.isEmpty || _closed) continue;
        if (_rows[row.id!]?.state != DecisionState.settled) continue;
        await _link(
          row,
          [...found.keys],
          elsewhere: {
            for (final MapEntry(key: sha, value: gitDir) in found.entries)
              if (gitDir != own) sha: gitDir,
          },
          at: row.linkedAt,
        );
      } on Object catch (error) {
        _log('could not look for ${_idOf(row)}\'s commits again: $error');
      }
    }
  }

  /// The first of the repositories [gitDirs] whose main has [commit], else,
  /// when its own doesn't hold it ([held]), the first that has it; null for
  /// none.
  Future<String?> _elsewhere(
    String commit,
    Set<String> gitDirs,
    _MainBranches mains, {
    required bool held,
  }) async {
    for (final gitDir in gitDirs) {
      if (await _isOnMain(gitDir, commit, mains)) return gitDir;
    }
    return held ? null : await _holderOf(commit, gitDirs);
  }

  /// Follows the main of each repository a settled decision has commits of
  /// linked, none on main yet, so it is built as one gets there, told to
  /// the app with no read of it; and stops following the others'. A main
  /// is followed by a watch on its `refs/heads`, else, as in a repository
  /// whose refs are in a reftable, read every [mainEvery]. It is read once
  /// as the following starts, too: it may have moved since it was last
  /// read. A repository that isn't there is followed by none. Which branch it
  /// is, git tells beside the writes ([_startFollowing]).
  Future<void> _followMains() => _following.run(() async {
    try {
      final waiting = <String>{};
      final projects = <int>{};
      for (final row in _waitingOnMain()) {
        for (final commit in await _commitsOf(row)) {
          if (commit.gitDir == null) projects.add(row.projectId);
          if (await _gitDirOfLinked(row, commit) case final gitDir?) {
            waiting.add(gitDir);
          }
        }
      }
      _ownGitDirs.removeWhere((projectId, _) => !projects.contains(projectId));
      for (final gitDir in _mains.keys.toList()) {
        if (!waiting.contains(gitDir)) await _mains.remove(gitDir)?.stop();
      }
      for (final gitDir in waiting) {
        if (_mains.containsKey(gitDir)) continue;
        if (!await Directory(gitDir).exists()) continue;
        if (_closed) return;
        final follow = _mains[gitDir] = _MainFollow();
        unawaited(_mainReads.run(() => _startFollowing(gitDir, follow)));
      }
    } on Object catch (error) {
      _log('could not follow the decisions\' mains: $error');
    }
  });

  /// Has [follow] follow the main of the repository [gitDir], unless it's
  /// followed no more by then.
  Future<void> _startFollowing(String gitDir, _MainFollow follow) async {
    try {
      if (_mains[gitDir] != follow) return;
      final ref = await RefFollow.start(
        gitDir: gitDir,
        ref: (await _mainOf(gitDir)).ref,
        every: mainEvery,
        moved: () => unawaited(_mainMoved(gitDir)),
        failed: (error) => _log('could not watch $gitDir\'s main: $error'),
        watch: folderWatch,
      );
      if (_mains[gitDir] == follow) {
        follow.ref = ref;
      } else {
        await ref.stop();
      }
    } on Object catch (error) {
      _log('could not follow $gitDir\'s main: $error');
    }
  }

  /// The settled decisions with commits linked, none on main as they were
  /// last asked of.
  List<Decision> _waitingOnMain() => [
    for (final row in _rows.values)
      if (row.state == DecisionState.settled && (row.commits ?? 0) > 0) row,
  ];

  /// The git directory of the repository [commit], linked to [row], is of,
  /// its project's read once while a decision waits on it ([_ownGitDirs]);
  /// null for a project with none.
  Future<String?> _gitDirOfLinked(Decision row, _LinkedCommit commit) async {
    if (commit.gitDir case final gitDir?) return gitDir;
    if (_ownGitDirs[row.projectId] case final own?) return own;
    final own = await _gitDirOrNull(row.projectId);
    if (own != null) _ownGitDirs[row.projectId] = own;
    return own;
  }

  /// Builds each settled decision one of whose linked commits is on the
  /// main of its repository now, of those with one of the repository
  /// [gitDir], as its main may have moved: one read at a time, and one more
  /// for all that came during it, beside the writes, which wait for none of
  /// its git ([_buildOnMain]; S545). Only a row with commits linked has its
  /// thread read ([Decision.commits]; S491): in one write, a project's
  /// hundreds read held every write.
  Future<void> _mainMoved(String gitDir) async {
    final follow = _mains[gitDir];
    if (follow == null || follow.queued) return;
    follow.queued = true;
    try {
      await _mainReads.run(() async {
        follow.queued = false;
        if (_closed) return;
        final rows = <Decision>[];
        for (final row in _waitingOnMain()) {
          for (final commit in await _commitsOf(row)) {
            if (await _gitDirOfLinked(row, commit) != gitDir) continue;
            rows.add(row);
            break;
          }
        }
        await _buildOnMain(rows);
      });
    } on Object catch (error) {
      _log('could not read $gitDir\'s main: $error');
    }
  }

  /// The git directory of project [projectId]'s repository; null for a
  /// project in none.
  Future<String?> _gitDirOrNull(int projectId) async {
    final project = await withSession(
      (session) => Project.db.findById(session, projectId),
    );
    return project?.gitDir;
  }

  /// The repository a chat in [folder] works in, as the projects have it
  /// ([ProjectService.repositoryIn]; S845), [read] what git says of it; with
  /// no projects, what git says alone.
  Future<Repository?> _repositoryIn(
    String folder,
    Future<Repository?> Function(String folder) read,
  ) => switch (projects) {
    final projects? => projects.repositoryIn(folder, read: read),
    null => read(folder),
  };

  /// The git directory of the repository [folder] is in, by the nearest
  /// folder above it that's there, as a chat's work finds its folders'
  /// (S130); null for one in none.
  Future<String?> _gitDirIn(String folder) async =>
      switch (await ReviewService._thereOf(folder)) {
        final there? => (await pages._repositories.of(there))?.gitDir,
        null => null,
      };

  /// The git directories of the repositories project [projectId]'s chats
  /// run in (S702), each once, in the order the chats started: a member's
  /// may be another than its project's.
  Future<Set<String>> _gitDirsOfChats(int projectId) async {
    final folders = {for (final chat in await _chatsOf(projectId)) chat.cwd};
    return {for (final folder in folders) ?await _gitDirIn(folder)};
  }

  /// Project [projectId]'s chats, but those deleted, in the order they
  /// started.
  Future<List<Chat>> _chatsOf(int projectId) async {
    final List<Chat> chats =
        agents?.chats.values.toList() ??
        await withSession<List<Chat>>(
          (session) => Chat.db.find(
            session,
            where: (t) => t.projectId.equals(projectId),
          ),
        );
    return [
      for (final chat in chats)
        if (chat.projectId == projectId && chat.deletedAt == null) chat,
    ]..sort((a, b) => a.id!.compareTo(b.id!));
  }

  /// Whether git, run with [args] in the repository [gitDir], says yes.
  Future<bool> _gitHolds(String gitDir, List<String> args) async {
    final result = await _gitRuns.run(gitDir, args, isGitDir: true);
    return result.exitCode == 0;
  }

  /// Whether the file at [path] is a PNG, by its signature.
  static Future<bool> _holdsPng(String path) async {
    final file = File(path);
    if (!await file.exists()) return false;
    final head = <int>[];
    await for (final chunk in file.openRead(0, pngSignature.length)) {
      head.addAll(chunk);
    }
    return isPng(head);
  }

  /// The CLI's line for captures [added] and [replaced].
  static String _capturedLine(List<String> added, List<String> replaced) {
    String on(List<String> names) => {
      for (final name in names) name.substring(0, name.indexOf('.')),
    }.join(', ');
    if (added.isEmpty) {
      return '${_count(replaced.length, 'capture')} replaced on '
          '${on(replaced)}';
    }
    final parts = [for (final name in added) name.split('.')];
    final across = [
      for (var at = 0; at < 4; at++)
        {for (final part in parts) part[at]}.join(', '),
    ].join(' × ');
    final line = '${_count(added.length, 'capture')}: $across';
    return replaced.isEmpty
        ? line
        : '$line · ${replaced.length} replaced on ${on(replaced)}';
  }

  /// The screens of [captures] some of [options] have and others lack, as
  /// `b, c have none at heada · 412 · light; a has none at headb · 412 ·
  /// light`, each a state, width and theme, in name order; empty when every
  /// option has each. The capture bar shows every option at the one screen
  /// it's on, and one with none there draws Missing.
  static String _gapsOf(List<String> options, List<String> captures) {
    final screens = <String, Set<String>>{};
    for (final name in captures) {
      final at = name.indexOf('.');
      final screen = name.substring(at + 1, name.length - '.png'.length);
      (screens[screen] ??= {}).add(name.substring(0, at));
    }
    return [
      for (final MapEntry(key: screen, value: have)
          in screens.entries.toList()..sort((a, b) => a.key.compareTo(b.key)))
        if ([
              for (final option in options)
                if (!have.contains(option)) option,
            ]
            case final lack when lack.isNotEmpty)
          '${lack.join(', ')} ${lack.length == 1 ? 'has' : 'have'} none at '
              '${screen.split('.').join(' · ')}',
    ].join('; ');
  }

  /// [count] [thing]s, as `1 capture` or `8 captures`.
  static String _count(int count, String thing) =>
      count == 1 ? '1 $thing' : '$count ${thing}s';

  /// [row]'s version [version], its Markdown as sent: the latest as held
  /// ([_markdowns]), an older one as its file keeps it.
  Future<String> _versionOf(Decision row, int version) async {
    if (version < 1 || version > row.latestVersion) {
      throw _notFound('${_idOf(row)} has no v$version');
    }
    if (_markdowns['$directory/${row.folder}'] case (
      version: final held,
      :final markdown,
    ) when held == version) {
      return markdown;
    }
    return CallTiming.timed(
      CallPart.files,
      () => File('$directory/${row.folder}/v$version.md').readAsString(),
    );
  }

  /// [row]'s version [version], in blocks, read with its options' addresses
  /// when it has them ([_hasAddresses]).
  Future<List<DecisionBlock>> _blocksOf(Decision row, int version) async =>
      decisionBlocks(
        await _versionOf(row, version),
        row.kind,
        addresses: await _hasAddresses(row),
      );

  /// The file the folder of a decision its agent opens from S181 on holds,
  /// written before its v1.md: its options' headings name the page's states
  /// they're drawn in, their addresses (decisionBlocks). The others', one
  /// from before, Claude's asks and the server's own checks, read as they
  /// always did.
  static const _addressesMark = 'addresses';

  /// Whether each decision's folder, by its path from the data directory,
  /// holds [_addressesMark], as read once.
  final _addressed = <String, bool>{};

  /// Whether [row]'s options name their states ([_addressesMark]).
  Future<bool> _hasAddresses(Decision row) async =>
      _addressed[row.folder] ??= await File(
        '$directory/${row.folder}/$_addressesMark',
      ).exists();

  /// The file that holds the day the words of a check of the server's own
  /// name ([SaidDay]; S846), written before its v1.md; none where they name
  /// none, nor for one from before.
  static const _dayFile = 'day.json';

  /// The day [row]'s words name, which only the server's own ever do
  /// ([_dayFile]).
  Future<SaidDay?> _dayOf(Decision row) async {
    if (row.byServer != true) return null;
    final file = File('$directory/${row.folder}/$_dayFile');
    if (!await file.exists()) return null;
    return SaidDay.fromJson(
      jsonDecode(await file.readAsString()) as Map<String, dynamic>,
    );
  }

  /// The lines of [row]'s version [version]'s code references, as written
  /// with it; null for a version written before they were kept. The
  /// latest's as held ([_codes]), an older one's as its file keeps them.
  Future<List<DecisionCode>?> _codeOf(Decision row, int version) async {
    if (_codes['$directory/${row.folder}'] case (
      version: final held,
      :final lines,
    ) when held == version) {
      return lines;
    }
    return _codeRead(row, version);
  }

  /// The lines of [row]'s version [version]'s code references, as its
  /// file keeps them; null for none.
  Future<List<DecisionCode>?> _codeRead(Decision row, int version) async {
    final file = File(_codePath('$directory/${row.folder}', version));
    if (!await file.exists()) return null;
    return _codeIn(await file.readAsString());
  }

  /// The path of the code references' lines of version [version] in
  /// [folder], a decision's by its path.
  static String _codePath(String folder, int version) =>
      '$folder/v$version.code.json';

  /// The code references' lines [text] holds, such a file's.
  static List<DecisionCode> _codeIn(String text) => List.unmodifiable([
    for (final code in jsonDecode(text) as List)
      DecisionCode.fromJson(code as Map<String, dynamic>),
  ]);

  /// [row]'s captures, as held ([_captures]): listed from its folder the
  /// first time, unless a write listed them meanwhile, which holds what it
  /// wrote.
  Future<_Captures> _capturesOf(Decision row) async {
    if (_captures[row.folder] case final held?) return held;
    final listed = await _capturesListed(row);
    return _captures[row.folder] ??= listed;
  }

  /// [row]'s captures in its folder now, each with its size.
  Future<_Captures> _capturesListed(Decision row) async {
    final folder = Directory('$directory/${row.folder}/captures');
    if (!await folder.exists()) return _noCaptures;
    final sizes = <String, (int, int)?>{};
    await for (final entry in folder.list(followLinks: false)) {
      if (entry is File && entry.path.endsWith('.png')) {
        sizes[_nameOf(entry)] = await PageService._pngSizeOf(entry.path);
      }
    }
    return _capturesBy(sizes);
  }

  /// A decision's with none.
  static const _Captures _noCaptures = (names: [], sizes: []);

  /// The captures [sizes] names, in name order.
  static _Captures _capturesBy(Map<String, (int, int)?> sizes) {
    final names = List<String>.unmodifiable(sizes.keys.toList()..sort());
    return (
      names: names,
      sizes: List.unmodifiable([
        for (final name in names)
          if (sizes[name] case (final width, final height))
            CaptureSize(name: name, width: width, height: height),
      ]),
    );
  }

  static String _nameOf(FileSystemEntity entry) => _nameOfPath(entry.path);

  static String _nameOfPath(String path) =>
      path.substring(path.lastIndexOf('/') + 1);

  static String _idOf(Decision row) => '${row.topic}/${row.code}';

  /// Whether [row] is a page's question: pinned to its topic's page.
  static bool isOnPage(Decision row) =>
      row.pageAt != null || row.pageOn != null || row.fromNote != null;

  /// A page's pin as `--at`, `--on` or `--from` gave it, its ends trimmed;
  /// null for none or a blank one.
  static String? _pinOf(String? pin) => switch (pin?.trim()) {
    final value? when value.isNotEmpty => value,
    _ => null,
  };

  /// [at], the page's state a question is pinned to, as the fragment of
  /// the address the app opens it at (L255): with its `#`, added when `--at`
  /// named it without, as `list-a`; null for none.
  static String? _fragmentOf(String? at) => switch (_pinOf(at)) {
    final state? when state.startsWith('#') => state,
    final state? => '#$state',
    null => null,
  };

  /// [row]'s state, as `open` prints it.
  static String _openedState(Decision row) => switch (row.state) {
    DecisionState.waiting => 'waiting',
    DecisionState.notBlocking => switch (row.goesOnWith) {
      final option? => 'not blocking, goes on with $option',
      null => 'not blocking',
    },
    DecisionState.settled => 'settled',
    DecisionState.built => 'built',
    DecisionState.withdrawn => 'withdrawn',
    DecisionState.unknown => 'unknown',
  };

  /// [row]'s state, as `show` and `link` print it: a settled one with the
  /// options it was settled on, as `settled on A`, or for a check its
  /// answer's word settled, `done` or `approved` (S86).
  Future<String> _stateOf(Decision row) async {
    if (row.state != DecisionState.settled) return _openedState(row);
    if (row.kind == DecisionKind.check) return _settledWordOf(row);
    final options = await _settledOn(row);
    return 'settled on ${options.isEmpty ? 'none' : options.join(', ')}';
  }

  /// [row]'s state, as `list --open` prints it.
  static String _listedState(Decision row) => switch (row.goesOnWith) {
    final option? when row.state == DecisionState.notBlocking =>
      'goes on with $option',
    _ => _openedState(row),
  };

  /// Refuses what the server reads through `gh`, which it runs without, as
  /// [message] says it to an agent.
  static AgentException _noGitHub(String message) => refusal(
    AgentErrorKind.invalid,
    message,
    says:
        'Ruddr reads GitHub through its gh program. Install gh on $yourPc, '
        'then run `gh auth login`.',
  );

  /// What you read when a note, a reply or an answer of yours has gone to its
  /// agent by the time you delete it, or edit it.
  static const _sentUndeletable =
      "It was already sent, so it can't be deleted.";
  static const _sentUneditable =
      "It was already sent, so it can't be edited. Reply instead.";

  /// Refuses to start an agent in project [projectId], which has no folder,
  /// as one being deleted has none.
  static AgentException _noFolder(int projectId) => refusal(
    AgentErrorKind.invalid,
    'project $projectId has no folder to start an agent in',
    says: 'This project has no folder, so no agent can start in it.',
  );

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  static AgentException _notFound(String message) =>
      AgentException(kind: AgentErrorKind.notFound, message: message);

  static AgentException _unavailable(String message) =>
      AgentException(kind: AgentErrorKind.unavailable, message: message);
}

/// Your answer to one of the server's own checks or decisions (S222;
/// DecisionService.serverAnswers): its row's [id], and the titles of the
/// [options] you picked, none for a check.
typedef ServerAnswer = ({int id, List<String> options});

/// What closes or reopens a decision in its thread
/// ([DecisionService._closingIn]): its agent's settle or withdrawal, or
/// your note that reopened it (A383).
enum _Closing { settle, withdraw, reopen }

/// What goes into a chat's agent ([DecisionService._typeOwed]): its [text]
/// as it goes in, null where it doesn't yet (S705); once hc took it, what
/// the decisions' and the pages' rows keep of it, [given], in one of their
/// writes; and what the sources of its other lines keep, [linesGiven],
/// under locks of their own, beside the writes.
///
/// [gives] is all of it as a chat's record keeps it from before hc types it.
typedef _Going = ({
  Future<String?> Function() text,
  _Gives gives,
  Future<void> Function() given,
  Future<void> Function() linesGiven,
});

/// What a chat's agent is owed ([DecisionService._owedTo]).
typedef _Owed = ({
  List<String> lines,
  Map<int, int> upTo,
  Map<int, int> pagesUpTo,
  Map<int, List<DraftGiven>> drafts,
  Map<int, int> questionsUpTo,
  Map<OwedLines, List<int>> asked,
});

/// What a chat's agent is given as its notes go in ([DecisionService._typeOwed]),
/// as its record keeps it until it's marked given (S853; AgentService.typeFor):
/// by each decision's, each page's and each block's row, the latest of yours;
/// by each page's, the drafts for GitHub under them (S979);
/// the ids of each source's other lines, by its name; or the routine's run that
/// goes by itself.
final class _Gives {
  const _Gives({
    this.upTo = const {},
    this.pagesUpTo = const {},
    this.drafts = const {},
    this.questionsUpTo = const {},
    this.lines = const {},
    this.run,
  });

  final Map<int, int> upTo;
  final Map<int, int> pagesUpTo;
  final Map<int, List<DraftGiven>> drafts;
  final Map<int, int> questionsUpTo;
  final Map<String, List<int>> lines;
  final ({int id, DateTime due})? run;

  static const _by = 'decisions';

  String get written => jsonEncode({
    'by': _by,
    if (upTo.isNotEmpty) 'upTo': _named(upTo),
    if (pagesUpTo.isNotEmpty) 'pagesUpTo': _named(pagesUpTo),
    if (drafts.isNotEmpty)
      'drafts': {
        for (final MapEntry(:key, :value) in drafts.entries) '$key': value,
      },
    if (questionsUpTo.isNotEmpty) 'questionsUpTo': _named(questionsUpTo),
    if (lines.isNotEmpty) 'lines': lines,
    if (run case (:final id, :final due))
      'run': {'id': id, 'due': due.toUtc().toIso8601String()},
  });

  /// What [written] says; null for another's.
  static _Gives? read(String written) => switch (jsonDecode(written)) {
    {'by': _by} && final Map<String, Object?> json => _Gives(
      upTo: _numbered(json['upTo']),
      pagesUpTo: _numbered(json['pagesUpTo']),
      drafts: {
        if (json['drafts'] case final Map<String, Object?> drafts)
          for (final MapEntry(:key, :value) in drafts.entries)
            int.parse(key): [
              for (final given in value! as List)
                DraftGiven.fromJson(given as Map<String, dynamic>),
            ],
      },
      questionsUpTo: _numbered(json['questionsUpTo']),
      lines: {
        if (json['lines'] case final Map<String, Object?> lines)
          for (final MapEntry(:key, :value) in lines.entries)
            key: (value! as List).cast<int>(),
      },
      run: switch (json['run']) {
        {'id': final int id, 'due': final String due} => (
          id: id,
          due: DateTime.parse(due),
        ),
        _ => null,
      },
    ),
    _ => null,
  };

  static Map<String, int> _named(Map<int, int> upTo) => {
    for (final MapEntry(:key, :value) in upTo.entries) '$key': value,
  };

  static Map<int, int> _numbered(Object? json) => {
    if (json case final Map<String, Object?> named)
      for (final MapEntry(:key, :value) in named.entries)
        int.parse(key): value! as int,
  };
}

/// A caller of the CLI: its chat; its project, none for a chat in no
/// project; its place, where what it opens is kept ([ChatPlace.place]);
/// the folder it runs in; and whether it's a member, whose questions go to
/// its coordinator (S55).
typedef _Caller = ({
  int chatId,
  int? projectId,
  int place,
  String folder,
  bool member,
});

/// A decision as [DecisionService.open] takes it, checked before it's
/// written ([DecisionService._asked]): its row to write, but its code, its
/// folder, its time and the note it's from; its v1 [markdown]; the lines of
/// its code references; the page's note it's from, as `--from` gave it; and
/// whether its options name their states (S181).
typedef _Asked = ({
  Decision draft,
  String markdown,
  List<DecisionBlock> blocks,
  List<DecisionCode> code,
  String? from,
  bool addresses,
});

/// A commit linked to a decision: its sha as linked, and the git directory
/// of the repository that holds it, null for its project's own (S702), as
/// one linked before it.
typedef _LinkedCommit = ({String sha, String? gitDir});

/// A decision's captures: their [names], in name order, and how large each
/// one is whose header says it.
typedef _Captures = ({List<String> names, List<CaptureSize> sizes});

/// The repository a linked commit is of: its project's own, by the
/// project's id, else another, by its git directory (S702).
typedef _RepositoryOf = ({int? projectId, String? gitDir});

/// What [DecisionService._commitsRead] reads of a repository's commits.
typedef _CommitsRead = ({
  Map<String, DecisionCommit> commits,
  Map<String, String> whole,
  bool answered,
});

/// The commits linked to the decisions, each read once for the server's
/// life (S527; [DecisionService._linked]), those of each repository apart.
final class _LinkedTogether {
  _LinkedTogether(this._read, this._main);

  /// [DecisionService._commitsRead].
  final Future<_CommitsRead> Function(_RepositoryOf of, Iterable<String> shas)
  _read;

  /// [DecisionService._mainRead].
  final Future<_MainRead?> Function(_RepositoryOf of, {_MainAt? past}) _main;

  final _repositories = <_RepositoryOf, _LinkedOfRepository>{};

  /// [commits], linked to a decision of project [projectId], once read, the
  /// newest last (L611): by their places in the history of their
  /// repository's main, whatever order they were linked in. No history
  /// orders those of two repositories: each repository's keep the turns
  /// they were linked at. Those not on main come before them all, as
  /// linked. [again], main is read again where it moved while one of them
  /// wasn't on it.
  Future<List<DecisionCommit>> of(
    int projectId,
    Iterable<_LinkedCommit> commits, {
    bool again = false,
  }) async {
    _RepositoryOf repositoryOf(_LinkedCommit commit) =>
        _repositoryOf(projectId, commit);
    final shas = _byRepository(projectId, commits);
    final read = await Future.wait([
      for (final MapEntry(key: of, value: shas) in shas.entries)
        (_repositories[of] ??= _LinkedOfRepository(
          (shas) => _read(of, shas),
          ({past}) => _main(of, past: past),
        )).of(shas),
    ]);
    if (again) await placeAgain(projectId, commits);
    final each = {
      for (final (index, of) in shas.keys.indexed)
        for (final commit in read[index]) (of, commit.sha): commit,
    };
    int? placeOf(_LinkedCommit commit) =>
        _repositories[repositoryOf(commit)]!.placeOf(commit.sha);
    final placed = <_RepositoryOf, List<_LinkedCommit>>{};
    for (final commit in commits) {
      if (placeOf(commit) == null) continue;
      (placed[repositoryOf(commit)] ??= []).add(commit);
    }
    final next = {
      for (final MapEntry(key: of, value: commits) in placed.entries)
        of: (commits..sort((a, b) => placeOf(a)!.compareTo(placeOf(b)!)))
            .iterator,
    };
    DecisionCommit nextOf(_RepositoryOf of) =>
        each[(of, (next[of]!..moveNext()).current.sha)]!;
    return [
      for (final commit in commits)
        if (placeOf(commit) == null) each[(repositoryOf(commit), commit.sha)]!,
      for (final commit in commits)
        if (placeOf(commit) != null) nextOf(repositoryOf(commit)),
    ];
  }

  /// Whether each of [commits], linked to a decision of project [projectId],
  /// was read, so that [of] waits for no git.
  bool holds(int projectId, Iterable<_LinkedCommit> commits) =>
      _byRepository(projectId, commits).entries.every(
        (each) => _repositories[each.key]?.holds(each.value) ?? false,
      );

  /// Reads each repository's main again where it moved while one of
  /// [commits], read before, wasn't on it. Waits for no read of a commit
  /// itself.
  Future<void> placeAgain(
    int projectId,
    Iterable<_LinkedCommit> commits,
  ) => Future.wait([
    for (final MapEntry(key: of, value: shas) in _byRepository(
      projectId,
      commits,
    ).entries)
      ?_repositories[of]?.placeAgain(shas),
  ]);

  static _RepositoryOf _repositoryOf(int projectId, _LinkedCommit commit) => (
    projectId: commit.gitDir == null ? projectId : null,
    gitDir: commit.gitDir,
  );

  /// The shas of [commits], as linked, by the repository each is of.
  static Map<_RepositoryOf, List<String>> _byRepository(
    int projectId,
    Iterable<_LinkedCommit> commits,
  ) {
    final shas = <_RepositoryOf, List<String>>{};
    for (final commit in commits) {
      (shas[_repositoryOf(projectId, commit)] ??= []).add(commit.sha);
    }
    return shas;
  }
}

/// One repository's commits among those read together ([_LinkedTogether]).
///
/// A decision's are asked as its standing is, whatever the others' wait
/// for (chat-open/p1 A), and git reads them at once, but while
/// [runsAtOnce] of its runs are under way: then the next run takes all
/// those asked meanwhile, so that many decisions take few runs (S352). A
/// commit asked before is waited for, never read again, one its
/// repository doesn't hold too, but one whose read failed, or whose
/// repository didn't answer, which is read again as it's next asked
/// (S527).
///
/// Their places on its main are read after them, and again only as one that
/// wasn't on it is asked for and main moved since (L611): as main grows, it
/// never reorders those already on it. Main's whole history is read once,
/// and what it gained since each time after (S859), so that a place costs
/// what's new, however long a project goes on.
final class _LinkedOfRepository {
  _LinkedOfRepository(this._read, this._main);

  /// Two, so that one run that takes long holds no decision asked after it.
  static const runsAtOnce = 2;

  final Future<_CommitsRead> Function(Iterable<String> shas) _read;
  final Future<_MainRead?> Function({_MainAt? past}) _main;

  /// Each commit asked, by its sha as linked.
  final _commits = <String, Completer<DecisionCommit>>{};

  /// The whole sha of each commit it holds, by its sha as linked.
  final _whole = <String, String>{};

  /// The place of each commit on main, by its whole sha, as main was at
  /// [_at]; its reads one after another, each going on from the one before.
  final _places = <String, int>{};
  _MainAt? _at;
  final _mainReads = Serial('main of linked commits');

  /// Those asked that no run took yet.
  var _next = <String>[];
  var _runs = 0;

  /// The place on main of [sha], as linked, the newest's the highest; null
  /// for one not on it as it was last read.
  int? placeOf(String sha) => _places[_whole[sha]];

  Future<List<DecisionCommit>> of(List<String> shas) {
    final commits = [
      for (final sha in shas)
        (_commits[sha] ??= () {
          _next.add(sha);
          return Completer<DecisionCommit>();
        }()).future,
    ];
    unawaited(_run());
    return Future.wait(commits);
  }

  /// Whether each of [shas], as linked, was read.
  bool holds(List<String> shas) =>
      shas.every((sha) => _commits[sha]?.isCompleted ?? false);

  /// Reads the places again when one of [shas], held, isn't on main as it
  /// was last read, and main moved since.
  Future<void> placeAgain(List<String> shas) async {
    if (shas.any((sha) => _whole.containsKey(sha) && placeOf(sha) == null)) {
      await _place();
    }
  }

  /// Reads the places on main past those read before, or all of them where
  /// it doesn't go on from there; nothing where it's still [_at] the same,
  /// or git tells none.
  Future<void> _place() => _mainReads.run(() async {
    final main = await _main(past: _at);
    if (main == null) return;
    if (!main.goesOn) _places.clear();
    for (final sha in main.shas) {
      _places[sha] = _places.length;
    }
    _at = main.at;
  });

  Future<void> _run() async {
    while (_next.isNotEmpty && _runs < runsAtOnce) {
      final shas = _next;
      _next = [];
      _runs++;
      try {
        final (:commits, :whole, :answered) = await _read(shas);
        if (whole.isNotEmpty) {
          _whole.addAll(whole);
          await _place();
        }
        for (final sha in shas) {
          // Held for good once its repository answered: a sha's subject
          // never changes, and one it doesn't hold stays so till the
          // server's next start.
          final asked = answered ? _commits[sha]! : _commits.remove(sha)!;
          asked.complete(commits[sha]!);
        }
      } on Object catch (error, stack) {
        for (final sha in shas) {
          _commits.remove(sha)!.completeError(error, stack);
        }
      } finally {
        _runs--;
      }
    }
  }
}

/// What [DecisionService._mainRead] reads of a repository's main: the whole
/// shas of its commits, the newest last, whether they go on from where it
/// was read before, or are all of them, and what it was read at.
typedef _MainRead = ({List<String> shas, bool goesOn, _MainAt at});

/// What a main's history is told by: the commit it's at, and where its clone
/// is cut ([DecisionService._cutAt]).
typedef _MainAt = ({String tip, String cutAt});

/// A repository's main branch: its ref, as `refs/heads/main`, and the commit
/// it's at; null for a branch that isn't there.
typedef _MainBranch = ({String ref, String? at});

/// The main branch of each repository asked of in one go, each read once
/// ([DecisionService._mainOf]), however many decisions and commits ask.
final class _MainBranches {
  _MainBranches(this._read);

  final Future<_MainBranch> Function(String gitDir) _read;
  final _each = <String, Future<_MainBranch>>{};

  Future<_MainBranch> of(String gitDir) => _each[gitDir] ??= _read(gitDir);
}

/// How the decisions follow one repository's main: its ref's follow, once it
/// started, and whether a read waits to run.
final class _MainFollow {
  RefFollow? ref;
  var queued = false;

  Future<void> stop() async => ref?.stop();
}
