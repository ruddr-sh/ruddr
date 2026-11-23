import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:hc_client/hc_client.dart';
import 'package:meta/meta.dart';
import 'package:serverpod/serverpod.dart';

import '../approvals/pending_approvals.dart';
import '../chats/chat_images.dart';
import '../generated/protocol.dart';
import '../projects/repositories.dart';
import '../roles/roles.dart';
import '../team/tokens.dart';
import '../transcripts/adapter.dart'
    show leadingImagePlaceholders, skillsNote, withImageMarks;
import '../transcripts/chat_links.dart' show linkKey;
import '../transcripts/launch_reads.dart';
import '../transcripts/thread_routing.dart'
    show ThreadIndex, markedWithThread, untagged;
import 'agent_machine.dart' show Asker, Cause;
import 'agent_rows.dart';
import 'agent_views.dart';
import 'codex_skills.dart';
import 'launch_recipe.dart';
import 'left_out.dart';
import 'live_terminal.dart';
import 'model_lists.dart';
import 'outside_sessions.dart';
import 'owner_voice.dart';
import 'queue_pulls.dart' show claudeBox;
import 'screen_keys.dart';

/// An item that only the live tail brings, for the watchers of [chatId]
/// (SPEC §12.3): an information line, its id starting with `live:`, as a
/// session coming in that waits to stop where it runs, or didn't come in
/// (§8.5), or a second agent on a chat's session, stopped; or a message
/// held for its agent (§21).
typedef LiveLine = ({int chatId, ChatItem line});

/// Runs [action] with a database session, and closes it if it opened one.
typedef WithSession =
    Future<T> Function<T>(Future<T> Function(Session session) action);

/// A chat's row as it changed ([AgentService.chatChanges]), or, [gone],
/// its last row as it was deleted (S161).
final class ChatChange {
  const ChatChange(this.chat, {this.gone = false});

  final Chat chat;

  /// Whether the chat was deleted: it's no longer in [AgentService.chats].
  final bool gone;
}

/// The chats' agents (SPEC §5.3, §8, §9.6): launch, send, interrupt and stop
/// through hc, the chat rows, and the fleet as the apps see it.
///
/// The fleet is the gateway's mirror, less the terminals whose
/// `ruddr.chat` names no chat row: those are logged and left alone.
final class AgentService {
  AgentService({
    required this.gateway,
    required this.hooksDirectory,
    required this.withSession,
    this.attentionAfter = const Duration(seconds: 20),
    this.stopWait = const Duration(seconds: 10),
    this.firstTaskRetry = const Duration(milliseconds: 250),
    this.settleAfter = const Duration(seconds: 10),
    this.pasteHold = const Duration(seconds: 10),
    this.pasteEvery = const Duration(milliseconds: 250),
    this.enterAgainEvery = const Duration(seconds: 1),
    this.runTimeout = const Duration(seconds: 60),
    this.dialogAfter = defaultDialogAfter,
    this.movedPastAfter = defaultMovedPastAfter,
    this.outside,
    this.sessionPoll = const Duration(milliseconds: 500),
    this.loadWait = const Duration(seconds: 60),
    this.roles,
    this.projectOf,
    this.projectHeld,
    this.projectFolder,
    this.images,
    this.models,
    String? home,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : home = home ?? Platform.environment['HOME'],
       _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  final HcGateway gateway;

  /// The hook scripts' folder, an absolute path (SPEC §8.4).
  final String hooksDirectory;

  /// With no status this long after launch, an agent has stopped (§8.3).
  final Duration attentionAfter;

  /// How long Stop waits for the program to end before removing it.
  final Duration stopWait;

  /// How soon a held message, a launch's first task among them, is typed
  /// again while hc says the launch is still starting, until
  /// [attentionAfter] has passed (§8.3).
  final Duration firstTaskRetry;

  /// How long after the server or its connection came back a message left
  /// going is settled, its agent idle (§21): hc types within 3 s of quiet.
  final Duration settleAfter;

  /// How long a message of yours with images holds its Claude agent's lane
  /// at most, until its line or its enqueue is in the transcript (L103):
  /// Claude Code 2.1.323 loses the Enter of one whose image is big while
  /// it pastes it, 3.4 to 5.4 s, and keeps it in its box, where what's
  /// typed next would join it (docs/probes/l103-probe.txt).
  final Duration pasteHold;

  /// How often Claude's screen is read while a message holds the lane
  /// ([pasteHold]), for its box still holding it.
  final Duration pasteEvery;

  /// The least time between two Enters pressed again for a message whose
  /// box still holds it ([pasteHold]).
  final Duration enterAgainEvery;

  /// How long a launch waits for hc's answer to `terminal.run`.
  final Duration runTimeout;

  /// How long hc must report Claude blocked on a permission with no ask
  /// before the fleet shows its own dialog (§10, [dialogFrom]).
  final Duration dialogAfter;

  /// How long an agent must have been out of `blocked`, with no ack, for
  /// an ask to be one it moved past (§10, [askMovedPast]).
  final Duration movedPastAfter;

  /// The server's home, which a leading `~` in a launch's folder names.
  final String? home;

  /// The sessions that ran outside the app, which can come in (§8.5); none
  /// without it.
  final OutsideSessions? outside;

  /// How often a session coming in is looked at while it runs outside.
  final Duration sessionPoll;

  /// How long a session coming in waits for its agent to load it (§8.5,
  /// In only once loaded): longer is a resume that failed. Within the
  /// two minutes the bring-in's callers wait (`bring_in.dart`, `ruddr agent
  /// start --session`).
  final Duration loadWait;

  /// The roles a launch can start in (§19); none without them.
  final Roles? roles;

  /// The project of a chat in a folder (§19, ProjectService.projectFor),
  /// made when none holds it; no chat has one without it.
  final Future<int> Function(String cwd)? projectOf;

  /// The project that holds a folder, as [projectOf] finds it but never
  /// made: null when none does yet (ProjectService.projectHolding).
  final Future<int?> Function(String cwd)? projectHeld;

  /// A project's folder, where its own roles and team templates are (S101;
  /// ProjectService.folderOf): with it, a launch's role is its project's
  /// own when it has one; without it, yours alone.
  final Future<String?> Function(int projectId)? projectFolder;

  /// Your messages' images, each chat's in its folder (S72); a message
  /// with images is refused without them.
  final ChatImages? images;

  /// The chats' threads (S94; ThreadService), set once they start: a
  /// message of yours held for its agent shows in the thread it is tagged
  /// with. None until then.
  ThreadIndex? threads;

  /// The models and efforts a chat's agent can be picked to run on (S85),
  /// and the names its models go by; no pick without them.
  final ModelLists? models;

  /// Opens the database sessions for the chat rows.
  final WithSession withSession;
  final DateTime Function() _now;
  final void Function(String message) _log;

  /// Every write of a chat's state columns, with its record (S167).
  late final _rows = AgentRows(_now, _log);
  final _random = Random();
  final _secure = Random.secure();
  final _chats = <int, Chat>{};
  final _views = <String, AgentView>{};
  final _fleet = StreamController<FleetEvent>.broadcast(sync: true);
  final _readiness = <String, Timer>{};
  final _dialogs = <String, ({DateTime at, Timer timer})>{};
  final _strangers = <String>{};

  /// The chats whose launch waits for hc's answer, or a session coming in
  /// for its agent to load it.
  final _launching = <int>{};

  /// The chats bringing a session in whose agent hc runs and has yet to
  /// load it (§8.5, In only once loaded): out of the fleet until it has,
  /// so a resume that fails shows nothing, its end ending nothing.
  final _loading = <int>{};

  /// The chats whose launch lost hc's answer, each waiting for its
  /// terminal until its timer ends it (§12.3).
  final _unclaimed = <int, Timer>{};

  /// The chats whose terminal's address is being written to their row.
  final _adopting = <int>{};

  /// Each chat row as it changes outside the fleet: kept by a launch hc
  /// lost the answer to, given its terminal, or ended; and each chat
  /// deleted, as gone (S161).
  final _chatChanges = StreamController<ChatChange>.broadcast(sync: true);

  /// Each chat's messages waiting for its agent (§6, §21), oldest first, as
  /// their rows keep them: a new chat's first message, typed once its
  /// agent is ready (§8.3), and what came for a paused agent, typed once
  /// the resumed one is, alike. They stay with a chat a lost launch kept until its terminal joins
  /// it and is ready, and with a paused chat; a chat that ends drops them.
  final _held = <int, List<HeldMessage>>{};

  /// The chats whose held messages are going in now.
  final _typingHeld = <int>{};

  /// The place the next message the server receives takes (§21,
  /// HeldMessage.seq): after every one kept, from the database's on.
  var _nextSeq = 0;

  /// When hc's answer to a chat's held message was last lost.
  final _lostAt = <int, DateTime>{};

  /// Each chat's settling of its messages still going.
  final _settles = <int, Timer>{};

  /// When the server, or its connection to hc, last came back: hc's
  /// latest snapshot.
  var _cameBackAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Each held message's id once it went in or was dropped, by chat.
  final _heldGone = StreamController<({int chatId, String id})>.broadcast(
    sync: true,
  );

  /// Each chat's pauses (§21), oldest first: its lines, and its members'
  /// in a coordinator's chat.
  final _pauses = <int, List<ChatPause>>{};

  /// Each chat's Start freshes (S101), oldest first: its lines, its
  /// members' in a coordinator's chat, and the watch's lines its
  /// coordinator is owed.
  final _freshes = <int, List<ChatFresh>>{};

  /// The coordinators owed a watch line of a member's Start fresh (S101),
  /// as it comes.
  final _freshOwed = StreamController<int>.broadcast(sync: true);

  /// Each line of the server's records that left its chat, as Undo takes a
  /// Start fresh's away (S101): the chat that showed it, and its id.
  final _linesGone = StreamController<({int chatId, String id})>.broadcast(
    sync: true,
  );

  /// Each chat's picks that applied or were refused (S85), oldest first:
  /// its lines.
  final _picks = <int, List<ChatPick>>{};

  /// Each chat's resume while it runs: a second one shares it.
  final _resumes = <int, Future<AgentView>>{};

  /// The coordinator chats whose team is pausing (§21).
  final _teamsPausing = <int>{};

  /// The chats an @ named, pausing, beside the one its message waits for:
  /// each resumes once paused (§21).
  final _wakeOnPause = <int>{};

  /// Reads a page of chat `chatId`'s transcripts, as TranscriptService.page
  /// does: its newest, or the one before the cursor `before`. A settle
  /// matches what was left going or typed against them (§21), as far back
  /// as it needs. Set once the transcripts are read; without it, only the
  /// live tail matches.
  Future<ChatPage> Function(int chatId, {String? before})? readTranscript;

  /// The model, effort and permission mode chat `chatId`'s transcript
  /// names its agent last ran with (§8.5, S48): read at each handover, and
  /// for a chat paused before the chat kept its launch's; without it, the
  /// labels alone are read, and such a chat resumes on your defaults.
  Future<LaunchChoices> Function(int chatId)? launchInTranscript;

  /// Forgets chat `chatId`'s transcript of `session`, as Undo takes a
  /// fresh session's away (S101; TranscriptService.forgetSession). Set
  /// once the transcripts are read; without it, its row stays.
  Future<void> Function(int chatId, String session)? forgetTranscript;

  /// The skills a Codex agent is taught (S45), read from the hooks' folder:
  /// in a new session's developer instructions, else typed in once its
  /// agent is ready. Set once read; without it, a Codex agent gets none.
  CodexSkills? codexSkills;

  /// The chats whose skills go into their agent typed, until hc answers.
  final _teaching = <int>{};

  /// The chats whose agent was ready again while their skills went in.
  final _readyWhileTaught = <int>{};

  /// The chats in a role whose owed skills wait on what their role says of
  /// a fresh start (S125), and those ready again meanwhile.
  final _askingRole = <int>{};
  final _readyWhileAsked = <int>{};

  /// The chats whose role starts them fresh for the skills they lack
  /// (S125), at their idle moment ([waitsForFresh]): told nothing until
  /// then.
  final _freshForSkills = <int>{};
  final _freshesOwed = StreamController<int>.broadcast();

  /// Whether something compacts the Codex launches that took a role
  /// (S133; [followRoleCompactions]): only then does what comes for
  /// their agents wait for it.
  var _roleCompactionsFollowed = false;

  /// Each agent's newest pull of its queue (S57), by agent id: its end,
  /// which what the server types into the agent after it waits for.
  final _pulls = <String, Future<void>>{};

  /// Each agent's newest message of yours with images going in (L103), by
  /// agent id: its end, once its transcript holds it or [pasteHold] has
  /// passed, which what the server types into the agent after it waits
  /// for.
  final _pastes = <String, Future<void>>{};

  /// The messages of yours with images going in, by chat id, until their
  /// transcript holds them ([pasteHold]).
  final _goingIn = <int, List<_GoingIn>>{};

  /// By chat id, the words and images of each such message its enqueue let
  /// go, by its queued item's id, oldest first, while Claude still has it:
  /// until its dequeued line comes, which then takes no other
  /// ([_goingHolds]), or it leaves Claude's queue with no line to come
  /// ([queueLeft]).
  final _goneQueued = <int, Map<String, String>>{};

  /// How many of chat [chatId]'s messages this server keeps waiting for
  /// their dequeued line ([_goneQueued]).
  @visibleForTesting
  int dueLinesOf(int chatId) => _goneQueued[chatId]?.length ?? 0;

  /// By chat id, the lines of yours read while such a message goes in or
  /// one is due its dequeued line, each counted once ([_goingHolds]).
  final _goingRead = <int, Set<String>>{};

  /// What went to hc for each agent, by agent id, until hc answers it.
  final _sentUnanswered = <String, Set<Future<void>>>{};
  final _liveLines = StreamController<LiveLine>.broadcast(sync: true);
  final _lanesAnswered = StreamController<String>.broadcast(sync: true);
  final _readyChats = StreamController<int>.broadcast(sync: true);

  /// Each chat as a message of yours goes in ([yoursIn]).
  final _yoursIn = StreamController<int>.broadcast(sync: true);

  /// Counts the live lines, so each line's id is its own even when the
  /// clock steps back.
  var _liveSequence = 0;

  /// The sessions coming in whose chat row isn't written yet: from then on
  /// the row holds each, on disk (§8.5).
  final _bringing = <String>{};

  /// The line each chat coming in shows while its session stops outside.
  final _waiting = <int, ChatItem>{};

  /// Each chat's end while it is written to its row.
  final _endWrites = <int, Future<void>>{};

  /// Each ended chat's pause at its end while it is written, for yours
  /// that wakes it (S111), and whether it paused.
  final _endPauses = <int, Future<bool>>{};

  /// The handle of each chat secret's tokens, as worked out.
  final _handles = <String, String>{};

  /// Each chat's renames, written one at a time in the order they came.
  final _renames = <int, Future<void>>{};

  /// Each chat's seens (S82), written one at a time in the order they came.
  final _seens = <int, Future<void>>{};

  /// Each chat's links removed from its Pages (S103), written one at a
  /// time in the order they came.
  final _linkRemovals = <int, Future<void>>{};

  /// Each chat's reads of its answers to you (S82), and its news (S89),
  /// written one at a time in the order they came.
  final _answerReads = <int, Future<void>>{};

  /// The waits of sessions coming in (S100), which [close] wakes and lets
  /// end, so none ends its chat as the server stops.
  final _comingWaits = <Future<void>>{};

  /// Completes as the server stops: a wait's look every [sessionPoll]
  /// comes at once then.
  final _stopping = Completer<void>();

  /// What each chat's reads of its answers asked for so far, the latest of
  /// each, and whether its news moved since its last write: a write takes
  /// all that came before it ran, so a run of turns read at once, as a
  /// transcript's first read, writes once or twice.
  final _answersAsked =
      <int, ({DateTime? readTo, DateTime? answeredAt, bool news})>{};

  /// Each chat's idle-rule switches, written one at a time in the order
  /// they came.
  final _autoCompacts = <int, Future<void>>{};

  /// Each chat's interruption writes (S146), one at a time in the order
  /// they came.
  final _interruptions = <int, Future<void>>{};

  /// Each chat's draft writes and clears, and its stages, bring backs and
  /// discards (S118), stored one at a time in the order they came (§6).
  final _draftWrites = <int, Future<void>>{};

  /// Each draft a change of a chat's box stored, with its chat (§6).
  final _draftChanges =
      StreamController<({int chatId, ChatDraft draft})>.broadcast(sync: true);

  /// How many of what the server typed into each agent hc hasn't answered
  /// yet, by hc address (SPEC §22, One way in).
  final _unanswered = <String, int>{};

  /// When the server typed into each agent what may start its turn and hc
  /// hasn't refused, by hc address, oldest first: each typing its own
  /// record, so a refusal takes out only its own.
  final _typings = <String, List<_Typing>>{};

  /// Each terminal's session as this server first saw it report it, and
  /// in what order: which of two had a session first (§8.5).
  final _sessionSeen = <String, ({String session, int at, int seq})>{};
  var _sessionSeq = 0;

  /// The second agents on a chat or session stopped (§8.5): each stays
  /// stopped, one kill and one line, until its terminal is gone.
  final _stoppingSeconds = <String>{};

  /// The chat rows [start] reads, which the server can serve before:
  /// [loaded] waits for them.
  final _loaded = Completer<void>()..future.ignore();
  var _isLoaded = false;
  var _closed = false;
  StreamSubscription<HcChange>? _changes;

  /// Completes once [start] has read the chat rows: until then [chat] and
  /// [chats] know none of them, as while the server starts. Fails with the
  /// read's error, or as `unavailable` when the service closes first.
  Future<void> get loaded => _loaded.future;

  /// Whether [start] has read the chat rows.
  bool get isLoaded => _isLoaded;

  /// Loads the chat rows and starts following hc.
  ///
  /// A row from before the tokens' secrets gets one, written before anything
  /// launches, so that every launch's token holds on disk before its agent
  /// can call (§20).
  Future<void> start() async {
    final List<Chat> chats;
    try {
      // A deleted chat's row is its id's alone (S101): never read. A row
      // from before its record gets the one its columns make (S167).
      final rows = await withSession(
        (session) async => _rows.fill(
          session,
          await Chat.db.find(session, where: (t) => t.deletedAt.equals(null)),
        ),
      );
      final secretless = [
        for (final chat in rows)
          if (chat.tokenSecret == null)
            chat.copyWith(tokenSecret: newTokenSecret(_secure)),
      ];
      if (secretless.isNotEmpty) {
        await withSession((session) async {
          await Chat.db.update(
            session,
            secretless,
            columns: (t) => [t.tokenSecret],
          );
        });
      }
      // A secretless row's own after it, with its secret.
      chats = [...rows, ...secretless];
      final held = await withSession(
        // In the order they came: a message takes its place before its
        // insert lands.
        (session) =>
            HeldMessage.db.find(session, orderByList: (t) => [t.seq, t.id]),
      );
      for (final message in held) {
        (_held[message.chatId] ??= []).add(message);
        if (message.seq >= _nextSeq) _nextSeq = message.seq + 1;
      }
      final pauses = await withSession(
        (session) => ChatPause.db.find(session, orderBy: (t) => t.id),
      );
      for (final pause in pauses) {
        (_pauses[pause.chatId] ??= []).add(pause);
      }
      final freshes = await withSession(
        (session) => ChatFresh.db.find(session, orderBy: (t) => t.id),
      );
      for (final fresh in freshes) {
        (_freshes[fresh.chatId] ??= []).add(fresh);
      }
      final picks = await withSession(
        (session) => ChatPick.db.find(session, orderBy: (t) => t.id),
      );
      for (final pick in picks) {
        (_picks[pick.chatId] ??= []).add(pick);
      }
    } on Object catch (error, stack) {
      if (!_loaded.isCompleted) _loaded.completeError(error, stack);
      rethrow;
    }
    for (final chat in chats) {
      // Its record stays on disk, where each write reads it (AgentRows):
      // what's kept here is its projection, the columns.
      _chats[chat.id!] = chat.copyWith(agentRecord: null);
    }
    await _keepPauseRecords();
    await _giveProjects();
    _isLoaded = true;
    if (!_loaded.isCompleted) _loaded.complete();
    // Closed while it read: nothing more starts.
    if (_closed) return;
    _changes = gateway.changes.listen(_onChange);
    gateway.start();
  }

  /// Writes the record of each pause a failed write left without one, so
  /// its line shows (§21): a paused chat's pause is recorded once.
  Future<void> _keepPauseRecords() async {
    for (final chat in _chats.values) {
      final pausedAt = chat.pausedAt;
      // A relaunch records no pause (§8.6).
      if (pausedAt == null || chat.relaunching) continue;
      final kept =
          _pauses[chat.id]?.any((p) => p.pausedAt.isAtSameMomentAs(pausedAt)) ??
          false;
      if (kept) continue;
      try {
        final pause = await withSession(
          (db) => ChatPause.db.insertRow(
            db,
            ChatPause(chatId: chat.id!, pausedAt: pausedAt),
          ),
        );
        (_pauses[chat.id!] ??= []).add(pause);
        _log('recorded chat ${chat.id}\'s pause, which a write had lost');
      } on Object catch (error) {
        _log('could not record chat ${chat.id}\'s pause: $error');
      }
    }
  }

  /// Gives each chat from before projects its own (§19): a member its
  /// coordinator's, any other its folder's. One that can't be given one is
  /// logged, and stays without.
  Future<void> _giveProjects() async {
    final without = [
      for (final chat in _chats.values)
        if (chat.projectId == null) chat,
    ]..sort((a, b) => _memberRank(a).compareTo(_memberRank(b)));
    for (final chat in without) {
      final projectId = await _projectFor(chat.cwd, chat.coordinatorChatId);
      if (projectId == null) continue;
      try {
        await withSession(
          (db) => Chat.db.updateRow(
            db,
            chat.copyWith(projectId: projectId),
            columns: (t) => [t.projectId],
          ),
        );
      } on Object catch (error) {
        _log('could not give chat ${chat.id} its project: $error');
        continue;
      }
      _chats[chat.id!] = _chats[chat.id!]!.copyWith(projectId: projectId);
    }
  }

  /// Coordinators and chats with no team first, then members.
  static int _memberRank(Chat chat) => chat.coordinatorChatId == null ? 0 : 1;

  /// The project of a chat in [cwd]: its coordinator's for a member of
  /// [coordinatorChatId]'s team, else its folder's; null with no projects,
  /// or when it can't be found, which is logged.
  Future<int?> _projectFor(String cwd, int? coordinatorChatId) async {
    if (coordinatorChatId != null) return _chats[coordinatorChatId]?.projectId;
    final projectOf = this.projectOf;
    if (projectOf == null) return null;
    try {
      return await projectOf(cwd);
    } on Object catch (error) {
      _log('could not find the project of $cwd: $error');
      return null;
    }
  }

  /// Whether a chat in [cwd] would be in chat [chatId]'s project, as a
  /// chat started there finds its project, none made for it (S67; SPEC
  /// §8.5, A member comes from its coordinator's project). With no
  /// projects, every folder is.
  Future<bool> inProjectOf(int chatId, String cwd) async {
    final projectHeld = this.projectHeld;
    if (projectHeld == null) return true;
    return await projectHeld(_folderOf(cwd)) == _chats[chatId]?.projectId;
  }

  /// Makes member chat [chatId] a chat of its own (S67; SPEC §8.5,
  /// Detach): it leaves its team, with no coordinator and no member name,
  /// for the project of its own folder, as a chat started there would be
  /// in, and keeps its session, history, model, effort and role. Its agent
  /// goes on as it runs; its next launch is a chat's own, quiet. One that
  /// ended is paused on the session it ran last, with the model and effort
  /// it ran on last, to resume as a chat of its own. Returns the chat as it
  /// is now.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have; `invalid` for one of no team.
  Future<Chat> detach(int chatId) async {
    await _readBoth();
    final chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    if (chat.coordinatorChatId == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'chat $chatId is a chat of its own already',
      );
    }
    final projectId = await _projectFor(chat.cwd, null);
    // Ended, it can't resume: paused on the session it ran last, it does,
    // as its own (§21), as a chat gone from hc does, with what it ran on
    // last (S48).
    final session = chat.endedAt == null
        ? null
        : await _newestSession(chatId) ?? chat.sessionId;
    final ended = session != null;
    if (ended) await _keepChoices(chatId);
    final at = _now();
    Chat detached(Chat chat) => chat.copyWith(
      coordinatorChatId: null,
      memberName: null,
      projectId: projectId,
      endedAt: ended ? null : chat.endedAt,
      pausedAt: ended ? at : chat.pausedAt,
      sessionId: ended ? session : chat.sessionId,
      hcAddress: ended ? null : chat.hcAddress,
    );
    List<Column> columns(ChatTable t) => [
      t.coordinatorChatId,
      t.memberName,
      t.projectId,
      if (ended) ...[t.endedAt, t.pausedAt, t.sessionId, t.hcAddress],
    ];
    final stored = await withSession(
      (db) => _writeState(
        db,
        detached(chat),
        columns: columns,
        move: 'detach',
        cause: const Cause(Asker.you, 'a chat of its own'),
      ),
    );
    final now = AgentRows.withWritten(
      detached(_chats[chatId]!),
      stored,
      columns,
    );
    _chats[chatId] = now;
    _log(
      'chat $chatId left chat ${chat.coordinatorChatId}\'s team: '
      'a chat of its own${ended ? ', paused' : ''}',
    );
    _announce(now);
    return now;
  }

  /// Writes [row]'s [columns] of its chat's row, and with a state column
  /// among them the record its state columns make, its projection as those
  /// columns, and its log's row of [move], asked by [cause], in one
  /// transaction (S167; AgentRows.write). Returns the row as stored: what's
  /// kept of the write is its ([AgentRows.withWritten]).
  Future<Chat> _writeState(
    Session db,
    Chat row, {
    required List<Column> Function(ChatTable t) columns,
    required String move,
    required Cause cause,
  }) => _rows.write(db, row, columns: columns, move: move, cause: cause);

  /// Stops following hc, and ends the fleet streams, once what was read of
  /// the chats' answers is written (S82).
  Future<void> close() async {
    _closed = true;
    if (!_stopping.isCompleted) _stopping.complete();
    // Each session coming in stops waiting, its row kept for the next
    // start (S100).
    await Future.wait([
      for (final waiting in _comingWaits.toList())
        waiting.then<void>((_) {}, onError: (Object _) {}),
    ]);
    await Future.wait(_answerReads.values.toList());
    if (!_loaded.isCompleted) {
      _loaded.completeError(
        AgentException(
          kind: AgentErrorKind.unavailable,
          message: 'the server stopped before it read its chats',
        ),
      );
    }
    await _changes?.cancel();
    for (final timer in _readiness.values) {
      timer.cancel();
    }
    for (final dialog in _dialogs.values) {
      dialog.timer.cancel();
    }
    for (final timer in _unclaimed.values) {
      timer.cancel();
    }
    _unclaimed.clear();
    for (final timer in _settles.values) {
      timer.cancel();
    }
    _settles.clear();
    _held.clear();
    await gateway.stop();
    // Once nothing from hc starts one, each state write under way is
    // stored, with its record (S167).
    await _rows.idle;
    await _fleet.close();
    await _liveLines.close();
    await _heldGone.close();
    await _freshOwed.close();
    await _linesGone.close();
    await _lanesAnswered.close();
    await _readyChats.close();
    await _freshesOwed.close();
    await _yoursIn.close();
    await _chatChanges.close();
    await _draftChanges.close();
  }

  /// The fleet now, then every change, and a fresh snapshot after each hc
  /// resync. Before hc's first snapshot, as while the server starts, the
  /// stream begins with that one: the fleet then isn't known to be empty.
  /// If the server stops first, the stream ends with no error.
  Stream<FleetEvent> watchFleet() {
    StreamSubscription<FleetEvent>? changes;
    late final StreamController<FleetEvent> controller;
    controller = StreamController<FleetEvent>(
      onListen: () {
        // The first resync's snapshot goes to every watcher on _fleet.
        if (gateway.synced) controller.add(_snapshot());
        changes = _fleet.stream.listen(
          controller.add,
          onDone: controller.close,
        );
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  /// The agents in the fleet now, by hc address.
  Map<String, AgentView> get agents => Map.unmodifiable(_views);

  /// The chat row [chatId], or null when it is not one of this server's.
  Chat? chat(int chatId) => _chats[chatId];

  /// Every chat row of this server, by id.
  Map<int, Chat> get chats => Map.unmodifiable(_chats);

  /// The chat [token] was made for, one of its launches' (§20), or null
  /// when it is no token of this server's chats.
  Chat? chatOfToken(String token) {
    final handle = handleOfToken(token);
    if (handle == null) return null;
    for (final chat in _chats.values) {
      final secret = chat.tokenSecret;
      if (secret == null) continue;
      final known = _handles[secret] ??= tokenHandleOf(secret);
      if (known == handle && isTokenOf(token, secret)) return chat;
    }
    return null;
  }

  /// Turns the idle rule on or off for chat [chatId] (SPEC §22): whether
  /// the server compacts its agent once it has been idle a while with a
  /// large context. Its row keeps it; the last call wins, from any device.
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's.
  Future<void> setAutoCompact(int chatId, bool on) async {
    if (!_isLoaded) await loaded;
    if (!_chats.containsKey(chatId)) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final previous = _autoCompacts[chatId] ?? Future<void>.value();
    final written = previous.then((_) async {
      final chat = _chats[chatId];
      if (chat == null) return;
      await withSession(
        (db) => Chat.db.updateRow(
          db,
          chat.copyWith(autoCompact: on),
          columns: (t) => [t.autoCompact],
        ),
      );
      // Only the switch: any other write may have changed the row meanwhile.
      if (_chats[chatId] case final current?) {
        _chats[chatId] = current.copyWith(autoCompact: on);
        _announce(_chats[chatId]!);
      }
    });
    final tracked = _autoCompacts[chatId] = written.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    unawaited(
      tracked.whenComplete(() {
        if (identical(_autoCompacts[chatId], tracked)) {
          _autoCompacts.remove(chatId);
        }
      }),
    );
    return written;
  }

  /// Keeps [interruption] as chat [chatId]'s (S146; Chat.interruption),
  /// null for none, and tells its row: written one at a time in the order
  /// they came, its column alone, so a restart takes it up again. A chat
  /// gone meanwhile keeps nothing.
  Future<void> setInterruption(int chatId, Interruption? interruption) {
    final previous = _interruptions[chatId] ?? Future<void>.value();
    final written = previous.then((_) async {
      final chat = _chats[chatId];
      if (chat == null) return;
      final stored = await withSession(
        (db) => _writeState(
          db,
          chat.copyWith(interruption: interruption),
          columns: (t) => [t.interruption],
          move: interruption == null ? 'interruptionGone' : 'interruption',
          cause: Cause(
            Asker.server,
            switch (interruption?.cause) {
              final cause? => 'auto resume: ${cause.name}',
              null => 'auto resume',
            },
          ),
        ),
      );
      // Only the interruption: any other write may have changed the row
      // meanwhile.
      if (_chats[chatId] case final current?) {
        _chats[chatId] = AgentRows.withWritten(
          current.copyWith(interruption: interruption),
          stored,
          (t) => [t.interruption],
        );
        _announce(_chats[chatId]!);
      }
    });
    final tracked = _interruptions[chatId] = written.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    unawaited(
      tracked.whenComplete(() {
        if (identical(_interruptions[chatId], tracked)) {
          _interruptions.remove(chatId);
        }
      }),
    );
    return written;
  }

  /// Types with [type], one hc call, into [agentId] at once, in the order
  /// the server asks (SPEC §22, One way in): it never waits for hc's answer
  /// to what went in before (§8.3), and counts it as unanswered until its
  /// own answer comes. What [startsTurn] may start the agent's turn, so the
  /// server notes when it typed it, unless hc refuses it: then nothing went
  /// in.
  ///
  /// While a pull of the agent's queue runs (S57), it waits for the pull's
  /// end, after what came before it, unless it is the pull's own
  /// ([pulling]): Claude's box is empty again then. So it does while a
  /// message of yours with images goes in (L103), until [going] says it's
  /// in; with [going], it is such a message, and what comes after it
  /// waits for it so.
  Future<T> _inLane<T>(
    String agentId,
    Future<T> Function() type, {
    bool startsTurn = true,
    bool pulling = false,
    _GoingIn? going,
  }) {
    _unanswered[agentId] = (_unanswered[agentId] ?? 0) + 1;
    final typing = _Typing(_now());
    if (startsTurn) (_typings[agentId] ??= []).add(typing);
    // Up to its first wait now: the call is written to hc in this order,
    // after a pull or a message going in that came first.
    final before = pulling ? null : _laneHeld(agentId);
    final typed = before == null
        ? _sent(agentId, type)
        : before.then((_) => _sent(agentId, type));
    if (going != null) {
      final end = _goIn(agentId, going, typed);
      _pastes[agentId] = end;
      unawaited(
        end.whenComplete(() {
          if (identical(_pastes[agentId], end)) _pastes.remove(agentId);
        }),
      );
    }
    unawaited(
      typed
          .then<void>(
            (_) {
              // Typed: what came before it no longer tells the newest.
              final typings = _typings[agentId];
              final index = typings?.indexWhere((t) => identical(t, typing));
              if (index != null && index > 0) typings!.removeRange(0, index);
            },
            onError: (Object error) {
              // Refused, it starts no turn: only its own typing goes.
              if (!startsTurn || !_refused(error)) return;
              final typings = _typings[agentId];
              typings?.removeWhere((t) => identical(t, typing));
              if (typings?.isEmpty ?? false) _typings.remove(agentId);
            },
          )
          .whenComplete(() {
            final left = (_unanswered[agentId] ?? 1) - 1;
            if (left > 0) {
              _unanswered[agentId] = left;
            } else {
              _unanswered.remove(agentId);
              if (!_lanesAnswered.isClosed) _lanesAnswered.add(agentId);
            }
          }),
    );
    return typed;
  }

  /// What [agentId]'s lane waits for before the server types into it now:
  /// a pull of its queue (S57) and a message of yours with images going in
  /// (L103); null for nothing.
  Future<void>? _laneHeld(String agentId) =>
      switch ([?_pulls[agentId], ?_pastes[agentId]]) {
        [] => null,
        [final one] => one,
        final both => Future.wait(both),
      };

  /// [going], typed into [agentId] as [typed] answers, holds the lane
  /// until [going]'s chat's transcript holds its line or its enqueue
  /// ([transcriptHolds]), [pasteHold] at most (L103). Meanwhile, every
  /// [pasteEvery], the agent's screen is read: once Claude no longer shows
  /// `Pasting…` and its box still holds the message, its `[Image #N]` and
  /// its words, its Enter was lost, and Enter is pressed again, at most
  /// once every [enterAgainEvery] (docs/probes/l103-probe.txt). Nothing in
  /// by then lets go: the message stays as it is, and its chat says Not
  /// sent. Refused, it holds nothing.
  Future<void> _goIn(
    String agentId,
    _GoingIn going,
    Future<Object?> typed,
  ) async {
    final chatId = going.chatId;
    (_goingIn[chatId] ??= []).add(going);
    try {
      try {
        await typed;
      } on Object {
        return;
      }
      final held = Stopwatch()..start();
      Stopwatch? pressed;
      while (!going.isIn && !_closed) {
        final left = pasteHold - held.elapsed;
        if (left <= Duration.zero) break;
        await Future.any([
          going.inTranscript,
          Future<void>.delayed(left < pasteEvery ? left : pasteEvery),
        ]);
        if (going.isIn || _closed) break;
        if (pressed != null && pressed.elapsed < enterAgainEvery) continue;
        // What hc answers late, a read or the keys, holds the lane no
        // longer than the hold.
        Duration rest() => pasteHold - held.elapsed;
        if (rest() <= Duration.zero) break;
        final String screen;
        try {
          screen = (await gateway.read(agentId).timeout(rest())).text;
        } on Object {
          continue;
        }
        if (going.isIn || !going.heldIn(screen)) continue;
        if (rest() <= Duration.zero) break;
        pressed = Stopwatch()..start();
        _log('pressing Enter again for chat $chatId\'s message in its box');
        try {
          await gateway.keys(agentId, const ['enter']).timeout(rest());
        } on Object catch (error) {
          _log('could not press Enter again in $agentId: $error');
        }
      }
      if (!going.isIn && !_closed) {
        _log('chat $chatId\'s message with images isn\'t in its transcript');
      }
    } finally {
      final goings = _goingIn[chatId];
      goings?.remove(going);
      if (goings?.isEmpty ?? false) _goingIn.remove(chatId);
    }
  }

  /// What holds the lane for [text], typed into [agentId] now, when it is a
  /// message of yours naming chat [chatId]'s images and its agent is
  /// Claude, whose Enter a paste can lose (L103); null otherwise. Codex
  /// keeps an image's path as text, and took every one (the probe).
  _GoingIn? _goingInFor(String agentId, int chatId, String text) {
    if (_views[agentId]?.kind != AgentKind.claude) return null;
    final back = images?.readBack(chatId, text);
    if (back == null || back.ids.isEmpty) return null;
    return _GoingIn(
      chatId: chatId,
      form: withImageMarks(untagged(back.text), back.ids.length).trim(),
      words: back.text,
    );
  }

  /// Whether an agent whose status is [state] has ended its turn, as hc
  /// says once it did: `idle`, or `done` until you look (§8.3).
  static bool turnEnded(AgentState? state) =>
      state == AgentState.idle || state == AgentState.done;

  /// Makes [type]'s call to hc for [agentId] now, and keeps it among what
  /// went to hc unanswered until its answer comes, for a pull to wait for.
  Future<T> _sent<T>(String agentId, Future<T> Function() type) {
    final call = Future.sync(type);
    final answered = call.then<void>((_) {}, onError: (Object _) {});
    final unanswered = _sentUnanswered[agentId] ??= {};
    unanswered.add(answered);
    unawaited(
      answered.whenComplete(() {
        unanswered.remove(answered);
        if (unanswered.isEmpty &&
            identical(_sentUnanswered[agentId], unanswered)) {
          _sentUnanswered.remove(agentId);
        }
      }),
    );
    return call;
  }

  /// Runs [pull], a pull of [agentId]'s queue back into Claude's input
  /// (S57), after the pulls asked before it, once hc has answered what the
  /// server typed into the agent before it: typed, a message is in Claude's
  /// queue, and Up takes it back too. What the server types into the agent
  /// meanwhile waits for its end, in order, then goes into the empty box;
  /// the pull's own typing goes in at once ([typeBack]).
  Future<T> pulling<T>(String agentId, Future<T> Function() pull) async {
    final before = _pulls[agentId];
    // A message of yours going in that came before the pull, which Up would
    // pull back from the box (L103). One that comes after waits for the
    // pull, so the pull never waits for it.
    final going = _pastes[agentId];
    final done = Completer<void>();
    final mine = done.future;
    _pulls[agentId] = mine;
    try {
      // What waited for the pull before it goes first.
      if (before != null) await before;
      await Future.wait([...?_sentUnanswered[agentId], ?going]);
      return await pull();
    } finally {
      if (identical(_pulls[agentId], mine)) _pulls.remove(agentId)?.ignore();
      done.complete();
    }
  }

  /// Types [texts] back into [chatId]'s agent [agentId] during a pull of
  /// its queue (S57), each as it is, in order, through its lane, ahead of
  /// what waits for the pull's end: the messages not yours that Up pulled
  /// back with yours, another agent's, the server's typed note or hc's
  /// notice, whose text reads as theirs whoever types it (§9.4). One hc
  /// refuses, and each after it, waits as a paused agent's messages do
  /// (§21), never shown: typed at the agent's next readiness, ahead of
  /// anything newer. One whose answer was lost may be in, and stays so.
  Future<void> typeBack(int chatId, String agentId, List<String> texts) async {
    for (final (index, text) in texts.indexed) {
      try {
        await _inLane(
          agentId,
          pulling: true,
          () => gateway.send(agentId, text),
        );
      } on Object catch (error) {
        if (!_refused(error)) {
          _log(
            'lost hc\'s answer to a message typed back into $agentId: '
            '$error',
          );
          continue;
        }
        _log('hc refused a message typed back into $agentId: $error');
        for (final owed in texts.skip(index)) {
          await _hold(chatId, owed, wakes: false, pulledBack: true);
        }
        if (gateway.terminals[agentId] case final terminal?) {
          _typeHeld(terminal);
        }
        return;
      }
    }
  }

  /// How many of what the server typed into [agentId] hc hasn't answered
  /// yet.
  int unansweredIn(String agentId) => _unanswered[agentId] ?? 0;

  /// Each agent, by its id, once hc has answered all the server typed into
  /// it.
  Stream<String> get lanesAnswered => _lanesAnswered.stream;

  /// When the server last typed into [agentId] what may start its turn,
  /// and hc didn't refuse; null for none.
  DateTime? typedAt(String agentId) => _typings[agentId]?.lastOrNull?.at;

  /// Types what [text] gives into [agentId] if [ready] says so, as it does
  /// just before and once [before] has run: the way `/compact` goes in
  /// (§22), recorded first, and starting no turn. [text] gives it as it's
  /// handed to hc, after both looks, and [sending] runs right then, with
  /// nothing between (S165). When it doesn't go in after [before] ran, as
  /// [ready] says no then or hc refuses it, [undo] runs. Returns whether it
  /// went in.
  Future<bool> typeWhenReady(
    String agentId,
    String Function() text, {
    required bool Function() ready,
    Future<void> Function()? before,
    void Function()? sending,
    Future<void> Function()? undo,
  }) async {
    _agent(agentId);
    if (!ready()) return false;
    await before?.call();
    // What came in while it was recorded may be waiting now.
    if (!ready()) {
      await undo?.call();
      return false;
    }
    try {
      await _inLane(agentId, startsTurn: false, () {
        final typed = text();
        sending?.call();
        return gateway.send(agentId, typed);
      });
    } on Object catch (error) {
      // A lost answer may have typed it: only a refusal undoes.
      if (_refused(error)) await undo?.call();
      throw _agentError(error) ?? error;
    }
    return true;
  }

  /// Names chat [chatId] [name], yours (§19): the rail shows it over its
  /// agent's titles from then on. A [name] that is null or blank clears it,
  /// and the agent's latest title shows again. Its whitespace runs become
  /// one space, trimmed at both ends. The last call wins, from any device:
  /// a chat's renames are written one at a time, in the order they came.
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's.
  Future<void> rename(int chatId, String? name) async {
    if (!_isLoaded) await loaded;
    if (!_chats.containsKey(chatId)) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final cleaned = name?.trim().replaceAll(RegExp(r'\s+'), ' ');
    final chosen = cleaned == null || cleaned.isEmpty ? null : cleaned;
    final previous = _renames[chatId] ?? Future<void>.value();
    final renamed = previous.then((_) async {
      final chat = _chats[chatId];
      if (chat == null) return;
      await withSession(
        (db) => Chat.db.updateRow(
          db,
          chat.copyWith(name: chosen),
          columns: (t) => [t.name],
        ),
      );
      // Only the name: any other write may have changed the row meanwhile.
      if (_chats[chatId] case final current?) {
        _chats[chatId] = current.copyWith(name: chosen);
        _announce(_chats[chatId]!);
      }
    });
    final tracked = _renames[chatId] = renamed.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    unawaited(
      tracked.whenComplete(() {
        if (identical(_renames[chatId], tracked)) _renames.remove(chatId);
      }),
    );
    return renamed;
  }

  /// Gives chat [chatId] [role] after it's made (S133; SPEC §19), or no
  /// role for a [role] null or blank: the role its agent takes at its next
  /// launch, kept on its row ([Chat.takesRole]) until that launch is in,
  /// whose row's role then names it. A running agent relaunches for it at
  /// its next idle moment, on its own session, as a role's change
  /// relaunches it (Relaunches, §8.6); a paused one takes it as it
  /// resumes. Each launch from then carries the role's instructions and
  /// what it leaves out, on the chat's own agent, model and effort: a
  /// role's own mean something only to a chat that starts in it. Its name,
  /// face, team and place stay. The role it runs in already calls off one
  /// waiting. Returns once its row is written. [by] asked it: you, or its
  /// coordinator's agent, for its log.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have; `running` for one on its way, pausing, resuming, coming in or
  /// starting fresh; `stopped` for one that has ended; `invalid` for a role
  /// neither its project nor you have, or a server that keeps no roles.
  Future<void> setRole(
    int chatId,
    String? role, {
    Asker by = Asker.you,
  }) async {
    await _readBoth();
    final chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final name = _given(role?.trim());
    _checkStands(chat, 'give it a role');
    if (_liveAgentOf(chatId) == null && chat.pausedAt == null) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message:
            'chat $chatId has ended: a role is for a chat that runs or is '
            'paused',
      );
    }
    if (name != null) {
      if (roles == null) {
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: 'this server keeps no roles',
        );
      }
      // Its project's own, else yours: refused when neither has it.
      await _roleFileOf(name, chat.projectId);
    }
    final now = _chats[chatId];
    if (now == null) return;
    _checkStands(now, 'give it a role');
    final takes = name == now.role ? null : TakenRole(role: name);
    final stored = await withSession(
      (db) => _writeState(
        db,
        now.copyWith(takesRole: takes),
        columns: (t) => [t.takesRole],
        move: 'takeRole',
        cause: Cause(by, 'role ${name ?? 'none'}'),
      ),
    );
    // Only its role to take: any other write may have changed the row
    // meanwhile.
    if (_chats[chatId] case final current?) {
      _chats[chatId] = AgentRows.withWritten(
        current.copyWith(takesRole: takes),
        stored,
        (t) => [t.takesRole],
      );
      _announce(_chats[chatId]!);
    }
    _log(
      takes == null
          ? 'chat $chatId stays in ${name ?? 'no role'}'
          : 'chat $chatId takes ${name ?? 'no role'} at its next launch',
    );
  }

  /// Marks chat [chatId] seen by you now (S82): the app calls it as the
  /// chat shows and as it stops showing, on any device. The chat row keeps
  /// the server's clock then as its seenAt, and every device's rail is
  /// told. A chat's seens are written one at a time, in the order they
  /// came, each taking the clock as its turn comes, so the latest is the
  /// last written.
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's.
  Future<void> seen(int chatId) async {
    if (!_isLoaded) await loaded;
    if (!_chats.containsKey(chatId)) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final previous = _seens[chatId] ?? Future<void>.value();
    final marked = previous.then((_) async {
      final chat = _chats[chatId];
      if (chat == null) return;
      final at = _now().toUtc();
      await withSession(
        (db) => Chat.db.updateRow(
          db,
          chat.copyWith(seenAt: at),
          columns: (t) => [t.seenAt],
        ),
      );
      // Only the time: any other write may have changed the row meanwhile.
      if (_chats[chatId] case final current?) {
        _chats[chatId] = current.copyWith(seenAt: at);
        // Told after your reply (S155).
        await OwnerVoice.afterReply(() {
          if (_chats[chatId] case final now?) _announce(now);
        });
      }
    });
    final tracked = _seens[chatId] = marked.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    unawaited(
      tracked.whenComplete(() {
        if (identical(_seens[chatId], tracked)) _seens.remove(chatId);
      }),
    );
    return marked;
  }

  /// Removes the link to [url] from chat [chatId]'s Pages (S103; live.md,
  /// The chat's Pages): its row keeps its address with the server's clock
  /// now, so neither app lists it, across restarts, until it goes by in the
  /// chat after that. Written one at a time, in the order they came.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `invalid` for an address that isn't a web page's.
  Future<void> removeLink(int chatId, String url) async {
    if (!_isLoaded) await loaded;
    if (!_chats.containsKey(chatId)) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final key = linkKey(url);
    if (key == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'not a web page\'s address: $url',
      );
    }
    final previous = _linkRemovals[chatId] ?? Future<void>.value();
    final removed = previous.then((_) async {
      await withSession((db) async {
        final row = await Chat.db.findById(db, chatId);
        if (row == null) return;
        await Chat.db.updateRow(
          db,
          row.copyWith(
            removedLinks: {...?row.removedLinks, key: _now().toUtc()},
          ),
          columns: (t) => [t.removedLinks],
        );
      });
    });
    final tracked = _linkRemovals[chatId] = removed.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    unawaited(
      tracked.whenComplete(() {
        if (identical(_linkRemovals[chatId], tracked)) {
          _linkRemovals.remove(chatId);
        }
      }),
    );
    return removed;
  }

