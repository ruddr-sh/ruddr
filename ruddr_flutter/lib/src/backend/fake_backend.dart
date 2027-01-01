// Grok's and Antigravity's marks below, `_grokMark` and `_antigravityMark`, are
// LobeHub Icons 1.107.0's grok.svg and antigravity.svg, their paths as LobeHub
// draws them (@lobehub/icons-static-svg; github.com/lobehub/lobe-icons at
// 979a584). LobeHub's notice:
//
// MIT License
//
// Copyright (c) 2023 LobeHub
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart'
    show
        SynchronousFuture,
        ValueListenable,
        ValueNotifier,
        immutable,
        listEquals,
        protected,
        setEquals;
import 'package:ruddr_client/asks.dart' show issueAsks;
import 'package:ruddr_client/call_connections.dart' show CallConnections;
import 'package:ruddr_client/find_words.dart' show FindWords, foldWords;
import 'package:ruddr_client/line_marks.dart' show linesStanding;
import 'package:ruddr_client/log_words.dart' show logWordsOf;
import 'package:ruddr_client/message_words.dart'
    show lineWordsOf, startedNameOf, titleTextsOf, writtenMentions;
import 'package:ruddr_client/note_words.dart' show placementsFor;
import 'package:ruddr_client/page_files.dart';
import 'package:ruddr_client/page_kit.dart';
import 'package:ruddr_client/review_notes.dart' show reviewSummaryPath;
import 'package:ruddr_client/server_lacks.dart';
import 'package:ruddr_client/standing.dart' show PageStanding, Standing;
import 'package:ruddr_client/waits_for_post.dart';

import '../model/star.dart';
import '../model/account.dart';
import '../model/agents.dart';
import '../model/awake.dart';
import '../model/answered_thread.dart';
import '../model/background_opened.dart';
import '../model/background_run.dart';
import '../model/box_draft.dart';
import '../model/call.dart';
import '../model/change.dart';
import '../model/check_log.dart';
import '../model/chat.dart';
import '../model/chat_find.dart';
import '../model/chat_map.dart';
import '../model/chat_model.dart';
import '../model/chat_on.dart';
import '../model/chat_order.dart' show placeOf, threadLineOf;
import '../model/chat_thread.dart';
import '../model/decision.dart';
import '../model/feedback.dart';
import '../model/files.dart';
import '../model/found.dart';
import '../model/issues.dart';
import '../model/goals.dart';
import '../model/links.dart';
import '../model/live_terminal.dart';
import '../model/routine.dart';
import '../model/machine.dart';
import '../model/named_file.dart';
import '../model/markdown_edits.dart';
import '../model/note_parts.dart';
import '../model/page.dart';
import '../model/pairing.dart';
import '../model/pause_all.dart';
import '../model/phone_pairing.dart';
import '../model/picture.dart';
import '../model/picture_size.dart';
import '../model/project.dart';
import '../model/quoted_words.dart';
import '../model/project_kept.dart';
import '../model/project_numbers.dart';
import '../model/pull_request.dart';
import '../model/pull_standing.dart';
import '../model/review.dart';
import '../model/review_arrival.dart';
import '../model/review_tests.dart';
import '../model/role.dart';
import '../model/scroll_stretch.dart';
import '../model/shortcuts.dart';
import '../model/state.dart';
import '../model/thread.dart';
import '../model/unposted.dart';
import '../model/work.dart';
import 'backend.dart';
import 'device_pictures.dart';
import 'fake_drafts.dart';
import 'reach.dart';
import 'reconnecting.dart';

/// A backend held in memory, whose chats, projects, decisions and machine
/// are whatever was last set and whose threads hold whatever was written to
/// them, and whose calls come as a test makes them. What you send,
/// interrupt, start, answer, press and note goes in as the server and its
/// agents would take it, and stays on record, as do the places the app
/// sends and the push tokens it registers.
class FakeBackend implements Backend {
  FakeBackend({
    List<Chat> chats = const [],
    Map<ChatId, List<ThreadItem>> threads = const {},
    Map<ChatId, List<ChatThread>> chatThreads = const {},
    Map<ChatThreadId, List<ThreadItem>> threadItems = const {},
    List<Routine> routines = const [],
    this.pageSize = 50,
    int? threadPageSize,
    this.folders = const {},
    Map<ChatId, DateTime> expiries = const {},
    this.roleFiles = shippedRoles,
    Map<ProjectId, List<Role>> projectRoles = const {},
    Map<String, String> roleBodies = const {},
    List<TeamTemplate> teamFiles = const [],
    Map<ProjectId, List<TeamTemplate>> projectTeams = const {},
    this.titles = const {},
    Map<ChatId, ChatDraft> drafts = const {},
    List<Project>? projects,
    Map<ProjectId, List<Note>> notes = const {},
    Map<(String, String), Uint8List> noteImages = const {},
    List<Decision> decisions = const [],
    Map<DecisionId, DecisionView> decisionViews = const {},
    Map<(DecisionId, int), DecisionView> decisionVersions = const {},
    Map<(String, ProjectId?), List<DecisionMatch>> decisionFinds = const {},
    Map<(String, ChatId), List<DecisionMatch>> chatDecisionFinds = const {},
    Map<(DecisionId, String), Uint8List> captures = const {},
    Map<(ChatId, String), Uint8List> images = const {},
    Map<ChatId, StateView> states = const {},
    List<AgentPage> pages = const [],
    Map<PageId, AgentPageView> pageViews = const {},
    Map<(PageId, int, String), Uint8List> pageFiles = const {},
    this.kit = kitStyle,
    Map<PageId, Review> reviews = const {},
    Map<ChatId, AgentPage> reviewOpens = const {},
    Map<(ProjectId, int), AgentPage> pullOpens = const {},
    Map<ProjectId, List<WorkRow>> work = const {},
    Map<ProjectId, List<PullRequest>> pullRequests = const {},
    Map<String, List<PullRequest>> repositoryPulls = const {},
    Map<ProjectId, List<Collaborator>> collaborators = const {},
    Map<(ProjectId, int), IssueGlance> issues = const {},
    Map<ProjectId, List<ProjectIssue>> projectIssues = const {},
    Map<String, List<ProjectIssue>> repositoryIssues = const {},
    Map<ProjectId, IssueLooks> issueLooks = const {},
    Map<ProjectId, List<Unposted>> unposted = const {},
    Map<(PageId, String, CodeSide), List<String>> reviewFiles = const {},
    Map<(PageId, String, CodeSide), CodeTokens> reviewTokens = const {},
    Map<ReviewPosition, List<ReviewDefinition>> reviewDefinitions = const {},
    Map<ReviewPosition, String> reviewHovers = const {},
    Map<(CodeUses, ReviewPosition), List<CodeUse>> reviewUses = const {},
    Map<ReviewPosition, List<CodePlace>> reviewPlaces = const {},
    Map<(PageId, String), CodeBlame> reviewBlames = const {},
    Map<(PageId, String), ReviewCommitDiff> reviewCommitDiffs = const {},
    Map<ProjectId, List<FilesWorktree>> worktrees = const {},
    List<FilesFile> files = const [],
    Map<(String, String), CodeTokens> filesTokens = const {},
    Map<(String, String), List<CodeSymbol>> filesSymbols = const {},
    Map<FilesPosition, List<CodePlace>> filesPlaces = const {},
    Map<(String, String), CodeBlame> filesBlames = const {},
    Map<FilesPosition, String> filesHovers = const {},
    Map<FilesPosition, List<ReviewDefinition>> filesDefinitions = const {},
    Map<(CodeUses, FilesPosition), List<CodeUse>> filesUses = const {},
    this._machine = const Machine(),
    this._account = const SignedIn(plan: 'anywhere'),
    this._starAsk,
    this._pauseAllTold,
    this._disk,
    this.serverRuns,
    Clock? clock,
    List<FoundRepository> found = const [],
    List<ProjectFolder> newProjectFolders = const [],
    this.home = '/home/you',
    this.described = FakeAgents.all,
  }) : threadPageSize = threadPageSize ?? pageSize,
       _found = List.unmodifiable(found),
       _newProjectFolders = List.unmodifiable(newProjectFolders),
       projectRoles = {
         for (final MapEntry(:key, :value) in projectRoles.entries)
           key: [...value],
       },
       _bodies = {...roleBodies},
       teamFiles = [...teamFiles],
       projectTeams = {
         for (final MapEntry(:key, :value) in projectTeams.entries)
           key: [...value],
       },
       _chats = _withThreads(chats, chatThreads, routines),
       _lastChat = chats.fold(0, (last, chat) => math.max(last, chat.id.value)),
       _lastThread = chatThreads.values
           .expand((threads) => threads)
           .fold(0, (last, thread) => math.max(last, thread.id.value)),
       _states = {...states},
       _decisions = List.unmodifiable(
         _decisionsGiven(decisions, decisionViews, pages),
       ),
       _views = {...decisionViews},
       _versions = {...decisionVersions},
       _finds = {...decisionFinds},
       _chatFinds = {...chatDecisionFinds},
       _captures = {...captures},
       _images = {...images},
       _noteImages = {...noteImages},
       _pages = List.unmodifiable(_pagesGiven(pages, pageViews)),
       _pageViews = {...pageViews},
       _pageFiles = {...pageFiles},
       _reviews = {...reviews},
       _reviewOpens = {...reviewOpens},
       _pullOpens = {...pullOpens},
       _work = {
         for (final MapEntry(:key, :value) in work.entries)
           key: List.unmodifiable(value),
       },
       _pullRequests = {
         for (final MapEntry(:key, :value) in pullRequests.entries)
           key: List.unmodifiable(value),
       },
       _repositoryPulls = {
         for (final MapEntry(:key, :value) in repositoryPulls.entries)
           key: List.unmodifiable(value),
       },
       _collaborators = {
         for (final MapEntry(:key, :value) in collaborators.entries)
           key: List.unmodifiable(value),
       },
       _issues = {...issues},
       _projectIssues = {
         for (final MapEntry(:key, :value) in projectIssues.entries)
           key: List.unmodifiable(value),
       },
       _repositoryIssues = {
         for (final MapEntry(:key, :value) in repositoryIssues.entries)
           key: List.unmodifiable(value),
       },
       _issueLooks = {...issueLooks},
       _unposted = {
         for (final MapEntry(:key, :value) in unposted.entries)
           key: {for (final row in value) row.key: row},
       },
       _reviewFiles = {...reviewFiles},
       _reviewTokens = {...reviewTokens},
       _reviewDefinitions = {...reviewDefinitions},
       _reviewHovers = {...reviewHovers},
       _reviewUses = {...reviewUses},
       _reviewPlaces = {...reviewPlaces},
       _reviewBlames = {...reviewBlames},
       _reviewCommitDiffs = {...reviewCommitDiffs},
       _worktrees = {
         for (final MapEntry(:key, :value) in worktrees.entries)
           key: List.unmodifiable(value),
       },
       _files = {for (final file in files) (file.worktree, file.path): file},
       _filesTokens = {...filesTokens},
       _filesSymbols = {...filesSymbols},
       _filesPlaces = {...filesPlaces},
       _filesBlames = {...filesBlames},
       _filesHovers = {...filesHovers},
       _filesDefinitions = {...filesDefinitions},
       _filesUses = {...filesUses},
       _threads = {
         for (final MapEntry(:key, :value) in threads.entries) key: [...value],
       },
       _routines = [...routines],
       _chatThreads = {
         for (final MapEntry(:key, :value) in chatThreads.entries)
           key: [...value],
       },
       _threadItems = {
         for (final MapEntry(:key, :value) in threadItems.entries)
           key: [...value],
       },
       _expiries = {...expiries},
       _drafts = {...drafts},
       _projects = List.unmodifiable(projects ?? _projectsOf(chats)),
       _notes = {
         for (final MapEntry(:key, :value) in notes.entries) key: [...value],
       },
       _clock = clock ?? const Clock(),
       _reachClock = clock;

  /// A copy of what was set, as the server sends a list of its own each time:
  /// the caller's list can change later without changing this one.
  List<Chat> _chats;
  final _changes = StreamController<List<Chat>>.broadcast();

  /// Each chat's thread, the oldest item first.
  final Map<ChatId, List<ThreadItem>> _threads;
  final _writes = StreamController<(ChatId, ThreadChange)>.broadcast();

  /// Each chat's threads, in the order they were started (S94), which its
  /// model tells ([watchModels]).
  final Map<ChatId, List<ChatThread>> _chatThreads;
  final _threadsChanged = StreamController<ChatId>.broadcast();

  /// Each thread's messages, the oldest first, which its pages read: the
  /// message it started from, yours, the turns they started and its
  /// agent's replies.
  final Map<ChatThreadId, List<ThreadItem>> _threadItems;

  /// When Claude starts deleting each chat's history, which its stream
  /// starts with; a chat with none says nothing of it.
  final Map<ChatId, DateTime?> _expiries;

  /// What you're writing in each chat, as the server keeps it (SPEC §6),
  /// which its stream starts with; a chat never written to has none here.
  final Map<ChatId, ChatDraft> _drafts;

  /// Each draft this device wrote, in order: its chat and its text.
  final draftsWritten = <(ChatId, String)>[];

  /// What you're writing in every other box, and your drafts' pictures, as
  /// the server keeps them (S748).
  late final boxDrafts = FakeDrafts(_clock.now);

  /// Takes a message as [take] does, written in [box], which it empties as
  /// the server takes it, once for each [sendId]; with no box, none empties.
  Future<T> _from<T>(
    DraftPlace? box,
    String? sendId,
    Future<T> Function() take,
  ) async {
    final made = await take();
    // An issue's own call empties it ([_takeOnPage]).
    if (box != null && !box.isIssue) boxDrafts.emptied(box, sendId);
    return made;
  }

  @override
  Stream<DraftsTold> watchDrafts() => boxDrafts.watch();

  @override
  Future<ChatDraft> setBoxDraft(
    DraftPlace place,
    BoxDraft draft, {
    DraftTyped? typed,
  }) async {
    // A new chat's box is its chat's once that has started.
    if (_startedFrom[place] case final chat?) {
      return setDraft(
        chat,
        draft.text,
        images: draft.images,
        chips: draft.chips,
        extra: draft.extra,
        typed: typed,
      );
    }
    if (boxDrafts.setsWait.isNotEmpty) {
      final hangs = boxDrafts.setsWait.removeAt(0);
      return connections.apart(
        () => hangs.then((_) => boxDrafts.set(place, draft, typed: typed)),
      );
    }
    return boxDrafts.set(place, draft, typed: typed);
  }

  /// The chat each new chat's box started.
  final _startedFrom = <DraftPlace, ChatId>{};

  @override
  Future<String?> putUpImage(YourImage image) => boxDrafts.putUp(image);

  /// Each goes in what it's of, as to a server that takes them only so.
  @override
  Future<void> putUpImages(List<YourImage> images) async {}

  /// The picture whole, whatever the room: as the server has it, and from
  /// then on at once, as a device keeps what it read.
  @override
  FutureOr<Picture> readPicture(String id, PictureAt at, {PictureRoom? room}) =>
      _onDevice[(id, at)] ?? _readThere(id, at);

  final _onDevice = <(String, PictureAt), Picture>{};

  /// The small pictures the app holds, with a device's room for them unless a
  /// test gives it another.
  @override
  DevicePictures pictures = DevicePictures();

  Future<Picture> _readThere(String id, PictureAt at) async {
    final bytes = await switch (at) {
      InChat(:final chat) => image(chat, id),
      OnPage(:final page) => _pageImage(page, id),
      InNote(:final note) => _noteImage(note, id),
      InBoxes() => boxDrafts.image(id),
      final InGitHubWords words => gitHubPicture(id, words),
    };
    return _onDevice[(id, at)] = (bytes: bytes, whole: imageSizeOf(bytes));
  }

  /// The pictures in words on GitHub as its server reads each there, by their
  /// addresses (A813): what it holds, once it comes, or why it can't. One that isn't
  /// among them is GitHub's no more.
  final gitHubPictures = <String, Future<Uint8List> Function()>{};

  /// Each picture on GitHub that was asked for, by its address, in order.
  final gitHubPicturesAsked = <String>[];

  /// The picture at [address] in [words], as the server reads it from GitHub.
  Future<Uint8List> gitHubPicture(String address, InGitHubWords words) async {
    gitHubPicturesAsked.add(address);
    final reads = gitHubPictures[address];
    if (reads == null) {
      throw const Refused('GitHub no longer has this picture.');
    }
    return reads();
  }

  /// How many items a page holds.
  final int pageSize;

  /// How many items a page of a chat's thread holds ([threadPage]):
  /// [pageSize] unless given.
  final int threadPageSize;

  /// How many pieces a page of a chat's history read by pieces holds
  /// (S598; [history]), as a server since S598 cuts them; null, as a
  /// server before it, for pages of [pageSize] items however they're asked.
  int? historyPieces;

  /// How long each page of a chat's history takes to come, as the server
  /// takes it: none unless set.
  Duration historyTakes = Duration.zero;

  /// How each page of a chat's history was asked for, in order, by chat:
  /// the cursor it ends at, and whether by pieces.
  final historyAsked = <ChatId, List<({String before, bool pieces})>>{};

  /// Why every read of a chat's history fails, in the server's words,
  /// while it's set, as a read it can't make now, which may go once asked
  /// again; none fails unless it is.
  String? historyRefusal;

  /// What the next read of a chat's thread waits for before the server
  /// answers it, by chat, as a read the server takes its time with; none
  /// once taken.
  final threadReadsWait = <ChatId, Future<void>>{};

  /// The cursor each read of a chat's thread was asked for with, in order,
  /// by chat: null for its newest page.
  final pagesAsked = <ChatId, List<String?>>{};

  /// The folders that are there besides the chats', where an agent can start.
  final Set<String> folders;

  /// The roles the server ships with, in its roles/ folder (SPEC §19).
  static const shippedRoles = [
    Role(
      name: Role.coordinator,
      agent: AgentKind.claude,
      model: 'Opus',
      effort: 'max',
    ),
    Role(name: 'implementer', agent: AgentKind.claude),
    Role(name: 'reviewer', agent: AgentKind.codex),
  ];

  /// The roles in the server's roles/ folder now, by name, which [roles]
  /// reads and [launch] starts in: yours.
  List<Role> roleFiles;

  /// Each project's own roles, in its repository (S101), which [roles]
  /// lists for it.
  final Map<ProjectId, List<Role>> projectRoles;

  /// Each role's instructions, by its file's path; none is empty.
  final Map<String, String> _bodies;

  /// Your team templates, and each project's own (S101).
  final List<TeamTemplate> teamFiles;
  final Map<ProjectId, List<TeamTemplate>> projectTeams;

  /// Where Ruddr's folder is, which holds your roles and team templates.
  static const ruddrFolder = '/home/you/.local/share/ruddr';

  /// The roles written, in order, each with the project it was written for.
  final rolesSaved = <(RoleFile, ProjectId?)>[];

  /// What the next roles written, the next team templates written and the
  /// next moves of either wait for before the server answers, one each in
  /// order, as writes the server takes its time with; none once each list
  /// is spent.
  final roleSavesWait = <Future<void>>[];
  final teamSavesWait = <Future<void>>[];
  final movesWait = <Future<void>>[];

  /// What the next listings of team templates and the next readings of a
  /// role's file wait for before the server answers them, each read as it
  /// was when asked, as the server's answers come in whatever order its
  /// reads end.
  final teamListsWait = <Future<void>>[];
  final roleFilesWait = <Future<void>>[];

  /// Waits for the first of [waits], taken out, if it holds any.
  static Future<void> _waitFirst(List<Future<void>> waits) async {
    if (waits.isEmpty) return;
    await waits.removeAt(0);
  }

  /// The team templates written, in order, likewise.
  final teamsSaved = <(TeamTemplate, ProjectId?)>[];

  /// The roles and team templates moved, in order: whose, its name, from
  /// where and to where.
  final moved = <(String kind, String name, TemplatePlace, TemplatePlace)>[];

  /// The teams started, in order: their folder and their template.
  final teamsStarted = <(String, TeamTemplate)>[];

  /// What each team start waits for before the server answers it, when
  /// set, as a server slow to start a team's agents.
  Future<void>? teamStartHeld;

  final Clock _clock;

  /// What was sent, in order, as the app sent it.
  final sent = <(ChatId, String)>[];

  /// The messages refused as they start with a command their agent's
  /// terminal keeps, each by its chat, in order: ones a box let go.
  final keptRefused = <(ChatId, String)>[];

  /// What the server lacks, being older than the app (A642), each by its
  /// endpoint and its method, as `issues.watchOpen`: asked for one, it says so. A
  /// watch opens again once the server is heard after a drop
  /// ([Reach.heardAgain]), with what it lacks then.
  final lacks = <String>{};

  Stream<T> _orLacks<T>(String call, Stream<T> events) => lacks.contains(call)
      ? reconnecting(
          () => lacks.contains(call) ? Stream.error(ServerLacks(call)) : events,
          reach: reach,
        )
      : events;

  /// The ids of the sends the server typed (S301), which it types once.
  final _sentIds = <String>{};

  /// What became of each send by its id, as the server keeps it (S307):
  /// typed as the item it became, saved, or refused; one it holds none of
  /// it never got. A test sets one as a server would come to know it.
  final fates = <String, SendFate>{};

  /// The sends whose fate was asked, by their ids, in order.
  final fatesAsked = <String>[];

  @override
  Future<SendFate> sendFate(ChatId chat, String sendId) async {
    fatesAsked.add(sendId);
    return fates[sendId] ?? const SendUnknown();
  }

  /// The chips each of your words carried, in order, each with where it
  /// went: a chat, a launch's new chat or a thread start's chat by its
  /// [ChatId], a thread by its [ChatThreadId], a page by its [PageId], a
  /// decision by its [DecisionId], and a block of a chat's state by its
  /// chat and its id (S230; S757).
  final chipsSent = <(Object?, List<MessageChip>)>[];

  /// The words each loop's Stop sent, by the chat it went to, in order
  /// (S531; [Backend.send]'s stopsLoop).
  final loopStops = <(ChatId, String)>[];

  /// What a box in each chat lists for its agent ([watchShortcuts]), as the
  /// server tells it: set, each watch is told.
  Map<ChatId, ChatShortcuts> get shortcuts => _shortcuts;
  set shortcuts(Map<ChatId, ChatShortcuts> shortcuts) {
    _shortcuts = shortcuts;
    _shortcutsChanged.add(null);
  }

  var _shortcuts = <ChatId, ChatShortcuts>{};
  final _shortcutsChanged = StreamController<void>.broadcast(sync: true);

  /// What a new chat's box lists for each kind of agent
  /// ([watchShortcutsFor]), in any folder, set as [shortcuts] is.
  Map<AgentKind, ChatShortcuts> get shortcutsFor => _shortcutsFor;
  set shortcutsFor(Map<AgentKind, ChatShortcuts> shortcuts) {
    _shortcutsFor = shortcuts;
    _shortcutsChanged.add(null);
  }

  var _shortcutsFor = <AgentKind, ChatShortcuts>{};

  /// Each new chat's lists watched, in order: its agent, its folder, its
  /// role and its project.
  final shortcutsForWatched = <(AgentKind, String, String?, ProjectId?)>[];

  /// What each folder on this machine holds, each entry with its whole
  /// path, by the folder's path as `#` writes it, `~/Codes/` or `/etc/`
  /// ([machineFolder]).
  final machineFolders = <String, List<FilesEntry>>{};

  /// [text] in the form chat [chat]'s agent gets it, each of [chips] in
  /// its own form, as the server writes it (S230).
  String _inAgentsForm(ChatId chat, String text, List<MessageChip> chips) {
    if (chips.isEmpty) return text;
    final kind = _chats.where((each) => each.id == chat).firstOrNull?.kind;
    return kind == null ? text : writtenFor(text, chips, described.of(kind));
  }

  /// The images sends and launches carried, in order, each by its chat.
  final sentImages = <(ChatId, YourImage)>[];

  /// The images of messages of yours the server keeps, by their chat and
  /// id, which [image] reads: those set, and each one a send or a launch
  /// carried, kept as the server keeps it.
  final Map<(ChatId, String), Uint8List> _images;

  /// The chats whose agents' stop key was pressed, in order.
  final interrupted = <ChatId>[];

  /// The chats whose queues were pulled back, in order, as [pullQueue] and
  /// [pullQueueOf] were asked.
  final pulledFrom = <ChatId>[];

  /// What each next pull of a queue waits for before it answers, in order,
  /// its queue already emptied, as from a slow server.
  final pullsWait = <Future<void>>[];

  /// What started, in order: its kind, folder, task, seed and role.
  final launched = <(AgentKind, String, String, String, String?)>[];

  /// What each start, in [launched]'s order, was asked to run on: the model
  /// and the effort you picked, each null where you picked none.
  final launchedOn = <(String?, String?)>[];

  /// The Allow?s answered, in order: their ids, and whether you allowed.
  final answered = <(String, bool)>[];

  /// What each chat's agent's screen shows, as text: what its terminal
  /// paints first as a view watches it ([terminal]), each line from the
  /// start of the next.
  final screens = <ChatId, String>{};

  /// Each chat's terminal's size, in cells, where a test holds it at one,
  /// as hc keeps a size: [terminal] tells it first. With none, the
  /// terminal takes the narrowest open view's size, as the server sizes it
  /// (S228).
  final terminalSizes = <ChatId, (int, int)>{};

  /// Each size a view of each chat's terminal told, in order (S228).
  final terminalViewSizes = <ChatId, List<(int, int)>>{};

  /// What views typed into each chat's terminal, as bytes, in order
  /// (terminal.md, *Your keys reach the program as bytes*).
  final terminalTyped = <ChatId, List<int>>{};

  /// What views typed into [chat]'s terminal, as text.
  String typedIn(ChatId chat) =>
      utf8.decode(terminalTyped[chat] ?? const [], allowMalformed: true);

  /// The columns below which a terminal is narrower than its screen's
  /// readers need, as the server tells it (S228; terminal.md, *Its size*).
  static const readersColumns = 100;

  /// How many times a chat's terminal was watched, each view's attach and
  /// each attach again counted.
  var terminalWatches = 0;

  /// How many watches of each chat's terminal are open now.
  final watchingTerminal = <ChatId, int>{};

  /// How many bytes of each chat's terminal's output its watchers said
  /// they drew, as the latest of them told it.
  final terminalDrawn = <ChatId, int>{};

  /// What fails each watch of a terminal as it opens, as the server
  /// refuses a chat with no live agent; none while null.
  Object? terminalRefusal;

  /// The agents' terminals' maps, by chat, for [_watchTerminal].
  late final _agentTerminals = _TerminalMaps<ChatId>(
    screens: screens,
    sizes: terminalSizes,
    viewSizes: terminalViewSizes,
    typed: terminalTyped,
    watching: watchingTerminal,
    drawn: terminalDrawn,
  );

  /// What each terminal of yours' screen shows, by its address, as
  /// [screens] holds an agent's: what a view watching it is painted first
  /// ([chatTerminal]).
  final yourScreens = <String, String>{};

  /// What views typed into each terminal of yours, by its address, as
  /// bytes, in order.
  final yourTyped = <String, List<int>>{};

  /// What views typed into the terminal of yours at [address], as text.
  String typedInYours(String address) =>
      utf8.decode(yourTyped[address] ?? const [], allowMalformed: true);

  /// How many views of each terminal of yours are open now, by its address.
  final watchingYours = <String, int>{};

  /// The terminals of yours' maps, by address, for [_watchTerminal].
  late final _yourTerminals = _TerminalMaps<String>(
    screens: yourScreens,
    sizes: {},
    viewSizes: {},
    typed: yourTyped,
    watching: watchingYours,
    drawn: {},
  );

  /// Numbers the items this backend makes up.
  var _made = 0;

  @override
  Stream<List<Chat>> watchChats() {
    _followAnswered();
    return Stream.multi((listener) {
      if (!holdsChats) listener.add(_chats);
      final changes = _changes.stream.listen(listener.add);
      listener.onCancel = changes.cancel;
    });
  }

  /// Whether the watches of the chats wait for them, as on a server that
  /// hasn't answered yet, until [listChats]; none waits unless set.
  var holdsChats = false;

  /// Lists the chats to every watch of them, as the server does once it
  /// answers.
  void listChats() {
    holdsChats = false;
    _tellRows();
  }

  /// Each chat's threads where its agent answered words of yours and you
  /// haven't read its answer (S356), as its row and its model last told
  /// them; none for a chat with none.
  final _answeredTold = <ChatId, List<AnsweredThread>>{};

  /// Each chat whose threads where its agent answered you moved, as they
  /// move, for the models' streams.
  final _answeredChanged = StreamController<ChatId>.broadcast();

  /// Whether the rows follow where each chat's agent answered you.
  var _answeredFollowed = false;

  /// Each chat's goal and its loop, as its agent stands with them (S531):
  /// none for a chat with neither.
  final _goals = <ChatId, ({ChatGoal? goal, ChatLoop? loop})>{};

  /// Each chat whose goal or loop changed, as it changes, for the models'
  /// streams.
  final _goalChanged = StreamController<ChatId>.broadcast();

  /// [chat]'s goal and its loop as they stand now, as its agent writes
  /// them (S531): each null for none. Each models' stream tells it.
  void setGoal(ChatId chat, {ChatGoal? goal, ChatLoop? loop}) {
    if (goal == null && loop == null) {
      _goals.remove(chat);
    } else {
      _goals[chat] = (goal: goal, loop: loop);
    }
    _goalChanged.add(chat);
  }

  /// Has the rows name where each chat's agent answered you, as the
  /// server's do once its decisions are read (S356), and tell it again as
  /// the pages' rows and threads move, and the decisions' (S356's
  /// `_Answers.moved`).
  void _followAnswered() {
    if (_answeredFollowed) return;
    _answeredFollowed = true;
    _decisionChanges.stream.listen((_) => _answeredMoved());
    _viewChanges.stream.listen((_) => _answeredMoved());
    _pageChanges.stream.listen((_) => _answeredMoved());
    _pageViewChanges.stream.listen((_) => _answeredMoved());
    _answeredMoved();
  }

  /// Works out each chat's threads where its agent answered you again, and
  /// tells the rows and the models of each chat whose moved.
  void _answeredMoved() {
    final (rows, moved) = _answeredOn(_chats);
    if (moved.isEmpty) return;
    _chats = rows;
    _tellRows();
    for (final chat in moved) {
      _answeredChanged.add(chat);
    }
  }

  /// [chats] each with its threads where its agent answered you as they
  /// stand now, kept as told, and the chats whose moved since last told.
  (List<Chat>, List<ChatId>) _answeredOn(List<Chat> chats) {
    final moved = <ChatId>[];
    final rows = [
      for (final chat in chats)
        switch (answeredIn(chat.id)) {
          final now when listEquals(now, chat.answeredThreads) => chat,
          final now => chat.copyWith(answeredThreads: now),
        },
    ];
    for (final row in rows) {
      final told = _answeredTold[row.id] ?? const <AnsweredThread>[];
      if (listEquals(row.answeredThreads, told)) continue;
      moved.add(row.id);
      if (row.answeredThreads.isEmpty) {
        _answeredTold.remove(row.id);
      } else {
        _answeredTold[row.id] = row.answeredThreads;
      }
    }
    return (List.unmodifiable(rows), moved);
  }

  /// The threads where chat [chat]'s agent answered words of yours, and
  /// you haven't read its answer, the newest answer first, as the server
  /// works them out (S356): each note's on a page or a review the chat
  /// holds, undropped, with a reply you haven't read, whose agent's latest
  /// words there came after a note or a write of yours; and each decision
  /// of its agent's with a reply you haven't seen, by your note or answer
  /// before it.
  List<AnsweredThread> answeredIn(ChatId chat) {
    final threads = <AnsweredThread>[
      for (final page in [..._pages, ..._issuePages.values])
        if (page.chat == chat && !page.dropped)
          for (final note in _pageViews[page.id]?.notes ?? const <PageNote>[])
            if (note.unread)
              if (note.thread.where((entry) => entry.agentSaid).lastOrNull
                  case final last?)
                if (note.thread.any(
                  (entry) =>
                      entry.yours &&
                      entryNumberOf(entry.id) < entryNumberOf(last.id),
                ))
                  AnsweredThread(
                    kind: page.review ? AnsweredKind.review : AnsweredKind.page,
                    title: page.review
                        ? reviewLinesOf(note.path) != null
                              ? note.path
                              : page.topic
                        : page.title ?? page.topic,
                    at: last.at,
                    note: note.id,
                    page: page.id,
                  ),
      for (final decision in _decisions)
        if (decision.chat == chat && decision.replyUnseen)
          if (_views[decision.id]?.thread case final thread?)
            if (thread.lastIndexWhere(
                  (entry) => entry.kind == DecisionEntryKind.reply,
                )
                case final at when at >= 0)
              AnsweredThread(
                kind: AnsweredKind.decision,
                title: '${decision.topic}/${decision.code}',
                at: thread[at].at,
                note:
                    thread
                        .take(at)
                        .lastWhere(
                          (entry) =>
                              entry.kind == DecisionEntryKind.note ||
                              entry.kind == DecisionEntryKind.answer,
                          orElse: () => thread[at],
                        )
                        .id ??
                    '',
                decision: decision.id,
              ),
    ];
    // The newest first; of two at once, a page's before a decision's.
    threads.sort((a, b) {
      final at = b.at.compareTo(a.at);
      if (at != 0) return at;
      return (a.page == null ? 1 : 0) - (b.page == null ? 1 : 0);
    });
    return List.unmodifiable(threads);
  }

  /// The chats as the server lists them now.
  List<Chat> get chats => _chats;

  /// Replaces the chats, as the server reports a change. Each Allow? that
  /// leaves its chat gets its line, as the server keeps it ([endApproval]),
  /// unless it has one: Allowed or Denied as [answer] took it, else No
  /// answer. Each stop the rows date ([Chat.stoppedAt]) that's over gets its
  /// line too (S747), but one over within 2 s.
  set chats(List<Chat> chats) {
    // A row told with an id past the last one given counts as given.
    _lastChat = chats.fold(
      _lastChat,
      (last, chat) => math.max(last, chat.id.value),
    );
    _endGone(chats);
    if (!_answeredFollowed) {
      _chats = _withThreads(chats, _chatThreads, _routines);
      _tellRows();
      return;
    }
    // Each row names where its agent answered you, as it stands (S356).
    final (rows, moved) = _answeredOn(
      _withThreads(chats, _chatThreads, _routines),
    );
    _chats = rows;
    _tellRows();
    for (final chat in moved) {
      _answeredChanged.add(chat);
    }
  }

  /// Tells the rows as they stand, whom Pause all holds and would take first,
  /// as the server does.
  void _tellRows() {
    _tellPauseAll();
    _changes.add(_chats);
  }

  /// Forwards [chat]'s Allow? [item] to you with [note], or its stop when
  /// [item] is `stop`, as the member's coordinator does with `ruddr agent
  /// forward`, or the server with its reason while the coordinator isn't
  /// running (S55): the chats list it so, and it reaches Needs you.
  void forward(ChatId chat, String item, String note) {
    chats = [
      for (final each in _chats)
        if (each.id != chat)
          each
        else if (item == 'stop')
          each.copyWith(stopForward: note)
        else
          each.copyWith(
            approvals: [
              for (final approval in each.approvals)
                approval.id == item ? approval.forwarded(note) : approval,
            ],
          ),
    ];
  }

  /// Replaces the chats, as the server lists them all again once it is
  /// reached again after a dropped connection; each Allow? that left its
  /// chat meanwhile gets its line, as [chats] gives it one.
  void relist(List<Chat> chats) {
    _endGone(chats);
    _chats = _withThreads(chats, _chatThreads, _routines);
    _tellPauseAll();
    _changes.add(ChatListing(_chats, resync: true));
  }

  /// The answers [answer] took, by the Allow?'s id, which its line says once
  /// it goes.
  final _answers = <String, ApprovalEnd>{};

  /// The Allow?s whose lines were written, by their chat and id.
  final _lined = <(ChatId, String)>{};

  /// Ends each Allow? of the chats now that [chats] no longer lists, and each
  /// of their agents' stops it dates that [chats] tells over.
  void _endGone(List<Chat> chats) {
    final standing = {
      for (final chat in chats)
        if (chat.stopNeedsYou) (chat.id, chat.stoppedAt),
    };
    for (final chat in _chats) {
      if (chat case Chat(stopNeedsYou: true, :final stoppedAt?)
          when !standing.contains((chat.id, stoppedAt)) &&
              _clock.now().difference(stoppedAt) >=
                  const Duration(seconds: 2)) {
        _endStop(chat, stoppedAt);
      }
    }
    final listed = {
      for (final chat in chats)
        for (final approval in chat.approvals) (chat.id, approval.id),
    };
    for (final chat in _chats) {
      for (final approval in chat.approvals) {
        if (listed.contains((chat.id, approval.id))) continue;
        endApproval(
          chat.id,
          approval,
          end: _answers.remove(approval.id) ?? ApprovalEnd.noAnswer,
        );
      }
    }
  }

  /// Writes the line of [chat]'s Allow? [approval], which went with [end], as
  /// the server keeps it (S31): at its card's time, where the pages put it,
  /// and to whoever watches the chat's thread, as the stream brings it. Its
  /// chat's row lets it go apart, as [chats] tells. An Allow? gets one line.
  void endApproval(ChatId chat, Approval approval, {required ApprovalEnd end}) {
    if (!_lined.add((chat, approval.id))) return;
    final line = ApprovalLine(
      id: 'approval:${approval.id}',
      at: approval.requestedAt,
      approval: Approval(
        id: approval.id,
        summary: approval.summary,
        requestedAt: approval.requestedAt,
        kind: approval.kind,
        tool: approval.tool,
      ),
      end: end,
    );
    _writeByTime(chat, line);
  }

  /// Writes the line of the stop [chat]'s agent stood in from [stoppedAt],
  /// now over, as the server keeps it (S747): under its card's id, where it
  /// began. A stop gets one line: a clean end has its own already
  /// ([endCleanly]).
  void _endStop(Chat chat, DateTime stoppedAt) {
    final id = Stopped.idOf(stoppedAt);
    if (_threads[chat.id]?.any((item) => item.id == id) ?? false) return;
    _writeByTime(
      chat.id,
      Stopped(
        id: id,
        at: stoppedAt,
        kept: true,
        went: true,
        agent: chat.kind,
        stop: chat.stop ?? AgentStop.error,
        interruption: chat.interruption,
        startLimit: chat.startLimit,
      ),
    );
  }

  /// [chat]'s agent, as its row says it stopped, ended cleanly: its line
  /// comes at once, then its row, as the server tells them (S747).
  void endCleanly(Chat chat) {
    _endStop(chat, chat.stoppedAt!);
    chats = [for (final each in _chats) each.id == chat.id ? chat : each];
  }

  /// Writes [line], one of the server's records, to [chat]'s thread where its
  /// time puts it, and to whoever watches it.
  void _writeByTime(ChatId chat, ThreadItem line) {
    final thread = _threads.putIfAbsent(chat, () => []);
    thread.insert(placeOf(thread, line), line);
    _writes.add((chat, ThreadChange(items: [line])));
  }

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    (pagesAsked[chat] ??= []).add(before);
    if (threadReadsWait.remove(chat) case final wait?) await wait;
    // Queued messages are live only, never on a page, and so are the lines
    // only the live tail brings (SPEC §12.3).
    final items = [
      for (final item in _threads[chat] ?? const <ThreadItem>[])
        if ((item is! YourMessage || !item.queued) &&
            (item is! Notice || !item.live))
          item,
    ];
    final end = before == null ? items.length : int.parse(before);
    final start = math.max(0, end - pageSize);
    return ThreadPage(
      items: List.unmodifiable(items.sublist(start, end)),
      before: start == 0 ? null : '$start',
    );
  }

  /// The page of [chat]'s history by pieces that ends at [before] (S598),
  /// [count] pieces ([piecesBefore]), read as [page] is.
  Future<ThreadPage> _piecesBefore(
    ChatId chat,
    String before,
    int count,
  ) async {
    (pagesAsked[chat] ??= []).add(before);
    if (threadReadsWait.remove(chat) case final wait?) await wait;
    return piecesBefore(chat, int.parse(before), count);
  }

  /// The page of [chat]'s history by pieces that ends at item [end], as a
  /// server since S598 cuts it: the [count] pieces its thread draws above
  /// there ([entriesOf]), ending at a piece's top; a message, card or line
  /// whole, and a run of more than four lines as its last four with a rest
  /// before them, which stands for the lines above those and reads back
  /// to them from where the fourth-last is ([RunRest.wholeAt]). Its turns
  /// stand as in a turn of yours as it begins, ended after the agent's
  /// words.
  ThreadPage piecesBefore(ChatId chat, int end, int count) {
    final items = _paged(chat);
    final at = {for (final (index, item) in items.indexed) item.id: index};
    final entries = entriesOf(items, fromStart: true);
    // Where each piece starts, the first at the chat's start.
    final starts = [
      for (final (index, entry) in entries.indexed)
        index == 0 ? 0 : at[entry.items.first.id]!,
    ];
    final last = starts.lastIndexWhere((start) => start < end);
    if (last < 0) return const ThreadPage(items: []);
    final first = math.max(0, last - count + 1);
    final page = <ThreadItem>[];
    for (var piece = first; piece <= last; piece++) {
      final to = piece == last ? end : starts[piece + 1];
      final lines = switch (entries[piece]) {
        Run(:final lines) => [
          for (final line in lines)
            if (at[line.id]! < to) line,
        ],
        _ => const <ThreadItem>[],
      };
      if (lines.length <= 4) {
        page.addAll(items.sublist(starts[piece], to));
        continue;
      }
      final shown = at[lines[lines.length - 4].id]!;
      final rest = lines.first;
      page
        ..addAll([
          for (final item in items.sublist(starts[piece], at[rest.id]!))
            if (item is! Thinking) item,
        ])
        ..add(
          RunRest(
            id: 'rest:${rest.id}',
            at: rest.at,
            count: lines.length - 4,
            firstId: rest.id,
            runId: rest.runId,
            runAt: rest.runAt,
            wholeAt: '$shown',
          ),
        )
        ..addAll(items.sublist(shown, to));
    }
    final start = starts[first];
    return ThreadPage(
      items: List.unmodifiable(page),
      before: start == 0 ? null : '$start',
      lead: start == 0
          ? null
          : PageLead(yours: true, turnEnded: items[start - 1] is AgentMessage),
    );
  }

  /// How many times the chats' models were watched.
  var modelWatches = 0;

  /// The pages of each chat's history read, by the cursor each ends at, in
  /// order.
  final historyRead = <ChatId, List<String>>{};

  /// Each chat whose model was read whole, in order ([model]).
  final modelsRead = <ChatId>[];

  /// Reads of a chat's model that wait for their future before they
  /// answer, by the chat: each is taken by the next read.
  final modelReadsWait = <ChatId, Future<void>>{};

  /// Each item read whole, by its chat and where it is, in order.
  final itemsRead = <(ChatId, String)>[];

  /// Each state block read whole, by its chat, in order.
  final blocksRead = <(ChatId, String)>[];

  /// The chats in the list, as the models' stream lists them: none
  /// archived, in the list's order.
  List<ChatId> get _listed => [
    for (final chat in _chats)
      if (!chat.archived) chat.id,
    // A chat this backend knows by its thread alone is listed too.
    for (final chat in _threads.keys)
      if (!_chats.any((each) => each.id == chat)) chat,
  ];

  /// The items a page of [chat]'s thread can hold: no message queued and no
  /// line only the live tail brings (SPEC §12.3).
  List<ThreadItem> _paged(ChatId chat) => [
    for (final item in _threads[chat] ?? const <ThreadItem>[])
      if ((item is! YourMessage || !item.queued) &&
          (item is! Notice || !item.live))
        item,
  ];

  /// All [chat]'s thread holds as the server has it now, the oldest first,
  /// your queued messages among them.
  List<ThreadItem> itemsOf(ChatId chat) =>
      List.unmodifiable(_threads[chat] ?? const <ThreadItem>[]);

  /// [chat]'s turn as the server keeps it (S151, S154): its newest page,
  /// back to where its turn began, as the server reads back until a
  /// page's lead is told, then the messages queued now.
  ThreadPage turnOf(ChatId chat) {
    final items = _paged(chat);
    var start = math.max(0, items.length - pageSize);
    while (start > 0 && items[start] is! YourMessage) {
      start--;
    }
    return ThreadPage(
      items: List.unmodifiable([
        ...items.skip(start),
        for (final item in _threads[chat] ?? const <ThreadItem>[])
          if (item case YourMessage(queued: true)) item,
      ]),
      before: start == 0 ? null : '$start',
      lead: start == 0 ? null : const PageLead(yours: true, turnEnded: true),
    );
  }

  /// The decisions [items] hold, by a card or a line, and those asked on
  /// [pages] that their pages count ([FakeCards.counts]; S1007), or that the
  /// stream they're for told already, [held], as they stand: each with its
  /// view, or with one made of its row where none is set.
  Map<DecisionId, ChatDecision> _decisionsIn(
    List<ThreadItem> items,
    Map<PageId, ChatPageState> pages, {
    Iterable<DecisionId> held = const [],
  }) {
    final ids = <DecisionId>{
      for (final item in items)
        if (item
            case DecisionCard(:final decision) || DecisionLine(:final decision))
          decision,
    };
    final asked = {for (final page in pages.values) ...page.questions};
    return {
      for (final id in {...ids, ...asked})
        if (_decisions.where((each) => each.id == id).firstOrNull
            case final decision?
            when ids.contains(id) ||
                held.contains(id) ||
                FakeCards.counts(decision, _views[id]?.thread ?? const []))
          id: ChatDecision(
            decision,
            _views[id] ??
                DecisionView(version: decision.latestVersion, blocks: const []),
          ),
    };
  }

  /// The pages [items] hold, by a card or a line, then, for chat [of]'s
  /// model, every other page that chat holds that its agent hasn't dropped,
  /// in the order they were opened (S166), as they stand.
  Map<PageId, ChatPageState> _pagesIn(List<ThreadItem> items, {ChatId? of}) {
    final ids = <PageId>{
      for (final item in items)
        if (item case PageCard(:final page) || PageLine(:final page)) page,
      if (of != null)
        for (final page in _pages)
          if (page.chat == of && !page.dropped) page.id,
    };
    return {
      for (final id in ids)
        if (_pages.where((each) => each.id == id).firstOrNull case final page?)
          id: _pageStateOf(page),
    };
  }

  /// [page] as a chat's model holds it: its view, every decision asked on
  /// it, open or not, as the server's holds them, and a review's head.
  ChatPageState _pageStateOf(AgentPage page) => ChatPageState(
    page,
    view: _pageViews[page.id],
    questions: [
      for (final decision in _decisions)
        if (decision.onPage &&
            decision.project == page.project &&
            decision.topic == page.topic)
          decision.id,
    ],
    review:
        _reviewCards[page.id] ??
        switch (_reviews[page.id]) {
          final review? when page.review => ChatReview.of(review),
          _ => null,
        },
  );

  /// What the history above each chat's turn that fills the devices' view
  /// holds, as the server keeps it (A170): its model's turn holds it above
  /// the turn, but a team member's, which leaves it for its thread to read
  /// as it opens ([fill]). None for a chat not here.
  final fills = <ChatId, ThreadPage>{};

  /// Each chat whose fill was read, in order ([fill]).
  final fillsRead = <ChatId>[];

  /// The key each read of a fill asked for, in order ([fill]).
  final fillKeysAsked = <String>[];

  /// Each member's fill key as the server issues it now, where a test
  /// moves it (A170): else the boundary of its turn, its `before`.
  final fillKeys = <ChatId, String>{};

  /// The views each opening of the models told, in order (A170).
  final viewsTold = <LargestChatView?>[];

  /// Whether [chat] is a team member's, whose fill its model leaves out.
  bool _member(ChatId chat) =>
      _chats.any((each) => each.id == chat && each.coordinator != null);

  /// [chat]'s turn as its model holds it (A170): its fill above its turn,
  /// but a member's.
  ThreadPage _modelTurnOf(ChatId chat) {
    final turn = turnOf(chat);
    final fill = fills[chat];
    if (fill == null || fill.items.isEmpty || _member(chat)) return turn;
    return ThreadPage(
      items: List.unmodifiable([...fill.items, ...turn.items]),
      before: fill.before,
      answers: {...fill.answers, ...turn.answers},
      lead: fill.lead,
    );
  }

  /// The key of the fill [chat]'s model leaves out (A170): a member's with
  /// one, as [fillKeys] holds it, else its turn's boundary; null for none.
  String? fillKeyOf(ChatId chat) {
    if (!_member(chat) || (fills[chat]?.items.isEmpty ?? true)) return null;
    return fillKeys[chat] ?? 'fill above ${turnOf(chat).before}';
  }

  /// [chat]'s model as the server keeps it now.
  ChatModel modelOf(ChatId chat) {
    final turn = _modelTurnOf(chat);
    final pages = _pagesIn(turn.items, of: chat);
    return ChatModel(
      chat: chat,
      turn: turn,
      fillKey: fillKeyOf(chat),
      decisions: _decisionsIn(turn.items, pages),
      pages: pages,
      draft: _drafts[chat],
      map: chatMaps[chat],
      state: _states[chat],
      threads: threadsOf(chat),
      live: _queuedInThreads(chat),
      answered: answeredIn(chat),
      expiry: _expiries.containsKey(chat)
          ? HistoryExpiry(_expiries[chat])
          : null,
      goal: _goals[chat]?.goal,
      loop: _goals[chat]?.loop,
    );
  }

  /// What you queued in each of [chat]'s threads and its agent hasn't taken, as
  /// the server's turn holds it.
  Map<ChatThreadId, List<ThreadItem>> _queuedInThreads(ChatId chat) => {
    for (final thread in _chatThreads[chat] ?? const <ChatThread>[])
      if ([
            for (final item in _threadItems[thread.id] ?? const <ThreadItem>[])
              if (isQueued(item)) item,
          ]
          case final queued when queued.isNotEmpty)
        thread.id: queued,
  };

  /// The parts of each chat's model that come after it on the models'
  /// streams (S511; [ChatModel.follows]), held back from it, as the
  /// server sends a model as soon as its turn's items are read: told
  /// empty, and named in its `follows`, until [partsCome] tells them.
  final modelFollows = <ChatId, Set<ModelPart>>{};

  /// [model] as the models' streams tell it: with the parts of it that
  /// follow ([modelFollows]) empty, and named.
  ChatModel _toldOf(ChatModel model) {
    final follows = modelFollows[model.chat] ?? const <ModelPart>{};
    if (follows.isEmpty) return model;
    final records = follows.contains(ModelPart.records);
    return ChatModel(
      chat: model.chat,
      turn: model.turn,
      decisions: records ? const {} : model.decisions,
      pages: records ? const {} : model.pages,
      draft: model.draft,
      map: follows.contains(ModelPart.map) ? const ChatMap() : model.map,
      state: follows.contains(ModelPart.state)
          ? const StateView()
          : model.state,
      threads: follows.contains(ModelPart.threads) ? const [] : model.threads,
      live: model.live,
      answered: model.answered,
      expiry: follows.contains(ModelPart.historyExpiry) ? null : model.expiry,
      fillKey: model.fillKey,
      caughtUp: model.caughtUp,
      goal: model.goal,
      loop: model.loop,
      follows: Set.unmodifiable(follows),
    );
  }

  /// [change] with each block of a chat's state as the server tells it to
  /// the chat's model (S154): its newest line alone, but a release's lines,
  /// with no thread. [stateBlock] alone reads a block whole, so a question
  /// or its answer comes as the block told again, its words as they were
  /// (A502).
  static ChatModelChange _statesHeld(ChatModelChange change) =>
      switch (change) {
        ChatModelWhole(:final model, :final asHeld) => ChatModelWhole(
          model.copyWith(state: _heldOrNone(model.state)),
          asHeld: asHeld,
        ),
        ChatStateChanged(:final chat, :final state) => ChatStateChanged(
          chat,
          _stateHeld(state),
        ),
        _ => change,
      };

  static StateView? _heldOrNone(StateView? state) =>
      state == null ? null : _stateHeld(state);

  static StateView _stateHeld(StateView state) => state.copyWith(
    blocks: [
      for (final block in state.blocks)
        _heldBlocks[block] ??= _blockHeld(block),
    ],
  );

  /// Each block told, as a model holds it: the same one told again while
  /// nothing of the block changed, as the server tells no other then.
  static final _heldBlocks = Expando<StateBlock>();

  static StateBlock _blockHeld(StateBlock block) {
    final released =
        block.kind == StateKind.fact &&
        (block.title?.startsWith('Released') ?? false);
    return StateBlock(
      id: block.id,
      title: block.title,
      members: block.members,
      lines: released ? block.lines : [?block.latest],
      changedAt: block.changedAt,
      droppedAt: block.droppedAt,
      kind: block.kind,
      upNext: block.upNext,
      waits: block.waits,
      version: block.version,
      news: block.news,
    );
  }

  /// [model] as a stream that names cards tells it (S527; [FakeCards]):
  /// each of its decisions and pages as its card reads it.
  ChatModel _carded(ChatModel model) => model.copyWith(
    decisions: _cardsOf(model.decisions),
    pages: _pageCardsOf(model.pages),
  );

  /// [decisions] as their cards read them ([FakeCards.decision]).
  static Map<DecisionId, ChatDecision> _cardsOf(
    Map<DecisionId, ChatDecision> decisions,
  ) => {
    for (final MapEntry(:key, :value) in decisions.entries)
      key: FakeCards.decision(value),
  };

  /// [pages] as their cards read them ([FakeCards.page]).
  static Map<PageId, ChatPageState> _pageCardsOf(
    Map<PageId, ChatPageState> pages,
  ) => {
    for (final MapEntry(:key, :value) in pages.entries)
      key: FakeCards.page(value),
  };

  /// Each models' stream open now, told that [parts] of a chat's model
  /// came, with what still follows.
  final _partsComing =
      <
        void Function(ChatId chat, Set<ModelPart> parts, Set<ModelPart> follows)
      >{};

  /// [parts] of [chat]'s model, held back ([modelFollows]), are read: each
  /// comes on every models' stream as its own change, its records each
  /// decision and page its turn holds, then what still follows, as the
  /// server tells them (S511).
  void partsCome(ChatId chat, Set<ModelPart> parts) {
    final follows = {...?modelFollows[chat]}..removeAll(parts);
    if (follows.isEmpty) {
      modelFollows.remove(chat);
    } else {
      modelFollows[chat] = follows;
    }
    for (final come in [..._partsComing]) {
      come(chat, parts, follows);
    }
  }

  /// Whether each page of a chat's history read ([history]), and a
  /// member's fill ([fill]), comes with its records after it (S511): told
  /// empty, and named in its `follows`, until [historyRecordsCome] or
  /// [fillRecordsCome] tells them. One of a chat no models' stream tells,
  /// as an archived one, comes with them whole either way.
  bool historyRecordsFollow = false;

  /// Whether each models' stream open now tells a chat's changes.
  final _tellsOf = <bool Function(ChatId chat)>{};

  /// Whether the records of [chat]'s history come after it, on the models'
  /// streams that tell it.
  bool _recordsFollow(ChatId chat) =>
      historyRecordsFollow && _tellsOf.any((tells) => tells(chat));

  /// The items of each page of history read whose records follow, by its
  /// chat and the `before` it was read at, or `fill:` and its fill's key.
  final _historyHeldBack = <(ChatId, String), List<ThreadItem>>{};

  /// The records of the page of [chat]'s history read at [before] are
  /// read: each decision and page its items hold comes on every models'
  /// stream, then that the page's records are all in, by its `before`, as
  /// the server tells them (S511). One whose page hasn't been read tells
  /// that alone, as a page whose answer is still on its way.
  void historyRecordsCome(ChatId chat, String before) {
    _recordsOfHeldBack(chat, before);
    tellModels(ChatFollows(chat, const {}, before: before));
  }

  /// The records of [chat]'s fill read for [key] are read, as
  /// [historyRecordsCome] tells a page of history's, ended by its key.
  void fillRecordsCome(ChatId chat, String key) {
    _recordsOfHeldBack(chat, 'fill:$key');
    tellModels(ChatFollows(chat, const {}, fillKey: key));
  }

  /// Tells each decision and page the page of [chat]'s history held back
  /// at [at] holds on every models' stream.
  void _recordsOfHeldBack(ChatId chat, String at) {
    final items = _historyHeldBack.remove((chat, at)) ?? const [];
    final pages = _pagesIn(items);
    for (final decision in _decisionsIn(items, pages).values) {
      tellModels(ChatDecisionChanged(chat, FakeCards.decision(decision)));
    }
    for (final page in pages.values) {
      tellModels(ChatPageChanged(chat, FakeCards.page(page)));
    }
  }

  /// The models' streams open now, each told [drop] to start again.
  final _modelStreams = <void Function()>{};

  /// The chats whose models each listing holds back, as the server holds
  /// back a chat's model after a restart until its tail follows its
  /// transcript, telling the others' meanwhile (S301; startup.md): each
  /// comes, and is followed, once [tailFollows] says so.
  final modelsHeldBack = <ChatId>{};

  /// Each models' stream open now, told that a chat's tail follows.
  final _tailsFollowing = <void Function(ChatId chat)>{};

  /// [chat]'s tail follows its transcript now: its model, held back from
  /// the listings ([modelsHeldBack]), comes on every models' stream that
  /// lists it, after what they told so far.
  void tailFollows(ChatId chat) {
    if (!modelsHeldBack.remove(chat)) return;
    for (final follows in [..._tailsFollowing]) {
      follows(chat);
    }
  }

  /// What the test tells every models' stream ([tellModels]).
  final _toldModels = StreamController<ChatModelChange>.broadcast(sync: true);

  /// Tells [change] on every stream of the chats' models, after what they
  /// told so far, in the order the test tells them: as the server tells a
  /// listing's models and what changed in each between them (S154).
  void tellModels(ChatModelChange change) => _toldModels.add(change);

  /// Drops every stream of the chats' models, which opens again at once
  /// with the list and every model whole, as after a lost connection, but
  /// the chats that stand as the window holds them (A460; [forgetMarks]).
  Future<void> dropModels() async {
    for (final drop in [..._modelStreams]) {
      drop();
    }
  }

  /// What each mark the models' streams gave says the window holds of its
  /// chat (A460): its model as it was told, for the next opening to compare,
  /// as the server compares its digest of it.
  final _marked = <String, ChatModel>{};
  var _marksGiven = 0;

  /// Forgets every mark given, as a server started anew knows none: the
  /// next opening tells every model whole.
  void forgetMarks() => _marked.clear();

  /// Whether [now]'s turn, its decisions and its pages are [was]'s, as the
  /// server's mark says of the three together.
  static bool _sameTurn(ChatModel was, ChatModel now) =>
      listEquals(was.turn.items, now.turn.items) &&
      setEquals({...was.live.keys}, {...now.live.keys}) &&
      now.live.entries.every(
        (held) => listEquals(was.live[held.key], held.value),
      ) &&
      was.turn.before == now.turn.before &&
      was.fillKey == now.fillKey &&
      setEquals({...was.decisions.keys}, {...now.decisions.keys}) &&
      setEquals({...was.pages.keys}, {...now.pages.keys}) &&
      now.decisions.entries.every(
        (held) =>
            FakeCards.decisionMoved(was.decisions[held.key]!, held.value) ==
            (card: null, move: null),
      ) &&
      now.pages.entries.every(
        (held) =>
            FakeCards.pageMoved(was.pages[held.key]!, held.value) ==
            (card: null, move: null),
      );

  /// The parts of [now] beside its turn that stand as [was] had them.
  static Set<ModelPart> _sameParts(ChatModel was, ChatModel now) => {
    if (was.map == now.map) ModelPart.map,
    // As each is told, its blocks with no thread: a question or an answer
    // meanwhile leaves the state as held, as the server's mark says (S643).
    if (_heldOrNone(was.state) == _heldOrNone(now.state)) ModelPart.state,
    if (listEquals(was.threads, now.threads)) ModelPart.threads,
  };

  /// The chat [change] changes what a mark covers of; null for none, as for
  /// what always comes, whatever the window holds (S643).
  static ChatId? _unmarkedBy(ChatModelChange change) => switch (change) {
    ChatThreadChanged(:final chat, :final change) =>
      change.items.isNotEmpty ||
              change.gone.isNotEmpty ||
              change.threaded.isNotEmpty ||
              change.map != null
          ? chat
          : null,
    ChatModelWhole(:final model) => model.chat,
    ChatTurnMoved(:final chat) ||
    ChatDecisionChanged(:final chat) ||
    ChatDecisionMoved(:final chat) ||
    ChatPageChanged(:final chat) ||
    ChatPageMoved(:final chat) ||
    ChatStateChanged(:final chat) ||
    ChatThreadsChanged(:final chat) => chat,
    _ => null,
  };

  @override
  Stream<ChatModelChange> watchModels({
    LargestChatView? view,
    Map<ChatId, String> Function()? holds,
    ChatId? Function()? opens,
    ValueListenable<bool>? rests,
  }) => Stream.multi((listener) {
    modelWatches++;
    viewsTold.add(view);
    _followAnswered();
    var listed = <ChatId>[];
    // The decisions and pages each chat's model was told as they stood.
    final told =
        <ChatId, (Map<DecisionId, ChatDecision>, Map<PageId, ChatPageState>)>{};
    // Each chat's mark as this stream last gave it, and those the window
    // named as it opened, each until its chat is answered for (A460).
    final marks = <ChatId, String>{};
    final named = <ChatId, String>{};

    // Tells [change], and, once it changes what the window holds of its
    // chat as it was marked, that it's marked no more.
    void tell(ChatModelChange change) {
      if (rests?.value ?? false) return;
      listener.add(_statesHeld(change));
      if (_unmarkedBy(change) case final chat?
          when marks.remove(chat) != null) {
        listener.add(ChatMarked(chat, null));
      }
    }

    // Tells [chat]'s model whole, or what isn't as the window holds it, by
    // the mark it named; then marks it, once nothing of it follows.
    void tellModel(ChatId chat) {
      final held = _marked[named.remove(chat)];
      final model = _toldOf(modelOf(chat));
      told[chat] = (model.decisions, model.pages);
      final same = held == null || model.follows.isNotEmpty
          ? const <ModelPart>{}
          : _sameParts(held, model);
      if (held != null && model.follows.isEmpty && _sameTurn(held, model)) {
        tell(
          ChatModelHeld(
            chat,
            draft: model.draft,
            answered: model.answered,
            goal: model.goal,
            loop: model.loop,
            expiry: model.expiry,
            caughtUp: model.caughtUp,
            follows: const {
              ModelPart.map,
              ModelPart.state,
              ModelPart.threads,
            }.difference(same),
          ),
        );
        if (!same.contains(ModelPart.map)) {
          tell(
            ChatThreadChanged(
              chat,
              ThreadChange(
                map: ChatMapChange(first: 0, map: model.map ?? const ChatMap()),
              ),
            ),
          );
        }
        if (!same.contains(ModelPart.state)) {
          tell(ChatStateChanged(chat, model.state ?? const StateView()));
        }
        if (!same.contains(ModelPart.threads)) {
          tell(ChatThreadsChanged(chat, model.threads));
        }
        tell(ChatFollows(chat, const {}));
      } else {
        tell(
          ChatModelWhole(
            _carded(model).copyWith(
              map: same.contains(ModelPart.map) && model.map != null
                  ? const ChatMap()
                  : null,
              state: same.contains(ModelPart.state) && model.state != null
                  ? const StateView()
                  : null,
              threads: same.contains(ModelPart.threads) ? const [] : null,
            ),
            asHeld: same,
          ),
        );
        // What its turn holds of its threads, for those open, as the app's own
        // backend tells it after the model.
        if (model.live.isNotEmpty) {
          tell(ChatThreadChanged(chat, ThreadChange(threaded: model.live)));
        }
      }
      if (holds == null || model.follows.isNotEmpty) return;
      final mark = marks[chat] = 'mark ${++_marksGiven}';
      _marked[mark] = model;
      tell(ChatMarked(chat, mark));
    }

    // Each listed chat's own stream, whose changes its model takes.
    final tails = <ChatId, StreamSubscription<ThreadChange>>{};
    late void Function(ChatId chat) tellHeld;
    void follow(ChatId chat) {
      tails.remove(chat)?.cancel();
      tails[chat] = tailOf(chat).listen(
        (change) {
          // Its start the model whole told already.
          if (change.start && !change.resync) return;
          // Started over after a drop, the stream's model comes whole
          // again, with the messages queued now, as the server tells it.
          if (change.resync && change.reread) {
            final model = _toldOf(modelOf(chat));
            told[chat] = (model.decisions, model.pages);
            final items = [
              for (final item in model.turn.items)
                if (item is! YourMessage || !item.queued) item,
            ];
            // The lines of Allow?s that went meanwhile are in the turn
            // where they went, by their time, as the server keeps them; one
            // older than the turn isn't.
            for (final line in change.lines) {
              if (items.firstOrNull case final first?
                  when line.at.isBefore(first.at)) {
                continue;
              }
              if (items.any((item) => item.id == line.id)) continue;
              final after = items.indexWhere(
                (item) => item.at.isAfter(line.at),
              );
              items.insert(after < 0 ? items.length : after, line);
            }
            tell(
              ChatModelWhole(
                _carded(model).copyWith(
                  turn: ThreadPage(
                    items: List.unmodifiable([...items, ...change.items]),
                    before: model.turn.before,
                    answers: model.turn.answers,
                    lead: model.turn.lead,
                  ),
                ),
              ),
            );
            return;
          }
          // Its transcript switched, its turn comes whole again, as the
          // server tells it.
          if (change.reread) {
            tellHeld(chat);
            // What it brought or took away comes first, as the server's tail
            // tells it, then the turn whole.
            if (change.items.isNotEmpty || change.gone.isNotEmpty) {
              tell(
                ChatThreadChanged(
                  chat,
                  ThreadChange(items: change.items, gone: change.gone),
                ),
              );
            }
            tell(
              ChatTurnMoved(chat, _modelTurnOf(chat), fillKey: fillKeyOf(chat)),
            );
            return;
          }
          tellHeld(chat);
          tell(ChatThreadChanged(chat, change));
        },
        // A chat's stream that ends tells its model nothing more.
        onError: (Object _) {},
      );
    }

    void list() {
      listed = _listed;
      named
        ..clear()
        ..addAll(holds?.call() ?? const {});
      tell(ChatsListed(List.unmodifiable(listed)));
      told.clear();
      marks.clear();
      for (final chat in listed) {
        if (modelsHeldBack.contains(chat)) continue;
        tellModel(chat);
      }
      for (final chat in [...tails.keys]) {
        if (!listed.contains(chat) || modelsHeldBack.contains(chat)) {
          tails.remove(chat)?.cancel();
        }
      }
      for (final chat in listed) {
        if (!modelsHeldBack.contains(chat)) follow(chat);
      }
    }

    // Whether the stream tells what changes in [chat]: listed, and its
    // model told, not held back. What changes in one held back waits for
    // its model, which holds it as it stands then, as the server applies
    // what came for a chat once its model is told.
    bool tells(ChatId chat) =>
        listed.contains(chat) && !modelsHeldBack.contains(chat);

    // A chat held back from the listing comes as its tail follows.
    void tailFollowing(ChatId chat) {
      if (!listed.contains(chat)) return;
      tellModel(chat);
      follow(chat);
    }

    // What a chat's turn holds that changed since its model was told: each
    // decision and page as it stands now, before what holds it.
    tellHeld = (chat) {
      // Its records follow: none comes until they're read.
      if (modelFollows[chat]?.contains(ModelPart.records) ?? false) return;
      final (decisions, pages) =
          told[chat] ??
          (const <DecisionId, ChatDecision>{}, const <PageId, ChatPageState>{});
      final turn = turnOf(chat);
      final heldPages = _pagesIn(turn.items, of: chat);
      final now = (
        _decisionsIn(turn.items, heldPages, held: decisions.keys),
        heldPages,
      );
      // Each as its card, one it held already as what moved of it (S527).
      for (final MapEntry(key: id, value: held) in now.$1.entries) {
        final was = decisions[id];
        if (was == null) {
          tell(ChatDecisionChanged(chat, FakeCards.decision(held)));
          continue;
        }
        switch (FakeCards.decisionMoved(was, held)) {
          case (card: final card?, move: _):
            tell(ChatDecisionChanged(chat, card));
          case (card: _, move: final move?):
            tell(ChatDecisionMoved(chat, move));
          default:
        }
      }
      for (final MapEntry(key: id, value: held) in now.$2.entries) {
        final was = pages[id];
        if (was == null) {
          tell(ChatPageChanged(chat, FakeCards.page(held)));
          continue;
        }
        switch (FakeCards.pageMoved(was, held)) {
          case (card: final card?, move: _):
            tell(ChatPageChanged(chat, card));
          case (card: _, move: final move?):
            tell(ChatPageMoved(chat, move));
          default:
        }
      }
      // One of its own that left it, dropped or taken by another chat, is
      // told once more, its row saying so (S166).
      for (final MapEntry(key: id, value: was) in pages.entries) {
        if (now.$2.containsKey(id)) continue;
        if (was.page.chat != chat || was.page.dropped) continue;
        if (_pages.where((each) => each.id == id).firstOrNull
            case final page?) {
          tell(ChatPageChanged(chat, FakeCards.page(_pageStateOf(page))));
        }
      }
      told[chat] = now;
    };

    // Parts of a chat's model held back come, each as its own change, then
    // what still follows.
    void partsComing(
      ChatId chat,
      Set<ModelPart> parts,
      Set<ModelPart> follows,
    ) {
      if (!tells(chat)) return;
      if (parts.contains(ModelPart.records)) tellHeld(chat);
      if (parts.contains(ModelPart.map)) {
        if (chatMaps[chat] case final map?) {
          tell(
            ChatThreadChanged(
              chat,
              ThreadChange(map: ChatMapChange(first: 0, map: map)),
            ),
          );
        }
      }
      if (parts.contains(ModelPart.state)) {
        tell(ChatStateChanged(chat, stateOf(chat)));
      }
      if (parts.contains(ModelPart.threads)) {
        tell(ChatThreadsChanged(chat, threadsOf(chat)));
      }
      if (parts.contains(ModelPart.historyExpiry)) {
        tell(
          ChatThreadChanged(
            chat,
            ThreadChange(expiry: HistoryExpiry(_expiries[chat])),
          ),
        );
      }
      tell(ChatFollows(chat, Set.unmodifiable(follows)));
    }

    void tellEveryHeld() {
      for (final chat in listed) {
        if (tells(chat)) tellHeld(chat);
      }
    }

    list();
    final subscriptions = [
      _toldModels.stream.listen(tell),
      _changes.stream.listen((_) {
        final now = _listed;
        for (final chat in listed) {
          if (now.contains(chat)) continue;
          tails.remove(chat)?.cancel();
          marks.remove(chat);
          named.remove(chat);
          tell(ChatModelGone(chat));
        }
        for (final chat in now) {
          if (listed.contains(chat) || modelsHeldBack.contains(chat)) continue;
          tellModel(chat);
          follow(chat);
        }
        listed = now;
      }),
      _decisionChanges.stream.listen((_) => tellEveryHeld()),
      _viewChanges.stream.listen((_) => tellEveryHeld()),
      _pageChanges.stream.listen((_) => tellEveryHeld()),
      _pageViewChanges.stream.listen((_) => tellEveryHeld()),
      _reviewChanges.stream.listen((_) => tellEveryHeld()),
      _reviewCardChanges.stream.listen((_) => tellEveryHeld()),
      _stateChanges.stream.listen((change) {
        if (tells(change.$1)) {
          tell(ChatStateChanged(change.$1, change.$2));
        }
      }),
      _threadsChanged.stream.listen((chat) {
        if (tells(chat)) {
          tell(ChatThreadsChanged(chat, threadsOf(chat)));
        }
      }),
      // Where its agent answered you (S356), whole.
      _answeredChanged.stream.listen((chat) {
        if (tells(chat)) {
          tell(ChatAnsweredChanged(chat, answeredIn(chat)));
        }
      }),
      // Its goal and its loop, as each stands (S531).
      _goalChanged.stream.listen((chat) {
        if (tells(chat)) {
          tell(
            ChatGoalChanged(
              chat,
              goal: _goals[chat]?.goal,
              loop: _goals[chat]?.loop,
            ),
          );
        }
      }),
    ];
    void drop() {
      tell(const ChatModelsDropped());
      list();
    }

    void rest() =>
        rests!.value ? listener.add(const ChatModelsDropped()) : list();

    rests?.addListener(rest);
    _modelStreams.add(drop);
    _tailsFollowing.add(tailFollowing);
    _partsComing.add(partsComing);
    _tellsOf.add(tells);
    listener.onCancel = () {
      rests?.removeListener(rest);
      _modelStreams.remove(drop);
      _tailsFollowing.remove(tailFollowing);
      _partsComing.remove(partsComing);
      _tellsOf.remove(tells);
      for (final tail in tails.values) {
        tail.cancel();
      }
      for (final subscription in subscriptions) {
        subscription.cancel();
      }
    };
  });

  /// Its records as their cards read them, as the server sends them; one
  /// this backend doesn't have is refused, as the server refuses it.
  @override
  Future<ChatModel> model(ChatId chat) async {
    modelsRead.add(chat);
    if (modelReadsWait.remove(chat) case final wait?) await wait;
    if (!_chats.any((each) => each.id == chat)) {
      throw Refused('No such chat.');
    }
    return _carded(modelOf(chat));
  }

  /// Its fill as [fills] holds it as it's asked for (A170), with the
  /// decisions and pages its items hold, and the key the server issues
  /// then ([fillKeyOf]); none for a [key] that isn't that one, or a chat
  /// not there. Read as it's asked, it answers once its wait ends, as a
  /// reply on its way does.
  @override
  Future<ChatHistory> fill(ChatId chat, String key) async {
    fillsRead.add(chat);
    fillKeysAsked.add(key);
    final current = fillKeyOf(chat);
    final fill = current == key
        ? fills[chat] ?? const ThreadPage(items: [])
        : const ThreadPage(items: []);
    final pages = _pagesIn(fill.items);
    // Its records follow, as a page of history's do, ended by its key.
    final follows = _recordsFollow(chat);
    if (follows) _historyHeldBack[(chat, 'fill:$current')] = fill.items;
    final history = follows
        ? ChatHistory(
            fill,
            fillKey: current,
            follows: const {ModelPart.records},
          )
        : ChatHistory(
            fill,
            decisions: _cardsOf(_decisionsIn(fill.items, pages)),
            pages: _pageCardsOf(pages),
            fillKey: current,
          );
    if (threadReadsWait.remove(chat) case final wait?) await wait;
    return history;
  }

  /// It reads the page that ends there, after [historyTakes], unless it's
  /// refused ([historyRefusal]): by pieces
  /// where it's asked so and [historyPieces] says how many, else as [page]
  /// reads it; and holds the decisions and pages its items hold; while
  /// they follow ([historyRecordsFollow]), none, its `follows` naming them,
  /// until [historyRecordsCome] tells them.
  @override
  Future<ChatHistory> history(
    ChatId chat,
    String before, {
    bool pieces = false,
  }) async {
    (historyRead[chat] ??= []).add(before);
    (historyAsked[chat] ??= []).add((before: before, pieces: pieces));
    if (historyTakes > Duration.zero) await Future<void>.delayed(historyTakes);
    if (historyRefusal case final reason?) {
      throw Refused(reason, passes: true);
    }
    final read = switch (historyPieces) {
      final count? when pieces => await _piecesBefore(chat, before, count),
      _ => await page(chat, before: before),
    };
    if (_recordsFollow(chat)) {
      _historyHeldBack[(chat, before)] = read.items;
      return ChatHistory(read, follows: const {ModelPart.records});
    }
    final pages = _pagesIn(read.items);
    return ChatHistory(
      read,
      decisions: _cardsOf(_decisionsIn(read.items, pages)),
      pages: _pageCardsOf(pages),
    );
  }

  /// Each item's whole, by its chat and where it is, which [item] reads:
  /// an item the thread holds cut names it ([ThreadItem.wholeAt]).
  final wholeItems = <(ChatId, String), ThreadItem>{};

  /// A place this backend has no whole of is refused, as one whose line no
  /// longer holds it is.
  @override
  Future<ThreadItem> item(ChatId chat, String wholeAt) async {
    itemsRead.add((chat, wholeAt));
    return wholeItems[(chat, wholeAt)] ??
        (throw Refused('No such item: its line is gone.'));
  }

  /// The messages asked for by their ids ([message]), in the order asked.
  final messagesRead = <(ChatId, String)>[];

  /// Whether the server answers [message], as one from before A626, which
  /// has no such call, doesn't.
  var hasMessage = true;

  /// How long [message]'s answer takes; none when null.
  Duration? messageAfter;

  /// The chat's whole thread is looked through, whatever page of it was
  /// read.
  @override
  Future<ThreadItem> message(ChatId chat, String id) async {
    messagesRead.add((chat, id));
    if (messageAfter case final wait?) await Future<void>.delayed(wait);
    if (!hasMessage) throw StateError('no such call: chat.message');
    return (_threads[chat] ?? const <ThreadItem>[])
            .where((item) => item.id == id)
            .firstOrNull ??
        (throw Refused('no message $id in chat ${chat.value}'));
  }

  /// Each state block's whole, by its chat and its id, where the model
  /// holds it with its newest line alone: what [stateBlock] reads.
  final wholeBlocks = <(ChatId, String), StateBlock>{};

  /// The units of the last week that a chat's state left out, by its chat, as
  /// the server has them now (S924).
  final earlierUnitsOf = <ChatId, List<StateUnit>>{};

  /// Each chat whose earlier units were read, in order.
  final earlierUnitsRead = <ChatId>[];

  /// Holds each reading of earlier units until it completes, failed where it
  /// fails; none when null.
  Future<void>? earlierUnitsHeld;

  @override
  Future<List<StateUnit>> earlierUnits(ChatId chat) async {
    earlierUnitsRead.add(chat);
    if (earlierUnitsHeld case final held?) await held;
    return earlierUnitsOf[chat] ?? const [];
  }

  @override
  Future<StateBlock> stateBlock(ChatId chat, String id) async {
    blocksRead.add((chat, id));
    if (wholeBlocks[(chat, id)] case final whole?) return whole;
    final held = stateOf(chat).blockOf(id) ?? _goneItems[(chat, id)];
    if (held == null) throw StateError('no block $id in chat ${chat.value}');
    return held;
  }

  /// What [chat]'s thread gains and loses from now on, after the messages
  /// queued now, which its model takes and tells ([watchModels]); a test's own
  /// says what it tells instead.
  Stream<ThreadChange> tailOf(ChatId chat) {
    return Stream.multi((listener) {
      final queued = [
        for (final item in _threads[chat] ?? const <ThreadItem>[])
          if (item case YourMessage(queued: true)) item,
      ];
      final expiry = _expiries.containsKey(chat)
          ? HistoryExpiry(_expiries[chat])
          : null;
      final draft = _drafts[chat];
      if (queued.isNotEmpty || expiry != null || draft != null) {
        listener.add(
          ThreadChange(
            items: queued,
            expiry: expiry,
            draft: draft,
            start: true,
          ),
        );
      }
      final writes = _writes.stream
          .where((write) => write.$1 == chat)
          .listen((write) => listener.add(write.$2));
      listener.onCancel = writes.cancel;
    });
  }

  /// Writes [items] to [chat]'s thread, as its agent's transcript grows: each
  /// replaces the item with its id, or stands where the server's pages have
  /// it ([placeOf]). The items [gone]
  /// names leave it first, those [pulled] names among them pulled back into
  /// the agent's input, as Up does in the TUI. A line only the live tail
  /// brings reaches whoever watches the thread then, and no page.
  void write(
    ChatId chat,
    List<ThreadItem> items, {
    List<String> gone = const [],
    List<String> pulled = const [],
  }) {
    final thread = _threads.putIfAbsent(chat, () => [])
      ..removeWhere((item) => gone.contains(item.id));
    for (final item in items) {
      _queuedNow(item);
      final at = thread.indexWhere((old) => old.id == item.id);
      if (at < 0) {
        thread.insert(placeOf(thread, item), item);
      } else {
        thread[at] = item;
      }
    }
    _writes.add((
      chat,
      ThreadChange(
        items: List.unmodifiable(items),
        gone: List.unmodifiable(gone),
        pulled: List.unmodifiable(pulled),
      ),
    ));
  }

  /// [chat]'s turn read again, as the server reads it when a new turn
  /// starts: its model's turn moves on to the newest, as [turnOf] gives it,
  /// and lets go of the decisions and pages the turn before held.
  void turnMoves(ChatId chat) =>
      _writes.add((chat, const ThreadChange(reread: true)));

  /// The threads you started, in order: the chat, your words, the title
  /// you gave and the item it started from.
  final threadsStarted =
      <(ChatId, String, {String? topic, String? fromItem})>[];

  /// Your words in threads, in order, each by its thread.
  final threadWrites = <(ChatThreadId, String)>[];

  /// The threads you resolved, and those you read, in order.
  final threadsResolved = <ChatThreadId>[];
  final threadsRead = <ChatThreadId>[];

  /// The titles you gave threads, in order, each by its thread: null for
  /// its first words again.
  final threadsRetitled = <(ChatThreadId, String?)>[];

  /// What a launch waits for before the server starts its agent, and tells
  /// its chat, when set, as a slow machine's start does (A425).
  Future<void>? launchesAfter;

  /// Whether a chat launched here reads at rest until its agent takes its
  /// first message, as the server's machine tells it: at work once its
  /// transcript opens its first turn (L237), never as it starts.
  bool launchesAtRest = false;

  /// Why the server refuses to start a chat, in its words; none is refused
  /// unless set.
  String? launchRefusal;

  /// What your acts on a chat wait for before the server takes them, its
  /// answer and what it tells with it, when set, as over a slow connection
  /// (A426): a rename, a pause or a resume, a pick, a role, a subscription,
  /// a pin, the idle rule, Start fresh, Archive, Reopen, Delete, an Allow?
  /// answered, Stop, Compact now, New terminal and Up (A519).
  Future<void>? chatActsAfter;

  /// What a rename, a pick, a subscription's pick, a pin, a turn of the
  /// idle rule, an Allow? answered, Stop, Compact now, New terminal and Up
  /// the server refuses throw, as its refusal, once [chatActsAfter] lets
  /// them go; null while it takes them (A426, A519). [chatMenuRefusal]
  /// refuses the rest.
  Object? chatActRefusal;

  /// What [chatActsAfter] and [chatActRefusal] do to a call of yours on a
  /// chat, before the server takes it.
  Future<void> _takesChatAct() async {
    await chatActsAfter;
    if (chatActRefusal case final refusal?) throw refusal;
  }

  /// What you press on a page or in a review waits for before the server
  /// takes it, when set, as over a slow connection (A519): a mark, Send
  /// notes, a turn of its notes, a note's Delete and Make it the draft.
  Future<void>? pageActsAfter;

  /// What each of them throws once [pageActsAfter] lets it go: the server's
  /// refusal, or what lost its answer; null while the server takes them.
  Object? pageActFailure;

  /// What [pageActsAfter] and [pageActFailure] do to what you press on a
  /// page or in a review, before the server takes it.
  Future<void> _takesPageAct() async {
    await pageActsAfter;
    if (pageActFailure case final failure?) throw failure;
  }

  /// What starting a thread, writing in one and resolving one wait for
  /// before the server takes them, its answer and what it tells with it,
  /// when set, as over a slow connection (A425).
  Future<void>? threadsAfter;

  /// What telling a thread that starts waits for, its line told ahead, and
  /// what telling its line waits for, its thread told ahead, when set: the
  /// server tells them on streams of their own, which a window hears in
  /// either order (A544).
  Future<void>? threadToldAfter;
  Future<void>? threadLineAfter;

  /// Why the server refuses what you start or write in a thread, or a
  /// resolve of one, in its words; none is refused unless set.
  String? threadRefusal;

  /// A thread's start its agent's terminal refuses once the server showed
  /// it (S600), when set: the thread and its line are told, then, once
  /// [after] comes, taken back from every device, and the start refused
  /// for [why].
  ({String why, Future<void> after})? threadTakenBack;

  /// hc out of reach as the server takes a thread's start (S629), when
  /// set, in hc's words, [why]: nothing goes, and the start answers that
  /// it may not have gone ([Unconfirmed]), as does each send again of its
  /// id while it's set, which goes as a first. With [shownUntil], the
  /// thread and its line are told first, then, once it comes, taken back
  /// from every device, as the server forgets the row of a start that went
  /// nowhere.
  ({String why, Future<void>? shownUntil})? threadStartUnreached;

  /// Chat [chat]'s threads as the server lists them now.
  List<ChatThread> threadsOf(ChatId chat) =>
      List.unmodifiable(_chatThreads[chat] ?? const <ChatThread>[]);

  /// [thread]'s messages as the server holds them now, the oldest first.
  List<ThreadItem> threadItemsOf(ChatThreadId thread) =>
      List.unmodifiable(_threadItems[thread] ?? const <ThreadItem>[]);

  /// As [page] reads a chat's: what you queued is live only.
  @override
  Future<ThreadPage> threadPage(ChatThreadId thread, {String? before}) async {
    final items = [
      for (final item in _threadItems[thread] ?? const <ThreadItem>[])
        if (item is! YourMessage || !item.queued) item,
    ];
    final end = before == null ? items.length : int.parse(before);
    final start = math.max(0, end - threadPageSize);
    return ThreadPage(
      items: List.unmodifiable(items.sublist(start, end)),
      before: start == 0 ? null : '$start',
    );
  }

  /// Sets [thread] as the server has it now, in its place, or last when
  /// it's new, and tells whoever watches its chat's threads.
  void tellThread(ChatThread thread) {
    _lastThread = math.max(_lastThread, thread.id.value);
    final threads = _chatThreads.putIfAbsent(thread.chat, () => []);
    final at = threads.indexWhere((each) => each.id == thread.id);
    if (at < 0) {
      threads.add(thread);
    } else {
      threads[at] = thread;
    }
    _threadsChanged.add(thread.chat);
    // Its row says how its threads stand now, as the server's does (S377).
    final rows = _withThreads(_chats, _chatThreads, _routines);
    final row = rows.where((each) => each.id == thread.chat).firstOrNull;
    final was = _chats.where((each) => each.id == thread.chat).firstOrNull;
    if (row == null ||
        (row.hasThreads == was?.hasThreads &&
            row.threadsWaiting == was?.threadsWaiting)) {
      return;
    }
    _chats = rows;
    _tellRows();
  }

  /// [chats] each saying whether it has threads, and how many of them wait
  /// on you, as [threads] hold them, and whether it has a routine, as the
  /// server's rows say them (S377; S682):
  /// a row that already says so stays the row it was, so nothing drawn from
  /// it builds again.
  static List<Chat> _withThreads(
    List<Chat> chats,
    Map<ChatId, List<ChatThread>> threads,
    List<Routine> routines,
  ) => List.unmodifiable([
    for (final chat in chats)
      _rowWith(
        chat,
        threads[chat.id] ?? const [],
        routines: routines.any((each) => each.chat == chat.id),
      ),
  ]);

  static Chat _rowWith(
    Chat chat,
    List<ChatThread> threads, {
    required bool routines,
  }) {
    final any = threads.isNotEmpty;
    final waiting = threads
        .where((thread) => thread.open && thread.waitsOnYou)
        .length;
    if (chat.hasThreads == any &&
        chat.threadsWaiting == waiting &&
        chat.hasRoutines == routines) {
      return chat;
    }
    return chat.copyWith(
      hasThreads: any,
      threadsWaiting: waiting,
      hasRoutines: routines,
    );
  }

  /// Writes [items] to [thread]'s messages, as its agent's turn there and
  /// its replies come: each replaces the message with its id, or follows
  /// the rest, and the chat's live tail brings them marked with it. The
  /// messages [gone] names leave it first, those [pulled] names among them
  /// pulled back out of the agent's queue.
  void writeToThread(
    ChatThreadId thread,
    List<ThreadItem> items, {
    List<String> gone = const [],
    List<String> pulled = const [],
  }) {
    final held = _threadItems.putIfAbsent(thread, () => [])
      ..removeWhere((item) => gone.contains(item.id));
    for (final item in items) {
      _queuedNow(item);
      final at = held.indexWhere((old) => old.id == item.id);
      if (at < 0) {
        held.add(item);
      } else {
        held[at] = item;
      }
    }
    final chat = _threadOf(thread)?.chat;
    if (chat == null) return;
    _writes.add((
      chat,
      ThreadChange(
        threaded: {thread: List.unmodifiable(items)},
        gone: List.unmodifiable(gone),
        pulled: List.unmodifiable(pulled),
      ),
    ));
  }

  /// Where each message of yours came into the agent's queue, by its id,
  /// as Claude queues them: in the order they were written, to the chat or
  /// one of its threads.
  final _enqueued = <String, int>{};

  /// Notes where [item] came into the queue, when it's a queued message of
  /// yours that hasn't come in before.
  void _queuedNow(ThreadItem item) {
    if (item case YourMessage(queued: true, :final id)) {
      _enqueued.putIfAbsent(id, () => _enqueued.length);
    }
  }

  ChatThread? _threadOf(ChatThreadId id) => [
    for (final threads in _chatThreads.values) ...threads,
  ].where((each) => each.id == id).firstOrNull;

  /// Names a thread with no title by your first words, or with none by their
  /// [pictures], as the server does.
  static String _firstWords(String words, [int pictures = 0]) {
    final line = lineWordsOf(words, pictures).trim().split('\n').first.trim();
    return line.isEmpty
        ? 'Thread'
        : line.length > 80
        ? line.substring(0, 80)
        : line;
  }

  /// Starts the thread numbered next in [chat], your words its first
  /// message after the item it started from, its line in the chat under
  /// that item, or last for one started from nothing.
  @override
  Future<ChatThread> startThread(
    ChatId chat,
    String text, {
    String? topic,
    String? fromItem,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    QuotedWords? quoted,
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () async {
    await threadsAfter;
    threadsStarted.add((chat, text, topic: topic, fromItem: fromItem));
    if (chips.isNotEmpty) chipsSent.add((chat, chips));
    if (threadRefusal case final reason?) throw Refused(reason);
    final unreached = threadStartUnreached;
    Never wentNowhere(String why) {
      // Refused, nothing went: the next send of its id goes as a first.
      _sentOnce.remove(sendId);
      throw Unconfirmed(Refused(why, passes: true));
    }

    if (unreached case (:final why, shownUntil: null)) wentNowhere(why);
    final thread = _startThread(
      chat,
      _inAgentsForm(chat, text, chips),
      topic: topic,
      fromItem: fromItem,
      images: images,
      words: quoted,
      sendId: _carried(sendId),
    );
    if (unreached case (:final why, :final shownUntil?)) {
      await shownUntil;
      _forgetThread(thread);
      wentNowhere(why);
    }
    if (threadTakenBack case (:final why, :final after)) {
      await after;
      _forgetThread(thread);
      throw Refused(why);
    }
    return thread;
  });

  /// Takes [thread] back, as the server does a start its agent's terminal
  /// refused (S600): it and its line leave its chat, on every device.
  void _forgetThread(ChatThread thread) {
    _chatThreads[thread.chat]?.removeWhere((each) => each.id == thread.id);
    _threadItems.remove(thread.id);
    final line = 'thread:${thread.id.value}';
    _threads[thread.chat]?.removeWhere((item) => item.id == line);
    _writes.add((thread.chat, ThreadChange(gone: [line])));
    _threadsChanged.add(thread.chat);
    _chats = _withThreads(_chats, _chatThreads, _routines);
    _tellRows();
  }

  /// Starts the thread numbered next in [chat], as [startThread] does, on
  /// a worktree's file's [lines] for a note of Files'.
  ChatThread _startThread(
    ChatId chat,
    String text, {
    String? topic,
    String? fromItem,
    List<YourImage> images = const [],
    QuotedWords? words,
    FilesLines? lines,
    String? sendId,
  }) {
    final now = _clock.now();
    final items = _threads.putIfAbsent(chat, () => []);
    final from = items.indexWhere((item) => item.id == fromItem);
    final id = ChatThreadId(++_lastThread);
    final title = topic?.trim() ?? '';
    final thread = ChatThread(
      id: id,
      chat: chat,
      number:
          threadsOf(chat).fold(0, (most, each) => math.max(most, each.number)) +
          1,
      topic: title.isNotEmpty ? title : _firstWords(text, images.length),
      openedAt: now,
      fromItem: from < 0 ? null : fromItem,
      fromAt: from < 0 ? null : items[from].at,
      // The server keeps them only on a thread from a message (S409).
      words: from < 0 ? null : words,
      replies: from < 0 ? 0 : 1,
      lastAt: now,
      yoursIn: true,
      lines: lines,
      sendId: sendId,
    );
    // Its line is told ahead of it, as the server tells them.
    void tellLine() {
      final line = threadLineOf(thread);
      items.insert(placeOf(items, line), line);
      _writes.add((chat, ThreadChange(items: [line])));
    }

    switch (threadLineAfter) {
      case null:
        tellLine();
      case final after:
        unawaited(after.then((_) => tellLine()));
    }
    switch (threadToldAfter) {
      case null:
        tellThread(thread);
      case final after:
        unawaited(after.then((_) => tellThread(thread)));
    }
    _threadItems[id] = [if (from >= 0) items[from]];
    writeToThread(id, [
      YourMessage(id: 'thread:${id.value}:y1', at: now, text: text),
    ]);
    return thread;
  }

  /// Your words in [thread] as its next message; a resolved one opens
  /// again.
  @override
  Future<ChatThread> writeInThread(
    ChatThreadId thread,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) => _from(box, sendId, () async {
    await threadsAfter;
    // Typed once for its id, as the server types it (S301).
    if (_sentIds.contains(sendId)) {
      return _threadOf(thread) ?? (throw Refused('no thread $thread'));
    }
    threadWrites.add((thread, text));
    if (chips.isNotEmpty) chipsSent.add((thread, chips));
    if (threadRefusal case final reason?) throw Refused(reason);
    final row = _threadOf(thread) ?? (throw Refused('no thread $thread'));
    if (sendId != null) _sentIds.add(sendId);
    text = _inAgentsForm(row.chat, text, chips);
    final now = _clock.now();
    final written = ChatThread(
      id: row.id,
      chat: row.chat,
      number: row.number,
      topic: row.topic,
      openedAt: row.openedAt,
      fromItem: row.fromItem,
      fromAt: row.fromAt,
      words: row.words,
      byAgent: row.byAgent,
      replies: row.replies + 1,
      lastAt: now,
      yoursIn: true,
      agentAt: row.agentAt,
      readAt: row.readAt,
      lines: row.lines,
      sendId: row.sendId,
      resolveSendId: row.resolveSendId,
    );
    tellThread(written);
    final yours = threadItemsOf(thread).whereType<YourMessage>().length;
    final item = 'thread:${thread.value}:y${yours + 1}';
    if (sendId != null) fates[sendId] = SendTyped(item);
    writeToThread(thread, [
      YourMessage(id: item, at: now, text: text, sendId: sendId),
    ]);
    return written;
  });

  /// Resolves [thread] as you, once for [sendId] (S629), the row carrying
  /// it, as the server's does.
  @override
  Future<ChatThread> resolveThread(ChatThreadId thread, {String? sendId}) =>
      _once(sendId, () => _resolveThread(thread, sendId: _carried(sendId)));

  Future<ChatThread> _resolveThread(
    ChatThreadId thread, {
    String? sendId,
  }) async {
    await threadsAfter;
    threadsResolved.add(thread);
    if (threadRefusal case final reason?) throw Refused(reason);
    final row = _threadOf(thread) ?? (throw Refused('no thread $thread'));
    final resolved = ChatThread(
      id: row.id,
      chat: row.chat,
      number: row.number,
      topic: row.topic,
      openedAt: row.openedAt,
      fromItem: row.fromItem,
      fromAt: row.fromAt,
      words: row.words,
      byAgent: row.byAgent,
      replies: row.replies,
      lastAt: row.lastAt,
      lastByAgent: row.lastByAgent,
      yoursIn: row.yoursIn,
      agentAt: row.agentAt,
      readAt: row.readAt,
      resolvedAt: _clock.now(),
      resolvedByAgent: false,
      unread: row.unread,
      lines: row.lines,
      sendId: row.sendId,
      resolveSendId: sendId ?? row.resolveSendId,
    );
    tellThread(resolved);
    return resolved;
  }

  @override
  Future<ChatThread> readThread(ChatThreadId thread, {DateTime? upTo}) async {
    threadsRead.add(thread);
    _readGoes(thread, upTo);
    final row = _threadOf(thread) ?? (throw Refused('no thread $thread'));
    final latest = row.agentAt;
    final since =
        upTo != null && latest != null && !upTo.isAtSameMomentAs(latest);
    final read = ChatThread(
      id: row.id,
      chat: row.chat,
      number: row.number,
      topic: row.topic,
      openedAt: row.openedAt,
      fromItem: row.fromItem,
      fromAt: row.fromAt,
      words: row.words,
      byAgent: row.byAgent,
      replies: row.replies,
      lastAt: row.lastAt,
      lastByAgent: row.lastByAgent,
      yoursIn: row.yoursIn,
      agentAt: row.agentAt,
      // What came since what was drawn is unread still (S830).
      readAt: since ? upTo : latest,
      unread: since && row.unread,
      waitsOnYou: since && row.waitsOnYou,
      resolvedAt: row.resolvedAt,
      resolvedByAgent: row.resolvedByAgent,
      lines: row.lines,
      sendId: row.sendId,
      resolveSendId: row.resolveSendId,
      // Read, it's answered, as the server has it (L163).
    );
    tellThread(read);
    return read;
  }

  /// Titles [thread] [title], its runs of whitespace one space, or by its
  /// first message's first words for none, as the server does, and tells
  /// its stream.
  @override
  Future<ChatThread> retitleThread(ChatThreadId thread, String? title) async {
    threadsRetitled.add((thread, title));
    if (threadRefusal case final reason?) throw Refused(reason);
    final row = _threadOf(thread) ?? (throw Refused('no thread $thread'));
    final typed = (title ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    final first = threadItemsOf(thread)
        .map(
          (item) => switch (item) {
            final YourMessage yours => yours.lineText,
            AgentMessage(progress: false, :final text) => text,
            _ => null,
          },
        )
        .nonNulls
        .firstOrNull;
    final retitled = ChatThread(
      id: row.id,
      chat: row.chat,
      number: row.number,
      topic: typed.isNotEmpty ? typed : _firstWords(first ?? ''),
      openedAt: row.openedAt,
      fromItem: row.fromItem,
      fromAt: row.fromAt,
      words: row.words,
      byAgent: row.byAgent,
      replies: row.replies,
      lastAt: row.lastAt,
      lastByAgent: row.lastByAgent,
      yoursIn: row.yoursIn,
      agentAt: row.agentAt,
      readAt: row.readAt,
      resolvedAt: row.resolvedAt,
      resolvedByAgent: row.resolvedByAgent,
      waitsOnYou: row.waitsOnYou,
      unread: row.unread,
      lines: row.lines,
      sendId: row.sendId,
      resolveSendId: row.resolveSendId,
    );
    tellThread(retitled);
    if (retitlesWait.isNotEmpty) await retitlesWait.removeAt(0);
    return retitled;
  }

  /// What the next retitles' answers wait for, one each in turn, the
  /// thread's stream told at once, as a server slow to answer; none once
  /// it's spent.
  final retitlesWait = <Future<void>>[];

  /// Ends the call [callId] in [chat]'s thread as its result comes, as the
  /// server's stream brings a result: by its call's id, which the thread
  /// takes as that call's answer. A page read after it holds the call ended.
  void endCall(ChatId chat, String callId) {
    final thread = _threads[chat] ?? [];
    for (var at = 0; at < thread.length; at++) {
      if (thread[at] case final ToolCall call when call.callId == callId) {
        thread[at] = call.ended;
      }
    }
    _writes.add((
      chat,
      ThreadChange(answers: {callId: (refusal: null, path: null, ran: null)}),
    ));
  }

  /// Moves the day Claude starts deleting [chat]'s history to [at], or to
  /// none, as the server says when a transcript is written or deleted.
  void expire(ChatId chat, DateTime? at) {
    _expiries[chat] = at;
    _writes.add((chat, ThreadChange(expiry: HistoryExpiry(at))));
  }

  /// Writes [text] as [chat]'s draft and answers with the draft it stored,
  /// as the server does (SPEC §6): numbered one more than the last, and
  /// given to whoever watches the chat's thread; or with the one that stands,
  /// typed or cleared after it on another device.
  @override
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) async {
    draftsWritten.add((chat, text));
    return _storeDraft(
      chat,
      typed: typed,
      BoxDraft(
        text: text,
        images: images,
        chips: chips,
        extra: _besideIn(chat, extra),
      ),
    );
  }

  /// What stands beside the words written in [chat]'s box with [extra], as
  /// the server reads it (S748): with none, as from an app that knows of
  /// none, what stood there stays; an empty one takes it away.
  String? _besideIn(ChatId chat, String? extra) => switch (extra) {
    null => _drafts[chat]?.extra,
    '' => null,
    final extra => extra,
  };

  /// Each chat's map, as the server keeps it now, which its model tells: an
  /// empty one where none is set, as from a server before S119.
  final chatMaps = <ChatId, ChatMap>{};

  /// The searches of a chat's words asked for and not ended, the latest
  /// last, each told what it finds by the test.
  final chatFinds = <FakeFind>[];

  /// The words each search asked for looked for, by their chats.
  final chatFindsAsked = <(ChatId, String)>[];

  @override
  Stream<ChatFound> findInChat(ChatId chat, String words) {
    chatFindsAsked.add((chat, words));
    if (lacks.contains('chat.find')) {
      return Stream.error(const ServerLacks('chat.find'));
    }
    return _finding(chat, words);
  }

  /// Its search joins [chatFinds], as a chat's does.
  @override
  Stream<ChatFound> findInSubagentRun(ChatId chat, String id, String words) =>
      lacks.contains('chat.findInSubagent')
      ? Stream.error(const ServerLacks('chat.findInSubagent'))
      : _finding(chat, words, run: id);

  Stream<ChatFound> _finding(ChatId chat, String words, {String? run}) {
    late final FakeFind find;
    final told = StreamController<ChatFound>(
      onCancel: () => chatFinds.remove(find),
    );
    chatFinds.add(find = FakeFind._(chat, run, words, told));
    return told.stream;
  }

  /// What the messages of the chats say of the words a Find among them looks
  /// for; none unless a test says. While [holdsMessages], each search waits in
  /// [messagesFinds] for the test to tell it.
  List<MessagesIn> Function(String words) messagesSaying = (_) => const [];
  var holdsMessages = false;

  /// The searches of every chat's messages held and not ended, the latest
  /// last.
  final messagesFinds = <FakeMessagesFind>[];

  /// The words each such search asked for looked for.
  final messagesFindsAsked = <String>[];

  @override
  Stream<MessagesFound> findInMessages(String words) {
    messagesFindsAsked.add(words);
    if (!holdsMessages) {
      return Stream.value(
        MessagesFound(chats: messagesSaying(words), done: true),
      );
    }
    late final FakeMessagesFind find;
    final told = StreamController<MessagesFound>(
      onCancel: () => messagesFinds.remove(find),
    );
    messagesFinds.add(find = FakeMessagesFind._(words, told));
    return told.stream;
  }

  /// [chat]'s map changes from its stretch [first] on to [change]'s, as the
  /// server cuts what the chat gained, and its stream tells of it.
  void mapGrows(ChatId chat, int first, ChatMap change) {
    chatMaps[chat] = (chatMaps[chat] ?? const ChatMap()).changedFrom(
      first,
      change,
    );
    _writes.add((
      chat,
      ThreadChange(
        map: ChatMapChange(first: first, map: change),
      ),
    ));
  }

  /// Each chat's artifacts and links, as the server lists them now, which
  /// [links] gives: none where none is set.
  final chatLinks = <ChatId, ChatLinks>{};

  /// The links removed from a chat's Pages, in order, as [removeLink] took
  /// them.
  final linksRemoved = <(ChatId, String)>[];

  /// What every reading of a chat's links waits for, while it's set, each
  /// read as it was when asked.
  Future<void>? linksHeld;

  @override
  Future<ChatLinks> links(ChatId chat) async {
    final links = chatLinks[chat] ?? const ChatLinks();
    await linksHeld;
    return links;
  }

  /// What the next removals of a link wait for before the server takes
  /// each off, one each in turn, as a server slow to; none once it's
  /// spent.
  final removalsWait = <Future<void>>[];

  /// Takes the link to [url] off [chat]'s, as the server keeps it off until
  /// it goes by again ([linkGoesBy]).
  @override
  Future<void> removeLink(ChatId chat, String url) async {
    linksRemoved.add((chat, url));
    if (removalsWait.isNotEmpty) await removalsWait.removeAt(0);
    final links = chatLinks[chat] ?? const ChatLinks();
    chatLinks[chat] = ChatLinks(
      artifacts: links.artifacts,
      links: [
        for (final link in links.links)
          if (link.url != url) link,
      ],
    );
  }

  /// Each artifact's pictures, by its chat, its address and whether dark,
  /// which [artifactPicture] gives: none where none is set, as for one whose
  /// file has gone.
  final artifactPictures = <(ChatId, Uri, bool), Uint8List>{};

  /// The artifacts' pictures asked for, in order.
  final artifactPicturesAsked = <(ChatId, Uri, bool)>[];

  /// Waits, as a page's picture does, while [picturesWait].
  @override
  Future<Uint8List?> artifactPicture(
    ChatId chat,
    Uri url, {
    required bool dark,
  }) async {
    artifactPicturesAsked.add((chat, url, dark));
    if (picturesWait) await (_pictured ??= Completer()).future;
    return artifactPictures[(chat, url, dark)];
  }

  /// Each watch of a project's kept list, by the project, in order.
  final artifactsWatched = <ProjectId>[];

  /// The projects whose kept list something follows now, one each watch.
  final artifactsFollowed = <ProjectId>[];

  /// The projects whose artifacts [tellArtifacts] told anew.
  final _artifactsTold = StreamController<ProjectId>.broadcast(sync: true);

  /// What the server keeps of [project] (S171, S173): every artifact its
  /// chats list in [chatLinks], each naming its chat, the newest first, and
  /// every page of its chats that its agent hasn't dropped, archived
  /// chats' too, none a review or an issue's, which no list of pages shows,
  /// with the questions asked on them, each as a chat's model holds it
  /// (S1007). Then again each time that changes: as a chat comes or goes,
  /// [tellArtifacts] tells it, or a page, its view, a decision or its view
  /// moves.
  @override
  Stream<ProjectKept> watchProjectKept(ProjectId project) => Stream.multi((
    listener,
  ) {
    artifactsWatched.add(project);
    artifactsFollowed.add(project);
    ProjectKept? told;
    ProjectKept now() {
      final pages = <PageId, ChatPageState>{
        for (final page in _pages)
          if (page.project == project &&
              page.kind == PageKind.file &&
              !page.dropped)
            page.id: _pageStateOf(page),
      };
      return ProjectKept(
        artifacts: List.unmodifiable(
          <ArtifactLink>[
            for (final chat in _chats)
              if (chat.projectId == project)
                for (final artifact
                    in chatLinks[chat.id]?.artifacts ?? const <ArtifactLink>[])
                  ArtifactLink(
                    url: artifact.url,
                    at: artifact.at,
                    title: artifact.title,
                    path: artifact.path,
                    version: artifact.version,
                    chat: chat.id,
                  ),
          ]..sort(newestArtifactFirst),
        ),
        pages: Map.unmodifiable(_pageCardsOf(pages)),
        questions: Map.unmodifiable(
          _cardsOf(
            _decisionsIn(const [], pages, held: [...?told?.questions.keys]),
          ),
        ),
      );
    }

    void tell() {
      final kept = now();
      if (told case final was? when _sameKept(kept, was)) return;
      listener.add(told = kept);
    }

    final changes = <StreamSubscription<Object?>>[];
    var cancelled = false;
    listener.onCancel = () async {
      cancelled = true;
      artifactsFollowed.remove(project);
      for (final change in changes) {
        await change.cancel();
      }
    };
    void start() {
      if (cancelled) return;
      tell();
      changes.addAll([
        _changes.stream.listen((_) => tell()),
        _artifactsTold.stream
            .where((told) => told == project)
            .listen((_) => tell()),
        _decisionChanges.stream.listen((_) => tell()),
        _viewChanges.stream.listen((_) => tell()),
        _pageChanges.stream.listen((_) => tell()),
        _pageViewChanges.stream.listen((_) => tell()),
        _reviewChanges.stream.listen((_) => tell()),
      ]);
    }

    final held = keptHeld;
    if (held == null) return start();
    unawaited(held.then((_) => start()));
  });

  /// Whether the server counts its projects' numbers (S621): one from
  /// before them says null, and no more.
  var countsNumbers = true;

  /// Project [project]'s numbers as the server counts them now (S621): its
  /// pages that wait on you by the server's own rule ([PageStanding]), none
  /// its agent dropped and none a review, its decisions, the rows of its
  /// work, none until [_work] holds some, and whether a terminal printed.
  ProjectNumbers numbersOf(ProjectId project) {
    final asked = {for (final decision in _decisions) decision.id: decision};
    int toSendOn(AgentPage page, Iterable<Decision> questions) =>
        page.notes != PageNotes.together
        ? 0
        : (_pageViews[page.id]?.waitingOn(page).length ?? 0) +
              [
                for (final question in questions)
                  for (final entry
                      in _views[question.id]?.thread ?? const <DecisionEntry>[])
                    if ((entry.kind == DecisionEntryKind.note ||
                            entry.kind == DecisionEntryKind.answer) &&
                        question.unsent(entryNumberOf(entry.id)))
                      entry,
              ].length;
    bool waits(AgentPage page) {
      final questions = [
        for (final id in _pageStateOf(page).questions) ?asked[id],
      ];
      return PageStanding.of(
            threads: [
              for (final note
                  in _pageViews[page.id]?.notes ?? const <PageNote>[])
                note.standing,
            ],
            questions: questions.map((question) => question.turn),
            toSend: toSendOn(page, questions),
          ).standing ==
          Standing.waiting;
    }

    final chats = {
      for (final chat in _chats)
        if (chat.projectId == project) chat.id,
    };
    return ProjectNumbers(
      pages: _pages
          .where(
            (page) =>
                page.project == project &&
                !page.dropped &&
                !page.review &&
                waits(page),
          )
          .length,
      decisions: _decisions
          .where((decision) => decision.project == project && decision.onYou)
          .length,
      work: _work[project]?.where((row) => row.waitsOnYou).length,
      printed: _chatTerminals.any(
        (each) => chats.contains(each.chat) && each.unseen,
      ),
    );
  }

  /// Watches [project]'s numbers ([numbersOf]): at once, then again as one
  /// moves.
  @override
  Stream<ProjectNumbers?> watchProjectNumbers(ProjectId project) =>
      Stream.multi((listener) {
        if (!countsNumbers) {
          listener
            ..add(null)
            ..close();
          return;
        }
        ProjectNumbers? told;
        void tell() {
          final numbers = numbersOf(project);
          if (numbers != told) listener.add(told = numbers);
        }

        tell();
        final changes = [
          for (final moved in <Stream<Object?>>[
            _changes.stream,
            _decisionChanges.stream,
            _viewChanges.stream,
            _pageChanges.stream,
            _pageViewChanges.stream,
            _workChanges.stream,
            _chatTerminalsChanged.stream,
          ])
            moved.listen((_) => tell()),
        ];
        listener.onCancel = () async {
          for (final change in changes) {
            await change.cancel();
          }
        };
      });

  /// What every watch of a project's kept list waits for, while it's set,
  /// before the server sends it, as from a slow server.
  Future<void>? keptHeld;

  /// Whether [a] and [b] hold the same: their artifacts, and each of
  /// their pages and questions, as this backend replaces one as it moves.
  static bool _sameKept(ProjectKept a, ProjectKept b) {
    if (!listEquals(a.artifacts, b.artifacts) ||
        !listEquals([...a.pages.keys], [...b.pages.keys]) ||
        !listEquals([...a.questions.keys], [...b.questions.keys])) {
      return false;
    }
    for (final MapEntry(:key, :value) in a.pages.entries) {
      final other = b.pages[key]!;
      if (value.page != other.page ||
          value.view != other.view ||
          value.review != other.review ||
          !listEquals(value.questions, other.questions)) {
        return false;
      }
    }
    for (final MapEntry(:key, :value) in a.questions.entries) {
      final other = b.questions[key]!;
      if (value.decision != other.decision || value.view != other.view) {
        return false;
      }
    }
    return true;
  }

  /// Tells each watch of [project]'s kept list what [chatLinks] lists now,
  /// as the server tells a chat's change.
  void tellArtifacts(ProjectId project) => _artifactsTold.add(project);

  /// [link] goes by in [chat] again, as the server reads it from its agent's
  /// record: first among its links, once, removed or not before; and the
  /// chat's row says something came then.
  void linkGoesBy(ChatId chat, ChatLink link) {
    final links = chatLinks[chat] ?? const ChatLinks();
    chatLinks[chat] = ChatLinks(
      artifacts: links.artifacts,
      links: [
        link,
        for (final each in links.links)
          if (each.url != link.url) each,
      ],
    );
    chats = [
      for (final each in _chats)
        each.id == chat ? each.copyWith(latestAt: link.at) : each,
    ];
  }

  /// Writes [text] as [chat]'s draft from another device, as the server
  /// takes it from there: with what else its box holds, [box], or, from an
  /// app from before S748, which knows none of it, with the pictures the
  /// draft had, each in its place while the words before it are the same,
  /// else after them all.
  void writeDraftElsewhere(ChatId chat, String text, {BoxDraft? box}) {
    final had = _drafts[chat];
    _storeDraft(
      chat,
      box ??
          BoxDraft(
            text: text,
            images: [
              for (final image in had?.images ?? const <DraftImage>[])
                DraftImage(
                  id: image.id,
                  name: image.name,
                  at: switch (image.at) {
                    final at?
                        when at <= text.length &&
                            text.startsWith(had!.text.substring(0, at)) =>
                      at,
                    _ => null,
                  },
                ),
            ],
            extra: had?.extra,
          ),
    );
  }

  /// What [chat]'s draft is now, as the server keeps it.
  ChatDraft? draftOf(ChatId chat) => _drafts[chat];

  /// The staging calls that reached it, in order: `stage` and the words,
  /// or `bringBack` or `discard` and the staged message's id.
  final staging = <(String, Object)>[];

  /// Stages [text] as the server does (S118): on top of [chat]'s staged
  /// messages, its id the number of the change, and the draft cleared.
  @override
  Future<ChatDraft> stage(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    String? sendId,
  }) => _once(sendId, () async {
    staging.add(('stage', text));
    return stageElsewhere(
      chat,
      text,
      images: images,
      chips: chips,
      extra: extra,
    );
  });

  /// Brings [chat]'s staged message [staged] back as the server does
  /// (S118): its words the draft, the draft's words, when it holds any,
  /// staged in its place.
  @override
  Future<ChatDraft> bringBack(ChatId chat, int staged) async {
    staging.add(('bringBack', staged));
    return bringBackElsewhere(chat, staged);
  }

  /// Discards [chat]'s staged message [staged] as the server does (S118).
  @override
  Future<ChatDraft> discardStaged(ChatId chat, int staged) async {
    staging.add(('discard', staged));
    return discardElsewhere(chat, staged);
  }

  /// Stages [text] in [chat] from another device, as the server takes it
  /// from there.
  ChatDraft stageElsewhere(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
  }) {
    if (text.trim().isEmpty && images.isEmpty) {
      throw const Refused('nothing to stage: the box holds no words');
    }
    final version = (_drafts[chat]?.version ?? 0) + 1;
    return _storeDraft(
      chat,
      BoxDraft.none,
      staged: [
        StagedMessage(
          id: version,
          text: text,
          at: _clock.now(),
          images: images,
          chips: chips,
          extra: _besideIn(chat, extra),
        ),
        ...?_drafts[chat]?.staged,
      ],
    );
  }

  /// Brings [chat]'s staged message [staged] back on another device, as
  /// the server takes it from there.
  ChatDraft bringBackElsewhere(ChatId chat, int staged) {
    final (taken, left) = _unstaged(chat, staged);
    final draft = _drafts[chat]?.box ?? BoxDraft.none;
    final version = (_drafts[chat]?.version ?? 0) + 1;
    return _storeDraft(
      chat,
      taken.box,
      staged: [
        if (draft.text.trim().isNotEmpty || draft.images.isNotEmpty)
          StagedMessage(
            id: version,
            text: draft.text,
            at: _clock.now(),
            images: draft.images,
            chips: draft.chips,
            extra: draft.extra,
          ),
        ...left,
      ],
    );
  }

  /// Discards [chat]'s staged message [staged] on another device, as the
  /// server takes it from there.
  ChatDraft discardElsewhere(ChatId chat, int staged) => _storeDraft(
    chat,
    _drafts[chat]?.box ?? BoxDraft.none,
    staged: _unstaged(chat, staged).$2,
    // Its words stay as they were typed.
    at: _drafts[chat]?.at,
  );

  /// [chat]'s staged message [staged], and the others in their order;
  /// refused for one it no longer stages, as the server refuses it.
  (StagedMessage, List<StagedMessage>) _unstaged(ChatId chat, int staged) {
    final all = _drafts[chat]?.staged ?? const <StagedMessage>[];
    for (final message in all) {
      if (message.id == staged) {
        return (message, [...all.where((other) => other.id != staged)]);
      }
    }
    throw Refused('chat $chat stages no message $staged');
  }

  /// The last write each device made of each chat's box, each issue's, and each
  /// note's title and words.
  final _lastWrites = LastWrites();

  /// Stores [box] as [chat]'s draft, its staged messages [staged], or
  /// those it has when null, numbered one more than the last change, and
  /// dated [at], else by when it was [typed], unless the one that stands was
  /// typed since ([typedWhen]). The draft that's there from then on.
  ChatDraft _storeDraft(
    ChatId chat,
    BoxDraft box, {
    List<StagedMessage>? staged,
    DateTime? at,
    DraftTyped? typed,
  }) {
    final stands = _drafts[chat];
    if (_lastWrites.isOld(chat.value, typed?.write)) return stands!;
    final when = at ?? typedWhen(clockOf(stands), typed, _clock.now());
    if (when == null) return stands!;
    final draft = ChatDraft.of(
      box.holds ? box : BoxDraft.none,
      version: (_drafts[chat]?.version ?? 0) + 1,
      at: when,
      staged: List.unmodifiable(
        staged ?? _drafts[chat]?.staged ?? const <StagedMessage>[],
      ),
      write: typed?.write,
    );
    _drafts[chat] = draft;
    _writes.add((chat, ThreadChange(draft: draft)));
    return draft;
  }

  /// Takes [text] as Claude does: queued while its agent works, else a new
  /// turn. As the server does, it keeps what is for an agent that isn't up
  /// (SPEC §21): one paused or pausing, which it resumes, one still
  /// starting, until [ready], one stopped on a model its plan leaves out,
  /// with no try of its own, until you pick another (S506, A348), or one an
  /// @ in it names among a coordinator's paused members; and what comes
  /// after a message it keeps waits behind it. Either way, it clears the chat's draft (SPEC §6), unless it
  /// [keepsDraft] (L156). Its [images] are kept as the server keeps them,
  /// and its message carries their ids (S72).
  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) async {
    // A send of an id sent before types nothing, as the server's (S301).
    if (_sentIds.contains(sendId)) return;
    if (chips.isNotEmpty) chipsSent.add((chat, chips));
    // A loop's Stop asks its agent in words, which draw as that stop
    // once its agent stops it (S531), never as your message: marked so in
    // its send's record, which only a send with its id keeps, as the
    // server's (send_once.dart); with none, it goes as any message.
    if (stopsLoop && sendId != null) {
      loopStops.add((chat, text));
      return;
    }
    // Yours that starts with a command its agent's terminal keeps never
    // reaches it, as the server refuses it (shortcuts/p2 A).
    final keeps = _shortcuts[chat];
    final kind = _chats.where((each) => each.id == chat).firstOrNull?.kind;
    final mark = kind == null ? null : described.of(kind).commandMark;
    if (keeps != null && mark != null) {
      final words = text.trimLeft();
      final name = words.startsWith(mark)
          ? RegExp(
              r'^[A-Za-z0-9][\w:.-]*',
            ).stringMatch(words.substring(mark.length))
          : null;
      if (name != null &&
          keeps.keeps(name, alone: text.trim() == '$mark$name')) {
        keptRefused.add((chat, text));
        throw Refused(
          '$name is for ${described.of(kind!).program}\'s terminal',
        );
      }
    }
    sent.add((chat, text));
    if (sendId != null) _sentIds.add(sendId);
    // Another agent that waits takes the chat over with it (A458).
    _moveToNext(chat);
    // The thread has it as its agent got it, each chip in its own form.
    text = _inAgentsForm(chat, text, chips);
    // Your `/goal` or `/loop` to an agent that keeps them comes back as
    // your message of its words, under its goal's line, as the server draws
    // it from its agent's own line (S531).
    final GoalLine? goal;
    (text, goal) = _goalOf(kind, text);
    final kept = _keepImages(chat, images);
    if (!keepsDraft) _storeDraft(chat, BoxDraft.none);
    // Yours is news, typed, queued or held, as the server tells it (L101),
    // and when you last wrote in it (S292).
    final sentAt = _clock.now();
    bool moves(DateTime? at) => !(at?.isAfter(sentAt) ?? false);
    if (_chats.any(
      (each) => each.id == chat && (moves(each.newsAt) || moves(each.wroteAt)),
    )) {
      chats = [
        for (final each in _chats)
          each.id == chat
              ? each.copyWith(
                  newsAt: moves(each.newsAt) ? sentAt : null,
                  wroteAt: moves(each.wroteAt) ? sentAt : null,
                )
              : each,
      ];
    }
    final to = _chats.where((each) => each.id == chat).firstOrNull;
    final named = to == null ? null : _pausedNamedIn(to, text);
    final waiting =
        _threads[chat]?.any(
          (item) => item is YourMessage && item.held && item.notSent == null,
        ) ??
        false;
    if (to != null &&
        (to.toResume ||
            to.pausing ||
            _starting.contains(chat) ||
            _refused(to) ||
            named != null ||
            waiting)) {
      if (sendId != null) fates[sendId] = const SendSaved();
      write(chat, [
        YourMessage(
          id: 'held:${_made++}',
          at: _clock.now(),
          text: text,
          images: kept,
          queued: true,
          held: true,
          heldFor: named?.id,
          sendId: sendId,
          goal: goal,
        ),
      ]);
      if (named != null) {
        woken.add(named.id);
      } else if (to.toResume) {
        woken.add(chat);
      }
      return;
    }
    // Queued behind a turn its agent is at, as its machine tells it.
    final working = _chats.any((each) => each.id == chat && each.atWork);
    final item = working ? 'live:q:${_made++}' : 'm:${_made++}';
    if (sendId != null) fates[sendId] = SendTyped(item);
    write(chat, [
      YourMessage(
        id: item,
        at: _clock.now(),
        text: text,
        images: kept,
        queued: working,
        sendId: sendId,
        goal: goal,
      ),
    ]);
  }

  /// [text], typed to an agent of [kind], as its agent writes it back
  /// (S531): a goal its agent keeps, `/goal <words>`, as its words, the
  /// goal set; a loop, `/loop [interval] <words>`, as its words, the loop
  /// set at that interval; anything else as it is, with no line. A goal's
  /// pause, resume or clear is no goal set.
  (String, GoalLine?) _goalOf(AgentKind? kind, String text) {
    final can = kind == null ? const <AgentCan>{} : described.of(kind).can;
    if (can.contains(AgentCan.goals) &&
        text.startsWith(goalLead) &&
        !const {
          'pause',
          'resume',
          'clear',
        }.contains(text.substring(goalLead.length).trim())) {
      return (
        text.substring(goalLead.length).trim(),
        const GoalLine(step: GoalStep.started),
      );
    }
    if (can.contains(AgentCan.loops) && text.startsWith('/loop ')) {
      final args = text.substring('/loop '.length).trim();
      final every = RegExp(r'^(\d+)([smh])\s+').firstMatch(args);
      final seconds = switch (every) {
        null => null,
        final match =>
          int.parse(match[1]!) *
              switch (match[2]) {
                'h' => 3600,
                'm' => 60,
                _ => 1,
              },
      };
      return (
        every == null ? args : args.substring(every.end),
        GoalLine(step: GoalStep.started, loop: true, everySeconds: seconds),
      );
    }
    return (text, null);
  }

  /// Keeps [images], sent to [chat], as the server keeps them, each by an
  /// id as the server names it, when it came, in UTC, then its own name, as
  /// `20261111T150000.000Z-pasted-1432.png` (S72), and returns their ids,
  /// in order. Each comes a millisecond after the one before, or later
  /// still where the chat holds that name then.
  List<String> _keepImages(ChatId chat, List<YourImage> images) {
    if (images.isEmpty) return const [];
    final now = _clock.now().toUtc();
    var at = DateTime.fromMillisecondsSinceEpoch(
      now.millisecondsSinceEpoch,
      isUtc: true,
    );
    final ids = <String>[];
    for (final image in images) {
      sentImages.add((chat, image));
      while (_images.containsKey((chat, _imageIdOf(at, image.name)))) {
        at = at.add(const Duration(milliseconds: 1));
      }
      final id = _imageIdOf(at, image.name);
      _images[(chat, id)] = boxDrafts.bytesOf(image);
      ids.add(id);
      at = at.add(const Duration(milliseconds: 1));
    }
    return List.unmodifiable(ids);
  }

  /// The id the server keeps an image named [name] by, saved at [at], in
  /// UTC.
  static String _imageIdOf(DateTime at, String name) =>
      '${at.toIso8601String().replaceAll(RegExp('[-:]'), '')}-$name';

  /// The bytes of the image [id] of a message of yours in [chat], as the
  /// server keeps them: one set, or one a send or a launch carried. Each
  /// waits on its way while [holdImages] holds them.
  Future<Uint8List> image(ChatId chat, String id) async {
    if (_heldImages case final held?) {
      final read = Completer<void>();
      held.add(read);
      await read.future;
    }
    return _images[(chat, id)] ??
        (throw StateError('no image $id in chat ${chat.value}'));
  }

  /// The image reads [holdImages] holds, oldest first; null while none is
  /// held.
  List<Completer<void>>? _heldImages;

  /// Holds each image read from now on on its way, as over a slow
  /// connection, until [letImageCome] lets it go on.
  void holdImages() => _heldImages = [];

  /// Lets the oldest image read [holdImages] holds go on. Whether one
  /// waited.
  bool letImageCome() {
    final held = _heldImages;
    if (held == null || held.isEmpty) return false;
    held.removeAt(0).complete();
    return true;
  }

  /// Ends the turn as Claude's Esc does: what was queued goes in as the next
  /// one, which its row says began now, and with nothing queued its agent
  /// rests.
  @override
  Future<void> interrupt(ChatId chat) async {
    interrupted.add(chat);
    await _takesChatAct();
    final next = _queuedIn(chat).isNotEmpty;
    takeQueue(chat);
    chats = [
      for (final each in _chats)
        if (each.id != chat || !each.atWork)
          each
        else if (next)
          each.copyWith(turnSince: _clock.now())
        else
          each.copyWith(
            state: AgentState.idle,
            running: false,
            turnSince: null,
          ),
    ];
  }

  /// What of [chat] waits in its agent's own queue, never what the server
  /// keeps.
  List<YourMessage> _queuedIn(ChatId chat) => [
    for (final item in _threads[chat] ?? const <ThreadItem>[])
      if (item case final YourMessage message
          when message.queued && !message.held)
        message,
  ];

  /// What waits in [chat]'s agent's own queue goes in, as its turn ends:
  /// each message you queued behind that turn, the oldest first, as typed
  /// now, a goal's under its goal's line still (Claude's own queue, not what
  /// the server keeps), as the fake's Esc ends a turn ([interrupt]) and a
  /// demo's turn ends.
  void takeQueue(ChatId chat) {
    final queued = _queuedIn(chat);
    if (queued.isEmpty) return;
    write(
      chat,
      [
        for (final item in queued)
          YourMessage(
            id: 'm:${_made++}',
            at: _clock.now(),
            text: item.text,
            images: item.images,
            goal: item.goal,
          ),
      ],
      gone: [for (final item in queued) item.id],
    );
  }

  /// Pulls back what waits in Claude's queue, as Up does in its box, as the
  /// server does (S57): the queued messages go, pulled back, and their
  /// words come the oldest first, a line apart, with the images they
  /// carried (S72), or null when nothing waits. Claude's queue holds the
  /// replies you wrote in the chat's threads too, so they come with the
  /// chat's, in the order they were sent. What the server keeps until an
  /// agent is up isn't in it, and the pull of an agent whose descriptor
  /// can't ([AgentCan.queuePull]), as Codex's, is refused.
  @override
  Future<PulledMessages?> pullQueue(ChatId chat) async {
    final pulled = await _pulls(chat, [
      null,
      for (final thread in _chatThreads[chat] ?? const <ChatThread>[])
        thread.id,
    ], whole: true);
    return pulled.isEmpty ? null : PulledMessages.of(pulled);
  }

  /// Pulls back, of what waits in Claude's queue, what you queued in [chat]'s
  /// composer, or in the box of its thread [thread], as the server does (S934):
  /// Claude gives its queue whole, so the rest goes back in it, each under a
  /// new id. One from before S934 lacks the call ([lacks]).
  @override
  Future<List<PulledMessage>> pullQueueOf(
    ChatId chat, {
    ChatThreadId? thread,
  }) async {
    const call = 'agents.pullQueueOf';
    if (lacks.contains(call)) throw const ServerLacks(call);
    final pulled = await _pulls(chat, [thread]);
    if (pulled.isNotEmpty) _putsBack(chat);
    return pulled;
  }

  /// What waits in [chat]'s agent's queue goes back in it, each where it stood,
  /// under a new id.
  void _putsBack(ChatId chat) {
    List<YourMessage> again(List<ThreadItem>? items) => [
      for (final item in items ?? const <ThreadItem>[])
        if (item case YourMessage(queued: true, held: false))
          YourMessage(
            id: _againAs(item.id),
            at: item.at,
            text: item.text,
            images: item.images,
            queued: true,
            was: item.id,
            fromAsk: item.fromAsk,
            goal: item.goal,
          ),
    ];
    List<String> stood(List<YourMessage> items) => [
      for (final item in items) ?item.was,
    ];
    final inChat = again(_threads[chat]);
    if (inChat.isNotEmpty) {
      write(chat, inChat, gone: stood(inChat), pulled: stood(inChat));
    }
    for (final thread in _chatThreads[chat] ?? const <ChatThread>[]) {
      final inThread = again(_threadItems[thread.id]);
      if (inThread.isEmpty) continue;
      writeToThread(
        thread.id,
        inThread,
        gone: stood(inThread),
        pulled: stood(inThread),
      );
    }
  }

  /// Pulls back what waits in [chat]'s agent's queue from [boxes], its
  /// composer for null and its threads' boxes; and the [whole] queue, the asks
  /// you sent from elsewhere too.
  Future<List<PulledMessage>> _pulls(
    ChatId chat,
    List<ChatThreadId?> boxes, {
    bool whole = false,
  }) async {
    pulledFrom.add(chat);
    await _takesChatAct();
    if (_chats.where((each) => each.id == chat).firstOrNull?.kind
        case final kind?
        when !described.of(kind).can.contains(AgentCan.queuePull)) {
      throw Refused(
        "${described.of(kind).name}'s queue isn't verified: "
        'Up takes nothing back yet',
      );
    }
    final waiting = [
      for (final box in boxes)
        for (final item
            in (box == null ? _threads[chat] : _threadItems[box]) ??
                const <ThreadItem>[])
          if (item case YourMessage(
            queued: true,
            held: false,
            :final fromAsk,
          ) when whole || !fromAsk)
            item,
    ];
    // Oldest first, and of those sent at the same time, in the order they
    // came into the queue, as Claude pulls it; those a thread held before
    // anything was written, as they stand.
    int cameIn(ThreadItem item) => _enqueued[item.id] ?? -1;
    final queued = [...waiting]
      ..sort(
        (a, b) => switch ((a.at.compareTo(b.at), cameIn(a) - cameIn(b))) {
          (0, 0) => waiting.indexOf(a) - waiting.indexOf(b),
          (0, final order) => order,
          (final by, _) => by,
        },
      );
    if (queued.isEmpty) return const [];
    final ids = [for (final item in queued) item.id];
    for (final box in boxes) {
      _threadItems[box]?.removeWhere((item) => ids.contains(item.id));
    }
    write(chat, const [], gone: ids, pulled: ids);
    // The queue emptied, its answer on its way.
    if (pullsWait.isNotEmpty) await pullsWait.removeAt(0);
    return [
      for (final item in queued)
        PulledMessage(
          id: item.id,
          was: _stoodAs[item.id] ?? const [],
          text: item.text,
          images: item.images,
        ),
    ];
  }

  /// Each id a message put back in the queue stood under before, by its id
  /// now, the oldest first.
  final _stoodAs = <String, List<String>>{};

  /// The new id that the message [id] goes back in the queue under.
  String _againAs(String id) {
    final now = 'live:q:again:${_made++}';
    _stoodAs[now] = [...?_stoodAs[id], id];
    return now;
  }

  /// Takes your answer as the agent does: the Allow? leaves its chat, with
  /// its line saying Allowed or Denied, and an agent stopped at Claude's own
  /// dialog works again.
  @override
  Future<ApprovalEnd?> answer(
    ChatId chat,
    Approval approval, {
    required bool allow,
  }) async {
    answered.add((approval.id, allow));
    await chatActsAfter;
    if (chatActRefusal case final refusal?) throw refusal;
    _answers[approval.id] = allow ? ApprovalEnd.allowed : ApprovalEnd.denied;
    chats = [
      for (final each in _chats)
        if (each.id != chat)
          each
        else
          switch (each.copyWith(
            approvals: [
              for (final asked in each.approvals)
                if (asked.id != approval.id) asked,
            ],
          )) {
            final left
                when approval.kind == ApprovalKind.dialog &&
                    each.stop == AgentStop.ownDialog =>
              left.resumed(),
            final left => left,
          },
    ];
    return null;
  }

  /// Watches [chat]'s terminal as the server's backend does, once [view]
  /// told its first size: its size, then its screen, as [screens] holds it,
  /// then what [printOnTerminal] prints on it, a size from [resizeTerminal],
  /// and its end from [endTerminal], after which it closes. Its size is the
  /// one [terminalSizes] holds, else the narrowest open view's, each view's
  /// sizes kept in [terminalViewSizes], narrow under [readersColumns]; as a
  /// view lets go, the others hear the narrowest still open's.
  /// [dropTerminal] drops it and watches it again, at once: its drop, then
  /// its size and screen anew. What [view] tells drawn lands in
  /// [terminalDrawn], and what it types in [terminalTyped].
  /// [terminalRefusal] fails it as it opens.
  @override
  Stream<TerminalEvent> terminal(ChatId chat, Stream<TerminalViewEvent> view) =>
      _watchTerminal(
        chat,
        view,
        _agentTerminals,
        narrows: true,
        refusal: terminalRefusal,
        onWatch: () => terminalWatches++,
      );

  /// A view's watch of terminal [chat] in [maps], an agent's by its chat or
  /// one of yours by its address, as [terminal] says: narrow under
  /// [readersColumns] when it [narrows], and failed by [refusal] as it
  /// opens. [onWatch] hears each watch and each watch again, and [onOpen]
  /// and [onClose] hear it open and let go.
  Stream<TerminalEvent> _watchTerminal<K>(
    K chat,
    Stream<TerminalViewEvent> view,
    _TerminalMaps<K> maps, {
    required bool narrows,
    Object? refusal,
    TerminalEnded? ended,
    void Function()? onWatch,
    void Function()? onOpen,
    void Function()? onClose,
  }) => Stream.multi((listener) {
    onWatch?.call();
    if (refusal != null) {
      listener
        ..addError(refusal)
        ..closeSync();
      return;
    }
    maps.watching.update(chat, (open) => open + 1, ifAbsent: () => 1);
    onOpen?.call();
    final watch = Object();
    (int, int)? sized;
    // The narrowest open view's size, the shorter of two as wide, as the
    // server's sizer picks it.
    TerminalSized sizeNow() {
      final (cols, rows) =
          maps.sizes[chat] ??
          [
            for (final size in maps.open[chat]?.values ?? <(int, int)>[]) size,
          ].reduce(
            (a, b) => b.$1 < a.$1 || (b.$1 == a.$1 && b.$2 < a.$2) ? b : a,
          );
      return TerminalSized(
        cols: cols,
        rows: rows,
        narrow: narrows && cols < readersColumns,
      );
    }

    void paint() {
      listener.add(sizeNow());
      if (maps.screens[chat] case final screen? when screen.isNotEmpty) {
        listener.add(
          TerminalOutput(utf8.encode(screen.replaceAll('\n', '\r\n'))),
        );
      }
    }

    StreamSubscription<void>? news;
    late final StreamSubscription<TerminalViewEvent> told;
    var open = true;
    // It lets go at once, waiting on nothing: a widget test's clock never
    // runs what a cancel's future waits on.
    void close() {
      if (!open) return;
      open = false;
      maps.watching.update(chat, (open) => open - 1);
      onClose?.call();
      final sizes = maps.open[chat];
      final had = sizes?.remove(watch);
      unawaited(told.cancel());
      unawaited(news?.cancel());
      // Letting go returns it to the narrowest view still open.
      if (had != null &&
          maps.sizes[chat] == null &&
          (sizes?.isNotEmpty ?? false)) {
        maps.news.add((chat, sizeNow()));
      }
    }

    told = view.listen((event) {
      switch (event) {
        case TerminalViewSized(:final cols, :final rows):
          maps.viewSizes.putIfAbsent(chat, () => []).add((cols, rows));
          (maps.open[chat] ??= {})[watch] = (cols, rows);
          final first = sized == null;
          sized = (cols, rows);
          if (first) {
            // The views already open hear it take the narrowest.
            if (maps.sizes[chat] == null && maps.open[chat]!.length > 1) {
              maps.news.add((chat, sizeNow()));
            }
            paint();
            // One whose program ended gives its last screen, then its end.
            if (ended != null) {
              listener
                ..add(ended)
                ..closeSync();
              return close();
            }
            news = maps.news.stream.where((news) => news.$1 == chat).listen((
              news,
            ) {
              switch (news.$2) {
                case final TerminalEnded end:
                  listener
                    ..add(end)
                    ..closeSync();
                  close();
                case final TerminalDropped dropped:
                  onWatch?.call();
                  listener.add(dropped);
                  paint();
                case final event:
                  listener.add(event);
              }
            });
          } else {
            maps.news.add((chat, sizeNow()));
          }
        case TerminalDrawn(:final count):
          maps.drawn[chat] = count;
        case TerminalTyped(:final bytes):
          maps.typed.putIfAbsent(chat, () => []).addAll(bytes);
      }
    });

    listener.onCancel = close;
  });

  /// Prints [text] on [chat]'s terminal, to each view that watches it, as
  /// its program prints it: escapes, colours and all.
  void printOnTerminal(ChatId chat, String text) =>
      _agentTerminals.news.add((chat, TerminalOutput(utf8.encode(text))));

  /// Resizes [chat]'s terminal to [cols] by [rows], and holds it there, as
  /// each view that watches it hears, and as the next one does first.
  void resizeTerminal(ChatId chat, int cols, int rows) {
    terminalSizes[chat] = (cols, rows);
    _agentTerminals.news.add((
      chat,
      TerminalSized(cols: cols, rows: rows, narrow: cols < readersColumns),
    ));
  }

  /// Ends [chat]'s terminal's program: each watch hears its [end], and
  /// closes.
  void endTerminal(ChatId chat, [TerminalEnded end = const TerminalEnded()]) =>
      _agentTerminals.news.add((chat, end));

  /// Drops each watch of [chat]'s terminal, as when the server's connection
  /// goes, and watches it again, as the server's backend does: with none of
  /// its screen in [screens], it's still on its way.
  void dropTerminal(ChatId chat) =>
      _agentTerminals.news.add((chat, const TerminalDropped()));

  /// The terminals of yours, each team's chat's oldest first, as the server
  /// lists them (S378): what [addChatTerminal] and [startChatTerminal] add.
  final _chatTerminals = <ChatTerminal>[];

  /// Told each time a terminal of yours comes, changes or goes.
  final _chatTerminalsChanged = StreamController<void>.broadcast();

  /// The chats a terminal of yours was started from, in order.
  final startedTerminals = <ChatId>[];

  /// The addresses of the terminals of yours a tab's × ended, in order.
  final endedTerminals = <String>[];

  /// What a new terminal of yours is named as it starts, as hc reports a
  /// login shell before it titles itself.
  String startedName = 'bash';

  /// Whether a terminal of yours [startChatTerminal] starts comes to its
  /// list only once [listStarted] lists it, as the server's list can come
  /// after its answer.
  bool listsStartedLater = false;

  /// The terminals started while [listsStartedLater] held them back.
  final _startedUnlisted = <ChatTerminal>[];

  /// Lists each terminal of yours started and held back since the last.
  void listStarted() {
    for (final terminal in _startedUnlisted) {
      addChatTerminal(terminal);
    }
    _startedUnlisted.clear();
  }

  /// What fails each tab's × as the server answers it, as hc out of reach
  /// refuses it; none while null.
  Object? endTerminalRefusal;

  /// The team's chat chat [chat] lists its terminals of yours under: its
  /// coordinator's for a member's, else its own.
  ChatId _teamChatOf(ChatId chat) =>
      _chats.where((each) => each.id == chat).firstOrNull?.coordinator ?? chat;

  /// The terminals of yours as they stand.
  List<ChatTerminal> get chatTerminals => List.unmodifiable(_chatTerminals);

  /// Adds [terminal] after the others, as hc started it.
  void addChatTerminal(ChatTerminal terminal) {
    _chatTerminals.add(terminal);
    _chatTerminalsChanged.add(null);
  }

  /// Puts [terminal] in place of the one at its address, as hc reports it
  /// changed.
  void changeChatTerminal(ChatTerminal terminal) {
    final at = _chatTerminals.indexWhere(
      (each) => each.address == terminal.address,
    );
    _chatTerminals[at] = terminal;
    _chatTerminalsChanged.add(null);
  }

  /// Drops each watch of the terminal of yours at [address], as
  /// [dropTerminal] does an agent's.
  void dropChatTerminal(String address) =>
      _yourTerminals.news.add((address, const TerminalDropped()));

  /// How the shell of each terminal of yours ended, by its address
  /// ([exitChatTerminal]).
  final _yourEnds = <String, TerminalEnded>{};

  /// Ends the shell of the terminal of yours at [address] at [at], as its
  /// own `exit` does, or, [restarted], as its PC's restart does, which
  /// leaves no screen of it: it stays listed, ended, and each view hears its
  /// end, as each opened since does after its last screen.
  void exitChatTerminal(
    String address, {
    required DateTime at,
    bool restarted = false,
  }) {
    final end = _yourEnds[address] = TerminalEnded(restarted: restarted);
    if (restarted) yourScreens.remove(address);
    final was = _chatTerminals.firstWhere((each) => each.address == address);
    changeChatTerminal(
      ChatTerminal(
        address: address,
        chat: was.chat,
        name: was.name,
        running: false,
        startedAt: was.startedAt,
        endedAt: at,
        printedAt: was.printedAt,
        unseen: was.unseen,
      ),
    );
    _yourTerminals.news.add((address, end));
  }

  /// Prints [text] on the terminal of yours at [address], to each view that
  /// watches it, as [printOnTerminal] does, now as its list says when it
  /// last printed; with no view open on it, it printed unseen, as its dots
  /// say.
  void printOnChatTerminal(String address, String text) {
    _yourTerminals.news.add((address, TerminalOutput(utf8.encode(text))));
    _keepChatTerminal(
      address,
      unseen: (watchingYours[address] ?? 0) > 0 ? null : true,
      printedAt: _clock.now(),
    );
  }

  /// Marks the terminal of yours at [address] seen, or [unseen].
  void _seeChatTerminal(String address, {bool unseen = false}) =>
      _keepChatTerminal(address, unseen: unseen);

  /// Keeps the terminal of yours at [address] [unseen] or seen, and as
  /// printed last at [printedAt]; what's null stays as it was, and a
  /// terminal kept as it was tells nothing.
  void _keepChatTerminal(String address, {bool? unseen, DateTime? printedAt}) {
    final at = _chatTerminals.indexWhere((each) => each.address == address);
    if (at < 0) return;
    final was = _chatTerminals[at];
    if ((unseen ?? was.unseen) == was.unseen &&
        (printedAt ?? was.printedAt) == was.printedAt) {
      return;
    }
    _chatTerminals[at] = ChatTerminal(
      address: was.address,
      chat: was.chat,
      name: was.name,
      startedAt: was.startedAt,
      running: was.running,
      endedAt: was.endedAt,
      printing: was.printing,
      printedAt: printedAt ?? was.printedAt,
      unseen: unseen ?? was.unseen,
    );
    _chatTerminalsChanged.add(null);
  }

  /// Lists chat [chat]'s terminals of yours, its team's chat's, now and as
  /// each comes, changes or goes.
  @override
  Stream<List<ChatTerminal>> watchChatTerminals(ChatId chat) =>
      Stream.multi((listener) {
        List<ChatTerminal> listed() {
          final team = _teamChatOf(chat);
          return List.unmodifiable(
            _chatTerminals.where((each) => each.chat == team),
          );
        }

        listener.add(listed());
        final changes = _chatTerminalsChanged.stream.listen(
          (_) => listener.add(listed()),
        );
        listener.onCancel = changes.cancel;
      });

  /// What the next watches of a project's terminals wait for before
  /// their first list, one each in turn, as the server's first read is
  /// waited for; none once it's spent.
  final projectTerminalsWait = <Future<void>>[];

  /// Each watch of a project's terminals, by the project, in order.
  final projectTerminalsWatched = <ProjectId>[];

  /// The projects whose terminals something follows now, one each watch.
  final projectTerminalsFollowed = <ProjectId>[];

  /// What every watch of a project's terminals fails with, while it's set,
  /// as a server that can't list them.
  Object? projectTerminalsFailure;

  /// Lists project [project]'s terminals of yours, every chat's of it, as
  /// the server lists them (S378): each one whose team's chat is the
  /// project's, oldest first; now, once [projectTerminalsWait]'s next wait
  /// ends, and as each comes, changes or goes. While
  /// [projectTerminalsFailure] is set, it fails with it instead.
  @override
  Stream<List<ChatTerminal>> watchProjectTerminals(ProjectId project) =>
      Stream.multi((listener) {
        projectTerminalsWatched.add(project);
        projectTerminalsFollowed.add(project);
        List<ChatTerminal> listed() => List.unmodifiable([
          for (final each in _chatTerminals)
            if (_chats.where((chat) => chat.id == each.chat).firstOrNull
                case final chat? when chat.projectId == project)
              each,
        ]);

        StreamSubscription<void>? changes;
        var cancelled = false;
        listener.onCancel = () {
          cancelled = true;
          projectTerminalsFollowed.remove(project);
          return changes?.cancel();
        };
        void start() {
          if (cancelled) return;
          if (projectTerminalsFailure case final failure?) {
            listener.addError(failure);
            return;
          }
          listener.add(listed());
          changes = _chatTerminalsChanged.stream.listen(
            (_) => listener.add(listed()),
          );
        }

        if (projectTerminalsWait.isEmpty) return start();
        unawaited(projectTerminalsWait.removeAt(0).then((_) => start()));
      });

  /// Where each chat's subagents are, as they were last told
  /// ([tellSubagents]).
  final _subagents = <ChatId, SubagentsNow>{};
  final _subagentsMoved = StreamController<ChatId>.broadcast();

  /// How many views watch where each chat's subagents are now.
  final watchingSubagents = <ChatId, int>{};

  /// Tells that [chat]'s subagents are [at] now, by their ids, and how those
  /// that [ended] did, by the calls that started them.
  void tellSubagents(
    ChatId chat,
    Map<String, SubagentAt> at, {
    Map<String, CallRun> ended = const {},
  }) {
    _subagents[chat] = (
      at: Map.unmodifiable(at),
      ended: Map.unmodifiable(ended),
    );
    _subagentsMoved.add(chat);
  }

  @override
  Stream<SubagentsNow> watchSubagents(ChatId chat) => Stream.multi((listener) {
    watchingSubagents.update(chat, (n) => n + 1, ifAbsent: () => 1);
    void tell() => switch (_subagents[chat]) {
      final now? => listener.add(now),
      null => null,
    };

    tell();
    final moves = _subagentsMoved.stream
        .where((moved) => moved == chat)
        .listen((_) => tell());
    listener.onCancel = () {
      watchingSubagents.update(chat, (n) => n - 1);
      return moves.cancel();
    };
  });

  /// What each chat is on, on GitHub; none for a chat on nothing ([tellOn]).
  final _on = <ChatId, ChatOn>{};
  final _onMoved = StreamController<ChatId>.broadcast();

  /// How many watch what each chat is on now.
  final watchingOn = <ChatId, int>{};

  /// What was taken off what a chat is on, in order ([unlink]).
  final unlinked = <(ChatId, String, int)>[];

  /// Has chat [chat] be on [on], and tells who watches it.
  void tellOn(ChatId chat, ChatOn on) {
    _on[chat] = on;
    _onMoved.add(chat);
  }

  @override
  Stream<ChatOn> watchOn(ChatId chat) => Stream.multi((listener) {
    watchingOn.update(chat, (n) => n + 1, ifAbsent: () => 1);
    void tell() => listener.add(_on[chat] ?? ChatOn.nothing);

    tell();
    final moves = _onMoved.stream
        .where((moved) => moved == chat)
        .listen((_) => tell());
    listener.onCancel = () {
      watchingOn.update(chat, (n) => n - 1);
      return moves.cancel();
    };
  });

  @override
  Future<void> unlink(ChatId chat, String repository, int number) async {
    unlinked.add((chat, repository, number));
    final on = _on[chat];
    if (on == null) return;
    bool isIt(String its, int numbered) =>
        its == repository && numbered == number;
    tellOn(
      chat,
      ChatOn(
        pulls: [
          for (final pull in on.pulls)
            if (!(pull.linked && isIt(pull.repository, pull.number))) pull,
        ],
        issues: [
          for (final issue in on.issues)
            if (!(issue.linked && isIt(issue.repository, issue.number))) issue,
        ],
      ),
    );
  }

  /// The runs of the chats' subagents, each as it stands: what it says of itself
  /// and its items, the oldest first ([tellRun], [sayInRun]).
  final _runs = <RunOf, ({SubagentRun run, List<ThreadItem> items})>{};
  final _runsMoved = StreamController<(RunOf, SubagentRunChange)>.broadcast();

  /// How many views have each run open now.
  final watchingRuns = <RunOf, int>{};

  /// What the next read of a run's older page waits for, or fails with as that
  /// ends, one each in turn; none once it's spent.
  final runPagesWait = <Future<void>>[];

  /// Sets what [run] says of itself, one of [chat]'s subagents', and tells who
  /// has it open; a new one holds [items].
  void tellRun(ChatId chat, SubagentRun run, {List<ThreadItem>? items}) {
    final of = (chat: chat, id: run.subagent.id);
    _runs[of] = (run: run, items: items ?? _runs[of]?.items ?? const []);
    _runsMoved.add((of, SubagentRunTold(run)));
  }

  /// Brings [items] in the run [id] of [chat]'s, each in the place of what it
  /// was, or at the run's foot, and tells who has it open.
  void sayInRun(ChatId chat, String id, List<ThreadItem> items) {
    final of = (chat: chat, id: id);
    final (:run, items: was) = _runs[of]!;
    final came = {for (final item in items) item.id: item};
    _runs[of] = (
      run: run,
      items: [
        for (final item in was) came.remove(item.id) ?? item,
        ...came.values,
      ],
    );
    _runsMoved.add((of, SubagentRunMoved(ThreadChange(items: items))));
  }

  /// Drops what watches the run [id] of [chat]'s and brings it again whole, as
  /// after a lost connection, with [missed], which came meanwhile, in it.
  void reopenRun(ChatId chat, String id, {List<ThreadItem> missed = const []}) {
    final of = (chat: chat, id: id);
    final (:run, :items) = _runs[of]!;
    _runs[of] = (run: run, items: [...items, ...missed]);
    for (final change in _runAsItStands(of, run)) {
      _runsMoved.add((of, change));
    }
  }

  /// What the server tells of [run] as it opens, and as it goes on: what it says
  /// of itself, then its newest page, but for one that can't be read, with nothing
  /// of it here.
  List<SubagentRunChange> _runAsItStands(RunOf of, SubagentRun run) {
    final page = _runPage(of);
    return [
      SubagentRunTold(run),
      if (!run.unreadable || page.items.isNotEmpty) SubagentRunPage(page),
    ];
  }

  ThreadPage _runPage(RunOf of, {String? before}) {
    final items = _runs[of]?.items ?? const <ThreadItem>[];
    final end = before == null ? items.length : int.parse(before);
    final start = math.max(0, end - pageSize);
    return ThreadPage(
      items: List.unmodifiable(items.sublist(start, end)),
      before: start == 0 ? null : '$start',
    );
  }

  /// One it was never told of is one its agent's program let go.
  @override
  Stream<SubagentRunChange> watchSubagentRun(ChatId chat, String id) =>
      Stream.multi((listener) {
        final of = (chat: chat, id: id);
        watchingRuns.update(of, (views) => views + 1, ifAbsent: () => 1);
        final run =
            _runs[of]?.run ??
            SubagentRun(Subagent(id: id), record: RunRecord.gone);
        _runAsItStands(of, run).forEach(listener.add);
        final moves = _runsMoved.stream
            .where((moved) => moved.$1 == of)
            .listen((moved) => listener.add(moved.$2));
        listener.onCancel = () {
          watchingRuns.update(of, (views) => views - 1);
          return moves.cancel();
        };
      });

  @override
  Future<ThreadPage> subagentRunPage(
    ChatId chat,
    String id,
    String before,
  ) async {
    if (runPagesWait.isNotEmpty) await runPagesWait.removeAt(0);
    return _runPage((chat: chat, id: id), before: before);
  }

  /// The commands the chats' agents left running, each as its view has it
  /// ([tellCommandRun]).
  final _commandRuns = <RunOf, CommandRun>{};
  final _commandRunsMoved = StreamController<RunOf>.broadcast();

  /// How much of what a command printed the server gives, the end of it.
  static const printedGiven = 64 * 1024;

  /// Sets what [chat]'s [command] is now, with all it printed, and tells who has it
  /// open, as the server does: with the end of that alone, from a line's start, and
  /// the byte it begins at.
  void tellCommandRun(ChatId chat, CommandRun command) {
    final of = (chat: chat, id: command.of.id);
    final all = utf8.encode(command.printed);
    final over = all.length - printedGiven;
    final from = over <= 0 ? 0 : all.indexOf(0x0a, over - 1) + 1;
    _commandRuns[of] = CommandRun(
      command.of,
      command: command.command,
      printed: utf8.decode(all.sublist(from)),
      from: from,
      end: command.end,
      record: command.record,
    );
    _commandRunsMoved.add(of);
  }

  /// What a watch of a command's run waits for before it tells anything, as from
  /// a slow server; one that fails fails the watch.
  Future<void>? commandRunWaits;

  /// One it was never told of is one its agent's program let go.
  @override
  Stream<CommandRun> watchCommandRun(ChatId chat, String id) =>
      Stream.multi((listener) async {
        if (commandRunWaits case final waits?) {
          try {
            await waits;
          } on Object catch (error) {
            listener.addError(error);
            return;
          }
          if (!listener.hasListener) return;
        }
        final of = (chat: chat, id: id);
        void tell() => listener.add(
          _commandRuns[of] ??
              CommandRun(BackgroundCommand(id: id), record: RunRecord.gone),
        );

        tell();
        final moves = _commandRunsMoved.stream
            .where((moved) => moved == of)
            .listen((_) => tell());
        listener.onCancel = moves.cancel;
      });

  /// Every chat's routines, in the order they were set (S682).
  final List<Routine> _routines;
  final _routinesChanged = StreamController<void>.broadcast();

  /// The routines deleted, each with where it stood, for Undo.
  final _deletedRoutines = <RoutineId, (int, Routine)>{};

  /// The next run each routine turned on is given, as the server works it
  /// out from its times; one not named has the run it had as it went off.
  final routineNextRuns = <RoutineId, DateTime>{};

  /// What the next calls of a routine's switch, Delete or Undo wait for,
  /// one each in turn, before the server takes them.
  final routineWaits = <Future<void>>[];

  /// What a routine's switch, Delete and Undo fail with, while it's set.
  Object? routineRefusal;

  /// What every watch of a project's routines waits for, while it's set,
  /// before the server sends them, as from a slow server; one that fails ends
  /// the watch with its error, as a server that can't read them does.
  Future<void>? routinesHeld;

  /// Lists project [project]'s routines, or with none those of the chats in
  /// none, an archived chat's left out, now and as each changes.
  @override
  Stream<List<Routine>> watchRoutines(ProjectId? project) =>
      switch (routinesHeld) {
        null => _routinesOf(project),
        final held => Stream.fromFuture(
          held,
        ).asyncExpand((_) => _routinesOf(project)),
      };

  Stream<List<Routine>> _routinesOf(ProjectId? project) =>
      Stream.multi((listener) {
        List<Routine> listed() => List.unmodifiable([
          for (final each in _routines)
            if (_chats.where((chat) => chat.id == each.chat).firstOrNull
                case final chat?
                when chat.projectId == project && !chat.archived)
              each,
        ]);

        listener.add(listed());
        final changes = _routinesChanged.stream.listen(
          (_) => listener.add(listed()),
        );
        listener.onCancel = changes.cancel;
      });

  /// What the next watches of the routines that go with a chat wait for,
  /// one each in turn, before the server tells them.
  final routinesWithWait = <Future<void>>[];

  /// Whether the server says which routines go with a chat, or is one from
  /// before S745, which can't.
  var tellsRoutinesWith = true;

  /// Lists the routines of chat [chat] and of its members, an archived
  /// chat's among them, now and as each changes.
  @override
  Stream<List<Routine>?> watchRoutinesWith(ChatId chat) => Stream.multi((
    listener,
  ) {
    List<Routine>? listed() => tellsRoutinesWith
        ? List.unmodifiable([
            for (final each in _routines)
              if (_chats.any(
                (row) =>
                    row.id == each.chat &&
                    (row.id == chat || row.coordinator == chat),
              ))
                each,
          ])
        : null;

    StreamSubscription<void>? changes;
    var cancelled = false;
    listener.onCancel = () {
      cancelled = true;
      return changes?.cancel();
    };
    void start() {
      if (cancelled) return;
      listener.add(listed());
      changes = _routinesChanged.stream.listen((_) => listener.add(listed()));
    }

    if (routinesWithWait.isEmpty) return start();
    unawaited(routinesWithWait.removeAt(0).then((_) => start()));
  });

  /// Sets [routine] as its agent does: in its own place, or last when it's
  /// new, its chat's row saying it has one.
  void tellRoutine(Routine routine) {
    final at = _routines.indexWhere((each) => each.id == routine.id);
    at < 0 ? _routines.add(routine) : _routines[at] = routine;
    _routinesMoved();
  }

  /// Takes the routine [routine] away, as its agent drops it.
  void dropRoutine(RoutineId routine) {
    _routines.removeWhere((each) => each.id == routine);
    _routinesMoved();
  }

  /// The routines changed: whoever watches them hears it, and each chat's
  /// row says whether it has one.
  void _routinesMoved() {
    _routinesChanged.add(null);
    final rows = _withThreads(_chats, _chatThreads, _routines);
    final same = [
      for (var i = 0; i < rows.length; i++) identical(rows[i], _chats[i]),
    ].every((same) => same);
    if (same) return;
    _chats = rows;
    _tellRows();
  }

  Future<void> _takesRoutineCall() async {
    if (routineWaits.isNotEmpty) await routineWaits.removeAt(0);
    if (routineRefusal case final refusal?) throw refusal;
  }

  @override
  Future<void> setRoutineActive(
    RoutineId routine, {
    required bool active,
  }) async {
    await _takesRoutineCall();
    final was = _routines.firstWhere((each) => each.id == routine);
    if (was.nextAt case final next?) {
      routineNextRuns.putIfAbsent(routine, () => next);
    }
    tellRoutine(
      Routine(
        id: was.id,
        chat: was.chat,
        name: was.name,
        instructions: was.instructions,
        runs: was.runs,
        nextAt: active ? routineNextRuns[routine] : null,
        active: active,
        startsFresh: was.startsFresh,
        times: was.times,
        clockOffset: was.clockOffset,
      ),
    );
  }

  @override
  Future<void> deleteRoutine(RoutineId routine) async {
    await _takesRoutineCall();
    final at = _routines.indexWhere((each) => each.id == routine);
    if (at < 0) return;
    _deletedRoutines[routine] = (at, _routines[at]);
    dropRoutine(routine);
  }

  @override
  Future<void> undeleteRoutine(RoutineId routine) async {
    await _takesRoutineCall();
    final (at, back) = _deletedRoutines.remove(routine)!;
    _routines.insert(math.min(at, _routines.length), back);
    _routinesMoved();
  }

  /// Starts a terminal of yours for chat [chat]'s team, named
  /// [startedName], at the next address, its screen empty, started now.
  @override
  Future<ChatTerminal> startChatTerminal(ChatId chat) async {
    startedTerminals.add(chat);
    await _takesChatAct();
    final terminal = ChatTerminal(
      address: 't${++_made}',
      chat: _teamChatOf(chat),
      name: startedName,
      startedAt: _clock.now(),
    );
    if (listsStartedLater) {
      _startedUnlisted.add(terminal);
    } else {
      addChatTerminal(terminal);
    }
    return terminal;
  }

  /// Watches the terminal of yours at [address] as [terminal] watches an
  /// agent's, never narrow; opening and closing a view marks it seen.
  @override
  Stream<TerminalEvent> chatTerminal(
    String address,
    Stream<TerminalViewEvent> view,
  ) => _watchTerminal(
    address,
    view,
    _yourTerminals,
    narrows: false,
    ended:
        _chatTerminals.any((each) => each.address == address && !each.running)
        ? _yourEnds[address] ?? const TerminalEnded()
        : null,
    onOpen: () => _seeChatTerminal(address),
    onClose: () => _seeChatTerminal(address),
  );

  /// Ends the terminal of yours at [address]: each view hears its end, and
  /// it goes from its list. [endTerminalRefusal] fails it instead.
  @override
  Future<void> endChatTerminal(String address) async {
    if (endTerminalRefusal case final refusal?) throw refusal;
    endedTerminals.add(address);
    _yourTerminals.news.add((address, const TerminalEnded()));
    _chatTerminals.removeWhere((each) => each.address == address);
    _chatTerminalsChanged.add(null);
  }

  /// Starts a chat as the server does: its row says New chat until the agent
  /// names it, and your task is its first message, which the server keeps
  /// until the agent is ready, at its first idle, which [ready] brings (SPEC
  /// §8.3, §21), with its [images] kept as [send] keeps them. Its stream
  /// starts with its draft, empty (SPEC §6).
  @override
  Future<ChatId> launch({
    required AgentKind kind,
    required String folder,
    required String task,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<YourImage> images = const [],
    String? name,
    List<MessageChip> chips = const [],
    String? sendId,
  }) => _launchedFrom(
    sendId,
    _once(
      sendId,
      () => _launch(
        kind: kind,
        folder: folder,
        task: task,
        seed: seed,
        role: role,
        model: model,
        effort: effort,
        images: images,
        name: name,
        chips: chips,
        sendId: _carried(sendId),
      ),
    ),
  );

  /// [launching], the start of a chat under [sendId]: its new chat's box
  /// empties as it takes it, and is its chat's own from then on (S748).
  Future<ChatId> _launchedFrom(String? sendId, Future<ChatId> launching) async {
    final chat = await launching;
    if (sendId != null) {
      final box = DraftPlace.newChat(sendId);
      _startedFrom[box] = chat;
      boxDrafts.emptied(box, sendId);
    }
    return chat;
  }

  /// [launch], once for its id (S629): its chat's row carries [sendId].
  Future<ChatId> _launch({
    required AgentKind kind,
    required String folder,
    required String task,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<YourImage> images = const [],
    String? name,
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    await launchesAfter;
    if (launchRefusal case final reason?) throw Refused(reason);
    // No project's own folder, or one in it, is in no project, as the
    // server places it (S353).
    final noProject =
        folder == noProjectFolder || folder.startsWith('$noProjectFolder/');
    if (!noProject &&
        !folders.contains(folder) &&
        !_chats.any((c) => c.folder == folder) &&
        !_projects.any((p) => p.folder == folder)) {
      throw Refused('no folder at $folder');
    }
    if (role != null && !roleFiles.any((file) => file.name == role)) {
      throw Refused('no role $role');
    }
    launched.add((kind, folder, task, seed, role));
    launchedOn.add((model, effort));
    final file = roleFiles.where((file) => file.name == role).firstOrNull;
    // What you picked, else what its role names for its agent, else its
    // agent's own, each apart and by its name; nothing known of a model or
    // an effort leaves the row naming none.
    final lists = models.where((each) => each.agent == kind).firstOrNull;
    final named = file?.agent == kind ? file : null;
    final runsOn = switch ((
      model ?? named?.model ?? lists?.own?.model,
      effort ?? named?.effort ?? lists?.own?.effort,
    )) {
      (final model?, final effort?) => RunsOn(model, effort),
      _ => null,
    };
    final id = _nextChat();
    final now = _clock.now();
    final project = noProject ? null : _projectFor(folder);
    if (name != null) _yours[id] = name;
    chats = [
      ..._chats,
      Chat(
        id: id,
        // Yours, as the server keeps it (L178), else New chat until titled.
        name: name ?? 'New chat',
        titled: name != null,
        project: project?.name ?? '',
        projectId: project?.id,
        palette: project?.palette ?? ProjectPalette.noProject,
        // No project's own makes it a folder of its own, by its number.
        folder: folder == noProjectFolder ? '$folder/${id.value}' : folder,
        state: launchesAtRest ? AgentState.idle : AgentState.working,
        machineAtWork: launchesAtRest ? false : null,
        machineTurnOpen: launchesAtRest ? false : null,
        latest: task,
        latestAt: now,
        // Made, as the server tells it (S89), and with your first message
        // when its task is one (S292).
        newsAt: now,
        wroteAt: task.isNotEmpty || images.isNotEmpty ? now : null,
        seed: seed,
        sendId: sendId,
        kind: kind,
        role: role,
        runsOn: runsOn,
      ),
    ];
    _starting.add(id);
    if (chips.isNotEmpty) chipsSent.add((id, chips));
    // Its draft, never written to: empty, numbered 0.
    _drafts[id] = const ChatDraft(text: '', version: 0);
    // Held for its first ready, a `/goal` or a `/loop` as the server holds
    // it, as its agent's copy will read (A375).
    final (first, goal) = _goalOf(kind, _inAgentsForm(id, task, chips));
    write(id, [
      YourMessage(
        id: 'held:${_made++}',
        at: now,
        text: first,
        images: _keepImages(id, images),
        queued: true,
        held: true,
        goal: goal,
      ),
    ]);
    return id;
  }

  /// Brings [chat]'s new agent to its first idle, as hc's first report does
  /// (SPEC §8.3): its terminal joins its row, and what waited for it goes
  /// in, its first message first.
  void ready(ChatId chat) {
    _starting.remove(chat);
    chats = [
      for (final each in _chats)
        each.id == chat
            ? each.copyWith(
                state: AgentState.idle,
                agentId: each.agentId ?? 'started:${chat.value}',
              )
            : each,
    ];
    _drain(at: _clock.now());
  }

  /// Gives each agent what waits for it, as the server types it once that
  /// agent is ready (SPEC §21, *What waits goes in first, once*): each
  /// thread's kept messages, in the order they came, up to the first whose
  /// agent isn't ready, its own chat's or the paused member an @ in it
  /// named too. They go in as sent.
  void _drain({required DateTime at}) {
    for (final MapEntry(key: to, value: items) in _threads.entries.toList()) {
      final going = <YourMessage>[];
      for (final item in items) {
        if (item case YourMessage(held: true, notSent: null, :final heldFor)) {
          if (!_isReady(to) || (heldFor != null && !_isReady(heldFor))) break;
          going.add(item);
        }
      }
      if (going.isEmpty) continue;
      write(
        to,
        [
          for (final item in going)
            YourMessage(
              id: 'm:${_made++}',
              at: at,
              text: item.text,
              images: item.images,
              goal: item.goal,
            ),
        ],
        gone: [for (final item in going) item.id],
      );
    }
  }

  /// Whether [chat]'s agent is ready to take what waits for it: at its
  /// terminal, neither pausing nor paused, nor stopped on a model its plan
  /// leaves out ([_refused]).
  bool _isReady(ChatId chat) =>
      !_starting.contains(chat) &&
      _chats.any(
        (each) =>
            each.id == chat &&
            each.agentId != null &&
            !each.pausing &&
            !each.paused &&
            !_refused(each),
      );

  /// Whether [chat]'s interruption is a model its plan leaves out, which
  /// holds what you send it, with no try of its own, until you pick
  /// another (S506, A348).
  static bool _refused(Chat chat) =>
      chat.interruption?.cause == InterruptionCause.notInPlan;

  /// The chats launched here whose agents haven't reached their first idle,
  /// which [ready] brings: what comes for them waits, their first message
  /// or not (SPEC §8.3).
  final _starting = <ChatId>{};

  /// What every read of the roles fails with, while it's set, as a server
  /// that can't read them.
  Object? rolesFailure;

  /// What the next listings of the roles wait for, one each in turn, each
  /// listed as it was when asked; none once it's spent.
  final rolesWait = <Future<void>>[];

  @override
  Future<List<Role>> roles({ProjectId? project}) async {
    if (rolesFailure case final failure?) throw failure;
    final own = project == null
        ? const <Role>[]
        : projectRoles[project] ?? const <Role>[];
    final names = {for (final role in own) role.name};
    final listed = project == null
        ? List<Role>.unmodifiable(roleFiles)
        : List<Role>.unmodifiable(
            [
              ...own,
              for (final role in roleFiles)
                role.copyWith(replaced: names.contains(role.name)),
            ]..sort((a, b) => a.name.compareTo(b.name)),
          );
    if (rolesWait.isNotEmpty) await rolesWait.removeAt(0);
    return listed;
  }

  /// The watches of the roles' and the team templates' files ([watchRoles]).
  final _roleWatches = <StreamController<void>>{};

  /// When each file of a role or a team template was last written, by its
  /// path; none for one as it came.
  final _writtenAt = <String, DateTime>{};

  @override
  Stream<void> watchRoles({ProjectId? project}) {
    late final StreamController<void> watch;
    watch = StreamController(
      onListen: () => watch.add(null),
      onCancel: () => _roleWatches.remove(watch),
    );
    _roleWatches.add(watch);
    return watch.stream;
  }

  /// The file at [path] was written, or [gone]: who watches them hears it, as
  /// from the server's watch of their folders.
  void _wrote(String? path, {bool gone = false}) {
    if (path != null) {
      gone ? _writtenAt.remove(path) : _writtenAt[path] = _clock.now();
    }
    for (final watch in _roleWatches) {
      watch.add(null);
    }
  }

  /// Has an agent write [file], in [project] for the project's own, with no
  /// word to the app but the watch of its file (A569).
  void agentWritesRole(RoleFile file, {ProjectId? project}) =>
      _keepRole(file, project);

  /// Has an agent write [team]'s file, as [agentWritesRole] a role's.
  void agentWritesTeam(TeamTemplate team, {ProjectId? project}) =>
      _keepTeam(team, project);

  /// Has an agent delete role [name]'s file, of [project]'s own or yours.
  void agentDeletesRole(
    String name,
    TemplatePlace place, {
    ProjectId? project,
  }) {
    final file = _roleFileNow(name, place, project);
    _setRoles(place, project, [
      for (final role in _rolesIn(place, project))
        if (role.name != name) role,
    ]);
    _bodies.remove(file.role.path);
    _wrote(file.role.path, gone: true);
  }

  /// Has an agent delete team template [name]'s file, as [agentDeletesRole]
  /// a role's.
  void agentDeletesTeam(
    String name,
    TemplatePlace place, {
    ProjectId? project,
  }) {
    final teams = _teamsIn(place, project);
    final team = teams.firstWhere((team) => team.name == name);
    teams.remove(team);
    _wrote(team.path, gone: true);
  }

  /// What tells what [file] holds from what else it may, as the server's
  /// digest of its text does.
  static String _versionOf(TemplateFile file) => switch (file) {
    RoleFile(:final role, :final body) => [
      role.agent.name,
      role.model,
      role.effort,
      role.lane,
      role.reviewer,
      role.startsFresh?.name,
      body,
    ].join('\n'),
    TeamTemplate(:final coordinator, :final members, :final about) => [
      coordinator,
      ...members,
      about,
    ].join('\n'),
  };

  /// Refuses a save of what was read as [version] over what [there] holds
  /// now, none for no file, once that's something else, as the server does
  /// (A569).
  static void _refuseChanged(
    String what,
    String? version,
    TemplateFile? there,
  ) {
    if (version == null) return;
    if (version != (there == null ? TemplateFile.none : _versionOf(there))) {
      throw FileChanged('$what changed since it was read');
    }
  }

  /// Where [place]'s [what], `roles` or `teams`, are kept: [project]'s
  /// repository's, or Ruddr's folder.
  String _folderOf(TemplatePlace place, ProjectId? project, String what) =>
      switch (place) {
        TemplatePlace.project =>
          '${_projects.firstWhere((each) => each.id == project).folder}'
              '/.agents/$what',
        TemplatePlace.yours => '$ruddrFolder/$what',
      };

  /// [place]'s roles, [project]'s own or yours, as kept.
  List<Role> _rolesIn(TemplatePlace place, ProjectId? project) =>
      switch (place) {
        TemplatePlace.project => projectRoles.putIfAbsent(project!, () => []),
        TemplatePlace.yours => roleFiles,
      };

  @override
  Future<RoleFile> roleFile(
    String name,
    TemplatePlace place, {
    ProjectId? project,
  }) async {
    final file = _roleFileNow(name, place, project);
    if (roleFilesWait.isNotEmpty) await roleFilesWait.removeAt(0);
    return file;
  }

  /// [place]'s role [name], [project]'s own or yours, and its file, as kept
  /// now.
  RoleFile _roleFileNow(String name, TemplatePlace place, ProjectId? project) {
    final role =
        _rolesIn(
          place,
          project,
        ).where((each) => each.name == name).firstOrNull ??
        (throw StateError('no role $name of ${place.name}'));
    return _asRead(RoleFile(role: role, body: _bodies[role.path] ?? ''));
  }

  /// [file] with which reading it is, and when it was written.
  RoleFile _asRead(RoleFile file) => file.copyWith(
    version: _versionOf(file),
    changedAt: _writtenAt[file.role.path],
  );

  /// [team] with which reading it is, and when it was written.
  TeamTemplate _teamAsRead(TeamTemplate team) => team.copyWith(
    version: _versionOf(team),
    changedAt: _writtenAt[team.path],
  );

  @override
  Future<RoleFile> saveRole(RoleFile file, {ProjectId? project}) async {
    rolesSaved.add((file, project));
    await _waitFirst(roleSavesWait);
    final role = file.role;
    final there = _rolesIn(
      role.placed,
      project,
    ).any((each) => each.name == role.name);
    _refuseChanged(
      'role ${role.name}',
      file.version,
      there ? _roleFileNow(role.name, role.placed, project) : null,
    );
    return _keepRole(file, project);
  }

  /// Keeps [file] where its role's place says, in its file's path there, its
  /// body trimmed as the server trims it.
  RoleFile _keepRole(RoleFile file, ProjectId? project) {
    final place = file.role.placed;
    final role = file.role.copyWith(
      place: place,
      path: '${_folderOf(place, project, 'roles')}/${file.role.name}.md',
      replaced: false,
    );
    final roles = [..._rolesIn(place, project)];
    final at = roles.indexWhere((each) => each.name == role.name);
    if (at < 0) {
      roles.add(role);
    } else {
      roles[at] = role;
    }
    _setRoles(place, project, roles);
    final body = _bodies[role.path!] = file.body.trim();
    _wrote(role.path);
    return _asRead(RoleFile(role: role, body: body));
  }

  void _setRoles(TemplatePlace place, ProjectId? project, List<Role> roles) {
    switch (place) {
      case TemplatePlace.project:
        projectRoles[project!] = roles;
      case TemplatePlace.yours:
        roleFiles = roles;
    }
  }

  @override
  Future<RoleFile> moveRole(
    String name, {
    required TemplatePlace from,
    required TemplatePlace to,
    required ProjectId project,
  }) async {
    moved.add(('role', name, from, to));
    await _waitFirst(movesWait);
    // As the server refuses a place that holds one of its name already.
    if (_rolesIn(to, project).any((role) => role.name == name)) {
      throw Refused('there is a role $name of ${to.name} already');
    }
    final file = _roleFileNow(name, from, project);
    _setRoles(from, project, [
      for (final role in _rolesIn(from, project))
        if (role.name != name) role,
    ]);
    _bodies.remove(file.role.path);
    return _keepRole(
      file.copyWith(role: file.role.copyWith(place: to)),
      project,
    );
  }

  @override
  Future<List<TeamTemplate>> teams({ProjectId? project}) async {
    final own = project == null
        ? const <TeamTemplate>[]
        : projectTeams[project] ?? const <TeamTemplate>[];
    final names = {for (final team in own) team.name};
    final listed = List<TeamTemplate>.unmodifiable(
      [
        for (final team in own) _teamAsRead(team),
        for (final team in teamFiles)
          _teamAsRead(team).copyWith(replaced: names.contains(team.name)),
      ]..sort((a, b) => a.name.compareTo(b.name)),
    );
    if (teamListsWait.isNotEmpty) await teamListsWait.removeAt(0);
    return listed;
  }

  /// [place]'s team templates, [project]'s own or yours, as kept.
  List<TeamTemplate> _teamsIn(TemplatePlace place, ProjectId? project) =>
      switch (place) {
        TemplatePlace.project => projectTeams.putIfAbsent(project!, () => []),
        TemplatePlace.yours => teamFiles,
      };

  @override
  Future<TeamTemplate> saveTeam(TeamTemplate team, {ProjectId? project}) async {
    teamsSaved.add((team, project));
    await _waitFirst(teamSavesWait);
    _refuseChanged(
      'team template ${team.name}',
      team.version,
      _teamsIn(
        team.placed,
        project,
      ).where((each) => each.name == team.name).firstOrNull,
    );
    return _keepTeam(team, project);
  }

  /// Keeps [team] where its place says, in its file's path there.
  TeamTemplate _keepTeam(TeamTemplate team, ProjectId? project) {
    final place = team.placed;
    final kept = team.copyWith(
      place: place,
      path: '${_folderOf(place, project, 'teams')}/${team.name}.md',
      replaced: false,
      version: null,
      changedAt: null,
    );
    final teams = _teamsIn(place, project);
    final at = teams.indexWhere((each) => each.name == kept.name);
    if (at < 0) {
      teams.add(kept);
    } else {
      teams[at] = kept;
    }
    _wrote(kept.path);
    return _teamAsRead(kept);
  }

  @override
  Future<TeamTemplate> moveTeam(
    String name, {
    required TemplatePlace from,
    required TemplatePlace to,
    required ProjectId project,
  }) async {
    moved.add(('team', name, from, to));
    await _waitFirst(movesWait);
    if (_teamsIn(to, project).any((team) => team.name == name)) {
      throw Refused('there is a team template $name of ${to.name} already');
    }
    final teams = _teamsIn(from, project);
    final team =
        teams.where((each) => each.name == name).firstOrNull ??
        (throw StateError('no team template $name of ${from.name}'));
    teams.remove(team);
    return _keepTeam(team.copyWith(place: to), project);
  }

  /// The teams saved as templates, in order: their coordinator's chat, the
  /// template's name and its place.
  final teamsSavedFrom = <(ChatId, String, TemplatePlace)>[];

  /// Writes [coordinator]'s team as template [name] in [place] as the
  /// server does: its coordinator's role and what it runs on, then each
  /// member listed with a role, by its name, its role and what it runs on;
  /// in the coordinator's project for the project's own. Whether a member
  /// ended is the server's to tell: the fake takes them all.
  @override
  Future<TeamTemplate> saveTeamFrom(
    ChatId coordinator,
    String name,
    TemplatePlace place,
  ) async {
    teamsSavedFrom.add((coordinator, name, place));
    final byId = {for (final chat in _chats) chat.id: chat};
    final lead =
        byId[coordinator] ?? (throw StateError('no chat ${coordinator.value}'));
    if (lead.coordinator != null) {
      throw StateError('chat ${coordinator.value} is a member');
    }
    TeamAgent agentOf(Chat chat, {String? name}) => TeamAgent(
      name: name,
      role: chat.role,
      agent: chat.kind,
      model: chat.runsOn?.model,
      effort: chat.runsOn?.effort,
    );
    return _keepTeam(
      TeamTemplate(
        name: name,
        place: place,
        coordinator: agentOf(lead),
        members: [
          for (final member in lead.members)
            if (byId[member.chat] case final chat? when chat.role != null)
              agentOf(chat, name: member.name),
        ],
      ),
      lead.projectId,
    );
  }

  /// Starts [team] in [folder] as the server does: its coordinator, then
  /// each member, idle, each in its role, with the faces the team gives
  /// them, or drawn here; each member named as the team names it, else
  /// after its role, numbered when taken.
  @override
  Future<ChatId> startTeam(String folder, TeamTemplate team) async {
    teamsStarted.add((folder, team));
    await teamStartHeld;
    final project = _projectFor(folder);
    final now = _clock.now();
    final lead = _nextChat();
    final taken = {Role.coordinator};
    final members = <(ChatId, String, TeamAgent)>[];
    for (final member in team.members) {
      var name = member.name ?? member.role!;
      for (var number = 2; taken.contains(name); number++) {
        name = '${member.name ?? member.role}-$number';
      }
      taken.add(name);
      members.add((_nextChat(), name, member));
    }
    final roles = [...?projectRoles[project.id], ...roleFiles];
    Chat chatOf(ChatId id, TeamAgent agent, {String? memberName}) {
      final role = roles.where((each) => each.name == agent.role);
      // Named as the team names it (S108), else New chat until titled.
      final name = memberName ?? agent.name;
      return Chat(
        id: id,
        name: name ?? 'New chat',
        titled: name != null,
        project: project.name,
        projectId: project.id,
        palette: project.palette,
        folder: folder,
        latestAt: now,
        newsAt: now,
        seed: agent.seed ?? 'a${id.value}',
        kind: agent.agent ?? role.firstOrNull?.agent ?? AgentKind.claude,
        role: agent.role,
        coordinator: memberName == null ? null : lead,
        memberName: memberName,
        members: memberName != null
            ? const []
            : [
                for (final (id, name, _) in members)
                  Member(chat: id, name: name),
              ],
      );
    }

    chats = [
      ..._chats,
      chatOf(lead, team.coordinator),
      for (final (id, name, agent) in members)
        chatOf(id, agent, memberName: name),
    ];
    return lead;
  }

  /// Each agent's models and efforts, as picker.md lists them, and its own:
  /// Codex's terra · high, as design page 12 has it, and Claude's Opus ·
  /// high, which no drawing names. Each lists older models too, as design
  /// page 28's ⋯ finds Claude's, Haiku 4.5 taking no effort.
  List<AgentModels> models = const [
    AgentModels(
      agent: AgentKind.claude,
      models: ['Haiku', 'Sonnet', 'Opus', 'Fable'],
      efforts: _claudeEfforts,
      listed: [
        ListedModel('Fable', _claudeEfforts),
        ListedModel('Opus', _claudeEfforts),
        ListedModel('Sonnet', _claudeEfforts),
        ListedModel('Haiku', _claudeEfforts),
        ListedModel('Opus 5', _claudeEfforts),
        ListedModel('Opus 4.8', ['low', 'medium', 'high', 'max']),
        ListedModel('Sonnet 5', ['low', 'medium', 'high', 'max']),
        ListedModel('Haiku 4.5', []),
      ],
      own: RunsOn('Opus', 'high'),
    ),
    AgentModels(
      agent: AgentKind.codex,
      models: ['luna', 'terra', 'sol', 'astra'],
      efforts: _codexEfforts,
      listed: [
        ListedModel('luna', _codexEfforts),
        ListedModel('terra', _codexEfforts),
        ListedModel('sol', _codexEfforts),
        ListedModel('astra', _codexEfforts),
        ListedModel('gpt-5.5', ['low', 'medium', 'high']),
      ],
      own: RunsOn('terra', 'high'),
    ),
  ];

  static const _claudeEfforts = ['low', 'medium', 'high', 'xhigh', 'max'];
  static const _codexEfforts = ['low', 'medium', 'high', 'xhigh'];

  @override
  Future<List<AgentModels>> agentModels() async => List.unmodifiable(models);

  /// The agents its server's registry describes (A147): Claude and Codex,
  /// unless a test describes others. Read at once, as the window starts.
  Agents described;

  @override
  Future<Agents> agents() => switch (agentsAfter) {
    final after? => after.then((_) => described),
    null => SynchronousFuture(described),
  };

  /// What the read of its agents waits for, when set, as over a slow
  /// connection as the app opens.
  Future<void>? agentsAfter;

  @override
  final ValueNotifier<int> agentsMoved = ValueNotifier(0);

  /// The server describes its agents anew (S534), or tells of a change in
  /// [models], including what an agent starts on (S743).
  void describe(Agents described) {
    this.described = described;
    agentsMoved.value++;
  }

  /// Each pick asked for, as asked.
  final picks = <(ChatId, RunsOn)>[];

  /// Has [chat]'s agent run on [runsOn] as the server does: an idle one at
  /// once, with its line; a working or paused one once its turn ends or it
  /// resumes ([applyPick]), its row carrying the pick until then. What it
  /// runs on already changes nothing, and takes a waiting pick away. One
  /// whose model its plan leaves out goes on once the pick names another
  /// model than the one it ran on, as the server's does (S506, A348): its
  /// interruption goes, and Ruddr's resume, "Continue where you stopped.",
  /// sets its agent to work, then what you sent meanwhile goes in. An
  /// effort alone leaves it waiting.
  @override
  Future<void> pick(ChatId chat, RunsOn runsOn) async {
    picks.add((chat, runsOn));
    await chatActsAfter;
    if (chatActRefusal case final refusal?) throw refusal;
    final row = _chats.where((each) => each.id == chat).firstOrNull;
    if (row == null) return;
    if (row.state == AgentState.working || row.paused) {
      // One back to what it runs on takes the waiting one away.
      final waits = runsOn == row.runsOn ? null : runsOn;
      chats = [
        for (final each in _chats)
          each.id == chat ? each.copyWith(pick: waits) : each,
      ];
      return;
    }
    if (runsOn == row.runsOn) return;
    _applyPick(chat, runsOn);
    // Another model than the one it ran on: its session's, else, before
    // its session named one, the one its plan refused (A348).
    final ranOn = row.runsOn?.model ?? row.interruption?.model;
    if (_refused(row) && runsOn.model != ranOn) _resumeOn(chat);
  }

  /// Each agent picked to take a chat over, as asked (A458).
  final agentPicks = <(ChatId, NextAgent)>[];

  /// What the server says to each next pick of an agent, refusing it, in
  /// order.
  final agentPickRefusals = <String>[];

  /// Holds each pick of an agent on its way, as over a slow connection,
  /// until it completes; none while null.
  Completer<void>? agentPickHeld;

  /// What each agent a chat had kept as it gave the chat up, by the chat
  /// and the agent: its model, its effort and its subscription (S650).
  final _keptOn = <(ChatId, AgentKind), ({RunsOn? runsOn, String? on})>{};

  /// Has [next] take [chat] over with its next message, as S650's server
  /// does (A458): the chat's own agent takes one waiting back; another
  /// waits on its row until the next message moves it ([send]), on the
  /// model, the effort and the subscription the pick names, and what it
  /// leaves out filled in: what that agent kept where the chat had it
  /// before, else what a new chat of it starts on in its role, its role's
  /// file's model and effort for it, else its own, none while that isn't
  /// known (A526), on the subscription its new chats start on ([Machine.startsNewOf]), Main where none is, none
  /// for an agent that takes none. One refused changes nothing.
  @override
  Future<void> pickAgent(ChatId chat, NextAgent next) async {
    agentPicks.add((chat, next));
    await agentPickHeld?.future;
    if (agentPickRefusals.isNotEmpty) {
      throw Refused(agentPickRefusals.removeAt(0));
    }
    final kept = _keptOn[(chat, next.kind)];
    final lists = models.where((each) => each.agent == next.kind).firstOrNull;
    final file = roleFiles
        .where((each) => each.name == next.role && each.agent == next.kind)
        .firstOrNull;
    final model = file?.model ?? lists?.ownModel;
    final effort = file?.effort ?? lists?.own?.effort;
    final modelId =
        (file?.model == null ? lists?.own?.id : null) ??
        (model == null ? null : lists?.idOf(model));
    final startsOn = switch ((lists, model)) {
      (final lists?, final model?) when effort == null && lists.own != null =>
        StartsOn(model: model, id: modelId),
      (final lists?, final model?) => RunsOn(
        model,
        lists.effortAt(model, effort) ?? '',
        id: modelId,
      ),
      _ => null,
    };
    final subscriptions = _machine.subscriptionsOf(next.kind);
    final startsNew = _machine.startsNewOf(next.kind);
    final unsaid = kept?.runsOn ?? startsOn;
    var runsOn = switch (next.runsOn) {
      null => unsaid,
      StartsOn(:final model?, :final effort?, :final id) => RunsOn(
        model,
        effort,
        id: id,
      ),
      StartsOn(:final model?, :final id) => switch (lists?.effortWith(
        model,
        unsaid?.effort,
      )) {
        final effort? => RunsOn(model, effort, id: id),
        null => next.runsOn,
      },
      StartsOn(:final effort?) => switch (unsaid) {
        StartsOn(model: final model?, :final id) => RunsOn(
          model,
          effort,
          id: id,
        ),
        _ => next.runsOn,
      },
      _ => next.runsOn,
    };
    // Antigravity's launch names both in one word, so a model alone goes at
    // its lowest effort, and an effort alone with its first tab that takes
    // it, as the server fills them in.
    if (next.kind == FakeAgents.antigravity.kind && lists != null) {
      runsOn = switch (runsOn) {
        StartsOn(:final model?, effort: null, :final id) => RunsOn(
          model,
          lists.effortWith(model, '')!,
          id: id,
        ),
        StartsOn(model: null, :final effort?) => switch (lists.models
            .where((tab) => lists.effortsOf(tab).contains(effort))
            .firstOrNull) {
          final tab? => RunsOn(tab, effort, id: lists.idOf(tab)),
          null => runsOn,
        },
        _ => runsOn,
      };
    }
    final filled = NextAgent(
      next.kind,
      runsOn: runsOn,
      role: next.role,
      subscription:
          next.subscription ??
          kept?.on ??
          subscriptions
              .where((each) => each.id == startsNew)
              .followedBy(subscriptions)
              .firstOrNull
              ?.name,
    );
    chats = [
      for (final each in _chats)
        each.id == chat
            ? each.copyWith(nextAgent: next.kind == each.kind ? null : filled)
            : each,
    ];
  }

  /// Moves [chat] to the agent that waits on its row, as your message does
  /// on S650's server (A458): its line parts what each agent wrote, and the
  /// next agent runs in its role, on its model, its effort and its
  /// subscription, the version of the one before going with it. What it
  /// runs on is known once both are, as its session names the other.
  void _moveToNext(ChatId chat) {
    final row = _chats.where((each) => each.id == chat).firstOrNull;
    final next = row?.nextAgent;
    if (row == null || next == null) return;
    _keptOn[(chat, row.kind)] = (runsOn: row.runsOn, on: row.subscription);
    final at = _clock.now();
    write(chat, [
      AgentSwitch(
        id: 'agent-switch:${at.microsecondsSinceEpoch}',
        at: at,
        from: row.kind,
        to: next.kind,
        runsOn: switch (next.runsOn) {
          StartsOn(:final model?, :final effort, :final id) => RunsOn(
            model,
            effort ?? '',
            id: id,
          ),
          _ => null,
        },
      ),
    ]);
    chats = [
      for (final each in _chats)
        each.id == chat
            ? each.copyWith(
                kind: next.kind,
                runsOn: switch (next.runsOn) {
                  final RunsOn runsOn => runsOn,
                  _ => null,
                },
                role: next.role,
                subscription: next.subscription,
                nextAgent: null,
                pick: null,
                agentVersion: null,
              )
            : each,
    ];
  }

  /// Ruddr's resume of [chat], "Continue where you stopped.", once you
  /// picked a model its plan includes (S506, A348): its interruption goes,
  /// and its agent works on, stopped no more, what you sent meanwhile going
  /// in after it.
  void _resumeOn(ChatId chat) {
    final at = _clock.now();
    chats = [
      for (final each in _chats)
        each.id == chat
            ? each.copyWith(
                state: AgentState.working,
                interruption: null,
                running: true,
                word: 'working',
                since: at,
              )
            : each,
    ];
    write(chat, [
      Notice(
        id: 'resume:${at.microsecondsSinceEpoch}',
        at: at,
        text: 'Continue where you stopped.',
        resume: true,
      ),
    ]);
    _drain(at: at);
  }

  /// Applies the pick [chat]'s row carries, as its turn's end or its resume
  /// does on the server: its agent runs on it, and its line comes.
  void applyPick(ChatId chat) {
    final runsOn = _chats.where((each) => each.id == chat).firstOrNull?.pick;
    if (runsOn != null) _applyPick(chat, runsOn);
  }

  void _applyPick(ChatId chat, RunsOn runsOn) {
    chats = [
      for (final each in _chats)
        each.id == chat ? each.copyWith(runsOn: runsOn, pick: null) : each,
    ];
    final at = _clock.now();
    write(chat, [
      RunsOnChange(
        id: 'runs-on:${at.microsecondsSinceEpoch}',
        at: at,
        runsOn: runsOn,
      ),
    ]);
  }

  /// Each subscription pick asked for, as asked, by the subscription's name.
  final subscriptionPicks = <(ChatId, String)>[];

  /// Each pin, true, and unpin, false, asked for, as asked.
  final pins = <(ChatId, bool)>[];

  /// How many lines of the chats' subscriptions this backend wrote, which
  /// numbers their ids as the server's records do (`switch:<id>`).
  var _switchLines = 0;

  /// Writes [change] into [chat]'s thread, numbered as the server numbers
  /// its records' lines.
  void _writeSwitch(
    ChatId chat,
    SubscriptionChange Function(String id) change,
  ) => write(chat, [change('switch:${++_switchLines}')]);

  /// How many lost connections' lines this backend wrote, which numbers
  /// their ids as the server's records do (`lost:<id>`).
  var _lostLines = 0;

  /// Each chat's run of Ruddr's tries that is still going, by its chat.
  final _lostRuns = <ChatId, LostConnection>{};

  /// [chat]'s agent failing for [cause] at [at], in its own [words], as the
  /// server records it (S244): the first failure stops its turn and writes
  /// its one line, with no try yet; each failure after it is one more of
  /// Ruddr's tries, told again in place on that line.
  void connectionFails(
    ChatId chat, {
    required InterruptionCause cause,
    required String words,
    required DateTime at,
  }) {
    final run = _lostRuns[chat];
    final line = LostConnection(
      id: run?.id ?? 'lost:${++_lostLines}',
      at: run?.at ?? at,
      cause: cause,
      since: run?.since ?? at,
      tries: run == null ? 0 : run.tries + 1,
      words: words,
      wordsAt: at,
    );
    _lostRuns[chat] = line;
    write(chat, [line]);
  }

  /// [chat]'s run of tries ended at [at], [why]: once [LostConnectionEnd.back],
  /// on the next of Ruddr's tries, or with [onTry] false, on a message of
  /// yours that got through; told again in place on its line.
  void connectionRunEnds(
    ChatId chat, {
    required LostConnectionEnd why,
    required DateTime at,
    bool onTry = true,
  }) {
    final run = _lostRuns.remove(chat);
    if (run == null) return;
    final back = why == LostConnectionEnd.back;
    write(chat, [
      LostConnection(
        id: run.id,
        at: run.at,
        cause: run.cause,
        since: run.since,
        tries: back && onTry ? run.tries + 1 : run.tries,
        words: run.words,
        wordsAt: run.wordsAt,
        backAt: back ? at : null,
        backOn: back && onTry ? run.tries + 1 : null,
        endedAt: at,
        endedFor: why,
      ),
    ]);
  }

  /// Has [chat]'s agent move to [subscription] at its next rest, as the
  /// server takes it (S221): its row carries the pick, and its line says
  /// it, by you, until [applySubscriptionPick] moves it; the one it runs on
  /// takes a waiting pick away, and the same pick again changes nothing.
  @override
  Future<void> pickSubscription(ChatId chat, Subscription subscription) async {
    subscriptionPicks.add((chat, subscription.name));
    await chatActsAfter;
    if (chatActRefusal case final refusal?) throw refusal;
    final row = _chats.where((each) => each.id == chat).firstOrNull;
    if (row == null || row.subscriptionPick == subscription.name) return;
    final to = subscription.name == row.subscription ? null : subscription.name;
    chats = [
      for (final each in _chats)
        each.id == chat ? each.copyWith(subscriptionPick: to) : each,
    ];
    if (to == null) return;
    _writeSwitch(
      chat,
      (id) => SubscriptionChange(
        id: id,
        at: _clock.now(),
        ranOut: false,
        subscription: to,
        picked: true,
      ),
    );
  }

  /// Moves [chat] to the subscription picked for it, as its relaunch at its
  /// next rest does on the server: its process runs there, with no pick
  /// waiting, and the switch's line says it, on what it ran on.
  void applySubscriptionPick(ChatId chat) {
    final row = _chats.where((each) => each.id == chat).firstOrNull;
    final to = row?.subscriptionPick;
    if (row == null || to == null) return;
    chats = [
      for (final each in _chats)
        each.id == chat
            ? each.copyWith(subscription: to, subscriptionPick: null)
            : each,
    ];
    _writeSwitch(
      chat,
      (id) => SubscriptionChange(
        id: id,
        at: _clock.now(),
        ranOut: false,
        subscription: to,
        runsOn: row.runsOn,
      ),
    );
  }

  /// Pins [chat] to the subscription its agent runs on, or unpins it, as
  /// the server takes it (S221): its row carries when, and its line says
  /// it, by you. A pin of a pinned chat, or an unpin of an unpinned one,
  /// changes nothing.
  @override
  Future<void> pinSubscription(ChatId chat, {required bool pinned}) async {
    pins.add((chat, pinned));
    await chatActsAfter;
    if (chatActRefusal case final refusal?) throw refusal;
    final row = _chats.where((each) => each.id == chat).firstOrNull;
    final subscription = row?.subscription;
    if (row == null || subscription == null || row.pinned == pinned) return;
    final at = _clock.now();
    chats = [
      for (final each in _chats)
        each.id == chat ? each.copyWith(pinnedAt: pinned ? at : null) : each,
    ];
    _writeSwitch(
      chat,
      (id) => SubscriptionChange(
        id: id,
        at: at,
        ranOut: false,
        subscription: subscription,
        pinned: pinned,
      ),
    );
  }

  /// Each chat's latest title from its agent, which its row shows again once
  /// your name for it is cleared.
  final Map<ChatId, String> titles;

  /// The titles its agents gave since ([titleByAgent]), over [titles].
  final _titled = <ChatId, String>{};

  /// Your names for the chats, as a start or a rename gave them, which
  /// their agents' titles never replace.
  final _yours = <ChatId, String>{};

  /// Titles [chat] [title], as its agent's own title comes to the server
  /// (SPEC §19): its row shows it unless you named the chat.
  void titleByAgent(ChatId chat, String title) {
    _titled[chat] = title;
    if (_yours.containsKey(chat)) return;
    chats = [
      for (final each in _chats)
        each.id == chat ? each.copyWith(name: title, titled: true) : each,
    ];
  }

  /// Each rename asked for, as asked.
  final renamed = <(ChatId, String?)>[];

  @override
  Future<void> rename(ChatId chat, String? name) async {
    renamed.add((chat, name));
    await chatActsAfter;
    if (chatActRefusal case final refusal?) throw refusal;
    // As the server takes it: its runs of whitespace one space, trimmed, and
    // none when blank.
    final yours = switch (name?.trim().replaceAll(RegExp(r'\s+'), ' ')) {
      final name? when name.isNotEmpty => name,
      _ => null,
    };
    if (yours == null) {
      _yours.remove(chat);
    } else {
      _yours[chat] = yours;
    }
    final shown = yours ?? _titled[chat] ?? titles[chat];
    chats = [
      for (final each in _chats)
        each.id == chat
            ? each.copyWith(name: shown ?? 'New chat', titled: shown != null)
            : each,
    ];
  }

  /// Each role given, as given: a role's name, or null for none.
  final rolesGiven = <(ChatId, String?)>[];

  /// What the server says to each next role given, refusing it, in order.
  final roleRefusals = <String>[];

  /// As the server does: one refused changes nothing; its own role again
  /// calls off one waiting; another waits on its row ([Chat.takesRole];
  /// S133, L215) for [relaunchInRole].
  @override
  Future<void> setRole(ChatId chat, String? role) async {
    rolesGiven.add((chat, role));
    await chatActsAfter;
    if (roleRefusals.isNotEmpty) throw Refused(roleRefusals.removeAt(0));
    chats = [
      for (final each in _chats)
        each.id == chat
            ? each.copyWith(
                takesRole: role == each.role ? null : TakenRole(role),
              )
            : each,
    ];
  }

  /// Relaunches [chat]'s agent in the role it was given, as its next idle
  /// moment, or its resume, does on the server: its row names it from then,
  /// none waiting.
  void relaunchInRole(ChatId chat) => chats = [
    for (final each in _chats)
      if (each.takesRole case final taken? when each.id == chat)
        each.copyWith(role: taken.role, takesRole: null)
      else
        each,
  ];

  /// Each chat whose agent was asked to compact, in order.
  final compacted = <ChatId>[];

  @override
  Future<void> compact(ChatId chat) async {
    compacted.add(chat);
    await _takesChatAct();
  }

  /// Each turn of the idle rule asked for, as asked.
  final autoCompacts = <(ChatId, bool)>[];

  @override
  Future<void> setAutoCompact(ChatId chat, {required bool on}) async {
    autoCompacts.add((chat, on));
    await chatActsAfter;
    if (chatActRefusal case final refusal?) throw refusal;
    // Its row says so, as the server's does.
    chats = [
      for (final each in _chats)
        each.id == chat ? each.copyWith(autoCompact: on) : each,
    ];
  }

  /// Each chat whose agent was asked to pause, in order.
  final pauses = <ChatId>[];

  /// Each chat whose agent was asked to resume, in order.
  final resumes = <ChatId>[];

  /// Each paused chat a message sent woke, its own or one an @ named, in
  /// order: its agent resumes as the server's would, once [resume] says so.
  final woken = <ChatId>[];

  /// Each message taken back, by its chat and its id, in order.
  final cancelled = <(ChatId, String)>[];

  /// Pauses [chat]'s agent as the server does once its turn has ended, which
  /// the fake's agents have: its members first, then it, each with its line
  /// in its chat and its coordinator's. The server answers once its pause is
  /// under way, its row saying pausing until then (SPEC §21); here it is
  /// done by then.
  @override
  Future<void> pause(ChatId chat) async {
    pauses.add(chat);
    await chatActsAfter;
    if (chatMenuRefusal case final refusal?) throw refusal;
    _pause(chat);
    if (pausesWait.isNotEmpty) await pausesWait.removeAt(0);
  }

  /// What the next pauses' answers wait for, one each in turn, the pause
  /// itself made at once; none once it's spent.
  final pausesWait = <Future<void>>[];

  void _pause(ChatId chat) {
    final pausing = _chats.where((each) => each.id == chat).firstOrNull;
    if (pausing == null || pausing.paused) return;
    for (final member in pausing.members) {
      _pause(member.chat);
    }
    final now = _clock.now();
    chats = [
      for (final each in _chats)
        each.id == chat
            ? each.copyWith(
                state: AgentState.idle,
                agentId: null,
                pausedAt: now,
                asleep: false,
                pausing: false,
                // It takes the interruption of a turn that failed under it,
                // as the server's pause does: only a restart's pause keeps
                // one (S233).
                interruption: null,
              )
            : each,
    ];
    _lines(pausing, at: now, resumed: false);
  }

  /// Resumes [chat]'s agent as the server does once it is up: its line in its
  /// chat and its coordinator's, then what waited for it, in order. The
  /// server's row says resuming until a terminal joins (SPEC §21); here one
  /// has by then. A stopped one runs again on its session.
  @override
  Future<void> resume(ChatId chat) async {
    resumes.add(chat);
    await chatActsAfter;
    if (chatMenuRefusal case final refusal?) throw refusal;
    _resume(chat);
    if (resumesWait.isNotEmpty) await resumesWait.removeAt(0);
  }

  /// What the next resumes' answers wait for, one each in turn, the resume
  /// itself made at once; none once it's spent.
  final resumesWait = <Future<void>>[];

  void _resume(ChatId chat) {
    final paused = _chats.where((each) => each.id == chat).firstOrNull;
    // A stop after an error, an exit or no status comes back on its
    // session, as the server resumes it (unbuilt/p1 (4)): its agent runs
    // again, and its stop goes.
    if (paused != null &&
        paused.state == AgentState.stopped &&
        paused.stop != AgentStop.interrupted) {
      chats = [
        for (final each in _chats)
          each.id == chat
              ? each.copyWith(
                  state: AgentState.idle,
                  agentId: _newAgent('resumed', chat),
                )
              : each,
      ];
      return;
    }
    if (paused == null || !paused.toResume) return;
    final now = _clock.now();
    chats = [
      for (final each in _chats)
        each.id == chat
            ? each.copyWith(
                state: AgentState.idle,
                agentId: _newAgent('resumed', chat),
                pausedAt: null,
                asleep: false,
                resuming: false,
                inPauseAll: false,
              )
            : each,
    ];
    // One at rest with no process has no line of it (S783).
    if (paused.paused) _lines(paused, at: now, resumed: true);
    _drain(at: now);
    _giveOwed(chat);
  }

  /// The chats started fresh, and those whose Start fresh was undone, in
  /// order.
  final freshStarts = <ChatId>[];
  final freshUndos = <ChatId>[];

  /// The chats archived, reopened and deleted, in order.
  final archives = <ChatId>[];
  final reopens = <ChatId>[];
  final deletes = <ChatId>[];

  /// What a Start fresh, an Archive, a Reopen, a Delete, a Pause and a
  /// Resume the server refuses throw, as the server's refusal; null while
  /// it takes them.
  Object? chatMenuRefusal;

  /// The session each chat's latest Start fresh left, whole, which Undo
  /// puts back (A399; SPEC §19): its transcript the chat's thread's items
  /// before the fresh line.
  final _left = <ChatId, FakeSession>{};

  /// The chats whose agents' own work runs on, their background shells
  /// (L445): a Start fresh of one waits for their end ([shellsEnd]), as
  /// the server's does.
  final shellsRunning = <ChatId>{};

  /// The chats whose Start fresh waits for their shells' end.
  final _freshAtRest = <ChatId>{};

  @override
  Future<bool> startFresh(ChatId chat) async {
    freshStarts.add(chat);
    await chatActsAfter;
    if (chatMenuRefusal case final refusal?) throw refusal;
    if (shellsRunning.contains(chat)) {
      _freshAtRest.add(chat);
      return true;
    }
    _startedFresh(chat);
    return false;
  }

  /// [chat]'s agent's shells end: its Start fresh that waited for them
  /// goes now (L445).
  void shellsEnd(ChatId chat) {
    shellsRunning.remove(chat);
    if (_freshAtRest.remove(chat)) _startedFresh(chat);
  }

  /// The terminal of [chat]'s agent started again, [how]: its own each
  /// time, as the server's every start of an agent gives it one (A399).
  String _newAgent(String how, ChatId chat) => '$how:${chat.value}:${_made++}';

  /// [chat]'s agent started fresh, its line in its own chat: a new session
  /// in its place, whole, the one it left kept for Undo with its queue,
  /// which never goes into the new one, as the server's ends with the agent
  /// that held it (§12.3). What the server holds for the chat goes into the
  /// new agent, now up, as it does into whichever comes (SPEC §21).
  void _startedFresh(ChatId chat) {
    final row = _chats.where((each) => each.id == chat).firstOrNull;
    if (row == null) return;
    final now = _clock.now();
    final left = _sessionOf(row);
    sessionLeft(chat, left, kept: true);
    _leaves(chat, left);
    _left[chat] = FakeSession.of(
      row,
      queue: left.queue,
      screen: left.screen,
      size: left.size,
      goal: left.goal,
      lostRun: left.lostRun,
      until: (_threads[chat] ?? const <ThreadItem>[]).length,
    );
    final fresh = FakeSession.fresh(
      row,
      agentId: _newAgent('fresh', chat),
      at: now,
    );
    chats = [
      for (final each in _chats) each.id == chat ? fresh.on(each) : each,
    ];
    // Its line in its own chat alone, as the server's (S178).
    write(chat, [
      Pause(id: 'fresh:${_made++}', at: now, resumed: true, fresh: true),
    ]);
    _drain(at: now);
  }

  /// Puts the session [chat]'s Start fresh left back, whole, its queue and
  /// its pause as they were, and the turn it was at stopped, and drops the
  /// fresh one with all of it, its transcript and its queue too.
  @override
  Future<void> undoFresh(ChatId chat) async {
    freshUndos.add(chat);
    if (chatMenuRefusal case final refusal?) throw refusal;
    final left = _left.remove(chat);
    final row = _chats.where((each) => each.id == chat).firstOrNull;
    if (left == null || row == null) return;
    final fresh = _sessionOf(row);
    sessionLeft(chat, fresh, kept: false);
    _leaves(chat, fresh);
    write(
      chat,
      const [],
      gone: [
        for (final item in (_threads[chat] ?? const <ThreadItem>[]).skip(
          left.until ?? 0,
        ))
          item.id,
      ],
    );
    chats = [
      for (final each in _chats)
        each.id == chat ? left.on(each, stopped: true) : each,
    ];
    _comes(chat, left);
  }

  /// [row]'s session as it stands now, with what else is its own.
  FakeSession _sessionOf(Chat row) => FakeSession.of(
    row,
    queue: _queueOf(row.id),
    screen: screens[row.id],
    size: terminalSizes[row.id],
    goal: _goals[row.id],
    lostRun: _lostRuns[row.id],
  );

  /// What else is [session]'s own leaves [chat] with it: its queue, its
  /// terminal's screen and size, its goal and its run of tries.
  void _leaves(ChatId chat, FakeSession session) {
    _queueGoes(chat, session.queue);
    screens.remove(chat);
    terminalSizes.remove(chat);
    _lostRuns.remove(chat);
    if (_goals.remove(chat) != null) _goalChanged.add(chat);
  }

  /// What else is [session]'s own comes back to [chat] with it, as it was.
  void _comes(ChatId chat, FakeSession session) {
    _queueComes(chat, session.queue);
    if (session.screen case final screen?) screens[chat] = screen;
    if (session.size case final size?) terminalSizes[chat] = size;
    if (session.lostRun case final run?) _lostRuns[chat] = run;
    if (session.goal case final goal?) {
      _goals[chat] = goal;
      _goalChanged.add(chat);
    }
  }

  /// What waits in [chat]'s agent's own queue, its session's: each message
  /// of yours queued behind its turn, in the chat or one of its threads,
  /// as [pullQueue] takes them back; none the server holds.
  List<FakeQueued> _queueOf(ChatId chat) => [
    for (final item in _threads[chat] ?? const <ThreadItem>[])
      if (item case final YourMessage message
          when message.queued && !message.held)
        (thread: null, message: message),
    for (final thread in _chatThreads[chat] ?? const <ChatThread>[])
      for (final item in _threadItems[thread.id] ?? const <ThreadItem>[])
        if (item case final YourMessage message
            when message.queued && !message.held)
          (thread: thread.id, message: message),
  ];

  /// [queue] leaves [chat] with the session that held it.
  void _queueGoes(ChatId chat, List<FakeQueued> queue) {
    final mine = [
      for (final (:thread, :message) in queue)
        if (thread == null) message.id,
    ];
    if (mine.isNotEmpty) write(chat, const [], gone: mine);
    for (final thread in {for (final (:thread, message: _) in queue) ?thread}) {
      writeToThread(
        thread,
        const [],
        gone: [
          for (final queued in queue)
            if (queued.thread == thread) queued.message.id,
        ],
      );
    }
  }

  /// [queue] comes back to [chat] with the session that held it, as it was.
  void _queueComes(ChatId chat, List<FakeQueued> queue) {
    final mine = [
      for (final (:thread, :message) in queue)
        if (thread == null) message,
    ];
    if (mine.isNotEmpty) write(chat, mine);
    for (final thread in {for (final (:thread, message: _) in queue) ?thread}) {
      writeToThread(thread, [
        for (final queued in queue)
          if (queued.thread == thread) queued.message,
      ]);
    }
  }

  /// [chat]'s [session] left it: Start fresh's, [kept] for Undo to put
  /// back, or the fresh one Undo drops (A399). The fake holds nothing else
  /// of it; a demo ends the turn its agent was at, and drops what it ran in
  /// one not [kept].
  @protected
  void sessionLeft(ChatId chat, FakeSession session, {required bool kept}) {}

  @override
  Future<void> archive(ChatId chat) async {
    archives.add(chat);
    await chatActsAfter;
    if (chatMenuRefusal case final refusal?) throw refusal;
    final archiving = _chats.where((each) => each.id == chat).firstOrNull;
    if (archiving == null) return;
    final now = _clock.now();
    final team = {chat, for (final member in archiving.members) member.chat};
    chats = [
      for (final each in _chats)
        team.contains(each.id)
            ? each.copyWith(
                state: AgentState.idle,
                agentId: null,
                pausedAt: each.pausedAt ?? now,
                asleep: false,
                archivedAt: now,
              )
            : each,
    ];
    _endTerminalsOf(team);
  }

  @override
  Future<void> reopen(ChatId chat) async {
    reopens.add(chat);
    await chatActsAfter;
    if (chatMenuRefusal case final refusal?) throw refusal;
    final reopening = _chats.where((each) => each.id == chat).firstOrNull;
    if (reopening == null) return;
    _bringBack(reopening.projectId);
    final team = {chat, for (final member in reopening.members) member.chat};
    chats = [
      for (final each in _chats)
        team.contains(each.id)
            ? each.copyWith(
                agentId: _newAgent('reopened', each.id),
                pausedAt: null,
                archivedAt: null,
              )
            : each,
    ];
  }

  @override
  Future<void> deleteChat(ChatId chat) async {
    deletes.add(chat);
    await chatActsAfter;
    if (chatMenuRefusal case final refusal?) throw refusal;
    final deleting = _chats.where((each) => each.id == chat).firstOrNull;
    if (deleting == null) return;
    final team = {chat, for (final member in deleting.members) member.chat};
    chats = [
      for (final each in _chats)
        if (!team.contains(each.id)) each,
    ];
    _endTerminalsOf(team);
  }

  /// Ends the terminals of yours listed under [team]'s chats, as the
  /// server does once a team's chat is archived or deleted (S378;
  /// `chat_terminals.dart`): each view hears its end, and each goes from
  /// its list.
  void _endTerminalsOf(Set<ChatId> team) {
    final ending = [
      for (final each in _chatTerminals)
        if (team.contains(each.chat)) each.address,
    ];
    for (final address in ending) {
      _yourTerminals.news.add((address, const TerminalEnded()));
    }
    if (ending.isEmpty) return;
    _chatTerminals.removeWhere((each) => ending.contains(each.address));
    _chatTerminalsChanged.add(null);
  }

  /// The sessions Bring in finds, by repository, as they were set: those
  /// brought in since leave its list, as no chat holds them then.
  List<FoundRepository> _found;

  /// Sets what the server finds, as a newer read finds it: each watch of
  /// Bring in's list is told it (S174).
  set found(List<FoundRepository> found) {
    _found = List.unmodifiable(found);
    _foundChanges.add(null);
  }

  /// Each change of what the server finds, as it tells Bring in's watches.
  final _foundChanges = StreamController<void>.broadcast(sync: true);

  /// How many times Bring in's list was watched: a look each.
  var foundLooks = 0;

  /// Each session asked to come in, in order: its id, the name it was
  /// given and the chat it was dropped onto.
  final bringIns = <(String, String?, ChatId?)>[];

  /// What the server answers every Bring in with, when set, rather than
  /// bringing it in.
  Object? bringInRefusal;

  /// What the next watches of Bring in's list wait for before their first
  /// list, one each in turn, as the server's first read is waited for;
  /// none once it's spent.
  final foundWait = <Future<void>>[];

  /// When the read each watch of Bring in's list starts ends, after its
  /// first list, which the watch then tells, read; null, at once after
  /// that list.
  Future<void>? foundRead;

  /// Bring in's list as the server keeps it now: what it finds, without the
  /// sessions asked to come in.
  List<FoundRepository> _foundNow() {
    final held = {for (final (session, _, _) in bringIns) session};
    return List.unmodifiable([
      for (final repository in _found)
        FoundRepository(
          name: repository.name,
          folder: repository.folder,
          projectId: repository.projectId,
          agents: List.unmodifiable([
            for (final agent in repository.agents)
              if (!held.contains(agent.session)) agent,
          ]),
        ),
    ]);
  }

  /// Bring in's list now, once [foundWait]'s next wait ends, then all of it
  /// again as it changes: as [found] sets it, and as a session asked to
  /// come in leaves it; and once more, read, as [foundRead] ends.
  @override
  Stream<FoundList> watchFound() => Stream.multi((listener) {
    foundLooks++;
    StreamSubscription<void>? changes;
    var cancelled = false;
    var read = false;
    listener.onCancel = () {
      cancelled = true;
      return changes?.cancel();
    };
    void tell() => listener.add(FoundList(_foundNow(), read: read));
    void start() {
      if (cancelled) return;
      tell();
      changes = _foundChanges.stream.listen((_) => tell());
      unawaited(
        (foundRead ?? Future<void>.value()).then((_) {
          if (cancelled) return;
          read = true;
          tell();
        }),
      );
    }

    if (foundWait.isEmpty) return start();
    unawaited(foundWait.removeAt(0).then((_) => start()));
  });

  /// Brings [agent] in as the server does: its chat stands at once, in its
  /// repository's project, named [name] or after its title, with its face,
  /// a member of [coordinator] when given, and its row says how it's
  /// coming, as its place has it, until [comeIn] brings it in. One not
  /// running loads at once.
  @override
  Future<BringInStart> bringIn(
    FoundAgent agent, {
    String? name,
    ChatId? coordinator,
  }) async {
    bringIns.add((agent.session, name, coordinator));
    _foundChanges.add(null);
    if (bringInRefusal case final refusal?) throw refusal;
    return _once(null, () async {
      return _starts[agent.session] ??= _bringsIn(agent, name, coordinator);
    });
  }

  /// How each session brought in started, which one asked again, its answer
  /// lost, answers too, as the server does (L697).
  final _starts = <String, BringInStart>{};

  BringInStart _bringsIn(FoundAgent agent, String? name, ChatId? coordinator) {
    final repository = _found.firstWhere(
      (each) => each.agents.any((found) => found.session == agent.session),
    );
    final project =
        _projects
            .where((each) => each.id == repository.projectId)
            .firstOrNull ??
        _projectFor(repository.folder);
    final id = _nextChat();
    final leading = coordinator == null
        ? null
        : _chats.where((chat) => chat.id == coordinator).firstOrNull;
    final own = switch (agent.state) {
      FoundState.idle => ComingIn.stopping,
      FoundState.busy => ComingIn.afterTurn,
      FoundState.open => ComingIn.onceClosed,
      FoundState.notRunning => ComingIn.loading,
    };
    _waysIn[id] = own;
    final coming = leading?.comingIn != null ? ComingIn.afterCoordinator : own;
    final named = name ?? agent.shownName;
    final memberName = leading == null ? null : named.toLowerCase();
    chats = [
      for (final chat in _chats)
        if (chat.id == coordinator)
          chat.copyWith(
            members: [
              ...chat.members,
              Member(chat: id, name: memberName!),
            ],
          )
        else
          chat,
      Chat(
        id: id,
        name: named,
        titled: true,
        project: project.name,
        projectId: project.id,
        palette: project.palette,
        folder: agent.folder,
        state: AgentState.idle,
        latestAt: _clock.now(),
        seed: agent.seed,
        kind: agent.kind,
        coordinator: coordinator,
        memberName: memberName,
        comingIn: coming,
      ),
    ];
    return BringInStart(chat: id, coming: coming);
  }

  /// How each chat brought in comes in where it runs, whatever it waits
  /// for first.
  final _waysIn = <ChatId, ComingIn>{};

  /// Brings [chat]'s session, coming in, in, as its agent loads it here:
  /// its row says nothing more of its coming, and its agent is at its
  /// terminal; its members that waited for it go on coming their own way.
  void comeIn(ChatId chat) {
    chats = [
      for (final each in _chats)
        if (each.id == chat)
          each.copyWith(
            comingIn: null,
            agentId: each.agentId ?? 'in:${chat.value}',
          )
        else if (each.coordinator == chat &&
            each.comingIn == ComingIn.afterCoordinator)
          each.copyWith(comingIn: _waysIn[each.id] ?? ComingIn.loading)
        else
          each,
    ];
  }

  /// Each Pause all asked, by whether it was Pause now, in order; and by
  /// whether it compacts first.
  final pauseAlls = <bool>[];
  final pauseAllsCompactFirst = <bool>[];

  /// How many times Resume all, or Pause all's Cancel, was asked.
  var resumeAlls = 0;

  /// What the server tells of Pause all, which its stream starts with:
  /// nothing, as one from before S699, unless a test gives what a server
  /// that stops each agent at its step tells, which [pauseAll], [turnsEnd]
  /// and [resumeAll] then keep as that server does.
  PauseAllTold? _pauseAllTold;
  final _pauseAllChanges = StreamController<PauseAllTold?>.broadcast();

  /// Whether that server names whom Pause all holds and would take (S771), as
  /// its chats stand; one from before it leaves both to the rows.
  var namesWhom = true;

  /// What it told last, to tell each change once.
  PauseAllTold? _pauseAllSaid;

  void _tellPauseAll() {
    final told = pauseAllTold;
    if (told == _pauseAllSaid) return;
    _pauseAllSaid = told;
    _pauseAllChanges.add(told);
  }

  /// Whether Pause all takes [chat]'s agent: one that runs, never one whose
  /// program exited, though its row names its terminal still.
  static bool _pauseTakes(Chat chat) =>
      chat.agentId != null && !chat.paused && chat.stop != AgentStop.exited;

  @override
  Stream<PauseAllTold?> watchPauseAll() => Stream.multi((listener) {
    listener.add(pauseAllTold);
    final changes = _pauseAllChanges.stream.listen(listener.add);
    listener.onCancel = changes.cancel;
  });

  /// What the server tells of Pause all now: as a test had it, or as its chats
  /// stand, whom it holds and would take.
  PauseAllTold? get pauseAllTold {
    final told = _pauseAllTold;
    if (told == null || !namesWhom || told.holds != null) return told;
    final holds = [
      for (final chat in _chats)
        if (chat.inPauseAll && !told.returning.contains(chat.id)) chat.id,
    ];
    return told.naming(
      holds: holds,
      takes: [
        if (holds.isEmpty)
          for (final chat in _chats)
            if (_pauseTakes(chat)) chat.id,
      ],
    );
  }

  /// Tells each watch of Pause all what the server says now.
  set pauseAllTold(PauseAllTold? told) {
    _pauseAllTold = told;
    _tellPauseAll();
  }

  /// Each turn of the switch the window asked for, in order; and what each
  /// throws, while it's set.
  final resumesAfterRestartAsks = <bool>[];
  Exception? resumesAfterRestartFails;

  @override
  Future<void> setResumesAfterRestart(bool on) async {
    resumesAfterRestartAsks.add(on);
    if (resumesAfterRestartFails case final failure?) throw failure;
    pauseAllTold = _pauseAllTold?.resumingAfterRestart(on);
  }

  /// Tells when the last agent Pause all stops does at the latest, on a
  /// server that stops each at its step: a minute after its pull at [at],
  /// or none once none is left to stop, nor while it compacts first, as
  /// [compactFirst] pulled it or as it was.
  void _tellStops({DateTime? at, bool? compactFirst}) {
    final told = _pauseAllTold;
    if (told == null) return;
    final left = _chats.any((chat) => chat.inPauseAll && chat.pausing);
    pauseAllTold = told.pausing(
      stopsBy: left && !(compactFirst ?? false)
          ? at?.add(const Duration(minutes: 1)) ?? told.stopsBy
          : null,
      compactFirst: compactFirst ?? told.compactFirst ?? false,
    );
  }

  /// Why the server refuses what you press on the PC, while it's set, nothing
  /// changing: Pause all and Pause now, Resume all, Resume and Resume all now
  /// of what's interrupted, Update all now, Unpair, a project's colour, and a
  /// review's Reopen.
  Refused? pressRefusal;

  /// Pause all as the server does it (S95): refused, its words naming each,
  /// while a live agent is blocked, on an Allow? or its own dialog; else
  /// every live agent's row is held by it, an agent at rest paused at once
  /// and one at work or compacting once its turn or compaction ends
  /// ([turnsEnd]), or at once [now], as its interrupted turn ends, a Pause
  /// all that waits joining in. With [compactFirst], one at rest whose
  /// context is over the idle rule's mark compacts from then on (S708).
  @override
  Future<void> pauseAll({bool now = false, bool compactFirst = false}) async {
    if (pressRefusal case final refusal?) throw refusal;
    pauseAlls.add(now);
    pauseAllsCompactFirst.add(compactFirst);
    bool live(Chat chat) => _pauseTakes(chat);
    final blocks = [
      for (final chat in _chats)
        if (live(chat) &&
            (chat.approvals.isNotEmpty || chat.stop == AgentStop.ownDialog))
          'chat ${chat.id.value} is blocked',
    ];
    if (blocks.isNotEmpty) {
      throw PauseBlocked(
        'nothing paused: answer ${blocks.length > 1 ? 'them' : 'it'} '
        'first · ${blocks.join(' · ')}',
      );
    }
    final at = _clock.now();
    bool busy(Chat chat) =>
        chat.state == AgentState.working || chat.compactingSince != null;
    bool compacts(Chat chat) =>
        compactFirst && (chat.context?.tokens ?? 0) > AgentContext.rule;
    final stopping = [
      for (final chat in _chats)
        if (live(chat) && (now || !busy(chat) && !compacts(chat))) chat,
    ];
    chats = [
      for (final each in _chats)
        if (stopping.any((chat) => chat.id == each.id))
          each.copyWith(
            state: AgentState.idle,
            agentId: null,
            pausedAt: at,
            pausing: false,
            inPauseAll: true,
          )
        else if (live(each))
          each.copyWith(
            pausing: true,
            inPauseAll: true,
            compactingSince: busy(each) ? each.compactingSince : at,
          )
        else
          each,
    ];
    for (final chat in stopping) {
      _lines(chat, at: at, resumed: false);
    }
    // Pause now leaves the pause that stands as it was pulled.
    _tellStops(at: at, compactFirst: now ? null : compactFirst);
  }

  /// Ends the turns and compactions Pause all waits for, [of]'s alone when
  /// given: each agent it holds that is still pausing pauses, as the
  /// server's does once its turn or compaction has ended.
  void turnsEnd({Set<ChatId>? of}) {
    final at = _clock.now();
    final ending = [
      for (final chat in _chats)
        if (chat.inPauseAll && chat.pausing && (of?.contains(chat.id) ?? true))
          chat,
    ];
    chats = [
      for (final each in _chats)
        if (ending.any((chat) => chat.id == each.id))
          each.copyWith(
            state: AgentState.idle,
            agentId: null,
            pausedAt: at,
            pausing: false,
            compactingSince: null,
          )
        else
          each,
    ];
    for (final chat in ending) {
      _lines(chat, at: at, resumed: false);
    }
    _tellStops();
  }

  /// Resume all, and Pause all's Cancel, as the server does it once each
  /// agent is up (S95): each pause Pause all holds short of its end called
  /// off, its agent running on, and each agent it paused resumed, its
  /// coordinator first; answered with those chats.
  @override
  Future<List<ChatId>> resumeAll() async {
    if (pressRefusal case final refusal?) throw refusal;
    resumeAlls++;
    pauseAllTold = _pauseAllTold?.bringing(const []);
    final held = [
      for (final chat in _chats)
        if (chat.inPauseAll) chat,
    ];
    chats = [
      for (final each in _chats)
        if (each.inPauseAll && !each.paused)
          each.copyWith(pausing: false, inPauseAll: false)
        else
          each,
    ];
    for (final chat in [
      ...held.where((chat) => chat.paused && chat.coordinator == null),
      ...held.where((chat) => chat.paused && chat.coordinator != null),
    ]) {
      _resume(chat.id);
    }
    return [for (final chat in held) chat.id];
  }

  /// Each chat Resume tried now (S146), in order.
  final resumedInterrupted = <ChatId>[];

  /// How many times Resume all now was asked (S146).
  var resumeAllsInterrupted = 0;

  /// Each chat Resume all now tried, in order (A180).
  final triedByResumeAll = <ChatId>[];

  /// [chat]'s agent's turn ended short, as the server reads it (S146): its
  /// row carries [interruption], and past its 6 hours
  /// ([Interruption.waitsForYouSince]) its agent reads stopped, as the
  /// server's row then does.
  void endsShort(ChatId chat, Interruption interruption) => chats = [
    for (final each in _chats)
      each.id == chat
          ? each.copyWith(
              state: interruption.waitsForYou
                  ? AgentState.stopped
                  : AgentState.idle,
              stop: interruption.waitsForYou ? AgentStop.interrupted : null,
              running: false,
              word: 'idle',
              interruption: interruption,
            )
          : each,
  ];

  /// [chat]'s agent paused by a restart at [at], as the server keeps it
  /// (S233; startup.md, *The agents after a restart*): its terminal gone,
  /// its thread's pause line saying what stopped it, [why]; and, the
  /// restart having stopped it in its turn, the restart's [interruption],
  /// or one open at the restart, from which it goes on by itself, and past
  /// its 6 hours ([Interruption.waitsForYouSince]) reads stopped, as
  /// [endsShort]'s does; none for one at rest, which stays paused.
  void restartPaused(
    ChatId chat, {
    required DateTime at,
    required String why,
    Interruption? interruption,
  }) {
    final paused = _chats.where((each) => each.id == chat).firstOrNull;
    if (paused == null) return;
    chats = [
      for (final each in _chats)
        each.id == chat
            ? each.copyWith(
                state: (interruption?.waitsForYou ?? false)
                    ? AgentState.stopped
                    : AgentState.idle,
                stop: (interruption?.waitsForYou ?? false)
                    ? AgentStop.interrupted
                    : null,
                agentId: null,
                pausedAt: at,
                running: false,
                background: _ended(each.background),
                interruption: interruption,
              )
            : each,
    ];
    _lines(paused, at: at, resumed: false, why: why);
  }

  /// Resume (S146): the server tries [chat]'s agent at once here, its 6
  /// hours counted again, its next try a minute on, as one that failed
  /// again would read.
  @override
  Future<void> resumeInterrupted(ChatId chat) async {
    if (pressRefusal case final refusal?) throw refusal;
    resumedInterrupted.add(chat);
    _tryAgain(chat);
  }

  /// Resume all now (S146): every interrupted chat tried at once, in the
  /// list's order, but those the server's leaves waiting: a usage limit's,
  /// which goes on at its reset (S219), and a model its plan leaves out,
  /// which waits for your pick of another (S506, A348).
  @override
  Future<List<ChatId>> resumeAllInterrupted() async {
    if (pressRefusal case final refusal?) throw refusal;
    resumeAllsInterrupted++;
    final tried = [
      for (final chat in _chats)
        if (chat.interruption?.cause case final cause?
            when !_heldFromAll.contains(cause))
          chat.id,
    ];
    triedByResumeAll.addAll(tried);
    tried.forEach(_tryAgain);
    return tried;
  }

  /// The causes whose chats Resume all now leaves waiting, as the server's
  /// do ([resumeAllInterrupted]).
  static const _heldFromAll = {
    InterruptionCause.usageLimit,
    InterruptionCause.notInPlan,
  };

  /// How many times Update all now was asked (S147).
  var updateAlls = 0;

  /// Update all now (S147): each agent at rest on an older version moves
  /// onto the one installed here, at once, in the list's order; one at
  /// work stays on its own until its rest.
  @override
  Future<List<ChatId>> updateAll() async {
    if (pressRefusal case final refusal?) throw refusal;
    updateAlls++;
    final moved = [
      for (final chat in _chats)
        if (chat.onOlderVersion && chat.state != AgentState.working) chat.id,
    ];
    chats = [
      for (final each in _chats)
        if (moved.contains(each.id))
          each.copyWith(
            agentVersion: AgentVersion(runs: each.agentVersion!.newer),
          )
        else
          each,
    ];
    return moved;
  }

  void _tryAgain(ChatId chat) {
    final now = _clock.now();
    chats = [
      for (final each in _chats)
        if (each.interruption case final interruption? when each.id == chat)
          each.copyWith(
            state: AgentState.idle,
            interruption: Interruption(
              cause: interruption.cause,
              since: now,
              attempt: interruption.attempt + 1,
              nextTryAt: now.add(const Duration(minutes: 1)),
              resetsAt: interruption.resetsAt,
            ),
          )
        else
          each,
    ];
  }

  /// Takes [message] back from [chat]'s thread, or the thread of it it's in,
  /// as the server deletes it, its send canceled (A228); refused for one
  /// that isn't there, as one another device took back, and for one that
  /// goes again until its Send again is answered.
  @override
  Future<void> cancel(ChatId chat, String message) async {
    cancelled.add((chat, message));
    final kept = _keptOf(chat, message);
    if (kept == null) {
      throw NoMessage('no message $message waiting in chat ${chat.value}');
    }
    if (_goingAgain.contains(message)) {
      throw Refused('message $message is going in already');
    }
    if (kept.message.sendId case final sendId?) {
      fates[sendId] = const SendCanceled();
    }
    _putKept(chat, kept.thread, const [], gone: [message]);
  }

  /// The message of yours [id] in [chat], or in the thread of it that holds
  /// it, and which; null for none.
  ({YourMessage message, ChatThreadId? thread})? _keptOf(
    ChatId chat,
    String id,
  ) {
    YourMessage? among(List<ThreadItem>? items) => items
        ?.whereType<YourMessage>()
        .where((each) => each.id == id)
        .firstOrNull;
    if (among(_threads[chat]) case final message?) {
      return (message: message, thread: null);
    }
    for (final MapEntry(key: thread, value: items) in _threadItems.entries) {
      if (_threadOf(thread)?.chat != chat) continue;
      if (among(items) case final message?) {
        return (message: message, thread: thread);
      }
    }
    return null;
  }

  /// Writes [items] to [chat], or to [thread] of it.
  void _putKept(
    ChatId chat,
    ChatThreadId? thread,
    List<ThreadItem> items, {
    List<String> gone = const [],
  }) => thread == null
      ? write(chat, items, gone: gone)
      : writeToThread(thread, items, gone: gone);

  /// What runs in the background of an agent whose process ends, [listed] while
  /// it ran: nothing, as the server lists it, or null as it lists none.
  BackgroundRuns? _ended(BackgroundRuns? listed) =>
      listed == null ? null : BackgroundRuns.none;

  /// [chat]'s agent ends, for [why], as its terminal's end or its Stop does
  /// it: what of yours waited for it, in the chat and in its threads, stands
  /// Not sent, by its own item, and goes by your hand alone (S766).
  void leaveNotSent(ChatId chat, {String why = 'its agent ended'}) {
    List<YourMessage> left(List<ThreadItem>? items) => [
      for (final item in items ?? const <ThreadItem>[])
        if (item case final YourMessage message
            when message.held && message.notSent == null)
          message.notSentFor(why),
    ];
    chats = [
      for (final each in _chats)
        each.id == chat
            ? each.copyWith(
                agentId: null,
                running: false,
                background: _ended(each.background),
              )
            : each,
    ];
    _starting.remove(chat);
    if (left(_threads[chat]) case final yours when yours.isNotEmpty) {
      write(chat, yours);
    }
    for (final thread in _threadItems.keys.toList()) {
      if (_threadOf(thread)?.chat != chat) continue;
      if (left(_threadItems[thread]) case final yours when yours.isNotEmpty) {
        writeToThread(thread, yours);
      }
    }
  }

  /// The messages Not sent that go again now, their Send again not answered.
  final _goingAgain = <String>{};

  /// Each message Not sent sent again, by its chat and its id, in order.
  final sentAgain = <(ChatId, String)>[];

  /// What the next Send again's answer waits for; none while null.
  Completer<void>? holdSendAgain;

  /// Why the server refuses a Send again; it takes it while null.
  String? sendAgainRefusal;

  /// Whether what's sent again waits for its agent, as for one it starts;
  /// else its line comes at once.
  bool sendAgainWaits = false;

  /// Sends [message] of [chat] again as the server does (S766): what it
  /// kept of it, under its own send's id, goes in, or waits for its agent
  /// again as a new held one, and only then its item goes. Refused, it
  /// stands Not sent with the new reason.
  @override
  Future<void> sendAgain(ChatId chat, String message) async {
    sentAgain.add((chat, message));
    if (holdSendAgain case final hold?) {
      holdSendAgain = null;
      _goingAgain.add(message);
      await hold.future;
      _goingAgain.remove(message);
    }
    final kept = _keptOf(chat, message);
    if (kept == null || kept.message.notSent == null) {
      throw const Refused("this message can't be sent again");
    }
    final (message: was, :thread) = kept;
    if (sendAgainRefusal case final why?) {
      _putKept(chat, thread, [was.notSentFor(why)]);
      throw Refused(why);
    }
    final id = '${sendAgainWaits ? 'held' : 'm'}:${_made++}';
    if (was.sendId case final sendId?) {
      fates[sendId] = sendAgainWaits ? const SendSaved() : SendTyped(id);
    }
    _putKept(chat, thread, [
      YourMessage(
        id: id,
        at: _clock.now(),
        text: was.text,
        images: was.images,
        queued: sendAgainWaits,
        held: sendAgainWaits,
        chips: sendAgainWaits ? was.chips : const [],
        sendId: was.sendId,
        goal: was.goal,
      ),
    ]);
    _putKept(chat, thread, const [], gone: [message]);
  }

  /// Writes [chat]'s pause or resume at [at], in its thread, saying what
  /// stopped its terminal, [why], for a restart's pause (S233), as the
  /// server's pause lines are.
  void _lines(
    Chat chat, {
    required DateTime at,
    required bool resumed,
    String? why,
  }) {
    final what = resumed ? 'resumed' : 'paused';
    write(chat.id, [
      Pause(id: '$what:${_made++}', at: at, resumed: resumed, why: why),
    ]);
  }

  /// The projects as the server lists them now, in the order they were made.
  List<Project> _projects;
  final _projectChanges = StreamController<List<Project>>.broadcast();

  @override
  Stream<List<Project>> watchProjects() => Stream.multi((listener) {
    listener.add(_projects);
    final changes = _projectChanges.stream.listen(listener.add);
    listener.onCancel = changes.cancel;
  });

  /// The projects as the server lists them now.
  List<Project> get projects => _projects;

  /// Replaces the projects, as the server's change.
  set projects(List<Project> projects) {
    _projects = List.unmodifiable(projects);
    _projectChanges.add(_projects);
  }

  /// The repositories with no project yet that New project offers, as Bring
  /// in finds them; none unless set.
  final List<ProjectFolder> _newProjectFolders;

  /// The server's home, which a folder typed under `~` is in.
  final String home;

  /// Each project New project asked for, in order: its folder as typed or
  /// chosen, its name and its colour.
  final madeProjects = <(String, String, Color)>[];

  /// Each folder New project made, as you confirmed it (L243), by its
  /// path under [home], in order.
  final foldersMade = <String>[];

  /// The folders New project can't make, by their path under [home], with
  /// why, in the system's words, as for a file in their way.
  final foldersUnmade = <String, String>{};

  /// Each colour picked for a project, in order.
  final coloursPicked = <(ProjectId, Color)>[];

  /// Each completion asked for, by what was typed, in order.
  final completionsAsked = <String>[];

  /// Whether the completions wait for [complete] before they answer, as
  /// from a server slow to read its folders.
  bool completionsWait = false;

  /// What each next project made, colour kept and list of New project's
  /// folders waits for before it is answered, in order, as from a slow
  /// server: a future that fails fails it, as a dropped connection does.
  final makesWait = <Future<void>>[];
  final coloursWait = <Future<void>>[];
  final foldersWait = <Future<void>>[];
  Completer<void>? _completed;

  /// Lets the completions that wait answer, and the next answer at once.
  void complete() {
    completionsWait = false;
    _completed?.complete();
    _completed = null;
  }

  @override
  Future<List<ProjectFolder>> projectFolders() async {
    if (foldersWait.isNotEmpty) await foldersWait.removeAt(0);
    return [
      for (final folder in _newProjectFolders)
        if (!_projects.any(
          (project) => _underHome(project.folder) == _underHome(folder.folder),
        ))
          folder,
    ];
  }

  /// [typed] with `~` read as [home].
  String _underHome(String typed) => typed == '~' || typed.startsWith('~/')
      ? '$home${typed.substring(1)}'
      : typed;

  /// The folders there are: [folders], the projects', the chats', those of
  /// projects deleted, New project's, and every folder each of them is in.
  Set<String> get _foldersThere {
    final there = <String>{};
    for (final folder in [
      ...folders,
      for (final project in _projects) project.folder,
      for (final chat in _chats) ?chat.folder,
      ..._foldersLeft,
      for (final folder in _newProjectFolders) folder.folder,
    ]) {
      var path = _underHome(folder);
      while (path.length > 1 && there.add(path)) {
        path = path.substring(0, math.max(1, path.lastIndexOf('/')));
      }
    }
    return there;
  }

  /// The folders the server turns from Windows' names, each by the name it
  /// takes, as a server in WSL does; none, as on a Mac (L697).
  final windowsFolders = <String, String>{};

  @override
  Future<String> folderHere(String typed) async =>
      windowsFolders[typed.replaceAll('"', '')] ?? typed;

  /// As the server completes: the folders in [typed]'s own folder whose
  /// names start with its last part, by name, those starting with `.` only
  /// once that part does, each written as typed.
  @override
  Future<List<String>> completeFolder(String typed) async {
    completionsAsked.add(typed);
    if (completionsWait) await (_completed ??= Completer()).future;
    final written = typed == '~'
        ? '~/'
        : typed.substring(0, typed.lastIndexOf('/') + 1);
    if (written.isEmpty) return const [];
    final part = typed == '~' ? '' : typed.substring(written.length);
    final parent = _underHome(written);
    final names =
        [
              for (final folder in _foldersThere)
                if (folder.startsWith(parent) &&
                    folder.length > parent.length &&
                    !folder.substring(parent.length).contains('/'))
                  folder.substring(parent.length),
            ]
            .where((name) => name.startsWith(part))
            .where((name) => !name.startsWith('.') || part.startsWith('.'))
            .toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return [for (final name in names.take(30)) '$written$name'];
  }

  /// As the server makes it: the project holding [folder], or one it is
  /// in, as it is; else a new one at [folder], named [name] or after it, in
  /// [colour]'s shades, at the end of the list. A folder that isn't there
  /// is [NoFolder], in the server's words, or with [makeFolder] made first,
  /// unless it's one of [foldersUnmade], refused with why.
  @override
  Future<Project> makeProject(
    String folder, {
    required String name,
    required Color colour,
    bool makeFolder = false,
  }) => _once(null, () async {
    madeProjects.add((folder, name, colour));
    if (makesWait.isNotEmpty) await makesWait.removeAt(0);
    final path = _underHome(folder);
    if (_projects.where((project) {
          final held = _underHome(project.folder);
          return path == held || path.startsWith('$held/');
        }).firstOrNull
        case final project?) {
      return project;
    }
    if (!_foldersThere.contains(path)) {
      if (!makeFolder) throw NoFolder('no folder at $folder');
      if (foldersUnmade[path] case final why?) {
        throw Refused("couldn't make a folder at $folder: $why");
      }
      foldersMade.add(path);
    }
    return _newProject(
      path,
      name: name.trim().isEmpty ? projectOf(path) : name.trim(),
      palette: ProjectPalette.of(colour),
    );
  });

  /// A new project at [folder], at the end of the list, by an id none had, a
  /// deleted one's neither. In a folder a deleted one left, it has that
  /// folder's files, and none of its chats.
  Project _newProject(
    String folder, {
    required String name,
    required ProjectPalette palette,
  }) {
    final made = Project(
      id: ProjectId(
        _projects.fold(
              _lastDeleted,
              (last, each) => math.max(last, each.id.value),
            ) +
            1,
      ),
      name: name,
      folder: folder,
      palette: palette,
    );
    if (_worktreesLeft.remove(_underHome(folder)) case final left?) {
      _worktrees[made.id] = [
        for (final each in left)
          FilesWorktree(
            path: each.path,
            name: each.name,
            branch: each.branch,
            main: each.main,
            kind: each.kind,
            within: each.within,
          ),
      ];
    }
    projects = [..._projects, made];
    return made;
  }

  /// The last id a project deleted had; and what stays on the machine of each
  /// one deleted: its folder and its chats', and its worktrees, by its folder.
  var _lastDeleted = 0;
  final _foldersLeft = <String>{};
  final _worktreesLeft = <String, List<FilesWorktree>>{};

  /// As the server keeps it: the project in [colour]'s shades, and every
  /// chat of it, on every device.
  @override
  Future<Project> setProjectColour(ProjectId project, Color colour) async {
    if (pressRefusal case final refusal?) throw refusal;
    coloursPicked.add((project, colour));
    if (coloursWait.isNotEmpty) await coloursWait.removeAt(0);
    final palette = ProjectPalette.of(colour);
    final coloured = _projects
        .firstWhere((each) => each.id == project)
        .withPalette(palette);
    projects = [
      for (final each in _projects) each.id == project ? coloured : each,
    ];
    chats = [
      for (final chat in _chats)
        chat.projectId == project ? chat.copyWith(palette: palette) : chat,
    ];
    return coloured;
  }

  /// Each rename asked for, in order: the project and the name.
  final projectRenames = <(ProjectId, String)>[];

  /// What each next rename waits for before anything moves, in order, its
  /// project waiting meanwhile, as for a land or a review running in it:
  /// the work its view names (L199), until its future completes.
  final renamesWaitForWork = <(FolderWork, Future<void>)>[];

  /// What each next rename waits for while it moves, in order, its project
  /// renaming meanwhile, as from a server with agents to pause.
  final renamesWait = <Future<void>>[];

  /// The server's words each next rename is refused in, in order, nothing
  /// moved, as for a name taken or an agent that couldn't pause.
  final renameRefusals = <String>[];

  /// As the server renames it (S129): the project tells its renaming,
  /// waiting first while [renamesWaitForWork] holds one, then moves to
  /// [name] in its folder's parent, and its chats with it, or is refused
  /// in [renameRefusals]' words with nothing changed.
  @override
  Future<Project> renameProject(ProjectId project, String name) async {
    projectRenames.add((project, name));
    final named = name.trim();
    Project now() => _projects.firstWhere((each) => each.id == project);
    void tell(Project told) => projects = [
      for (final each in _projects) each.id == project ? told : each,
    ];
    final from = now().folder;
    final to = '${from.substring(0, from.lastIndexOf('/'))}/$named';
    if (to == from) return now();
    if (renamesWaitForWork.isNotEmpty) {
      final (work, ends) = renamesWaitForWork.removeAt(0);
      tell(
        now().renamed(
          renaming: ProjectRenaming(name: named, waiting: true, waitsFor: work),
        ),
      );
      await ends;
    }
    tell(now().renamed(renaming: ProjectRenaming(name: named)));
    try {
      if (renamesWait.isNotEmpty) await renamesWait.removeAt(0);
      if (renameRefusals.isNotEmpty) throw Refused(renameRefusals.removeAt(0));
    } catch (_) {
      tell(now().renamed(renaming: null));
      rethrow;
    }
    chats = [
      for (final chat in _chats)
        if (chat.projectId != project)
          chat
        else
          chat.copyWith(
            project: named,
            folder: switch (chat.folder) {
              final folder?
                  when folder == from || folder.startsWith('$from/') =>
                '$to${folder.substring(from.length)}',
              final folder => folder,
            },
          ),
    ];
    final renamed = now().renamed(name: named, folder: to, renaming: null);
    tell(renamed);
    return renamed;
  }

  /// The projects archived, reopened and deleted, in order, and each pointed
  /// at a folder, with it.
  final projectArchives = <ProjectId>[];
  final projectReopens = <ProjectId>[];
  final projectDeletes = <ProjectId>[];
  final projectsPointed = <(ProjectId, String, {String? yes})>[];

  /// What an Archive, a Reopen and a Delete of a project, and its pointing
  /// at a folder, wait for before the server takes them, as from a slow one;
  /// done at once unless set.
  Future<void>? projectActsAfter;

  /// The server's words each next one of them is refused in, in order,
  /// nothing changed.
  final projectRefusals = <String>[];

  /// What the count of what goes with a project waits for; done at once
  /// unless set.
  Future<void>? deletionsAfter;

  /// How each folder suits a project whose own is gone, by its path under
  /// [home]; one not named is the same repository where there is a folder,
  /// and no folder otherwise.
  final folderFit = <String, FolderFit>{};

  void _tellProject(ProjectId project, Project Function(Project told) make) =>
      projects = [
        for (final each in _projects) each.id == project ? make(each) : each,
      ];

  Future<void> _takesProjectAct() async {
    await projectActsAfter;
    if (projectRefusals.isNotEmpty) throw Refused(projectRefusals.removeAt(0));
  }

  /// As the server archives it (S837): it, and each of its chats not
  /// archived already, from the one instant.
  @override
  Future<void> archiveProject(ProjectId project) async {
    projectArchives.add(project);
    await _takesProjectAct();
    final now = _clock.now();
    final away = {
      for (final chat in _chats)
        if (chat.projectId == project && !chat.archived) chat.id,
    };
    _tellProject(project, (each) => each.archivedSince(now));
    chats = [
      for (final chat in _chats)
        if (away.contains(chat.id))
          chat.copyWith(
            state: AgentState.idle,
            agentId: null,
            pausedAt: chat.pausedAt ?? now,
            asleep: false,
            archivedAt: now,
          )
        else
          chat,
    ];
    _endTerminalsOf(away);
  }

  /// As the server reopens it (S837): with the chats its Archive put away,
  /// and none archived before.
  @override
  Future<void> reopenProject(ProjectId project) async {
    projectReopens.add(project);
    await _takesProjectAct();
    final back = _projects.firstWhere((each) => each.id == project);
    final chats = [
      for (final chat in _chats)
        if (back.putAway(chat))
          chat.copyWith(
            agentId: _newAgent('reopened', chat.id),
            pausedAt: null,
            archivedAt: null,
          )
        else
          chat,
    ];
    _tellProject(project, (each) => each.archivedSince(null));
    this.chats = chats;
  }

  /// Brings [project] back as one of its chats is reopened by itself, or a
  /// new one starts in it: with that chat alone.
  void _bringBack(ProjectId? project) {
    if (project == null) return;
    if (!_projects.any((each) => each.id == project && each.archived)) return;
    _tellProject(project, (each) => each.archivedSince(null));
  }

  @override
  Future<ProjectDeletion> projectDeletion(ProjectId project) async {
    await deletionsAfter;
    final its = [
      for (final chat in _chats)
        if (chat.projectId == project) chat,
    ];
    return ProjectDeletion(
      chats: its.where((chat) => chat.coordinator == null).length,
      decisions: _decisions.where((each) => each.project == project).length,
      pages: _pages
          .where(
            (page) => page.project == project && !page.dropped && !page.review,
          )
          .length,
      notes: _projects.firstWhere((each) => each.id == project).notes,
    );
  }

  /// As the server deletes it (S837): with its chats, its decisions, its pages
  /// and its notes, as its question counts them ([projectDeletion]). Its folder
  /// stays as it is, with its files, for a new project to be made there.
  @override
  Future<void> deleteProject(ProjectId project) async {
    projectDeletes.add(project);
    await _takesProjectAct();
    final deleting = _projects.where((each) => each.id == project).firstOrNull;
    if (deleting == null) return;
    final gone = {
      for (final chat in _chats)
        if (chat.projectId == project) chat.id,
    };
    _lastDeleted = math.max(_lastDeleted, project.value);
    _foldersLeft.addAll([
      deleting.folder,
      for (final chat in _chats)
        if (gone.contains(chat.id)) ?chat.folder,
    ]);
    if (_worktrees.remove(project) case final left?) {
      _worktreesLeft[_underHome(deleting.folder)] = left;
    }
    filesWriters.updateAll((_, chat) => gone.contains(chat) ? null : chat);
    chats = [
      for (final chat in _chats)
        if (!gone.contains(chat.id)) chat,
    ];
    _endTerminalsOf(gone);
    decisions = [
      for (final each in _decisions)
        if (each.project != project) each,
    ];
    agentPages = [
      for (final each in _pages)
        if (each.project != project) each,
    ];
    _notes.remove(project);
    projects = [
      for (final each in _projects)
        if (each.id != project) each,
    ];
  }

  @override
  Future<FolderFit> folderFits(ProjectId project, String folder) async {
    final path = _underHome(await folderHere(folder));
    return folderFit[path] ??
        (_foldersThere.contains(path) ? const FolderFit() : FolderFit.none);
  }

  /// As the server points it (S837): it stands at [folder], and its chats
  /// with it, once [yes] answers what that folder asks as it is now.
  @override
  Future<Project> pointProjectAt(
    ProjectId project,
    String folder, {
    String? yes,
  }) async {
    projectsPointed.add((project, folder, yes: yes));
    await _takesProjectAct();
    final path = _underHome(await folderHere(folder));
    if (folderFit[path] case FolderFit(
      :final asks?,
      :final holds,
    ) when holds != yes) {
      throw Refused(asks);
    }
    final from = _projects.firstWhere((each) => each.id == project).folder;
    _tellProject(project, (each) => each.standingAt(path));
    chats = [
      for (final chat in _chats)
        if (chat.projectId != project)
          chat
        else
          chat.copyWith(
            folder: switch (chat.folder) {
              final folder?
                  when folder == from || folder.startsWith('$from/') =>
                '$path${folder.substring(from.length)}',
              final folder => folder,
            },
          ),
    ];
    return _projects.firstWhere((each) => each.id == project);
  }

  /// The projects [chats] are in, as the server lists them when none are
  /// set: in the order they were made, each named, coloured and placed as
  /// its first chat has it.
  static List<Project> _projectsOf(List<Chat> chats) {
    final projects = <ProjectId, Project>{};
    for (final chat in chats) {
      final id = chat.projectId;
      if (id == null || projects.containsKey(id)) continue;
      projects[id] = Project(
        id: id,
        name: chat.project,
        folder: chat.folder ?? '',
        palette: chat.palette,
      );
    }
    return projects.values.toList()
      ..sort((a, b) => a.id.value.compareTo(b.id.value));
  }

  /// The project a chat started in [folder] joins, as the server places it:
  /// the project of that folder, else that of a chat in it, else a new one,
  /// named after the folder, in teal, at the end of the list.
  Project _projectFor(String folder) {
    if (_projects.where((p) => p.folder == folder).firstOrNull
        case final project?) {
      return project;
    }
    if (_chats
            .where((c) => c.folder == folder && c.projectId != null)
            .firstOrNull
        case final chat?) {
      return Project(
        id: chat.projectId!,
        name: chat.project,
        folder: folder,
        palette: chat.palette,
      );
    }
    return _newProject(
      folder,
      name: projectOf(folder),
      palette: ProjectPalette.teal,
    );
  }

  /// Each project's notes, in the order they were made.
  final Map<ProjectId, List<Note>> _notes;

  /// The ids of the notes deleted, which a save is refused as gone.
  final _gone = <String>{};

  /// Those of them that went to GitHub as an issue.
  final _posted = <String>{};

  /// Each change of a note's title, words or pictures that the server took,
  /// from any device, as the note stood after it.
  final savedNotes = <Note>[];

  /// The revision each note's title and its words were last written at, and
  /// when, by the note's id: an older one's, as it was last saved.
  final _noteClocks = <String, _NoteClock>{};

  /// Each note deleted, by its id, in order.
  final deletedNotes = <String>[];

  /// [project]'s notes as the server lists them, the last updated first:
  /// a flag only while its block, of its id, stands in its chat's state,
  /// or while that state has no block of its id.
  @override
  Future<List<Note>> notes(ProjectId project) async => [
    for (final note in [...?_notes[project]])
      if (_flagStands(note)) _asTold(note),
  ]..sort((a, b) => _dateOf(b).compareTo(_dateOf(a)));

  /// Whether [note] stands: yours always, a flag while its chat's state
  /// doesn't hold its block dropped.
  bool _flagStands(Note note) => switch (note.by) {
    null => true,
    NoteBy(:final chat) => stateOf(chat).blockOf(note.id)?.droppedAt == null,
  };

  /// Drops the flag [note]'s block in its chat's state, as the server takes
  /// a flag out of both places at once (flags.md).
  void _dropFlagOf(Note note) {
    final by = note.by;
    if (by == null) return;
    final state = stateOf(by.chat);
    final block = state.blockOf(note.id);
    if (block == null || block.droppedAt != null) return;
    tellState(
      by.chat,
      state.copyWith(
        blocks: [
          for (final each in state.blocks)
            each.id == note.id ? each.copyWith(droppedAt: _clock.now()) : each,
        ],
      ),
    );
  }

  /// The files and folders the server finds in the projects, by their whole
  /// paths, each as a post for its own project names it, `lib/greeting.dart`
  /// of kestrel, which [gitHubWords] answers from, beside those of each
  /// worktree told ([tellWorktrees]).
  @override
  Future<String> gitHubWords(ProjectId project, String words) async {
    if (lacks.contains('projects.gitHubWords')) {
      throw const ServerLacks('projects.gitHubWords');
    }
    await _waitFirst(gitHubWordsWait);
    return _onGitHub(project, words);
  }

  String _onGitHub(ProjectId project, String words) => words
      .replaceAllMapped(writtenMentions, (match) => match[1]!)
      .replaceAllMapped(RegExp(r'#(?:"(/[^"]+)"|(/\S+))'), (match) {
        final path = match[1] ?? match[2]!;
        for (final MapEntry(key: of, value: worktrees) in _worktrees.entries) {
          for (final worktree in worktrees) {
            if (!path.startsWith('${worktree.path}/')) continue;
            final within = path.substring(worktree.path.length + 1);
            final name = _projects.firstWhere((each) => each.id == of).name;
            return of == project ? '`$within`' : '`$name/$within`';
          }
        }
        return '`${path.split('/').last}`';
      });

  /// Your home folder, in each way its paths are written on the server's
  /// computer ([homeFolders]).
  var homes = const ['/home/you'];

  @override
  Future<List<String>> homeFolders() async => homes;

  /// Each issue Post as an issue asked for, in order: the note, its title
  /// and its body.
  final postedIssues = <(String, {String title, String body})>[];

  /// Why GitHub refuses the next issue, in its words; none while it posts.
  String? issueRefusal;

  /// What GitHub's answer to each issue you post waits for; none unless set.
  Future<void>? issuePostHeld;

  /// Posts an issue as the server does: numbered after the repository's
  /// last, #41 first, the note gone, a flag from its chat's state too. A
  /// project with no repository on GitHub, or [issueRefusal], refuses it.
  @override
  Future<PostedIssue> postIssue(
    String note, {
    required String title,
    required String body,
    String? sendId,
    bool holdsPictures = false,
  }) => _once(sendId, () async {
    postedIssues.add((note, title: title, body: body));
    await issuePostHeld;
    final posted = _notes.values
        .expand((notes) => notes)
        .where((each) => each.id == note)
        .firstOrNull;
    if (posted == null) throw const Refused('That note is gone.');
    final repository = _projects
        .where((project) => project.id == posted.project)
        .firstOrNull
        ?.gitHub;
    if (repository == null) {
      throw const Refused('This project has no repository on GitHub.');
    }
    if (issueRefusal case final why?) throw Refused(why);
    final number = 40 + postedIssues.length;
    final url = 'https://github.com/$repository/issues/$number';
    final stays = posted.images.isNotEmpty || holdsPictures;
    if (stays) {
      _changeNote(
        note,
        null,
        (kept, clock, now) => (
          note: kept.copyWith(text: '${kept.text.trimRight()}\n\n$url'),
          title: null,
          words: now,
          write: null,
        ),
      );
    } else {
      await deleteNote(note);
      _posted.add(note);
    }
    return PostedIssue(number: number, url: Uri.parse(url), noteStays: stays);
  });

  static DateTime _dateOf(Note note) =>
      note.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  /// Each note's images the server keeps, by the note's id and the image's
  /// (L114).
  final Map<(String, String), Uint8List> _noteImages;

  /// The ids of note [note]'s images the server keeps, in the order they
  /// came.
  List<String> noteImagesOf(String note) => [
    for (final (owner, id) in _noteImages.keys)
      if (owner == note) id,
  ];

  static int _revisionOf(Note note) =>
      note.rev ?? _dateOf(note).millisecondsSinceEpoch;

  /// [note] as the server tells it, with its revision and which of its pictures
  /// each is, read off one that no app has changed since they came.
  static Note _asTold(Note note) {
    final placements = NoteParts.placementsOf(note);
    return note.copyWith(
      rev: _revisionOf(note),
      images: [
        for (final (index, image) in note.images.indexed)
          switch (image.id) {
            final id? => NoteImage.kept(
              id,
              image: image.image,
              placement: placements[index],
            ),
            null => image,
          },
      ],
    );
  }

  /// Takes [change], one of the note [note]'s this app makes, as it gets here:
  /// a server that's slow, or out of reach, takes it another way in a test.
  @protected
  Future<Note> takesNoteChange(String note, Future<Note> Function() change) =>
      change();

  /// Writes the note [id]'s title as the server does (A608): over one typed
  /// after it on another device, by [typed], the note stays as it is.
  @override
  Future<Note> setNoteTitle(
    String id,
    ProjectId project,
    String title, {
    DraftPlace? box,
    DraftTyped? typed,
  }) => takesNoteChange(
    id,
    () => _from(
      box,
      null,
      () async => _changeNote(id, project, (note, clock, now) {
        if (_lastWrites.isOld((id, 'title'), typed?.write)) return null;
        final at = typedWhen(clock.title, typed, now);
        if (at == null || note.title == title) return null;
        return (
          note: note.copyWith(title: title),
          title: at,
          words: null,
          write: typed?.write,
        );
      }),
    ),
  );

  /// Writes the note [id]'s words as [setNoteTitle] does its title.
  @override
  Future<Note> setNoteWords(
    String id,
    ProjectId project,
    BoxDraft words, {
    DraftPlace? box,
    DraftTyped? typed,
  }) => takesNoteChange(
    id,
    () => _from(
      box,
      null,
      () async => _changeNote(id, project, (note, clock, now) {
        if (_lastWrites.isOld((id, 'words'), typed?.write)) return null;
        final at = typedWhen(clock.words, typed, now);
        if (at == null) return null;
        final written = note.withWords(words);
        if (_readsAs(written, note)) return null;
        return (note: written, title: null, words: at, write: typed?.write);
      }),
    ),
  );

  static bool _readsAs(Note one, Note other) =>
      one.text == other.text &&
      listEquals(one.chips, other.chips) &&
      listEquals(NoteParts.placementsOf(one), NoteParts.placementsOf(other));

  /// Puts [image] in the note [id] as the server does, once it's up.
  @override
  Future<Note> addNotePicture(
    String id,
    ProjectId project,
    String placement,
    YourImage image, {
    required String after,
    DraftPlace? box,
  }) => takesNoteChange(id, () async {
    final up = image.id == null ? await putUpImage(image) : null;
    return _from(
      box,
      null,
      () async => _changeNote(id, project, (note, clock, now) {
        if (NoteParts.placementsOf(note).contains(placement)) return null;
        final kept = NoteImage.kept(
          _keepNoteImage(
            id,
            now,
            image.read ? image.withId(null) : image.withId(up ?? image.id),
          ),
          placement: placement,
        );
        return (
          note: note.withPicture(placement, kept, after: after),
          title: null,
          words: null,
          write: null,
        );
      }),
    );
  });

  @override
  Future<Note> takeNotePicture(String id, String placement) => takesNoteChange(
    id,
    () async => _changeNote(id, null, (note, clock, now) {
      if (!NoteParts.placementsOf(note).contains(placement)) return null;
      return (
        note: note.withoutPicture(placement),
        title: null,
        words: null,
        write: null,
      );
    }),
  );

  /// The note [id] as [change] leaves it, with when its title and its words
  /// were typed, null for one it didn't write, by which [DraftWrite]; as it was
  /// where it gives none.
  /// One that isn't there starts empty in [startsIn], and one deleted is gone.
  Note _changeNote(
    String id,
    ProjectId? startsIn,
    ({Note note, DateTime? title, DateTime? words, DraftWrite? write})?
    Function(Note note, _NoteClock clock, DateTime now)
    change,
  ) {
    if (_gone.contains(id)) {
      throw NoteGone('That note was deleted.', issue: _posted.contains(id));
    }
    final now = _clock.now();
    final had = _notes.values
        .expand((notes) => notes)
        .where((note) => note.id == id)
        .firstOrNull;
    if (had == null &&
        (startsIn == null || !_projects.any((each) => each.id == startsIn))) {
      throw const Refused('That project is gone.');
    }
    final note = had == null
        ? Note(
            id: id,
            project: startsIn!,
            updatedAt: now,
            rev: now.millisecondsSinceEpoch,
          )
        : _asTold(had);
    final typed = had == null
        ? (version: 0, at: DateTime.fromMillisecondsSinceEpoch(0), write: null)
        : (version: note.rev!, at: _dateOf(note), write: null);
    final clock = _noteClocks[id] ??= (title: typed, words: typed);
    final changed = change(note, clock, now);
    if (changed == null && had != null) return note;
    final rev = note.rev! + 1;
    final write = changed?.write;
    _noteClocks[id] = (
      title: switch (changed?.title) {
        final at? => (version: rev, at: at, write: write),
        null => clock.title,
      },
      words: switch (changed?.words) {
        final at? => (version: rev, at: at, write: write),
        null => clock.words,
      },
    );
    final kept = (changed?.note ?? note).copyWith(
      updatedAt: now,
      rev: rev,
      writes: (
        title: _noteClocks[id]!.title.write,
        words: _noteClocks[id]!.words.write,
      ),
    );
    final named = {for (final image in kept.images) image.id};
    _noteImages.removeWhere(
      (key, _) => key.$1 == id && !named.contains(key.$2),
    );
    final notes = _notes.putIfAbsent(kept.project, () => []);
    final index = notes.indexWhere((each) => each.id == id);
    if (index < 0) {
      notes.add(kept);
    } else {
      notes[index] = kept;
    }
    _tellNotes([kept.project]);
    savedNotes.add(kept);
    return kept;
  }

  /// Saves [note] whole as the server does, from an app of before A608 on
  /// another device: new, or over the one with its id, dated by the clock; one
  /// deleted is refused. A title or words that differ are typed now. Its new
  /// images are kept by ids of their own, named as the server names them, and
  /// one it kept that the note no longer names goes (L114).
  @override
  Future<Note> saveNote(Note note, {DraftPlace? box}) =>
      _from(box, null, () => _savesWhole(note));

  Future<Note> _savesWhole(Note note) async {
    // Its new images go up first, as the server's do.
    for (final NoteImage(:id, :image) in note.images) {
      if (id == null && image != null && image.id == null) {
        await putUpImage(image);
      }
    }
    final saved = _changeNote(note.id, note.project, (had, clock, now) {
      final ids = [
        for (final image in note.images)
          switch (image) {
            NoteImage(:final id?) => id,
            NoteImage(:final image?) => _keepNoteImage(note.id, now, image),
            _ => throw StateError('an image with neither id nor bytes'),
          },
      ];
      final placements = placementsFor(ids, NoteParts.of(had).pictures);
      final whole = had.copyWith(
        title: note.title,
        text: note.text,
        chips: note.chips,
        images: [
          for (final (index, id) in ids.indexed)
            NoteImage.kept(id, placement: placements[index]),
        ],
      );
      return (
        note: whole,
        title: whole.title == had.title ? null : now,
        words: _readsAs(whole, had) ? null : now,
        write: null,
      );
    });
    return saved.copyWith(images: keptImagesOf(note, saved.images));
  }

  /// Keeps [image] with note [note]'s, as of [at], and returns its id.
  String _keepNoteImage(String note, DateTime at, YourImage image) {
    var id = _imageIdOf(at.toUtc(), image.name);
    while (_noteImages.containsKey((note, id))) {
      at = at.add(const Duration(milliseconds: 1));
      id = _imageIdOf(at, image.name);
    }
    _noteImages[(note, id)] = boxDrafts.bytesOf(image);
    return id;
  }

  Future<Uint8List> _noteImage(String note, String id) async =>
      _noteImages[(note, id)] ??
      (throw StateError('no image $id in note $note'));

  /// Deletes the note [id] as the server does: it leaves its project's
  /// notes and count, with its images, and its id is never saved again.
  @override
  Future<void> deleteNote(String id) async {
    deletedNotes.add(id);
    _gone.add(id);
    _noteImages.removeWhere((key, _) => key.$1 == id);
    for (final MapEntry(key: project, value: notes) in _notes.entries) {
      final gone = notes.where((note) => note.id == id).firstOrNull;
      if (gone == null) continue;
      notes.removeWhere((note) => note.id == id);
      _dropFlagOf(gone);
      _tellNotes([project]);
    }
  }

  /// Moves the note [id] to [project] as the server does (S501): it leaves
  /// its project's notes and count, and stands in [project]'s, as it was,
  /// its images kept by their ids, both projects told with their counts
  /// and the clock's time as when a note last moved. One there already stays; one deleted,
  /// or a project that isn't, is refused.
  @override
  Future<Note> moveNote(String id, ProjectId project) async {
    if (_gone.contains(id)) throw const Refused('That note was deleted.');
    if (!_projects.any((each) => each.id == project)) {
      throw const Refused('That project is gone.');
    }
    for (final from in [..._notes.keys]) {
      final notes = _notes[from]!;
      final note = notes.where((each) => each.id == id).firstOrNull;
      if (note == null) continue;
      if (from == project) return _asTold(note);
      notes.removeWhere((each) => each.id == id);
      final moved = _asTold(
        note,
      ).copyWith(project: project, rev: _revisionOf(note) + 1);
      final typed = (
        version: _revisionOf(note),
        at: _dateOf(note),
        write: null,
      );
      _noteClocks[id] ??= (title: typed, words: typed);
      _notes.putIfAbsent(project, () => []).add(moved);
      _tellNotes([from, project]);
      return moved;
    }
    throw const Refused('That note is gone.');
  }

  /// Tells the [changed] projects as the server does once notes of theirs
  /// changed, came or went: with their count, and when that was, each time
  /// later than the one before.
  void _tellNotes(List<ProjectId> changed) {
    final at = _clock.now();
    projects = [
      for (final each in _projects)
        if (changed.contains(each.id))
          each.withNotes(_notes[each.id]?.length ?? 0).withNoteMoved(
            switch (each.notesMovedAt) {
              final last? when !at.isAfter(last) => last.add(
                const Duration(microseconds: 1),
              ),
              _ => at,
            },
          )
        else
          each,
    ];
  }

  /// The decisions as the server lists them now, in the order they were
  /// opened.
  List<Decision> _decisions;
  final _decisionChanges = StreamController<List<Decision>>.broadcast();

  @override
  Stream<List<Decision>> watchDecisions() => Stream.multi((listener) {
    StreamSubscription<List<Decision>>? changes;
    var cancelled = false;
    listener.onCancel = () {
      cancelled = true;
      return changes?.cancel();
    };
    void start() {
      if (cancelled) return;
      listener.add(_rowsSent(_decisions));
      changes = _decisionChanges.stream.map(_rowsSent).listen(listener.add);
    }

    final held = decisionsHeld;
    if (held == null) return start();
    unawaited(held.then((_) => start()));
  });

  /// What every watch of the decisions waits for, while it's set, before
  /// the server lists them, as from a slow server.
  Future<void>? decisionsHeld;

  /// [rows] as the server sends them: each with its question, its latest
  /// version's, read as it's sent (`Decision.question`), one that names
  /// its own as it stands.
  List<Decision> _rowsSent(List<Decision> rows) => List.unmodifiable([
    for (final row in rows)
      switch (_views[row.id]?.question) {
        final question? when row.question.isEmpty && question.isNotEmpty =>
          row.copyWith(question: question),
        _ => row,
      },
  ]);

  /// The decisions as the server lists them now.
  List<Decision> get decisions => _decisions;

  /// Replaces the decisions, as the server tells each change to their rows.
  set decisions(List<Decision> decisions) {
    _decisions = List.unmodifiable(decisions);
    _decisionChanges.add(_decisions);
  }

  /// Each decision's view as the server has it now, its latest version's.
  final Map<DecisionId, DecisionView> _views;
  final _viewChanges = StreamController<(DecisionId, DecisionView)>.broadcast();

  /// Each decision whose view was watched, in order, as often as it was.
  final watchedViews = <DecisionId>[];

  /// Each decision's older versions, by its id and their numbers, as the
  /// server keeps them: their blocks, with the thread and captures as they
  /// were given.
  final Map<(DecisionId, int), DecisionView> _versions;

  /// Each watch of one of a decision's versions, by its id and the version
  /// asked for, in order.
  final watchedVersions = <(DecisionId, int)>[];

  /// A decision this backend has no view of ends its watch with an error,
  /// as the server's answer does, and so does a version it doesn't have.
  /// An older version's watch gives it once.
  /// The reads of a decision's older versions, by its id and the version's
  /// number, that come once their future does, as a slow server's would;
  /// each waits once.
  final decisionVersionsWait = <(DecisionId, int), Future<void>>{};

  @override
  Stream<DecisionView> watchDecision(DecisionId id, {int? version}) =>
      Stream.multi((listener) {
        final latest = _views[id];
        if (version != null) watchedVersions.add((id, version));
        if (version != null && version != latest?.version) {
          final older = _versions[(id, version)];
          if (older == null) {
            listener
              ..addError(StateError('no v$version of decision ${id.value}'))
              ..close();
            return;
          }
          if (decisionVersionsWait.remove((id, version)) case final wait?) {
            wait.then((_) => listener.add(older));
            return;
          }
          listener.add(older);
          return;
        }
        watchedViews.add(id);
        StreamSubscription<(DecisionId, DecisionView)>? changes;
        var cancelled = false;
        listener.onCancel = () {
          cancelled = true;
          return changes?.cancel();
        };
        void start() {
          if (cancelled) return;
          final view = _views[id];
          if (view == null) {
            listener
              ..addError(StateError('no decision ${id.value}'))
              ..close();
            return;
          }
          listener.add(view);
          changes = _viewChanges.stream
              .where((change) => change.$1 == id)
              .listen((change) => listener.add(change.$2));
        }

        final held = decisionViewHeld;
        if (held == null) return start();
        unawaited(held.then((_) => start()));
      });

  /// What every watch of a decision's latest version waits for, while it's
  /// set, before the server sends it, as from a slow server.
  Future<void>? decisionViewHeld;

  /// Forgets decision [id]'s view, as a server that can't read it: each
  /// watch of its latest version fails from now on, until [tellView] gives
  /// it one.
  void forgetDecisionView(DecisionId id) => _views.remove(id);

  /// What the server's find gives for each text and project, null for
  /// every project's: none found unless set.
  final Map<(String, ProjectId?), List<DecisionMatch>> _finds;

  /// What the server's find gives for each text in each chat's Decisions,
  /// where its chat's are kept: none found unless set.
  final Map<(String, ChatId), List<DecisionMatch>> _chatFinds;

  /// Each find asked in a project or in every project, its text and its
  /// project, in order.
  final finds = <(String, ProjectId?)>[];

  /// What a find of a text waits for before it answers, when set, as over
  /// a slow connection.
  final findsAfter = <String, Future<void>>{};

  @override
  Future<List<DecisionMatch>> findDecisions(
    String text, {
    required ProjectId? project,
    ChatId? chat,
  }) async {
    if (chat == null) finds.add((text, project));
    await findsAfter[text];
    return (chat == null
            ? _finds[(text, project)]
            : _chatFinds[(text, chat)]) ??
        const [];
  }

  /// Sets what a find of [text] in [project], or in every project when
  /// null, gives from now on.
  void setFind(String text, ProjectId? project, List<DecisionMatch> found) =>
      _finds[(text, project)] = found;

  /// Decision [id] as the server holds it now, its latest version with its
  /// thread; none where it was given none.
  DecisionView? decisionViewOf(DecisionId id) => _views[id];

  /// Tells each watch of decision [id] its [view], as the server tells a new
  /// entry of its thread or a change to its captures.
  void tellView(DecisionId id, DecisionView view) {
    _views[id] = view;
    _viewChanges.add((id, view));
  }

  /// Patches decision [id] to [view], a new version, as the server does: its
  /// row's latest version changes, and its view, which watches started
  /// before don't get, as the server gives a version only as a watch opens.
  void patch(DecisionId id, DecisionView view) {
    _views[id] = view;
    decisions = [
      for (final decision in _decisions)
        decision.id == id
            ? decision.copyWith(latestVersion: view.version)
            : decision,
    ];
  }

  /// Each decision's captures, by its id and their names.
  final Map<(DecisionId, String), Uint8List> _captures;

  /// Each capture read, by its decision and its name, in order.
  final capturesRead = <(DecisionId, String)>[];

  /// What each capture's picture waits for before it comes, as from a PC far
  /// away; at once unless set.
  Future<void>? capturesAfter;

  @override
  Future<Uint8List> capture(DecisionId id, String name) async {
    capturesRead.add((id, name));
    await capturesAfter;
    return _captures[(id, name)] ??
        (throw StateError('no capture $name of decision ${id.value}'));
  }

  /// Puts [bytes] as decision [id]'s capture [name], over one of that name.
  void setCapture(DecisionId id, String name, Uint8List bytes) =>
      _captures[(id, name)] = bytes;

  /// Your notes and answers as the server took them, in order: each one's
  /// decision and the entry it made.
  final decided = <(DecisionId, DecisionEntry)>[];

  /// What your notes and answers wait for before the server takes them,
  /// when set, as over a slow connection.
  Future<void>? decidedAfter;

  /// Why the server refuses what you give each decision, in its words, as it
  /// refuses an answer to one settled meanwhile; none is refused unless
  /// named.
  final refusals = <DecisionId, String>{};

  /// Each decision the window told it you saw, in order, with the version
  /// it showed, when it said.
  final seen = <(DecisionId, int?)>[];

  @override
  Future<DecisionEntry> noteDecision(
    DecisionId id, {
    required int version,
    required String pin,
    required String text,
    String? path,
    String? element,
    String? address,
    int? pageVersion,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () {
    if (chips.isNotEmpty) chipsSent.add((id, chips));
    final kept = trimmedWithChips(text, chips);
    return _take(
      id,
      (number, _) => DecisionEntry(
        id: 'n$number',
        kind: DecisionEntryKind.note,
        at: _clock.now(),
        pin: pin,
        path: path,
        element: element,
        address: address,
        pageVersion: pageVersion,
        version: version,
        text: kept.text,
        images: _keptOnDecision(id, images),
        chips: kept.chips,
        sendId: _carried(sendId),
      ),
    );
  });

  /// Keeps [images], your note's on decision [id], with its chat's, as the
  /// server does (S84), and returns their ids, in order.
  List<String> _keptOnDecision(DecisionId id, List<YourImage> images) =>
      _keepImages(_decisions.firstWhere((each) => each.id == id).chat, images);

  /// Each decision the window answered with its page's notes, as a
  /// question of a page whose notes go together, in order (S136).
  final answeredWithNotes = <DecisionId>[];

  @override
  Future<DecisionEntry> answerDecision(
    DecisionId id, {
    required int version,
    required List<String> options,
    String? note,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    bool withNotes = false,
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () {
    if (withNotes) answeredWithNotes.add(id);
    if (chips.isNotEmpty) chipsSent.add((id, chips));
    final kept = trimmedWithChips(note ?? '', chips);
    return _take(
      id,
      (number, replaces) => DecisionEntry(
        id: 'n$number',
        kind: DecisionEntryKind.answer,
        at: _clock.now(),
        version: version,
        options: List.unmodifiable(options),
        text: kept.text.isEmpty ? null : kept.text,
        images: _keptOnDecision(id, images),
        chips: kept.chips,
        deletes: replaces,
        sendId: _carried(sendId),
      ),
      withNotes: withNotes,
    );
  });

  /// Takes the entry [made] makes as the server does, once [decidedAfter]
  /// lets it, numbered after decision [id]'s talk, the notes you deleted
  /// included, and given your answer that waits with its page's notes, if
  /// any, which an answer replaces: its view's thread gains it, and its
  /// chat a line for it. On a page's question whose page's notes go
  /// together, a note waits, with no line and no turn to its agent, and so
  /// does an answer [withNotes], the decision waiting on no one with it
  /// (S136); an answer without sends what waits before it (S81). One
  /// [refusals] names is refused.
  Future<DecisionEntry> _take(
    DecisionId id,
    DecisionEntry Function(int number, String? replaces) made, {
    bool withNotes = false,
  }) async {
    await decidedAfter;
    if (refusals[id] case final reason?) throw Refused(reason);
    var decision = _decisions.where((each) => each.id == id).firstOrNull;
    final view = _views[id];
    if (decision == null || view == null) {
      throw Refused('no decision ${id.value}');
    }
    final together = _pageOfQuestion(decision)?.notes == PageNotes.together;
    final waiting = together ? _waitingAnswerIn(decision, view) : null;
    final number = _nextInDecision(id, view);
    final entry = made(number, waiting?.id);
    final waits = together && withNotes;
    if (together && entry.kind == DecisionEntryKind.answer && !waits) {
      _sendQuestionNotes(decision, upTo: number);
      decision = _decisions.firstWhere((each) => each.id == id);
    }
    decided.add((id, entry));
    tellView(id, _views[id]!.gained(entry));
    // Its agent's replies before it are new to you no more (L606).
    if (decision.replyUnseen) {
      decisions = [
        for (final each in _decisions)
          each.id == id ? each.copyWith(replyUnseen: false) : each,
      ];
      decision = _decisions.firstWhere((each) => each.id == id);
    }
    // Yours on a closed one reopens it as its agent gets it (A383): at
    // once, or once its page's notes are sent.
    final reopens = !decision.open && entry.kind == DecisionEntryKind.note;
    if (reopens) _reopening.add((id, entry.id!));
    if (together &&
        entry.kind == DecisionEntryKind.note &&
        decision.unsent(number)) {
      return entry;
    }
    // Your answer that waits with the page's notes: the decision waits on
    // no one, with it, until Send notes.
    if (waits && entry.kind == DecisionEntryKind.answer) {
      final titles = {
        for (final option in view.options) option.id: option.title ?? '',
      };
      decisions = [
        for (final each in _decisions)
          each.id == id
              ? each.copyWith(
                  waitsOn: () => null,
                  waitsSince: () => null,
                  answered: () => [
                    for (final option in entry.options)
                      TitledOption(option, titles[option] ?? ''),
                  ],
                )
              : each,
      ];
      return entry;
    }
    // An open decision waits on its agent from then on, with your answer
    // when it is one, which its options' titles name (S76); a closed one
    // your note reopened, with your note.
    if (reopens) {
      decisions = [
        for (final each in _decisions) each.id == id ? _reopened(each) : each,
      ];
    } else if (decision.open) {
      final titles = {
        for (final option in view.options) option.id: option.title ?? '',
      };
      decisions = [
        for (final each in _decisions)
          each.id == id
              ? each.copyWith(
                  waitsOn: () => WaitsOn.agent,
                  waitsSince: () => null,
                  answered: entry.kind == DecisionEntryKind.answer
                      ? () => [
                          for (final option in entry.options)
                            TitledOption(option, titles[option] ?? ''),
                        ]
                      : null,
                )
              : each,
      ];
    }
    write(decision.chat, [
      DecisionLine(
        id: 'decision:${id.value}:${entry.id}',
        at: entry.at,
        decision: id,
        entry: entry,
      ),
    ]);
    _giveOwed(decision.chat);
    return entry;
  }

  /// Your notes written on a closed decision, by its id and theirs, each of
  /// which reopens it as its agent gets it (A383), as the server marks them.
  final _reopening = <(DecisionId, String)>{};

  /// [decision], closed, open again as your note reopened it (A383):
  /// waiting, on its agent with your note, no answer of yours pending.
  static Decision _reopened(Decision decision) => decision.copyWith(
    state: DecisionState.waiting,
    waitsOn: () => WaitsOn.agent,
    waitsSince: () => null,
    answered: () => null,
  );

  /// Decision [id]'s agent replies [text] in its thread, as `ruddr decision
  /// reply` does, in any state: its view's thread gains the reply, and its
  /// row marks a reply you haven't seen. An open one waits on you again,
  /// since now (S82), with no answer (S76); a settled one waits on no one,
  /// as it did (decisions.md).
  void replyToDecision(DecisionId id, String text) {
    final view = _views[id]!;
    final entry = DecisionEntry(
      id: 'n${_nextInDecision(id, view)}',
      kind: DecisionEntryKind.reply,
      at: _clock.now(),
      text: text,
    );
    tellView(id, view.gained(entry));
    decisions = [
      for (final each in _decisions)
        if (each.id != id)
          each
        else if (each.open)
          each.copyWith(
            waitsOn: () => WaitsOn.you,
            answered: () => null,
            replyUnseen: true,
            waitsSince: () => _clock.now(),
          )
        else
          each.copyWith(replyUnseen: true),
    ];
  }

  /// Each note of yours on a decision the window deleted, in order.
  final decisionNotesDeleted = <(DecisionId, String)>[];

  /// Deletes [note], a note or an answer, as the server does while it
  /// waits with its page's notes (S81, S136): its view's thread loses it,
  /// and an answer taken back leaves the decision waiting on you again,
  /// since it opened.
  /// One that doesn't wait is refused, in the server's words.
  @override
  Future<void> deleteDecisionNote(DecisionId id, String note) async {
    decisionNotesDeleted.add((id, note));
    await _takesPageAct();
    final decision = _decisions.where((each) => each.id == id).firstOrNull;
    final view = _views[id];
    if (decision == null || view == null) {
      throw Refused('no decision ${id.value}');
    }
    if (_pageOfQuestion(decision)?.notes != PageNotes.together ||
        !decision.unsent(entryNumberOf(note))) {
      throw Refused(
        '${decision.path}/$note went to its agent: only one that waits is '
        'deleted',
      );
    }
    final answer = view.thread.any(
      (entry) => entry.id == note && entry.kind == DecisionEntryKind.answer,
    );
    if (answer) {
      decisions = [
        for (final each in _decisions)
          each.id == id
              ? each.copyWith(
                  waitsOn: () => WaitsOn.you,
                  answered: () => null,
                  waitsSince: () => each.openedAt,
                )
              : each,
      ];
    }
    _highestInDecision[id] = math.max(
      _highestInDecision[id] ?? 0,
      entryNumberOf(note),
    );
    tellView(
      id,
      view.gained(
        DecisionEntry(
          kind: DecisionEntryKind.delete,
          at: _clock.now(),
          deletes: note,
        ),
      ),
    );
  }

  /// Each note of yours on a decision the window edited, in order, with
  /// its new words (S136): an edit sent again under an id the server took
  /// comes to nothing, as the server takes it once (S497).
  final decisionNotesEdited = <(DecisionId, String, String)>[];

  /// Edits [note] as the server does while it waits with its page's notes
  /// (S136): its view's thread shows it with [text], [chips] and [images],
  /// kept with the decision's chat's, in place of its own, its [sendId] taken
  /// once (S497). One that doesn't wait, or no note of yours, is refused, in
  /// the server's words, and so is any on a decision [refusals] names.
  @override
  Future<DecisionEntry> editDecisionNote(
    DecisionId id,
    String note,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () async {
    decisionNotesEdited.add((id, note, text));
    if (chips.isNotEmpty) chipsSent.add((id, chips));
    if (refusals[id] case final reason?) throw Refused(reason);
    final decision = _decisions.where((each) => each.id == id).firstOrNull;
    final view = _views[id];
    if (decision == null || view == null) {
      throw Refused('no decision ${id.value}');
    }
    if (!view.thread.any(
      (entry) => entry.id == note && entry.kind == DecisionEntryKind.note,
    )) {
      throw Refused('${decision.path} has no note $note');
    }
    if (_pageOfQuestion(decision)?.notes != PageNotes.together ||
        !decision.unsent(entryNumberOf(note))) {
      throw Refused(
        '${decision.path} $note went to its agent: only one that waits is '
        'edited',
      );
    }
    final kept = trimmedWithChips(text, chips);
    final edit = DecisionEntry(
      kind: DecisionEntryKind.edit,
      at: _clock.now(),
      edits: note,
      text: kept.text,
      images: _keptOnDecision(id, images),
      chips: kept.chips,
      sendId: _carried(sendId),
    );
    tellView(id, view.gained(edit));
    return edit;
  });

  /// Your answer on [decision], in its [view], that waits with its page's
  /// notes (S136); null for none.
  DecisionEntry? _waitingAnswerIn(Decision decision, DecisionView view) => view
      .thread
      .where(
        (entry) =>
            entry.kind == DecisionEntryKind.answer &&
            decision.unsent(entryNumberOf(entry.id)),
      )
      .lastOrNull;

  /// The highest number decision [id]'s thread gave, a deleted note's
  /// included, as the server never gives one twice.
  final _highestInDecision = <DecisionId, int>{};

  /// The number decision [id]'s next note, answer or reply takes, after
  /// [view]'s talk and what was deleted.
  int _nextInDecision(DecisionId id, DecisionView view) {
    final next =
        [
          view.talk,
          for (final entry in view.thread) entryNumberOf(entry.id),
          _highestInDecision[id] ?? 0,
        ].reduce(math.max) +
        1;
    _highestInDecision[id] = next;
    return next;
  }

  /// The page [decision] is a question of, as the window has it: its
  /// project's page of its topic; null for none.
  AgentPage? _pageOfQuestion(Decision decision) => decision.onPage
      ? _pages
            .where(
              (page) =>
                  page.project == decision.project &&
                  page.topic == decision.topic,
            )
            .firstOrNull
      : null;

  /// Sends what waits of your notes on [question] up to [upTo], your
  /// answer that waits with them too (S136), as Send notes or an answer
  /// does (S81): each that waited its chat's line now, the row's sentUpTo
  /// at [upTo], and the question waiting on its agent once one did, with
  /// your answer, if it waited.
  void _sendQuestionNotes(Decision question, {required int upTo}) {
    final view = _views[question.id];
    final waited = [
      for (final entry in view?.thread ?? const <DecisionEntry>[])
        if ((entry.kind == DecisionEntryKind.note ||
                entry.kind == DecisionEntryKind.answer) &&
            question.unsent(entryNumberOf(entry.id)) &&
            entryNumberOf(entry.id) <= upTo)
          entry,
    ];
    final now = _clock.now();
    // A closed one your note reopened while it waited reopens as it's sent
    // (A383).
    final reopens =
        !question.open &&
        waited.any((entry) => _reopening.contains((question.id, entry.id)));
    decisions = [
      for (final each in _decisions)
        each.id == question.id
            ? reopens
                  ? _reopened(
                      each,
                    ).copyWith(sentUpTo: math.max(each.sentUpTo, upTo))
                  : each.copyWith(
                      sentUpTo: math.max(each.sentUpTo, upTo),
                      waitsOn: waited.isEmpty || !each.open
                          ? null
                          : () => WaitsOn.agent,
                      waitsSince: waited.isEmpty || !each.open
                          ? null
                          : () => null,
                    )
            : each,
    ];
    if (waited.isEmpty) return;
    write(question.chat, [
      for (final entry in waited)
        DecisionLine(
          id: 'decision:${question.id.value}:${entry.id}',
          at: now,
          decision: question.id,
          entry: entry,
        ),
    ]);
  }

  /// The chats the window said you saw, in order, as chats.seen takes them.
  final seenChats = <ChatId>[];

  /// The same, each with whether it said the chat shows from then on, or
  /// stopped showing (S520); null for news you saw as it came (A512).
  final seens = <({ChatId chat, bool? shows})>[];

  /// What each read said it had drawn (S830), by what it's of: a time, a
  /// number or a review's heads; null for none said.
  final readsUpTo = <(Object? of, Object? upTo)>[];

  /// What comes to the server while the next read is on its way, as an
  /// agent's reply that was never on your screen; once.
  void Function()? meanwhile;

  void _readGoes(Object? of, Object? upTo) {
    readsUpTo.add((of, upTo));
    final comes = meanwhile;
    meanwhile = null;
    comes?.call();
  }

  /// Keeps when you saw chat [id] on its row, as the server does: now, or,
  /// where news of its team came after [upTo], up to there alone (S830).
  @override
  Future<void> seeChat(ChatId id, {bool? shows, DateTime? upTo}) async {
    seenChats.add(id);
    seens.add((chat: id, shows: shows));
    _readGoes(id, upTo);
    final chat = _chats.where((each) => each.id == id).firstOrNull;
    if (chat == null) return;
    final since =
        upTo != null &&
        _chats.any(
          (each) =>
              (each.id == id || each.coordinator == id) &&
              (each.forYouAt?.isAfter(upTo) ?? false),
        );
    final at = since ? upTo : _clock.now();
    if (since && !(chat.seenAt?.isBefore(at) ?? true)) return;
    chats = [
      for (final each in _chats) each.id == id ? each.withSeen(at) : each,
    ];
  }

  /// Clears the mark on its row, and keeps the newest version you saw, as
  /// the server does.
  @override
  Future<void> seeDecision(DecisionId id, {int? version, int? upTo}) async {
    seen.add((id, version));
    _readGoes(id, upTo);
    // A reply after the latest drawn is one you haven't seen (S830).
    final since =
        upTo != null &&
        (_views[id]?.thread ?? const <DecisionEntry>[]).any(
          (entry) =>
              entry.kind == DecisionEntryKind.reply &&
              entryNumberOf(entry.id) > upTo,
        );
    bool changes(Decision each) =>
        each.replyUnseen || (version ?? 0) > each.seenVersion;
    if (!_decisions.any((each) => each.id == id && changes(each))) return;
    decisions = [
      for (final each in _decisions)
        each.id == id
            ? each.copyWith(
                replyUnseen: since && each.replyUnseen,
                seenVersion: math.max(version ?? 0, each.seenVersion),
              )
            : each,
    ];
  }

  /// The pages as the server lists them now, in the order they were opened.
  List<AgentPage> _pages;
  final _pageChanges = StreamController<List<AgentPage>>.broadcast();

  @override
  Stream<List<AgentPage>> watchAgentPages() => Stream.multi((listener) {
    StreamSubscription<List<AgentPage>>? changes;
    var cancelled = false;
    listener.onCancel = () {
      cancelled = true;
      return changes?.cancel();
    };
    void start() {
      if (cancelled) return;
      listener.add(_pages);
      changes = _pageChanges.stream.listen(listener.add);
    }

    final held = pagesHeld;
    if (held == null) return start();
    unawaited(held.then((_) => start()));
  });

  /// Tells each watch as an issue's page opens or its row changes.
  final _issuePageChanges = StreamController<void>.broadcast();

  @override
  Stream<List<AgentPage>> watchIssuePages() => Stream.multi((listener) {
    void tell() =>
        listener.add(List.unmodifiable(issuePagesBefore ?? _issuePages.values));
    tell();
    listener.onCancel = _issuePageChanges.stream.listen((_) => tell()).cancel;
  });

  /// The issues' pages as an earlier read had them, which their watches tell
  /// until they're read again ([readPagesAgain]), as a phone's from before it
  /// slept; as they are now for null.
  List<AgentPage>? issuePagesBefore;

  /// What each read of the pages again waits for, while it's set.
  Future<void>? pagesAgainHeld;

  /// How many times the pages were read again.
  var pagesReadAgain = 0;

  @override
  Future<void> readPagesAgain() async {
    pagesReadAgain++;
    await pagesAgainHeld;
    issuePagesBefore = null;
    _issuePageChanges.add(null);
  }

  /// Changes page [id]'s row by [change], a list's or an issue's, and tells
  /// the watch it comes on.
  void _changePage(PageId id, AgentPage Function(AgentPage page) change) {
    if (_issuePages[id] case final opened?) {
      _issuePages[id] = change(opened);
      _issuePageChanges.add(null);
      return;
    }
    agentPages = [
      for (final each in _pages) each.id == id ? change(each) : each,
    ];
  }

  /// What every watch of the pages' rows waits for, while it's set, before
  /// the server lists them, as from a slow server.
  Future<void>? pagesHeld;

  /// The pages as the server lists them now.
  List<AgentPage> get agentPages => _pages;

  /// Replaces the pages, as the server tells each change to their rows.
  set agentPages(List<AgentPage> pages) {
    _pages = List.unmodifiable(pages);
    _pageChanges.add(_pages);
  }

  /// Each page's latest version's view as the server has it now.
  final Map<PageId, AgentPageView> _pageViews;
  final _pageViewChanges =
      StreamController<(PageId, AgentPageView)>.broadcast();

  /// Each page whose view was watched, in order, as often as it was.
  final watchedPages = <PageId>[];

  /// A page this backend has no view of ends its watch with an error, as
  /// one the server refuses does.
  /// What every watch of a page's view waits for, while it's set, before
  /// the server sends it, as from a slow server.
  Future<void>? pageViewHeld;

  @override
  Stream<AgentPageView> watchAgentPage(PageId id) => Stream.multi((listener) {
    watchedPages.add(id);
    StreamSubscription<(PageId, AgentPageView)>? changes;
    var cancelled = false;
    listener.onCancel = () {
      cancelled = true;
      return changes?.cancel();
    };
    void start() {
      if (cancelled) return;
      final view = _pageViews[id];
      if (view == null) {
        listener
          ..addError(StateError('no page ${id.value}'))
          ..closeSync();
        return;
      }
      listener.add(view);
      changes = _pageViewChanges.stream
          .where((change) => change.$1 == id)
          .listen((change) => listener.add(change.$2));
    }

    final held = pageViewHeld;
    if (held == null) return start();
    unawaited(held.then((_) => start()));
  });

  /// Page [id]'s view as the server has it now.
  AgentPageView? pageViewOf(PageId id) => _pageViews[id];

  /// Forgets page [id]'s view, as a server that can't read it: each watch
  /// of it fails from now on.
  void forgetPageView(PageId id) => _pageViews.remove(id);

  /// Tells each watch of page [id] its [view], as the server tells a new
  /// entry of its thread.
  void tellPage(PageId id, AgentPageView view) {
    _pageViews[id] = view;
    _pageViewChanges.add((id, view));
    _reviewWaits(id);
  }

  /// Publishes [view], page [id]'s next version, as the server does: its
  /// row names it as its latest, and a later watch reads it.
  void publishPage(PageId id, AgentPageView view) {
    _pageViews[id] = view;
    agentPages = [
      for (final page in _pages)
        page.id == id ? page.copyWith(latestVersion: view.version) : page,
    ];
  }

  /// Each page's files, by its id, the version and their paths in it.
  final Map<(PageId, int, String), Uint8List> _pageFiles;

  /// Each file read, by its page, version and path, in order.
  final pageFilesRead = <(PageId, int, String)>[];

  @override
  Future<Uint8List> agentPageFile(PageId id, int version, String path) async {
    pageFilesRead.add((id, version, path));
    return _pageFiles[(id, version, path)] ??
        (throw Refused('no $path in v$version of page ${id.value}'));
  }

  /// Whether the server gives a file's parts (L557): not one before it.
  bool givesParts = true;

  @override
  Future<PagePart?> agentPageFilePart(
    PageId id,
    int version,
    String path,
    ByteRange range,
  ) async => _partOf(
    _pageFiles[(id, version, path)] ??
        (throw Refused('no $path in v$version of page ${id.value}')),
    range,
  );

  /// The part [range] asks of [bytes], a file's, as the server gives it:
  /// its mark theirs, so other bytes have another.
  PagePart? _partOf(Uint8List bytes, ByteRange range) {
    if (!givesParts) return null;
    final (:start, :end) = boundsOf(range, bytes.length);
    return (
      bytes: Uint8List.sublistView(
        bytes,
        math.min(start, bytes.length),
        math.min(end, math.min(start, bytes.length) + mostOfPart),
      ),
      size: bytes.length,
      mark: '"${Object.hashAll(bytes)}"',
    );
  }

  /// The kit the server serves pages (S208): the one the server ships,
  /// unless a test gives its own.
  final String kit;

  @override
  Future<String> pageKit() async => kit;

  /// Puts [bytes] as the file at [path] in [version] of page [id].
  void setPageFile(PageId id, int version, String path, Uint8List bytes) =>
      _pageFiles[(id, version, path)] = bytes;

  /// Lines [from] to [to] of [markdown], each its own paragraph naming its
  /// line; none for no line.
  static String? _drawnLines(String markdown, int from, int to) {
    final lines = MarkdownEdits.linesOf(markdown);
    if (to < from || from > lines.length) return null;
    return [
      for (var at = from; at <= math.min(to, lines.length); at++)
        '<p data-lines="$at-$at">${htmlEscape.convert(lines[at - 1])}</p>',
    ].join('\n');
  }

  /// Each save of your changes to a Markdown page, in order.
  final markdownSaves =
      <({PageId page, int version, List<MarkdownEdit> changes})>[];

  /// The changes a save leaves out, by their lines, as the server does once
  /// its agent changed them since the version you edited.
  Set<({int from, int to})> refusesSaves = {};

  /// What a save throws, as the server refusing it.
  Object? saveRefusal;

  /// What each save's answer waits for, one that saves nothing's too, once its
  /// page's next version is published, if any, as the server tells that version
  /// before it answers; none for none.
  Future<void>? saveAnswers;

  /// Saves your [changes] as the server does: but for those it
  /// [refusesSaves], each in its place in the version's text, its page's
  /// file as [setPageFile] put it, written as its next version, which its
  /// row names as its latest (S408); none with none saved.
  @override
  Future<MarkdownSaved> saveMarkdownPage(
    PageId id, {
    required int version,
    required List<MarkdownEdit> changes,
  }) async {
    markdownSaves.add((page: id, version: version, changes: changes));
    if (saveRefusal case final refusal?) throw refusal;
    final saved = [
      for (final change in changes)
        if (!refusesSaves.contains((from: change.from, to: change.to))) change,
    ];
    final refused = [
      for (final change in changes)
        if (refusesSaves.contains((from: change.from, to: change.to)))
          (from: change.from, to: change.to),
    ];
    final row = _pages.firstWhere((page) => page.id == id);
    final view = _pageViews[id];
    if (saved.isEmpty || view == null) {
      await saveAnswers;
      return (
        version: null,
        saved: const <({int from, int to})>[],
        refused: refused,
      );
    }
    final next = row.latestVersion + 1;
    final kept = _pageFiles[(id, version, row.file)];
    if (kept != null) {
      var edits = MarkdownEdits.of(version, utf8.decode(kept));
      var shift = 0;
      for (final change in saved) {
        edits = edits.replaced(
          change.from + shift,
          change.to + shift,
          change.lines,
        );
        shift += change.lines.length - change.span;
      }
      _pageFiles[(id, next, row.file)] = utf8.encode('${edits.text}\n');
    }
    publishPage(
      id,
      AgentPageView(
        page: id,
        version: next,
        file: view.file,
        missing: view.missing,
        thread: view.thread,
        unread: view.unread,
      ),
    );
    await saveAnswers;
    return (
      version: next,
      saved: [for (final change in saved) (from: change.from, to: change.to)],
      refused: refused,
    );
  }

  /// Each page's pictures, by its id, the version and whether dark.
  final _pagePictures = <(PageId, int, bool), Uint8List>{};

  /// Puts [bytes] as [version] of page [id] pictured, [dark] or light.
  void setPagePicture(
    PageId id,
    int version, {
    required bool dark,
    required Uint8List bytes,
  }) => _pagePictures[(id, version, dark)] = bytes;

  /// Each picture asked for, by its page, version and whether dark, in
  /// order.
  final picturesAsked = <(PageId, int, bool)>[];

  /// Whether the server's pictures wait for [picture] before they come, as
  /// a version from before is pictured as it's first asked for.
  bool picturesWait = false;

  /// What the pictures that wait wait for, made as the first is asked for,
  /// in the zone that asks.
  Completer<void>? _pictured;

  /// Lets the pictures that wait come, and the next come at once.
  void picture() {
    picturesWait = false;
    _pictured?.complete();
    _pictured = null;
  }

  /// A version with no picture set is one the server can't picture.
  @override
  Future<Uint8List?> agentPagePicture(
    PageId id,
    int version, {
    required bool dark,
  }) async {
    picturesAsked.add((id, version, dark));
    if (picturesWait) await (_pictured ??= Completer()).future;
    return _pagePictures[(id, version, dark)];
  }

  /// The style your lists of pages take, as the server keeps it, on the
  /// phone (true) and the desktop (false); a list where none is kept.
  final pagesStyles = <bool, PagesStyle>{};

  @override
  Future<PagesStyle> pagesStyle({required bool phone}) async =>
      pagesStyles[phone] ?? PagesStyle.list;

  @override
  Future<void> keepPagesStyle(PagesStyle style, {required bool phone}) async =>
      pagesStyles[phone] = style;

  /// Each note and words in one the server took, in order: its page and the
  /// entry it made.
  final pageNotes = <(PageId, PageEntry)>[];

  /// Why the server refuses your notes, and your edits of them, on each
  /// page, in its words; none is refused unless named.
  final pageRefusals = <PageId, String>{};

  /// What your notes, and your edits of them, wait for before the server
  /// takes them, when set, as over a slow connection.
  Future<void>? notedAfter;

  /// What a page's watchers wait for before they hear of a note, words, an
  /// edit or a draft the server took, when set, the server's answer coming
  /// first, as its stream can lag its answer; a page read again has them at
  /// once.
  Future<void>? notesHeardAfter;

  @override
  Future<PageEntry> noteOnPage(
    PageId id, {
    required int version,
    required String path,
    required String text,
    required String address,
    required String words,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    QuotedWords? quoted,
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () {
    if (chips.isNotEmpty) chipsSent.add((id, chips));
    final kept = trimmedWithChips(words, chips);
    // A review's note on the review itself keeps its path alone, with no
    // lines, commit or element, as the server's does (S206).
    final itself = onReviewItself(path) && (_pageNamed(id)?.review ?? false);
    return _takeOnPage(
      id,
      (number) => PageEntry(
        kind: PageEntryKind.note,
        at: _clock.now(),
        id: 'n$number',
        note: 'n$number',
        words: kept.text,
        images: _keptOnPage(id, images),
        chips: kept.chips,
        version: itself ? null : version,
        path: path,
        text: itself ? null : text,
        address: itself ? null : address,
        quoted: itself ? null : quoted,
        sendId: _carried(sendId),
      ),
      box: box,
    );
  });

  @override
  Future<PageEntry> writeInPageNote(
    PageId id,
    String note,
    String words, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () {
    if (chips.isNotEmpty) chipsSent.add((id, chips));
    final kept = trimmedWithChips(words, chips);
    return _takeOnPage(
      id,
      (number) => PageEntry(
        kind: PageEntryKind.write,
        at: _clock.now(),
        id: 'n$number',
        note: note,
        words: kept.text,
        images: _keptOnPage(id, images),
        chips: kept.chips,
        sendId: _carried(sendId),
      ),
    );
  });

  /// Keeps [images], your words' on page [id], with its chat's, as the
  /// server does (S84), and returns their ids, in order.
  List<String> _keptOnPage(PageId id, List<YourImage> images) =>
      switch (_pageNamed(id)!.chat) {
        final chat? => _keepImages(chat, images),
        // A review no chat holds keeps them in its own folder (S567).
        null => _keepPageImages(id, images),
      };

  /// Keeps [images] in review [page]'s own folder, as [_keepImages] keeps a
  /// chat's, and returns their ids, in order.
  List<String> _keepPageImages(PageId page, List<YourImage> images) {
    var at = _clock.now().toUtc();
    final ids = <String>[];
    for (final image in images) {
      while (_pageImages.containsKey((page, _imageIdOf(at, image.name)))) {
        at = at.add(const Duration(milliseconds: 1));
      }
      final id = _imageIdOf(at, image.name);
      _pageImages[(page, id)] = boxDrafts.bytesOf(image);
      ids.add(id);
      at = at.add(const Duration(milliseconds: 1));
    }
    return List.unmodifiable(ids);
  }

  /// The images of notes on a review no chat holds, by the review and
  /// their ids, as its own folder keeps them (S567).
  final _pageImages = <(PageId, String), Uint8List>{};

  /// The server reads the page's chat itself, whatever its rows' list
  /// says: while the rows it lists don't hold the page yet, as on their
  /// way, it waits for the one that does.
  Future<Uint8List> _pageImage(PageId page, String id) async {
    AgentPage? rowIn(List<AgentPage> pages) =>
        pages.where((each) => each.id == page).firstOrNull;
    final row = _pageImages.containsKey((page, id))
        ? null
        : rowIn(_pages) ??
              await _pageChanges.stream
                  .map(rowIn)
                  .firstWhere((row) => row != null);
    return _pageImages[(page, id)] ??
        switch (row?.chat) {
          final chat? => await image(chat, id),
          null => throw StateError('no image $id on page ${page.value}'),
        };
  }

  /// Each note you resolved from its card's head, by its page, in order.
  final pageNotesResolved = <(PageId, String)>[];

  /// Resolves [note] on page [id] as you, as the server's
  /// `pages.resolveNote` does: its view's thread gains the resolve, closing
  /// up to your last words in it, or its agent's own note that starts it
  /// (S333). One the page hasn't, or one resolved already, is refused, in
  /// the server's words.
  @override
  Future<PageEntry> resolvePageNote(PageId id, String note, {String? sendId}) =>
      _once(sendId, () async {
        pageNotesResolved.add((id, note));
        await notedAfter;
        if (pageRefusals[id] case final reason?) throw Refused(reason);
        final page = _pageNamed(id);
        final view = _pageViews[id];
        if (page == null || view == null) throw Refused('no page ${id.value}');
        final found = view.notes.where((each) => each.id == note).firstOrNull;
        if (found == null) throw Refused('${page.topic} has no note $note');
        if (!found.open) {
          throw Refused('${page.topic}/$note is resolved already');
        }
        final entry = PageEntry(
          kind: PageEntryKind.resolve,
          at: _clock.now(),
          note: note,
          upTo: found.thread.fold<int>(
            0,
            (last, each) => each.yours || each.kind == PageEntryKind.agentNote
                ? math.max(last, entryNumberOf(each.id))
                : last,
          ),
          byYou: true,
          sendId: _carried(sendId),
        );
        tellPage(id, view.gained(entry));
        return entry;
      });

  /// The answers the server loses, one for each of your notes, writes,
  /// answers, Draft comments, edits of a note or a draft, Comments and
  /// questions on a block the window gives next, each project it makes and
  /// each session it brings in, in order (A338, A347, L697): each call's
  /// answer is lost at once, as one past the app's wait, and the server
  /// takes it once its future comes, as a server held behind slow reads does
  /// (S491's map).
  final answersLost = <Future<void>>[];

  /// The send ids your notes, writes, answers, Draft comments, edits,
  /// Comments and questions came with, each time one came, sent again too,
  /// in order (S491, S497).
  final noteSendIds = <String>[];

  /// Whether the connection to it is gone for what carries a send's id: no
  /// such call reaches it, and each fails, taking nothing (A517). The app
  /// learns that it's gone as its streams drop ([loseServer]).
  var sendsUnreached = false;

  /// What the next calls that carry a send's id wait for before they reach
  /// the server, one each in order, as over a connection that hangs; none
  /// once spent.
  final sendsWait = <Future<void>>[];

  /// The answers the server holds back once it took a call (A338), one for
  /// each of the next notes, writes, answers, Draft comments, edits,
  /// Comments, questions and projects whose answer isn't lost, sent again
  /// too, in order: each comes once its future comes, as an answer slow on
  /// the way back does.
  final answersHeld = <Future<void>>[];

  /// Whether the entries it makes carry back the send's id they came with,
  /// as a server since S491 does; a server before it carries none, which
  /// the app works with too (startup.md, *The wire only grows*).
  var sendIdsBack = true;

  String? _carried(String? sendId) => sendIdsBack ? sendId : null;

  /// What the server made, or is making, of each send id (S491), which a
  /// call again with that id waits for and answers, writing nothing more.
  final _sentOnce = <String, Future<Object?>>{};

  /// Takes what [take] makes, as the server does, once for [sendId] (S491):
  /// a call again with an id it took, or is taking, writes nothing more and
  /// answers what that one made; one with none takes it each time. One
  /// refused keeps no id, so that a call again goes as a first (S714). The
  /// first of [answersLost] loses its answer ([answersLost]).
  /// One written in [box] empties it as it's taken ([_from]).
  Future<T> _once<T>(
    String? sendId,
    Future<T> Function() take, {
    DraftPlace? box,
  }) {
    if (box != null) return _once(sendId, () => _from(box, sendId, take));
    if (sendId != null) {
      noteSendIds.add(sendId);
      if (sendsUnreached) {
        return Future.error(StateError('The connection is gone.'));
      }
      if (sendsWait.isNotEmpty) {
        final hangs = sendsWait.removeAt(0);
        return connections.apart(() => hangs.then((_) => _once(sendId, take)));
      }
      if (_sentOnce[sendId] case final taking?) {
        return _heldBack(taking.then((made) => made as T));
      }
    }
    final lost = answersLost.isEmpty ? null : answersLost.removeAt(0);
    final taking = lost == null ? take() : lost.then((_) => take());
    if (sendId != null) {
      _sentOnce[sendId] = taking;
      // One it refused leaves its id free for another try.
      taking.then<void>(
        (_) {},
        onError: (Object _) {
          _sentOnce.remove(sendId);
        },
      );
    }
    if (lost == null) return _heldBack(taking);
    taking.ignore();
    return Future.error(TimeoutException("the app's wait ended"));
  }

  /// [answer], once the first of [answersHeld] comes, if one waits.
  Future<T> _heldBack<T>(Future<T> answer) {
    if (answersHeld.isEmpty) return answer;
    final held = answersHeld.removeAt(0);
    return connections.apart(
      () => answer.then((made) => held.then((_) => made)),
    );
  }

  /// Takes the entry [made] makes as the server does, once [notedAfter]
  /// lets it, numbered after page [id]'s notes, writes and replies, those
  /// deleted included: its view's thread gains it, and its chat a line for
  /// it, but while it waits to be sent (S81). One [pageRefusals] names is
  /// refused. One on a whole issue sent from its [box] empties it of the draft
  /// it took, and one that names none leaves it as it is.
  Future<PageEntry> _takeOnPage(
    PageId id,
    PageEntry Function(int number) made, {
    DraftPlace? box,
  }) async {
    await notedAfter;
    if (pageRefusals[id] case final reason?) throw Refused(reason);
    final page = _pageNamed(id);
    final view = _pageViews[id];
    if (page == null || view == null) throw Refused('no page ${id.value}');
    final number = _nextOnPage(id, view);
    final entry = made(number);
    pageNotes.add((id, entry));
    _heardOnPage(id, view.gained(entry));
    // The box's note on a whole issue takes its box's draft with it, for
    // every device (S591), and so does one on a review itself from the box at
    // its Conversation's foot (A784).
    final whole = switch (page.issue) {
      final issue? when entry.path == issueNotePath => issue,
      null when onReviewItself(entry.path ?? '') => _pullOf(id),
      _ => null,
    };
    if (whole != null && box != null && box.isIssue) {
      _boxTaken(page.project, whole, box);
    }
    // One on a review no chat holds waits, given to no agent, until a chat
    // takes it (S567).
    if (page.chat case final chat? when !page.waits(number)) {
      write(chat, [_lineOf(page, entry, entry.at)]);
      _giveOwed(chat);
    }
    return entry;
  }

  /// What went from the box of [project]'s issue [number] took the draft that
  /// [box] names, for every device; one written since stays.
  void _boxTaken(ProjectId project, int number, DraftPlace box) {
    final draft = _issues[(project, number)]?.draft;
    if (draft != null &&
        draft.text.isNotEmpty &&
        draft.version == (box.draft ?? draft.version)) {
      _draftIssue(project, number, '');
    }
  }

  /// The number of the pull request review [page] is of; none for another page.
  int? _pullOf(PageId page) => _reviews[page]?.pull?.number;

  /// The review of [project]'s pull request [number]; none for a number that is
  /// an issue's.
  Review? _reviewOfPull(ProjectId project, int number) => _reviews.values
      .where(
        (review) =>
            review.pull?.number == number &&
            (review.page == _pullOpens[(project, number)]?.id ||
                _pageNamed(review.page)?.project == project),
      )
      .firstOrNull;

  /// Page [id]'s view [gained] what the server took, its watchers hearing
  /// of it once [notesHeardAfter] lets them, when set.
  void _heardOnPage(PageId id, AgentPageView gained) {
    if (notesHeardAfter case final heard?) {
      _pageViews[id] = gained;
      unawaited(heard.then((_) => tellPage(id, gained)));
    } else {
      tellPage(id, gained);
    }
  }

  /// [entry]'s line in [page]'s chat, at [at].
  static PageLine _lineOf(AgentPage page, PageEntry entry, DateTime at) =>
      PageLine(
        id: 'page:${page.id.value}:${entry.id}',
        at: at,
        page: page.id,
        entry: entry,
      );

  /// The highest number page [id]'s thread gave, a deleted note's or
  /// write's included, as the server never gives one twice.
  final _highestOnPage = <PageId, int>{};

  /// The last id a chat took: the largest the world opened with, then
  /// each one given since, a deleted chat's included, or told. It only goes
  /// up, as the server never gives an id twice, whatever was deleted.
  int _lastChat;

  /// The id the next chat takes, a new chat's, one brought in, a team's
  /// coordinator's and each member's: the one after the last given.
  ChatId _nextChat() => ChatId(++_lastChat);

  /// The last id a chat's thread took, as [_lastChat] counts chats': its
  /// threads go with a deleted chat, their ids with them.
  int _lastThread;

  /// The number page [id]'s next note, write or reply takes, after [view]'s
  /// and what was deleted.
  int _nextOnPage(PageId id, AgentPageView view) {
    final next = math.max(view.lastEntry, _highestOnPage[id] ?? 0) + 1;
    _highestOnPage[id] = next;
    return next;
  }

  /// Each turn of a page's notes the window asked, in order (S81).
  final pageNotesSet = <(PageId, PageNotes)>[];

  /// Each Send notes the window asked, by its page, in order (S81).
  final notesSent = <PageId>[];

  /// Each note or write of yours on a page the window deleted, in order.
  final pageNotesDeleted = <(PageId, String)>[];

  /// Turns page [id]'s notes to [notes] as the server does: to at once, it
  /// sends what waits first.
  @override
  Future<void> setPageNotes(PageId id, PageNotes notes) async {
    pageNotesSet.add((id, notes));
    await _takesPageAct();
    final page = _pageNamed(id);
    if (page == null || page.notes == notes) return;
    _letGo(page, notes: notes);
  }

  /// Whether the server takes a line of yours after your notes with an ask
  /// (A675): one from before doesn't, and none of its pages names one.
  bool takesNotesLine = true;

  /// [page], a review's or an issue's, with the server's own line after its
  /// notes, unless it names one.
  AgentPage _withLine(AgentPage page) =>
      takesNotesLine && page.notesLine == null
      ? page.copyWith(notesLine: notesGoLine)
      : page;

  /// Each line kept after a page's notes, by its page, in order.
  final notesLinesSet = <(PageId, String)>[];

  /// Keeps [line] on page [id] as the server's `pages.setNotesLine` does, and
  /// tells its row.
  @override
  Future<void> setNotesLine(PageId id, String line) async {
    await _takesPageAct();
    notesLinesSet.add((id, line));
    _changePage(id, (page) => page.copyWith(notesLine: line));
  }

  /// What a give's message ends with (S567, S591): the words of each of your
  /// notes on [page] no agent was given, then, with any, the line after them.
  List<String> _notesGiving(AgentPage page) {
    final notes = [
      for (final entry
          in _pageViews[page.id]?.notGivenOn(page) ?? const <PageEntry>[])
        if (entry.kind == PageEntryKind.note) entry.words ?? '',
    ];
    final line = (page.notesLine ?? notesGoLine).trim();
    return [...notes, if (notes.isNotEmpty && line.isNotEmpty) line];
  }

  /// Sends what waits of page [id]'s notes as the server does.
  @override
  Future<void> sendPageNotes(PageId id) async {
    notesSent.add(id);
    await _takesPageAct();
    final page = _pageNamed(id);
    if (page == null || page.notes != PageNotes.together) return;
    _letGo(page);
  }

  /// Lets go of what waits of your notes on [page] and its questions, with
  /// [notes], their new way, when given, as the server's `_letGo`: while
  /// they went together, each that waited takes its chat's line now; then
  /// the page's sentUpTo moves to the latest of yours, and each question's
  /// to its latest note.
  void _letGo(AgentPage page, {PageNotes? notes}) {
    // A review no chat holds lets go of none: Ask an agent gives them
    // (S567).
    final chat = page.chat;
    if (chat == null) return;
    final view = _pageViews[page.id];
    final together = page.notes == PageNotes.together;
    if (together && view != null) {
      final now = _clock.now();
      write(chat, [
        for (final entry in view.waitingOn(page)) _lineOf(page, entry, now),
      ]);
    }
    final last = view == null
        ? 0
        : view.thread.fold(
            0,
            (last, each) =>
                each.yours ? math.max(last, entryNumberOf(each.id)) : last,
          );
    _changePage(
      page.id,
      (page) => page.copyWith(
        notes: notes ?? page.notes,
        sentUpTo: math.max(page.sentUpTo, last),
      ),
    );
    for (final question in _decisions.toList()) {
      if (_pageOfQuestion(question)?.id != page.id) continue;
      final noted = (_views[question.id]?.thread ?? const <DecisionEntry>[])
          .where(
            (entry) =>
                entry.kind == DecisionEntryKind.note ||
                entry.kind == DecisionEntryKind.answer,
          )
          .fold(0, (last, entry) => math.max(last, entryNumberOf(entry.id)));
      if (noted <= question.sentUpTo) continue;
      if (together) {
        _sendQuestionNotes(question, upTo: noted);
      } else {
        decisions = [
          for (final each in _decisions)
            each.id == question.id ? each.copyWith(sentUpTo: noted) : each,
        ];
      }
    }
    _giveOwed(chat);
  }

  /// The chats whose agents take none of your notes yet, as one whose hc
  /// hasn't taken them typed in: what they're owed stays queued until
  /// [giveNotes].
  final notesHeldFor = <ChatId>{};

  /// Gives [chat]'s agent what it is owed of your notes, as hc taking them
  /// typed in does, after [notesHeldFor] held them.
  void giveNotes(ChatId chat) {
    notesHeldFor.remove(chat);
    _giveOwed(chat);
  }

  /// Gives [chat]'s agent what it is owed of your notes, writes and answers
  /// on its pages and decisions, as the server does a live agent at once
  /// (`DecisionService._given`): each row's watchedUpTo moves to the latest
  /// of yours that doesn't wait to be sent. A paused or pausing agent takes
  /// none until it resumes, nor one [notesHeldFor] holds; the fake's other
  /// chats stand for live agents, with a terminal or not.
  void _giveOwed(ChatId chat) {
    final agent = _chats.where((each) => each.id == chat).firstOrNull;
    if (notesHeldFor.contains(chat) ||
        (agent != null && (agent.paused || agent.pausing))) {
      return;
    }
    final pages = _pagesGiven(_pages, _pageViews, chat: chat);
    if (!listEquals(pages, _pages)) agentPages = pages;
    for (final page in _pagesGiven(
      [..._issuePages.values],
      _pageViews,
      chat: chat,
    )) {
      if (page != _issuePages[page.id]) _changePage(page.id, (_) => page);
    }
    final decisions = _decisionsGiven(_decisions, _views, _pages, chat: chat);
    if (!listEquals(decisions, _decisions)) this.decisions = decisions;
  }

  /// [pages], each of [chat]'s, or each when no [chat] is named, given
  /// every one of your notes and writes in its view of [views] that doesn't
  /// wait to be sent.
  static List<AgentPage> _pagesGiven(
    List<AgentPage> pages,
    Map<PageId, AgentPageView> views, {
    ChatId? chat,
  }) => [
    for (final page in pages)
      if (chat != null && page.chat != chat)
        page
      else
        switch ((views[page.id]?.thread ?? const <PageEntry>[]).fold(
          page.watchedUpTo,
          (last, entry) {
            final number = entryNumberOf(entry.id);
            return entry.yours && !page.waits(number)
                ? math.max(last, number)
                : last;
          },
        )) {
          final last when last > page.watchedUpTo => page.copyWith(
            watchedUpTo: last,
          ),
          _ => page,
        },
  ];

  /// [decisions], each of [chat]'s, or each when no [chat] is named, given
  /// every one of your notes and answers in its view of [views] that
  /// doesn't wait to be sent with the notes of its page, of [pages].
  static List<Decision> _decisionsGiven(
    List<Decision> decisions,
    Map<DecisionId, DecisionView> views,
    List<AgentPage> pages, {
    ChatId? chat,
  }) => [
    for (final decision in decisions)
      if (chat != null && decision.chat != chat)
        decision
      else
        switch ((views[decision.id]?.thread ?? const <DecisionEntry>[]).fold(
          decision.watchedUpTo,
          (last, entry) {
            final number = entryNumberOf(entry.id);
            final together =
                decision.onPage &&
                pages.any(
                  (page) =>
                      page.project == decision.project &&
                      page.topic == decision.topic &&
                      page.notes == PageNotes.together,
                );
            return switch (entry.kind) {
              DecisionEntryKind.note || DecisionEntryKind.answer
                  when together && decision.unsent(number) =>
                last,
              DecisionEntryKind.note ||
              DecisionEntryKind.answer => math.max(last, number),
              _ => last,
            };
          },
        )) {
          final last when last > decision.watchedUpTo => decision.copyWith(
            watchedUpTo: last,
          ),
          _ => decision,
        },
  ];

  /// Deletes [note], a note or a write of yours on page [id], as the server
  /// does while it waits to be sent (S81): its view's thread loses it, a
  /// note's writes with it. One that doesn't wait is refused, in the
  /// server's words.
  @override
  Future<void> deletePageNote(PageId id, String note) async {
    pageNotesDeleted.add((id, note));
    await _takesPageAct();
    final page = _pageNamed(id);
    final view = _pageViews[id];
    if (page == null || view == null) throw Refused('no page ${id.value}');
    if (!page.takesEdits(entryNumberOf(note))) {
      throw Refused(
        '${page.topic}/$note went to its agent: only one that waits is '
        'deleted',
      );
    }
    _highestOnPage[id] = math.max(_highestOnPage[id] ?? 0, view.lastEntry);
    tellPage(
      id,
      view.gained(
        PageEntry(kind: PageEntryKind.delete, at: _clock.now(), deletes: note),
      ),
    );
  }

  /// Each note or write of yours on a page the window edited, in order,
  /// with its new words (S136): an edit sent again under an id the server
  /// took comes to nothing, as the server takes it once (S497).
  final pageNotesEdited = <(PageId, String, String)>[];

  /// Edits [note], a note or a write of yours on page [id], as the server
  /// does while it waits to be sent (S136): its view's thread shows it with
  /// [words] and [images], kept with the page's chat's, in place of its
  /// own, its [sendId] taken once (S497). One that doesn't wait is refused,
  /// in the server's words, and so is any on a page [pageRefusals] names,
  /// once [notedAfter] lets it go.
  @override
  Future<PageEntry> editPageNote(
    PageId id,
    String note,
    String words, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () async {
    pageNotesEdited.add((id, note, words));
    if (chips.isNotEmpty) chipsSent.add((id, chips));
    final kept = trimmedWithChips(words, chips);
    await notedAfter;
    if (pageRefusals[id] case final reason?) throw Refused(reason);
    final page = _pageNamed(id);
    final view = _pageViews[id];
    if (page == null || view == null) throw Refused('no page ${id.value}');
    if (!page.takesEdits(entryNumberOf(note))) {
      throw Refused(
        '${page.topic}/$note went to its agent: only one that waits is '
        'edited',
      );
    }
    final edit = PageEntry(
      kind: PageEntryKind.edit,
      at: _clock.now(),
      edits: note,
      words: kept.text,
      images: _keptOnPage(id, images),
      chips: kept.chips,
      sendId: _carried(sendId),
    );
    _heardOnPage(id, view.gained(edit));
    return edit;
  });

  /// Each page the window told it you saw, in order, with Seen's version
  /// when it said.
  final pagesSeen = <(PageId, int?)>[];

  /// Clears the mark on its row, and keeps the newest version you saw, as
  /// the server does.
  @override
  Future<void> seeAgentPage(PageId id, {int? version, int? upTo}) async {
    pagesSeen.add((id, version));
    _readGoes(id, upTo);
    // Its agent's word after the latest drawn is one you haven't seen (S830).
    final since =
        upTo != null &&
        (_pageViews[id]?.thread ?? const <PageEntry>[]).any(
          (entry) =>
              (entry.kind == PageEntryKind.reply ||
                  entry.kind == PageEntryKind.agentNote) &&
              entryNumberOf(entry.id) > upTo,
        );
    bool changes(AgentPage each) =>
        each.replyUnseen || (version ?? 0) > each.seenVersion;
    if (!_pages.any((each) => each.id == id && changes(each))) return;
    agentPages = [
      for (final each in _pages)
        each.id == id
            ? each.copyWith(
                replyUnseen: since && each.replyUnseen,
                seenVersion: math.max(version ?? 0, each.seenVersion),
              )
            : each,
    ];
  }

  /// Answers page [id]'s note [note] with [words], as its agent does with
  /// `ruddr note reply`, numbered after the page's notes, writes and
  /// replies: its view's thread gains it, which marks the note as one with
  /// a reply you haven't read, and the page's row marks a reply unseen.
  void replyInPageNote(PageId id, String note, String words) {
    final view = _pageViews[id]!;
    tellPage(
      id,
      view.gained(
        PageEntry(
          kind: PageEntryKind.reply,
          at: _clock.now(),
          id: 'n${_nextOnPage(id, view)}',
          note: note,
          words: words,
        ),
      ),
    );
    _changePage(id, (page) => page.copyWith(replyUnseen: true));
  }

  /// Opens its agent's own note on page [id] (S333; `ruddr note open`),
  /// [entry], as the server tells it: its view's thread gains it, which
  /// marks it as one you haven't read, and the page's row marks a word
  /// unseen, as a reply does ([replyInPageNote]).
  void openAgentNote(PageId id, PageEntry entry) {
    tellPage(id, _pageViews[id]!.gained(entry));
    agentPages = [
      for (final each in _pages)
        each.id == id ? each.copyWith(replyUnseen: true) : each,
    ];
  }

  /// Each note whose replies the window read, by its page, in order.
  final pageReads = <(PageId, String)>[];

  /// Reads note [note]'s replies as the server does: while it has one you
  /// haven't read, its view's thread gains your read up to its latest
  /// reply, its agent's own note that starts it one too (S333), which
  /// clears the mark on every watch; or up to [upTo], where one came since
  /// what was drawn (S830).
  @override
  Future<void> readPageNote(PageId id, String note, {int? upTo}) async {
    pageReads.add((id, note));
    _readGoes((id, note), upTo);
    final view = _pageViews[id];
    if (view == null || !view.unread.contains(note)) return;
    tellPage(
      id,
      view.gained(
        PageEntry(
          kind: PageEntryKind.read,
          at: _clock.now(),
          note: note,
          upTo: view.thread.fold<int>(
            0,
            (last, each) =>
                ((each.kind == PageEntryKind.reply && each.note == note) ||
                        (each.kind == PageEntryKind.agentNote &&
                            each.id == note)) &&
                    (upTo == null || entryNumberOf(each.id) <= upTo)
                ? math.max(last, entryNumberOf(each.id))
                : last,
          ),
        ),
      ),
    );
  }

  /// Each review as the server reads it now, by its page (S115).
  final Map<PageId, Review> _reviews;
  final _reviewChanges = StreamController<Review>.broadcast();

  /// The review each chat's Review opens, by its page's row: its first open
  /// lists the page, as the server opens it; a chat with none is refused.
  final Map<ChatId, AgentPage> _reviewOpens;

  /// Each chat whose Review was asked for, in order.
  final reviewsOpened = <ChatId>[];

  /// Each review whose watch was opened, in order, as often as it was.
  final watchedReviews = <PageId>[];

  /// Each mark asked for, in order: its review, the changes it names, a
  /// file's path or a commit's sha for one by either, and whether it marks.
  final reviewMarks =
      <
        ({
          PageId page,
          List<String> changes,
          String? file,
          String? commit,
          bool marked,
        })
      >[];

  /// Each review you said Seen to, in order.
  final reviewsSeen = <PageId>[];

  /// The folder each Seen of [reviewsSeen] was of, a unit's scope (S459),
  /// in order; null for a Seen of the whole review.
  final reviewFoldersSeen = <String?>[];

  /// Each closed review Reopen opened again, in order (S334).
  final reviewsReopened = <PageId>[];

  /// What each review reads once Reopen opens it again, its code read live
  /// again, by its page (S334).
  final reopensAs = <PageId, Review>{};

  @override
  Future<void> reopenReview(PageId page) async {
    if (pressRefusal case final refusal?) throw refusal;
    reviewsReopened.add(page);
    // As the server does: its coming back in its thread, then its code
    // read again.
    if (pageViewOf(page) case final view?) {
      tellPage(
        page,
        view.gained(PageEntry(kind: PageEntryKind.back, at: _clock.now())),
      );
    }
    if (reopensAs[page] case final review?) tellReview(review);
  }

  /// Each review the server was told you opened, in order, as often as it
  /// was (A199, S736).
  final openedReviews = <PageId>[];

  /// Each tell of how far into GitHub's comments on a review you've seen, by
  /// its page and when the newest came, in order (A763).
  final reviewsGitHubSeen = <(PageId, DateTime)>[];

  /// What the next of them fails with, once, as from a server that dropped as
  /// it was told.
  Object? reviewGitHubSeenFailure;

  /// What every tell that you opened a review waits for, while it's set,
  /// before the server takes it (A199), as from a slow server.
  Future<void>? reviewOpenedHeld;

  /// What the next tell that you opened a review fails with, once, as from
  /// a server that dropped as it was told (A199).
  Object? reviewOpenedFailure;

  /// What the next opens of a chat's review wait for before the server
  /// answers them, in order, as from a slow server.
  final reviewOpensWait = <Future<void>>[];

  /// The review each PR's row opens, by its project and its number
  /// (S567): one no chat holds, yours alone, unless the test gives it one.
  final Map<(ProjectId, int), AgentPage> _pullOpens;

  /// Each PR's row opened, by its project and number, in order.
  final pullsOpened = <(ProjectId, int)>[];

  /// What opening a PR's review waits for, when set, as a slow server's
  /// does.
  Future<void>? pullOpensAfter;

  /// Whether a PR's review opens with the list of pages left as it was,
  /// as a server whose answer comes before its stream lists it.
  bool pullOpensUnlisted = false;

  @override
  Future<AgentPage> openPull(ProjectId project, int number) async {
    pullsOpened.add((project, number));
    await pullOpensAfter;
    final opened =
        _pullOpens[(project, number)] ??
        (throw Refused('no review of #$number'));
    final listed = _pages.where((page) => page.id == opened.id).firstOrNull;
    if (listed != null) return listed;
    final row = _withLine(opened);
    _pageViews[row.id] ??= AgentPageView(page: row.id, version: 0, file: '');
    if (!pullOpensUnlisted) agentPages = [..._pages, row];
    return row;
  }

  /// Each ask kept on a review, by its page, in order.
  final reviewAsksSet = <(PageId, String)>[];

  @override
  Future<void> setReviewAsk(PageId page, String ask) async {
    reviewAsksSet.add((page, ask));
    _keepAsk(page, ask);
  }

  /// Keeps [ask] on review [page], as a give keeps its own (S567).
  void _keepAsk(PageId page, String ask) {
    final review = _reviews[page];
    if (review == null || review.state.ask == ask) return;
    final state = review.state;
    tellReview(
      review.standing(
        ReviewState(
          head: state.head,
          seenHead: state.seenHead,
          seenAt: state.seenAt,
          seen: state.seen,
          marked: state.marked,
          parts: state.parts,
          since: state.since,
          notOnGitHub: state.notOnGitHub,
          files: state.files,
          commits: state.commits,
          changed: state.changed,
          places: state.places,
          resolvedBases: state.resolvedBases,
          box: state.box,
          ask: ask,
          gitHubSeenAt: state.gitHubSeenAt,
        ),
      ),
    );
  }

  /// Each review given to a chat, by its page, the chat and the ask, in
  /// order.
  final reviewsGiven = <(PageId, ChatId, String)>[];

  /// What a give refuses with, once, as from a server that refused it.
  Object? reviewGiveRefusal;

  /// What a give waits for before the server takes it, when set, as a
  /// slow server's does.
  Future<void>? givesAfter;

  /// What the server's answer to a give waits for once it told the review
  /// given, when set: the stream ahead of the answer.
  Future<void>? givenAnswerAfter;

  @override
  Future<AgentPage> giveReview(
    PageId page,
    ChatId chat,
    String ask, {
    List<MessageChip> chips = const [],
    bool keepAsk = true,
    String? check,
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () async {
    reviewsGiven.add((page, chat, ask));
    if (check != null) checksGiven.add((page, check));
    await givesAfter;
    if (reviewGiveRefusal case final refusal?) {
      reviewGiveRefusal = null;
      throw refusal;
    }
    if (keepAsk) _keepAsk(page, ask);
    // Its picks stand in the ask, which the message starts with.
    await send(chat, _givingOf(page, ask), chips: chips);
    final given = _given(page, chat);
    await givenAnswerAfter;
    return given;
  });

  /// Each chat Ask an agent's sheet started, by its review and its chat.
  final reviewersStarted = <(PageId, ChatId)>[];

  @override
  Future<ChatId> startReviewer(
    PageId page, {
    required AgentKind kind,
    required String ask,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<MessageChip> chips = const [],
    bool keepAsk = true,
    String? check,
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () async {
    final row = _pages.firstWhere((each) => each.id == page);
    final project = _projects.firstWhere((each) => each.id == row.project);
    final chat = await launch(
      kind: kind,
      folder: project.folder,
      task: _givingOf(page, ask),
      chips: chips,
      seed: seed,
      role: role,
      model: model,
      effort: effort,
      name: switch (row.title) {
        final title? => startedNameOf(title),
        null => null,
      },
    );
    reviewersStarted.add((page, chat));
    if (check != null) checksGiven.add((page, check));
    if (keepAsk) _keepAsk(page, ask);
    _given(page, chat);
    return chat;
  });

  /// Each review taken back, in order.
  final reviewsTakenBack = <PageId>[];

  @override
  Future<AgentPage> takeReviewBack(PageId page) async {
    reviewsTakenBack.add(page);
    final row = _pages.firstWhere((each) => each.id == page);
    final from = row.chat;
    final back = row.heldBy(null);
    agentPages = [for (final each in _pages) each.id == page ? back : each];
    // A reviewer started for it is stopped and goes; a chat of yours keeps
    // a line where its card stood.
    final started = reviewersStarted
        .where((each) => each.$1 == page && each.$2 == from)
        .lastOrNull;
    if (started != null) {
      await deleteChat(started.$2);
    } else if (from != null) {
      final at = _clock.now();
      write(from, [
        PageLine(
          id: 'page:${page.value}:back:${at.microsecondsSinceEpoch}',
          at: at,
          page: page,
          entry: PageEntry(kind: PageEntryKind.move, at: at, fromChat: from),
        ),
      ]);
    }
    return back;
  }

  /// The one message a give sends (S567): [ask], the PR's address, each of
  /// your notes no agent was given, then the line after them ([_notesGiving]).
  String _givingOf(PageId page, String ask) {
    final row = _pages.firstWhere((each) => each.id == page);
    final project = _projects
        .where((each) => each.id == row.project)
        .firstOrNull;
    final number = _pullOpens.entries
        .where((each) => each.value.id == page)
        .firstOrNull
        ?.key
        .$2;
    return [
      ask,
      if (project?.gitHub case final repository? when number != null)
        'https://github.com/$repository/pull/$number',
      ..._notesGiving(row),
    ].join('\n\n');
  }

  /// Review [page] as chat [chat]'s page, its notes given.
  AgentPage _given(PageId page, ChatId chat) {
    final view = _pageViews[page];
    final last = [
      for (final entry in view?.thread ?? const <PageEntry>[])
        if (entry.kind == PageEntryKind.note) entryNumberOf(entry.id),
    ].fold(0, math.max);
    late AgentPage given;
    agentPages = [
      for (final each in _pages)
        if (each.id == page)
          given = each.copyWith(
            chat: chat,
            sentUpTo: last > each.sentUpTo ? last : each.sentUpTo,
            watchedUpTo: last > each.watchedUpTo ? last : each.watchedUpTo,
          )
        else
          each,
    ];
    return given;
  }

  @override
  Future<PageId> openReview(ChatId chat) async {
    reviewsOpened.add(chat);
    await _waitFirst(reviewOpensWait);
    final row =
        _reviewOpens[chat] ??
        (throw Refused(
          'its branch has no commit beyond main yet: a review opens once it '
          'has one',
        ));
    if (!_pages.any((page) => page.id == row.id)) {
      _pageViews[row.id] ??= AgentPageView(page: row.id, version: 0, file: '');
      agentPages = [..._pages, row];
    }
    return row.id;
  }

  /// Each review file shown ([showReviewFile]), as `<page> <path>`, and
  /// ` opened` after it for a folded file shown with its fold's lines, in
  /// order: the reviews the fake tells carry their code already.
  final reviewFilesShown = <String>[];

  /// Whether its reviews name each file's blobs at its ends and give their
  /// texts once it's shown, as the server does since S172; none before.
  bool sendsTexts = false;

  /// What the texts of a file shown wait for, while it's set, as a slow
  /// server's.
  Future<void>? reviewTextsHeld;

  /// Whether the texts of a file shown can't be read, as a server's whose git
  /// failed.
  bool reviewTextsFail = false;

  /// Each review's texts given, by their blobs; and those that failed.
  final _textsSent = <PageId, Map<String, String>>{};
  final _textsFailed = <PageId, Set<String>>{};

  /// The blob the fake names the text of the file at [path] at [side] by.
  static String _blobOf(String path, CodeSide side) => '${side.name}:$path';

  /// [file]'s path at [side].
  static String _pathAt(ReviewFile file, CodeSide side) =>
      side == CodeSide.base ? file.from ?? file.path : file.path;

  /// Whether its reviews come in stages, as the server sends them since
  /// S224 (review.md, *Code first*): the list first, each change with its
  /// counts and none of its lines or commits, each commit with no lens and
  /// its row uncounted; then each file's lines once it's shown, read for it
  /// alone ([reviewChanges]), and each commit's lens once it's asked
  /// ([showReviewCommits]). Without it, whole, as before.
  bool sendsStaged = false;

  /// Each review's files whose lines' commits were given after them
  /// (S517), by their paths.
  final _commitsSent = <PageId, Set<String>>{};

  /// Each review's files whose lines were given, by their paths; those
  /// being read; and why those whose read failed couldn't be read.
  final _linesSent = <PageId, Set<String>>{};
  final _linesReading = <(PageId, String)>{};
  final _linesFailed = <PageId, Map<String, Object>>{};

  /// Each review's commits whose lenses were given, by their keys, and
  /// those being read; and why those whose read failed couldn't be read.
  final _lensesSent = <PageId, Set<String>>{};
  final _lensesReading = <(PageId, String)>{};
  final _lensesFailed = <PageId, Map<String, Object>>{};

  /// A file shown: its lines read once, when it [sendsStaged], as the
  /// server's store reads them (S224); its texts given once, as the server
  /// sends them by their blobs (S172), when it [sendsTexts]; a folded
  /// file's never, its lines read as its fold opens (S202).
  @override
  void showReviewFile(
    PageId page,
    String path, {
    bool opened = false,
    bool again = false,
  }) {
    reviewFilesShown.add('${page.value} $path${opened ? ' opened' : ''}');
    final review = _reviews[page];
    if (sendsStaged && review != null) _showLines(page, path, again: again);
    if (!sendsTexts || review == null) return;
    final file = review.fileAt(path);
    if (file == null || file.binary || file.folded) return;
    // Its texts joined only once, as the server reads a blob once: the
    // code tells each file shown as each of its rows is built (A211).
    final sent = _textsSent[page] ??= {};
    final sides = [
      for (final side in CodeSide.values)
        if (_reviewFiles.containsKey((page, _pathAt(file, side), side))) side,
    ];
    final failed = _textsFailed[page] ?? const {};
    if (sides
        .map((side) => _blobOf(_pathAt(file, side), side))
        .every((blob) => sent.containsKey(blob) || failed.contains(blob))) {
      return;
    }
    final texts = {
      for (final side in sides)
        _blobOf(_pathAt(file, side), side):
            _reviewFiles[(page, _pathAt(file, side), side)]!.join('\n'),
    };
    Future<void> give() async {
      await reviewTextsHeld;
      if (reviewTextsFail) {
        (_textsFailed[page] ??= {}).addAll(texts.keys);
      } else {
        sent.addAll(texts);
      }
      if (_reviews[page] case final now?) _reviewChanges.add(now);
    }

    unawaited(give());
  }

  /// File [path]'s lines in review [page], read once for its ends, until
  /// they come, as the server's store reads them (S224): one that failed
  /// says why, and is read again only [again].
  void _showLines(PageId page, String path, {required bool again}) {
    final file = _reviews[page]?.fileAt(path);
    if (file == null || file.folded || file.binary) return;
    final sent = _linesSent[page] ??= {};
    final failed = _linesFailed[page] ??= {};
    if (sent.contains(path) || (!again && failed.containsKey(path))) return;
    if (!_linesReading.add((page, path))) return;
    if (failed.remove(path) != null) _tellReviewOf(page);
    Future<void> give() async {
      try {
        if (await reviewChanges(page, path) != null) sent.add(path);
      } on Object catch (error) {
        failed[path] = error;
      } finally {
        _linesReading.remove((page, path));
      }
      _tellReviewOf(page);
      if (!sent.contains(path)) return;
      // Their commits after them (S517): one that fails leaves the lines
      // as they are, and says nothing.
      try {
        if (await reviewChangeCommits(page, path) == null) return;
      } on Object {
        return;
      }
      (_commitsSent[page] ??= {}).add(path);
      _tellReviewOf(page);
    }

    unawaited(give());
  }

  /// Each ask of commits' lenses read ([showReviewCommits]), in order, as
  /// the keys each read asked for together.
  final reviewLensesRead = <List<String>>[];

  /// What the next reads of commits' lenses wait for before the server
  /// answers them, in order, as from a slow server.
  final reviewLensesWait = <Future<void>>[];

  /// What reads of commits' lenses fail with, by a commit's key, while set,
  /// as a server that can't read them: a read that asks one fails whole.
  final reviewLensesFailures = <String, Object>{};

  /// The commits asked for since the last read, read together once the
  /// frame that asked them is done, as the server's store reads them; and
  /// those whose reading failed asked again among them.
  final _lensesAsked = <PageId, Set<String>>{};
  final _lensesAgain = <PageId, Set<String>>{};

  @override
  void showReviewCommits(
    PageId page,
    Iterable<String> commits, {
    bool again = false,
  }) {
    if (!sendsStaged || _reviews[page] == null) return;
    if (again) (_lensesAgain[page] ??= {}).addAll(commits);
    final asked = _lensesAsked[page];
    if (asked != null) {
      asked.addAll(commits);
      return;
    }
    _lensesAsked[page] = {...commits};
    scheduleMicrotask(() => unawaited(_readLenses(page)));
  }

  /// The lenses review [page]'s commits asked for are read together, as
  /// `reviews.commitChanges` reads them (S224), each told in its stream,
  /// its row counted; one whose read failed, only asked again.
  Future<void> _readLenses(PageId page) async {
    final asked = _lensesAsked.remove(page) ?? const <String>{};
    final again = _lensesAgain.remove(page) ?? const <String>{};
    final review = _reviews[page];
    final sent = _lensesSent[page] ??= {};
    final failed = _lensesFailed[page] ??= {};
    final keys = [
      for (final key in asked)
        if (review?.commitOf(key) case final commit?
            when !sent.contains(commit.key) &&
                (!failed.containsKey(commit.key) ||
                    again.contains(commit.key)) &&
                _lensesReading.add((page, commit.key)))
          commit.key,
    ];
    if (keys.isEmpty) return;
    reviewLensesRead.add(keys);
    keys.forEach(failed.remove);
    try {
      await _waitFirst(reviewLensesWait);
      for (final key in keys) {
        if (reviewLensesFailures[key] case final failure?) throw failure;
      }
      sent.addAll(keys);
    } on Object catch (error) {
      for (final key in keys) {
        failed[key] = error;
      }
    } finally {
      for (final key in keys) {
        _lensesReading.remove((page, key));
      }
    }
    _tellReviewOf(page);
  }

  /// Tells review [page]'s watches it as it stands now.
  void _tellReviewOf(PageId page) {
    if (_reviews[page] case final now?) _reviewChanges.add(now);
  }

  /// A page this backend has no review of ends its watch with an error, as
  /// the server's refusal does.
  /// What every watch of a review fails with, while it's set, as a server
  /// that can't read it.
  Object? reviewFailure;

  @override
  Stream<Review> watchReview(PageId page) => Stream.multi((listener) {
    watchedReviews.add(page);
    if (reviewFailure case final failure?) {
      listener
        ..addError(failure)
        ..closeSync();
      return;
    }
    StreamSubscription<Review>? changes;
    var cancelled = false;
    final fails = _reviewFails.stream.where((each) => each.$1 == page).listen((
      each,
    ) {
      cancelled = true;
      listener
        ..addError(each.$2)
        ..closeSync();
    });
    listener.onCancel = () {
      cancelled = true;
      unawaited(fails.cancel());
      return changes?.cancel();
    };
    void start() {
      if (cancelled) return;
      final review = _reviews[page];
      if (review == null) {
        listener
          ..addError(StateError('no review ${page.value}'))
          ..closeSync();
        return;
      }
      listener.add(_sentOf(review));
      changes = _reviewChanges.stream
          .where((each) => each.page == page)
          .map(_sentOf)
          .listen(listener.add);
    }

    final held = reviewsHeld;
    if (held == null) return start();
    unawaited(held.then((_) => start()));
  });

  final _reviewFails = StreamController<(PageId, Object)>.broadcast();

  /// Ends each watch of review [page] with [error], as a server that can't
  /// bring its code in: the next one reads it again.
  void failReview(PageId page, Object error) => _reviewFails.add((page, error));

  /// What every watch of a review waits for, while it's set, before the
  /// server's snapshot of it comes.
  Future<void>? reviewsHeld;

  /// Whether it tells how a review comes; false, as a server before S875,
  /// until a test or a demo says so.
  @override
  bool? tellsReviewSteps = false;

  final _reviewArrivals = <PageId, ReviewArrival>{};
  final _reviewArrivalChanges = StreamController<PageId>.broadcast();

  /// Tells those that hear how review [page] comes that it's as [arrival]
  /// says, as the server tells a step of it, or what GitHub said.
  void tellReviewArrival(PageId page, ReviewArrival arrival) {
    tellsReviewSteps = true;
    _reviewArrivals[page] = arrival;
    _reviewArrivalChanges.add(page);
  }

  /// The reviews whose packages that couldn't be prepared were asked for
  /// again, in order; how they go is told by [tellReviewArrival].
  final packagesAskedAgain = <PageId>[];

  @override
  Future<void> preparePackagesAgain(PageId page) async =>
      packagesAskedAgain.add(page);

  /// The reviews whose definitions the server refuses, as their packages wait
  /// for your word, whether it told so yet ([ReviewComing.waitsFor]) or not.
  final reviewsUnprepared = <PageId>{};

  /// The reviews whose code waited for your word that you turned on, in
  /// order; how they go is told by [tellReviewArrival].
  final packagesPrepared = <PageId>[];

  @override
  Future<void> preparePackages(PageId page) async => packagesPrepared.add(page);

  @override
  Stream<ReviewArrival> watchReviewArrival(PageId page) =>
      Stream.multi((listener) {
        void tell() =>
            listener.add(_reviewArrivals[page] ?? const ReviewArrival());
        tell();
        final heard = _reviewArrivalChanges.stream
            .where((each) => each == page)
            .listen((_) => tell());
        listener.onCancel = heard.cancel;
      });

  /// Each review's lists of files sent naming their blobs, by the list each
  /// was sent for: a review told again with the same files, as one whose
  /// code came, is sent with the same, as the server keeps its list as a
  /// file's code comes (A211).
  final _filesNamed = <PageId, Expando<List<ReviewFile>>>{};

  /// [review] as the server sends it (S160, S202): each folded file's one
  /// change, as its fixture gives it, counting the lines it removes and
  /// adds and carrying none of them, as its fold reads them
  /// ([reviewFoldedChange]); when it [sendsTexts], each file naming its
  /// blobs, and the texts given so far (S172).
  Review _sentOf(Review review) {
    final sent = _stagedOf(_foldedSentOf(review));
    if (!sendsTexts) return sent;
    String? blobAt(ReviewFile file, CodeSide side) =>
        file.binary ||
            !_reviewFiles.containsKey((review.page, _pathAt(file, side), side))
        ? null
        : _blobOf(_pathAt(file, side), side);
    return Review(
          page: sent.page,
          source: sent.source,
          url: sent.url,
          title: sent.title,
          github: sent.github,
          branch: sent.branch,
          baseBranch: sent.baseBranch,
          base: sent.base,
          head: sent.head,
          files: (_filesNamed[review.page] ??= Expando())[sent.files] ??= [
            for (final file in sent.files)
              ReviewFile(
                path: file.path,
                changes: file.changes,
                status: file.status,
                from: file.from,
                generated: file.generated,
                folded: file.folded,
                binary: file.binary,
                folderKey: file.folderKey,
                folderPath: file.folderPath,
                uncommitted: file.uncommitted,
                oldBlob: blobAt(file, CodeSide.base),
                newBlob: blobAt(file, CodeSide.head),
                linesIn: file.linesIn,
              ),
          ],
          commits: sent.commits,
          state: sent.state,
          code: sent.code,
          folders: sent.folders,
          units: sent.units,
          path: sent.path,
          wslDistro: sent.wslDistro,
          linesFailed: sent.linesFailed,
          lensesFailed: sent.lensesFailed,
          written: sent.written,
        )
        .withTexts(_textsSent[review.page] ?? const {})
        .withTextsFailed(_textsFailed[review.page] ?? const {});
  }

  /// [review] as the server sends it in stages (S224), when it
  /// [sendsStaged]: each file's changes with their counts and none of
  /// their lines or commits but those given as it showed, each commit's
  /// lens null, its row uncounted, but those given as it was asked.
  Review _stagedOf(Review review) {
    if (!sendsStaged) return review;
    final page = review.page;
    final lines = _linesSent[page] ?? const <String>{};
    final lenses = _lensesSent[page] ?? const <String>{};
    ReviewChange bare(ReviewChange change) {
      int count(ReviewLineKind kind) =>
          change.lines.where((line) => line.kind == kind).length;
      return ReviewChange(
        id: change.id,
        oldStart: change.oldStart,
        oldCount: change.oldCount,
        newStart: change.newStart,
        newCount: change.newCount,
        lines: const [],
        same: change.same,
        added: change.lines.isEmpty
            ? change.added
            : count(ReviewLineKind.added),
        removed: change.lines.isEmpty
            ? change.removed
            : count(ReviewLineKind.removed),
      );
    }

    final state = review.state;
    return Review(
      page: page,
      source: review.source,
      url: review.url,
      title: review.title,
      github: review.github,
      branch: review.branch,
      baseBranch: review.baseBranch,
      base: review.base,
      head: review.head,
      files: [
        for (final file in review.files)
          if (file.folded || file.binary)
            file
          else if (lines.contains(file.path))
            file.withChanges([
              for (final change in file.changes) _linesBareOf(change),
            ])
          else
            file.withChanges([
              for (final change in file.changes) bare(change),
            ], linesIn: false),
      ],
      commits: [
        for (final commit in review.commits)
          if (lenses.contains(commit.key))
            commit
          else
            ReviewCommit(
              sha: commit.sha,
              subject: commit.subject,
              author: commit.author,
              at: commit.at,
              files: commit.files,
              changes: null,
              key: commit.key,
              folderKey: commit.folderKey,
              uncommitted: commit.uncommitted,
              parents: commit.parents,
              message: commit.message,
              landed: commit.landed,
            ),
      ],
      state: ReviewState(
        head: state.head,
        seenHead: state.seenHead,
        seenAt: state.seenAt,
        seen: state.seen,
        marked: state.marked,
        parts: state.parts,
        since: state.since,
        notOnGitHub: state.notOnGitHub,
        files: state.files,
        commits: [
          for (final row in state.commits)
            if (lenses.contains(row.key))
              row
            else
              ReviewRow(key: row.key, group: row.group, changes: null),
        ],
        changed: state.changed,
        places: state.places,
        resolvedBases: state.resolvedBases,
        box: state.box,
        ask: state.ask,
        gitHubSeenAt: state.gitHubSeenAt,
      ),
      code: review.code,
      texts: review.texts,
      textsFailed: review.textsFailed,
      folders: review.folders,
      units: review.units,
      pushes: review.pushes,
      path: review.path,
      wslDistro: review.wslDistro,
      linesFailed: Map.unmodifiable(_linesFailed[page] ?? const {}),
      lensesFailed: Map.unmodifiable(_lensesFailed[page] ?? const {}),
      written: ReviewWritten(
        lines: Map.unmodifiable({
          for (final file in review.files)
            if (_cameBare(page, file) &&
                (_commitsSent[page]?.contains(file.path) ?? false))
              file.path: Review.writersOf([
                for (final change in file.changes) _linesBareOf(change),
              ], _commitsOf(review, file))!,
        }),
        coming: Set.unmodifiable({
          for (final file in review.files)
            if (_cameBare(page, file) &&
                !(_commitsSent[page]?.contains(file.path) ?? false))
              file.path,
        }),
      ),
    );
  }

  /// Whether [file]'s lines came bare in review [page], as it was shown
  /// (S517): those of a file neither folded nor binary.
  bool _cameBare(PageId page, ReviewFile file) =>
      !file.folded &&
      !file.binary &&
      (_linesSent[page]?.contains(file.path) ?? false);

  /// [change] with its lines bare, as the server reads them before their
  /// commits (S517): none of their commits, nor its own but with
  /// [commits], a folded file's one change's, which `git log` gave with
  /// the list.
  static ReviewChange _linesBareOf(
    ReviewChange change, {
    bool commits = false,
  }) => ReviewChange(
    id: change.id,
    oldStart: change.oldStart,
    oldCount: change.oldCount,
    newStart: change.newStart,
    newCount: change.newCount,
    lines: [
      for (final line in change.lines)
        ReviewLine(
          kind: line.kind,
          text: line.text,
          oldLine: line.oldLine,
          newLine: line.newLine,
        ),
    ],
    commits: commits ? change.commits : const [],
    same: change.same,
    added: change.added,
    removed: change.removed,
  );

  /// The commits that wrote the lines of [file]'s changes in [review], as
  /// the server's `reviews.changeCommits` reads them (S517), a folded
  /// file's one change's as its fold reads it.
  static ReviewCommitsRead _commitsOf(Review review, ReviewFile file) {
    final ends = review.endsOf(file.path);
    return (
      base: ends.base,
      head: ends.head,
      path: file.path,
      changes: [
        for (final change
            in file.folded ? [_foldedOf(file, lines: true)] : file.changes)
          (
            id: change.id,
            lines: [for (final line in change.lines) line.commit],
          ),
      ],
    );
  }

  /// [review] with each folded file's one change as the server sends it
  /// (S160, S202).
  static Review _foldedSentOf(Review review) {
    if (!review.files.any((file) => file.folded)) return review;
    return Review(
      page: review.page,
      source: review.source,
      url: review.url,
      title: review.title,
      github: review.github,
      branch: review.branch,
      baseBranch: review.baseBranch,
      base: review.base,
      head: review.head,
      files: [
        for (final file in review.files)
          if (file.folded)
            file.withChanges([_foldedOf(file, lines: false)])
          else
            file,
      ],
      commits: review.commits,
      state: review.state,
      code: review.code,
      folders: review.folders,
      units: review.units,
      path: review.path,
      wslDistro: review.wslDistro,
    );
  }

  /// Folded [file]'s one change, as the server counts it, with its lines
  /// when [lines].
  static ReviewChange _foldedOf(ReviewFile file, {required bool lines}) {
    final change = file.changes.single;
    int count(ReviewLineKind kind) =>
        change.lines.where((line) => line.kind == kind).length;
    return ReviewChange(
      id: change.id,
      oldCount: count(ReviewLineKind.removed),
      newCount: count(ReviewLineKind.added),
      lines: lines ? change.lines : const [],
      commits: change.commits,
      added: count(ReviewLineKind.added),
      removed: count(ReviewLineKind.removed),
    );
  }

  /// Each file whose changes' lines were read ([reviewChanges]), a folded
  /// one's as its fold opened, in order, by its path.
  final reviewChangesRead = <String>[];

  /// What the next reads of a file's lines wait for before the server
  /// answers them, in order, as from a slow server.
  final reviewChangesWait = <Future<void>>[];

  /// What reads of a file's lines fail with, by its path, while set, as a
  /// server that can't read it.
  final reviewChangesFailures = <String, Object>{};

  /// The changes of file [path] with their lines, as the server's
  /// `reviews.changes` reads them (S224), a folded file's one change's as
  /// its fold opens (S160, S202); a file the review doesn't hold is
  /// refused, in its words. When it [sendsStaged], bare, as the server
  /// reads them before their commits (S517): a folded file's one change
  /// with its commits, which `git log` gave with the list, and none of its
  /// lines'.
  @override
  Future<ReviewChangesRead?> reviewChanges(PageId page, String path) async {
    reviewChangesRead.add(path);
    await _waitFirst(reviewChangesWait);
    if (reviewChangesFailures[path] case final failure?) throw failure;
    final review = _reviews[page];
    final file = review?.fileAt(path);
    if (review == null || file == null) {
      throw Refused('the review holds no file $path');
    }
    final ends = review.endsOf(path);
    final changes = file.folded ? [_foldedOf(file, lines: true)] : file.changes;
    return (
      base: ends.base,
      head: ends.head,
      path: path,
      changes: !sendsStaged
          ? changes
          : [
              for (final change in changes)
                _linesBareOf(change, commits: file.folded),
            ],
    );
  }

  /// Each file whose changes' commits were read ([reviewChangeCommits]), a
  /// folded one's as its fold opened, in order, by its path.
  final reviewChangeCommitsRead = <String>[];

  /// What the next reads of a file's changes' commits wait for before the
  /// server answers them, in order, as a blame held open.
  final reviewCommitsWait = <Future<void>>[];

  /// What reads of a file's changes' commits fail with, by its path, while
  /// set, as a blame that fails.
  final reviewCommitsFailures = <String, Object>{};

  /// The commits that wrote file [path]'s changes, as the server's
  /// `reviews.changeCommits` reads them once its lines came bare (S517): a
  /// file the review doesn't hold is refused, in its words.
  @override
  Future<ReviewCommitsRead?> reviewChangeCommits(
    PageId page,
    String path,
  ) async {
    reviewChangeCommitsRead.add(path);
    await _waitFirst(reviewCommitsWait);
    if (reviewCommitsFailures[path] case final failure?) throw failure;
    final review = _reviews[page];
    final file = review?.fileAt(path);
    if (review == null || file == null) {
      throw Refused('the review holds no file $path');
    }
    return _commitsOf(review, file);
  }

  /// Review [page] as the server reads it now.
  Review? reviewOf(PageId page) => _reviews[page];

  /// Each project's work as the server reads it now (S130), by its id;
  /// and those whose reading hasn't ended (S159).
  final Map<ProjectId, List<WorkRow>> _work;
  final _workUnread = <ProjectId>{};
  final _workChanges = StreamController<ProjectId>.broadcast();

  /// What every watch of a project's work waits for, while it's set, before
  /// the server's snapshot of it comes, as from a slow server (S159).
  Future<void>? workHeld;

  /// Each watch of a project's work opened, in order, as often as it was.
  final watchedWork = <ProjectId>[];

  /// The projects whose work something follows now, one each watch.
  final workFollowed = <ProjectId>[];

  /// What every watch of a project's work fails with, while it's set, as a
  /// server that can't read it, or refuses to.
  Object? workFailure;

  @override
  Stream<WorkRows> watchWork(ProjectId project) => Stream.multi((listener) {
    watchedWork.add(project);
    workFollowed.add(project);
    StreamSubscription<ProjectId>? changes;
    var cancelled = false;
    listener.onCancel = () {
      cancelled = true;
      workFollowed.remove(project);
      return changes?.cancel();
    };
    WorkRows now() => WorkRows(
      _work[project] ?? const [],
      read: !_workUnread.contains(project),
    );
    void start() {
      if (cancelled) return;
      listener.add(now());
      changes = _workChanges.stream
          .where((changed) => changed == project)
          .listen((_) => listener.add(now()));
    }

    if (workFailure case final failure?) {
      listener
        ..addError(failure)
        ..close();
      return;
    }
    final held = workHeld;
    if (held == null) return start();
    unawaited(held.then((_) => start()));
  });

  /// Tells each watch of [project]'s work its rows as they are now, as the
  /// server tells each that changes, comes or goes; with [read] false, as
  /// its reading goes on (S159).
  void tellWork(ProjectId project, List<WorkRow> rows, {bool read = true}) {
    _work[project] = List.unmodifiable(rows);
    if (read) {
      _workUnread.remove(project);
    } else {
      _workUnread.add(project);
    }
    _workChanges.add(project);
  }

  /// Each project's open pull requests as the server reads them now, by
  /// its id, their pins kept in memory as [pinPullRequest] moves them, and
  /// what you ignored as [ignorePullRequest] does.
  final Map<ProjectId, List<PullRequest>> _pullRequests;
  final _pullRequestChanges =
      StreamController<({ProjectId project, bool relisted})>.broadcast();

  /// Tells each watch of [project]'s pull requests them as they are now, as
  /// one changed, or, [relisted], as the server lists them all again.
  void _pullsChanged(ProjectId project, {bool relisted = false}) =>
      _pullRequestChanges.add((project: project, relisted: relisted));

  /// The projects whose pull requests' watches hear nothing, as
  /// [dropPullRequests] leaves them.
  final _pullRequestsDropped = <ProjectId>{};

  /// The connection each watch of [project]'s pull requests came on drops:
  /// it hears nothing of them until [pullRequestsHeardAgain], while the calls
  /// the server has already reach it.
  void dropPullRequests(ProjectId project) => _pullRequestsDropped.add(project);

  /// Each watch of [project]'s pull requests is heard again: the server
  /// lists it them all, as they are by then.
  void pullRequestsHeardAgain(ProjectId project) {
    _pullRequestsDropped.remove(project);
    _pullsChanged(project, relisted: true);
  }

  /// Each watch of a project's pull requests opened, in order, as often as
  /// it was.
  final watchedPullRequests = <ProjectId>[];

  /// Each pin asked for, in order: the project, the pull request's number,
  /// and whether it was pinned or unpinned.
  final pinsAsked = <(ProjectId, int, bool)>[];

  /// Each Ignore and Bring back asked for, in order: the project, the pull
  /// request's number, and whether it was ignored or brought back.
  final ignoresAsked = <(ProjectId, int, bool)>[];

  /// What each next [ignorePullRequest] waits for before the server takes
  /// it, in order, as one on its way takes its time.
  final ignoresWait = <Future<void>>[];

  /// What [ignorePullRequest] is refused with while set, as of a pull request
  /// closed meanwhile; null for none.
  Refused? ignoreRefusal;

  /// [rows] as this server tells them: whether you ignored each, on every
  /// row, or, one that [lacks] `pullRequests.ignore`, on none (S876).
  List<PullRequest> _toldPulls(List<PullRequest> rows) =>
      lacks.contains('pullRequests.ignore')
      ? rows
      : [
          for (final row in rows)
            row.ignored == null ? row.ignoring(false) : row,
        ];

  /// The projects whose pull requests' reading goes on, as [tellPullRequests]
  /// leaves them.
  final _pullRequestsUnread = <ProjectId>{};

  /// The repository each project's pull requests were read from (S673),
  /// which stays as the project's own moves, until they're told again.
  late final Map<ProjectId, String?> _pullRequestsFrom = {
    for (final project in _projects) project.id: project.gitHub,
  };

  String? _gitHubOf(ProjectId project) =>
      _projects.where((each) => each.id == project).firstOrNull?.gitHub;

  @override
  Stream<PullRequests> watchPullRequests(ProjectId project) =>
      Stream.multi((listener) {
        watchedPullRequests.add(project);
        PullRequests now({required bool relisted}) => PullRequests(
          _toldPulls(_pullRequests[project] ?? const []),
          read: !_pullRequestsUnread.contains(project),
          repository: _pullRequestsFrom[project],
          readAt: _pullRequestsReadAt[project],
          reached: !_pullRequestsUnreached.contains(project),
          relisted: relisted,
        );
        listener.add(now(relisted: true));
        final changes = _pullRequestChanges.stream
            .where(
              (changed) =>
                  changed.project == project &&
                  !_pullRequestsDropped.contains(project),
            )
            .listen((changed) => listener.add(now(relisted: changed.relisted)));
        final failures = _pullRequestFailures.stream
            .where((failed) => failed.$1 == project)
            .listen((failed) {
              unawaited(changes.cancel());
              listener
                ..addError(failed.$2)
                ..close();
            });
        listener.onCancel = () {
          unawaited(failures.cancel());
          return changes.cancel();
        };
      });

  final _pullRequestFailures =
      StreamController<(ProjectId, Object)>.broadcast();

  /// Ends each watch of [project]'s pull requests open now with [failure],
  /// as the server's reading of them failing does; a watch opened after
  /// reads them again.
  void failPullRequests(ProjectId project, Object failure) =>
      _pullRequestFailures.add((project, failure));

  /// Tells each watch of [project]'s pull requests its [rows] as they are
  /// now, as the server tells each that changes, comes or goes; with [read]
  /// false, as its reading goes on. They are the project's repository's, or
  /// [from]'s, as where the project's own change to it comes after them
  /// (S673). With [relisted], the server lists them all again. Read, GitHub
  /// was reached.
  void tellPullRequests(
    ProjectId project,
    List<PullRequest> rows, {
    bool read = true,
    String? from,
    bool relisted = false,
  }) {
    _pullRequests[project] = List.unmodifiable(rows);
    _pullRequestsFrom[project] = from ?? _gitHubOf(project);
    if (read) {
      _pullRequestsUnread.remove(project);
      _pullRequestsUnreached.remove(project);
    } else {
      _pullRequestsUnread.add(project);
    }
    _pullsChanged(project, relisted: relisted);
  }

  /// When each project's copy of its pull requests last matched GitHub, and
  /// those GitHub can't be reached for now, as [pullRequestsOutOfReach]
  /// leaves them.
  final _pullRequestsReadAt = <ProjectId, DateTime>{};
  final _pullRequestsUnreached = <ProjectId>{};

  /// GitHub can't be reached for [project]'s pull requests: its copy stands
  /// as it was at [readAt], null for one never read, and each watch is told
  /// so.
  void pullRequestsOutOfReach(ProjectId project, {required DateTime? readAt}) {
    if (readAt == null) {
      _pullRequestsReadAt.remove(project);
    } else {
      _pullRequestsReadAt[project] = readAt;
    }
    _pullRequestsUnread.remove(project);
    _pullRequestsUnreached.add(project);
    _pullsChanged(project);
  }

  /// Each repository's open pull requests by its `owner/name`, as a pick
  /// of it reads them (S673): the other one of a project's fork and its
  /// source, the rows of the one it read before kept here as it moves,
  /// pins and all.
  final Map<String, List<PullRequest>> _repositoryPulls;

  /// What each next [openPulls] waits for before it answers, in order, as
  /// GitHub reading the counts takes its time.
  final openPullsWait = <Future<void>>[];

  /// What [openPulls] fails with while set, as with the server out of
  /// reach; null for none.
  Object? openPullsFails;

  /// Each repository's count of open pull requests that GitHub can't give
  /// now, which [openPulls] answers null.
  final openPullsUnknown = <String>{};

  /// Each [pickGitHub] asked for, in order: its project and the repository.
  final gitHubPicks = <(ProjectId, String)>[];

  /// What each next pick's reading of its repository's pull requests waits
  /// for before its rows come, in order, its watch's snapshot with none
  /// standing meanwhile, as GitHub reading them takes its time.
  final pickReadsWait = <Future<void>>[];

  /// The pull requests [repository] has open as [project]'s watch would
  /// read them: the ones it reads now, else those kept for it.
  List<PullRequest> _pullsOf(Project project, String repository) =>
      repository == project.gitHub
      ? _pullRequests[project.id] ?? const []
      : _repositoryPulls[repository] ?? const [];

  /// As the server reads them (S673): its fork's source, then its fork,
  /// each with how many it has open, those [openPullsUnknown] holds null,
  /// none for a project with no fork.
  @override
  Future<List<RepositoryPulls>> openPulls(ProjectId project) async {
    if (openPullsWait.isNotEmpty) await openPullsWait.removeAt(0);
    if (openPullsFails case final failure?) throw failure;
    final its = _projects.firstWhere((each) => each.id == project);
    return [
      for (final repository in its.gitHubFork?.both ?? const <String>[])
        RepositoryPulls(
          repository,
          open: openPullsUnknown.contains(repository)
              ? null
              : _pullsOf(its, repository).length,
        ),
    ];
  }

  /// As the server keeps it (S673): one of the project's two read from
  /// now on ([pickedGitHub]), answered as it is now; another, [Refused].
  @override
  Future<Project> pickGitHub(ProjectId project, String repository) async {
    gitHubPicks.add((project, repository));
    final its = _projects.firstWhere((each) => each.id == project);
    if (!(its.gitHubFork?.both.contains(repository) ?? false)) {
      throw Refused("$repository isn't one of ${its.name}'s repositories");
    }
    return pickedGitHub(project, repository);
  }

  /// [project] reads [repository] from now on, as a pick of it here or on
  /// another device leaves it (S673): the projects tell it, and each watch
  /// of its pull requests is sent a snapshot with none, then
  /// [repository]'s, read, once the next of [pickReadsWait] lets them, and
  /// each of its issues the same, once the next of [pickIssuesWait] does.
  /// Answers the project as it is now.
  Project pickedGitHub(ProjectId project, String repository) {
    final its = _projects.firstWhere((each) => each.id == project);
    // The one it reads already: nothing moves.
    if (its.gitHub == repository) return its;
    if (its.gitHub case final was?) {
      _repositoryPulls[was] = _pullRequests[project] ?? const [];
      _repositoryIssues[was] = _projectIssues[project] ?? const [];
      _repositoryLooks[was] = _issueLooks[project] ?? const IssueLooks();
    }
    final picked = its.readingGitHub(repository);
    projects = [
      for (final each in _projects) each.id == project ? picked : each,
    ];
    tellPullRequests(project, const [], read: false, relisted: true);
    void read() =>
        tellPullRequests(project, _repositoryPulls[repository] ?? const []);
    if (pickReadsWait.isEmpty) {
      read();
    } else {
      unawaited(pickReadsWait.removeAt(0).then((_) => read()));
    }
    _issueLooks[project] = _repositoryLooks[repository] ?? const IssueLooks();
    tellIssues(project, const [], read: false);
    void readIssues() =>
        tellIssues(project, _repositoryIssues[repository] ?? const []);
    if (pickIssuesWait.isEmpty) {
      readIssues();
    } else {
      unawaited(pickIssuesWait.removeAt(0).then((_) => readIssues()));
    }
    return picked;
  }

  /// Pins project [project]'s pull request [number] after the last pinned,
  /// or unpins it, and tells each watch of its pull requests, as the
  /// server would. One pinned already keeps its place, as a pin asked
  /// again does.
  @override
  Future<void> pinPullRequest(
    ProjectId project,
    int number, {
    required bool pinned,
  }) async {
    pinsAsked.add((project, number, pinned));
    final rows = _pullRequests[project] ?? const <PullRequest>[];
    final next =
        rows.fold(-1, (last, row) => math.max(last, row.pin ?? -1)) + 1;
    _pullRequests[project] = List.unmodifiable([
      for (final row in rows)
        row.number != number || (pinned && row.pin != null)
            ? row
            : row.pinned(pinned ? next : null),
    ]);
    _pullsChanged(project);
  }

  /// Puts project [project]'s pull request [number] aside, its pin with it,
  /// or brings it back, and tells each watch of its pull requests, as the
  /// server would (S876), once the next of [ignoresWait] lets it. Refused
  /// while [ignoreRefusal] says so.
  @override
  Future<void> ignorePullRequest(
    ProjectId project,
    int number, {
    required bool ignored,
  }) async {
    ignoresAsked.add((project, number, ignored));
    if (ignoresWait.isNotEmpty) await ignoresWait.removeAt(0);
    if (ignoreRefusal case final refusal?) throw refusal;
    _pullRequests[project] = List.unmodifiable([
      for (final row in _pullRequests[project] ?? const <PullRequest>[])
        row.number == number ? row.ignoring(ignored) : row,
    ]);
    _pullsChanged(project);
  }

  /// Each act of yours on a pull request GitHub was asked, in order: which one,
  /// the act, and a close's word.
  final pullMoves = <(PullPlace, PullAct, String?)>[];

  /// Each ask for a review, and each taken back, in order: which pull request,
  /// the people by their logins and the teams by their slugs.
  final reviewAsks = <(PullPlace, List<String> people, List<String> teams)>[];
  final asksTakenBack = <(PullPlace, String, {bool team})>[];

  /// What each next of them, and of [resolveOnGitHub], waits for before GitHub
  /// takes it, in order, as one on its way takes its time.
  final gitHubTakes = <Future<void>>[];

  /// Whether a closed pull request you open again is a draft then, as GitHub
  /// keeps one closed as a draft, which it doesn't say while it's closed.
  bool reopensAsDraft = false;

  /// What GitHub refuses each of them with while set, in its words.
  Refused? gitHubRefusal;

  Future<void> _gitHubTakes() async {
    if (gitHubTakes.isNotEmpty) await gitHubTakes.removeAt(0);
    if (gitHubRefusal case final refusal?) throw refusal;
  }

  /// Whose review can be asked for: whom GitHub suggests, and those its words
  /// find beside them; and each find it was asked, in order.
  List<PullPerson> peopleSuggested = const [];
  List<PullPerson> peopleFound = const [];
  final peopleAsked = <(PullPlace, String)>[];

  /// What each next [pullPeople] waits for before it's answered, in order.
  final peopleWait = <Future<void>>[];

  /// What [pullPeople] fails with while set.
  Object? peopleFailure;

  @override
  Future<List<PullPerson>> pullPeople(PullPlace on, String find) async {
    peopleAsked.add((on, find));
    if (peopleWait.isNotEmpty) await peopleWait.removeAt(0);
    if (peopleFailure case final failure?) throw failure;
    final words = find.trim().toLowerCase();
    if (words.isEmpty) return peopleSuggested;
    return [
      for (final person in [...peopleSuggested, ...peopleFound])
        if (person.name.toLowerCase().contains(words) ||
            (person.called?.toLowerCase().contains(words) ?? false))
          person,
    ];
  }

  /// The pull request [on] says as its review's page and its project's row have
  /// it: either alone where the other isn't there.
  ({PageId? page, ProjectId? project, int? number}) _pullAt(PullPlace on) {
    final pages = _pages.where((page) => page.reviewPull != null);
    return switch (on) {
      PullOfReview(:final page) => (
        page: page,
        project: pages.where((each) => each.id == page).firstOrNull?.project,
        number: pages.where((each) => each.id == page).firstOrNull?.reviewPull,
      ),
      PullOfProject(:final project, :final number) => (
        page: pages
            .where(
              (each) => each.project == project && each.reviewPull == number,
            )
            .firstOrNull
            ?.id,
        project: project,
        number: number,
      ),
    };
  }

  /// Tells the review and the row of the pull request [on] says that it stands
  /// as [move] makes how it stood, as the server does once GitHub took it.
  void _pullStands(PullPlace on, PullStanding Function(PullStanding) move) {
    final (:page, :project, :number) = _pullAt(on);
    final review = page == null ? null : reviewOf(page);
    if (review?.pullStanding case final standing?) {
      tellReview(review!.withPullStanding(move(standing)));
    }
    final rows = _pullRequests[project];
    if (project == null || rows == null) return;
    _pullRequests[project] = List.unmodifiable([
      for (final row in rows)
        if (row.number != number)
          row
        else if (row.standing case final standing?)
          if (move(standing) case final moved
              when moved.state != PullState.closed)
            row.standingAs(moved)
          else
            ...const <PullRequest>[]
        else
          row,
    ]);
    _pullsChanged(project);
  }

  /// Does [act] to the pull request [on] says, once the next of [gitHubTakes]
  /// lets it, as the server does: its review and its row tell how it stands
  /// then, one closed leaving its project's list and closing its review.
  /// Refused while [gitHubRefusal] says so.
  @override
  Future<void> movePull(PullPlace on, PullAct act, {String? word}) async {
    pullMoves.add((on, act, word));
    await _gitHubTakes();
    _pullStands(
      on,
      (standing) => standing.after(
        act == PullAct.reopen && reopensAsDraft ? PullAct.draft : act,
      ),
    );
    final page = _pullAt(on).page;
    final view = page == null ? null : pageViewOf(page);
    if (page == null || view == null) return;
    if (act == PullAct.close || act == PullAct.reopen) {
      tellPage(
        page,
        view.gained(
          PageEntry(
            kind: act == PullAct.close
                ? PageEntryKind.close
                : PageEntryKind.back,
            at: _clock.now(),
            words: act == PullAct.close ? 'closed' : null,
            url: act == PullAct.close ? reviewOf(page)?.url : null,
          ),
        ),
      );
    }
  }

  @override
  Future<void> askForReview(
    PullPlace on, {
    List<String> people = const [],
    List<String> teams = const [],
  }) async {
    reviewAsks.add((on, people, teams));
    await _gitHubTakes();
    final now = _clock.now();
    _pullStands(on, (standing) {
      PullReviewer asked(String name, {required bool team}) {
        final was = standing.reviewers
            .where((each) => each.isCalled(name, team: team))
            .firstOrNull;
        return PullReviewer(
          name: name,
          team: team,
          avatarUrl: was?.avatarUrl,
          asked: true,
          askedAt: now,
          said: was?.said,
          saidAt: was?.saidAt,
        );
      }

      final asks = [
        for (final name in people) asked(name, team: false),
        for (final name in teams) asked(name, team: true),
      ];
      bool isIn(List<PullReviewer> list, PullReviewer one) =>
          list.any((each) => each.isCalled(one.name, team: one.team));
      return PullStanding(
        state: standing.state,
        may: standing.may,
        login: standing.login,
        reviewers: List.unmodifiable([
          for (final each in standing.reviewers)
            asks
                    .where((ask) => ask.isCalled(each.name, team: each.team))
                    .firstOrNull ??
                each,
          for (final ask in asks)
            if (!isIn(standing.reviewers, ask)) ask,
        ]),
      );
    });
  }

  @override
  Future<void> takeAskBack(
    PullPlace on,
    String name, {
    required bool team,
  }) async {
    asksTakenBack.add((on, name, team: team));
    await _gitHubTakes();
    _pullStands(on, (standing) => standing.withoutAsk(name, team: team));
  }

  /// Each ✓ on GitHub's thread, and each opening again, that GitHub was asked,
  /// in order: its page, the thread's first comment's id, and which it was.
  final gitHubThreadsMoved = <(PageId, int, {bool resolved})>[];

  /// Resolves GitHub's thread [thread] of PR review [page] on GitHub, or opens
  /// it again, once the next of [gitHubTakes] lets it, as the server does: the
  /// note in it here with it, one that holds nothing going as it opens, unless
  /// [onGitHubAlone]. Refused while [gitHubRefusal] says so.
  @override
  Future<void> resolveOnGitHub(
    PageId page,
    int thread, {
    required bool resolved,
    bool onGitHubAlone = false,
  }) async {
    gitHubThreadsMoved.add((page, thread, resolved: resolved));
    await _gitHubTakes();
    final review = reviewOf(page);
    final on = review?.github?.threadOf(thread);
    if (review == null || on == null) {
      throw Refused('the review has no GitHub thread $thread');
    }
    final github = review.github!;
    tellReview(
      review.withGitHub(
        github.withThread(on.standingResolved(resolved, by: github.login)),
      ),
    );
    if (onGitHubAlone) return;
    final note = _noteInGitHubThread(page, thread);
    final view = _pageViews[page];
    if (note == null || view == null || note.open != resolved) return;
    final holdsNothing = view.thread.every(
      (entry) =>
          entry.note != note.id ||
          entry.kind == PageEntryKind.resolve ||
          entry.kind == PageEntryKind.reopen ||
          (entry.id == note.id && (entry.words?.isEmpty ?? true)),
    );
    if (!resolved && holdsNothing) {
      _highestOnPage[page] = math.max(
        _highestOnPage[page] ?? 0,
        view.lastEntry,
      );
      tellPage(
        page,
        view.gained(
          PageEntry(
            kind: PageEntryKind.delete,
            at: _clock.now(),
            deletes: note.id,
          ),
        ),
      );
      return;
    }
    tellPage(
      page,
      view.gained(
        PageEntry(
          kind: resolved ? PageEntryKind.resolve : PageEntryKind.reopen,
          at: _clock.now(),
          note: note.id,
          upTo: resolved
              ? note.thread.fold<int>(
                  0,
                  (last, each) => each.yours
                      ? math.max(last, entryNumberOf(each.id))
                      : last,
                )
              : null,
          byYou: true,
        ),
      ),
    );
  }

  /// Each project's open issues as the server's copy holds them now, by its
  /// id (A400; S579), each linked to the chat Start gave it to.
  final Map<ProjectId, List<ProjectIssue>> _projectIssues;

  /// Your last look at each tab of each project's Issues view, in the
  /// repository it reads.
  final Map<ProjectId, IssueLooks> _issueLooks;

  /// Each repository's open issues by its `owner/name`, as a pick of it
  /// reads them (A493), and your looks at them: those of the one a project
  /// read before kept here as it moves.
  final Map<String, List<ProjectIssue>> _repositoryIssues;
  final _repositoryLooks = <String, IssueLooks>{};

  /// The repository each project's issues were read from (A493), which
  /// stays as the project's own moves, until they're told again.
  late final Map<ProjectId, String?> _projectIssuesFrom = {
    for (final project in _projects) project.id: project.gitHub,
  };

  /// What each next pick's reading of its repository's issues waits for
  /// before its rows come, in order, as [pickReadsWait] its pull requests'.
  final pickIssuesWait = <Future<void>>[];
  final _projectIssueChanges = StreamController<ProjectId>.broadcast();
  final _projectIssueFailures =
      StreamController<(ProjectId, Object)>.broadcast();

  /// Each watch of a project's issues opened, in order.
  final watchedIssues = <ProjectId>[];

  /// The projects whose issues' first read of GitHub goes on, as
  /// [tellIssues] leaves them.
  final _issuesUnread = <ProjectId>{};

  /// When each project's copy last matched GitHub, and those GitHub can't
  /// be reached for now, as [issuesOutOfReach] leaves them.
  final _issuesReadAt = <ProjectId, DateTime>{};
  final _issuesUnreached = <ProjectId>{};

  ProjectIssues _issuesNow(ProjectId project) => ProjectIssues(
    _projectIssues[project] ?? const [],
    looks: _issueLooks[project] ?? const IssueLooks(),
    read: !_issuesUnread.contains(project),
    readAt: _issuesReadAt[project],
    reached: !_issuesUnreached.contains(project),
    repository: _projectIssuesFrom[project],
  );

  @override
  Stream<ProjectIssues> watchIssues(ProjectId project) => _orLacks(
    'issues.watchOpen',
    Stream.multi((listener) {
      watchedIssues.add(project);
      listener.add(_issuesNow(project));
      final changes = _projectIssueChanges.stream
          .where((changed) => changed == project)
          .listen((_) => listener.add(_issuesNow(project)));
      final failures = _projectIssueFailures.stream
          .where((failed) => failed.$1 == project)
          .listen((failed) {
            unawaited(changes.cancel());
            listener
              ..addError(failed.$2)
              ..close();
          });
      listener.onCancel = () {
        unawaited(failures.cancel());
        return changes.cancel();
      };
    }),
  );

  /// Tells each watch of [project]'s issues its [rows] as they are now, as
  /// the server tells each that changes, comes or goes; with [read] false,
  /// as its first read of GitHub goes on. They are the project's
  /// repository's, or [from]'s, as where the project's own change to it
  /// comes after them (A493). Read, GitHub was reached, unless [reached]
  /// says it still hasn't been, as the server tells each row a read brings
  /// before that read's end.
  void tellIssues(
    ProjectId project,
    List<ProjectIssue> rows, {
    bool read = true,
    bool reached = true,
    String? from,
  }) {
    _projectIssues[project] = List.unmodifiable(rows);
    _projectIssuesFrom[project] = from ?? _gitHubOf(project);
    if (read) {
      _issuesUnread.remove(project);
      if (reached) _issuesUnreached.remove(project);
    } else {
      _issuesUnread.add(project);
    }
    _projectIssueChanges.add(project);
  }

  /// GitHub can't be reached for [project]'s issues: its copy stands as it
  /// was at [readAt], null for one never read, and each watch is told so.
  void issuesOutOfReach(ProjectId project, {required DateTime? readAt}) {
    if (readAt == null) {
      _issuesReadAt.remove(project);
    } else {
      _issuesReadAt[project] = readAt;
    }
    _issuesUnread.remove(project);
    _issuesUnreached.add(project);
    _projectIssueChanges.add(project);
  }

  /// Ends each watch of [project]'s issues open now with [failure], as a
  /// project with no repository on GitHub does.
  void failIssues(ProjectId project, Object failure) =>
      _projectIssueFailures.add((project, failure));

  /// Each look asked for, in order: the project, the tab, and up to when.
  final issueLooksAsked = <(ProjectId, IssueTab, DateTime)>[];

  @override
  Future<void> lookedAtIssues(
    ProjectId project,
    IssueTab tab,
    DateTime upTo,
  ) async {
    issueLooksAsked.add((project, tab, upTo));
    _issueLooks[project] = (_issueLooks[project] ?? const IssueLooks()).moved(
      tab,
      upTo,
    );
    _projectIssueChanges.add(project);
  }

  /// Each Find asked for, in order: the project, the tab and its words.
  final issueFinds = <(ProjectId, IssueTab, String)>[];

  /// Holds each Find's answer until it completes, while it's set, as a
  /// server slow to read its copy.
  Completer<void>? issueFindHeld;

  /// Why the server refuses each Find, in its words, while it's set.
  String? issueFindRefusal;

  /// Who each issue is assigned to, by its number, which Find looks through.
  final issueAssignees = <int, List<String>>{};

  /// As the server's `issues.findAll` (S1020) where its rows say the chats on
  /// each, else as the `issues.find` of one before it.
  @override
  Future<IssuesFound> findIssues(
    ProjectId project,
    IssueTab tab,
    String words,
  ) async {
    issueFinds.add((project, tab, words));
    await issueFindHeld?.future;
    if (issueFindRefusal case final reason?) throw Refused(reason);
    final rows = [...?_projectIssues[project]]
      ..sort((a, b) => b.at.compareTo(a.at));
    if (rows.any((row) => row.agents != null)) {
      final asked = FindWords.of(words);
      if (asked.isEmpty) return IssuesFound.none;
      final found = {
        for (final row in rows) row: _issueHolds(project, row, asked.parts),
      };
      return IssuesFound(
        [
          for (final row in rows)
            if (row.inTab(tab)) ?found[row],
        ],
        elsewhere: {
          for (final row in rows)
            if (!row.inTab(tab) && found[row] != null) row.number,
        },
      );
    }
    final asked = words.trim().toLowerCase();
    if (asked.isEmpty) return IssuesFound.none;
    bool holds(String text) => text.toLowerCase().contains(asked);
    return IssuesFound([
      for (final row in rows)
        if (row.inTab(tab)) ?_issueFoundIn(project, row, asked, holds),
    ]);
  }

  /// Where [row] holds each of [parts], as the server's `issues.findAll` tells
  /// it: the post or the comment that holds every one of those that the row
  /// doesn't show, or else the place of the first of them; with none of those, its
  /// newest chat where only that one's name holds one; null where it holds one of
  /// them nowhere.
  IssueFound? _issueHolds(
    ProjectId project,
    ProjectIssue row,
    List<String> parts,
  ) {
    String? named(ChatId id) =>
        _chats.where((chat) => chat.id == id).firstOrNull?.name;
    final glance = _issues[(project, row.number)];
    final comments = glance?.comments ?? const <IssueComment>[];
    final unseen = <String>[];
    final newest = row.onIt.firstOrNull;
    var byName = false;
    IssueFound? first;
    for (final part in parts) {
      final number = int.tryParse(
        part.startsWith('#') ? part.substring(1) : part,
      );
      bool holds(String? text) =>
          text != null && foldWords(text).text.contains(part);
      final shows =
          number == row.number ||
          number != null && number == row.pulls.lastOrNull ||
          [
            ...titleTextsOf(row.title),
            row.author,
            row.lastWord?.login,
          ].any(holds);
      if (shows) continue;
      if (newest != null && holds(named(newest))) {
        byName = true;
        continue;
      }
      IssueFound at(
        IssueFoundIn where, {
        int? comment,
        String? login,
        int? pull,
        ChatId? chat,
      }) => IssueFound(
        row.number,
        where,
        comment: comment,
        login: login,
        pull: pull,
        chat: chat,
      );
      final answered = comments.map((each) => each.login).where(holds);
      final assigned = (issueAssignees[row.number] ?? const []).where(holds);
      final chats = row.onIt.where((chat) => holds(named(chat)));
      final said = comments.where((each) => holds(each.body));
      final found = row.labels.any(holds)
          ? at(IssueFoundIn.label)
          : answered.isNotEmpty
          ? at(IssueFoundIn.answered, login: answered.first)
          : assigned.isNotEmpty
          ? at(IssueFoundIn.assignee, login: assigned.first)
          : row.pulls.contains(number)
          ? at(IssueFoundIn.pull, pull: number)
          : chats.isNotEmpty
          ? at(IssueFoundIn.chat, chat: chats.first)
          : holds(glance?.post.body)
          ? at(IssueFoundIn.post)
          : said.isNotEmpty
          ? at(
              IssueFoundIn.comment,
              comment: said.first.id,
              login: said.first.login,
            )
          : null;
      if (found == null) return null;
      unseen.add(part);
      first ??= found;
    }
    bool holdsAll(String? text) =>
        text != null && unseen.every(foldWords(text).text.contains);
    if (unseen.length > 1) {
      if (holdsAll(glance?.post.body)) {
        return IssueFound(row.number, IssueFoundIn.post);
      }
      if (comments.where((each) => holdsAll(each.body)).firstOrNull
          case final said?) {
        return IssueFound(
          row.number,
          IssueFoundIn.comment,
          comment: said.id,
          login: said.login,
        );
      }
    }
    return first ??
        IssueFound(
          row.number,
          IssueFoundIn.shown,
          chat: byName ? newest : null,
        );
  }

  /// Where [row] holds [asked], as the server's Find tells it: its number,
  /// its title, its author, a label, then its post and its comments, as
  /// its glance reads them.
  IssueFound? _issueFoundIn(
    ProjectId project,
    ProjectIssue row,
    String asked,
    bool Function(String text) holds,
  ) {
    final number = asked.startsWith('#') ? asked.substring(1) : asked;
    if ('${row.number}' == number) {
      return IssueFound(row.number, IssueFoundIn.number);
    }
    if (titleTextsOf(row.title).any(holds)) {
      return IssueFound(row.number, IssueFoundIn.title);
    }
    if (holds(row.author)) return IssueFound(row.number, IssueFoundIn.author);
    if (row.labels.any(holds)) {
      return IssueFound(row.number, IssueFoundIn.label);
    }
    final glance = _issues[(project, row.number)];
    if (glance == null) return null;
    if (holds(glance.post.body)) {
      return IssueFound(row.number, IssueFoundIn.post);
    }
    for (final comment in glance.comments) {
      if (holds(comment.body)) {
        return IssueFound(
          row.number,
          IssueFoundIn.comment,
          comment: comment.id,
        );
      }
    }
    return null;
  }

  /// What each Start waits for before the server takes it; none by default.
  Future<void>? issueStartsAfter;

  /// The server's refusal of the next Start, once.
  Refused? issueStartRefusal;

  /// Each issue given to a chat, in order: the project, its number, the
  /// chat and the ask.
  final issuesGiven = <(ProjectId, int, ChatId, String)>[];

  /// Each coordinator Start started, by its project, its issue and its
  /// chat.
  final issueCoordinatorsStarted = <(ProjectId, int, ChatId)>[];

  /// Each issue taken back, in order.
  final issuesTakenBack = <(ProjectId, int)>[];

  @override
  Future<void> giveIssue(
    ProjectId project,
    int number,
    ChatId chat,
    String ask, {
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () async {
    issuesGiven.add((project, number, chat, ask));
    await issueStartsAfter;
    if (issueStartRefusal case final refusal?) {
      issueStartRefusal = null;
      throw refusal;
    }
    // As the server does, before the message goes.
    _linkIssue(project, number, chat, at: _pressedNow());
    await send(chat, _issueGivingOf(project, number, ask), chips: chips);
    _yoursAlone(chat, number, ask, chips);
  });

  @override
  Future<void> startIssueCoordinator(
    ProjectId project,
    int number, {
    required AgentKind kind,
    required String ask,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<MessageChip> chips = const [],
    IssueFirstNote? note,
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () async {
    await issueStartsAfter;
    if (issueStartRefusal case final refusal?) {
      issueStartRefusal = null;
      throw refusal;
    }
    final row = _issueRow(project, number);
    final pressed = _pressedNow();
    final chat = await launch(
      kind: kind,
      folder: _projects.firstWhere((each) => each.id == project).folder,
      // With a first note, the issue's ask with the note in it (S591).
      task: _issueGivingOf(
        project,
        number,
        note == null ? ask : '$ask\n\n${note.words}',
      ),
      chips: [
        ...chips,
        for (final chip in note?.chips ?? const <MessageChip>[])
          chip.movedBy('$ask\n\n'.length),
      ],
      seed: seed,
      role: role,
      model: model,
      effort: effort,
      name: startedNameOf(row.title),
    );
    issueCoordinatorsStarted.add((project, number, chat));
    if (note == null) {
      _yoursAlone(chat, number, ask, chips);
    } else {
      _issuePageOf(project, number);
    }
    _linkIssue(project, number, chat, at: pressed);
    if (note != null) {
      issueStartNotes.add((project, number, note));
      await _takeFirstNote(
        _issuePageId(project, number),
        path: note.path,
        words: note.words,
        quoted: note.quoted,
        images: note.images,
        chips: note.chips,
        drafts: note.drafts,
        box: box ?? DraftPlace.issue(project, number, null),
      );
    }
  });

  /// Each first note a Start carried ([startIssueCoordinator]), in order:
  /// its project, its issue and the note.
  final issueStartNotes = <(ProjectId, int, IssueFirstNote)>[];

  @override
  Future<void> takeIssueBack(ProjectId project, int number) async {
    issuesTakenBack.add((project, number));
    final from = _issueRow(project, number).chat;
    _linkIssue(project, number, null);
    // A Start that carried your first note takes it back too, its thread
    // with it (S591).
    final page = _issuePageId(project, number);
    if (issueStartNotes.any(
          (each) => each.$1 == project && each.$2 == number,
        ) &&
        _pageViews.containsKey(page)) {
      final none = AgentPageView(page: page, version: 1, file: '');
      _pageViews[page] = none;
      tellPage(page, none);
    }
    final started = issueCoordinatorsStarted
        .where((each) => each.$1 == project && each.$2 == number)
        .where((each) => each.$3 == from)
        .lastOrNull;
    if (started != null) await deleteChat(started.$3);
  }

  ProjectIssue _issueRow(ProjectId project, int number) =>
      (_projectIssues[project] ?? const <ProjectIssue>[]).firstWhere(
        (row) => row.number == number,
        orElse: () => throw Refused('no issue #$number'),
      );

  /// Leaves [chat]'s last message, which carried [ask] with issue [number], as
  /// the server draws it (S900): your own words alone, with their [chips], or,
  /// where the ask went as its box came, an ask of yours, which draws nothing.
  void _yoursAlone(
    ChatId chat,
    int number,
    String ask,
    List<MessageChip> chips,
  ) {
    final sent = _threads[chat]?.whereType<YourMessage>().lastOrNull;
    if (sent == null) return;
    if (issueAsks(number).contains(ask.trim())) {
      return write(chat, [YourAsk(id: sent.id, at: sent.at)]);
    }
    write(chat, [
      YourMessage(
        id: sent.id,
        at: sent.at,
        text: _inAgentsForm(chat, ask, chips).trim(),
        images: sent.images,
        queued: sent.queued,
        held: sent.held,
        heldFor: sent.heldFor,
        sendId: sent.sendId,
      ),
    ]);
  }

  /// When Start is pressed, before the message it sends.
  DateTime _pressedNow() =>
      _clock.now().subtract(const Duration(milliseconds: 1));

  /// Links [project]'s issue [number] to [chat], or to none, and tells each
  /// watch; its card's [at] in the chat is when Start was pressed.
  void _linkIssue(ProjectId project, int number, ChatId? chat, {DateTime? at}) {
    final row = _issueRow(project, number);
    final was = row.chat;
    // Its card stands in the chat it was started in, once, and leaves with
    // Undo (A688).
    if (chat != was) {
      final card = 'issue:${project.value}:$number';
      if (was != null) write(was, const [], gone: [card]);
      if (chat != null) {
        write(chat, [
          IssueCard(
            id: card,
            at: at ?? _clock.now(),
            project: project,
            repository:
                _projects
                    .firstWhere((each) => each.id == project)
                    .gitHub
                    ?.toLowerCase() ??
                '',
            number: number,
            title: row.title,
          ),
        ]);
      }
    }
    if (_issues[(project, number)] case final glance?) {
      tellIssue(project, glance.answeredBy(chat));
    }
    final page = _issuePageId(project, number);
    if (_issuePages.containsKey(page)) {
      _changePage(page, (opened) => opened.heldBy(chat));
    }
    _projectIssues[project] = List.unmodifiable([
      for (final row in _projectIssues[project] ?? const <ProjectIssue>[])
        row.number == number ? row.copyWith(chat: chat) : row,
    ]);
    _projectIssueChanges.add(project);
    // Each chat's row is told again as a link starts or ends, its head
    // naming its issues (S579's wire).
    chats = [
      for (final each in _chats)
        if (each.id == chat && !each.issues.contains(number))
          each.copyWith(issues: [...each.issues, number])
        else if (each.id == was && each.id != chat)
          each.copyWith(
            issues: [
              for (final issue in each.issues)
                if (issue != number) issue,
            ],
          )
        else
          each,
    ];
  }

  /// The one message Start sends (S579): [ask], then the issue's number,
  /// its title and its address, then your notes on its page, if it has one
  /// ([_notesGiving]).
  String _issueGivingOf(ProjectId project, int number, String ask) {
    final row = _issueRow(project, number);
    final repository = _projects
        .firstWhere((each) => each.id == project)
        .gitHub;
    return [
      ask,
      '#$number: ${row.title}',
      if (repository != null) 'https://github.com/$repository/issues/$number',
      if (_issuePages[_issuePageId(project, number)] case final page?)
        ..._notesGiving(page),
    ].join('\n\n');
  }

  /// Each project's Collaborators list, by its id, as its changes leave it.
  final Map<ProjectId, List<Collaborator>> _collaborators;
  final _collaboratorChanges = StreamController<ProjectId>.broadcast();

  /// The projects whose Collaborators list the server hasn't read yet, as
  /// [holdCollaborators] leaves them: a watch tells nothing until
  /// [tellCollaborators] does.
  final _collaboratorsHeld = <ProjectId>{};
  final _collaboratorFailures =
      StreamController<(ProjectId, Object)>.broadcast();

  @override
  Stream<List<Collaborator>> watchCollaborators(ProjectId project) =>
      Stream.multi((listener) {
        List<Collaborator> now() => _collaborators[project] ?? const [];
        if (!_collaboratorsHeld.contains(project)) listener.add(now());
        final changes = _collaboratorChanges.stream
            .where((changed) => changed == project)
            .listen((_) => listener.add(now()));
        final failures = _collaboratorFailures.stream
            .where((failed) => failed.$1 == project)
            .listen((failed) {
              unawaited(changes.cancel());
              listener
                ..addError(failed.$2)
                ..close();
            });
        listener.onCancel = () {
          unawaited(failures.cancel());
          return changes.cancel();
        };
      });

  /// Holds project [project]'s Collaborators list unread: each watch opened
  /// from now tells nothing until [tellCollaborators], as while the server
  /// reads it from GitHub.
  void holdCollaborators(ProjectId project) => _collaboratorsHeld.add(project);

  /// Tells each watch of project [project]'s Collaborators list, and each
  /// opened after, [list], as the server tells what it read.
  void tellCollaborators(ProjectId project, List<Collaborator> list) {
    _collaborators[project] = List.unmodifiable(list);
    _collaboratorsHeld.remove(project);
    _collaboratorChanges.add(project);
  }

  /// Ends each watch of project [project]'s Collaborators list open now
  /// with [failure], as the server's reading of it failing does; a watch
  /// opened after reads it again.
  void failCollaborators(ProjectId project, Object failure) =>
      _collaboratorFailures.add((project, failure));

  /// Adds [login] last, under Added by you, with the avatar of its pull
  /// requests, and moves them to Collaborators, as the server would. A
  /// login on the list already, or none, adds nothing.
  @override
  Future<void> addCollaborator(ProjectId project, String login) async {
    final list = _collaborators[project] ?? const <Collaborator>[];
    if (login.isEmpty || list.any((on) => on.login == login)) return;
    final rows = (_pullRequests[project] ?? const <PullRequest>[]).where(
      (row) => row.author == login,
    );
    _collaborators[project] = List.unmodifiable([
      ...list,
      Collaborator(
        login: login,
        avatarUrl: rows.firstOrNull?.avatarUrl ?? '',
        you: rows.any((row) => row.byYou),
        place: CollaboratorPlace.added,
      ),
    ]);
    _collaboratorChanges.add(project);
    _moveRowsOf(project, login, PullRequestLane.collaborators);
  }

  /// Takes [login], a member from GitHub or one you added, off the list,
  /// and sends its pull requests to Community, as the server would.
  @override
  Future<void> removeCollaborator(ProjectId project, String login) async {
    final list = _collaborators[project] ?? const <Collaborator>[];
    if (!list.any((on) => on.login == login)) return;
    _collaborators[project] = List.unmodifiable([
      for (final on in list)
        if (on.login != login) on,
    ]);
    _collaboratorChanges.add(project);
    _moveRowsOf(project, login, PullRequestLane.community);
  }

  /// Each issue a project's pull requests close, by its project and its
  /// number, as the server reads it, your reply with it.
  final Map<(ProjectId, int), IssueGlance> _issues;
  final _issueChanges = StreamController<(ProjectId, int)>.broadcast();

  /// The issues whose read hasn't come yet, as [holdIssue] leaves them: a
  /// watch tells nothing until [tellIssue] does.
  final _issuesHeld = <(ProjectId, int)>{};

  /// Each reply posted to GitHub, in order: its project, its issue's
  /// number and its words. Nothing else of an issue reaches GitHub.
  final issueRepliesPosted = <(ProjectId, int, String)>[];

  /// What the next Posts of a reply wait for before GitHub answers, one each in
  /// order; one that fails loses its answer. None once spent.
  final issuePostsWait = <Future<void>>[];

  /// What the answers to the next Posts GitHub takes wait for, one each in
  /// order, the comment told meanwhile; and what the next reads of Post's sheet
  /// do. None once spent.
  final issuePostAnswersWait = <Future<void>>[];
  final issuePostSheetsWait = <Future<void>>[];

  /// What the server's next answers to what GitHub gets of your words wait for
  /// ([gitHubWords]), one each in order.
  final gitHubWordsWait = <Future<void>>[];

  /// What GitHub answers the next Post of a reply with, while it's set: it
  /// refuses it in these words, and the reply stays your draft.
  String? issuePostRefusal;

  /// Whether GitHub takes the next Post of a reply and its answer is lost on the
  /// way: the reply waits on, the Post refused in the server's words
  /// ([issuePostLost]), until the server looks for it, as Post's sheet is read
  /// next ([issuePostSheet]).
  var losesIssuePostAnswer = false;
  final _issuePostsTaken = <(ProjectId, int), String>{};
  static const issuePostLost =
      "GitHub didn't answer, so it may have taken your reply. Your next Post "
      'looks for it first';

  /// As a pull request's Conversation is read (A784), its review [review]'s:
  /// what you wrote for it, nothing yet, under your login there.
  static IssueGlance _answersIn(Review review, int number) => IssueGlance(
    number: number,
    title: review.title ?? '',
    url: review.url ?? '',
    post: IssueComment(
      id: number,
      login: _openerOf(review) ?? '',
      at: review.github?.talk.firstOrNull?.at ?? DateTime.utc(2026),
      body: '',
    ),
    login: review.github?.login ?? 'you',
  );

  static String? _openerOf(Review review) => review.github?.talk
      .where((item) => item.kind == ReviewTalkKind.description)
      .firstOrNull
      ?.who;

  /// The repository each of an issue's calls named, in order, with its number,
  /// where it named one (A784): a pull request's own.
  final issuesIn = <(String, int)>[];

  /// What each keep and Post of a reply, and each read of Post's sheet, was asked
  /// for, in order, with the repository it named; null for none, the one its
  /// project reads by then (A804).
  final issueReplyCalls = <(String call, String? repository)>[];

  void _named(String? repository, int number) {
    if (repository != null) issuesIn.add((repository, number));
  }

  @override
  Stream<IssueGlance> watchIssue(
    ProjectId project,
    int number, {
    String? repository,
  }) => Stream.multi((listener) {
    final key = (project, number);
    _named(repository, number);
    if (_reviewOfPull(project, number) case final review?) {
      _issues.putIfAbsent(key, () => _answersIn(review, number));
    }
    if (!_issuesHeld.contains(key)) {
      if (_issues[key] case final issue?) listener.add(issue);
    }
    final changes = _issueChanges.stream
        .where((changed) => changed == key)
        .listen((_) {
          if (_issues[key] case final issue?) listener.add(issue);
        });
    listener.onCancel = changes.cancel;
  });

  /// Holds project [project]'s issue [number] unread: each watch opened
  /// from now tells nothing until [tellIssue], as while the server reads
  /// it from GitHub.
  void holdIssue(ProjectId project, int number) =>
      _issuesHeld.add((project, number));

  /// Tells each watch of [issue], in project [project], and each opened
  /// after, as the server tells what it read.
  void tellIssue(ProjectId project, IssueGlance issue) {
    final key = (project, issue.number);
    _issues[key] = issue;
    _issuesHeld.remove(key);
    _issueChanges.add(key);
    _replyWaits(project, issue);
  }

  /// What the next replies kept wait for before the server answers, one
  /// each in order, as writes the server takes its time with; none once
  /// spent.
  final issueRepliesWait = <Future<void>>[];

  /// Whether the server answers what it kept a reply as; one from before A804
  /// doesn't.
  var saysReplyKept = true;

  /// Keeps [words] as the issue's one reply, as GitHub gets them, at the fake's
  /// clock, under the one that waits where it [joins] that, and tells each watch
  /// of it, as the server would, once its wait ends ([issueRepliesWait]); blank
  /// words are refused. The draft of its [box] they were goes with them (A784).
  /// It answers what they were kept as ([saysReplyKept]).
  @override
  Future<String?> replyToIssue(
    ProjectId project,
    int number,
    String words, {
    bool joins = false,
    String? repository,
    DraftPlace? box,
  }) => _from(box, null, () async {
    _named(repository, number);
    issueReplyCalls.add(('keep', repository));
    final kept = await _replies(project, number, words, joins: joins);
    if (box != null && box.isIssue) _boxTaken(project, number, box);
    return saysReplyKept ? kept : null;
  });

  Future<String> _replies(
    ProjectId project,
    int number,
    String words, {
    required bool joins,
  }) async {
    await _waitFirst(issueRepliesWait);
    if (words.trim().isEmpty) throw const Refused('a reply needs its words');
    final kept = lacks.contains('projects.gitHubWords')
        ? words.trim()
        : _onGitHub(project, words.trim());
    final issue = _issueOf(project, number);
    final waiting = joins ? issue.reply?.words : null;
    tellIssue(
      project,
      issue.replied(
        IssueReply(
          words: waiting == null ? kept : joinedWords(waiting, kept),
          at: _clock.now(),
        ),
      ),
    );
    return kept;
  }

  /// The issue's agent, chat [by], drafts [words] as your reply, in place
  /// of the one that stands, and each watch of it is told, as the server
  /// tells its agent's `ruddr note draft` (S591's wire).
  void draftIssueReply(
    ProjectId project,
    int number,
    String words, {
    required ChatId by,
  }) => tellIssue(
    project,
    _issueOf(
      project,
      number,
    ).replied(IssueReply(words: words, at: _clock.now(), byChat: by)),
  );

  /// What waits for Post in each project (S709), by its row's key: what
  /// [unposted] and [tellUnposted] gave, then as each reply and each
  /// review's draft moves here, on any device.
  final Map<ProjectId, Map<String, Unposted>> _unposted;
  final _unpostedChanges = StreamController<ProjectId>.broadcast();

  /// Each row deleted, by its key, and what brings each back, by what its
  /// drop returned.
  final unpostedDropped = <String>[];
  final _unpostedBack = <String, void Function()>{};

  /// What the next Delete, or its Undo, of what isn't posted is refused
  /// with, while it's set.
  String? unpostedRefusal;

  @override
  Stream<List<Unposted>> watchUnposted(ProjectId project) =>
      Stream.multi((listener) {
        List<Unposted> now() =>
            List.unmodifiable(_unposted[project]?.values ?? const []);
        listener.add(now());
        final changes = _unpostedChanges.stream
            .where((changed) => changed == project)
            .listen((_) => listener.add(now()));
        listener.onCancel = changes.cancel;
      });

  /// Tells each watch of what waits in [project] its [rows] as they are
  /// now, as the server tells each written, posted or dropped, here or on
  /// another device.
  void tellUnposted(ProjectId project, List<Unposted> rows) {
    _unposted[project] = {for (final row in rows) row.key: row};
    _unpostedChanges.add(project);
  }

  /// [row] waits in [project] now, or, gone, [key] no longer does.
  void _waits(ProjectId project, String key, Unposted? row) {
    final rows = _unposted.putIfAbsent(project, () => {});
    if (row == null) {
      if (rows.remove(key) == null) return;
    } else {
      rows[key] = row;
    }
    _unpostedChanges.add(project);
  }

  /// When the words each issue's box holds were typed there.
  final _issueTypedAt = <(ProjectId, int), DateTime>{};

  /// [issue]'s reply waits in [project] while it stands, on its card or on
  /// its box's Reply side, whichever was written last (S709).
  void _replyWaits(ProjectId project, IssueGlance issue) {
    // A comment in a pull request's Conversation is its review's row's (A784).
    if (_reviewOfPull(project, issue.number) case final review?) {
      return _reviewWaits(review.page);
    }
    final key = 'reply/${project.value}/${issue.number}';
    final waits = _waitsOn(project, issue);
    _waits(
      project,
      key,
      waits == null
          ? null
          : Unposted(
              key: key,
              kind: UnpostedKind.reply,
              repository: _gitHubOf(project) ?? '',
              number: issue.number,
              title: issue.title,
              author: issue.post.login,
              avatarUrl: issue.post.avatarUrl,
              byYou: issue.post.login == issue.login,
              state: issue.open ? UnpostedState.open : UnpostedState.closed,
              words: waits.words,
              writtenAt: waits.at,
              byChat: waits.byChat,
              inBox: waits.inBox,
            ),
    );
  }

  /// What waits of your reply to [issue], of [project]: the words written last,
  /// on its card or on its box's Reply side, and the chat whose agent drafted
  /// all of it; null for none.
  ({String words, DateTime at, bool inBox, ChatId? byChat})? _waitsOn(
    ProjectId project,
    IssueGlance issue,
  ) {
    final reply = issue.reply;
    final typed = (issue.draftNote ?? false)
        ? ''
        : issue.draft?.text.trim() ?? '';
    final at = _issueTypedAt[(project, issue.number)] ?? _clock.now();
    if (typed.isNotEmpty && (reply == null || at.isAfter(reply.at))) {
      return (words: typed, at: at, inBox: true, byChat: null);
    }
    if (reply == null) return null;
    return (
      words: reply.words,
      at: reply.at,
      inBox: false,
      byChat: typed.isEmpty ? reply.byChat : null,
    );
  }

  /// PR review [page]'s drafts wait in its project while any stands
  /// (S709), and your comment in its Conversation with them (A784), what its
  /// row says of its pull request kept.
  void _reviewWaits(PageId page) {
    final opened = _pullOpens.entries
        .where((each) => each.value.id == page)
        .firstOrNull;
    final answered = switch ((_pageNamed(page)?.project, _pullOf(page))) {
      (final project?, final number?)
          when _issues.containsKey((project, number)) =>
        (project, number),
      _ => null,
    };
    final pullKey = opened?.key ?? answered;
    if (pullKey == null) return;
    final (project, number) = pullKey;
    final comment = switch (_issues[pullKey]) {
      final issue? => _waitsOn(project, issue),
      null => null,
    };
    final thread = _pageViews[page]?.thread ?? const <PageEntry>[];
    final drafts = reviewDraftsOf(thread).values.toList();
    final rows = _unposted[project]?.values ?? const <Unposted>[];
    final was = rows
        .where(
          (row) =>
              row.kind == UnpostedKind.review &&
              (row.page == page || row.number == number),
        )
        .firstOrNull;
    final key = was?.key ?? 'review/${project.value}/$number';
    if (drafts.isEmpty && comment == null) {
      if (was?.page == null) return;
      return _waits(project, key, was!.begun ? was.begunAlone : null);
    }
    final kinds = {
      for (final entry in thread) ?entry.id: reviewDraftKindOf(entry, thread),
    };
    int of(ReviewDraftKind kind) =>
        drafts.where((draft) => kinds[draft.note] == kind).length;
    final newest = drafts.isEmpty
        ? null
        : drafts.reduce((a, b) => b.at.isBefore(a.at) ? a : b);
    final last =
        newest == null || comment != null && !comment.at.isBefore(newest.at)
        ? (words: comment!.words, at: comment.at)
        : (words: newest.words ?? '', at: newest.at);
    final pull = _pullRequests[project]
        ?.where((row) => row.number == number)
        .firstOrNull;
    _waits(
      project,
      key,
      Unposted(
        key: key,
        kind: UnpostedKind.review,
        repository: was?.repository ?? _gitHubOf(project) ?? '',
        number: number,
        title: pull?.title ?? was?.title ?? '',
        author: pull?.author ?? was?.author ?? '',
        avatarUrl: pull?.avatarUrl ?? was?.avatarUrl ?? '',
        byYou: pull?.byYou ?? was?.byYou ?? false,
        state: was?.state ?? UnpostedState.open,
        posts: was?.posts ?? true,
        page: page,
        comments: of(ReviewDraftKind.line),
        replies: of(ReviewDraftKind.reply),
        summary: of(ReviewDraftKind.summary) > 0,
        begun: was?.begun ?? false,
        begunComments: was?.begunComments,
        words: last.words,
        writtenAt: last.at,
        byChat: drafts.any((draft) => draft.byYou)
            ? null
            : {
                for (final draft in drafts) draft.byChat,
                if (comment != null) comment.byChat,
              }.singleOrNull,
        inBox: comment?.inBox ?? false,
        comment: comment != null,
      ),
    );
  }

  /// Takes away what's kept here under [key] as the server does (S709): a
  /// reply, or each draft of a review, one begun on GitHub staying.
  @override
  Future<String> dropUnposted(String key) async {
    if (unpostedRefusal case final refusal?) throw Refused(refusal);
    final (project, row) =
        [
          for (final MapEntry(key: project, value: rows) in _unposted.entries)
            if (rows[key] case final row?) (project, row),
        ].firstOrNull ??
        (throw const Refused('nothing waits there'));
    unpostedDropped.add(key);
    final dropped = 'dropped ${unpostedDropped.length}';
    // Your comment on a pull request goes with its review (A784).
    final answers = row.comment ? _issues[(project, row.number)] : null;
    if (row.page case final page? when _pageViews.containsKey(page)) {
      final view = _pageViews[page]!;
      var after = view;
      for (final note in reviewDraftsOf(view.thread).keys) {
        after = after.gained(
          PageEntry(kind: PageEntryKind.discard, at: _clock.now(), note: note),
        );
      }
      _unpostedBack[dropped] = () {
        tellPage(page, view);
        if (answers != null) tellIssue(project, answers);
        _waits(project, key, row);
      };
      tellPage(page, after);
      if (answers != null) {
        tellIssue(
          project,
          answers
              .replied(null)
              .drafted(
                ChatDraft(text: '', version: (answers.draft?.version ?? 0) + 1),
              ),
        );
      }
    } else if (_issues[(project, row.number)] case final issue?
        when row.kind == UnpostedKind.reply &&
            (issue.reply != null || row.inBox)) {
      final box = (issue.draftNote ?? false) ? null : issue.draft;
      _unpostedBack[dropped] = () {
        tellIssue(project, _issueOf(project, row.number).replied(issue.reply));
        if (box != null) _draftIssue(project, row.number, box.text);
      };
      tellIssue(project, issue.replied(null));
      if (box != null) _draftIssue(project, row.number, '');
    } else {
      _unpostedBack[dropped] = () => _waits(project, key, row);
    }
    _waits(project, key, row.begun ? row.begunAlone : null);
    return dropped;
  }

  /// Takes the draft in note [note]'s thread away as the server's
  /// `unposted.dropDraft` does (A670): one with no draft is refused, and the
  /// Post sheet's reply it held goes with it. Its Undo puts it back unless a
  /// newer one stands there, as whose word its thread stood (A717).
  @override
  Future<String?> dropDraft(PageId page, String note) async {
    await _takesPageAct();
    await notedAfter;
    if (unpostedRefusal case final refusal?) throw Refused(refusal);
    final view = _pageViews[page];
    final draft = view == null ? null : reviewDraftsOf(view.thread)[note];
    if (draft == null) throw Refused('$note holds no draft');
    final yourWord = !view!.notes
        .firstWhere((each) => each.id == note)
        .agentsLast;
    reviewDraftsDiscarded.add((page, note));
    if (reviewPostSheets[page] case final sheet?) {
      reviewPostSheets[page] = ReviewPostSheet(
        login: sheet.login,
        repository: sheet.repository,
        number: sheet.number,
        review: sheet.review,
        stamp: sheet.stamp,
        notifies: sheet.notifies,
        replies: [
          for (final reply in sheet.replies)
            if (reply.note != note) reply,
        ],
        waiting: sheet.waiting,
      );
    }
    tellPage(
      page,
      view.gained(
        PageEntry(kind: PageEntryKind.discard, at: _clock.now(), note: note),
      ),
    );
    return _dropped(() {
      final now = _pageViews[page]!;
      if (reviewDraftsOf(now.thread).containsKey(note)) return;
      tellPage(
        page,
        now.gained(
          PageEntry(
            kind: PageEntryKind.draft,
            at: draft.at,
            id: 'n${_nextOnPage(page, now)}',
            note: note,
            words: draft.words,
            byYou: draft.byYou,
            byChat: draft.byChat,
            yourWord: yourWord,
          ),
        ),
      );
    });
  }

  /// Takes your reply to the issue away as the server's `unposted.dropReply`
  /// does (A670), its box as it is; one with none is refused. Its Undo puts it
  /// back unless a newer one waits.
  @override
  Future<String?> dropIssueReply(
    ProjectId project,
    int number, {
    String? repository,
  }) async {
    _named(repository, number);
    if (unpostedRefusal case final refusal?) throw Refused(refusal);
    final issue = _issueOf(project, number);
    if (issue.reply == null) throw const Refused('nothing waits there');
    tellIssue(project, issue.replied(null));
    return _dropped(() {
      final now = _issueOf(project, number);
      if (now.reply == null) tellIssue(project, now.replied(issue.reply));
    });
  }

  /// Keeps [back], which brings back what a Delete took, and gives what its
  /// Undo names it by; none from a server older than the app ([lacks]).
  String? _dropped(void Function() back) {
    if (lacks.contains('unposted.dropDraft')) return null;
    final dropped = 'dropped alone ${_unpostedBack.length + 1}';
    _unpostedBack[dropped] = back;
    return dropped;
  }

  /// What each Undo of what isn't posted brought back, by what its Delete
  /// returned, in order.
  final unpostedRestored = <String>[];

  @override
  Future<void> restoreUnposted(String dropped) async {
    if (unpostedRefusal case final refusal?) throw Refused(refusal);
    unpostedRestored.add(dropped);
    _unpostedBack.remove(dropped)?.call();
  }

  /// Each issue's box kept as its reply, in order: its project and its
  /// number.
  final issueBoxesKept = <(ProjectId, int)>[];

  /// Keeps the words on the box's Reply side as the issue's reply, under one
  /// that waits but the one they edit, and empties the box; with none there, a
  /// reply that waits stays, and it's refused with neither, or with a picture
  /// there, as the server does (S709; A620).
  @override
  Future<void> keepIssueBox(
    ProjectId project,
    int number, {
    String? repository,
  }) async {
    _named(repository, number);
    issueBoxesKept.add((project, number));
    final issue = _issueOf(project, number);
    final typed = (issue.draftNote ?? false) ? '' : issue.draft?.text ?? '';
    if (typed.trim().isEmpty) {
      if (issue.reply != null) return;
      throw const Refused('nothing waits in its box');
    }
    if (issue.draft!.images.isNotEmpty) {
      throw const Refused(wordsAloneOnGitHub);
    }
    final edits = switch (issue.draft!.extra) {
      final extra? => (jsonDecode(extra) as Map)[editsBeside],
      null => null,
    };
    await _replies(
      project,
      number,
      typed,
      joins: edits != issue.reply?.at.toUtc().toIso8601String(),
    );
    _draftIssue(project, number, '');
  }

  /// Each place sent for an issue, in order: its project, its number and
  /// the id of the post or comment seen last.
  final issuePlacesSent = <(ProjectId, int, int)>[];

  /// Moves your place on to [upTo], as the server would: never back, by
  /// where it stands in the issue, and never to one it doesn't hold. Where
  /// the place's own comment is gone, by when it was written: one written
  /// no later stands before the place (S591's wire).
  @override
  Future<void> seenIssue(ProjectId project, int number, int upTo) async {
    issuePlacesSent.add((project, number, upTo));
    final issue = _issueOf(project, number);
    final said = issue.said;
    final to = said.indexWhere((each) => each.id == upTo);
    if (to < 0) return;
    final from = said.indexWhere((each) => each.id == issue.seenUpTo);
    final before = switch ((from, issue.seenAt)) {
      (>= 0, _) => to <= from,
      (_, final at?) => !said[to].at.isAfter(at),
      _ => false,
    };
    if (before) return;
    tellIssue(project, issue.seenTo(said[to]));
  }

  /// Each issue opened in Ruddr ([openIssue]), in order: its project and
  /// its number.
  final issuesOpened = <(ProjectId, int)>[];

  /// The page the fake opens for issue [number] (S591), by a number of its
  /// own, out of the way of the pages it's given.
  static PageId issuePageOf(int number) => PageId(900000 + number);

  /// The page of [project]'s issue [number], of the repository it reads now: one
  /// that reads another from then on has another page for that one's issue of
  /// the same number, as on the server (S591), the first of them
  /// [issuePageOf].
  PageId _issuePageId(ProjectId project, int number) {
    final repository = _projects
        .where((each) => each.id == project)
        .firstOrNull
        ?.gitHub
        ?.toLowerCase();
    for (
      var id = issuePageOf(number);
      ;
      id = PageId(id.value + _issuePagesApart)
    ) {
      final page = _issuePages[id];
      if (page == null ||
          page.project == project && page.repository == repository) {
        return id;
      }
    }
  }

  /// How far apart the pages of two issues of one number are, by their ids.
  static const _issuePagesApart = 100000;

  /// The issues' pages opened, by their ids: no list of pages holds them,
  /// and each is held by the chat its issue is linked to ([_linkIssue]).
  final _issuePages = <PageId, AgentPage>{};

  /// Page [id] as the server holds it: one a list holds, else an issue's
  /// (S591), which none does.
  AgentPage? _pageNamed(PageId id) =>
      _pages.where((each) => each.id == id).firstOrNull ?? _issuePages[id];

  /// What opening an issue's page waits for, when set, as a slow server's
  /// does.
  Future<void>? issueOpensAfter;

  /// Opens the issue as the server's `issues.open` does (S591): its page as
  /// it stands, else a new one, of version 1 alone, its notes going at
  /// once, held by the chat the issue is linked to, none while it's linked
  /// to none; no list of pages gets it.
  @override
  Future<AgentPage> openIssue(ProjectId project, int number) async {
    issuesOpened.add((project, number));
    await issueOpensAfter;
    return _issuePageOf(project, number);
  }

  /// The issue's page as it stands, else a new one, as [openIssue] and the
  /// first note on one never opened make it (S591).
  AgentPage _issuePageOf(ProjectId project, int number) {
    // The project's copy holds it, as its glance or its list's row.
    final glance = _issues[(project, number)];
    final row = (_projectIssues[project] ?? const <ProjectIssue>[])
        .where((each) => each.number == number)
        .firstOrNull;
    if (glance == null && row == null) {
      throw Refused('no issue #$number in project ${project.value}');
    }
    final id = _issuePageId(project, number);
    if (_issuePages[id] case final opened?) return opened;
    _pageViews[id] ??= AgentPageView(page: id, version: 1, file: '');
    final of = _projects.firstWhere((each) => each.id == project);
    final opened = _issuePages[id] = _withLine(
      AgentPage(
        id: id,
        project: project,
        topic: 'issue-${of.name.toLowerCase()}-$number',
        chat: glance?.chat ?? row?.chat,
        file: '',
        latestVersion: 1,
        kind: PageKind.issue,
        title: glance?.title ?? row?.title,
        issue: number,
        repository: of.gitHub?.toLowerCase(),
      ),
    );
    _issuePageChanges.add(null);
    return opened;
  }

  /// Each first note that named its chat ([noteToIssue]), in order: its
  /// project, its issue and the chat.
  final issueNotesTo = <(ProjectId, int, ChatId)>[];

  /// Takes your first note on the issue's page as the server's
  /// `issues.noteTo` does (S591): the issue linked to [chat], as a give
  /// links it, then the note on its page, which goes to that chat. Once a
  /// chat holds the page, it's refused.
  @override
  Future<PageEntry> noteToIssue(
    ProjectId project,
    int number,
    ChatId chat, {
    required String path,
    required String words,
    QuotedWords? quoted,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    bool drafts = false,
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () async {
    issueNotesTo.add((project, number, chat));
    if (_issuePageOf(project, number).chat != null) {
      throw Refused('#$number is with a chat: its notes go to it');
    }
    _linkIssue(project, number, chat);
    return _takeFirstNote(
      _issuePageId(project, number),
      path: path,
      words: words,
      quoted: quoted,
      images: images,
      chips: chips,
      drafts: drafts,
      sendId: sendId,
      box: box ?? DraftPlace.issue(project, number, null),
    );
  });

  /// Takes your first note on issue's page [id], as a page's note, its element
  /// its [path], with the draft it took of its [box].
  Future<PageEntry> _takeFirstNote(
    PageId id, {
    required String path,
    required String words,
    QuotedWords? quoted,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    bool drafts = false,
    String? sendId,
    required DraftPlace box,
  }) {
    if (chips.isNotEmpty) chipsSent.add((id, chips));
    final kept = trimmedWithChips(words, chips);
    return _takeOnPage(
      id,
      (at) => PageEntry(
        kind: PageEntryKind.note,
        at: _clock.now(),
        id: 'n$at',
        note: 'n$at',
        words: kept.text,
        images: _keptOnPage(id, images),
        chips: kept.chips,
        version: 1,
        path: path,
        text: path,
        address: '',
        quoted: quoted,
        asksDraft: drafts,
        sendId: _carried(sendId),
      ),
      box: box,
    );
  }

  /// Draft reply as the server's `issues.askDraft` takes it (S591): a write
  /// in note [note]'s thread, your [words] as its ask, marked as asking for
  /// a draft.
  @override
  Future<PageEntry> askIssueDraft(
    ProjectId project,
    int number,
    String? note,
    String words, {
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () {
    final page = _issuePageOf(project, number).id;
    if (chips.isNotEmpty) chipsSent.add((page, chips));
    final kept = trimmedWithChips(words, chips);
    return _takeOnPage(
      page,
      (at) => PageEntry(
        // From the box, with no thread, a new note on the whole issue.
        kind: note == null ? PageEntryKind.note : PageEntryKind.write,
        at: _clock.now(),
        id: 'n$at',
        note: note ?? 'n$at',
        words: kept.text,
        chips: kept.chips,
        version: note == null ? 1 : null,
        path: note == null ? issueNotePath : null,
        text: note == null ? issueNotePath : null,
        address: note == null ? '' : null,
        asksDraft: true,
        sendId: _carried(sendId),
      ),
      box: box,
    );
  });

  /// Each draft of an issue's box written ([setIssueDraft]), in order: its
  /// project, its number, its words and whether it's on the box's Note.
  final issueDraftsWritten = <(ProjectId, int, String, bool)>[];

  /// Whether the connection is gone for what a box of an issue holds: no write
  /// of it reaches the server, and each fails (A784).
  var issueDraftsUnreached = false;

  /// Those of an issue of a repository its project no longer reads, in order:
  /// that repository, its number, its words and whether it's on the box's Note.
  final issueDraftsElsewhere = <(String, int, String, bool)>[];

  /// What the next of them wait for before the server answers, one each in
  /// order; none once spent.
  final issueDraftsWait = <Future<void>>[];

  /// Keeps [text] as the issue's box's draft as the server's
  /// `issues.setDraft` does (S591): numbered one more than the last, on
  /// its [note] side, and told on the issue's watch. One of another
  /// [repository] than the project's is that one's issue's, which it holds
  /// none of ([issueDraftsElsewhere]).
  @override
  Future<ChatDraft> setIssueDraft(
    ProjectId project,
    int number,
    String text, {
    bool note = false,
    String? repository,
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) async {
    if (issueDraftsUnreached) throw StateError('The connection is gone.');
    _named(repository, number);
    // A pull request's Conversation is of its review's repository (A784).
    if (repository != null &&
        repository != _gitHubOf(project) &&
        _reviewOfPull(project, number) == null) {
      issueDraftsElsewhere.add((repository, number, text, note));
      return ChatDraft(
        text: text,
        version: issueDraftsElsewhere.length,
        images: images,
        chips: chips,
      );
    }
    issueDraftsWritten.add((project, number, text, note));
    final draft = _draftIssue(
      project,
      number,
      text,
      note: note,
      images: images,
      chips: chips,
      extra: extra,
      typed: typed,
    );
    await _waitFirst(issueDraftsWait);
    return draft;
  }

  /// The issue's box's draft [text], one version past the last, on its
  /// [note] side, told on its watch; empty, a clear, as the server's when
  /// its words go.
  ChatDraft _draftIssue(
    ProjectId project,
    int number,
    String text, {
    bool note = false,
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) {
    final issue = _issueOf(project, number);
    if (_lastWrites.isOld((project, number), typed?.write)) return issue.draft!;
    final when = typedWhen(clockOf(issue.draft), typed, _clock.now());
    if (when == null) return issue.draft!;
    final draft = ChatDraft(
      text: text,
      version: (issue.draft?.version ?? 0) + 1,
      at: when,
      images: images,
      chips: chips,
      // What the box kept goes with its words.
      extra: text.isEmpty && images.isEmpty || (extra?.isEmpty ?? true)
          ? null
          : extra,
      write: typed?.write,
    );
    _issueTypedAt[(project, number)] = _clock.now();
    tellIssue(project, issue.drafted(draft, note: note));
    return draft;
  }

  /// The sheet as the server reads it: as the issue's [IssueGlance.login],
  /// to the project's repository, GitHub notifying the issue's people but
  /// you, and the reply's words. With no reply, it's refused, as once it finds
  /// the one GitHub had taken ([losesIssuePostAnswer]).
  @override
  Future<IssuePostSheet> issuePostSheet(
    ProjectId project,
    int number, {
    String? repository,
  }) async {
    _named(repository, number);
    issueReplyCalls.add(('sheet', repository));
    if (_issuePostsTaken.remove((project, number)) case final taken?) {
      _issuePosted(project, number, taken);
    }
    await _waitFirst(issuePostSheetsWait);
    final issue = _issueOf(project, number);
    final reply = issue.reply;
    if (reply == null) throw const Refused('no reply waits for Post');
    return IssuePostSheet(
      login: issue.login,
      repository:
          repository ??
          _projects.where((each) => each.id == project).firstOrNull?.gitHub ??
          '',
      notifies: [
        for (final login in {
          issue.post.login,
          for (final comment in issue.comments) comment.login,
        })
          if (login != issue.login) login,
      ],
      words: reply.words,
    );
  }

  /// Posts the reply as GitHub would, once: it joins the issue's comments,
  /// as yours, or a pull request's Conversation, in its review (A784), and the
  /// draft goes; refused while [issuePostRefusal] is set,
  /// or when the reply no longer reads [words], the draft kept, once its wait
  /// ends ([issuePostsWait]).
  @override
  Future<void> postIssueReply(
    ProjectId project,
    int number, {
    required String words,
    String? repository,
  }) async {
    _named(repository, number);
    issueReplyCalls.add(('post', repository));
    await _waitFirst(issuePostsWait);
    final issue = _issueOf(project, number);
    if (issuePostRefusal case final refusal?) throw Refused(refusal);
    final reply = issue.reply;
    if (reply == null || reply.words != words) {
      throw const Refused(replyChangedSincePressed);
    }
    issueRepliesPosted.add((project, number, words));
    if (losesIssuePostAnswer) {
      losesIssuePostAnswer = false;
      _issuePostsTaken[(project, number)] = words;
      throw const Refused(issuePostLost);
    }
    _issuePosted(project, number, words);
    await _waitFirst(issuePostAnswersWait);
  }

  /// GitHub has your reply [words] to the issue: it's among its comments, and
  /// its draft gone.
  void _issuePosted(ProjectId project, int number, String words) {
    final issue = _issueOf(project, number);
    if (_reviewOfPull(project, number) case final review?) {
      final id = 900000 + issueRepliesPosted.length;
      final read = review.github ?? const ReviewGitHub();
      tellReview(
        review.withGitHub(
          ReviewGitHub(
            talk: [
              ...read.talk,
              ReviewTalk(
                kind: ReviewTalkKind.comment,
                who: issue.login,
                at: _clock.now(),
                body: words,
                url: '${review.url}#issuecomment-$id',
              ),
            ],
            threads: read.threads,
            pending: read.pending,
            login: read.login,
          ),
        ),
      );
    }
    tellIssue(
      project,
      issue.commented(
        IssueComment(
          id: 900000 + issueRepliesPosted.length,
          login: issue.login,
          association: 'MEMBER',
          at: _clock.now(),
          body: words,
        ),
      ),
    );
    // Its box's draft goes with it, for every device, only where the box
    // holds the words that went: others stay, as they weren't posted
    // (S591).
    if (issue.draft case final draft?
        when draft.text.trim().isNotEmpty &&
            draft.text.trim() == words.trim()) {
      _draftIssue(project, number, '');
    }
  }

  /// Project [project]'s issue [number] as the fake holds it, or what you
  /// answer on its pull request of that number ([_answersIn]); none is refused.
  IssueGlance _issueOf(ProjectId project, int number) =>
      _issues[(project, number)] ??
      switch (_reviewOfPull(project, number)) {
        final review? => _issues[(project, number)] = _answersIn(
          review,
          number,
        ),
        null => throw Refused('no issue #$number in project ${project.value}'),
      };

  /// Moves project [project]'s pull requests by [login] to [lane], and
  /// tells each watch of them.
  void _moveRowsOf(ProjectId project, String login, PullRequestLane lane) {
    final rows = _pullRequests[project];
    if (rows == null) return;
    _pullRequests[project] = List.unmodifiable([
      for (final row in rows) row.author == login ? row.inLane(lane) : row,
    ]);
    _pullsChanged(project);
  }

  /// What each review's card says where [tellReviewCard] told it, by its page:
  /// any other says what its review does, with nothing of its PR, as from a
  /// server before S1022.
  final _reviewCards = <PageId, ChatReview>{};
  final _reviewCardChanges = StreamController<PageId>.broadcast();

  /// Tells the chat that holds review [page] what its card says now, as the
  /// server does once something the card draws moved (S1022).
  void tellReviewCard(PageId page, ChatReview card) {
    _reviewCards[page] = card;
    _reviewCardChanges.add(page);
  }

  /// Tells each watch of [review] as it is now, as the server tells a new
  /// head or a move of its state.
  void tellReview(Review review) {
    _reviews[review.page] = review;
    _reviewChanges.add(review);
  }

  @override
  Future<void> markReview(PageId page, List<String> changes, bool marked) {
    reviewMarks.add((
      page: page,
      changes: changes,
      file: null,
      commit: null,
      marked: marked,
    ));
    return _marking(page, changes, marked);
  }

  @override
  Future<void> markReviewFile(PageId page, String path, bool marked) {
    final review = _reviews[page];
    final file = review?.fileAt(path);
    if (review == null || file == null) {
      throw Refused('the review changes no file $path');
    }
    final changes = [for (final change in file.changes) change.id];
    reviewMarks.add((
      page: page,
      changes: changes,
      file: path,
      commit: null,
      marked: marked,
    ));
    return _marking(page, changes, marked);
  }

  @override
  Future<void> markReviewCommit(PageId page, String sha, bool marked) {
    final commit = _reviews[page]?.commitOf(sha);
    if (commit == null) throw Refused('the review has no commit $sha');
    final changes = commit.changes ?? const <String>[];
    // Its mark reads its lens (S224), which its stream tells from then on.
    if (sendsStaged) (_lensesSent[page] ??= {}).add(commit.key);
    reviewMarks.add((
      page: page,
      changes: changes,
      file: null,
      commit: sha,
      marked: marked,
    ));
    return _marking(page, changes, marked);
  }

  /// Each review's tests as sentences (S518), by its page, as
  /// `reviews.tests` reads them; none for a review not here, which shows no
  /// Tests.
  final reviewTestsGiven = <PageId, ReviewTests>{};

  /// Each mark of tests asked for, in order: its review, its file, the
  /// calls it names and whether it marks.
  final reviewTestMarks =
      <({PageId page, String path, List<String> calls, bool marked})>[];

  @override
  Future<ReviewTests> reviewTests(PageId page) async =>
      reviewTestsGiven[page] ?? const ReviewTests(head: '');

  /// Marks [calls] of review [page]'s test file at [path], each with every
  /// call it holds, as the server does (S518): a part of a change that
  /// runs across calls marked alone, the change whole once each of its
  /// parts is; one taken back from a change marked whole leaving its other
  /// parts marked.
  @override
  Future<void> markReviewTests(
    PageId page,
    String path,
    List<String> calls,
    bool marked,
  ) {
    final review = _reviews[page];
    final file = reviewTestsGiven[page]?.files
        .where((each) => each.path == path)
        .firstOrNull;
    if (review == null || file == null) {
      throw Refused('the review has no tests at $path');
    }
    reviewTestMarks.add((page: page, path: path, calls: calls, marked: marked));
    final through = file.markedThrough(calls, review.state, marked: marked);
    if (through == null) throw Refused('$path has no call of $calls');
    return _marking(page, through.changes, marked, parts: through.parts);
  }

  /// Marks [changes] of review [page], or takes their marks back, as the
  /// server does ([Review.marking]). Given [parts], the parts marked through
  /// tests' marks stand as it says.
  Future<void> _marking(
    PageId page,
    List<String> changes,
    bool marked, {
    Set<String>? parts,
  }) async {
    await _takesPageAct();
    final review = _reviews[page];
    if (review == null) throw Refused('no review ${page.value}');
    tellReview(review.marking(changes, marked: marked, parts: parts));
  }

  /// Its agent's ask, as the page held it when told, waits on you no
  /// longer: its page is told again without it, as the server tells it
  /// (A199); one its agent asked after stays. Its row in Code's Work is
  /// the test's to tell ([tellWork]).
  @override
  Future<void> openedReview(PageId page) async {
    openedReviews.add(page);
    final told = _pages
        .where((row) => row.id == page && row.waitsOnYou == WorkWaits.ask)
        .firstOrNull
        ?.waitsOnYouSince;
    if (reviewOpenedFailure case final failure?) {
      reviewOpenedFailure = null;
      throw failure;
    }
    if (reviewOpenedHeld case final held?) await held;
    bool asks(AgentPage row) =>
        row.id == page &&
        row.waitsOnYou == WorkWaits.ask &&
        row.waitsOnYouSince == told;
    if (!_pages.any(asks)) return;
    agentPages = [
      for (final row in _pages)
        asks(row)
            ? row.copyWith(waitsOnYou: () => null, waitsOnYouSince: () => null)
            : row,
    ];
  }

  /// Keeps [upTo] on review [page], never moved back, and tells its state, as
  /// the server does (A763).
  @override
  Future<void> seenReviewGitHub(PageId page, DateTime upTo) async {
    reviewsGitHubSeen.add((page, upTo));
    if (reviewGitHubSeenFailure case final failure?) {
      reviewGitHubSeenFailure = null;
      throw failure;
    }
    final review = _reviews[page];
    if (review == null) return;
    final state = review.state;
    if (!(state.gitHubSeenAt?.isBefore(upTo) ?? true)) return;
    tellReview(
      review.standing(
        ReviewState(
          head: state.head,
          seenHead: state.seenHead,
          seenAt: state.seenAt,
          seen: state.seen,
          marked: state.marked,
          parts: state.parts,
          since: state.since,
          notOnGitHub: state.notOnGitHub,
          files: state.files,
          commits: state.commits,
          changed: state.changed,
          places: state.places,
          resolvedBases: state.resolvedBases,
          box: state.box,
          ask: state.ask,
          gitHubSeenAt: upTo,
        ),
      ),
    );
  }

  /// Of [folder], a unit's scope, as the server takes it (S459): its
  /// folder's line moves to its head, at now, and the commits since your
  /// review that are its own go; the other folders' lines, their commits
  /// since, and the review's own head and time stand. A folder the review
  /// doesn't hold changes nothing.
  @override
  Future<void> seeReview(
    PageId page, {
    String? folder,
    Map<String, String>? heads,
  }) async {
    reviewsSeen.add(page);
    reviewFoldersSeen.add(folder);
    _readGoes(page, heads);
    final review = _reviews[page];
    if (review == null) return;
    final state = review.state;
    if (folder != null) {
      final head = review.folders
          .where((each) => each.key == folder)
          .firstOrNull
          ?.head;
      if (head == null) return;
      tellReview(
        review.standing(
          ReviewState(
            head: state.head,
            seenHead: state.seenHead,
            seenAt: state.seenAt,
            seen: [
              for (final each in state.seen)
                if (each.folderKey != folder) each,
              ReviewSeen(
                folderKey: folder,
                head: head,
                after: head,
                at: _clock.now(),
              ),
            ],
            marked: state.marked,
            parts: state.parts,
            since: [
              for (final key in state.since)
                if (review.commitOf(key)?.folderKey != folder) key,
            ],
            notOnGitHub: state.notOnGitHub,
            files: state.files,
            commits: state.commits,
            changed: state.changed,
            places: state.places,
            resolvedBases: state.resolvedBases,
            box: state.box,
            ask: state.ask,
            gitHubSeenAt: state.gitHubSeenAt,
          ),
        ),
      );
      return;
    }
    tellReview(
      review.standing(
        ReviewState(
          head: state.head,
          seenHead: state.head,
          marked: state.marked,
          parts: state.parts,
          notOnGitHub: state.notOnGitHub,
          files: state.files,
          commits: state.commits,
          changed: state.changed,
          places: state.places,
          box: state.box,
          ask: state.ask,
          gitHubSeenAt: state.gitHubSeenAt,
        ),
      ),
    );
  }

  /// Each review's files as their ends hold them, by the review, the path
  /// and the end, from line 1 (S117).
  final Map<(PageId, String, CodeSide), List<String>> _reviewFiles;

  /// Each read of a file's lines, in order: its path, its end and its
  /// lines, as `lib/a.dart head 15–40`.
  final reviewLinesRead = <String>[];

  /// What the reads of a file's lines wait for, while it's set, as a slow
  /// server's; and what they fail with, while it's set.
  Future<void>? reviewLinesHeld;
  Object? reviewLinesFailure;

  /// What the read of one range of a file's lines waits for, while it's
  /// there, by the range as [reviewLinesRead] says it, as a slow server's
  /// for a fold's lines alone.
  final reviewLinesHeldAt = <String, Future<void>>{};

  /// The lines [from] to [to] of [path] at its [side], as the server's
  /// `reviews.lines` reads them at the review's head: none past the file's
  /// end; a file the review has no end of is refused, in its words.
  @override
  Future<ReviewLinesRead> reviewLines(
    PageId page,
    String path,
    CodeSide side,
    int from,
    int to,
  ) async {
    reviewLinesRead.add('$path ${side.name} $from–$to');
    await reviewLinesHeld;
    await reviewLinesHeldAt['$path ${side.name} $from–$to'];
    if (reviewLinesFailure case final failure?) throw failure;
    final lines = _reviewFiles[(page, path, side)];
    final review = _reviews[page];
    if (lines == null || review == null) {
      throw Refused('the review has no $path at its ${side.name}');
    }
    final tokens = _reviewTokens[(page, path, side)] ?? const {};
    return (
      first: from,
      lines: lines.sublist(
        (from - 1).clamp(0, lines.length),
        to.clamp(0, lines.length),
      ),
      // Its folder's, in a chat's work, as the server reads it (S130).
      head: review.endsOf(path).head,
      tokens: {
        for (final MapEntry(:key, :value) in tokens.entries)
          if (key >= from && key <= to) key: value,
      },
    );
  }

  /// Each review's files' tokens at their ends, by their lines' numbers, as
  /// a read of their lines gives them (A102); a file of no language has
  /// none.
  final Map<(PageId, String, CodeSide), CodeTokens> _reviewTokens;

  /// Where each name of a review's code is defined, by its position, as its
  /// language's server says (S116); a position with none has none.
  final Map<ReviewPosition, List<ReviewDefinition>> _reviewDefinitions;

  /// What a review's language's server says of each name, by its position
  /// (S116); a position with none has nothing.
  final Map<ReviewPosition, String> _reviewHovers;

  /// Each definition asked for, in order, by its position.
  final reviewDefinitionsAsked = <ReviewPosition>[];

  /// Where each name of a review's code is used or implemented, by what's
  /// asked and its position (S162); a position with none has none.
  final Map<(CodeUses, ReviewPosition), List<CodeUse>> _reviewUses;

  /// What the answer to what's asked at a position waits for, while
  /// it's there, as the uses of a name a test holds on their way.
  final reviewUsesHeld = <(CodeUses, ReviewPosition), Future<void>>{};

  @override
  Future<List<CodeUse>> reviewUses(
    CodeUses uses,
    PageId page,
    String path,
    CodeSide side,
    int line,
    int start,
  ) async {
    final at = (page: page, path: path, side: side, line: line, start: start);
    await reviewUsesHeld[(uses, at)];
    return _reviewUses[(uses, at)] ?? const [];
  }

  /// What a definition's or a hover's answer at a position waits for, while
  /// it's set, as a slow language server's does.
  final reviewLanguageHeld = <ReviewPosition, Future<void>>{};

  /// Each hover asked for, in order, by its position.
  final reviewHoversAsked = <ReviewPosition>[];

  @override
  Future<List<ReviewDefinition>> reviewDefinition(
    PageId page,
    String path,
    CodeSide side,
    int line,
    int start,
  ) async {
    final at = (page: page, path: path, side: side, line: line, start: start);
    reviewDefinitionsAsked.add(at);
    await reviewLanguageHeld[at];
    if (reviewsUnprepared.contains(page)) {
      throw const PackagesNotPrepared("Its packages aren't prepared.");
    }
    return _reviewDefinitions[at] ?? const [];
  }

  /// What the language's server says of each name of a commit's file, as
  /// History opens it (S440), by the commit's key and the name's position;
  /// a position with none has nothing.
  final reviewCommitHovers = <(String, ReviewPosition), String>{};

  /// What they wait for, while it's set, as a slow server's.
  Future<void>? reviewCommitHoversHeld;

  @override
  Future<String?> reviewHover(
    PageId page,
    String path,
    CodeSide side,
    int line,
    int start, {
    String? commit,
  }) async {
    final at = (page: page, path: path, side: side, line: line, start: start);
    if (commit != null) {
      await reviewCommitHoversHeld;
      return reviewCommitHovers[(commit, at)];
    }
    reviewHoversAsked.add(at);
    await reviewLanguageHeld[at];
    return _reviewHovers[at];
  }

  /// The places of each symbol of a review's code, by a position of it, as
  /// its language's server marks them (S198); a position with none has
  /// none.
  final Map<ReviewPosition, List<CodePlace>> _reviewPlaces;

  /// Each symbol's places asked for, in order, by its position.
  final reviewPlacesAsked = <ReviewPosition>[];

  /// The places of the symbol at [at] are [places] from now on, as a new
  /// commit moves them.
  void movePlaces(ReviewPosition at, List<CodePlace> places) =>
      _reviewPlaces[at] = places;

  /// Each review file's blame, by its review and its path, as the server
  /// reads it at the review's head (S199); a file with none has no lines.
  final Map<(PageId, String), CodeBlame> _reviewBlames;

  /// The symbols of each review's repositories Go to finds (A155), by
  /// the review, as its language servers would.
  final reviewFoundSymbols = <PageId, List<CodeFound>>{};

  /// The words each of Go to's asks for symbols looked for, in turn.
  final reviewSymbolsAsked = <String>[];

  /// The folder each of [reviewSymbolsAsked] looked in, a unit's scope
  /// (S459), in turn; null for the whole review's.
  final reviewSymbolsAskedIn = <String?>[];

  /// What the asks for symbols wait for, while it's set, as a slow
  /// server's.
  Future<void>? reviewSymbolsHeld;

  /// Those of [reviewFoundSymbols] whose names hold [words]' letters in
  /// their order, case aside, as a language server's fuzzy match takes
  /// them, the closest first: a name holding them whole before one holding
  /// them apart, then the shorter. None for no words. Of [folder], a
  /// unit's scope, those under its folder alone, as the server searches it
  /// alone (S459).
  @override
  Future<List<CodeFound>> reviewSymbolsNamed(
    PageId page,
    String words, {
    String? folder,
  }) async {
    reviewSymbolsAsked.add(words);
    reviewSymbolsAskedIn.add(folder);
    await reviewSymbolsHeld;
    final wanted = words.trim().toLowerCase();
    if (wanted.isEmpty) return const [];
    bool inOrder(String name) {
      var at = 0;
      for (final letter in name.toLowerCase().split('')) {
        if (at < wanted.length && letter == wanted[at]) at++;
      }
      return at == wanted.length;
    }

    final found = [
      for (final symbol in reviewFoundSymbols[page] ?? const <CodeFound>[])
        if (inOrder(symbol.name) &&
            (folder == null || symbol.place.place.path.startsWith('$folder/')))
          symbol,
    ];
    int closeness(CodeFound symbol) =>
        symbol.name.toLowerCase().contains(wanted) ? 0 : 1;
    return [...found]..sort((a, b) {
      final by = closeness(a).compareTo(closeness(b));
      return by != 0 ? by : a.name.length.compareTo(b.name.length);
    });
  }

  /// Each commit's files' blame at the commit, as History opens them
  /// (S440), by the review, the commit's key and the file's path; a file
  /// with none has no lines.
  final reviewCommitBlames = <(PageId, String, String), CodeBlame>{};

  @override
  Future<CodeBlame?> reviewBlame(
    PageId page,
    String path, {
    String? commit,
  }) async {
    if (commit != null) {
      return reviewCommitBlames[(page, commit, path)] ?? CodeBlame(path: path);
    }
    return _reviewBlames[(page, path)] ?? CodeBlame(path: path);
  }

  /// Each commit's texts at its first parent and at itself, as History's
  /// files name them (S410), by the review, the commit's key and the
  /// blob; and each commit's files' code there, by the review, the
  /// commit's key and the file's path. None for one not set.
  final reviewCommitTextsGiven = <(PageId, String, String), String>{};
  final reviewCommitCodesGiven = <(PageId, String, String), ReviewFileCode>{};

  @override
  Future<Map<String, String>> reviewCommitTexts(
    PageId page,
    String? commit,
    List<String> blobs,
  ) async {
    if (commit == null) {
      if (reviewTextsFail) throw const Refused("Its texts couldn't be read.");
      return {
        for (final MapEntry(key: (its, path, side), value: lines)
            in _reviewFiles.entries)
          if (its == page && blobs.contains(_blobOf(path, side)))
            _blobOf(path, side): lines.join('\n'),
      };
    }
    return {
      for (final blob in blobs)
        blob: ?reviewCommitTextsGiven[(page, commit, blob)],
    };
  }

  /// Where the links of its reviews' Markdown files lead, by the file they're in
  /// and their address; and those asked, with the commit they were asked at.
  final reviewLinksGiven = <(String, String), ReviewLinked>{};
  final reviewLinksAsked = <String>[];

  /// Why a link can't be looked for, while it's set; and what each waits for
  /// before it's answered, by its address.
  Object? reviewLinksFail;
  final reviewLinksHeld = <String, Future<void>>{};

  @override
  Future<ReviewLinked?> reviewLinked(
    PageId page,
    String from,
    String at,
    String address,
  ) async {
    reviewLinksAsked.add('$from $address $at');
    await reviewLinksHeld[address];
    if (reviewLinksFail case final error?) throw error;
    return reviewLinksGiven[(from, address)];
  }

  /// The checks an ask was about, each by its review and its id, whose log its
  /// message names.
  final checksGiven = <(PageId, String)>[];

  /// What its reviews' checks do, each by its id, with its log's lines, from
  /// its first ([CheckLog.firstLine]) on ([setCheck]). Null, as unless it's
  /// given any, for a server from before S970, which reads none.
  Map<String, ({CheckRead check, List<CheckLogLine> lines})>? checksRead;
  final _checksMoved = StreamController<String>.broadcast(sync: true);

  /// The checks watched and the lines asked for, `check from-to`, in order; and
  /// what each of either waits for before it's answered, while it's set.
  final checksWatched = <String>[];
  final checkLinesAsked = <String>[];
  Future<void>? checksHeld;
  Future<void>? checkLinesHeld;

  /// Why a check, and its lines, can't be read, while it's set.
  Object? checksFail;
  Object? checkLinesFail;

  /// How many lines of the step a check ended at come with it.
  int checkTail = 200;

  /// How many lines of a log it gives in one go.
  int checkLinesMost = 1000;

  /// How many of the lines a Find looks for in a log it says.
  int checkFoundMost = 5000;

  /// Where the files its logs name are in the repository, by their paths as a
  /// log has them; and those asked for, in order.
  final checkFilesGiven = <String, String>{};
  final checkFilesAsked = <String>[];

  /// What each ask of where they are waits for before it's answered, and why none
  /// can be, while it's set.
  Future<void>? checkFilesHeld;
  Object? checkFilesFail;

  /// Has check [check] do what it says, telling those who watch it: its log is
  /// [lines], once it's [CheckLogState.kept].
  void setCheck(CheckRead check, {List<CheckLogLine> lines = const []}) {
    (checksRead ??= {})[check.id] = (check: check, lines: lines);
    _checksMoved.add(check.id);
  }

  /// Lines [from] to [to] of check [check]'s log, those it has.
  CheckLogLines _checkLinesOf(String check, int from, int to) {
    final given = checksRead?[check];
    if (given == null) throw const Refused('That check is gone');
    final first = given.check.log.firstLine ?? 1;
    final start = math.max(from, first);
    final end = math.min(
      math.min(to + 1, start + checkLinesMost),
      first + given.lines.length,
    );
    return (
      first: start,
      lines: start >= end
          ? const []
          : given.lines.sublist(start - first, end - first),
    );
  }

  @override
  Stream<CheckTold> watchReviewCheck(PageId page, String check) =>
      Stream.multi((listener) async {
        checksWatched.add(check);
        if (checksRead == null) {
          return listener.addError(const ServerLacks('reviews.watchCheck'));
        }
        // Whether its log's last lines went to it.
        var tailed = false;
        void tell() {
          if (checksFail case final error?) {
            listener
              ..addError(error)
              ..closeSync();
            return;
          }
          final read = checksRead?[check]?.check;
          if (read == null) return;
          final ended = read.ended;
          CheckLogLines? lines;
          if (!tailed && read.log.state == CheckLogState.kept) {
            tailed = true;
            if (ended case CheckStep(:final firstLine?, :final lastLine?)) {
              lines = _checkLinesOf(
                check,
                math.max(firstLine, lastLine - checkTail + 1),
                lastLine,
              );
            }
          }
          listener.addSync((check: read, lines: lines));
        }

        final moves = _checksMoved.stream
            .where((each) => each == check)
            .listen((_) => tell());
        listener.onCancel = moves.cancel;
        await checksHeld;
        if (!listener.isClosed) tell();
      });

  @override
  Future<CheckLogLines> reviewCheckLines(
    PageId page,
    String check,
    int from,
    int to,
  ) async {
    checkLinesAsked.add('$check $from-$to');
    await checkLinesHeld;
    if (checkLinesFail case final error?) throw error;
    return _checkLinesOf(check, from, to);
  }

  @override
  Future<CheckFound> findInReviewCheck(
    PageId page,
    String check,
    String words,
  ) async {
    final given = checksRead?[check];
    final looks = FindWords.of(words);
    final first = given?.check.log.firstLine ?? 1;
    final lines = [
      for (final (at, line) in (given?.lines ?? const []).indexed)
        if (looks.heldBy(logWordsOf(line.text))) first + at,
    ];
    return (lines: lines.take(checkFoundMost).toList(), all: lines.length);
  }

  @override
  Future<List<String?>> reviewCheckFiles(
    PageId page,
    String check,
    List<String> paths,
  ) async {
    checkFilesAsked.addAll(paths);
    await checkFilesHeld;
    if (checkFilesFail case final failed?) throw failed;
    return [for (final path in paths) checkFilesGiven[path]];
  }

  /// The pictures of its reviews' Markdown files, by their address and the commit
  /// they're looked for at; those asked, as `address at`, in order; and what each
  /// waits for before it's answered, by the same.
  final reviewPicturesGiven = <(String, String), ReviewPicture>{};
  final reviewPicturesAsked = <String>[];
  final reviewPicturesHeld = <String, Future<void>>{};

  /// Why no picture can be read, while it's set.
  Object? reviewPicturesFail;

  @override
  Future<ReviewPicture?> reviewPicture(
    PageId page,
    String from,
    String at,
    String address, {
    String? has,
  }) async {
    reviewPicturesAsked.add('$address $at');
    await reviewPicturesHeld['$address $at'];
    if (reviewPicturesFail case final error?) throw error;

    final given = reviewPicturesGiven[(address, at)];
    return given == null || given.blob != has
        ? given
        : (
            path: given.path,
            blob: given.blob,
            type: given.type,
            size: given.size,
            bytes: null,
          );
  }

  @override
  Future<ReviewFileCode?> reviewCommitCode(
    PageId page,
    String commit,
    String path,
  ) async {
    return reviewCommitCodesGiven[(page, commit, path)];
  }

  /// Each review's commits' own diffs, by the review and the commit's key,
  /// as the server reads them from their first parents (S200).
  final Map<(PageId, String), ReviewCommitDiff> _reviewCommitDiffs;

  /// What the reads of a commit's diff fail with, while set, by the path
  /// each asks for: null for the commit's whole, as History opens it, a
  /// file's for that file alone, as a folded one's diff opens.
  final reviewCommitDiffFailures = <String?, Object>{};

  /// What the reads of a commit's diff wait for, while it's set, as a slow
  /// server's.
  Future<void>? reviewCommitDiffHeld;

  /// Its diff, as set; with [path], that file of it alone. One not set
  /// changes nothing; one [reviewCommitDiffFailures] holds fails.
  // ---- A PR's review's own parts (S258).

  /// Each PR's review's Post sheet, as the server reads it from GitHub as
  /// it opens; one not set is refused, as with GitHub off.
  final reviewPostSheets = <PageId, ReviewPostSheet>{};

  /// How many times each review's Post sheet was read.
  final reviewPostSheetReads = <PageId, int>{};

  /// What each review's Post sheet waits for before it comes, when set, as
  /// GitHub read over a slow connection.
  Future<void>? reviewPostSheetHeld;

  /// Each Post review, in order, as `reviews.post` took it.
  final reviewsPosted =
      <({PageId page, ReviewVerdict verdict, String summary, String stamp})>[];

  /// How the server answers each review's Posts that fail, in order, one
  /// each: a refusal in its words, as a sheet that moved since it was read,
  /// or, any error but words, the call's own failure on its way, as an
  /// answer lost. Once each is used, Post goes.
  final reviewPostRefusals = <PageId, List<Object>>{};

  /// The sheet each review's Post leaves for its next read, refused or not,
  /// as GitHub then has what went.
  final reviewPostSheetsAfter = <PageId, ReviewPostSheet>{};

  /// What Post waits for before the server answers, when set.
  Future<void>? reviewPostHeld;

  @override
  Future<PageEntry> askReviewSummary(
    PageId page,
    String words, {
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () {
    final view = _pageViews[page];
    // Your review's summary's thread, begun with the first ask, as the
    // server's is (S258).
    final standing = view?.notes
        .where((note) => onReviewSummary(note.path))
        .firstOrNull;
    return _takeOnPage(
      page,
      (number) => PageEntry(
        kind: standing == null ? PageEntryKind.note : PageEntryKind.write,
        at: _clock.now(),
        id: 'n$number',
        note: standing?.id ?? 'n$number',
        words: trimmedWithChips(words, const []).text,
        path: standing == null ? reviewSummaryPath : null,
        asksDraft: true,
        sendId: _carried(sendId),
      ),
    );
  });

  /// Your note in GitHub's thread [thread] of page [page]'s view, the one
  /// your first words there began (S258); none before them.
  PageNote? _noteInGitHubThread(PageId page, int thread) =>
      notesInGitHub(_pageViews[page]?.notes ?? const [])[thread];

  /// Takes your words in GitHub's thread [thread] of PR review [page] as the
  /// server's `reviews.noteOnGitHub` does (S258): your first there begins
  /// your note in it, on its file and lines, quoting its comments; later
  /// ones are writes in it. Blank words with no image are refused, but for
  /// Draft comment, [draft], as is a thread the review hasn't.
  @override
  Future<PageEntry> noteOnGitHub(
    PageId page,
    int thread,
    String words, {
    required bool draft,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () {
    if (chips.isNotEmpty) chipsSent.add((page, chips));
    final kept = trimmedWithChips(words, chips);
    if (kept.text.isEmpty && images.isEmpty && !draft) {
      throw const Refused('a note needs its text');
    }
    final on = reviewOf(page)?.github?.threadOf(thread);
    if (on == null) throw Refused('the review has no GitHub thread $thread');
    final standing = _noteInGitHubThread(page, thread);
    return _takeOnPage(
      page,
      (number) => PageEntry(
        kind: standing == null ? PageEntryKind.note : PageEntryKind.write,
        at: _clock.now(),
        id: 'n$number',
        note: standing?.id ?? 'n$number',
        words: kept.text,
        images: _keptOnPage(page, images),
        chips: kept.chips,
        path: standing == null ? on.notePath : null,
        text: standing == null
            ? [
                for (final comment in on.comments)
                  '@${comment.who}: ${comment.body}',
              ].join('\n')
            : null,
        github: standing == null ? thread : null,
        asksDraft: draft,
        sendId: _carried(sendId),
      ),
    );
  });

  /// Each Draft comment in a note's thread, as `reviews.askDraft` took it
  /// (S258): Draft comment asks it for your words on GitHub.
  @override
  Future<PageEntry> askDraft(
    PageId page,
    String note,
    String words, {
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () {
    if (chips.isNotEmpty) chipsSent.add((page, chips));
    final kept = trimmedWithChips(words, chips);
    return _takeOnPage(
      page,
      (number) => PageEntry(
        kind: PageEntryKind.write,
        at: _clock.now(),
        id: 'n$number',
        note: note,
        words: kept.text,
        chips: kept.chips,
        asksDraft: true,
        sendId: _carried(sendId),
      ),
    );
  });

  /// The drafts its agent wrote, and your edits of them, in the order they
  /// came, by their pages ([editDraft], [makeItTheDraft], [draftInPageNote]).
  final reviewDrafts = <(PageId, PageEntry)>[];

  /// Each draft discarded, by its page and its note (S258).
  final reviewDraftsDiscarded = <(PageId, String)>[];

  /// Each GitHub thread resolved here, by its page and its first comment's
  /// id (S304).
  final reviewThreadsResolved = <(PageId, int)>[];

  /// Writes [words] as the draft in note [note]'s thread of page [id], its
  /// agent's ([byYou] for your edit, carrying the [sendId] it came with, and
  /// [yourWord] for the one you made of its answer), as `ruddr review draft`
  /// does (S258): its view's thread gains it, its watchers hearing of it as
  /// [notesHeardAfter] lets them. Returns it.
  PageEntry draftInPageNote(
    PageId id,
    String note,
    String words, {
    bool byYou = false,
    bool? yourWord,
    String? sendId,
  }) {
    final view = _pageViews[id]!;
    final entry = PageEntry(
      kind: PageEntryKind.draft,
      at: _clock.now(),
      id: 'n${_nextOnPage(id, view)}',
      note: note,
      words: words,
      byYou: byYou,
      yourWord: yourWord,
      sendId: sendId,
    );
    reviewDrafts.add((id, entry));
    _heardOnPage(id, view.gained(entry));
    return entry;
  }

  /// Posts the draft in note [note]'s thread of page [id] as Post review
  /// does (S258): its view's thread gains the post, with GitHub's page of
  /// it, [url], its comment's id there, [github], once GitHub names it, and
  /// the draft it sent. Told again of the draft [sent], it's what GitHub has
  /// of it since, as one deleted there, [goneAt] (A724).
  void postedInPageNote(
    PageId id,
    String note, {
    required String url,
    int? github,
    String? sent,
    DateTime? goneAt,
  }) {
    final view = _pageViews[id]!;
    tellPage(
      id,
      view.gained(
        PageEntry(
          kind: PageEntryKind.posted,
          at: _clock.now(),
          note: note,
          github: github,
          url: url,
          sent: sent ?? reviewDraftsOf(view.thread)[note]?.id,
          goneAt: goneAt,
        ),
      ),
    );
  }

  /// Whether it's a server from before A786, which reads nothing of what your
  /// comment adds to a draft ([editDraft]), and takes both in one as they come.
  var readsNoAdds = false;

  /// Takes your edit of the draft in note [note]'s thread as the server's
  /// `reviews.editDraft` does (S258), its [sendId] taken once (S497); or what
  /// your comment [adds], under the draft that stands as it's taken (A786): blank
  /// words are refused.
  @override
  Future<PageEntry> editDraft(
    PageId page,
    String note,
    String words, {
    String? adds,
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () async {
    await notedAfter;
    if (pageRefusals[page] case final reason?) throw Refused(reason);
    final joins = adds != null && !readsNoAdds;
    final own = (joins ? adds : words).trim();
    if (own.isEmpty) {
      throw const Refused('a draft needs its words: discard it instead');
    }
    final waiting = joins
        ? reviewDraftsOf(_pageViews[page]!.thread)[note]?.words
        : null;
    return draftInPageNote(
      page,
      note,
      waiting == null ? own : joinedWords(waiting, own),
      byYou: true,
      sendId: _carried(sendId),
    );
  });

  /// Takes Make it the draft as the server's `reviews.makeDraft` does
  /// (S304): the agent's answer [answer]'s words become the draft of the
  /// note's thread it's in, your word there, the agent still its author. One
  /// that isn't its agent's answer is refused.
  @override
  Future<PageEntry> makeItTheDraft(PageId page, String answer) async {
    await _takesPageAct();
    final reply = _pageViews[page]?.thread
        .where(
          (entry) => entry.kind == PageEntryKind.reply && entry.id == answer,
        )
        .firstOrNull;
    final note = reply?.note;
    if (reply == null || note == null) {
      throw Refused('$answer is no reply of its agent\'s');
    }
    return draftInPageNote(page, note, reply.words ?? '', yourWord: true);
  }

  /// Resolves GitHub's thread [thread] of PR review [page] here as the
  /// server does (S304): the note in it, begun first with no words of
  /// yours when there's none, which wakes no agent and waits for no Send
  /// notes; GitHub's thread stays as it is.
  @override
  Future<PageEntry> resolveHere(PageId page, int thread, {String? sendId}) =>
      _once(sendId, () async {
        reviewThreadsResolved.add((page, thread));
        await notedAfter;
        final on = reviewOf(page)?.github?.threadOf(thread);
        final view = _pageViews[page];
        if (on == null || view == null) {
          throw Refused('the review has no GitHub thread $thread');
        }
        final standing =
            _noteInGitHubThread(page, thread) ?? _begunInGitHubThread(page, on);
        final now = _pageViews[page]!;
        final entry = PageEntry(
          kind: PageEntryKind.resolve,
          at: _clock.now(),
          note: standing.id,
          upTo: standing.thread.fold<int>(
            0,
            (last, each) =>
                each.yours ? math.max(last, entryNumberOf(each.id)) : last,
          ),
          byYou: true,
          sendId: _carried(sendId),
        );
        tellPage(page, now.gained(entry));
        return entry;
      });

  /// Your note in GitHub's thread [on] of PR review [page], begun with no
  /// words of yours, as the server's Resolve and Comment begin one (S304;
  /// S492): it wakes no agent and waits for no Send notes.
  PageNote _begunInGitHubThread(PageId page, ReviewGitHubThread on) {
    final view = _pageViews[page]!;
    final number = _nextOnPage(page, view);
    tellPage(
      page,
      view.gained(
        PageEntry(
          kind: PageEntryKind.note,
          at: _clock.now(),
          id: 'n$number',
          note: 'n$number',
          words: '',
          path: on.notePath,
          github: on.id,
        ),
      ),
    );
    return _noteInGitHubThread(page, on.id)!;
  }

  /// Each Comment from a GitHub thread's box, by its page, the thread's
  /// first comment's id and its words, in order (S492).
  final reviewComments = <(PageId, int, String)>[];

  /// Takes Comment from the box of GitHub's thread [thread] of PR review
  /// [page] as the server's `reviews.commentOnGitHub` does (S492): blank
  /// words are refused; your note in it, begun first with no words of
  /// yours when there's none, holds them as its draft, marked yours, in
  /// place of one that stands. Its agent is told nothing. The review's
  /// Post sheet, when set ([reviewPostSheets]), then holds it as its
  /// reply to that thread, as the server's reads the thread's draft. Its
  /// [sendId] is taken once (S497): a Comment again under it writes
  /// nothing, a draft written since standing.
  @override
  Future<PageEntry> commentOnGitHub(
    PageId page,
    int thread,
    String words, {
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () async {
    reviewComments.add((page, thread, words));
    await notedAfter;
    if (pageRefusals[page] case final reason?) throw Refused(reason);
    if (words.trim().isEmpty) {
      throw const Refused('a draft needs its words: discard it instead');
    }
    final on = reviewOf(page)?.github?.threadOf(thread);
    if (on == null || _pageViews[page] == null) {
      throw Refused('the review has no GitHub thread $thread');
    }
    final note =
        _noteInGitHubThread(page, thread) ?? _begunInGitHubThread(page, on);
    final waiting = reviewDraftsOf(_pageViews[page]!.thread)[note.id]?.words;
    final drafted = draftInPageNote(
      page,
      note.id,
      waiting == null ? words.trim() : joinedWords(waiting, words.trim()),
      byYou: true,
      sendId: _carried(sendId),
    );
    if (reviewPostSheets[page] case final sheet?) {
      reviewPostSheets[page] = ReviewPostSheet(
        login: sheet.login,
        repository: sheet.repository,
        number: sheet.number,
        review: sheet.review,
        stamp: sheet.stamp,
        notifies: sheet.notifies,
        replies: [
          for (final reply in sheet.replies)
            if (reply.to != thread) reply,
          ReviewPostReply(
            note: note.id,
            to: thread,
            path: on.path,
            line: on.line,
            body: words.trim(),
          ),
        ],
        waiting: sheet.waiting,
      );
    }
    return drafted;
  });

  /// Each comment on GitHub from a new card on lines, by its page, its
  /// lines, the commit it was written at and its words, and whether it
  /// went now, Add single comment's, in order (S516).
  final reviewLineComments = <(PageId, String, String, String, {bool now})>[];

  /// Each Draft comment from a new card on lines, by its page, its lines,
  /// the commit and its words, in order (S516).
  final reviewLineDrafts = <(PageId, String, String, String)>[];

  /// GitHub's refusal of Add single comment, in its words, while it's set:
  /// the comment stays your draft, as the server's does (S516).
  String? singleCommentRefusal;

  /// What GitHub's answer to Add single comment waits for, once its draft
  /// is written, when set, as GitHub's call takes its time while the draft
  /// streams to the review's watchers.
  Future<void>? singleCommentAnsweredAfter;

  /// Takes Start a review and Add review comment as the server's
  /// `reviews.commentOnLines` does (S516): blank words are refused; your
  /// note on the lines, begun with no words of yours, holds them as its
  /// draft, marked yours, Pending until Post review. Its agent is told
  /// nothing. Its [sendId] is taken once.
  @override
  Future<PageEntry> commentOnLines(
    PageId page,
    String path,
    String address,
    String words, {
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () async {
    reviewLineComments.add((page, path, address, words, now: false));
    await notedAfter;
    return _commentOnLines(page, path, address, words, sendId: sendId);
  });

  /// Takes Add single comment as the server's `reviews.commentOnLinesNow`
  /// does (S516): written as [commentOnLines] writes it, then posted, its
  /// thread gaining the post; one GitHub refuses, [singleCommentRefusal],
  /// stays your draft, and the call is refused in GitHub's words.
  @override
  Future<PageEntry> commentOnLinesNow(
    PageId page,
    String path,
    String address,
    String words, {
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () async {
    reviewLineComments.add((page, path, address, words, now: true));
    await notedAfter;
    final drafted = _commentOnLines(page, path, address, words, sendId: sendId);
    await singleCommentAnsweredAfter;
    if (singleCommentRefusal case final reason?) throw Refused(reason);
    postedInPageNote(
      page,
      drafted.note!,
      github: 1,
      url: 'https://github.com/atlas/review/pull/1#discussion_r1',
    );
    return drafted;
  });

  /// Your comment's draft on review [page]'s lines [path] at [address],
  /// in a note begun on them with no words of yours (S516).
  PageEntry _commentOnLines(
    PageId page,
    String path,
    String address,
    String words, {
    String? sendId,
  }) {
    if (pageRefusals[page] case final reason?) throw Refused(reason);
    if (words.trim().isEmpty) {
      throw const Refused('a comment needs its words');
    }
    final view = _pageViews[page];
    if (view == null) throw Refused('no review $page');
    final number = _nextOnPage(page, view);
    tellPage(
      page,
      view.gained(
        PageEntry(
          kind: PageEntryKind.note,
          at: _clock.now(),
          id: 'n$number',
          note: 'n$number',
          words: '',
          version: 0,
          path: path,
          text: '',
          address: address,
        ),
      ),
    );
    return draftInPageNote(
      page,
      'n$number',
      words.trim(),
      byYou: true,
      sendId: _carried(sendId),
    );
  }

  /// Takes Draft comment from a new card on lines as the server's
  /// `reviews.draftOnLines` does (S516): your note on the lines, its words
  /// blank or not, asking its agent for your comment on GitHub there. Its
  /// [sendId] is taken once.
  @override
  Future<PageEntry> draftOnLines(
    PageId page,
    String path,
    String address,
    String words, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) => _once(box: box, sendId, () async {
    reviewLineDrafts.add((page, path, address, words));
    await notedAfter;
    if (pageRefusals[page] case final reason?) throw Refused(reason);
    if (chips.isNotEmpty) chipsSent.add((page, chips));
    final kept = trimmedWithChips(words, chips);
    // On the review itself, as a note there keeps its path alone.
    final itself = onReviewItself(path);
    return _takeOnPage(
      page,
      (number) => PageEntry(
        kind: PageEntryKind.note,
        at: _clock.now(),
        id: 'n$number',
        note: 'n$number',
        words: kept.text,
        images: _keptOnPage(page, images),
        chips: kept.chips,
        version: itself ? null : 0,
        path: path,
        text: itself ? null : '',
        address: itself ? null : address,
        asksDraft: true,
        sendId: _carried(sendId),
      ),
      box: box,
    );
  });

  /// Each choice of a review's box the window asked, in order (S492).
  final reviewBoxesSet = <(PageId, ReviewBox)>[];

  /// What the server's taking of a review's box waits for, while it's set,
  /// as a slow server's.
  Future<void>? reviewBoxHeld;

  /// What the server's answer to a review's box waits for once it kept and
  /// told it, while it's set as the box is asked, as a slow answer's.
  Future<void>? reviewBoxAnswered;

  /// Keeps [box] as review [page]'s choice as the server's `reviews.setBox`
  /// does (S492): every device following it is told its state.
  @override
  Future<void> setReviewBox(PageId page, ReviewBox box) async {
    reviewBoxesSet.add((page, box));
    final answered = reviewBoxAnswered;
    await reviewBoxHeld;
    final review = _reviews[page];
    if (review == null || review.state.box == box) return;
    final state = review.state;
    tellReview(
      review.standing(
        ReviewState(
          head: state.head,
          seenHead: state.seenHead,
          seenAt: state.seenAt,
          seen: state.seen,
          marked: state.marked,
          parts: state.parts,
          since: state.since,
          notOnGitHub: state.notOnGitHub,
          files: state.files,
          commits: state.commits,
          changed: state.changed,
          places: state.places,
          resolvedBases: state.resolvedBases,
          box: box,
          ask: state.ask,
          gitHubSeenAt: state.gitHubSeenAt,
        ),
      ),
    );
    await answered;
  }

  @override
  Future<ReviewPostSheet> reviewPostSheet(PageId page) async {
    reviewPostSheetReads[page] = (reviewPostSheetReads[page] ?? 0) + 1;
    await reviewPostSheetHeld;
    final sheet =
        reviewPostSheets[page] ??
        (throw const Refused('GitHub is off on this server'));
    return _namingDrafts(page, sheet);
  }

  /// [sheet] as the server reads it, naming each draft it sends by the one
  /// that stands in its note's thread on [page], and its words (A724): a
  /// comment or a reply whose thread holds none, as it is.
  ReviewPostSheet _namingDrafts(PageId page, ReviewPostSheet sheet) {
    final drafts = reviewDraftsOf(_pageViews[page]?.thread ?? const []);
    return ReviewPostSheet(
      login: sheet.login,
      repository: sheet.repository,
      number: sheet.number,
      notifies: sheet.notifies,
      review: ReviewPostReview(
        pendingId: sheet.review.pendingId,
        commit: sheet.review.commit,
        past: sheet.review.past,
        summary: sheet.review.summary,
        comments: [
          for (final comment in sheet.review.comments)
            ReviewPostComment(
              id: comment.id,
              note: comment.note,
              draft: comment.draft ?? drafts[comment.note]?.id,
              path: comment.path,
              line: comment.line,
              startLine: comment.startLine,
              side: comment.side,
              body: comment.body,
              touched: comment.touched,
              moved: comment.moved,
              outside: comment.outside,
              shown: comment.shown,
            ),
        ],
      ),
      replies: [
        for (final reply in sheet.replies)
          ReviewPostReply(
            note: reply.note,
            draft: reply.draft ?? drafts[reply.note]?.id,
            to: reply.to,
            path: reply.path,
            line: reply.line,
            body: reply.body,
          ),
      ],
      waiting: sheet.waiting,
      stamp: sheet.stamp,
    );
  }

  @override
  Future<ReviewPosted> postReview(
    PageId page, {
    required ReviewVerdict verdict,
    required String summary,
    required String stamp,
    DraftPlace? box,
  }) => _from(box, null, () async {
    reviewsPosted.add((
      page: page,
      verdict: verdict,
      summary: summary,
      stamp: stamp,
    ));
    await reviewPostHeld;
    final sheet = reviewPostSheets[page];
    if (reviewPostSheetsAfter[page] case final after?) {
      reviewPostSheets[page] = after;
    }
    if (reviewPostRefusals[page] case [final failure, ...] && final failures) {
      failures.removeAt(0);
      throw failure is String ? Refused(failure) : failure;
    }
    for (final MapEntry(key: project, value: rows) in _unposted.entries) {
      if (rows.values.where((row) => row.page == page).firstOrNull
          case final row?) {
        // What went no longer waits (S709).
        _waits(project, row.key, null);
      }
    }
    _postSheet(page, sheet);
    return ReviewPosted(
      url: sheet == null
          ? null
          : 'https://github.com/${sheet.repository}/pull/${sheet.number}',
      comments: sheet?.going.length ?? 0,
      replies: sheet?.replies.length ?? 0,
    );
  });

  /// Tells of each draft that Post review sent of [sheet], in its thread on
  /// [page], as the server does before it answers (A724): the comment GitHub
  /// made of it, by the ids it gives them from 9001 on, in the sheet's order.
  void _postSheet(PageId page, ReviewPostSheet? sheet) {
    final drafts = reviewDraftsOf(_pageViews[page]?.thread ?? const []);
    if (sheet == null) return;
    for (final (at, note) in {
      for (final comment in sheet.going) ?comment.note,
      for (final reply in sheet.replies) reply.note,
    }.indexed) {
      if (!drafts.containsKey(note)) continue;
      postedInPageNote(
        page,
        note,
        github: 9001 + at,
        url:
            'https://github.com/${sheet.repository}/pull/${sheet.number}'
            '#discussion_r${9001 + at}',
      );
    }
  }

  @override
  Future<ReviewCommitDiff> reviewCommitDiff(
    PageId page,
    String commit, {
    String? path,
  }) async {
    await reviewCommitDiffHeld;
    if (reviewCommitDiffFailures[path] case final failure?) throw failure;
    final diff =
        _reviewCommitDiffs[(page, commit)] ??
        ReviewCommitDiff(key: commit, sha: commit);
    // Its list, as the server's, none of its changes' lines, each with how
    // many it adds and removes (S410): a file's come asked for it alone.
    if (path == null) {
      return ReviewCommitDiff(
        key: diff.key,
        sha: diff.sha,
        folderKey: diff.folderKey,
        parent: diff.parent,
        files: [
          for (final file in diff.files)
            ReviewFile(
              path: file.path,
              changes: [
                for (final change in file.changes)
                  ReviewChange(
                    id: change.id,
                    lines: const [],
                    oldStart: change.oldStart,
                    oldCount: change.oldCount,
                    newStart: change.newStart,
                    newCount: change.newCount,
                    commits: change.commits,
                    same: change.same,
                    added: ReviewFile.linesOf([change]).added,
                    removed: ReviewFile.linesOf([change]).removed,
                  ),
              ],
              status: file.status,
              from: file.from,
              generated: file.generated,
              folded: file.folded,
              binary: file.binary,
              folderKey: file.folderKey,
              folderPath: file.folderPath,
              uncommitted: file.uncommitted,
              oldBlob: file.oldBlob,
              newBlob: file.newBlob,
              linesIn: file.linesIn,
            ),
        ],
      );
    }
    return ReviewCommitDiff(
      key: diff.key,
      sha: diff.sha,
      folderKey: diff.folderKey,
      parent: diff.parent,
      files: [
        for (final file in diff.files)
          if (file.path == path) file,
      ],
    );
  }

  @override
  Future<List<CodePlace>> reviewPlaces(
    PageId page,
    String path,
    CodeSide side,
    int line,
    int start,
  ) async {
    final at = (page: page, path: path, side: side, line: line, start: start);
    reviewPlacesAsked.add(at);
    await reviewLanguageHeld[at];
    return _reviewPlaces[at] ?? const [];
  }

  // ---- Files (S132; A118).

  final Map<ProjectId, List<FilesWorktree>> _worktrees;

  /// Each worktree's files by their worktree and path, which its tree, Find
  /// and its reads take, and their tokens as Dart's server reads them.
  final Map<(String, String), FilesFile> _files;
  final Map<(String, String), CodeTokens> _filesTokens;

  /// Each file's symbols, as a tree, by its worktree and path (S198).
  final Map<(String, String), List<CodeSymbol>> _filesSymbols;

  /// The places of each symbol of a file, by a position of it (S198).
  final Map<FilesPosition, List<CodePlace>> _filesPlaces;

  /// Each symbol's places Files asked for, in order, by its position.
  final filesPlacesAsked = <FilesPosition>[];

  /// Each file that came or changed, by its worktree, which the trees
  /// watched hear.
  final _filesCame = StreamController<String>.broadcast();
  final Map<FilesPosition, String> _filesHovers;
  final Map<FilesPosition, List<ReviewDefinition>> _filesDefinitions;

  /// What Files asked for, in order: each worktree's tree it watched, each
  /// file, each file's tokens, each hover and definition, each Find, each
  /// note, with the chat it goes to: the one it named, else the one that last
  /// wrote the file as it came.
  final filesTreesWatched = <String>[];
  final filesAsked = <(String, String)>[];
  final filesTokensAsked = <(String, String)>[];
  final filesHoversAsked = <FilesPosition>[];

  /// What a hover's answer at a position waits for, while it's set, as a
  /// slow language server's does.
  final filesHoversHeld = <FilesPosition, Future<void>>{};
  final filesDefinitionsAsked = <FilesPosition>[];
  final filesFindsAsked = <(String, String)>[];
  final filesNotes =
      <
        ({
          String worktree,
          String path,
          int first,
          int last,
          String text,
          String? topic,
          ChatId? chat,
        })
      >[];

  /// What a held file's read waits for, by its worktree and path, as a
  /// slow connection; and what its tokens wait for, as its language's
  /// server still reading it.
  final filesHeld = <(String, String), Future<void>>{};

  /// What a file's read waits for on its way back, with the text the file had
  /// as the server read it, by its worktree and path.
  final filesOnTheWay = <(String, String), Future<void>>{};
  final filesTokensHeld = <(String, String), Future<void>>{};

  /// What a worktree's tree waits for before its first listing, by the
  /// worktree's path, as a slow connection.
  final filesTreesHeld = <String, Future<void>>{};

  /// What your notes on a file's lines wait for before the server takes
  /// them, when set, as over a slow connection.
  Future<void>? filesNotedAfter;

  /// The file at [path] of [worktree] as it stands now; none for no such
  /// file.
  FilesFile? fileAt(String worktree, String path) => _files[(worktree, path)];

  /// The file at [path] of [worktree], with its text, or bytes alone for
  /// a binary one, and its [tokens]: its tree's watchers hear it.
  void tellFile(FilesFile file, {CodeTokens tokens = const {}}) {
    _files[(file.worktree, file.path)] = file;
    _filesTokens[(file.worktree, file.path)] = tokens;
    _filesCame.add(file.worktree);
  }

  /// The file at [path] of [worktree] gone, as one deleted: its tree's
  /// watchers hear it, and its read is refused.
  void tellFileGone(String worktree, String path) {
    _files.remove((worktree, path));
    _filesTokens.remove((worktree, path));
    _filesCame.add(worktree);
  }

  @override
  Future<List<FilesWorktree>> filesWorktrees(ProjectId project) async =>
      _worktrees[project] ?? const [];

  /// [project]'s worktrees as the server lists them from now on, as once
  /// another chat wrote in one.
  void tellWorktrees(ProjectId project, List<FilesWorktree> worktrees) =>
      _worktrees[project] = List.unmodifiable(worktrees);

  /// Who last wrote each file, by its worktree and path, none for none; one
  /// not set, the chat that last wrote in its worktree, as if it wrote every
  /// file there.
  final filesWriters = <(String, String), ChatId?>{};

  /// The files whose writer was asked for, by their paths, in order.
  final filesWritersAsked = <String>[];

  /// Whether the server says who last wrote a file: not one from before
  /// S792; and what its answer waits for, if anything.
  var tellsFilesWriters = true;
  Future<void>? filesWriterAfter;

  @override
  Future<({ChatId? chat})?> filesWriter(
    ProjectId project,
    String worktree,
    String path,
  ) async {
    filesWritersAsked.add(path);
    await filesWriterAfter;
    if (!tellsFilesWriters) return null;
    return (chat: _writerOf(project, worktree, path));
  }

  ChatId? _writerOf(ProjectId project, String worktree, String path) =>
      filesWriters.containsKey((worktree, path))
      ? filesWriters[(worktree, path)]
      : _worktrees[project]
            ?.where((each) => each.path == worktree)
            .firstOrNull
            ?.answers;

  /// What [chat]'s box lists, as [shortcuts] holds it, then again as it's
  /// set; none while it holds none for the chat.
  @override
  Stream<ChatShortcuts> watchShortcuts(ChatId chat) =>
      _listsOf(() => _shortcuts[chat]);

  /// What [kind]'s new chat lists, as [shortcutsFor] holds it.
  @override
  Stream<ChatShortcuts> watchShortcutsFor(
    AgentKind kind,
    String folder, {
    String? role,
    ProjectId? project,
  }) {
    shortcutsForWatched.add((kind, folder, role, project));
    return _listsOf(() => _shortcutsFor[kind]);
  }

  Stream<ChatShortcuts> _listsOf(ChatShortcuts? Function() read) =>
      Stream.multi((listener) {
        ChatShortcuts? told;
        void tell() {
          final lists = read();
          if (lists == null || lists == told) return;
          told = lists;
          listener.add(lists);
        }

        tell();
        final changes = _shortcutsChanged.stream.listen((_) => tell());
        listener.onCancel = changes.cancel;
      });

  /// What [machineFolders] holds for [path], as a folder's path ends in
  /// `/`; one it holds nothing for is no folder, as the server refuses it.
  @override
  Future<List<FilesEntry>> machineFolder(String path) async {
    final folder = path.endsWith('/') ? path : '$path/';
    return machineFolders[folder] ?? (throw Refused('$path is no folder here'));
  }

  /// The files a screen has open now ([watchFile]), by their worktree and
  /// path, once for each screen.
  final filesOpen = <(String, String)>[];

  /// What each write of an open file waits for before it's told ([watchFile]),
  /// as the moment the server gathers a file's writes in; none is told at
  /// once.
  Future<void>? filesToldAfter;

  /// The file's hash as it stands, then again as an agent writes it another
  /// text ([tellFile]).
  @override
  Stream<String?> watchFile(ProjectId project, String worktree, String path) =>
      Stream.multi((listener) {
        final at = (worktree, path);
        filesOpen.add(at);
        FilesFile? told;
        void tell() {
          final now = _files[at];
          if (now == null || (told != null && now.hash == told!.hash)) return;
          told = now;
          listener.add(now.hash);
        }

        tell();
        final came = _filesCame.stream.where((top) => top == worktree).listen((
          _,
        ) async {
          if (filesToldAfter case final held?) await held;
          if (!listener.isClosed) tell();
        });
        listener.onCancel = () {
          filesOpen.remove(at);
          return came.cancel();
        };
      });

  /// Each of its folders and files, in their paths' order, as git lists
  /// the files, once [filesTreesHeld] lets it, then again as one comes,
  /// changes or goes ([tellFile], [tellFileGone]).
  @override
  Stream<List<FilesEntry>> watchFilesTree(ProjectId project, String worktree) =>
      Stream.multi((listener) {
        filesTreesWatched.add(worktree);
        List<FilesEntry> tree() {
          final folders = <String>{};
          final files = <String>[];
          for (final (top, path) in _files.keys) {
            if (top != worktree) continue;
            files.add(path);
            final parts = path.split('/')..removeLast();
            for (var at = 1; at <= parts.length; at++) {
              folders.add(parts.take(at).join('/'));
            }
          }
          return [
            for (final folder in folders.toList()..sort())
              (
                name: folder.split('/').last,
                path: folder,
                full: null,
                folder: true,
              ),
            for (final file in files..sort())
              (
                name: file.split('/').last,
                path: file,
                full: null,
                folder: false,
              ),
          ];
        }

        StreamSubscription<String>? changes;
        var cancelled = false;
        listener.onCancel = () {
          cancelled = true;
          return changes?.cancel();
        };
        void list() {
          if (cancelled) return;
          listener.add(tree());
          changes = _filesCame.stream
              .where((each) => each == worktree)
              .listen((_) => listener.add(tree()));
        }

        if (filesTreesHeld[worktree] case final held?) {
          unawaited(held.then((_) => list()));
        } else {
          list();
        }
      });

  /// What words name, by chat (A529): a word none is given for names none,
  /// as in the server's.
  final filesNamedIn = <ChatId, Map<String, NamedFile>>{};

  /// Whether the server can tell what words name; one that can't answers
  /// nothing, as from before S741.
  bool namesFiles = true;

  /// What the next calls for what words name wait for, as a slow
  /// connection, or fail with, as a dropped one; none for none.
  Future<void>? filesNamedAfter;
  Object? filesNamedFailure;

  /// Each call for what words name, in order: its chat and its texts'
  /// words.
  final filesNamedAsked = <(ChatId, List<List<String>>)>[];

  /// Its chat's words, each once whoever asks, no more texts nor words than
  /// the server takes at once.
  @override
  Future<List<Map<String, NamedFile>>?> filesNamed(
    ChatId chat,
    List<TextNaming> texts,
  ) async {
    filesNamedAsked.add((chat, [for (final text in texts) text.words]));
    if (texts.length > Backend.filesNamedTexts ||
        texts.any((text) => text.words.length > Backend.filesNamedWords)) {
      throw Refused('too many words');
    }
    await filesNamedAfter;
    if (filesNamedFailure case final failure?) throw failure;
    if (!namesFiles) return null;
    final named = filesNamedIn[chat] ?? const {};
    return [
      for (final text in texts)
        {for (final words in text.words) words: ?named[words]},
    ];
  }

  @override
  Future<FilesFile> filesFile(
    ProjectId project,
    String worktree,
    String path,
  ) async {
    filesAsked.add((worktree, path));
    await filesHeld[(worktree, path)];
    final file = _files[(worktree, path)] ?? (throw Refused('no file $path'));
    final read = FilesFile(
      worktree: file.worktree,
      path: file.path,
      full: file.full,
      size: file.size,
      text: file.text,
      hash: file.hash,
      language: file.language,
      wslDistro: file.wslDistro,
      notes: _notesStanding(file),
    );
    await filesOnTheWay[(worktree, path)];
    return read;
  }

  /// What each note on a file's lines noted of what it read as the server took
  /// it, by its thread (A617); none for a fixture's, which is on the lines of
  /// its numbers.
  final _filesNoted = <ChatThreadId, FilesNoted>{};

  /// Where each thread on [file] stands in its text, as the server finds it.
  Map<ChatThreadId, FilesStanding> _notesStanding(FilesFile file) => {
    for (final threads in _chatThreads.values)
      for (final ChatThread(:id, :lines) in threads)
        if (lines != null &&
            lines.folder == file.worktree &&
            lines.path == file.path)
          id: switch (_filesNoted[id]) {
            null => FilesStanding.on((first: lines.first, last: lines.last)),
            final noted => switch (linesStanding(
              noted.lines,
              first: lines.first,
              marks: noted.marks,
              now: file.lines,
              nowMarks: file.marks,
            )) {
              final now? => FilesStanding.on(now),
              null => FilesStanding.outdated(noted.lines),
            },
          },
  };

  /// Its tokens and symbols, while [hash] is still its text's.
  @override
  Future<FilesCodeRead> filesCode(
    ProjectId project,
    String worktree,
    String path,
    String hash,
  ) async {
    filesTokensAsked.add((worktree, path));
    await filesTokensHeld[(worktree, path)];
    if (_files[(worktree, path)]?.hash != hash) return noFilesCode;
    return (
      tokens: _filesTokens[(worktree, path)] ?? const {},
      symbols: _filesSymbols[(worktree, path)] ?? const [],
      lacks: const <CodePart>{},
    );
  }

  /// Each worktree file's blame, by its worktree and its path, as the
  /// server reads it as its text stands (S199); a file with none has no
  /// lines.
  final Map<(String, String), CodeBlame> _filesBlames;

  /// What the next reads of a worktree file's blame wait for before the
  /// server answers them, in order, as a blame held open (S517).
  final filesBlameWait = <Future<void>>[];

  /// Its blame, while [hash] is still its text's.
  @override
  Future<CodeBlame?> filesBlame(
    ProjectId project,
    String worktree,
    String path,
    String hash,
  ) async {
    await _waitFirst(filesBlameWait);
    if (_files[(worktree, path)]?.hash != hash) return null;
    return _filesBlames[(worktree, path)] ?? CodeBlame(path: path);
  }

  @override
  Future<List<CodePlace>> filesPlaces(
    ProjectId project,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    final at = (worktree: worktree, path: path, line: line, start: start);
    filesPlacesAsked.add(at);
    return _filesPlaces[at] ?? const [];
  }

  @override
  Future<String?> filesHover(
    ProjectId project,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    final at = (worktree: worktree, path: path, line: line, start: start);
    filesHoversAsked.add(at);
    await filesHoversHeld[at];
    return _filesHovers[at];
  }

  @override
  Future<List<ReviewDefinition>> filesDefinition(
    ProjectId project,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    final at = (worktree: worktree, path: path, line: line, start: start);
    filesDefinitionsAsked.add(at);
    return _filesDefinitions[at] ?? const [];
  }

  /// Where each name of a worktree's files is used or implemented, by
  /// what's asked and its position (S162); a position with none has none.
  final Map<(CodeUses, FilesPosition), List<CodeUse>> _filesUses;

  @override
  Future<List<CodeUse>> filesUses(
    CodeUses uses,
    ProjectId project,
    String worktree,
    String path,
    int line,
    int start,
  ) async {
    final at = (worktree: worktree, path: path, line: line, start: start);
    return _filesUses[(uses, at)] ?? const [];
  }

  /// The files whose names hold [words], the closest first: named them,
  /// then starting with them, then holding them; then the lines of its
  /// files that hold them, each file's in its order. Ten of each at the
  /// most, more saying more were found.
  @override
  Future<FilesFound> filesFind(
    ProjectId project,
    String worktree,
    String words,
  ) async {
    filesFindsAsked.add((worktree, words));
    return _foundIn(worktree, words);
  }

  /// Each find in a review's code, its files' names' or its lines', by the
  /// words it looked for, in order.
  final reviewFindsAsked = <String>[];

  @override
  Future<FilesNamesFound> reviewFindNames(
    PageId page,
    String folder,
    String words,
  ) async {
    reviewFindsAsked.add(words);
    final found = _foundIn(_reviewTopOf(page, folder), words);
    return (names: found.names, more: found.moreNames);
  }

  @override
  Future<FilesLinesFound> reviewFindLines(
    PageId page,
    String folder,
    String words,
  ) async {
    reviewFindsAsked.add(words);
    final found = _foundIn(_reviewTopOf(page, folder), words);
    return (lines: found.lines, more: found.moreLines);
  }

  /// Review [page]'s code at its head, as the server reads its folder by
  /// its key (S209): a PR's worktree, its [Review.path]; else its folder's
  /// path, the review's own where it has no folders. Null for one of its
  /// folders whose path isn't said, which holds no files here. A key of
  /// none of its folders is refused, as the server refuses it.
  String? _reviewTopOf(PageId page, String folder) {
    final review = _reviews[page] ?? (throw Refused('no review ${page.value}'));
    final folders = review.folders;
    final has = folders.isEmpty
        ? folder.isEmpty
        : folders.any((each) => each.key == folder);
    if (!has) throw Refused('review ${page.value} has no folder "$folder"');
    if (folders.isEmpty || review.source == ReviewSource.pr) return review.path;
    return folders.firstWhere((each) => each.key == folder).path;
  }

  /// What Find finds in [worktree]'s files for [words], as the server
  /// does; nothing in one whose path isn't said.
  FilesFound _foundIn(String? worktree, String words) {
    final wanted = words.toLowerCase();
    final files = [
      for (final MapEntry(key: (top, path), value: file) in _files.entries)
        if (top == worktree) (path: path, file: file),
    ]..sort((a, b) => a.path.compareTo(b.path));
    int closeness(String path) {
      final name = path.split('/').last.toLowerCase();
      return name == wanted
          ? 0
          : name.startsWith(wanted)
          ? 1
          : 2;
    }

    final names = [
      for (final (:path, file: _) in files)
        if (path.split('/').last.toLowerCase().contains(wanted)) path,
    ]..sort((a, b) => closeness(a).compareTo(closeness(b)));
    final lines = [
      for (final (:path, :file) in files)
        for (final (at, line) in file.lines.indexed)
          if (line.toLowerCase().contains(wanted))
            (path: path, line: at + 1, text: line),
    ];
    const most = 10;
    return (
      names: List<String>.unmodifiable(names.take(most)),
      moreNames: names.length > most,
      lines: List<FilesMatch>.unmodifiable(lines.take(most)),
      moreLines: lines.length > most,
    );
  }

  /// A thread of [chat], else of the chat whose agent last wrote the file at
  /// [path]; none refuses it, as the server does.
  @override
  Future<ChatThread> filesNote(
    ProjectId project,
    String worktree,
    String path,
    int first,
    int last,
    String text, {
    String? topic,
    ChatId? chat,
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
    FilesNoted? noted,
  }) => _once(box: box, sendId, () async {
    ({
      String worktree,
      String path,
      int first,
      int last,
      String text,
      String? topic,
      ChatId? chat,
    })
    asked({required int first, required int last}) => (
      worktree: worktree,
      path: path,
      first: first,
      last: last,
      text: text,
      topic: topic,
      chat: chat ?? _writerOf(project, worktree, path),
    );
    final at = filesNotes.length;
    filesNotes.add(asked(first: first, last: last));
    await filesNotedAfter;
    // Its lines where they stand as the server takes it, or as you read them.
    final file = _files[(worktree, path)];
    final now = noted == null || file == null
        ? null
        : linesStanding(
            noted.lines,
            first: first,
            marks: noted.marks,
            now: file.lines,
            nowMarks: file.marks,
          );
    final on = now ?? (first: first, last: last);
    filesNotes[at] = asked(first: on.first, last: on.last);
    if (threadRefusal case final reason?) throw Refused(reason);
    final answers =
        chat ??
        _writerOf(project, worktree, path) ??
        (throw Refused(
          'no chat wrote $path in $worktree: name the chat that answers your '
          'note',
        ));
    if (chips.isNotEmpty) chipsSent.add((answers, chips));
    final thread = _startThread(
      answers,
      _inAgentsForm(answers, text, chips),
      topic: topic,
      images: images,
      lines: (folder: worktree, path: path, first: on.first, last: on.last),
      sendId: _carried(sendId),
    );
    if (noted != null) {
      _filesNoted[thread.id] = now == null || file == null
          ? noted
          : FilesNoted(lines: noted.lines, marks: file.marks);
    }
    return thread;
  });

  /// Each Markdown file of Files' drawn as its page, in order, by its
  /// worktree and path.
  final filesPagesAsked = <(String, String)>[];

  /// What holds the drawing of a Markdown file of Files', by its worktree and
  /// path, as [filesHeld] holds its read.
  final filesPagesHeld = <(String, String), Future<void>>{};

  /// The file at each place drawn as its page, as the server draws it
  /// (S433), by its worktree and path, and the files such a page loads
  /// beside it; one not set is drawn as [_drawnLines] draws lines.
  final filesPages = <(String, String), String>{};
  final filesPageFiles = <(String, String), Uint8List>{};

  /// What an agent writes in a file of Files' as the server draws it, just
  /// after it reads it, by its worktree and path: once each.
  final filesWrittenAsDrawn = <(String, String), FilesFile>{};

  /// The Markdown file at [path] drawn as its page: as set, else its lines
  /// as [_drawnLines] draws lines, in a page; one that isn't Markdown, or
  /// isn't there, refused, as the server refuses it.
  @override
  Future<String> filesPage(
    ProjectId project,
    String worktree,
    String path,
  ) async {
    filesPagesAsked.add((worktree, path));
    if (filesPagesHeld[(worktree, path)] case final held?) await held;
    if (filesPages[(worktree, path)] case final page?) return page;
    if (!isMarkdownFile(path)) throw Refused('$path is no Markdown file');
    final text =
        _files[(worktree, path)]?.text ?? (throw Refused('no file $path'));
    if (filesWrittenAsDrawn.remove((worktree, path)) case final written?) {
      tellFile(written);
    }
    final blocks = _drawnLines(text, 1, MarkdownEdits.linesOf(text).length);
    return '<!doctype html>\n<main class="md">\n${blocks ?? ''}\n</main>\n';
  }

  @override
  Future<Uint8List> filesPageFile(
    ProjectId project,
    String worktree,
    String path,
  ) async =>
      filesPageFiles[(worktree, path)] ?? (throw Refused('no file $path'));

  @override
  Future<PagePart?> filesPageFilePart(
    ProjectId project,
    String worktree,
    String path,
    ByteRange range,
  ) async => _partOf(await filesPageFile(project, worktree, path), range);

  /// Each save of your changes to a Markdown file of Files', in order.
  final filesSaves =
      <
        ({
          String worktree,
          String path,
          String opened,
          List<MarkdownEdit> changes,
        })
      >[];

  /// What a save of Files' throws, as the server refusing it.
  Object? filesSaveRefusal;

  /// What each save of Files' waits for before it answers, the file
  /// written; none for none.
  Future<void>? filesSaveAnswers;

  /// Saves your [changes] to the file as the server does: those
  /// [refusesSaves] names left out, the others written on [opened], the
  /// file's hash made up from its new text as the fixtures make it up; and
  /// no version, a file having none.
  @override
  Future<MarkdownSaved> filesSave(
    ProjectId project,
    String worktree,
    String path, {
    required String opened,
    required List<MarkdownEdit> changes,
  }) async {
    filesSaves.add((
      worktree: worktree,
      path: path,
      opened: opened,
      changes: changes,
    ));
    if (filesSaveRefusal case final refusal?) throw refusal;
    final saved = [
      for (final change in changes)
        if (!refusesSaves.contains((from: change.from, to: change.to))) change,
    ];
    final refused = [
      for (final change in changes)
        if (refusesSaves.contains((from: change.from, to: change.to)))
          (from: change.from, to: change.to),
    ];
    final file = _files[(worktree, path)];
    if (saved.isNotEmpty && file != null) {
      var edits = MarkdownEdits.of(0, opened);
      var shift = 0;
      for (final change in saved) {
        edits = edits.replaced(
          change.from + shift,
          change.to + shift,
          change.lines,
        );
        shift += change.lines.length - change.span;
      }
      final text = '${edits.text}\n';
      _files[(worktree, path)] = FilesFile(
        worktree: file.worktree,
        path: file.path,
        full: file.full,
        size: text.length,
        text: text,
        hash: '${text.length}-${text.hashCode.toRadixString(16)}',
        language: file.language,
        wslDistro: file.wslDistro,
      );
    }
    await filesSaveAnswers;
    return (
      version: null,
      saved: [for (final change in saved) (from: change.from, to: change.to)],
      refused: refused,
    );
  }

  /// Where each link in Files' Markdown leads, by its file and its address;
  /// each asked, and why none can be looked for, while it's set.
  final filesLinksGiven = <(String, String), FilesLinked>{};
  final filesLinksAsked = <String>[];
  Object? filesLinksFail;

  /// What a link waits for before it's answered, by its address.
  final filesLinksHeld = <String, Future<void>>{};

  @override
  Future<FilesLinked?> filesLinked(
    ProjectId project,
    String worktree,
    String from,
    String address,
  ) async {
    filesLinksAsked.add('$from $address');
    await filesLinksHeld[address];
    if (filesLinksFail case final error?) throw error;
    return filesLinksGiven[(from, address)];
  }

  /// What every watch of a worktree's files' notes waits for, while it's
  /// set, before the server sends them, as from a slow server; one that
  /// fails ends the watch with its error, as a server that can't read them
  /// does.
  Future<void>? filesNotesHeld;

  @override
  Stream<List<ChatThread>> watchFilesNotes(
    ProjectId project,
    String worktree,
  ) => switch (filesNotesHeld) {
    null => _filesNotes(worktree),
    final held => Stream.fromFuture(
      held,
    ).asyncExpand((_) => _filesNotes(worktree)),
  };

  Stream<List<ChatThread>> _filesNotes(String worktree) => Stream.multi((
    listener,
  ) {
    List<ChatThread> notes() => [
      for (final threads in _chatThreads.values)
        for (final thread in threads)
          if (thread.lines?.folder == worktree) thread,
    ]..sort((a, b) => a.openedAt.compareTo(b.openedAt));
    listener.add(notes());
    final changes = _threadsChanged.stream.listen((_) => listener.add(notes()));
    listener.onCancel = changes.cancel;
  });

  /// Each chat's state as the server has it now; a chat with none has no
  /// blocks.
  final Map<ChatId, StateView> _states;
  final _stateChanges = StreamController<(ChatId, StateView)>.broadcast();

  /// [chat]'s state as the server has it now.
  StateView stateOf(ChatId chat) => _states[chat] ?? const StateView();

  /// Tells each watch of [chat]'s state its [state], as the server tells a
  /// block written, dropped or gone, a question or an answer on one, or the
  /// mark moved.
  void tellState(ChatId chat, StateView state) {
    writeState(chat, state);
    _stateChanges.add((chat, state));
  }

  /// Has [chat]'s state be [state] with no watch told, as what's written
  /// while the connection is dropped, before it comes back ([dropModels]).
  void writeState(ChatId chat, StateView state) => _states[chat] = state;

  /// Each mark the window gave a chat's state, in order: the chat, when the
  /// newest version it showed was written, and whether it came as the
  /// state opened.
  final statesSeen = <(ChatId, DateTime, {bool opened})>[];

  /// Keeps the latest mark it's given, never moved back, and tells it, as
  /// the server does: each item written by then is read, with nothing new.
  @override
  Future<void> seeState(
    ChatId chat,
    DateTime at, {
    required bool opened,
  }) async {
    statesSeen.add((chat, at, opened: opened));
    final state = stateOf(chat);
    if (state.seenAt case final mark? when !at.isAfter(mark)) return;
    tellState(
      chat,
      state.copyWith(
        blocks: [
          for (final block in state.blocks)
            block.changedAt.isAfter(at) ? block : block.copyWith(news: null),
        ],
        seenAt: at,
      ),
    );
  }

  /// Each chat whose state the window opened, in order.
  final statesOpened = <ChatId>[];

  @override
  Future<void> openState(ChatId chat) async => statesOpened.add(chat);

  /// Each item the window read, in order: its chat, its id and the version
  /// it read up to.
  final statesRead = <(ChatId, String, int)>[];

  /// The items gone from a chat with no team once read done, by their
  /// chat and id: out of its state, their history still read whole, as the
  /// server keeps it (S367).
  final _goneItems = <(ChatId, String), StateBlock>{};

  /// Reads [chat]'s item [block] up to [version] as the server does, and
  /// tells it with nothing new once that is its latest; in a chat with no
  /// team, work done and read so is gone (S367).
  @override
  Future<void> readState(ChatId chat, String block, int version) async {
    statesRead.add((chat, block, version));
    final state = stateOf(chat);
    final team = _chats.any((each) => each.id == chat && each.inTeam);
    bool goes(StateBlock each) =>
        each.id == block &&
        version >= each.version &&
        !team &&
        each.droppedAt != null &&
        each.kind.isWork;
    for (final each in state.blocks.where(goes)) {
      _goneItems[(chat, each.id)] = each.copyWith(news: null);
    }
    tellState(
      chat,
      state.copyWith(
        blocks: [
          for (final each in state.blocks)
            if (each.id != block || version < each.version)
              each
            else if (!goes(each))
              each.copyWith(news: null),
        ],
      ),
    );
  }

  /// Each close of a chat's state panel the window told, in order: the
  /// chat and when.
  final statesClosed = <(ChatId, DateTime)>[];

  /// Keeps the latest close it's given, never moved back, and tells it, as
  /// the server does.
  @override
  Future<void> closeState(ChatId chat, DateTime at) async {
    statesClosed.add((chat, at));
    final state = stateOf(chat);
    if (state.closedAt case final kept? when !at.isAfter(kept)) return;
    tellState(chat, state.copyWith(closedAt: at));
  }

  /// Your questions as the server took them, in order: each one's chat, its
  /// block and the entry it made.
  final questions = <(ChatId, String, StateEntry)>[];

  /// What your questions wait for before the server takes them, when set,
  /// as over a slow connection.
  Future<void>? questionsAfter;

  /// Why the server refuses questions on each chat's blocks, in its words;
  /// none is refused unless named, but one on a block dropped or gone.
  final questionRefusals = <ChatId, String>{};

  /// What a question on each chat's blocks fails with on its way, as the
  /// connection dropping, before the server hears it; none fails unless
  /// named.
  final questionFailures = <ChatId, Object>{};

  /// Takes your question as the server does, once [questionsAfter] lets it,
  /// numbered after its block's thread, which gains it, its [images] kept
  /// with the chat's (S192), and its [sendId] taken once (S497): a question
  /// again under it writes nothing and types nothing.
  @override
  Future<StateEntry> askState(
    ChatId chat,
    String block,
    String text, {
    List<YourImage> images = const [],
    List<MessageChip> chips = const [],
    String? sendId,
    DraftPlace? box,
  }) => _from(box, sendId, () async {
    await questionsAfter;
    if (questionFailures[chat] case final failure?) throw failure;
    return _once(
      sendId,
      () => _takeQuestion(
        chat,
        block,
        text,
        images,
        chips,
        sendId: _carried(sendId),
      ),
    );
  });

  /// Takes your question [text] on [chat]'s block [block] ([askState]).
  Future<StateEntry> _takeQuestion(
    ChatId chat,
    String block,
    String text,
    List<YourImage> images,
    List<MessageChip> chips, {
    required String? sendId,
  }) async {
    if (questionRefusals[chat] case final reason?) throw Refused(reason);
    final state = stateOf(chat);
    final asked = state.blockOf(block);
    if (asked == null) throw Refused('no block $block');
    if (asked.droppedAt != null) throw Refused('$block is dropped');
    if (chips.isNotEmpty) chipsSent.add(((chat, block), chips));
    final kept = trimmedWithChips(text, chips);
    final entry = StateEntry(
      id: 'q${asked.thread.length + 1}',
      kind: StateEntryKind.question,
      text: kept.text,
      images: _keepImages(chat, images),
      chips: kept.chips,
      at: _clock.now(),
      sendId: sendId,
    );
    questions.add((chat, block, entry));
    tellState(
      chat,
      state.copyWith(
        blocks: [
          for (final each in state.blocks)
            each.id == block
                ? each.copyWith(thread: [...each.thread, entry])
                : each,
        ],
      ),
    );
    return entry;
  }

  /// Where the machine stands with its Ruddr account, which its stream
  /// starts with: signed in to Anywhere, as the owner's own account is
  /// (payments.md), unless a test gives another, so that every other test
  /// finds the app as it was before the sign-in (S418).
  Account _account;
  final _accountChanges = StreamController<Account>.broadcast();

  @override
  Stream<Account> watchAccount() => Stream.multi((listener) {
    accountWatches++;
    listener.add(_account);
    final changes = _accountChanges.stream.listen(listener.add);
    listener.onCancel = () {
      accountWatches--;
      return changes.cancel();
    };
  });

  /// Whether the server says that it looks for the plan a checkout buys, as
  /// one from before S784 doesn't.
  var saysItLooks = true;

  /// How many watches of the account stand open.
  var accountWatches = 0;

  /// Where the machine stands with its Ruddr account.
  Account get account => _account;

  /// Tells each watch of the account where the machine stands now, as the
  /// server does at each change: [SignedIn] as your browser finishes, or
  /// [SignedOut] as a link ends unfinished or the cloud refuses the
  /// machine's credential.
  set account(Account account) {
    _account = account;
    _accountChanges.add(account);
  }

  /// The link a sign-in opens, and how long it works.
  static const signInLink = 'https://ruddr.sh/sign-in#a7Kq';
  static const signInLasts = Duration(minutes: 15);

  /// Why the server refuses a sign-in, in its words, while it's set.
  String? signInRefusal;

  /// Each call the window made of the account, in order: `signIn`, or
  /// `signIn monthly` for Anywhere's checkout each month, `cancelSignIn`,
  /// `signOut`, `readPlan`, `planPageLink`, or `checkoutLink yearly` for
  /// Anywhere's checkout each year. Its price's asks are counted apart
  /// ([priceAsks]).
  final accountCalls = <String>[];

  @override
  Future<String> signIn({PlanCycle? checkout}) async {
    accountCalls.add(switch (checkout) {
      final cycle? => 'signIn ${cycle.name}',
      null => 'signIn',
    });
    if (signInRefusal case final reason?) throw Refused(reason);
    switch (_account) {
      case SigningIn(:final link):
        return link;
      case SignedIn():
        throw const Refused(
          'this machine is signed in already: sign out first',
        );
      case SignedOut() || AccountUnknown():
        account = SigningIn(
          link: signInLink,
          endsAt: _clock.now().add(signInLasts),
        );
        return signInLink;
    }
  }

  @override
  Future<void> cancelSignIn() async {
    accountCalls.add('cancelSignIn');
    if (_account is SigningIn) account = const SignedOut();
  }

  @override
  Future<void> signOut() async {
    accountCalls.add('signOut');
    if (_account is! SignedOut) account = const SignedOut();
  }

  /// The plan your account holds at Ruddr's cloud now, which a read of the
  /// plan brings to the account signed in, while it's set; none leaves the
  /// account's as it was, as a read that failed does.
  HeldPlan? heldAtCloud;

  /// What the next reads of the plan wait for before they reach the server,
  /// one each in order, as over a connection that hangs, and are lost with, as
  /// one fails; none once spent. One that still hangs ends as the app's own
  /// calls do ([connections]).
  final planReadsWait = <Future<void>>[];

  /// How many of the reads of the plan were asked as Ruddr came to the front.
  var planReadsAtFront = 0;

  @override
  Future<void> readPlan({bool atFront = false}) async {
    accountCalls.add('readPlan');
    if (atFront) planReadsAtFront++;
    if (planReadsWait.isNotEmpty) {
      final hangs = planReadsWait.removeAt(0);
      await connections.apart(() => hangs);
    }
    if ((_account, heldAtCloud) case (final SignedIn signedIn, final held?)) {
      account = SignedIn(
        id: signedIn.id,
        // What the R shows, the server holds (S891).
        plan: held.status == PlanStatus.ended ? null : held.plan.name,
        email: signedIn.email,
        until: signedIn.until,
        held: held,
        looksForPlan: signedIn.looksForPlan,
      );
    }
  }

  /// The link that opens your plan's page on the site, signed in.
  static const planPage = 'https://ruddr.sh/account?once=k3Vd#built=14.41.230';

  @override
  Future<String> planPageLink() async {
    accountCalls.add('planPageLink');
    return planPage;
  }

  /// The link that opens Anywhere's checkout on the site, signed in.
  static const checkoutPage = 'https://ruddr.sh/checkout?once=p7Wm';

  @override
  Future<String> checkoutLink(PlanCycle cycle) async {
    accountCalls.add('checkoutLink ${cycle.name}');
    if (_account case final SignedIn signedIn) {
      account = SignedIn(
        id: signedIn.id,
        plan: signedIn.plan,
        email: signedIn.email,
        until: signedIn.until,
        held: signedIn.held,
        looksForPlan: saysItLooks ? true : null,
      );
    }
    return checkoutPage;
  }

  /// Anywhere's price by the month, as the server gives it: $9.99, as
  /// ruddr.sh sells it, unless a test gives another, or none, as when
  /// the server can't read it.
  AnywherePrice? price = (amount: '999', currency: 'USD');

  /// What each ask of the price waits for, while it's set, as a cloud slow
  /// to answer.
  Future<void>? priceWaits;

  /// How many times the window asked the price.
  var priceAsks = 0;

  @override
  Future<AnywherePrice?> anywherePrice() async {
    priceAsks++;
    if (priceWaits case final waits?) await waits;
    return price;
  }

  /// Whether the server asks for a star, which its stream starts with:
  /// nothing asked, as before S642 and in the demo, unless a test gives an
  /// ask, so that every other test finds the app as it was before it.
  StarAsk? _starAsk;
  final _starAskChanges = StreamController<StarAsk?>.broadcast();

  @override
  Stream<StarAsk?> watchStarAsk() => Stream.multi((listener) {
    listener.add(_starAsk);
    final changes = _starAskChanges.stream.listen(listener.add);
    listener.onCancel = changes.cancel;
  });

  /// Whether the server asks for a star.
  StarAsk? get starAsk => _starAsk;

  /// Tells each watch of the ask what the server says now, as it does once
  /// the day, the count or GitHub's read moves it.
  set starAsk(StarAsk? ask) {
    _starAsk = ask;
    _starAskChanges.add(ask);
  }

  /// What a star comes to while it's set, as GitHub refusing it; else
  /// starred where the ask names a login, and no login where it doesn't.
  StarOutcome? starOutcome;

  /// Holds each star's answer until it completes, while it's set.
  Completer<void>? starHeld;

  /// Each call the window made of the ask, in order: `star` or
  /// `closeStar`.
  final starCalls = <String>[];

  @override
  Future<StarOutcome> star() async {
    starCalls.add('star');
    await starHeld?.future;
    final outcome =
        starOutcome ??
        (_starAsk?.login == null ? StarOutcome.noLogin : StarOutcome.starred);
    if (outcome == StarOutcome.starred) {
      starAsk = (_starAsk ?? const StarAsk()).copyWith(
        asks: false,
        starred: true,
      );
    }
    return outcome;
  }

  @override
  Future<void> closeStar() async {
    starCalls.add('closeStar');
    if (_starAsk case final ask?) starAsk = ask.copyWith(asks: false);
  }

  /// The machine as the server read it last, which its stream starts with:
  /// no figure until one is given, as before the server's first reading.
  Machine _machine;
  final _machineChanges = StreamController<Machine>.broadcast();

  @override
  Stream<Machine> watchMachine() => Stream.multi((listener) {
    var cancelled = false;
    final changes = _machineChanges.stream.listen(listener.add);
    listener.onCancel = () {
      cancelled = true;
      return changes.cancel();
    };
    switch (firstReading) {
      case final held?:
        unawaited(
          held.then((_) {
            if (!cancelled) listener.add(_machine);
          }),
        );
      case null:
        listener.add(_machine);
    }
  });

  /// The server tells how its computer stays awake; null as one from before
  /// S892, which tells nothing of it.
  void tellAwake(MachineAwake? awake) =>
      machine = _machine.copyWith(awake: awake);

  /// The picks asked of the server, in order; what each waits for, in turn;
  /// and why it refuses one, while it's set.
  final awakePicksAsked = <AwakePick>[];
  final awakePicksWait = <Future<void>>[];
  Refused? awakePickRefusal;

  /// Tells [pick] on the machine, and whether it should be awake by it, as the
  /// server does, once the next of [awakePicksWait] lets it.
  @override
  Future<void> setAwakePick(AwakePick pick) async {
    awakePicksAsked.add(pick);
    if (awakePicksWait.isNotEmpty) await awakePicksWait.removeAt(0);
    if (awakePickRefusal case final refusal?) throw refusal;
    if (_machine.awake case final awake?) {
      tellAwake(
        awake.copyWith(
          pick: pick,
          wanted: switch (pick) {
            AwakePick.working =>
              awake.working + awake.waiting + awake.resuming > 0,
            AwakePick.always => true,
            AwakePick.never => false,
          },
        ),
      );
    }
  }

  /// What the apps that hold the computer awake said of it, in order, and how
  /// many of them the server hears now.
  final awakeSaid = <AwakeHeld>[];
  var awakeHolders = 0;

  /// Tells on the machine what the app says, as the server does. Once it says
  /// no more, all stands as it was: the server itself tells seconds later that
  /// nothing holds it, as a test does by [tellAwake].
  @override
  Stream<void> awakeHeld(Stream<AwakeHeld> says) => Stream.multi((listener) {
    awakeHolders++;
    final heard = says.listen((said) {
      awakeSaid.add(said);
      if (_machine.awake case final awake?) {
        tellAwake(awake.copyWith(held: said.held, onBattery: said.onBattery));
      }
    });
    listener.onCancel = () {
      awakeHolders--;
      return heard.cancel();
    };
  });

  /// How often the server heard that its computer goes to sleep, and that it
  /// woke; and what the word of a sleep waits for, while it's set.
  var sleepsTold = 0;
  var wakesTold = 0;
  Future<void>? sleepWordHeld;

  @override
  Future<void> goesToSleep() async {
    sleepsTold++;
    if (sleepWordHeld case final held?) await held;
  }

  /// Tells on the machine since when it's awake, as the server does.
  @override
  Future<void> wokeUp() async {
    wakesTold++;
    if (_machine.awake case final awake?) {
      tellAwake(awake.copyWith(awakeSince: _clock.now()));
    }
  }

  /// What each new watch of the machine waits for before its first
  /// reading, as one of a PC just paired with does: none to give it at
  /// once. A change meanwhile comes as it's made.
  Future<void>? firstReading;

  /// The machine as the server read it last.
  Machine get machine => _machine;

  /// The server's reach, by the test's clock when it gave one, else by
  /// the zone's, as the window's own tells time.
  @override
  late final Reach reach = Reach(
    clock: _reachClock,
    leaves: connections.leaves,
    returns: connections.endsLeft,
  );
  final Clock? _reachClock;

  /// The connections its calls go on, as the app's own calls do (A638): one that
  /// hangs there goes by [CallConnections.apart], and so ends as the server is
  /// heard again after a gap, though what it hangs in may still let it land.
  final connections = CallConnections();

  /// How many times the window asked the streams to open again at once
  /// while the server was lost ([Reach.tryNow]).
  var tryNows = 0;

  /// What stands for the streams the server lost.
  final _lost = Object();

  /// The server lost, as its streams tell it once one failed to open again:
  /// since now, trying again [after] a wait.
  void loseServer({required Duration after}) =>
      reach.waits(_lost, after: after, gone: true, now: () => tryNows++);

  /// The server heard again.
  void reachServer() => reach.answered(_lost);

  /// The server says it's restarting, as it stops (S301): then, as its
  /// streams drop, [loseServer], and once it's back, [reachServer].
  void announceRestart() => reach.restarting();

  /// Where the disk goes, as the server measured it last: none until it
  /// has, as before its first walk.
  DiskReading? _disk;

  /// Whether a measure of the disk runs, until its reading comes ([disk]).
  var _diskMeasuring = false;
  final _diskChanges = StreamController<DiskWatch>.broadcast();

  /// How many times the disk was watched, and how many measures were
  /// asked.
  var diskWatches = 0;
  var diskMeasures = 0;

  /// What a watch of the disk is told now.
  DiskWatch get _diskWatch =>
      DiskWatch(reading: _disk, measuring: _diskMeasuring);

  /// Why the server refuses to measure the disk, once [refuseDisk] said
  /// so: each watch of it fails with it, those after too.
  Object? _diskRefusal;

  @override
  Stream<DiskWatch> watchDisk() => Stream.multi((listener) {
    diskWatches++;
    if (_diskRefusal case final refusal?) {
      listener
        ..addError(refusal)
        ..closeSync();
      return;
    }
    if (_disk != null || _diskMeasuring) listener.add(_diskWatch);
    final changes = _diskChanges.stream.listen(
      listener.add,
      onError: listener.addError,
    );
    listener.onCancel = changes.cancel;
  });

  /// Fails each watch of the disk with [refusal], and each one after, as
  /// the server refuses to measure it.
  void refuseDisk(Object refusal) {
    _diskRefusal = refusal;
    _diskChanges.addError(refusal);
  }

  /// Counts the ask, and starts a measure, as the server does, unless one
  /// runs: each watch hears it runs; its reading comes when the test gives
  /// it ([disk]).
  @override
  Future<void> measureDisk() async {
    diskMeasures++;
    measureDiskOnItsOwn();
  }

  /// Starts a measure as the server does on its own, at its hour or as
  /// Disk opens on an old reading, unless one runs: each watch hears it
  /// runs.
  void measureDiskOnItsOwn() {
    if (_diskMeasuring) return;
    _diskMeasuring = true;
    _diskChanges.add(_diskWatch);
  }

  /// Where the disk goes, as the server measured it last.
  DiskReading? get disk => _disk;

  /// How many times hc's core was asked to start, as the foot's "start it"
  /// asks.
  var coreStarts = 0;

  /// What a start of hc's core waits for, while it's set, as hc's own
  /// start takes its time; and why the server couldn't start one, while
  /// it's set.
  Future<void>? coreStartHeld;
  String? coreStartRefused;

  /// Counts the ask, then tells the machine its core answers, or, refused,
  /// why it didn't start, as the server does.
  @override
  Future<void> startCore() async {
    coreStarts++;
    if (coreStartHeld case final held?) await held;
    if (coreStartRefused case final why?) {
      machine = _machine.copyWith(coreFailure: why);
      throw Refused(why);
    }
    machine = _machine.copyWith(coreAnswers: true, coreFailure: null);
  }

  /// What each add asked for, in order (A401): a tool's name, as its gap
  /// names it.
  final added = <String>[];

  /// What fails each add as the server answers it; none while null.
  Object? addRefusal;

  /// How many times each tool was asked to be added, by its name, as the
  /// server counts each add's attempt (A459).
  final _addAttempts = <String, int>{};

  /// What the machine's reading of an add under way waits for, while it's
  /// set, as the server answers an add as its installer starts and its
  /// reading tells the rest after (A459).
  Future<void>? addTold;

  /// Adds [what] as the server starts its installer (A401): the machine
  /// reads it under way, once [addTold] lets it, until the test ends it
  /// ([addEnded]).
  @override
  Future<void> addToMachine(String what) async {
    added.add(what);
    if (addRefusal case final refusal?) throw refusal;
    final attempt = _addAttempts[what] = (_addAttempts[what] ?? 0) + 1;
    void underWay() => machine = _machine.copyWith(
      adding: MachineAdding(what, attempt: attempt),
    );
    if (addTold case final told?) {
      unawaited(told.then((_) => underWay()));
    } else {
      underWay();
    }
  }

  /// Ends the add under way as its installer does: [failed], in its words,
  /// else in, its gap leaving and an agent's signed out, as a login of its
  /// own isn't there yet.
  void addEnded({String? failed}) {
    final adding = _machine.adding;
    if (adding == null) return;
    if (failed != null) {
      machine = _machine.copyWith(
        adding: MachineAdding(
          adding.what,
          failed: failed,
          attempt: adding.attempt,
        ),
      );
      return;
    }
    final gap = _machine.missing
        .where((each) => each.what == adding.what)
        .firstOrNull;
    machine = _machine.copyWith(
      missing: [
        for (final each in _machine.missing)
          if (each.what != adding.what) each,
      ],
      adding: null,
      signedOut: switch (gap?.agent) {
        final agent? => [...?_machine.signedOut, agent],
        null => _machine.signedOut,
      },
    );
  }

  /// The agents whose sign-in was asked, in order, each with the kind of
  /// account chosen, none for an agent with one way, and how many times
  /// one was cancelled (A401).
  final agentSignIns = <(AgentKind, String?)>[];
  var agentSignInCancels = 0;

  /// What fails each agent's sign-in as the server answers it; none while
  /// null.
  Object? agentSignInRefusal;

  /// Whether each agent opens its maker's page itself as its sign-in
  /// starts, as Codex does on a Mac, the server answering with no address.
  var agentSignInOpensItsPage = false;

  /// The address of an agent's maker's sign-in page: a made-up one.
  static String agentSignInLinkOf(AgentKind agent) =>
      'https://sign-in.example/${agent.name}';

  /// What each Cancel of an agent's sign-in waits for before it ends, as
  /// the server's stops its terminal first, while it's set (A459).
  Future<void>? agentSignInCancelHeld;

  /// Starts [agent]'s sign-in, waiting in your browser from now on, until
  /// the test signs it in ([agentSignedIn]) or it's cancelled: with its
  /// maker's page's address, or none when [agentSignInOpensItsPage].
  /// Refused, as the server refuses it, while another waits, a Cancel's
  /// end too.
  @override
  Future<String?> signInAgent(AgentKind agent, {String? way}) async {
    agentSignIns.add((agent, way));
    if (agentSignInRefusal case final refusal?) throw refusal;
    if (_machine.signingIn case final waiting?) {
      throw Refused(
        "${described.of(waiting).program}'s sign-in waits in your browser: "
        'cancel it first',
      );
    }
    machine = _machine.copyWith(signingIn: agent);
    return agentSignInOpensItsPage ? null : agentSignInLinkOf(agent);
  }

  @override
  Future<void> cancelAgentSignIn() async {
    agentSignInCancels++;
    if (agentSignInCancelHeld case final held?) await held;
    machine = _machine.copyWith(signingIn: null);
  }

  /// [agent]'s login reads in, as once you're in in your browser.
  void agentSignedIn(AgentKind agent) => machine = _machine.copyWith(
    signedOut: [
      for (final each in _machine.signedOut ?? const <AgentKind>[])
        if (each != agent) each,
    ],
    signInUnread: [
      for (final each in _machine.signInUnread)
        if (each.agent != agent) each,
    ],
    signingIn: null,
  );

  /// How many times the server was asked to look for the agents' programs
  /// (S864), and what each look finds: the machine it reads from then on;
  /// none finds nothing new.
  var agentLooks = 0;
  Machine Function(Machine machine)? agentsFound;

  @override
  Future<void> lookForAgents() async {
    agentLooks++;
    if (agentsFound?.call(_machine) case final found? when found != _machine) {
      machine = found;
    }
  }

  /// The agents asked again whether their login is in (S864), in order; what
  /// each waits for before it answers, while it's set; and the machine read
  /// once it did, the same while none is.
  final signInsRead = <AgentKind>[];
  Future<void>? signInReadHeld;
  Machine Function(Machine machine)? signInRead;

  @override
  Future<void> readAgentSignIn(AgentKind agent) async {
    signInsRead.add(agent);
    if (signInReadHeld case final held?) await held;
    if (signInRead?.call(_machine) case final read?) machine = read;
  }

  /// How many times the server was asked to restart from the build the
  /// Mac app carries (S309).
  var serverRestarts = 0;

  /// Whether the server restarts when asked: as the server the Mac app
  /// carries, unless set otherwise.
  var restartsServer = true;

  /// Counts the ask, and answers whether the server restarts. Its return,
  /// running the app's build, comes when the test gives it ([serverRuns],
  /// [relist]).
  @override
  Future<bool> restartServer() async {
    serverRestarts++;
    return restartsServer;
  }

  /// How many times Windows' PowerShell loop was asked to start again, as
  /// ↻ Start again asks.
  var loopStarts = 0;

  /// Counts the ask; the machine comes again, its loop running, when the
  /// test gives it ([machine]).
  @override
  Future<void> startLoop() async => loopStarts++;

  /// How many times each vendor's account was asked to be read, as
  /// Providers opens.
  var providerReads = 0;

  /// Counts the ask; what it reads comes when the test gives it
  /// ([machine]).
  @override
  Future<void> readProviders() async => providerReads++;

  /// What Reset now waits for, while it's set, as from a slow server; and
  /// what it fails with once that comes, while it's set, as from Codex's
  /// app server failing.
  Future<void>? resetHeld;
  Object? resetFailure;

  /// How many resets each agent used.
  final resetsUsed = <AgentKind, int>{};

  /// How many resets Codex used.
  int get codexResets => resetsUsed[AgentKind.codex] ?? 0;

  /// [agent] uses one of its account's resets: its windows start over, and
  /// its reading holds one fewer, as each watch of the machine is told.
  /// With none, before its account was read, or for an agent whose
  /// descriptor has none ([AgentCan.resets]), none is used, as the server
  /// refuses it.
  @override
  Future<void> resetUsage(AgentKind agent) async {
    if (resetHeld case final held?) await held;
    if (resetFailure case final failure?) throw failure;
    final its = described.of(agent);
    final left = _machine.providers
        .where((reading) => reading.vendor == agent)
        .firstOrNull
        ?.resetsLeft;
    if (!its.can.contains(AgentCan.resets) || left == null || left <= 0) {
      throw Refused("${its.name}'s account holds no reset");
    }
    resetsUsed[agent] = (resetsUsed[agent] ?? 0) + 1;
    machine = _machine.copyWith(
      remaining: [
        for (final window in _machine.remaining)
          window.vendor == agent ? window.startedOver() : window,
      ],
      providers: [
        for (final reading in _machine.providers)
          reading.vendor == agent ? reading.withResets(left - 1) : reading,
      ],
    );
  }

  /// The subscriptions added, by name, token and plan, in order.
  final addedSubscriptions =
      <({String name, String token, SubscriptionPlan plan})>[];

  /// What adding a subscription waits for, while it's set, as from a
  /// server checking the token; and what it's refused with once that comes,
  /// while it's set, as a token Claude refuses.
  Future<void>? subscriptionHeld;
  Refused? subscriptionRefusal;

  /// Whether a subscription added is kept unconfirmed (S779), as from a
  /// server whose Claude didn't answer in time ([answersSubscription]).
  bool subscriptionUnconfirmed = false;

  /// Claude answers of the unconfirmed subscription [id]'s token after all
  /// (S779), as each watch of the machine is told: it takes it, or refuses
  /// it with the status [refused], which leaves its name and its plan
  /// alone among its agent's refused.
  void answersSubscription(int id, {int? refused}) {
    final asked = _machine.subscriptions.firstWhere((each) => each.id == id);
    machine = _machine.copyWith(
      subscriptions: [
        for (final each in _machine.subscriptions)
          if (each.id != id) each else if (refused == null) each.confirmed(),
      ],
      providers: [
        for (final reading in _machine.providers)
          if (refused == null || reading.vendor != asked.vendor)
            reading
          else
            reading.withRefused([
              ...reading.refused,
              (id: id, name: asked.name, plan: asked.plan, status: refused),
            ]),
      ],
    );
  }

  /// Adds the subscription after Claude's others, on its plan, with the id
  /// after every agent's, no chat on it yet and its token ending a year on,
  /// as each watch of the machine is told; with none before, Main comes
  /// first, the stored login. One refused adds none; one added again under
  /// a refused one's name takes its place.
  @override
  Future<Subscription?> addSubscription({
    required String name,
    required String token,
    required SubscriptionPlan plan,
  }) async {
    if (subscriptionHeld case final held?) await held;
    if (subscriptionRefusal case final refusal?) throw refusal;
    addedSubscriptions.add((name: name, token: token, plan: plan));
    final subscriptions = _machine.subscriptionsOf(AgentKind.claude);
    final added = Subscription(
      vendor: AgentKind.claude,
      name: name,
      id:
          [
            for (final each in _machine.subscriptions) ?each.id,
            for (final reading in _machine.providers)
              for (final each in reading.refused) each.id,
          ].fold(0, math.max) +
          1,
      tokenEnds: _clock.now().add(const Duration(days: 365)),
      plan: plan,
      unconfirmedSince: subscriptionUnconfirmed ? _clock.now() : null,
    );
    machine = _machine.copyWith(
      providers: [
        for (final reading in _machine.providers)
          reading.withRefused([
            for (final each in reading.refused)
              if (reading.vendor != AgentKind.claude || each.name != name) each,
          ]),
      ],
      subscriptions: [
        for (final each in _machine.subscriptions)
          if (each.vendor != AgentKind.claude) each,
        if (subscriptions.isEmpty)
          Subscription(
            vendor: AgentKind.claude,
            name: 'Main',
            login: true,
            windows: [
              for (final window in _machine.remaining)
                if (window.vendor == AgentKind.claude) window,
            ],
            readAt: _machine.providers
                .where((reading) => reading.vendor == AgentKind.claude)
                .firstOrNull
                ?.readAt,
          ),
        ...subscriptions,
        added,
      ],
    );
    return added;
  }

  /// Each plan set on a subscription's row, by its id, in order.
  final plansSet = <(int, SubscriptionPlan)>[];

  /// What setting a plan is refused with, while it's set.
  Refused? planRefusal;

  /// Sets subscription [id]'s plan, as each watch of the machine is told.
  /// One refused changes none.
  @override
  Future<void> setSubscriptionPlan(int id, SubscriptionPlan plan) async {
    if (planRefusal case final refusal?) throw refusal;
    plansSet.add((id, plan));
    machine = _machine.copyWith(
      subscriptions: [
        for (final each in _machine.subscriptions)
          if (each.id == id)
            Subscription(
              vendor: each.vendor,
              name: each.name,
              id: each.id,
              login: each.login,
              windows: each.windows,
              readAt: each.readAt,
              chats: each.chats,
              tokenEnds: each.tokenEnds,
              outUntil: each.outUntil,
              weekOutUntil: each.weekOutUntil,
              weekOutWindow: each.weekOutWindow,
              modelsOutUntil: each.modelsOutUntil,
              startsNew: each.startsNew,
              plan: plan,
            )
          else
            each,
      ],
    );
  }

  /// Each sign-in opened (S411), by its agent, in order.
  final signInsOpened = <AgentKind>[];

  /// Each sign-in whose view let it go before it ended, as Cancel does, by
  /// its agent, in order: the server ends it, and keeps nothing.
  final signInsCancelled = <AgentKind>[];

  /// What a sign-in's terminal shows once its view told its size: Grok's
  /// menu, as 2.0.21 prints it first (S411's probe).
  String signInScreen =
      'Choose a sign-in method\r\n'
      '\u25b6 Sign in with Cursor\r\n'
      '  Sign in with Grok\r\n\r\n'
      'Select \u2191/\u2193 | Continue Enter | Cancel Esc\r\n';

  /// What each sign-in's view typed into it, in order.
  final signInTyped = <String>[];

  /// The sign-in open's end: the refusal it ends with, or none once its
  /// subscription is kept.
  Completer<Refused?>? _signInEnds;

  /// What the sign-in open prints next, while it runs.
  void Function(String text)? _signInPrints;

  /// The agent whose sign-in is open, whose subscription it keeps.
  AgentKind? _signInAgent;

  /// Has the sign-in open print [text] on its terminal, as Grok's login
  /// prints its link once you picked how to sign in.
  void printOnSignIn(String text) => _signInPrints?.call(text);

  /// Signs a new subscription of [agent]'s in, as the server streams its
  /// terminal: once its view told its size, that size, then
  /// [signInScreen]; each later size it tells; what it types in
  /// [signInTyped]. It ends as [keepSignIn] keeps it, done, or as
  /// [refuseSignIn] refuses it, after its program's end each time; a view
  /// that lets go before is noted in [signInsCancelled].
  @override
  Stream<TerminalEvent> signInSubscription(
    AgentKind agent,
    Stream<TerminalViewEvent> view,
  ) => Stream.multi((listener) {
    signInsOpened.add(agent);
    var shown = false;
    var ended = false;
    final told = view.listen((event) {
      switch (event) {
        case TerminalViewSized(:final cols, :final rows) when !ended:
          listener.add(TerminalSized(cols: cols, rows: rows, narrow: false));
          if (!shown) {
            shown = true;
            listener.add(TerminalOutput(utf8.encode(signInScreen)));
          }
        case TerminalTyped(:final bytes):
          signInTyped.add(utf8.decode(bytes, allowMalformed: true));
        default:
      }
    });
    final ends = _signInEnds = Completer<Refused?>();
    _signInAgent = agent;
    void prints(String text) {
      if (!ended) listener.add(TerminalOutput(utf8.encode(text)));
    }

    _signInPrints = prints;
    unawaited(
      ends.future.then((refusal) {
        ended = true;
        listener.add(const TerminalEnded());
        if (refusal != null) listener.addError(refusal);
        listener.closeSync();
      }),
    );
    // It lets go at once, waiting on nothing: a widget test's clock never
    // runs what a cancel's future waits on.
    listener.onCancel = () {
      if (!ended) signInsCancelled.add(agent);
      if (identical(_signInEnds, ends)) _signInEnds = null;
      if (identical(_signInPrints, prints)) _signInPrints = null;
      unawaited(told.cancel());
    };
  });

  /// Ends the sign-in open as the server keeps it: its agent's
  /// subscription [account], as Grok's or Codex's, after its others, its id
  /// after every agent's, on [tier] with its week [used]% used, resetting
  /// at [resetsAt], read now, as each watch of the machine is told; with
  /// none before, Main comes first.
  void keepSignIn({
    required String account,
    required String tier,
    required double used,
    required DateTime resetsAt,
  }) {
    final agent = _signInAgent;
    if (agent == null) return;
    final subscriptions = _machine.subscriptionsOf(agent);
    final now = _clock.now();
    machine = _machine.copyWith(
      subscriptions: [
        for (final each in _machine.subscriptions)
          if (each.vendor != agent) each,
        if (subscriptions.isEmpty)
          Subscription(vendor: agent, name: 'Main', login: true),
        ...subscriptions,
        Subscription(
          vendor: agent,
          name: account,
          id:
              [
                for (final each in _machine.subscriptions) ?each.id,
              ].fold(0, math.max) +
              1,
          readApart: true,
          windows: [
            UsageWindow(
              vendor: agent,
              kind: UsageWindowKind.week,
              usedPercent: used,
              resetsAt: resetsAt,
              minutes: WindowLength.week,
              readAt: now,
              plan: tier,
            ),
          ],
          readAt: now,
        ),
      ],
    );
    _signInEnds?.complete(null);
    _signInEnds = null;
  }

  /// Ends the sign-in open as the server refuses it, with [refusal]'s
  /// words: nothing is kept.
  void refuseSignIn(Refused refusal) {
    _signInEnds?.complete(refusal);
    _signInEnds = null;
  }

  /// Each subscription removed, by its id, in order.
  final removedSubscriptions = <int>[];

  /// What removing a subscription is refused with, while it's set.
  Refused? removeRefusal;

  /// Removes subscription [id], as each watch of the machine is told: with
  /// its agent's Main alone left, Main goes too, as the server sends no
  /// subscription for an agent with none besides it.
  @override
  Future<void> removeSubscription(int id) async {
    if (removeRefusal case final refusal?) throw refusal;
    removedSubscriptions.add(id);
    if (_machine.providers.any(
      (reading) => reading.refused.any((each) => each.id == id),
    )) {
      machine = _machine.copyWith(
        providers: [
          for (final reading in _machine.providers)
            reading.withRefused([
              for (final each in reading.refused)
                if (each.id != id) each,
            ]),
        ],
      );
      return;
    }
    final vendor = _machine.subscriptions
        .where((each) => each.id == id)
        .firstOrNull
        ?.vendor;
    final left = [
      for (final each in _machine.subscriptions)
        if (each.id != id) each,
    ];
    machine = _machine.copyWith(
      subscriptions: [
        for (final each in left)
          if (each.vendor != vendor ||
              left.where((other) => other.vendor == vendor).length > 1)
            each,
      ],
    );
  }

  /// Tells each watch of the disk its new reading, as the server does once
  /// a walk ends, the measure that ran ending with it.
  set disk(DiskReading? disk) {
    _disk = disk;
    _diskMeasuring = false;
    if (disk != null) _diskChanges.add(_diskWatch);
  }

  /// Tells each watch of the machine its new reading, as the server does at
  /// each change.
  set machine(Machine machine) {
    _machine = machine;
    _machineChanges.add(machine);
  }

  /// Each place an app sent while it watched the calls, in order.
  final places = <AppPlace>[];

  final _calls = StreamController<Call>.broadcast();

  /// Whether it says which of the calls an app asks about have gone, as an
  /// app starts to watch them (A643): as a server from before does, it
  /// doesn't, unless a test sets it.
  var tellsGone = false;

  final _wentOver = StreamController<void>.broadcast();

  @override
  Stream<CallNews> watchCalls(Stream<AppPlace> places) =>
      Stream.multi((listener) {
        var asked = const <int>[];
        final told = <int>{};
        // While it's out of reach, nothing it says comes.
        void tell() {
          if (!tellsGone || reach.value.lost) return;
          told.retainWhere(asked.contains);
          final gone = [
            for (final call in asked)
              if (over.contains(call) && told.add(call)) call,
          ];
          if (gone.isNotEmpty) listener.add(CallsGone(gone));
        }

        void opens() {
          if (!tellsGone || reach.value.lost) return;
          told.clear();
          listener.add(const GonesTold(true));
          tell();
        }

        final placed = places.listen((place) {
          this.places.add(place);
          asked = place.asks;
          tell();
        });
        final calls = _calls.stream.listen(listener.add);
        final wentOver = _wentOver.stream.listen((_) => tell());
        // Reached again, its stream opens anew.
        reach.gaps.addListener(opens);
        opens();
        listener.onCancel = () async {
          reach.gaps.removeListener(opens);
          await placed.cancel();
          await calls.cancel();
          await wentOver.cancel();
        };
      });

  /// Makes [call] to every app watching the calls, as the server routed it.
  void call(Call call) => _calls.add(call);

  /// The calls that have gone, by their rows: an app that asks about one
  /// hears so at once ([tellsGone]). One that isn't here waits still, or is
  /// none the server knows.
  final over = <int>{};

  /// Calls [ids] go while the apps watch, as you answer them elsewhere: each
  /// app that asks about one hears it.
  void callsGone(List<int> ids) {
    over.addAll(ids);
    _wentOver.add(null);
  }

  /// Each push token registered, in order.
  final devices = <String>[];

  /// Registers [token], as a paired app's, or a server's from before
  /// pairing; refused, as the server refuses it, while this app is unpaired
  /// (S269).
  @override
  Future<void> registerDevice(String token) async {
    if (pairing.value
        case AppPairing.locked ||
            AppPairing.waiting ||
            AppPairing.held ||
            AppPairing.heldHere ||
            AppPairing.unpaired) {
      throw const Refused(
        'that\'s the owner\'s voice: use `ruddr agent send chat:<n>`',
      );
    }
    devices.add(token);
  }

  /// What it was told of your scrolls, a call at a time, with the version that
  /// told each.
  final scrolled = <({List<ScrollStretch> stretches, String? version})>[];

  @override
  Future<void> tellScrolled(
    List<ScrollStretch> stretches, {
    String? version,
  }) async => scrolled.add((stretches: stretches, version: version));

  /// Where this app stands with the server's pairing (S269): paired, as an
  /// app already is, unless a test sets another.
  @override
  final ValueNotifier<AppPairing> pairing = ValueNotifier(AppPairing.paired);

  /// The token this app holds from its pairing: a made-up one, as an app
  /// already paired holds, unless a test sets another, or none.
  @override
  String? pairedToken = 'token-of-this-app';

  /// Each code [pairWith] was given, in order: each pairs the app.
  final pairedWith = <String>[];

  /// Whether you were told this app paired.
  var toldPaired = true;

  /// What noting you were told waits for, as a keychain's write; none to
  /// note it at once.
  Future<void>? noting;

  @override
  Future<void> pairWith(String code) async {
    pairedWith.add(code);
    toldPaired = false;
    pairing.value = AppPairing.paired;
  }

  /// Why the server refuses to pair this app in another's place, in its
  /// words, while it's set.
  String? pairingRefusal;

  /// How many times this app was asked to pair in another's place.
  var pairedHere = 0;

  /// Pairs this app in the place of the one that holds its computer's
  /// pairing, once [claiming] is done.
  @override
  Future<void> pairThisApp() async {
    pairedHere++;
    await claiming;
    if (pairingRefusal case final reason?) throw Refused(reason);
    pairing.value = AppPairing.paired;
  }

  /// Each QR [pairOnWiFi] was given, in order.
  final pairedOnWiFi = <PairingQr>[];

  /// The key the PC's Wi-Fi listener offers, as Type it reads it ([keyAt])
  /// and a pairing's https checks it: its made-up [phoneKey], unless a test
  /// sets another; none while nothing answers there.
  String? keyOffered = phoneKey;

  /// Each address Type it read a key at, in order, as `192.168.1.23:8744`.
  final keysRead = <String>[];

  @override
  Future<String?> keyAt(String host, int port) async {
    keysRead.add('$host:$port');
    final key = keyOffered;
    await readingKey;
    return key;
  }

  /// What each key read waits for before it answers with the key offered
  /// as it began, as a slow Wi-Fi's: none to answer at once.
  Future<void>? readingKey;

  /// How the PC's claim fails, of the PC the phone pairs with, while it's
  /// set, as `CodeRefused.new`.
  PairingFailure Function(PairedPc pc)? claimFails;

  /// The server's EndpointId the PC's claim answers with (S477; A331):
  /// none, as a server that holds none, unless a test sets one.
  String? endpointIdAnswered;

  /// What a pairing on the Wi-Fi waits for before the PC answers, as its
  /// claim; none to answer at once.
  Future<void>? claiming;

  /// Pairs the phone with the PC [qr] names, as the PC answers: none of
  /// its ways in answers while [keyOffered] is none, another key answers
  /// while it's another than the QR's, its claim fails as [claimFails]
  /// says, and another server answers when [endpointIdAnswered] isn't the QR's
  /// EndpointId. Paired, it keeps the PC, with the EndpointId answered, and
  /// the server is heard again there.
  @override
  Future<void> pairOnWiFi(PairingQr qr) async {
    pairedOnWiFi.add(qr);
    await claiming;
    final pc = PairedPc.of(qr);
    switch (keyOffered) {
      case null:
        throw NoWayIn(pc);
      case final key when key != qr.key:
        throw KeyChanged(pc);
    }
    if (claimFails case final failure?) throw failure(pc);
    if (qr.endpointId != null && endpointIdAnswered != qr.endpointId) {
      throw NotFromThisPc(pc);
    }
    pairedPc.value = pc.reaching(endpointIdAnswered);
    pcAnswers.value = true;
    toldPaired = false;
    pairing.value = AppPairing.paired;
    reachServer();
  }

  /// The PC the phone pairs with on the Wi-Fi: none, unless a test sets
  /// one or the phone pairs ([pairOnWiFi]).
  @override
  final ValueNotifier<PairedPc?> pairedPc = ValueNotifier(null);

  /// What the phone shows as it kept it: nothing, unless a test says so.
  @override
  final ValueNotifier<Set<KeptList>> asKept = ValueNotifier(const {});

  @override
  Machine? machineKept;

  @override
  Map<DecisionId, DecisionView> decisionsKept = const {};

  /// Whether one of the phone's ways in answered at its last look: they
  /// do, unless a test says none did, as when its PC moved.
  @override
  final ValueNotifier<bool> pcAnswers = ValueNotifier(true);

  @override
  Future<bool> pairedUntold() async => !toldPaired;

  @override
  Future<void> pairedTold() async {
    await noting;
    toldPaired = true;
  }

  /// The codes [pairPhone] gives, in order, a fresh one as each ends, from
  /// the server's letters: made-up ones.
  List<String> phoneCodes = const ['KTF4QX', 'M7TQ38', 'H2WZ9C'];

  /// How long a code pairs a phone.
  static const phoneCodeLasts = Duration(minutes: 5);

  /// The port the server's Wi-Fi listener answers on (SPEC §14).
  static const phonePort = 8744;

  /// The SHA-256 of the made-up certificate its Wi-Fi listener serves, in
  /// hex.
  static const phoneKey =
      '3f9ac21e7b04d5a8e61f2c93b8d047ae5c19f6b2a83d40e7c5b91f28d6a4e03b';

  /// What the server refuses to pair a phone with, while it's set.
  Refused? phonePairingRefusal;

  /// Each code the window ended before a phone paired with it, in order.
  final phoneCodesEnded = <String>[];

  /// Each name the machine was renamed to, in order.
  final machineRenames = <String>[];

  /// The pairing that shows, the code it gave last, and when that ends.
  StreamController<PhonePairing>? _phonePairing;
  String? _phoneCode;
  Timer? _phoneCodeEnds;
  var _phoneCodesGiven = 0;

  @override
  Stream<PhonePairing> pairPhone() {
    if (phonePairingRefusal case final refusal?) {
      return Stream.error(refusal);
    }
    late final StreamController<PhonePairing> pairing;
    void offer() {
      final code = phoneCodes[_phoneCodesGiven++ % phoneCodes.length];
      _phoneCode = code;
      pairing.add(
        PairingOffer(
          code: code,
          endsAt: _clock.now().add(phoneCodeLasts),
          port: phonePort,
          key: phoneKey,
        ),
      );
      _phoneCodeEnds = Timer(phoneCodeLasts, offer);
    }

    pairing = StreamController(
      onListen: offer,
      onCancel: () {
        if (!identical(_phonePairing, pairing)) return;
        _phoneCodeEnds?.cancel();
        if (_phoneCode case final code?) phoneCodesEnded.add(code);
        _phonePairing = null;
        _phoneCode = null;
      },
    );
    return (_phonePairing = pairing).stream;
  }

  /// A phone on [system] pairs with the code the pairing that shows gave
  /// last: it says so, and ends.
  void phonePairs({String? system = 'Android'}) {
    final pairing = _phonePairing;
    if (pairing == null) throw StateError('No pairing shows');
    _phoneCodeEnds?.cancel();
    _phonePairing = null;
    _phoneCode = null;
    pairing
      ..add(PhonePaired(system: system))
      ..close();
  }

  /// The phones paired with this PC, in the order they paired: none, unless
  /// a test pairs some ([pairs]).
  final phonesPaired = <PairedPhone>[];

  /// Told as [phonesPaired] changes.
  final _phonesMoved = StreamController<void>.broadcast(sync: true);

  /// Has [phones] paired from now on, told to what lists them.
  void pairs(List<PairedPhone> phones) {
    phonesPaired
      ..clear()
      ..addAll(phones);
    _phonesMoved.add(null);
  }

  @override
  Stream<List<PairedPhone>> pairedPhones() => Stream.multi((listener) {
    void tell() => listener.add([...phonesPaired]);
    final moved = _phonesMoved.stream.listen((_) => tell());
    listener.onCancel = moved.cancel;
    tell();
  });

  /// Each phone the desktop unpaired, by its id, in order.
  final phonesUnpaired = <int>[];

  @override
  Future<void> unpairPhone(int phone) async {
    if (pressRefusal case final refusal?) throw refusal;
    phonesUnpaired.add(phone);
    pairs([...phonesPaired.where((each) => each.id != phone)]);
  }

  /// How many times this phone asked to leave its PC ([leave]).
  var leaves = 0;

  /// What a phone's leaving waits for before its PC answers; none to answer
  /// at once.
  Future<void>? leaving;

  /// Why its PC doesn't unpair it as it leaves, [OutOfReach] or a [Refused],
  /// while it's set.
  Exception? leaveFails;

  @override
  Future<void> leave() async {
    leaves++;
    await leaving;
    if (leaveFails case final fails?) throw fails;
    pairedToken = null;
    pairing.value = AppPairing.unpaired;
  }

  /// Renames the machine, as the server does: its info tells the new name,
  /// or for an empty one its host's again.
  @override
  Future<void> renameMachine(String name) async {
    machineRenames.add(name);
    machine = machine.copyWith(name: name.isEmpty ? machine.host : name);
  }

  /// What the server runs, its build and its changes, which
  /// [serverChanges] gives; null for a server older than them.
  ServerChanges? serverRuns;

  /// How many times the app asked what the server runs.
  var serverAsked = 0;

  @override
  Future<ServerChanges> serverChanges() async {
    serverAsked++;
    final runs = serverRuns ?? (throw const ServerLacks('changes.list'));
    if (serverChangesWait.isNotEmpty) await serverChangesWait.removeAt(0);
    return runs;
  }

  /// What the next askings of what the server runs wait for, one each in
  /// turn, each answered as it was when asked; none once it's spent.
  final serverChangesWait = <Future<void>>[];

  /// The agents' answers handed to the server, the first first.
  final answersReported = <AnswerReport>[];

  /// What the server says came of the next reports, one each in turn:
  /// sent once it's spent.
  final answerOutcomes = <AnswerReported>[];

  /// What the next reports wait for, one each in turn, each answered once
  /// its own is done; none once it's spent.
  final answerWaits = <Future<void>>[];

  /// What the next report fails with, as a server out of reach or one that
  /// refuses it, in place of its outcome; none once it's taken.
  Object? answerFailure;

  @override
  Future<AnswerReported> reportAnswer(AnswerReport report, {String? sendId}) =>
      _once(sendId, () async {
        if (answerWaits.isNotEmpty) await answerWaits.removeAt(0);
        if (answerFailure case final failure?) {
          answerFailure = null;
          throw failure;
        }
        answersReported.add(report);
        return answerOutcomes.isEmpty
            ? AnswerReported.sent
            : answerOutcomes.removeAt(0);
      });

  /// The paused member of [to]'s team an @ in [text] names, if any.
  Chat? _pausedNamedIn(Chat to, String text) {
    for (final member in to.members) {
      final chat = _chats.where((each) => each.id == member.chat).firstOrNull;
      if (chat == null || !chat.toResume) continue;
      final at = RegExp('(^|\\W)@${RegExp.escape(member.name)}(?!\\w)');
      if (at.hasMatch(text)) return chat;
    }
    return null;
  }
}

/// The agents the fake's server describes, as the server's registry does
/// (S180, L238; A147): Claude with all it can do of what an agent may
/// lack but resets, its subscriptions tokens on plans (S383), and Codex
/// with resets and its lists, each with its own mark, the server's SVG, and
/// the marks its messages take before a skill, a command and a file
/// (S230).
abstract final class FakeAgents {
  static const claude = AgentDescriptor(
    kind: AgentKind.claude,
    name: 'Claude',
    program: 'Claude Code',
    mark: _claudeMark,
    can: {
      AgentCan.allowHook,
      AgentCan.questions,
      AgentCan.limitQuestion,
      AgentCan.subscriptions,
      AgentCan.warmCache,
      AgentCan.historyExpiry,
      AgentCan.queuePull,
      AgentCan.lists,
      AgentCan.switchSavesDefault,
      AgentCan.goals,
      AgentCan.loops,
    },
    compactsWhenIdle: true,
    skillMark: '/',
    commandMark: '/',
    fileMark: '@',
  );

  /// Codex's agent, as the server's registry describes it: its account's
  /// resets, its lists, its subscriptions, logins each in a home of its
  /// own (S572), whose sign-in prints its link and code at once (A449),
  /// and its switch saving a pick as your default.
  static const codex = AgentDescriptor(
    kind: AgentKind.codex,
    name: 'Codex',
    program: 'Codex',
    mark: _codexMark,
    can: {
      AgentCan.resets,
      AgentCan.lists,
      AgentCan.loginSubscriptions,
      AgentCan.switchSavesDefault,
    },
    skillMark: r'$',
    commandMark: '/',
  );

  /// Both, in the registry's order.
  static const all = Agents([claude, codex]);

  /// Antigravity's agent, as the server's registry describes it (S259),
  /// which the fake describes where it's given: its own dialog's Allow?
  /// and its lists, its own mark, the server's SVG, and `/` before a skill
  /// and a command.
  static const antigravity = AgentDescriptor(
    kind: AgentKind('antigravity'),
    name: 'Antigravity',
    program: 'Antigravity CLI',
    mark: _antigravityMark,
    can: {AgentCan.allowHook, AgentCan.lists},
    skillMark: '/',
    commandMark: '/',
  );

  /// Claude, Codex and Antigravity, in the registry's order.
  static const withAntigravity = Agents([claude, codex, antigravity]);

  /// Grok's agent, as the server's registry describes it (S318, S383),
  /// which the fake describes where it's given: its own dialog's Allow?,
  /// its subscriptions, login files on no plan, its sign-in asking how you
  /// sign in first (A449), and its lists, its own mark, the server's SVG,
  /// and `/`, `/` and `@` before a skill, a command and a file.
  static const grok = AgentDescriptor(
    kind: AgentKind('grok'),
    name: 'Grok',
    program: 'Grok Build',
    mark: _grokMark,
    can: {
      AgentCan.allowHook,
      AgentCan.loginSubscriptions,
      AgentCan.signInMenu,
      AgentCan.lists,
      AgentCan.switchSavesDefault,
      AgentCan.launchSavesDefault,
      AgentCan.goals,
      AgentCan.loops,
    },
    skillMark: '/',
    commandMark: '/',
    fileMark: '@',
  );

  /// Claude, Codex and Grok, in the registry's order.
  static const withGrok = Agents([claude, codex, grok]);

  /// The four agents the server's registry lists, in its order (A401):
  /// Claude, Codex, Antigravity and Grok.
  static const registry = Agents([claude, codex, antigravity, grok]);

  /// [registry]'s four as a PC with [here] alone has them, [signedOut] those
  /// of them whose login isn't in (A652).
  static Agents on({
    required Set<AgentKind> here,
    Set<AgentKind> signedOut = const {},
  }) => Agents([
    for (final agent in registry.all)
      AgentDescriptor(
        kind: agent.kind,
        name: agent.name,
        program: agent.program,
        mark: agent.mark,
        can: agent.can,
        goalsOn: agent.goalsOn,
        compactsWhenIdle: agent.compactsWhenIdle,
        skillMark: agent.skillMark,
        commandMark: agent.commandMark,
        fileMark: agent.fileMark,
        here: here.contains(agent.kind),
        signedIn: !signedOut.contains(agent.kind),
      ),
  ]);
}

/// Grok's own mark, LobeHub Icons' (MIT, © LobeHub), as the server's
/// registry sends it.
const _grokMark =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path '
    'fill-rule="evenodd" d="'
    'M9.27 15.29l7.978-5.897c.391-.29.95-.177 1.137.272.98 2.369.542 '
    '5.215-1.41 7.169-1.951 1.954-4.667 2.382-7.149 1.406l-2.711 1.257c3.889 '
    '2.661 8.611 2.003 11.562-.953 2.341-2.344 3.066-5.539 2.388-8.42l.006.007'
    'c-.983-4.232.242-5.924 2.75-9.383.06-.082.12-.164.179-.248l-3.301 '
    '3.305v-.01L9.267 15.292M7.623 16.723c-2.792-2.67-2.31-6.801.071-9.184 '
    '1.761-1.763 4.647-2.483 7.166-1.425l2.705-1.25a7.808 7.808 0 00-1.829-1'
    'A8.975 8.975 0 005.984 5.83c-2.533 2.536-3.33 6.436-1.962 9.764 1.022 '
    '2.487-.653 4.246-2.34 6.022-.599.63-1.199 1.259-1.682 1.925l7.62-6.815'
    '"/></svg>';

/// Antigravity's own mark, LobeHub Icons' (MIT, © LobeHub), as the server's
/// registry sends it.
const _antigravityMark =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path '
    'fill-rule="evenodd" d="'
    'M21.751 22.607c1.34 1.005 3.35.335 1.508-1.508C17.73 15.74 18.904 1 '
    '12.037 1 5.17 1 6.342 15.74.815 21.1c-2.01 2.009.167 2.511 1.507 1.506 '
    '5.192-3.517 4.857-9.714 9.715-9.714 4.857 0 4.522 6.197 9.714 9.715z'
    '"/></svg>';

/// Claude's own mark, as the server's registry sends it.
const _claudeMark =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="'
    'm4.7144 15.9555 4.7174-2.6471.079-.2307-.079-.1275h-.2307'
    'l-.7893-.0486-2.6956-.0729-2.3375-.0971-2.2646-.1214-.5707-.1215-.5343-.7042.0546-.3522.4797-.3218.686.0608 1.5179.1032 2.2767.1578 1.6514.0972 2.4468.255'
    'h.3886l.0546-.1579-.1336-.0971-.1032-.0972L6.973 9.8356'
    'l-2.55-1.6879-1.3356-.9714-.7225-.4918-.3643-.4614-.1578-1.0078.6557-.7225.8803.0607.2246.0607.8925.686 1.9064 1.4754 2.4893 1.8336.3643.3035.1457-.1032.0182-.0728-.164-.2733-1.3539-2.4467-1.445-2.4893-.6435-1.032-.17-.6194'
    'c-.0607-.255-.1032-.4674-.1032-.7285L6.287.1335 6.6997 0'
    'l.9957.1336.419.3642.6192 1.4147 1.0018 2.2282 1.5543 3.0296.4553.8985.2429.8318.091.255'
    'h.1579v-.1457'
    'l.1275-1.706.2368-2.0947.2307-2.6957.0789-.7589.3764-.9107.7468-.4918.5828.2793.4797.686-.0668.4433-.2853 1.8517-.5586 2.9021-.3643 1.9429'
    'h.2125'
    'l.2429-.2429.9835-1.3053 1.6514-2.0643.7286-.8196.85-.9046.5464-.4311'
    'h1.0321'
    'l.759 1.1293-.34 1.1657-1.0625 1.3478-.8804 1.1414-1.2628 1.7-.7893 1.36.0729.1093.1882-.0183 2.8535-.607 1.5421-.2794 1.8396-.3157.8318.3886.091.3946-.3278.8075-1.967.4857-2.3072.4614-3.4364.8136-.0425.0304.0486.0607 1.5482.1457.6618.0364'
    'h1.621'
    'l3.0175.2247.7892.522.4736.6376-.079.4857-1.2142.6193-1.6393-.3886-3.825-.9107-1.3113-.3279'
    'h-.1822v.1093'
    'l1.0929 1.0686 2.0035 1.8092 2.5075 2.3314.1275.5768-.3218.4554-.34-.0486-2.2039-1.6575-.85-.7468-1.9246-1.621'
    'h-.1275v.17'
    'l.4432.6496 2.3436 3.5214.1214 1.0807-.17.3521-.6071.2125-.6679-.1214-1.3721-1.9246'
    'L14.38 17.959'
    'l-1.1414-1.9428-.1397.079-.674 7.2552-.3156.3703-.7286.2793-.6071-.4614-.3218-.7468.3218-1.4753.3886-1.9246.3157-1.53.2853-1.9004.17-.6314-.0121-.0425-.1397.0182-1.4328 1.9672-2.1796 2.9446-1.7243 1.8456-.4128.164-.7164-.3704.0667-.6618.4008-.5889 2.386-3.0357 1.4389-1.882.929-1.0868-.0062-.1579'
    'h-.0546'
    'l-6.3385 4.1164-1.1293.1457-.4857-.4554.0608-.7467.2307-.2429 1.9064-1.3114'
    'Z'
    '"/></svg>';

/// OpenAI's own mark, Codex's, as the server's registry sends it.
const _codexMark =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="'
    'M22.2819 9.8211'
    'a5.9847 5.9847 0 0 0-.5157-4.9108 6.0462 6.0462 0 0 0-6.5098-2.9'
    'A6.0651 6.0651 0 0 0 4.9807 4.1818'
    'a5.9847 5.9847 0 0 0-3.9977 2.9 6.0462 6.0462 0 0 0 .7427 7.0966 5.98 5.98 0 0 0 .511 4.9107 6.051 6.051 0 0 0 6.5146 2.9001'
    'A5.9847 5.9847 0 0 0 13.2599 24'
    'a6.0557 6.0557 0 0 0 5.7718-4.2058 5.9894 5.9894 0 0 0 3.9977-2.9001 6.0557 6.0557 0 0 0-.7475-7.0729'
    'zm-9.022 12.6081a4.4755 4.4755 0 0 1-2.8764-1.0408'
    'l.1419-.0804 4.7783-2.7582a.7948.7948 0 0 0 .3927-.6813v-6.7369'
    'l2.02 1.1686a.071.071 0 0 1 .038.052v5.5826'
    'a4.504 4.504 0 0 1-4.4945 4.4944zm-9.6607-4.1254'
    'a4.4708 4.4708 0 0 1-.5346-3.0137l.142.0852 4.783 2.7582'
    'a.7712.7712 0 0 0 .7806 0l5.8428-3.3685v2.3324'
    'a.0804.0804 0 0 1-.0332.0615L9.74 19.9502'
    'a4.4992 4.4992 0 0 1-6.1408-1.6464zM2.3408 7.8956'
    'a4.485 4.485 0 0 1 2.3655-1.9728V11.6a.7664.7664 0 0 0 .3879.6765'
    'l5.8144 3.3543-2.0201 1.1685a.0757.0757 0 0 1-.071 0l-4.8303-2.7865'
    'A4.504 4.504 0 0 1 2.3408 7.872zm16.5963 3.8558'
    'L13.1038 8.364 15.1192 7.2a.0757.0757 0 0 1 .071 0l4.8303 2.7913'
    'a4.4944 4.4944 0 0 1-.6765 8.1042v-5.6772a.79.79 0 0 0-.407-.667z'
    'm2.0107-3.0231l-.142-.0852-4.7735-2.7818a.7759.7759 0 0 0-.7854 0'
    'L9.409 9.2297V6.8974a.0662.0662 0 0 1 .0284-.0615l4.8303-2.7866'
    'a4.4992 4.4992 0 0 1 6.6802 4.66zM8.3065 12.863l-2.02-1.1638'
    'a.0804.0804 0 0 1-.038-.0567V6.0742'
    'a4.4992 4.4992 0 0 1 7.3757-3.4537l-.142.0805L8.704 5.459'
    'a.7948.7948 0 0 0-.3927.6813zm1.0976-2.3654'
    'l2.602-1.4998 2.6069 1.4998v2.9994l-2.5974 1.4997-2.6067-1.4997Z'
    '"/></svg>';

/// What a fake's terminals keep, by [K]: an agent's by its chat, one of
/// yours by its address. Each terminal's screen, the size held, each size
/// a view told, what was typed, how many views watch it and how much they
/// drew; each open view's size; and what each watch hears.
class _TerminalMaps<K> {
  _TerminalMaps({
    required this.screens,
    required this.sizes,
    required this.viewSizes,
    required this.typed,
    required this.watching,
    required this.drawn,
  });

  final Map<K, String> screens;
  final Map<K, (int, int)> sizes;
  final Map<K, List<(int, int)>> viewSizes;
  final Map<K, List<int>> typed;
  final Map<K, int> watching;
  final Map<K, int> drawn;
  final open = <K, Map<Object, (int, int)>>{};
  final news = StreamController<(K, TerminalEvent)>.broadcast();
}

/// What a card or a list reads of a decision or a page before it's opened,
/// as the server's `RecordCards` and `HeldPage` cut each record for a stream
/// that names cards (S527, S1007; chat-open/p2 A), and what moved of one
/// since a stream told it: the fake's streams tell the app what the server's
/// tell it.
abstract final class FakeCards {
  /// [whole] as its card reads it: its row; its version's question, its
  /// options' ids, titles and marks, a check's context and code lines and
  /// its captures' names, its options' words blank and no commits; each
  /// entry of its thread with none of its words.
  static ChatDecision decision(ChatDecision whole) => ChatDecision(
    whole.decision,
    version(
      whole.view,
      kind: whole.decision.kind,
    ).copyWith(thread: [for (final entry in whole.view.thread) _cut(entry)]),
  );

  /// [whole], a decision of [kind]'s version, as its card reads it, with no
  /// thread ([decision]).
  static DecisionView version(
    DecisionView whole, {
    required DecisionKind kind,
  }) => DecisionView(
    version: whole.version,
    blocks: [
      for (final (index, block) in whole.blocks.indexed)
        // Its question, `q`, and a check's context, `ctx`, as they are.
        index == 0 || (index == 1 && kind == DecisionKind.check)
            ? block
            : DecisionBlock(
                id: block.id,
                title: block.title,
                recommended: block.recommended,
                address: block.address,
              ),
    ],
    code: whole.code,
    captures: whole.captures,
  );

  /// Whether [question]'s page counts it, on its card and in the lists it's
  /// in (S1007), its thread [thread]: while it's open, or holds words of yours
  /// its agent wasn't given, which may wait to be sent. Any other is read as
  /// it's opened.
  static bool counts(Decision question, List<DecisionEntry> thread) =>
      question.turn != null ||
      thread.any(
        (entry) =>
            (entry.kind == DecisionEntryKind.note ||
                entry.kind == DecisionEntryKind.answer) &&
            !question.given(entryNumberOf(entry.id)),
      );

  /// [whole] as its card reads it: its row, its questions, a review's head,
  /// and of its thread, with none of its words, when its latest version came
  /// and each thread that counts ([_threadsOf]), whole; neither its version
  /// nor its notes unread, which its pane reads.
  static ChatPageState page(ChatPageState whole) => ChatPageState(
    whole.page,
    view: switch (whole.view) {
      final view? => AgentPageView(
        page: view.page,
        version: 0,
        file: '',
        thread: _onCard(whole, view.thread),
      ),
      null => null,
    },
    questions: whole.questions,
    review: whole.review,
  );

  /// The entries of [thread], [whole]'s, on its card.
  static List<PageEntry> _onCard(ChatPageState whole, List<PageEntry> thread) {
    final threads = _threadsOf(whole);
    final version = thread.lastIndexWhere(
      (entry) => entry.kind == PageEntryKind.version,
    );
    return [
      for (final (index, entry) in thread.indexed)
        if (index == version || _isIn(threads, entry)) _cutPage(entry),
    ];
  }

  /// [whole]'s threads its card holds, by the notes that start them (S1007):
  /// those with words of yours its agent wasn't given; and, but for a review,
  /// whose card counts no more, those open.
  static Set<String> _threadsOf(ChatPageState whole) => {
    if (whole.view case final view?) ...{
      if (!whole.page.review)
        for (final note in view.notes)
          if (note.standing != Standing.settled) note.id,
      for (final entry in view.thread)
        if (entry.yours && entryNumberOf(entry.id) > whole.page.watchedUpTo)
          ?(entry.note ?? entry.id),
    },
  };

  /// Whether [entry] is in one of [threads].
  static bool _isIn(Set<String> threads, PageEntry entry) =>
      switch (entry.kind) {
        PageEntryKind.note ||
        PageEntryKind.agentNote ||
        PageEntryKind.finding => threads.contains(entry.note ?? entry.id),
        PageEntryKind.write ||
        PageEntryKind.reply ||
        PageEntryKind.draft ||
        PageEntryKind.discard ||
        PageEntryKind.posted ||
        PageEntryKind.resolve ||
        PageEntryKind.reopen => threads.contains(entry.note),
        PageEntryKind.version => entry.answers.any(threads.contains),
        _ => false,
      };

  /// What moved of decision [now] since [was], as the stream told it, as
  /// its card reads it; null when nothing did. A thread that isn't
  /// [was]'s with entries after it, as one an edit or a delete changed,
  /// can't be told as a move: [card] then, as a server tells it again.
  static ({ChatDecision? card, DecisionMove? move}) decisionMoved(
    ChatDecision was,
    ChatDecision now,
  ) {
    final after = _after(was.view.thread, now.view.thread);
    if (after == null) return (card: decision(now), move: null);
    final row = now.decision == was.decision ? null : now.decision;
    final version =
        now.view.version == was.view.version &&
            listEquals(now.view.captures, was.view.captures)
        ? null
        : FakeCards.version(now.view, kind: now.decision.kind);
    if (row == null && version == null && after.isEmpty) {
      return (card: null, move: null);
    }
    return (
      card: null,
      move: DecisionMove(
        now.decision.id,
        decision: row,
        version: version,
        entries: [for (final entry in after) _cut(entry)],
      ),
    );
  }

  /// What moved of page [now] since [was], as [decisionMoved] of a
  /// decision: of its thread, a version and what's in the threads its card
  /// held or holds. [card] again, too, for one where a thread its card didn't
  /// hold counts again, as your words in a settled one make it (S1007).
  static ({ChatPageState? card, PageMove? move}) pageMoved(
    ChatPageState was,
    ChatPageState now,
  ) {
    final before = was.view?.thread ?? const <PageEntry>[];
    final after = _after(before, now.view?.thread ?? const []);
    final told = _threadsOf(was);
    final threads = _threadsOf(now);
    final came = threads.difference(told);
    if (after == null || before.any((entry) => came.contains(entry.id))) {
      return (card: page(now), move: null);
    }
    final shown = {...told, ...threads};
    final entries = [
      for (final entry in after)
        if (entry.kind == PageEntryKind.version || _isIn(shown, entry))
          _cutPage(entry),
    ];
    final row = now.page == was.page ? null : now.page;
    final questions = listEquals(now.questions, was.questions)
        ? null
        : now.questions;
    final review = identical(now.review, was.review) ? null : now.review;
    if (row == null && questions == null && review == null && entries.isEmpty) {
      return (card: null, move: null);
    }
    return (
      card: null,
      move: PageMove(
        now.page.id,
        page: row,
        entries: entries,
        questions: questions,
        review: review,
      ),
    );
  }

  /// The entries of [now] after [was]'s, when [now] is [was] with entries
  /// after it, the very ones; null when it isn't.
  static List<T>? _after<T>(List<T> was, List<T> now) {
    if (now.length < was.length) return null;
    for (var at = 0; at < was.length; at++) {
      if (!identical(now[at], was[at])) return null;
    }
    return now.sublist(was.length);
  }

  /// [whole] with none of its words: its kind, id, time and what it points
  /// at.
  static DecisionEntry _cut(DecisionEntry whole) => DecisionEntry(
    id: whole.id,
    kind: whole.kind,
    at: whole.at,
    pin: whole.pin,
    path: whole.path,
    address: whole.address,
    pageVersion: whole.pageVersion,
    version: whole.version,
    options: whole.options,
    block: whole.block,
    commits: whole.commits,
    deletes: whole.deletes,
    edits: whole.edits,
    sendId: whole.sendId,
    editsTaken: whole.editsTaken,
  );

  /// [whole] with none of its words, as [_cut] a decision's; blank for one
  /// with no words and no picture, as the server tells it (S304).
  static PageEntry _cutPage(PageEntry whole) => PageEntry(
    kind: whole.kind,
    at: whole.at,
    id: whole.id,
    note: whole.note,
    words: switch (whole) {
      PageEntry(words: '', images: []) => '',
      _ => null,
    },
    version: whole.version,
    path: whole.path,
    address: whole.address,
    answers: whole.answers,
    opened: whole.opened,
    upTo: whole.upTo,
    deletes: whole.deletes,
    edits: whole.edits,
    byYou: whole.byYou,
    fromChat: whole.fromChat,
    toChat: whole.toChat,
    by: whole.by,
    round: whole.round,
    byChat: whole.byChat,
    asksDraft: whole.asksDraft,
    github: whole.github,
    url: whole.url,
    sent: whole.sent,
    yourWord: whole.yourWord,
    sendId: whole.sendId,
    editsTaken: whole.editsTaken,
  );
}

/// A message of yours waiting in an agent's own queue, behind its turn: in
/// its chat, or in one of its chat's [thread]s.
typedef FakeQueued = ({ChatThreadId? thread, YourMessage message});

/// A chat's session as the fake holds it, whole (A399; SPEC §19, *Start
/// fresh*): whatever changes as its agent starts, stops or answers. That
/// is every field of the chat's row that [on] takes from it, its agent's
/// terminal ([agentId]) and the Allow? it waits on among them; the
/// messages of yours waiting in its agent's own queue, [queue]; what its
/// terminal shows, [screen], at the size hc holds it at, [size]; the goal
/// and loop its agent stands with, [goal]; the run of Ruddr's tries on a
/// lost connection still going, [lostRun]; and, once it left, where its
/// transcript ends in the chat's thread, [until], the next one's starting
/// there. What a demo runs in it, its terminal's shell and the turn its
/// agent is at with its timer, goes with it ([FakeBackend.sessionLeft]).
///
/// The rest of the row is the chat's own, whatever session it holds: its
/// name, project, folder, face and kind, its team, its role and picks, its
/// place in the list (pinned, archived, read, news, written to), its
/// threads, its artifacts and its subscription's pick. So are what the
/// server holds for it until an agent is up, the messages it holds (SPEC
/// §21), and your terminals, drafts, notes and pages.
@immutable
class FakeSession {
  /// [row]'s session as it stands, with what else is its own, its
  /// transcript ending at [until] as it leaves.
  const FakeSession.of(
    Chat row, {
    this.queue = const [],
    this.screen,
    this.size,
    this.goal,
    this.lostRun,
    this.until,
  }) : _row = row;

  /// A session started fresh at [at] for [chat]'s agent, in a terminal of
  /// its own, [agentId]: at rest, waiting on no Allow?, running nothing,
  /// not paused, with no message queued, its context empty and its line
  /// saying so. Its launch runs on the subscription and the version
  /// [chat]'s did.
  FakeSession.fresh(Chat chat, {required String agentId, required DateTime at})
    : _row = Chat(
        id: chat.id,
        name: '',
        project: '',
        subscription: chat.subscription,
        agentVersion: chat.agentVersion,
        agentId: agentId,
        hadTerminal: true,
        latest: 'Started fresh',
        latestAt: at,
        context: const AgentContext(tokens: 0),
        sessionSince: at,
      ),
      queue = const [],
      screen = null,
      size = null,
      goal = null,
      lostRun = null,
      until = null;

  /// The row it was read from, whose session's fields are its own.
  final Chat _row;

  final List<FakeQueued> queue;
  final String? screen;
  final (int, int)? size;
  final ({ChatGoal? goal, ChatLoop? loop})? goal;
  final LostConnection? lostRun;
  final int? until;

  /// Its agent's terminal; none while it's paused or gone.
  String? get agentId => _row.agentId;

  /// [chat] with this session in its place: the chat's own fields as
  /// [chat] holds them, the session's as this does; [stopped], as Undo puts
  /// back a session whose turn Start fresh ended, at rest, running nothing,
  /// what else it was, its Allow? and its pause among it, as it was.
  Chat on(Chat chat, {bool stopped = false}) {
    final session = _row;
    // A turn under way as it left stays so, unless it comes back stopped.
    final atWork = !stopped;
    return Chat(
      // The chat's own.
      id: chat.id,
      name: chat.name,
      titled: chat.titled,
      project: chat.project,
      projectId: chat.projectId,
      palette: chat.palette,
      seed: chat.seed,
      folder: chat.folder,
      kind: chat.kind,
      coordinator: chat.coordinator,
      memberName: chat.memberName,
      members: chat.members,
      autoCompact: chat.autoCompact,
      createdAt: chat.createdAt,
      seenAt: chat.seenAt,
      answeredAt: chat.answeredAt,
      newsAt: chat.newsAt,
      forYouAt: chat.forYouAt,
      wroteAt: chat.wroteAt,
      role: chat.role,
      runsOn: chat.runsOn,
      pick: chat.pick,
      takesRole: chat.takesRole,
      nextAgent: chat.nextAgent,
      pickStep: chat.pickStep,
      newsThread: chat.newsThread,
      answeredThreads: chat.answeredThreads,
      archivedAt: chat.archivedAt,
      handsOver: chat.handsOver,
      hasArtifacts: chat.hasArtifacts,
      hasThreads: chat.hasThreads,
      threadsWaiting: chat.threadsWaiting,
      hasRoutines: chat.hasRoutines,
      subscriptionPick: chat.subscriptionPick,
      pinnedAt: chat.pinnedAt,
      sendId: chat.sendId,
      // The session's.
      state: atWork || session.state != AgentState.working
          ? session.state
          : AgentState.idle,
      approvals: session.approvals,
      latest: session.latest,
      latestWrittenAt: session.latestWrittenAt,
      line: session.line,
      latestAt: session.latestAt,
      running: atWork && session.running,
      command: atWork ? session.command : null,
      commandSince: atWork ? session.commandSince : null,
      commandCode: atWork ? session.commandCode : null,
      background: atWork ? session.background : BackgroundRuns.none,
      agentId: session.agentId,
      hadTerminal: session.hadTerminal,
      stop: session.stop,
      stoppedAt: session.stoppedAt,
      word: session.word,
      status: atWork ? session.status : null,
      since: session.since,
      step: atWork ? session.step : null,
      attention: session.attention,
      stopForward: session.stopForward,
      context: session.context,
      turnEndedAt: session.turnEndedAt,
      turnOverAt: session.turnOverAt,
      cacheWarmUntil: session.cacheWarmUntil,
      compactsAt: session.compactsAt,
      pausedAt: session.pausedAt,
      pausing: session.pausing,
      compactingSince: atWork ? session.compactingSince : null,
      resuming: session.resuming,
      inPauseAll: session.inPauseAll,
      sessionSince: session.sessionSince,
      machineAtWork: atWork ? session.machineAtWork : null,
      machineTurnOpen: atWork ? session.machineTurnOpen : null,
      machineWaitsOnYou: atWork ? session.machineWaitsOnYou : null,
      turnSince: atWork ? session.turnSince : null,
      startingSince: atWork ? session.startingSince : null,
      startLimit: session.startLimit,
      comingIn: session.comingIn,
      interruption: session.interruption,
      agentVersion: session.agentVersion,
      subscription: session.subscription,
    );
  }
}

/// A search of every chat's messages for [words] a window asked for, which
/// the test has find what it says.
class FakeMessagesFind {
  FakeMessagesFind._(this.words, this._told);

  final String words;
  final StreamController<MessagesFound> _told;

  /// It found [chats], all of them once [done].
  void finds(List<MessagesIn> chats, {bool done = false}) {
    _told.add(MessagesFound(chats: chats, done: done));
    if (done) unawaited(_told.close());
  }

  /// It failed with [error].
  void fails(Object error) {
    _told.addError(error);
    unawaited(_told.close());
  }
}

/// A search of [chat] for [words] a window asked for, which the test has
/// find what it says.
class FakeFind {
  FakeFind._(this.chat, this.run, this.words, this._told);

  final ChatId chat;

  /// The subagent whose run it looks in; null for the chat.
  final String? run;
  final String words;
  final StreamController<ChatFound> _told;

  /// It found [found], or read as far back as that says.
  void finds(ChatFound found) {
    _told.add(found);
    if (found.done) unawaited(_told.close());
  }

  /// The server ends it before its last word, as another Find of this
  /// device's takes its place.
  void ends() => unawaited(_told.close());

  /// It failed with [error].
  void fails(Object error) {
    _told.addError(error);
    unawaited(_told.close());
  }
}

/// The revision a note's title and its words were each last written at, when,
/// and by which write of a device's.
typedef _NoteClock = ({BoxClock title, BoxClock words});