  /// Keeps on chat [chatId]'s row what the server read of its answers to
  /// you (S82; ChatList): that its turns up to the one ended at [readTo]
  /// were read, and [answeredAt], the end of the latest that answered you.
  /// Each moves only forward, so a start reads only the turns after them.
  /// A chat's reads are written one at a time, in the order they came; one
  /// that moves nothing writes nothing, and a chat that isn't this
  /// server's is passed over.
  Future<void> answersRead(
    int chatId, {
    DateTime? readTo,
    DateTime? answeredAt,
  }) => _keepRead(chatId, readTo: readTo, answeredAt: answeredAt);

  /// When chat [chat] last had something for you (S89;
  /// ChatListRow.newsAt): its newsAt, else, for a chat from before it,
  /// when its agent last answered you, else when it was made.
  static DateTime newsOf(Chat chat) =>
      (chat.newsAt ?? chat.answeredAt ?? chat.createdAt).toUtc();

  /// Tells that chat [chatId] has something for you at [at], now when
  /// none is given (S89; ChatListRow.newsAt): the one way its newsAt
  /// moves, called where news comes. Its agent answered you (ChatList);
  /// a decision or a check of it opened, its agent replied in its thread,
  /// or patched it while it waits on you (DecisionService); a page of it
  /// was opened, published or brought back, or its agent replied to your
  /// note on one (PageService); an Allow? or a stop that needs you came
  /// (ChatList); you sent it a message, typed, queued or held, as the
  /// server took it (_tookYours; L101). The chat's made with it (_launch).
  ///
  /// It moves only forward, from [newsOf]: news older than the chat's
  /// last tells nothing. The chat row takes it at once, and every device's
  /// rail is told; its column is written after, with the chat's answers
  /// (answersRead), one write at a time. A chat that isn't this server's
  /// is passed over.
  void news(int chatId, [DateTime? at]) {
    final chat = _chats[chatId];
    if (chat == null) return;
    final when = (at ?? _now()).toUtc();
    if (!when.isAfter(newsOf(chat))) return;
    _announce(_chats[chatId] = chat.copyWith(newsAt: when));
    unawaited(
      _keepRead(chatId, news: true).catchError((Object error) {
        _log('could not keep chat $chatId\'s news: $error');
      }),
    );
  }

  /// Writes on chat [chatId]'s row what came of its answers, as
  /// [answersRead] says, and its newsAt, as [news] moved it, when [news].
  Future<void> _keepRead(
    int chatId, {
    DateTime? readTo,
    DateTime? answeredAt,
    bool news = false,
  }) {
    DateTime? later(DateTime? kept, DateTime? read) =>
        kept == null || (read != null && read.isAfter(kept)) ? read : kept;
    final asked = _answersAsked[chatId];
    _answersAsked[chatId] = (
      readTo: later(asked?.readTo, readTo?.toUtc()),
      answeredAt: later(asked?.answeredAt, answeredAt?.toUtc()),
      news: news || (asked?.news ?? false),
    );
    final previous = _answerReads[chatId] ?? Future<void>.value();
    final written = previous.then((_) async {
      final chat = _chats[chatId];
      final asked = _answersAsked[chatId];
      if (chat == null || asked == null) return;
      // This write takes the news that came so far: the row holds it.
      _answersAsked[chatId] = (
        readTo: asked.readTo,
        answeredAt: asked.answeredAt,
        news: false,
      );
      final next = (
        readTo: later(chat.answersReadTo, asked.readTo),
        answeredAt: later(chat.answeredAt, asked.answeredAt),
      );
      if (!asked.news &&
          next.readTo == chat.answersReadTo &&
          next.answeredAt == chat.answeredAt) {
        return;
      }
      await withSession(
        (db) => Chat.db.updateRow(
          db,
          chat.copyWith(
            answersReadTo: next.readTo,
            answeredAt: next.answeredAt,
          ),
          columns: (t) => [
            t.answersReadTo,
            t.answeredAt,
            if (asked.news) t.newsAt,
          ],
        ),
      );
      // Only these: any other write may have changed the row meanwhile.
      if (_chats[chatId] case final current?) {
        _chats[chatId] = current.copyWith(
          answersReadTo: next.readTo,
          answeredAt: next.answeredAt,
        );
      }
    });
    final tracked = _answerReads[chatId] = written.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    unawaited(
      tracked.whenComplete(() {
        if (identical(_answerReads[chatId], tracked)) {
          _answerReads.remove(chatId);
          _answersAsked.remove(chatId);
        }
      }),
    );
    return written;
  }

  /// Chat [chatId]'s draft as the server last stored it (SPEC §6), with its
  /// staged messages (S118): empty and numbered 0, at the chat's creation,
  /// when nothing was ever written to it. Null for a chat that isn't this
  /// server's.
  ChatDraft? draftOf(int chatId) {
    final chat = _chats[chatId];
    if (chat == null) return null;
    return ChatDraft(
      text: chat.draft ?? '',
      at: _toMillis(chat.draftAt ?? chat.createdAt),
      version: chat.draftVersion,
      staged: [...?chat.staged],
    );
  }

  /// [at] to the millisecond, in UTC, as the database keeps it: the same
  /// before a restart and after.
  static DateTime _toMillis(DateTime at) => DateTime.fromMillisecondsSinceEpoch(
    at.millisecondsSinceEpoch,
    isUtc: true,
  );

  /// Each draft a write or clear stores (§6), or a stage, bring back or
  /// discard (S118), with its chat, once it is on disk.
  Stream<({int chatId, ChatDraft draft})> get draftChanges =>
      _draftChanges.stream;

  /// Replaces chat [chatId]'s draft with [text], what you typed on a device
  /// (SPEC §6): the last write wins, from any device. A chat's writes are
  /// stored one at a time, in the order they came, each numbered one more
  /// than the last and dated by the server's clock, its text and number on
  /// disk together; empty text clears it, numbered as any write is. Its
  /// staged messages stay as they are. Returns the draft stored, which
  /// [draftChanges] tells the chat's watchers. A write the database refuses
  /// changes nothing, and fails.
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's.
  Future<ChatDraft> setDraft(int chatId, String text) async {
    await _hasChat(chatId);
    return _writeDraft(chatId, text);
  }

  /// Stages [text], the words chat [chatId]'s box holds, on top of its
  /// staged messages (S118; chat.md, Stage a message, send another, bring
  /// it back), and clears its draft as a send of yours does: one change of
  /// the chat's box, numbered, stored and told as a draft's write is (§6),
  /// whose number is the staged message's id. Returns the draft stored,
  /// its staged messages with it.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `invalid` for [text] with no words.
  Future<ChatDraft> stage(int chatId, String text) async {
    await _hasChat(chatId);
    if (text.trim().isEmpty) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'nothing to stage: the box holds no words',
      );
    }
    return _changeBox(
      chatId,
      (chat, at, version) => (
        text: '',
        staged: [
          StagedMessage(id: version, text: text, at: at),
          ...?chat.staged,
        ],
      ),
    );
  }

  /// Brings chat [chatId]'s staged message [stagedId] back (S118): it
  /// leaves the staged list, and its words become the draft. A draft that
  /// holds words is staged in its place, on top, in the same change, so
  /// nothing is lost between devices. One change of the chat's box, as
  /// [stage] says; returns the draft stored.
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's, or a message it doesn't stage: never staged, or brought back
  /// or discarded already, from any device, when nothing changes.
  Future<ChatDraft> bringBack(int chatId, int stagedId) async {
    await _hasChat(chatId);
    return _changeBox(chatId, (chat, at, version) {
      final (taken, left) = _unstaged(chat, stagedId);
      final draft = chat.draft ?? '';
      return (
        text: taken.text,
        staged: [
          if (draft.trim().isNotEmpty)
            StagedMessage(id: version, text: draft, at: at),
          ...left,
        ],
      );
    });
  }

  /// Discards chat [chatId]'s staged message [stagedId] (S118): it leaves
  /// the staged list, and the draft stays. One change of the chat's box, as
  /// [stage] says; returns the draft stored.
  ///
  /// Throws [AgentException] `notFound` as [bringBack] does.
  Future<ChatDraft> discardStaged(int chatId, int stagedId) async {
    await _hasChat(chatId);
    return _changeBox(
      chatId,
      (chat, at, version) =>
          (text: chat.draft ?? '', staged: _unstaged(chat, stagedId).$2),
    );
  }

  /// Waits for the chats to be read, then refuses [chatId] when it isn't
  /// this server's.
  ///
  /// Throws [AgentException] `notFound`.
  Future<void> _hasChat(int chatId) async {
    if (!_isLoaded) await loaded;
    if (!_chats.containsKey(chatId)) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
  }

  /// [chat]'s staged message [stagedId], and the others, in their order.
  ///
  /// Throws [AgentException] `notFound` for one [chat] doesn't stage.
  (StagedMessage, List<StagedMessage>) _unstaged(Chat chat, int stagedId) {
    final staged = chat.staged ?? const <StagedMessage>[];
    for (final message in staged) {
      if (message.id == stagedId) {
        return (message, [...staged.where((other) => other.id != stagedId)]);
      }
    }
    throw AgentException(
      kind: AgentErrorKind.notFound,
      message:
          'chat ${chat.id} stages no message $stagedId: '
          'brought back or discarded already',
    );
  }

  /// Stores [text] as [chatId]'s draft once the chat's writes before it
  /// are done, as [setDraft] says.
  Future<ChatDraft> _writeDraft(int chatId, String text) =>
      _changeBox(chatId, (chat, _, _) => (text: text, staged: chat.staged));

  /// Changes chat [chatId]'s box, its draft and its staged messages (§6;
  /// S118), once the chat's changes before it are stored: [change] gives
  /// both from the chat as it stands, the change's time by the server's
  /// clock and its number, one more than the last. Both are stored in one
  /// row write, with the time and number, then told to [draftChanges]. A
  /// change [change] refuses, or the database does, changes nothing, and
  /// fails.
  Future<ChatDraft> _changeBox(
    int chatId,
    ({String text, List<StagedMessage>? staged}) Function(
      Chat chat,
      DateTime at,
      int version,
    )
    change,
  ) {
    final previous = _draftWrites[chatId] ?? Future<void>.value();
    final written = previous.then((_) async {
      final chat = _chats[chatId];
      if (chat == null) {
        throw AgentException(
          kind: AgentErrorKind.notFound,
          message: 'no chat $chatId',
        );
      }
      // The answer is what the database stores.
      final at = _toMillis(_now());
      final version = chat.draftVersion + 1;
      final (:text, :staged) = change(chat, at, version);
      final kept = staged == null || staged.isEmpty ? null : staged;
      final draft = ChatDraft(
        text: text,
        at: at,
        version: version,
        staged: [...?kept],
      );
      final stored = text.isEmpty ? null : text;
      await withSession(
        (db) => Chat.db.updateRow(
          db,
          chat.copyWith(
            draft: stored,
            draftAt: at,
            draftVersion: version,
            staged: kept,
          ),
          columns: (t) => [t.draft, t.draftAt, t.draftVersion, t.staged],
        ),
      );
      // Only the box: any other write may have changed the row meanwhile.
      if (_chats[chatId] case final current?) {
        _chats[chatId] = current.copyWith(
          draft: stored,
          draftAt: at,
          draftVersion: version,
          staged: kept,
        );
      }
      if (!_draftChanges.isClosed) {
        _draftChanges.add((chatId: chatId, draft: draft));
      }
      return draft;
    });
    final tracked = _draftWrites[chatId] = written.then<void>(
      (_) {},
      onError: (Object _) {},
    );
    unawaited(
      tracked.whenComplete(() {
        if (identical(_draftWrites[chatId], tracked)) {
          _draftWrites.remove(chatId);
        }
      }),
    );
    return written;
  }

  /// Each chat as a message of yours goes in, typed or held (S51's
  /// calls): what you write in it, never a launch's task.
  Stream<int> get yoursIn => _yoursIn.stream;

  /// Clears [chatId]'s draft, tells [yoursIn], and moves its chat up once,
  /// as it took yours: your message is news (L101; the owner, 2026-11-13:
  /// "chats that I sent a message should sort up once"). One written in a
  /// thread's box [keepsDraft], the chat's box's (S94).
  void _tookYours(int chatId, {bool keepsDraft = false}) {
    if (!keepsDraft) _clearDraftFor(chatId);
    news(chatId);
    if (!_yoursIn.isClosed) _yoursIn.add(chatId);
  }

  /// Clears [chatId]'s draft once the server took your message for it,
  /// typed or held (§6): after the writes that came before, and before the
  /// send answers, so a write after the send comes after the clear. Its
  /// failure is logged; the send stands.
  void _clearDraftFor(int chatId) {
    if (!_chats.containsKey(chatId)) return;
    unawaited(
      _writeDraft(chatId, '').then<void>(
        (_) {},
        onError: (Object error) =>
            _log('could not clear chat $chatId\'s draft: $error'),
      ),
    );
  }

  /// The chat whose agent ran in hc terminal [terminal] at [at], or null
  /// when that terminal wasn't one of the app's (SPEC §9.4): the chat its
  /// `ruddr.chat` label names, else the newest chat whose row names the
  /// terminal. Either was created by [at]: an address hc gives again, after
  /// its state is wiped, never names an older message's sender.
  int? chatAt(String terminal, DateTime at) {
    bool created(Chat? chat) => chat != null && !chat.createdAt.isAfter(at);
    final labelled = switch (gateway.terminals[terminal]) {
      final HcTerminal found => chatIdOf(found),
      null => null,
    };
    if (labelled != null && created(_chats[labelled])) return labelled;
    Chat? newest;
    for (final chat in _chats.values) {
      if (chat.hcAddress != terminal || !created(chat)) continue;
      if (newest == null || chat.createdAt.isAfter(newest.createdAt)) {
        newest = chat;
      }
    }
    return newest?.id;
  }

  /// The fleet's agent of [chatId], or null when it has none now.
  AgentView? agentOf(int chatId) =>
      _views.values.where((view) => view.chatId == chatId).firstOrNull;

  /// Each line only the live tail brings, since the transcript doesn't hold
  /// it (§12.3): a session coming in that waits to stop outside, or didn't
  /// come in (§8.5), and a second agent on a chat's session, stopped.
  Stream<LiveLine> get liveLines => _liveLines.stream;

  /// The line a chat bringing a session in shows in its `resync` (§8.5):
  /// while the session stops outside, that it waits; once the chat ended
  /// before its agent ran, as after a restart during the wait, that the
  /// session can be brought in again. Null for any other chat, and for one
  /// whose launch hc has yet to answer, which hc may still run.
  ChatItem? bringLine(int chatId) {
    final waiting = _waiting[chatId];
    if (waiting != null) return waiting;
    final chat = _chats[chatId];
    // Its launch may still run: it holds the session yet.
    if (chat?.launchUnanswered ?? false) return null;
    final endedAt = chat?.endedAt;
    if (chat?.sessionId == null || chat?.hcAddress != null || endedAt == null) {
      return null;
    }
    return ChatItem(
      id: 'live:bring:$chatId:ended',
      kind: ChatItemKind.notice,
      text:
          'Bringing this session in didn\'t finish: it can be brought in '
          'again',
      truncated: false,
      running: false,
      queued: false,
      at: endedAt.toUtc(),
    );
  }

  void _announce(Chat chat) {
    if (!_chatChanges.isClosed) _chatChanges.add(ChatChange(chat));
  }

  /// Each chat row as it changes outside the fleet: kept by a launch whose
  /// answer hc lost, given its terminal, or ended (§12.3), or detached
  /// from its team (S67); and each chat deleted ([forget]), as gone, its
  /// last row, once it's out of [chats] (S161).
  Stream<ChatChange> get chatChanges => _chatChanges.stream;

  /// Creates the chat row and starts its agent (§8). Returns once hc runs it;
  /// readiness follows on the fleet.
  ///
  /// The folder is absolute, or starts with `~`, the server's [home]; one
  /// that doesn't exist is refused as invalid. The chat keeps the request's
  /// avatar seed, or one drawn here when it has none (§12.2).
  ///
  /// With a role (§19), its agent gets the role's body as its own
  /// instructions, at this launch and every later one of the chat, and the
  /// first message goes in alone, as for a chat with no role. The chat keeps
  /// the body it was launched with. The role's model and effort apply when
  /// it runs on its own agent, and the request's win. Refused as invalid: a
  /// role with no file, or one that can't be read, and a session coming in
  /// with a role.
  ///
  /// With a session, the agent resumes it (§8.5), as [bringIn] does: one
  /// of the folder's that no chat holds, with no first message, or the
  /// chat that holds it, its agent there already or its stuck launch gone
  /// again. Refused: any other session a chat holds (`invalid`), one whose
  /// transcript isn't in the folder (`notFound`), a Codex session another
  /// process holds, as Codex Desktop's daemon holds the ones it opened
  /// (`running`), and a Claude session that runs, or may (`running`),
  /// unless the request asks to stop it. Then the chat exists at once, says
  /// it waits, and the session's process ends once its record says it's
  /// idle, before the launch. The chat is named after the session's first
  /// message.
  ///
  /// A session comes in only once its agent loaded it ([loadWait]), out of
  /// the fleet until then: Claude once its SessionStart hook labelled the
  /// terminal with it, Codex once its process holds the thread's writer
  /// lock. A resume that fails is refused with the agent's last words, its
  /// chat deleted and its terminal stopped and removed: as `failed` when
  /// its terminal ended first or the wait ran out, as `running` when
  /// another process took the Codex thread meanwhile. A chat shown since
  /// the request stays, ended, saying why.
  ///
  /// Only hc's refusal removes the chat row (§12.3). When its answer is
  /// lost, hc may have run the agent: the row stays, and the launch returns
  /// the agent hc already reported, or fails naming the chat its agent will
  /// join. While the server starts, it waits for the chat rows and hc's
  /// first snapshot, so a session a chat holds is never taken for a free
  /// one and no process is signalled before both are read; it fails as
  /// `unavailable` when hc's first try gives no snapshot.
  Future<AgentView> launch(LaunchRequest request) async =>
      (await _launch(request)).agent;

  /// Brings [request]'s session in (§8.5), again as often as it's asked:
  ///
  /// - **Brought in.** No chat holds it: a new chat resumes it, as
  ///   [launch] does.
  /// - **Already in.** The chat that holds it has its agent running, hc
  ///   reporting its terminal: that chat's live agent, and nothing else is
  ///   done. A terminal the chat was still waiting on, or a late one live
  ///   after its own ended, becomes its own first.
  /// - **Replayed.** The chat that brings it in has a launch hc never
  ///   answered ([Chat.launchUnanswered]), and nothing tells it ran: hc's
  ///   snapshot shows no terminal for that chat or session, and for Claude
  ///   no live process's record names the session. The same chat launches
  ///   again, with the same labels, and holds the session through it.
  ///
  /// A repeat names the chat's folder and kind: one naming another is
  /// refused as `notFound`, as a session whose transcript isn't in that
  /// folder is. Anything else is refused as [launch] refuses it; a request
  /// with no session is refused as invalid.
  Future<BringInResult> bringIn(LaunchRequest request) async {
    if (_given(request.session) == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'name the session to bring in',
      );
    }
    final (:outcome, :agent) = await _launch(request);
    return BringInResult(outcome: outcome, agent: agent);
  }

  /// Starts [request]'s agent as a member of [coordinatorChatId]'s team,
  /// named [name] there (SPEC §19, §20): a child of the coordinator's
  /// terminal, [parent], that outlives it, and of which hc types no notes
  /// into it. With [asMail], [request]'s task is the coordinator's mail
  /// (S120): typed as from [parent], as `ruddr agent send` types one (§20),
  /// so its chat draws it as the coordinator's and its answer is none to
  /// you; without it, the task is yours. Otherwise as [launch], whose
  /// refusals it shares. [by] asked it: you, or its coordinator's agent,
  /// for its log.
  Future<AgentView> launchMember(
    LaunchRequest request, {
    required int coordinatorChatId,
    required String name,
    required String parent,
    bool asMail = false,
    Asker by = Asker.you,
  }) async => (await _launch(
    request,
    member: (
      coordinatorChatId: coordinatorChatId,
      name: name,
      parent: parent,
      role: null,
    ),
    taskFrom: asMail ? parent : null,
    by: by,
  )).agent;

  /// Brings [request]'s session in as a member of [coordinatorChatId]'s
  /// team (S54): named [name] there and recorded in [role], which gives it
  /// nothing, its own instructions going on; a child of the coordinator's
  /// terminal, [parent], that outlives it, and of which hc types no notes
  /// into it. Otherwise as [bringIn]: brought in, already in or replayed,
  /// again as often as it's asked; a session a chat holds that isn't that
  /// team's member of that name is refused as invalid.
  Future<BringInResult> bringInMember(
    LaunchRequest request, {
    required int coordinatorChatId,
    required String name,
    required String role,
    required String parent,
    Asker by = Asker.you,
  }) async {
    if (_given(request.session) == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'name the session to bring in',
      );
    }
    final (:outcome, :agent) = await _launch(
      request,
      member: (
        coordinatorChatId: coordinatorChatId,
        name: name,
        parent: parent,
        role: role,
      ),
      by: by,
    );
    return BringInResult(outcome: outcome, agent: agent);
  }

  /// Brings [request]'s session in as [bringIn] does, the app's way (S100;
  /// agents.md, No form): it answers once the session's chat stands, with
  /// how it's coming, and the rest goes on, the chat's row saying how it's
  /// coming until its agent is in, and its line why when it doesn't come
  /// in. A session that runs elsewhere is never refused for it: a Claude
  /// session stops there once idle, after its turn when busy, and a Codex
  /// thread open elsewhere comes in once you close it there. With
  /// [request]'s coordinatorChatId, it comes in as that chat's member named
  /// [memberName], a child of that chat's agent once it's in; the caller
  /// checks that it may.
  ///
  /// Throws as [bringIn] does, before the chat stands.
  Future<BringInStart> beginBringIn(
    LaunchRequest request, {
    String? memberName,
  }) async {
    if (_given(request.session) == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'name the session to bring in',
      );
    }
    final coordinator = request.coordinatorChatId;
    if (coordinator != null && memberName == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'a member comes in with its name in its team',
      );
    }
    final started = Completer<BringInStart>();
    final launch = _launch(
      // Claude's stops where it runs; Codex's waits there for its close.
      request.copyWith(stop: request.kind == AgentKind.claude),
      member: coordinator == null
          ? null
          : (
              coordinatorChatId: coordinator,
              name: memberName!,
              parent: null,
              role: null,
            ),
      waiting: true,
      onChat: (chatId, outcome, coming) {
        if (started.isCompleted) return;
        started.complete(
          BringInStart(outcome: outcome, chatId: chatId, coming: coming),
        );
      },
    );
    unawaited(
      launch.then<void>(
        (_) {},
        onError: (Object error, StackTrace stack) {
          if (!started.isCompleted) {
            started.completeError(error, stack);
            return;
          }
          final why = switch (error) {
            AgentException(:final message) => message,
            _ => '$error',
          };
          _log('session ${request.session} didn\'t come in: $why');
        },
      ),
    );
    return started.future;
  }

  /// Takes up again [chatId]'s session's wait to come in, which the
  /// server's stop cut short (S100; §8.5): it waits where it runs, as it
  /// did, then its chat launches it with the labels and choices it would
  /// have had. One whose transcript went, or that can't be told, doesn't
  /// come in, its line saying why; a launch hc refuses is tried again at
  /// the next start, the chat keeping its hold.
  Future<void> _takeUpComing(int chatId) async {
    final chat = _chats[chatId];
    final session = chat?.sessionId;
    final outside = this.outside;
    if (chat == null ||
        session == null ||
        outside == null ||
        !_launching.add(chatId)) {
      return;
    }
    _log('taking up chat $chatId\'s session $session, which was coming in');
    final kind = chat.agentKind;
    try {
      final found = await outside.find(kind, chat.cwd, session);
      if (found == null) {
        throw AgentException(
          kind: AgentErrorKind.notFound,
          message: 'no session $session in ${chat.cwd}',
        );
      }
      final (:run, :open) = await _runsNow(kind, session);
      final coordinator = chat.coordinatorChatId;
      // What its process ran with, which the wait reads while it runs
      // (S48).
      final LaunchChoices? commandLine;
      try {
        commandLine = await _waitToComeIn(
          chatId,
          session,
          kind: kind,
          member: coordinator == null
              ? null
              : (
                  coordinatorChatId: coordinator,
                  name: chat.memberName ?? '',
                  parent: null,
                  role: chat.role,
                ),
          run: run,
          open: open,
        );
      } on Object {
        // Told already, or left for the next start.
        return;
      }
      await _keepSessionChoices(chatId, found.path, commandLine);
      await _setUnanswered(chatId, true);
    } on Object catch (error) {
      _launching.remove(chatId);
      // Stopping again, the wait stays for the start after (S100).
      if (!_closed) await _didNotComeIn(chatId, error);
      return;
    }
    try {
      await _replay(
        _chats[chatId]!,
        LaunchRequest(kind: kind, cwd: chat.cwd, session: session),
        session,
        because:
            'chat $chatId\'s session $session can come in now: '
            'launching it',
        // In only once loaded (§8.5).
        loads: true,
      );
    } on Object catch (error) {
      // A lost answer keeps the chat for its agent, as a replay's does;
      // one that didn't load ended it, saying why.
      _log('chat $chatId\'s session $session didn\'t launch: $error');
    } finally {
      _launching.remove(chatId);
    }
  }

  /// [request]'s launch, or its session's bring-in: [onChat] hears of the
  /// chat once it stands, with how the session is coming; [waiting], a
  /// session that runs elsewhere comes in once it can, as [beginBringIn]
  /// has it. [taskFrom] is the terminal its task comes from, for hc's
  /// wrapper (§9.4); null for yours.
  Future<({BringInOutcome outcome, AgentView agent})> _launch(
    LaunchRequest request, {
    _Member? member,
    _OnChat? onChat,
    bool waiting = false,
    String? taskFrom,
    Asker by = Asker.you,
  }) async {
    await _readBoth();
    if (request.kind == AgentKind.unknown) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'unknown agent kind',
      );
    }
    final cwd = _folderOf(request.cwd);
    if (!cwd.startsWith('/') || !Directory(cwd).existsSync()) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'no folder at $cwd',
      );
    }
    final session = request.session;
    final stop = request.stop ?? false;
    if (session == null && stop) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'stop is for a session coming in: name the session',
      );
    }
    // The first message's images, refused before any chat is made (S72).
    final firstImages = request.images ?? const <ChatImage>[];
    if (firstImages.isNotEmpty && session == null) {
      if (images == null) {
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: 'this server keeps no images',
        );
      }
      ChatImages.check(firstImages);
    }
    final roleName = _given(request.role);
    final role = roleName == null
        ? null
        : await _roleOf(
            roleName,
            request,
            cwd: cwd,
            coordinatorChatId: member?.coordinatorChatId,
          );
    final roleBody = switch (role?.body) {
      final body? when body.isNotEmpty => body,
      _ => null,
    };
    // What it leaves out (S121): its role's, and a member's brought in,
    // the one it's recorded in, as its later launches read it.
    final leaving = await _leavingOut(
      request.kind,
      role?.role ??
          await _recordedRole(member?.role, member?.coordinatorChatId),
    );
    // The role's model and effort mean something to its own agent only.
    final onRoleAgent = role != null && role.role.agent == request.kind;
    // A model by its name in its agent's list, as a new chat's card picks
    // it, launches as the id the list gives (S85); any other as given.
    final asked = _given(request.model);
    final askedId = asked == null
        ? null
        : await models?.idOf(request.kind, asked);
    final coming = session == null
        ? null
        : await _toBringIn(request, cwd, session, waiting: waiting);
    // A member's repeat is its own team's member of that name (S54).
    final holder = switch (coming) {
      _AlreadyIn(:final agent) => _chats[agent.chatId],
      _Stuck(:final chat) => chat,
      _ => null,
    };
    if (member != null &&
        holder != null &&
        (holder.coordinatorChatId != member.coordinatorChatId ||
            holder.memberName != member.name)) {
      _bringing.remove(session);
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message:
            'session $session is chat ${holder.id}\'s'
            '${holder.memberName == null ? '' : ', ${holder.memberName}'}',
      );
    }
    switch (coming) {
      case _AlreadyIn(:final agent):
        _bringing.remove(session);
        onChat?.call(agent.chatId, BringInOutcome.alreadyIn, null);
        return (outcome: BringInOutcome.alreadyIn, agent: agent);
      case _Stuck(:final chat):
        onChat?.call(chat.id!, BringInOutcome.replayed, ComingIn.loading);
        try {
          return (
            outcome: BringInOutcome.replayed,
            agent: await _replay(chat, request, session!),
          );
        } finally {
          _bringing.remove(session);
        }
      case _Coming() || null:
        break;
    }
    final fresh = coming as _Coming?;
    // What it runs on, which the row keeps for every launch after (§8.5).
    final model = askedId ?? asked ?? (onRoleAgent ? role.role.model : null);
    final effort =
        _given(request.effort) ?? (onRoleAgent ? role.role.effort : null);
    // Its agent's calls of the agents' CLI carry a token made with the
    // chat's secret, which the row keeps from here; and the token's hash.
    final secret = newTokenSecret(_secure);
    final token = newToken(_secure, secret);
    // A new Codex session holds its skills from its developer instructions.
    final skills = _skillsFor(request.kind, member?.coordinatorChatId);
    // What it waits for before it can come in (S100), on its row from the
    // insert, so a restart takes it up again.
    final wait = fresh == null
        ? null
        : _waitOf(member: member, run: fresh.run, open: fresh.open);
    final Chat chat;
    try {
      final projectId = await _projectFor(cwd, member?.coordinatorChatId);
      final made = _now();
      chat = await withSession(
        (db) => _rows.insert(
          db,
          Chat(
            agentKind: request.kind,
            cwd: cwd,
            projectId: projectId,
            createdAt: made,
            // Made or brought in, it has news for you (S89).
            newsAt: made.toUtc(),
            avatarSeed: switch (request.avatarSeed) {
              final seed? when seed.isNotEmpty => seed,
              _ => _drawSeed(),
            },
            // The one you gave it (S100), else its first message.
            name: _given(request.name) ?? fresh?.found.firstMessage,
            // The hold on the session, on disk from here (§8.5).
            sessionId: session,
            comingIn: wait,
            role: roleName ?? member?.role,
            roleBody: roleBody,
            coordinatorChatId: member?.coordinatorChatId,
            memberName: member?.name,
            tokenHash: tokenHashOf(token),
            tokenSecret: secret,
            model: model,
            effort: effort,
            launchKept: true,
            // A Codex session's skills (S45), and what its launch leaves
            // out (S121, S124).
            skillsHash: session == null && skills != null
                ? CodexSkills.hashOf(skills)
                : null,
            leftOutHash: leaving.leftOut.hash,
          ),
          move: wait == null ? 'launch' : 'bringIn',
          cause: Cause(
            by,
            member == null ? 'a chat' : 'member ${member.name}',
          ),
        ),
      );
    } finally {
      if (session != null) _bringing.remove(session);
    }
    // Its projection, as [start] keeps each row.
    _chats[chat.id!] = chat.copyWith(agentRecord: null);
    _launching.add(chat.id!);
    // What its process ran with, which the wait reads while it runs
    // (S48): a session running outside always waits.
    LaunchChoices? commandLine;
    if (session != null) {
      onChat?.call(
        chat.id!,
        BringInOutcome.broughtIn,
        wait ?? ComingIn.loading,
      );
    }
    // Shown from the request on, while its session waits.
    final shown = wait != null;
    if (shown) {
      _announce(chat);
      try {
        commandLine = await _waitToComeIn(
          chat.id!,
          session!,
          kind: request.kind,
          member: member,
          run: fresh!.run,
          open: fresh.open,
        );
      } on Object catch (error) {
        throw _agentError(error) ?? error;
      }
    }
    if (fresh != null) {
      await _keepSessionChoices(chat.id!, fresh.found.path, commandLine);
    }
    final kept = _chats[chat.id!]!;
    final recipe = LaunchRecipe.forAgent(
      kind: request.kind,
      chatId: chat.id!,
      hooksDirectory: hooksDirectory,
      model: kept.model,
      effort: kept.effort,
      permissionMode: kept.permissionMode,
      session: session,
      cwd: chat.cwd,
      instructions: chat.roleBody,
      token: token,
      // The quiet skill for the agent you talk to, never a member.
      quiet: chat.coordinatorChatId == null,
      codexSkills: skills,
      leftOut: leaving.leftOut,
      hooksSettings: leaving.hooksSettings,
    );
    // The first task goes in once the agent is ready, not in argv (§8.3),
    // kept on disk until then (§6), its images saved in the chat's folder,
    // each path on a line of its own after its words (S72); a coordinator's
    // typed as its mail, as from its terminal (S120).
    if ((request.task?.isNotEmpty ?? false) || firstImages.isNotEmpty) {
      try {
        await _hold(
          chat.id!,
          ChatImages.messageWith(
            request.task ?? '',
            firstImages.isEmpty ? const [] : _saveImages(chat.id!, firstImages),
          ),
          caller: taskFrom,
        );
      } on Object {
        _launching.remove(chat.id);
        _chats.remove(chat.id);
        await _deleteChat(chat);
        rethrow;
      }
    }
    if (session != null) {
      // From here until hc answers, the row holds the session whatever the
      // chat's end: a lost answer, or a restart while the launch waits,
      // leaves hc free to run it still (§8.5).
      try {
        await _setUnanswered(chat.id!, true);
      } on Object catch (error) {
        _launching.remove(chat.id);
        _dropHeld(chat.id!);
        if (shown) {
          await _didNotComeIn(chat.id!, error);
        } else {
          _chats.remove(chat.id);
          await _deleteChat(chat);
        }
        rethrow;
      }
    }
    // A label that came while the server looked, read with nothing awaited
    // before the launch: never two agents on one session (§8.5).
    final labelled = session == null ? null : _labelHolderOf(session);
    if (labelled != null) {
      _launching.remove(chat.id);
      final error = AgentException(
        kind: AgentErrorKind.invalid,
        message: 'session $session is $labelled',
      );
      if (shown) {
        // It never ran: the hold ends with the chat.
        await _setUnanswered(chat.id!, false);
        await _didNotComeIn(chat.id!, error);
      } else {
        _chats.remove(chat.id);
        await _deleteChat(chat);
      }
      throw error;
    }
    // A session's agent shows once it loaded the session (§8.5): out of the
    // fleet until then.
    if (session != null) _loading.add(chat.id!);
    final HcTerminal terminal;
    try {
      terminal = await gateway.run(
        argv: recipe.argv,
        cwd: cwd,
        env: recipe.env,
        labels: recipe.labels,
        // One dropped onto its coordinator, a child of that one's agent,
        // in now (S100).
        parent: member == null
            ? null
            : member.parent ?? _liveAgentOf(member.coordinatorChatId)?.id,
        outliveParent: member != null,
        noNotify: member != null,
        timeout: runTimeout,
      );
    } on Object catch (error) {
      _launching.remove(chat.id);
      _loading.remove(chat.id);
      if (_refused(error)) {
        _dropHeld(chat.id!);
        if (shown) {
          // Shown since the request, and its session stopped outside: it
          // stays, ended, and hc's refusal ends its hold.
          await _setUnanswered(chat.id!, false);
          await _didNotComeIn(chat.id!, error);
        } else {
          _chats.remove(chat.id);
          await _deleteChat(chat);
        }
        throw _agentError(error) ?? error;
      }
      return (
        outcome: BringInOutcome.broughtIn,
        agent: await _lost(chat.id!, error),
      );
    }
    // In only once loaded (§8.5): a resume that fails takes its chat and
    // its terminal with it.
    if (session != null) {
      final failure = await _loadOf(terminal, request.kind, session);
      if (failure != null) {
        await _notLoaded(chat, terminal.address, failure, shown: shown);
        throw failure;
      }
    }
    _launching.remove(chat.id);
    // Only the address: the terminal may have ended already, and its end
    // writes endedAt on its own. In, its session comes no longer (S100).
    List<Column> launched(ChatTable t) => [
      t.hcAddress,
      t.launchUnanswered,
      t.comingIn,
    ];
    final Chat stored;
    try {
      stored = await withSession(
        (db) => _writeState(
          db,
          chat.copyWith(
            hcAddress: terminal.address,
            launchUnanswered: false,
            comingIn: null,
          ),
          columns: launched,
          move: 'launched',
          cause: const Cause(Asker.hc, 'its terminal'),
        ),
      );
    } on Object {
      _loading.remove(chat.id);
      rethrow;
    }
    _chats[chat.id!] = AgentRows.withWritten(
      _chats[chat.id!]!.copyWith(
        hcAddress: terminal.address,
        launchUnanswered: false,
        comingIn: null,
      ),
      stored,
      launched,
    );
    // Loaded, its agent joins the fleet as hc reports it now.
    final joined = _loading.remove(chat.id);
    if (joined) {
      if (gateway.terminals[terminal.address] case final now?) _update(now);
    }
    // Its row now says it had a terminal (S32), also when the terminal's
    // end was told before this.
    _announce(_chats[chat.id!]!);
    // An end the wait held from the chat ends it now.
    if (joined && !await _stillRuns(terminal.address)) await _ended(chat.id);
    _stopSeconds();
    return (
      outcome: BringInOutcome.broughtIn,
      agent: _viewFor(terminal, chat.id!),
    );
  }

  /// [terminal]'s view in the fleet, or as it would be there as [chatId]'s
  /// agent.
  AgentView _viewFor(HcTerminal terminal, int chatId) =>
      _views[terminal.address] ??
      agentViewOf(
        terminal,
        chatId: chatId,
        now: _now(),
        attentionAfter: attentionAfter,
        dialogAfter: dialogAfter,
        movedPastAfter: movedPastAfter,
      );

  /// Writes to [chatId]'s row whether hc has yet to answer its launch.
  /// A failed write to clear it is logged: the hold stays, the safe way.
  Future<void> _setUnanswered(int chatId, bool unanswered) async {
    final chat = _chats[chatId];
    if (chat == null) return;
    final Chat stored;
    try {
      stored = await withSession(
        (db) => _writeState(
          db,
          chat.copyWith(launchUnanswered: unanswered),
          columns: (t) => [t.launchUnanswered],
          move: unanswered ? 'launchSent' : 'launchAnswered',
          cause: unanswered
              ? const Cause(Asker.server, 'its launch')
              : const Cause(Asker.hc, 'its answer'),
        ),
      );
    } on Object catch (error) {
      if (unanswered) rethrow;
      _log('could not clear chat $chatId\'s unanswered launch: $error');
      return;
    }
    _chats[chatId] = AgentRows.withWritten(
      _chats[chatId]!.copyWith(launchUnanswered: unanswered),
      stored,
      (t) => [t.launchUnanswered],
    );
  }

  /// Waits for [launched]'s agent to load [session] (§8.5, In only once
  /// loaded): Claude once its SessionStart hook labelled its terminal with
  /// the session, Codex once a process of its terminal holds the thread's
  /// writer lock. Null once it has. Else why not, with the agent's last
  /// words on its screen where it shows any: another process holds the
  /// thread (`running`, as [_heldElsewhere]), as Codex Desktop's daemon may
  /// take it after the check before the launch; its terminal ended or went
  /// first, or [loadWait] passed (`failed`). Throws [AgentException]
  /// `unavailable` when the server stops meanwhile, leaving the chat to a
  /// restart, as a lost answer is.
  Future<AgentException?> _loadOf(
    HcTerminal launched,
    AgentKind kind,
    String session,
  ) async {
    final outside = this.outside!;
    final address = launched.address;
    final agent = kind == AgentKind.codex ? 'Codex' : 'Claude';
    final waited = Stopwatch()..start();
    var seen = false;
    // A look at each change hc tells, and every [_loadPoll]: no process
    // tells its hold of a lock.
    var changed = Completer<void>();
    final changes = gateway.changes.listen((_) {
      if (!changed.isCompleted) changed.complete();
    });
    try {
      while (true) {
        final mirrored = gateway.terminals[address];
        seen = seen || mirrored != null;
        final terminal = mirrored ?? launched;
        if (kind == AgentKind.codex) {
          final holders = outside.codexHolders(session);
          final pid = terminal.pid;
          // Without its process's pid, a holder after the check is its own.
          if (holders.any(
            (holder) => pid == null || outside.runsUnder(holder, pid),
          )) {
            return null;
          }
          if (holders.isNotEmpty) return _heldElsewhere(session, holders);
        } else if (terminal.labels.containsKey('ruddr.s.$session')) {
          return null;
        }
        if (_closed) {
          throw AgentException(
            kind: AgentErrorKind.unavailable,
            message: 'the server stopped while $agent loaded session $session',
          );
        }
        final ended = !terminal.live || (seen && mirrored == null);
        if (ended || waited.elapsed >= loadWait) {
          final words = await _lastWords(address);
          return AgentException(
            kind: AgentErrorKind.failed,
            message: [
              ended
                  ? '$agent ended before it loaded session $session'
                  : '$agent didn\'t load session $session within '
                        '${loadWait.inSeconds} s',
              ?words,
            ].join(': '),
          );
        }
        await changed.future.timeout(_loadPoll, onTimeout: () {});
        changed = Completer<void>();
      }
    } finally {
      await changes.cancel();
    }
  }

  /// How often a Codex agent's hold of its thread is read while it loads.
  static const _loadPoll = Duration(milliseconds: 100);

  /// The last line [address]'s screen shows, as the agent's own words for
  /// why it stopped short of its session; null when it shows none, or its
  /// screen can't be read.
  Future<String?> _lastWords(String address) async {
    try {
      final screen = await gateway.read(address);
      final last = screen.text
          .split('\n')
          .map((line) => line.trim())
          .lastWhere((line) => line.isNotEmpty, orElse: () => '');
      return last.isEmpty ? null : last;
    } on Object catch (error) {
      _log('could not read $address\'s screen: $error');
      return null;
    }
  }

  /// Undoes [chat]'s bring-in, whose agent at [address] didn't load its
  /// session for [why] (§8.5): stops and removes that terminal, the one it
  /// started alone, and deletes the chat. One [shown] since the request,
  /// its session stopped outside, stays ended instead, saying why, as when
  /// hc refuses its launch.
  Future<void> _notLoaded(
    Chat chat,
    String address,
    AgentException why, {
    required bool shown,
  }) async {
    final chatId = chat.id!;
    _log('chat $chatId\'s agent didn\'t load its session: ${why.message}');
    _launching.remove(chatId);
    if (!shown) _chats.remove(chatId);
    try {
      if (gateway.terminals[address]?.live ?? true) {
        await gateway.kill(address);
      }
    } on Object catch (error) {
      _log('could not stop $address: $error');
    }
    try {
      await gateway.rm(address);
    } on Object catch (error) {
      _log('could not remove $address: $error');
    }
    try {
      if (shown) {
        await _setUnanswered(chatId, false);
        await _didNotComeIn(chatId, why);
      } else {
        await _deleteChat(chat);
      }
    } finally {
      _loading.remove(chatId);
    }
  }

  /// Refuses Codex's thread [session] while a process holds it (§8.5, A
  /// Codex session another process holds): a resume of it would load
  /// nothing.
  void _refuseIfHeld(String session) {
    final holders = outside!.codexHolders(session);
    if (holders.isNotEmpty) throw _heldElsewhere(session, holders);
  }

  /// The refusal of Codex's thread [session], which [holders] hold, such as
  /// Codex Desktop's daemon (§8.5): never stopped or asked here.
  AgentException _heldElsewhere(String session, List<int> holders) {
    _log(
      'Codex thread $session is held by process'
      '${holders.length == 1 ? '' : 'es'} ${holders.join(', ')}',
    );
    return AgentException(
      kind: AgentErrorKind.running,
      message: 'it\'s open elsewhere: close it there first',
    );
  }

  /// Waits for the chat rows and hc's first snapshot, as a launch does:
  /// what a call of the agents' CLI reads its caller and team from (§20).
  /// Throws [AgentException] `unavailable` as [launch] does.
  Future<void> untilRead() => _readBoth();

  /// Waits for what tells who holds a session (§8.5): the chat rows, and
  /// hc's first snapshot, whose labels a terminal got while the server was
  /// away. Throws [AgentException] `unavailable` when the server stops
  /// first, or when hc's first try gave no snapshot: none reaches it.
  Future<void> _readBoth() async {
    if (!_isLoaded) await loaded;
    if (gateway.synced) return;
    if (!await gateway.firstTry && !gateway.synced) {
      throw AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'hc hasn\'t told this server its terminals yet',
      );
    }
  }

  /// [value], or null when it is empty.
  static String? _given(String? value) =>
      value == null || value.isEmpty ? null : value;

  /// The role [name] a launch in [cwd] starts in, as its file holds it now
  /// (§19): its project's own when it has one, else yours (S101). A
  /// member's project is its coordinator's.
  Future<RoleFile> _roleOf(
    String name,
    LaunchRequest request, {
    required String cwd,
    required int? coordinatorChatId,
  }) async {
    if (request.session != null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'a session comes in without a role',
      );
    }
    final roles = this.roles;
    if (roles == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'this server keeps no roles',
      );
    }
    final projectId = coordinatorChatId != null
        ? _chats[coordinatorChatId]?.projectId
        : await _projectHolding(cwd);
    return roles.read(
      name,
      project: projectId == null ? null : await templatesOf(projectId),
    );
  }

  /// The role [name] a member brought in is recorded in (S54), as its file
  /// holds it now, its coordinator's project's own when it has one: what
  /// it leaves out from its first launch (S121), its instructions coming
  /// from its next. Null for none, or a file that can't be read, which is
  /// logged.
  Future<AgentRole?> _recordedRole(String? name, int? coordinatorChatId) async {
    try {
      return (await _roleFileOf(
        name,
        coordinatorChatId == null ? null : _chats[coordinatorChatId]?.projectId,
      ))?.role;
    } on Object catch (error) {
      _log('could not read role $name: $error');
      return null;
    }
  }

  /// The project that holds [cwd], none made for it; null for none, or
  /// when it can't be found, which is logged.
  Future<int?> _projectHolding(String cwd) async {
    final projectHeld = this.projectHeld;
    if (projectHeld == null) return null;
    try {
      return await projectHeld(cwd);
    } on Object catch (error) {
      _log('could not find the project of $cwd: $error');
      return null;
    }
  }

  /// Project [projectId]'s folder, where its own roles and team templates
  /// are (S101; Roles); null without [projectFolder], or for no such
  /// project.
  Future<String?> templatesOf(int projectId) async =>
      await projectFolder?.call(projectId);

  /// The folder of the project that holds [cwd], as a launch there finds
  /// its roles ([templatesOf]); null for no project yet.
  Future<String?> templatesFor(String cwd) async {
    final projectId = await _projectHolding(_folderOf(cwd));
    return projectId == null ? null : templatesOf(projectId);
  }

  /// The checks of a session coming in (§8.5), which hold it from here:
  /// what the chat that holds it, if one does, comes to ([_heldBy]); else
  /// its transcript in [cwd], and whether it runs: for Claude as its
  /// records say, for Codex whether a process holds it. [waiting], as the
  /// app's Bring in does (S100), a Codex thread another process holds
  /// comes in once it lets go, where it's refused otherwise.
  Future<_BringIn> _toBringIn(
    LaunchRequest request,
    String cwd,
    String session, {
    bool waiting = false,
  }) async {
    AgentException refused(AgentErrorKind kind, String message) =>
        AgentException(kind: kind, message: message);
    final outside = this.outside;
    if (outside == null) {
      throw refused(
        AgentErrorKind.invalid,
        'this server reads no agent\'s sessions',
      );
    }
    if ((request.task?.isNotEmpty ?? false) ||
        (request.images?.isNotEmpty ?? false)) {
      throw refused(
        AgentErrorKind.invalid,
        'a session comes in without a first message',
      );
    }
    if (!OutsideSessions.sessionIdPattern.hasMatch(session)) {
      throw refused(AgentErrorKind.invalid, 'not a session id: $session');
    }
    final kind = request.kind;
    if (kind == AgentKind.codex && (request.stop ?? false)) {
      throw refused(
        AgentErrorKind.invalid,
        'Codex keeps no record of a running session: stop it where it '
        'runs, then bring it in',
      );
    }
    if (_bringing.contains(session)) {
      throw refused(
        AgentErrorKind.invalid,
        'session $session is coming in already',
      );
    }
    _bringing.add(session);
    try {
      if (await _heldBy(session, kind, cwd) case final held?) return held;
      final found = await outside.find(kind, cwd, session);
      if (found == null) {
        throw refused(AgentErrorKind.notFound, 'no session $session in $cwd');
      }
      if (kind != AgentKind.claude) {
        if (waiting) {
          return _Coming(
            found,
            null,
            open: outside.codexHolders(session).isNotEmpty,
          );
        }
        _refuseIfHeld(session);
        return _Coming(found, null);
      }
      final run = (await outside.claudeRuns()).of(session);
      switch (run.state) {
        case SessionState.notRunning:
          return _Coming(found, null);
        case SessionState.runningIdle || SessionState.runningBusy
            when request.stop ?? false:
          return _Coming(found, run);
        case SessionState.runningIdle || SessionState.runningBusy:
          final doing = run.state == SessionState.runningIdle ? 'idle' : 'busy';
          throw refused(
            AgentErrorKind.running,
            'session $session runs in process ${run.pid}, $doing: stop it '
            'there, or bring it in with stop',
          );
        // Codex's alone.
        case SessionState.unknown || SessionState.open:
          throw refused(
            AgentErrorKind.running,
            'can\'t tell whether session $session runs: '
            '${run.unknownBecause}',
          );
      }
    } on Object {
      _bringing.remove(session);
      rethrow;
    }
  }

  /// What a bring-in of [session], of [kind] in [cwd], comes to when a chat
  /// holds it (§8.5), or null when none does: the chat's live agent when hc
  /// reports one, adopted if the chat was waiting on it or its own ended; a
  /// replay of the chat's launch when hc never answered it and nothing tells
  /// it ran. A repeat names the chat's folder and kind: one naming another
  /// is refused, as a session whose transcript isn't in that folder is, and
  /// a Codex thread another process holds is refused before the replay, as
  /// [_toBringIn] refuses it. Throws the refusal otherwise.
  Future<_BringIn?> _heldBy(String session, AgentKind kind, String cwd) async {
    final holder = await _holderOf(session);
    if (holder == null) return null;
    AgentException refused() => AgentException(
      kind: AgentErrorKind.invalid,
      message: 'session $session is $holder',
    );
    final labelled = _labelledWith(session);
    final row = _rowHolderOf(session);
    final chatId =
        row?.id ??
        (labelled == null ? null : chatIdOf(labelled)) ??
        await _transcriptHolderOf(session);
    final chat = _chats[chatId];
    if (chat != null && (chat.agentKind != kind || chat.cwd != cwd)) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no session $session in $cwd',
      );
    }
    if (chat == null || _launching.contains(chat.id)) throw refused();
    // Its agent runs: the chat's own terminal, or the one hc reports for it.
    final own = gateway.terminals[chat.hcAddress ?? ''];
    final reported = _reportedFor(chat.id!);
    final running = [
      own,
      reported,
      labelled,
    ].where((terminal) => terminal?.live ?? false).firstOrNull;
    if (running != null && chatIdOf(running) == chat.id) {
      // One it waited on, or a late one after its own ended, becomes its own.
      if (running.address != chat.hcAddress) {
        await _adopt(running, replacing: true);
      }
      final address = _chats[chat.id]?.hcAddress;
      final agent = switch (gateway.terminals[address ?? '']) {
        final adopted? when adopted.live => adopted,
        _ => running,
      };
      return _AlreadyIn(_viewFor(agent, chat.id!));
    }
    if (chat != row ||
        !chat.launchUnanswered ||
        chat.agentKind != kind ||
        labelled != null ||
        reported != null) {
      throw refused();
    }
    if (kind == AgentKind.claude) {
      final run = (await outside!.claudeRuns()).of(session);
      if (run.state != SessionState.notRunning) throw refused();
    } else {
      _refuseIfHeld(session);
    }
    // Read again with nothing awaited before the replay.
    if (_launching.contains(chat.id) ||
        _reportedFor(chat.id!) != null ||
        _labelledWith(session) != null ||
        !(_chats[chat.id]?.launchUnanswered ?? false)) {
      throw refused();
    }
    return _Stuck(_chats[chat.id]!);
  }

  /// Launches [chat] again, its launch of [session] stuck (§8.5): with the
  /// same labels and its role's instructions (§19), in its folder, the hold
  /// on the session kept until hc answers or its terminal joins it. A
  /// refusal leaves the chat as it was, since its first launch may still
  /// run; a lost answer keeps it as [launch] does. Returns the agent hc ran.
  ///
  /// With [loads], as a session coming in after its wait (S100), its agent
  /// stays out of the fleet until it loaded the session (§8.5, In only once
  /// loaded); one that doesn't ends the chat, saying why, its terminal
  /// stopped and removed, as a launch's that doesn't load, and throws why.
  Future<AgentView> _replay(
    Chat chat,
    LaunchRequest request,
    String session, {
    String? because,
    bool loads = false,
  }) async {
    final chatId = chat.id!;
    _launching.add(chatId);
    if (loads) _loading.add(chatId);
    try {
      return await _replayed(chat, request, session, because, loads);
    } on _NotLoaded catch (failed) {
      // Its agent never ran it: the row names no terminal, so the chat
      // holds the session no more, and its rail says it stopped.
      await _forgetTerminal(chatId);
      await _notLoaded(
        _chats[chatId] ?? chat,
        failed.address,
        failed.why,
        shown: true,
      );
      throw failed.why;
    } finally {
      if (loads) _loading.remove(chatId);
    }
  }

  /// Writes that [chatId]'s row names no terminal, its revival's agent
  /// having never loaded its session (S100). A failed write is logged:
  /// what's in memory says it.
  Future<void> _forgetTerminal(int chatId) async {
    final chat = _chats[chatId];
    if (chat == null) return;
    final asked = _chats[chatId] = chat.copyWith(hcAddress: null);
    try {
      final stored = await withSession(
        (db) => _writeState(
          db,
          asked,
          columns: (t) => [t.hcAddress],
          move: 'terminalForgotten',
          cause: const Cause(Asker.server, 'its session never loaded'),
        ),
      );
      if (_chats[chatId] case final now?) {
        _chats[chatId] = AgentRows.withWritten(
          now,
          stored,
          (t) => [t.hcAddress],
          asked: asked,
        );
      }
    } on Object catch (error) {
      _log('could not clear chat $chatId\'s terminal: $error');
    }
  }

  /// [_replay]'s launch, its agent loading [session] first with [loads].
  Future<AgentView> _replayed(
    Chat chat,
    LaunchRequest request,
    String session,
    String? because,
    bool loads,
  ) async {
    final chatId = chat.id!;
    _log(
      because ??
          'chat $chatId\'s launch of session $session had no answer and hc '
              'shows nothing of it: launching it again',
    );
    // What it leaves out as its role's file says now (S121), read before
    // its token is made.
    final leaving = await _leavingOut(
      chat.agentKind,
      (await _roleNow(chat)).role,
    );
    // A token of its own, made with the secret the row has kept since its
    // insert or its load, so it holds on disk before its agent can call,
    // with nothing awaited; the first launch's holds as well, should hc run
    // that one after all (§20). Only the latest's hash goes on the row: with
    // the revival, or once hc's answer is lost. A refusal puts the first
    // launch's back, since that launch may still run.
    final token = newToken(_secure, _chats[chatId]!.tokenSecret!);
    final firstToken = _chats[chatId]!.tokenHash;
    _chats[chatId] = _chats[chatId]!.copyWith(tokenHash: tokenHashOf(token));
    // As its launch ran (§8.5): what the chat kept, else what the repeat
    // names, for a chat from before it kept them.
    final kept = _chats[chatId]!;
    // A member's, as a child of its coordinator's terminal (S54).
    final coordinator = chat.coordinatorChatId;
    final parent = coordinator == null ? null : agentOf(coordinator);
    final recipe = LaunchRecipe.forAgent(
      kind: chat.agentKind,
      chatId: chatId,
      hooksDirectory: hooksDirectory,
      model: kept.launchKept ? kept.model : _given(request.model),
      effort: kept.launchKept ? kept.effort : _given(request.effort),
      permissionMode: kept.launchKept ? kept.permissionMode : null,
      session: session,
      cwd: chat.cwd,
      // Its role's body as it was first launched with it (§19).
      instructions: chat.roleBody,
      token: token,
      quiet: chat.coordinatorChatId == null,
      codexSkills: _skillsFor(chat.agentKind, chat.coordinatorChatId),
      leftOut: leaving.leftOut,
      hooksSettings: leaving.hooksSettings,
    );
    final HcTerminal terminal;
    try {
      terminal = await _revive(
        chatId,
        run: () => gateway.run(
          argv: recipe.argv,
          cwd: chat.cwd,
          env: recipe.env,
          labels: recipe.labels,
          parent: parent != null && parent.live ? parent.id : null,
          outliveParent: coordinator != null,
          noNotify: coordinator != null,
          timeout: runTimeout,
        ),
        // One that loads it is coming in until it has (S100); its hash is
        // of what it left out (S121, S124).
        revived: (chat, address) => chat.copyWith(
          hcAddress: address,
          launchUnanswered: false,
          endedAt: null,
          comingIn: loads ? ComingIn.loading : null,
          leftOutHash: leaving.leftOut.hash,
        ),
        columns: (t) => [
          t.hcAddress,
          t.launchUnanswered,
          t.endedAt,
          t.comingIn,
          t.leftOutHash,
        ],
        // Loaded, it comes no longer, and its agent joins the fleet as hc
        // reports it now.
        joined: !loads
            ? null
            : (terminal) async {
                final failure = await _loadOf(
                  terminal,
                  chat.agentKind,
                  session,
                );
                if (failure != null) {
                  throw _NotLoaded(terminal.address, failure);
                }
                await _setComing(chatId, null);
                _loading.remove(chatId);
                if (gateway.terminals[terminal.address] case final now?) {
                  _update(now);
                }
              },
      );
    } on _NotRun catch (failed) {
      final error = failed.error;
      if (_refused(error)) {
        if (_chats[chatId] case final now?) {
          _chats[chatId] = now.copyWith(tokenHash: firstToken);
        }
        throw _agentError(error) ?? error;
      }
      try {
        await withSession(
          (db) => Chat.db.updateRow(
            db,
            _chats[chatId]!,
            columns: (t) => [t.tokenHash],
          ),
        );
      } on Object catch (writeError) {
        _log('could not record chat $chatId\'s new token: $writeError');
      }
      return _lost(chatId, error);
    }
    return _viewFor(terminal, chatId);
  }

  /// Runs [chatId]'s agent again with [run], marked launching, and joins
  /// its terminal to the chat, the row taking [revived]'s [columns] and its
  /// token's hash (§8.5): a bring-in's replay of a stuck launch, or a
  /// resume (§21). Its launching mark goes once hc answered and the row
  /// holds the terminal; then [joined] runs with it, before an end it saw
  /// ends the chat. Throws [_NotRun] with what [run] threw, and what
  /// [joined] throws.
  ///
  /// The terminals whose end the server sees until the revival is written:
  /// the chat has no terminal then, so their end ends nothing. A resync's
  /// snapshot is the whole truth: a terminal known before that it doesn't
  /// list has ended too. A terminal is known from every source the revival
  /// learns one from: the mirror as it starts, each added or changed event,
  /// each resync's snapshot, and the run's reply. Its own among them ends
  /// the chat once the row holds it, and any other hc reported for the
  /// chat is a second one then (§8.5).
  Future<HcTerminal> _revive(
    int chatId, {
    required Future<HcTerminal> Function() run,
    required Chat Function(Chat chat, String address) revived,
    required List<Column> Function(ChatTable t) columns,
    Future<void> Function(HcTerminal terminal)? joined,
  }) async {
    final ended = <String>{};
    final known = gateway.terminals.keys.toSet();
    final ends = gateway.changes.listen((change) {
      switch (change) {
        case HcAdded(:final terminal) || HcChanged(:final terminal):
          known.add(terminal.address);
          if (!terminal.live) ended.add(terminal.address);
        case HcRemoved(:final terminal):
          known.remove(terminal.address);
          ended.add(terminal.address);
        case HcResync(:final terminals):
          ended.addAll([
            for (final address in known)
              if (!terminals.containsKey(address)) address,
            for (final terminal in terminals.values)
              if (!terminal.live) terminal.address,
          ]);
          known
            ..clear()
            ..addAll(terminals.keys);
      }
    });
    final HcTerminal terminal;
    try {
      terminal = await run();
    } on Object catch (error) {
      unawaited(ends.cancel());
      _launching.remove(chatId);
      throw _NotRun(error);
    }
    // The reply names it even when every event of it was missed.
    known.add(terminal.address);
    if (!terminal.live) ended.add(terminal.address);
    // From here only its terminal ends the chat. An end already being
    // written, as when the wait for the first launch's terminal ran out
    // while hc ran this one, is written and shows first: the chat comes
    // back after it, in its row as in what shows (§12.3).
    _unclaimed.remove(chatId)?.cancel();
    final Chat stored;
    try {
      if (_endWrites[chatId] case final ending?) await ending;
      stored = await withSession(
        (db) => _writeState(
          db,
          revived(_chats[chatId]!, terminal.address),
          columns: (t) => [...columns(t), t.tokenHash],
          move: 'revived',
          cause: const Cause(Asker.hc, 'its terminal'),
        ),
      );
    } finally {
      _launching.remove(chatId);
      unawaited(ends.cancel());
    }
    // Merged into the row as it is now: a rename may have landed meanwhile.
    _chats[chatId] = AgentRows.withWritten(
      revived(_chats[chatId]!, terminal.address),
      stored,
      columns,
    );
    _announce(_chats[chatId]!);
    await joined?.call(terminal);
    // A terminal that ended or went before the revival was written, its
    // end read while the chat had no terminal, ends the chat now, as any
    // terminal that ends does.
    if (ended.contains(terminal.address) ||
        !await _stillRuns(terminal.address)) {
      await _ended(chatId);
    }
    _stopSeconds();
    return terminal;
  }

  /// Whether the terminal at [address] still runs: as the mirror shows it,
  /// else as hc answers for it, gone when hc no longer has it. A read that
  /// fails tells nothing: it runs as far as anyone knows, for a terminal
  /// whose end the server hasn't seen.
  Future<bool> _stillRuns(String address) async {
    if (gateway.terminals[address] case final known?) return known.live;
    try {
      return (await gateway.get(address)).live;
    } on HcException catch (error) {
      if (error.kind == 'not_found') return false;
      _log('could not tell whether $address runs: $error');
      return true;
    } on Object catch (error) {
      _log('could not tell whether $address runs: $error');
      return true;
    }
  }

  /// What holds [session] (§8.5), as "chat 12's", or null: a terminal of
  /// the app labelled with it, a chat whose row brings it in, or a chat's
  /// transcript row.
  Future<String?> _holderOf(String session) async {
    final held = _labelHolderOf(session) ?? _chatHolderOf(session);
    if (held != null) return held;
    final chatId = await _transcriptHolderOf(session);
    return chatId == null ? null : 'chat $chatId\'s';
  }

  /// The chat whose transcript row names [session], or null.
  Future<int?> _transcriptHolderOf(String session) async {
    final row = await withSession(
      (db) => ChatTranscript.db.findFirstRow(
        db,
        where: (t) => t.sessionId.equals(session),
      ),
    );
    return row?.chatId;
  }

  /// The app's terminal labelled with [session], or null: read from the
  /// mirror, with nothing awaited.
  HcTerminal? _labelledWith(String session) => gateway.terminals.values
      .where((terminal) => terminal.labels.containsKey('ruddr.s.$session'))
      .firstOrNull;

  /// The app's terminal labelled with [session], as its holder, or null:
  /// read from the mirror, with nothing awaited.
  String? _labelHolderOf(String session) {
    for (final terminal in gateway.terminals.values) {
      if (!terminal.labels.containsKey('ruddr.s.$session')) continue;
      final chatId = chatIdOf(terminal);
      return _chats.containsKey(chatId)
          ? 'chat $chatId\'s'
          : 'running in the app\'s terminal ${terminal.address}';
    }
    return null;
  }

  /// The chat whose row brings [session] in and still holds it, as its
  /// holder, or null: "coming in already" while that chat's launch hasn't
  /// had hc's answer, as while the session stops outside.
  String? _chatHolderOf(String session) => switch (_rowHolderOf(session)) {
    null => null,
    final chat when _launching.contains(chat.id) => 'coming in already',
    final chat => 'chat ${chat.id}\'s',
  };

  /// The chat whose row brings [session] in and still holds it, or null.
  Chat? _rowHolderOf(String session) => _chats.values
      .where((chat) => chat.sessionId == session && _holds(chat))
      .firstOrNull;

  /// Whether [chat] holds the session its row names: until it ends, and
  /// after, once its agent ran; one that ended before its agent ran, as a
  /// failed stop or a restart during the wait leaves it, holds it no more,
  /// unless hc reports a terminal for it, or hc has yet to answer its
  /// launch and may still run it ([Chat.launchUnanswered]), across
  /// restarts too.
  bool _holds(Chat chat) =>
      chat.endedAt == null ||
      chat.hcAddress != null ||
      chat.launchUnanswered ||
      _reportedFor(chat.id!) != null;

  /// The sessions no chat holds, of [kind] in [folder] (§8.5): the newest
  /// first, at most 20, each with its first message and when it was last
  /// written, and for Claude whether it runs.
  ///
  /// Throws [AgentException] `invalid` for an unknown kind, a folder that
  /// isn't there, or a server that reads no agent's sessions. While the
  /// server starts, it waits for the chat rows and hc's first snapshot, and
  /// fails as `unavailable` when hc's first try gives none.
  Future<List<AgentSession>> sessions(AgentKind kind, String folder) async {
    await _readBoth();
    final outside = this.outside;
    final cwd = _folderOf(folder);
    if (kind == AgentKind.unknown ||
        outside == null ||
        !cwd.startsWith('/') ||
        !Directory(cwd).existsSync()) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: switch (kind) {
          AgentKind.unknown => 'unknown agent kind',
          _ when outside == null => 'this server reads no agent\'s sessions',
          _ => 'no folder at $cwd',
        },
      );
    }
    final held = await heldSessions();
    return outside.list(kind, cwd, held: held.contains);
  }

  /// The sessions the app holds (§8.5), which no bring-in lists: those
  /// coming in, a chat's, one a terminal of the app's labels, and every one
  /// a chat's transcripts name.
  Future<Set<String>> heldSessions() async => {
    ..._bringing,
    for (final chat in _chats.values)
      if (chat.sessionId case final session? when _holds(chat)) session,
    for (final terminal in gateway.terminals.values)
      for (final label in terminal.labels.keys)
        if (label.startsWith('ruddr.s.')) label.substring('ruddr.s.'.length),
    for (final row in await withSession((db) => ChatTranscript.db.find(db)))
      row.sessionId,
  };

  /// Stops [session] where it runs, as [run] first found it (§8.5): once
  /// its record says it's idle, ends the process the record names, and
  /// waits for it to go. Only that process, only while it is the one the
  /// record names, and only while the record, read at once before the
  /// signal, says it's idle; the terminal it ran in stays.
  Future<void> _stopOutside(int chatId, String session, ClaudeRun run) async {
    final outside = this.outside!;
    _waiting[chatId] = _tell(
      chatId,
      'bring',
      run.state == SessionState.runningBusy
          ? 'This session runs outside the app: it comes in here once its '
                'turn there ends'
          : 'This session runs outside the app: it stops there, then comes '
                'in here',
    );
    try {
      while (true) {
        if (_closed) {
          throw AgentException(
            kind: AgentErrorKind.unavailable,
            message: 'the server stopped while session $session ran outside',
          );
        }
        // What the record says now, never what it said before an await.
        final now = (await outside.claudeRuns()).of(session);
        switch (now.state) {
          case SessionState.notRunning:
            return;
          case SessionState.unknown || SessionState.open:
            throw AgentException(
              kind: AgentErrorKind.running,
              message:
                  'can\'t tell whether session $session runs: '
                  '${now.unknownBecause}',
            );
          case SessionState.runningBusy:
            await _setComing(chatId, ComingIn.afterTurn);
            await _poll();
          case SessionState.runningIdle:
            await _setComing(chatId, ComingIn.stopping);
            final pid = now.pid!;
            final procStart = now.procStart!;
            // Read again with nothing awaited before the signal: a turn
            // that started since keeps its process.
            if (!outside.idleNow(pid, session, procStart)) continue;
            _log('ending process $pid, which runs session $session');
            Process.killPid(pid, ProcessSignal.sigterm);
            final deadline = _now().add(stopWait);
            while (outside.startOf(pid) == procStart) {
              if (!_now().isBefore(deadline)) {
                throw AgentException(
                  kind: AgentErrorKind.running,
                  message:
                      'process $pid, which runs session $session, didn\'t '
                      'end within ${stopWait.inSeconds} s',
                );
              }
              await Future<void>.delayed(const Duration(milliseconds: 50));
            }
        }
      }
    } finally {
      _waiting.remove(chatId);
    }
  }

  /// What [session] of [kind], coming in to [chatId], waits for before it
  /// can (S100; §8.5), or null for nothing: a member's coordinator's agent
  /// not in yet; a Claude session [run] names running, which stops there;
  /// a Codex thread another process holds, [open].
  ComingIn? _waitOf({_Member? member, ClaudeRun? run, bool open = false}) {
    if (member != null && _liveAgentOf(member.coordinatorChatId) == null) {
      return ComingIn.afterCoordinator;
    }
    if (run != null) {
      return run.state == SessionState.runningBusy
          ? ComingIn.afterTurn
          : ComingIn.stopping;
    }
    return open ? ComingIn.onceClosed : null;
  }

  /// Waits until [session] of [kind], coming in to [chatId], can (S100;
  /// §8.5), the chat's row saying how it's coming: a member's until its
  /// coordinator's agent is in, then reading again how the session runs,
  /// which that wait may have changed; then a Claude session that runs, as
  /// [run] found it, until it stopped there ([_stopOutside]); a Codex
  /// thread another process holds, [open], until it lets go. Returns the
  /// choices the Claude process it stopped ran with, read from its command
  /// line while it ran (S48); null for none. Throws why it can't come in:
  /// the server stops, the coordinator's chat ends before it's in.
  Future<LaunchChoices?> _untilFree(
    int chatId,
    String session, {
    required AgentKind kind,
    _Member? member,
    ClaudeRun? run,
    bool open = false,
  }) async {
    if (member != null && _liveAgentOf(member.coordinatorChatId) == null) {
      await _untilCoordinator(chatId, member);
      final now = await _runsNow(kind, session);
      run = now.run;
      open = now.open;
    }
    if (run != null) {
      final commandLine = switch (run.pid) {
        final pid? => _commandLineOf(kind, pid),
        null => null,
      };
      await _stopOutside(chatId, session, run);
      return commandLine;
    }
    if (open) await _untilClosed(chatId, session);
    return null;
  }

  /// How [session] of [kind] runs outside now (S100): Claude's run, when
  /// its records say it runs, else null; for Codex, whether another
  /// process holds the thread. Throws [AgentException] `running` when
  /// Claude's records can't tell.
  Future<({ClaudeRun? run, bool open})> _runsNow(
    AgentKind kind,
    String session,
  ) async {
    final outside = this.outside!;
    if (kind != AgentKind.claude) {
      return (run: null, open: outside.codexHolders(session).isNotEmpty);
    }
    final now = (await outside.claudeRuns()).of(session);
    switch (now.state) {
      case SessionState.notRunning:
        return (run: null, open: false);
      case SessionState.runningIdle || SessionState.runningBusy:
        return (run: now, open: false);
      case SessionState.unknown || SessionState.open:
        throw AgentException(
          kind: AgentErrorKind.running,
          message:
              'can\'t tell whether session $session runs: '
              '${now.unknownBecause}',
        );
    }
  }

  /// [chatId]'s wait for its session to come in ([_untilFree]), which
  /// [close] wakes and lets end: a failure ends the chat with its reason,
  /// unless the server stops, which leaves the wait on its row for the next
  /// start (S100). Returns what [_untilFree] does; throws what the wait
  /// threw.
  Future<LaunchChoices?> _waitToComeIn(
    int chatId,
    String session, {
    required AgentKind kind,
    _Member? member,
    ClaudeRun? run,
    bool open = false,
  }) {
    final waiting = () async {
      try {
        return await _untilFree(
          chatId,
          session,
          kind: kind,
          member: member,
          run: run,
          open: open,
        );
      } on Object catch (error) {
        _launching.remove(chatId);
        if (!_closed) await _didNotComeIn(chatId, error);
        rethrow;
      }
    }();
    _comingWaits.add(waiting);
    unawaited(
      waiting
          .then<void>((_) {}, onError: (Object _) {})
          .whenComplete(() => _comingWaits.remove(waiting)),
    );
    return waiting;
  }

  /// A wait's next look, [sessionPoll] from now, or at once as the server
  /// stops.
  Future<void> _poll() =>
      Future.any([Future<void>.delayed(sessionPoll), _stopping.future]);

  /// Waits until [member]'s coordinator's agent is in (S100), the member
  /// coming in to [chatId] meanwhile.
  Future<void> _untilCoordinator(int chatId, _Member member) async {
    final coordinator = member.coordinatorChatId;
    if (_liveAgentOf(coordinator) != null) return;
    await _setComing(chatId, ComingIn.afterCoordinator);
    _waiting[chatId] = _tell(
      chatId,
      'bring',
      'This session comes in as a member once its coordinator is in',
    );
    try {
      while (_liveAgentOf(coordinator) == null) {
        if (_closed) {
          throw AgentException(
            kind: AgentErrorKind.unavailable,
            message: 'the server stopped while it waited for its coordinator',
          );
        }
        final chat = _chats[coordinator];
        if (chat == null ||
            (chat.endedAt != null &&
                chat.pausedAt == null &&
                chat.comingIn == null)) {
          throw AgentException(
            kind: AgentErrorKind.stopped,
            message: 'its coordinator, chat $coordinator, didn\'t come in',
          );
        }
        await _poll();
      }
    } finally {
      _waiting.remove(chatId);
    }
  }

  /// Waits until no process holds Codex's thread [session] (S100; §8.5),
  /// read as [OutsideSessions.codexHolders] reads it, never by taking its
  /// lock: once you close it where it's open, as in Codex Desktop.
  Future<void> _untilClosed(int chatId, String session) async {
    final outside = this.outside!;
    if (outside.codexHolders(session).isEmpty) return;
    await _setComing(chatId, ComingIn.onceClosed);
    _waiting[chatId] = _tell(
      chatId,
      'bring',
      'This session is open elsewhere: it comes in here once you close it '
          'there',
    );
    try {
      while (outside.codexHolders(session).isNotEmpty) {
        if (_closed) {
          throw AgentException(
            kind: AgentErrorKind.unavailable,
            message:
                'the server stopped while session $session was open '
                'elsewhere',
          );
        }
        await _poll();
      }
    } finally {
      _waiting.remove(chatId);
    }
  }

  /// Writes on [chatId]'s row how its session is coming (S100), and tells
  /// its watchers; nothing when it says so already. A failed write is
  /// logged, and what's in memory says it.
  Future<void> _setComing(int chatId, ComingIn? coming) async {
    final chat = _chats[chatId];
    if (chat == null || chat.comingIn == coming) return;
    final asked = _chats[chatId] = chat.copyWith(comingIn: coming);
    try {
      final stored = await withSession(
        (db) => _writeState(
          db,
          asked,
          columns: (t) => [t.comingIn],
          move: coming == null ? 'cameIn' : 'comingIn',
          cause: Cause(Asker.agent, coming?.name ?? 'in'),
        ),
      );
      if (_chats[chatId] case final now?) {
        _chats[chatId] = AgentRows.withWritten(
          now,
          stored,
          (t) => [t.comingIn],
          asked: asked,
        );
      }
    } on Object catch (error) {
      _log('could not write how chat $chatId\'s session is coming: $error');
    }
    if (_chats[chatId] case final now?) _announce(now);
  }

  /// Ends [chatId], whose session didn't come in for [error], telling its
  /// watchers why.
  Future<void> _didNotComeIn(int chatId, Object error) async {
    final reason = switch (error) {
      AgentException(:final message) => message,
      _ => _agentError(error)?.message ?? '$error',
    };
    _log('chat $chatId\'s session didn\'t come in: $reason');
    // No longer coming (S100), and a restart takes nothing up.
    await _setComing(chatId, null);
    // Its line and the launch's failure come once the row says it ended.
    await _ended(chatId);
    _tell(chatId, 'bring', 'The session didn\'t come in: $reason');
  }

  /// Whether hc refused a launch, so it ran nothing: an error answer, or a
  /// call that never left the server.
  static bool _refused(Object error) =>
      error is HcException || (error is HcUnavailableException && !error.sent);

  /// A launch of [chatId] whose answer from hc was lost with [error] (a
  /// timeout, a dropped connection): hc may have run it, so the chat row
  /// stays (§12.3). Its agent when hc already reported its terminal; else
  /// the terminal joins it when hc reports it, and the chat ends when none
  /// has come [attentionAfter] from now, as an agent that never reports.
  Future<AgentView> _lost(int chatId, Object error) async {
    final terminal = _reportedFor(chatId);
    if (terminal != null) {
      await _adopt(terminal);
      // A relaunch's agent, held out of the fleet while it ran (§8.6).
      if (!_views.containsKey(terminal.address)) _update(terminal);
      final view = _viewFor(terminal, chatId);
      _log(
        'hc\'s answer to chat $chatId\'s launch was lost ($error), but it '
        'reported ${terminal.address}',
      );
      return view;
    }
    _unclaimed.remove(chatId)?.cancel();
    _unclaimed[chatId] = Timer(attentionAfter, () {
      _unclaimed.remove(chatId);
      if (_chats[chatId]?.hcAddress == null && _reportedFor(chatId) == null) {
        _endChat(chatId);
      }
    });
    _announce(_chats[chatId]!);
    final cause = _agentError(error);
    throw AgentException(
      kind: cause?.kind ?? AgentErrorKind.failed,
      message:
          'hc\'s answer to the launch was lost (${cause?.message ?? error}); '
          'chat $chatId stays, and its agent joins it once hc reports it',
    );
  }

  /// The terminal hc reported for [chatId] by its `ruddr.chat` label, a
  /// live one first.
  HcTerminal? _reportedFor(int chatId) {
    final reported = [
      for (final terminal in gateway.terminals.values)
        if (chatIdOf(terminal) == chatId) terminal,
    ];
    return reported.where((terminal) => terminal.live).firstOrNull ??
        reported.firstOrNull;
  }

  /// Gives [terminal] to the chat its `ruddr.chat` names when that chat
  /// has no terminal yet: a launch whose answer hc lost (§12.3); or, when
  /// [replacing], when the chat's own has ended, as a bring-in finding it
  /// already in with a late one live does (§8.5). A chat that ended waiting
  /// for it comes back with a live one. The address is
  /// the chat's only once the row holds it: a failed write leaves the chat
  /// as it was, for the next report of the terminal to try again.
  /// Completes once the row holds it, or the write failed.
  Future<void> _adopt(HcTerminal terminal, {bool replacing = false}) async {
    final chatId = chatIdOf(terminal);
    // Whether [chat] has its terminal: one, and, when [replacing], live.
    bool has(Chat chat) =>
        chat.hcAddress != null &&
        (!replacing ||
            chat.hcAddress == terminal.address ||
            (gateway.terminals[chat.hcAddress]?.live ?? false));
    final before = _chats[chatId];
    if (chatId == null ||
        before == null ||
        has(before) ||
        // A paused chat's old terminal, ended, never joins it again.
        (before.pausedAt != null && !terminal.live) ||
        _launching.contains(chatId) ||
        !_adopting.add(chatId)) {
      return;
    }
    try {
      // An end being written lands first, so its write never follows this
      // one's; then the chat as it is.
      if (_endWrites[chatId] case final ending?) await ending;
      final chat = _chats[chatId];
      if (chat == null || has(chat)) return;
      final revived = chat.endedAt != null && terminal.live;
      // A resume whose answer hc lost: its agent joins the chat (§21). A
      // fresh start's, its mark going too (S101). Either took the role
      // its chat was given since it was made, as the run read it (S133).
      final resumed = chat.pausedAt != null && terminal.live;
      final fresh = chat.freshing && terminal.live;
      final taking = resumed || fresh ? chat.takesRole : null;
      final owed = resumed || fresh
          ? _owedBy(chat, took: taking != null, fresh: fresh)
          : chat.compactsForRole;
      List<Column> adopted(ChatTable t) => [
        t.hcAddress,
        t.launchUnanswered,
        t.comingIn,
        if (revived) t.endedAt,
        if (resumed) ...[t.pausedAt, t.resuming, t.relaunching, t.inPauseAll],
        if (fresh) t.freshing,
        if (taking != null) ...[t.role, t.takesRole, t.roleBody],
        if (resumed || fresh) t.compactsForRole,
      ];
      final Chat stored;
      try {
        stored = await withSession(
          (session) => _writeState(
            session,
            chat.copyWith(
              hcAddress: terminal.address,
              endedAt: revived ? null : chat.endedAt,
              launchUnanswered: false,
              pausedAt: resumed ? null : chat.pausedAt,
              resuming: resumed ? false : chat.resuming,
              relaunching: resumed ? false : chat.relaunching,
              inPauseAll: resumed ? false : chat.inPauseAll,
              freshing: fresh ? false : chat.freshing,
              // Its agent is in (S100).
              comingIn: null,
              role: taking == null ? chat.role : taking.role,
              takesRole: taking == null ? chat.takesRole : null,
              compactsForRole: owed,
            ),
            columns: adopted,
            move: 'adopted',
            cause: const Cause(Asker.hc, 'its terminal'),
          ),
        );
      } on Object catch (error) {
        _log('could not give ${terminal.address} to chat $chatId: $error');
        return;
      }
      final current = _chats[chatId];
      if (current == null || has(current)) return;
      _unclaimed.remove(chatId)?.cancel();
      _chats[chatId] = AgentRows.withWritten(
        current.copyWith(
          hcAddress: terminal.address,
          endedAt: revived ? null : current.endedAt,
          launchUnanswered: false,
          pausedAt: resumed ? null : current.pausedAt,
          resuming: resumed ? false : current.resuming,
          relaunching: resumed ? false : current.relaunching,
          inPauseAll: resumed ? false : current.inPauseAll,
          freshing: fresh ? false : current.freshing,
          comingIn: null,
          role: taking == null ? current.role : taking.role,
          takesRole: taking == null ? current.takesRole : null,
          compactsForRole: owed,
        ),
        stored,
        adopted,
      );
      _announce(_chats[chatId]!);
      // A resume's step ends as its terminal joins (S161, rule B).
      if (resumed) {
        if (_chats[chatId]?.pauseMarkBy case final by?
            when isResumeOperation(by)) {
          await retirePauseMark(chatId, by);
        }
      }
      if (resumed) await _resumedNow(chatId);
      if (fresh) await _freshNow(chatId);
      // A terminal that ended meanwhile ends the chat again: the row's end
      // may have been cleared by the write.
      if (!(gateway.terminals[terminal.address]?.live ?? false)) {
        _chats[chatId] = _chats[chatId]!.copyWith(endedAt: null);
        _endChat(chatId);
      }
      // Any other terminal hc reported for it is a second one now.
      _stopSeconds();
    } finally {
      _adopting.remove(chatId);
    }
  }

  /// [folder] with a leading `~` read as the server's [home], as a shell
  /// reads it; any other folder as it is.
  String _folderOf(String folder) => Repositories.withHome(folder, home);

  /// A new avatar's seed, drawn at random as the app draws one: `a` and
  /// three letters or digits.
  String _drawSeed() {
    const digits = '0123456789abcdefghijklmnopqrstuvwxyz';
    return 'a${[for (var i = 0; i < 3; i++) digits[_random.nextInt(digits.length)]].join()}';
  }

  /// Types [text] into the agent at once (`terminal.send`), whatever it is
  /// doing (D11): Claude Code and Codex queue what arrives mid-turn
  /// themselves, and the transcript shows their queue (§9.6). With
  /// [interrupt], presses the agent's stop key first, then types at once.
  ///
  /// It goes in through the agent's lane (§22), in order, never waiting
  /// for hc's answer to an earlier call, the stop key's included: Claude
  /// Code and Codex keep the queue. A send hc refuses, for a blocked agent
  /// or a launch still starting, is not sent, and fails with hc's reason.
  ///
  /// While something waits for the agent in the database, or its chat is
  /// marked pausing, it waits there too, after what came before (§21),
  /// and no key is pressed; so does yours naming a paused member of its
  /// team with an @, which resumes that one, or an ended one on the
  /// session it ran last (S111). One sent to an agent that
  /// never reported takes its place as it is sent; refused as still
  /// starting, it waits there for its readiness, as a first task does
  /// (§8.3), whatever came since. Returns whether it waits.
  ///
  /// Once it takes yours, typed or held, it clears the chat's draft (§6),
  /// unless it [keepsDraft], yours in a thread (S94); another agent's,
  /// from [caller], leaves it.
  Future<bool> send(
    String agentId,
    String text, {
    bool interrupt = false,
    String? caller,
    bool keepsDraft = false,
  }) async {
    final chatId = _agent(agentId).chatId;
    // Yours naming an ended member is kept as it wakes that one (S111).
    if (caller == null) {
      if (_holdWaking(chatId, text, keepsDraft: keepsDraft) case final held?) {
        return held;
      }
    }
    final waits = await _send(
      agentId,
      text,
      interrupt: interrupt,
      caller: caller,
    );
    if (caller == null) _tookYours(chatId, keepsDraft: keepsDraft);
    return waits;
  }

  /// Types or holds [text] for [agentId] as [send] does, its chat's draft
  /// left as it is.
  Future<bool> _send(
    String agentId,
    String text, {
    required bool interrupt,
    String? caller,
  }) async {
    final view = _agent(agentId);
    if (_waitsFor(view.chatId) ||
        (caller == null && _namedAsleep(view.chatId, text).isNotEmpty)) {
      await _holdFor(view.chatId, text, caller: caller);
      return true;
    }
    // An agent that never reported may refuse it as still starting (§8.3):
    // its place is taken as it is sent, so what comes meanwhile waits
    // behind it, and it keeps that place should hc refuse it.
    final terminal = gateway.terminals[agentId];
    final place = terminal != null && !terminal.reported
        ? _takePlace(view.chatId, text, caller: caller)
        : null;
    // Both calls go to hc now, the key first; then their answers.
    final stopped = interrupt
        ? _inLane(agentId, startsTurn: false, () => gateway.interrupt(agentId))
        : null;
    final typed = _inLane(
      agentId,
      () => gateway.send(agentId, text, caller: caller),
      going: caller == null ? _goingInFor(agentId, view.chatId, text) : null,
    );
    // Read as it was sent: readiness that overtakes the refusal changes
    // nothing.
    final starting = typed.then<bool>(
      (_) => false,
      onError: (Object error) =>
          place != null && error is HcException && error.kind == 'unavailable',
    );
    try {
      await _hc(() => Future.wait<Object?>([?stopped, typed]));
    } on Object {
      if (!await starting) {
        if (place != null) _leave(place);
        rethrow;
      }
      // Still starting, whatever came since: it waits for its readiness.
      await _holdFor(view.chatId, text, caller: caller, place: place);
      return true;
    }
    if (place != null) _leave(place);
    return false;
  }

  /// Whether what the server types for [chatId]'s agent itself, as
  /// [typeFor] does, may go in now (§21): its agent is live, and nothing
  /// waits for it in the database, its chat neither marked pausing,
  /// paused nor resuming. A paused agent, or one with no terminal, takes
  /// it once it's back and ready ([readyChats]). What [resumes] a failed
  /// turn, as AutoResume's note, goes ahead of the compaction its agent
  /// asked for (S165; [holdForCompaction]), which waits for that turn's
  /// end.
  bool takesTyping(int chatId, {bool resumes = false}) =>
      _liveAgentOf(chatId) != null && !_waitsFor(chatId, resumes: resumes);

  /// Types [text], the server's own, into [chatId]'s agent as [send]
  /// types yours, in its lane (§22): at once, mid-turn too, after what
  /// went in before, when it [takesTyping]. Never held, and never your
  /// message: it leaves the chat's draft, and resumes nobody. Returns
  /// whether hc took it; false, with nothing typed, when it doesn't take
  /// typing now.
  ///
  /// Throws [AgentException] for what hc doesn't take: a refusal, as for
  /// a blocked agent or one still starting, or an hc it can't reach; one
  /// whose answer was lost too, as hc may not have taken it.
  Future<bool> typeFor(
    int chatId,
    String text, {
    bool resumes = false,
  }) async {
    // Nothing awaited from the check to the lane: no mark gets between.
    if (!takesTyping(chatId, resumes: resumes)) return false;
    final agentId = _liveAgentOf(chatId)!.id;
    await _hc(() => _inLane(agentId, () => gateway.send(agentId, text)));
    return true;
  }

  /// Each chat, by its id, as its agent may take what the server types for
  /// it again ([takesTyping]): once it is ready, idle, and once what was
  /// held for it went in.
  Stream<int> get readyChats => _readyChats.stream;

  /// Tells [readyChats] [chatId] when its agent takes typing now.
  /// Its skills go first, if its session lacks them (S45), ahead of what
  /// the decisions and the state type for it then. In a role, they wait on
  /// what its file says of a fresh start ([_owedInRole], S125).
  void _tellReady(int chatId) {
    if (!takesTyping(chatId)) return;
    if (_owesSkills(chatId) && _chats[chatId]?.role != null) {
      unawaited(_owedInRole(chatId));
      return;
    }
    _taught(chatId);
  }

  /// [chatId]'s skills its session lacks, in a role (S125): when its role
  /// starts its agents fresh on a skills change, it waits for that fresh
  /// start, told nothing, so nothing goes into a session about to be
  /// replaced: Relaunches starts it fresh at its idle moment, as a
  /// relaunch goes ([waitsForFresh], [startFreshByRole]), its new session
  /// given them once, in its developer instructions, their hash kept, and
  /// ready in its turn. Else they're typed in as S45 types them, and then
  /// it's told ready. One look at a time each; a ready meanwhile is looked
  /// at after it.
  Future<void> _owedInRole(int chatId) async {
    if (_freshForSkills.contains(chatId)) return;
    if (!_askingRole.add(chatId)) {
      _readyWhileAsked.add(chatId);
      return;
    }
    try {
      if (await startsFresh(chatId) == StartsFresh.onSkillsChange &&
          _owesSkills(chatId)) {
        _freshForSkills.add(chatId);
        if (!_freshesOwed.isClosed) _freshesOwed.add(chatId);
        return;
      }
      _taught(chatId);
    } finally {
      _askingRole.remove(chatId);
      if (_readyWhileAsked.remove(chatId)) _tellReady(chatId);
    }
  }

  /// Types [chatId]'s skills in, if its session lacks them, as S45 types
  /// them, then tells it ready, when its agent takes typing now.
  void _taught(int chatId) {
    if (!takesTyping(chatId)) return;
    if (_owesSkills(chatId)) unawaited(_teachSkills(chatId));
    if (!_readyChats.isClosed) _readyChats.add(chatId);
  }

  /// Whether [chatId] waits for the fresh start its role gives it for the
  /// skills its session lacks (S125), told nothing meanwhile: Relaunches
  /// starts it at its idle moment ([startFreshByRole]), else gives it
  /// them typed ([skillsInstead]).
  bool waitsForFresh(int chatId) {
    if (!_freshForSkills.contains(chatId)) return false;
    if (_owesSkills(chatId)) return true;
    _freshForSkills.remove(chatId);
    return false;
  }

  /// Each chat, by its id, as it starts to wait for its fresh start
  /// ([waitsForFresh]).
  Stream<int> get freshesOwed => _freshesOwed.stream;

  /// Says that something compacts the Codex launches that took a role
  /// (S133; Relaunches, as it's made, before hc's first report): from
  /// then, what comes for the
  /// agent of a chat that owes its role's compaction
  /// ([Chat.compactsForRole]) waits in the database until it went in
  /// ([roleCompacted]), as during a pick (S85), so its first turn in the
  /// role runs on the role's instructions.
  void followRoleCompactions() {
    _roleCompactionsFollowed = true;
  }

  /// Whether [chatId]'s live agent owes the compaction that takes its
  /// role's instructions in (S133; [Chat.compactsForRole]).
  bool owesRoleCompaction(int chatId) =>
      _chats[chatId]?.compactsForRole != null && _liveAgentOf(chatId) != null;

  /// [chatId]'s role compaction went into its agent of terminal
  /// [launch], or there's none to make, as for a session with no turn
  /// (S133): its row no longer owes it, and what waited for it goes in,
  /// in the order it came. Only that launch's: once another launch is
  /// the chat's, which owes its own, nothing is cleared, and a write
  /// that landed after that launch's own puts its owing back on disk.
  Future<void> roleCompacted(int chatId, {required String launch}) async {
    final chat = _chats[chatId];
    if (chat == null ||
        chat.compactsForRole == null ||
        chat.hcAddress != launch) {
      return;
    }
    final done = chat.copyWith(compactsForRole: null);
    Chat? stored;
    try {
      stored = await withSession(
        (db) => _writeState(
          db,
          done,
          columns: (t) => [t.compactsForRole],
          move: 'roleCompacted',
          cause: const Cause(Asker.agent, 'its role\'s compaction went in'),
        ),
      );
    } on Object catch (error) {
      // Owed on disk still: a restart compacts it again, which does no
      // harm.
      _log('could not record chat $chatId\'s role compaction: $error');
    }
    final now = _chats[chatId];
    if (now == null) return;
    if (now.hcAddress != launch) {
      // Another launch came in as it was written: what it owes stands,
      // on disk too.
      try {
        final owed = await withSession(
          (db) => _writeState(
            db,
            now,
            columns: (t) => [t.compactsForRole],
            move: 'roleCompactionOwed',
            cause: const Cause(Asker.hc, 'another launch came in'),
          ),
        );
        if (_chats[chatId] case final current?) {
          _chats[chatId] = AgentRows.withWritten(
            current,
            owed,
            (t) => [t.compactsForRole],
            asked: now,
          );
        }
      } on Object catch (error) {
        _log('could not keep chat $chatId\'s role compaction: $error');
      }
      return;
    }
    _chats[chatId] = switch (stored) {
      final Chat stored => AgentRows.withWritten(
        now.copyWith(compactsForRole: null),
        stored,
        (t) => [t.compactsForRole],
      ),
      null => now.copyWith(compactsForRole: null),
    };
    if (_liveAgentOf(chatId) case final agent?) {
      if (gateway.terminals[agent.id] case final terminal?) {
        _typeHeld(terminal);
      }
    }
    _tellReady(chatId);
  }

  /// Whether what comes for [chatId]'s agent waits for its role's
  /// compaction (S133; [followRoleCompactions]): its launch owes it, or the
  /// launch coming back for it, on Codex and on its session, takes a role
  /// it was given, from before hc runs it, so nothing goes into its new
  /// terminal before its row says so, whether hc's answer comes or is
  /// lost.
  bool _holdsForRole(int chatId) {
    final chat = _chats[chatId];
    if (!_roleCompactionsFollowed || chat == null) return false;
    return chat.compactsForRole != null ||
        (chat.agentKind == AgentKind.codex &&
            chat.takesRole != null &&
            !chat.freshing &&
            chat.pausedAt != null);
  }

  /// Whether [chatId]'s live agent takes another role at its next launch
  /// (S133; [setRole]), which Relaunches relaunches it for.
  bool takesRole(int chatId) =>
      _chats[chatId]?.takesRole != null && _liveAgentOf(chatId) != null;

  /// [chatId]'s skills typed in after all, as S45 types them, then it's
  /// told ready, when the fresh start it waited for ([waitsForFresh])
  /// doesn't come: its role says otherwise now, or that start failed, as
  /// [error] says, which is logged.
  void skillsInstead(int chatId, {Object? error}) {
    if (error != null) {
      _log('chat $chatId didn\'t start fresh for its skills: $error');
    }
    _freshForSkills.remove(chatId);
    _taught(chatId);
  }

  /// When [chatId]'s agent starts fresh, as its role's file says now
  /// (S125; StartsFresh): never for a chat in no role, or one whose file
  /// can't be read, which is logged; on Claude, a skills change's reads as
  /// never, as Claude's skills come with each launch.
  Future<StartsFresh> startsFresh(int chatId) async {
    final chat = _chats[chatId];
    if (chat == null || chat.role == null) return StartsFresh.never;
    final RoleFile? file;
    try {
      file = await _roleFileOf(chat.role, chat.projectId);
    } on Object catch (error) {
      _log('chat $chatId never starts fresh, its role unread: $error');
      return StartsFresh.never;
    }
    return switch (file?.role.startsFresh) {
      StartsFresh.onSkillsChange when chat.agentKind == AgentKind.codex =>
        StartsFresh.onSkillsChange,
      StartsFresh.betweenUnits => StartsFresh.betweenUnits,
      _ => StartsFresh.never,
    };
  }

  /// The skills' text an agent of [kind] gets in its developer instructions
  /// (S45): Codex's alone, the quiet skill's for a chat's own agent, whose
  /// [coordinatorChatId] is null; null for Claude's, whose plugins teach it.
  String? _skillsFor(AgentKind kind, int? coordinatorChatId) =>
      kind == AgentKind.codex
      ? codexSkills?.textFor(quiet: coordinatorChatId == null)
      : null;

  /// Whether [chatId]'s session lacks its skills as they are now: a Codex
  /// chat whose hash isn't theirs.
  bool _owesSkills(int chatId) {
    final chat = _chats[chatId];
    if (chat == null) return false;
    final skills = _skillsFor(chat.agentKind, chat.coordinatorChatId);
    return skills != null && chat.skillsHash != CodexSkills.hashOf(skills);
  }

  /// Types into [chatId]'s agent the skills its session lacks (S45), in
  /// one message ([skillsNote]), as a note is typed ([typeFor]): at once
  /// and through its lane, never resuming a paused agent. Once hc takes
  /// them, the chat keeps their hash; what hc doesn't take stays owed, and
  /// goes in once its agent is ready again, as it may have been meanwhile.
  Future<void> _teachSkills(int chatId) async {
    final chat = _chats[chatId];
    if (chat == null) return;
    if (!_teaching.add(chatId)) {
      _readyWhileTaught.add(chatId);
      return;
    }
    try {
      final skills = _skillsFor(chat.agentKind, chat.coordinatorChatId)!;
      final bool taken;
      try {
        taken = await typeFor(chatId, skillsNote(skills));
      } on Object catch (error) {
        _log('chat $chatId\'s agent didn\'t take its skills: $error');
        return;
      }
      if (!taken) return;
      final hash = CodexSkills.hashOf(skills);
      await withSession(
        (db) => Chat.db.updateRow(
          db,
          chat.copyWith(skillsHash: hash),
          columns: (t) => [t.skillsHash],
        ),
      );
      // Only the hash: any other write may have changed the row meanwhile.
      if (_chats[chatId] case final current?) {
        _chats[chatId] = current.copyWith(skillsHash: hash);
      }
    } on Object catch (error) {
      _log('could not keep chat $chatId\'s skills: $error');
    } finally {
      _teaching.remove(chatId);
      if (_readyWhileTaught.remove(chatId) &&
          takesTyping(chatId) &&
          _owesSkills(chatId)) {
        unawaited(_teachSkills(chatId));
      }
    }
  }

  /// [chatId]'s live agent, the chat's own, or null.
  AgentView? _liveAgentOf(int chatId) => _views.values
      .where(
        (view) =>
            view.chatId == chatId && view.live && _isAgentOf(view.id, chatId),
      )
      .firstOrNull;

  /// The agent's screen as text, and when it was read, for the screen view
  /// (SPEC §12.3), which asks every second while it's open.
  Future<ScreenView> screen(String agentId) async {
    _agent(agentId);
    final screen = await _hc(() => gateway.read(agentId));
    return ScreenView(text: screen.text, readAt: _now().toUtc());
  }

  /// Chat [chatId]'s live terminal (S142; shell.md, The agent's live
  /// terminal): its live agent's terminal, watched as [watchTerminal]
  /// watches it, never typed into or resized, while [drawn] keeps up.
  ///
  /// Fails with [AgentException]: `notFound` for a chat this server
  /// doesn't have, `stopped` for one with no live agent or whose terminal
  /// finished, `unavailable` while hc isn't connected, or once its
  /// connection goes.
  Stream<TerminalEvent> terminal(int chatId, Stream<int> drawn) {
    if (chat(chatId) == null) {
      return Stream.error(
        AgentException(
          kind: AgentErrorKind.notFound,
          message: 'no chat $chatId',
        ),
      );
    }
    final agent = _liveAgentOf(chatId);
    if (agent == null) {
      return Stream.error(
        AgentException(
          kind: AgentErrorKind.stopped,
          message: 'chat $chatId has no live agent',
        ),
      );
    }
    return watchTerminal(
      gateway,
      agent.id,
      drawn: drawn,
      failure: (error) => _agentError(error) ?? error,
    );
  }

  /// Presses one [key] in the agent's terminal (`terminal.keys`): a
  /// character, or `enter`, `esc`, `tab`, `shift+tab`, `backspace`, `up`,
  /// `down`, `left`, `right` or `ctrl+c` (SPEC §12.3). No line tells it
  /// (the owner, 2026-11-11: "we should not log keypresses as info
  /// lines").
  ///
  /// Throws [AgentException]: `notFound` for an agent this server doesn't
  /// have (`unavailable` before hc first told it its terminals), `stopped`
  /// for one whose terminal has finished, `invalid` for a key hc can't
  /// press.
  Future<void> keys(String agentId, String key) async {
    final agent = _agent(agentId);
    final press = pressOf(key);
    if (press == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'hc can\'t press "$key"',
      );
    }
    if (!agent.live) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: '$agentId has finished',
      );
    }
    await _hc(() => gateway.keys(agentId, [press]));
  }

  /// Presses [keys], by hc's names, in [agentId]'s terminal in one
  /// `terminal.keys` call, nothing awaited between them: the server's own,
  /// as a pull of its queue presses Up and empties the box (S57). No line
  /// tells them.
  ///
  /// Throws [AgentException] as [keys] does.
  Future<void> pressAll(String agentId, List<String> keys) async {
    _agent(agentId);
    await _hc(() => gateway.keys(agentId, keys));
  }

  /// Tells [chatId]'s watchers [text], as an information line only the
  /// live tail brings (§12.3), its id `live:`, [what], and when. Returns
  /// the line.
  ChatItem _tell(int chatId, String what, String text) {
    final now = _now().toUtc();
    final line = ChatItem(
      id: 'live:$what:${now.millisecondsSinceEpoch}:${_liveSequence++}',
      kind: ChatItemKind.notice,
      text: text,
      truncated: false,
      running: false,
      queued: false,
      at: now,
    );
    if (!_liveLines.isClosed) {
      _liveLines.add((chatId: chatId, line: line));
    }
    return line;
  }

  /// Presses the agent's stop key (`terminal.interrupt`).
  Future<void> interrupt(String agentId) async {
    _agent(agentId);
    await _hc(() => gateway.interrupt(agentId));
  }

  /// Ends the agent's program and removes its terminal; its chat row stays.
  Future<void> stop(String agentId) async {
    _agent(agentId);
    var terminal = await _hc(() => gateway.kill(agentId));
    final deadline = _now().add(stopWait);
    while (terminal.live && _now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      terminal = await _hc(() => gateway.get(agentId));
    }
    await _hc(() => gateway.rm(agentId));
  }

  /// The session [chatId]'s agent reports now (`ruddr.session`, §9.1), or
  /// null before it reports one.
  String? sessionOf(int chatId) {
    final agent = agentOf(chatId);
    return agent == null
        ? null
        : gateway.terminals[agent.id]?.labels['ruddr.session'];
  }

  /// When [chatId]'s agent's terminal started, as hc tells it, or null for
  /// no live agent.
  DateTime? startedAt(int chatId) {
    final agent = agentOf(chatId);
    final terminal = agent == null ? null : gateway.terminals[agent.id];
    if (terminal == null || terminal.createdMs <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(terminal.createdMs, isUtc: true);
  }

  /// Marks [chatId] pausing, with [session], in its agent's lane (§21, §22):
  /// at once if [ready] says so, as `/compact` would go in. From the mark
  /// on, nothing is typed into it: what comes waits in the database. The
  /// mark shows first, then is written; a failed write takes it back.
  /// Returns whether it marked.
  ///
  /// Throws [AgentException] `stopped` for a chat with no live agent.
  Future<bool> markPausing(
    int chatId,
    String session, {
    required bool Function() ready,
  }) async {
    final agent = agentOf(chatId);
    final chat = _chats[chatId];
    if (chat == null || agent == null || !agent.live) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: 'chat $chatId has no agent running to pause',
      );
    }
    if (chat.pausing) return true;
    return _markPausing(chatId, session, ready: ready, relaunching: false);
  }

  /// Marks [chatId] pausing with [session] if [ready] says so, as
  /// [markPausing] does, and relaunching too with [relaunching]: both shown
  /// first, then written, and taken back if the write fails.
  Future<bool> _markPausing(
    int chatId,
    String session, {
    required bool Function() ready,
    required bool relaunching,
  }) async {
    if (!ready()) return false;
    // Nothing awaited from the check to the mark: no send gets between.
    _chats[chatId] = _chats[chatId]!.copyWith(
      pausing: true,
      sessionId: session,
      relaunching: relaunching,
    );
    List<Column> marked(ChatTable t) => [t.pausing, t.sessionId, t.relaunching];
    final asked = _chats[chatId]!;
    final Chat stored;
    try {
      stored = await withSession(
        (db) => _writeState(
          db,
          asked,
          columns: marked,
          move: 'mark',
          cause: Cause(
            Asker.server,
            relaunching ? 'its relaunch' : 'its pause',
          ),
        ),
      );
    } on Object {
      if (_chats[chatId] case final now?) {
        _chats[chatId] = now.copyWith(pausing: false, relaunching: false);
      }
      rethrow;
    }
    _chats[chatId] = AgentRows.withWritten(
      _chats[chatId]!,
      stored,
      marked,
      asked: asked,
    );
    _announce(_chats[chatId]!);
    return true;
  }

  /// Whether [chatId]'s live agent runs under an older launch than the
  /// server's newest for its kind (§8.6, [LaunchRecipe.latestFor]): its
  /// terminal's version label says so, or, from before the label, its
  /// launch gave it no token.
  bool behind(int chatId) {
    final agent = _liveAgentOf(chatId);
    final terminal = agent == null ? null : gateway.terminals[agent.id];
    if (terminal == null) return false;
    final chat = _chats[chatId];
    final version = LaunchRecipe.versionOf(
      terminal.labels,
      hasToken: chat?.tokenHash != null,
    );
    return version <
        LaunchRecipe.latestFor(chat?.agentKind ?? AgentKind.unknown);
  }

  /// Relaunches [chatId]'s live agent under the launch as it is now (§8.6),
  /// at the idle moment [ready] says, in its lane as a pause's mark goes
  /// in (§21): its chat marked relaunching and pausing, with its session,
  /// so nothing more is typed; then its terminal ends, which pauses it
  /// with no pause recorded, and the same session resumes at once with its
  /// model, effort and permission mode, what waited going in after. The
  /// relaunching mark goes once its agent is back. Returns whether it
  /// marked: not while [ready] says no, its chat pauses, or its agent has
  /// reported no session.
  Future<bool> relaunch(int chatId, {required bool Function() ready}) async {
    final chat = _chats[chatId];
    final session = sessionOf(chatId);
    if (chat == null ||
        chat.pausing ||
        chat.relaunching ||
        session == null ||
        _liveAgentOf(chatId) == null) {
      return false;
    }
    if (!await _markPausing(chatId, session, ready: ready, relaunching: true)) {
      return false;
    }
    _log('relaunching chat $chatId under the launch now');
    await endForPause(chatId);
    return true;
  }

  /// Start fresh (S101; agents.md, A chat's menu, Start fresh): [chatId]'s
  /// agent starts a new session in the same chat, its name, face, place,
  /// role, model and effort kept, from its role's instructions as its file
  /// holds them now, else as it last launched with them. A live agent is
  /// marked as a relaunch marks it, with its session, nothing more typed,
  /// and ends at once, mid-turn too; a paused or ended chat's starts from
  /// there. Its session stays Claude's or Codex's, and the chat keeps it
  /// until its next Start fresh, for [undoFresh]. Once the new session's
  /// agent is in, its line shows, in its coordinator's chat too for a
  /// member, whose coordinator is owed a watch line ([freshOwedTo]).
  /// Returns the new agent.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have; `running` for one pausing, coming back, coming in or starting
  /// fresh already, or whose agent has reported no session yet.
  Future<AgentView> startFresh(int chatId) async =>
      (await _startFresh(chatId, ready: null))!;

  /// [chatId]'s agent started fresh as its role's `starts-fresh:` says
  /// (S125), by [startFresh]'s path, at a rest [ready] says: checked first,
  /// and again as its mark goes in, as [relaunch] checks it, so a turn
  /// begun meanwhile, as on your message, is never cut off. Its line shows
  /// as any Start fresh's, but its coordinator is owed none, and it keeps
  /// no session for [undoFresh], so the earlier one never resumes. Returns
  /// whether it started: false when its agent doesn't rest, or isn't live,
  /// with its row as it was.
  ///
  /// Throws what [startFresh] throws.
  Future<bool> startFreshByRole(
    int chatId, {
    required bool Function() ready,
  }) async => await _startFresh(chatId, ready: ready) != null;

  /// [startFresh], or with [ready] [startFreshByRole]: null when that one
  /// doesn't start.
  Future<AgentView?> _startFresh(
    int chatId, {
    required bool Function()? ready,
  }) async {
    await _readBoth();
    final chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    _checkStands(chat, 'start it fresh');
    final live = _liveAgentOf(chatId);
    // An ended chat's is the session it ran last, as its newest transcript
    // has it, with what it ran on last (S48), as detach reads them.
    final ended = live == null && chat.endedAt != null;
    final earlier = live != null
        ? sessionOf(chatId)
        : ended
        ? await _newestSession(chatId) ?? chat.sessionId
        : chat.sessionId;
    if (live != null && earlier == null) {
      throw AgentException(
        kind: AgentErrorKind.running,
        message:
            'chat $chatId\'s agent has reported no session yet: start it '
            'fresh once it has',
      );
    }
    final byRole = ready != null;
    if (byRole && (live == null || !ready())) {
      _log('chat $chatId didn\'t rest to start fresh: it goes on');
      return null;
    }
    if (ended) await _keepChoices(chatId);
    // A role's keeps no session to go back to: that's how it's told from
    // yours, across a restart too ([_freshNow]).
    final kept = _chats[chatId]!.freshFrom;
    await _keepFreshMark(
      chatId,
      (chat) =>
          chat.copyWith(freshing: true, freshFrom: byRole ? null : earlier),
      (t) => [t.freshing, t.freshFrom],
      move: 'startFresh',
      cause: byRole
          ? const Cause(Asker.server, 'its role starts fresh')
          : const Cause(Asker.you, 'Start fresh'),
    );
    _log(
      byRole
          ? 'starting chat $chatId fresh, as its role says'
          : 'starting chat $chatId fresh, its session $earlier kept',
    );
    if (live != null) {
      if (!await _markPausing(
        chatId,
        earlier!,
        ready: ready ?? () => true,
        relaunching: true,
      )) {
        // A turn began as its mark was written: its next rest looks again.
        await _keepFreshMark(
          chatId,
          (chat) => chat.copyWith(freshing: false, freshFrom: kept),
          (t) => [t.freshing, t.freshFrom],
          move: 'freshCalledOff',
          cause: const Cause(Asker.agent, 'a turn began'),
        );
        _log('chat $chatId didn\'t rest to start fresh: it goes on');
        return null;
      }
      // Its end resumes it at once, fresh (§8.6 as a relaunch's).
      await endForPause(chatId);
    }
    // The fresh session takes the skills it waited for ([waitsForFresh]).
    _freshForSkills.remove(chatId);
    return resume(chatId);
  }

  /// Undo of [chatId]'s latest Start fresh (S101; agents.md, Start fresh,
  /// while its toast shows): its fresh agent ends, as [startFresh] ends
  /// one, and the session it left resumes, as Resume resumes it, on the
  /// chat's model and effort; the fresh session's transcript and its line
  /// leave the chat. Returns the agent resumed.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have; `invalid` for one with no Start fresh to undo, as after its
  /// Undo or a restart of the chat's own; `running` as [startFresh] does.
  Future<AgentView> undoFresh(int chatId) async {
    await _readBoth();
    final chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final earlier = chat.freshFrom;
    if (earlier == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'chat $chatId has no Start fresh to undo',
      );
    }
    _checkStands(chat, 'undo its Start fresh');
    // Its record, once its agent came in: one hc refused has none.
    final fresh = switch (_freshes[chatId]?.lastOrNull) {
      final latest? when !chat.freshing && latest.fromSession == earlier =>
        latest,
      _ => null,
    };
    final live = _liveAgentOf(chatId);
    final freshSession = live == null ? chat.sessionId : sessionOf(chatId);
    // One Undo per Start fresh: the session it resumes is the chat's from
    // here.
    await _keepFreshMark(
      chatId,
      (chat) =>
          chat.copyWith(freshFrom: null, sessionId: earlier, freshing: false),
      (t) => [t.freshFrom, t.sessionId, t.freshing],
      move: 'undoFresh',
      cause: const Cause(Asker.you, 'Undo'),
    );
    _log('undoing chat $chatId\'s Start fresh: resuming $earlier');
    if (fresh != null) await _forgetFresh(chatId, fresh);
    // Its agent ends first, its terminal gone, so nothing tells of its
    // session again once its transcript goes; marked as a relaunch, the
    // earlier session resumes at once.
    if (live != null) {
      await _markPausing(chatId, earlier, ready: () => true, relaunching: true);
      await endForPause(chatId);
    }
    if (freshSession != null && freshSession != earlier) {
      try {
        await forgetTranscript?.call(chatId, freshSession);
      } on Object catch (error) {
        _log('could not forget chat $chatId\'s fresh session: $error');
      }
    }
    return resume(chatId);
  }

  /// Refuses [chat] while it pauses, comes back, comes in, or starts fresh
  /// (S101): [what] waits for it to stand. A fresh start hc refused, which
  /// left it paused, stands.
  void _checkStands(Chat chat, String what) {
    final chatId = chat.id!;
    if (chat.pausing ||
        chat.resuming ||
        chat.relaunching ||
        chat.comingIn != null ||
        _resumes.containsKey(chatId) ||
        _launching.contains(chatId)) {
      throw AgentException(
        kind: AgentErrorKind.running,
        message: 'chat $chatId is on its way: $what once it stands',
      );
    }
  }

  /// [chat]'s role as its file holds it now, its project's own when it has
  /// one (S101; agents.md, A role: an edit reaches who runs in the role at
  /// their next launch): its instructions, what each launch after its
  /// first gives it, a resume's, a relaunch's and a fresh start's; and the
  /// role, with what its agents leave out (S121). As it last launched with
  /// its instructions, and leaving out nothing, when it has no role, or its
  /// role's file can't be read, which is logged.
  Future<({String? body, AgentRole? role})> _roleNow(Chat chat) async {
    try {
      final file = await _roleFileOf(chat.role, chat.projectId);
      if (file == null) return (body: chat.roleBody, role: null);
      return (body: file.body.isEmpty ? null : file.body, role: file.role);
    } on Object catch (error) {
      _log('chat ${chat.id} launches on the role it had: $error');
      return (body: chat.roleBody, role: null);
    }
  }

  /// The role [name] as its file holds it now, project [projectId]'s own
  /// when it has one, else yours; null for no role, or a server that keeps
  /// none. Throws as Roles.read does.
  Future<RoleFile?> _roleFileOf(String? name, int? projectId) async {
    final roles = this.roles;
    if (name == null || roles == null) return null;
    return roles.read(
      name,
      project: projectId == null ? null : await templatesOf(projectId),
    );
  }

  /// What a launch of [kind] in [role] leaves out (S121, S124; LeftOut),
  /// and for Claude the hooks' settings as their file holds them now, which
  /// it passes merged when it leaves out skills or tools; null otherwise,
  /// and for Codex, whose command line takes what it leaves out. When the
  /// file can't be read, logged unless [quiet], that launch leaves out its
  /// connectors alone, and that is what it gives, so its chat's hash says
  /// what the launch did and a launch once the file reads again takes the
  /// rest (leftOutChanged).
  Future<({LeftOut leftOut, Map<String, Object?>? hooksSettings})> _leavingOut(
    AgentKind kind,
    AgentRole? role, {
    bool quiet = false,
  }) async {
    final leftOut = LeftOut.of(role, kind);
    if (kind != AgentKind.claude || !leftOut.changesSettings) {
      return (leftOut: leftOut, hooksSettings: null);
    }
    final path = '$hooksDirectory/${LaunchRecipe.settingsFile}';
    try {
      return (
        leftOut: leftOut,
        hooksSettings: (jsonDecode(await File(path).readAsString()) as Map)
            .cast<String, Object?>(),
      );
    } on Object catch (error) {
      if (!quiet) {
        _log(
          'could not read $path, so the launch leaves out the connectors '
          'alone: $error',
        );
      }
      return (
        leftOut: LeftOut(connectors: leftOut.connectors),
        hooksSettings: null,
      );
    }
  }

  /// Whether [chatId]'s live agent launched leaving out other than a launch
  /// would now (S121, S124, §8.6): a change to what its role's keys leave
  /// out on its agent since, Claude's `skills-off`, `tools-off` and
  /// `connectors`, Codex's `skills-off`, `connectors` and `features-off`,
  /// which its chat's hash of what it left out tells from one to the body
  /// alone, and from one to the skills' text a Codex session is typed
  /// (S45); or, on Claude, the hooks' settings readable again after a
  /// launch that couldn't merge them. Never for a chat in no role, or a
  /// role whose file can't be read; nor while the hooks' settings still
  /// can't be, which a relaunch wouldn't mend.
  Future<bool> leftOutChanged(int chatId) async {
    final chat = _chats[chatId];
    if (chat == null || chat.role == null || _liveAgentOf(chatId) == null) {
      return false;
    }
    final RoleFile? file;
    try {
      file = await _roleFileOf(chat.role, chat.projectId);
    } on Object {
      return false;
    }
    if (file == null) return false;
    final kept = _chats[chatId]?.leftOutHash;
    if (LeftOut.of(file.role, chat.agentKind).hash == kept) return false;
    final now = await _leavingOut(chat.agentKind, file.role, quiet: true);
    return now.leftOut.hash != kept;
  }

  /// Writes [change] of [chatId]'s row, its [columns], as [move] for
  /// [cause], then keeps it.
  Future<void> _keepFreshMark(
    int chatId,
    Chat Function(Chat chat) change,
    List<Column> Function(ChatTable t) columns, {
    required String move,
    required Cause cause,
  }) async {
    final stored = await withSession(
      (db) => _writeState(
        db,
        change(_chats[chatId]!),
        columns: columns,
        move: move,
        cause: cause,
      ),
    );
    if (_chats[chatId] case final now?) {
      _chats[chatId] = AgentRows.withWritten(change(now), stored, columns);
    }
  }

  /// Records [chatId]'s Start fresh, its agent in, and tells its watchers,
  /// and its coordinator's, of it (S101). One its role started (S125),
  /// which kept no session to go back to, is kept told as it's recorded:
  /// its coordinator, whose team's role says so, is owed no line of it,
  /// after a restart too. A failed write is logged, and no line shows.
  Future<void> _freshNow(int chatId) async {
    final chat = _chats[chatId];
    if (chat == null) return;
    final byRole = chat.freshFrom == null;
    final at = _now().toUtc();
    final ChatFresh fresh;
    try {
      fresh = await withSession(
        (db) => ChatFresh.db.insertRow(
          db,
          ChatFresh(
            chatId: chatId,
            at: at,
            fromSession: chat.freshFrom,
            toldAt: byRole ? at : null,
          ),
        ),
      );
    } on Object catch (error) {
      _log('could not record chat $chatId\'s Start fresh: $error');
      return;
    }
    (_freshes[chatId] ??= []).add(fresh);
    if (_liveLines.isClosed) return;
    for (final (:chatId, :line) in _freshLines(fresh)) {
      _liveLines.add((chatId: chatId, line: line));
    }
    if (chat.coordinatorChatId case final coordinator? when !byRole) {
      _freshOwed.add(coordinator);
    }
  }

  /// Takes [fresh] away, its record and its lines (S101; Undo).
  Future<void> _forgetFresh(int chatId, ChatFresh fresh) async {
    try {
      await withSession((db) => ChatFresh.db.deleteRow(db, fresh));
    } on Object catch (error) {
      _log('could not forget chat $chatId\'s Start fresh: $error');
    }
    _freshes[chatId]?.removeWhere((each) => each.id == fresh.id);
    if (_linesGone.isClosed) return;
    for (final (:chatId, :line) in _freshLines(fresh)) {
      _linesGone.add((chatId: chatId, id: line.id));
    }
  }

  /// [fresh]'s line for each chat that shows it: its own, and its
  /// coordinator's, naming the member.
  List<({int chatId, ChatItem line})> _freshLines(ChatFresh fresh) {
    final chat = _chats[fresh.chatId];
    ChatItem line({String? name, int? to}) => ChatItem(
      id: 'fresh:${fresh.id}',
      kind: ChatItemKind.startedFresh,
      toName: name,
      toChatId: to,
      truncated: false,
      running: false,
      queued: false,
      at: fresh.at,
    );
    return [
      (chatId: fresh.chatId, line: line()),
      if (chat?.coordinatorChatId case final coordinator?)
        (
          chatId: coordinator,
          line: line(name: chat!.memberName, to: fresh.chatId),
        ),
    ];
  }

  /// The lines of the Start freshes [chatId] shows (S101): its agent's,
  /// and its members' for a coordinator, oldest first.
  List<ChatItem> freshLinesOf(int chatId) => [
    for (final MapEntry(key: started, value: freshes) in _freshes.entries)
      if (started == chatId || _chats[started]?.coordinatorChatId == chatId)
        for (final fresh in freshes)
          for (final shown in _freshLines(fresh))
            if (shown.chatId == chatId) shown.line,
  ]..sort((a, b) => a.at.compareTo(b.at));

  /// The coordinators owed a watch line of a member's Start fresh, as it
  /// comes (S101).
  Stream<int> get freshOwed => _freshOwed.stream;

  /// The watch's lines coordinator [chatId] is owed of its members' Start
  /// freshes (S101), oldest first: `review started fresh: it has its
  /// role's instructions alone`.
  List<({int id, DateTime at, String line})> freshOwedTo(int chatId) => [
    for (final MapEntry(key: started, value: freshes) in _freshes.entries)
      if (_chats[started] case final member?
          when member.coordinatorChatId == chatId)
        for (final fresh in freshes)
          if (fresh.toldAt == null)
            (
              id: fresh.id!,
              at: fresh.at,
              line:
                  '${member.memberName} started fresh: it has its role\'s '
                  'instructions alone',
            ),
  ]..sort((a, b) => a.at.compareTo(b.at));

  /// Keeps that the watch's lines of the Start freshes [ids] went into
  /// their coordinators' agents (S101).
  Future<void> freshGiven(Iterable<int> ids) async {
    final given = ids.toSet();
    final at = _now().toUtc();
    for (final freshes in _freshes.values) {
      for (final (index, fresh) in freshes.indexed) {
        if (!given.contains(fresh.id) || fresh.toldAt != null) continue;
        final told = fresh.copyWith(toldAt: at);
        try {
          await withSession(
            (db) =>
                ChatFresh.db.updateRow(db, told, columns: (t) => [t.toldAt]),
          );
        } on Object catch (error) {
          _log(
            'could not keep that chat ${fresh.chatId}\'s Start fresh '
            'was told: $error',
          );
          continue;
        }
        freshes[index] = told;
      }
    }
  }

  /// Marks [chatIds] archived at [at], or reopened with none (S101;
  /// agents.md, Archived chats): each row, then what shows.
  Future<void> markArchived(List<int> chatIds, {required DateTime? at}) async {
    for (final chatId in chatIds) {
      final chat = _chats[chatId];
      if (chat == null) continue;
      final marked = chat.copyWith(archivedAt: at?.toUtc());
      final stored = await withSession(
        (db) => _writeState(
          db,
          marked,
          columns: (t) => [t.archivedAt],
          move: at == null ? 'reopen' : 'archive',
          cause: Cause(Asker.you, at == null ? 'Reopen' : 'Archive'),
        ),
      );
      if (_chats[chatId] case final now?) {
        _chats[chatId] = AgentRows.withWritten(
          now.copyWith(archivedAt: at?.toUtc()),
          stored,
          (t) => [t.archivedAt],
        );
        _announce(_chats[chatId]!);
      }
    }
  }

  /// Forgets [chatIds] (S101; agents.md, Delete): each live agent ends,
  /// its session untouched, Claude's or Codex's still, then what's kept of
  /// each chat goes: its transcripts' rows, its pauses, picks, Start
  /// freshes and held messages, its compactions and Allow? lines, its
  /// units' lines and asks, a coordinator's units; its row stays as its
  /// id's alone, marked deleted ([_forgetRows]). Then its images, but those
  /// [keepImages] names for it, its kept decisions' and pages'. What waited
  /// for one of them to be ready waits no more.
  ///
  /// Throws [AgentException] `running` while one of them is launching or
  /// coming back: nothing is forgotten.
  Future<void> forget(
    List<int> chatIds, {
    Map<int, Set<String>> keepImages = const {},
  }) async {
    await _readBoth();
    for (final chatId in chatIds) {
      if (_launching.contains(chatId) ||
          _resumes.containsKey(chatId) ||
          _bringing.any((session) => _chats[chatId]?.sessionId == session)) {
        throw AgentException(
          kind: AgentErrorKind.running,
          message: 'chat $chatId is on its way: delete it once it stands',
        );
      }
    }
    final ending = [
      for (final chatId in chatIds)
        if (_liveAgentOf(chatId) case final agent?) agent.id,
    ];
    // Out of what the server follows first: its terminal's end is no
    // pause and no end of a chat.
    final chats = [for (final chatId in chatIds) ?_chats.remove(chatId)];
    for (final chatId in chatIds) {
      _pauses.remove(chatId);
      _picks.remove(chatId);
      _freshes.remove(chatId);
      _held.remove(chatId);
      _unclaimed.remove(chatId)?.cancel();
      _settles.remove(chatId)?.cancel();
      _wakeOnPause.remove(chatId);
    }
    for (final agentId in ending) {
      try {
        await stop(agentId);
      } on Object catch (error) {
        _log('could not end $agentId for its chat\'s delete: $error');
      }
    }
    if (chats.isNotEmpty) await _forgetRows(chats);
    for (final chat in chats) {
      try {
        await images?.forget(
          chat.id!,
          keep: keepImages[chat.id] ?? const <String>{},
        );
      } on FileSystemException catch (error) {
        _log("could not remove chat ${chat.id}'s images: $error");
      }
      _log('forgot chat ${chat.id}');
      _typeWaitingOn(chat.id!);
      if (!_chatChanges.isClosed) {
        _chatChanges.add(ChatChange(chat, gone: true));
      }
    }
  }

  /// Forgets [chats]' rows in one transaction (S101): what's kept of each
  /// beside it goes, and its own row stays as its id's alone, marked
  /// deleted, so no later chat takes the id its kept decisions and pages
  /// name, as SQLite would give a deleted newest row's to the next.
  Future<void> _forgetRows(List<Chat> chats) {
    final ids = {for (final chat in chats) chat.id!};
    final at = _now().toUtc();
    return withSession(
      (db) => db.db.transaction((tx) async {
        await UnitLine.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        await TeamUnit.db.deleteWhere(
          db,
          where: (t) => t.coordinatorChatId.inSet(ids),
          transaction: tx,
        );
        await MemberAsk.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        // The asks to be woken they made (S157).
        await WakeAsk.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        await ChatTranscript.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        await ChatPause.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        await ChatPick.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        await ChatFresh.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        await HeldMessage.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        await Compaction.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        await ApprovalLine.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        // Its log (S167); the row's record goes with the rest of it.
        await AgentLog.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        await Chat.db.update(db, [
          for (final chat in chats)
            Chat(
              id: chat.id,
              agentKind: chat.agentKind,
              cwd: chat.cwd,
              createdAt: chat.createdAt,
              projectId: chat.projectId,
              endedAt: chat.endedAt ?? at,
              deletedAt: at,
            ),
        ], transaction: tx);
      }),
    );
  }

  /// What [chatId]'s agent runs on as its session runs (S85;
  /// ChatListRow.runsOn), its model by its name in its agent's list: what
  /// the chat keeps of its launch or its last handover, then of what its
  /// session names as it runs ([runsOnRead]). Null while no model or no
  /// effort is known.
  RunsOn? runsOnOf(int chatId) {
    final chat = _chats[chatId];
    final model = chat?.model;
    final effort = chat?.effort;
    if (chat == null || model == null || effort == null) return null;
    return RunsOn(model: _modelName(chat.agentKind, model), effort: effort);
  }

  /// The pick that waits on [chatId]'s row (S85; ChatListRow.pick), its
  /// model by its name; null for none.
  RunsOn? pickOf(int chatId) {
    final chat = _chats[chatId];
    final waiting = chat == null ? null : _waitingOf(chat);
    if (chat == null || waiting == null) return null;
    return RunsOn(
      model: _modelName(chat.agentKind, waiting.model),
      effort: waiting.effort,
    );
  }

  /// The pick waiting on [chatId], its model's id as its agent takes it;
  /// null for none.
  ({String model, String effort})? pickWaiting(int chatId) {
    final chat = _chats[chatId];
    return chat == null ? null : _waitingOf(chat);
  }

  /// The pick waiting on [chat], ids as its agent takes them; null for
  /// none.
  static ({String model, String effort})? _waitingOf(Chat chat) =>
      switch ((chat.pickModel, chat.pickEffort)) {
        (final model?, final effort?) => (model: model, effort: effort),
        _ => null,
      };

  /// Whether [chatId]'s live agent has a pick waiting (S85), which its
  /// idle moment takes, typed in (Picks).
  bool pickWaits(int chatId) =>
      _liveAgentOf(chatId) != null && pickWaiting(chatId) != null;

  /// Whether [chatId]'s session runs on [pick] now, as it names what it
  /// runs on ([runsOnOf]): its model by its name, and its effort.
  bool runsOnPick(int chatId, ({String model, String effort}) pick) {
    final chat = _chats[chatId];
    final runs = runsOnOf(chatId);
    return chat != null &&
        runs != null &&
        runs.model == _modelName(chat.agentKind, pick.model) &&
        runs.effort == pick.effort;
  }

  /// Whether [chatId]'s session runs on [model], by its id or its name, as
  /// it names what it runs on ([runsOnOf]), whatever its effort.
  bool runsOnModel(int chatId, String model) {
    final chat = _chats[chatId];
    final runs = runsOnOf(chatId);
    return chat != null &&
        runs != null &&
        runs.model == _modelName(chat.agentKind, model);
  }

  /// The chat whose agent [agentId] is, by hc's address; null for none.
  int? chatIdOfAgent(String agentId) => _views[agentId]?.chatId;

  /// The name [id], a model of [kind]'s, goes by in its agent's list.
  String _modelName(AgentKind kind, String id) =>
      models?.nameOf(kind, id) ?? id;

  /// Has [chatId]'s agent run on [model], by its name in its agent's list,
  /// at [effort] (S85; picker.md, When a pick applies): kept as the pick
  /// that waits, which its agent's idle moment takes, typed into its
  /// session (Picks), and a paused one's resume takes in its command. A
  /// pick of what it runs on takes away the one waiting, and otherwise
  /// changes nothing, but while a pick goes in: the newest choice waits
  /// then, to go in after it. Its row says it once this returns. A pick made as the
  /// server starts waits for the chat rows to be read.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `stopped` for one that ended; `invalid` for a model or an
  /// effort its agent's lists don't have.
  Future<void> pick(
    int chatId, {
    required String model,
    required String effort,
    Asker by = Asker.you,
  }) async {
    await loaded;
    final asked = _chats[chatId];
    if (asked == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    if (asked.endedAt != null) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: 'chat $chatId ended: it runs on nothing now',
      );
    }
    final kind = asked.agentKind;
    final lists = (await models?.lists())
        ?.where((each) => each.agent == kind)
        .firstOrNull;
    final id = await models?.idOf(kind, model);
    if (lists == null || id == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message:
            '$model isn\'t one of ${kind.name}\'s models: '
            '${lists?.models.join(', ') ?? 'none listed'}',
      );
    }
    if (!lists.efforts.contains(effort)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message:
            '$effort isn\'t one of ${kind.name}\'s efforts: '
            '${lists.efforts.isEmpty ? 'none listed' : lists.efforts.join(', ')}',
      );
    }
    final chat = _chats[chatId]!;
    // While a pick goes in, what the session names is about to change: the
    // newest choice waits, to go in from where that one leaves it.
    final same =
        runsOnPick(chatId, (model: id, effort: effort)) &&
        !_picking.contains(chatId);
    // On it already, with nothing else waiting.
    if (same && _waitingOf(chat) == null) return;
    final picked = same
        ? chat.copyWith(pickModel: null, pickEffort: null)
        : chat.copyWith(pickModel: id, pickEffort: effort);
    await _keepPick(
      chatId,
      picked,
      was: chat,
      move: same ? 'dropPick' : 'pick',
      cause: Cause(by, '$model $effort'),
    );
    _log(
      same
          ? 'chat $chatId\'s pick taken away: it runs on $model · $effort'
          : 'chat $chatId picked to run on $model · $effort',
    );
  }

  /// Keeps [picked], [chatId]'s row with its pick as it is now, in memory,
  /// then on its row, and tells its watchers; one that isn't written puts
  /// back the pick it had, [was]'s, and rethrows.
  Future<void> _keepPick(
    int chatId,
    Chat picked, {
    required Chat was,
    required String move,
    required Cause cause,
  }) async {
    _chats[chatId] = picked;
    try {
      final stored = await withSession(
        (db) => _writeState(
          db,
          picked,
          columns: (t) => [t.pickModel, t.pickEffort],
          move: move,
          cause: cause,
        ),
      );
      if (_chats[chatId] case final now?) {
        _chats[chatId] = AgentRows.withWritten(
          now,
          stored,
          (t) => [t.pickModel, t.pickEffort],
          asked: picked,
        );
      }
    } on Object {
      if (_chats[chatId] case final now?) {
        _chats[chatId] = now.copyWith(
          pickModel: was.pickModel,
          pickEffort: was.pickEffort,
        );
      }
      rethrow;
    }
    _announce(_chats[chatId]!);
  }

  /// The chats whose pick the server types into their agent now (S85;
  /// Picks): what comes for their agent meanwhile waits in the database, and
  /// nothing else is typed into it, so that no turn runs on half a pick.
  final _picking = <int>{};

  /// Whether [chatId]'s pick goes into its agent now (S85; Picks): nothing
  /// else does meanwhile.
  bool picking(int chatId) => _picking.contains(chatId);

  /// Holds what comes for [chatId]'s agent while its pick goes in (S85;
  /// Picks), as a pause holds it (§21); or, once it has, lets in what waited,
  /// in the order it came, and tells the chat ready again.
  void holdForPick(int chatId, {required bool holding}) {
    if (holding) {
      _picking.add(chatId);
      return;
    }
    if (!_picking.remove(chatId)) return;
    if (_liveAgentOf(chatId) case final agent?) {
      if (gateway.terminals[agent.id] case final terminal?) {
        _typeHeld(terminal);
      }
    }
    _tellReady(chatId);
  }

  /// The holds of the compactions an agent asked for (S165;
  /// Compactor.compactAsked), by chat, each by its compaction's key, from
  /// the held line's seq at its ask: what comes for the agent from then
  /// waits in the database, held by that compaction, and the server types
  /// nothing else into it, so its own mail doesn't keep a busy chat from
  /// compacting.
  final _compactHolds = <int, Map<String, int>>{};

  /// Whether what comes for [chatId]'s agent waits behind a compaction its
  /// agent asked for (S165; [holdForCompaction]).
  bool holdsForCompaction(int chatId) =>
      _compactHolds[chatId]?.isNotEmpty ?? false;

  /// The held line's first seq a compaction's hold holds in [chatId]'s
  /// line, or null for none (S165).
  int? _heldFrom(int chatId) => _compactHolds[chatId]?.values.fold<int?>(
    null,
    (low, from) => low == null || from < low ? from : low,
  );

  /// Holds what comes for [chatId]'s agent behind the compaction [key] its
  /// agent asked for (S165; Compactor.compactAsked), as a pick holds it
  /// (S85), until [releaseCompaction] lets it go: from now, or from [from],
  /// a hold the compaction's row kept, put back as the server starts,
  /// before anything is typed. What came before is not its. Returns the
  /// seq it holds from, which its row keeps.
  int holdForCompaction(int chatId, String key, {int? from}) =>
      (_compactHolds[chatId] ??= {}).putIfAbsent(key, () => from ?? _nextSeq);

  /// Joins compaction [from]'s hold for [chatId]'s agent into [into]'s, as
  /// the one folds into the other (S165): it holds from the lower of their
  /// seqs, which it returns, or null when neither holds.
  int? foldHold(int chatId, {required String into, required String from}) {
    final holds = _compactHolds[chatId];
    if (holds == null) return null;
    final theirs = holds.remove(from);
    final ours = holds[into];
    final low = [?ours, ?theirs].fold<int?>(
      null,
      (low, seq) => low == null || seq < low ? seq : low,
    );
    if (low != null) holds[into] = low;
    if (holds.isEmpty) _compactHolds.remove(chatId);
    return low;
  }

  /// Lets go what compaction [key] held for [chatId]'s agent (S165), once
  /// it completed or closed; a later compaction's hold still holds what
  /// came after its own ask. Then it tells the chat ready again.
  void releaseCompaction(int chatId, String key) {
    final holds = _compactHolds[chatId];
    if (holds?.remove(key) == null) return;
    if (holds!.isEmpty) _compactHolds.remove(chatId);
    _typeHeldOf(chatId);
    _tellReady(chatId);
  }

  /// Keeps [notes], the server's own, first in what waits for [chatId]'s
  /// live agent, in their order (S165): on disk and never shown, as a
  /// message hc refused is kept ([typeBack]), so they go in ahead of what
  /// waits, once and whole, a refusal or a restart between. [also] is
  /// written in the same transaction, as a compaction's completion is with
  /// its notes, so a restart never finds one without the other. With no
  /// live agent, [also] alone is written.
  Future<void> keepFirstWith(
    int chatId,
    List<String> notes,
    Future<void> Function(Session session, Transaction transaction) also,
  ) async {
    final live = _liveAgentOf(chatId) != null;
    // Nothing goes past them until they're stored, then they go first:
    // the last taken first, each ahead of the one before.
    final places = live
        ? [
            for (final text in notes.reversed)
              _takePlace(
                chatId,
                text,
                wakes: false,
                pulledBack: true,
                first: true,
              ),
          ].reversed.toList()
        : const <HeldMessage>[];
    final List<HeldMessage> stored;
    try {
      stored = await withSession(
        (session) => session.db.transaction((transaction) async {
          final rows = [
            for (final place in places)
              await HeldMessage.db.insertRow(
                session,
                place,
                transaction: transaction,
              ),
          ];
          await also(session, transaction);
          return rows;
        }),
      );
    } on Object {
      for (final place in places) {
        _leave(place);
      }
      rethrow;
    }
    for (final (index, place) in places.indexed) {
      final held = _held[chatId];
      final at = held?.indexWhere((each) => identical(each, place)) ?? -1;
      if (at < 0) {
        // Dropped while it was written: its chat ended.
        unawaited(_unhold(stored[index]));
      } else {
        held![at] = stored[index];
      }
    }
    _typeHeldOf(chatId);
  }

  /// Types what waits for [chatId]'s live agent, if it takes it now.
  void _typeHeldOf(int chatId) {
    if (_liveAgentOf(chatId) case final agent?) {
      if (gateway.terminals[agent.id] case final terminal?) {
        _typeHeld(terminal);
      }
    }
  }

  /// Takes [chatId]'s pick [taken] where its session took it (S85): its
  /// agent took the commands the server typed for it (Picks), or its resume
  /// came back on it. The pick waiting goes, unless you made another since,
  /// and its line says it, there, as "Opus · high from here".
  Future<void> pickTaken(
    int chatId,
    ({String model, String effort}) taken,
  ) async {
    await _pickGone(chatId, taken);
    await _recordPick(chatId, taken);
    _log(
      'chat $chatId runs on ${_modelName(_chats[chatId]?.agentKind ?? AgentKind.unknown, taken.model)} '
      '· ${taken.effort} from here',
    );
  }

  /// Takes away [chatId]'s pick [tried], which its agent didn't take (S85;
  /// picker.md: "a model the agent refuses is refused there, in its words,
  /// and you pick again"): what it runs on stays as its session names it,
  /// and no line says the pick. One you made since stays.
  Future<void> pickNotTaken(
    int chatId,
    ({String model, String effort}) tried,
  ) async {
    await _pickGone(chatId, tried);
    _log(
      'chat $chatId\'s agent didn\'t take ${tried.model} · ${tried.effort}: '
      'it runs on what it named',
    );
  }

  /// [chatId]'s pick [pick] out of its row, if it is still the one waiting.
  Future<void> _pickGone(
    int chatId,
    ({String model, String effort}) pick,
  ) async {
    final chat = _chats[chatId];
    if (chat == null || _waitingOf(chat) != pick) return;
    try {
      await _keepPick(
        chatId,
        chat.copyWith(pickModel: null, pickEffort: null),
        was: chat,
        move: 'pickGone',
        cause: Cause(Asker.agent, '${pick.model} ${pick.effort}'),
      );
    } on Object catch (error) {
      _log('could not take chat $chatId\'s pick away: $error');
    }
  }

  /// Keeps what [chatId]'s live session names it runs on (S85), [model] by
  /// its id and [effort], as its agent writes it: Claude's status line's
  /// labels, at once ([_keepLabelled]); Codex's thread settings, as its
  /// transcript tells them. From then on its resumes and relaunches pass
  /// them (§8.5), and its row says them. What a session started with its
  /// model or its effort unnamed first names is its agent's own (S98).
  void runsOnRead(int chatId, {required String model, required String effort}) {
    final chat = _chats[chatId];
    if (chat == null || chat.endedAt != null) return;
    _toldOwn(chat, model: model, effort: effort);
    if (chat.model == model && chat.effort == effort && chat.launchKept) {
      return;
    }
    final kept = chat.copyWith(model: model, effort: effort, launchKept: true);
    _chats[chatId] = kept;
    unawaited(
      withSession(
        (db) => Chat.db.updateRow(
          db,
          kept,
          columns: (t) => [t.model, t.effort, t.launchKept],
        ),
      ).then<void>(
        (_) {},
        onError: (Object error) {
          _log('could not keep what chat $chatId runs on: $error');
        },
      ),
    );
    // Told once what told it is taken in.
    scheduleMicrotask(() {
      if (_chats[chatId] case final now?) _announce(now);
    });
  }

  /// Tells the agents' own defaults (S98) what [chat]'s session names it
  /// runs on, [model] and [effort], where its row holds none yet: its
  /// launch named none, and this is the session's first word of it. A chat
  /// from before the rows kept their launch's tells nothing, since nothing
  /// says what its launch named.
  void _toldOwn(Chat chat, {required String? model, required String? effort}) {
    if (!chat.launchKept) return;
    models?.own?.told(
      chat.agentKind,
      model: chat.model == null ? model : null,
      effort: chat.effort == null ? effort : null,
    );
  }

  /// Records that [chatId]'s session took [pick], ids as its agent took
  /// them, and tells its watchers its line (S85).
  Future<void> _recordPick(
    int chatId,
    ({String model, String effort}) pick,
  ) async {
    final kind = _chats[chatId]?.agentKind ?? AgentKind.unknown;
    ChatPick record;
    try {
      record = await withSession(
        (db) => ChatPick.db.insertRow(
          db,
          ChatPick(
            chatId: chatId,
            at: _now().toUtc(),
            model: _modelName(kind, pick.model),
            effort: pick.effort,
          ),
        ),
      );
    } on Object catch (error) {
      _log('could not record chat $chatId\'s pick: $error');
      return;
    }
    (_picks[chatId] ??= []).add(record);
    if (!_liveLines.isClosed) {
      _liveLines.add((chatId: chatId, line: _pickLine(record)));
    }
  }

  /// [pick]'s line in its chat (S85): "Opus · high from here".
  static ChatItem _pickLine(ChatPick pick) => ChatItem(
    id: 'pick:${pick.id}',
    kind: ChatItemKind.runsOn,
    runsOn: RunsOn(model: pick.model, effort: pick.effort),
    truncated: false,
    running: false,
    queued: false,
    at: pick.at,
  );

  /// The lines of [chatId]'s picks its session took (S85), oldest first:
  /// its own alone, never its members'.
  List<ChatItem> pickLinesOf(int chatId) => [
    for (final pick in _picks[chatId] ?? const <ChatPick>[]) _pickLine(pick),
  ];

  /// Keeps on [chatId]'s row the model, effort and permission mode its
  /// transcript names its agent ran with, for a chat paused before the row
  /// kept its launch's (§8.5), before its resume passes them; your
  /// defaults when it names none.
  Future<void> _keepLaunchOf(int chatId) async {
    final chat = _chats[chatId];
    final read = launchInTranscript;
    if (chat == null || chat.launchKept || read == null) return;
    LaunchChoices named;
    try {
      named = await read(chatId);
    } on Object catch (error) {
      _log('could not read chat $chatId\'s launch from its transcript: $error');
      return;
    }
    _keepLaunch(
      chatId,
      model: named.model,
      effort: named.effort,
      permissionMode: named.permissionMode,
    );
  }

  /// Keeps on [chatId]'s row what its agent last ran with (S48), read at a
  /// handover, once its turn has ended: Claude's model and effort from its
  /// terminal's status line labels while hc keeps the terminal, else from
  /// its transcript's latest reply; the permission mode, and all three of
  /// Codex's, from its transcript. A choice no source names stays as kept.
  /// A failed read is logged, and what was read is kept. What a session
  /// started with its model or its effort unnamed first names is its
  /// agent's own (S98).
  Future<void> _keepChoices(int chatId) async {
    final chat = _chats[chatId];
    if (chat == null) return;
    final labels = gateway.terminals[chat.hcAddress]?.labels ?? const {};
    LaunchChoices read = (model: null, effort: null, permissionMode: null);
    if (launchInTranscript case final named?) {
      try {
        read = await named(chatId);
      } on Object catch (error) {
        _log(
          'could not read chat $chatId\'s choices from its transcript: '
          '$error',
        );
      }
    }
    final claude = chat.agentKind == AgentKind.claude;
    final model =
        (claude ? labels[LaunchRecipe.modelLabel] : null) ?? read.model;
    final effort =
        (claude ? labels[LaunchRecipe.effortLabel] : null) ?? read.effort;
    if (_chats[chatId] case final now?) {
      _toldOwn(now, model: model, effort: effort);
    }
    await _keepChosen(
      chatId,
      model: model,
      effort: effort,
      permissionMode: read.permissionMode,
    );
  }

  /// Keeps on [chatId]'s row, a session brought in, what that session ran
  /// with (S48), read once its process stopped, just before its resume:
  /// the model, effort and permission mode its transcript at [path] names,
  /// Claude's effort else from [commandLine], its stopped process's. What
  /// the bring-in named, on the row already, wins; a choice nothing names
  /// takes your default.
  Future<void> _keepSessionChoices(
    int chatId,
    String path,
    LaunchChoices? commandLine,
  ) async {
    final chat = _chats[chatId];
    if (chat == null) return;
    LaunchChoices read = (model: null, effort: null, permissionMode: null);
    try {
      read = await launchNamedIn(chat.agentKind, path);
    } on Object catch (error) {
      _log('could not read the choices of chat $chatId\'s session: $error');
    }
    final now = _chats[chatId]!;
    await _keepChosen(
      chatId,
      model: now.model ?? read.model,
      effort: now.effort ?? read.effort ?? commandLine?.effort,
      permissionMode: now.permissionMode ?? read.permissionMode,
    );
  }

  /// The choices the command line of process [pid], a [kind] agent running
  /// outside the app, names (LaunchRecipe.choicesIn); null when it can't
  /// be read, as once it ended.
  static LaunchChoices? _commandLineOf(AgentKind kind, int pid) {
    try {
      final raw = File('/proc/$pid/cmdline').readAsStringSync();
      return LaunchRecipe.choicesIn(kind, raw.split('\x00'));
    } on FileSystemException {
      return null;
    }
  }

  /// Keeps [model], [effort] and [permissionMode] on [chatId]'s row, each
  /// one that is null staying as kept: in memory now, then on disk, the
  /// write awaited, and a failed one logged.
  Future<void> _keepChosen(
    int chatId, {
    required String? model,
    required String? effort,
    required String? permissionMode,
  }) async {
    final chat = _chats[chatId];
    if (chat == null) return;
    final kept = chat.copyWith(
      model: model ?? chat.model,
      effort: effort ?? chat.effort,
      permissionMode: permissionMode ?? chat.permissionMode,
      launchKept: true,
    );
    if (chat.launchKept &&
        kept.model == chat.model &&
        kept.effort == chat.effort &&
        kept.permissionMode == chat.permissionMode) {
      return;
    }
    _chats[chatId] = kept;
    try {
      await withSession(
        (db) => Chat.db.updateRow(
          db,
          kept,
          columns: (t) => [t.model, t.effort, t.permissionMode, t.launchKept],
        ),
      );
    } on Object catch (error) {
      _log('could not keep chat $chatId\'s choices: $error');
    }
  }

  /// Keeps on [chatId]'s row the model, effort and permission mode its
  /// live agent's [terminal] was launched with, from its command line as hc
  /// keeps it, for an agent launched before the row kept them (§8.5).
  void _keepChoicesOf(HcTerminal terminal, int chatId) {
    final chat = _chats[chatId];
    if (chat == null ||
        chat.launchKept ||
        !terminal.live ||
        terminal.labels.containsKey(LaunchRecipe.versionLabel) ||
        !_isTheChats(terminal)) {
      return;
    }
    final choices = LaunchRecipe.choicesIn(chat.agentKind, terminal.argv);
    _keepLaunch(
      chatId,
      model: choices.model,
      effort: choices.effort,
      permissionMode: choices.permissionMode,
    );
  }

  /// Keeps what [chatId]'s live Claude agent runs on as its status line's
  /// labels name it (S48), at once as they change (S85): a launch that named
  /// none, and a pick or a `/model` typed into its session alike
  /// ([runsOnRead]).
  void _keepLabelled(HcTerminal terminal, int chatId) {
    final chat = _chats[chatId];
    if (chat == null ||
        chat.agentKind != AgentKind.claude ||
        !terminal.live ||
        !_isTheChats(terminal)) {
      return;
    }
    final model = terminal.labels[LaunchRecipe.modelLabel];
    final effort = terminal.labels[LaunchRecipe.effortLabel];
    if (model == null || effort == null) return;
    runsOnRead(chatId, model: model, effort: effort);
  }

  /// Keeps [model], [effort] and [permissionMode] as [chatId]'s launch's:
  /// in memory now, then on its row.
  void _keepLaunch(
    int chatId, {
    required String? model,
    required String? effort,
    required String? permissionMode,
  }) {
    final kept = _chats[chatId]!.copyWith(
      model: model,
      effort: effort,
      permissionMode: permissionMode,
      launchKept: true,
    );
    _chats[chatId] = kept;
    unawaited(
      withSession(
        (db) => Chat.db.updateRow(
          db,
          kept,
          columns: (t) => [t.model, t.effort, t.permissionMode, t.launchKept],
        ),
      ).then<void>(
        (_) {},
        onError: (Object error) {
          _log('could not keep chat $chatId\'s launch: $error');
        },
      ),
    );
  }

  /// Ends [chatId]'s agent, marked pausing, as Stop ends it (§21): its
  /// terminal's end pauses the chat. Completes once the chat is paused.
  Future<void> endForPause(int chatId) async {
    // What it ran with, its turn ended and nothing more typed, before its
    // terminal ends: its resume passes it (S48).
    final ending = agentOf(chatId)?.id;
    await _keepChoices(chatId);
    // Finished by something else while that was read, as a reconnect's
    // recovery ends a relaunch that stands: its end, and an agent back
    // since, are that one's, and this goes no further.
    if (agentOf(chatId)?.id != ending || !(_chats[chatId]?.pausing ?? false)) {
      if (_endWrites[chatId] case final pausing?) await pausing;
      return;
    }
    if (agentOf(chatId) case final agent? when agent.live) {
      await stop(agent.id);
    }
    // Its end may be on its way still: its row is paused once it lands.
    // Only while it's marked pausing: paused since, it may be back already,
    // as a relaunch or a message that wakes it resumes it at once, and
    // only its new terminal's end ends it.
    if (_chats[chatId]?.pausing ?? false) {
      await _ended(chatId);
    } else if (_endWrites[chatId] case final pausing?) {
      await pausing;
    }
  }

  /// Relaunches [chatId]'s paused agent with the §8 recipe and its session,
  /// in its folder, with its role's instructions (§19, §21): a member as a
  /// child of its coordinator's terminal while that runs. Returns its agent;
  /// readiness follows on the fleet, and what the chat held goes in once
  /// it is ready. A second resume while one runs shares it; a chat whose
  /// agent is live returns that agent; one pausing resumes once paused.
  /// When hc's answer is lost, the chat stays paused until hc reports its
  /// terminal, as a launch's does (§12.3).
  ///
  ///
  /// It's an operation on the chat's pause mark (S161, rule B;
  /// Chat.pauseMarkBy): [by]'s step, Resume all's, which took the mark
  /// already; else one of its own, which takes it, calling off any pause
  /// Pause all has under way there. Pause all's hold on the chat ends once
  /// its agent is back (SPEC §21), at once for one still running; one that
  /// fails for good stays paused and held. The mark is retired as the
  /// resume ends, back or failed for good, while [by] still owns it. One
  /// whose answer hc lost goes on, owed, until its terminal joins.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `stopped` for one that ended, or has no session to resume,
  /// or whose mark a pause took meanwhile; and what hc refuses.
  Future<AgentView> resume(int chatId, {String? by}) async {
    final operation = by ?? newPauseOperation('resume');
    final taken = by == null ? takePauseMarks([chatId], by: operation) : null;
    final resumed = _resumeOnce(chatId);
    try {
      await taken;
      final agent = await resumed;
      await retirePauseMark(chatId, operation);
      return agent;
    } on Object {
      if (!(_chats[chatId]?.resuming ?? false)) {
        await retirePauseMark(chatId, operation);
      }
      rethrow;
    }
  }

  /// [chatId]'s resume, shared with the one under way.
  Future<AgentView> _resumeOnce(int chatId) {
    if (_resumes[chatId] case final going?) return going;
    final resumed = _resume(chatId);
    _resumes[chatId] = resumed;
    unawaited(
      resumed.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
        if (identical(_resumes[chatId], resumed)) _resumes.remove(chatId);
        // Ready already, as it reported before its resume ended: what
        // waited for it in other chats goes in too, since that report
        // found it still resuming (§21).
        if (turnEnded(_liveAgentOf(chatId)?.status?.state)) {
          _tellReady(chatId);
          _typeWaitingOn(chatId);
        }
      }),
    );
    return resumed;
  }

  Future<AgentView> _resume(int chatId) async {
    await _readBoth();
    var chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    // Its mark as it starts: a pause taking it later stops it (S161).
    final since = chat.pauseMarkBy;
    if (chat.pausing) {
      // Its pause ends first, or its chat goes (S161).
      await chatChanges
          .where(
            (changed) =>
                changed.chat.id == chatId &&
                (changed.gone || !changed.chat.pausing),
          )
          .first
          .timeout(
            stopWait * 3,
            onTimeout: () => ChatChange(_chats[chatId] ?? chat!),
          );
      final now = _chats[chatId];
      if (now == null) {
        throw AgentException(
          kind: AgentErrorKind.notFound,
          message: 'no chat $chatId',
        );
      }
      chat = now;
    }
    if (agentOf(chatId) case final agent? when agent.live) {
      // Back already: Pause all no longer holds it (SPEC §21; S161).
      await _letGoOfPauseAll(chatId);
      return agent;
    }
    final session = chat.sessionId;
    // Started fresh, it needs no session, and an ended chat starts too
    // (S101).
    if (!chat.freshing &&
        (chat.endedAt != null || chat.pausedAt == null || session == null)) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: 'chat $chatId isn\'t paused: nothing to resume',
      );
    }
    checkPauseMark(chatId, since, resuming: true);
    // One resume runs: a mark that stands is replayed (§21, §8.5).
    if (chat.resuming) return _replayResume(chat, session, since);
    _launching.add(chatId);
    final marked = chat.copyWith(resuming: true);
    final Chat stored;
    try {
      stored = await withSession(
        (db) => _writeState(
          db,
          marked,
          columns: (t) => [t.resuming],
          move: 'resume',
          cause: marked.relaunching
              ? const Cause(Asker.server, 'its relaunch')
              : marked.freshing
              ? const Cause(Asker.you, 'Start fresh')
              : const Cause(Asker.you, 'Resume'),
        ),
      );
    } on Object {
      _launching.remove(chatId);
      rethrow;
    }
    _chats[chatId] = AgentRows.withWritten(
      _chats[chatId]!.copyWith(resuming: true),
      stored,
      (t) => [t.resuming],
    );
    // Every device shows it resuming until a terminal joins (§21).
    _announce(_chats[chatId]!);
    return _runResume(chatId, session);
  }

  /// Replays [chat]'s resume, its mark standing (§21, Resume runs once),
  /// as a bring-in replays a stuck launch (§8.5, Again, safely): the
  /// terminal hc reports for the chat or its session joins it; when hc
  /// shows none, and for Claude no live process's record names [session],
  /// the same launch runs again. Throws [AgentException] `running` for a
  /// Claude session a process may still run.
  Future<AgentView> _replayResume(
    Chat chat,
    String? session,
    String? since,
  ) async {
    final chatId = chat.id!;
    HcTerminal? reported() =>
        _reportedFor(chatId) ??
        switch (session == null ? null : _labelledWith(session)) {
          final terminal? when chatIdOf(terminal) == chatId => terminal,
          _ => null,
        };
    if (reported() case final terminal?) return _joined(terminal, chatId);
    // A fresh start runs a new session: no process runs it (S101).
    if (session != null &&
        !chat.freshing &&
        chat.agentKind == AgentKind.claude &&
        outside != null) {
      final run = (await outside!.claudeRuns()).of(session);
      if (run.state != SessionState.notRunning) {
        throw AgentException(
          kind: AgentErrorKind.running,
          message: 'session $session may still run: not resuming it again',
        );
      }
    }
    // Read again with nothing awaited before the run.
    if (reported() case final terminal?) return _joined(terminal, chatId);
    checkPauseMark(chatId, since, resuming: true);
    _log('chat $chatId\'s resume had no terminal in hc: running it again');
    _launching.add(chatId);
    return _runResume(chatId, session);
  }

  /// [terminal], hc's for [chatId], joined to the chat as its agent.
  Future<AgentView> _joined(HcTerminal terminal, int chatId) async {
    await _adopt(terminal);
    return _viewFor(terminal, chatId);
  }

  /// Runs [chatId]'s resume of [session], its chat marked resuming and
  /// launching: its terminal joins it, and the marks go. A chat marked
  /// freshing starts a new session instead, from its role's instructions
  /// alone, and its Start fresh is recorded once it's in (S101).
  Future<AgentView> _runResume(int chatId, String? session) async {
    await _keepLaunchOf(chatId);
    // Its role as its file holds it now, which the row keeps from here
    // (S101; agents.md, A role), and what it leaves out (S121): the one
    // it was given since it was made, when it was (S133), no role's
    // instructions none.
    final taking = _chats[chatId]!.takesRole;
    final (:body, :role) = await _roleNow(
      taking == null
          ? _chats[chatId]!
          : _chats[chatId]!.copyWith(role: taking.role, roleBody: null),
    );
    final leaving = await _leavingOut(_chats[chatId]!.agentKind, role);
    _chats[chatId] = _chats[chatId]!.copyWith(roleBody: body);
    final chat = _chats[chatId]!;
    final fresh = chat.freshing;
    final skills = _skillsFor(chat.agentKind, chat.coordinatorChatId);
    // A token of its own, made with the secret the row keeps (§20).
    final token = newToken(_secure, chat.tokenSecret!);
    final before = chat.tokenHash;
    _chats[chatId] = chat.copyWith(tokenHash: tokenHashOf(token));
    final coordinator = chat.coordinatorChatId;
    final parent = coordinator == null ? null : agentOf(coordinator);
    // Your pick that waits is what it comes back on (S85; picker.md, When a
    // pick applies), and what its session runs from then.
    final pick = _waitingOf(chat);
    final recipe = LaunchRecipe.forAgent(
      kind: chat.agentKind,
      chatId: chatId,
      hooksDirectory: hooksDirectory,
      model: pick?.model ?? chat.model,
      effort: pick?.effort ?? chat.effort,
      permissionMode: chat.permissionMode,
      session: fresh ? null : session,
      cwd: chat.cwd,
      instructions: chat.roleBody,
      token: token,
      quiet: chat.coordinatorChatId == null,
      // Which a resumed Codex session doesn't take: it holds its first
      // instructions, and is typed the skills it lacks once ready. A fresh
      // one takes them, as a new chat's does.
      codexSkills: skills,
      leftOut: leaving.leftOut,
      hooksSettings: leaving.hooksSettings,
    );
    _log(
      fresh
          ? 'starting chat $chatId fresh'
          : 'resuming chat $chatId\'s session $session',
    );
    final HcTerminal terminal;
    try {
      // As a bring-in's replay revives its chat (§8.5): an end seen while
      // the row is written ends it, and a late terminal is a second one.
      terminal = await _revive(
        chatId,
        run: () => gateway.run(
          argv: recipe.argv,
          cwd: chat.cwd,
          env: recipe.env,
          labels: recipe.labels,
          parent: parent != null && parent.live ? parent.id : null,
          outliveParent: coordinator != null,
          noNotify: coordinator != null,
          timeout: runTimeout,
        ),
        // Back: a relaunch's mark goes with the resume's (§8.6), and Pause
        // all's (S95); on your pick, which is what it runs on from here,
        // kept as its launch's, the pick waiting gone, unless you made
        // another meanwhile (S85). Started fresh, its mark goes, an ended
        // one runs again, and a Codex session holds its skills (S101); its
        // hash is of what it left out (S121, S124). A role it was given
        // since it was made is its own from here (S133), a Codex session
        // on its own owing the compaction that takes it in.
        revived: (chat, address) {
          final taken = pick != null && _waitingOf(chat) == pick;
          return chat.copyWith(
            hcAddress: address,
            pausedAt: null,
            resuming: false,
            relaunching: false,
            inPauseAll: false,
            model: pick?.model ?? chat.model,
            effort: pick?.effort ?? chat.effort,
            launchKept: pick != null || chat.launchKept,
            pickModel: taken ? null : chat.pickModel,
            pickEffort: taken ? null : chat.pickEffort,
            freshing: fresh ? false : chat.freshing,
            endedAt: fresh ? null : chat.endedAt,
            skillsHash: fresh && skills != null
                ? CodexSkills.hashOf(skills)
                : chat.skillsHash,
            leftOutHash: leaving.leftOut.hash,
            role: taking == null ? chat.role : taking.role,
            takesRole: taking == null ? chat.takesRole : null,
            compactsForRole: _owedBy(chat, took: taking != null, fresh: fresh),
          );
        },
        columns: (t) => [
          t.hcAddress,
          t.pausedAt,
          t.resuming,
          t.relaunching,
          t.inPauseAll,
          t.model,
          t.effort,
          t.launchKept,
          t.pickModel,
          t.pickEffort,
          t.roleBody,
          t.leftOutHash,
          if (fresh) ...[t.freshing, t.endedAt, t.skillsHash],
          if (taking != null) ...[t.role, t.takesRole],
          t.compactsForRole,
        ],
        joined: (_) async {
          await _resumedNow(chatId);
          if (fresh) await _freshNow(chatId);
        },
      );
    } on _NotRun catch (failed) {
      final error = failed.error;
      if (_refused(error)) {
        // hc ran nothing: it is plainly paused again, and a pick waits for
        // its next resume.
        if (_chats[chatId] case final now?) {
          _chats[chatId] = now.copyWith(tokenHash: before, resuming: false);
        }
        try {
          final asked = _chats[chatId]!;
          final stored = await withSession(
            (db) => _writeState(
              db,
              asked,
              columns: (t) => [t.resuming],
              move: 'launchRefused',
              cause: const Cause(Asker.hc, 'hc ran nothing'),
            ),
          );
          if (_chats[chatId] case final now?) {
            _chats[chatId] = AgentRows.withWritten(
              now,
              stored,
              (t) => [t.resuming],
              asked: asked,
            );
          }
        } on Object catch (writeError) {
          _log('could not clear chat $chatId\'s resume: $writeError');
        }
        _announce(_chats[chatId]!);
        throw _agentError(error) ?? error;
      }
      try {
        await withSession(
          (db) => Chat.db.updateRow(
            db,
            _chats[chatId]!,
            columns: (t) => [t.tokenHash],
          ),
        );
      } on Object catch (writeError) {
        _log('could not record chat $chatId\'s new token: $writeError');
      }
      // Its mark stands: the terminal joins it, or a resume replays it.
      return _lost(chatId, error);
    }
    if (gateway.terminals[terminal.address] case final now?) {
      if (_views.containsKey(now.address)) {
        // Ready already, as its events came before the row named it.
        _typeHeld(now);
      } else {
        // A relaunch's agent, held out of the fleet until now (§8.6).
        _update(now);
      }
    }
    // It runs on your pick from here (S85).
    if (pick != null) await _recordPick(chatId, pick);
    return _viewFor(terminal, chatId);
  }

  /// When [chat]'s launch now owes its role's compaction (S133;
  /// [Chat.compactsForRole]): now for a Codex session resumed on a role
  /// it [took], which keeps the instructions it started with until it
  /// compacts; none for a [fresh] start, which starts on them, or for
  /// Claude, whose resume takes them; else what it owed already, as a
  /// session paused again before it compacted owes it still.
  DateTime? _owedBy(Chat chat, {required bool took, required bool fresh}) {
    if (fresh || chat.agentKind != AgentKind.codex) return null;
    return took ? _now().toUtc() : chat.compactsForRole;
  }

  /// Records that [chatId]'s agent came back, on its latest pause, and
  /// tells its watchers (§21).
  Future<void> _resumedNow(int chatId) async {
    final pause = _pauses[chatId]?.lastOrNull;
    if (pause == null || pause.resumedAt != null) return;
    final resumed = pause.copyWith(resumedAt: _now().toUtc());
    try {
      await withSession(
        (db) =>
            ChatPause.db.updateRow(db, resumed, columns: (t) => [t.resumedAt]),
      );
    } on Object catch (error) {
      _log('could not record chat $chatId\'s resume: $error');
    }
    final pauses = _pauses[chatId]!;
    pauses[pauses.indexWhere((each) => each.id == pause.id)] = resumed;
    _tellPause(chatId, resumed, resumed: true);
  }

  /// Gives [text] to [chatId]'s agent (§9.6, §21): typed in at once, as
  /// [send] does, while its agent is live and nothing waits for it; else
  /// kept on disk until its agent takes it, after what waits already, and
  /// a paused agent, or one marked pausing once paused, resumes for it.
  /// [caller] is the terminal it comes from, another agent's (§20): sent to
  /// one of a pausing coordinator's team marked pausing or paused, or to
  /// one Pause all holds (S95), it waits for that one's next resume, and
  /// resumes nobody. Yours naming a paused
  /// member of the chat's team with an @ resumes that one, and waits until
  /// it is ready (§21). Yours wakes an ended chat, and an ended member it
  /// names, as a paused one, on the session it ran last ([_holdWaking]).
  /// Returns whether it waits. Yours, once taken, typed
  /// or kept, clears the chat's draft (§6), unless it [keepsDraft], as
  /// yours in a thread does (S94); another agent's leaves it.
  ///
  /// Your [images] are saved first, in the chat's folder ([ChatImages]),
  /// and the message names each one's path on a line of its own after its
  /// words, typed or kept (S72): one refused refuses the message, and
  /// nothing is saved or sent.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `stopped` for one that ended, archived or with no session
  /// to resume, another agent's to any that ended, or one with no agent to
  /// take it; `invalid` for an image refused; and what [send] throws.
  Future<bool> sendToChat(
    int chatId,
    String text, {
    String? caller,
    List<ChatImage> images = const [],
    bool keepsDraft = false,
  }) async {
    await _readBoth();
    final chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    if (caller == null) {
      if (_holdWaking(chatId, text, images: images, keepsDraft: keepsDraft)
          case final held?) {
        return held;
      }
    }
    final now =
        !_waitsFor(chatId) &&
        (caller != null || _namedAsleep(chatId, text).isEmpty);
    final agent = agentOf(chatId);
    if (now && (chat.endedAt != null || agent == null || !agent.live)) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: 'chat $chatId has no agent running',
      );
    }
    // Saved with nothing awaited: it keeps its place in the lane (§22).
    // Going in now, it is noted as it is saved.
    final paths = images.isEmpty
        ? const <String>[]
        : _saveImages(chatId, images, typed: now);
    final message = ChatImages.messageWith(text, paths);
    try {
      if (now) {
        return await send(
          agent!.id,
          message,
          caller: caller,
          keepsDraft: keepsDraft,
        );
      }
      final team = chat.coordinatorChatId ?? chatId;
      await _holdFor(
        chatId,
        message,
        caller: caller,
        // Another agent's wakes none that Pause all holds (S95).
        wakes:
            caller == null ||
            !(_teamsPausing.contains(team) || chat.inPauseAll),
      );
    } on Object catch (error) {
      // Refused, it never went in: nothing it saved stays. A lost answer
      // may have typed it, and keeps them.
      if (paths.isNotEmpty &&
          !(error is AgentException &&
              error.kind == AgentErrorKind.unavailable)) {
        this.images?.drop(chatId, paths);
      }
      rethrow;
    }
    if (caller == null) _tookYours(chatId, keepsDraft: keepsDraft);
    return true;
  }

  /// Saves [images] in chat [chatId]'s folder, at once, and returns their
  /// paths; with [typed], for a message going in now, noted as it
  /// ([ChatImages.save]).
  ///
  /// Throws [AgentException] `invalid` for one refused, or with no
  /// [images] store.
  List<String> _saveImages(
    int chatId,
    List<ChatImage> images, {
    bool typed = false,
  }) => switch (this.images) {
    final store? => store.save(chatId, images, typed: typed),
    null => throw AgentException(
      kind: AgentErrorKind.invalid,
      message: 'this server keeps no images',
    ),
  };

  /// Notes the chat's images [text], a message of yours going into
  /// [chatId]'s agent now, names ([ChatImages.typed]), for Claude's lines
  /// of it queued, which name none.
  void _noteImages(int chatId, String text) {
    final store = images;
    if (store == null) return;
    final back = store.readBack(chatId, text);
    store.typed(chatId, back.ids);
  }

  /// The bytes of chat [chatId]'s image [imageId] (S72), as a message of
  /// yours named it ([ChatItem.images]): from its folder only.
  ///
  /// Throws [AgentException] `notFound` for one that isn't there.
  Future<ByteData> image(int chatId, String imageId) => switch (images) {
    final store? => store.read(chatId, imageId),
    null => throw AgentException(
      kind: AgentErrorKind.notFound,
      message: 'no image $imageId in chat $chatId',
    ),
  };

  /// Deletes [chat]'s row, a chat that never came in, and its images with
  /// it: a chat's images stay while it does (S72).
  Future<void> _deleteChat(Chat chat) async {
    await withSession((db) => Chat.db.deleteRow(db, chat));
    try {
      await images?.forget(chat.id!);
    } on FileSystemException catch (error) {
      _log("could not remove chat ${chat.id}'s images: $error");
    }
  }

  /// Whether what comes for [chatId]'s agent waits in the database (§21):
  /// its chat is marked pausing, paused or resuming, its pick goes in
  /// (S85), its role's compaction is owed (S133), its agent's asked one
  /// hasn't gone in (S165), unless what's typed [resumes] the turn that
  /// one waits for, or a message waits for it there already, or is going
  /// in.
  bool _waitsFor(int chatId, {bool resumes = false}) {
    final chat = _chats[chatId];
    if (chat == null) return false;
    // What waits behind that compaction waits behind the resume too.
    final holding = holdsForCompaction(chatId);
    final behind = resumes && holding;
    return chat.pausing ||
        _picking.contains(chatId) ||
        _holdsForRole(chatId) ||
        (!resumes && holding) ||
        chat.pausedAt != null ||
        chat.resuming ||
        _resumes.containsKey(chatId) ||
        (!behind &&
            (_held[chatId]?.any((m) => m.state != HeldState.typed) ?? false));
  }

  /// Keeps [text] for [chatId]'s agent, on disk, tells its watchers, and
  /// gets it to the agent: typed once a live one is ready, or, when it
  /// [wakes] it, a paused agent resumed for it now, one pausing once it is
  /// paused. Yours naming a paused member of the team with an @ resumes
  /// that one too, and waits until it is ready (§21).
  Future<void> _holdFor(
    int chatId,
    String text, {
    String? caller,
    bool wakes = true,
    HeldMessage? place,
  }) async {
    final named = caller == null ? _namedAsleep(chatId, text) : const <int>[];
    // It waits for the first it names only: what comes after it for
    // another of them waits for that one in turn. One whose send took its
    // place keeps it.
    final message = place != null
        ? await _store(place)
        : await _hold(
            chatId,
            text,
            caller: caller,
            wakes: wakes,
            forChatId: named.firstOrNull,
          );
    if (!_liveLines.isClosed) {
      _liveLines.add((
        chatId: chatId,
        line: heldOf(chatId).lastWhere((item) => item.id == heldId(message)),
      ));
    }
    for (final (index, asleep) in named.indexed) {
      // Each it names resumes; one pausing once paused, as what wakes it
      // does: the first by the message waiting for it.
      final chat = _chats[asleep]!;
      if (chat.pausedAt != null && !chat.pausing) {
        _resumeLogged(asleep);
      } else if (index > 0) {
        _wakeOnPause.add(asleep);
      }
    }
    final chat = _chats[chatId]!;
    if (wakes && chat.pausedAt != null && !chat.pausing) {
      _resumeLogged(chatId);
    } else if (agentOf(chatId) case final live? when live.live) {
      if (gateway.terminals[live.id] case final terminal?) _typeHeld(terminal);
    }
  }

  /// Your @ before a team name: `@reviewer`, `@coordinator`.
  static final _mention = RegExp(
    r'(?<![A-Za-z0-9_@-])@([a-z0-9_-]{1,32})(?![A-Za-z0-9_-])',
  );

  /// The chats of the members of [chatId]'s team that [text] names with
  /// an @ and are paused or pausing (§21), in the order it names them.
  List<int> _namedAsleep(int chatId, String text) => [
    for (final named in _named(chatId, text))
      if (named.pausedAt != null || named.pausing) named.id!,
  ];

  /// The chats of the members of [chatId]'s team that [text] names with
  /// an @, each once, in the order it names them: a coordinator's members
  /// by their names, and a member's siblings and its coordinator.
  List<Chat> _named(int chatId, String text) {
    final chat = _chats[chatId];
    if (chat == null) return const [];
    final team = chat.coordinatorChatId ?? chatId;
    final named = <Chat>[];
    for (final match in _mention.allMatches(text)) {
      final name = match.group(1)!;
      final member = name == 'coordinator'
          ? (team == chatId ? null : _chats[team])
          : _memberNamed(team, name);
      if (member == null ||
          member.id == chatId ||
          named.any((each) => each.id == member.id)) {
        continue;
      }
      named.add(member);
    }
    return named;
  }

  /// The newest chat of [team]'s members named [name] that hasn't ended:
  /// live, pausing or paused; else the newest that has, which yours wakes
  /// (S111).
  Chat? _memberNamed(int team, String name) {
    Chat? newest;
    Chat? newestEnded;
    for (final chat in _chats.values) {
      if (chat.coordinatorChatId != team || chat.memberName != name) continue;
      if (chat.endedAt != null && chat.pausedAt == null) {
        if (newestEnded == null ||
            chat.createdAt.isAfter(newestEnded.createdAt)) {
          newestEnded = chat;
        }
      } else if (newest == null || chat.createdAt.isAfter(newest.createdAt)) {
        newest = chat;
      }
    }
    return newest ?? newestEnded;
  }

  /// Keeps yours, [text] to [chatId], when it wakes ended chats (S111;
  /// §21): [chatId] itself, and each ended member of its team it names
  /// with an @, one with no session passed over, each paused at its end to
  /// resume as a paused chat does ([_pauseEnded]). Its place in [chatId]'s
  /// line is taken first, as the server receives it, with nothing awaited,
  /// so what comes after it waits behind it while they wake (§22); then it
  /// is kept as yours for a paused agent is, waiting for the first member
  /// it names. Its [images] are saved before, as [sendToChat] saves them.
  /// Null, with nothing taken, when it wakes none; else completes with
  /// true, as it waits.
  ///
  /// Throws [AgentException] `stopped` for [chatId] ended with no session
  /// to resume, and what saving its images or keeping it throws: then it
  /// leaves its place, and its images go.
  Future<bool>? _holdWaking(
    int chatId,
    String text, {
    List<ChatImage> images = const [],
    bool keepsDraft = false,
  }) {
    final itself = _wakesFromEnd(chatId);
    final named = [
      for (final member in _named(chatId, text))
        if (_wakesFromEnd(member.id!)) member.id!,
    ];
    if (!itself && named.isEmpty) return null;
    final paths = images.isEmpty
        ? const <String>[]
        : _saveImages(chatId, images);
    final message = ChatImages.messageWith(text, paths);
    final place = _takePlace(chatId, message);
    return () async {
      try {
        try {
          if (itself && !await _pauseEnded(chatId)) {
            throw AgentException(
              kind: AgentErrorKind.stopped,
              message:
                  'chat $chatId has no session to resume: Start fresh starts '
                  'a new one',
            );
          }
          for (final member in named) {
            await _pauseEnded(member);
          }
        } on Object {
          _leave(place);
          rethrow;
        }
        await _holdFor(
          chatId,
          message,
          place: _placeFor(place, _namedAsleep(chatId, text).firstOrNull),
        );
      } on Object catch (error) {
        // As [sendToChat]'s: a lost answer may have kept it, and its images.
        if (paths.isNotEmpty &&
            !(error is AgentException &&
                error.kind == AgentErrorKind.unavailable)) {
          this.images?.drop(chatId, paths);
        }
        rethrow;
      }
      _tookYours(chatId, keepsDraft: keepsDraft);
      return true;
    }();
  }

  /// [place], unstored, waiting for [forChatId]'s agent from here, where it
  /// stands in its chat's line.
  HeldMessage _placeFor(HeldMessage place, int? forChatId) {
    if (place.forChatId == forChatId) return place;
    final now = place.copyWith(forChatId: forChatId);
    final held = _held[place.chatId];
    final at = held?.indexWhere((each) => identical(each, place)) ?? -1;
    if (at >= 0) held![at] = now;
    return now;
  }

  /// Whether yours wakes [chatId] from its end (S111): it ended, with no
  /// agent and no fresh start or resume under way, and isn't archived,
  /// which keeps it ended. A message of yours waiting for it, as one
  /// waking it already, doesn't keep it from waking: it shares that one's.
  bool _wakesFromEnd(int chatId) {
    final chat = _chats[chatId];
    return chat != null &&
        chat.endedAt != null &&
        chat.pausedAt == null &&
        chat.archivedAt == null &&
        !chat.freshing &&
        !chat.resuming &&
        !_resumes.containsKey(chatId) &&
        _liveAgentOf(chatId) == null;
  }

  /// Pauses [chatId], ended, at its end, to resume the session it ran last
  /// (S111): its newest transcript's whose file is there, else its row's,
  /// as Detach and Start fresh read an ended chat's, on the model and
  /// effort its row keeps. Its ended terminal goes from hc, as a pause's
  /// own end removes one (S104). Completes with whether it stands: false,
  /// still ended, with no such session. One under way is shared.
  Future<bool> _pauseEnded(int chatId) => _endPauses[chatId] ??=
      () async {
        final session =
            await _newestSession(chatId, onDisk: true) ??
            _chats[chatId]?.sessionId;
        final chat = _chats[chatId];
        if (chat == null) return false;
        // Back meanwhile, as started fresh.
        if (chat.endedAt == null) return true;
        if (session == null) return false;
        await _pausedAt(chatId, session, chat.endedAt!);
        await _removeEnded(chat.hcAddress);
        return true;
      }().whenComplete(() {
        _endPauses.remove(chatId);
      });

  /// [chatId]'s name in its team, as an @ names it: `coordinator` for the
  /// coordinator, a member's name for a member.
  String? _teamName(int chatId) {
    final chat = _chats[chatId];
    if (chat == null) return null;
    return chat.coordinatorChatId == null ? 'coordinator' : chat.memberName;
  }

  /// Whether what waits on [chatId] may go in (§21): its agent is ready,
  /// or its chat ended, so nothing comes to wait for.
  bool _namedReady(int chatId) {
    final chat = _chats[chatId];
    if (chat == null) return true;
    if (chat.pausing || chat.pausedAt != null || chat.resuming) return false;
    if (chat.endedAt != null) return true;
    final agent = agentOf(chatId);
    return agent != null && agent.live && turnEnded(agent.status?.state);
  }

  /// Types into each chat what waited for [chatId] to be ready (§21).
  void _typeWaitingOn(int chatId) {
    for (final MapEntry(key: waiting, value: held) in _held.entries.toList()) {
      if (!held.any((m) => m.forChatId == chatId)) continue;
      final agent = agentOf(waiting);
      if (agent == null || !agent.live) continue;
      if (gateway.terminals[agent.id] case final terminal?) _typeHeld(terminal);
    }
  }

  /// Resumes [chatId], its failure logged.
  void _resumeLogged(int chatId) {
    unawaited(
      resume(chatId).then<void>(
        (_) {},
        onError: (Object error) {
          _log('could not resume chat $chatId for its message: $error');
        },
      ),
    );
  }

  /// Ends [chatId]'s agent for its relaunch again (§8.6), its pause's end
  /// as a restart's goes on (§21): it resumes at once once it ended.
  void _endRelaunchLogged(int chatId) {
    _log('ending chat $chatId\'s agent again for its relaunch');
    unawaited(
      endForPause(chatId).then<void>(
        (_) {},
        onError: (Object error) {
          _log('could not end chat $chatId\'s agent for its relaunch: $error');
        },
      ),
    );
  }

  /// Marks the coordinator chat [coordinatorChatId]'s team pausing (§21),
  /// until [on] is false once the coordinator has paused itself: another
  /// agent's message to one of the team marked pausing or paused then
  /// resumes nobody.
  void teamPausing(int coordinatorChatId, {required bool on}) {
    if (on) {
      _teamsPausing.add(coordinatorChatId);
    } else {
      _teamsPausing.remove(coordinatorChatId);
    }
  }

  /// Pause all no longer holds chat [chatId] (Chat.inPauseAll), its agent
  /// back: its row written, then told.
  Future<void> _letGoOfPauseAll(int chatId) async {
    final chat = _chats[chatId];
    if (chat == null || !chat.inPauseAll) return;
    final stored = await withSession(
      (db) => _writeState(
        db,
        chat.copyWith(inPauseAll: false),
        columns: (t) => [t.inPauseAll],
        move: 'pauseAllGone',
        cause: const Cause(Asker.server, 'its agent is back'),
      ),
    );
    // Only the mark: any other write may have changed the row meanwhile.
    if (_chats[chatId] case final current?) {
      _chats[chatId] = AgentRows.withWritten(
        current.copyWith(inPauseAll: false),
        stored,
        (t) => [t.inPauseAll],
      );
      _announce(_chats[chatId]!);
    }
  }

  /// A new operation on the chats' pause marks (S161, rule B;
  /// Chat.pauseMarkBy), as `<kind>:<id>`: [kind] `pause-all`,
  /// `resume-all`, `pause` or `resume`, its id unique across restarts.
  String newPauseOperation(String kind) =>
      '$kind:${_secure.nextInt(1 << 32).toRadixString(36)}'
      '${_secure.nextInt(1 << 32).toRadixString(36)}';

  /// Whether [operation] resumes: Resume all's, or a chat's own resume.
  static bool isResumeOperation(String operation) =>
      operation.startsWith('resume:') || operation.startsWith('resume-all:');

  /// Whether operation [by] owns chat [chatId]'s pause mark, its step there
  /// still owed (S161, rule B).
  bool owesPause(int chatId, String by) {
    final chat = _chats[chatId];
    return chat != null && chat.pauseMarkBy == by && chat.pauseMarkOwed;
  }

  /// Throws [AgentException] `stopped` once an operation of the other kind
  /// took chat [chatId]'s pause mark since it stood at [since] (S161, rule
  /// B): a pause under way, or with [resuming] a resume, stops before its
  /// next effect. One of its own kind shares it, and it goes on.
  void checkPauseMark(int chatId, String? since, {required bool resuming}) {
    if (pauseMarkTurned(chatId, since, resuming: resuming)) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message:
            'chat $chatId\'s ${resuming ? 'resume' : 'pause'} was called off '
            'by ${_chats[chatId]?.pauseMarkBy}',
      );
    }
  }

  /// Whether an operation of the other kind took chat [chatId]'s pause
  /// mark since it stood at [since], as [checkPauseMark] reads it.
  bool pauseMarkTurned(int chatId, String? since, {required bool resuming}) {
    final owner = _chats[chatId]?.pauseMarkBy;
    if (owner == null || owner == since) return false;
    return isResumeOperation(owner) != resuming;
  }

  /// Operation [by] takes the pause marks of the chats [chatIds], its step
  /// owed on each (S161, rule B; Chat.pauseMarkBy), in one write; with
  /// [held], Pause all's hold too (Chat.inPauseAll). Each row is told.
  Future<void> takePauseMarks(
    Iterable<int> chatIds, {
    required String by,
    bool? held,
  }) async {
    await _readBoth();
    final ids = {
      for (final chatId in chatIds)
        if (_chats.containsKey(chatId)) chatId,
    };
    if (ids.isEmpty) return;
    final stored = await withSession(
      (db) => held == null
          ? Chat.db.updateWhere(
              db,
              columnValues: (t) => [t.pauseMarkBy(by), t.pauseMarkOwed(true)],
              where: (t) => t.id.inSet(ids),
            )
          // Pause all's hold is the state's: each row with its record
          // (S167), all or none, as in one write.
          : _rows.writeAll(
              db,
              [
                for (final chatId in ids)
                  _chats[chatId]!.copyWith(
                    pauseMarkBy: by,
                    pauseMarkOwed: true,
                    inPauseAll: held,
                  ),
              ],
              columns: (t) => [t.pauseMarkBy, t.pauseMarkOwed, t.inPauseAll],
              move: held ? 'pauseAllHolds' : 'pauseAllLetsGo',
              cause: Cause(
                Asker.you,
                isResumeOperation(by) ? 'Resume all' : 'Pause all',
              ),
            ),
    );
    // Only the marks: any other write may have changed the rows meanwhile.
    final kept = {for (final it in stored) it.id: it};
    for (final chatId in ids) {
      if (_chats[chatId] case final current?) {
        final marked = current.copyWith(
          pauseMarkBy: by,
          pauseMarkOwed: true,
          inPauseAll: held ?? current.inPauseAll,
        );
        _chats[chatId] = switch (kept[chatId]) {
          final Chat row when held != null => AgentRows.withWritten(
            marked,
            row,
            (t) => [t.inPauseAll],
          ),
          _ => marked,
        };
        _announce(_chats[chatId]!);
      }
    }
  }

  /// Retires operation [by]'s pause mark on chat [chatId], its step there
  /// ended (S161, rule B): only while [by] owns it, in the write too, so a
  /// newer operation's mark always stands. The row is told. Once the
  /// service stops, none is: a step its stop cut short stays owed, for the
  /// next start to take up.
  Future<void> retirePauseMark(int chatId, String by) async {
    if (_closed || !owesPause(chatId, by)) return;
    await withSession(
      (db) => Chat.db.updateWhere(
        db,
        columnValues: (t) => [t.pauseMarkOwed(false)],
        where: (t) => t.id.equals(chatId) & t.pauseMarkBy.equals(by),
      ),
    );
    if (_chats[chatId] case final current?
        when current.pauseMarkBy == by && current.pauseMarkOwed) {
      _chats[chatId] = current.copyWith(pauseMarkOwed: false);
      _announce(_chats[chatId]!);
    }
  }

  /// Points each chat whose folder is [from] or inside it at its place
  /// under [to] (S129; a project's rename, its folder moved): the rows
  /// written in one transaction, then told; [only], when given, limits it
  /// to those chats. Returns the chats it moved.
  Future<List<int>> moveFolder(String from, String to, {Set<int>? only}) async {
    await _readBoth();
    bool inside(String folder) =>
        folder == from || folder.startsWith(from == '/' ? '/' : '$from/');
    final moving = [
      for (final chat in _chats.values)
        if (inside(chat.cwd) && (only?.contains(chat.id) ?? true))
          chat.copyWith(cwd: '$to${chat.cwd.substring(from.length)}'),
    ];
    if (moving.isEmpty) return const [];
    await withSession(
      (db) => db.db.transaction((transaction) async {
        for (final chat in moving) {
          await Chat.db.updateRow(
            db,
            chat,
            columns: (t) => [t.cwd],
            transaction: transaction,
          );
        }
      }),
    );
    // Only the folder: any other write may have changed a row meanwhile.
    for (final chat in moving) {
      if (_chats[chat.id] case final current?) {
        _chats[chat.id!] = current.copyWith(cwd: chat.cwd);
        _announce(_chats[chat.id]!);
      }
    }
    _log('chats ${[for (final chat in moving) chat.id].join(', ')} run in $to');
    return [for (final chat in moving) chat.id!];
  }

  /// [agentId]'s view. Throws [AgentException]: `unavailable` until hc
  /// first told the server its terminals, as while the server starts, then
  /// `notFound` for an agent this server doesn't have.
  AgentView _agent(String agentId) =>
      _views[agentId] ??
      (throw gateway.synced
          ? AgentException(
              kind: AgentErrorKind.notFound,
              message: 'no agent $agentId',
            )
          : AgentException(
              kind: AgentErrorKind.unavailable,
              message: 'hc hasn\'t told this server its terminals yet',
            ));

  /// Runs an hc call, turning hc's errors into [AgentException]s.
  Future<T> _hc<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on Object catch (error) {
      throw _agentError(error) ?? error;
    }
  }

  /// The [AgentException] for hc's [error], or null for an error of another
  /// kind.
  static AgentException? _agentError(Object error) => switch (error) {
    HcException() => AgentException(
      kind: switch (error.kind) {
        'blocked' => AgentErrorKind.blocked,
        'finished' => AgentErrorKind.stopped,
        'not_found' => AgentErrorKind.notFound,
        'invalid_params' || 'spawn_failed' => AgentErrorKind.invalid,
        _ => AgentErrorKind.failed,
      },
      message: error.message,
    ),
    HcUnavailableException() => AgentException(
      kind: AgentErrorKind.unavailable,
      message: error.message,
    ),
    HcProtocolException() => AgentException(
      kind: AgentErrorKind.failed,
      message: error.message,
    ),
    _ => null,
  };

  void _onChange(HcChange change) {
    switch (change) {
      case HcResync(:final terminals):
        // Back: what was left going settles from here (§21).
        _cameBackAt = _now();
        _forgetUnlisted(terminals);
        _views.clear();
        for (final terminal in terminals.values) {
          if (_joinsLater(terminal)) continue;
          final view = _viewOf(terminal);
          if (view == null) continue;
          _views[terminal.address] = view;
          _typeHeld(terminal);
          if (view.live && turnEnded(view.status?.state)) {
            _tellReady(view.chatId);
          }
        }
        _endGoneChats(terminals);
        _fleet.add(_snapshot());
        for (final chatId in _held.keys.toList()) {
          _settleGoing(chatId);
        }
        // A resume that stood with no terminal in hc runs again (§21), as
        // does a relaunch its agent hasn't come back from (§8.6); one whose
        // agent hc still runs, its end lost with hc, ends it again.
        for (final chat in _chats.values.toList()) {
          final chatId = chat.id!;
          if ((chat.resuming || chat.relaunching) &&
              chat.pausedAt != null &&
              !_launching.contains(chatId) &&
              _reportedFor(chatId) == null) {
            _resumeLogged(chatId);
          } else if (chat.relaunching &&
              chat.pausing &&
              _liveAgentOf(chatId) != null) {
            _endRelaunchLogged(chatId);
          } else if (chat.comingIn != null &&
              chat.hcAddress == null &&
              chat.endedAt == null &&
              !_launching.contains(chatId) &&
              _reportedFor(chatId) == null) {
            // A session that was coming in waits again where it runs
            // (S100), and comes in once it can.
            unawaited(_takeUpComing(chatId));
          }
        }
      case HcAdded(:final terminal) || HcChanged(:final terminal):
        _update(terminal);
        // Read as a snapshot's is: a program lost, as with its holder
        // while the server runs, pauses its chat (S99).
        if (!terminal.live && _isTheChats(terminal)) {
          _endChat(chatIdOf(terminal), gone: terminal.lost);
        }
      case HcRemoved(:final terminal):
        _drop(terminal.address);
        _sessionSeen.remove(terminal.address);
        _stoppingSeconds.remove(terminal.address);
        if (_isTheChats(terminal)) _endChat(chatIdOf(terminal));
    }
  }

  /// Drops what the server kept for each terminal a resync's snapshot
  /// doesn't list, as its removal would: gone while hc was away, it is never
  /// reported removed.
  void _forgetUnlisted(Map<String, HcTerminal> terminals) {
    bool unlisted(String address) => !terminals.containsKey(address);
    _stoppingSeconds.removeWhere(unlisted);
    _sessionSeen.removeWhere((address, _) => unlisted(address));
    _strangers.removeWhere(unlisted);
    for (final address in _readiness.keys.where(unlisted).toList()) {
      _readiness.remove(address)?.cancel();
    }
    for (final address in _dialogs.keys.where(unlisted).toList()) {
      _dialogs.remove(address)?.timer.cancel();
    }
  }

  /// Whether [terminal] is its chat's agent, or may be: the chat's row
  /// names it, or no terminal yet. A second one ending ends nothing, nor
  /// does the agent of a session coming in before it loaded it: its
  /// bring-in undoes a resume that fails (§8.5).
  bool _isTheChats(HcTerminal terminal) {
    final chatId = chatIdOf(terminal);
    if (_loading.contains(chatId)) return false;
    final own = _chats[chatId]?.hcAddress;
    return own == null || own == terminal.address;
  }

  /// The chat that keeps its agent when [terminal] is a second one on a
  /// chat or a session (§8.5), or null. Only the app's terminals count, the
  /// ones a chat of this server launched: a stranger is never a second, nor
  /// keeps anything.
  ///
  /// - **On a chat:** another live terminal for the chat its `ruddr.chat`
  ///   names, while the chat's own runs: the chat keeps its own.
  /// - **On a session:** a live terminal reporting a session
  ///   (`ruddr.session`) that a live terminal of another chat had first,
  ///   whatever the chats: that chat keeps it.
  int? _secondFor(HcTerminal terminal) {
    final chatId = chatIdOf(terminal);
    if (chatId == null || !_chats.containsKey(chatId)) return null;
    if (_secondOnChat(terminal)) return chatId;
    final session = terminal.labels['ruddr.session'];
    if (session == null || !terminal.live) return null;
    final since = _sessionSince(terminal, session);
    for (final other in gateway.terminals.values) {
      final otherChat = chatIdOf(other);
      if (other.address == terminal.address ||
          !other.live ||
          other.labels['ruddr.session'] != session ||
          otherChat == null ||
          otherChat == chatId ||
          !_chats.containsKey(otherChat) ||
          _secondOnChat(other)) {
        continue;
      }
      final first = _sessionSince(other, session);
      if (first.at < since.at ||
          (first.at == since.at && first.seq < since.seq)) {
        return otherChat;
      }
    }
    return null;
  }

  /// Whether [terminal] is a second one on its chat: the chat's own is
  /// another, and runs.
  bool _secondOnChat(HcTerminal terminal) {
    final own = _chats[chatIdOf(terminal)]?.hcAddress;
    return own != null &&
        own != terminal.address &&
        (gateway.terminals[own]?.live ?? false);
  }

  /// When [terminal] took [session], to tell which of two had it first:
  /// the time its SessionStart hook wrote in `ruddr.s.<session>`, else
  /// when this server first saw it report the session; then the order this
  /// server first saw them in.
  ({int at, int seq}) _sessionSince(HcTerminal terminal, String session) {
    var seen = _sessionSeen[terminal.address];
    if (seen == null || seen.session != session) {
      seen = (
        session: session,
        at: DateTime.now().millisecondsSinceEpoch,
        seq: _sessionSeq++,
      );
      _sessionSeen[terminal.address] = seen;
    }
    final hook = terminal.labels['ruddr.s.$session'];
    int? hookAt;
    if (hook != null) {
      try {
        if (jsonDecode(hook) case {'at': final int at}) hookAt = at;
      } on FormatException {
        // A label the hook didn't write: when this server saw it.
      }
    }
    return (at: hookAt ?? seen.at, seq: seen.seq);
  }

  /// Never two agents on one chat or session (§8.5): leaves each second
  /// one hc reports out of the fleet, and stops it while it runs.
  void _stopSeconds() {
    for (final terminal in gateway.terminals.values.toList()) {
      if (_secondFor(terminal) case final keeper?) _keep(terminal, keeper);
    }
  }

  /// [_stopSeconds] for the live terminals other than [besides] that report
  /// [session].
  void _stopSecondsOn(String session, {required String besides}) {
    for (final terminal in gateway.terminals.values.toList()) {
      if (terminal.address == besides ||
          !terminal.live ||
          terminal.labels['ruddr.session'] != session) {
        continue;
      }
      if (_secondFor(terminal) case final keeper?) _keep(terminal, keeper);
    }
  }

  /// [keeper]'s chat keeps its own agent, or the session, over [terminal],
  /// a second one: [terminal] leaves the fleet, the chat's own view going to
  /// the apps again, and while it runs it is stopped, once, [terminal]'s
  /// chat told who keeps it. A second on the chat is removed as Stop does;
  /// one on the session, another chat's own agent, is ended, and its chat
  /// with it.
  void _keep(HcTerminal terminal, int keeper) {
    final address = terminal.address;
    if (_views.containsKey(address)) {
      _drop(address);
      if (_views[_chats[keeper]?.hcAddress] case final view?) {
        _fleet.add(FleetEvent(kind: FleetEventKind.changed, agent: view));
      }
    }
    if (!terminal.live || !_stoppingSeconds.add(address)) return;
    // A second is always a known chat's terminal.
    final chatId = chatIdOf(terminal) ?? keeper;
    _log(
      '$address is a second agent on chat $keeper or its session: '
      'stopping it',
    );
    _tell(
      chatId,
      'second',
      chatId == keeper
          ? 'A second agent started on this session and was stopped: this '
                'chat keeps its own'
          : 'A second agent started on this session and was stopped: chat '
                '$keeper keeps the session',
    );
    unawaited(() async {
      try {
        var now = await gateway.kill(address);
        // A second on a session is its own chat's agent: that chat ends,
        // its terminal kept as an ended agent's is. One on a chat is no
        // chat's own, and goes.
        if (chatId != keeper) return;
        final deadline = _now().add(stopWait);
        while (now.live && _now().isBefore(deadline)) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          now = await gateway.get(address);
        }
        await gateway.rm(address);
      } on Object catch (error) {
        _log('could not stop $address, a second agent: $error');
        // Its next change tries again.
        _stoppingSeconds.remove(address);
      }
    }());
  }

  /// Puts [terminal]'s view in the fleet, telling the apps if it changed.
  void _update(HcTerminal terminal) {
    if (_joinsLater(terminal)) return;
    final view = _viewOf(terminal);
    if (view == null) {
      // No longer one of ours, as when its ruddr.chat names no chat here.
      _drop(terminal.address);
      return;
    }
    final before = _views[terminal.address];
    _views[terminal.address] = view;
    _typeHeld(terminal);
    if (view.live && turnEnded(view.status?.state)) {
      _tellReady(view.chatId);
    }
    // Its turn ended again: what was left going may settle now, and what
    // waited for it to be ready goes in.
    if (turnEnded(view.status?.state) && !turnEnded(before?.status?.state)) {
      _settleGoing(view.chatId);
      _typeWaitingOn(view.chatId);
    }
    if (before != null && _same(before, view)) return;
    _fleet.add(
      FleetEvent(
        kind: before == null ? FleetEventKind.added : FleetEventKind.changed,
        agent: view,
      ),
    );
  }

  /// Whether [terminal] joins the fleet later, so nothing shows it yet, new
  /// to the fleet as it is: the agent of a session coming in, live or not,
  /// until it loaded the session (§8.5, In only once loaded); or the live
  /// agent a relaunch's resume runs, which joins once its chat's row has it
  /// back (§8.6), while the row still marks the relaunch: its chat paused,
  /// relaunching, with its resume under way.
  bool _joinsLater(HcTerminal terminal) {
    if (_views.containsKey(terminal.address)) return false;
    final chatId = chatIdOf(terminal);
    if (_loading.contains(chatId)) return true;
    if (!terminal.live) return false;
    final chat = _chats[chatId];
    return chat != null &&
        chat.relaunching &&
        chat.pausedAt != null &&
        _launching.contains(chatId);
  }

  /// Types what [terminal]'s chat holds for its agent, in the order it
  /// came, once the agent is ready: idle (§8.3), the chat's agent in the
  /// fleet, and its chat not marked pausing (§21). Each is marked going
  /// before hc types it and typed once hc answers; a typed one holds
  /// nothing back, and goes once the transcript holds it
  /// ([transcriptHolds]). A refusal puts it back to waiting, typed again at
  /// the agent's next readiness; while hc says the launch is still
  /// starting, it tries again every [firstTaskRetry], for up to
  /// [attentionAfter]. A lost answer leaves it going until it is settled
  /// ([settleAfter]), and nothing after it goes in meanwhile. A new chat's
  /// first message goes alike.
  void _typeHeld(HcTerminal terminal) {
    final chatId = chatIdOf(terminal);
    final address = terminal.address;
    if (chatId == null ||
        _nextHeld(chatId) == null ||
        _typingHeld.contains(chatId) ||
        !_isAgentOf(address, chatId) ||
        !terminal.live ||
        !turnEnded(AgentState.fromJson(terminal.status?.state ?? ''))) {
      return;
    }
    _typingHeld.add(chatId);
    final until = _now().add(attentionAfter);
    unawaited(() async {
      try {
        while (true) {
          final next = _nextHeld(chatId);
          if (next == null) return;
          final message = await _setHeld(
            next,
            HeldState.going,
            sentAt: _now().toUtc(),
          );
          if (message == null) return;
          _noteImages(chatId, message.text);
          try {
            await _inLane(
              address,
              () => gateway.send(address, message.text, caller: message.caller),
              going: message.caller == null
                  ? _goingInFor(address, chatId, message.text)
                  : null,
            );
          } on HcException catch (error) {
            if (error.kind == 'unavailable' && _now().isBefore(until)) {
              if (await _setHeld(message, HeldState.waiting) == null) return;
              await Future<void>.delayed(firstTaskRetry);
              if (!(gateway.terminals[address]?.live ?? false) ||
                  !_isAgentOf(address, chatId)) {
                return;
              }
              continue;
            }
            _log('hc refused chat $chatId\'s held message: $error');
            // Again at its next readiness.
            await _setHeld(message, HeldState.waiting);
            return;
          } on Object catch (error) {
            final unsent = error is HcUnavailableException && !error.sent;
            if (unsent) {
              _log(
                'could not reach hc with chat $chatId\'s held message: '
                '$error',
              );
            } else {
              _log('lost hc\'s answer to chat $chatId\'s held message: $error');
            }
            if (unsent) {
              await _setHeld(message, HeldState.waiting);
            } else {
              // hc may have typed it: the transcript tells, or it settles.
              _lostAt[chatId] = _now();
              _settleGoing(chatId);
            }
            return;
          }
          // One Up pulled back goes once hc takes it: no line of yours
          // holds it (S57).
          if (message.pulledBack) {
            await _unhold(message);
            continue;
          }
          await _setHeld(message, HeldState.typed);
        }
      } finally {
        _typingHeld.remove(chatId);
        // What waited behind what was held may go in now.
        _tellReady(chatId);
      }
    }());
  }

  /// The message [chatId]'s agent takes next (§21): the oldest waiting
  /// one, unless one going is ahead of it, its chat is marked pausing,
  /// after which nothing is typed, or it waits for the member its @ named
  /// to be ready. Null for none.
  HeldMessage? _nextHeld(int chatId) {
    if (_chats[chatId]?.pausing ?? true) return null;
    // Its pick goes in (S85): what it holds goes after.
    if (_picking.contains(chatId)) return null;
    // Its role's compaction goes in first (S133).
    if (_holdsForRole(chatId)) return null;
    // What came after a compaction its agent asked for waits for it (S165).
    final heldFrom = _heldFrom(chatId);
    for (final message in _held[chatId] ?? const <HeldMessage>[]) {
      // Its insert hasn't landed: nothing goes past it.
      if (message.id == null) return null;
      switch (message.state) {
        case HeldState.typed:
          continue;
        case HeldState.going:
          return null;
        case HeldState.waiting:
          if (heldFrom != null && message.seq >= heldFrom) return null;
          // It and what came after it wait for the member its @ named.
          if (message.forChatId case final named? when !_namedReady(named)) {
            return null;
          }
          return message;
      }
    }
    return null;
  }

  /// [message] moved to [state], on disk, then in memory; null when the
  /// write failed, as for one Cancel deleted meanwhile.
  Future<HeldMessage?> _setHeld(
    HeldMessage message,
    HeldState state, {
    DateTime? sentAt,
  }) async {
    // A null would clear it: a typed one keeps when it went.
    final moved = sentAt == null
        ? message.copyWith(state: state)
        : message.copyWith(state: state, sentAt: sentAt);
    try {
      await withSession(
        (db) => HeldMessage.db.updateRow(
          db,
          moved,
          columns: (t) => [t.state, t.sentAt],
        ),
      );
    } on Object catch (error) {
      _log('could not move chat ${message.chatId}\'s held message: $error');
      return null;
    }
    final held = _held[message.chatId];
    final at = held?.indexWhere((each) => each.id == message.id) ?? -1;
    if (at < 0) return null;
    held![at] = moved;
    return moved;
  }

  /// Lets go what [chatId] held for its agent once its transcript holds
  /// it (§21, §9.4): each message of yours or from another agent among
  /// [items], its line or its enqueue, takes the oldest typed or going one
  /// with its words and as many images (S72), sent no later than it, so
  /// two with one text stay two.
  /// A message taken by its enqueue is read again when it is dequeued:
  /// that line takes nothing. Each line takes one, in the order they were
  /// typed: a line up to the last that took one, its chat's mark, read
  /// again, as a settle or a restart reads, takes nothing.
  ///
  /// A message of yours with images going in (L103) is in once a line or
  /// an enqueue of yours with its words and as many images comes, each
  /// taking the oldest.
  void transcriptHolds(int chatId, List<ChatItem> items) {
    _goingHolds(chatId, items);
    final markId = _chats[chatId]?.heldLineId;
    final mark = markId == null
        ? -1
        : items.indexWhere((item) => item.id == markId);
    for (final (index, item) in items.indexed) {
      if (index <= mark) continue;
      if (item.kind != ChatItemKind.userText &&
          item.kind != ChatItemKind.fromAgent) {
        continue;
      }
      if (item.text == null) continue;
      final text = withImageMarks(
        untagged(item.text!),
        item.images?.length ?? 0,
      ).trim();
      if (!item.queued && _dequeued(chatId, text, item)) continue;
      final match = _held[chatId]
          ?.where(
            (message) =>
                message.state != HeldState.waiting &&
                _heldForm(chatId, message) == text &&
                message.sentAt != null &&
                item.at.millisecondsSinceEpoch >=
                    message.sentAt!.millisecondsSinceEpoch,
          )
          .firstOrNull;
      if (match == null) continue;
      // Gone from memory now, so a second line can't take it too.
      unawaited(_takenBy(match, item));
    }
  }

  /// Lets go each message of yours with images going into chat [chatId]
  /// (L103) whose line or enqueue of yours, with its words and as many
  /// images, is among [items], each taking the oldest. Each line counts
  /// once, however often it's read. One taken by its enqueue is read again
  /// as it's dequeued, a line of yours with the same words: that line
  /// takes no other, so one dequeued while a later one with the same words
  /// still pastes doesn't let that one go.
  void _goingHolds(int chatId, List<ChatItem> items) {
    final goings = _goingIn[chatId] ?? const <_GoingIn>[];
    final dues = _goneQueued[chatId] ?? const <String, String>{};
    if (goings.isEmpty && dues.isEmpty) {
      _goingRead.remove(chatId);
      return;
    }
    final read = _goingRead[chatId] ??= {};
    for (final item in items) {
      if (item.kind != ChatItemKind.userText || item.text == null) continue;
      if (!read.add(item.id)) continue;
      final text = withImageMarks(
        untagged(item.text!),
        item.images?.length ?? 0,
      ).trim();
      if (!item.queued) {
        final due = _goneQueued[chatId]?.entries
            .where((each) => each.value == text)
            .firstOrNull
            ?.key;
        if (due != null) {
          _goneQueued[chatId]!.remove(due);
          continue;
        }
      }
      final going = goings
          .where((going) => !going.isIn && going.form == text)
          .firstOrNull;
      if (going == null) continue;
      going.cameIn();
      if (item.queued) (_goneQueued[chatId] ??= {})[item.id] = text;
    }
    if (_goneQueued[chatId]?.isEmpty ?? false) _goneQueued.remove(chatId);
  }

  /// Takes out of chat [chatId]'s messages due their dequeued line
  /// ([_goneQueued]) those whose queued items, by [ids], left Claude's queue
  /// with no line to come: pulled back by Up (S57); all of them, for null,
  /// as the queue is read anew from another transcript or goes with its
  /// terminal.
  void queueLeft(int chatId, {Iterable<String>? ids}) {
    if (ids == null) {
      _goneQueued.remove(chatId);
      return;
    }
    final dues = _goneQueued[chatId];
    if (dues == null) return;
    ids.forEach(dues.remove);
    if (dues.isEmpty) _goneQueued.remove(chatId);
  }

  /// [message] as its line reads (S72): its words, then `[image]` for each
  /// of the chat's images it names, as its line's are, whether the server
  /// shows them or not.
  String _heldForm(int chatId, HeldMessage message) =>
      switch (images?.readBack(chatId, message.text)) {
        (:final text, :final ids) => withImageMarks(
          untagged(text),
          ids.length,
        ).trim(),
        null => untagged(message.text).trim(),
      };

  /// Whether [line], of [text], is what Claude's queue gives back of a
  /// message its enqueue let go (HeldDequeue): it lets none go, and the
  /// chat's mark moves to it, on disk too.
  bool _dequeued(int chatId, String text, ChatItem line) {
    final chat = _chats[chatId];
    final dues = chat?.heldDequeues ?? const <HeldDequeue>[];
    final due = dues
        .where(
          (each) =>
              each.text == text &&
              line.at.millisecondsSinceEpoch >= each.at.millisecondsSinceEpoch,
        )
        .firstOrNull;
    if (chat == null || due == null) return false;
    _chats[chatId] = chat.copyWith(
      heldLineId: line.id,
      heldDequeues: [
        for (final each in dues)
          if (!identical(each, due)) each,
      ],
    );
    unawaited(_writeMark(chatId));
    return true;
  }

  /// Writes [chatId]'s mark and what its queue took (§21), as they are in
  /// memory when the write runs, so the last write tells the latest.
  Future<void> _writeMark(int chatId) async {
    try {
      await withSession((db) async {
        if (_chats[chatId] case final marked?) {
          await Chat.db.updateRow(
            db,
            marked,
            columns: (t) => [t.heldLineId, t.heldDequeues],
          );
        }
      });
    } on Object catch (error) {
      _log('could not keep chat $chatId\'s transcript mark: $error');
    }
  }

  /// Lets [message] go, which the transcript's [line] holds: its chat's
  /// mark moves to the line, in memory now, then on disk with the
  /// message's delete, both or neither. A line older than the mark can't
  /// be a later message's: they are recorded in the order they were typed.
  Future<void> _takenBy(HeldMessage message, ChatItem line) async {
    final chatId = message.chatId;
    final chat = _chats[chatId];
    if (chat != null) {
      _chats[chatId] = chat.copyWith(
        heldLineId: line.id,
        // Its enqueue: the line its dequeue records lets none go.
        heldDequeues: line.queued
            ? [
                ...?chat.heldDequeues,
                HeldDequeue(
                  text: _heldForm(chatId, message),
                  at: line.at.toUtc(),
                ),
              ]
            : chat.heldDequeues,
      );
    }
    _gone(message);
    try {
      await withSession(
        (db) => db.db.transaction((transaction) async {
          if (_chats[chatId] case final marked?) {
            await Chat.db.updateRow(
              db,
              marked,
              columns: (t) => [t.heldLineId, t.heldDequeues],
              transaction: transaction,
            );
          }
          await HeldMessage.db.deleteRow(db, message, transaction: transaction);
        }),
      );
    } on Object catch (error) {
      _log('could not let chat $chatId\'s held message go: $error');
    }
  }

  /// Settles [chatId]'s messages still going after a lost answer or a
  /// restart (§21): once its agent is idle and [settleAfter] has passed
  /// since the server or its connection came back, or the answer was
  /// lost, each the transcript doesn't hold by then waits again.
  ///
  /// A typed one the transcript held before the server or its connection
  /// came back goes then too, as the live tail never reads it again.
  void _settleGoing(int chatId) {
    if (!(_held[chatId]?.any((m) => m.state != HeldState.waiting) ?? false)) {
      return;
    }
    final lost = _lostAt[chatId];
    final from = lost != null && lost.isAfter(_cameBackAt) ? lost : _cameBackAt;
    _settles.remove(chatId)?.cancel();
    _settles[chatId] = Timer(from.add(settleAfter).difference(_now()), () {
      _settles.remove(chatId);
      final agent = agentOf(chatId);
      // Again once its turn ended: each such report looks.
      if (agent == null || !agent.live || !turnEnded(agent.status?.state)) {
        return;
      }
      unawaited(() async {
        // What the transcript holds by now went in, typed before the
        // server or its connection came back too.
        if (readTranscript case final read?) {
          try {
            transcriptHolds(chatId, await _readBack(read, chatId));
          } on Object catch (error) {
            _log('could not read chat $chatId\'s transcript to settle: $error');
          }
        }
        for (final message in [...?_held[chatId]]) {
          if (message.state == HeldState.going) {
            await _setHeld(message, HeldState.waiting);
          }
        }
        _lostAt.remove(chatId);
        if (gateway.terminals[agent.id] case final terminal?) {
          _typeHeld(terminal);
        }
      }());
    });
  }

  /// The kinds of the lines a page takes from the server's own records,
  /// never from the transcript (TranscriptService.recordedLines).
  static const _recordedKinds = {
    ChatItemKind.paused,
    ChatItemKind.resumed,
    ChatItemKind.startedFresh,
    ChatItemKind.decisionCard,
    ChatItemKind.decisionLine,
    ChatItemKind.approval,
    ChatItemKind.threadLine,
  };

  /// [chatId]'s transcript, oldest first, as far back as its settle needs
  /// (§21): its newest page, then each older one until a page's own lines
  /// reach back past the oldest message typed or going, or the transcript's
  /// start; an empty page, or one of the server's own records only, pause
  /// lines, decisions' cards and lines and Allow?s' lines, reads on.
  Future<List<ChatItem>> _readBack(
    Future<ChatPage> Function(int chatId, {String? before}) read,
    int chatId,
  ) async {
    DateTime? oldest;
    for (final message in _held[chatId] ?? const <HeldMessage>[]) {
      final sent = message.sentAt;
      if (message.state == HeldState.waiting || sent == null) continue;
      if (oldest == null || sent.isBefore(oldest)) oldest = sent;
    }
    final pages = <List<ChatItem>>[];
    String? before;
    do {
      final page = await read(chatId, before: before);
      pages.add(page.items);
      before = page.before;
      if (oldest == null) break;
      // The page's earliest line of the transcript's own: an empty page,
      // as of progress lines it doesn't show, or one of the server's own
      // records only, pause lines, decisions' cards and lines and Allow?s'
      // lines, whose dates are theirs, tells nothing of how far back it is.
      final first = page.items
          .where((item) => !_recordedKinds.contains(item.kind))
          .firstOrNull
          ?.at;
      if (first != null && first.isBefore(oldest)) break;
    } while (before != null);
    return [for (final items in pages.reversed) ...items];
  }

  /// Puts back to waiting what [chatId]'s agent was typed and didn't take
  /// before its terminal ended (§21): typed again once its agent is next
  /// ready.
  Future<void> _backToWaiting(int chatId) async {
    for (final message in [...?_held[chatId]]) {
      if (message.state != HeldState.waiting) {
        await _setHeld(message, HeldState.waiting);
      }
    }
    // Its queue went with its terminal.
    queueLeft(chatId);
    if (_chats[chatId] case final chat?
        when chat.heldDequeues?.isNotEmpty ?? false) {
      _chats[chatId] = chat.copyWith(heldDequeues: const []);
      await _writeMark(chatId);
    }
  }

  /// Deletes chat [chatId]'s waiting message [id] (§21, Cancel): one not
  /// yet marked going.
  ///
  /// Throws [AgentException]: `notFound` for no such message waiting in
  /// that chat; `invalid` for one going in or typed already.
  Future<void> cancelHeld(int chatId, String id) async {
    if (!_isLoaded) await loaded;
    final message = _held[chatId]
        ?.where((each) => each.id != null && heldId(each) == id)
        .firstOrNull;
    if (message == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no message $id waiting in chat $chatId',
      );
    }
    // Only the one marked going is past Cancel.
    if (message.state != HeldState.waiting) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'message $id is going in already',
      );
    }
    await _unhold(message);
  }

  /// Whether a message resumes [chatId]'s paused agent (§21): one it holds
  /// that wakes it, or one in another chat waiting for it, its @ naming it.
  bool wakingHeld(int chatId) =>
      (_held[chatId]?.any((m) => m.wakes) ?? false) ||
      _held.values.any(
        (held) => held.any(
          (m) => m.forChatId == chatId && m.state == HeldState.waiting,
        ),
      );

  /// How many messages wait for [chatId]'s agent in the database, or are
  /// going in: what keeps it from `/compact` and a pause's mark (§21,
  /// §22). A typed one is the agent's: its queue or its turn tells.
  int waitingCount(int chatId) =>
      _held[chatId]?.where((m) => m.state != HeldState.typed).length ?? 0;

  /// Keeps [text] for [chatId]'s agent until it is ready (§6, §21): on disk
  /// first, then in order after what waits already.
  Future<HeldMessage> _hold(
    int chatId,
    String text, {
    String? caller,
    bool wakes = true,
    int? forChatId,
    bool pulledBack = false,
  }) => _store(
    _takePlace(
      chatId,
      text,
      caller: caller,
      wakes: wakes,
      forChatId: forChatId,
      pulledBack: pulledBack,
    ),
  );

  /// Takes a place for [text] in [chatId]'s line, as the server receives
  /// it (§21): what comes after it goes in after it, and nothing goes past
  /// it until it is stored ([_store]) or leaves ([_leave]). [first] takes
  /// the place ahead of all the line holds, as a compaction's focus does
  /// (S165).
  HeldMessage _takePlace(
    int chatId,
    String text, {
    String? caller,
    bool wakes = true,
    int? forChatId,
    bool pulledBack = false,
    bool first = false,
  }) {
    final held = _held[chatId] ??= [];
    final place = HeldMessage(
      chatId: chatId,
      text: text,
      caller: caller,
      at: _now().toUtc(),
      // [first], ahead of all its chat holds and of every compaction's hold,
      // after a restart too (S165).
      seq: first
          ? [
                  for (final each in held) each.seq,
                  ...?_compactHolds[chatId]?.values,
                  _nextSeq,
                ].reduce(min) -
                1
          : _nextSeq++,
      wakes: wakes,
      forChatId: forChatId,
      pulledBack: pulledBack,
    );
    if (first) {
      held.insert(0, place);
    } else {
      held.add(place);
    }
    return place;
  }

  /// Stores [place] on disk, where it stands in its chat's line.
  Future<HeldMessage> _store(HeldMessage place) async {
    final chatId = place.chatId;
    final HeldMessage message;
    try {
      message = await withSession((db) => HeldMessage.db.insertRow(db, place));
    } on Object {
      _leave(place);
      rethrow;
    }
    final held = _held[chatId];
    final at = held?.indexWhere((each) => identical(each, place)) ?? -1;
    if (at < 0) {
      // Dropped while it was written: its chat ended.
      unawaited(_unhold(message));
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: 'chat $chatId ended before its message was kept',
      );
    }
    held![at] = message;
    return message;
  }

  /// Takes [place], a message whose insert failed, out of its chat's line,
  /// and lets what waited behind it go in.
  void _leave(HeldMessage place) {
    final chatId = place.chatId;
    _held[chatId]?.removeWhere((each) => identical(each, place));
    if (_held[chatId]?.isEmpty ?? false) _held.remove(chatId);
    if (agentOf(chatId) case final agent? when agent.live) {
      if (gateway.terminals[agent.id] case final terminal?) _typeHeld(terminal);
    }
  }

  /// Lets [message] go, once it went in or was dropped.
  Future<void> _unhold(HeldMessage message) async {
    _gone(message);
    try {
      await withSession((db) => HeldMessage.db.deleteRow(db, message));
    } on Object catch (error) {
      _log('could not delete chat ${message.chatId}\'s held message: $error');
    }
  }

  /// Takes [message] out of memory, and tells its watchers it went.
  void _gone(HeldMessage message) {
    _held[message.chatId]?.removeWhere((held) => held.id == message.id);
    if (_held[message.chatId]?.isEmpty ?? false) _held.remove(message.chatId);
    if (!message.pulledBack && !_heldGone.isClosed) {
      _heldGone.add((chatId: message.chatId, id: heldId(message)));
    }
  }

  /// Drops what [chatId] holds for its agent: its chat ended, or never ran.
  void _dropHeld(int chatId) {
    final held = _held.remove(chatId);
    if (held == null) return;
    _log(
      'chat $chatId\'s agent ended before ${held.length} held message(s) '
      'went in',
    );
    for (final message in held) {
      // One whose insert hasn't landed never showed, nor one Up pulled
      // back.
      if (message.id != null && !message.pulledBack && !_heldGone.isClosed) {
        _heldGone.add((chatId: chatId, id: heldId(message)));
      }
    }
    unawaited(
      withSession(
        (db) => HeldMessage.db.deleteWhere(
          db,
          where: (t) => t.chatId.equals(chatId),
        ),
      ).then<void>(
        (_) {},
        onError: (Object error) {
          _log('could not delete chat $chatId\'s held messages: $error');
        },
      ),
    );
  }

  /// The id of [message]'s item while it waits.
  static String heldId(HeldMessage message) => 'held:${message.id}';

  /// What [chatId] holds for its agent now, as its chat shows it: queued
  /// items marked held, oldest first (§21), a new chat's first message
  /// among them; one an @ made wait names the member it waits for.
  List<ChatItem> heldOf(int chatId) => [
    for (final message in _held[chatId] ?? <HeldMessage>[])
      // Shown once its insert lands; one Up pulled back never shows, as in
      // Claude's queue (S57).
      if (message.id != null && !message.pulledBack) _heldItem(chatId, message),
  ];

  /// [message]'s item while it waits for [chatId]'s agent. Yours shows the
  /// chat's images it names as its images, and its words (S72), in its
  /// thread when it is tagged with one (S94).
  ChatItem _heldItem(int chatId, HeldMessage message) {
    final read = message.caller == null
        ? images?.readBack(chatId, message.text)
        : null;
    final threads = this.threads;
    final item = ChatItem(
      id: heldId(message),
      kind: message.caller == null
          ? ChatItemKind.userText
          : ChatItemKind.fromAgent,
      text: read?.text ?? message.text,
      images: switch (read?.ids) {
        final ids? when ids.isNotEmpty => ids,
        _ => null,
      },
      fromTerminal: message.caller,
      toName: switch (message.forChatId) {
        final named? => _teamName(named),
        null => null,
      },
      toChatId: message.forChatId,
      truncated: false,
      running: false,
      queued: true,
      held: true,
      at: message.at,
    );
    return threads == null
        ? item
        : markedWithThread(
            item,
            (number) => threads.threadIdOf(chatId, number),
          );
  }

  /// Each held message that went, by chat and item id: typed in, or dropped.
  Stream<({int chatId, String id})> get heldGone => _heldGone.stream;

  /// Each line of the server's records that left a chat, by chat and item
  /// id: a Start fresh's that Undo took away (S101).
  Stream<({int chatId, String id})> get linesGone => _linesGone.stream;

  /// Whether [address] is [chatId]'s agent in the fleet: its view names the
  /// chat, and the chat's row names no other terminal.
  bool _isAgentOf(String address, int chatId) {
    if (_views[address]?.chatId != chatId) return false;
    final owner = _chats[chatId]?.hcAddress;
    return owner == null || owner == address;
  }

  /// Takes [address] out of the fleet, telling the apps if it was in it.
  void _drop(String address) {
    _readiness.remove(address)?.cancel();
    _dialogs.remove(address)?.timer.cancel();
    if (_views.remove(address) != null) {
      _fleet.add(FleetEvent(kind: FleetEventKind.removed, agentId: address));
    }
  }

  /// Whether [terminal], ended, is still [chatId]'s to show (S104): the one
  /// its row names, so its own exit reads as one; or one a launch, a resume
  /// or a relaunch of it waits to hear of, whose answer may be lost or not
  /// written yet. Any other, as a paused chat's from before, is not.
  bool _showsEnded(int chatId, HcTerminal terminal) {
    final chat = _chats[chatId];
    return chat != null &&
        (chat.hcAddress == terminal.address ||
            _launching.contains(chatId) ||
            _unclaimed.containsKey(chatId) ||
            chat.launchUnanswered ||
            chat.resuming ||
            chat.relaunching);
  }

  /// Takes out of the fleet each ended terminal of [chatId]'s it no longer
  /// shows ([_showsEnded]), as once its pause took its terminal off its
  /// row (S104). Once the server stopped, as when a pause's end comes
  /// after it, the fleet hears of nothing more.
  void _dropEndedOf(int chatId) {
    if (_fleet.isClosed) return;
    for (final view in _views.values.toList()) {
      if (view.chatId != chatId || view.live) continue;
      final terminal = gateway.terminals[view.id];
      if (terminal == null || !_showsEnded(chatId, terminal)) _drop(view.id);
    }
  }

  /// Removes the ended terminal at [address] from hc, as a pause's own end
  /// does (S104): nothing for none, or one that runs. A failed removal is
  /// logged: the fleet shows it no more anyway.
  Future<void> _removeEnded(String? address) async {
    if (address == null) return;
    final terminal = gateway.terminals[address];
    if (terminal == null || terminal.live) return;
    try {
      await gateway.rm(address);
    } on Object catch (error) {
      _log('could not remove $address: $error');
    }
  }

  AgentView? _viewOf(HcTerminal terminal) {
    final chatId = chatIdOf(terminal);
    if (chatId == null || !_chats.containsKey(chatId)) {
      if (_strangers.add(terminal.address)) {
        _log(
          '${terminal.address} carries app=ruddr but no chat of this '
          'server (ruddr.chat=${terminal.labels['ruddr.chat']}); '
          'leaving it out of the fleet',
        );
      }
      return null;
    }
    // An ended terminal its chat no longer names, as a paused chat's from
    // before, is none of its chat's: its row reads as the chat stands
    // (S104).
    if (!terminal.live && !_showsEnded(chatId, terminal)) return null;
    if (_secondFor(terminal) case final keeper?) {
      _keep(terminal, keeper);
      return null;
    }
    // It may have had its session first, though it reports it later: every
    // other of the app's terminals on it is then the second.
    if (terminal.labels['ruddr.session'] case final session?) {
      _stopSecondsOn(session, besides: terminal.address);
    }
    unawaited(_adopt(terminal));
    _keepChoicesOf(terminal, chatId);
    _keepLabelled(terminal, chatId);
    _watchReadiness(terminal);
    _watchDialog(terminal);
    return agentViewOf(
      terminal,
      chatId: chatId,
      now: _now(),
      attentionAfter: attentionAfter,
      dialogAfter: dialogAfter,
      movedPastAfter: movedPastAfter,
    );
  }

  /// Rechecks [terminal] when its approvals change with time alone: Claude's
  /// own dialog showing, or an ask the agent moved past going (§10).
  void _watchDialog(HcTerminal terminal) {
    final address = terminal.address;
    final at = approvalsChangeAt(
      terminal,
      now: _now(),
      dialogAfter: dialogAfter,
      movedPastAfter: movedPastAfter,
    );
    if (at == null) {
      _dialogs.remove(address)?.timer.cancel();
      return;
    }
    if (_dialogs[address]?.at == at) return;
    _dialogs.remove(address)?.timer.cancel();
    final due = at.difference(_now()) + const Duration(milliseconds: 1);
    _dialogs[address] = (
      at: at,
      timer: Timer(due, () {
        _dialogs.remove(address);
        final now = gateway.terminals[address];
        if (now != null) _update(now);
      }),
    );
  }

  /// Rechecks [terminal] when its time to report a status runs out (§8.3).
  void _watchReadiness(HcTerminal terminal) {
    final address = terminal.address;
    final due = readyBy(terminal, attentionAfter).difference(_now());
    if (!terminal.live || terminal.reported || due.isNegative) {
      _readiness.remove(address)?.cancel();
      return;
    }
    if (_readiness.containsKey(address)) return;
    _readiness[address] = Timer(due + const Duration(milliseconds: 1), () {
      _readiness.remove(address);
      final now = gateway.terminals[address];
      if (now != null) _update(now);
    });
  }

  /// Ends the chats whose terminal is gone or finished, as found in a
  /// snapshot: they ended while the server was away. One whose terminal is
  /// gone, or whose program was lost ([HcTerminal.lost]), pauses instead
  /// when it can.
  ///
  /// A chat whose launch lost hc's answer has no address: its terminal
  /// would have joined it from this snapshot, so it ended too, unless it is
  /// still within its wait.
  void _endGoneChats(Map<String, HcTerminal> terminals) {
    for (final chat in _chats.values.toList()) {
      final address = chat.hcAddress;
      if (chat.endedAt != null || chat.pausedAt != null) continue;
      if (address == null) {
        // A session coming in (S100) waits again, as its row says.
        final waiting =
            _launching.contains(chat.id) ||
            _unclaimed.containsKey(chat.id) ||
            chat.comingIn != null;
        final reported = terminals.values.any(
          (terminal) => chatIdOf(terminal) == chat.id,
        );
        if (!waiting && !reported) _endChat(chat.id);
        continue;
      }
      final terminal = terminals[address];
      // Gone from hc while its agent ran, as after WSL or Windows restarts,
      // or its program lost with no one choosing it, as hc keeps one after
      // its restart (S99): paused, when it had a session (§21).
      if (terminal == null || terminal.lost) {
        _endChat(chat.id, gone: true);
      } else if (!terminal.live) {
        _endChat(chat.id);
      }
    }
  }

  void _endChat(int? chatId, {bool gone = false}) =>
      unawaited(_ended(chatId, gone: gone));

  /// Ends [chatId] once its row says so: the end is written first, and
  /// only then shows, to every reader (§12.3). Completes then; at once for
  /// a chat that isn't one, has ended or is paused, and with the write
  /// already going for one ending. A failed write is logged, and the end
  /// shows anyway: the chat's agent is gone.
  ///
  /// A pausing chat's end pauses it instead (§21), and so does the end of
  /// one whose terminal is [gone] from hc, as after WSL or Windows
  /// restarts, or whose program was lost ([HcTerminal.lost]), when it had a
  /// session: its newest transcript's.
  Future<void> _ended(int? chatId, {bool gone = false}) {
    final chat = _chats[chatId];
    if (chat == null) return Future.value();
    if (_endWrites[chatId] case final writing?) return writing;
    if (chat.endedAt != null || chat.pausedAt != null) {
      return Future.value();
    }
    final at = _now();
    final written =
        () async {
          final session = chat.pausing
              ? chat.sessionId
              : gone
              ? await _newestSession(chatId!)
              : null;
          if (session != null) {
            // Gone on its own, with no handover: what it ran with, from
            // its transcript, before it shows paused (S48).
            if (!chat.pausing) await _keepChoices(chatId!);
            await _pausedAt(chatId!, session, at);
            // A program hc lost, its terminal kept finished, as after WSL
            // restarts (S99), goes once its chat is paused, as a pause's
            // own end removes its terminal (S104).
            if (gone) await _removeEnded(chat.hcAddress);
            return;
          }
          // A chat whose terminal ended never types what it held; one a lost
          // launch kept may still get its terminal (§12.3), and keeps it.
          if (_chats[chatId]?.hcAddress != null) _dropHeld(chatId!);
          // Its queue went with its terminal: no dequeued line comes.
          queueLeft(chatId!);
          Chat? stored;
          try {
            stored = await withSession(
              // Only the end: a launch may still be writing the address.
              (session) => _writeState(
                session,
                chat.copyWith(endedAt: at),
                columns: (t) => [t.endedAt],
                move: gone ? 'terminalLost' : 'processEnded',
                cause: gone
                    ? const Cause(Asker.hc, 'hc lost its terminal')
                    : const Cause(Asker.agent, 'its process ended'),
              ),
            );
          } on Object catch (error) {
            _log('could not mark chat $chatId ended: $error');
          }
          final current = _chats[chatId];
          if (current == null || current.endedAt != null) return;
          final ended = switch (stored) {
            final Chat stored => AgentRows.withWritten(
              current.copyWith(endedAt: at),
              stored,
              (t) => [t.endedAt],
            ),
            null => current.copyWith(endedAt: at),
          };
          _chats[chatId] = ended;
          _announce(ended);
          // What waited for it to be ready waits no more (§21).
          _typeWaitingOn(chatId);
        }().whenComplete(() {
          // Not the removed future: whenComplete would wait for itself.
          _endWrites.remove(chatId);
        });
    _endWrites[chatId!] = written;
    return written;
  }

  /// The session of [chatId]'s newest transcript, or null for none, or
  /// when it can't be read; [onDisk], of its newest whose file is there
  /// (S111), as one with no path has none.
  Future<String?> _newestSession(int chatId, {bool onDisk = false}) async {
    try {
      final rows = await withSession(
        (db) => ChatTranscript.db.find(
          db,
          where: (t) => t.chatId.equals(chatId),
          orderBy: (t) => t.at.desc(),
          limit: onDisk ? null : 1,
        ),
      );
      for (final row in rows) {
        if (!onDisk || (row.path.isNotEmpty && await File(row.path).exists())) {
          return row.sessionId;
        }
      }
      return null;
    } on Object catch (error) {
      _log('could not read chat $chatId\'s newest session: $error');
      return null;
    }
  }

  /// Marks [chatId] paused at [at], to resume [session] (§21), and ended
  /// no more, as one ended that yours wakes (S111): its row, then its
  /// pause's record, then what shows. A failed write is logged, and the
  /// pause shows anyway: its agent is gone.
  Future<void> _pausedAt(int chatId, String session, DateTime at) async {
    final chat = _chats[chatId]!;
    final paused = chat.copyWith(
      pausing: false,
      pausedAt: at,
      sessionId: session,
      hcAddress: null,
      endedAt: null,
    );
    List<Column> columns(ChatTable t) => [
      t.pausing,
      t.pausedAt,
      t.sessionId,
      t.hcAddress,
      t.endedAt,
    ];
    ChatPause? pause;
    Chat? stored;
    try {
      stored = await withSession(
        (db) => _writeState(
          db,
          paused,
          columns: columns,
          move: 'paused',
          cause: chat.relaunching
              ? const Cause(Asker.agent, 'its terminal ended for its relaunch')
              : const Cause(Asker.agent, 'its terminal ended'),
        ),
      );
      // A relaunch is no pause of yours: no line (§8.6).
      if (!chat.relaunching) {
        pause = await withSession(
          (db) => ChatPause.db.insertRow(
            db,
            ChatPause(chatId: chatId, pausedAt: at.toUtc()),
          ),
        );
      }
    } on Object catch (error) {
      _log('could not mark chat $chatId paused: $error');
    }
    // What its terminal ended without taking waits again (§21).
    await _backToWaiting(chatId);
    final current = _chats[chatId];
    if (current == null) return;
    final now = current.copyWith(
      pausing: false,
      pausedAt: at,
      sessionId: session,
      hcAddress: null,
      endedAt: null,
    );
    _chats[chatId] = switch (stored) {
      final Chat stored => AgentRows.withWritten(now, stored, columns),
      null => now,
    };
    // Its terminal, ended, is its own no longer, so its row reads paused
    // (S104).
    _dropEndedOf(chatId);
    if (pause != null) {
      (_pauses[chatId] ??= []).add(pause);
      _tellPause(chatId, pause, resumed: false);
    }
    _announce(_chats[chatId]!);
    _log('chat $chatId paused, to resume session $session');
    // What came after its mark, and wakes it, resumes it now (§21), as an
    // @ naming it among others does; a relaunch resumes at once (§8.6).
    if (_wakeOnPause.remove(chatId) |
        wakingHeld(chatId) |
        _chats[chatId]!.relaunching) {
      _resumeLogged(chatId);
    }
  }

  /// Tells [chatId]'s watchers, and its coordinator's, of [pause]: its
  /// agent paused, or, when [resumed], came back (§21).
  void _tellPause(int chatId, ChatPause pause, {required bool resumed}) {
    if (_liveLines.isClosed) return;
    for (final (:chatId, :line) in _pauseLines(chatId, pause, resumed)) {
      _liveLines.add((chatId: chatId, line: line));
    }
  }

  /// [pause]'s line, or its resume's, for each chat that shows it: its own,
  /// and its coordinator's, naming the member.
  List<({int chatId, ChatItem line})> _pauseLines(
    int chatId,
    ChatPause pause,
    bool resumed,
  ) {
    final at = resumed ? pause.resumedAt : pause.pausedAt;
    if (at == null) return const [];
    final chat = _chats[chatId];
    ChatItem line({String? name, int? to}) => ChatItem(
      id: '${resumed ? 'resumed' : 'paused'}:${pause.id}',
      kind: resumed ? ChatItemKind.resumed : ChatItemKind.paused,
      toName: name,
      toChatId: to,
      truncated: false,
      running: false,
      queued: false,
      at: at,
    );
    return [
      (chatId: chatId, line: line()),
      if (chat?.coordinatorChatId case final coordinator?)
        (chatId: coordinator, line: line(name: chat!.memberName, to: chatId)),
    ];
  }

  /// When [chatId]'s agent last came back from a pause, or null.
  DateTime? lastResumedAt(int chatId) => _pauses[chatId]?.lastOrNull?.resumedAt;

  /// The lines of the pauses [chatId] shows (§21): its agent's, and its
  /// members' for a coordinator, oldest first.
  List<ChatItem> pauseLinesOf(int chatId) => [
    for (final MapEntry(key: paused, value: pauses) in _pauses.entries)
      if (paused == chatId || _chats[paused]?.coordinatorChatId == chatId)
        for (final pause in pauses)
          for (final resumed in const [false, true])
            for (final shown in _pauseLines(paused, pause, resumed))
              if (shown.chatId == chatId) shown.line,
  ]..sort((a, b) => a.at.compareTo(b.at));

  FleetEvent _snapshot() =>
      FleetEvent(kind: FleetEventKind.snapshot, agents: _views.values.toList());

  static bool _same(AgentView a, AgentView b) =>
      jsonEncode(a.toJson()) == jsonEncode(b.toJson());
}

/// One typing of what may start an agent's turn (§22), its own object, so
/// that a refusal takes out only it.
final class _Typing {
  _Typing(this.at);

  final DateTime at;
}

/// A message of yours with images going into chat [chatId]'s Claude agent
/// (L103): [form] as its line or its enqueue reads ([transcriptHolds]),
/// and its [words].
final class _GoingIn {
  _GoingIn({required this.chatId, required this.form, required this.words});

  final int chatId;
  final String form;
  final String words;
  final _in = Completer<void>();

  /// Completes once its chat's transcript holds it.
  Future<void> get inTranscript => _in.future;

  bool get isIn => _in.isCompleted;

  /// Its chat's transcript holds it.
  void cameIn() {
    if (!_in.isCompleted) _in.complete();
  }

  /// Whether Claude's [screen] shows it in its box, its Enter lost: no
  /// `Pasting…` under the box, which holds the message's `[Image #N]`, then
  /// its words, or a paste of them, as it does once a paste ends
  /// (docs/probes/l103-probe.txt).
  bool heldIn(String screen) {
    if (screen.contains('Pasting…')) return false;
    final box = claudeBox(screen);
    if (box == null) return false;
    final marks = leadingImagePlaceholders.matchAsPrefix(box);
    if (marks == null) return false;
    final rest = _flat(box.substring(marks.end));
    final said = _flat(words);
    if (said.isEmpty) return rest.isEmpty;
    return rest.startsWith(said.length > 40 ? said.substring(0, 40) : said) ||
        rest.startsWith('[Pasted text #');
  }

  /// [text] with each run of white space as one space, and none at its
  /// ends: as Claude's box wraps it.
  static String _flat(String text) => text.replaceAll(_spaces, ' ').trim();

  static final _spaces = RegExp(r'\s+');
}

/// A member's place in its team (§19, §20): its coordinator's chat, its
/// name there, the coordinator's terminal it runs as a child of, and for a
/// session brought in as one (S54), the role it's recorded in.
typedef _Member = ({
  int coordinatorChatId,
  String name,
  // Null for one dropped onto its coordinator (S100): its coordinator's
  // agent's once it's in.
  String? parent,
  String? role,
});

/// What [AgentService._launch] tells of a session coming in once its chat
/// stands: what it came to, and how it's coming, null once it's in.
typedef _OnChat =
    void Function(int chatId, BringInOutcome outcome, ComingIn? coming);

/// What a bring-in comes to (§8.5).
sealed class _BringIn {}

/// A session no chat holds, coming in to a new chat: its transcript, and
/// the run that names it outside, to stop first.
final class _Coming extends _BringIn {
  _Coming(this.found, this.run, {this.open = false});

  final FoundSession found;
  final ClaudeRun? run;

  /// A Codex thread another process holds, which comes in once it lets go
  /// (S100).
  final bool open;
}

/// A session whose chat's agent runs it already.
final class _AlreadyIn extends _BringIn {
  _AlreadyIn(this.agent);

  final AgentView agent;
}

/// A session whose chat's launch is stuck: hc never answered it and
/// nothing tells it ran.
final class _Stuck extends _BringIn {
  _Stuck(this.chat);

  final Chat chat;
}

/// What a revival's run threw (AgentService._revive): its chat as it was,
/// but no longer launching.
final class _NotRun implements Exception {
  _NotRun(this.error);

  final Object error;
}

/// A replay's agent at [address] that didn't load its session, for [why]
/// (AgentService._replay, S100).
final class _NotLoaded implements Exception {
  _NotLoaded(this.address, this.why);

  final String address;
  final AgentException why;
}
