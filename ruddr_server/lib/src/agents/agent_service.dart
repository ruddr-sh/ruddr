import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' show sha256;
import 'package:hc_client/hc_client.dart';
import 'package:meta/meta.dart';
import 'package:ruddr_client/message_words.dart' show chatNameOf;
import 'package:ruddr_client/refusal_words.dart' show sentenceOf;
import 'package:serverpod/serverpod.dart';

import '../approvals/pending_approvals.dart';
import '../chats/box_drafts.dart';
import '../chats/chat_images.dart';
import '../generated/protocol.dart';
import '../machine/disk_writes.dart';
import '../machine/provider_accounts.dart' show LoginStatus;
import '../machine/subscription_room.dart';
import '../machine/subscriptions.dart';
import '../machine/process_reads.dart';
import '../machine/system_reader.dart';
import '../numbered_rows.dart';
import '../one_line.dart';
import '../projects/repositories.dart';
import '../projects/ruddr_folder.dart';
import '../raw_columns.dart';
import '../reads_aside.dart'
    show
        CouldNot,
        ReadAside,
        ReadsOver,
        readOnLoop,
        readToSettle,
        untilReadsOver;
import '../refusals.dart';
import '../roles/roles.dart';
import '../said_time.dart';
import '../server_clock.dart';
import '../team/tokens.dart';
import '../tells_in_order.dart';
import '../timing/call_timing.dart' show CallTiming;
import '../timing/own_writes.dart';
import '../serial.dart';
import '../transcripts/adapter.dart'
    show
        compactedFocus,
        hcMessage,
        hcMessageIn,
        isMoveNote,
        isRoleNote,
        isSkillsNote,
        lineForm,
        messageItem,
        moveNote,
        resumeLine,
        resumeNoteOf,
        isResumeNote,
        roleNote,
        skillsNote,
        spacedLineForm,
        askIn,
        askWhole,
        isAskNote,
        isTypedNote,
        isTypedWhole,
        sentWords,
        typedNote;
import '../transcripts/chat_links.dart' show linkKey;
import '../transcripts/chat_tail.dart'
    show
        ChatTail,
        QueuedMessage,
        TailDequeued,
        TailEvent,
        TailItems,
        TailLoopStop,
        TailNoteIn;
import '../transcripts/file_tail.dart' show FileTail;
import '../transcripts/goal_book.dart'
    show
        GoalStand,
        GoalStands,
        StoppedGoal,
        goalResumeCommand,
        loopCommandOf,
        typedGoalOf;
import '../transcripts/handover_note.dart' show NotedTranscript, handoverNote;
import '../transcripts/launch_reads.dart';
import '../transcripts/run_ledger.dart';
import '../transcripts/packed_transcript.dart';
import '../transcripts/said_files.dart' show SaidMark;
import '../transcripts/sent_form.dart';
import '../transcripts/thread_routing.dart' show ThreadIndex, markedWithThread;
import '../transcripts/transcript_order.dart';
import '../transcripts/transcript_place.dart';
import '../transcripts/transcript_service.dart'
    show labelledSessions, transcriptsIn;
import 'agent_panels.dart';
import 'agent_programs.dart';
import 'rules_folder.dart';
import 'agent_machine.dart' as m;
import 'agent_machine.dart' show Asker;
import 'settings_file.dart' show AgentSettings, WindowSettings;
import 'agent_moves.dart';
import 'agent_rows.dart';
import 'agent_views.dart';
import 'agents_here.dart';
import 'hc_word.dart';
import 'held_asks.dart';
import 'chat_rows.dart';
import 'chat_stops.dart';
import 'command_apart.dart';
import 'taught_skills.dart';
import 'compaction_log.dart';
import 'credential_files.dart';
import 'enter_pressed.dart';
import 'feature_reads.dart';
import 'fleet_views.dart';
import 'launch_recipe.dart';
import 'left_out.dart';
import 'limit_lines.dart';
import 'limit_questions.dart';
import 'trust_questions.dart';
import 'unread_names.dart';
import 'live_terminal.dart';
import 'load_line.dart';
import 'message_chips.dart';
import 'model_lists.dart';
import 'no_effort.dart';
import 'outside_sessions.dart';
import 'owner_voice.dart';
import 'restart_words.dart';
import 'send_once.dart';
import 'server_hc.dart';
import 'shortcut_lists.dart';
import 'terminal_leftovers.dart';
import 'whose.dart';
import 'words_in.dart';
import 'yours_owed.dart';

/// An item that only the live tail brings, for the watchers of [chatId]
/// (SPEC §12.3): an information line, its id starting with `live:`, as a
/// session coming in that waits to stop where it runs, or didn't come in
/// (§8.5), or a second agent on a chat's session, stopped; or a message
/// held for its agent (§21).
typedef LiveLine = ({int chatId, ChatItem line});

/// Who sent an agent a message that isn't yours (SPEC §9.4; S684): the
/// address it was sent from, its chat, when a chat of this server's sent
/// it, and the name that one showed then.
typedef MailSender = ({String caller, int? chatId, String? name});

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

/// A message typed into a chat's agent, as its server sent it (S699;
/// AgentService's `_typedBy`): its words, your picks where they stand in
/// them (S757), whose it is, the app's id for one of yours, and whether it's
/// one Ruddr keeps out of sight ([HeldMessage.pulledBack]).
typedef _TypedIn = ({
  String text,
  List<MessageChip> chips,
  String? caller,
  String? sendId,
  bool pulledBack,
});

extension on _TypedIn {
  /// Whose it is ([Whose.of]).
  Whose get whose => Whose.of(text, caller: caller, pulledBack: pulledBack);
}

/// What a chat's row takes beside its state as its record moves
/// (AgentService's `_besides`): its row's change, its columns, the
/// launches whose own it writes, and whether it writes the session its
/// launch named, whose own write failed (S218).
typedef _Besides = ({
  Chat Function(Chat chat) row,
  List<Column> Function(ChatTable t) columns,
  List<(int, int)> launches,
  bool session,
});

/// What storing a chat's record's move writes (AgentService's `_writesOf`):
/// the move, [it], its chat's row as it was asked, and what goes in beside
/// its record and its log's rows: [besides], its compactions' [history] and
/// what it proved of the app's [sends].
typedef _MoveWrites = ({
  MoveToStore it,
  Chat chat,
  _Besides? besides,
  CompactionWrites? history,
  StopWrite? stop,
  Future<void> Function(Session db, Transaction tx)? sends,
});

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
    this.startLimit = m.AgentMachine.noStatusAfter,
    this.attentionAfter = const Duration(seconds: 20),
    this.stopWait = const Duration(seconds: 10),
    this.blockReads = 4,
    this.blockReadEvery = const Duration(milliseconds: 250),
    this.firstTaskRetry = const Duration(milliseconds: 250),
    this.settleAfter = const Duration(seconds: 10),
    this.muteAfter = const Duration(seconds: 10),
    this.lookWithin = const Duration(seconds: 10),
    this.compactionLimit = m.AgentMachine.notSeenWithin,
    this.pasteHold = const Duration(seconds: 10),
    this.pasteEvery = const Duration(milliseconds: 250),
    this.enterAgainEvery = const Duration(seconds: 1),
    this.runTimeout = const Duration(seconds: 60),
    this.dialogAfter = defaultDialogAfter,
    this.movedPastAfter = defaultMovedPastAfter,
    this.outside,
    this.sessionPoll = const Duration(milliseconds: 500),
    this.roles,
    this.projectOf,
    this.projectHeld,
    this.projectFolder,
    this.trust,
    this.asksTrust,
    this.images,
    this.models,
    this.credentials,
    this.rulesFolders,
    this.homes = const {},
    this.onWsl = false,
    this.launchPaths = const LaunchPaths(),
    this.ownWrites,
    String? home,
    SystemReader? system,
    ProcessReads? processes,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : home = home ?? Platform.environment['HOME'],
       _now = now ?? serverNow,
       _wall = now ?? DateTime.now,
       _log = log ?? ((_) {}) {
    images
      ?..placeNow = placeNow
      ..comesAfter = ((chatId, line, other) => comesAfter(chatId, line, other));
    models?.notInPlan = _modelsNotInPlan;
    leftovers = system == null || processes == null
        ? null
        : TerminalLeftovers(
            system,
            processes: processes,
            socket: gateway.socketPath,
            log: _log,
          );
  }

  final HcGateway gateway;

  /// Hears the names an agent's hooks and dialogs show that no reader knows
  /// (S848; UnreadNames); none hears without it.
  UnreadNames? unreadNames;

  /// Takes [name], which [reader] met in what chat [chatId]'s agent, a [kind],
  /// wrote and doesn't know (S848), under the version of it that chat runs.
  void metUnread(int chatId, AgentKind kind, UnreadIn reader, Object? name) =>
      unreadNames?.met(
        kind,
        reader,
        name,
        version: switch (programOf(kind)) {
          final program? => _versionOf(chatId, program),
          null => null,
        },
        chatId: chatId,
      );

  /// What hears the names the agent on [terminal] writes that no reader knows
  /// ([metUnread]); null for one that runs no chat, as a subscription's read.
  OnUnread? unreadOn(String terminal) => switch (_views[terminal]) {
    final view? => (reader, name) => metUnread(
      view.chatId,
      view.kind,
      reader,
      name,
    ),
    null => null,
  };

  /// A session started on [terminal] whose SessionStart hook found no [field],
  /// `session_id` or `transcript_path`, in its input (S848;
  /// SessionStarts.lacks).
  void startLacks(HcTerminal terminal, String field) {
    final chatId = chatIdOf(terminal);
    final program = programLabelled(terminal.labels);
    if (_closed || chatId == null || program == null) return;
    metUnread(chatId, program.kind, UnreadIn.startHook, field);
  }

  /// What of each terminal was looked at for a name no reader knows: which of
  /// the asks standing there now, by their keys, each an ask's own
  /// ([_tellUnread]); and the turn of its newest dialog ([_readDialog]). With
  /// when hc started it, as another may take its address.
  final _unreadSeen =
      <String, ({int started, Set<String> asks, int? dialog})>{};

  ({int started, Set<String> asks, int? dialog}) _seenOf(
    HcTerminal terminal,
  ) => switch (_unreadSeen[terminal.address]) {
    final seen? when seen.started == terminal.createdMs => seen,
    _ => (started: terminal.createdMs, asks: const {}, dialog: null),
  };

  /// Tells what the asks standing on [terminal] lack (S848), its tool or its
  /// input ([missingOfAsk]), each looked at once.
  void _tellUnread(HcTerminal terminal, int chatId) {
    final program = programLabelled(terminal.labels);
    if (_closed || unreadNames == null || program == null) return;
    final seen = _seenOf(terminal);
    final asks = <String>{};
    for (final MapEntry(:key, :value) in terminal.labels.entries) {
      if (!key.startsWith(askPrefix) || value.isEmpty) continue;
      asks.add(key);
      if (seen.asks.contains(key)) continue;
      if (missingOfAsk(value) case final missing?) {
        metUnread(chatId, program.kind, UnreadIn.askHook, missing);
      }
    }
    if (asks.isEmpty && seen.asks.isEmpty) return;
    _unreadSeen[terminal.address] = (
      started: seen.started,
      asks: asks,
      dialog: seen.dialog,
    );
  }

  /// How everything the server types into an agent goes in (S661).
  late final _wordsIn = WordsIn(
    gateway,
    asksOn: (agentId, screen) =>
        _panels.sees(agentId, screen) ||
        switch (_views[agentId]?.kind) {
          final kind? =>
            programOf(kind)?.dialogAnswer(allow: true, screen: screen) != null,
          null => false,
        },
    atPanel: (agentId) =>
        _panels.panelOn(agentId) == null ? null : _panels.look(agentId),
    log: _log,
  );

  /// The panels standing open in the agents' terminals, which hc tells nothing
  /// of (S775): one's agent stands at its own dialog ([_heard]), and what's for
  /// it waits until it's closed. A dialog hc does tell of, a permission's, is
  /// hc's to refuse at, and one still drawn once answered holds nothing back.
  late final _panels = AgentPanels(
    gateway,
    panelOn: (agentId) => switch (_views[agentId]?.kind) {
      final kind? when !EnterPressed.isBlocked(gateway.terminals[agentId]) =>
        switch (programOf(kind)) {
          final program? when program.panelOn != null =>
            (screen) =>
                program.panelOn!(screen) &&
                program.dialogAnswer(allow: true, screen: screen) == null,
          _ => null,
        },
      _ => null,
    },
    answerOn: _ownAnswer,
    onChange: (agentId) {
      if (_closed) return;
      if (gateway.terminals[agentId] case final terminal?) {
        _update(terminal);
        // At rest again, or still, its screen shown late: ready for what
        // waited, though hc told nothing.
        _reportTerminal(terminal, status: true);
      }
    },
    within: lookWithin,
    log: _log,
  );

  /// The hook scripts' folder, an absolute path (SPEC §8.4).
  final String hooksDirectory;

  /// How long a start that hc tells nothing of is given before it's called
  /// (§8.3; S677): its one limit, for one whose answer hc lost too, which
  /// waits for its terminal (S763). An agent that ends as it starts, or asks
  /// something, says so at once.
  final Duration startLimit;

  /// How long a held message is typed again while hc says the launch is
  /// still starting ([firstTaskRetry]).
  final Duration attentionAfter;

  /// How long Stop waits for the program to end before removing it, and
  /// then what its terminal left running (S628; [leftovers]).
  final Duration stopWait;

  /// What a chat's terminal left running, which ends with it (S628): its
  /// agent's, and a terminal of its own's (ChatTerminals), as the server
  /// ends it, as its program ends by itself, and as the server finds it
  /// ended while it was away (S637; [connect]); as the system's processes
  /// tell, read off the server's loop (S726). None without them, as for a
  /// test's fake core, whose terminals' pids are no processes of its.
  late final TerminalLeftovers? leftovers;

  /// How soon a held message, a launch's first task among them, is typed
  /// again while hc says the launch is still starting, until
  /// [attentionAfter] has passed (§8.3).
  final Duration firstTaskRetry;

  /// How long after the server or its connection came back a message left
  /// going is settled, its agent idle (§21): hc types within 3 s of quiet.
  final Duration settleAfter;

  /// How long an agent whose session is in and whose box stands has to tell
  /// its first status, hc answering all along, before it's known that none
  /// will come (S763; [_listenTo]).
  final Duration muteAfter;

  /// How long hc has to answer each look at such an agent's box: with no
  /// answer by then it stands still, and tells nothing of the agent (S763).
  final Duration lookWithin;

  /// How long every compaction waits for its proof once its `/compact` was
  /// handed to hc: with none, it isn't seen, what it held goes in, and
  /// every caller goes on (compaction-path/p2 A).
  final Duration compactionLimit;

  /// How long a message of yours holds its Claude agent's lane at most,
  /// until it's out of its box or its line or its enqueue is in the
  /// transcript (L103, S335): Claude Code 2.1.323 loses the Enter of one
  /// whose image is big while it pastes it, 3.4 to 5.4 s, and keeps it in
  /// its box, where what's typed next would join it
  /// (docs/probes/l103-probe.txt); 2.1.337 decides as it likes for others
  /// too, such as one holding a Bidi_Control character
  /// (docs/probes/s335-probe.txt). One its box still holds by then says Not
  /// sent.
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

  /// Each agent's own home, as the server found it (ThisMachine.homes):
  /// what it gives a launch of it ([_homeMarkOf]; S189). An agent with
  /// none here has no mark.
  final Map<AgentKind, String> homes;

  /// Whether the server runs in WSL (WslDistro): a restart's pause line
  /// names WSL's restart or shutdown there (S233; [restartWords]).
  final bool onWsl;

  /// What each launch is given (S267): the login shell it goes through,
  /// and the full paths of the server, the CLI and hc. Bash's alone by
  /// default, for a test's.
  final LaunchPaths launchPaths;

  /// The sessions that ran outside the app, which can come in (§8.5); none
  /// without it.
  final OutsideSessions? outside;

  /// How often a session coming in is looked at while it runs outside.
  final Duration sessionPoll;

  /// The roles a launch can start in (§19); none without them.
  final Roles? roles;

  /// The project of a chat in a folder (§19, ProjectService.projectFor),
  /// made when none holds it, none for a folder of the chats in no
  /// project (S353); no chat has one without it.
  final Future<int?> Function(String cwd)? projectOf;

  /// The project that holds a folder, as [projectOf] finds it but never
  /// made: null when none does yet (ProjectService.projectHolding).
  final Future<int?> Function(String cwd)? projectHeld;

  /// A project's folder, where its own roles and team templates are (S101;
  /// ProjectService.folderOf): with it, a launch's role is its project's
  /// own when it has one; without it, yours alone.
  final Future<String?> Function(int projectId)? projectFolder;

  /// Trusts a folder a chat's agent of a kind is about to run in (S353, S604;
  /// AgentKeeps.trust), in its own files, so it doesn't ask its own trust
  /// question there; none, and each asks it.
  final Future<void> Function(String folder, AgentKind kind)? trust;

  /// Whether an agent asks its own trust question in a folder [trust] leaves
  /// it to, as your home for Claude (S612; AgentKeeps.asksIn): Ruddr answers
  /// it Yes there, as you asked for the chat. None, and each is yours.
  final Future<bool> Function(String folder, AgentKind kind)? asksTrust;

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

  /// The folder a launch on a subscription other than Main writes its
  /// token's file into, for its shell to read and remove (S203;
  /// [_credentialOf]): the server's own, swept as it starts. Null launches
  /// no chat on one.
  final String? credentials;

  /// The folder of each chat's own folder of rules, by its id, for an agent
  /// that reads its role and Ruddr's skills in a folder its launch adds
  /// (AgentProgram.rulesFiles; S337), as Antigravity's: Ruddr's data,
  /// never a project or the agent's home. Null gives such an agent none.
  final String? rulesFolders;

  /// The token's files of [credentials] (S203): written for a launch's
  /// shell to read and remove, the way a subscription's read with no
  /// message writes its own (S223).
  late final _tokenFiles = switch (credentials) {
    final folder? => CredentialFiles(folder),
    null => null,
  };

  /// Claude's subscriptions besides Main (S203): whose tokens the chats
  /// on them launch with. Set once they're read; null launches every chat
  /// on Main.
  Subscriptions? subscriptions;

  /// The subscription a new chat of an agent that takes one starts on
  /// (S203, S319; p1 A), on [model]'s room too, its own week's name (S500;
  /// [ownWeekOf]): its id, null for Main. The machine's, once it watches
  /// the windows (MachineService.startsOn), which reads Main's room first
  /// when it knows none yet; Main until then.
  Future<int?> Function(AgentKind kind, {String? model}) startsOn = _onMain;

  static Future<int?> _onMain(AgentKind kind, {String? model}) async => null;

  /// The status of an agent's login now, as its program reads it with no
  /// model call (ProviderAccounts.loginStatus), on a subscription by its
  /// login file or its token: what a move to that agent asks before the one
  /// it leaves stops (S738). Null asks nothing.
  Future<LoginStatus?> Function(AgentKind kind, {String? file, String? token})?
  loginStatus;

  /// The token's file each chat's latest launch on a subscription wrote,
  /// by chat, for the next launch to remove should its shell not have.
  final _credentialFiles = <int, String>{};

  /// Opens the database sessions for the chat rows.
  final WithSession withSession;
  final DateTime Function() _now;

  /// The computer's own clock, for a moment compared with one a hook took by
  /// it (S674).
  final DateTime Function() _wall;
  final void Function(String message) _log;

  /// Every write of a chat's record, with its log (S167, S170).
  late final _rows = AgentRows(_now, _log, withSession, writes: ownWrites);

  /// The ids of your messages the app sent, each typed once, through a
  /// restart (S301): [sendToChat]'s, and a thread's message's.
  late final sendOnce = SendOnce(withSession: withSession, now: _now);
  final _random = Random();
  final _secure = Random.secure();
  final _chats = ChatRows();
  final _views = FleetViews();

  /// Each terminal's approvals as its view last had them, which its next go
  /// on from ([goingOnFrom]), across hc's snapshots and, by
  /// [approvalsStood], a restart.
  final _approvals = <String, List<ApprovalRequest>>{};

  /// The newest own dialog of each terminal an answer of yours went to
  /// ([dialogAnswered]), which its approvals go on by ([goingOnFrom]).
  final _answered = <String, DialogAnswered>{};

  /// Your answers to agents' own dialogs on their way, each by its terminal,
  /// done once its keys and the words they open a box for went in
  /// ([whileAnswering]).
  final _yourAnswers = <String, Future<void>>{};

  /// Runs [answer], what gives your answer to [address]'s own dialog. What
  /// you sent its agent waits for it to end (S755), held or sent meanwhile:
  /// a deny's keys can leave the agent asking what to do instead, out of its
  /// block, and your words for that go in first.
  Future<T> whileAnswering<T>(
    String address,
    Future<T> Function() answer,
  ) async {
    final over = Completer<void>();
    final own = _yourAnswers[address] = over.future;
    try {
      return await answer();
    } finally {
      if (identical(_yourAnswers[address], own)) {
        unawaited(_yourAnswers.remove(address));
      }
      over.complete();
    }
  }

  /// Your answer goes to [address]'s own dialog [id]: before its label goes
  /// to hc, and again, [keyed], right before its key does.
  void dialogAnswered(String address, String id, {bool keyed = false}) =>
      _answered[address] = (id: id, keyedAt: keyed ? _wall() : null);

  /// Takes [approvals], those that stood as the server stopped, for hc's
  /// first snapshot to go on from: before the gateway starts.
  void approvalsStood(Iterable<ApprovalRequest> approvals) {
    for (final approval in approvals) {
      (_approvals[approval.agentId] ??= []).add(approval);
    }
  }

  final _fleet = TellsInOrder<FleetEvent>();
  final _dialogs = <String, ({DateTime at, Timer timer})>{};

  /// The dialogs whose screen is being read for what they ask
  /// ([_readDialog]), by terminal and label; and, by terminal, the
  /// next try of one whose label hc refused.
  final _askReads = <String>{};
  final _askRetries = <String, Timer>{};

  /// How long after hc refused a dialog's label the server tries again.
  static const _askRetryAfter = Duration(seconds: 1);
  final _strangers = <String>{};

  /// The chats whose session this server waits for, or launches, now, once
  /// each ([_waitToComeIn], [_takeUpComing]). One that Pause all holds there
  /// waits here still, and goes on as it's resumed.
  final _takingUp = <int>{};

  /// Whether chat [chatId]'s launch, its first or its move's, waits for
  /// hc's answer, as its record has it.
  bool _launchingNow(int chatId) =>
      _moves
          .recordOf(chatId)
          ?.launches
          .any((it) => !it.over && it.phase == m.LaunchPhase.sent) ??
      false;

  /// The terminals whose agent's load of the session it brings in is
  /// followed ([_watchLoad]).
  final _loadsWatched = <String>{};

  /// The terminals this server ended whose end is their agent's own to its
  /// chat: one that couldn't take its session ([_openElsewhere]).
  final _endsItsOwn = <String>{};

  /// Each chat row as it changes outside the fleet: kept by a launch hc
  /// lost the answer to, given its terminal, or ended; and each chat
  /// deleted, as gone (S161).
  final _chatChanges = TellsInOrder<ChatChange>();

  /// Each chat's messages waiting for its agent (§6, §21), oldest first, as
  /// their rows keep them: a new chat's first message, typed once its
  /// agent is ready (§8.3), and what came for a paused agent, typed once
  /// the resumed one is, alike. They stay with a chat a lost launch kept until its terminal joins
  /// it and is ready, and with a paused chat; a chat that ends drops them.
  final _held = <int, List<HeldMessage>>{};

  /// The chats whose held messages are going in now.
  final _typingHeld = <int>{};

  /// The chats among [_typingHeld] whose record asked for its next held
  /// typing before this one was over.
  final _askedMeanwhile = <int>{};

  /// The place the next message the server receives takes (§21,
  /// HeldMessage.seq): after every one kept, from the database's on.
  var _nextSeq = 0;

  /// The greatest number a chat's record named a held message by as the server
  /// started ([m.AskRec.held]), which it does past its row's end: each held
  /// since is numbered past it (S857), though a version from before kept no
  /// count of them ([NumberedRows]).
  var _heldNamed = 0;

  /// When hc's answer to a chat's held message was last lost.
  final _lostAt = <int, DateTime>{};

  /// Each chat's settling of its messages still going.
  final _settles = <int, Timer>{};

  /// The live terminal of each chat whose first status is listened for, and
  /// its next look ([_listenTo]).
  final _listens = <int, ({String terminal, Timer timer})>{};

  /// When the server, or its connection to hc, last came back: hc's
  /// latest snapshot.
  var _cameBackAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// What each chat held that never went in, as its agent ended first (S766;
  /// [HeldMessage.notSent]), in the order they came: yours, which its chat
  /// shows as Not sent until you send it again or take it out, and another
  /// agent's, until its sender is told.
  final _notSent = <int, List<HeldMessage>>{};

  /// Those of [_notSent] going again by your hand ([sendAgain]).
  final _goingAgain = <int>{};

  /// The sends you sent again by hand ([sendAgain]), which stand Not sent
  /// again once hc refuses the start they wait for ([_launchNotRun]).
  final _byHand = <String>{};

  /// Why each agent Ruddr stopped ends, by its terminal ([stop]).
  final _stoppedFor = <String, String>{};

  /// Each held message's id once it went in or was dropped, by chat.
  final _heldGone = TellsInOrder<({int chatId, String id})>();

  /// Each chat's pauses (§21), oldest first: its lines, and its members'
  /// in a coordinator's chat.
  final _pauses = <int, List<ChatPause>>{};

  /// Each chat's Start freshes (S101), oldest first: its lines, its
  /// members' in a coordinator's chat, and the watch's lines its
  /// coordinator is owed.
  final _freshes = <int, List<ChatFresh>>{};

  /// Each chat's moves to another agent (S650), oldest first: their
  /// lines, what each agent it left kept for when the chat goes back to
  /// it, and the watch's lines its coordinator is owed.
  final _handovers = <int, List<ChatHandover>>{};

  /// The coordinators owed a watch line of a member's Start fresh (S101),
  /// as it comes.
  final _freshOwed = TellsInOrder<int>();

  /// Each line of the server's records that left its chat, as Undo takes a
  /// Start fresh's away (S101): the chat that showed it, and its id.
  final _linesGone = TellsInOrder<({int chatId, String id})>();

  /// Each chat's picks that applied or were refused (S85), oldest first:
  /// its lines.
  final _picks = <int, List<ChatPick>>{};

  /// Each chat's switch lines at a limit (S204), oldest first: its limits
  /// and the subscriptions it went on with.
  final _switches = <int, List<ChatSwitch>>{};

  /// Each chat's lines of your housekeeping its agent did on your ask
  /// (S358), oldest first.
  final _houseLines = <int, List<HouseLine>>{};

  /// Each chat's runs of tries of a lost connection or capacity (S244),
  /// oldest first, the one Ruddr still tries last: as they are now, each
  /// written after ([_lostConnectionWrites]).
  final _lostConnections = <int, List<ChatLostConnection>>{};

  /// Each chat's run writes, one after another, each writing its run as it
  /// is by then (S244): a run that ends as it's asked ends at once, and no
  /// write of before takes it back.
  final _lostConnectionWrites = <int, Future<void>>{};

  /// The turn under way in each chat's run of tries that goes on (S244;
  /// [turnBeganInRun]): its run, by its stop, and whether Ruddr's resume
  /// began it, a try's.
  final _turnsInRun = <int, ({DateTime run, bool isTry})>{};

  /// Each chat's agent's stops (S747).
  late final _stops = ChatStops(seenAfter: dialogAfter);

  /// The lines of [chatId]'s agent's stops that are over (S747; chat.md),
  /// oldest first: one each, where it began.
  List<ChatItem> stopLinesOf(int chatId) => _stops.linesOf(chatId);

  /// When the stop chat [chatId]'s agent stands in began, as its line has it
  /// once it's over (S747; ChatListRow.stoppedAt); null for none its chat
  /// keeps.
  DateTime? stoppedAtOf(int chatId) => _stops.standingOf(chatId)?.at;

  /// When chat [chatId]'s agent ended cleanly, as its line has it, which its
  /// chat has already (S747; [m.AgentMachine.endedCleanly]); null for one
  /// that didn't, or whose end its chat keeps none of.
  DateTime? cleanEndAtOf(int chatId) => switch (recordOf(chatId)) {
    final record? when m.AgentMachine.endedCleanly(record) =>
      _stops.latestOf(chatId)?.at,
    _ => null,
  };

  /// Each chat's version moves' lines (S147), oldest first: its moves onto
  /// a newer Claude Code or Codex that came back, or were kept failed.
  final _versionLines = <int, List<VersionMove>>{};

  /// Each chat's lines of the features its role turns off that its agent's
  /// program doesn't have (S631), by the launch attempt that went without
  /// them: in memory alone, as the next start says it again if it's still
  /// so.
  final _unknownFeatures = <int, Map<int, ChatItem>>{};

  /// Each chat's version line writes, one after another, so its new
  /// terminal's own version reaches the line its move kept (S147).
  final _versionWrites = <int, Future<void>>{};

  /// The version of each vendor's program installed now (S147;
  /// AgentVersions.installed): each launch labels its terminal with it
  /// (LaunchRecipe.cliLabel). None without it.
  String? Function(AgentKind kind)? installedVersion;

  /// Which agents this machine has now, and which are signed in (A652): what a
  /// role's or a template's agent runs on where it isn't one of them. Without
  /// it, each is taken to be here.
  AgentsHere? here;

  /// Which of the features a launch turns off each agent's program has
  /// (S631; [_leavingOut]); without it, each launch turns off all of them.
  FeatureReads? features;

  /// What asks each agent for its skills and commands and keeps them, for
  /// a box's lists (S230; [watchShortcuts]); none lists none.
  ShortcutLists? shortcutLists;

  /// What chat `chatId`'s transcripts tell past `after`, as its tail tells
  /// it (S674; TranscriptService.readSince): what a settle matches what was
  /// left going or typed against (§21), the server's typed notes among it,
  /// which draw nothing (S296). Set once the transcripts are read; without
  /// it, only the live tail matches.
  Future<List<TailEvent>> Function(
    int chatId, {
    required TranscriptPlace? after,
  })?
  readSince;

  /// Where what's done now in chat `chatId` stands among its transcript's
  /// lines, past each read by now (S674; TranscriptService.placeOf): what
  /// tells a line that may answer it from those before it. Null while none
  /// is read. Set once the transcripts are read.
  TranscriptPlace? Function(int chatId)? placeOf;

  /// Whether a line of chat `chatId`'s transcripts, or what's done among
  /// them, comes after another (S674; TranscriptService.comesAfter): by
  /// their places in one transcript, and never in two, whose order it tells
  /// once the transcripts are read.
  bool Function(int chatId, PlacedLine line, PlacedLine other) comesAfter =
      placedAfter;

  /// The model, effort and permission mode chat `chatId`'s transcript
  /// names its agent last ran with (§8.5, S48): read at each handover, and
  /// for a chat paused before the chat kept its launch's; without it, the
  /// labels alone are read, and such a chat resumes on your defaults.
  /// Given `after`, where its transcript ended as its launch resumed it,
  /// only its lines from there name them (L274), and given `since`, when its
  /// labels last named its model and effort, only a line written after it
  /// names those (S989; TranscriptService.launchIn).
  Future<LaunchChoices> Function(
    int chatId, {
    ({String path, int offset})? after,
    DateTime? since,
  })?
  launchInTranscript;

  /// Chat `chatId`'s newest transcript and where it ends now (L274;
  /// TranscriptService.endOf), read as a launch goes on in it, before its
  /// agent writes a line: what it runs on is read from there on.
  /// Without it, from the transcript's start.
  Future<({String path, int offset})?> Function(int chatId)? transcriptEnd;

  /// Forgets chat `chatId`'s transcript of `session`, as Undo takes a
  /// fresh session's away (S101; TranscriptService.forgetSession). Set
  /// once the transcripts are read; without it, its row stays.
  Future<void> Function(int chatId, String session)? forgetTranscript;

  /// Names on chat `chatId` the transcript of the session it brings in, at
  /// `path`, `kind`'s (S944; TranscriptService.comesIn), so that its history
  /// shows before its agent runs here. Without it, its agent's first word
  /// names it.
  Future<void> Function(
    int chatId,
    String session, {
    required AgentKind kind,
    required String path,
  })?
  nameTranscript;

  /// Where chat `chatId` stands among those your devices show, the one shown
  /// latest the highest, 0 for one none shows (StartReads.placeOf). Set by
  /// the rail (ChatList); without it, none shows.
  int Function(int chatId)? showsAt;

  /// The line of the sessions coming in that load (S944).
  late final _loads = LoadLine(showsAt: (chatId) => showsAt?.call(chatId) ?? 0);

  /// Chat `chatId`'s agent's latest title, null for none: the name a chat
  /// you never named stands under, which it keeps as it starts fresh
  /// (L553). Set by the rail (ChatList); without it, none is kept.
  String? Function(int chatId)? titleOf;

  /// Gives chat `chatId`'s row back the title its earlier session gave it,
  /// as Undo of its Start fresh resumes that session, whose transcript
  /// tells it no more (L553). Set by the rail (ChatList).
  void Function(int chatId, String title)? titleBack;

  /// Chat `chatId`'s transcripts, oldest first (TranscriptService
  /// .transcriptsOf): the note of a move to another agent names each
  /// agent's own (S650). Without it, none.
  Future<List<ChatTranscript>> Function(int chatId)? chatTranscripts;

  /// What was said in chat `chatId`, Ruddr's file of it (S649;
  /// SaidFiles.write), brought up to now: its path, its size in bytes,
  /// and how many of its lines settled, which a move keeps for the agent
  /// it leaves: what that one missed starts on the line after. Null
  /// without it, or for one that couldn't be written: the note names the
  /// transcripts alone ([_saidNow]).
  Future<SaidMark?> Function(int chatId)? said;

  /// Records that chat `chatId`'s transcript of `session` goes on from
  /// `from`, where its last whole line ends, at `at`, after another of its
  /// transcripts (S648's stretches; TranscriptService.goesOn): as a move
  /// back to the agent that wrote it launches its session again, before
  /// that agent writes (S656). Without it, that session shows whole, in
  /// its first place.
  Future<void> Function(
    int chatId,
    String session, {
    required int from,
    required DateTime at,
  })?
  transcriptGoesOn;

  /// Names an agent as the one that wrote each of a chat's transcripts
  /// whose row names none (TranscriptService.nameWriter), as the chat
  /// leaves it for another (S656). Without it, such a row reads as the
  /// next agent's.
  Future<void> Function(int chatId, AgentKind agent)? nameWriter;

  /// Lets go of chat `chatId`'s agent's own queue as its process ends with
  /// it, and answers what it held, oldest first (S204, a restart at a
  /// limit; TranscriptService.letQueueGo). Set once the transcripts are
  /// read; without it, nothing of Claude's queue is kept.
  List<QueuedMessage> Function(int chatId)? letQueueGo;

  /// The chat's thread whose turn chat `chatId`'s agent works on now, by
  /// its row's id, as its rail's tail routes its lines (S549;
  /// TranscriptService.threadRunningIn): a message of yours in it started
  /// that turn, which goes on, or a failure's end cut it short and Ruddr's
  /// resume goes on with it. Null for a turn of the chat's, or at rest. Set once the
  /// transcripts are read; without it, every switch line is the chat's
  /// alone.
  int? Function(int chatId)? threadRunning;

  /// The name chat `chatId` shows on the list, its agent's title where you
  /// gave it none (ChatList.shownNameOf), which its messages to other
  /// agents carry (S684). Set once the list is made; without it, a chat
  /// with only a title is named by its number alone.
  String? Function(int chatId)? shownName;

  /// The skills a Codex agent is taught (S45), read from the hooks' folder:
  /// in a new session's developer instructions, else ahead of its agent's
  /// next work ([_owedAheadOf]); in the rules of an agent that reads them in its folder
  /// (S337; [rulesFolders]), each running one's written again as they're
  /// set, and as the server finds it running at its start
  /// ([_writeLiveRules]). Set once read; without it, a Codex agent gets
  /// none.
  TaughtSkills? get taughtSkills => _taughtSkills;

  set taughtSkills(TaughtSkills? skills) {
    _taughtSkills = skills;
    unawaited(_writeLiveRules());
  }

  TaughtSkills? _taughtSkills;

  /// The chats whose agent is given now what Ruddr had for it, ahead of its
  /// work, until hc answers ([_withOwed]).
  final _givingOwed = <int>{};

  /// The lines that tell chats' sessions which of Ruddr's skills changed
  /// since they loaded them (S289), which go ahead of their agents' next work
  /// ([_withOwed]); none without it.
  ChangedSkills? changedSkills;

  /// Each agent's newest pull of its queue (S57), by agent id: its end,
  /// which what the server types into the agent after it waits for.
  final _pulls = <String, Future<void>>{};

  /// Each agent's newest message of yours going in (L103, S335), by agent
  /// id: its end, once it's out of its box or its transcript holds it, or
  /// [pasteHold] has passed, which what the server types into the agent
  /// after it waits for.
  final _pastes = <String, Future<void>>{};

  /// The messages of yours going in, by chat id, until they're out of
  /// their box or their transcript holds them ([pasteHold]).
  final _goingIn = <int, List<_GoingIn>>{};

  /// By chat id, the message of yours its agent's box still held as the
  /// server stopped watching it go in (S335; [_goIn]), read back from the
  /// sends kept so at a start: until a read shows the box holds it no
  /// more, its Send again goes, or its own line comes. Yours typed while
  /// the box holds it is refused ([_notBehindLeft]).
  final _leftIn = <int, _GoingIn>{};

  /// How many of chat [chatId]'s messages stand in its agent's own queue, as
  /// its record has them: each waits for its dequeued line.
  @visibleForTesting
  int dueLinesOf(int chatId) =>
      _moves.recordOf(chatId)?.liveAsks.where((it) => it.waiting).length ?? 0;

  /// What went to hc for each agent, by agent id, until hc answers it.
  final _sentUnanswered = <String, Set<Future<void>>>{};

  /// Each agent's newest turn ask's form while its record stores it, by
  /// agent id (S207): what the server types into the agent after it waits
  /// for, the ask's own typing first.
  final _storing = <String, Future<void>>{};
  final _liveLines = TellsInOrder<LiveLine>();
  final _lanesAnswered = TellsInOrder<String>();
  final _readyChats = TellsInOrder<int>();
  final _handedBack = TellsInOrder<int>();

  /// Each chat as a message of yours goes in ([yoursIn]).
  final _yoursIn = TellsInOrder<int>();

  /// Each chat as it's made with your first message ([yourTasks]).
  final _yourTasks = TellsInOrder<int>();

  /// Each hc snapshot once every record squared with it ([resynced]).
  final _resynced = TellsInOrder<void>();

  /// How many of hc's snapshots the records are still squaring with
  /// ([resyncing]).
  var _squaring = 0;

  /// Counts the live lines, so each line's id is its own even when the
  /// clock steps back.
  var _liveSequence = 0;

  /// The sessions coming in whose chat row isn't written yet: from then on
  /// the row holds each, on disk (§8.5).
  final _bringing = <String>{};

  /// Each session as it starts coming in, for [comingIn].
  final _comingIn = TellsInOrder<String>();

  /// Each session as it starts coming in (§8.5), held from then on, by its
  /// bring-in, then by its chat: Bring in's list leaves it (S174).
  Stream<String> get comingIn => _comingIn.stream;

  /// The line each chat coming in shows while its session stops outside.
  final _waiting = <int, ChatItem>{};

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

  /// Each chat's draft writes and clears, and its stages, bring backs and
  /// discards (S118), stored one at a time in the order they came (§6).
  late final _drafts = BoxDrafts<int>(
    _now,
    name: 'chat boxes',
    images: images,
  );

  /// The last write each device made of each chat's box, by the chat, and of
  /// each new chat's, by the app's id for it ([Chat.sendId]), which stays its
  /// name once its chat started: the two are one box, so that what one of them
  /// took says which write is old in the other too (S832; PlaceDrafts).
  DeviceWrites<Object> get boxesMade => _drafts.made;

  /// The number the drafts of a chat launched with an id go on from, once
  /// the box it was written in is its own (S748; PlaceDrafts); null for a
  /// chat no draft became.
  int? Function(String sendId)? draftBecomes;

  /// The chat launched with the app's id [sendId] (S629); null for none.
  Chat? chatSentWith(String sendId) =>
      _chats.values.where((chat) => chat.sendId == sendId).firstOrNull;

  /// Each draft a change of a chat's box stored, with its chat (§6).
  final _draftChanges = TellsInOrder<({int chatId, ChatDraft draft})>();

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

  /// The session each chat's live terminal named last, as [_keepNamed] kept
  /// it, by hc address (S218).
  final _sessionsNamed = <String, String>{};

  /// Each chat's latest write of the session its launch named
  /// ([_keepNamed]), while it goes: the next goes after it, and [close]
  /// waits for it.
  final _namedWrites = <int, Future<void>>{};

  /// The chats whose session's write failed ([_keepNamed]): each store of
  /// its record writes it beside ([_besides]) until one goes in.
  final _sessionOwed = <int>{};

  /// The second agents on a chat or session stopped (§8.5): each stays
  /// stopped, one kill and one line, until its terminal is gone.
  final _stoppingSeconds = <String>{};

  /// The chat rows [start] reads, which the server can serve before:
  /// [loaded] waits for them.
  final _loaded = Completer<void>()..future.ignore();
  var _isLoaded = false;
  var _closed = false;

  /// Whether the stop is over: hc runs nothing for this server any more, and
  /// all it was writing is in ([close]; S957).
  var _stopped = false;
  StreamSubscription<HcChange>? _changes;

  /// [leftovers] following hc's terminals, from [connect] (S637).
  StreamSubscription<HcChange>? _leftoversFollowed;

  /// Completes once [load] has read the chat rows: until then [chat] and
  /// [chats] know none of them, as while the server starts. Fails with the
  /// read's error, or as `unavailable` when the service closes first.
  Future<void> get loaded => _loaded.future;

  /// Whether [load] has read the chat rows.
  bool get isLoaded => _isLoaded;

  /// Ends the wait for the chat rows ([loaded]), where they aren't read, as the
  /// server stops: before Serverpod waits for the calls under way, some of
  /// which wait for them (S901).
  void stopLoading() {
    if (_loaded.isCompleted) return;
    _loaded.completeError(
      AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'the server stopped before it read its chats',
      ),
    );
  }

  /// Loads the chat rows ([load]) and starts following hc ([connect]).
  Future<void> start() async {
    await load();
    connect();
  }

  /// Loads the chat rows, the server's own, which need no hc.
  ///
  /// A row from before the tokens' secrets gets one, written before anything
  /// launches, so that every launch's token holds on disk before its agent
  /// can call (§20).
  Future<void> load() async {
    var unsent = const <int, List<SentMessage>>{};
    var left = const <SentMessage>[];
    var drafted = const <int, int>{};
    // No launch from before reads its token's file now (S203).
    await _sweepCredentials();
    // The ids of your messages kept past a day go (S301).
    try {
      await sendOnce.start();
    } on Object catch (error) {
      _log('could not let go of the old sent messages\' ids: $error');
    }
    final List<Chat> chats;
    try {
      // A deleted chat's row is its id's alone (S101): never read. A row
      // from before its record gets an Ended one (S170).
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
      final stale = _staleNotes(held, chats);
      if (stale.isNotEmpty) {
        await withSession((session) => HeldMessage.db.delete(session, stale));
        _log(
          'let go of ${stale.length} saved notes of instructions their '
          'agents read in their folders of rules now',
        );
      }
      for (final message in held) {
        if (stale.contains(message)) continue;
        final kept = message.notSent == null ? _held : _notSent;
        (kept[message.chatId] ??= []).add(message);
        if (message.seq >= _nextSeq) _nextSeq = message.seq + 1;
      }
      // The sends a stop left saved that were never handed on (S307):
      // each chat's go again once its agent is known, before it's caught
      // up.
      unsent = sendOnce.unsent();
      // And those left in their agent's box (S335).
      left = sendOnce.leftInBoxes();
      drafted = await sendOnce.draftsTaken();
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
      final handovers = await withSession(
        (session) => ChatHandover.db.find(session, orderBy: (t) => t.id),
      );
      for (final each in handovers) {
        (_handovers[each.chatId] ??= []).add(each);
      }
      final picks = await withSession(
        (session) => ChatPick.db.find(session, orderBy: (t) => t.id),
      );
      for (final pick in picks) {
        (_picks[pick.chatId] ??= []).add(pick);
      }
      final switches = await withSession(
        (session) => ChatSwitch.db.find(session, orderBy: (t) => t.id),
      );
      for (final each in switches) {
        (_switches[each.chatId] ??= []).add(each);
      }
      // Those kept before S855 name no limit of theirs.
      _switches.updateAll((_, lines) => limitsNamed(lines));
      final houseLines = await withSession(
        (session) => HouseLine.db.find(session, orderBy: (t) => t.id),
      );
      for (final each in houseLines) {
        (_houseLines[each.chatId] ??= []).add(each);
      }
      final lostConnections = await withSession(
        (session) => ChatLostConnection.db.find(session, orderBy: (t) => t.id),
      );
      for (final run in lostConnections) {
        (_lostConnections[run.chatId] ??= []).add(run);
      }
      _stops.load(
        await withSession(
          (session) => ChatStop.db.find(session, orderBy: (t) => t.id),
        ),
      );
      final versionLines = await withSession(
        (session) => VersionMove.db.find(session, orderBy: (t) => t.id),
      );
      for (final line in versionLines) {
        (_versionLines[line.chatId] ??= []).add(line);
      }
    } on Object catch (error, stack) {
      if (!_loaded.isCompleted) _loaded.completeError(error, stack);
      rethrow;
    }
    // A draft its message took, whose own write a full disk refused (S802).
    final sentDrafts = <int>[];
    final untyped = <HeldMessage>[];
    for (final chat in chats) {
      if ((chat.draft != null || chat.draftImages != null) &&
          (drafted[chat.id] ?? -1) >= chat.draftVersion) {
        sentDrafts.add(chat.id!);
      }
      _chats[chat.id!] = chat.copyWith(agentRecord: null);
      // Its record is its machine's (S168), and its state (S170): the
      // row kept here holds the rest.
      if (_rows.unread[chat.id] case final why?) {
        // One a newer version wrote, as an update went back (S888): its chat
        // alone waits for that version, and every other goes on.
        _moves.keepUnread(chat.id!, AgentRows.standInFor(chat, _now().toUtc()));
        _log(
          'chat ${chat.id} needs a newer Ruddr, which wrote its record: $why. '
          'Its agent is asked nothing, and its record stays as it is',
        );
      } else if (AgentRows.storedOf(chat) case final record?) {
        for (final ask in record.asks) {
          if (ask.held case final held? when held > _heldNamed) {
            _heldNamed = held;
          }
        }
        untyped.addAll(_untypedOf(chat.id!, record));
        _moves.keep(
          chat.id!,
          _sendsNow(
            chat.id!,
            _rowsNow(
              chat.id!,
              _sendFormsNow(chat.id!, record),
              untyped: {for (final message in untyped) message.id},
            ),
            left: left,
          ),
        );
        _stops.adopt(chat.id!, record, startLimit: startLimit);
        _restored.add(chat.id!);
      }
      // Held by a server before S804, which wrote it again only as it went in.
      _writeHeldAgain(chat.id!);
    }
    _keepLeft(left);
    // Before hc is reached: its records type what waits as its first snapshot
    // squares them.
    await Future.wait([
      for (final message in untyped) _setHeld(message, HeldState.waiting),
    ]);
    await _keepPauseRecords();
    await _giveProjects();
    await _decideFollows();
    await Future.wait([
      for (final id in sentDrafts) _clearDraftFor(id, _chats[id]!.draftVersion),
    ]);
    _isLoaded = true;
    if (!_loaded.isCompleted) _loaded.complete();
    // Closed while it read: nothing more starts. The sends a stop left go
    // once the server's state is whole, after [connect] (S307).
    if (_closed) return;
    unawaited(_retypeUnsent(unsent));
  }

  /// Decides, once, the tab each chat from before S568 follows, which kept
  /// only an id ([Chat.followsKept]; other-agents.md, *Models from the
  /// agent*): the one whose family its model is in, as each id of a family
  /// was that tab's latest once ([ModelLists.familyTabOf]), so the chats on
  /// Opus 5.5 move to 5.6, whatever tab its role names; none where its
  /// role's file names a model with a version on its own agent, as
  /// `gpt-6.2-sol`, which holds to it. Written at once, the rows a write
  /// fails logged and decided again at the next start.
  Future<void> _decideFollows() async {
    final models = this.models;
    if (models == null) return;
    final decided = <Chat>[];
    for (final chat in _chats.values.toList()) {
      if (chat.followsKept ?? false) continue;
      final role = chat.role == null ? null : (await _roleNow(chat)).role;
      final named = role?.agent == chat.agentKind ? role?.model : null;
      final pinned =
          named != null && models.tabNamed(chat.agentKind, named) == null;
      final model = chat.model;
      final tab = pinned || model == null
          ? null
          : models.familyTabOf(chat.agentKind, model);
      decided.add(
        _chats[chat.id!] = chat.copyWith(followsTab: tab, followsKept: true),
      );
    }
    if (decided.isEmpty) return;
    try {
      await withSession(
        (db) => Chat.db.update(
          db,
          decided,
          columns: (t) => [t.followsTab, t.followsKept],
        ),
      );
    } on Object catch (error) {
      _log('could not keep the tabs the chats from before follow: $error');
    }
  }

  /// [record], chat [chatId]'s as it was kept, each open turn ask of a
  /// message of yours known by its line's form now ([_sentForm], S340),
  /// from what its send gives its agent ([SendOnce.givenOf]): one asked before
  /// S340 is known by the form then, its white space as typed, which a line
  /// Claude laid out its own way, as a message it attached an image to, can't
  /// prove.
  m.AgentRecord _sendFormsNow(int chatId, m.AgentRecord record) {
    final asks = [
      for (final ask in record.asks)
        if (ask.open && ask.isTurn && ask.takenAt == null
                ? sendOnce.givenOf(ask.send)
                : null
            case final given?)
          ask.copyWith(form: _sentForm(chatId, _givenTo(chatId, given).text))
        else
          ask,
    ];
    final changed = [
      for (final (index, ask) in asks.indexed)
        if (ask.form != record.asks[index].form) ask,
    ];
    return changed.isEmpty ? record : record.copyWith(asks: asks);
  }

  /// The messages of chat [chatId]'s that never went in, though they stand as
  /// going in, as the newest try at each shows in its [record] (S938). They
  /// wait still:
  ///
  /// - One the server before was about to type as it stopped, and never asked hc
  ///   to ([m.AskRec.unhanded]). That ask names none yet: it's each one going in
  ///   since it was asked, whatever ask from before names it, as that of a
  ///   message sent straight, which its agent showed didn't go in (S750).
  /// - One whose typing hc refused ([m.AskRec.refusedHeld]), the server gone
  ///   before it had it wait again, a write of its own.
  Iterable<HeldMessage> _untypedOf(int chatId, m.AgentRecord record) {
    final unhanded = record.asks.where((it) => it.unhanded).lastOrNull;
    bool untyped(HeldMessage message) {
      final named = record.asks.where((it) => it.held == message.id).lastOrNull;
      if ((unhanded, unhanded?.at, message.sentAt) case (
        final newest?,
        final asked?,
        final going?,
      ) when newest.id > (named?.id ?? 0) && !going.isBefore(asked)) {
        return true;
      }
      return named?.refusedHeld ?? false;
    }

    return [
      for (final message in _held[chatId] ?? const <HeldMessage>[])
        if (message.state == HeldState.going && untyped(message)) message,
    ];
  }

  /// [record], chat [chatId]'s as it was kept, each of its messages typed or
  /// going in named by the ask that typed it ([m.AskRec.held]; S857): the open
  /// one its line would read as, where a server from before typed it, or one of
  /// its own, on the terminal it went into, where that server's record had
  /// closed its ask by its terminal's end.
  m.AgentRecord _rowsNow(
    int chatId,
    m.AgentRecord record, {
    required Set<int?> untyped,
  }) {
    var now = record;
    for (final message in _held[chatId] ?? const <HeldMessage>[]) {
      if (message.state == HeldState.waiting ||
          untyped.contains(message.id) ||
          now.asks.any((it) => it.held == message.id)) {
        continue;
      }
      final form = formDigest(_heldForm(chatId, message));
      final typed = now.liveAsks
          .where(
            (it) =>
                it.isTurn &&
                it.takenAt == null &&
                it.held == null &&
                it.form == form,
          )
          .firstOrNull;
      final terminal = now.latestTerminal;
      if (typed == null && terminal == null) continue;
      final after = TranscriptPlace.parse(message.sentAfter);
      final nth = terminal?.transcripts.lastIndexOf(after?.path ?? '') ?? -1;
      now = typed != null
          ? now.copyWith(
              asks: [
                for (final it in now.asks)
                  it.id == typed.id ? it.copyWith(held: message.id) : it,
              ],
            )
          : now.copyWith(
              nextId: now.nextId + 1,
              asks: [
                ...now.asks,
                m.AskRec(
                  now.nextId,
                  what: m.Typing.held,
                  terminal: terminal!.address,
                  phase: terminal.live ? m.AskPhase.refused : m.AskPhase.lost,
                  at: message.sentAt,
                  from: after == null || nth < 0
                      ? null
                      : m.Place(nth, after.offset),
                  form: form,
                  reportsAt: message.sentReports,
                  held: message.id,
                  awaits: terminal.live,
                ),
              ],
            );
    }
    return now;
  }

  /// [record], chat [chatId]'s as it was kept, with an ask for each send of yours
  /// whose line may come yet that none names (S857): one that stands with no
  /// line (S752), and the newest of [left], left in its box (S335), as a server
  /// from before kept them by themselves. One held that went as this server
  /// stopped is the ask's that typed it, which awaits its line still.
  m.AgentRecord _sendsNow(
    int chatId,
    m.AgentRecord record, {
    required List<SentMessage> left,
  }) {
    var now = record;
    final terminal = record.latestTerminal;
    if (terminal == null) return record;
    void awaits(
      String sendId,
      String text, {
      required m.AskPhase phase,
      required DateTime at,
      required m.Place? from,
    }) {
      final form = _sentForm(chatId, text);
      final own = now.asks.where((it) => it.send == sendId);
      if (own.any((it) => it.open || it.awaits || it.line != null)) return;
      final typed =
          own.lastOrNull ??
          now.asks
              .where((it) => it.awaits && it.send == null && it.form == form)
              .firstOrNull;
      now = typed != null
          ? now.copyWith(
              asks: [
                for (final it in now.asks)
                  it.id == typed.id
                      ? it.copyWith(form: form, send: sendId, awaits: true)
                      : it,
              ],
            )
          : now.copyWith(
              nextId: now.nextId + 1,
              asks: [
                ...now.asks,
                m.AskRec(
                  now.nextId,
                  what: m.Typing.message,
                  terminal: terminal.address,
                  phase: phase,
                  at: at,
                  from: from,
                  form: form,
                  send: sendId,
                  awaits: true,
                ),
              ],
            );
    }

    for (final send in sendOnce.awaitingLine(chatId)) {
      final nth = terminal.transcripts.lastIndexOf(send.after!.path);
      awaits(
        send.sendId,
        send.text,
        phase: m.AskPhase.answered,
        at: send.at,
        from: nth < 0 ? m.Place.start : m.Place(nth, send.after!.offset),
      );
    }
    if (left.where((it) => it.chatId == chatId).lastOrNull case final row?) {
      if (SendGiven.of(row) case final given?) {
        try {
          awaits(
            row.sendId,
            _givenTo(chatId, given).text,
            phase: m.AskPhase.refused,
            at: row.at,
            // Past what this start knows of it, as it's looked for from here.
            from: terminal.newest,
          );
        } on Object catch (error) {
          _log(
            'chat $chatId\'s message left in its box can\'t be read: $error',
          );
        }
      }
    }
    return now;
  }

  /// What [given], a send's of yours, types into chat [chatId]'s agent, as it's
  /// typed ([_give]): your words between what the server put around them, your
  /// picks written for its agent, its images named, and where each pick stands.
  ({String text, List<MessageChip> chips}) _givenTo(
    int chatId,
    SendGiven given,
  ) {
    final written = _writtenFor(chatId, given.text, given.chips);
    return (
      text: ChatImages.messageWith(
        given.before + written.text + given.after,
        given.images,
      ),
      chips: MessageChips.movedBy(given.before.length, written.chips),
    );
  }

  /// Of [held], the notes of instructions the server saved for its agent to
  /// be typed, its role's or Ruddr's skills' ([roleNote], [skillsNote]),
  /// whose [chats]' agents read them in their folders of rules now, as
  /// Antigravity's were held at its sessions' start until S337: its launch
  /// gives it them, so none is typed again, at a launch or a resume after
  /// a pause either.
  static List<HeldMessage> _staleNotes(
    List<HeldMessage> held,
    List<Chat> chats,
  ) {
    final kinds = {for (final chat in chats) chat.id: chat.agentKind};
    return [
      for (final message in held)
        if (message.caller == null &&
            message.sendId == null &&
            (isSkillsNote(message.text) || isRoleNote(message.text)) &&
            switch (kinds[message.chatId]) {
              final kind? => programOf(kind)?.rulesFiles('') != null,
              null => false,
            })
          message,
    ];
  }

  /// Whether the server reaches for hc: its gateway started ([connect]).
  bool get reachesHc => _changes != null;

  /// Starts following hc, once [load] read the rows: the gateway connects,
  /// and from hc's first snapshot the server's state is whole ([ready]), so
  /// all that acts on the agents as the server starts goes on from there:
  /// the pauses' resumes, the agents' resume, the relaunches. Until then,
  /// a call to hc fails as while hc doesn't answer. After a boot, the late
  /// start holds it (S278; LateStart). Once only, and none once closed.
  void connect() {
    // Closed while it read: nothing more starts.
    if (_closed || _changes != null) return;
    _changes = gateway.changes.listen(_onChange);
    // What a terminal's program left, as it ends, and as the first
    // snapshot shows one that ended while the server was away (S637).
    _leftoversFollowed = leftovers?.follow(gateway.changes, grace: stopWait);
    gateway.start();
  }

  /// Types again each of [unsent], by chat, the sends a stop left saved
  /// that were never handed on (S307; [SendOnce.unsent]), once the
  /// server's state is whole ([ready]), however late hc's first snapshot
  /// comes: each chat's in the order they came, as you sent them, before
  /// it's caught up ([SendOnce.retyping]). Your draft stays as it is: what
  /// you wrote since is yours. One you sent again, which stood Not sent as
  /// the server stopped, goes again as it did ([_goAgain]; S766), and
  /// neither Edit nor another Send again takes it from here.
  Future<void> _retypeUnsent(Map<int, List<SentMessage>> unsent) async {
    if (unsent.isEmpty) return;
    final again = {
      for (final rows in unsent.values)
        for (final row in rows) row.sendId: ?_notSentBy(row.chatId, row.sendId),
    };
    _goingAgain.addAll([for (final message in again.values) message.id!]);
    try {
      await ready;
    } on Object catch (error) {
      // Stopped first: they stay saved, for the next start.
      _log('could not type again the sends a stop left: $error');
      sendOnce.leaveUnsent();
      return;
    }
    await Future.wait([
      for (final MapEntry(key: chatId, value: rows) in unsent.entries)
        sendOnce.retype(chatId, rows, byHand: again.containsKey, (
          given,
          attempt,
        ) {
          Future<bool> give() async {
            if (_chats[chatId] == null) {
              throw AgentException(
                kind: AgentErrorKind.notFound,
                message: 'no chat $chatId',
              );
            }
            _log('chat $chatId: typing again ${attempt.sendId}, a stop left');
            return _give(
              chatId,
              given.text,
              before: given.before,
              after: given.after,
              chips: given.chips,
              saved: given.images,
              keepsDraft: true,
              attempt: attempt,
            );
          }

          final message = again[attempt.sendId];
          return message == null ? give() : _goAgain(message, give);
        }),
    ]);
  }

  /// Writes the record of each pause a failed write left without one, so
  /// its line shows (§21): a paused chat's pause is recorded once.
  Future<void> _keepPauseRecords() async {
    for (final chat in _chats.values) {
      final state = _stateOf(chat.id!);
      final pausedAt = state.pausedAt;
      // A relaunch records no pause (§8.6).
      if (pausedAt == null || state.relaunching) continue;
      // Nor does one at rest that Pause all or a restart took (S783).
      if (!(_moves.recordOf(chat.id!)?.tellsPause ?? true)) continue;
      final kept =
          _pauses[chat.id]?.any((p) => p.pausedAt.isAtSameMomentAs(pausedAt)) ??
          false;
      if (kept) continue;
      if (await _recordPause(chat.id!, pausedAt) != null) {
        _log('recorded chat ${chat.id}\'s pause, which a write had lost');
      }
    }
  }

  /// Writes the record of chat [chatId]'s pause [at], whose line its thread
  /// shows (§21), with hc's [reason] for one a restart lost; null, logged,
  /// when it couldn't, for the next start to write ([_keepPauseRecords]).
  Future<ChatPause?> _recordPause(
    int chatId,
    DateTime at, {
    String? reason,
  }) async {
    try {
      final pause = await withSession(
        (db) => ChatPause.db.insertRow(
          db,
          ChatPause(chatId: chatId, pausedAt: at.toUtc(), reason: reason),
        ),
      );
      (_pauses[chatId] ??= []).add(pause);
      return pause;
    } on Object catch (error) {
      _log('could not record chat $chatId\'s pause: $error');
      return null;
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

  /// Whether chat [chatId] runs in no project (S353; agents.md, *A team
  /// runs in a project*): in a folder of the chats in no project, under
  /// `~/.ruddr/agents/no_project` ([RuddrFolder.inNoProject]).
  bool inNoProject(int chatId) => switch (_chats[chatId]?.cwd) {
    final cwd? => folderInNoProject(cwd),
    null => false,
  };

  /// Whether [folder], a leading `~` naming the server's home, is a folder
  /// of the chats in no project (S353; [RuddrFolder.inNoProject]).
  bool folderInNoProject(String folder) => switch (home) {
    final home? => RuddrFolder.inNoProject(home, _folderOf(folder)),
    null => false,
  };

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
    final state = _stateOf(chatId);
    if (chat.coordinatorChatId == null) {
      throw refusal(
        AgentErrorKind.invalid,
        'chat $chatId is a chat of its own already',
        says: 'This chat is on its own already.',
      );
    }
    final projectId = await _projectFor(chat.cwd, null);
    // Ended, it can't resume: paused on the session it ran last, it does,
    // as its own (§21), as a chat gone from hc does, with what it ran on
    // last (S48).
    final session = state.endedAt == null
        ? null
        : await _newestSession(chatId) ?? chat.sessionId;
    final ended = session != null;
    if (ended) await _keepChoices(chatId);
    Chat detached(Chat chat) => chat.copyWith(
      coordinatorChatId: null,
      memberName: null,
      projectId: projectId,
      sessionId: ended ? session : chat.sessionId,
    );
    await withSession(
      (db) => Chat.db.updateRow(
        db,
        detached(chat),
        columns: (t) => [
          t.coordinatorChatId,
          t.memberName,
          t.projectId,
          if (ended) t.sessionId,
        ],
      ),
    );
    _chats[chatId] = detached(_chats[chatId]!);
    // Its record pauses on that session (S156, Detach).
    final paused =
        ended && await _moves.ask(chatId, const m.Detach()) is m.Moved;
    final now = _chats[chatId]!;
    _log(
      'chat $chatId left chat ${chat.coordinatorChatId}\'s team: '
      'a chat of its own${paused ? ', paused' : ''}',
    );
    _announce(now);
    return now;
  }

  // The machine (S168): each chat's record, the one writer of its state.

  /// Each chat's record, moved by its machine one move at a time (S168):
  /// the one writer of its state, which readers read through its
  /// projection (AgentMachine.rowOf), and of its log.
  late final _moves = AgentMoves(
    now: _now,
    world: _worldOf,
    store: _storeMove,
    storeTogether: _storeTogether,
    run: (chatId, effect) => unawaited(_runLogged(chatId, effect)),
    log: _log,
  )..moved.listen(_toldMoved);

  /// How long the machine's waits are: the server's own, and the pauses'
  /// ([pausesWait]).
  late var _waits = m.AgentWaits(
    noStatus: startLimit,
    noTerminal: startLimit,
    notSeen: compactionLimit,
  );

  /// Sets how long a record's pause waits for its agent's [session] (§21;
  /// Pauses). Its compaction waits as every compaction does.
  void pausesWait({required Duration session}) {
    _waits = m.AgentWaits(
      noStatus: startLimit,
      noTerminal: startLimit,
      noSession: session,
      notSeen: compactionLimit,
    );
  }

  /// [move]'s refusal by chat [chatId]'s record as it stands now, asking
  /// nothing; null when it would take it, or has no record.
  m.Refused? refusalOf(int chatId, m.AgentMove move) {
    final record = _moves.recordOf(chatId);
    if (record == null) return null;
    if (_moves.isUnread(chatId)) return AgentMoves.needsNewer;
    return switch (m.AgentMachine.ask(record, move, _worldOf(chatId, _now()))) {
      final m.Refused refused => refused,
      _ => null,
    };
  }

  /// Whether a rename holds a project now (S129; ruling 4): nothing starts
  /// a process in its folders but the rename's own moves. None without it.
  bool Function(int projectId)? renaming;

  /// Ends what else of the server runs terminals in hc, as the server
  /// stops (S223: the machine's reads with no message): [close] starts it,
  /// and awaits it before it stops hc's connection, which they share, so
  /// each of those terminals is removed while hc still answers. Nothing
  /// without it.
  Future<void> Function()? beforeHcStops;

  /// Whether chat `chatId`'s pause compacts its agent first, its context
  /// over the idle rule's threshold (§21, step 2): the compactor's, set
  /// once it's made. None compacts without it.
  bool Function(int chatId)? pauseCompacts;

  /// Whether chat `chatId`'s context is over the idle rule's threshold and
  /// its agent's last turn more than an hour ago (S708), so it compacts as
  /// it's brought back: the compactor's, set once it's made. None compacts
  /// without it.
  bool Function(int chatId)? comesBackLarge;

  /// Returns once the step chat `chatId`'s agent is on is over (S699), at
  /// once for one on none, or once `waits` says its pause no longer waits
  /// for it: the pauses' (PauseSteps), set once they're made. Every step is
  /// over at once without it.
  Future<void> Function(int chatId, {required bool Function() waits})?
  untilStepOver;

  /// Whether chat `chatId`'s agent's turn can be stopped for it to compact
  /// (S708), its message kept in its session: told once it can, its first
  /// step over, or once `waits` says its pause no longer waits for that, of
  /// where it is then. The pauses' (PauseSteps), as [untilStepOver]. Every
  /// turn can at once without it.
  Future<bool> Function(int chatId, {required bool Function() waits})?
  untilCuttable;

  /// Whether chat `chatId`'s session has had a turn, as its transcripts
  /// tell (S85): the list's, set once it's made. None has without it.
  bool Function(int chatId)? hadTurn;

  /// Whether work waits for chat `chatId`'s agent beside what's held for it
  /// (S783; [m.AgentWorld.workWaits]), as what it's owed tells
  /// (DecisionService): none while nothing tells.
  bool Function(int chatId)? workWaits;

  /// What you wrote the chats' agents beside your messages, which goes in with
  /// them in the order you wrote it all (S967; DecisionService): none while
  /// nothing tells.
  YoursOwed? yoursOwed;

  /// Whether chat `chatId`'s transcripts were read, so [hadTurn] tells:
  /// the list's, set once it's made. All are without it.
  bool Function(int chatId)? turnsRead;

  /// The room each agent's subscriptions have (S219, S221, S319;
  /// SubscriptionRooms), the machine's: Ruddr types nothing of its own into
  /// a chat whose process runs on one with no room, and a pick of one
  /// with no week left is refused. None is out, and every pick is taken,
  /// without it.
  SubscriptionRooms? rooms;

  /// The room of [kind]'s subscriptions, Main's alone for an agent that
  /// takes none (S640); null without [rooms].
  SubscriptionRoom? _roomOf(AgentKind kind) => rooms?.of(kind);

  /// The subscription chat [chatId]'s process runs on (S219): as its live
  /// terminal was launched, by its `ruddr.subscription` label, Main's for
  /// none, a removed one's included; with no live terminal, the one its
  /// row names, as its next launch takes it.
  int? subscriptionRunning(int chatId) {
    final live = _moves.recordOf(chatId)?.liveTerminal;
    if (live != null) {
      if (gateway.terminals[live.address] case final terminal?) {
        return int.tryParse(
          terminal.labels[LaunchRecipe.subscriptionLabel] ?? '',
        );
      }
    }
    return _chats[chatId]?.subscriptionId;
  }

  /// The login file chat [chatId]'s process signs in with, and the name of
  /// the subscription it is (S319): that of the one it runs on
  /// ([subscriptionRunning]), for an agent whose subscriptions are login
  /// files (AgentProgram.credentialIsFile), as Grok's. Null on Main, its
  /// agent's own login, and for an agent whose subscriptions are tokens,
  /// whose login is its vendor's.
  ({String name, String file})? loginFileOf(int chatId) {
    final chat = _chats[chatId];
    if (chat == null ||
        !(programOf(chat.agentKind)?.credentialIsFile ?? false)) {
      return null;
    }
    return switch (subscriptions?.ofAgent(
      chat.agentKind,
      subscriptionRunning(chatId),
    )) {
      AgentSubscription(:final name, loginFile: final file?) => (
        name: name,
        file: file,
      ),
      _ => null,
    };
  }

  /// Whether chat [chatId]'s process runs on a subscription with no room
  /// now (S219), its model's own week's included (S500).
  bool _subscriptionOut(int chatId) {
    final chat = _chats[chatId];
    final room = chat == null ? null : _roomOf(chat.agentKind);
    if (room == null ||
        chat == null ||
        !LaunchRecipe.takesCredential(chat.agentKind)) {
      return false;
    }
    return !room
        .roomOf(subscriptionRunning(chatId), model: ownWeekOf(chatId))
        .hasRoom;
  }

  /// The name chat [chatId]'s model's own week goes by, where its account
  /// gives one, as Fable's (S500; subscriptions.md, *A model's own week
  /// counts for that model's chats*): models.yaml's name for its model
  /// ([_ownWeekOf]); null for none.
  String? ownWeekOf(int chatId) => switch (_chats[chatId]) {
    final chat? => _ownWeekOf(chat.agentKind, chat.model),
    null => null,
  };

  /// The name [kind]'s [model], by its id or its name, has its own week
  /// go by (S500; the coordinator's answer to S500's question 1):
  /// models.yaml's name for it ([ModelLists.mainNameOf]), as Fable for
  /// `claude-fable-5-2`; null for a model models.yaml names none of, for
  /// none, and without the lists.
  String? _ownWeekOf(AgentKind kind, String? model) =>
      model == null ? null : models?.mainNameOf(kind, model);

  /// Tells each live chat of an agent that takes a subscription that room
  /// changed (S219): what Ruddr held for room, a compaction or a pick,
  /// looks again.
  void roomChanged() {
    for (final chat in _chats.values) {
      final chatId = chat.id!;
      if (!LaunchRecipe.takesCredential(chat.agentKind) ||
          _moves.recordOf(chatId)?.liveTerminal == null) {
        continue;
      }
      _report(chatId, const m.RoomChanged());
    }
  }

  /// Tells chat [chatId]'s record that its usage limit's question showed
  /// as a `/compact` of Ruddr's went in (S219): it's owed again, or goes,
  /// where its idle hour alone asked it (S782).
  Future<void> limitMet(int chatId) =>
      _moves.ask(chatId, const m.LimitMet()).then((_) {});

  /// Chat [chatId]'s transcript was read up to hc's error on its live
  /// terminal, and told no failure Ruddr resumes (S219): the error stands
  /// as a stop.
  void errorRead(int chatId) =>
      tellTurn(chatId, (terminal) => m.ErrorRead(terminal));

  /// The chats whose screen shows their agent's usage limit's question
  /// as hc says it's blocked on its own (S219), as each is seen.
  Stream<int> get limitMenus => _limitMenus.stream;
  final _limitMenus = TellsInOrder<int>();

  /// The terminals whose block is being looked at now.
  final _lookingAt = <String>{};

  /// How many times a block's screen is read for a limit's question, and
  /// how far apart, before the block is a stop (S219).
  final int blockReads;
  final Duration blockReadEvery;

  /// Looks at chat [chatId]'s live terminal's screen as hc says it's
  /// blocked on its own, for its agent's usage limit's question (S219):
  /// shown, it's the limit's, told on [limitMenus], and no stop; not shown
  /// by [blockReads] reads, the block is a stop.
  void _lookAtBlock(int chatId, m.AgentRecord after) {
    final live = after.liveTerminal;
    final question = limitQuestionOf(after.kind);
    if (live == null ||
        live.blockedAt == null ||
        live.blockLooked ||
        _closed ||
        !_lookingAt.add(live.address)) {
      return;
    }
    if (question == null) {
      _lookingAt.remove(live.address);
      _report(chatId, m.BlockLooked(live.address));
      return;
    }
    unawaited(() async {
      try {
        for (var read = 0; read < blockReads && !_closed; read++) {
          if (read > 0) await Future<void>.delayed(blockReadEvery);
          final now = _moves.recordOf(chatId)?.liveTerminal;
          if (now?.address != live.address || now?.blockedAt == null) return;
          String? text;
          try {
            text = (await gateway.read(live.address)).text;
          } on Object catch (error) {
            _log('could not read chat $chatId\'s screen on its block: $error');
          }
          if (text != null && question.asksOn(text)) {
            if (!_limitMenus.isClosed) _limitMenus.add(chatId);
            return;
          }
        }
        if (!_closed) _report(chatId, m.BlockLooked(live.address));
      } finally {
        _lookingAt.remove(live.address);
      }
    }());
  }

  /// The terminals whose trust question Ruddr looks for, or answered
  /// (S612): each once.
  final _trustLooked = <String>{};

  /// Has [terminal]'s agent's trust question answered ([_answerTrust]) as
  /// hc says it's blocked on a permission, whatever its chat's record knows
  /// of it: an agent asks before its session starts, so one a session comes
  /// in with asks while the record still waits for it to load, and one
  /// asking as the server starts, or as hc comes back, is in hc's snapshot
  /// alone.
  void _lookAtTrust(HcTerminal terminal) {
    if (!terminal.live) return;
    if (terminal.status case HcStatus(state: 'blocked', kind: 'permission')) {
      if (chatIdOf(terminal) case final chatId?) {
        unawaited(_answerTrust(chatId, terminal.address));
      }
    }
  }

  /// Answers chat [chatId]'s agent's trust question Yes, for its session, in
  /// its terminal [address], blocked on a permission, where its folder is
  /// one it's left to ask in ([asksTrust]): you asked for the chat there, or
  /// brought its session in. Once for each terminal, by a read of its screen
  /// just before the keys, of [blockReads] of them while it draws the
  /// question. One that takes no answer shows as its own dialog, on Allow?'s
  /// card ([dialogFrom]).
  Future<void> _answerTrust(int chatId, String address) async {
    final chat = _chats[chatId];
    final question = chat == null ? null : trustQuestionOf(chat.agentKind);
    if (chat == null || question == null || !_trustLooked.add(address)) return;
    try {
      if (!(await asksTrust?.call(chat.cwd, chat.agentKind) ?? false)) return;
      for (var read = 0; read < blockReads && !_closed; read++) {
        if (read > 0) await Future<void>.delayed(blockReadEvery);
        final screen = (await gateway.read(address)).text;
        if (question.yesOn(screen) case final keys?) {
          await gateway.keys(address, keys);
          _log(
            'answered chat $chatId\'s trust question Yes, for its session: it '
            'was started in ${chat.cwd}',
          );
          return;
        }
      }
    } on Object catch (error) {
      _log('could not answer chat $chatId\'s trust question: $error');
    }
  }

  /// The keys that answer the question [agentId]'s own [screen] asks
  /// (AgentProgram.ownAnswer; [AgentPanels.answerOn]); null for none Ruddr has
  /// the answer to. Its goal goes on where its `/goal resume` is what's going
  /// in ([_resumesGoal]), whose place that answer takes; and one is replaced by
  /// a goal Ruddr typed ([_goalTyped]), never by one you set in its terminal.
  List<String>? _ownAnswer(String agentId, String screen) {
    final view = _views[agentId];
    if (view == null) return null;
    final resumes = _resumesAt.containsKey(agentId);
    final keys = programOf(view.kind)?.ownAnswer(
      screen,
      resumesGoal: resumes,
      setsGoal: _goalTyped(view.chatId),
    );
    if (keys != null && resumes) _resumesAt[agentId] = true;
    return keys;
  }

  /// Whether a goal Ruddr typed into chat [chatId]'s agent, this server or the
  /// one before it, has no line of its own yet (S534).
  bool _goalTyped(int chatId) {
    final words = _programOf(chatId)?.goalWords ?? const <String>{};
    return _moves.recordOf(chatId)?.asks.any((ask) {
          if (!ask.open || !ask.isTurn || ask.takenAt != null) return false;
          final text = _heldAs(chatId, ask) ?? _typedBy(chatId, ask)?.text;
          return text != null &&
              typedGoalOf(text, ownWords: words)?.line.loop == false;
        }) ??
        false;
  }

  /// The terminals a `/goal resume` of Ruddr's is going into ([_resumesGoal]),
  /// each with whether its agent's own question took it.
  final _resumesAt = <String, bool>{};

  /// The terminals whose agent was looked at for a question of its goal's as
  /// it first came to rest here (S534; [_lookAtGoal]): each once.
  final _goalLooked = <String>{};

  /// Looks at [terminal]'s agent for a question of its goal's (S534;
  /// [AgentPanels.expect]) as hc first tells it at rest, its session in, before
  /// anything goes into it: one that just resumed a session whose goal stands
  /// paused may be about to ask. [asStarting], as this server first hears of
  /// it, whatever it does: one asked while the server before this one ran asks
  /// still.
  void _lookAtGoal(HcTerminal terminal, {bool asStarting = false}) {
    final chatId = chatIdOf(terminal);
    if (chatId == null || !terminal.live || _isLoading(terminal)) return;
    final rests = turnEnded(
      AgentState.fromJson(terminal.word?.state ?? 'unknown'),
    );
    final first = rests && _goalLooked.add(terminal.address);
    if (!first && !asStarting) return;
    final goal = _goalHeldNow(chatId);
    if (goal == null) return;
    final rested = statusSince(terminal);
    if (first &&
        (_programOf(chatId)?.asksOnResume(goal.state!) ?? false) &&
        !(asStarting &&
            rested != null &&
            _now().difference(rested) > _panels.drawnWithin)) {
      // The goal its try puts back going is its question's to take
      // ([_resumesGoal]).
      final tried =
          _moves.recordOf(chatId)?.openMove?.kind == m.MoveKind.tryAgain &&
          _goalPastLimit(chatId);
      _panels.expect(terminal.address, looks: !tried);
      return;
    }
    unawaited(
      _panels
          .look(terminal.address)
          .then<void>(
            (_) {},
            onError: (Object error) {
              _log('could not look at ${terminal.address}: $error');
            },
          ),
    );
  }

  /// The goal of chat [chatId]'s session that isn't over, as its agent's own
  /// store holds it now (S534; AgentProgram.goalHeldIn); null for none, and
  /// for an agent with no such store.
  GoalStands? _goalHeldNow(int chatId) {
    final chat = _chats[chatId];
    final home = homes[chat?.agentKind];
    final session = chat?.sessionId;
    if (home == null || session == null) return null;
    final held = programOf(chat!.agentKind)?.goalHeldIn(home, session);
    return held?.state == null ? null : held;
  }

  /// When the goal of each of [chatIds]' sessions that isn't over last changed
  /// in its agent's own store, by its chat, as that store holds it now (S534;
  /// ChatGoals); none for a chat [_goalHeldNow] has none of. One read for all
  /// the chats of a store, made by [aside], off the server's loop (S868).
  Future<Map<int, DateTime>> goalsHeldAt(
    Iterable<int> chatIds, {
    ReadAside aside = readOnLoop,
  }) async {
    final chatsOf = <(AgentProgram, String), Map<String, int>>{};
    for (final chatId in chatIds) {
      final chat = _chats[chatId];
      final session = chat?.sessionId;
      if (chat == null || session == null) continue;
      final program = programOf(chat.agentKind);
      final home = homes[chat.agentKind];
      if (program == null || home == null) continue;
      (chatsOf[(program, home)] ??= {})[session] = chatId;
    }
    final held = <int, DateTime>{};
    for (final MapEntry(key: (program, home), value: chats)
        in chatsOf.entries) {
      final heldAt = await _goalsAside(aside, program, home, [...chats.keys]);
      for (final MapEntry(key: session, value: at) in heldAt.entries) {
        held[chats[session]!] = at;
      }
    }
    return held;
  }

  /// [AgentProgram.goalsHeldAt], made by [aside]: a function of its own, so
  /// that nothing but what it reads with goes there.
  static Future<Map<String, DateTime>> _goalsAside(
    ReadAside aside,
    AgentProgram program,
    String home,
    List<String> sessions,
  ) => aside(() => program.goalsHeldAt(home, sessions));

  /// Whether its account's limit stopped the goal of chat [chatId]'s session,
  /// and that limit is over, or its chat moved to an account with room (S534):
  /// nobody paused it, so it goes on as its chat does.
  bool _goalPastLimit(int chatId) =>
      (_goalHeldNow(chatId)?.outOfUsage ?? false) && !_subscriptionOut(chatId);

  /// The transcripts chat [chatId]'s agent wrote in the process it runs in
  /// now, by path, in the order it was on them, as its sessions' labels name
  /// them ([transcriptsIn]); none with no agent that runs.
  List<String> transcriptsOn(int chatId) =>
      switch (_moves.recordOf(chatId)?.liveTerminal) {
        final live? => transcriptsIn(
          gateway.terminals[live.address]?.labels ?? const {},
        ),
        null => const [],
      };

  /// Whether coordinator [lead]'s pause takes its team now (§21): it pauses
  /// itself, or, stopped at its own step, a member does for it still (S699),
  /// whose last words would else wake it, or one of the team stopped before.
  bool _teamPausing(int lead) =>
      _moves.recordOf(lead)?.stand is m.Pausing ||
      _chats.values.any(
        (member) =>
            member.coordinatorChatId == lead &&
            _moves.recordOf(member.id!)?.openPause?.cause == m.PauseCause.team,
      );

  /// What the rules of chat [chatId]'s record read besides it, at [now].
  m.AgentWorld _worldOf(int chatId, DateTime now) =>
      _WorldNow(this, chatId, now);

  /// Each agent's own settings, by its kind, read only (S98, §22): the
  /// auto-compact windows Claude's save for its models among them (S596;
  /// WindowSettings), which each running chat's record types into its
  /// session at its rest once they're another than its session's
  /// ([windowsChanged]). Set where the server reads them; with none, no
  /// window is typed.
  Map<AgentKind, AgentSettings> settings = const {};

  /// [chat]'s agent's settings, where they save auto-compact windows that
  /// its running session takes only by its own command (S596;
  /// AgentProgram.windowCommand): Claude's; null for any other.
  WindowSettings? _windowSettingsOf(Chat chat) =>
      switch (settings[chat.agentKind]) {
        final WindowSettings saved
            when programOf(chat.agentKind)?.windowCommand('auto') != null =>
          saved,
        _ => null,
      };

  /// The model [chat]'s session runs on, by its id, as its row keeps it
  /// (S85), else its agent's default as its settings name it (S98): the
  /// one its saved window is for (S596).
  String? _windowModelOf(Chat chat) => switch (chat.model) {
    final model? => _modelId(chat.agentKind, model),
    null => settings[chat.agentKind]?.model,
  };

  /// Tells each live chat of [kind] that the auto-compact windows its
  /// settings save may be others now (S596; m.WindowChanged), as they were
  /// written: each one's record types the window for the model it runs on
  /// at its rest, where it's another than its session's.
  void windowsChanged(AgentKind kind) {
    for (final chat in _chats.values) {
      final chatId = chat.id!;
      if (chat.agentKind != kind ||
          _moves.recordOf(chatId)?.liveTerminal == null) {
        continue;
      }
      _report(chatId, const m.WindowChanged());
    }
  }

  /// Tells chat [chatId]'s record the auto-compact window, in [tokens],
  /// its live session runs with now for the model it runs on, as its own
  /// command's output in its transcript tells it, written at [at] (S596;
  /// m.WindowRead): one written before its live terminal started is an
  /// earlier process's, and tells nothing.
  void windowRead(int chatId, int tokens, {DateTime? at}) {
    final live = _moves.recordOf(chatId)?.liveTerminal;
    if (live == null) return;
    final started = gateway.terminals[live.address]?.createdMs ?? 0;
    if (at != null && started > 0 && at.millisecondsSinceEpoch < started) {
      return;
    }
    _report(chatId, m.WindowRead(live.address, tokens));
  }

  /// The model chat [chatId]'s session runs on, by its id, as its row
  /// keeps it (S85), else its agent's default as its settings name it: the
  /// one its auto-compact window is for (S596); null for neither, or no
  /// such chat.
  String? windowModelOf(int chatId) => switch (_chats[chatId]) {
    final chat? => _windowModelOf(chat),
    null => null,
  };

  /// The auto-compact window, in tokens, chat [chatId]'s live session
  /// runs with for [model], by its id, as its record keeps it (S596;
  /// TerminalRec.windows): the one its settings saved as it started, or
  /// its command set since, its agent's own default as the tokens it stands
  /// for on [model]; null with no live session, or none known.
  int? sessionWindowOf(int chatId, String? model) {
    final windows = _moves.recordOf(chatId)?.liveTerminal?.windows;
    if (windows == null) return null;
    final chat = _chats[chatId];
    return windows.of(model) ??
        (chat == null ? null : _windowSettingsOf(chat)?.autoOf(model));
  }

  /// Whether Pause all stands (S696; §21; [m.AgentWorld.allPaused]): from
  /// its pull until the last agent it holds is let go, or Resume all is
  /// pulled. It's the chats' records', so a restart finds it as it stood.
  bool get pauseAllStands => _standsBeside(null);

  /// [pauseAllStands], by what holds any chat but [chatId].
  bool _standsBeside(int? chatId) =>
      _pulled ??
      _moves.records.entries.any(
        (it) => it.key != chatId && inPauseAll(it.value),
      );

  /// Whether Pause all holds the chat of [record], paused or pausing for it,
  /// as its row says.
  static bool inPauseAll(m.AgentRecord? record) =>
      record != null &&
      !record.deleted &&
      m.AgentMachine.rowOf(record).inPauseAll;

  /// Pause all's pull under way, true, or Resume all's, false, the newest,
  /// which stands though some records are still to hear it; null for none.
  bool? _pulled;
  var _pullsOfAll = 0;

  /// Pause all's latest pull, by its count since this server started (S776;
  /// [m.AgentWorld.pull]): what brings an agent back some time after it was
  /// asked carries the one it answers, and a later pull overtakes it.
  int get pullOfAll => _pullOfAll;
  var _pullOfAll = 0;

  /// The pull that what Ruddr asks of a chat, from its record as it reads
  /// it now, answers (S776): while a pull is under way, the one before it,
  /// as that record may be still to hear the newest.
  int get _pullRead => _pulled ?? false ? _pullOfAll - 1 : _pullOfAll;

  /// Whether a move of chat [chatId]'s record is under way, which
  /// [recordOf] doesn't tell yet (S776): what it brings may go on.
  bool isMoving(int chatId) => _moves.isMoving(chatId);

  /// Runs [pull], Pause all's when it [holds], else Resume all's, which
  /// every way an agent gets to run reads from here on ([pauseAllStands]).
  Future<T> pullingAll<T>(
    Future<T> Function() pull, {
    required bool holds,
  }) async {
    final mine = ++_pullsOfAll;
    if (holds) _pullOfAll++;
    _pulled = holds;
    try {
      return await pull();
    } finally {
      if (mine == _pullsOfAll) _pulled = null;
    }
  }

  /// Whether Pause all holds a chat, each time that moves: true as it holds
  /// the first, a start's look at the records included, false as the last
  /// is let go. One that listens while it holds is told so first.
  Stream<bool> get pauseAllMoves => Stream.multi((listener) {
    if (_heldAny) listener.add(true);
    final moves = _pauseAllMoves.stream.listen(
      listener.addSync,
      onDone: listener.closeSync,
    );
    listener.onCancel = moves.cancel;
  });
  final _pauseAllMoves = TellsInOrder<bool>();
  var _heldAny = false;

  void _readPauseAll() {
    final holds = _moves.records.values.any(inPauseAll);
    if (holds == _heldAny || _pauseAllMoves.isClosed) return;
    _heldAny = holds;
    _pauseAllMoves.add(holds);
  }

  /// Whether Pause all holds chat [chatId], paused for it (S696).
  bool heldByAll(int chatId) => switch (_moves.recordOf(chatId)) {
    final record? => record.stand is m.Paused && record.heldByAll,
    null => false,
  };

  /// Whether [chat]'s compaction switch is on (SPEC §22,
  /// compaction-path/p3 A): its own, else its agent's default, on for
  /// Claude, as its row says it (ChatList; AgentProgram.compactsWhenIdle).
  static bool compactsOn(Chat chat) =>
      chat.autoCompact ??
      (programOf(chat.agentKind)?.compactsWhenIdle ?? false);

  /// Chat [chatId]'s record as it stands, or null for none.
  m.AgentRecord? recordOf(int chatId) => _moves.recordOf(chatId);

  /// Whether chat [chatId]'s agent rests, as its record has it, with [besides]
  /// what may still run of what it started (S896; [m.AgentRecord.rests]); false
  /// with no record.
  bool rests(
    int chatId,
    m.StillRuns besides, {
    bool held = false,
    bool failed = false,
  }) => recordOf(chatId)?.rests(besides, held: held, failed: failed) ?? false;

  /// Whether what Ruddr has for chat [chatId]'s agent by itself goes in now
  /// ([m.AgentRecord.takesRuddrsOwn]); false with no record.
  bool takesRuddrsOwn(int chatId) => recordOf(chatId)?.takesRuddrsOwn ?? false;

  /// Whether chat [chatId]'s agent is at rest with no process (S783;
  /// [m.AgentRecord.asleep]).
  bool asleep(int chatId) => _moves.recordOf(chatId)?.asleep ?? false;

  /// Whether Resume all has nothing to bring back of chat [chatId]'s agent,
  /// which Pause all took at rest, no work waiting for it (S783).
  bool restsOn(int chatId) => switch (_moves.recordOf(chatId)) {
    final record? => record.nothingToResume(
      workWaits: workWaits?.call(chatId) ?? false,
    ),
    null => false,
  };

  /// Starts chat [chatId]'s agent for work that came for it, when it's at
  /// rest with no process (S783); while Pause all stands it's held for it.
  void startsForWork(int chatId) {
    if (asleep(chatId)) _resumeLogged(chatId, why: m.ResumeCause.work);
  }

  /// Chat [chatId]'s record once it took every move asked of it by now
  /// (S422), or null for none: what hc, its transcripts and its asks told
  /// it, each stored before the next, as one reading it after what they
  /// told reads it. [recordOf] may not have them yet: hc takes a
  /// `/compact`, and its line comes, as its record still stores the
  /// handoff before it.
  Future<m.AgentRecord?> recordHeard(int chatId) async {
    await _moves.idleOf(chatId);
    return _moves.recordOf(chatId);
  }

  /// Chat [chatId]'s state as its record gives it, its projection
  /// ([m.AgentMachine.rowOf]): what a reader reads of it (S169, S170).
  /// Null for none.
  m.AgentColumns? rowOf(int chatId) => switch (_moves.recordOf(chatId)) {
    final record? => m.AgentMachine.rowOf(record),
    null => null,
  };

  /// The hc address chat [chatId]'s row names, as [rowOf] gives it: its
  /// live terminal's, or an ended one's last. Null for none.
  String? addressOf(int chatId) => rowOf(chatId)?.hcAddress;

  /// Chat [chatId]'s state as [rowOf] gives it, and as no record's for a
  /// chat with none: what the service reads of it (S170).
  m.AgentColumns _stateOf(int? chatId) =>
      (chatId == null ? null : rowOf(chatId)) ?? const m.AgentColumns();

  /// Chat [chatId]'s state as the wire carries it, from its record alone,
  /// or null for none.
  m.AgentWire? wireOf(int chatId) => switch (_moves.recordOf(chatId)) {
    final record? => m.AgentMachine.wireOf(record),
    null => null,
  };

  /// Why chat [chatId]'s agent stopped, as its record has it (S213;
  /// [m.AgentMachine.stopOf]); null for one with no record.
  AgentStop? stopOf(int chatId) => stopIdentityOf(chatId)?.kind;

  /// Chat [chatId]'s stop, whole, as its record has it (S213;
  /// [m.AgentMachine.stopIdentityOf]); null for none, or no record.
  m.StopIdentity? stopIdentityOf(int chatId) =>
      switch (_moves.recordOf(chatId)) {
        final record? => m.AgentMachine.stopIdentityOf(record),
        null => null,
      };

  /// Completes once the server's state is whole (S216): the chat rows
  /// read, hc's first snapshot in, and its recovery applied and stored
  /// (S213), so a stop it restores is whole. What acts on the agents as the
  /// server starts waits for it, and so do the rows ([ChatList.ready]):
  /// none acts on views hc hasn't told. It waits for no transcript (S987):
  /// what an agent that hc lost ran on is read behind it, its chat saying
  /// meanwhile what its row kept, and what goes by its model or its effort
  /// waits for that chat's own read ([ranOnRead]). Fails as `unavailable`
  /// once the service closes first, as [loaded] does.
  Future<void> get ready => _ready.future;
  final _ready = Completer<void>()..future.ignore();

  /// Follows [events] with [onEvent] from now on, each given to it once
  /// the server's state is whole ([ready]): what comes before waits, in
  /// order, after what those that await [ready] do first, so what a
  /// restart's recovery tells, its records' moves, the rows and the
  /// transcripts' lines, still reaches what acts on it (S216). A server
  /// that stops first gives none of it: its stop cancels them.
  StreamSubscription<T> followWhole<T>(
    Stream<T> events,
    void Function(T event) onEvent,
  ) {
    final subscription = events.listen(onEvent);
    if (_closed) {
      unawaited(subscription.cancel());
    } else if (!_isWhole) {
      _beforeWhole.add(subscription..pause());
    }
    return subscription;
  }

  /// Whether the server's state is whole ([ready]).
  var _isWhole = false;

  /// What [followWhole] holds until the state is whole.
  final _beforeWhole = <StreamSubscription<Object?>>[];

  /// Makes the server's state whole ([ready]); what [followWhole] held goes
  /// on after what awaits it.
  void _whole() {
    if (_ready.isCompleted) return;
    _ready.complete();
    _isWhole = true;
    // One that holds chats as the server stopped holds still.
    scheduleMicrotask(_readPauseAll);
    scheduleMicrotask(() {
      for (final subscription in _beforeWhole) {
        subscription.resume();
      }
      _beforeWhole.clear();
    });
  }

  /// Every record's move, once it's stored, before its effects run.
  Stream<AgentMovedEvent> get moved => _moves.moved;

  /// Each chat whose agent ended a turn, as the chats' list tells it, a command
  /// it left running or not (S896; [m.AgentRecord.endedTurnSince]).
  Stream<int> get turnsEnded => moved
      .where((event) => event.moved.record.endedTurnSince(event.before))
      .map((event) => event.chatId);

  /// Each chat whose record went, which no move tells ([AgentMoves.gone]).
  Stream<int> get recordsGone => _moves.gone;

  /// Each of hc's snapshots, a start's or hc's coming back while the
  /// server runs, once every record squared with it and stored what it
  /// told (S233): the terminals a restart of hc lost together are all in
  /// their records then, whatever each took to store.
  Stream<void> get resynced => _resynced.stream;

  /// Whether the records are still squaring with one of hc's snapshots
  /// ([resynced]).
  bool get resyncing => _squaring > 0;

  /// Whether hc is away, or stopping (S772): it launches nothing until it's
  /// back, which [resynced] tells. As it stops, it ends its terminals first,
  /// each for [hcStopReason], and refuses every launch asked meanwhile.
  bool get hcAway => _hcStops || !gateway.connected;
  var _hcStops = false;

  /// Asks [move] of chat [chatId]'s record (S168): refused there and
  /// then, or stored, then its effects run. Completes once it's stored or
  /// refused.
  Future<m.Asked> ask(int chatId, m.AgentMove move) => _moves.ask(chatId, move);

  /// Completes with chat [chatId]'s record once [done] holds for it; null
  /// once it has none, or [timeout] passed.
  Future<m.AgentRecord?> until(
    int chatId,
    bool Function(m.AgentRecord record) done, {
    Duration? timeout,
  }) => _moves.until(chatId, done, timeout: timeout);

  /// Asks [move] of chat [chatId]'s record for what it tells, as a report:
  /// a refusal is its own, and changes nothing.
  void _report(int? chatId, m.AgentMove move) {
    if (chatId == null || _moves.recordOf(chatId) == null) return;
    unawaited(
      _moves
          .ask(chatId, move)
          .then<void>(
            (_) {},
            onError: (Object error) {
              _log('chat $chatId\'s ${move.name} wasn\'t kept: $error');
            },
          ),
    );
  }

  /// Asks each of [moves], by chat, what one of hc's snapshots tells of the
  /// agents, as [_report] does: the server's [start]'s, which the list waits
  /// for, all at once, stored in one transaction ([AgentMoves.askTogether];
  /// S713); hc's coming back while the server runs, one by one.
  void _reportEach(Map<int, m.AgentMove> moves, {required bool start}) {
    if (!start) return moves.forEach(_report);
    unawaited(
      _moves
          .askTogether(moves)
          .then<void>(
            (_) {},
            onError: (Object error) {
              _log(
                'chats ${moves.keys.join(', ')}: what hc told of them wasn\'t '
                'kept: $error',
              );
            },
          ),
    );
  }

  /// Asks [move] of chat [chatId]'s record, and throws its refusal as an
  /// [AgentException] of [kind], [what] naming the chat's ask.
  Future<m.Moved> _move(
    int chatId,
    m.AgentMove move, {
    AgentErrorKind? kind,
    void Function(m.Moved moved)? holds,
  }) async {
    switch (await _moves.ask(chatId, move, holds: holds)) {
      case final m.Moved moved:
        return moved;
      case final m.Refused refused:
        throw refusal(
          switch (refused.reason) {
            'no record' => AgentErrorKind.notFound,
            _ => kind ?? _refusalKind(chatId),
          },
          'chat $chatId: ${refused.reason}',
          says: refused.says,
        );
    }
  }

  /// The kind a refusal of chat [chatId]'s move is told as, by where its
  /// record stands: `running` on its way, `stopped` once ended or with no
  /// record, `invalid` otherwise.
  AgentErrorKind _refusalKind(int chatId) =>
      switch (_moves.recordOf(chatId)?.stand) {
        m.Starting() || m.Moving() || m.Pausing() => AgentErrorKind.running,
        m.Ended() || null => AgentErrorKind.stopped,
        _ => AgentErrorKind.invalid,
      };

  /// Throws [move]'s refusal by chat [chatId]'s record as it stands once
  /// what it heard before it is in, as hc's word on its agent that the
  /// fleet shows already, as [_move] would, asking nothing: what's refused
  /// is refused before anything is read for it.
  Future<void> _checkTakes(
    int chatId,
    m.AgentMove move, {
    AgentErrorKind? kind,
    String Function(m.AgentStand stand, String reason)? say,
  }) async {
    await _moves.idleOf(chatId);
    final record = _moves.recordOf(chatId);
    if (record == null) return;
    // It can be deleted, which needs nothing of what its record says (S888).
    final asked = _moves.isUnread(chatId) && move is! m.Delete
        ? AgentMoves.needsNewer
        : m.AgentMachine.ask(record, move, _worldOf(chatId, _now().toUtc()));
    if (asked case m.Refused(
      :final reason,
      :final says,
      kind: m.Refusal.refused,
    )) {
      throw refusal(
        kind ?? _refusalKind(chatId),
        say?.call(record.stand, reason) ?? 'chat $chatId: $reason',
        says: says,
      );
    }
  }

  /// Stores [it], a move of a chat's record from the record as it was last
  /// stored, with its log's rows and what its row takes beside it as it
  /// moves from there, in one transaction, then keeps that in memory and
  /// tells the chat's watchers when its projection moved. Returns whether it
  /// stored it: a report whose store failed is kept in memory alone, its
  /// record unsaved, which its next move stores (S170), all it moved since
  /// with it, and what the failed one took beside it as it was then
  /// ([_owedBesides]).
  Future<bool> _storeMove(MoveToStore it) async {
    final writes = await _writesOf(it);
    if (writes == null) return true;
    var stored = true;
    try {
      await _writeMoves([writes]);
    } on Object catch (error) {
      // A command fails with its write: it never was. A report is what
      // happened, as an end: it moves all the same, in memory, and its
      // record's next move stores it, changed or not, or the next start
      // does, as an end did before its record, with what it took beside
      // it then, as a launch's own.
      if (!m.AgentMachine.reports(it.move)) rethrow;
      stored = false;
      if (writes.besides case final besides?) {
        _owedBesides[it.chatId] = besides;
      }
      final ended =
          it.moved.record.stand is m.Ended && it.before?.stand is! m.Ended;
      _log(
        ended
            ? 'could not mark chat ${it.chatId} ended: $error'
            : 'could not keep chat ${it.chatId}\'s ${it.move.name}: $error',
      );
    }
    _keepMoved(writes);
    return stored;
  }

  /// Stores [moves], several chats', each as [_storeMove] does, in one
  /// transaction (S713): what a restart recovers of its agents, before the
  /// list shows. Returns false, none of it stored or kept, when it couldn't:
  /// each goes by itself then, its own failure its own.
  Future<bool> _storeTogether(List<MoveToStore> moves) async {
    final writes = [
      for (final it in moves) ?await _writesOf(it),
    ];
    try {
      await _writeMoves(writes);
    } on Object catch (error) {
      _log(
        'could not keep ${writes.length} chats\' moves together: $error: each '
        'goes by itself',
      );
      return false;
    }
    writes.forEach(_keepMoved);
    return true;
  }

  /// What storing [it] writes; null for a chat with no row here any more.
  Future<_MoveWrites?> _writesOf(MoveToStore it) async {
    final chatId = it.chatId;
    final chat = _chats[chatId];
    if (chat == null) return null;
    final now = _now().toUtc();
    // What went in with no line that draws it (S752): its words, while the
    // server holds them, for the line it draws once this is stored.
    final unseen = [
      for (final effect in it.moved.effects)
        if (effect case m.WentInUnseen(
          :final send?,
          :final at,
          :final after,
        ))
          (
            sendId: send,
            at: at,
            after: _awaitedPast(it.moved.record, after),
            text: switch (sendOnce.givenOf(send)) {
              final given? when !sendOnce.stopsLoop(send) => _givenTo(
                chatId,
                given,
              ).text,
              _ => null,
            },
          ),
    ];
    return (
      it: it,
      chat: chat,
      besides: _joined(
        _owedBesides[chatId],
        await _besides(chatId, it.before, it.moved.record),
      ),
      // Its compactions' history, as the record moved from what's kept of it
      // (compaction.md, One path): in the same write, so it's never ahead of
      // its record, nor behind a failed one's next store.
      history: compactionLog?.writesOf(
        chatId,
        it.moved.record,
        now,
      ),
      // The stop it begins, turns into another or ends (S747).
      stop: _stops.writeOf(
        chatId,
        before: it.before,
        after: it.moved.record,
        at: now,
        startLimit: startLimit,
      ),
      // What it proved of the app's sends (S307): handed to the lane before
      // hc types it, or typed by its own line, in the same write.
      sends: _withHeldGone(
        chatId,
        it.moved.effects,
        SendOnce.writesOf(
          handed: switch (it.move) {
            m.Sending(:final send) => send,
            _ => null,
          },
          typed: [
            for (final effect in it.moved.effects)
              if (effect case m.SendTyped(:final send, :final line))
                (sendId: send, item: line),
            for (final it in unseen)
              if (it.text == null)
                (sendId: it.sendId, item: SendOnce.unseenItem(it.sendId)),
          ],
          chatId: chatId,
          unseen: [
            for (final (:sendId, :at, :text, :after) in unseen)
              if (text != null)
                _unseenDue[sendId] = (
                  sendId: sendId,
                  at: at,
                  text: text,
                  after: after,
                ),
          ],
          lineless: {
            for (final effect in it.moved.effects)
              if (effect case m.Lineless(:final send)) send,
          },
        ),
      ),
    );
  }

  /// [writes], and the row of each held message that [effects], a move's of chat
  /// [chatId]'s record, show its agent took (S857; [m.WentIn]): it goes in the
  /// write that keeps its proof, one the app sent with its id typed by that line
  /// (S307), so a server killed after it finds no row whose line is told already.
  /// One that waits again stays ([_heldRow]).
  Future<void> Function(Session db, Transaction? tx)? _withHeldGone(
    int chatId,
    List<m.AgentEffect> effects,
    Future<void> Function(Session db, Transaction? tx)? writes,
  ) {
    final waiting = {
      for (final it in _held[chatId] ?? const <HeldMessage>[])
        if (it.state == HeldState.waiting) it.id,
    };
    final lines = {
      for (final effect in effects)
        if (effect case m.WentIn(
          queued: false,
          held: final held?,
          :final line,
        ) when !waiting.contains(held))
          held: line,
    };
    if (lines.isEmpty) return writes;
    return (db, tx) async {
      await writes?.call(db, tx);
      final gone = await HeldMessage.db.deleteWhere(
        db,
        where: (t) => t.id.inSet({...lines.keys}),
        transaction: tx,
      );
      await SendOnce.writesOf(
        typed: [
          for (final row in gone)
            if (row.sendId case final sendId?)
              (sendId: sendId, item: lines[row.id]!),
        ],
      )?.call(db, tx);
    };
  }

  /// Writes [moves] in one transaction, then keeps in memory what no write
  /// owes any more.
  Future<void> _writeMoves(List<_MoveWrites> moves) async {
    // The rows it writes, each as memory holds it as the write goes, as what
    // it runs on is written (_writeRunsOn): never older than one written
    // meanwhile.
    final wrote = <int, Chat>{};
    RecordWrite write(_MoveWrites writes) {
      final (:it, :chat, :besides, history: _, stop: _, :sends) = writes;
      final now = wrote[it.chatId] = _chats[it.chatId] ?? chat;
      return (
        chat: besides?.row(now) ?? now,
        record: it.moved.record,
        logs: it.moved.logs,
        also: besides?.columns,
        sends: sends,
      );
    }

    final owed = [for (final writes in moves) ?writes.history];
    var histories = const <CompactionWrites>[];
    final stopped = [for (final writes in moves) ?writes.stop];
    var stops = const <StopWrite>[];
    // None for moves that write their rows alone, as most do: those go in
    // one statement (S811).
    Future<void> Function(Transaction tx)? history(Session db) =>
        owed.isEmpty && stopped.isEmpty
        ? null
        : (tx) async {
            histories = await CompactionLog.write(db, tx, owed);
            stops = await ChatStops.write(db, tx, stopped);
          };
    // One by itself gives its row back, not a list of one: by it the tests
    // that hold a chat's store tell it from the other writes.
    if (moves case [final one]) {
      await withSession(
        (db) => _rows.store(db, write(one), history: history(db)),
      );
    } else {
      await withSession(
        (db) => _rows.storeAll(
          db,
          [for (final each in moves) write(each)],
          history: history(db),
        ),
      );
    }
    for (final (:it, chat: _, :besides, history: _, stop: _, sends: _)
        in moves) {
      final chatId = it.chatId;
      _owedBesides.remove(chatId);
      // Its launches' own are in: none is written again; nor its session.
      besides?.launches.forEach(_launchRows.remove);
      if ((besides?.session ?? false) &&
          wrote[chatId]!.sessionId == _chats[chatId]?.sessionId) {
        _sessionOwed.remove(chatId);
      }
    }
    for (final written in histories) {
      compactionLog!.kept(written);
      // One not seen says so in its thread (compaction-path/p2 A).
      for (final row in written.notSeen) {
        if (!_liveLines.isClosed) {
          _liveLines.add((
            chatId: written.chatId,
            line: CompactionLog.notSeenLine(row),
          ));
        }
      }
    }
    for (final written in stops) {
      _stops.keep(written);
      // Over, its line takes its card's place.
      if (written.line case final line? when !_liveLines.isClosed) {
        _liveLines.add((chatId: written.row.chatId, line: line));
      }
    }
  }

  /// Keeps in memory what [writes] took beside its record, stored or not,
  /// and owes its chat's watchers its row when its projection moved
  /// ([_owedAnnounce]).
  void _keepMoved(_MoveWrites writes) {
    final (:it, chat: _, :besides, history: _, stop: _, sends: _) = writes;
    final (:chatId, :before, :moved, move: _) = it;
    final now = _chats[chatId];
    if (now == null) return;
    if (besides != null) _chats[chatId] = besides.row(now);
    // A pause under way shows from its request on, before its mark (§21).
    final pausing =
        (before?.stand is m.Pausing) != (moved.record.stand is m.Pausing);
    if (besides != null ||
        pausing ||
        before == null ||
        m.AgentMachine.rowOf(before) != m.AgentMachine.rowOf(moved.record)) {
      _owedAnnounce.add(chatId);
    }
  }

  /// The chats whose rows a stored move changed, told once their records
  /// hold the move ([_toldMoved]).
  final _owedAnnounce = <int>{};

  /// What shows once chat's record holds its move, so what reads it, as
  /// its row's pausing, reads it moved (S168): its row told, then
  /// [_onMoved].
  void _toldMoved(AgentMovedEvent event) {
    final chatId = event.chatId;
    _moveEndsRun(chatId, event.move);
    if (_owedAnnounce.remove(chatId)) {
      if (_chats[chatId] case final chat?) _announce(chat);
    }
    if (event.move case m.Recovered(restart: true)) {
      _settleHanded(chatId, event.moved.record);
      _closeHeldAgain(chatId, event.moved.record);
      // Its tasks as its transcript shows them now, which a launch at its
      // rest waits for (S239), its tail or none.
      unawaited(readBackground(chatId));
    }
    _onMoved(chatId, event.before, event.moved.record);
    if (inPauseAll(event.before) != inPauseAll(event.moved.record)) {
      _readPauseAll();
    }
  }

  /// Logs each turn ask on chat [chatId]'s live terminal that its record
  /// holds typed still once its transcript, read in order up to a turn's
  /// end or failure at [at], told it all it holds before then (S225): the
  /// tail's lines as they come and a start's read back, never a summary's
  /// newest end, which comes before the lines it ends. Asked before that
  /// end, the ask's line isn't among them, nor its place in Claude's queue,
  /// so it holds the chat away from rest: what it was, and the form its
  /// line would read as, tell which proof didn't match. Visibility alone: what
  /// closes it is its agent's look at rest ([_settleUnread]).
  void logUntakenBy(int chatId, DateTime at, {TranscriptPlace? place}) {
    // Once each take told before it is in its record.
    unawaited(
      _moves.idleOf(chatId).then((_) {
        final record = _moves.recordOf(chatId);
        final live = record?.liveTerminal;
        if (record == null || live == null) return;
        _logUntaken(chatId, live, at.toUtc(), place, record);
      }),
    );
  }

  /// Logs each turn ask on [terminal] that chat [chatId]'s [record] holds
  /// typed still, untaken and asked before the end at [place]
  /// ([logUntakenBy]).
  void _logUntaken(
    int chatId,
    m.TerminalRec terminal,
    DateTime at,
    TranscriptPlace? place,
    m.AgentRecord record,
  ) {
    for (final it in record.asks) {
      if (it.terminal == terminal.address &&
          it.isTurn &&
          it.phase == m.AskPhase.typed &&
          it.takenAt == null &&
          !it.waiting &&
          terminal.isPast(it.from, place)) {
        _log(
          'chat $chatId\'s turn ended at ${at.toIso8601String()} with ask '
          '${it.id} typed still, no line of it in its transcript: '
          '${it.what.name}, form ${it.form ?? 'none'}',
        );
      }
    }
  }

  /// What chat [chatId]'s row takes beside its state as its record moves
  /// from [before], as last stored, to [after], in the same write: a
  /// launch's own once its terminal is in ([_launchRows]), kept until it's
  /// stored ([launches]). Its session is its live launch's, written as that
  /// launch names it ([_keepNamed]), never read again at a stop (S218):
  /// one whose own write failed goes in here, as memory holds it, until a
  /// store takes it, as a pause took its session before (S170).
  Future<_Besides?> _besides(
    int chatId,
    m.AgentRecord? before,
    m.AgentRecord after,
  ) async {
    final rows = <Chat Function(Chat)>[];
    final columns = <List<Column> Function(ChatTable)>[];
    final launches = <(int, int)>[];
    for (final launch in after.launches) {
      if (launch.phase != m.LaunchPhase.launched) continue;
      final was = before?.launches
          .where((it) => it.id == launch.id)
          .firstOrNull;
      if (was?.phase == m.LaunchPhase.launched) continue;
      if (_launchRows[(chatId, launch.attempt)] case final own?) {
        rows.add(own.row);
        columns.add(own.columns);
        launches.add((chatId, launch.attempt));
      }
    }
    final session = _sessionOwed.contains(chatId);
    if (session) columns.add((t) => [t.sessionId]);
    if (rows.isEmpty && !session) return null;
    return (
      row: (Chat chat) => rows.fold(chat, (row, each) => each(row)),
      columns: (ChatTable t) => [for (final each in columns) ...each(t)],
      launches: launches,
      session: session,
    );
  }

  /// What each chat's unsaved record owes its row beside it, by chat: what
  /// a report's failed store took beside it, as it read then (S170). Its
  /// next store writes it, under what that one takes itself.
  final _owedBesides = <int, _Besides>{};

  /// [owed], then [now] over it: both rows' changes, [now]'s last, and
  /// their columns, each once, and launches.
  static _Besides? _joined(_Besides? owed, _Besides? now) {
    if (owed == null) return now;
    if (now == null) return owed;
    return (
      row: (Chat chat) => now.row(owed.row(chat)),
      columns: (ChatTable t) =>
          {...owed.columns(t), ...now.columns(t)}.toList(),
      launches: [...owed.launches, ...now.launches],
      session: owed.session || now.session,
    );
  }

  /// What each launch under way writes beside its state once its terminal
  /// is in, by chat and attempt: its model, its role, its hashes.
  final _launchRows =
      <
        (int, int),
        ({
          Chat Function(Chat chat) row,
          List<Column> Function(ChatTable t) columns,
        })
      >{};

  /// What shows of chat [chatId]'s record's move from [before] to [after]
  /// (S168): its pause's line once paused, its end's, its resume's, and
  /// when you wrote in it, once it proves yours went in (S292).
  void _onMoved(int chatId, m.AgentRecord? before, m.AgentRecord after) {
    // What it holds goes to another agent now: before anything reads it.
    if (before != null && before.heldFor != after.heldFor) {
      _writeHeldAgain(chatId);
    }
    // A terminal it took, as its launch's, or its recovery's after a
    // restart, may have named its session already (S218).
    _keepNamed(chatId);
    // Yours whose answer hc lost, once its transcript proves it (S292).
    _proven(chatId, after);
    _listenTo(chatId, after);
    // Typed at its rest, it's looked for if no line of it comes (S752).
    if (after.liveAsks.any(
      (it) =>
          it.isTurn &&
          it.phase == m.AskPhase.typed &&
          (before?.asks.every(
                (was) => was.id != it.id || was.phase != m.AskPhase.typed,
              ) ??
              true),
    )) {
      _settleGoing(chatId);
    }
    // Held before its end leaves, or has wait, all it holds.
    if (before != null) _holdUntaken(chatId, before, after);
    // Its box may be read again: what was left going may settle now.
    if (after.boxMayBeRead && !(before?.boxMayBeRead ?? false)) {
      if (before != null) _restedAt[chatId] = _now();
      _settleGoing(chatId);
    }
    final was = before?.stand;
    final now = after.stand;
    // A block of its own: its screen tells whether it's a limit's (S219).
    _lookAtBlock(chatId, after);
    if (now is m.Paused &&
        (was is! m.Paused ||
            // Yours, of one at rest with no process (S783).
            (before!.asleep && now.cause == m.PauseCause.you))) {
      final pausing = _pausedNow(chatId, after);
      _pausesKept[chatId] = pausing;
      untilReadsOver(pausing);
    }
    if (now is m.Ended && was is! m.Ended) {
      // Its move to another agent failed: what it held goes back to its box
      // first ([_handoverFailedNow]).
      final goesBack = before?.stillMoving != null && after.stillMoving == null;
      unawaited(_endedNow(chatId, leavesHeld: !goesBack));
    }
    // One that couldn't come back stands paused (S770), and what waited for
    // it is left Not sent all the same (S766).
    if (now is m.Paused && _endedForGood(after) && !_endedForGood(before)) {
      untilReadsOver(_leaveNotSent(chatId, 'its agent ended'));
    }
    // Lost as it rested or waited on you, it isn't brought back by itself:
    // what waits for it does, as at the server's start (Pauses.start; S766).
    if (now is m.Paused &&
        was is! m.Paused &&
        _ready.isCompleted &&
        _lostAtRest(after) &&
        !heldByAll(chatId) &&
        wakingHeld(chatId)) {
      _resumeLogged(chatId, why: m.ResumeCause.restart);
    }
    if (_archivedAway(after) && !_archivedAway(before)) {
      untilReadsOver(_leaveNotSent(chatId, 'its chat was archived'));
    }
    if (now is m.Pausing && was is! m.Pausing && after.openPause!.holdsTheirs) {
      _heldWaits(chatId);
    }
    // Its pause called off, its agent never left.
    if (was is m.Pausing &&
        after.openPause == null &&
        after.openMove == null &&
        after.liveTerminal != null) {
      _heldGoesOn(chatId);
    }
    // Its next agent has its first message, or an earlier move is over
    // (S738): its coordinator hears it moved.
    if (before?.stillMoving case final move?
        when after.stillMoving?.id != move.id) {
      if (_chats[chatId]?.coordinatorChatId case final coordinator?
          when handoverOwedTo(coordinator).isNotEmpty) {
        _handoverOwed.add(coordinator);
      }
    }
    // Its coordinator's compaction compacted: what its `/compact` didn't
    // take goes in first, as a note (S165).
    for (final it in after.compactions) {
      if (it.phase != m.CompactionPhase.compacted || it.foci.isEmpty) continue;
      final then = before?.compactions.where((each) => each.id == it.id);
      if (then?.firstOrNull?.phase != m.CompactionPhase.compacted) {
        _focusNote(chatId, it);
      }
    }
    // A member's pause ended: its coordinator's own pause, waiting for its
    // members', looks again (§21).
    if (was is m.Pausing && now is! m.Pausing) {
      if (_chats[chatId]?.coordinatorChatId case final coordinator?
          when _moves.recordOf(coordinator)?.stand is m.Pausing) {
        _report(coordinator, const m.TeamMoved());
      }
    }
    // Ready as its record hears it: hc's word reaches the fleet first, and
    // an agent's first report finds it Starting there (S168). Pausing, it's
    // ready for yours alone, and once that's called off, for the rest it
    // held back too (S685). Once you answered what it asked you, it takes
    // what waited at work too (S916), and so it does what waited behind the
    // last that was held for it, as its record has that gone (S967).
    if ((_readyIn(after) && !_readyIn(before)) ||
        (_readyIn(after, yours: false) && !_readyIn(before, yours: false)) ||
        ((before?.waitsOnYou ?? false) && !after.waitsOnYou) ||
        ((before?.heldNow ?? 0) > 0 && after.heldNow == 0)) {
      _tellReady(chatId);
    }
    // What waited for it by its @ goes in once its record has it at rest:
    // hc's word shows in the fleet before (S168).
    if (_readyNamed(after) && !_readyNamed(before)) _typeWaitingOn(chatId);
    // And so does a command that waits for this one's own rest (S791).
    if (_atRestIn(after) && !_atRestIn(before)) {
      if (_waitingHeld(chatId).firstOrNull case final next?
          when next.state == HeldState.waiting &&
              _isCommandForRest(chatId, next)) {
        _typeHeldOf(chatId);
      }
    }
    // Its live terminal, kept out of the fleet while its launch was sent
    // ([_joinsLater]), joins once its record and row have it, as before.
    if (after.liveTerminal?.address case final address?
        when !_views.containsKey(address)) {
      if (gateway.terminals[address] case final terminal?) _update(terminal);
    }
    // Its next terminal is in: the one before it leaves the fleet, and hc
    // too, whatever its own end came to (S753).
    if (after.liveTerminal?.address case final address?
        when address != before?.liveTerminal?.address) {
      _dropEndedOf(chatId);
      _removeOthersOf(chatId);
    }
    // It brings a session in, its launch's or found after a restart: in once
    // it has loaded it (S693).
    if (after.liveTerminal case final own? when own.loading) {
      if (!(programOf(after.kind)?.labelSaysLoaded ?? false)) {
        unawaited(_watchLoad(chatId, own.address));
      }
    }
    // Its move onto a newer version came back, or was kept failed: its
    // line (S147).
    _versionMoved(chatId, before, after);
    // Back as its move's terminal joins its record, as hc answers its
    // launch (S101, S111: its line then, not at its first report); a try,
    // which launches nothing, once its move is done.
    final move = before?.openMove;
    if (move == null) return;
    // Its try on another subscription is in on its new process, its note
    // to go in next (S204): the switch's line, ahead of it.
    if (move.kind == m.MoveKind.tryAgain &&
        before?.interruption?.switchingTo != null &&
        move.step != m.MoveStep.typing &&
        after.openMove?.id == move.id &&
        after.openMove?.step == m.MoveStep.typing) {
      unawaited(_recordSwitch(chatId, at: _now().toUtc()));
    }
    // A try from a restart's pause launches, as a resume does (S233): its
    // line once its terminal joins, ahead of its note.
    if ((move.kind == m.MoveKind.tryAgain && move.from is! m.Paused) ||
        move.kind == m.MoveKind.pick) {
      final live = after.liveTerminal;
      if (after.openMove == null &&
          live != null &&
          after.moves.any(
            (it) => it.id == move.id && it.phase == m.MovePhase.done,
          )) {
        _backing[chatId] = _backNow(chatId, move, at: _now().toUtc());
      }
      return;
    }
    // Called off as its agent came up, another picked meanwhile (S746): it
    // isn't in.
    if (move.kind == m.MoveKind.handover && after.stillMoving?.id != move.id) {
      return;
    }
    final launched = after.launchOf(move.attempt);
    final then = before?.launchOf(move.attempt);
    if (launched?.phase == m.LaunchPhase.launched &&
        then?.phase != m.LaunchPhase.launched) {
      _backing[chatId] = _backNow(chatId, move, at: _now().toUtc());
      // Its new process runs on the subscription picked for it, its
      // relaunch's or its resume's (S221): the switch's line, as a limit's
      // switch has it (S204).
      _pickedIn(chatId);
    }
  }

  /// Records chat [chatId]'s switch line once its process runs on the
  /// subscription picked for it that waits (S221), which it no longer
  /// waits for then.
  void _pickedIn(int chatId) {
    final pick = subscriptionPickWaiting(chatId);
    if (pick == null || pick.id != subscriptionRunning(chatId)) return;
    unawaited(_recordSwitch(chatId, at: _now().toUtc()));
  }

  /// Whether [record]'s agent rests ready for the server's typing: its
  /// live terminal's word is idle or done, and it takes typing, of what's
  /// [yours] or, without, of the server's own.
  static bool _readyIn(m.AgentRecord? record, {bool yours = true}) =>
      _takesTypingIn(record, yours: yours) &&
      turnEnded(record!.liveTerminal!.status);

  /// Chat [chatId] paused, as [record] has it (§21): its pause recorded and
  /// told, what its terminal ended without taking waiting again, and its
  /// ended terminal, its own no longer, out of the fleet and of hc (S104).
  /// One whose agent couldn't come back (S770) stands stopped, with no
  /// pause's line, and keeps that terminal, its last screen to look at,
  /// until its next one is in (S753).
  Future<void> _pausedNow(int chatId, m.AgentRecord record) async {
    // Its ended terminal, its own no longer, leaves its row as it shows
    // paused (S104).
    _dropEndedOf(chatId);
    // Gone with hc on its own, with no handover: what it ran with, from
    // its transcript, for its resume (S48, S99), which alone waits for it
    // (S987).
    if (record.latestTerminal?.phase == m.TerminalPhase.lost) {
      unawaited(_keepChoices(chatId));
    }
    final at = record.pausedAt ?? _now();
    // A restart's: hc's reason for the terminal it lost, which its line
    // says (S233; startup.md, The agents after a restart). One hc no
    // longer lists says nothing of why.
    final lost = record.latestTerminal;
    final finished = lost?.phase == m.TerminalPhase.lost
        ? gateway.terminals[lost!.address]
        : null;
    final reason = (finished?.lost ?? false) ? finished!.reason : null;
    // A move onto a newer version kept failed says so in its own line: its
    // relaunch is no pause of yours, with none (S147 r3, §8.6).
    final stopped = record.endedComingBack;
    Future<void> tellsIt() async {
      final pause = await _recordPause(chatId, at, reason: reason);
      if (pause != null) _tellPause(chatId, pause, resumed: false);
    }

    if (record.moveFailure == null && !stopped && record.tellsPause) {
      await tellsIt();
    }
    await _backToWaiting(chatId);
    if (stopped) {
      _log('chat $chatId ${await whyNotBack(chatId)}');
      return;
    }
    final session = _chats[chatId]?.sessionId;
    _log(
      'chat $chatId paused, to '
      '${session == null ? 'start' : 'resume session $session'}',
    );
    await _removeEnded(record.latestTerminal?.address);
    // A restart's has its line once what its terminal ended was read, and
    // none for one at rest (S783).
    if (record.moveFailure != null || !record.lossToRead) return;
    final read = await _moves.until(
      chatId,
      (record) => record.stand is! m.Paused || !record.lossToRead,
    );
    if (!_closed && (read?.tellsPause ?? false)) await tellsIt();
  }

  /// Chat [chatId]'s agent ended (§12.3): what it held never goes in, and
  /// is left Not sent (S766), its queue went with it, and what waited for it
  /// to be ready waits no more. Not [leavesHeld], what it held goes back to
  /// its box (S738).
  Future<void> _endedNow(int chatId, {bool leavesHeld = true}) async {
    final record = _moves.recordOf(chatId);
    final stopped = _stoppedFor.remove(record?.latestTerminal?.address);
    if (leavesHeld && _endedForGood(record)) {
      // Started again for a message, it may not have started.
      final failed = switch (record!.launchOf(record.attempt)?.phase) {
        m.LaunchPhase.refused || m.LaunchPhase.notRun => _launchErrors[chatId],
        _ => null,
      };
      untilReadsOver(
        _leaveNotSent(
          chatId,
          failed ?? stopped ?? 'its agent ended',
        ),
      );
    }
    // What it was still to be told of goes with it.
    unawaited(_untellSender(chatId));
    _typeWaitingOn(chatId);
  }

  /// Whether [record]'s agent ended and nothing but you or a message brings
  /// it back, so what it held never goes in by itself: its chat ended, or
  /// it couldn't come back ([m.AgentRecord.endedComingBack]; S770), unless
  /// Pause all holds it, or it was let go of, as Resume all, or a restart,
  /// brings it back then. One a lost launch kept may still get its terminal,
  /// and keeps them. One whose agent ended before the session it brings in
  /// was in keeps them too, for the resume that brings it (S693), but not
  /// once that one couldn't come back either.
  static bool _endedForGood(m.AgentRecord? record) {
    if (record == null) return false;
    return switch (record.stand) {
      m.Ended() =>
        record.hadTerminal && !(record.latestTerminal?.endedLoading ?? false),
      m.Paused() =>
        record.endedComingBack && !record.heldByAll && !record.comingBack,
      _ => false,
    };
  }

  /// Whether [record]'s terminal was lost, as its holder in hc died or hc
  /// started again, with nothing a restart brings an agent back for: no turn
  /// under way, nor work of its own ([m.TerminalRec.leftRunning]).
  static bool _lostAtRest(m.AgentRecord record) =>
      !record.archived &&
      switch (record.latestTerminal) {
        final t? =>
          t.phase == m.TerminalPhase.lost &&
              t.firstStatus &&
              !t.inTurn &&
              !t.leftRunning,
        null => false,
      };

  /// Whether [record]'s chat is archived with nothing of it running: only
  /// Reopen brings its agent back.
  static bool _archivedAway(m.AgentRecord? record) =>
      record != null && record.archived && record.stand is m.Paused;

  /// Chat [chatId]'s [move] is done, its agent back on its new terminal
  /// [at]: its resume recorded and told (§21), a fresh start's too (S101).
  Future<void> _backNow(
    int chatId,
    m.MoveRec move, {
    required DateTime at,
  }) async {
    if (move.from is m.Paused || move.kind == m.MoveKind.resume) {
      _heldGoesOn(chatId);
    }
    if (move.from is m.Paused ||
        move.kind == m.MoveKind.resume ||
        move.kind == m.MoveKind.tryAgain) {
      await _resumedNow(chatId, at: at);
    }
    // Once, as its first agent came in, a mute one's too (S763).
    if (move.kind == m.MoveKind.fresh && move.mutes == 0) {
      await _freshNow(chatId);
    }
    if (move.kind == m.MoveKind.handover) {
      await _handedOverNow(chatId, move, at: at);
    }
  }

  /// Runs [effect] for chat [chatId] (S168), its failure logged: what it
  /// tells comes back as its own move.
  Future<void> _runLogged(int chatId, m.AgentEffect effect) async {
    try {
      await _runEffect(chatId, effect);
    } on ReadsOver {
      // Its record's move stays open, for the next start to go on with (S983).
      return;
    } on Object catch (error) {
      _log('chat $chatId\'s $effect failed: $error');
    }
  }

  /// Runs [effect], chat [chatId]'s record's, once its move is stored.
  Future<void> _runEffect(int chatId, m.AgentEffect effect) async {
    switch (effect) {
      case m.After(:final after, :final move):
        _timers[(chatId, move.name, move.attempt)]?.cancel();
        if (_closed) return;
        _timers[(chatId, move.name, move.attempt)] = Timer(after, () {
          _timers.remove((chatId, move.name, move.attempt));
          if (!_closed) _report(chatId, move);
        });
      case m.Interrupt(:final terminal):
        // Pause now's: its turn stopping at its agent's key is its turn's
        // end, as the pause waited for hc's word before (§21; S535).
        final outcome = await _hc(
          () => gateway.stopTurn(terminal, key: _stopKeyOf(chatId)),
        );
        if (outcome == 'stopped') {
          _report(chatId, m.TurnEnded(terminal));
        }
      case m.EndTerminal(:final terminal):
        final ending = _endTerminal(chatId, terminal);
        // A stray's end its chat's resume waits for ([_untilBack]); a
        // move's, its relaunch now ([relaunch]).
        if (_strays.contains(terminal)) {
          _strayEnds[chatId] = ending;
        } else if (_moves.recordOf(chatId)?.openMove != null) {
          _moveEnds[chatId] = ending;
        }
        await ending;
      case m.CheckPauseCompaction(:final attempt):
        _report(
          chatId,
          m.PauseCompacts(
            attempt,
            compacts: pauseCompacts?.call(chatId) ?? false,
          ),
        );
      case m.CheckPauseStep(:final attempt):
        // Its pause doesn't stand on it: what else moves its record goes on
        // meanwhile.
        unawaited(_stepOver(chatId, attempt));
      case m.CutTurn(:final attempt, :final terminal):
        // Its pause doesn't stand on it, as on its step's end.
        unawaited(_cutTurn(chatId, attempt, terminal));
      case final m.Launch launch:
        // A record's first launch is its caller's, which runs it as it
        // inserts the chat ([_launch]), but a session's coming in that
        // Pause all let go of, which waits again where it runs (S696).
        if (launch.kind != m.LaunchKind.first) {
          await _launches(_runLaunch(chatId, launch));
        } else if (_moves.recordOf(chatId)?.starting?.comingIn != null) {
          await _takeUpComing(chatId);
        }
      case m.Replay(:final attempt):
        await _launches(_runReplay(chatId, attempt));
      case m.TypeIn(what: final what && (m.Typing.held || m.Typing.compact))
          when ReadsOver.stands:
        // Asked to end, the server types nothing more of what the next start
        // types by itself (S983): what it holds, and a `/compact`, as the idle
        // rule's, whose time may come as it stops. The ask stays open, never
        // handed to hc, by which that start finds it ([m.AskRec.unhanded], S938;
        // [m.CompactionRec.handed]).
        _log(
          'chat $chatId\'s '
          '${what == m.Typing.held ? 'held messages wait' : '/compact waits'} '
          'for the next start: the server is stopping',
        );
      case m.TypeIn(:final terminal, :final what, :final attempt, :final ask):
        switch (what) {
          case m.Typing.message:
            // Its caller types it, as it asked it ([_give]).
            break;
          case m.Typing.held:
            if (ask == null) break;
            if (gateway.terminals[terminal] case final live?) {
              _typeHeld(live, ask: ask);
            } else {
              _report(chatId, m.NotTyped(terminal, ask: ask));
            }
          case m.Typing.resumeNote:
            // Its try waits for it ([tryAgain]), as before.
            final line = _resumeLineOf(chatId);
            final typing = line == resumeLine && _goalPastLimit(chatId)
                ? _typeGoalOn(chatId, terminal, ask: ask)
                : _typeAsked(chatId, terminal, resumeNoteOf(line), ask: ask);
            _tries[chatId] = typing;
            await typing;
            _tries.removeWhere((id, it) => id == chatId && it == typing);
          case m.Typing.compact:
            await _typeCompact(chatId, terminal, ask: ask);
          case m.Typing.pick:
            await _typePick(chatId, terminal, attempt: attempt, ask: ask);
          case m.Typing.loop:
            await _typeLoop(chatId, terminal, ask: ask);
          case m.Typing.goal:
            await _typeGoal(chatId, terminal, ask: ask);
          case m.Typing.window:
            await _typeWindow(chatId, terminal, ask: ask);
        }
      case m.Hold():
        // Its caller keeps it, as it asked it ([_give]).
        break;
      case m.Forget():
        // Delete forgets it ([forget]).
        break;
      case final m.HandoverFailed failed:
        await _putBack(chatId, _handoverFailedNow(chatId, failed));
      case final m.HandoverCalledOff off:
        await _putBack(chatId, _calledOffNow(chatId, off));
      case m.SendTyped(:final send, :final line):
        // Its store wrote it with the record (S307; [_storeMove]).
        sendOnce.typed(chatId, send, line);
        _wentAfterAll(chatId, send);
      case final m.WentIn went:
        // As its line was read, or, when something else was on its way then, now
        // ([_lineTook]).
        _wentInBy(chatId, went);
      case m.Lineless(:final send):
        // Its store wrote it with the record.
        sendOnce.lineless(chatId, send);
      case final m.WentInUnseen unseen:
        await _wentInUnseen(chatId, unseen);
        if (unseen.send case final send?) _wentAfterAll(chatId, send);
      case m.Wake(:final why):
        // Its pause at its end is stored: its resume comes after it.
        _report(chatId, m.Resume(why: why));
    }
  }

  /// Tells chat [chatId]'s record that the step its agent is on is over, for
  /// its pause of [attempt] (S699). One whose step couldn't be read stops at
  /// its minute.
  Future<void> _stepOver(int chatId, int attempt) async {
    bool waits() =>
        !_closed &&
        switch (_moves.recordOf(chatId)?.openPause) {
          final pause? => pause.attempt == attempt && !pause.marked,
          null => false,
        };
    try {
      await untilStepOver?.call(chatId, waits: waits);
    } on Object catch (error) {
      _log.couldNot('read chat $chatId\'s step', error);
      return;
    }
    if (waits()) _report(chatId, m.PauseStepOver(attempt));
  }

  /// Stops the turn of chat [chatId]'s agent on [terminal] with its stop key,
  /// for its pause of [attempt] to compact it (S708), once it can be
  /// ([untilCuttable]), and tells its record whether it stopped, with what
  /// that turn was at. No key goes to one that took no step in time, nor to
  /// one whose turn ended by itself meanwhile: it would reach its prompt.
  Future<void> _cutTurn(int chatId, int attempt, String terminal) async {
    m.AgentRecord? cutting() {
      final record = _closed ? null : _moves.recordOf(chatId);
      final pause = record?.openPause;
      return pause != null &&
              pause.attempt == attempt &&
              pause.cutting &&
              !pause.marked
          ? record
          : null;
    }

    try {
      final cuttable = await untilCuttable?.call(
        chatId,
        waits: () => !(cutting()?.openPause?.cutLate ?? true),
      );
      if (cuttable == false) {
        _report(
          chatId,
          m.TurnCut(attempt, stopped: false, pressed: false),
        );
        return;
      }
      final calls = await _callsCut(chatId, cutting()?.openPause);
      final record = cutting();
      if (record == null) return;
      if (record.turnOver ||
          gateway.terminals[terminal]?.status?.state != 'working') {
        _report(chatId, m.TurnCut(attempt, stopped: true, pressed: false));
        return;
      }
      final stopped = await _stopsTurn(chatId, terminal, record);
      _report(chatId, m.TurnCut(attempt, stopped: stopped, calls: calls));
    } on ReadsOver {
      // Its key wasn't pressed: the next start finds its pause as it stood.
      return;
    } on Object catch (error) {
      _log('chat $chatId\'s turn wasn\'t stopped to compact it: $error');
      _report(chatId, m.TurnCut(attempt, stopped: false));
    }
  }

  /// Presses the stop key of chat [chatId]'s agent on [terminal], and says
  /// whether its turn stopped, by hc's word or its transcript's, whichever
  /// comes first: what its queue held begins its next turn at once, through
  /// which hc says it works on. [record] is its record before the key.
  Future<bool> _stopsTurn(
    int chatId,
    String terminal,
    m.AgentRecord record,
  ) async {
    final ended = record.liveTerminal?.endedIn;
    final byHc = _hc(
      () => gateway.stopTurn(terminal, key: _stopKeyOf(chatId)),
    ).then((outcome) => outcome == 'stopped');
    var told = false;
    final byTranscript = _moves
        .until(
          chatId,
          (it) => switch (it.liveTerminal?.endedIn) {
            final now? => ended == null || now.isAfter(ended),
            null => false,
          },
          timeout: ServerHc.interruptWatch,
        )
        .then<bool>((it) {
          if (it == null) return byHc;
          return told = true;
        });
    final stopped = await Future.any([byHc, byTranscript]);
    if (stopped && !told) _report(chatId, m.TurnEnded(terminal));
    return stopped;
  }

  /// What the turn chat [chatId]'s [pause] cuts still ran, its commands and
  /// its subagents' runs, as its record names each, which its resume names
  /// (S699): none of one stopped at its step's end, which a transcript that
  /// tells no call's end can't say.
  Future<Set<String>> _callsCut(
    int chatId,
    m.PauseRec? pause, {
    m.TerminalRec? ended,
  }) async {
    final kind = _chats[chatId]?.agentKind;
    if (pause == null ||
        (pause.stepOver &&
            !(programOf(kind ?? AgentKind.unknown)?.transcriptTellsCallEnds ??
                true))) {
      return const {};
    }
    return await readToSettle(
      () async => {
        for (final call
            in await callsAtEnd?.call(
                  chatId,
                  waited: ended?.waitsFor,
                  denied: ended?.denied ?? const [],
                ) ??
                const [])
          taskOf(call.command, subagent: call.isSubagent),
      },
      failed: (error) {
        _log('chat $chatId\'s calls at its end weren\'t read: $error');
        return const {};
      },
    );
  }

  /// What chat [chatId]'s resume asks of its agent, its interruption's try
  /// or yours: "Continue where you stopped."; or, where the end of its
  /// terminal took more than a turn its try goes on with, a restart's
  /// (S452; RestartEnded) or any other, as a pause's (S683;
  /// [m.TerminalRec.owesLine]), the line naming when that terminal ended,
  /// at the time of its pause, as its pause line reads it, what restarted
  /// where one did, and what it ended ([restartLine]).
  String _resumeLineOf(int chatId) {
    final record = _moves.recordOf(chatId);
    final ended = record?.openInterruption?.ended ?? const {};
    final owes = record?.liveTerminal?.owesLine;
    final turn = ended.contains(m.RestartEnded.turn) || (owes?.turn ?? false);
    final crons =
        ended.contains(m.RestartEnded.crons) || (owes?.crons ?? false);
    final wakes = ended.contains(m.RestartEnded.wakes);
    if (owes == null && !crons && !(turn && wakes)) return resumeLine;
    final pauses = _pauses[chatId] ?? const <ChatPause>[];
    final now = _now();
    final at = owes?.at ?? pauses.lastOrNull?.pausedAt ?? now;
    // The restart that ended it, by its pause's line: none for a pause of
    // yours, or an end with no pause.
    final reason = pauses
        .where((it) => it.pausedAt.isAtSameMomentAs(at))
        .lastOrNull
        ?.reason;
    final (:commands, :subagents) = _workOf(owes?.commands);
    return restartLine(
      words: (owes?.paused ?? false)
          ? pausedWords
          : restartWords(reason, onWsl: onWsl),
      at: now.isUtc ? at.toUtc() : at.toLocal(),
      now: now,
      turn: turn,
      commands: commands,
      subagents: subagents,
      crons: crons,
      waited: switch (owes?.waited) {
        final it? => waitedWords(
          tool: it.tool,
          summary: it.summary,
          kind: programOf(record!.kind)?.askedKind(it.tool) ?? ToolKind.other,
        ),
        null => null,
      },
    );
  }

  /// The commands of [tasks], as a record keeps each ([taskOf]), oldest
  /// first.
  static List<String> _oldestFirst(Set<String>? tasks) => [
    for (final task in [...?tasks]..sort())
      task.substring(task.indexOf(' ') + 1),
  ];

  /// What [tasks] name, as [_oldestFirst] does: the commands, and the subagents
  /// ([taskOf]).
  static ({List<String> commands, List<String> subagents}) _workOf(
    Set<String>? tasks,
  ) {
    return (
      commands: _oldestFirst({
        for (final task in {...?tasks})
          if (!m.isSubagentTask(task)) task,
      }),
      subagents: _oldestFirst({
        for (final task in {...?tasks})
          if (m.isSubagentTask(task)) task,
      }),
    );
  }

  /// Types [text], the server's own, into [terminal] for chat [chatId]'s
  /// record's [ask], in its lane (§22): hc's answer is the ask's. With
  /// [send], it's that send's, its line proving it typed (S307, S532).
  /// Returns whether it goes in: with hc's answer lost, it's on its way, its
  /// ask open, and typed again only once its agent shows it didn't go in
  /// (S750; [_settleGoing]).
  Future<bool> _typeAsked(
    int chatId,
    String terminal,
    String text, {
    required int? ask,
    String? send,
  }) async {
    try {
      await _inLane<void>(
        terminal,
        () => text == goalResumeCommand
            ? _resumesGoal(terminal)
            : _send(terminal, text),
        ask: ask,
        form: _sentForm(chatId, text),
        send: send,
        said: m.Said(text),
      );
      return true;
    } on Object catch (error) {
      _log('chat $chatId: could not type ${_nameTyped(text)}: $error');
      if (ask == null || !mayHaveDone(error) || _closed) return false;
      _lostAt[chatId] = _now();
      _settleGoing(chatId);
      return true;
    }
  }

  /// What a log calls [text], which the server types itself: its command's
  /// name, else a message, as a log never holds what somebody wrote, a loop's
  /// words among them (S839).
  static String _nameTyped(String text) => switch (text) {
    goalResumeCommand => goalResumeCommand,
    _ when text.startsWith('/loop ') => '/loop',
    _ => 'a message',
  };

  /// Whether [ask] is one of the server's own that hc can't tell of (S750;
  /// [_typeAsked]): no line shows it went in yet, and its record has its words,
  /// for its look ([_settle]).
  static bool _isOwnUnsure(m.AskRec ask) =>
      ask.open &&
      ask.unsure &&
      ask.isTurn &&
      !ask.isMessage &&
      ask.said != null &&
      ask.queuedAt == null &&
      ask.takenAt == null;

  /// Chat [chatId]'s asks that are so ([_isOwnUnsure]), none that its lane types
  /// again now.
  List<m.AskRec> _ownUnsure(int chatId) => [
    for (final it in _moves.recordOf(chatId)?.liveAsks ?? const <m.AskRec>[])
      if (_isOwnUnsure(it) && !_unanswered.containsKey(it.terminal)) it,
  ];

  /// Chat `chatId`'s newest loop standing that its agent's resume drops,
  /// as its transcripts tell it now (S532, S541;
  /// TranscriptService.loopDroppedOnResume): what its resume sets again,
  /// with its words, and its interval where its agent drops those too. The
  /// list's, set once it's made; none without it.
  Future<ChatLoop?> Function(int chatId)? loopDroppedOnResume;

  /// Chat `chatId`'s goal that stood active as its agent's process ended,
  /// as its transcripts tell it now (S541;
  /// TranscriptService.goalActiveAtEnd): what its resume puts back going.
  /// The list's, set once it's made; none without it.
  Future<ChatGoal?> Function(int chatId)? goalActiveAtEnd;

  /// Chat `chatId`'s goal as it was last read (S787; ChatGoals.standOf): how
  /// it stands as a pause finds it, for an agent with no store of its own that
  /// tells it. The server's, set as it starts; none without it.
  ChatGoal? Function(int chatId)? goalOf;

  /// Whether chat `chatId`'s goal was read since this server started (S787;
  /// ChatGoals.standOf): until then [goalOf] knows of none, and what its
  /// record kept stands. The server's, set as it starts; read without it.
  bool Function(int chatId)? goalWasRead;

  /// Chat `chatId`'s goal that nothing works toward, as its transcripts tell it
  /// now (S787; TranscriptService.goalStopped). The list's,
  /// set once it's made; none without it.
  Future<StoppedGoal?> Function(int chatId)? goalStopped;

  /// Chat `chatId`'s goal and loop, read from its transcripts now (S787;
  /// TranscriptService.goals). The list's, set once it's made; none without it.
  Future<GoalStand> Function(int chatId)? goalNow;

  /// Reads chat `chatId`'s goal again, as what its lines tell since its last
  /// read, and has it told ([goalMoved]) before it's done (S787;
  /// ChatGoals.readNow). Set where the server reads them; none without it.
  Future<void> Function(int chatId)? goalRead;

  /// Whether a read of chat `chatId`'s goal is under way (S787;
  /// ChatGoals.reading), so that [goalOf] may be older than its lines. Set
  /// where the server reads them; none is without it.
  bool Function(int chatId)? goalReading;

  /// Resolves once the transcript the server writes for the session of hc
  /// terminal `terminal` holds what its agent keeps of it now (S541;
  /// TranscriptMirrors.caughtUp): Grok's, whose store tells how its goal
  /// stood as its last process ended. The server's, set as it starts;
  /// none without it, for an agent whose transcript is its own.
  Future<void> Function(String terminal)? mirrorCaughtUp;

  /// Writes the transcript the server keeps of session `session` of `kind`
  /// up to what its agent holds of it now, before a launch brings it in, and
  /// tells where it ends (S737; TranscriptMirrors.comingIn): Grok's. The
  /// server's, set as it starts; none without it, for an agent whose
  /// transcript is its own.
  Future<({String path, int offset})?> Function(AgentKind kind, String session)?
  mirrorComingIn;

  /// Types `/loop <its words>` into [terminal] for chat [chatId]'s
  /// record's [ask] (S532; goals.md, A resume brings each back as it ran;
  /// m.Typing.loop): its session's loop its resume dropped, set again,
  /// Claude's at its own pace, its turn running its words once and its
  /// agent naming its next firing (L461), and Grok's at its interval too,
  /// `/loop 1m <its words>` (S541; [loopCommandOf]), as each loop of
  /// Grok's ends with its process. It goes as the server's own send
  /// ([SendOnce.loopSetAgain]), whose line proves it typed and draws as the
  /// loop set again, Ruddr's: the record says so, never its words. A chat
  /// whose transcripts tell no such loop now, one whose loop a Stop of
  /// yours proved typed since it was set stopped, though its resumed agent
  /// wrote no stop of a loop it no longer held
  /// ([SendOnce.loopStoppedSince]), or a send that can't be kept, types
  /// nothing: its ask didn't go in.
  Future<void> _typeLoop(
    int chatId,
    String terminal, {
    required int? ask,
  }) async {
    if (ask == null) return;
    final String text;
    final String send;
    try {
      final loop = await loopDroppedOnResume?.call(chatId);
      if (loop == null || await sendOnce.loopStoppedSince(chatId, loop.since)) {
        _report(chatId, m.NotTyped(terminal, ask: ask, waits: false));
        return;
      }
      text = loopCommandOf(loop);
      send = await sendOnce.loopSetAgain(chatId);
    } on ReadsOver {
      rethrow;
    } on Object catch (error) {
      _log('chat $chatId: could not set its loop again: $error');
      _report(chatId, m.NotTyped(terminal, ask: ask, waits: false));
      return;
    }
    await _typeAsked(chatId, terminal, text, ask: ask, send: send);
  }

  /// Types `/goal resume` into [terminal] for chat [chatId]'s record's
  /// [ask] (S541; goals.md, A resume brings each back as it ran; the
  /// coordinator's answer 3; m.Typing.goal): its session's goal, active as
  /// its process ended, which Grok paused as it ended, put back going, as
  /// Grok goes on with it at once (S541's probe of 2.0.25). Its transcript
  /// tells that goal once its mirror caught up with its store
  /// ([mirrorCaughtUp]), whose goal its resume holds as that end left it,
  /// paused by that end (GoalBook.activeAtEnd). It goes as the
  /// server's own send ([SendOnce.goalResumed]), whose line, its goal's
  /// step resumed, proves it typed (S529, D2) and draws with no actor,
  /// never yours. A chat whose transcripts tell no such goal now, as one
  /// you paused, which stays paused, or a send that can't be kept, types
  /// nothing: its ask didn't go in. An agent with a store of its own owes one
  /// only where a pause of Ruddr's stopped its goal, or its account's limit,
  /// over since, which that store tells ([_goalStopped], [_goalPastLimit];
  /// S534). Claude's, which has no such command, goes on with the turn of
  /// "Continue where you stopped.", Ruddr's own line (S787).
  Future<void> _typeGoal(
    int chatId,
    String terminal, {
    required int? ask,
  }) async {
    if (ask == null) return;
    final String send;
    try {
      await mirrorCaughtUp?.call(terminal);
      if (!await _goalStopped(chatId, terminal) &&
          !_goalPastLimit(chatId) &&
          await goalActiveAtEnd?.call(chatId) == null) {
        _report(chatId, m.NotTyped(terminal, ask: ask, waits: false));
        return;
      }
      if (!(_programOf(chatId)?.resumesGoalByCommand ?? true)) {
        await _typeAsked(chatId, terminal, resumeNoteOf(resumeLine), ask: ask);
        return;
      }
      send = await sendOnce.goalResumed(chatId);
    } on ReadsOver {
      rethrow;
    } on Object catch (error) {
      _log('chat $chatId: could not resume its goal: $error');
      _report(chatId, m.NotTyped(terminal, ask: ask));
      return;
    }
    await _typeAsked(chatId, terminal, goalResumeCommand, ask: ask, send: send);
  }

  /// Types `/goal resume` into [terminal] for chat [chatId]'s record's [ask], in
  /// place of its resume's own line (S534; the coordinator's answer 2): its
  /// account's limit stopped its goal, which nobody paused, so its goal going on
  /// is its chat going on. It goes as [_typeGoal]'s does, the server's own send.
  /// Returns whether it goes in.
  Future<bool> _typeGoalOn(
    int chatId,
    String terminal, {
    required int? ask,
  }) async {
    final String send;
    try {
      send = await sendOnce.goalResumed(chatId);
    } on Object catch (error) {
      _log('chat $chatId: could not go on with its goal: $error');
      if (ask != null) _report(chatId, m.NotTyped(terminal, ask: ask));
      return false;
    }
    return _typeAsked(
      chatId,
      terminal,
      goalResumeCommand,
      ask: ask,
      send: send,
    );
  }

  /// Puts the goal of [terminal]'s agent back going, in its lane: the answer to
  /// its own question of that goal, where it asks it, as Codex does on a resume
  /// (S534), whose lines then are those of a `/goal resume`; else that command.
  Future<void> _resumesGoal(String terminal) async {
    _resumesAt[terminal] = false;
    try {
      await _panels.look(terminal);
      if (_resumesAt[terminal]!) return;
    } finally {
      _resumesAt.remove(terminal);
    }
    await _send(terminal, goalResumeCommand);
  }

  /// Whether chat [chatId]'s goal is under way (S534, S787): as its agent's own
  /// store holds it, or, for one with none, as its transcripts were last read,
  /// Claude's between its checks too, and not one that waits for your message.
  /// [held] is what that store holds, read once for all a step asks of it.
  /// One that no server has read since it started stands as its record kept it:
  /// an agent at rest writes no line that would have it read.
  bool _goalUnderWay(int chatId, {required GoalStands? held}) {
    if (_programOf(chatId)?.storeTellsGoal ?? false) {
      return _underWay(held?.state);
    }
    if (!(goalWasRead?.call(chatId) ?? true)) {
      return _moves.recordOf(chatId)?.liveTerminal?.goalGoing ?? false;
    }
    return _underWay(goalOf?.call(chatId)?.state);
  }

  /// Whether a goal that stands [state] is under way: not one paused, stalled
  /// or waiting for your message, nor none.
  static bool _underWay(ChatGoalState? state) => switch (state) {
    ChatGoalState.working ||
    ChatGoalState.unchecked ||
    ChatGoalState.checking => true,
    _ => false,
  };

  /// Whether chat [chatId]'s goal was under way as its agent's process ended,
  /// as its store or its transcripts tell it now (S787): one that end paused,
  /// as Grok's does, among them. Null where neither can be read: its record's
  /// word stands.
  Future<bool?> _goalLeftGoing(int chatId) async {
    final program = _programOf(chatId);
    if (!(program?.stopPausesGoal ?? false)) return false;
    if (program!.storeTellsGoal) {
      return _underWay(_goalHeldNow(chatId)?.state);
    }
    final read = goalNow;
    if (read == null) return null;
    return await readToSettle<bool?>(
      () async =>
          _underWay((await read(chatId)).goal?.state) ||
          (program.endPausesGoal &&
              await goalActiveAtEnd?.call(chatId) != null),
      failed: (error) {
        _log('chat $chatId\'s goal wasn\'t read: $error');
        return null;
      },
    );
  }

  /// Tells chat [chatId]'s record that its goal moved (S787;
  /// ChatGoals.moved), which an agent at rest hears by no line of its turn's.
  void goalMoved(int chatId) {
    if (_moves.recordOf(chatId)?.liveTerminal == null) return;
    _report(chatId, const m.GoalMoved());
  }

  /// Whether the goal of chat [chatId] stands as a pause of Ruddr's that stopped
  /// its turn left it (S534; [m.PauseRec.goalGoing]), touched by nobody since its
  /// agent came back in [terminal]: paused before that in its agent's own store;
  /// or, for one with none, where its record says a pause of Ruddr's stopped it
  /// (S787; [m.TerminalRec.goalStopped]), with no turn since, which goes on
  /// toward it by itself, whether yours or that of Ruddr's own line.
  Future<bool> _goalStopped(int chatId, String terminal) async {
    final back = gateway.terminals[terminal]?.createdMs;
    if (back == null) return false;
    if (_programOf(chatId)?.storeTellsGoal ?? false) {
      final goal = _goalHeldNow(chatId);
      return goal?.state == ChatGoalState.paused &&
          goal!.at.millisecondsSinceEpoch < back;
    }
    final live = _moves.recordOf(chatId)?.liveTerminal;
    if (live?.address != terminal || !live!.goalStopped) return false;
    final stopped = await goalStopped?.call(chatId);
    if (stopped == null) return false;
    final began = stopped.turnBeganAt;
    return began == null || began.millisecondsSinceEpoch < back;
  }

  /// Types into [terminal], for chat [chatId]'s record's [ask], its
  /// agent's own command for the auto-compact window its settings save for
  /// the model it runs on (S596; m.Typing.window): Claude's `/autocompact
  /// 600000` or `/autocompact auto`, as the settings save it as it goes in,
  /// starting no turn, as a pick's commands go. Its second look comes in
  /// its agent's lane, right before it goes in: its record still asks it,
  /// at rest, so a message that came in meanwhile keeps it out of the turn
  /// that message starts, and its box holds none of your words, which it
  /// would join ([_wordsInBox]); else it goes at the next rest. hc's
  /// answer lost, it may have gone in: its output tells, and it isn't
  /// typed again for the same window. Its Enter lost, it goes again as a
  /// pick's does ([typeWhenReady]; S853).
  Future<void> _typeWindow(
    int chatId,
    String terminal, {
    required int? ask,
  }) async {
    if (ask == null) return;
    final chat = _chats[chatId];
    final saved = chat == null ? null : _windowSettingsOf(chat);
    final program = chat == null ? null : programOf(chat.agentKind);
    if (chat == null || saved == null || program == null) {
      _report(chatId, m.LaneAnswered(terminal, ask: ask));
      return;
    }
    // The window its settings save now for its model itself, the one it asked:
    // else, as a file half written reads none, or one written since, it goes in
    // at its next rest, as they save it then (S596, round 1, 1 A).
    String? commandNow() {
      final asked = _moves
          .recordOf(chatId)
          ?.asks
          .where((it) => it.id == ask && it.open)
          .firstOrNull;
      final model = _windowModelOf(chat);
      final own = model == null ? null : saved.windows?.models[model];
      final setting = saved.ownSettingOf(model);
      return own != null && asked?.window?.tokens == own && setting != null
          ? program.windowCommand(setting)
          : null;
    }

    try {
      await _inLane(
        terminal,
        going: switch (commandNow()) {
          final command? => _goingInFor(
            terminal,
            chatId,
            command,
            alone: true,
          ),
          null => null,
        },
        () async {
          // Never into a box with your words in it: they'd join (S596).
          final words = await _wordsInBox(terminal, program);
          final record = _moves.recordOf(chatId);
          final command = commandNow();
          if (command == null ||
              words ||
              record!.stand is! m.Running ||
              !record.settled) {
            _report(chatId, m.NotTyped(terminal, ask: ask, waits: false));
            throw const _NotNow();
          }
          return _send(terminal, command);
        },
        ask: ask,
        startsTurn: false,
      );
    } on _NotNow {
      // Its record types it at its next rest.
      return;
    } on Object catch (error) {
      if (!_refused(error)) _report(chatId, m.LaneAnswered(terminal, ask: ask));
      _log('could not set chat $chatId\'s window: $error');
    }
  }

  /// Whether [terminal]'s agent's box may hold words, yours, typed in its
  /// terminal and not sent, as its screen shows them now ([QueuePull.boxOn];
  /// S596): what Ruddr types would join them. Only a box that is there and
  /// empty holds none, as Up's pull reads it (QueuePulls): a screen with no
  /// box shows something else open, as a `/model` panel left in its
  /// terminal, where its Enter would take the option under the cursor, and
  /// one that can't be read may hold them. A program whose box Ruddr can't
  /// read holds none it knows of. Claude's grey suggestion reads as words
  /// too, so the window waits behind it (S680).
  Future<bool> _wordsInBox(String terminal, AgentProgram program) async {
    final pull = program.queuePull;
    if (pull == null) return false;
    try {
      final shown = await _hc(() => gateway.read(terminal));
      return pull.boxOn(shown.text)?.isNotEmpty ?? true;
    } on Object catch (error) {
      _log('could not read $terminal\'s box: $error');
      return true;
    }
  }

  /// Settles chat [chatId]'s ask [ask] into [terminal], whose answer hc
  /// lost, once the lane's settling time has passed with its box to be read
  /// ([m.AgentRecord.boxMayBeRead]): still asked then, its transcript's newest page holding a
  /// compaction line since its handoff completes its compaction, as one
  /// its tail never read, written while the server was down; with none, its
  /// agent tells what came of it, as of any words whose answer was lost
  /// ([_wentIn]; S750): it goes in again only once shown not to have gone,
  /// its Enter alone is pressed where its box holds it, and what nothing
  /// tells of yet is looked for again.
  void _settleAsk(int chatId, String terminal, int ask) {
    if (_closed) return;
    Timer(settleAfter, () {
      final record = _moves.recordOf(chatId);
      final open = record?.asks.any((it) => it.id == ask && it.open) ?? false;
      if (!open || _closed) return;
      if (!(record?.boxMayBeRead ?? false)) {
        _settleAsk(chatId, terminal, ask);
        return;
      }
      untilReadsOver(() async {
        final handed = record!.compactions
            .where((it) => it.ask == ask)
            .firstOrNull;
        if (handed?.typedAt != null) {
          if (await _compactedSince(chatId, terminal, handed!)) return;
          final agent = agentOf(chatId);
          final program = _programOf(chatId);
          if (agent != null && agent.id == terminal && program != null) {
            final went = await _wentIn(
              agent,
              program.compactLine,
              sent: handed.typedAt,
              after: record.liveTerminal?.placeAt(handed.typedIn),
              reports: handed.reportsAt,
              midTurn: null,
            );
            if (went == _Went.inBox) _pressWaiting(terminal);
            if (went != _Went.nowhere) {
              return _settleAsk(chatId, terminal, ask);
            }
          }
        }
        _report(chatId, m.NotTyped(terminal, ask: ask, waits: false));
      }());
    });
  }

  /// Tells chat [chatId]'s record the latest compaction's line its
  /// transcript holds past where [compaction]'s `/compact` was handed to
  /// [terminal] (S165's settling; compaction.md, its fourth proof). Returns
  /// whether it holds one; false when it can't be read.
  Future<bool> _compactedSince(
    int chatId,
    String terminal,
    m.CompactionRec compaction,
  ) async {
    final read = readSince;
    final live = _moves.recordOf(chatId)?.liveTerminal;
    if (read == null || live == null) return false;
    try {
      for (final event in (await read(
        chatId,
        after: live.placeAt(compaction.typedIn),
      )).reversed) {
        if (event is! TailItems) continue;
        final line = event.items
            .where(
              (item) =>
                  item.kind == ChatItemKind.compaction &&
                  // One a server before S674 handed goes by its date.
                  (compaction.typedIn != null ||
                      !item.at.isBefore(compaction.typedAt!)),
            )
            .lastOrNull;
        if (line == null) continue;
        _report(
          chatId,
          m.Compacted(terminal, at: line.at, place: event.places[line.id]),
        );
        return true;
      }
    } on ReadsOver {
      rethrow;
    } on Object catch (error) {
      _log('could not read chat $chatId\'s transcript to settle: $error');
    }
    return false;
  }

  /// The history of the compactions the records typed, which each record's
  /// store writes with it (compaction.md, One path): the compactor's, set
  /// once it's made. None is kept without it.
  CompactionLog? compactionLog;

  /// Types `/compact` into [terminal] for chat [chatId]'s record's
  /// compaction, its [ask] (§22), starting no turn, in its agent's lane,
  /// after what holds it (a pull of its queue, a paste going in): its
  /// second look ([_mayGoIn]) and its handoff come right before it goes
  /// in, and one that may no longer go in goes back to what waits.
  /// Handed to hc, its record dates it so, and its store keeps it in the
  /// compactions' history, which its line's cause is read from (S190).
  /// Every agent's is its bare `/compact`, its asks' foci a note once it
  /// compacted ([_focusNote]; S483 A).
  Future<void> _typeCompact(
    int chatId,
    String terminal, {
    required int? ask,
  }) async {
    try {
      await _inLane(
        terminal,
        () async {
          final compaction = _moves
              .recordOf(chatId)
              ?.compactions
              .where((it) => it.ask == ask)
              .firstOrNull;
          if (compaction != null && !_mayGoIn(chatId, compaction.id)) {
            if (ask != null) {
              _report(chatId, m.NotTyped(terminal, ask: ask, waits: false));
            }
            throw const _NotNow();
          }
          final program = programOf(
            _chats[chatId]?.agentKind ?? AgentKind.unknown,
          );
          if (program == null) {
            throw refusal(
              AgentErrorKind.invalid,
              'chat $chatId\'s agent isn\'t one this server runs',
              says: 'Its agent doesn\'t run in Ruddr.',
            );
          }
          // Handed to hc from here: its compaction is dated so, its
          // limit counted from now.
          if (ask != null) {
            _report(
              chatId,
              m.Handed(
                terminal,
                ask: ask,
                at: _now().toUtc(),
                place: placeOf?.call(chatId),
              ),
            );
          }
          try {
            return await _send(terminal, program.compactLine);
          } on HcException catch (error) {
            // Refused as its launch still starts: again in a moment, as a
            // held message is ([_typeHeld]), through its record.
            if (ask == null ||
                error.kind != 'unavailable' ||
                !_justLaunched(terminal)) {
              rethrow;
            }
            await Future<void>.delayed(firstTaskRetry);
            _report(chatId, m.NotTyped(terminal, ask: ask, waits: false));
            throw const _NotNow();
          }
        },
        ask: ask,
        startsTurn: false,
      );
    } on _NotNow {
      // Back to what waits, its record told: it goes in at its next rest.
      return;
    } on Object catch (error) {
      // hc's answer lost, it may have gone in: its evidence tells, else
      // the lane's settling, as before (S165).
      if (ask != null && !_refused(error)) _settleAsk(chatId, terminal, ask);
      // Told once its record took the refusal.
      await _moves.idleOf(chatId);
      _log('could not compact chat $chatId: $error');
    }
  }

  /// Whether [terminal] started within [attentionAfter], while hc may still
  /// refuse what's typed there as its launch starts (§8.3).
  bool _justLaunched(String terminal) =>
      switch (gateway.terminals[terminal]?.createdMs) {
        final at? =>
          _now().difference(DateTime.fromMillisecondsSinceEpoch(at)) <
              attentionAfter,
        null => false,
      };

  /// The second look at chat [chatId]'s compaction [id], right before its
  /// `/compact` goes in, in its agent's lane (compaction.md, One path): its
  /// record still asks it, and its agent rests as it needs, so a message
  /// that came in meanwhile keeps it out of the turn that message starts.
  /// The idle rule's stretch and the switch are its record's to tell, as
  /// it waits (Rules).
  bool _mayGoIn(int chatId, int id) {
    final record = _moves.recordOf(chatId);
    final it = record?.compactions.where((each) => each.id == id).firstOrNull;
    return record != null &&
        it != null &&
        it.phase == m.CompactionPhase.asked &&
        record.restsFor(it);
  }

  /// Keeps first, ahead of what its compaction held, the foci of chat
  /// [chatId]'s coordinator's compaction, as a note, once it compacted
  /// (S165, S483 A): every agent's `/compact` goes bare, so a focus of any
  /// lines and length reaches it whole. Those a `/compact` took before
  /// S483 ([m.CompactionRec.typedFoci]) stay out of it.
  void _focusNote(int chatId, m.CompactionRec compaction) {
    final rest = compaction.foci.skip(compaction.typedFoci).toList();
    if (rest.isEmpty) return;
    final note = typedNote([
      compactedFocus,
      for (final focus in rest) ...focus.split('\n'),
    ]);
    unawaited(
      keepFirstWith(chatId, [note], (_, _) async {}).catchError((Object error) {
        _log('could not keep chat $chatId\'s compaction focus: $error');
      }),
    );
  }

  /// The machine's timers by chat, move and attempt: a stale one's move is
  /// refused as stale anyway.
  final _timers = <(int, String, int), Timer>{};

  /// Ends [terminal], chat [chatId]'s, as its record asks, as Stop ends
  /// one: its program, then its terminal, once it ended or [stopWait] has
  /// passed (S104). Its end comes back as hc reports it. One a pause or a
  /// move ends keeps first what it ran with, its turn ended and nothing
  /// more typed: its resume passes it (S48). One hc refused to end, or that
  /// runs on after it, is ended again after [stopWait], while its record
  /// waits for it (S753).
  Future<void> _endTerminal(int chatId, String terminal) async {
    // Its removal is this end's from here, for whoever else would remove
    // it ([_removeEnded]), as a pause's paused entry does (L495).
    final removed = _ownEnds[terminal] = Completer<bool>();
    var removes = false;
    try {
      final record = _moves.recordOf(chatId);
      if (record?.openPause != null || record?.openMove != null) {
        await _keepChoices(chatId);
      }
      // What a pull of its queue took out is in it again, or waits, by then
      // (S934).
      if (record?.openPause?.by != null || record?.openMove != null) {
        await _pulls[terminal]?.timeout(stopWait, onTimeout: () {});
      }
      // A try on another subscription (S204) takes Claude's queue along.
      if (record?.openMove case final move?
          when move.kind == m.MoveKind.tryAgain && move.stops == terminal) {
        await _takeQueueAlong(chatId, terminal);
      }
      // So does a pause at its agent's step (S699), with all its agent was
      // typed and hasn't taken: it waits for its resume.
      if (record?.openPause?.by != null) {
        await _takeUntakenAlong(chatId, terminal);
      }
      // A turn that met its goal, or gave it up, ends as it's told so: its
      // record has that before its terminal goes, whose word stands then. So
      // with a read of its goal under way: one begun before you stopped that
      // goal could tell it going as the terminal ends, and the read after it,
      // which tells it stopped, come once no terminal is there to take it. A
      // read that doesn't come back keeps no terminal past [stopWait], as its
      // program doesn't: its record goes by what it last heard.
      if (record?.openPause != null &&
          ((record?.latestTerminal?.goalGoing ?? false) ||
              (goalReading?.call(chatId) ?? false))) {
        try {
          await goalRead?.call(chatId).timeout(stopWait);
        } on TimeoutException {
          _log(
            'chat $chatId\'s goal wasn\'t read within '
            '${stopWait.inSeconds} s: it stops as its record has it',
          );
        }
        // Told here too: a first read that finds no goal tells of no change.
        goalMoved(chatId);
      }
      // Gone meanwhile, as its end asked again ended it (hc back): nothing
      // left to end.
      if (gateway.terminals[terminal] == null) {
        removes = true;
        return;
      }
      try {
        await gateway.endTerminal(
          terminal,
          within: stopWait,
          leftovers: leftovers,
        );
        removes = true;
      } on HcException catch (error) {
        // Gone already: its end is its removal, the server's own.
        if (error.kind != 'not_found') rethrow;
        removes = true;
        _report(chatId, m.ProcessEnded(terminal, killed: true));
      }
    } finally {
      // One it didn't remove is anyone's to remove again, and one hc no
      // longer lists is no one's.
      if ((!removes || gateway.terminals[terminal] == null) &&
          identical(_ownEnds[terminal], removed)) {
        _ownEnds.remove(terminal);
      }
      removed.complete(removes);
      if (!removes) {
        _againLater(terminal, () {
          if (!(gateway.terminals[terminal]?.live ?? false)) {
            unawaited(_removeEnded(terminal));
            return;
          }
          final record = _moves.recordOf(chatId);
          if (record != null &&
              record.waitsForEnd &&
              record.liveTerminal?.address == terminal) {
            unawaited(_runLogged(chatId, m.EndTerminal(terminal)));
          }
        });
      }
    }
  }

  /// Stops following hc, and ends the fleet streams, once what was read of
  /// the chats' answers is written (S82): once, as the server's stop asks
  /// it, a close after the first awaiting it (S216).
  Future<void> close() => _closing ??= _close();
  Future<void>? _closing;

  Future<void> _close() async {
    _closed = true;
    if (!_stopping.isCompleted) _stopping.complete();
    // What waits in an agent's box for a permission stays there, for the
    // next start to press its Enter (S661).
    _wordsIn.close();
    _panels.close();
    // A send the stop breaks off stays saved, for the next start (S307).
    sendOnce.stop();
    // What else runs terminals in hc ends meanwhile, before its connection
    // stops ([beforeHcStops]).
    final others = (beforeHcStops?.call() ?? Future<void>.value()).catchError(
      (Object error) =>
          _log('what ends before hc\'s connection failed: $error'),
    );
    // Each session coming in stops waiting, its row kept for the next
    // start (S100).
    await Future.wait([
      for (final waiting in _comingWaits.toList())
        waiting.then<void>((_) {}, onError: (Object _) {}),
    ]);
    await Future.wait(_answerReads.values.toList());
    stopLoading();
    await _changes?.cancel();
    // An end of what a terminal left, under way, goes on to its KILL.
    await _leftoversFollowed?.cancel();
    await leftovers?.settled;
    // Nothing from hc squares the records any more.
    if (!_ready.isCompleted) {
      _ready.completeError(
        AgentException(
          kind: AgentErrorKind.unavailable,
          message: 'the server stopped before its state was whole',
        ),
      );
    }
    // Taken out before any is waited for, as what lets them go on takes them
    // out too ([_whole]; S930).
    final beforeWhole = [..._beforeWhole];
    _beforeWhole.clear();
    for (final subscription in beforeWhole) {
      await subscription.cancel();
    }
    for (final retry in _askRetries.values) {
      retry.cancel();
    }
    _askRetries.clear();
    for (final dialog in _dialogs.values) {
      dialog.timer.cancel();
    }
    _dialogs.clear();

    for (final timer in [
      ..._settles.values,
      ..._endsAgain.values,
      for (final it in _listens.values) it.timer,
    ]) {
      timer.cancel();
    }
    _settles.clear();
    _listens.clear();
    _endsAgain.clear();
    _held.clear();
    _notSent.clear();
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
    await others;
    await gateway.stop();
    // Once nothing from hc starts one, each move under way is stored, with
    // its record (S168).
    await _moves.close();
    // And each session a launch named is on its row (S218), and each run
    // of tries as it ended (S244).
    await Future.wait(_namedWrites.values.toList());
    await Future.wait(_lostConnectionWrites.values.toList());
    await _fleet.close();
    await _diskMoves?.cancel();
    await _liveLines.close();
    await _limitMenus.close();
    await _subscriptionPicks.close();
    await _picksMade.close();
    await _pins.close();
    await _heldGone.close();
    await _freshOwed.close();
    await _handoverOwed.close();
    await _notSentOwed.close();
    await _linesGone.close();
    await _lanesAnswered.close();
    await _readyChats.close();
    await _handedBack.close();
    await _yoursIn.close();
    await _yourTasks.close();
    await _resynced.close();
    await _pauseAllMoves.close();
    await _chatChanges.close();
    await _linksRemoved.close();
    await _chats.close();
    await _draftChanges.close();
    await _comingIn.close();
    await sendOnce.close();
    // What it began reading and writing is in before it stops (S216): the
    // choices a pause reads, and the writes of rows and rules nothing
    // awaits, those a read under way makes too.
    while (!_choiceReads.isIdle || _writes.isNotEmpty) {
      await _choiceReads.idle;
      await Future.wait(_writes.toList());
    }
    _stopped = true;
    await keepLog();
  }

  /// How the agents' log stands behind every other write (S811).
  final OwnWrites? ownWrites;

  /// Writes the rows of the agents' log that wait still (S811;
  /// [AgentRows]).
  Future<void> keepLog() => _rows.keepLog();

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

  /// The members of the team chat [coordinatorChatId] coordinates, among
  /// [chats], in their order (S711; [ChatRows.membersOf]).
  List<Chat> membersOf(int coordinatorChatId) =>
      _chats.membersOf(coordinatorChatId);

  /// The chats that go as chat [chatId] is deleted (S101; agents.md,
  /// Delete), archived or not: a coordinator's members first, then itself;
  /// none for one this server doesn't have.
  List<int> goingWith(int chatId) => switch (_chats[chatId]) {
    null => const [],
    final chat => [
      if (chat.coordinatorChatId == null)
        for (final member in membersOf(chatId)) member.id!,
      chatId,
    ],
  };

  /// Those of [membersOf] named [name] (S711).
  List<Chat> membersNamed(int coordinatorChatId, String name) =>
      _chats.membersNamed(coordinatorChatId, name);

  /// The scope an agent's own calls carry, as [authenticate] finds them
  /// (S446): what a class that requires a login takes besides a paired
  /// app's, which no owner's call takes ([OwnerVoice.check]).
  static const agentScope = Scope('agent');

  /// The chat whose token [token] is, as its `ruddr` sends it with each
  /// call (S446), its scope [agentScope], while its agent is live or
  /// paused, as a token works then alone (§20): a paused chat's row says
  /// so, as its agent runs nothing; none for a token of no chat of this
  /// server's, nor of a chat whose agent ended, nor while the agents can't
  /// be read. Serverpod's authentication handler, after a paired app's
  /// (Pairing.authenticate).
  Future<AuthenticationInfo?> authenticate(String token) async {
    try {
      await untilRead();
    } on AgentException {
      return null;
    }
    final chat = chatOfToken(token);
    if (chat == null) return null;
    final live = agentOf(chat.id!)?.live ?? false;
    if (!live && _stateOf(chat.id).pausedAt == null) return null;
    return AuthenticationInfo(
      'chat:${chat.id}',
      {agentScope},
      authId: 'chat:${chat.id}',
    );
  }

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

  /// Tells chat [chatId]'s record a turn of its agent failed as
  /// [interruption] says (S146; AutoResume): Interrupted, its try timed by
  /// it. A chat with no live terminal hears nothing.
  Future<void> turnFailed(int chatId, Interruption interruption) async {
    final live = _moves.recordOf(chatId)?.liveTerminal;
    if (live == null) return;
    await _moves.ask(chatId, m.TurnFailed(live.address, interruption));
  }

  /// Keeps [interruption] on chat [chatId]'s open interruption (S146;
  /// AutoResume's bookkeeping: its next try, its attempts, its wait for
  /// you), as its record has it. Null, or a record with none open, keeps
  /// nothing: its record closes its interruption itself, as its pause, its
  /// fresh start or a turn that gets through does.
  Future<void> setInterruption(
    int chatId,
    Interruption? interruption, {
    bool lifts = false,
  }) async {
    final open = _moves.recordOf(chatId)?.openInterruption;
    if (interruption == null || open == null) return;
    await _moves.ask(
      chatId,
      m.InterruptionKept(open.id, interruption, lifts: lifts),
    );
  }

  /// The models [kind]'s plan is known to leave out (S743;
  /// [ModelLists.notInPlan]), by the names the agent gives them: each one a
  /// chat of its stands refused on ([m.AgentRecord.onModelNotInPlan]), until
  /// you pick it another.
  Set<String> _modelsNotInPlan(AgentKind kind) => {
    for (final chat in _chats.values)
      if (chat.agentKind == kind)
        if (_moves.recordOf(chat.id!) case final record?
            when record.onModelNotInPlan)
          ?record.interruption?.model,
  };

  /// Drops chat [chatId]'s interruption, of a turn nobody asked for (S782;
  /// [m.NobodyAsked]): its agent rests, and nothing of it is resumed.
  Future<void> dropUnasked(int chatId) async =>
      _moves.ask(chatId, const m.NobodyAsked());

  /// Whether chat [chatId]'s interruption's try comes back on a new
  /// process, its session as it ran, typing nothing into the one it ends:
  /// one switching to another subscription, which takes its credential
  /// (S204); one its login stopped, of an agent that stays at its own
  /// sign-in once its login works again (S318; AgentProgram.staysAtSignIn);
  /// and one on a model its plan doesn't include, whose launch takes the
  /// model you picked, as its process holds its agent's own screen of it
  /// (S506).
  bool triesOnNewProcess(int chatId) {
    final interruption = _moves
        .recordOf(chatId)
        ?.openInterruption
        ?.interruption;
    if (interruption == null) return false;
    if (interruption.switchingTo != null ||
        interruption.cause == InterruptionCause.notInPlan) {
      return true;
    }
    final kind = chat(chatId)?.agentKind;
    return interruption.cause == InterruptionCause.login &&
        kind != null &&
        (programOf(kind)?.staysAtSignIn ?? false);
  }

  /// Asks chat [chatId]'s interruption's try now (S146; AutoResume): its
  /// record types "Continue where you stopped." into its live session once
  /// its turn has ended and nothing waits, else relaunches it on its
  /// session; one that waits for you is your Resume's. With [newProcess],
  /// or as [triesOnNewProcess] says, it comes back on a new process, as
  /// a login's try does for an agent whose login's status Ruddr reads
  /// (S371): that process reads the stored login again. Returns whether its
  /// record took it.
  Future<bool> tryAgain(int chatId, {bool newProcess = false}) async {
    final record = _moves.recordOf(chatId);
    final waits = switch (record?.stand) {
      m.Stopped(why: m.StopWhy.gaveUp) => true,
      _ => false,
    };
    final m.AgentMove move = waits
        ? m.Resume(pull: _pullRead)
        : m.NextTry(restart: newProcess || triesOnNewProcess(chatId));
    final took = await _moves.ask(chatId, move) is m.Moved;
    // Its note's typing, once hc answered it, as the try waited before:
    // one hc refused didn't go in.
    final typed = await _tries[chatId] ?? true;
    return took && typed;
  }

  /// Each chat's try's note going in, by chat, while it does: whether hc
  /// took it.
  final _tries = <int, Future<bool>>{};

  /// Says chat [chatId]'s interruption waits for you since [at] (S146),
  /// auto resume's time: its record tries it no more until you resume it.
  Future<void> giveUp(int chatId, {DateTime? at}) async {
    await _moves.ask(chatId, m.GiveUp(at: at?.toUtc()));
  }

  /// Tells chat [chatId]'s record what its live terminal's transcript said
  /// ([of], given that terminal's address): its turn's end, its
  /// compaction's line (S156, Resting means settled). A chat with no live
  /// terminal hears nothing.
  void tellTurn(int chatId, m.TerminalMove Function(String terminal) of) {
    final live = _moves.recordOf(chatId)?.liveTerminal;
    if (live == null) return;
    _report(chatId, of(live.address));
  }

  /// What chat `chatId`'s agent in `terminal`, live or lost, left running
  /// in the background, and the wakes it set for itself that haven't come,
  /// as the transcript hc labels that terminal with tells now, or `on`, the
  /// one its record says it was on last, for one hc lists no more (S58,
  /// S452, S707; TranscriptService's): the list's, set once it's made. Null
  /// for none named yet; none read without it.
  Future<LeftRunning?> Function(int chatId, String terminal, {String? on})?
  leftRunning;

  /// The commands and the runs of its subagents that the turn open at the
  /// end of chat `chatId`'s transcript still ran there, but what it `waited`
  /// on you to allow, and what you `denied` it (S699, S744;
  /// TranscriptService's): the list's, set once it's made. None without it.
  Future<List<LeftRun>> Function(
    int chatId, {
    m.WaitedFor? waited,
    List<m.WaitedFor> denied,
  })?
  callsAtEnd;

  /// Each chat's newest read of its background commands begun: its
  /// number, and what it returns.
  final _backgroundReads = <int, ({int number, Future<RunsNow?> told})>{};

  /// Reads what chat [chatId]'s live terminal's process runs in the
  /// background now, and tells its record all of it, every one (S239;
  /// BackgroundRead): of the commands its agent's transcript shows running,
  /// those the process started, from hc's creation of its terminal on; and
  /// of the wakes it shows set, its ScheduleWakeup's that the process set,
  /// as its commands, and its crons, every one, which a resume brings back
  /// (S452). One
  /// its record held that the read doesn't show ends there, whatever end it
  /// missed, as a restart's or a session switch's; and one an earlier
  /// process left, its end never written, as a relaunch's over the same
  /// transcript, is none: its process took it with it.
  ///
  /// The one way its record hears its tasks: at its tail's start, at each
  /// line and at a switch (ChatList), once a restart squared its record
  /// with hc, and before a launch at its rest is asked (Relaunches). A read
  /// tells only while it's the newest begun, of the terminal and the
  /// transcript it began on: one a later read overtook tells nothing, and
  /// returns what that one does; one a switch or a new terminal overtook
  /// tells nothing either.
  ///
  /// Returns all that runs under that process now, its subagents at work
  /// among them, which its record counts but those its turn waits for
  /// ([LeftRun.counted]), oldest first, as the row shows them, once its record
  /// took them; none with no live terminal; null for a read a switch or a new
  /// terminal overtook, or that failed.
  Future<RunsNow?> readBackground(int chatId) {
    final read = leftRunning;
    final live = _moves.recordOf(chatId)?.liveTerminal;
    if (read == null || live == null) {
      return Future.value((
        runs: const <LeftRun>[],
        ran: const <RanRun>[],
        transcript: null,
        since: _now(),
      ));
    }
    final number = (_backgroundReads[chatId]?.number ?? 0) + 1;
    final told = _readBackground(chatId, number, live.address, read);
    _backgroundReads[chatId] = (number: number, told: told);
    return told;
  }

  /// Read [number] of chat [chatId]'s background commands, on [terminal],
  /// by [read] ([readBackground]).
  Future<RunsNow?> _readBackground(
    int chatId,
    int number,
    String terminal,
    Future<LeftRunning?> Function(int chatId, String terminal) read,
  ) async {
    String? transcript() =>
        gateway.terminals[terminal]?.labels['ruddr.transcript'];
    final from = transcript();
    final LeftRunning left;
    try {
      // One whose transcript hc names none yet runs none.
      left =
          await read(chatId, terminal) ??
          (
            commands: const <BackgroundCommand>[],
            wakes: const <PendingWake>[],
            runs: const <LeftRun>[],
            ran: const <RanRun>[],
            overAt: null,
          );
    } on Object catch (error) {
      // A read that failed tells nothing: its record waits for the next.
      _log.couldNot('read chat $chatId\'s background commands', error);
      return null;
    }
    final newest = _backgroundReads[chatId]!;
    if (newest.number != number) return newest.told;
    if (_moves.recordOf(chatId)?.liveTerminal?.address != terminal ||
        transcript() != from) {
      return null;
    }
    final work = _leftBy(chatId, terminal, left);
    final created = gateway.terminals[terminal]?.createdMs;
    try {
      await _moves.ask(
        chatId,
        m.BackgroundRead(
          terminal,
          running: work.running,
          wakes: work.wakes,
          crons: work.crons,
          createdAt: created == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(created, isUtc: true),
        ),
      );
    } on Object catch (error) {
      _log('chat $chatId\'s backgroundRead wasn\'t kept: $error');
    }
    final since = _createdOf(chatId, terminal);
    return (
      runs: [
        for (final run in left.runs)
          if (run.newestAt.millisecondsSinceEpoch >= since) run,
      ],
      ran: left.ran,
      transcript: from,
      since: DateTime.fromMillisecondsSinceEpoch(since, isUtc: true),
    );
  }

  /// What [left] shows chat [chatId]'s terminal [terminal]'s process left
  /// running ([readBackground]; S239, S452): of its commands and its
  /// ScheduleWakeup's wakes, those the process started ([_createdOf]); and
  /// its session's crons, every one, which a resume brings back.
  m.WorkLeft _leftBy(int chatId, String terminal, LeftRunning left) {
    final created = _createdOf(chatId, terminal);
    return (
      running: {
        for (final run in left.runs)
          if (run.counted && run.newestAt.millisecondsSinceEpoch >= created)
            taskOf(run.command, subagent: run.isSubagent),
      },
      wakes: {
        for (final (:cron, :due, :since) in left.wakes)
          if (cron == null &&
              due != null &&
              since.millisecondsSinceEpoch >= created)
            due.toUtc().toIso8601String(),
      },
      crons: {for (final (:cron, due: _, since: _) in left.wakes) ?cron},
    );
  }

  /// When hc created chat [chatId]'s terminal [terminal], as hc tells it,
  /// else as its record kept it from its reads ([m.TerminalRec.createdAt]),
  /// as for one a restart lost: what its process started comes after. 0 for
  /// none known.
  int _createdOf(int chatId, String terminal) =>
      gateway.terminals[terminal]?.createdMs ??
      _moves
          .recordOf(chatId)
          ?.terminalAt(terminal)
          ?.createdAt
          ?.millisecondsSinceEpoch ??
      0;

  /// A background command's task, as its record counts it: when it
  /// started and what it runs, nothing for one nothing names yet (S336); and
  /// where it's a [subagent] (S977), that, after when, so that a version from
  /// before still reads its name.
  static String taskOf(BackgroundCommand command, {bool subagent = false}) =>
      '${command.since.toUtc().toIso8601String()}'
      '${subagent ? m.subagentTaskMark : ''} ${command.command ?? ''}';

  /// What chat [chatId]'s record holds running in the background on its
  /// live terminal, oldest first: each task's command, as its row shows it
  /// ([taskOf]).
  List<String> backgroundRunning(int chatId) =>
      _oldestFirst(_moves.recordOf(chatId)?.liveTerminal?.tasks);

  /// Those, the commands apart from the subagents (S977).
  ({List<String> commands, List<String> subagents}) workLeftBy(int chatId) =>
      _workOf(_moves.recordOf(chatId)?.liveTerminal?.tasks);

  /// Tells chat [chatId]'s record its transcripts were read since the
  /// server started (S133, S233): its live terminal's turns as they told
  /// them; one with none, or whose live one is [lost], which hc ran no
  /// more as the read began, its loss told before this, whether its
  /// session's transcript ends [atRest] once that terminal was lost, and,
  /// for a loss whose restart waits on this read
  /// ([m.TerminalRec.lossUnread]), what its agent left running there, read
  /// from it now (S452; [leftRunning]): what ended, or was set, while the
  /// server was down included, which decide that restart. Its record says
  /// whether it waits as that loss is stored: a read that began while it
  /// was being stored is told as one not made for it
  /// ([m.TranscriptsRead.forLoss]), and the read made for it decides. A
  /// terminal that ended, or a loss decided before, has its transcript read
  /// for nothing more. One at rest says where its agent ended its turn by
  /// itself ([endedIn]; S852); one not, where the turn open there began, where
  /// it was read ([turnIn]; S732). Returns once its record took it.
  Future<void> tellTurnsRead(
    int chatId, {
    String? lost,
    bool? atRest,
    TranscriptPlace? endedIn,
    TranscriptPlace? turnIn,
  }) async {
    final record = _moves.recordOf(chatId);
    final live = record?.liveTerminal;
    if (live != null && live.address != lost) {
      _report(chatId, m.TurnsRead(live.address));
      return;
    }
    final read = leftRunning;
    final waits = switch (record?.latestTerminal) {
      final t? => t.address == lost && !t.live && t.lossUnread,
      null => false,
    };
    m.WorkLeft? left;
    if (lost != null && atRest != null && read != null && waits) {
      try {
        final on = record?.latestTerminal?.transcripts.lastOrNull;
        if (await read(chatId, lost, on: on) case final found?) {
          left = _leftBy(chatId, lost, found);
        }
      } on ReadsOver {
        rethrow;
      } on Object catch (error) {
        // A read that failed tells nothing: its record's stands.
        _log('chat $chatId\'s work left running wasn\'t read: $error');
      }
    }
    // What the turn a pause cut there still ran, which its resume names
    // (S699).
    final cut = record?.pauses.where((it) => it.cuts).lastOrNull;
    final calls = atRest == false && waits
        ? await _callsCut(
            chatId,
            cut,
            ended: record?.latestTerminal,
          )
        : const <String>{};
    // Read again only for one its record had under way, as it may have been met
    // while the server was down: a goal's first read reads its transcript whole.
    final goalGoing =
        waits && lost != null && (record?.latestTerminal?.goalGoing ?? false)
        ? await _goalLeftGoing(chatId)
        : null;
    await _told(
      chatId,
      m.TranscriptsRead(
        lost: lost,
        atRest: atRest,
        endedIn: endedIn,
        turnIn: turnIn,
        left: left,
        calls: calls,
        goalGoing: goalGoing,
        forLoss: waits,
      ),
    );
  }

  /// Tells chat [chatId]'s record that the read of its transcript once hc
  /// lost its terminal [lost] gave no answer (S452; [m.LossUnread]): that
  /// loss's restart goes by what its record last heard. Returns once its
  /// record took it.
  Future<void> tellLossUnread(int chatId, String lost) =>
      _told(chatId, m.LossUnread(lost));

  /// Asks [move] of chat [chatId]'s record for what it tells, as
  /// [_report] does, and returns once its record took it.
  Future<void> _told(int chatId, m.AgentMove move) async {
    if (_moves.recordOf(chatId) == null) return;
    try {
      await _moves.ask(chatId, move);
    } on Object catch (error) {
      _log('chat $chatId\'s ${move.name} wasn\'t kept: $error');
    }
  }

  /// Tells chat [chatId]'s record whether Claude's queue holds what was
  /// typed ([queued]), once each time it changes for its live terminal.
  void tellQueue(int chatId, {required bool queued}) {
    final live = _moves.recordOf(chatId)?.liveTerminal;
    if (live == null) return;
    // While a move of its is on its way, its record may not have the last one
    // told yet: a message queued and out again in one read.
    if (live.queued == queued && !_moves.isMoving(chatId)) return;
    _report(chatId, m.Queued(live.address, queued: queued));
  }

  /// Tells chat [chatId]'s record its context read [tokens] now (S175): a
  /// reading below the one before it, both read once its `/compact` was
  /// handed to hc, with none typed between, is that compaction's evidence,
  /// as its record reads it.
  void contextRead(int chatId, int tokens) {
    final now = _now();
    final before = _readings[chatId];
    _readings[chatId] = (tokens: tokens, at: now);
    if (before == null || tokens >= before.tokens) return;
    final typed = _moves.recordOf(chatId)?.typedCompaction?.typedAt;
    if (typed == null || before.at.isBefore(typed)) return;
    tellTurn(chatId, m.ContextDropped.new);
  }

  /// Each chat's last reading of its context, and when the server read it
  /// ([contextRead]).
  final _readings = <int, ({int tokens, DateTime at})>{};

  /// The chat [agentId], an hc terminal, is the agent of, as its lane
  /// reports to.
  int? _chatOfAgent(String agentId) => switch (gateway.terminals[agentId]) {
    final terminal? => chatIdOf(terminal),
    null => _views[agentId]?.chatId,
  };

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
  /// message of yours goes in (L103, S335), until [going] says it's in;
  /// with [going], it is such a message, and what comes after it waits for
  /// it so, from its typing, [pasteHold] at most, whatever hc answers. A turn
  /// [ask]'s record is told the [form] its line will read as first (S207), and
  /// the words nothing else keeps, [said] (S853), but where its own move
  /// [stored] both.
  Future<T> _inLane<T>(
    String agentId,
    Future<T> Function() type, {
    bool startsTurn = true,
    bool pulling = false,
    _GoingIn? going,
    int? ask,
    String? form,
    String? send,
    m.Said? said,
    int? held,
    bool stored = false,
    bool moveNote = false,
  }) {
    // Its record keeps the turn ask's line by its form before hc types it
    // (S207): what proves its own turn, once its transcript holds it, and
    // the send it types, handed on, which its line proves typed (S307). It
    // is stored once what holds the lane lets go, a pull or a message
    // going in, and hc is asked to type it once it's stored: no stop
    // between hc's typing and the record's write leaves the ask without
    // its form, nor the send unhanded, and none while the lane is held
    // leaves a send handed on that hc was never asked to type.
    // Its store let go as the server stopped first: nothing goes to hc.
    var unstored = false;
    if (ask != null && form != null && !stored) {
      _storeSending(
        agentId,
        ask,
        form,
        send: send,
        said: said,
        held: held,
        moveNote: moveNote,
        after: pulling ? null : _laneHeld(agentId),
        onStopped: () => unstored = true,
      );
    }
    _unanswered[agentId] = (_unanswered[agentId] ?? 0) + 1;
    final typing = _Typing(_now());
    if (startsTurn) (_typings[agentId] ??= []).add(typing);
    // Up to its first wait now: the call is written to hc in this order,
    // after a pull, a message going in or a form being stored that came
    // first.
    final byPull = _pulls[agentId] != null || _pastes[agentId] != null;
    final before = pulling ? null : _laneHeld(agentId);
    // When its call goes to hc, after what held the lane: its watch's
    // hold counts from there (S335).
    final calling = Completer<void>();
    Future<T> call() {
      if (!calling.isCompleted) calling.complete();
      return unstored ? _stoppedFirst<T>() : _sent(agentId, type);
    }

    final waiting = Stopwatch()..start();
    final typed = before == null
        ? call()
        : before.then((_) {
            CallTiming.addLock('an agent\'s typing', waiting.elapsed);
            return call();
          });
    // Held by a form's store alone, it went to the lane already: a pull
    // that comes now waits for its answer, as for one sent.
    if (before != null && !byPull) _owed(agentId, typed);
    // Going in, it holds the lane from its typing, whatever hc answers
    // (L103, S335): what comes after it waits for it.
    if (going != null) {
      going.ask = ask;
      final end = _goIn(agentId, going, typed, calling: calling.future);
      void holds(Future<void> until) {
        // One of a pull's own goes in ahead of what waits for that pull, whose
        // hold stands: what comes after both waits for both (S934).
        final waits = pulling ? _pastes[agentId] : null;
        final held = waits == null ? until : Future.wait([waits, until]);
        _pastes[agentId] = held;
        unawaited(
          Future.wait([?waits, end]).whenComplete(() {
            if (identical(_pastes[agentId], held)) _pastes.remove(agentId);
          }),
        );
      }

      // While it waits in its box it holds nothing (S661): what comes after
      // is refused there ([WordsIn.behind]), never left waiting with it.
      going.onEntering = () => holds(end);
      holds(Future.any([end, going.inBox]));
    }
    // Its record hears what came of it (S168): the lane's answer to its
    // ask, or, with none, a turn that came another way, from its hand-off
    // on, as its typing dates it, so a transcript's end of it that comes
    // before hc's answer ends it.
    final chatId = _chatOfAgent(agentId);
    if (ask == null && startsTurn) _report(chatId, m.Typed(agentId));
    unawaited(
      typed
          .then<void>(
            (_) {
              // Typed: what came before it no longer tells the newest.
              final typings = _typings[agentId];
              final index = typings?.indexWhere((t) => identical(t, typing));
              if (index != null && index > 0) typings!.removeRange(0, index);
              if (ask != null) {
                _report(chatId, m.LaneAnswered(agentId, ask: ask));
              }
            },
            onError: (Object error) {
              if (ask != null && _refused(error)) {
                _report(
                  chatId,
                  m.NotTyped(agentId, ask: ask, blocked: _asksYou(error)),
                );
              } else if (ask != null && form != null) {
                // hc's answer lost, its message may have gone in: typed as
                // far as the lane can tell, the turn ask stays open for its
                // own line or a later take to prove (S207), and what's held
                // goes in after it.
                _report(
                  chatId,
                  m.LaneAnswered(agentId, ask: ask, unsure: true),
                );
              } else if (startsTurn && _refused(error)) {
                // Refused, it began no turn.
                _report(chatId, m.TurnEnded(agentId));
              }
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
  /// a pull of its queue (S57), a message of yours going in (L103, S335)
  /// and a turn ask's form being stored (S207); null for nothing.
  Future<void>? _laneHeld(String agentId) =>
      switch ([?_pulls[agentId], ?_pastes[agentId], ?_storing[agentId]]) {
        [] => null,
        [final one] => one,
        final both => Future.wait(both),
      };

  /// [going], typed into [agentId] by the call that [calling] says went
  /// to hc and [typed] answers, holds the lane from that call until
  /// [going]'s chat's transcript holds its line or its enqueue
  /// ([_wentInBy]), [pasteHold] at most (L103, S335), whatever hc
  /// answers meanwhile. Every [pasteEvery] from the call, the agent's
  /// screen is read, and Enter is pressed again only once the one before is
  /// proven lost ([EnterPressed.lost], S653), its agent's box holding the
  /// message, its `[Image #N]` and its words, with no `Pasting…` under it:
  /// never because nothing has shown yet, as its agent may have taken it
  /// and ask for a permission by now, which an Enter would answer. It's
  /// pressed at most once every [enterAgainEvery] from hc's answer to the
  /// one before (L426; docs/probes/l103-probe.txt), and never before hc's
  /// first answer, which comes once its paste and its Enter went (S365).
  /// Then one with no images lets go as a read asked for since shows it out
  /// of the box, its paste over: it went in, and its line
  /// follows; a paste of words shows at once, where an image's takes
  /// seconds. Nothing in by then lets go: one a read [pasteEvery] or more
  /// after its last Enter shows still in the box, the hold's last or one
  /// more, is left there ([_GoingIn.leftInBox]), unless its agent, at rest,
  /// began a turn on it, its screen not drawn since; else it stays as it
  /// is. That one more read comes too when no read answered within the hold,
  /// as on a machine too slow to read it then (L504), so a message its box
  /// still holds never stays on its way.
  /// Refused, it holds nothing more, and nor does one whose agent ended: its
  /// last read tells whether its box still held it (S798).
  Future<void> _goIn(
    String agentId,
    _GoingIn going,
    Future<Object?> typed, {
    required Future<void> calling,
  }) async {
    final chatId = going.chatId;
    (_goingIn[chatId] ??= []).add(going);
    // hc's answer: true once it typed it, false once it refused it, which
    // [refused] tells at once.
    bool? answered;
    // Its last Enter, whose loss alone lets another go (S653); null before
    // hc's answer, and once one's answer is lost, which leaves no proof.
    EnterPressed? enter;
    final refusal = Completer<void>();
    unawaited(
      typed.then<void>(
        (answer) {
          answered = true;
          enter = switch (answer) {
            final HcSendResult sent => EnterPressed.typed(sent),
            final EnterPressed before => before,
            _ => null,
          };
        },
        onError: (Object error) {
          // A command's Enter that hc can't tell of: its box alone tells, once
          // a turn would have begun of it (S853).
          if (going.alone && mayHaveDone(error)) {
            answered = true;
            final now = gateway.terminals[agentId];
            enter = EnterPressed(
              turn: now?.turn ?? 0,
              status: now?.status?.state,
            );
            return;
          }
          answered = false;
          refusal.complete();
        },
      ),
    );
    // What the last read showed: it in its box, or not; unknown, null,
    // before a read answered, and once Enter is pressed after it.
    bool? held;
    try {
      await Future.any([calling, refusal.future]);
      if (answered == false) return;
      final watch = Stopwatch()..start();
      Stopwatch? pressed;
      while (!going.isIn && !_closed) {
        // In its box, its first Enter to come once its agent's question is
        // answered (S661): its hold counts from there, whatever was read.
        if (going.entering case final entering?) {
          going.enters();
          await Future.any([entering, going.inTranscript, refusal.future]);
          held = null;
          watch.reset();
          continue;
        }
        final left = pasteHold - watch.elapsed;
        if (left <= Duration.zero) break;
        await Future.any([
          going.inTranscript,
          refusal.future,
          gateway.whileRuns(
            agentId,
            within: left < pasteEvery ? left : pasteEvery,
          ),
        ]);
        if (going.isIn || _closed || answered == false) break;
        // Its box went with its terminal: nothing more comes of it (S798).
        if (!gateway.runs(agentId)) break;
        // What hc answers late, a read or the keys, holds the lane no
        // longer than the hold.
        Duration rest() => pasteHold - watch.elapsed;
        if (rest() <= Duration.zero) break;
        // A read tells of an Enter only when asked for after it (S365).
        final went = answered == true;
        final last = enter;
        final String screen;
        try {
          screen = (await gateway.read(agentId).timeout(rest())).text;
        } on Object {
          continue;
        }
        if (going.isIn) continue;
        last?.read(screen);
        held = going.heldIn(screen);
        if (held != true) {
          if (going.images == 0 && went && !going.lost.pasting(screen)) {
            break;
          }
          continue;
        }
        if (pressed != null && pressed.elapsed < enterAgainEvery) continue;
        // Read before its Enter, which it tells nothing of.
        if (last == null) {
          held = null;
          continue;
        }
        // The look that proves it lost is the one before its Enter (S661).
        final HcSendResult? again;
        try {
          again = await _wordsIn
              .enterIf(
                agentId,
                // Never once this gave up on it, as it may come late.
                (now) =>
                    !going.isIn &&
                    !_closed &&
                    rest() > Duration.zero &&
                    last.lost(now),
              )
              .timeout(rest());
        } on Object catch (error) {
          _log('could not press Enter again in $agentId: $error');
          // None was pressed, so what its last read showed stands.
          if (terminalEnded(error)) break;
          held = null;
          enter = null;
          pressed = Stopwatch()..start();
          continue;
        }
        if (again == null) continue;
        held = null;
        _log('pressed Enter again for what chat $chatId\'s box holds');
        enter = EnterPressed.typed(again);
        // Timed from hc's answer, once it pressed it, refused it or ran out
        // of time, never from the call: a press that reached hc late would
        // bring the next one nearer (L426).
        pressed = Stopwatch()..start();
      }
      if (going.isIn || _closed || answered == false) return;
      // No read answered within the hold, or its last Enter came after the
      // last read: one read, as long after its Enter as a read comes, tells
      // whether the box still holds it, while its agent runs.
      if (held == null && gateway.runs(agentId)) {
        final wait = pressed == null
            ? Duration.zero
            : pasteEvery - pressed.elapsed;
        if (wait > Duration.zero) {
          await Future.any([
            going.inTranscript,
            Future<void>.delayed(wait),
          ]);
        }
        if (going.isIn || _closed) return;
        try {
          held = going.heldIn(
            (await gateway.read(agentId).timeout(pasteEvery)).text,
          );
        } on Object {
          held = null;
        }
        if (going.isIn || _closed) return;
      }
      if (held == true) {
        final last = enter;
        if (last != null &&
            last.took(gateway.terminals[agentId]) &&
            !last.drawnSince) {
          _log('chat $chatId\'s message went in, its screen not drawn since');
          return;
        }
        final left = going.leftInBox;
        if (left == null) {
          _log('what Ruddr typed is still in chat $chatId\'s agent\'s box');
          return;
        }
        _log('chat $chatId\'s message is still in its agent\'s box: not sent');
        _leftIn[chatId] = going;
        await left();
      } else if (going.images > 0) {
        _log('chat $chatId\'s message with images isn\'t in its transcript');
      }
    } finally {
      final goings = _goingIn[chatId];
      goings?.remove(going);
      if (goings?.isEmpty ?? false) _goingIn.remove(chatId);
      going.ended();
    }
  }

  /// What holds the lane for [text], a message of yours naming chat
  /// [chatId]'s images or none, typed into [agentId] now, when its agent is
  /// one whose Enter a message can lose, as Claude (L103, S335;
  /// AgentProgram.lostEnter); null otherwise. Codex keeps an image's path
  /// as text, and took every one (the probe). Left in its box, it runs
  /// [leftInBox]. One that goes [alone] is a command Ruddr types by itself
  /// ([_GoingIn.alone]).
  _GoingIn? _goingInFor(
    String agentId,
    int chatId,
    String text, {
    String? send,
    bool alone = false,
    Future<void> Function()? leftInBox,
  }) => switch (_lostEnterOf(agentId)) {
    final lost? => _goingOf(
      chatId,
      lost,
      text,
      send: send,
      alone: alone,
      leftInBox: leftInBox,
    ),
    null => null,
  };

  /// [text], chat [chatId]'s message of yours typed now with its [send],
  /// as it goes into an agent whose Enter it may lose as [lost] tells
  /// (L103, S335).
  _GoingIn _goingOf(
    int chatId,
    LostEnter lost,
    String text, {
    String? send,
    bool alone = false,
    Future<void> Function()? leftInBox,
  }) {
    final back = images?.readBack(chatId, text);
    return _GoingIn(
      chatId: chatId,
      form: _lineOf(chatId, text),
      words: back?.text ?? text,
      images: lost.marksImages && !_keepsImagesOut(chatId, text)
          ? back?.ids.length ?? 0
          : 0,
      command: switch (_programOf(chatId)) {
        final program? => commandApart(text, program),
        null => null,
      },
      lost: lost,
      at: _now(),
      after: placeNow(chatId),
      send: send,
      alone: alone,
      leftInBox: leftInBox,
    );
  }

  /// Keeps, as a start reads them back, the sends a server before left in
  /// their agent's box (S335; [SendOnce.leftInBoxes]), each chat's newest,
  /// as it typed them: what comes after waits behind none of them once its
  /// box holds it no more ([_notBehindLeft]). One whose chat's agent loses
  /// no Enter, or whose saved message can't be read, is none.
  void _keepLeft(List<SentMessage> left) {
    for (final row in left) {
      final given = SendGiven.of(row);
      final lost = _programOf(row.chatId)?.lostEnter;
      if (given == null || lost == null) continue;
      final String message;
      try {
        message = ChatImages.messageWith(
          given.before +
              withChips(row.chatId, given.text, given.chips) +
              given.after,
          given.images,
        );
      } on Object {
        continue;
      }
      _leftIn[row.chatId] = _goingOf(
        row.chatId,
        lost,
        message,
        send: row.sendId,
      );
    }
  }

  /// How [agentId]'s program may lose the Enter of a message typed into it
  /// (L103, S335); null for one that keeps it, or an agent the server
  /// doesn't know.
  LostEnter? _lostEnterOf(String agentId) => switch (_views[agentId]?.kind) {
    final kind? => programOf(kind)?.lostEnter,
    null => null,
  };

  /// Types [text] into [agentId] with hc, as its program takes it
  /// ([AgentProgram.typable], S335, S369): Claude's without the characters
  /// that lose its Enter, and with its blank lines kept through its paste.
  /// Every message, note and command the server types into an agent goes
  /// so, a long command's name in a paste of its own (S786; [commandApart]).
  /// Another agent's, from [sender], goes in named as its sender's
  /// ([_fromSender]); with none, the words are yours, or carry the server's
  /// own mark, as its notes do.
  ///
  /// Into one at work, its Enter goes only once the server looked again
  /// (S661; [WordsIn]). One whose agent asked for a permission meanwhile
  /// waits in its box for as long as that takes: [inBox] runs then, and
  /// [going] is watched from its Enter on, never while it waits. What comes
  /// behind it is refused ([WordsIn.behind]), but for one that
  /// [staysBehind]. The first that an agent a move brought in gets goes
  /// with that move's note ahead of it ([_withNote]; S650), inside its
  /// sender's name when it's another agent's, and what Ruddr has for its
  /// agent goes ahead of that, outside it ([_owedAheadOf]; S782): but for a
  /// dialog's answer, which [staysBehind].
  Future<HcSendResult> _send(
    String agentId,
    String text, {
    MailSender? sender,
    _GoingIn? going,
    Future<void> Function()? inBox,
    bool staysBehind = false,
  }) async {
    final (text: noted, :handover) = staysBehind
        ? (text: text, handover: null)
        : await _withNote(agentId, text, theirs: sender != null);
    final owed = staysBehind ? null : await _owedAheadOf(agentId, text);
    final program = switch (_views[agentId]?.kind) {
      final kind? => programOf(kind),
      null => null,
    };
    // One with images has a line for each, so its name goes in apart, and Claude
    // marks them behind it (S790): ahead of it, it reads no command.
    final command = program == null || sender != null
        ? null
        : commandApart(noted, program);
    // From its mark on, where the name's own paste starts.
    final words = command == null
        ? noted
        : _imagesNamed(agentId, noted.trimLeft());
    String typable(String text, {bool asCommand = false}) =>
        program?.typable(text, asCommand: asCommand) ?? text;
    final entered = Completer<void>();
    var waited = false;
    final replaces = sender == null && _replacesGoal(agentId, text);
    final typed = [
      // Null ahead of a command, whose name starts what goes in.
      if (owed != null) typable(owed.ahead),
      sender == null
          ? typable(words, asCommand: command != null)
          : _fromSender(sender, typable(words)),
    ].join('\n');
    try {
      _noteImages(agentId, typed, text: text, theirs: sender != null);
      final sent = await _wordsIn.send(
        agentId,
        typed,
        command: command,
        staysBehind: staysBehind,
        inBox: () async {
          waited = true;
          going?.waitsFor(entered.future);
          await inBox?.call();
        },
      );
      if (replaces) _panels.expect(agentId);
      if (handover != null) await _noted(handover);
      if (owed != null) await owed.given();
      return sent;
    } finally {
      if (handover != null) _noting.remove(handover.id);
      if (owed != null) _givingOwed.remove(_views[agentId]?.chatId);
      entered.complete();
      // The server's own words, which no message stands for ([_afterBox]):
      // what came behind them goes in now.
      if (waited && inBox == null && !_closed) {
        if (_chatOfAgent(agentId) case final chatId?) {
          _heldWent(chatId, again: true);
          _tellReady(chatId);
        }
      }
    }
  }

  /// [text], a command going into [agentId], its images named among its words
  /// where its agent would leave them out of what it sets ([_keepsImagesOut]);
  /// any other as it is.
  String _imagesNamed(String agentId, String text) {
    final chatId = _views[agentId]?.chatId;
    return chatId != null && _keepsImagesOut(chatId, text)
        ? images?.named(chatId, text) ?? text
        : text;
  }

  /// Whether chat [chatId]'s agent takes [text] as a goal or a loop, and
  /// attaches a message's images (S790): Claude sets either by its words alone,
  /// and gives its agent none of the images of a goal set as it works, nor a
  /// loop's again as it fires (2.1.358's probe).
  bool _keepsImagesOut(int chatId, String text) {
    final program = _programOf(chatId);
    return (program?.lostEnter?.marksImages ?? false) &&
        typedGoalOf(text, ownWords: program!.goalWords) != null;
  }

  /// Whether [text] sets [agentId]'s agent a goal while one it keeps isn't
  /// over (S534): its agent asks which to keep, as Codex does ([_panels]).
  bool _replacesGoal(String agentId, String text) {
    final chatId = _views[agentId]?.chatId;
    if (chatId == null) return false;
    final words = _programOf(chatId)?.goalWords ?? const <String>{};
    return typedGoalOf(text, ownWords: words)?.line.loop == false &&
        _goalHeldNow(chatId) != null;
  }

  /// Types [text] into [agentId] for what answers its dialog, as every
  /// message the server types goes in ([_send]): a deny's words, after what
  /// waited in its box (S661).
  Future<void> typeAnswer(String agentId, String text) =>
      _send(agentId, text, staysBehind: true);

  /// [text], going into hc terminal [agentId], with the note of the move
  /// that brought its agent in ahead of it, the first message that agent
  /// gets once it's in (S650; page 112's `#gets-a`), but for a role's or
  /// the skills' note the server types it first (other-agents/p8 B); as
  /// it is otherwise. With it, that move's record, owed the note until hc
  /// takes it ([_noted]): one hc refuses, as an agent still starting,
  /// leaves it owed to the next, and one going in meanwhile goes without.
  /// Another agent's, [theirs], takes it inside its mail, whatever it says.
  Future<({String text, ChatHandover? handover})> _withNote(
    String agentId,
    String text, {
    required bool theirs,
  }) async {
    final chatId = _views[agentId]?.chatId;
    if (chatId == null || isRoleNote(text) || isSkillsNote(text)) {
      return (text: text, handover: null);
    }
    // A command is none under the note, which goes in ahead of it
    // ([_holdMoveNote]).
    if (_commandIn(chatId, text, theirs: theirs) != null) {
      return (text: text, handover: null);
    }
    final index = _noteOwed(chatId);
    if (index == null) return (text: text, handover: null);
    final handover = _handovers[chatId]![index];
    _noting.add(handover.id!);
    // By itself, ahead of a command ([_holdMoveNote]).
    if (isMoveNote(text)) return (text: text, handover: handover);
    try {
      return (
        text: await _handoverNoteOf(chatId, index, text),
        handover: handover,
      );
    } on Object catch (error) {
      _noting.remove(handover.id);
      _log.couldNot('write chat $chatId\'s note of its move', error);
      return (text: text, handover: null);
    }
  }

  /// Which of chat [chatId]'s moves owes its agent its note now, by its place
  /// among them: the one that brought that agent in, its note neither given nor
  /// going in. Null for none.
  int? _noteOwed(int chatId) {
    final handovers = _handovers[chatId];
    final index =
        handovers?.lastIndexWhere((each) => each.failure == null) ?? -1;
    if (index < 0) return null;
    final handover = handovers![index];
    return handover.notedAt != null ||
            _chats[chatId]?.agentKind != handover.to ||
            _noting.contains(handover.id)
        ? null
        : index;
  }

  /// Holds the note chat [chatId]'s move owes its agent, by itself, ahead of all
  /// its line holds, as [text] is about to go into that agent, where it's a
  /// command of yours, not another agent's, [theirs] (S791): under the note no
  /// agent reads one, so it would go to the model as a message. A plain message
  /// takes the note with it ([_withNote]). It's asked as the command goes in,
  /// never as it's sent or as its agent starts, since what goes in first may be
  /// cancelled while they wait (S804). Returns whether it holds one now.
  Future<bool> _holdMoveNote(
    int chatId,
    String text, {
    required bool theirs,
  }) async {
    if (_commandIn(chatId, text, theirs: theirs) == null) return false;
    final index = _noteOwed(chatId);
    if (index == null ||
        _waitingHeld(chatId).any((each) => isMoveNote(each.text))) {
      return false;
    }
    final handover = _handovers[chatId]![index];
    // Nothing else takes it while it's written.
    _noting.add(handover.id!);
    final String note;
    try {
      note = moveNote(await _handoverNoteOf(chatId, index, null));
    } on Object catch (error) {
      _log.couldNot('write chat $chatId\'s note of its move', error);
      return false;
    } finally {
      _noting.remove(handover.id);
    }
    // Its agent may have gone as it was written, as by another pick (S746).
    if (_noteOwed(chatId) != index) return false;
    await _hold(chatId, note, place: _takePlace(chatId, note, first: true));
    return true;
  }

  /// Lets go of the note [_holdMoveNote] held for an agent that never took it,
  /// chat [chatId]'s move to it failed or called off (S746): the next move
  /// writes its own.
  Future<void> _dropMoveNote(int chatId) async {
    for (final message in _waitingHeld(chatId)) {
      if (isMoveNote(message.text)) await _unhold(message);
    }
  }

  /// The moves whose note goes in now, hc's answer awaited ([_withNote]).
  final _noting = <int>{};

  /// Keeps [handover]'s note given, hc having taken it: owed no more,
  /// across a restart too. One hc refused ([_send] throws first) is owed
  /// again.
  Future<void> _noted(ChatHandover handover) async {
    final chatId = handover.chatId;
    final handovers = _handovers[chatId];
    final index = handovers?.indexWhere((each) => each.id == handover.id) ?? -1;
    if (handovers == null || index < 0) return;
    final noted = handovers[index].copyWith(notedAt: _now().toUtc());
    handovers[index] = noted;
    try {
      await withSession(
        (db) => ChatHandover.db.updateRow(
          db,
          noted,
          columns: (t) => [t.notedAt],
        ),
      );
    } on Object catch (error) {
      _log('could not keep that chat $chatId\'s move was noted: $error');
    }
  }

  /// The note chat [chatId]'s move [index] of its records brings its next
  /// agent, ahead of [message], by itself with none (S650, S791;
  /// handoverNote): who had it and since when, what was said, from where it
  /// left for an agent the chat goes back to, and each other agent's own
  /// transcript, of those that had it since, oldest first.
  Future<String> _handoverNoteOf(
    int chatId,
    int index,
    String? message,
  ) async {
    final handovers = _handovers[chatId]!;
    final handover = handovers[index];
    final chat = _chats[chatId];
    final ok = [
      for (final (at, each) in handovers.indexed)
        if (at < index && each.failure == null) each,
    ];
    // Where the agent it goes back to left it, if it had it.
    final left = ok.lastIndexWhere((each) => each.from == handover.to);
    final back = left >= 0;
    // The agent it comes from took the chat at its own move, as its line
    // dates it, else as the chat began.
    final since = switch (ok
        .where((each) => each.to == handover.from)
        .lastOrNull) {
      final took? => took.at,
      null => chat?.createdAt ?? handover.at,
    };
    final from = handover.from;
    final runsOn = switch (handover.fromModel) {
      final model? => switch (handover.fromEffort) {
        final effort? when effort != noEffort =>
          '${_modelName(from, model)}, $effort',
        _ => _modelName(from, model),
      },
      null => null,
    };
    // Each agent's own transcript, of those that had it since it left, or
    // all of them, by the session each left on, this move's too.
    final moves = [...ok.skip(back ? left + 1 : 0), handover];
    final rows =
        await chatTranscripts?.call(chatId) ?? const <ChatTranscript>[];
    final transcripts = <NotedTranscript>[];
    final named = <AgentKind>{};
    for (final each in moves.reversed) {
      if (each.from == handover.to || !named.add(each.from)) continue;
      final row = rows
          .where((it) => it.sessionId == each.fromSession)
          .firstOrNull;
      if (row == null) continue;
      // Where its agent packed it away, the packed one, as that's the file
      // there to search.
      final file = await fileHolding(row.path);
      final int size;
      try {
        size = await file.length();
      } on FileSystemException {
        continue;
      }
      transcripts.insert(0, (
        agent: programOf(each.from)?.name ?? each.from.name,
        path: file.path,
        size: size,
      ));
    }
    final file = await _saidNow(chatId);
    final name = programOf(from)?.name ?? from.name;
    return handoverNote(
      back: back,
      from: name,
      runsOn: runsOn,
      since: since.toLocal(),
      // Its own first, where it's on the session that left them running: a
      // new one never knew of them (S717).
      ended: switch ([
        if (back &&
            ok[left].fromSession != null &&
            ok[left].fromSession == chat?.sessionId)
          ?_endedLine(ok[left], from: null),
        ?_endedLine(handover, from: name),
      ]) {
        [] => null,
        final lines => lines.join(' '),
      },
      said: file == null
          ? null
          : (
              path: file.path,
              size: file.size,
              // What it missed starts on the line after the last that
              // had settled as it left.
              line: switch (back ? ok[left].saidTo : null) {
                final mark? => mark + 1,
                null => null,
              },
            ),
      transcripts: transcripts,
      message: message,
    );
  }

  /// The line of the commands that ended as [move]'s first agent left its
  /// chat ([movedEndingLine]), that agent named [from], or, with none, the
  /// one told of them; null for none.
  String? _endedLine(ChatHandover move, {required String? from}) =>
      switch (move.ended) {
        final commands? => movedEndingLine(
          from: from,
          at: (move.endedAt ?? move.at).toLocal(),
          now: _now().toLocal(),
          commands: commands,
          before: move.endedAt != null,
        ),
        null => null,
      };

  /// [text] as an agent reads [sender]'s message ([hcMessage]; S684): from
  /// its chat's live terminal as it's typed, whatever terminal it was sent
  /// from, else from the chat itself, `chat:7`, which `ruddr agent send`
  /// reaches paused or not; with the name that chat shows, or showed as it
  /// sent it, once it's deleted, else its terminal's in hc. One no chat sent
  /// keeps its terminal.
  String _fromSender(MailSender sender, String text) {
    final chatId = sender.chatId;
    final from = chatId == null
        ? sender.caller
        : _liveAgentOf(chatId)?.id ?? addressOfChat(chatId);
    return hcMessage(
      text,
      from: from,
      name:
          (chatId == null ? null : nameShown(chatId)) ??
          sender.name ??
          gateway.terminals[from]?.name,
    );
  }

  /// Who [caller] is, as its message comes: the chat whose agent runs in
  /// that terminal, or the chat that address names ([addressOfChat]), and
  /// the name it shows.
  MailSender _senderOf(String caller) {
    final chatId = _views[caller]?.chatId ?? chatAt(caller, _now());
    return (
      caller: caller,
      chatId: chatId,
      name: chatId == null ? null : nameShown(chatId),
    );
  }

  /// Who sent held [message], another agent's; null for yours. One held
  /// from before S684 names its terminal alone: the chat that ran in it.
  MailSender? _senderHeld(HeldMessage message) => switch (message.caller) {
    final caller? => (
      caller: caller,
      chatId: message.fromChatId ?? chatAt(caller, message.at),
      name: message.fromName,
    ),
    null => null,
  };

  /// The name chat [chatId] shows, as the app names it: a member's in its
  /// team, else yours for it, else its agent's title ([shownName]); null
  /// for one with none yet, which reads as the rail's does ([chatNameOf]),
  /// or a chat this server doesn't have.
  String? nameShown(int chatId) => switch (_chats[chatId]) {
    final chat? => chat.memberName ?? shownName?.call(chatId) ?? chat.name,
    null => null,
  };

  /// Tells chat [chatId]'s record that its turn [ask], typed into
  /// [terminal], stayed in its box ([m.LeftInBox], S335), and waits for it
  /// to take it: its fate, written after, never says Not sent of one the
  /// record still holds at work.
  Future<void> _closeLeft(int chatId, String terminal, int ask) async {
    if (_moves.recordOf(chatId) == null) return;
    final move = m.LeftInBox(terminal, ask: ask, stays: true);
    try {
      await _moves.ask(chatId, move);
    } on Object catch (error) {
      _log('chat $chatId\'s ${move.name} wasn\'t kept: $error');
    }
  }

  /// Refuses yours, typed into [agentId] for chat [chatId] now, in its
  /// lane, while its box still holds a message of yours left there (S335;
  /// [_leftIn]): typed after it, it would join it. It throws
  /// [_BehindLeft], `invalid`, a refusal, so nothing went: yours sent now
  /// comes back to its box, and one held lets go refused. The left one's
  /// own Send again, its [send], goes. Once a read shows the box holds it
  /// no more, it's let go, and nothing is refused. With no screen from hc,
  /// the left one keeps its place, and yours fails as hc did (S660).
  Future<void> _notBehindLeft(
    String agentId,
    int chatId, {
    String? send,
  }) async {
    final left = _leftIn[chatId];
    if (left == null) return;
    if (send != null && send == left.send) {
      _leftIn.remove(chatId);
      return;
    }
    if (await _stillInBox(agentId, left)) {
      throw _BehindLeft(
        AgentException(
          kind: AgentErrorKind.invalid,
          message: left.lost.stillInBox,
        ),
      );
    }
    if (identical(_leftIn[chatId], left)) _leftIn.remove(chatId);
  }

  /// Whether [agentId]'s box still holds [going], as its screen reads now
  /// (S335): its Send again presses Enter alone then. Under a panel of its
  /// agent's own, which would take that Enter, it throws too (S775;
  /// [WordsIn.panel]). With no screen from hc it throws, a refusal, as what's
  /// to go next would join a message the box may still hold (S660): nothing
  /// was typed, though its answer was lost.
  Future<bool> _stillInBox(String agentId, _GoingIn going) async {
    try {
      final screen = (await gateway.read(agentId)).text;
      if (_panels.sees(agentId, screen)) throw WordsIn.panel;
      return going.heldIn(screen);
    } on HcUnavailableException catch (error) {
      throw HcUnavailableException(error.message, sent: false);
    }
  }

  /// The Enter a message of yours went in with, which its Send again
  /// found still in [agentId]'s box (S335): its watch ([_goIn]) presses
  /// another once that one is proven lost, as for any message (S653).
  /// Refused while [agentId] is blocked, as hc refuses to type then.
  EnterPressed _enterAlone(String agentId) {
    final terminal = gateway.terminals[agentId];
    if (WordsIn.refusalOf(agentId, terminal) case final refusal?) throw refusal;
    return EnterPressed.before(terminal);
  }

  /// Chat [chatId]'s message of yours typed into [terminal] as its record's
  /// [ask], and the send [sendId], left in its agent's box (S335;
  /// [_goIn]): it never went in, so it began no turn, and its fate is none,
  /// which the app says as Not sent.
  Future<void> _leftInBox(
    int chatId,
    String terminal, {
    required int? ask,
    required String? sendId,
  }) async {
    if (ask != null) await _closeLeft(chatId, terminal, ask);
    if (sendId == null) return;
    // Its agent ended meanwhile: it's Not sent, or waits, by that (S853).
    if (_notSentBy(chatId, sendId) != null ||
        (_held[chatId]?.any((it) => it.sendId == sendId) ?? false)) {
      return;
    }
    try {
      await sendOnce.leftInBox(sendId);
    } on Object catch (error) {
      _log('chat $chatId\'s message left in its box wasn\'t kept: $error');
    }
  }

  /// Whether an agent whose status is [state] has ended its turn, as hc
  /// says once it did: `idle`, or `done` until you look (§8.3).
  static bool turnEnded(AgentState? state) =>
      state == AgentState.idle || state == AgentState.done;

  /// Stores chat of [agentId]'s turn [ask]'s [form] in its record (S207,
  /// [m.Sending]), with the [send] it types (S307), or that it's its
  /// [moveNote] by itself (S791), what the lane waits for before it types
  /// into the agent ([_laneHeld]): the ask's own typing
  /// first. With [after], what held the lane as it was asked, once that
  /// lets go: none once the server stops meanwhile, as [onStopped] tells,
  /// and nothing goes to hc then ([_inLane]); nor once what held it
  /// failed, as nothing is typed then.
  void _storeSending(
    String agentId,
    int ask,
    String form, {
    String? send,
    m.Said? said,
    int? held,
    bool moveNote = false,
    Future<void>? after,
    void Function()? onStopped,
  }) {
    final chatId = _chatOfAgent(agentId);
    if (chatId == null || _moves.recordOf(chatId) == null) return;
    final move = m.Sending(
      agentId,
      ask: ask,
      form: form,
      send: send,
      said: said,
      held: held,
      moveNote: moveNote,
    );
    Future<void> store() {
      if (_closed) {
        onStopped?.call();
        return Future.value();
      }
      return _moves
          .ask(chatId, move)
          .then<void>(
            (_) {},
            onError: (Object error) {
              _log('chat $chatId\'s ${move.name} wasn\'t kept: $error');
            },
          );
    }

    final stored = after == null
        ? store()
        : after.then((_) => store(), onError: (Object _) {});
    _storing[agentId] = stored;
    unawaited(
      stored.whenComplete(() {
        if (identical(_storing[agentId], stored)) _storing.remove(agentId);
      }),
    );
  }

  /// What a lane's call the server stopped before it stored its record
  /// answers ([_inLane]): it never left the server, and its send stays as
  /// it was saved, for the next start to type (S307).
  static Future<T> _stoppedFirst<T>() => Future<T>.error(
    const HcUnavailableException(
      'the server stopped before it typed this',
      sent: false,
    ),
  );

  /// Makes [type]'s call to hc for [agentId] now, and keeps it among what
  /// went to hc unanswered until its answer comes, for a pull to wait for.
  Future<T> _sent<T>(String agentId, Future<T> Function() type) {
    final call = Future.sync(type);
    _owed(agentId, call);
    return call;
  }

  /// Keeps [call], to hc for [agentId], among what went to hc unanswered
  /// until its answer comes, for a pull to wait for.
  void _owed(String agentId, Future<Object?> call) {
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

  /// What of [queue], the messages of [chatId]'s agent [agentId]'s own queue, goes
  /// in again once Up took them out, oldest first (S934): yours but those that
  /// [comesBack] to its box, other agents' and the server's own, each by itself
  /// where Claude's box joined them (L103, S697). One Ruddr didn't type, as
  /// Claude's own, goes with Up (S220).
  List<GoesBack> restOf(
    int chatId,
    String agentId,
    List<QueuedMessage> queue, {
    required bool Function(QueuedMessage message) comesBack,
  }) => [
    for (final (:message, :text, :typed, :yours, :ask, :row) in _inQueue(
      chatId,
      agentId,
      queue,
    ))
      if (!(yours && comesBack(message)))
        GoesBack._(
          // Another agent's by its own words, which go in named as its sender's.
          typed?.caller == null ? text : typed!.text,
          message: message,
          chips: typed?.chips ?? const [],
          caller: typed?.caller,
          yours: yours,
          ask: ask,
          row: row?.id,
        ),
  ];

  /// Keeps [rest] of chat [chatId]'s agent [agentId]'s queue on disk before Up
  /// takes it out, in its order, in one write (S934). Each stays typed as it was,
  /// its row its ask's ([m.HeldAs]), so whatever comes before it's in again, a
  /// restart too, it goes in once: its agent's line lets it go, and only one
  /// pulled out goes in again ([typeBack]). Its queue shows it still, never its
  /// row ([_showsElsewhere]). One whose row stands already keeps that one, and one
  /// with no ask, as a server from before typed it, has none. One its agent takes
  /// as its row is written is in ([_holdingAsks]).
  Future<void> keepRest(
    int chatId,
    String agentId,
    List<GoesBack> rest,
  ) async {
    final live = _moves.ahead(chatId)?.liveTerminal;
    final places = <HeldMessage, GoesBack>{};
    final moved = <HeldMessage>[];
    // The last first, each ahead of all its chat holds.
    for (final each in rest.reversed) {
      if (_heldRowOf(chatId, each.row) case final row?) {
        if (places.isNotEmpty) moved.add(_firstAgain(row));
      } else if ((each.ask, live) case (final ask?, final live?)) {
        places[_placeBack(
              chatId,
              each,
              typed: (state: HeldState.typed, since: _sinceAsked(live, ask)),
              first: true,
            )] =
            each;
      }
    }
    final asks = {for (final each in places.values) each.ask!.id};
    _holdingAsks.addAll({for (final ask in asks) (chatId, ask): null});
    final Map<int, String> took;
    try {
      await _storeBack(
        chatId,
        places,
        also: moved.isEmpty
            ? null
            : (db, transaction) => HeldMessage.db.update(
                db,
                moved,
                columns: (t) => [t.seq],
                transaction: transaction,
              ),
      );
    } finally {
      took = _tookMeanwhile(chatId, asks);
    }
    rest.forEach(_isComingBack);
    final gone = <Future<void>>[];
    for (final each in places.values) {
      final row = _heldRowOf(chatId, each.row);
      if (row == null) continue;
      final ask = each.ask!.id;
      if (took[ask] case final line?) {
        gone.add(_takenBy(row, line));
      } else {
        _report(chatId, m.HeldAs(agentId, ask: ask, held: row.id!));
      }
    }
    await Future.wait(gone);
  }

  /// The rows that keep yours of [queue], the messages of chat [chatId]'s agent
  /// [agentId]'s own queue, by message: those of an earlier pull whose Up never
  /// went ([keepRest]).
  Map<QueuedMessage, int> keptOf(
    int chatId,
    String agentId,
    List<QueuedMessage> queue,
  ) => {
    for (final it in _inQueue(chatId, agentId, queue))
      if (it.row?.id case final row? when it.yours) it.message: row,
  };

  /// Lets go of chat [chatId]'s [rows], whose messages came back to their box:
  /// none goes in again by itself.
  Future<void> cameBack(int chatId, Iterable<int> rows) async {
    for (final row in rows) {
      if (_heldRowOf(chatId, row) case final held?) await _unhold(held);
    }
  }

  /// Held [row] first in its chat's line, in memory, its write to come
  /// ([keepRest]).
  HeldMessage _firstAgain(HeldMessage row) {
    final held = _held[row.chatId]!..removeWhere((it) => it.id == row.id);
    final first = row.copyWith(
      seq: held.fold<int>(row.seq, (seq, it) => min(seq, it.seq - 1)),
    );
    held.insert(0, first);
    return first;
  }

  /// The ids, as its queue showed them, of those among [rest] that the server
  /// shows now, waiting or Not sent, no more in chat [chatId]'s agent's queue.
  Set<String> shownOf(int chatId, List<GoesBack> rest) => {
    for (final each in rest)
      if (each.message?.item case final item?)
        for (final row in [...?_held[chatId], ...?_notSent[chatId]])
          if (each.yours && row.id == each.row && !_showsElsewhere(row))
            item.id,
  };

  /// Ends the pull that kept [rest] of chat [chatId]: what's not in its agent
  /// again shows from here where it stands ([shownOf]).
  void endRest(int chatId, List<GoesBack> rest) {
    for (final each in rest) {
      final row = each.row;
      if (row == null) continue;
      _comingBack.remove(row);
      if (_heldRowOf(chatId, row) case final held?) _showHeld(held);
    }
  }

  /// Waits until each of [rest], typed back into [agentId], chat [chatId]'s, is
  /// in, its line read, at a prompt or in its queue, or waits; [within] at most,
  /// and while its agent runs.
  Future<void> untilQueued(
    int chatId,
    String agentId,
    List<GoesBack> rest, {
    required Duration within,
  }) async {
    final back = Completer<void>();
    bool isIn(GoesBack each) => switch (_heldRowOf(chatId, each.row)) {
      final row? when row.state == HeldState.typed => _isQueued(row),
      _ => true,
    };
    void look() {
      if (!back.isCompleted && rest.every(isIn)) back.complete();
    }

    final gone = heldGone.listen((_) => look());
    final told = moved.listen((event) {
      if (event.chatId == chatId) look();
    });
    try {
      look();
      await Future.any([
        back.future,
        gateway.whileRuns(agentId, within: within),
      ]);
    } finally {
      await gone.cancel();
      await told.cancel();
    }
  }

  /// Types [rest], which a pull took out of [chatId]'s agent [agentId]'s queue,
  /// back into it during that pull (S57, S934), each as it was, in order,
  /// through its lane, ahead of what waits for the pull's end: yours queued
  /// from another box, and the messages not yours, another agent's, the
  /// server's typed note or hc's notice, whose text reads as theirs whoever
  /// types it (§9.4). One hc refuses, and each after it, waits as a paused
  /// agent's messages do (§21), yours shown so: typed at the agent's next
  /// readiness, ahead of anything newer, or Not sent once its agent ended
  /// (S766). One whose answer was lost is going in (S750), and those after it
  /// wait behind it. Each is an ask of its record's, as what the server types
  /// is ([typeFor]), so its line proves it went in (S857).
  Future<void> typeBack(
    int chatId,
    String agentId,
    List<GoesBack> rest,
  ) async {
    var goesOn = true;
    for (final each in rest) {
      // Its row has it for the next start.
      if (_closed) return;
      if (each.row == null) {
        final since = _sinceNow(chatId);
        await _storeBack(chatId, {
          _placeBack(
            chatId,
            each,
            typed: (state: HeldState.typed, since: since),
          ): each,
        });
      }
      // In meanwhile, or Not sent, as its agent ended.
      final row = _heldRowOf(chatId, each.row);
      if (row == null) continue;
      if (goesOn) {
        goesOn = await _typeRowBack(chatId, agentId, row);
      } else {
        await _outAgain(row, agentId, HeldState.waiting);
      }
    }
    if (goesOn || _closed) return;
    await _moves.idleOf(chatId);
    if (_endedForGood(_moves.recordOf(chatId))) {
      return _leaveNotSent(chatId, 'its agent ended');
    }
    for (final each in rest) {
      _comingBack.remove(each.row);
    }
    _settleGoing(chatId);
    _heldAgain(chatId);
  }

  /// Types held [row] back into [agentId], chat [chatId]'s, as [typeBack] does.
  /// Returns whether what comes after it goes in now too.
  Future<bool> _typeRowBack(
    int chatId,
    String agentId,
    HeldMessage row,
  ) async {
    final message = await _outAgain(
      row,
      agentId,
      HeldState.going,
      since: _sinceNow(chatId),
    );
    // Its line came meanwhile.
    if (message == null) return true;
    final yours = message.whose == Whose.yours;
    final form = formDigest(_heldForm(chatId, message));
    // None into one being ended, as for your Pause: it goes in at its resume.
    final asked =
        _moves.recordOf(chatId)?.liveTerminal?.address == agentId &&
            !_ownEnds.containsKey(agentId)
        ? await _moves.ask(
            chatId,
            m.YourNote(
              goesIn: true,
              back: true,
              yours: yours,
              form: form,
              // Ruddr's own leaves its row as hc takes it.
              said: message.goesAsTaken ? m.Said(message.text) : null,
              held: message.goesAsTaken ? null : message.id,
            ),
          )
        : null;
    if (asked is! m.Moved) {
      await _setHeld(message, HeldState.waiting);
      return false;
    }
    final ask = asked.effects.whereType<m.TypeIn>().first.ask!;
    // Yours is watched going in, as its images paste (L103, S335).
    final going = yours
        ? _goingInFor(
            agentId,
            chatId,
            message.text,
            leftInBox: () => _backLeftInBox(message, agentId, ask: ask),
          )
        : null;
    // Typed, its Enter waiting for your answer to an Allow? (S661).
    final inBox = Completer<bool>();
    try {
      final typed = _inLane<Object>(
        agentId,
        pulling: true,
        going: going,
        ask: ask,
        form: form,
        stored: true,
        () async {
          if (_yourAnswers[agentId] case final answer?) await answer;
          return _send(
            agentId,
            message.text,
            sender: _senderHeld(message),
            going: going,
            inBox: () async {
              await _setHeld(message, HeldState.inBox);
              if (!inBox.isCompleted) inBox.complete(true);
            },
          );
        },
      );
      if (await Future.any([typed.then((_) => false), inBox.future])) {
        unawaited(_afterBox(message, typed));
        return false;
      }
    } on Object catch (error) {
      if (_closed) return false;
      if (!mayHaveDone(error)) {
        _log('hc refused a message typed back into $agentId: $error');
        await _setHeld(message, HeldState.waiting);
        return false;
      }
      _log('lost hc\'s answer to a message typed back into $agentId: $error');
      // Its line may have come before that answer was lost: it's in.
      if (message.goesAsTaken) {
        if (_hasCome(chatId, ask)) {
          await _unhold(message);
          return true;
        }
        _report(chatId, m.HeldAs(agentId, ask: ask, held: message.id!));
      } else if (_heldRowOf(chatId, message.id) == null) {
        return true;
      }
      _lostAt[chatId] = _now();
      return false;
    }
    if (message.goesAsTaken) {
      await _unhold(message);
    } else {
      await _setHeld(message, HeldState.typed);
    }
    // Out of its box, its images in, before the next goes in: never what a send
    // since holds the lane with, which waits for this pull.
    await going?.watched;
    return true;
  }

  /// Held [message], yours, typed back into [agentId] as its record's [ask], was
  /// left in its box, its Enter lost (S335): Not sent, as its own send was over.
  Future<void> _backLeftInBox(
    HeldMessage message,
    String agentId, {
    required int ask,
  }) async {
    await _heldLeftInBox(message, agentId, ask: ask);
    if (_heldRowOf(message.chatId, message.id) case final left?) {
      await _leftNotSent(left, 'it stayed in its agent\'s box');
    }
  }

  /// Held [row], typed into [agentId] before and out of its queue since, in
  /// [state] from here: nothing of what typed it then takes it any more
  /// ([m.WaitsAgain]). Null once it's held no more.
  Future<HeldMessage?> _outAgain(
    HeldMessage row,
    String agentId,
    HeldState state, {
    _Since? since,
  }) async {
    final ask = _askOf(row);
    final moved = await _setHeld(row, state, since: since);
    if (moved != null && ask != null) {
      _report(row.chatId, m.WaitsAgain(agentId, ask: ask.id));
    }
    return moved;
  }

  /// A place in chat [chatId]'s line for [each] of its agent's queue, as
  /// [typed] left it: [first], ahead of all its chat holds. Sent when it was
  /// queued, it wakes no paused agent.
  HeldMessage _placeBack(
    int chatId,
    GoesBack each, {
    required _TypedAs typed,
    bool first = false,
  }) {
    final place = _takePlace(
      chatId,
      each.text,
      chips: each.chips,
      caller: each.caller,
      wakes: false,
      // An ask of yours with no words of yours is yours still (S900).
      pulledBack: !each.yours && !isAskNote(each.text),
      first: first,
    );
    final held = _held[chatId]!;
    return held[held.indexOf(place)] = place.copyWith(
      at: each.message?.at?.toUtc() ?? place.at,
      state: typed.state,
      sentAt: typed.since.at.toUtc(),
      sentAfter: typed.since.after.toString(),
      sentReports: typed.since.reports,
      sentMidTurn: typed.since.midTurn?.toString(),
    );
  }

  /// Stores [places] in one write, each the row of what it's kept for, which
  /// its pull shows from here ([_comingBack]).
  Future<void> _storeBack(
    int chatId,
    Map<HeldMessage, GoesBack> places, {
    Future<void> Function(Session db, Transaction transaction)? also,
  }) async {
    if (places.isEmpty) return;
    await _storeAll(
      chatId,
      [...places.keys],
      also: also,
      stored: (place, row) => _isComingBack(places[place]!..row = row.id),
    );
    _typeAfterPlace(chatId);
  }

  /// Has the row of [each], of a queue a pull takes out, show nothing by itself
  /// until that pull's end, and say what it was from then on.
  void _isComingBack(GoesBack each) {
    final row = each.row;
    if (row == null) return;
    _comingBack.add(row);
    if (each.message?.item case final item? when each.yours) {
      _wasOf[row] = item.id;
    }
  }

  /// The rows of what a pull under way took out, or is to, of its agent's queue
  /// ([keepRest]), by their ids: that queue shows them, or their going back.
  final _comingBack = <int>{};

  /// The id each held message of yours stood under in its agent's queue, by its
  /// row's id ([ChatItem.was]; S934).
  final _wasOf = <int, String>{};

  /// Whether held [message], yours, is in its agent's own queue still, or on its
  /// way back there (S934): that queue shows it.
  bool _showsElsewhere(HeldMessage message) =>
      message.whose == Whose.yours &&
      (_comingBack.contains(message.id) || _isQueued(message));

  /// Whether held [message], typed, waits in its agent's own queue, as its line
  /// there tells ([m.AskRec.waiting]).
  bool _isQueued(HeldMessage message) =>
      message.state == HeldState.typed && (_askOf(message)?.waiting ?? false);

  /// Chat [chatId]'s held message [id], whatever its state; null for none.
  HeldMessage? _heldRowOf(int chatId, int? id) =>
      id == null ? null : _held[chatId]?.where((it) => it.id == id).firstOrNull;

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
  /// went in; null for one whose answer hc lost, which may have (S750): its
  /// agent's session tells its caller. Its Enter lost, it goes again as yours
  /// does, while its agent's box holds that command alone (S853).
  Future<bool?> typeWhenReady(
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
    final chatId = _chatOfAgent(agentId);
    try {
      await _inLane(
        agentId,
        startsTurn: false,
        going: chatId == null
            ? null
            : _goingInFor(agentId, chatId, text(), alone: true),
        () {
          final typed = text();
          sending?.call();
          return _send(agentId, typed);
        },
      );
    } on Object catch (error) {
      if (mayHaveDone(error)) {
        _log('lost hc\'s answer to a command typed into $agentId: $error');
        return null;
      }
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
  /// Completes with the name it had as this rename wrote, and the name it
  /// took, each null for none (S358).
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's.
  Future<({String? was, String? took})> rename(
    int chatId,
    String? name,
  ) async {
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
    String? was;
    final renamed = previous.then((_) async {
      final chat = _chats[chatId];
      if (chat == null) return;
      was = chat.name;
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
    await renamed;
    return (was: was, took: chosen);
  }

  /// Names member chat [chatId] [name] in its team (S525): its name there,
  /// which its rows, its sends and its units go by. Its row's name is
  /// written with what [also] writes, in one transaction, then the chat
  /// is told as renamed. The caller checks that its team may give it
  /// [name].
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's, or `invalid` for one that's no member.
  Future<void> renameMember(
    int chatId,
    String name, {
    Future<void> Function(Session session, Transaction transaction)? also,
  }) async {
    if (!_isLoaded) await loaded;
    final chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    if (chat.coordinatorChatId == null || chat.memberName == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'chat $chatId is no member of a team',
      );
    }
    await withSession(
      (session) => session.db.transaction((transaction) async {
        await Chat.db.updateRow(
          session,
          chat.copyWith(memberName: name),
          columns: (t) => [t.memberName],
          transaction: transaction,
        );
        await also?.call(session, transaction);
      }),
    );
    // Only the name: any other write may have changed the row meanwhile.
    if (_chats[chatId] case final current?) {
      _chats[chatId] = current.copyWith(memberName: name);
      _announce(_chats[chatId]!);
    }
  }

  /// Gives chat [chatId] [role] after it's made (S133; SPEC §19), or no
  /// role for a [role] null or blank: the role its agent takes at its next
  /// launch, kept in its record as its pending role until that launch is in,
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
  Future<void> setRole(int chatId, String? role, {Asker by = Asker.you}) async {
    await _readBoth();
    final chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final name = _given(role?.trim());
    // Its refusal says why as before (S133).
    await _checkTakes(
      chatId,
      m.TakeRole(name),
      say: (stand, reason) => switch (stand) {
        m.Ended() when !_moves.isUnread(chatId) =>
          'chat $chatId has ended: $reason',
        m.Starting() || m.Moving() || m.Pausing() => 'chat $chatId is $reason',
        _ => 'chat $chatId: $reason',
      },
    );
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
    final hasIt = name == now.role;
    // An agent running that reads its rules at each turn takes it at once
    // (S337's probe), its rules written again before its record holds the
    // role, so no relaunch opens for it; any other, or one whose rules
    // couldn't be written, at its next launch.
    if (!hasIt &&
        programOf(now.agentKind)?.rulesFiles('') != null &&
        _liveAgentOf(chatId) != null &&
        await _takeRoleNow(chatId, name, by: by)) {
      _log('chat $chatId takes ${name ?? 'no role'} now, in its rules');
      return;
    }
    await _move(
      chatId,
      m.TakeRole(name, hasIt: hasIt, by: by),
      kind: _refusalKind(chatId),
    );
    _log(
      hasIt
          ? 'chat $chatId stays in ${name ?? 'no role'}'
          : 'chat $chatId takes ${name ?? 'no role'} at its next launch',
    );
  }

  /// Chat [chatId]'s running agent takes role [name] now, as its file
  /// holds it, given [by] you or its coordinator (S337): its rules are
  /// written again with its body, which it reads at its next turn, its row
  /// keeps the role and that body, and nothing waits for its next launch.
  /// False, the role still waiting for that launch, when its rules
  /// couldn't be written.
  Future<bool> _takeRoleNow(
    int chatId,
    String? name, {
    required Asker by,
  }) async {
    final chat = _chats[chatId];
    if (chat == null) return false;
    final (:body, role: _) = await _roleNow(
      chat.copyWith(role: name, roleBody: null),
    );
    final String? folder;
    try {
      folder = await _writeRules(
        chatId,
        chat.agentKind,
        body: body,
        coordinatorChatId: chat.coordinatorChatId,
      );
    } on AgentException {
      return false;
    }
    if (folder == null) return false;
    try {
      // Its role alone, kept on the row as it is once written: any other
      // write may have changed it meanwhile.
      await _writeRow(
        chatId,
        (row) => row.copyWith(role: name, roleBody: body),
        (t) => [t.role, t.roleBody],
      );
    } on Object catch (error) {
      _log('could not keep chat $chatId\'s role: $error');
      if (_chats[chatId] case final current?) {
        _chats[chatId] = current.copyWith(role: name, roleBody: body);
      }
    }
    if (_chats[chatId] case final taken?) _announce(taken);
    await _move(
      chatId,
      m.TakeRole(name, hasIt: true, by: by),
      kind: _refusalKind(chatId),
    );
    return true;
  }

  /// Marks chat [chatId] seen by you now (S82): the app calls it as the
  /// chat shows and as it stops showing, on any device. The chat row keeps
  /// the server's clock then as its seenAt, and every device's rail is
  /// told. A chat's seens are written one at a time, in the order they
  /// came, each taking the clock as its turn comes, so the latest is the
  /// last written.
  ///
  /// With [upTo], when the latest event for you the app had drawn there came
  /// ([forYouAtOf]), of the chat's or a member's, the start of time for none,
  /// one that came since is news still (S830): its seenAt stops at [upTo]
  /// then, never moved back.
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's.
  Future<void> seen(int chatId, {DateTime? upTo}) async {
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
      final stops = upTo != null && _cameAfter(chatId, upTo);
      final at = stops ? upTo.toUtc() : _now().toUtc();
      final before = chat.seenAt ?? DateTime.utc(1970);
      if (stops && !at.isAfter(before)) return;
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

  /// Whether an event for you came in chat [chatId], or in a member's of its
  /// team, after [at], to the millisecond, as an app tells it.
  bool _cameAfter(int chatId, DateTime at) =>
      [chatId, for (final member in membersOf(chatId)) member.id!].any(
        (each) => switch (forYouAtOf(each)) {
          final came? =>
            came.millisecondsSinceEpoch > at.millisecondsSinceEpoch,
          null => false,
        },
      );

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
      if (!_linksRemoved.isClosed) _linksRemoved.add(chatId);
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
  /// Each is the newest read, whatever its date (S674; ChatList tells none
  /// its reads overtook), so a start reads only the turns after them.
  /// A chat's reads are written one at a time, in the order they came; one
  /// that moves nothing writes nothing, and a chat that isn't this
  /// server's is passed over.
  Future<void> answersRead(
    int chatId, {
    DateTime? readTo,
    DateTime? answeredAt,
  }) => _keepRead(chatId, readTo: readTo, answeredAt: answeredAt);

  /// When chat [chat] last had something for you (S89, S211;
  /// ChatListRow.newsAt): the later of its own newsAt, your message's or
  /// its start's, and [forYouAt], its newest event for you as its record
  /// keeps it ([forYouAtOf]), which nothing writes a second time. A chat
  /// from before newsAt reads when its agent last answered you, else when
  /// it was made, for its own.
  static DateTime newsOf(Chat chat, {DateTime? forYouAt}) {
    final own = (chat.newsAt ?? chat.answeredAt ?? chat.createdAt).toUtc();
    return forYouAt != null && forYouAt.isAfter(own) ? forYouAt.toUtc() : own;
  }

  /// [newsOf] chat [chatId], with its record's event; null for a chat that
  /// isn't this server's.
  DateTime? newsAtOf(int chatId) => switch (_chats[chatId]) {
    final chat? => newsOf(chat, forYouAt: forYouAtOf(chatId)),
    null => null,
  };

  /// Writes that an event for you came to chat [chatId] at [at], of
  /// [kind] (S211; shell.md, One event for you): the one way one is
  /// written. Its agent's record keeps it, the newest alone, its time
  /// written once, which its row's newsAt reads ([newsOf]) and its dot
  /// reads ([ChatListRow.forYouAt]), so neither is written apart. What calls
  /// you writes it as its call is kept, shown or not (CallService): your
  /// turn's end with its answer, an Allow? or a question, a stop that
  /// needs you, a decision or a check that came to wait on you, a reply
  /// on one. What calls nothing writes it where it comes: a decision
  /// patched while it waits on you, or its agent's reply in its thread
  /// (DecisionService); a page opened, published or brought back, or its
  /// agent's reply to your note on one (PageService); its agent's reply
  /// in a thread (ThreadService).
  ///
  /// One no newer than the event the record holds writes nothing, as one
  /// told twice, by its site and its call, or read again at a start. A
  /// chat that isn't this server's, or has no record, is passed over.
  /// Completes once it's stored, or kept in memory as a report whose store
  /// failed is, or written nothing.
  Future<void> forYou(int chatId, m.ForYouKind kind, DateTime at) async {
    final record = _moves.recordOf(chatId);
    final when = at.toUtc();
    if (_chats[chatId] == null || record == null) return;
    if (record.forYou case final kept? when !when.isAfter(kept.at)) return;
    try {
      await _moves.ask(chatId, m.ForYouCame(kind, when));
    } on Object catch (error) {
      _log('chat $chatId\'s event for you wasn\'t kept: $error');
    }
  }

  /// When what a line of chat [chatId]'s agent's, just told, brings you came
  /// (S674): as the line is dated, [at], or, where what came before it, an
  /// event for you or your look at the chat, is dated no earlier, as after
  /// the computer's clock stepped back, by the server's clock now.
  DateTime eventAt(int chatId, DateTime at) {
    final chat = _chats[chatId];
    final before = [?chat?.seenAt, ?forYouAtOf(chatId)];
    return before.any((each) => !at.isAfter(each)) ? _now().toUtc() : at;
  }

  /// When chat [chatId]'s newest event for you came ([forYou]), as its
  /// record keeps it; null for none, or no record.
  DateTime? forYouAtOf(int chatId) => _moves.recordOf(chatId)?.forYou?.at;

  /// Whether chat [chatId]'s turn that ended at [end], its line at [place],
  /// was said outside Ruddr, and so is read (S737): before its session came
  /// in, or back from a terminal of yours ([m.TerminalRec.endedElsewhere]);
  /// or since its agent here ended, with none running here since; or all of it,
  /// where no agent of its ran here yet, as for one that came in at rest or
  /// waits to (S944). False for what its agent here said. Told by its place and
  /// its date alone: a launch reads nothing for it, and waits for no read.
  bool saidElsewhere(int chatId, DateTime end, {TranscriptPlace? place}) {
    final record = _moves.recordOf(chatId);
    if (record == null) return false;
    final latest = record.latestTerminal;
    if (latest == null) return true;
    return latest.endedElsewhere(end, place) ||
        record.liveTerminal == null &&
            (latest.closedAt?.isBefore(end) ?? false);
  }

  /// Whether chat [chatId]'s agent is at work, its own turn as its record
  /// knows it ([m.AgentRecord.atWork]; S211); false with no record.
  bool atWorkOf(int chatId) => _moves.recordOf(chatId)?.atWork ?? false;

  /// Whether chat [chatId]'s agent's turn is open, as its machine knows it
  /// ([m.AgentRecord.turnOpen]; S379): at work, or pausing while its pause
  /// waits for that turn's end; false with no record.
  bool turnOpenOf(int chatId) => _moves.recordOf(chatId)?.turnOpen ?? false;

  /// Whether chat [chatId]'s agent's turn waits on you, as its machine knows
  /// it ([m.AgentRecord.waitsOnYou]; L603); false with no record.
  bool waitsOnYouOf(int chatId) => _moves.recordOf(chatId)?.waitsOnYou ?? false;

  /// While chat [chatId]'s agent's turn is open ([turnOpenOf]), when its
  /// agent went to work on it, as its machine knows it
  /// ([m.AgentRecord.turnSince]; S404); null while none is, or with no
  /// record.
  DateTime? turnSinceOf(int chatId) => _moves.recordOf(chatId)?.turnSince;

  /// When chat [chatId]'s agent's newest turn was over, however it ended,
  /// as its machine knows it ([m.AgentRecord.turnOverAt]; A480); null for
  /// none read, or with no record.
  DateTime? turnOverOf(int chatId) => _moves.recordOf(chatId)?.turnOverAt;

  /// Since when chat [chatId]'s agent starts, as its machine knows it
  /// ([m.AgentRecord.startingSince]; S677); null while it doesn't, or with no
  /// record.
  DateTime? startingSinceOf(int chatId) =>
      _moves.recordOf(chatId)?.startingSince;

  /// How long chat [chatId]'s agent has been starting ([startingSinceOf]).
  Duration? startingForOf(int chatId) => switch (startingSinceOf(chatId)) {
    final since? => _now().difference(since),
    null => null,
  };

  /// Moves chat [chatId]'s own newsAt to [at] (S89; ChatListRow.newsAt),
  /// with no event for you, and its wroteAt (S292; ChatListRow.wroteAt):
  /// you sent it a message, typed, queued or held, which the server took
  /// at [at], before hc's answer to its typing (_tookYours; L101), so its
  /// row moves once, with no dot and no call; or one whose answer hc lost,
  /// once its record proves it went in (_proveYours).
  /// The chat's made with its newsAt (_launch), which is only where it
  /// begins in the order, and with its wroteAt only when your first
  /// message is its task. Its events for you are its record's, which
  /// [newsOf] reads with it.
  ///
  /// Each moves only forward: news no newer than [newsOf], its event's
  /// included, tells nothing, and wroteAt keeps a later one. The chat row
  /// takes them at once, and every device's rail is told; their columns
  /// are written after, with the chat's answers (answersRead), one write
  /// at a time. A chat that isn't this server's is passed over.
  void _news(int chatId, DateTime at) {
    final chat = _chats[chatId];
    if (chat == null) return;
    final when = at.toUtc();
    final news = when.isAfter(newsOf(chat, forYouAt: forYouAtOf(chatId)));
    final wrote = chat.wroteAt == null || when.isAfter(chat.wroteAt!);
    if (!news && !wrote) return;
    _announce(
      _chats[chatId] = chat.copyWith(
        newsAt: news ? when : chat.newsAt,
        wroteAt: wrote ? when : chat.wroteAt,
      ),
    );
    unawaited(
      _keepRead(chatId, news: true).catchError((Object error) {
        _log('could not keep chat $chatId\'s news: $error');
      }),
    );
  }

  /// Waits for chat [chatId]'s record to prove its turn ask [ask] went in
  /// (S292; S207): yours, typed as the server [took] it, whose answer hc
  /// lost, which may or may not have reached its agent. Proven, it moves
  /// the chat as [_news] does, [took] its time; closed unproven, it moves
  /// nothing ([_proven]).
  void _proveYours(int chatId, int ask, DateTime took) {
    (_unproven[chatId] ??= {})[ask] = took;
    if (_moves.recordOf(chatId) case final record?) _proven(chatId, record);
  }

  /// Your messages whose answer hc lost (S292), by chat: each one's turn
  /// ask, by its id, with when the server took it, until its record proves
  /// it went in or closes it ([_proveYours]). Kept in memory: a restart
  /// lets them go.
  final _unproven = <int, Map<int, DateTime>>{};

  /// Moves chat [chatId] for each message of yours its [record] proves
  /// went in since hc lost its answer ([_proveYours]): its line in
  /// Claude's own queue, or taken into a turn, as its transcript tells
  /// (S207). One its record closed unproven, or no longer holds, is let
  /// go, moving nothing.
  void _proven(int chatId, m.AgentRecord record) {
    final unproven = _unproven[chatId];
    if (unproven == null) return;
    for (final MapEntry(key: id, value: took) in unproven.entries.toList()) {
      final ask = record.asks.where((it) => it.id == id).firstOrNull;
      if (ask != null && (ask.queuedAt != null || ask.takenAt != null)) {
        _news(chatId, took);
      } else if (ask != null && ask.open) {
        continue;
      }
      unproven.remove(id);
    }
    if (unproven.isEmpty) _unproven.remove(chatId);
  }

  /// Writes on chat [chatId]'s row what came of its answers, as
  /// [answersRead] says, and its newsAt and wroteAt, as [_news] moved them,
  /// when [news].
  Future<void> _keepRead(
    int chatId, {
    DateTime? readTo,
    DateTime? answeredAt,
    bool news = false,
  }) {
    final asked = _answersAsked[chatId];
    _answersAsked[chatId] = (
      readTo: readTo?.toUtc() ?? asked?.readTo,
      answeredAt: answeredAt?.toUtc() ?? asked?.answeredAt,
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
        readTo: asked.readTo ?? chat.answersReadTo,
        answeredAt: asked.answeredAt ?? chat.answeredAt,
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
            if (asked.news) ...[t.newsAt, t.wroteAt],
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
      at: BoxDrafts.toMillis(chat.draftAt ?? chat.createdAt),
      version: chat.draftVersion,
      staged: [...?chat.staged],
      images: [...?chat.draftImages],
      chips: [...?chat.draftChips],
      extra: chat.draftExtra,
      write: chat.draftWrite,
    );
  }

  /// Each draft a write or clear stores (§6), or a stage, bring back or
  /// discard (S118), with its chat, once it is on disk.
  Stream<({int chatId, ChatDraft draft})> get draftChanges =>
      _draftChanges.stream;

  /// Replaces chat [chatId]'s draft with [text], what you typed on a device
  /// (SPEC §6), its [images] in their places, its [chips] and what the app
  /// keeps beside them, [extra] (S748; an app from before gives none of the
  /// three, and what it held of them stays, [BoxHeld.over]): the last write
  /// wins, from any device, and of words a device held, [typed] before now,
  /// those typed last ([BoxDrafts.write]). A chat's writes are
  /// stored one at a time, in the order they came, each numbered one more
  /// than the last and dated by the server's clock, its text and number on
  /// disk together; empty text clears it, numbered as any write is. Its
  /// staged messages stay as they are. Returns the draft stored, which
  /// [draftChanges] tells the chat's watchers, or the one that stands. A write
  /// the database refuses changes nothing, and fails.
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's, or a picture it keeps no more.
  Future<ChatDraft> setDraft(
    int chatId,
    String text, {
    List<DraftImage>? images,
    List<MessageChip>? chips,
    String? extra,
    DraftTyped? typed,
  }) async {
    await _hasChat(chatId);
    this.images?.checkHeld([...?images?.map((image) => image.id)]);
    return _changeBox(
      chatId,
      typed: typed,
      (held, _, _) => BoxHeld.over(
        held,
        text,
        images: images,
        chips: chips,
        extra: extra,
        staged: held.staged,
      ),
    );
  }

  /// Stages [text], the words chat [chatId]'s box holds, with its [images],
  /// [chips] and [extra] as [setDraft] takes them (S748), on top of its
  /// staged messages (S118; chat.md, Stage a message, send another, bring
  /// it back), and clears its draft as a send of yours does: one change of
  /// the chat's box, numbered, stored and told as a draft's write is (§6),
  /// whose number is the staged message's id. Returns the draft stored,
  /// its staged messages with it.
  ///
  /// With your [sendId], the app's id for it, it's staged once (S714;
  /// [SendOnce.call]): the same again stages nothing, once it was brought
  /// back or discarded too, and answers with the draft the first stored,
  /// whatever the box holds by then, so its number is that message's id.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's, or a picture it keeps no more; `invalid` for a box with no
  /// words and no picture.
  Future<ChatDraft> stage(
    int chatId,
    String text, {
    List<DraftImage>? images,
    List<MessageChip>? chips,
    String? extra,
    String? sendId,
  }) => sendOnce.call(
    sendId,
    (taken) => _stage(
      chatId,
      text,
      taken,
      images: images,
      chips: chips,
      extra: extra,
    ),
    again: (answer) => ChatDraft.fromJson(
      jsonDecode(answer!) as Map<String, Object?>,
    ),
  );

  /// [stage], its id kept by [taken] in the write that stages it.
  Future<ChatDraft> _stage(
    int chatId,
    String text,
    KeepsCall taken, {
    required List<DraftImage>? images,
    required List<MessageChip>? chips,
    required String? extra,
  }) async {
    await _hasChat(chatId);
    if (text.trim().isEmpty && (images?.isEmpty ?? true)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'nothing to stage: the box holds no words',
      );
    }
    this.images?.checkHeld([...?images?.map((image) => image.id)]);
    return _changeBox(
      chatId,
      (held, at, version) => BoxHeld.nothing(
        staged: [
          _stagedOf(
            BoxHeld.over(
              held,
              text,
              images: images,
              chips: chips,
              extra: extra,
            ),
            version,
            at,
          ),
          ...?held.staged,
        ],
      ),
      taken: taken,
    );
  }

  /// What a box [holds], staged as message [id] at [at] (S118).
  static StagedMessage _stagedOf(BoxHeld holds, int id, DateTime at) =>
      StagedMessage(
        id: id,
        text: holds.text,
        at: at,
        images: holds.images.isEmpty ? null : holds.images,
        chips: holds.chips.isEmpty ? null : holds.chips,
        extra: holds.extra,
      );

  /// Brings chat [chatId]'s staged message [stagedId] back (S118): it
  /// leaves the staged list, and its words become the draft, its pictures
  /// and chips with them (S748). A draft that holds any is staged in its
  /// place, on top, in the same change, so
  /// nothing is lost between devices. One change of the chat's box, as
  /// [stage] says; returns the draft stored.
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's, or a message it doesn't stage: never staged, or brought back
  /// or discarded already, from any device, when nothing changes.
  Future<ChatDraft> bringBack(int chatId, int stagedId) async {
    await _hasChat(chatId);
    return _changeBox(chatId, (held, at, version) {
      final (taken, left) = _unstaged(chatId, held, stagedId);
      final had = _heldIn(held);
      return BoxHeld(
        taken.text,
        images: taken.images ?? const [],
        chips: taken.chips ?? const [],
        extra: taken.extra,
        staged: [
          if (!had.isBlank) _stagedOf(had, version, at),
          ...left,
        ],
      );
    });
  }

  /// Discards chat [chatId]'s staged message [stagedId] (S118): it leaves
  /// the staged list, and the draft stays, as you typed it when you did. One
  /// change of the chat's box, as [stage] says; returns the draft stored.
  ///
  /// Throws [AgentException] `notFound` as [bringBack] does.
  Future<ChatDraft> discardStaged(int chatId, int stagedId) async {
    await _hasChat(chatId);
    return _changeBox(
      chatId,
      asTyped: true,
      (held, _, _) =>
          _heldIn(held, staged: _unstaged(chatId, held, stagedId).$2),
    );
  }

  /// What [draft] holds, with [staged] beside it.
  static BoxHeld _heldIn(ChatDraft draft, {List<StagedMessage>? staged}) =>
      BoxHeld(
        draft.text,
        images: draft.images ?? const [],
        chips: draft.chips ?? const [],
        extra: draft.extra,
        staged: staged,
      );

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

  /// Staged message [stagedId] of chat [chatId], whose box [held] is, and
  /// the others, in their order.
  ///
  /// Throws [AgentException] `notFound` for one it doesn't stage.
  (StagedMessage, List<StagedMessage>) _unstaged(
    int chatId,
    ChatDraft held,
    int stagedId,
  ) {
    final staged = held.staged ?? const <StagedMessage>[];
    for (final message in staged) {
      if (message.id == stagedId) {
        return (message, [...staged.where((other) => other.id != stagedId)]);
      }
    }
    throw refusal(
      AgentErrorKind.notFound,
      'chat $chatId stages no message $stagedId: '
      'brought back or discarded already',
      says: 'That message was sent, brought back or discarded already.',
    );
  }

  /// Changes chat [chatId]'s box, its draft and its staged messages (§6;
  /// S118), once the chat's changes before it are stored: [change] gives
  /// both from the box as it stands, the change's time by the server's
  /// clock and its number, one more than the last, by when its words were
  /// [typed], or [asTyped] before ([BoxDrafts.write]). Both are stored in one
  /// row write, with the time and number, then told to [draftChanges]; with
  /// [taken], the id of the call that asked is kept in that write too, with
  /// the draft it's answered. A change [change] refuses, or the database
  /// does, changes nothing, and fails; but one that empties the box of a
  /// message [sent] stands, whatever the disk takes ([BoxDrafts.write]).
  Future<ChatDraft> _changeBox(
    int chatId,
    BoxHeld? Function(ChatDraft held, DateTime at, int version) change, {
    KeepsCall? taken,
    DraftTyped? typed,
    bool asTyped = false,
    bool sent = false,
  }) {
    late Chat chat;
    // Only the box: any other write may have changed the row meanwhile.
    void hold(ChatDraft draft) {
      if (_chats[chatId] case final current?) {
        _chats[chatId] = _boxed(current, draft);
      }
      if (!_draftChanges.isClosed) {
        _draftChanges.add((chatId: chatId, draft: draft));
      }
    }

    return _drafts.write(
      chatId,
      box: _chats[chatId]?.sendId,
      typed: typed,
      asTyped: asTyped,
      held: () {
        final held = _chats[chatId];
        if (held == null) {
          throw AgentException(
            kind: AgentErrorKind.notFound,
            message: 'no chat $chatId',
          );
        }
        chat = held;
        return draftOf(chatId)!;
      },
      change: change,
      unkept: sent ? hold : null,
      store: (draft) async {
        Future<Chat> keep(Session db, [Transaction? tx]) => Chat.db.updateRow(
          db,
          _boxed(chat, draft),
          columns: (t) => [
            t.draft,
            t.draftAt,
            t.draftVersion,
            t.staged,
            t.draftImages,
            t.draftChips,
            t.draftExtra,
            t.draftWrite,
          ],
          transaction: tx,
        );
        await withSession(
          (db) => taken == null
              ? keep(db)
              : db.db.transaction((tx) async {
                  final kept = await keep(db, tx);
                  await taken(
                    answer: jsonEncode(draft.toJson()),
                    db: db,
                    tx: tx,
                  );
                  return kept;
                }),
        );
        hold(draft);
      },
    );
  }

  /// [chat], its box holding [draft].
  static Chat _boxed(Chat chat, ChatDraft draft) => chat.copyWith(
    draft: draft.text.isEmpty ? null : draft.text,
    draftAt: draft.at,
    draftVersion: draft.version,
    staged: switch (draft.staged) {
      final staged? when staged.isNotEmpty => staged,
      _ => null,
    },
    draftImages: switch (draft.images) {
      final images? when images.isNotEmpty => images,
      _ => null,
    },
    draftChips: switch (draft.chips) {
      final chips? when chips.isNotEmpty => chips,
      _ => null,
    },
    draftExtra: draft.extra,
    draftWrite: draft.write,
  );

  /// Each chat as a message of yours goes in, typed or held (S51's
  /// calls): what you write in it, never a launch's task.
  Stream<int> get yoursIn => _yoursIn.stream;

  /// Each new chat as it's made with your first message as its task
  /// (S642), which [yoursIn] never tells; one another agent starts isn't
  /// yours.
  Stream<int> get yourTasks => _yourTasks.stream;

  /// Clears [chatId]'s draft numbered [draft], tells [yoursIn], and moves its chat up once,
  /// as it took yours [at]: your message is news (L101; the owner,
  /// 2026-11-13: "chats that I sent a message should sort up once"), and
  /// when you wrote in it (S292). One written in a thread's box takes no
  /// draft, null, as the chat's box's stays (S94).
  void _tookYours(int chatId, DateTime at, {required int? draft}) {
    if (draft != null) unawaited(_clearDraftFor(chatId, draft));
    _news(chatId, at);
    if (!_yoursIn.isClosed) _yoursIn.add(chatId);
  }

  /// Clears [chatId]'s draft numbered [draft] once the server took it in your
  /// message, a newer one staying (S802),
  /// typed or held (§6): after the writes that came before, and before the
  /// send answers, so a write after the send comes after the clear. One the
  /// disk refuses clears it all the same ([BoxDrafts.write]), the send's own
  /// record telling the next start so (S802; [SentMessage.draftVersion]). Any
  /// other failure is logged; the send stands.
  Future<void> _clearDraftFor(int chatId, int draft) async {
    if (!_chats.containsKey(chatId)) return;
    try {
      await _changeBox(
        chatId,
        (held, _, _) =>
            held.version == draft ? BoxHeld.nothing(staged: held.staged) : null,
        sent: true,
      );
    } on Object catch (error) {
      _log('could not clear chat $chatId\'s draft: $error');
    }
  }

  /// The chat whose agent ran in hc terminal [terminal] at [at], or null
  /// when that terminal wasn't one of the app's (SPEC §9.4): the chat its
  /// `ruddr.chat` label names, else the newest chat whose row names the
  /// terminal. Either was created by [at]: an address hc gives again, after
  /// its state is wiped, never names an older message's sender.
  ///
  /// A chat's own address ([addressOfChat]), which names a sender with no
  /// terminal as its message went in, is that chat, while the server has it.
  int? chatAt(String terminal, DateTime at) {
    if (_chatAddress.firstMatch(terminal) case final address?) {
      final chatId = int.parse(address[1]!);
      return _chats.containsKey(chatId) ? chatId : null;
    }
    bool created(Chat? chat) => chat != null && !chat.createdAt.isAfter(at);
    final labelled = switch (gateway.terminals[terminal]) {
      final HcTerminal found => chatIdOf(found),
      null => null,
    };
    if (labelled != null && created(_chats[labelled])) return labelled;
    Chat? newest;
    for (final chat in _chats.values) {
      if (_stateOf(chat.id).hcAddress != terminal || !created(chat)) {
        continue;
      }
      if (newest == null || chat.createdAt.isAfter(newest.createdAt)) {
        newest = chat;
      }
    }
    return newest?.id;
  }

  /// Chat [chatId]'s own address, `chat:7`, as `ruddr agent send` takes it:
  /// it names the chat whatever terminal its agent runs in, or none.
  static String addressOfChat(int chatId) => 'chat:$chatId';

  static final _chatAddress = RegExp(r'^chat:(\d{1,9})$');

  /// Chat [chatId]'s agent in the fleet, the one way to ask for it (S753):
  /// the terminal its record names, running or ended, whatever other of its
  /// chat's hc holds, as one before it whose end is under way. While its
  /// record names none, as its launch waits for hc's answer, the one that
  /// runs, else the one that ended last. Null when it has none now.
  AgentView? agentOf(int chatId) {
    final views = _views.ofChat(chatId);
    if (views.isEmpty) return null;
    if (_stateOf(chatId).hcAddress case final own?) {
      return views.where((view) => view.id == own).firstOrNull;
    }
    return views.where((view) => view.live).firstOrNull ?? views.last;
  }

  /// Each line only the live tail brings, since the transcript doesn't hold
  /// it (§12.3): a session coming in that waits to stop outside, or didn't
  /// come in (§8.5), and a second agent on a chat's session, stopped.
  Stream<LiveLine> get liveLines => _liveLines.stream;

  /// Shows [line], a record of the server's own that another service keeps,
  /// as a routine's (S682), in chat [chatId] now ([liveLines]).
  void tellLine(int chatId, ChatItem line) {
    if (!_liveLines.isClosed) _liveLines.add((chatId: chatId, line: line));
  }

  /// Takes line [id], told by [tellLine], out of chat [chatId]
  /// ([linesGone]).
  void tellLineGone(int chatId, String id) {
    if (!_linesGone.isClosed) _linesGone.add((chatId: chatId, id: id));
  }

  /// The line a chat bringing a session in shows in its `resync` (§8.5):
  /// while the session stops outside, that it waits; once the chat ended
  /// before its agent ran, as after a restart during the wait, that the
  /// session can be brought in again. Null for any other chat, and for one
  /// whose launch hc has yet to answer, which hc may still run.
  ChatItem? bringLine(int chatId) {
    final waiting = _waiting[chatId];
    if (waiting != null) return waiting;
    final chat = _chats[chatId];
    final state = _stateOf(chatId);
    // Its launch may still run: it holds the session yet.
    if (state.launchUnanswered) return null;
    final endedAt = state.endedAt;
    if (chat?.sessionId == null || state.hcAddress != null || endedAt == null) {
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

  /// Each chat whose Pages you took a link off ([removeLink]), once it's
  /// kept.
  Stream<int> get linksRemoved => _linksRemoved.stream;
  final _linksRemoved = TellsInOrder<int>();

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
  /// process holds, as Codex Desktop's daemon holds the ones it opened, or
  /// a Grok session or Antigravity conversation another of theirs has
  /// open (`running`; S388), and a Claude session that runs, or may
  /// (`running`),
  /// unless the request asks to stop it. Then the chat exists at once, says
  /// it waits, and the session's process ends once its record says it's
  /// idle, before the launch. The chat is named after the session's first
  /// message.
  ///
  /// A session's launch returns once hc runs its agent, as any does, and the
  /// chat tells the rest (S693): it's in once its agent loaded the session
  /// ([_hasLoaded]), however long that takes. One that ends first stays,
  /// stopped, with its session for a resume, and so does one whose session
  /// another process took meanwhile ([_openElsewhere]). One hc tells
  /// nothing of for [m.AgentMachine.noStatusAfter] is called, as any start.
  ///
  /// Only hc's refusal removes the chat row (§12.3). When its answer is
  /// lost, hc may have run the agent: the row stays, and the launch returns
  /// the agent hc already reported, or fails naming the chat its agent will
  /// join. While the server starts, it waits for the chat rows and hc's
  /// first snapshot, so a session a chat holds is never taken for a free
  /// one and no process is signalled before both are read; it fails as
  /// `unavailable` when hc's first try gives no snapshot.
  ///
  /// With your [sendId], the app's id for it, it launches once (S629), its
  /// chat's row keeping the id ([Chat.sendId]): a launch of an id sent
  /// before waits for the one before it, then answers with that chat's
  /// agent ([_launchedBefore]). One hc refused left no chat, and goes as a
  /// first. A session comes in once by itself, however often it's asked
  /// ([bringIn]), its id unread.
  ///
  /// One an agent starts while Pause all stands waits (S696; §21): its chat
  /// is made, paused for it with its first message held, and its agent,
  /// not live, is returned at once; it starts as it's resumed
  /// ([heldByAll]). One you start yourself runs.
  Future<AgentView> launch(LaunchRequest request, {String? sendId}) async {
    if (sendId == null || request.session != null) {
      return (await _launch(request)).agent;
    }
    return sendOnce.once(sendId, () async {
      await _readBoth();
      final before = chatSentWith(sendId);
      return before == null
          ? (await _launch(request, sendId: sendId)).agent
          : _launchedBefore(before.id!, request);
    });
  }

  /// The answer to a launch sent again, as [request], whose id chat
  /// [chatId] was launched with (S629): the chat's agent, live or not, as
  /// hc reports it, or as it was once hc no longer does. A chat whose launch
  /// never ran, as a restart found hc never took it or its answer was lost
  /// and no terminal came, launches again now, in its place ([_replay]),
  /// with the first message it holds for its agent, or [request]'s where a
  /// stop came before it was held ([_holdFirst]). While hc may still run it,
  /// its answer lost, it waits for its terminal, or for its record's wait
  /// for one to run out.
  Future<AgentView> _launchedBefore(int chatId, LaunchRequest request) async {
    // Squared with what hc runs, as a restart leaves it to.
    await ready;
    await _moves.idleOf(chatId);
    bool waits() =>
        agentOf(chatId) == null &&
        _moves.recordOf(chatId)?.starting?.phase == m.LaunchPhase.lost;
    if (waits()) {
      await _moves.moved.firstWhere(
        (event) => event.chatId == chatId && !waits(),
        orElse: () => throw refusal(
          AgentErrorKind.unavailable,
          'the server stopped while chat $chatId waited for its agent',
          says: 'Ruddr restarted before the agent started. Try again.',
        ),
      );
      await _moves.idleOf(chatId);
    }
    if (agentOf(chatId) case final agent?) return agent;
    final record = _moves.recordOf(chatId);
    final chat = _chats[chatId];
    if (record == null || chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    if (record.stand is m.Ended && !record.hadTerminal && !record.archived) {
      await _holdFirst(
        chat,
        session: null,
        firstTask: _firstTask(request, yours: true),
        firstImages: request.images ?? const [],
        taskFrom: null,
      );
      return _replay(
        chat,
        request,
        null,
        because:
            'chat $chatId never ran, and its launch was sent again: '
            'launching it',
      );
    }
    return _notLive(chat);
  }

  /// [chat]'s agent while none of it runs, by the terminal its row keeps.
  AgentView _notLive(Chat chat) => AgentView(
    id: _stateOf(chat.id).hcAddress ?? '',
    chatId: chat.id!,
    kind: chat.agentKind,
    cwd: chat.cwd,
    live: false,
    pendingApprovals: [],
  );

  /// Brings [request]'s session in (§8.5), again as often as it's asked:
  ///
  /// - **Brought in.** No chat holds it: a new chat resumes it, as
  ///   [launch] does.
  /// - **Already in.** The chat that holds it has its agent running, hc
  ///   reporting its terminal: that chat's live agent, and nothing else is
  ///   done. A terminal the chat was still waiting on, or a late one live
  ///   after its own ended, becomes its own first.
  /// - **Replayed.** The chat that brings it in has a launch hc never
  ///   answered (its answer lost), and nothing tells it ran: hc's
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
  /// thread, a Grok session or an Antigravity conversation open elsewhere
  /// comes in once you close it there (S388). With
  /// [request]'s coordinatorChatId, it comes in as that chat's member named
  /// [memberName], a child of that chat's agent once it's in; the caller
  /// checks that it may. [by] asks it: you, or an agent on your ask
  /// (S565).
  ///
  /// Asked again, as the app does when its answer is lost on the way (A338,
  /// L697), it answers the chat the session comes in as already, and does
  /// nothing else, whether that chat stands yet or not.
  ///
  /// Throws as [bringIn] does, before the chat stands.
  Future<BringInStart> beginBringIn(
    LaunchRequest request, {
    String? memberName,
    Asker by = Asker.you,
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
    await _readBoth();
    final asked = (
      session: request.session!,
      kind: request.kind,
      cwd: _folderOf(request.cwd),
      coordinator: coordinator,
    );
    if (_beginning[asked] case final begun?) return begun;
    if (_comesInAlready(asked) case final already?) return already;
    final started = Completer<BringInStart>();
    _beginning[asked] = started.future;
    final launch = _launch(
      // An agent whose records name its running sessions, as Claude's,
      // stops where it runs; Codex's waits there for its close.
      request.copyWith(stop: programOf(request.kind)?.recordsRuns ?? false),
      member: coordinator == null
          ? null
          : (
              coordinatorChatId: coordinator,
              name: memberName!,
              parent: null,
              role: null,
            ),
      waiting: true,
      by: by,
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
    try {
      return await started.future;
    } finally {
      unawaited(_beginning.remove(asked));
    }
  }

  /// The bring-ins of [beginBringIn] whose chat doesn't stand yet, each by
  /// what it was asked, with its answer to come.
  final _beginning = <_AskedIn, Future<BringInStart>>{};

  /// How the session [asked] names comes in, in the chat it was brought in
  /// as, asked the same, while that chat waits for it, launches it, is at
  /// rest (S944), or is held by Pause all; null for none, and for one whose
  /// launch hc never answered, which goes again ([bringIn], replayed).
  BringInStart? _comesInAlready(_AskedIn asked) {
    final chat = _rowHolderOf(asked.session);
    if (chat == null ||
        chat.agentKind != asked.kind ||
        chat.cwd != asked.cwd ||
        chat.coordinatorChatId != asked.coordinator) {
      return null;
    }
    final chatId = chat.id!;
    BringInStart already(ComingIn? coming) => BringInStart(
      outcome: BringInOutcome.alreadyIn,
      chatId: chatId,
      coming: coming,
    );
    if (heldByAll(chatId) || asleep(chatId)) return already(null);
    if (_stateOf(chatId).launchUnanswered) return null;
    return switch (_moves.recordOf(chatId)?.starting?.comingIn) {
      final coming? => already(coming),
      null when _launchingNow(chatId) => already(ComingIn.loading),
      null => null,
    };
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
        !_takingUp.add(chatId)) {
      return;
    }
    _log('taking up chat $chatId\'s session $session, which was coming in');
    final kind = chat.agentKind;
    try {
      final found = await outside.find(kind, chat.cwd, session);
      if (found == null) {
        throw refusal(
          AgentErrorKind.notFound,
          'no session $session in ${chat.cwd}',
          says: 'That session\'s history is no longer there.',
        );
      }
      final coordinator = chat.coordinatorChatId;
      try {
        await _waitToComeIn(
          chatId,
          session,
          kind: kind,
          path: found.path,
          member: coordinator == null
              ? null
              : (
                  coordinatorChatId: coordinator,
                  name: chat.memberName ?? '',
                  parent: null,
                  role: chat.role,
                ),
        );
      } on Object {
        // Told already, or left for the next start.
        if (!_closed) _takingUp.remove(chatId);
        return;
      }
    } on Object catch (error) {
      _takingUp.remove(chatId);
      // Stopping again, the wait stays for the start after (S100).
      if (!_closed && error is! ReadsOver) await _didNotComeIn(chatId, error);
      return;
    }
    try {
      await _launches(
        _replay(
          _chats[chatId]!,
          LaunchRequest(kind: kind, cwd: chat.cwd, session: session),
          session,
          because:
              'chat $chatId\'s session $session can come in now: '
              'launching it',
        ),
      );
    } on Object catch (error) {
      _loads.leave(chatId);
      // A lost answer keeps the chat for its agent, as a replay's does.
      _log('chat $chatId\'s session $session didn\'t launch: $error');
    } finally {
      _takingUp.remove(chatId);
    }
  }

  /// [request]'s launch, or its session's bring-in: [onChat] hears of the
  /// chat once it stands, with how the session is coming; [waiting], a
  /// session that runs elsewhere comes in once it can, as [beginBringIn]
  /// has it. One that runs nowhere comes in at rest, with no agent started
  /// for it (S944). [taskFrom] is the terminal its task comes from, for hc's
  /// wrapper (§9.4); null for yours. [sendId] is the app's id for it, which
  /// its chat's row keeps (S629).
  Future<({BringInOutcome outcome, AgentView agent})> _launch(
    LaunchRequest request, {
    _Member? member,
    _OnChat? onChat,
    bool waiting = false,
    String? taskFrom,
    Asker by = Asker.you,
    String? sendId,
  }) async {
    final askedUnder = _pullOfAll;
    await _readBoth();
    if (request.kind == AgentKind.unknown) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'unknown agent kind',
      );
    }
    if (await here?.gone?.call(request.kind) ?? false) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: '${programNameOf(request.kind)} isn\'t installed here',
      );
    }
    // A chat started in No project's own folder (S353; agents.md, Chats
    // with no project) runs in a folder of its own there, made as its row
    // is; until then it's in No project's, where its project, none, and
    // its role are found.
    final cwd = _folderOf(request.cwd);
    final home = this.home;
    final noProject = home != null && RuddrFolder.namesNoProject(home, cwd);
    if (noProject) {
      if (request.session != null) {
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message:
              'a session comes in from the folder it ran in, never No '
              'project\'s',
        );
      }
    } else if (!cwd.startsWith('/') || !Directory(cwd).existsSync()) {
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
      ChatImages.checkIn(images, firstImages);
    }
    // Its chips in its agent's own form, and yours starting with a command
    // its agent's terminal keeps refused, before any chat is made (S230).
    final firstTask = session == null
        ? _firstTask(request, yours: taskFrom == null)
        : (text: request.task ?? '', chips: const <MessageChip>[]);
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
    // it, launches as the id the list gives (S85); any other as given. A
    // tab that names its family follows its list, read first where it
    // never was (L521).
    final asked = _given(request.model);
    if (session == null) await models?.settled(request.kind);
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
      throw refusal(
        AgentErrorKind.invalid,
        'session $session is chat ${holder.id}\'s'
        '${holder.memberName == null ? '' : ', ${holder.memberName}'}',
        says: 'This session is a chat in Ruddr already.',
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
    // The tab it follows, if any (S568; other-agents.md, *Models from the
    // agent*): its card's pick's, by the tab's name or its latest's id;
    // else its role's, by the tab's short name alone, as `opus`, a role
    // that names a version holding to it; else its agent's own default's,
    // as its card shows it, its model and its effort known; none for a
    // session brought in, which ran on what it ran on, and a card that
    // showed no tab.
    final roleModel = onRoleAgent ? role.role.model : null;
    final follows = session != null
        ? null
        : asked != null
        ? models?.tabOf(request.kind, askedId ?? asked)
        : roleModel != null
        ? models?.tabNamed(request.kind, roleModel)
        : models?.ownTabOf(request.kind);
    // What it runs on, which the row keeps for every launch after (§8.5):
    // the tab's latest for one that follows a tab, as each launch passes.
    final namedModel =
        (follows == null ? null : models?.latestOf(request.kind, follows)) ??
        askedId ??
        asked ??
        roleModel;
    final namedEffort =
        _given(request.effort) ?? (onRoleAgent ? role.role.effort : null);
    // An agent whose launch names both in one word starts on neither alone:
    // the other is filled in, as for a move to it (A526).
    final (
      :model,
      :effort,
    ) = session == null && (programOf(request.kind)?.namesBothInOne ?? false)
        ? models?.filledIn(
                request.kind,
                model: namedModel,
                effort: namedEffort,
              ) ??
              (model: namedModel, effort: namedEffort)
        : (model: namedModel, effort: namedEffort);
    // Its agent's calls of the agents' CLI carry a token made with the
    // chat's secret, which the row keeps from here; and the token's hash.
    final secret = newTokenSecret(_secure);
    final token = newToken(_secure, secret);
    // A new Codex session holds its skills from its developer instructions.
    final skills = _skillsFor(request.kind, member?.coordinatorChatId);
    // One that runs nowhere comes in at rest (S944): nothing starts for it
    // until it's written to, whoever asked for it, and Pause all or not.
    // Else what it waits for before it can come in (S100), on its row from the
    // insert, so a restart takes it up again.
    final rests = fresh != null && fresh.run == null && !fresh.open;
    final wait = fresh == null || rests
        ? null
        : _waitOf(member: member, run: fresh.run, open: fresh.open);
    final Chat chat;
    try {
      // The subscription it runs on (S203): the first with room, the one
      // whose week resets first (limits/p2 A), its model's own week
      // counting too (S500), for an agent that takes one.
      final subscription = LaunchRecipe.takesCredential(request.kind)
          ? await startsOn(
              request.kind,
              model: _ownWeekOf(request.kind, model),
            )
          : null;
      final projectId = await _projectFor(cwd, member?.coordinatorChatId);
      // A label that came while the server looked: that one's (§8.5).
      final held = rests ? _labelHolderOf(session!) : null;
      if (held != null) {
        throw refusal(
          AgentErrorKind.invalid,
          'session $session is $held',
          says: 'This session is a chat in Ruddr already.',
        );
      }
      final made = _now();
      final why = member == null ? 'a chat' : 'member ${member.name}';
      Chat? inserted;
      final (_, asked) = await _moves.first(
        rests
            ? m.BringInAtRest(request.kind, why: why, by: by)
            : wait == null
            ? m.FirstLaunch(request.kind, why: why, by: by)
            : m.BringIn(request.kind, step: wait, why: why, by: by),
        held: projectId != null && (renaming?.call(projectId) ?? false),
        allPaused: pauseAllStands,
        insert: (moved) async {
          final row = await withSession(
            (db) => _rows.insertFirst(
              db,
              _newChat(
                kind: request.kind,
                cwd: cwd,
                projectId: projectId,
                made: made,
                // Your first message, its task, is the first you wrote in
                // it (S292), as it's held for its agent below.
                wrote:
                    session == null &&
                    taskFrom == null &&
                    (firstTask.text.isNotEmpty || firstImages.isNotEmpty),
                request: request,
                fresh: fresh,
                session: session,
                roleName: roleName,
                roleBody: roleBody,
                member: member,
                token: token,
                secret: secret,
                model: model,
                effort: effort,
                follows: follows,
                skills: skills,
                leaving: leaving,
                subscription: subscription,
                sendId: sendId,
              ),
              moved.record,
              moved.logs,
              folderOf: noProject
                  ? (chatId) => _noProjectFolder(home, chatId)
                  : null,
            ),
          );
          // Its projection, as [start] keeps each row.
          _chats[row.id!] = inserted = row.copyWith(agentRecord: null);
          return row.id!;
        },
      );
      if (asked case m.Refused(:final reason, :final says)) {
        throw refusal(AgentErrorKind.invalid, reason, says: says);
      }
      chat = inserted!;
      if (chat.wroteAt != null && !_yourTasks.isClosed) {
        _yourTasks.add(chat.id!);
      }
    } finally {
      if (session != null) _bringing.remove(session);
    }
    if (fresh != null) await takesHistory(chat.id!, path: fresh.found.path);
    if (rests) {
      _announce(chat);
      _log('chat ${chat.id} came in at rest, with session $session');
      onChat?.call(chat.id!, BringInOutcome.broughtIn, null);
      return (outcome: BringInOutcome.broughtIn, agent: _notLive(chat));
    }
    if (heldByAll(chat.id!)) {
      if (session == null) {
        await _holdStart(
          chat,
          firstTask: firstTask,
          firstImages: firstImages,
          taskFrom: taskFrom,
        );
      }
      onChat?.call(chat.id!, BringInOutcome.broughtIn, null);
      return (
        outcome: BringInOutcome.broughtIn,
        agent: await _untilResumeAll(chat),
      );
    }
    if (session != null) {
      onChat?.call(chat.id!, BringInOutcome.broughtIn, wait);
    }
    // Pulled as its row was written, or since you asked it (S776): it stops
    // as it's up (S696). One you start while it stands runs.
    if (pauseAllStands && (by != Asker.you || askedUnder != _pullOfAll)) {
      await _moves.ask(chat.id!, const m.Pause(why: m.PauseCause.pauseAll));
    }
    try {
      // Shown from the request on, while its session waits.
      if (session != null) {
        _announce(chat);
        _takingUp.add(chat.id!);
        try {
          await _waitToComeIn(
            chat.id!,
            session,
            kind: request.kind,
            path: fresh!.found.path,
            member: member,
            now: (run: fresh.run, open: fresh.open),
          );
        } on Object catch (error) {
          throw _agentError(error) ?? error;
        }
      }
      return await _launchOf(
        chat,
        request,
        session: session,
        member: member,
        token: token,
        skills: skills,
        leaving: leaving,
        firstImages: firstImages,
        firstTask: firstTask,
        taskFrom: taskFrom,
      );
    } on Object {
      _loads.leave(chat.id!);
      rethrow;
    } finally {
      if (session != null && !_closed) _takingUp.remove(chat.id!);
    }
  }

  /// The chats whose session's history is being taken ([takesHistory]).
  final _takingHistory = <int, Future<void>>{};

  /// Takes onto chat [chatId]'s row what the session it brings in tells
  /// before its agent runs here (S944), from its transcript at [path], looked
  /// for without one: for one at rest, what it ran with; then its transcript
  /// ([nameTranscript]), whose row says that all of it was taken. Its chat
  /// shows its history from there, which its agent's first word confirms, or
  /// moves. Nothing for one that was taken, or whose agent ran here since.
  ///
  /// Asked as it's brought in, and again at each read of its row until it was
  /// taken (ChatList), as its server may stop in between; and a transcript
  /// the server writes itself is begun once what its reader runs on came
  /// (S575), up to now, as before a launch of it ([_startsAfter]).
  Future<void> takesHistory(int chatId, {String? path}) =>
      _takingHistory[chatId] ??= _takeHistory(chatId, path: path).whenComplete(
        () {
          _takingHistory.remove(chatId);
        },
      );

  Future<void> _takeHistory(int chatId, {String? path}) async {
    final chat = _chats[chatId];
    final session = chat?.sessionId;
    bool waits() => _moves.recordOf(chatId)?.yetToRunHere ?? false;
    if (chat == null || session == null || !waits()) return;
    final kind = chat.agentKind;
    try {
      final rows = await chatTranscripts?.call(chatId);
      if (rows?.any((row) => row.sessionId == session) ?? false) return;
      final found =
          path ?? (await outside?.find(kind, chat.cwd, session))?.path;
      if (found == null || !waits()) return;
      // One that waits where it runs has them read as it ends there, with
      // what its process ran with ([_waitToComeIn]).
      if (_moves.recordOf(chatId)!.cameAtRest) {
        await _keepSessionChoices(chatId, found, null);
        // One shown already, as after a stop, says it on its row now; one that's
        // brought in is shown once it's all taken.
        if (path == null) {
          if (_chats[chatId] case final chat?) _announce(chat);
        }
      }
      final written = programOf(kind)?.mirror == null
          ? found
          : (await mirrorComingIn?.call(kind, session))?.path;
      if (written == null || !waits()) return;
      await nameTranscript?.call(chatId, session, kind: kind, path: written);
    } on Object catch (error) {
      _log.couldNot('take the history of chat $chatId\'s session', error);
    }
  }

  /// Holds what new chat [chat] gives its agent as it starts, which Pause
  /// all holds till then (S696): its first launch is its resume's, as any
  /// paused chat's.
  Future<void> _holdStart(
    Chat chat, {
    required _FirstTask firstTask,
    required List<ChatImage> firstImages,
    required String? taskFrom,
  }) async {
    try {
      await _holdFirst(
        chat,
        session: null,
        firstTask: firstTask,
        firstImages: firstImages,
        taskFrom: taskFrom,
      );
    } on Object {
      await _forgetNew(chat);
      rethrow;
    }
  }

  /// New chat [chat]'s agent, not live, as Pause all holds it until Resume
  /// all, or your own resume of it, starts it (S696): shown from now on. One
  /// pulled as its row was written, passed by, starts at once.
  Future<AgentView> _untilResumeAll(Chat chat) async {
    final chatId = chat.id!;
    _announce(chat);
    // Its thread says it's paused, as any one's Pause all holds.
    final at = _stateOf(chatId).pausedAt ?? _now();
    if (await _recordPause(chatId, at) case final pause?) {
      _tellPause(chatId, pause, resumed: false);
    }
    _log('chat $chatId waits to start: Pause all stands');
    if (!_standsBeside(chatId)) {
      await _moves.ask(
        chatId,
        m.Resume(why: m.ResumeCause.all, pull: _pullOfAll),
      );
    }
    return _notLive(chat);
  }

  /// Makes chat [chatId]'s own folder, a chat's in no project, in [home]
  /// (S353; RuddrFolder.ofChat), with the folders it's in, and returns it.
  ///
  /// Throws [AgentException] `failed` for one it couldn't make, in the
  /// system's words.
  Future<String> _noProjectFolder(String home, int chatId) async {
    final folder = RuddrFolder.ofChat(home, chatId);
    try {
      await Directory(folder).create(recursive: true);
    } on FileSystemException catch (error) {
      throw refusal(
        AgentErrorKind.failed,
        'couldn\'t make $folder: '
        '${error.osError?.message ?? error.message}',
        says: 'Ruddr couldn\'t make a folder for this chat. Try again.',
      );
    }
    _log('made $folder for chat $chatId, in no project');
    return folder;
  }

  /// Trusts [folder] for an agent of [kind] before each launch of it there
  /// ([trust]; S604): you asked for it, so it doesn't ask you again. One it
  /// couldn't is logged, and its agent asks its own question there.
  Future<void> _trust(String folder, AgentKind kind) async {
    try {
      await trust?.call(folder, kind);
    } on Object catch (error) {
      _log('could not trust $folder: $error');
    }
  }

  /// The version of its CLI that chat [chatId]'s agent runs, as its terminal's
  /// label or its transcript names it (S147), whatever was installed since; the
  /// installed one with none running, as [program] starts on it (S775).
  String? _versionOf(int chatId, AgentProgram program) =>
      _moves.recordOf(chatId)?.liveTerminal?.version ??
      installedVersion?.call(program.kind);

  /// [request]'s first message, its chips written in its agent's own form
  /// as a message's in its chat are ([_give]; S230, MessageChips): yours,
  /// with [yours], refused `invalid` when it starts with a command its
  /// agent's terminal keeps. Its chips come with it, where each stands in
  /// it, for an agent that takes the chat over first ([_formOf]; S757).
  _FirstTask _firstTask(LaunchRequest request, {required bool yours}) {
    final task = request.task ?? '';
    final chips = request.chips ?? const <MessageChip>[];
    final program = programOf(request.kind);
    if (program == null) return (text: task, chips: const []);
    final written = MessageChips.written(task, chips, program);
    if (yours) {
      MessageChips.refuseKept(
        written.text,
        program,
        installedVersion?.call(program.kind),
      );
    }
    return written;
  }

  /// The credential [chat]'s launch takes (S203, S319; subscriptions.md, A
  /// credential per process): on a subscription other than Main, its id
  /// and a file: for a token, one of [credentials] holding it, written
  /// now, readable by you alone, for the launch's shell to read into its
  /// process and remove (LoginShell.credential), the file the chat's
  /// launch before it left, should its shell not have run, going first;
  /// for a login file, as Grok's and Codex's, that file itself, which its
  /// process reads and refreshes in place, readied for it with the flags
  /// that gives its launch (AgentProgram.readyLogin; S572), as Codex's
  /// home's links and its hooks' state. One removed since launches on the
  /// one added again under its name (Subscriptions.standingFor; S391).
  /// Null on Main, for an agent that takes none, and for a chat whose
  /// subscription was removed since with none added again under its name,
  /// which launches on Main.
  ///
  /// Throws [AgentException] `unavailable` with no [credentials] folder, or
  /// one the file can't be written in: a chat on a subscription never runs
  /// on Main in its place. So once the server stopped ([_tooLate]).
  Future<_Credential?> _credentialOf(Chat chat) {
    if (_tooLate(chat.id!) case final late?) return Future.error(late);
    final readied = _readyCredential(chat);
    // A stop waits it out, as the rules' ([close]).
    unawaited(_write(readied));
    return readied;
  }

  /// Makes ready what [_credentialOf] gives.
  Future<_Credential?> _readyCredential(Chat chat) async {
    final kept = chat.subscriptionId;
    if (kept == null || !LaunchRecipe.takesCredential(chat.agentKind)) {
      return null;
    }
    final row = subscriptions?.standingFor(chat.agentKind, kept);
    if (row == null) {
      _log('chat ${chat.id}\'s subscription $kept is gone: it runs on Main');
      return null;
    }
    final id = row.id!;
    if (row.loginFile case final login?) {
      await _dropCredential(chat.id!);
      final flags =
          await programOf(chat.agentKind)?.readyLogin(
            login,
            home: homes[chat.agentKind],
            log: _log,
          ) ??
          const <String>[];
      return (subscription: id, file: login, flags: flags);
    }
    final files = _tokenFiles;
    if (files == null) {
      throw refusal(
        AgentErrorKind.unavailable,
        'chat ${chat.id} runs on ${row.name}, and no folder keeps '
        'its token for its launch',
        says: 'The agent couldn\'t start: Ruddr can\'t write to its folder.',
      );
    }
    await _dropCredential(chat.id!);
    final String file;
    try {
      file = await files.write('${chat.id}', row.token);
    } on Object catch (error) {
      throw refusal(
        AgentErrorKind.unavailable,
        'chat ${chat.id}\'s token for ${row.name} couldn\'t be '
        'written: $error',
        says: 'The agent couldn\'t start: Ruddr can\'t write to its folder.',
      );
    }
    _credentialFiles[chat.id!] = file;
    return (subscription: id, file: file, flags: const <String>[]);
  }

  /// Removes the token's file [chatId]'s latest launch wrote, as hc ran
  /// nothing of it, or a launch after it writes its own (S203).
  Future<void> _dropCredential(int chatId) async {
    final path = _credentialFiles.remove(chatId);
    if (path == null) return;
    try {
      await _tokenFiles?.drop(path);
    } on FileSystemException catch (error) {
      _log('chat $chatId\'s token file couldn\'t be removed: ${error.message}');
    }
  }

  /// Sweeps [credentials] as the server starts (S203): a token's file is a
  /// launch's until its shell reads it, and none from before runs now.
  Future<void> _sweepCredentials() async => _tokenFiles?.sweep(_log);

  /// A new chat's row, as [_launch] inserts it: one you [wrote] in, its
  /// task your first message.
  Chat _newChat({
    required AgentKind kind,
    required String cwd,
    required int? projectId,
    required DateTime made,
    required bool wrote,
    required LaunchRequest request,
    required _Coming? fresh,
    required String? session,
    required String? roleName,
    required String? roleBody,
    required _Member? member,
    required String token,
    required String secret,
    required String? model,
    required String? effort,
    required String? follows,
    required String? skills,
    required _Leaving leaving,
    required int? subscription,
    required String? sendId,
  }) => Chat(
    agentKind: kind,
    cwd: cwd,
    projectId: projectId,
    createdAt: made,
    // Made or brought in, it has news for you (S89).
    newsAt: made.toUtc(),
    // Made with your first message, you wrote in it then (S292).
    wroteAt: wrote ? made.toUtc() : null,
    avatarSeed: switch (request.avatarSeed) {
      final seed? when seed.isNotEmpty => seed,
      _ => _drawSeed(),
    },
    // The one you gave it (S100); else, for a session its agent gave no
    // title, its first message. A titled one takes none of yours: its row
    // follows its agent's title (S197; SPEC §8.5).
    name:
        _given(request.name) ??
        (fresh?.found.title == null ? fresh?.found.firstMessage : null),
    // The hold on the session, on disk from here (§8.5).
    sessionId: session,
    role: roleName ?? member?.role,
    roleBody: roleBody,
    coordinatorChatId: member?.coordinatorChatId,
    memberName: member?.name,
    tokenHash: tokenHashOf(token),
    tokenSecret: secret,
    model: model,
    effort: effort,
    launchKept: true,
    // The tab it follows, kept from its start (S568).
    followsTab: follows,
    followsKept: true,
    // A Codex session's skills (S45) and what its launch leaves out (S121,
    // S124); an Antigravity session's role and skills are in its rules
    // (S337).
    skillsHash: session != null
        ? null
        : _hashAtStart(request.kind, body: roleBody, skills: skills),
    leftOutHash: leaving.leftOut.hash,
    subscriptionId: subscription,
    sendId: sendId,
    // Its draft's numbers go on from its new chat's box's (S748).
    draftVersion: sendId == null ? 0 : draftBecomes?.call(sendId) ?? 0,
  );

  /// [chat]'s first launch, once its session can come in: its first task
  /// held for its agent, the run, and hc's answer as its record's move. One
  /// that brings a [session] in was shown as it waited to (S100): it stays,
  /// ended, where another's goes.
  Future<({BringInOutcome outcome, AgentView agent})> _launchOf(
    Chat chat,
    LaunchRequest request, {
    required String? session,
    required _Member? member,
    required String token,
    required String? skills,
    required _Leaving leaving,
    required List<ChatImage> firstImages,
    required _FirstTask firstTask,
    required String? taskFrom,
  }) async {
    final cwd = chat.cwd;
    final chatId = chat.id!;
    final kept = _chats[chatId]!;
    final String? rulesFolder;
    final _Credential? credential;
    try {
      (:rulesFolder, :credential) = await _readies(kept, body: chat.roleBody);
    } on Object catch (error) {
      // Its rules or its token's file couldn't be written: hc runs
      // nothing, and the chat goes as a launch hc refused goes (S385).
      if (session != null) {
        await _didNotComeIn(chatId, error);
      } else {
        await _forgetNew(chat);
      }
      rethrow;
    }
    _tellUnknownFeatures(chatId, 1, leaving.leftOut);
    final recipe = LaunchRecipe.forAgent(
      kind: request.kind,
      chatId: chatId,
      hooksDirectory: hooksDirectory,
      credential: credential?.given,
      mainHome: homes[request.kind],
      loginFlags: credential?.flags ?? const [],
      paths: launchPaths,
      model: kept.model,
      effort: kept.effort,
      permissionMode: kept.permissionMode,
      session: session,
      cwd: cwd,
      instructions: chat.roleBody,
      token: token,
      // The quiet skill for the agent you talk to, never a member.
      quiet: chat.coordinatorChatId == null,
      skillsText: skills,
      leftOut: leaving.leftOut,
      settings: leaving.settings,
      rulesFolder: rulesFolder,
      cliVersion: installedVersion?.call(request.kind),
    );
    try {
      await _holdFirst(
        kept,
        session: session,
        firstTask: firstTask,
        firstImages: firstImages,
        taskFrom: taskFrom,
      );
    } on Object {
      await _forgetNew(chat);
      rethrow;
    }
    if (session != null) {
      await _startsAfter(chatId, 1, request.kind, cwd, session);
    }
    // A label that came while the server looked, read with nothing awaited
    // before the launch: never two agents on one session (§8.5).
    final labelled = session == null ? null : _labelHolderOf(session);
    if (labelled != null) {
      final error = refusal(
        AgentErrorKind.invalid,
        'session $session is $labelled',
        says: 'This session is a chat in Ruddr already.',
      );
      await _didNotComeIn(chatId, error);
      throw error;
    }
    final HcTerminal terminal;
    try {
      terminal = await gateway.run(
        argv: recipe.argv,
        cwd: cwd,
        env: recipe.env,
        // Its terminal names its attempt (S156, ruling 5).
        labels: {...recipe.labels, ..._launchLabels(chatId, 1)},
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
      if (_refused(error)) {
        await _dropCredential(chatId);
        if (session != null) {
          // Shown since the request, and its session stopped outside: it
          // stays, ended, what you wrote to it Not sent (S766), and hc's
          // refusal ends its hold.
          await _leaveNotSent(chatId, _agentError(error) ?? error);
          await _didNotComeIn(chatId, error);
        } else {
          await _forgetNew(chat);
        }
        throw _agentError(error) ?? error;
      }
      return (
        outcome: BringInOutcome.broughtIn,
        agent: await _lost(chatId, error, attempt: 1),
      );
    }
    await _joinedAs(chatId, 1, terminal);
    _stopSeconds();
    return (
      outcome: BringInOutcome.broughtIn,
      agent: _viewFor(terminal, chatId),
    );
  }

  /// Holds what [chat]'s first launch gives its agent, that it doesn't hold
  /// yet, as after a stop that cut its launch short (S629).
  ///
  /// A new session of an agent that takes its role as text is given it as
  /// its first message, ahead of its task (other-agents/p8 B), held as a
  /// first task is, its hash on its row from the insert. [firstTask] goes in
  /// once the agent is ready, not in argv (§8.3), kept on disk until then
  /// (§6), [firstImages] saved in the chat's folder, each path on a line of
  /// its own after its words (S72); a coordinator's typed as its mail, as
  /// from its terminal, [taskFrom] (S120).
  Future<void> _holdFirst(
    Chat chat, {
    required String? session,
    required _FirstTask firstTask,
    required List<ChatImage> firstImages,
    required String? taskFrom,
  }) async {
    final chatId = chat.id!;
    bool isNote(HeldMessage held) =>
        held.caller == null &&
        (isRoleNote(held.text) || isSkillsNote(held.text));
    final held = [...?_held[chatId]];
    if (_heldRoleOf(chat, session: session) case final note?
        when !held.any(isNote)) {
      await _hold(chatId, note);
    }
    if ((firstTask.text.isNotEmpty || firstImages.isNotEmpty) &&
        held.every(isNote)) {
      await _hold(
        chatId,
        ChatImages.messageWith(
          firstTask.text,
          firstImages.isEmpty ? const [] : _saveImages(chatId, firstImages),
        ),
        chips: firstTask.chips,
        caller: taskFrom,
      );
    }
  }

  /// hc's answer to chat [chatId]'s launch of [attempt], [terminal], as its
  /// record's move (S168): its terminal is the chat's from here, and what
  /// hc told of it meanwhile, its status or its end, is told again.
  /// Completes once its record heard all of it, as its launch's caller
  /// reads it then.
  Future<void> _joinedAs(
    int chatId,
    int attempt,
    HcTerminal terminal,
  ) async {
    await _moves.ask(
      chatId,
      _launchedOn(chatId, attempt, terminal.address),
    );
    final now = gateway.terminals[terminal.address] ?? terminal;
    if (!_views.containsKey(now.address)) _update(now);
    _reportTerminal(now);
    await _moves.idleOf(chatId);
    // Back on its tab's latest (S568): Ruddr's line, "Now on Opus 5.6".
    if (_ontoLatest.remove((chatId, attempt)) case final version?) {
      await keepHouseLine(chatId, ChatItemKind.newVersion, text: version);
    }
  }

  /// Where each launch handed to hc found its chat's transcript ending
  /// (L274, S701), by chat and attempt, until its terminal is its record's,
  /// as hc tells of it or answers ([_joinedAs]).
  final _startsAt = <(int, int?), ({String path, int offset})>{};

  /// Where each launch that brings a session in found that session's
  /// transcript ending (S737; [m.TerminalRec.cameInAt]), kept as [_startsAt]
  /// is: of an agent whose transcript the server writes itself too.
  final _comesInAt = <(int, int?), ({String path, int offset})>{};

  /// Chat [chatId]'s launch of [attempt] in on terminal [address], with what
  /// it noted before it ran ([_startsAt], [_comesInAt]).
  m.Launched _launchedOn(int? chatId, int? attempt, String address) =>
      m.Launched(
        attempt ?? 0,
        address,
        resumedAt: _startsAt.remove((chatId, attempt)),
        cameInAt: _comesInAt.remove((chatId, attempt)),
      );

  /// Keeps where [session]'s transcript of [kind] in [folder] ends, as chat
  /// [chatId]'s launch of [attempt] is about to bring it in ([_startsAt];
  /// S701): its chat has no transcript of its own to ask ([transcriptEnd])
  /// before its agent names it. None for an agent whose transcript the
  /// server writes itself, which starts with the session's coming in: that
  /// one is written up to now first, for where the session came in alone
  /// ([_comesInAt]; [mirrorComingIn]).
  Future<void> _startsAfter(
    int chatId,
    int attempt,
    AgentKind kind,
    String folder,
    String session,
  ) async {
    if (programOf(kind)?.mirror != null) {
      final end = await mirrorComingIn?.call(kind, session);
      if (end != null) _comesInAt[(chatId, attempt)] = end;
      return;
    }
    final end = await outside?.endOf(kind, folder, session);
    if (end == null) return;
    _startsAt[(chatId, attempt)] = end;
    _comesInAt[(chatId, attempt)] = end;
  }

  /// Ruddr's line each launch onto its chat's tab's latest owes once it's
  /// in (S568; [_joinedAs]), by chat and attempt: the tab and its version,
  /// as "Opus 5.6".
  final _ontoLatest = <(int, int), String>{};

  /// Whether a launch of chat [chatId] onto its tab's latest is under way,
  /// not in yet ([_ontoLatest]).
  bool _movingOnto(int chatId) => _ontoLatest.keys.any((at) => at.$1 == chatId);

  /// The label naming the attempt a terminal was launched for (S156,
  /// ruling 5).
  static const attemptLabel = 'ruddr.attempt';

  /// The label naming the launch a terminal was run for, by its record's
  /// id (S147): an attempt can launch again, and a terminal that finished
  /// ends only the launch that ran it.
  static const tryLabel = 'ruddr.try';

  /// The labels naming chat [chatId]'s launch of [attempt] on the terminal
  /// it runs: its attempt, the launch its record holds for it now, and
  /// what its agent's home gives it (S189; [_homeMarkOf]).
  Map<String, String> _launchLabels(int chatId, int attempt) => {
    attemptLabel: '$attempt',
    if (_moves.recordOf(chatId)?.launchOf(attempt)?.id case final id?)
      tryLabel: '$id',
    LaunchRecipe.homeLabel: ?_homeMarkOf(_chats[chatId]?.agentKind),
  };

  /// [kind]'s program's mark of what its home gives a launch of it now
  /// (AgentProgram.homeMark, S189); null for nothing, or no home found.
  String? _homeMarkOf(AgentKind? kind) => switch (homes[kind]) {
    final home? => programOf(kind!)?.homeMark(home),
    null => null,
  };

  /// Forgets [chat], a new one whose first launch never ran: its row, its
  /// record and what it held go. Nothing of it stays in memory, and nobody is
  /// owed a line of what it held, as whoever started it is told so (S766).
  Future<void> _forgetNew(Chat chat) async {
    _moves.forget(chat.id!);
    [...?_held[chat.id]].forEach(_gone);
    _countedHeld.remove(chat.id);
    _readPauseAll();
    _comesInAt.removeWhere((at, _) => at.$1 == chat.id);
    _startsAt.removeWhere((at, _) => at.$1 == chat.id);
    _restedAt.remove(chat.id);
    _owedBesides.remove(chat.id);
    _sessionOwed.remove(chat.id);
    compactionLog?.forget(chat.id!);
    _stops.forget(chat.id!);
    _chats.remove(chat.id);
    await _deleteChat(chat);
  }

  /// [terminal]'s view in the fleet, or as it would be there as [chatId]'s
  /// agent.
  AgentView _viewFor(HcTerminal terminal, int chatId) =>
      _views[terminal.address] ??
      agentViewOf(
        _heard(terminal),
        chatId: chatId,
        now: _now(),
        dialogAfter: dialogAfter,
        movedPastAfter: movedPastAfter,
      );

  /// Whether [terminal]'s agent, of [kind], has loaded [session] (§8.5, In
  /// only once loaded): Claude once its SessionStart hook labelled its
  /// terminal with it, and Antigravity once its status line did; Codex once
  /// a process of its terminal holds the thread's writer lock, and Grok the
  /// session's lease (S388; AgentProgram.labelSaysLoaded).
  bool _hasLoaded(HcTerminal terminal, AgentKind kind, String session) {
    if (programOf(kind)?.labelSaysLoaded ?? false) {
      return terminal.labels.containsKey('ruddr.s.$session');
    }
    final pid = terminal.pid;
    // Without its process's pid, a holder after the check is its own.
    return outside
            ?.holdersOf(kind, session)
            .any((holder) => pid == null || outside!.runsUnder(holder, pid)) ??
        true;
  }

  /// Whether [terminal]'s agent has yet to load the session its chat brings
  /// in (S693): as its record has it ([m.TerminalRec.loading]), or, before
  /// hc's answer to its launch, as that launch does.
  bool _isLoading(HcTerminal terminal) {
    final chatId = chatIdOf(terminal);
    final record = chatId == null ? null : _moves.recordOf(chatId);
    final session = _chats[chatId]?.sessionId;
    if (record == null || session == null || !terminal.live) return false;
    final loads = switch (record.liveTerminal) {
      final own? => own.address == terminal.address && own.loading,
      null => record.launches.any((it) => it.waits && record.bringsIn(it)),
    };
    return loads && !_hasLoaded(terminal, record.kind, session);
  }

  /// [terminal] as its chat hears hc of it: with no word of its agent while
  /// that one loads the session it brings in (S693), but what it asks. An
  /// agent is idle to hc before its session is in, and a Codex that can't
  /// take its thread is, with none of it. Under a panel of its own, it stands
  /// at its own dialog, as of when that was seen, whatever it does under it
  /// (S775; [_panels]): only you can close it, and what's for it waits there.
  HcTerminal _heard(HcTerminal terminal) {
    final word = terminal.word;
    if (word == null || word.state == 'blocked') return terminal;
    if (_isLoading(terminal)) {
      return terminal.copyWith(status: null, statusMs: null, records: const {});
    }
    return switch (_panels.since(terminal.address)) {
      final since? => terminal.copyWith(
        status: HcStatus('blocked', kind: 'panel', app: word.app),
        statusMs: since.millisecondsSinceEpoch,
      ),
      null => terminal,
    };
  }

  /// Follows chat [chatId]'s agent on [address] till it's in, where it's the
  /// hold of a lock that tells it loaded its session (S693;
  /// AgentProgram.labelSaysLoaded), which hc tells nothing of: a look every
  /// [sessionPoll]. Once it holds it, what hc told meanwhile is told; once
  /// another process does, as Codex Desktop's daemon may after the check
  /// before the launch, its session isn't its own to load
  /// ([_openElsewhere]).
  Future<void> _watchLoad(int chatId, String address) async {
    if (!_loadsWatched.add(address)) return;
    try {
      while (!_closed) {
        final record = _moves.recordOf(chatId);
        final own = record?.liveTerminal;
        final session = _chats[chatId]?.sessionId;
        if (own == null ||
            own.address != address ||
            !own.loading ||
            session == null) {
          return;
        }
        if (gateway.terminals[address] case final terminal?) {
          final kind = record!.kind;
          if (_hasLoaded(terminal, kind, session)) {
            _update(terminal);
            _lookAtGoal(terminal);
            _reportTerminal(terminal);
            return;
          }
          final holders = outside!.holdersOf(kind, session);
          if (holders.isNotEmpty &&
              await _openElsewhere(chatId, address, kind, session, holders)) {
            return;
          }
        }
        await _poll();
      }
    } finally {
      _loadsWatched.remove(address);
    }
  }

  /// Ends chat [chatId]'s agent at [address], whose session [session] other
  /// processes, [holders], took before it did (S693; §8.5): it has none of
  /// it. Its chat stays, stopped, with its session, a line of Ruddr's saying
  /// why, and a resume tries again. Says whether it ended: one hc couldn't
  /// end is tried again at the next look.
  Future<bool> _openElsewhere(
    int chatId,
    String address,
    AgentKind kind,
    String session,
    List<int> holders,
  ) async {
    final why = _heldElsewhere(kind, session, holders).message;
    _endsItsOwn.add(address);
    try {
      await gateway.kill(address);
    } on Object catch (error) {
      // One hc told ended has, whatever its answer leaves open (S753).
      if (!mayHaveDone(error) || (gateway.terminals[address]?.live ?? false)) {
        _endsItsOwn.remove(address);
        _log('could not stop $address: $error');
        return false;
      }
    }
    await keepHouseLine(
      chatId,
      ChatItemKind.notice,
      text: 'The session couldn\'t be brought in. ${sentenceOf(why)}',
    );
    return true;
  }

  /// Refuses [kind]'s session [session] while a process holds it, as
  /// Codex's thread (§8.5, A Codex session another process holds): a
  /// resume of it would load nothing.
  void _refuseIfHeld(AgentKind kind, String session) {
    final holders = outside!.holdersOf(kind, session);
    if (holders.isNotEmpty) throw _heldElsewhere(kind, session, holders);
  }

  /// The refusal of [kind]'s session [session], which [holders] hold, such
  /// as Codex Desktop's daemon on Codex's thread (§8.5): never stopped or
  /// asked here.
  AgentException _heldElsewhere(
    AgentKind kind,
    String session,
    List<int> holders,
  ) {
    _log(
      '${programOf(kind)?.name ?? 'Its agent'} thread $session is held by '
      'process'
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
        (request.images?.isNotEmpty ?? false) ||
        (request.chips?.isNotEmpty ?? false)) {
      throw refused(
        AgentErrorKind.invalid,
        'a session comes in without a first message',
      );
    }
    if (!OutsideSessions.sessionIdPattern.hasMatch(session)) {
      throw refused(AgentErrorKind.invalid, 'not a session id: $session');
    }
    final kind = request.kind;
    final program = programOf(kind);
    if (!(program?.recordsRuns ?? false) && (request.stop ?? false)) {
      throw refused(
        AgentErrorKind.invalid,
        '${program?.name ?? 'Its agent'} keeps no record of a running '
        'session: stop it where it runs, then bring it in',
      );
    }
    if (_bringing.contains(session)) {
      throw refusal(
        AgentErrorKind.invalid,
        'session $session is coming in already',
        says: 'This session is coming in already.',
      );
    }
    _bringing.add(session);
    if (!_comingIn.isClosed) _comingIn.add(session);
    try {
      if (await _heldBy(session, kind, cwd) case final held?) return held;
      final found = await outside.find(kind, cwd, session);
      if (found == null) {
        throw refusal(
          AgentErrorKind.notFound,
          'no session $session in $cwd',
          says: 'That session\'s history is no longer there.',
        );
      }
      if (!(program?.recordsRuns ?? false)) {
        if (waiting) {
          return _Coming(
            found,
            null,
            open: outside.holdersOf(kind, session).isNotEmpty,
          );
        }
        _refuseIfHeld(kind, session);
        return _Coming(found, null);
      }
      final run = (await outside.runsOf(kind)).of(session);
      switch (run.state) {
        case SessionState.notRunning:
          return _Coming(found, null);
        case SessionState.runningIdle || SessionState.runningBusy
            when request.stop ?? false:
          return _Coming(found, run);
        case SessionState.runningIdle || SessionState.runningBusy:
          final doing = run.state == SessionState.runningIdle ? 'idle' : 'busy';
          throw refusal(
            AgentErrorKind.running,
            'session $session runs in process ${run.pid}, $doing: stop it '
            'there, or bring it in with stop',
            says:
                'The session couldn\'t be brought in: it\'s still running elsewhere. Close it there, then try again.',
          );
        // Codex's alone.
        case SessionState.unknown || SessionState.open:
          throw refusal(
            AgentErrorKind.running,
            'can\'t tell whether session $session runs: '
            '${run.unknownBecause}',
            says:
                'Ruddr can\'t tell whether this session still runs elsewhere. Close it there, then try again.',
          );
      }
    } on Object {
      _bringing.remove(session);
      rethrow;
    }
  }

  /// What a bring-in of [session], of [kind] in [cwd], comes to when a chat
  /// holds it (§8.5), or null when none does: the chat's live agent when hc
  /// reports one, adopted if the chat was waiting on it or its own ended; the
  /// chat itself while it's at rest (S944); a replay of the chat's launch when
  /// hc never answered it and nothing tells it ran. A repeat names the chat's
  /// folder and kind: one naming another is refused, as a session whose
  /// transcript isn't in that folder is, and a Codex thread another process
  /// holds is refused before the replay, as [_toBringIn] refuses it. Throws the
  /// refusal otherwise.
  Future<_BringIn?> _heldBy(String session, AgentKind kind, String cwd) async {
    final holder = await _holderOf(session);
    if (holder == null) return null;
    AgentException refused() => refusal(
      AgentErrorKind.invalid,
      'session $session is $holder',
      says: 'This session is a chat in Ruddr already.',
    );
    final labelled = _labelledWith(session);
    final row = _rowHolderOf(session);
    final chatId =
        row?.id ??
        (labelled == null ? null : chatIdOf(labelled)) ??
        await _transcriptHolderOf(session);
    final chat = _chats[chatId];
    if (chat != null && (chat.agentKind != kind || chat.cwd != cwd)) {
      throw refusal(
        AgentErrorKind.notFound,
        'no session $session in $cwd',
        says: 'That session\'s history is no longer there.',
      );
    }
    if (chat == null || _launchingNow(chat.id!)) throw refused();
    // Its agent runs: the chat's own terminal, or the one hc reports for it.
    final own = gateway.terminals[_stateOf(chat.id).hcAddress ?? ''];
    final reported = _reportedFor(chat.id!);
    final running = [
      own,
      reported,
      labelled,
    ].where((terminal) => terminal?.live ?? false).firstOrNull;
    if (running != null && chatIdOf(running) == chat.id) {
      // One it waited on becomes its own; any other is stale (ruling 5).
      if (running.address != _stateOf(chat.id).hcAddress) {
        await _adopt(running);
      }
      // An ended chat's late one, live, is its own now, as before (§8.5).
      if (_moves.recordOf(chat.id!)?.stand is m.Ended) {
        await _move(
          chat.id!,
          m.TakeIn(
            running.address,
            status: AgentState.fromJson(
              _heard(running).word?.state ?? 'unknown',
            ),
          ),
          kind: AgentErrorKind.running,
        );
        // The fleet tells it again as its chat's own, which the list's
        // tail follows from here, as before.
        if (_views[running.address] case final view? when !_fleet.isClosed) {
          _fleet.add(FleetEvent(kind: FleetEventKind.changed, agent: view));
        }
      }
      final address = _stateOf(chat.id).hcAddress;
      final agent = switch (gateway.terminals[address ?? '']) {
        final adopted? when adopted.live => adopted,
        _ => running,
      };
      return _AlreadyIn(_viewFor(agent, chat.id!));
    }
    // At rest, as one brought in may be, with no agent of its own yet (S944).
    if (chat == row && asleep(chat.id!)) return _AlreadyIn(_notLive(chat));
    if (chat != row ||
        !_stateOf(chat.id).launchUnanswered ||
        chat.agentKind != kind ||
        labelled != null ||
        reported != null) {
      throw refused();
    }
    if (programOf(kind)?.recordsRuns ?? false) {
      final run = (await outside!.runsOf(kind)).of(session);
      if (run.state != SessionState.notRunning) throw refused();
    } else {
      _refuseIfHeld(kind, session);
    }
    // Read again with nothing awaited before the replay.
    if (_launchingNow(chat.id!) ||
        _reportedFor(chat.id!) != null ||
        _labelledWith(session) != null ||
        !_stateOf(chat.id).launchUnanswered) {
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
  /// With no [session], a new chat's launch that never ran, sent again
  /// (S629; [_launchedBefore]): what it holds for its agent, its first
  /// message among it, goes in once it's ready, as a first launch's does.
  Future<AgentView> _replay(
    Chat chat,
    LaunchRequest request,
    String? session, {
    String? because,
  }) async {
    final chatId = chat.id!;
    // A stuck chat's, ended once its wait ran out: its lost launch runs
    // again, Starting as it was (S168).
    if (_moves.recordOf(chatId)?.stand is m.Ended) {
      await _move(
        chatId,
        m.Rerun(sent: session == null),
        kind: AgentErrorKind.invalid,
      );
    }
    final attempt = _startingAttempt(chatId) ?? 1;
    final launchLabels = _launchLabels(chatId, attempt);
    _log(
      because ??
          'chat $chatId\'s launch of session $session had no answer and hc '
              'shows nothing of it: launching it again',
    );
    final ({LaunchRecipe recipe, String token, _Leaving leaving}) again;
    try {
      again = await _recipeAgain(chat, request, session);
    } on Object catch (error) {
      // Ruddr couldn't run it, its rules or its token's file not written
      // (S385). A new chat's, sent again (S629), ends as it was, for the
      // next send of its id to launch.
      if (session == null) {
        await _moves.ask(chatId, m.LaunchNotRun(attempt, '$error'));
      }
      rethrow;
    }
    final (:recipe, :token, :leaving) = again;
    _tellUnknownFeatures(chatId, attempt, leaving.leftOut);
    if (session != null) {
      await _startsAfter(chatId, attempt, chat.agentKind, chat.cwd, session);
    }
    // It waits where it ran no more (S100): hc runs it now.
    await _setComing(chatId, session == null ? null : ComingIn.loading);
    // A member's, as a child of its coordinator's terminal (S54).
    final coordinator = chat.coordinatorChatId;
    final parent = coordinator == null ? null : agentOf(coordinator);
    final HcTerminal terminal;
    try {
      terminal = await gateway.run(
        argv: recipe.argv,
        cwd: chat.cwd,
        env: recipe.env,
        labels: {...recipe.labels, ...launchLabels},
        parent: parent != null && parent.live ? parent.id : null,
        outliveParent: coordinator != null,
        noNotify: coordinator != null,
        timeout: runTimeout,
      );
    } on Object catch (error) {
      if (_refused(error)) {
        await _dropCredential(chatId);
        // A new chat's, sent again (S629), ends as it was too.
        if (session == null) {
          await _moves.ask(chatId, m.LaunchRefused(attempt, '$error'));
        }
        throw _agentError(error) ?? error;
      }
      await _keepToken(chatId, token);
      return _lost(chatId, error, attempt: attempt);
    }
    // Its hash is of what it left out (S121, S124), in its terminal's own
    // write.
    _launchRows[(chatId, attempt)] = (
      row: (chat) => chat.copyWith(
        tokenHash: tokenHashOf(token),
        leftOutHash: leaving.leftOut.hash,
      ),
      columns: (t) => [t.tokenHash, t.leftOutHash],
    );
    await _joinedAs(chatId, attempt, terminal);
    _stopSeconds();
    return _viewFor(terminal, chatId);
  }

  /// What runs [chat] again for its launch of [session], or its new chat's
  /// for none ([_replay]), with the token it gives its agent and what it
  /// leaves out. Its rules' folder and its token's file are written by then.
  Future<({LaunchRecipe recipe, String token, _Leaving leaving})> _recipeAgain(
    Chat chat,
    LaunchRequest request,
    String? session,
  ) async {
    final chatId = chat.id!;
    // What it leaves out as its role's file says now (S121), read before
    // its token is made.
    final leaving = await _leavingOut(
      chat.agentKind,
      (await _roleNow(chat)).role,
    );
    // A token of its own, made with the secret the row has kept since its
    // insert or its load, so it holds on disk before its agent can call,
    // with nothing awaited; the first launch's holds as well, should hc run
    // that one after all (§20). Only the latest's hash goes on the row:
    // with its terminal, or once hc's answer is lost.
    final token = newToken(_secure, _chats[chatId]!.tokenSecret!);
    // As its launch ran (§8.5): what the chat kept, else what the repeat
    // names, for a chat from before it kept them.
    final kept = _chats[chatId]!;
    final (:rulesFolder, :credential) = await _readies(
      kept,
      body: chat.roleBody,
    );
    final recipe = LaunchRecipe.forAgent(
      kind: chat.agentKind,
      chatId: chatId,
      hooksDirectory: hooksDirectory,
      credential: credential?.given,
      mainHome: homes[chat.agentKind],
      loginFlags: credential?.flags ?? const [],
      paths: launchPaths,
      model: kept.launchKept ? kept.model : _given(request.model),
      effort: kept.launchKept ? kept.effort : _given(request.effort),
      permissionMode: kept.launchKept ? kept.permissionMode : null,
      session: session,
      cwd: chat.cwd,
      // Its role's body as it was first launched with it (§19).
      instructions: chat.roleBody,
      token: token,
      quiet: chat.coordinatorChatId == null,
      skillsText: _skillsFor(chat.agentKind, chat.coordinatorChatId),
      leftOut: leaving.leftOut,
      settings: leaving.settings,
      rulesFolder: rulesFolder,
      cliVersion: installedVersion?.call(chat.agentKind),
    );
    return (recipe: recipe, token: token, leaving: leaving);
  }

  /// Keeps [token], a launch's whose answer hc lost, as [chatId]'s, on disk
  /// and in memory: its agent calls with it once hc reports it (§20).
  Future<void> _keepToken(int chatId, String token) async {
    final hash = tokenHashOf(token);
    try {
      await withSession(
        (db) => Chat.db.updateRow(
          db,
          _chats[chatId]!.copyWith(tokenHash: hash),
          columns: (t) => [t.tokenHash],
        ),
      );
    } on Object catch (writeError) {
      _log('could not record chat $chatId\'s new token: $writeError');
      return;
    }
    if (_chats[chatId] case final chat?) {
      _chats[chatId] = chat.copyWith(tokenHash: hash);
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
    final chat when _launchingNow(chat.id!) => 'coming in already',
    final chat => 'chat ${chat.id}\'s',
  };

  /// The chat whose row brings [session] in and still holds it, as Bring
  /// in leaves it out ([_holds]), or null: one that ended before its agent
  /// ran holds it no more (S565, a coordinator's `agent bring`).
  Chat? holderOf(String session) => _rowHolderOf(session);

  /// The chat whose row brings [session] in and still holds it, or null.
  Chat? _rowHolderOf(String session) => _chats.values
      .where((chat) => chat.sessionId == session && _holds(chat))
      .firstOrNull;

  /// Whether [chat] holds the session its row names: until it ends, and
  /// after, once its agent ran; one that ended before its agent ran, as a
  /// failed stop or a restart during the wait leaves it, holds it no more,
  /// unless hc reports a terminal for it, or hc has yet to answer its
  /// launch and may still run it (its launch's answer lost), across
  /// restarts too.
  bool _holds(Chat chat) {
    final state = _stateOf(chat.id);
    return state.endedAt == null ||
        state.hcAddress != null ||
        state.launchUnanswered ||
        _reportedFor(chat.id!) != null;
  }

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
    return outside.list(kind, cwd, held: heldAmong);
  }

  /// Those of [sessions] the app holds (§8.5), which no bring-in lists: one
  /// coming in, a chat's, one a terminal of the app's labels, and one a
  /// chat's transcripts name. These are asked last, as a session goes from
  /// the others to them, and by their ids alone, each found in its index
  /// (S859): a chat's transcripts are kept for good.
  Future<Set<String>> heldAmong(Iterable<String> sessions) async {
    final now = {
      ..._bringing,
      for (final chat in _chats.values)
        if (chat.sessionId case final session? when _holds(chat)) session,
      for (final terminal in gateway.terminals.values)
        for (final label in terminal.labels.keys)
          if (label.startsWith('ruddr.s.')) label.substring('ruddr.s.'.length),
    };
    final held = <String>{};
    final others = <String>[];
    for (final session in sessions) {
      now.contains(session) ? held.add(session) : others.add(session);
    }
    if (others.isEmpty) return held;
    final t = ChatTranscript.t;
    final kept = await withSession(
      (session) => session.db.unsafeQuery(
        'SELECT DISTINCT ${t.sessionId.quoted} FROM "${t.tableName}" '
        'WHERE ${t.sessionId.quoted} IN '
        '(SELECT "value" FROM json_each(\$1))',
        parameters: QueryParameters.positional([jsonEncode(others)]),
      ),
    );
    return held..addAll([for (final [session as String] in kept) session]);
  }

  /// Stops [session] where it runs, as [run] first found it (§8.5): once
  /// its record says it's idle, and it's its turn to load ([LoadLine]), ends
  /// the process the record names, and waits for it to go. Only that process,
  /// only while it is the one the record names, and only while the record,
  /// read at once before the signal, says it's idle, and nothing holds the
  /// chat ([_untilGoesOn]); the terminal it ran in stays.
  Future<void> _stopOutside(
    int chatId,
    AgentKind kind,
    String session,
    SessionRun run,
  ) async {
    final outside = this.outside!;
    final store = outside.storeOf(kind)!;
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
        await _untilGoesOn(chatId, session);
        // What the record says now, never what it said before an await.
        final now = (await store.runs()).of(session);
        switch (now.state) {
          case SessionState.notRunning:
            return;
          case SessionState.unknown || SessionState.open:
            throw refusal(
              AgentErrorKind.running,
              'can\'t tell whether session $session runs: '
              '${now.unknownBecause}',
              says:
                  'Ruddr can\'t tell whether this session still runs elsewhere. Close it there, then try again.',
            );
          case SessionState.runningBusy:
            _loads.leave(chatId);
            await _setComing(chatId, ComingIn.afterTurn);
            await _poll();
          case SessionState.runningIdle:
            // It goes on where it runs till its turn to load comes (S944),
            // which may have found it busy again.
            if (!_loads.takes(chatId)) {
              await _untilItLoads(chatId);
              continue;
            }
            await _setComing(chatId, ComingIn.stopping);
            final pid = now.pid!;
            final procStart = now.procStart!;
            // Read again with nothing awaited before the signal: a turn
            // that started since keeps its process, and so does Pause all.
            if (_waitsNoMore(chatId) ||
                !store.idleNow(pid, session, procStart)) {
              continue;
            }
            _log('ending process $pid, which runs session $session');
            Process.killPid(pid, ProcessSignal.sigterm);
            final waits = Timer(stopWait, () {});
            try {
              while (outside.startOf(pid) == procStart) {
                if (!waits.isActive) {
                  throw refusal(
                    AgentErrorKind.running,
                    'process $pid, which runs session $session, didn\'t '
                    'end within ${stopWait.inSeconds} s',
                    says:
                        'The session couldn\'t be brought in: it\'s still running elsewhere. Close it there, then try again.',
                  );
                }
                await Future<void>.delayed(const Duration(milliseconds: 50));
              }
            } finally {
              waits.cancel();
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
  ComingIn? _waitOf({_Member? member, SessionRun? run, bool open = false}) {
    if (member != null && !_takesMembers(member.coordinatorChatId)) {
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
  /// coordinator's agent is in; a Claude session that runs until it stopped
  /// there ([_stopOutside]); a Codex thread another process holds until it
  /// lets go; and its turn to load ([LoadLine]), which it has from here. Each
  /// wait may change what the ones before it found, so how the session runs
  /// is read again after each: first it's as [now] found it. Returns the
  /// choices the Claude process it stopped ran with, read from its command
  /// line while it ran (S48); null for none. Throws why it can't come in:
  /// the server stops, the coordinator's chat ends before it's in.
  Future<LaunchChoices?> _untilFree(
    int chatId,
    String session, {
    required AgentKind kind,
    _Member? member,
    ({SessionRun? run, bool open})? now,
  }) async {
    LaunchChoices? ranWith;
    var found = now;
    while (true) {
      if (await _untilGoesOn(chatId, session)) found = null;
      if (member != null && !_takesMembers(member.coordinatorChatId)) {
        await _untilCoordinator(chatId, session, member);
        found = null;
        continue;
      }
      final (:run, :open) = found ?? await _runsNow(kind, session);
      found = null;
      if (run != null) {
        if (run.pid case final pid?) {
          ranWith = _commandLineOf(kind, pid) ?? ranWith;
        }
        await _stopOutside(chatId, kind, session, run);
      } else if (open) {
        // Opened as it waited, it gives its turn to the next.
        _loads.leave(chatId);
        await _untilClosed(chatId, kind, session);
      } else if (_waitsNoMore(chatId)) {
        continue;
      } else if (_loads.takes(chatId)) {
        return ranWith;
      } else {
        await _untilItLoads(chatId);
      }
    }
  }

  /// Lets chat [chatId]'s wait for [session] go on: at once, but while Pause
  /// all holds it there, once it's resumed (S696). Until then the session goes
  /// on where it runs, nothing of it ended, and its turn to load is the
  /// next's (S944). Returns whether it was held. Throws once the server
  /// stops, or the chat waits no more, as one deleted.
  Future<bool> _untilGoesOn(int chatId, String session) async {
    var held = false;
    while (!_closed) {
      final record = _moves.recordOf(chatId);
      if (record == null || record.deleted) {
        throw refusal(
          AgentErrorKind.stopped,
          'chat $chatId no longer waits for session $session',
          says: 'The session no longer comes in. Try again.',
        );
      }
      if (!record.comingPaused) return held;
      held = true;
      _loads.leave(chatId);
      await Future.any([
        _moves.until(chatId, (record) => !record.comingPaused),
        _stopping.future,
      ]);
    }
    throw refusal(
      AgentErrorKind.unavailable,
      'the server stopped before session $session came in',
      says: 'Ruddr restarted before the session came in. Try again.',
    );
  }

  /// Waits for chat [chatId]'s turn to load its session (S944; [LoadLine]),
  /// its row saying it's coming in; no longer once Pause all holds it there,
  /// or the server stops, for its wait to see ([_untilGoesOn]).
  Future<void> _untilItLoads(int chatId) async {
    await _setComing(chatId, ComingIn.loading, inLine: true);
    if (_waitsNoMore(chatId)) return;
    await Future.any([
      _loads.turn(chatId),
      _moves.until(
        chatId,
        (record) => record.comingPaused || record.starting == null,
      ),
      _stopping.future,
    ]);
  }

  /// Gives chat [chatId]'s turn to load to the next once its agent is in, or
  /// won't come in: it ended, or was paused (S944; [LoadLine]).
  Future<void> _leavesOnceIn(int chatId) async {
    await _moves.until(chatId, (record) {
      final starting = record.starting;
      return starting == null ||
          record.donePause != null ||
          record.endedAt != null ||
          (starting.phase == m.LaunchPhase.launched &&
              record.liveTerminal == null);
    });
    _loads.leave(chatId);
  }

  /// Counts among those that load (S944; [LoadLine]) each chat whose agent
  /// loads its session in hc already, among its [terminals], as one the
  /// server before this one launched: before any that waits has its turn.
  void _countLoads(Map<String, HcTerminal> terminals) {
    final live = {
      for (final terminal in terminals.values)
        if (terminal.live) ?chatIdOf(terminal),
    };
    for (final MapEntry(key: chatId, value: record) in _moves.records.entries) {
      if (!live.contains(chatId) ||
          !(record.starting?.session ?? false) ||
          _loads.loads(chatId)) {
        continue;
      }
      _loads.counts(chatId);
      unawaited(_leavesOnceIn(chatId));
    }
  }

  /// How [session] of [kind] runs outside now (S100): Claude's run, when
  /// its records say it runs, else null; for Codex, Grok and Antigravity,
  /// whether another process holds the session (S388). Throws
  /// [AgentException] `running` when
  /// Claude's records can't tell.
  Future<({SessionRun? run, bool open})> _runsNow(
    AgentKind kind,
    String session,
  ) async {
    final outside = this.outside!;
    if (!(programOf(kind)?.recordsRuns ?? false)) {
      return (run: null, open: outside.holdersOf(kind, session).isNotEmpty);
    }
    final now = (await outside.runsOf(kind)).of(session);
    switch (now.state) {
      case SessionState.notRunning:
        return (run: null, open: false);
      case SessionState.runningIdle || SessionState.runningBusy:
        return (run: now, open: false);
      case SessionState.unknown || SessionState.open:
        throw refusal(
          AgentErrorKind.running,
          'can\'t tell whether session $session runs: '
          '${now.unknownBecause}',
          says:
              'Ruddr can\'t tell whether this session still runs elsewhere. Close it there, then try again.',
        );
    }
  }

  /// [chatId]'s wait for its session to come in ([_untilFree]), which
  /// [close] wakes and lets end: a failure ends the chat with its reason,
  /// unless the server stops, which leaves the wait on its row for the next
  /// start (S100). One that fails, or could end, while Pause all holds the
  /// chat waits again as it's resumed (S696).
  ///
  /// As it returns, the chat has its turn to load, its row keeps what the
  /// session ran with, as its transcript at [path] and its process told
  /// ([_keepSessionChoices]), and its record says it loads: Pause all holds
  /// it nowhere from there, and stops it once it's up.
  Future<void> _waitToComeIn(
    int chatId,
    String session, {
    required AgentKind kind,
    required String path,
    _Member? member,
    ({SessionRun? run, bool open})? now,
  }) {
    final waiting = () async {
      LaunchChoices? ranWith;
      var found = now;
      while (true) {
        try {
          ranWith =
              await _untilFree(
                chatId,
                session,
                kind: kind,
                member: member,
                now: found,
              ) ??
              ranWith;
          found = null;
          await _keepSessionChoices(chatId, path, ranWith);
          await _setComing(chatId, ComingIn.loading);
          if (_waitsNoMore(chatId)) continue;
          unawaited(_leavesOnceIn(chatId));
          return;
        } on Object catch (error) {
          found = null;
          _loads.leave(chatId);
          // The wait stays for the next start (S100).
          if (_closed || error is ReadsOver) rethrow;
          if (_moves.recordOf(chatId)?.comingPaused ?? false) {
            _log('chat $chatId\'s session waits for its resume: $error');
            continue;
          }
          await _didNotComeIn(chatId, error);
          rethrow;
        }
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
  /// coming in to [chatId], with [session], meanwhile.
  Future<void> _untilCoordinator(
    int chatId,
    String session,
    _Member member,
  ) async {
    final coordinator = member.coordinatorChatId;
    await _setComing(chatId, ComingIn.afterCoordinator);
    _waiting[chatId] = _tell(
      chatId,
      'bring',
      'This session comes in as a member once its coordinator is in',
    );
    try {
      while (true) {
        await _untilGoesOn(chatId, session);
        if (_takesMembers(coordinator)) return;
        final chat = _chats[coordinator];
        final state = _stateOf(coordinator);
        if (chat == null ||
            (state.endedAt != null &&
                state.pausedAt == null &&
                state.comingIn == null)) {
          throw refusal(
            AgentErrorKind.stopped,
            'its coordinator, chat $coordinator, didn\'t come in',
            says:
                'Its coordinator didn\'t come in, so this chat didn\'t either. Try again.',
          );
        }
        await _poll();
      }
    } finally {
      _waiting.remove(chatId);
    }
  }

  /// Waits until no process holds [kind]'s session [session], as Codex's
  /// thread, Grok's session or Antigravity's conversation (S100, S388;
  /// §8.5), read as its store reads it ([SessionStore.holders]), never by
  /// taking its lock: once you close it where it's open, as in Codex
  /// Desktop.
  Future<void> _untilClosed(int chatId, AgentKind kind, String session) async {
    final outside = this.outside!;
    if (outside.holdersOf(kind, session).isEmpty) return;
    await _setComing(chatId, ComingIn.onceClosed);
    _waiting[chatId] = _tell(
      chatId,
      'bring',
      'This session is open elsewhere: it comes in here once you close it '
          'there',
    );
    try {
      while (true) {
        await _untilGoesOn(chatId, session);
        if (outside.holdersOf(kind, session).isEmpty) return;
        await _poll();
      }
    } finally {
      _waiting.remove(chatId);
    }
  }

  /// Whether hc refused a call, a launch's or a send's, so it did nothing:
  /// an error answer, or a call that never left the server. One it may have
  /// done all the same is none ([mayHaveDone]; S750).
  static bool _refused(Object error) =>
      error is HcException ||
      (error is HcUnavailableException && !error.sent) ||
      error is _BehindLeft;

  /// Whether hc refused to type because the agent's launch still settles
  /// (§8.3), or it starts or stops itself: it takes it in a moment.
  static bool _notSettled(Object error) =>
      error is HcException && error.kind == 'unavailable';

  /// Whether hc refused to type because the agent waits on you, on an Allow?
  /// or a question (S755): it takes nothing until you answered.
  static bool _asksYou(Object error) =>
      error is HcException && error.kind == 'blocked';

  /// The attempt of chat [chatId]'s first launch while it waits to start,
  /// or null.
  int? _startingAttempt(int chatId) =>
      _moves.recordOf(chatId)?.starting?.attempt;

  /// Whether chat [chatId], whose session was coming in, waits for it no
  /// more: Pause all paused it there, archived since or not (S696), or it
  /// was deleted.
  bool _waitsNoMore(int chatId) => switch (_moves.recordOf(chatId)) {
    final record? => record.deleted || record.comingPaused,
    null => true,
  };

  /// Tells [chatId]'s record how its session is coming (S100): its row
  /// says it, and its watchers are told. In, it comes no longer as its
  /// terminal joins.
  Future<void> _setComing(
    int chatId,
    ComingIn? coming, {
    bool inLine = false,
  }) async {
    final attempt = _startingAttempt(chatId);
    if (coming == null || attempt == null) return;
    await _moves.ask(chatId, m.ComingInStep(attempt, coming, inLine: inLine));
  }

  /// Ends [chatId], whose session didn't come in for [error], telling its
  /// watchers why. One paused as it waited stays so, and tries again as it's
  /// resumed (S696).
  Future<void> _didNotComeIn(int chatId, Object error) async {
    final refused = error is AgentException ? error : _agentError(error);
    final reason = refused?.message ?? '$error';
    _log('chat $chatId\'s session didn\'t come in: $reason');
    // Noted again before the launch that brings it in, if one does.
    _startsAt.removeWhere((at, _) => at.$1 == chatId);
    _comesInAt.removeWhere((at, _) => at.$1 == chatId);
    if (_waitsNoMore(chatId)) return;
    // Its line and the launch's failure come once the row says it ended.
    if (_startingAttempt(chatId) case final attempt?) {
      await _moves.ask(chatId, m.DidNotComeIn(attempt, reason));
    }
    // Its session is none of its own any more, for another chat to bring in.
    if (_chats[chatId]?.sessionId case final session?) {
      await forgetTranscript?.call(chatId, session);
    }
    _tell(chatId, 'bring', switch (error) {
      // The server's own words name the session; hc's tell of its start alone.
      AgentException(:final says?, :final at) => saysWhole(says, at),
      _ =>
        'The session couldn\'t be brought in. ${switch (refused) {
          AgentException(:final says?, :final at) => saysWhole(says, at),
          AgentException(:final message) => sentenceOf(message),
          null => 'Try again.',
        }}',
    });
  }

  /// A launch of [chatId], its [attempt], whose answer from hc was lost
  /// with [error] (a timeout, a dropped connection): hc may have run it, so
  /// the chat stays (§12.3), its record waiting for the terminal of that
  /// attempt. Its agent when hc already reported it; else it joins once hc
  /// reports it ([_adopt]), and the record's wait ends the chat when none
  /// has come by then, as an agent that never reports.
  Future<AgentView> _lost(
    int chatId,
    Object error, {
    required int attempt,
  }) async {
    // What hc reported by the lost answer: one it reports later joins as
    // hc tells it ([_adopt]), the launch failing meanwhile.
    final reported = _reportedOf(chatId, attempt);
    await _moves.ask(chatId, m.LaunchLost(attempt));
    if (reported case final terminal?) {
      await _joinedAs(chatId, attempt, terminal);
      _log(
        'hc\'s answer to chat $chatId\'s launch was lost ($error), but it '
        'reported ${terminal.address}',
      );
      return _viewFor(terminal, chatId);
    }
    if (_chats[chatId] case final chat?) _announce(chat);
    final cause = _agentError(error);
    throw refusal(
      cause?.kind ?? AgentErrorKind.failed,
      'hc\'s answer to the launch was lost (${cause?.message ?? error}); '
      'chat $chatId stays, and its agent joins it once hc reports it',
      says:
          'The agent may still be starting. It appears in this chat once it has.',
    );
  }

  /// The live terminal hc reports for chat [chatId]'s launch of [attempt],
  /// by its labels, or null.
  HcTerminal? _reportedOf(int chatId, int attempt) => gateway.terminals.values
      .where(
        (terminal) =>
            terminal.live &&
            chatIdOf(terminal) == chatId &&
            terminal.labels[attemptLabel] == '$attempt',
      )
      .firstOrNull;

  /// Gives [terminal] to the chat its `ruddr.chat` names when that chat's
  /// record waits for it: a launch whose answer hc lost (§12.3), its
  /// `ruddr.attempt` label naming that launch's attempt, or the first one
  /// once its wait ran out, which its record takes back (S168). One with
  /// no such label, as a server before it launched, is its first launch's
  /// while that waits, as its chat's label said before, and as its
  /// record's recovery takes it. Any other is none of the record's: one
  /// of another attempt is stale (S156, ruling 5).
  Future<void> _adopt(HcTerminal terminal) async {
    final chatId = chatIdOf(terminal);
    final record = chatId == null ? null : _moves.recordOf(chatId);
    if (record == null || !terminal.live || record.liveTerminal != null) {
      return;
    }
    final labelled = int.tryParse(terminal.labels[attemptLabel] ?? '');
    final first = record.launches.where((it) => it.first).lastOrNull;
    final attempt = labelled ?? first?.attempt;
    final launch = attempt == null ? null : record.launchOf(attempt);
    if (launch == null) return;
    final lost = launch.phase == m.LaunchPhase.lost;
    final waits = switch (launch.phase) {
      // hc's answer to come carries a labelled one.
      m.LaunchPhase.sent => labelled == null,
      m.LaunchPhase.lost => true,
      _ => false,
    };
    final takes = launch.over
        ? lost && launch.first && attempt == record.attempt
        : waits;
    if (!takes) return;
    await _joinedAs(chatId!, attempt!, terminal);
    // Any other terminal hc reported for it is a second one now.
    _stopSeconds();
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

  /// [folder] with a leading `~` read as the server's [home], as a shell
  /// reads it; any other folder as it is.
  String _folderOf(String folder) => Repositories.withHome(folder, home);

  /// A new avatar's seed, drawn at random as the app draws one: `a` and
  /// three letters or digits.
  String _drawSeed() {
    const digits = '0123456789abcdefghijklmnopqrstuvwxyz';
    return 'a${[for (var i = 0; i < 3; i++) digits[_random.nextInt(digits.length)]].join()}';
  }

  /// Wakes chat [chatId]'s agent for your note or answer on its decision,
  /// page or review, or your question on its state (S893), owed to it as it
  /// goes (S462; §21), as your message wakes it ([sendToChat]): one paused
  /// or pausing past its mark resumes, and an ended one on the session it ran
  /// last, as its record's rules say ([m.YourNote]). Nothing is held for it: the note waits where it is,
  /// typed once its agent is ready ([readyChats]). Returns why it wakes
  /// nothing, for one archived, or ended with no session to resume, which
  /// stays as it is, its note owed; none when it wakes, or when it's awake
  /// and takes the note once it's ready, as it comes to be. With another
  /// agent picked, it's asked whether that one takes it ([_moveAsked]; S650):
  /// a yes moves the chat there with it, and a no leaves it to the chat's
  /// own agent, as with none picked, the pick standing.
  Future<String?> wakeForNote(int chatId) async {
    await _readBoth();
    // Before its session is looked for, which its row would keep (S888).
    if (_moves.isUnread(chatId)) return AgentMoves.needsNewer.reason;
    // Another agent picked takes it over with your note, as it says, asked
    // as it came (S650).
    final (:moves, refused: _) = await _moveAsked(chatId);
    if (!moves && takesTyping(chatId, yours: true)) return null;
    final record = _moves.recordOf(chatId);
    if (record == null) return null;
    // An ended one wakes on the session it ran last, as your message wakes
    // it (S111): with none, or archived, it stays ended.
    var sessionKept = false;
    if (record.stand is m.Ended) {
      if (record.archived) return 'archived: your note wakes nothing';
      if (!await _keepLastSession(chatId) && !moves) {
        return 'ended with no session to resume';
      }
      sessionKept = true;
    }
    final asked = await _moves.ask(
      chatId,
      m.YourNote(sessionKept: sessionKept, handsOver: moves),
    );
    return switch (asked) {
      m.Refused(:final reason, kind: m.Refusal.refused) => reason,
      _ => null,
    };
  }

  /// [text] for chat [chatId]'s agent with [chips], the skills, commands
  /// and files you picked in it, written in that agent's own form (S230;
  /// MessageChips): a message's, and a page's note's. As it is for a chat
  /// whose agent the server doesn't know.
  ///
  /// Throws [AgentException] `invalid` for a chip [MessageChips.write]
  /// refuses.
  String withChips(int chatId, String text, List<MessageChip> chips) =>
      _writtenFor(chatId, text, chips).text;

  /// [withChips], and [chips] where each stands in it
  /// ([MessageChips.written]).
  ({String text, List<MessageChip> chips}) _writtenFor(
    int chatId,
    String text,
    List<MessageChip> chips,
  ) => switch (_programOf(chatId)) {
    final program? => MessageChips.written(text, chips, program),
    null => (text: text, chips: chips),
  };

  /// Chat [chatId]'s agent's program; none for a chat this server doesn't
  /// have, or an agent it doesn't know.
  AgentProgram? _programOf(int chatId) => switch (_chats[chatId]?.agentKind) {
    final kind? => programOf(kind),
    null => null,
  };

  /// The key that stops chat [chatId]'s agent's turn (S535;
  /// AgentProgram.stopKey): hc's own for an agent the server doesn't know.
  String _stopKeyOf(int chatId) =>
      _programOf(chatId)?.stopKey ?? ServerHc.interruptKey;

  /// Gives [text] to chat [chatId]'s agent as its record has it (S168;
  /// §21): yours, or another agent's from [caller], asked as its move,
  /// which types it now, with its ask, or holds it, waking a paused or an
  /// ended one for it as its record's rules say. Yours naming members of
  /// its team asleep with an @ wakes each of them, and waits for the first
  /// Gives [text] to chat [chatId]'s agent as its record has it (S168;
  /// §21): yours, or another agent's from [caller], asked as its move,
  /// which types it now, with its ask, or holds it, waking a paused or an
  /// ended one for it as its record's rules say. Yours naming members of
  /// its team asleep with an @ wakes each of them, and waits for the first
  /// to be ready. [images] are saved first, in the chat's folder, the
  /// message naming each one's path after its words (S72). Returns whether
  /// it waits.
  ///
  /// Its [chips], the skills, commands and files you picked, are written in
  /// the agent's own form first ([withChips]); and yours that starts with a
  /// command that the terminal of the agent it goes to keeps is refused,
  /// `invalid`, and never reaches it (shortcuts/p2 A). An @ is a member's name only in your
  /// words: a chip names none, as Claude's `@` before a file, and neither
  /// do [before] and [after], what the server puts around them
  /// ([sendToChat]).
  Future<bool> _give(
    int chatId,
    String given, {
    String before = '',
    String after = '',
    String? caller,
    List<ChatImage> images = const [],
    List<String>? saved,
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    SendAttempt? attempt,
  }) async {
    final tried = attempt ?? SendAttempt();
    final yours = caller == null;
    // The draft it takes: one written while it waits here stays (S802).
    final draft = yours && !keepsDraft ? draftOf(chatId)?.version : null;
    // When the server took it, whatever hc's answer waits for (S292).
    final took = _now();
    // Whether it moves the chat to the agent picked for it, asked once, as
    // it comes, before the agent it would leave stops (S650; the
    // coordinator's ruling): yours that it refuses goes back to its box,
    // saying why, and another agent's goes as with none picked.
    final (:moves, :refused) = await _moveAsked(chatId);
    if (yours && refused != null) throw refused;
    // Written for the agent it goes to, the next one where it moves its chat
    // there (S804), whose terminal's are the commands it can't be (S791).
    final next = moves ? _moves.recordOf(chatId)?.choices.next?.kind : null;
    final program = next == null ? _programOf(chatId) : programOf(next);
    final written = program == null
        ? (text: given, chips: chips)
        : MessageChips.written(given, chips, program);
    final text = before + written.text + after;
    final picks = MessageChips.movedBy(before.length, written.chips);
    if (yours && program != null) {
      MessageChips.refuseKept(
        text,
        program,
        next == null
            ? _versionOf(chatId, program)
            : installedVersion?.call(next),
      );
    }
    // Its record needs a newer Ruddr (S888): yours is kept Not sent, below;
    // one sent again, which stands so, and another agent's are refused.
    final unread = _moves.isUnread(chatId);
    if (unread && (!yours || _notSentBy(chatId, tried.sendId) != null)) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: _needsNewer,
      );
    }
    final named = yours && !unread
        ? _namedAsleep(chatId, MessageChips.wordsOf(given, chips))
        : <int>[];
    // An ended member it names wakes on the session it ran last, its
    // newest transcript's whose file is there, else its row's; with none,
    // it stays ended and wakes nothing (S111, as before). One whose folder is
    // gone, or its agent's program (S864), can't wake (S831), and holds
    // nothing back.
    final wakes = <int>[];
    for (final each in named.toList()) {
      if (await _startGone(_chats[each]!) != null) {
        named.remove(each);
        continue;
      }
      if (_moves.recordOf(each)?.stand is! m.Ended) continue;
      if (await _keepLastSession(each, removes: false)) {
        wakes.add(each);
      } else {
        named.remove(each);
      }
    }
    // An ended one wakes on the session it ran last (S111), its newest
    // transcript's whose file is there, else its row's, and so does each
    // ended member it names. With none, or archived, or for another
    // agent's, it's refused as before.
    var sessionKept = false;
    if (named.isEmpty && !unread && _moves.recordOf(chatId)?.stand is m.Ended) {
      if (!yours || _stateOf(chatId).archivedAt != null) {
        throw refusal(
          AgentErrorKind.stopped,
          'chat $chatId has no agent running',
          says: 'This chat has no agent running.',
        );
      }
      // One moving to another agent needs none of its own (S650).
      if (!await _keepLastSession(chatId) && !moves) {
        throw refusal(
          AgentErrorKind.stopped,
          'chat $chatId has no session to resume: Start fresh starts '
          'a new one',
          says: 'There is nothing to resume. Start fresh.',
        );
      }
      sessionKept = true;
    }
    final m.AgentMove move = yours
        ? m.YourMessage(
            sessionKept: sessionKept,
            handsOver: moves,
            asItStands: _beginsNoWork(chatId, text),
            behindYours: yoursOwed?.owesYours(chatId) ?? false,
          )
        : m.TheirMessage(handsOver: moves);
    if (named.isEmpty && !unread) {
      await _checkTakes(chatId, move, kind: AgentErrorKind.stopped);
    }
    // Another agent is told here that it can't start, its folder gone (S831)
    // or its agent's program (S864); yours stands in its chat, Not sent, as
    // its launch finds it so.
    if (!yours && _liveAgentOf(chatId) == null) {
      final gone = await _startGone(_chats[chatId]!, next: next);
      if (gone != null) throw gone.why;
    }
    // Saved with nothing awaited from here: it keeps its place (§22).
    final paths =
        saved ??
        (images.isEmpty ? const <String>[] : _saveImages(chatId, images));
    final message = ChatImages.messageWith(text, paths);
    if (draft != null &&
        (_chats[chatId]?.draft != null ||
            _chats[chatId]?.draftImages != null)) {
      tried.fromDraft = draft;
    }
    try {
      // Taken: kept before it goes, to go again after a restart (S307).
      await tried.save(
        SendGiven(
          text: given,
          before: before,
          after: after,
          chips: chips,
          images: paths,
        ),
      );
      final bool waits;
      if (unread) {
        // Kept with its words, saying why, it goes by your hand once a newer
        // Ruddr runs ([sendAgain]).
        final held = await _hold(
          chatId,
          message,
          chips: picks,
          sendId: tried.sendId,
        );
        await _leftNotSent(held, _needsNewer);
        waits = true;
      } else if (named.isNotEmpty) {
        // It waits for the first it names, once that one is ready: what
        // comes after it for another of them waits for that one in turn.
        // Its hold carries its answer: a yes moves the chat with it, and
        // it waits for the next agent too (S650).
        await _holdShown(
          chatId,
          message,
          chips: picks,
          forChatId: named.first,
          sendId: tried.sendId,
          at: took,
          handsOver: moves,
        );
        // Its place taken, each ended one it wakes leaves its finished
        // terminal behind, as a pause's own end does (S104): what comes
        // after it waits behind it meanwhile (§22).
        for (final each in wakes) {
          await _removeEnded(_stateOf(each).hcAddress);
        }
        for (final each in named) {
          _resumeLogged(each);
        }
        if (_moves.recordOf(chatId)?.stand case m.Paused() || m.Ended()
            when !moves) {
          _resumeLogged(chatId);
        }
        waits = true;
      } else {
        // A command that would go in at once waits behind the note its agent
        // is still owed, as what moved the chat never went in (S804).
        if (!moves &&
            _liveAgentOf(chatId) != null &&
            _waitingHeld(chatId).isEmpty) {
          await _holdMoveNote(chatId, message, theirs: !yours);
        }
        // Held, it takes its place as its record holds it: what that asks to be
        // typed at once finds it there.
        HeldMessage? place;
        final moved = await _move(
          chatId,
          move,
          kind: AgentErrorKind.stopped,
          holds: (moved) => place = _takePlace(
            chatId,
            message,
            chips: picks,
            caller: caller,
            // A message that woke none, as another agent's to a paused one
            // Pause all holds, wakes nothing after a restart either. One that
            // waits for your answer does, as one sent after it would: what
            // you'd have answered went with its terminal (S916).
            wakes:
                yours ||
                moved.record.stand is m.Moving ||
                (moved.record.waitsOnYou && moved.record.openPause == null),
            sendId: tried.sendId,
            at: took,
          ),
        );
        waits = await _takeGiven(
          chatId,
          message,
          moved,
          place: place,
          chips: picks,
          caller: caller,
          attempt: tried,
          took: took,
        );
      }
      if (yours) _tookYours(chatId, took, draft: draft);
      return waits;
    } on Object {
      // Refused, it never went in: nothing it saved stays, but what one
      // sent again shows, as it stands Not sent still (S766). A lost answer
      // may have typed it, and keeps them (S301; [SendAttempt]), and so
      // does one a stop broke off, which the next start types (S307).
      if (paths.isNotEmpty &&
          tried.wentNowhere &&
          _notSentBy(chatId, tried.sendId) == null) {
        this.images?.drop(chatId, paths);
      }
      rethrow;
    }
  }

  /// What a message says that a chat takes none of, as this version can't read
  /// its record ([AgentMoves.keepUnread]).
  static const _needsNewer = 'this chat needs a newer Ruddr';

  /// Whether [text], yours for chat [chatId]'s agent, is a command that
  /// begins no work, `/compact` (S782; compaction.md): its agent runs it as
  /// it stands. Any other of its commands may, as `/goal` does.
  bool _beginsNoWork(int chatId, String text) => switch (_programOf(chatId)) {
    final program? => MessageChips.commandOf(text, program) == 'compact',
    null => false,
  };

  /// What [moved], chat [chatId]'s message's move, asks of [message]: typed
  /// now with its ask, your picks in it, [chips], with it, or held in the
  /// [place] it took. The server [took] it then. Returns whether it waits.
  Future<bool> _takeGiven(
    int chatId,
    String message,
    m.Moved moved, {
    required HeldMessage? place,
    required List<MessageChip> chips,
    required String? caller,
    required SendAttempt attempt,
    required DateTime took,
  }) async {
    for (final effect in moved.effects) {
      switch (effect) {
        case m.TypeIn(what: m.Typing.message, :final terminal, :final ask):
          return _typeYours(
            chatId,
            terminal,
            message,
            chips: chips,
            caller: caller,
            ask: ask,
            attempt: attempt,
            took: took,
          );
        case m.Hold():
          await _holdShown(chatId, message, place: place!, counted: true);
          return true;
        default:
          break;
      }
    }
    return true;
  }

  /// Types [text] into [terminal], chat [chatId]'s live agent, as its
  /// record's [ask] (§9.6): at once, whatever it is doing (D11), through
  /// its lane (§22), in order, never waiting for hc's answer to an earlier
  /// call: Claude Code and Codex queue what arrives mid-turn themselves,
  /// and the transcript shows their queue. One that hc refuses as its agent
  /// asks you something is held, and goes in once you answered (S755, S916),
  /// and so is yours while its launch still settles; any other send hc
  /// refuses is not sent, and fails, saying why. Its [attempt] tells whether
  /// hc may have typed it, as its answer was lost.
  /// Yours whose answer hc lost fails too, but may have gone in: once its
  /// record proves it did, its row tells you wrote in it as the server
  /// [took] it ([_proveYours]; S292). Another agent's is kept instead, going
  /// in ([_keepGoing]; S750): a sender told it failed would send it again.
  /// Held after all, it keeps your picks in it, [chips].
  Future<bool> _typeYours(
    int chatId,
    String terminal,
    String text, {
    required List<MessageChip> chips,
    required String? caller,
    required int? ask,
    required SendAttempt attempt,
    required DateTime took,
  }) async {
    // Whom it's from as it's sent, whatever its lane waits for (S684).
    final sender = caller == null ? null : _senderOf(caller);
    // Where its line can stand, past here (S674), should it wait in its box.
    final since = _sinceNow(chatId, at: took);
    // Once it waits in its agent's box for a permission, it's held, shown as
    // what waits is, and what comes after it stands behind it (S661).
    final waiting = Completer<HeldMessage>();
    // Whether hc was asked to type its words: what refuses it before, as a
    // screen hc can't give (S660), or its Enter alone, says nothing of
    // whether the agent takes words, and holds nothing.
    var asked = false;
    // Yours is watched going in (L103, S335): left in its box, its ask is
    // no turn's, and its send says Not sent.
    final going = caller == null
        ? _goingInFor(
            terminal,
            chatId,
            text,
            send: attempt.sendId,
            // One that waited there first is a held one by now, and lets go
            // as such: typed again by none.
            leftInBox: () async => waiting.isCompleted
                ? _heldLeftInBox(await waiting.future, terminal, ask: ask)
                : _leftInBox(
                    chatId,
                    terminal,
                    ask: ask,
                    sendId: attempt.sendId,
                  ),
          )
        : null;
    Future<void> inBox() async {
      final message = await _holdShown(
        chatId,
        text,
        chips: chips,
        caller: caller,
        sendId: attempt.sendId,
        at: took,
        typed: (state: HeldState.inBox, since: since),
      );
      if (ask != null) {
        _report(chatId, m.HeldAs(terminal, ask: ask, held: message.id!));
      }
      waiting.complete(message);
    }

    final typed = _inLane<Object>(
      terminal,
      () async {
        if (_yourAnswers[terminal] case final answer?) await answer;
        // Yours goes behind none left in the box (S335), but for its own
        // Send again, which, the box still holding it, takes Enter alone,
        // pressed as its watch proves the one before lost (S653).
        if (going != null) {
          await _notBehindLeft(
            terminal,
            chatId,
            send: attempt.leftInBox ? attempt.sendId : null,
          );
        }
        attempt.mayHaveGone = true;
        if (attempt.leftInBox &&
            going != null &&
            await _stillInBox(terminal, going)) {
          return _enterAlone(terminal);
        }
        asked = true;
        return _send(
          terminal,
          text,
          sender: sender,
          going: going,
          inBox: inBox,
        );
      },
      going: going,
      ask: ask,
      form: _sentForm(chatId, text),
      send: attempt.sendId,
      // Yours stands with its send (S307), where it has one.
      said: caller == null && attempt.sendId != null
          ? null
          : m.Said(text, caller: caller, yours: caller == null, chips: chips),
    );
    // Its fate waits for its watch, from hc's answer, which starts it.
    if ((going, attempt.sendId) case (final going?, final sendId?)) {
      unawaited(
        typed.then(
          (_) => sendOnce.watching(sendId, going.watched),
          onError: (Object _) {},
        ),
      );
    }
    // hc's refusal, or an ask that never left the server: it typed nothing.
    // Told before the wait below fails.
    unawaited(
      typed.then<void>(
        (_) {},
        onError: (Object error) {
          if (_refused(error)) {
            attempt.mayHaveGone = false;
            // Its box holds it as before its Send again: but where another
            // left there since still has its place (S660).
            if (attempt.leftInBox && going != null) {
              _leftIn.putIfAbsent(chatId, () => going);
            }
          }
          if (error is HcException) attempt.refusedByHc = true;
        },
      ),
    );
    // Refused as its agent still starts, or as words before it wait in its
    // agent's box (S661), or as its agent asks you something, which its
    // record hadn't heard (S755, S916), or yours as it hasn't settled since
    // its launch (S755): it's held. Read as it was sent: readiness that
    // overtakes the refusal changes nothing.
    final waitsToGo = typed.then<bool>(
      (_) => false,
      onError: (Object error) =>
          WordsIn.waits(error) ||
          (asked && _asksYou(error)) ||
          (caller == null && asked && _notSettled(error)),
    );
    try {
      await _hc(() => Future.any<Object?>([typed, waiting.future]));
      if (waiting.isCompleted) {
        unawaited(_afterBox(await waiting.future, typed));
        return true;
      }
    } on Object {
      if (!await waitsToGo) {
        if (caller != null && attempt.mayHaveGone) {
          return _keepGoing(
            chatId,
            text,
            since: since,
            caller: caller,
            sendId: attempt.sendId,
            ask: ask == null ? null : (terminal, ask),
          );
        }
        // The send fails, its draft kept; yours whose answer hc lost, which
        // may have gone in as its lane took it (_inLane; S207), tells you
        // wrote in it once its record proves it did (S292; [attempt]).
        if (caller == null && ask != null && attempt.mayHaveGone) {
          _proveYours(chatId, ask, took);
        }
        rethrow;
      }
      // Whatever came since, it waits for its readiness, or for the Enter
      // of what's before it.
      await _holdShown(
        chatId,
        text,
        chips: chips,
        caller: caller,
        sendId: attempt.sendId,
        at: took,
      );
      return true;
    }
    return false;
  }

  /// What tells later whether words typed into chat [chatId]'s agent now went
  /// in ([_wentIn]; S750): when, or [at] the time the server took them; where
  /// its transcript was read to; and what hc said of its agent by then.
  _Since _sinceNow(int chatId, {DateTime? at}) {
    final record = _moves.recordOf(chatId);
    return (
      at: at ?? _now(),
      after: placeNow(chatId),
      reports: record?.liveTerminal?.reports,
      midTurn: record?.liveTerminal?.placeAt(record.midTurnAt),
    );
  }

  /// Keeps [text], typed into chat [chatId]'s agent [since] then, hc's
  /// answer to it lost (S750): going in, as a held one whose answer was lost
  /// is ([_typeHeld]), so nothing goes past it, and a restart finds it. Its
  /// line lets it go ([_wentInBy]), and only one its
  /// agent shows didn't go in is typed again ([_settleGoing]). Another
  /// agent's, from [caller], shows meanwhile; the server's [own] never does,
  /// as what Up pulled back ([HeldMessage.pulledBack]). [ask] is its
  /// record's, with its terminal, for one that has one. It stands after what
  /// waits, or [first] of it, as what was typed ahead of that. Returns whether it
  /// waits: not one whose line came before hc's answer was lost, as hc waits
  /// 10 s for its own disk.
  Future<bool> _keepGoing(
    int chatId,
    String text, {
    required _Since since,
    String? caller,
    String? sendId,
    (String, int)? ask,
    bool own = false,
    bool wakes = true,
    bool first = false,
  }) async {
    _log('lost hc\'s answer to what was typed into chat $chatId\'s agent');
    if (_hasCome(chatId, ask?.$2)) return false;
    final holding = ask == null ? null : (chatId, ask.$2);
    if (holding != null) _holdingAsks[holding] = null;
    // Its write waited for as the server stops ([_write]).
    final kept = () async {
      final HeldMessage message;
      final String? line;
      try {
        message = await _hold(
          chatId,
          text,
          place: _takePlace(
            chatId,
            text,
            caller: caller,
            wakes: wakes,
            pulledBack: own,
            sendId: sendId,
            first: first,
            at: since.at,
          ),
          typed: (state: HeldState.going, since: since),
        );
      } finally {
        line = ask == null ? null : _tookMeanwhile(chatId, [ask.$2])[ask.$2];
      }
      // Its line was read as its row was written: it went in.
      if (line != null) {
        await _takenBy(message, line);
        return message.id;
      }
      if (ask case (final terminal, final asked)?) {
        _report(chatId, m.HeldAs(terminal, ask: asked, held: message.id!));
      }
      // Its line may stand in the queue, or unread, since before it was kept.
      try {
        await readHeldBack(chatId, after: since.after);
      } on Object catch (error) {
        _log.couldNot('read chat $chatId\'s transcript back', error);
      }
      return message.id;
    }();
    await _write(
      kept,
      onError: (error) => _log(
        'could not keep what was typed into chat $chatId\'s agent: $error',
      ),
    );
    final int id;
    try {
      id = (await kept)!;
    } on Object {
      // Said above.
      return false;
    }
    // Gone by now, its line read back.
    final going = _held[chatId]
        ?.where((it) => it.id == id && it.state == HeldState.going)
        .firstOrNull;
    if (going == null) return false;
    if (!own) _showHeld(going);
    _lostAt[chatId] = _now();
    _settleGoing(chatId);
    return true;
  }

  /// Keeps on chat [chatId]'s row the session it ran last, ended, as yours
  /// wakes it there (S111): its newest transcript's whose file is there,
  /// else its row's, as Detach and Start fresh read an ended chat's, when
  /// no transcript of it names that one: its row's names the one its
  /// launch named (S218), whose file may be gone too. Its ended terminal
  /// goes from hc, as a pause's own end removes one (S104). One whose
  /// session holds nothing keeps its row's, and begins anew as it wakes,
  /// never on the one before it (S770; [_sessionHolds]). Returns whether it
  /// has one to wake on, or begins one.
  Future<bool> _keepLastSession(int chatId, {bool removes = true}) async {
    final chat = _chats[chatId];
    if (chat == null) return false;
    final ended = _stateOf(chatId).hcAddress;
    if (_moves.recordOf(chatId) case final record? when record.holdsNothing) {
      if (removes) await _removeEnded(ended);
      // One whose first launch never came in ends for good (S168).
      return chat.sessionId != null ||
          record.latestTerminal!.firstStatus ||
          record.launches.lastOrNull?.kind != m.LaunchKind.first;
    }
    final session =
        await _newestSession(chatId, onDisk: true) ??
        (await _transcribed(chatId, chat.sessionId) ? null : chat.sessionId);
    if (session != null && session != chat.sessionId) {
      await _writeRow(
        chatId,
        (chat) => chat.copyWith(sessionId: session),
        (t) => [t.sessionId],
      );
    }
    if (removes) await _removeEnded(ended);
    return session != null;
  }

  /// Whether a transcript of chat [chatId]'s names [session]: not for
  /// none, nor when it can't be read, which is logged.
  Future<bool> _transcribed(int chatId, String? session) async {
    if (session == null) return false;
    try {
      return await withSession(
            (db) => ChatTranscript.db.findFirstRow(
              db,
              where: (t) =>
                  t.chatId.equals(chatId) & t.sessionId.equals(session),
            ),
          ) !=
          null;
    } on Object catch (error) {
      _log('could not read chat $chatId\'s transcripts: $error');
      return false;
    }
  }

  /// What another agent's message to chat [chatId] waits for, as its sender
  /// is told (S818): `its resume`, for one pausing or paused that it doesn't
  /// wake; `its usage limit`, with the time its agent goes on where it's
  /// known, `its usage limit, until 11:01`; `the owner's answer`, for one that
  /// waits on you, on an Allow? or a question (S916); null for one that takes
  /// it now.
  String? theirsWaitFor(int chatId) {
    final record = _moves.recordOf(chatId);
    if (record == null) return null;
    final paused = record.stand is m.Paused;
    if ((record.openPause?.holdsTheirs ?? false) ||
        (paused && (record.heldByAll || !record.limitHolds))) {
      return 'its resume';
    }
    if (!record.limitHolds) {
      return record.waitsOnYou ? 'the owner\'s answer' : null;
    }
    final until = record.interruption!.resumesAt;
    return 'its usage limit'
        '${until == null ? '' : ', until ${timeNamed(until, _now())}'}';
  }

  /// Whether what the server types for [chatId]'s agent itself, as
  /// [typeFor] does, may go in now (§21), as its record has it (S168): its
  /// agent is live, at work, at rest or stopped, compacting but for its
  /// role or its coordinator, whose compactions hold what comes meanwhile
  /// (S133, S165); and nothing waits for it held. A paused agent, or one
  /// with no terminal, takes it once it's back and ready ([readyChats]);
  /// and so does one pausing, but [yours], your notes and answers, which it
  /// takes up to its mark, as your message (S685).
  ///
  /// An interrupted one, whose turn its login, a limit or a lost
  /// connection ended, takes only what [resumes] it, AutoResume's note:
  /// the rest waits for that resume, and goes in at its next rest (S236),
  /// never into a session that its stop would end again. What resumes it
  /// goes ahead of the compaction its coordinator asked for (S165) and
  /// what it holds, which wait for that turn's end.
  ///
  /// One that waits on you, on an Allow? or a question, takes none, yours
  /// either, as hc refuses it: it goes in once you answered, after what was
  /// held for it (S916).
  ///
  /// None does while your PC's disk takes no writes (S749): that it went in
  /// couldn't be kept, and it would go in again.
  bool takesTyping(int chatId, {bool resumes = false, bool yours = false}) =>
      _disk?.stop == null &&
      _liveAgentOf(chatId) != null &&
      _takesTypingIn(
        _moves.recordOf(chatId),
        resumes: resumes,
        yours: yours,
      );

  /// Whether [record] takes the server's typing, as [takesTyping] reads it.
  static bool _takesTypingIn(
    m.AgentRecord? record, {
    bool resumes = false,
    bool yours = false,
  }) {
    if (record == null || record.liveTerminal == null) return false;
    // Nor before its agent's first word (S899), whatever it asks as it starts
    // (S677).
    if (record.liveTerminal!.awaitsWord) return false;
    // The agent a message moves the chat from takes nothing more (S650).
    if (record.handsOver) return false;
    // Nor does one that waits on you, until you answered (S916).
    if (record.waitsOnYou && !resumes) return false;
    if (record.openPause case final pause? when pause.holdsTheirs) {
      return yours && !pause.marked && record.heldYours == 0;
    }
    if (resumes && record.holdingCompaction != null) {
      return record.stand is m.Interrupted;
    }
    final typing = switch (record.stand) {
      m.Running() || m.Stopped() => true,
      m.Interrupted() => resumes,
      m.Compacting(holds: true) => false,
      m.Compacting() => true,
      m.Pausing() => !record.openPause!.marked,
      _ => false,
    };
    // One a usage limit holds takes yours alone, at work on your message too,
    // whose turn may still meet it (S818).
    return typing &&
        (yours || resumes || !record.limitHolds) &&
        record.heldNow == 0;
  }

  /// Types [text], the server's own, into [chatId]'s agent as [sendToChat]
  /// types yours, in its lane (§22): at once, mid-turn too, after what
  /// went in before, when it [takesTyping]. Never held, and never your
  /// message: it leaves the chat's draft, and resumes nobody. Returns
  /// whether hc took it; false, with nothing typed, when it doesn't take
  /// typing now.
  ///
  /// It goes in as an ask of its record's, as a message does (S853), so its line
  /// proves it, and an Enter lost is looked for. [yours], your notes and answers,
  /// goes into a pausing agent too, short of its mark, whose pause waits for its
  /// turn (S685; [m.YourNote.goesIn]).
  ///
  /// What it [gives], the notes and lines that count as given once it went in, is
  /// kept with its ask before hc types it ([m.AskRec.gives]): a server that is
  /// killed before its caller marked them given leaves them to the next one
  /// ([givesOf]), which types none twice. Its caller says once they're marked
  /// ([marked]).
  ///
  /// One whose answer hc lost counts as taken (S750): it's kept, going in,
  /// until its line proves it, or its agent shows it didn't go in, when it's
  /// typed again ([_keepGoing]).
  ///
  /// At rest, an agent that Ruddr has a launch for launches first (S782):
  /// false then, as it takes no typing meanwhile, and what it's owed goes in
  /// once it's back and ready.
  ///
  /// Throws [AgentException] for what hc doesn't take: a refusal, as for
  /// a blocked agent or one still starting, or an hc it can't reach.
  Future<bool> typeFor(
    int chatId,
    String text, {
    bool yours = false,
    String? gives,
  }) async {
    if (takesTyping(chatId, yours: yours) &&
        (_moves.recordOf(chatId)?.launchesFirst ?? false)) {
      if (await _moves.ask(chatId, const m.WorkCame()) is m.Moved) return false;
    }
    // Nothing awaited from the check to the lane, but its ask: no mark gets
    // between.
    if (!takesTyping(chatId, yours: yours)) return false;
    try {
      return await _typeNote(chatId, text, yours: yours, gives: gives);
    } on Object catch (error) {
      throw _agentError(error) ?? error;
    }
  }

  /// Types [text] into chat [chatId]'s live agent as [typeFor] does, whose rules
  /// its record goes by ([m.YourNote]); [ahead] of what's held for that agent,
  /// where you wrote it before that (S967). Returns whether hc took it: not where
  /// its record takes it no more. Throws what hc refused it by.
  Future<bool> _typeNote(
    int chatId,
    String text, {
    required bool yours,
    required String? gives,
    bool ahead = false,
  }) async {
    final agentId = _liveAgentOf(chatId)!.id;
    final since = _sinceNow(chatId);
    final form = _sentForm(chatId, text);
    final asked = await _moves.ask(
      chatId,
      m.YourNote(
        goesIn: true,
        ahead: ahead,
        yours: yours,
        form: form,
        said: m.Said(text),
        gives: gives,
      ),
    );
    if (asked is! m.Moved) return false;
    final ask = asked.effects.whereType<m.TypeIn>().first.ask!;
    try {
      await _inLane(
        agentId,
        () => _send(agentId, text),
        ask: ask,
        form: form,
        stored: true,
      );
    } on Object catch (error) {
      if (!mayHaveDone(error)) rethrow;
      await _keepGoing(
        chatId,
        text,
        since: since,
        ask: (agentId, ask),
        own: true,
        wakes: yours,
        first: ahead,
      );
    }
    return true;
  }

  /// What was typed into chat [chatId]'s agent gives ([typeFor]), as each caller
  /// wrote it, oldest first, that none said is marked given ([marked]): a server
  /// before was stopped in between. None that hc refused.
  List<String> givesOf(int chatId) {
    final marked = _marked[chatId] ?? const {};
    return [
      for (final ask in _moves.recordOf(chatId)?.asks ?? const <m.AskRec>[])
        if (!marked.contains(ask.id)) ?ask.gives,
    ];
  }

  /// What gives [gives] into chat [chatId]'s agent is marked given ([typeFor]).
  /// Its record lets it go as it next moves, with no write of its own
  /// ([m.AgentWorld.marked]): marked again by a server killed before that,
  /// nothing more is given.
  void marked(int chatId, String gives) => _marked[chatId] = {
    for (final ask in _moves.recordOf(chatId)?.asks ?? const <m.AskRec>[])
      if (ask.gives == gives ||
          ask.gives != null && (_marked[chatId]?.contains(ask.id) ?? false))
        ask.id,
  };

  /// The asks of each chat whose [m.AskRec.gives] is marked given ([marked]).
  final _marked = <int, Set<int>>{};

  DiskWrites? _disk;
  StreamSubscription<void>? _diskMoves;

  /// Whether your PC's disk takes writes, set by the server ([takesTyping],
  /// [_typeHeld]): once it does again, what waits for each chat's agent is held
  /// again, and its agent told ready.
  set disk(DiskWrites disk) {
    _disk = disk;
    _diskMoves = disk.moves.listen((_) {
      if (disk.stop != null) return;
      for (final chatId in _held.keys.toList()) {
        if (_waitingHeld(chatId).isNotEmpty) _heldAgain(chatId);
      }
      _chats.keys.toList().forEach(_tellReady);
    });
  }

  /// Each chat, by its id, as its agent may take what the server types for
  /// it again ([takesTyping]): once it is ready, idle, and once what was
  /// held for it went in.
  Stream<int> get readyChats => _readyChats.stream;

  /// Each chat, by its id, whose move to another agent failed while its
  /// agent was paused or ended, as it is again (S650; the coordinator's
  /// ruling, point 5): what of yours waited for that move wakes it, as it
  /// would have with none picked.
  Stream<int> get handedBack => _handedBack.stream;

  /// Tells [readyChats] [chatId] when its agent takes typing now; pausing,
  /// it's told for yours alone (S685).
  void _tellReady(int chatId) {
    if (takesTyping(chatId, yours: true) && !_readyChats.isClosed) {
      _readyChats.add(chatId);
    }
  }

  /// Whether [chatId]'s live agent takes another role at its next launch
  /// (S133; [setRole]), which Relaunches relaunches it for.
  bool takesRole(int chatId) =>
      _stateOf(chatId).takesRole != null && _liveAgentOf(chatId) != null;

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
      StartsFresh.onSkillsChange
          when programOf(chat.agentKind)?.takesSkillsAsText ?? false =>
        StartsFresh.onSkillsChange,
      StartsFresh.betweenUnits => StartsFresh.betweenUnits,
      _ => StartsFresh.never,
    };
  }

  /// The skills' text an agent of [kind] gets in its developer instructions
  /// (S45): an agent's that takes them as text, as Codex's, the quiet
  /// skill's for a chat's own agent, whose [coordinatorChatId] is null;
  /// null for one whose plugins teach it, as Claude's.
  String? _skillsFor(AgentKind kind, int? coordinatorChatId) =>
      switch (programOf(kind)) {
        final program? when program.takesSkillsAsText => _skillsTextFor(
          program,
          coordinatorChatId,
        ),
        _ => null,
      };

  /// Ruddr's skills as [program]'s agent is taught them, its own way to give
  /// a call its text in them (S609), the quiet skill's too for a chat's own
  /// agent, whose [coordinatorChatId] is null; null before they're read.
  String? _skillsTextFor(AgentProgram program, int? coordinatorChatId) =>
      _taughtSkills?.textFor(
        quiet: coordinatorChatId == null,
        way: program.textWay,
      );

  /// What [chat]'s launch has on the disk before its agent starts, each in
  /// turn: the one place every launch passes, a new chat's or a member's, a
  /// resume's, a fresh start's, and one hc's answer was lost for. What Ruddr
  /// writes in an agent's own home is written here and by nothing else (S952),
  /// so nobody who runs none of it has anything there.
  ///
  /// - Its folder, trusted ([_trust]), and its agent's own home prepared
  ///   ([AgentProgram.prepareHome]), one launch at a time for a home. Before
  ///   its login, whose own home links that one's entries (CodexHomes).
  /// - Its rules' folder, with its role's [body], for an agent that reads
  ///   them there ([_writeRules]).
  /// - Its subscription's login, or its token's file ([_credentialOf]), last,
  ///   so what fails before it leaves no token's file behind.
  ///
  /// Throws [AgentException] `unavailable` for rules or a token's file that
  /// couldn't be written: hc runs nothing then (S385).
  Future<({String? rulesFolder, _Credential? credential})> _readies(
    Chat chat, {
    required String? body,
  }) async {
    final kind = chat.agentKind;
    await _trust(chat.cwd, kind);
    // One the stop overtook there writes no home either (S957).
    if (_tooLate(chat.id!) case final late?) throw late;
    if ((programOf(kind), homes[kind]) case (final program?, final home?)) {
      await _homesReadied.run(home, () => program.prepareHome(home, _log));
    }
    final rulesFolder = await _writeRules(
      chat.id!,
      kind,
      body: body,
      coordinatorChatId: chat.coordinatorChatId,
    );
    return (rulesFolder: rulesFolder, credential: await _credentialOf(chat));
  }

  final _homesReadied = KeyedSerial<String>('agents\' homes');

  /// Writes the rules chat [chatId]'s agent of [kind] reads in its own
  /// folder of [rulesFolders] (S337; AgentProgram.rulesFiles): its role's
  /// [body], where it has one, then Ruddr's skills, the quiet skill's too
  /// for a chat's own agent, whose [coordinatorChatId] is null. The folder
  /// is written whole, so what an agent changed in it is gone. One chat's
  /// writes go one at a time, in the order they came, the next after one
  /// that failed too. Returns the folder; null for an agent that reads
  /// none, or a server that keeps no such folders.
  ///
  /// Throws [AgentException] `unavailable`, logged, for a folder that
  /// couldn't be written: its agent never runs without its role and
  /// Ruddr's skills (S385), so its launch runs nothing, as one whose
  /// token's file couldn't be written, and the next writes it again. So once
  /// the server stopped ([_tooLate]).
  Future<String?> _writeRules(
    int chatId,
    AgentKind kind, {
    required String? body,
    required int? coordinatorChatId,
  }) {
    if (_tooLate(chatId) case final late?) return Future.error(late);
    final folders = rulesFolders;
    final program = programOf(kind);
    final files = program?.rulesFiles(
      rulesOf(body: body, skills: _skillsTextFor(program, coordinatorChatId)),
    );
    if (folders == null || files == null) return Future.value();
    final folder = '$folders/$chatId';
    final written = (_rulesWrites[chatId] ?? Future<void>.value())
        .then((_) => writeWhole(folder, files))
        .then<String?>(
          (_) => folder,
          onError: (Object error) {
            _log('could not write chat $chatId\'s rules: $error');
            throw refusal(
              AgentErrorKind.unavailable,
              'chat $chatId\'s rules couldn\'t be written: $error',
              says:
                  'The agent couldn\'t start: Ruddr can\'t write to its folder.',
            );
          },
        );
    // A stop waits it out too, whoever asked for it ([close]).
    _rulesWrites[chatId] = _write(written);
    return written;
  }

  /// Why nothing is written for chat [chatId]'s launch, its rules or its
  /// token's file, that comes that far only once the server stopped
  /// ([_stopped]): hc runs it no more, and nothing is written behind a stop
  /// (S957). Null before.
  AgentException? _tooLate(int chatId) => _stopped
      ? refusal(
          AgentErrorKind.unavailable,
          'the server stopped before chat $chatId\'s launch ran',
          says: 'Ruddr restarted before the agent started. Try again.',
        )
      : null;

  /// Each chat's latest write of its rules ([_writeRules]).
  final _rulesWrites = <int, Future<void>>{};

  /// Writes again the rules of each chat whose agent runs ([_writeRules]),
  /// its role's body as its row keeps it and the skills as they are now:
  /// as the skills are set ([taughtSkills]), and as the server finds its
  /// agents at its start, before its state is whole ([ready]), as what it
  /// read may have changed while it was away (S337). One that couldn't be
  /// written is logged, and its agent reads what it read before.
  Future<void> _writeLiveRules() => Future.wait([
    for (final MapEntry(key: chatId, value: chat) in _chats.entries)
      if (_liveAgentOf(chatId) != null)
        _writeRules(
          chatId,
          chat.agentKind,
          body: chat.roleBody,
          coordinatorChatId: chat.coordinatorChatId,
        ).then<void>((_) {}, onError: (Object _) {}),
  ]);

  /// Removes deleted chat [chatId]'s folder of rules ([_writeRules]), once
  /// a write under way lands.
  Future<void> _dropRules(int chatId) async {
    final folders = rulesFolders;
    if (folders == null) return;
    await _rulesWrites.remove(chatId);
    try {
      final folder = Directory('$folders/$chatId');
      if (folder.existsSync()) await folder.delete(recursive: true);
    } on FileSystemException catch (error) {
      _log("could not remove chat $chatId's rules: $error");
    }
  }

  /// What [chat]'s session is typed when it lacks it, and the hash its chat
  /// keeps once it went in ([_asText]): an agent's that takes Ruddr's
  /// skills as text, as Codex's, those skills ([skillsNote], S45); one's
  /// that takes its role as text, its role's body ([roleNote];
  /// other-agents/p8 B), which goes again once its session is summarized
  /// ([_summarizedSince]), as Antigravity's did (S259) until its folder of
  /// rules (S337); its role's and skills' blocks in one message for one
  /// whose launch gives it both, its changes typed (roleChangesAsText), as
  /// Grok's (S317); none for any other agent, or a chat that has neither.
  ({String note, String hash})? _typedOf(Chat chat) => _asText(
    chat.agentKind,
    body: chat.roleBody,
    skills: _skillsFor(chat.agentKind, chat.coordinatorChatId),
  );

  /// What an agent of [kind] in a role whose body is [body], taught
  /// [skills] as text ([_skillsFor]), is typed of them, in one message, and
  /// the hash its chat keeps once it went in: its role's block, for an
  /// agent that takes its role as text and a role that has a body, then
  /// its skills' block; the skills' alone without a role ([skillsNote]).
  /// The hash of a role alone is its body's, and of skills alone theirs,
  /// as before S259; of both, the message's. Null for none of them.
  ({String note, String hash})? _asText(
    AgentKind kind, {
    required String? body,
    required String? skills,
  }) {
    final program = programOf(kind);
    final role =
        ((program?.takesRoleAsText ?? false) ||
                (program?.roleChangesAsText ?? false)) &&
            body != null &&
            body.trim().isNotEmpty
        ? body
        : null;
    return switch ((role, skills)) {
      (final role?, null) => (
        note: roleNote(role),
        hash: TaughtSkills.hashOf(role),
      ),
      (final role?, final skills?) => (
        note: roleNote(role, skills: skills),
        hash: TaughtSkills.hashOf(roleNote(role, skills: skills)),
      ),
      (null, final skills?) => (
        note: skillsNote(skills),
        hash: TaughtSkills.hashOf(skills),
      ),
      (null, null) => null,
    };
  }

  /// What a new session of [kind] is given as its first message, held
  /// ahead of what else is held for it (other-agents/p8 B), and the hash
  /// its chat keeps from its start: for an agent that takes its role as
  /// text, whose launch takes no instructions, what it's typed ([_asText])
  /// of its role, [body], and of the [skills] it takes as text; null for
  /// any other agent, as Codex's, whose launch gives it its skills, or
  /// Antigravity's, whose rules' folder does (S337), or one given neither.
  ({String note, String hash})? _heldAtStart(
    AgentKind kind, {
    required String? body,
    required String? skills,
  }) => (programOf(kind)?.takesRoleAsText ?? false)
      ? _asText(kind, body: body, skills: skills)
      : null;

  /// The hash a new session of [kind] keeps from its start, its role's body
  /// [body] and the [skills] it's taught as text: what it's held at its
  /// start's ([_heldAtStart]); for an agent whose launch gives it both,
  /// typed again once either changed (AgentProgram.roleChangesAsText), as
  /// Grok's, what it would be typed of them ([_asText]); else, for an agent
  /// whose launch takes its skills, theirs; null for neither.
  String? _hashAtStart(
    AgentKind kind, {
    required String? body,
    required String? skills,
  }) => (programOf(kind)?.roleChangesAsText ?? false)
      ? _asText(kind, body: body, skills: skills)?.hash
      : _heldAtStart(kind, body: body, skills: skills)?.hash ??
            (skills == null ? null : TaughtSkills.hashOf(skills));

  /// What [chat]'s new session is given as its first message, ahead of what
  /// else is held for it ([_heldAtStart]), starting a new session, as
  /// [session], the one it resumes, is null; else none.
  String? _heldRoleOf(Chat chat, {required String? session}) => session == null
      ? _heldAtStart(
          chat.agentKind,
          body: chat.roleBody,
          skills: _skillsFor(chat.agentKind, chat.coordinatorChatId),
        )?.note
      : null;

  /// Whether [chatId]'s session lacks what it's typed ([_typedOf]) as it
  /// is now: a Codex chat whose hash isn't its skills', an Antigravity one
  /// whose hash isn't its role's and skills', or whose session was
  /// summarized since its role last went in ([_summarizedSince]).
  bool _owesSkills(int chatId) {
    if (_skillsChanged(chatId)) return true;
    final chat = _chats[chatId];
    return chat != null &&
        _typedOf(chat) != null &&
        _summarizedSince(chatId) != null;
  }

  /// Whether what [chatId]'s session is typed ([_typedOf]) changed since
  /// it went in: its hash isn't the chat's. A summary alone changes
  /// nothing of it ([_owesSkills]).
  bool _skillsChanged(int chatId) {
    final chat = _chats[chatId];
    if (chat == null) return false;
    final typed = _typedOf(chat);
    return typed != null && chat.skillsHash != typed.hash;
  }

  /// The summary [chatId]'s live agent had since its role last went in,
  /// for an agent that takes its role as text (other-agents/p8 B): its
  /// terminal's [LaunchRecipe.summarizedLabel] ([summarizedAt]), newer than the
  /// [LaunchRecipe.roleAfterLabel] its role's typing left; null for none.
  /// Both are its terminal's, so a summary while the server was away
  /// counts once it's back.
  String? _summarizedSince(int chatId) {
    final chat = _chats[chatId];
    if (chat == null ||
        !(programOf(chat.agentKind)?.takesRoleAsText ?? false)) {
      return null;
    }
    final view = _liveAgentOf(chatId);
    if (view == null) return null;
    final labels = gateway.terminals[view.id]?.labels ?? const {};
    final summarized = labels[LaunchRecipe.summarizedLabel];
    final at = int.tryParse(summarized ?? '');
    if (at == null) return null;
    final answered = int.tryParse(labels[LaunchRecipe.roleAfterLabel] ?? '');
    return answered != null && answered >= at ? null : summarized;
  }

  /// [text], work going into hc terminal [agentId], with what Ruddr has for
  /// its agent ahead of it (S782; startup.md, *The agents after a restart*):
  /// its role or its skills as text, for a session that lacks them
  /// ([_owesSkills]), unless its role starts it fresh for them; or the line
  /// of each of Ruddr's skills that changed since a Claude's session loaded
  /// it ([changedSkills], S289). None of it is ever typed alone, as a turn
  /// that nobody asked for. With it, what keeps it given, once hc takes it:
  /// one hc refuses leaves it owed to the next, and one going in meanwhile
  /// goes without.
  ///
  /// Null ahead of what carries none: the server's resume, which goes on
  /// with a turn, and a command, which its agent reads at its message's start
  /// alone.
  Future<({String ahead, Future<void> Function() given})?> _owedAheadOf(
    String agentId,
    String text,
  ) async {
    final chatId = _views[agentId]?.chatId;
    final chat = _chats[chatId];
    if (chatId == null || chat == null) return null;
    final program = programOf(chat.agentKind);
    if (program == null ||
        isRoleNote(text) ||
        isSkillsNote(text) ||
        isResumeNote(text) ||
        isMoveNote(text) ||
        MessageChips.commandOf(text, program) != null ||
        !_givingOwed.add(chatId)) {
      return null;
    }
    ({String ahead, Future<void> Function() given})? owed;
    try {
      owed = _owesSkills(chatId) && !await _freshForItsSkills(chatId)
          ? _lackedBy(chatId)
          : _changedFor(chatId);
    } finally {
      if (owed == null) _givingOwed.remove(chatId);
    }
    return owed;
  }

  /// The lines of the skills that changed since chat [chatId]'s session
  /// loaded them ([changedSkills]), as a typed note; null for none.
  ({String ahead, Future<void> Function() given})? _changedFor(int chatId) {
    final skills = changedSkills;
    final lines = skills?.owedTo(chatId) ?? const <ChangedSkill>[];
    return lines.isEmpty
        ? null
        : (
            ahead: typedNote([for (final it in lines) it.line]),
            given: () async => skills!.given(chatId, lines),
          );
  }

  /// What chat [chatId]'s session lacks ([_typedOf]), its role or its skills
  /// in one message (S45), and what keeps its hash once it's in, with the
  /// summary it answers, read before it goes, so one that comes meanwhile is
  /// answered again.
  ({String ahead, Future<void> Function() given})? _lackedBy(int chatId) {
    final chat = _chats[chatId];
    final typed = chat == null ? null : _typedOf(chat);
    if (chat == null || typed == null) return null;
    final summarized = _summarizedSince(chatId);
    return (
      ahead: typed.note,
      given: () async {
        try {
          final view = summarized == null ? null : _liveAgentOf(chatId);
          if (view != null) {
            await _hc(
              () => gateway.label(view.id, {
                LaunchRecipe.roleAfterLabel: summarized!,
              }),
            );
          }
          await _writeRow(
            chatId,
            (row) => row.copyWith(skillsHash: typed.hash),
            (t) => [t.skillsHash],
          );
        } on Object catch (error) {
          _log('could not keep chat $chatId\'s skills: $error');
        }
      },
    );
  }

  /// [chatId]'s live agent ([agentOf]), or null.
  AgentView? _liveAgentOf(int chatId) => switch (agentOf(chatId)) {
    final view? when view.live => view,
    _ => null,
  };

  /// Whether chat [chatId]'s agent is live, and in: one that brings a session
  /// in isn't till it has loaded it (S693).
  bool _isIn(int chatId) => switch (_liveAgentOf(chatId)) {
    final agent? => switch (gateway.terminals[agent.id]) {
      final terminal? => !_isLoading(terminal),
      null => true,
    },
    null => false,
  };

  /// Whether a session comes in as chat [chatId]'s member now: its agent is
  /// in, or it's at rest, which starts none for a member (S944).
  bool _takesMembers(int chatId) => _isIn(chatId) || asleep(chatId);

  /// The agent's screen as text, as hc reads it now, for what the server
  /// itself looks for there.
  Future<String> screen(String agentId) async {
    _agent(agentId);
    return (await _hc(() => gateway.read(agentId))).text;
  }

  /// Chat [chatId]'s live terminal, sized by its views (S228; terminal.md,
  /// *Its size*): its live agent's terminal, watched as [watchTerminal]
  /// watches it while [view] keeps up; sized to the narrowest view open on
  /// it ([terminalSizes]), [view]'s among them; typed into, through that
  /// one sizer, with the bytes [view] types as the view that holds the keys
  /// (terminal/p2 A).
  ///
  /// One whose agent's program ended gives its last screen and its end, as a
  /// terminal of yours does ([endedTerminal]; A627): a view open on it as it
  /// went, its PC restarting, opens again on that. It waits for hc to tell
  /// the terminals it holds, as a server that starts has yet to hear.
  ///
  /// Fails with [AgentException]: `notFound` for a chat this server
  /// doesn't have, `stopped` for one whose agent ran in no terminal this
  /// server heard of, `unavailable` while hc isn't connected, or once its
  /// connection goes.
  Stream<TerminalEvent> sizedTerminal(
    int chatId,
    Stream<TerminalView> view,
  ) async* {
    await untilRead();
    if (chat(chatId) == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    Object failure(Object error) => _agentError(error) ?? error;
    if (_liveAgentOf(chatId) case final agent?) {
      yield* watchTerminal(
        gateway,
        agent.id,
        view: view,
        sizes: terminalSizes,
        failure: failure,
      );
    } else if (_endedOf(chatId) case final ended?) {
      yield* endedTerminal(gateway, ended, failure: failure);
    } else {
      throw refusal(
        AgentErrorKind.stopped,
        'chat $chatId has no live agent',
        says: 'This chat has no agent running.',
      );
    }
  }

  /// The sizes of the views open on the agents' terminals, and the viewer
  /// that sizes each to the narrowest (S228).
  late final terminalSizes = TerminalSizes(gateway, log: _log);

  /// The terminal chat [chatId]'s agent ran in last, once its program ended,
  /// as hc holds it, or as it was as hc let it go ([_letGo]), which a pause
  /// has it do, a restart's too (S104); null for a chat whose agent ran in
  /// none this server heard of.
  HcTerminal? _endedOf(int chatId) {
    var last = _letGo[chatId];
    for (final each in gateway.terminals.values) {
      if (each.live || chatIdOf(each) != chatId) continue;
      if (last == null || each.createdMs >= last.createdMs) last = each;
    }
    return last;
  }

  /// Each chat's agent's last terminal that hc let go of once its program
  /// ended, as it was then: what a view open on it has yet to hear of.
  final _letGo = <int, HcTerminal>{};

  /// Whether hc, asked now, reports [agentId] blocked, on a dialog that
  /// would take a key the server presses by itself (S653).
  Future<bool> blockedNow(String agentId) async =>
      EnterPressed.isBlocked(await gateway.get(agentId));

  /// Presses [key], by hc's name, in [agentId]'s terminal: the
  /// server's own answer to a question on its screen, which takes it once
  /// (S653). It says what became of it, so its caller knows whether another
  /// may follow (S660), and logs why it didn't go in.
  Future<OwnKey> pressOwn(String agentId, String key) async {
    try {
      await gateway.keys(agentId, [key]);
      return OwnKey.pressed;
    } on Object catch (error) {
      final refused = _refused(error);
      _log(
        refused
            ? 'hc refused "$key" for $agentId: $error'
            : 'lost hc\'s answer to "$key" for $agentId: $error',
      );
      return refused ? OwnKey.refused : OwnKey.unknown;
    }
  }

  /// Presses [keys], by hc's names, in [agentId]'s terminal in one
  /// `terminal.keys` call, nothing awaited between them: the server's own,
  /// as a pull of its queue presses Up and empties the box (S57). No line
  /// tells them. Answers null once hc pressed them, or, where it may have and its
  /// answer was lost ([mayHaveDone]), the error that says so: only what they did
  /// tells then (S934).
  ///
  /// Throws [AgentException], none of them pressed: `notFound` for an agent
  /// this server doesn't have (`unavailable` before hc first told it its
  /// terminals).
  Future<Object?> pressAll(String agentId, List<String> keys) async {
    _agent(agentId);
    try {
      await gateway.keys(agentId, keys);
      return null;
    } on Object catch (error) {
      final why = _agentError(error) ?? error;
      if (mayHaveDone(error)) return why;
      throw why;
    }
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

  /// Tells [chatId]'s watchers which features its role turns off that its
  /// agent's program doesn't have, which its launch [attempt] now
  /// [leavingOut] goes without (S631; [LeftOut.unknown]): one line a start,
  /// a launch of the same attempt again telling it in its place.
  void _tellUnknownFeatures(int chatId, int attempt, LeftOut leavingOut) {
    if (leavingOut.unknown.isEmpty) return;
    final kind = _chats[chatId]?.agentKind;
    final line = ChatItem(
      id: 'features:$chatId:$attempt',
      kind: ChatItemKind.notice,
      text: unknownFeaturesLine(
        [
          programNameOf(kind),
          if (kind != null) ?installedVersion?.call(kind),
        ].join(' '),
        leavingOut.unknown,
      ),
      truncated: false,
      running: false,
      queued: false,
      at: _now().toUtc(),
    );
    (_unknownFeatures[chatId] ??= {})[attempt] = line;
    if (!_liveLines.isClosed) _liveLines.add((chatId: chatId, line: line));
  }

  /// The lines of the features chat [chatId]'s role turns off that its
  /// agent's program doesn't have, one for each start since the server's
  /// own that went without them (S631).
  List<ChatItem> unknownFeatureLinesOf(int chatId) => [
    ...?_unknownFeatures[chatId]?.values,
  ];

  /// Presses the agent's stop key (S535; AgentProgram.stopKey), its chat's
  /// run of tries ended first (S244; [_stopEndsRun]).
  Future<void> interrupt(String agentId) async {
    final chatId = _agent(agentId).chatId;
    _stopEndsRun(chatId);
    await _hc(() => gateway.stopTurn(agentId, key: _stopKeyOf(chatId)));
  }

  /// Ends the agent's program and removes its terminal; its chat row stays.
  /// What waited for it is left Not sent, saying its agent was stopped
  /// (S766).
  Future<void> stop(String agentId) async {
    _agent(agentId);
    _stoppedFor[agentId] = 'its agent was stopped';
    try {
      await _hc(
        () => gateway.endTerminal(
          agentId,
          within: stopWait,
          leftovers: leftovers,
        ),
      );
    } on Object {
      _stoppedFor.remove(agentId);
      rethrow;
    }
  }

  /// The session [chatId]'s agent runs on now: the one it reports
  /// (`ruddr.session`, §9.1), else the one its launch resumed, as its
  /// command line names it (S314; LaunchRecipe.resumedIn), which keeps its
  /// id (§8.5) until the agent reports it, as Codex does only as its
  /// first turn begins. Null for no agent, and for one launched fresh
  /// before it reports its new session.
  String? sessionOf(int chatId) {
    final agent = agentOf(chatId);
    final terminal = agent == null ? null : gateway.terminals[agent.id];
    if (terminal == null) return null;
    return terminal.labels['ruddr.session'] ??
        LaunchRecipe.resumedIn(agent!.kind, terminal.argv);
  }

  /// When [chatId]'s agent's terminal started, as hc tells it, or null for
  /// no live agent.
  DateTime? startedAt(int chatId) {
    final agent = agentOf(chatId);
    final terminal = agent == null ? null : gateway.terminals[agent.id];
    if (terminal == null || terminal.createdMs <= 0) return null;
    return DateTime.fromMillisecondsSinceEpoch(terminal.createdMs, isUtc: true);
  }

  /// Whether [chatId]'s live agent runs under an older launch than the
  /// server's newest for its kind (§8.6, [LaunchRecipe.latestFor]): its
  /// terminal's version label says so, or, from before the label, its
  /// launch gave it no token. Or it's behind its home: what its home gives
  /// a launch now isn't what its own launch had (S189; [_homeMarkOf]), as
  /// Codex's permission hook added after it started. Or its paths aren't
  /// the server's now (S267; [launchPaths]): a restart on another port, or
  /// a CLI or hc found elsewhere, leaves its own naming what's gone. One
  /// from before its paths had no mark, and finds the CLI and hc by their
  /// names and the server by its port's file, as before.
  bool behind(int chatId) {
    final agent = _liveAgentOf(chatId);
    final terminal = agent == null ? null : gateway.terminals[agent.id];
    if (terminal == null) return false;
    final chat = _chats[chatId];
    final version = LaunchRecipe.versionOf(
      terminal.labels,
      hasToken: chat?.tokenHash != null,
    );
    final paths = terminal.labels[LaunchPaths.pathsLabel];
    return version <
            LaunchRecipe.latestFor(chat?.agentKind ?? AgentKind.unknown) ||
        terminal.labels[LaunchRecipe.homeLabel] !=
            _homeMarkOf(chat?.agentKind) ||
        (paths != null && paths != launchPaths.mark);
  }

  /// Whether a member of chat [chatId]'s team is away, or about to be: coming
  /// back from its own relaunch, its mark in, as its record has it (S169), or
  /// with a move onto a newer Claude Code or Codex that Update all now asked
  /// (S147). A coordinator moves once none is: members first (§8.6). What
  /// goes with a member's own next work holds its coordinator off nothing
  /// (S782), as that member may rest for days.
  bool membersAway(int chatId) => _chats.values.any(
    (chat) =>
        chat.coordinatorChatId == chatId &&
        ((rowOf(chat.id!)?.relaunching ?? false) ||
            switch (_moves.recordOf(chat.id!)?.openVersionMove) {
              final move? => move.now || move.phase == m.VersionPhase.launched,
              null => false,
            }),
  );

  /// The launch Ruddr has for chat [chatId]'s live agent now (S782), which
  /// nobody asked for, and which goes with its next work ([owe]): a fresh
  /// start its role gives it for the skills its session lacks (S125), which
  /// takes whatever else its launch would; its launch behind the server's
  /// ([behind], §8.6); its tab's latest moved ([offItsTab], S568); or its
  /// role's file leaving out other than it did ([leftOutChanged], S121).
  /// Null for none, and for a chat with no live agent, whose next launch is
  /// the latest.
  Future<m.OwedLaunch?> launchOwed(int chatId) async {
    if (_liveAgentOf(chatId) == null) return null;
    if (await _freshForItsSkills(chatId)) return m.OwedLaunch.fresh;
    if (behind(chatId)) return m.OwedLaunch.behind;
    if (offItsTab(chatId)) return m.OwedLaunch.latest;
    if (await leftOutChanged(chatId)) return m.OwedLaunch.leftOut;
    return null;
  }

  /// Keeps [launch] as what chat [chatId]'s record owes its agent
  /// ([launchOwed]): it goes once, ahead of its next work, the same session
  /// back with its model, effort and permission mode, or a new one for a
  /// fresh start, and the work goes in once it's in, as after a resume
  /// (§21). Returns whether its record took it, another than it kept.
  Future<bool> owe(int chatId, m.OwedLaunch? launch) async {
    final record = _moves.recordOf(chatId);
    if (record == null || record.choices.owes == launch) return false;
    // Its role's fresh start keeps no session to undo to, as before (S125).
    if (launch == m.OwedLaunch.fresh && _chats[chatId]?.freshFrom != null) {
      await _writeRow(
        chatId,
        (chat) => chat.copyWith(freshFrom: null, freshName: null),
        (t) => [t.freshFrom, t.freshName],
      );
    }
    return await _moves.ask(chatId, m.Owes(launch)) is m.Moved;
  }

  /// Whether chat [chatId]'s role starts its agent fresh for the skills its
  /// session lacks ([startsFresh], S125), rather than have it given them
  /// ahead of its work ([_owedAheadOf]): a summary alone, its skills the
  /// same, gives it its role again in the same session (S259). One that
  /// named no session yet is given them: it has none to leave.
  Future<bool> _freshForItsSkills(int chatId) async =>
      _skillsChanged(chatId) &&
      (_moves.recordOf(chatId)?.hasSession ?? false) &&
      await startsFresh(chatId) == StartsFresh.onSkillsChange;

  /// Writes [change] of [chatId]'s row, its [columns], none of them its
  /// state's, then keeps it.
  Future<void> _writeRow(
    int chatId,
    Chat Function(Chat chat) change,
    List<Column> Function(ChatTable t) columns,
  ) async {
    final chat = _chats[chatId];
    if (chat == null) return;
    await withSession(
      (db) => Chat.db.updateRow(db, change(chat), columns: columns),
    );
    if (_chats[chatId] case final now?) _chats[chatId] = change(now);
  }

  /// Start fresh (S101; agents.md, A chat's menu, Start fresh): [chatId]'s
  /// agent starts a new session in the same chat, its name, face, place,
  /// role, model and effort kept, from its role's instructions as its file
  /// holds them now, else as it last launched with them. A live agent
  /// ends at once, mid-turn too, nothing more typed; a paused or ended
  /// chat's starts from there (S156, Moving). One whose own work runs on,
  /// its background shells, starts fresh at its next rest once that ends,
  /// as its role's fresh start does (L445; compaction.md, *At rest*): it
  /// returns at once then, its agent as it runs, [AgentView.freshAtRest]
  /// saying so. Its session stays Claude's or Codex's, and the chat keeps
  /// it until its next Start fresh, for [undoFresh]. Once the new
  /// session's agent is in, its line shows, in its coordinator's chat too
  /// for a member, whose coordinator is owed a watch line ([freshOwedTo]).
  /// Its coordinator's, [by] an agent, of one with none running waits while
  /// Pause all stands (S696; [heldByAll]), returned not live. Returns the
  /// new agent.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have; `running` for one pausing, coming back, coming in or starting
  /// fresh already, or whose agent, launched fresh, has reported no session
  /// yet: a resumed one's is the session its launch resumed ([sessionOf]);
  /// `invalid` for one whose folder is gone (S831), or its agent's program
  /// (S864), its agent running on.
  Future<AgentView> startFresh(int chatId, {Asker by = Asker.you}) async {
    await _readBoth();
    final chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final state = _stateOf(chatId);
    await _checkTakes(
      chatId,
      m.StartFresh(by: by),
      kind: AgentErrorKind.running,
    );
    // Before its agent stops for one that couldn't start (S831).
    if (await _startGone(chat) case final gone?) throw gone.why;
    final live = _liveAgentOf(chatId);
    // An ended chat's is the session it ran last, as its newest transcript
    // has it, with what it ran on last (S48), as detach reads them, or its
    // row's, one that holds nothing (S770).
    final ended = live == null && state.endedAt != null;
    final empty = _moves.recordOf(chatId)?.holdsNothing ?? false;
    final left = live != null
        ? sessionOf(chatId)
        : ended && !empty
        ? await _newestSession(chatId) ?? chat.sessionId
        : chat.sessionId;
    _checkSessionFor(chatId);
    if (ended) await _keepChoices(chatId);
    // The session it goes back to on Undo: the one it leaves, or, where that
    // one holds nothing, what the Start fresh before it left, with the title
    // that one kept; empty for neither, whose Undo begins a new one (S770).
    final holds = left != null && await _sessionHolds(chat, left);
    final earlier = holds ? left : chat.freshFrom ?? '';
    final past = !holds && chat.freshFrom != null;
    await _writeRow(
      chatId,
      (chat) => chat.copyWith(
        freshFrom: earlier,
        freshName: past ? chat.freshName : null,
      ),
      (t) => [t.freshFrom, t.freshName],
    );
    _log(
      'starting chat $chatId fresh, '
      '${earlier.isEmpty ? 'with no session to keep' : 'its session $earlier kept'}',
    );
    final moved = await _move(
      chatId,
      m.StartFresh(by: by),
      kind: AgentErrorKind.running,
    );
    if (heldByAll(chatId)) {
      _log('chat $chatId waits to start fresh: Pause all stands');
      return _notLive(chat);
    }
    // Its agent's own work runs on: its record starts it fresh at its next
    // rest once that ends, as its role's (L445).
    if (moved.record.openMove?.kind != m.MoveKind.fresh &&
        moved.record.choices.fresh) {
      if (_liveAgentOf(chatId) case final live?) {
        _log('chat $chatId starts fresh at its rest, once its own work ends');
        return live.copyWith(freshAtRest: true);
      }
    }
    return _untilBack(chatId);
  }

  /// [chatId]'s agent started fresh as its role's `starts-fresh:` says
  /// (S125), by [startFresh]'s path, at its next rest, as its record has
  /// it (S156, Resting's fresh start), so a turn begun meanwhile, as on
  /// your message, is never cut off. Its line shows as any Start fresh's,
  /// but its coordinator is owed none, and it keeps no session for
  /// [undoFresh], so the earlier one never resumes. Returns whether it
  /// starts fresh now, at rest, once it's back, as before; not when its
  /// record holds it for its next rest, as when a turn began meanwhile, or
  /// a Claude task of its runs, whose end brings it back (S368;
  /// AgentProgram.commandsBringItBack), or a subagent of its is at work (S977).
  ///
  /// Throws what [startFresh] throws, its new agent's launch's failure
  /// among it.
  Future<bool> startFreshByRole(int chatId) async {
    final asked = await _askFresh(chatId, const m.StartFresh(byRole: true));
    if (asked is! m.Moved || asked.record.openMove?.kind != m.MoveKind.fresh) {
      return false;
    }
    _log('starting chat $chatId fresh at its rest, as its role says');
    try {
      await _untilBack(chatId);
    } on Object catch (error) {
      // hc's answer lost, it's on its way till its terminal is seen (S763).
      if (!_launchWaits(chatId)) rethrow;
      _log('chat $chatId\'s fresh start is on its way: $error');
    }
    return true;
  }

  /// Whether chat [chatId]'s move waits for the terminal of its launch,
  /// whose answer hc lost (S763).
  bool _launchWaits(int chatId) {
    final record = _moves.recordOf(chatId);
    final launch = switch (record?.openMove) {
      final move? => record!.launchOf(move.attempt),
      null => null,
    };
    return launch?.phase == m.LaunchPhase.lost && !launch!.over;
  }

  /// [chatId]'s agent started fresh for a run of its routine (S705;
  /// routines.md, *A run*), by its role's own path ([startFreshByRole]):
  /// its line in the thread, and no session kept for [undoFresh]. Returns
  /// whether its record takes it, waiting for no launch: one hc refuses
  /// stays owed, and its next resume starts it fresh. Not when its agent is
  /// at work, something waits for it, or a command it left running goes on
  /// ([m.AgentRecord.restsForLaunch]): nothing is owed then, and nothing
  /// changes.
  ///
  /// Throws [AgentException] as [startFreshByRole] does before its launch.
  Future<bool> startFreshForRoutine(int chatId) async {
    const move = m.StartFresh.forRoutine();
    if (refusalOf(chatId, move) != null) return false;
    if (await _askFresh(chatId, move) is! m.Moved) return false;
    _log('starting chat $chatId fresh at its rest, for its routine\'s run');
    return true;
  }

  /// Asks chat [chatId]'s record for [move], a Start fresh that isn't
  /// yours. It keeps no session to go back to: that's how it's told from
  /// yours, across a restart too ([_freshNow]).
  Future<m.Asked> _askFresh(int chatId, m.StartFresh move) async {
    await _readBoth();
    if (!_chats.containsKey(chatId)) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    _checkSessionFor(chatId);
    await _writeRow(
      chatId,
      (chat) => chat.copyWith(freshFrom: null, freshName: null),
      (t) => [t.freshFrom, t.freshName],
    );
    return _moves.ask(chatId, move);
  }

  /// Refuses a Start fresh of [chatId] while its live agent runs on no
  /// session it reported or its launch resumed ([sessionOf]), as one
  /// launched fresh before it reports its own (S101, S314): it starts
  /// fresh once it has.
  void _checkSessionFor(int chatId) {
    if (_liveAgentOf(chatId) != null && sessionOf(chatId) == null) {
      throw refusal(
        AgentErrorKind.running,
        'chat $chatId\'s agent has reported no session yet: start it '
        'fresh once it has',
        says: 'Its agent is still starting. Start it fresh once it\'s ready.',
      );
    }
  }

  /// Undo of [chatId]'s latest Start fresh (S101; agents.md, Start fresh,
  /// while its toast shows): its fresh agent ends, as [startFresh] ends
  /// one, and the session it left resumes, as Resume resumes it, on the
  /// chat's model and effort; the fresh session's transcript and its line
  /// leave the chat, and so does the name it kept of its title
  /// (`Chat.freshName`). One started fresh again with nothing said between
  /// goes back past both, each line gone, and one that left nothing to go
  /// back to begins a new session (S770). Returns the agent that came back.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have; `invalid` for one with no Start fresh to undo, as after its
  /// Undo or a restart of the chat's own; `running` for one pausing,
  /// coming back, coming in or starting fresh already. Its fresh agent
  /// needn't have named its own session (S314): the one Undo resumes is
  /// the one Start fresh kept.
  Future<AgentView> undoFresh(int chatId) async {
    await _readBoth();
    final chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final state = _stateOf(chatId);
    final earlier = chat.freshFrom;
    if (earlier == null) {
      throw refusal(
        AgentErrorKind.invalid,
        'chat $chatId has no Start fresh to undo',
        says: 'There is nothing to undo here any more.',
      );
    }
    final anew = earlier.isEmpty;
    final move = m.UndoFresh(anew: anew);
    await _checkTakes(chatId, move, kind: AgentErrorKind.running);
    // The record of each Start fresh since the session it goes back to,
    // once its agent came in: one hc refused has none.
    final undone = [
      if (!state.freshing)
        ...?_freshes[chatId]?.reversed.takeWhile(
          (it) => it.fromSession == earlier,
        ),
    ];
    final live = _liveAgentOf(chatId);
    final freshSession = live == null ? chat.sessionId : sessionOf(chatId);
    // The title it goes back to, under its own name until that goes, so its
    // row never shows the fresh session's between them.
    if (chat.freshName case final title?) titleBack?.call(chatId, title);
    // One Undo per Start fresh: the session it resumes is the chat's from
    // here.
    await _writeRow(
      chatId,
      (chat) => chat.copyWith(
        freshFrom: null,
        sessionId: anew ? null : earlier,
        // Its title names it again, unless you renamed it since (L553).
        name: chat.name == chat.freshName ? null : chat.name,
        freshName: null,
      ),
      (t) => [t.freshFrom, t.sessionId, t.name, t.freshName],
    );
    _log(
      'undoing chat $chatId\'s Start fresh: '
      '${anew ? 'it left no session' : 'resuming $earlier'}',
    );
    for (final fresh in undone) {
      await _forgetFresh(chatId, fresh);
    }
    await _move(chatId, move, kind: AgentErrorKind.running);
    // Its agent ends first, its terminal gone, so nothing tells of its
    // session again once its transcript goes.
    await _moves.until(
      chatId,
      (record) => record.openMove?.step != m.MoveStep.stopping,
    );
    if (freshSession != null && freshSession != earlier) {
      try {
        await forgetTranscript?.call(chatId, freshSession);
      } on Object catch (error) {
        _log('could not forget chat $chatId\'s fresh session: $error');
      }
    }
    return _untilBack(chatId);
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

  /// [chat]'s role as its file holds it now, its project's own when it has
  /// one, else yours, as its launch reads it: for its units' lane and
  /// reviewer (agents-cli/p1 2) and `ruddr agent ls`. Null for no role, or
  /// a server that keeps none. Throws as Roles.read does.
  Future<RoleFile?> roleFileOf(Chat chat) =>
      _roleFileOf(chat.role, chat.projectId);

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

  /// What a launch of [kind] in [role] leaves out (S121, S124, S386;
  /// LeftOut), and the settings its launch passes merged with it, as their
  /// file holds them now (AgentProgram.leftOutSettingsIn): Claude's hooks'
  /// settings when it leaves out skills or tools, Antigravity's own, yours,
  /// when it leaves out tools, a missing file of yours reading as none;
  /// null otherwise, as for Codex and Grok, whose command lines and
  /// environment take what they leave out. When the file can't be read,
  /// logged unless [quiet], that launch leaves out its connectors alone,
  /// and that is what it gives, so its chat's hash says what the launch
  /// did and a launch once the file reads again takes the rest
  /// (leftOutChanged). The features its installed program doesn't have are
  /// known in it ([LeftOut.unknown]; S631), but for a [quiet] one, which
  /// launches nothing: they change no hash. Those Ruddr turns off itself
  /// are in it too, as many as that program has ([LeftOut.byRuddr]; L661).
  Future<_Leaving> _leavingOut(
    AgentKind kind,
    AgentRole? role, {
    bool quiet = false,
  }) async {
    final program = programOf(kind);
    final named = LeftOut.of(role, kind).withRuddrs(
      program?.features?.byRuddr(
            acrossLogins: subscriptions?.hadBesidesMain(kind) ?? false,
          ) ??
          const [],
    );
    final leftOut = quiet ? named : await features?.known(kind, named) ?? named;
    final file = program?.leftOutSettingsIn(hooksDirectory, homes[kind]);
    if (file == null || !program!.leftOutChangesSettings(leftOut)) {
      return (leftOut: leftOut, settings: null);
    }
    try {
      return (
        leftOut: leftOut,
        settings: (jsonDecode(await File(file.path).readAsString()) as Map)
            .cast<String, Object?>(),
      );
    } on Object catch (error) {
      if (error is PathNotFoundException && file.optional) {
        return (leftOut: leftOut, settings: const <String, Object?>{});
      }
      if (!quiet) {
        // Never its text: a file of yours that isn't JSON is told by why
        // alone, its source left out (S386).
        final why = switch (error) {
          FormatException(:final message) => 'it isn\'t JSON: $message',
          _ => '$error',
        };
        _log(
          'could not read ${file.path}, so the launch leaves out the '
          'connectors alone: $why',
        );
      }
      return (
        leftOut: LeftOut(connectors: leftOut.connectors),
        settings: null,
      );
    }
  }

  /// Whether [chatId]'s live agent launched leaving out other than a launch
  /// would now (S121, S124, S386, §8.6): a change to what its role's keys
  /// leave out on its agent since, Claude's `skills-off`, `tools-off` and
  /// `connectors`, Codex's `skills-off`, `connectors` and `features-off`,
  /// Grok's `tools-off` and `connectors`, Antigravity's `tools-off`, which
  /// its chat's hash of what it left out tells from one to the body
  /// alone, and from one to the skills' text a Codex session is given
  /// (S45); or the settings its launch merges readable again after a
  /// launch that couldn't merge them, Claude's hooks' or Antigravity's
  /// own. Never for a chat in no role, or a role whose file can't be read;
  /// nor while those settings still can't be, which a relaunch wouldn't
  /// mend.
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

  /// Records [chatId]'s Start fresh, its agent in, and tells its watchers
  /// of it (S101), its line in its own chat alone: its coordinator's shows
  /// the call that started it, if any (S178). One its role started (S125),
  /// or its routine (S705), which kept no session to go back to, is kept
  /// told as it's recorded: its coordinator, whose team's role says so, is
  /// owed no line of it, after a restart too. A failed write is logged, and
  /// no line shows.
  Future<void> _freshNow(int chatId) async {
    final chat = _chats[chatId];
    if (chat == null) return;
    final byRole = chat.freshFrom == null;
    final at = _now().toUtc();
    final ChatFresh fresh;
    try {
      fresh = await withSession(
        (db) => NumberedRows.insertRow(
          db,
          ChatFresh(
            chatId: chatId,
            at: at,
            fromSession: chat.freshFrom,
            toldAt: byRole ? at : null,
          ),
          numbered: (row, id) => row.copyWith(id: id),
        ),
      );
    } on Object catch (error) {
      _log('could not record chat $chatId\'s Start fresh: $error');
      return;
    }
    (_freshes[chatId] ??= []).add(fresh);
    if (_liveLines.isClosed) return;
    _liveLines.add((chatId: chatId, line: _freshLine(fresh)));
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
    _linesGone.add((chatId: chatId, id: _freshLine(fresh).id));
  }

  /// [fresh]'s line, in its own chat alone (S178): a member's coordinator
  /// shows the `ruddr agent fresh` call that started it, if any, as its
  /// team line (ChatItemKind.freshAgent), which a new session there never
  /// had.
  ChatItem _freshLine(ChatFresh fresh) => ChatItem(
    id: 'fresh:${fresh.id}',
    kind: ChatItemKind.startedFresh,
    truncated: false,
    running: false,
    queued: false,
    at: fresh.at,
  );

  /// The lines of the Start freshes of [chatId]'s agent (S101; S178),
  /// oldest first.
  List<ChatItem> freshLinesOf(int chatId) => [
    for (final fresh in _freshes[chatId] ?? const <ChatFresh>[])
      _freshLine(fresh),
  ];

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

  // A chat's moves to another agent (S650; other-agents.md, *A chat moves
  // to another agent*; handover/p1 A and p2 A).

  /// Another agent for chat [chatId] (S650): [next] waits with the chat's
  /// record, on every device and across a restart, and starts nothing
  /// until a message moves the chat, yours in it or a thread, a note, an
  /// answer, or another agent's mail ([m.PickAgent]). What it leaves
  /// unsaid is the server's choice, which the row names ([nextAgentOf];
  /// the coordinator's answer): an agent the chat had comes back on what
  /// it kept, its model, effort and subscription; one it never had starts
  /// on what a new chat of it starts on, its role's model and effort or
  /// else its own default, and on the subscription with room, whose week
  /// resets first (limits/p2 A), chosen again as it moves. Named, each is
  /// what you picked, going back included. The chat's own agent takes the
  /// one waiting back. [by] picked it: you, or its coordinator's agent.
  ///
  /// Picked while the chat is on its way to another agent, whose first
  /// message isn't in, it's where the chat goes instead (S746; other-agents.md,
  /// *It moves with your next message*): that one ends, what waits goes on
  /// waiting, and [next] takes the chat from the agent it was leaving, once
  /// checked as a message's move is ([_checkMoveTo]), so one refused leaves
  /// the move as it was. The agent it was leaving, picked again, has its
  /// chat back as it ran, on the model you name for it once it's back.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have, or a subscription its agent has none of by that name; `invalid`
  /// for an agent Ruddr runs none of, a model or an effort its lists don't
  /// have, a role neither its project nor you have, a subscription for an
  /// agent that takes none, or one with no week left; for its coordinator's
  /// pick against your pin ([_keepYourPin]), which names one of your plans;
  /// and, picked while a move goes on, one that can't take the chat now.
  Future<void> pickAgent(
    int chatId,
    NextAgent next, {
    Asker by = Asker.you,
  }) => _agentPicks.run(chatId, () => _pickAgent(chatId, next, by: by));

  /// Each chat's picks of another agent, one after another: the newest
  /// stands, however long the checks of the one before it take (S746).
  final _agentPicks = KeyedSerial<int>('agent picks');

  Future<void> _pickAgent(
    int chatId,
    NextAgent next, {
    required Asker by,
  }) async {
    await _readBoth();
    final chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final coming = _moves.recordOf(chatId)?.stillMoving;
    final back = coming != null && next.agentKind == coming.left;
    final m.NextChoice? choice;
    if (coming == null && next.agentKind == chat.agentKind) {
      choice = null;
    } else if (coming?.next case final on?
        when on.kind == next.agentKind &&
            !_namesRunsOn(next) &&
            next.subscription == null &&
            _given(next.role?.trim()) == on.role) {
      // The one on its way, as it is.
      choice = on;
    } else {
      choice = await _nextChoice(chat, next, by: by, back: back);
      if (coming != null && !back) await _checkMoveTo(chat, choice);
    }
    if (choice == null && _moves.recordOf(chatId)?.choices.next == null) {
      return;
    }
    if (by == Asker.agent && next.agentKind != chat.agentKind) {
      _keepYourPin(chatId, _coordinatorBy);
    }
    final asked = await _moves.ask(chatId, m.PickAgent(choice, by: by));
    if (asked case m.Refused(
      :final reason,
      :final says,
      kind: m.Refusal.refused,
    )) {
      throw refusal(
        AgentErrorKind.running,
        'chat $chatId: $reason',
        says: says,
      );
    }
    _pickedAnew.add(chatId);
    _log(
      choice == null
          ? 'chat $chatId stays with ${chat.agentKind.name}: the agent '
                'picked for it is taken back'
          : back
          ? 'chat $chatId goes back to ${choice.kind.name}, picked again '
                'before ${coming.next?.kind.name} was in'
          : coming != null
          ? 'chat $chatId moves to ${choice.kind.name}, picked before '
                '${coming.next?.kind.name} was in'
          : 'chat $chatId moves to ${choice.kind.name} with its next '
                'message',
    );
    if (back && _namesRunsOn(next)) unawaited(_runsOnOnceBack(chatId, choice!));
    if (_chats[chatId] case final now?) _announce(now);
    // What was said, written as another agent is picked (S656), so the
    // message that moves the chat only tops it up with what came since.
    if (choice != null) untilReadsOver(_saidNow(chatId));
  }

  /// Whether [next] names what its agent runs on, its model, its effort or
  /// both.
  static bool _namesRunsOn(NextAgent next) =>
      next.runsOn != null || next.model != null || next.effort != null;

  /// Picks the model and effort of [choice], which you named for the agent
  /// chat [chatId]'s move was leaving, once that move is called off (S746),
  /// as on its card ([pick]): it comes back as it ran.
  Future<void> _runsOnOnceBack(int chatId, m.NextChoice choice) async {
    final record = await _moves.until(
      chatId,
      (record) => record.stillMoving == null,
    );
    final model = choice.model;
    if (record?.kind != choice.kind || model == null || _closed) return;
    try {
      await _puttingBack[chatId];
      await pick(
        chatId,
        model: model,
        effort: choice.effort ?? noEffort,
        by: choice.by,
      );
    } on Object catch (error) {
      _log('chat $chatId stays on what it ran on: $error');
    }
  }

  /// The chats whose next agent was picked since a move to it was last
  /// refused ([_refusedNow]).
  final _pickedAnew = <int>{};

  /// Records that chat [chatId]'s transcript of [session], which a move
  /// back to its agent launches again, goes on from where its whole lines
  /// end now, before that agent writes ([transcriptGoesOn]; S656): the
  /// chat shows what it writes from there after what the other agents
  /// wrote. Nothing for a session the chat has no transcript of; one that
  /// can't be recorded is logged, and the launch goes on.
  Future<void> _goesOn(int chatId, String session) async {
    final goesOn = transcriptGoesOn;
    if (goesOn == null) return;
    try {
      final rows =
          await chatTranscripts?.call(chatId) ?? const <ChatTranscript>[];
      final row = rows.where((row) => row.sessionId == session).lastOrNull;
      final from = row == null ? null : await FileTail.wholeToOf(row.path);
      if (from == null) return;
      await goesOn(chatId, session, from: from, at: _now().toUtc());
    } on ReadsOver {
      // Its launch is the next start's, which finds where it ends then.
      rethrow;
    } on Object catch (error) {
      _log(
        'could not record where chat $chatId\'s session $session goes on: '
        '$error',
      );
    }
  }

  /// Chat [chatId]'s file of what was said, brought up to now ([said]);
  /// null without it, or for one that couldn't be written, which is
  /// logged.
  Future<SaidMark?> _saidNow(int chatId) => readToSettle(
    () async => await said?.call(chatId),
    failed: (error) {
      _log('could not write what was said in chat $chatId: $error');
      return null;
    },
  );

  /// [next], picked for [chat], as its record keeps it (S650; the
  /// coordinator's answer): each of its choices checked, and each it
  /// leaves unsaid the server's, as [pickAgent] says. With [back], it's the
  /// agent a move under way was leaving (S746), which may not have left yet.
  Future<m.NextChoice> _nextChoice(
    Chat chat,
    NextAgent next, {
    required Asker by,
    bool back = false,
  }) async {
    final kind = next.agentKind;
    if (kind == AgentKind.unknown || programOf(kind) == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'Ruddr runs no ${kind.name}',
      );
    }
    // What it kept when the chat had it, the last time it left; what it
    // runs on, for one that hasn't yet.
    final _Kept? kept = back && chat.agentKind == kind
        ? (
            model: chat.model,
            effort: chat.effort,
            subscription: chat.subscriptionId,
            session: chat.sessionId,
          )
        : switch (_keptOf(chat.id!, kind)) {
            final left? => (
              model: left.fromModel,
              effort: left.fromEffort,
              subscription: left.fromSubscriptionId,
              session: left.fromSession,
            ),
            null => null,
          };
    final role = _given(next.role?.trim());
    RoleFile? file;
    if (role != null) {
      if (roles == null) {
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: 'this server keeps no roles',
        );
      }
      // Its project's own, else yours: refused when neither has it.
      file = await _roleFileOf(role, chat.projectId);
    }
    final (:model, :effort) = await _pickFor(kind, next, kept, file);
    int? subscription;
    var chosen = false;
    if (next.subscription case final name?) {
      if (!LaunchRecipe.takesCredential(kind)) {
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: '${programNameOf(kind)} takes no subscription',
        );
      }
      subscription = _subscriptionNamed(kind, name);
      await _refuseNoWeek(kind, subscription);
    } else if (!LaunchRecipe.takesCredential(kind)) {
      subscription = null;
    } else if (kept != null) {
      subscription = kept.subscription;
    } else {
      subscription = await startsOn(
        kind,
        model: _ownWeekOf(kind, model),
      );
      chosen = true;
    }
    return m.NextChoice(
      kind,
      model: model,
      effort: effort,
      role: role,
      subscription: subscription,
      chosen: chosen,
      back: kept?.session != null,
      by: by,
    );
  }

  /// The model, by its id, and the effort [next] names for [kind], what it
  /// leaves out filled in (S650; the coordinator's answers; A526): both left
  /// out, what [kind] [kept] when the chat had it, else what the role of
  /// [file] names for it; one, that one's or its own default's beside it
  /// ([ModelLists.filledIn]). Null for what none of them says, which its
  /// launch leaves out as a new chat's does, for its agent's own.
  ///
  /// Throws [AgentException] `invalid`, naming the lists, for a model or an
  /// effort they don't have ([checkRunsOn]).
  Future<({String? model, String? effort})> _pickFor(
    AgentKind kind,
    NextAgent next,
    _Kept? kept,
    RoleFile? file,
  ) async {
    final names = _namesRunsOn(next);
    if (names) await models?.settled(kind);
    final (model: named, effort: at) = switch (next.runsOn) {
      // An app from before A526 sends a model whose effort it doesn't know
      // with none, as one that takes none.
      RunsOn(:final model, effort: noEffort)
          when models?.takesNoEffort(kind, _modelName(kind, model)) != true =>
        (model: model, effort: null),
      RunsOn(:final model, :final effort) => (model: model, effort: effort),
      null => (model: _given(next.model), effort: next.effort),
    };
    final unsaid = switch ((kept, file?.role)) {
      ((model: final model?, :final effort, subscription: _, session: _), _) =>
        (model: model, effort: effort),
      // A new chat in its role starts on the role's (S98).
      (_, final role?) when role.agent == kind => (
        model: role.model,
        effort: role.effort,
      ),
      _ => (model: null, effort: null),
    };
    final (:model, :effort) = switch (models) {
      // Going back with nothing named, it comes back as it ran: an effort
      // nobody knew then stays its own.
      _ when !names && kept?.model != null => unsaid,
      final models? => models.filledIn(
        kind,
        model: named,
        effort: at,
        unsaid: unsaid,
      ),
      null => (
        model: named ?? unsaid.model,
        effort: at ?? unsaid.effort,
      ),
    };
    // Checked where you named any: what it kept, and its role's, is asked
    // as the chat moves ([_checkHandover]).
    final id = names
        ? await checkRunsOn(kind, model: model, effort: effort)
        : null;
    return (
      model:
          id ??
          (model == null ? null : await models?.idOf(kind, model) ?? model),
      effort: effort,
    );
  }

  /// The id of [kind]'s subscription [name], as Machine lists it, Main's
  /// null.
  ///
  /// Throws [AgentException] `notFound` for none so named, naming those
  /// there are.
  int? _subscriptionNamed(AgentKind kind, String name) {
    if (name == Subscriptions.main) return null;
    final others = subscriptions?.of(kind) ?? const <AgentSubscription>[];
    final named = others.where((each) => each.name == name);
    if (named.isEmpty) {
      final names = [Subscriptions.main, for (final o in others) o.name];
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no subscription $name: there are ${names.join(', ')}',
      );
    }
    return named.first.id;
  }

  /// What [kind] kept as it left chat [chatId] the last time (S650): the
  /// record of that move; null for an agent the chat never had, and for
  /// the one it began with, which hasn't left it.
  ChatHandover? _keptOf(int chatId, AgentKind kind) =>
      (_handovers[chatId] ?? const <ChatHandover>[])
          .where((each) => each.from == kind && each.failure == null)
          .lastOrNull;

  /// The agent picked to take chat [chatId] over that waits (S650;
  /// ChatListRow.nextAgent), with every choice filled in, the server's
  /// where it was left out: its model by its name in its agent's list, or
  /// its own default; null with none waiting.
  NextAgent? nextAgentOf(int chatId) {
    final next = _moves.recordOf(chatId)?.choices.next;
    if (next == null) return null;
    final kind = next.kind;
    final (:model, :id, :effort) = _startsOnOf(next);
    final both = model != null && effort != null;
    return NextAgent(
      agentKind: kind,
      runsOn: both ? RunsOn(model: model, effort: effort, id: id) : null,
      model: both ? null : model,
      modelId: both ? null : id,
      effort: both ? null : effort,
      role: next.role,
      subscription: takesSubscriptions(kind)
          ? _subscriptionName(kind, next.subscription)
          : null,
    );
  }

  /// Whether chat [chatId] moves to another agent now (S650; A525): from the
  /// message that moves it until the next one is in ([ChatListRow]'s
  /// `handsOver`).
  bool handsOverOf(int chatId) => switch (_moves.recordOf(chatId)) {
    final record? =>
      record.handsOver || record.openMove?.kind == m.MoveKind.handover,
    null => false,
  };

  /// What [next] starts on as far as it's known: what it names, its model
  /// by its name in its agent's list and by its id; with no model named, its
  /// agent's own default's, and its effort where [next] names none either.
  /// Null for what its agent alone knows (A526).
  ({String? model, String? id, String? effort}) _startsOnOf(m.NextChoice next) {
    if (next.model case final model?) {
      return (
        model: _modelName(next.kind, model),
        id: _modelId(next.kind, model),
        effort: next.effort,
      );
    }
    final own = models?.startsOnOf(next.kind);
    return (
      model: own?.model,
      id: own?.id,
      effort: next.effort ?? own?.effort,
    );
  }

  /// Whether what comes to chat [chatId] now moves it to the agent picked
  /// for it (S650; the coordinator's ruling): asked once, as it comes, in
  /// this one place, of that agent as [_checkHandover] reads it, before
  /// the agent it would leave stops. With none picked it moves nothing,
  /// refused nothing; once a move waits, what comes is held for it, asked
  /// nothing more, and a move that fails later is its no ([m.HandoverFailed]).
  /// A no, or an error while asking, such as a list that can't be read, is
  /// [refused], saying why, logged, and the pick stands: what came goes as
  /// with none picked, but your message, which goes back to its box
  /// (other-agents.md, *A move that fails*).
  Future<({bool moves, AgentException? refused})> _moveAsked(
    int chatId,
  ) async {
    final record = _moves.recordOf(chatId);
    final next = record?.choices.next;
    if (next == null) return (moves: false, refused: null);
    if (record!.handsOver) return (moves: true, refused: null);
    final asked = (chatId, next);
    final refused = await (_checkingMove[asked] ??= _refusalOf(chatId)
        .whenComplete(() {
          _checkingMove.remove(asked)?.ignore();
        }));
    return (moves: refused == null, refused: refused);
  }

  /// Each chat's check of the agent picked for it under way: what comes
  /// meanwhile shares its answer, and so keeps its place behind what asked
  /// it first (S738), as reading a login takes a second or so.
  final _checkingMove = <(int, m.NextChoice), Future<AgentException?>>{};

  /// Why the agent picked for chat [chatId] can't take it now, as
  /// [_checkHandover] says; null when it can.
  Future<AgentException?> _refusalOf(int chatId) async {
    AgentException refused;
    try {
      await _checkHandover(chatId);
      return null;
    } on AgentException catch (error) {
      refused = error;
    } on Object catch (error) {
      refused = refusal(
        AgentErrorKind.failed,
        'the agent picked couldn\'t be asked: $error',
        says:
            'Ruddr couldn\'t check whether the agent you picked can take this chat. Try again.',
      );
    }
    _log('chat $chatId stays with its agent: ${refused.message}');
    await _refusedNow(chatId, refused.message);
    return refused;
  }

  /// Chat [chatId]'s move to the agent picked for it was refused, saying
  /// [why], before the one it would leave stopped (S738): its coordinator,
  /// for a member, is owed a line of it, once for each pick and reason,
  /// though each message that comes while the pick stands asks again.
  Future<void> _refusedNow(int chatId, String why) async {
    final chat = _chats[chatId];
    final next = _moves.recordOf(chatId)?.choices.next;
    final coordinator = chat?.coordinatorChatId;
    if (chat == null || next == null || coordinator == null) return;
    final anew = _pickedAnew.remove(chatId);
    final told = switch (_handovers[chatId]?.lastOrNull) {
      ChatHandover(refused: true, :final to, :final failure) =>
        to == next.kind && failure == why,
      _ => false,
    };
    if (told && !anew) return;
    try {
      final kept = await withSession(
        (db) => ChatHandover.db.insertRow(
          db,
          ChatHandover(
            chatId: chatId,
            at: _now().toUtc(),
            from: chat.agentKind,
            to: next.kind,
            model: '',
            effort: '',
            failure: why,
            refused: true,
          ),
        ),
      );
      (_handovers[chatId] ??= []).add(kept);
      _handoverOwed.add(coordinator);
    } on Object catch (error) {
      _log('could not record that chat $chatId\'s move was refused: $error');
    }
  }

  /// Refuses chat [chatId]'s message, or note, that would move it to the
  /// agent picked for it (S650; the coordinator's answer on item 8), with
  /// the agent it would leave untouched: that agent isn't installed now,
  /// as its version read says, or its lists no longer have the model and
  /// effort picked, the role it was picked in is neither its project's nor
  /// yours now, the subscription it would run on has no week left, or it
  /// isn't signed in there (S738). One that only hc's launch could tell
  /// fails as it moves ([_handoverFailedNow]). Nothing for none picked.
  Future<void> _checkHandover(int chatId) async {
    final next = _moves.recordOf(chatId)?.choices.next;
    final chat = _chats[chatId];
    if (next != null && chat != null) await _checkMoveTo(chat, next);
  }

  /// Refuses [chat]'s move to [next], as [_checkHandover] says: asked as a
  /// message would move it, and as you pick [next] while it's on its way to
  /// another (S746).
  Future<void> _checkMoveTo(Chat chat, m.NextChoice next) async {
    if (installedVersion case final installed?
        when installed(next.kind) == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: '${programNameOf(next.kind)} isn\'t installed here',
      );
    }
    if (next.model != null || next.effort != null) {
      await checkRunsOn(next.kind, model: next.model, effort: next.effort);
    }
    if (next.role case final role?) await _roleFileOf(role, chat.projectId);
    // On the subscription you picked, of several, by its name; on the
    // server's choice, or for an agent that has one login, by the agent's.
    // One with only its five hours out moves, and waits for them there as a
    // new chat does.
    final several =
        LaunchRecipe.takesCredential(next.kind) &&
        (subscriptions?.of(next.kind).isNotEmpty ?? false);
    await _refuseNoWeek(
      next.kind,
      next.subscription,
      any: next.chosen || !several,
    );
    await _refuseSignedOut(next.kind, await _subscriptionFor(next));
  }

  /// The subscription a move to [next] runs on now: the one picked, or the
  /// server's choice, chosen again as it moves; null for Main, and for an
  /// agent that takes none.
  Future<int?> _subscriptionFor(m.NextChoice next) async =>
      !LaunchRecipe.takesCredential(next.kind)
      ? null
      : next.chosen
      ? await startsOn(
          next.kind,
          model: _ownWeekOf(next.kind, next.model),
        )
      : next.subscription;

  /// How long a move waits for the read of its next agent's login, which
  /// takes its program a second or so: with no answer by then, it moves,
  /// and one that isn't signed in fails as it ends ([_handoverFailedNow]).
  static const _loginWithin = Duration(seconds: 10);

  /// Refuses a move to [kind] on its subscription [id], Main's for null,
  /// when its program reads that login as out (S738; [loginStatus]). One it
  /// can't read refuses nothing, logged.
  Future<void> _refuseSignedOut(AgentKind kind, int? id) async {
    final read = loginStatus;
    if (read == null || programOf(kind)?.account?.loginFlags == null) return;
    final login = id == null
        ? (file: null, token: null)
        : subscriptions?.loginOf(kind, id);
    if (login == null) return;
    final LoginStatus? status;
    try {
      status = await read(
        kind,
        file: login.file,
        token: login.token,
      ).timeout(_loginWithin);
    } on Object catch (error) {
      _log('${programNameOf(kind)}\'s login couldn\'t be read: $error');
      return;
    }
    if (status?.loggedIn ?? true) return;
    throw AgentException(
      kind: AgentErrorKind.invalid,
      message:
          '${programNameOf(kind)} isn\'t signed in '
          '${id == null ? 'here' : 'on ${_subscriptionName(kind, id)}'}',
    );
  }

  /// Refuses subscription [id] of [kind]'s, Main's for null, or, for
  /// [any], every one it has, when its room as its agent's windows read it,
  /// read first where none are known yet, says no week is left (S221):
  /// refused naming the window that ran out, as its card names it, its week,
  /// else the one of no kind of its own its account names, as Grok's month
  /// (S414, S421; Room.weekOutWindow), and when it comes back, for [any] the
  /// first of them, by the agent's name (S738).
  Future<void> _refuseNoWeek(
    AgentKind kind,
    int? id, {
    bool any = false,
  }) async {
    final room = _roomOf(kind);
    if (room == null) return;
    final on = room.keptOf(id);
    final rooms = [
      for (final each in await room.rooms())
        if (any || each.id == on) each,
    ];
    if (rooms.isEmpty || rooms.any((each) => each.weekOutWindow == null)) {
      return;
    }
    final first = rooms.reduce(
      (a, b) =>
          switch ((a.weekBack, b.weekBack)) {
            (final a?, final b?) => b.isBefore(a),
            (null, _?) => true,
            _ => false,
          }
          ? b
          : a,
    );
    final name = any
        ? programOf(kind)?.name ?? kind.name
        : _subscriptionName(kind, id);
    final without = '$name has no ${first.weekOutWindow!.name} left';
    final back = first.weekBack;
    throw refusal(
      AgentErrorKind.invalid,
      back == null
          ? without
          : '$without until '
                '${timeInWords(back.toLocal(), now: _now().toLocal())}',
      says: back == null ? '$without.' : '$without until {at}.',
      at: back,
    );
  }

  /// Chat [chatId]'s row on the agent [launch] moves it to (S650), as that
  /// agent's launch begins, what the agent it leaves ran kept in the
  /// move's record, written with it in one transaction: its session, its
  /// model, effort and permission mode, its subscription, and where what
  /// was said ended for it. The row takes that agent's session when the
  /// chat had it, else none, which its launch starts anew; its role; and
  /// the subscription picked, or the server's choice now. A pin and a
  /// subscription's pick were the agent's it leaves, and go with it, as
  /// Start fresh's Undo does. The record keeps each column it writes over,
  /// for a move that fails to put back ([_handoverFailedNow]). Its
  /// transcripts that name no agent are named first, the first agent's it
  /// had, from before any move ([nameWriter]). A replay of the launch
  /// finds it moved, and writes nothing. False, the launch not run, when
  /// it couldn't be written.
  Future<bool> _switchTo(int chatId, m.Launch launch) async {
    final next = launch.next!;
    final chat = _chats[chatId];
    if (chat == null) return false;
    if (chat.agentKind == next.kind) return true;
    final kept = _keptOf(chatId, next.kind);
    final subscription = await _subscriptionFor(next);
    final saidTo = (await _saidNow(chatId))?.lines;
    final ended = await _endedAsItMoves(chatId);
    // One that holds nothing is none to go back to (S770): that agent
    // begins anew there.
    final session = chat.sessionId;
    final left =
        session == null ||
            (programOf(chat.agentKind)?.picksSession ?? false) ||
            await _sessionHolds(chat, session)
        ? session
        : null;
    final at = _now().toUtc();
    final on = _startsOnOf(next);
    final record = ChatHandover(
      chatId: chatId,
      at: at,
      from: chat.agentKind,
      to: next.kind,
      model: on.model ?? '',
      effort: on.effort ?? '',
      by: next.by == Asker.agent ? _coordinatorBy : null,
      fromSession: left,
      fromModel: chat.model,
      fromEffort: chat.effort,
      fromPermissionMode: chat.permissionMode,
      fromSubscriptionId: chat.subscriptionId,
      fromLaunchKept: chat.launchKept,
      fromRole: chat.role,
      fromRoleBody: chat.roleBody,
      fromPinnedAt: chat.pinnedAt,
      fromPinnedBy: chat.pinnedBy,
      fromSubscriptionPickedAt: chat.subscriptionPickedAt,
      fromFreshFrom: chat.freshFrom,
      fromSkillsHash: chat.skillsHash,
      fromLeftOutHash: chat.leftOutHash,
      saidTo: saidTo,
      ended: ended.commands.isEmpty ? null : ended.commands,
      endedAt: ended.commands.isEmpty ? null : ended.before,
    );
    final moved = chat.copyWith(
      agentKind: next.kind,
      sessionId: kept?.fromSession,
      model: next.model,
      effort: next.effort,
      permissionMode: kept?.fromPermissionMode,
      // What it runs on is its launch's: named, or its own default.
      launchKept: true,
      subscriptionId: subscription,
      pinnedAt: null,
      pinnedBy: null,
      subscriptionPickedAt: null,
      role: next.role,
      roleBody: null,
      freshFrom: null,
      skillsHash: null,
      leftOutHash: null,
    );
    final ChatHandover inserted;
    try {
      await nameWriter?.call(
        chatId,
        _handovers[chatId]?.firstOrNull?.from ?? chat.agentKind,
      );
      inserted = await withSession(
        (db) => db.db.transaction((transaction) async {
          final row = await ChatHandover.db.insertRow(
            db,
            record,
            transaction: transaction,
          );
          await Chat.db.updateRow(
            db,
            moved,
            columns: (t) => [
              t.agentKind,
              t.sessionId,
              t.model,
              t.effort,
              t.permissionMode,
              t.launchKept,
              t.subscriptionId,
              t.pinnedAt,
              t.pinnedBy,
              t.subscriptionPickedAt,
              t.role,
              t.roleBody,
              t.freshFrom,
              t.skillsHash,
              t.leftOutHash,
            ],
            transaction: transaction,
          );
          return row;
        }),
      );
    } on Object catch (error) {
      _log('could not move chat $chatId to ${next.kind.name}: $error');
      return false;
    }
    (_handovers[chatId] ??= []).add(inserted);
    _chats[chatId] = moved;
    // What it ran on is its own from here, read from its own transcript.
    _log(
      'moving chat $chatId from ${record.from.name} to ${next.kind.name}'
      '${kept?.fromSession == null ? '' : ', back on ${kept!.fromSession}'}',
    );
    _announce(moved);
    return true;
  }

  /// The commands chat [chatId]'s agent had left running, oldest first,
  /// which ended with its terminal as another agent takes the chat (S707),
  /// for that one's note: as its transcript tells them now, without one
  /// that reported back as it ended, else as its record last heard (S683;
  /// [m.TerminalRec.tasks]), with those of a terminal before it that it was
  /// still owed the line of ([m.TerminalRec.owesLine]). [before] is when
  /// that terminal ended, for one the move didn't stop itself, as one you
  /// paused; null for one it did.
  Future<({List<String> commands, DateTime? before})> _endedAsItMoves(
    int chatId,
  ) async {
    final record = _moves.recordOf(chatId);
    final left = record?.latestTerminal;
    if (record == null || left == null) {
      return (commands: const <String>[], before: null);
    }
    var tasks = left.tasks;
    if (tasks.isNotEmpty) {
      try {
        if (await leftRunning?.call(
              chatId,
              left.address,
              on: left.transcripts.lastOrNull,
            )
            case final read?) {
          tasks = _leftBy(chatId, left.address, read).running;
        }
      } on ReadsOver {
        rethrow;
      } on Object catch (error) {
        // A read that failed tells nothing: its record's stands.
        _log('chat $chatId\'s work left running wasn\'t read: $error');
      }
    }
    final owes = left.owesLine;
    return (
      commands: _oldestFirst({...?owes?.commands, ...tasks}),
      before: tasks.isEmpty && owes != null
          ? owes.at
          : record.openMove?.stops == left.address
          ? null
          : left.closedAt ?? record.pausedAt,
    );
  }

  /// Who a coordinator's pick for its member was by, as a line names it.
  static const _coordinatorBy = 'coordinator';

  /// Chat [chatId]'s move [move] has its next agent on its terminal [at]
  /// (S650): its line shows. A member's coordinator is owed its own once
  /// that agent has its first message, or the move failed ([handoverOwedTo];
  /// S738).
  Future<void> _handedOverNow(
    int chatId,
    m.MoveRec move, {
    required DateTime at,
  }) async {
    final handovers = _handovers[chatId];
    final index =
        handovers?.lastIndexWhere(
          (each) => each.inAt == null && each.failure == null,
        ) ??
        -1;
    if (handovers == null || index < 0) return;
    final chat = _chats[chatId];
    final member = chat?.coordinatorChatId != null;
    final done = handovers[index].copyWith(
      inAt: at.toUtc(),
      toldAt: member ? null : at.toUtc(),
    );
    try {
      await withSession(
        (db) => ChatHandover.db.updateRow(
          db,
          done,
          columns: (t) => [t.inAt, t.toldAt],
        ),
      );
    } on Object catch (error) {
      _log('could not record chat $chatId\'s move: $error');
    }
    handovers[index] = done;
    if (chat != null) _announce(chat);
    if (!_liveLines.isClosed) {
      _liveLines.add((chatId: chatId, line: _handoverLine(done)));
    }
    // Its first message was in before this was kept.
    if (chat?.coordinatorChatId case final coordinator?
        when _hasMoved(chatId, done.to)) {
      _handoverOwed.add(coordinator);
    }
  }

  /// Chat [chatId]'s move to another agent failed after its first agent
  /// stopped, as [failed] says (S650; the coordinator's answer on item
  /// 8): its row is that agent's again, as its move's record kept it,
  /// which keeps why and shows no line, one that showed as its next agent's
  /// terminal opened taken back (S738), with that terminal; your message
  /// goes back to its box, refused with why, and another agent's waits for
  /// the agent it left, which resumes, and so does one of yours that can't
  /// come back, sent with no id or pulled back by Up, unless that agent had
  /// ended; a member's coordinator is told why.
  Future<void> _handoverFailedNow(int chatId, m.HandoverFailed failed) async {
    if (_chats[chatId] == null) return;
    final why =
        'it couldn\'t move to ${programNameOf(failed.to)}: ${failed.why}';
    await _rowBack(chatId, failed.to, why: failed.why, tells: true);
    _dropEndedOf(chatId);
    await _removeEnded(failed.terminal);
    _log('chat $chatId: $why');
    await _backToBox(
      chatId,
      'this chat couldn\'t move to ${programNameOf(failed.to)}, as its agent '
      'didn\'t start',
    );
    await _dropMoveNote(chatId);
    _heldWent(chatId, again: true);
    // A no that came late: what waited wakes the agent it left where it
    // would have with none picked (the coordinator's ruling, point 5).
    // One that stopped for the move resumes already ([m.Wake]); one paused
    // wakes for another agent's mail that would wake it, and one paused or
    // ended for yours, which [handedBack] tells.
    if (failed.asleep) {
      if (_moves.recordOf(chatId)?.stand is m.Paused && wakingHeld(chatId)) {
        _resumeLogged(chatId, why: m.ResumeCause.handback);
      }
      if (!_handedBack.isClosed) _handedBack.add(chatId);
    }
  }

  /// Chat [chatId]'s move, not in yet, was called off by another pick, as
  /// [off] says (S746): its row is the first agent's again, the move's line
  /// and its terminal go, and nobody is told of it. What waited for the
  /// agent it went to waits on, typed into that one or not: for the one
  /// picked since, whose launch waits for this ([_puttingBack]), or for the
  /// first one, picked again. Only where that one had ended with no session
  /// to come back on does yours go back to its box.
  Future<void> _calledOffNow(int chatId, m.HandoverCalledOff off) async {
    if (off.to case final to?) {
      await _rowBack(chatId, to, why: _calledOff, tells: false);
    }
    _dropEndedOf(chatId);
    await _removeEnded(off.terminal);
    await _backToWaiting(chatId);
    await _dropMoveNote(chatId);
    final record = _moves.recordOf(chatId);
    if (record?.stand is m.Ended) {
      await _backToBox(
        chatId,
        '${programNameOf(record!.kind)} ended, and there is nothing to resume',
      );
      _heldWent(chatId, again: true);
    }
    // What of yours waits on its decision, page or review wakes it too,
    // where it slept as the move began.
    if (off.asleep && !_handedBack.isClosed) _handedBack.add(chatId);
  }

  /// Why a move another pick called off is over (S746;
  /// ChatHandover.failure).
  static const _calledOff = 'called off';

  /// Lets go what of yours chat [chatId] holds back to its box, refused with
  /// [why], but one that can't come back, sent with no id or pulled back by
  /// Up; and what's left too, where its agent has ended.
  Future<void> _backToBox(int chatId, String why) async {
    for (final message in _waitingHeld(chatId).toList()) {
      if (message.whose == Whose.yours && message.sendId != null) {
        await _unhold(message, refused: why);
      }
    }
    if (_moves.recordOf(chatId)?.stand is m.Ended) await _endedNow(chatId);
  }

  /// Chat [chatId]'s row is again as the agent it left had it, its move to
  /// [to] over for [why] before its first message (S738), as that move's
  /// record kept it, which keeps why and shows no line: one that showed as
  /// [to]'s terminal opened is taken back. A member's coordinator is told,
  /// where it [tells]. Nothing for a row that never was [to]'s.
  Future<void> _rowBack(
    int chatId,
    AgentKind to, {
    required String why,
    required bool tells,
  }) async {
    // Its line, as its next agent's terminal opened, is kept first.
    await _backing[chatId];
    final handovers = _handovers[chatId];
    final chat = _chats[chatId];
    if (handovers == null || chat == null) return;
    // The move that made the row its next agent's, whether that one's
    // terminal opened or not: the machine's word says who has the chat.
    final index = chat.agentKind != to
        ? -1
        : handovers.lastIndexWhere(
            (each) => each.failure == null && each.to == to,
          );
    if (index < 0) return;
    final record = handovers[index];
    final member = chat.coordinatorChatId != null;
    final kept = record.copyWith(
      failure: why,
      inAt: null,
      toldAt: tells && member ? null : _now().toUtc(),
    );
    // Each column its move wrote over, as the agent it left had it.
    final back = chat.copyWith(
      agentKind: record.from,
      sessionId: record.fromSession,
      model: record.fromModel,
      effort: record.fromEffort,
      permissionMode: record.fromPermissionMode,
      subscriptionId: record.fromSubscriptionId,
      launchKept: record.fromLaunchKept,
      role: record.fromRole,
      roleBody: record.fromRoleBody,
      pinnedAt: record.fromPinnedAt,
      pinnedBy: record.fromPinnedBy,
      subscriptionPickedAt: record.fromSubscriptionPickedAt,
      freshFrom: record.fromFreshFrom,
      skillsHash: record.fromSkillsHash,
      leftOutHash: record.fromLeftOutHash,
    );
    try {
      await withSession(
        (db) => db.db.transaction((transaction) async {
          await Chat.db.updateRow(
            db,
            back,
            columns: (t) => [
              t.agentKind,
              t.sessionId,
              t.model,
              t.effort,
              t.permissionMode,
              t.subscriptionId,
              t.launchKept,
              t.role,
              t.roleBody,
              t.pinnedAt,
              t.pinnedBy,
              t.subscriptionPickedAt,
              t.freshFrom,
              t.skillsHash,
              t.leftOutHash,
            ],
            transaction: transaction,
          );
          await ChatHandover.db.updateRow(
            db,
            kept,
            columns: (t) => [t.failure, t.inAt, t.toldAt],
            transaction: transaction,
          );
        }),
      );
    } on Object catch (error) {
      _log('could not put chat $chatId back on ${record.from.name}: $error');
    }
    handovers[index] = kept;
    _chats[chatId] = back;
    if (record.inAt != null) {
      tellLineGone(chatId, _handoverLine(record).id);
    }
    if (back.coordinatorChatId case final coordinator? when tells) {
      _handoverOwed.add(coordinator);
    }
    _announce(back);
  }

  /// Each chat's row on its way back to the agent a failed move left
  /// ([_handoverFailedNow]), or one called off ([_calledOffNow]), which its
  /// next launch waits for.
  final _puttingBack = <int, Future<void>>{};

  /// Has chat [chatId]'s next launch wait for [back] ([_puttingBack]).
  Future<void> _putBack(int chatId, Future<void> back) async {
    _puttingBack[chatId] = back;
    try {
      await back;
    } finally {
      if (identical(_puttingBack[chatId], back)) {
        _puttingBack.remove(chatId)?.ignore();
      }
    }
  }

  /// [handover]'s line (S650): "Switched from Claude to `Codex` · sol,
  /// high", in its own chat alone.
  ChatItem _handoverLine(ChatHandover handover) => ChatItem(
    id: 'handover:${handover.id}',
    kind: ChatItemKind.switchedAgent,
    truncated: false,
    running: false,
    queued: false,
    agentSwitch: AgentSwitch(
      from: handover.from,
      to: handover.to,
      runsOn: handover.model.isEmpty
          ? null
          : RunsOn(
              model: handover.model,
              effort: handover.effort,
              id: _modelId(handover.to, handover.model),
            ),
    ),
    at: handover.at,
  );

  /// The lines of chat [chatId]'s moves to another agent (S650), oldest
  /// first: each once its next agent is in.
  List<ChatItem> handoverLinesOf(int chatId) => [
    for (final each in _handovers[chatId] ?? const <ChatHandover>[])
      if (each.inAt != null) _handoverLine(each),
  ];

  /// The coordinators owed a watch line of a member's move to another
  /// agent (S650), as it comes.
  Stream<int> get handoverOwed => _handoverOwed.stream;
  final _handoverOwed = TellsInOrder<int>();

  /// The watch's lines coordinator [chatId] is owed of its members' moves
  /// to another agent (S650; S650's item 7, and the coordinator's answer
  /// on item 8), oldest first: `reviewer moved to Codex · sol, high`, or
  /// `reviewer couldn't move to Codex: <why>; it's on Claude again`, or
  /// `…; it's still on Claude` for one refused before that one stopped. One
  /// move, one line, and true (S738): that it moved waits for its next
  /// agent's first message, and a move another took over before then says
  /// nothing.
  List<({int id, DateTime at, String line})> handoverOwedTo(int chatId) => [
    for (final MapEntry(key: moved, value: handovers) in _handovers.entries)
      if (_chats[moved] case final member?
          when member.coordinatorChatId == chatId)
        for (final (index, each) in handovers.indexed)
          if (each.toldAt == null &&
              (each.failure != null ||
                  (each.inAt != null &&
                      (index == handovers.length - 1
                          ? _hasMoved(moved, each.to)
                          : each.notedAt != null))))
            (
              id: each.id!,
              at: each.inAt ?? each.at,
              line: switch (each.failure) {
                final why? =>
                  '${member.memberName} couldn\'t move to '
                      '${programNameOf(each.to)}: $why; it\'s '
                      '${each.refused ? 'still ' : ''}on '
                      '${programOf(each.from)?.name ?? each.from.name}'
                      '${each.refused ? '' : ' again'}',
                null =>
                  '${member.memberName} moved to ${programNameOf(each.to)}'
                      '${each.model.isEmpty ? '' : ' · ${runsOnWords(each.model, each.effort)}'}',
              },
            ),
  ]..sort((a, b) => a.at.compareTo(b.at));

  /// Whether chat [chatId] is [to]'s, as its machine has it, that agent's
  /// first message in (S738).
  bool _hasMoved(int chatId, AgentKind to) {
    final record = _moves.recordOf(chatId);
    return record != null && record.kind == to && record.stillMoving == null;
  }

  /// Keeps that the watch's lines of the moves [ids] went into their
  /// coordinators' agents (S650).
  Future<void> handoverGiven(Iterable<int> ids) async {
    final given = ids.toSet();
    final at = _now().toUtc();
    for (final handovers in _handovers.values) {
      for (final (index, each) in handovers.indexed) {
        if (!given.contains(each.id) || each.toldAt != null) continue;
        final told = each.copyWith(toldAt: at);
        try {
          await withSession(
            (db) => ChatHandover.db.updateRow(
              db,
              told,
              columns: (t) => [t.toldAt],
            ),
          );
        } on Object catch (error) {
          _log(
            'could not keep that chat ${each.chatId}\'s move was told: '
            '$error',
          );
          continue;
        }
        handovers[index] = told;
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
      // Its record refuses it on its way (S156, Delete), and so does a
      // session of it coming in.
      if (_bringing.any((session) => _chats[chatId]?.sessionId == session)) {
        throw refusal(
          AgentErrorKind.running,
          'chat $chatId is on its way: delete it once it stands',
          says: 'Its agent is starting. Delete it once it\'s ready.',
        );
      }
      await _checkTakes(
        chatId,
        const m.Delete(),
        // Said as before.
        say: (_, reason) => 'chat $chatId is $reason',
      );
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
      _letGo.remove(chatId);
      _picks.remove(chatId);
      _switches.remove(chatId);
      _houseLines.remove(chatId);
      _lostConnections.remove(chatId);
      _turnsInRun.remove(chatId);
      unawaited(_lostConnectionWrites.remove(chatId));
      _versionLines.remove(chatId);
      _unknownFeatures.remove(chatId);
      unawaited(_versionWrites.remove(chatId));
      _freshes.remove(chatId);
      _handovers.remove(chatId);
      _held.remove(chatId);
      _notSent.remove(chatId);
      _unproven.remove(chatId);
      _settles.remove(chatId)?.cancel();
      _listens.remove(chatId)?.timer.cancel();
      _moves.forget(chatId);
      _owedBesides.remove(chatId);
      _sessionOwed.remove(chatId);
      compactionLog?.forget(chatId);
      _stops.forget(chatId);
      for (final key in [..._timers.keys]) {
        if (key.$1 == chatId) _timers.remove(key)?.cancel();
      }
    }
    _readPauseAll();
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
      await _dropRules(chat.id!);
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
        // Each of its transcripts' scans (S354), which its row, staying,
        // never cascades to.
        await KeptScan.db.deleteWhere(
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
        await VersionMove.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        await ChatFresh.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        await ChatHandover.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        // Your housekeeping its agent did (S358).
        await HouseLine.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        // The routines its agent set, and their lines (S682).
        await Routine.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        await RoutineMove.db.deleteWhere(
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
        // What its row last read of its transcripts (S301, S863).
        await ChatRowRead.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        // Its agent's stops (S747).
        await ChatStop.db.deleteWhere(
          db,
          where: (t) => t.chatId.inSet(ids),
          transaction: tx,
        );
        // Its goals met that only its agent's own store said so of (S534).
        await MetGoal.db.deleteWhere(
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
              deletedAt: at,
            ),
        ], transaction: tx);
      }),
    );
  }

  /// What [chatId]'s agent runs on as its session runs (S85;
  /// ChatListRow.runsOn), its model by its name in its agent's list, and by
  /// its id there ([ModelLists.modelIdOf]; L428): what the chat keeps of its
  /// launch or its last handover, then of what its session names as it runs
  /// ([runsOnRead]). Null while no model or no effort is known.
  RunsOn? runsOnOf(int chatId) {
    final chat = _chats[chatId];
    final model = chat?.model;
    final effort = chat?.effort;
    if (chat == null || model == null || effort == null) return null;
    return RunsOn(
      model: _modelName(chat.agentKind, model),
      effort: effort,
      id: _modelId(chat.agentKind, model),
    );
  }

  /// The pick that waits on [chatId]'s row (S85; ChatListRow.pick), its
  /// model by its name and its id, as [runsOnOf]'s; null for none.
  RunsOn? pickOf(int chatId) {
    final chat = _chats[chatId];
    final waiting = chat == null ? null : _waitingOf(chatId);
    if (chat == null || waiting == null) return null;
    return RunsOn(
      model: _modelName(chat.agentKind, waiting.model),
      effort: waiting.effort,
      id: _modelId(chat.agentKind, waiting.model),
    );
  }

  /// Where [chatId]'s pick or role stands as it applies (S237;
  /// ChatListRow.pickStep), from its record's open compaction or move;
  /// null while it waits, and with none.
  PickPhase? pickStepOf(int chatId) => switch (_moves.recordOf(chatId)) {
    final record? => m.AgentMachine.pickStepOf(record),
    null => null,
  };

  /// The pick waiting on [chatId], its model's id as its agent takes it;
  /// null for none.
  ({String model, String effort})? pickWaiting(int chatId) {
    return _chats[chatId] == null ? null : _waitingOf(chatId);
  }

  /// The pick waiting on [chatId], ids as its agent takes them; null for
  /// none.
  ({String model, String effort})? _waitingOf(int chatId) =>
      switch (_stateOf(chatId).pick) {
        final pick? => (model: pick.model, effort: pick.effort),
        null => null,
      };

  /// Whether [chatId]'s live agent has a pick waiting (S85), which its
  /// idle moment takes, typed in (Picks).
  bool pickWaits(int chatId) =>
      _liveAgentOf(chatId) != null && pickWaiting(chatId) != null;

  /// Whether [chatId]'s session runs on [pick] now, as it names what it
  /// runs on ([runsOnOf]): its model by its id, never by its name (L428),
  /// and its effort.
  bool runsOnPick(int chatId, ({String model, String effort}) pick) {
    final chat = _chats[chatId];
    final runs = runsOnOf(chatId);
    return chat != null &&
        runs != null &&
        runs.id == _modelId(chat.agentKind, pick.model) &&
        runs.effort == pick.effort;
  }

  /// Whether [chatId]'s session runs on [model], by its id or its name, as
  /// it names what it runs on ([runsOnOf]), whatever its effort: the same
  /// model by its id (L428).
  bool runsOnModel(int chatId, String model) {
    final chat = _chats[chatId];
    final runs = runsOnOf(chatId);
    return chat != null &&
        runs != null &&
        runs.id == _modelId(chat.agentKind, model);
  }

  /// Whether [model], one of [chatId]'s agent's by its id or its name, is
  /// the one it ran on (S506, A348): what its session runs on
  /// ([runsOnModel]), else, while its session never named one, as before a
  /// launch on its agent's own reports it, [stoppedOn], the model its stop
  /// named; each by its id (L428).
  bool ranOnModel(int chatId, String model, {String? stoppedOn}) {
    final chat = _chats[chatId];
    if (chat == null) return false;
    if (runsOnOf(chatId) != null) return runsOnModel(chatId, model);
    return stoppedOn != null &&
        _modelId(chat.agentKind, stoppedOn) == _modelId(chat.agentKind, model);
  }

  /// The chat whose agent [agentId] is, by hc's address; null for none.
  int? chatIdOfAgent(String agentId) => _views[agentId]?.chatId;

  /// The name [id], a model of [kind]'s, goes by in its agent's list.
  String _modelName(AgentKind kind, String id) =>
      models?.nameOf(kind, id) ?? id;

  /// The name [id], the model a subagent of a [kind] agent runs on, goes by
  /// on its chat's row (S975), as its cards show it ([ModelLists.nameOf]).
  String modelNameOf(AgentKind kind, String id) => _modelName(kind, id);

  /// The id of the model [model], one of [kind]'s by its id or its name,
  /// is in its agent's list ([ModelLists.modelIdOf]); [model] itself
  /// without lists.
  String _modelId(AgentKind kind, String model) =>
      models?.modelIdOf(kind, model) ?? model;

  /// [model] and [effort] as a command names them, in any case, as [kind]'s
  /// lists write them (L702; [ModelLists.asWritten]), its list read first
  /// where its tabs wait for one ([ModelLists.settled]).
  Future<({String? model, String? effort})> asWritten(
    AgentKind kind, {
    String? model,
    String? effort,
  }) async {
    if (model != null) await models?.settled(kind);
    return await models?.asWritten(kind, model: model, effort: effort) ??
        (model: model, effort: effort);
  }

  /// Refuses [model] and [effort] where [kind]'s lists don't have them,
  /// in the words `agent pick` uses (L213): a model by its name in its
  /// agent's list (config/models.yaml), as the card picks it; an effort the
  /// model's own efforts don't hold (L274), or, with no [model], its
  /// agent's; and any effort but [noEffort] for a model that takes none
  /// (S324). Neither is checked when not given, as `agent start` leaves
  /// them to its role (L351). Returns the id [model] launches as, or null
  /// without one.
  ///
  /// Throws [AgentException] `invalid`, naming the lists.
  Future<String?> checkRunsOn(
    AgentKind kind, {
    String? model,
    String? effort,
  }) async {
    if (model != null) await models?.settled(kind);
    final lists = (await models?.lists())
        ?.where((each) => each.agent == kind)
        .firstOrNull;
    final id = model == null ? null : await models?.idOf(kind, model);
    if (model != null && (lists == null || id == null)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message:
            '$model isn\'t one of ${kind.name}\'s models: '
            '${lists?.models.join(', ') ?? 'none listed'}',
      );
    }
    if (effort == null) return id;
    // The model's own efforts, as its agent lists them (L274), by its name,
    // as a pick names it by its id (L428); one its agent lists with none
    // takes none alone (S324).
    final name = model == null ? null : _modelName(kind, model);
    final efforts =
        (name == null ? null : models?.effortsOf(kind, name)) ??
        lists?.efforts ??
        const <String>[];
    final takesNone =
        name != null && (models?.takesNoEffort(kind, name) ?? false);
    if (takesNone ? effort != noEffort : !efforts.contains(effort)) {
      final listed = efforts.isEmpty ? 'none listed' : efforts.join(', ');
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: takesNone
            ? '$model takes no effort: pick it with none, not $effort'
            : effort == noEffort
            ? '$model takes an effort: $listed'
            : '$effort isn\'t one of ${kind.name}\'s efforts: $listed',
      );
    }
    return id;
  }

  /// Has [chatId]'s agent run on [model], by its id or its name in its
  /// agent's list, an id taken as it is (L428), at [effort] (S85; picker.md, When a pick applies): kept as the pick
  /// that waits, which its agent's idle moment takes, typed into its
  /// session (Picks), and a paused one's resume takes in its command. A
  /// pick of what it runs on takes away the one waiting, and otherwise
  /// changes nothing, but while a pick goes in: the newest choice waits
  /// then, to go in after it. Its row says it once this returns. A pick made as the
  /// server starts waits for the chat rows to be read, and one made while what
  /// its agent ran on is still read waits for that ([ranOnRead]; S987), as the
  /// row may name another by then. Once its agent takes
  /// it, the chat follows the tab whose latest it was as you picked it,
  /// though that tab's latest moved meanwhile, and none for any other model
  /// (S568; RunsOn.tab); a pick refused leaves what it follows.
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
    if (_stateOf(chatId).endedAt != null) {
      throw refusal(
        AgentErrorKind.stopped,
        'chat $chatId ended: it runs on nothing now',
        says: 'This chat has ended, so no agent runs in it now.',
      );
    }
    final id = (await checkRunsOn(
      asked.agentKind,
      model: model,
      effort: effort,
    ))!;
    // Compared with what its agent ran on, not with what its row says until
    // that's read (S987).
    await ranOnRead(chatId);
    // While a pick goes in, what the session names is about to change: the
    // newest choice waits, to go in from where that one leaves it.
    final same =
        runsOnPick(chatId, (model: id, effort: effort)) && !picking(chatId);
    // On it already, with nothing else waiting.
    if (same && _waitingOf(chatId) == null) return;
    // Its record keeps it waiting, for its rest or its resume (ruling 7).
    await _move(
      chatId,
      m.Pick(
        RunsOn(
          model: id,
          effort: effort,
          tab: models?.tabOf(asked.agentKind, id),
        ),
        runsOnIt: same,
        by: by,
        named: model,
      ),
      kind: AgentErrorKind.stopped,
    );
    _log(
      same
          ? 'chat $chatId\'s pick taken away: it runs on '
                '${runsOnWords(model, effort)}'
          : 'chat $chatId picked to run on ${runsOnWords(model, effort)}',
    );
    if (!same && !_picksMade.isClosed) _picksMade.add(chatId);
  }

  /// Whether [chatId]'s pick goes into its agent now (S85; Picks), as its
  /// record's move types it: nothing else does meanwhile.
  bool picking(int chatId) => switch (_moves.recordOf(chatId)?.stand) {
    m.Moving(kind: m.MoveKind.pick) => true,
    _ => false,
  };

  /// Types [pick] into chat `chatId`'s session at terminal `terminal`, as
  /// its record's pick move asks (S85; Picks): true once its agent took
  /// it, false once it refused it, with why, null when it didn't go in.
  /// Set by Picks; with none, no pick goes in.
  Future<({bool? taken, String why})> Function(
    int chatId,
    String terminal,
    RunsOn pick,
  )?
  typePick;

  /// Reads at once what the agent in hc terminal `agentId` keeps of its
  /// session, for an agent whose transcript the server writes itself
  /// (AgentProgram.mirror; TranscriptMirrors.readNow), as a pick typed at
  /// its rest brings it no rest of hc's (S317's probe). Set where the
  /// server writes them; with none, nothing is read.
  void Function(String agentId)? readMirror;

  /// Types chat [chatId]'s pick for [attempt], its ask [ask], into
  /// [terminal] (S168), and asks what came of it.
  Future<void> _typePick(
    int chatId,
    String terminal, {
    required int? attempt,
    required int? ask,
  }) async {
    final record = _moves.recordOf(chatId);
    final pick = record?.asks.where((it) => it.id == ask).firstOrNull?.pick;
    final type = typePick;
    if (attempt == null || pick == null || type == null) {
      if (attempt != null) {
        _report(chatId, m.TypeFailed(attempt, 'no pick goes in'));
      }
      return;
    }
    final (:taken, :why) = await type(chatId, terminal, pick);
    switch (taken) {
      case true:
        // What it follows from here, before its record's pick ends, so
        // nothing takes it back onto its old tab's latest meanwhile.
        _followPicked(chatId, pick.tab);
        await _moves.ask(chatId, m.PickTaken(attempt));
        await _recordPick(chatId, (model: pick.model, effort: pick.effort));
        final name = _modelName(
          _chats[chatId]?.agentKind ?? AgentKind.unknown,
          pick.model,
        );
        _log(
          'chat $chatId runs on ${runsOnWords(name, pick.effort)} from here',
        );
      case false:
        await _moves.ask(chatId, m.PickRefused(attempt, why));
        _log(
          'chat $chatId\'s agent didn\'t take '
          '${runsOnWords(pick.model, pick.effort)}: it runs on what it named',
        );
      case null:
        await _moves.ask(chatId, m.TypeFailed(attempt, why));
    }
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
  ) => _keepFirst(chatId, [
    for (final text in notes) (text: text, typedAt: null),
  ], also: also);

  /// [keepFirstWith], each of [messages] with when the ask that typed it was
  /// asked, for one that goes in again: its row names that ask by it
  /// ([_heldAgainAs]).
  Future<void> _keepFirst(
    int chatId,
    List<({String text, DateTime? typedAt})> messages, {
    Future<void> Function(Session session, Transaction transaction)? also,
  }) async {
    final live = _liveAgentOf(chatId) != null;
    // Nothing goes past them until they're stored, then they go first:
    // the last taken first, each ahead of the one before.
    final places = live
        ? [
            for (final (:text, :typedAt) in messages.reversed)
              _takePlace(
                chatId,
                text,
                wakes: false,
                pulledBack: true,
                first: true,
                typedAt: typedAt,
              ),
          ].reversed.toList()
        : const <HeldMessage>[];
    await _storeAll(chatId, places, also: also);
    // A held typing that waited for them to be stored goes on with them
    // first; else its record types them now.
    if (_typingAfterPlace.containsKey(chatId)) {
      _typeAfterPlace(chatId);
    } else {
      _typeHeldOf(chatId);
    }
  }

  /// Stores [places] of chat [chatId]'s line on disk where they stand, with
  /// [also], in one transaction, all or none, each told once it's [stored], as
  /// its row.
  Future<void> _storeAll(
    int chatId,
    List<HeldMessage> places, {
    Future<void> Function(Session session, Transaction transaction)? also,
    void Function(HeldMessage place, HeldMessage row)? stored,
  }) async {
    final List<HeldMessage> rows;
    try {
      rows = await withSession(
        (session) => session.db.transaction((transaction) async {
          final rows = await NumberedRows.insert(
            session,
            places,
            numbered: (place, id) => place.copyWith(id: id),
            past: _heldNamed,
            transaction: transaction,
          );
          await also?.call(session, transaction);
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
        unawaited(_unhold(rows[index]));
      } else {
        held![at] = rows[index];
        stored?.call(place, rows[index]);
      }
    }
  }

  /// Types what waits for [chatId]'s live agent, as its record's next held
  /// typing does ([_heldAgain]).
  void _typeHeldOf(int chatId) => _heldAgain(chatId);

  /// Holds again what waits for [chatId]'s agent, its held batches that
  /// wait for a ready closed (S168): what held it back let go, as a
  /// compaction's hold or a settle, so its record types them now.
  void _heldAgain(int chatId) => _heldWent(chatId, again: true);

  /// Keeps what [chatId]'s live session names it runs on (S85), [model] by
  /// its id and [effort], as its agent writes it: Claude's status line's
  /// labels, at once ([_keepLabelled]); Codex's thread settings, as its
  /// transcript tells them. From then on its resumes and relaunches pass
  /// them (§8.5), and its row says them. What a session started with its
  /// model or its effort unnamed first names is its agent's own (S98). A
  /// chat that follows a tab stays its follower (S568) while its session
  /// names what its launch passed, which its row holds once that launch is
  /// in, or the tab's latest a launch under way moves it onto; one whose
  /// session names another model with no pick of ours going in, as a
  /// `/model` you typed in its terminal, is that model's from then, its
  /// tab's latest among them.
  void runsOnRead(int chatId, {required String model, required String effort}) {
    final chat = _chats[chatId];
    if (chat == null || _stateOf(chatId).endedAt != null) return;
    _toldOwn(chat, model: model, effort: effort);
    final typed = _leavesTab(chat, model);
    if (chat.model == model &&
        chat.effort == effort &&
        chat.launchKept &&
        !typed) {
      return;
    }
    _chats[chatId] = chat.copyWith(
      model: model,
      effort: effort,
      launchKept: true,
      followsTab: typed ? null : chat.followsTab,
      followsKept: typed ? true : chat.followsKept,
    );
    // On another model, its session's window is that model's (S596).
    if (chat.model != model && _moves.recordOf(chatId)?.liveTerminal != null) {
      _report(chatId, const m.WindowChanged());
    }
    unawaited(
      _writeRunsOn(
        chatId,
        failure: 'could not keep what chat $chatId runs on',
      ),
    );
    // Told once what told it is taken in.
    scheduleMicrotask(() {
      if (_chats[chatId] case final now?) _announce(now);
    });
  }

  /// Whether [model], which [chat]'s session names it runs on, is one you
  /// typed in its terminal, so that it follows its tab no more (S568;
  /// [runsOnRead]): another than its row's, with no pick of ours going in,
  /// and not its tab's latest that a launch under way moves it onto. Never
  /// for a chat that follows none.
  bool _leavesTab(Chat chat, String model) {
    final was = chat.model;
    if (chat.followsTab == null || was == null) return false;
    final id = _modelId(chat.agentKind, model);
    return !picking(chat.id!) &&
        id != _modelId(chat.agentKind, was) &&
        !(_movingOnto(chat.id!) && id == _followedOf(chat));
  }

  /// Tells the agents' own defaults (S98) what [chat]'s session names it
  /// runs on, [model] and [effort], where its row holds one of them not yet:
  /// its launch named none, and this is the session's first word of it. An
  /// effort is told with the model it's for, as Claude keeps one for each
  /// (S716): one of a launch that named another model than its agent's own,
  /// as an app from before S716 sends your pick, with no effort beside it,
  /// tells nothing. A chat from before the rows kept their launch's tells
  /// nothing, since nothing says what its launch named.
  void _toldOwn(Chat chat, {required String? model, required String? effort}) {
    if (!chat.launchKept) return;
    final named = chat.model;
    if (named != null && chat.effort != null) return;
    final on = model ?? named;
    if (on == null) return;
    if (named != null && !(models?.isOwnModel(chat.agentKind, on) ?? false)) {
      return;
    }
    models?.own?.told(
      chat.agentKind,
      model: on,
      effort: chat.effort == null ? effort : null,
    );
  }

  /// Chat [chatId], whose session took a pick of yours, follows from here
  /// [follows], the tab that pick stood for as you made it (S568;
  /// RunsOn.tab; picker.md, When a pick applies), and none for a pick of
  /// any other model: a pick its agent refused, or one still waiting,
  /// leaves what it follows as it was.
  void _followPicked(int chatId, String? follows) {
    final chat = _chats[chatId];
    if (chat == null) return;
    if (chat.followsTab == follows && (chat.followsKept ?? false)) return;
    _chats[chatId] = chat.copyWith(followsTab: follows, followsKept: true);
    unawaited(
      _writeRunsOn(
        chatId,
        failure: 'could not keep the tab chat $chatId follows',
      ),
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

  /// Asks chat [chatId]'s agent, on an older Claude Code or Codex, to move
  /// onto [target], found installed at [foundAt] (S147; m.MoveTo): at its
  /// rest after a turn's end its transcript marked after [foundAt], or,
  /// with [now], Update all now's, at its current rest too.
  Future<m.Asked> moveTo(
    int chatId,
    String target, {
    required DateTime foundAt,
    bool now = false,
  }) => _moves.ask(chatId, m.MoveTo(target, foundAt: foundAt, now: now));

  /// Admits chat [chatId]'s version move [id] (S147; m.StartMove) at [at],
  /// by the fleet's clock: it starts now, at its rest, or is refused.
  Future<m.Asked> startMove(int chatId, int id, {required DateTime at}) =>
      _moves.ask(chatId, m.StartMove(id, at: at));

  /// Every chat's record, as it stands.
  Map<int, m.AgentRecord> get records => _moves.records;

  /// Tells chat [chatId]'s record the version of its program its
  /// transcript names, [version], in a line written at [at] (S147): its
  /// live terminal's own once that line came after the terminal started.
  /// One a resumed session carries from the terminal before it stands only
  /// while nothing else is known, its launch's label unread, and never for
  /// a version move's new terminal, which runs the version it moved to;
  /// none with no time.
  void tellVersion(int chatId, String version, {DateTime? at}) {
    final record = _moves.recordOf(chatId);
    final live = record?.liveTerminal;
    if (record == null || live == null || at == null) return;
    final started = gateway.terminals[live.address]?.createdMs ?? 0;
    if (started <= 0) return;
    if (at.millisecondsSinceEpoch >= started) {
      _report(chatId, m.VersionRead(live.address, version));
    } else if (live.version == null &&
        !record.versionMoves.any((it) => it.attempt == live.label)) {
      _report(chatId, m.VersionRead(live.address, version, launched: true));
    }
  }

  /// Chat [chatId]'s version moves as its record moved from [before] to
  /// [after] (S147): one that came back keeps its line, "Now on Claude Code
  /// 2.1.330", naming what its new terminal runs; one kept failed, its
  /// "Couldn't move to …" with why. Its new terminal's own version, once
  /// its transcript names it, is its line's from then.
  void _versionMoved(int chatId, m.AgentRecord? before, m.AgentRecord after) {
    // What its row says of its version, its record's, told as it changes.
    if (before?.runningVersion != after.runningVersion ||
        before?.movingTo != after.movingTo ||
        before?.moveFailure != after.moveFailure) {
      if (_chats[chatId] case final chat?) _announce(chat);
    }
    final live = after.liveTerminal;
    for (final it in after.versionMoves) {
      final was = before?.versionMoves
          .where((each) => each.id == it.id)
          .firstOrNull;
      if (was?.phase == it.phase) continue;
      final at = _now().toUtc();
      // The row of the move under way, begun as it started; one written
      // before it, or none, gives a new one.
      VersionMove under(VersionMove? latest) =>
          latest != null && latest.at == null
          ? latest
          : VersionMove(
              chatId: chatId,
              version: it.target,
              startedAt: it.startedAt ?? at,
            );
      switch (it.phase) {
        case m.VersionPhase.launched:
          _writeVersionLine(chatId, (_) => under(null));
        case m.VersionPhase.settled:
          _writeVersionLine(
            chatId,
            (latest) => under(latest).copyWith(
              version: live?.version ?? it.target,
              terminal: live?.address,
              at: at,
            ),
          );
        case m.VersionPhase.failed:
          _writeVersionLine(
            chatId,
            (latest) => under(latest).copyWith(at: at, failure: it.why),
          );
          _log('chat $chatId\'s move to ${it.target} failed: ${it.why}');
        case m.VersionPhase.cancelled
            when was?.phase == m.VersionPhase.launched:
          // Another move took it over: it was never over as a move's is.
          _dropVersionLine(chatId);
        case m.VersionPhase.asked || m.VersionPhase.cancelled:
          break;
      }
    }
    final version = live?.version;
    if (live == null ||
        version == null ||
        before?.terminalAt(live.address)?.version == version) {
      return;
    }
    _writeVersionLine(chatId, (latest) {
      if (latest == null ||
          latest.terminal != live.address ||
          latest.version == version) {
        return null;
      }
      return latest.copyWith(version: version);
    });
  }

  /// Writes the line [line] gives from chat [chatId]'s latest version line
  /// (S147), once the writes before it are done: a new one, or the latest
  /// changed, by its id; none for null. Tells its watchers the line.
  void _writeVersionLine(
    int chatId,
    VersionMove? Function(VersionMove? latest) line,
  ) {
    final before = _versionWrites[chatId] ?? Future<void>.value();
    _versionWrites[chatId] = before.then((_) async {
      final next = line(_versionLines[chatId]?.lastOrNull);
      if (next == null || !_chats.containsKey(chatId)) return;
      final VersionMove kept;
      try {
        kept = await withSession(
          (db) => next.id == null
              ? VersionMove.db.insertRow(db, next)
              : VersionMove.db.updateRow(db, next),
        );
      } on Object catch (error) {
        _log('could not keep chat $chatId\'s version line: $error');
        return;
      }
      final lines = _versionLines[chatId] ??= [];
      final index = lines.indexWhere((it) => it.id == kept.id);
      if (index < 0) {
        lines.add(kept);
      } else {
        lines[index] = kept;
      }
      // A move under way has no line yet.
      if (!_liveLines.isClosed && kept.at != null) {
        _liveLines.add((chatId: chatId, line: _versionLine(chatId, kept)));
      }
    });
  }

  /// Drops chat [chatId]'s row of its move under way (S147), once the
  /// writes before it are done: one another move took over.
  void _dropVersionLine(int chatId) {
    final before = _versionWrites[chatId] ?? Future<void>.value();
    _versionWrites[chatId] = before.then((_) async {
      final latest = _versionLines[chatId]?.lastOrNull;
      if (latest == null || latest.at != null) return;
      try {
        await withSession((db) => VersionMove.db.deleteRow(db, latest));
      } on Object catch (error) {
        _log('could not drop chat $chatId\'s move under way: $error');
        return;
      }
      _versionLines[chatId]?.remove(latest);
    });
  }

  /// [line]'s item in chat [chatId] (S147): Ruddr's "Now on Claude Code
  /// 2.1.330", or, with its failure, "Couldn't move to …".
  ChatItem _versionLine(int chatId, VersionMove line) => ChatItem(
    id: 'move:${line.id}',
    kind: ChatItemKind.newVersion,
    text: '${programNameOf(_chats[chatId]?.agentKind)} ${line.version}',
    // Why, in the record's own words, is in the log (S839).
    failure: line.failure == null ? null : m.AgentRecord.didNotStart,
    truncated: false,
    running: false,
    queued: false,
    at: line.at!,
  );

  /// The name an agent's program goes by on a move's line (S147;
  /// AgentProgram.productName): Claude Code, Codex.
  static String programNameOf(AgentKind? kind) =>
      (kind == null ? null : programOf(kind)?.productName) ?? 'its agent';

  /// The lines of chat [chatId]'s version moves (S147), oldest first: its
  /// own alone, never its members', each once its move is over.
  List<ChatItem> moveLinesOf(int chatId) => [
    for (final line in _versionLines[chatId] ?? const <VersionMove>[])
      if (line.at != null) _versionLine(chatId, line),
  ];

  /// Completes once what chat [chatId]'s record was told by now moved it,
  /// and its version lines are written.
  Future<void> versionLinesWritten(int chatId) async {
    await _moves.idleOf(chatId);
    await _versionWrites[chatId];
  }

  /// The lines of [chatId]'s picks its session took (S85), oldest first:
  /// its own alone, never its members'.
  List<ChatItem> pickLinesOf(int chatId) => [
    for (final pick in _picks[chatId] ?? const <ChatPick>[]) _pickLine(pick),
  ];

  /// Records that a usage limit stopped [chatId]'s agent's turn on
  /// [subscription], read at [at] from the transcript's [line], which its
  /// line takes the place of (S204; subscriptions.md, The switch, at the
  /// limit): which [window] ran out, [model]'s own week for a window of
  /// `model` (S502), and when it [resetsAt]. Tells its watchers its line.
  ///
  /// The refusal of the limit [again] says, which holds its chat still
  /// ([limitAgain]), is kept and drawn nowhere (L689, S855): what it tells of
  /// that limit, as a reset that moved, that limit's own line says. With
  /// [answersYou], it refused your message or the Resume you asked, and is
  /// said ([ChatSwitch.answersYou]).
  Future<void> limitReached(
    int chatId, {
    required DateTime at,
    required String subscription,
    String? line,
    UsageWindowKind? window,
    DateTime? resetsAt,
    String? model,
    ChatSwitch? again,
    bool answersYou = false,
  }) async {
    final own = window == UsageWindowKind.model ? model : null;
    if (again != null) {
      await _correct(
        chatId,
        'limit',
        (each) => each.ranOut && each.limitId == again.limitId
            ? _limitNow(each, window: window, resetsAt: resetsAt, model: own)
            : each,
      );
    }
    await _keepSwitch(
      ChatSwitch(
        chatId: chatId,
        at: at.toUtc(),
        ranOut: true,
        subscription: subscription,
        line: line,
        window: window,
        resetsAt: resetsAt?.toUtc(),
        model: own,
        limitId: again?.limitId,
        answersYou: answersYou ? true : null,
      ),
    );
  }

  /// The usage limit of chat [chatId]'s, met since [since], that a refusal at
  /// [at] is of again ([sameLimit]; S855), by its latest refusal; null for a
  /// limit of its own.
  ChatSwitch? limitAgain(
    int chatId, {
    required DateTime at,
    required DateTime? since,
    required String subscription,
    required UsageWindowKind? window,
    required String? model,
  }) => sameLimit(
    _switches[chatId] ?? const [],
    at: at.toUtc(),
    since: since,
    subscription: subscription,
    window: window,
    model: window == UsageWindowKind.model ? model : null,
  );

  /// Whether chat [chatId]'s lines of its usage limits stand for [item], its
  /// agent's own error of one ([limitsStandFor]; S855): it's drawn in none of
  /// its pages, and never live.
  bool limitsStandForItem(int chatId, ChatItem item) =>
      item.failureCause == InterruptionCause.usageLimit &&
      limitsStandFor(
        _switches[chatId] ?? const [],
        id: item.id,
        at: item.at,
      );

  /// Whether chat [chatId] keeps a usage limit met at [at], or standing for
  /// the transcript's [line] (S380), drawn or not (L689).
  bool keepsLimit(int chatId, {required DateTime at, String? line}) =>
      (_switches[chatId] ?? const <ChatSwitch>[]).any(
        (each) =>
            each.ranOut &&
            (each.at.isAtSameMomentAs(at) ||
                (line != null && each.line == line)),
      );

  /// The transcript line chat [chatId]'s latest usage limit's line stands
  /// for (S219); null while only its question told it, or for none.
  String? limitLineOf(int chatId) =>
      _switches[chatId]?.where((each) => each.ranOut).lastOrNull?.line;

  /// Whether a usage limit of chat [chatId]'s before its latest was met at
  /// [at] or stands for the transcript's [line] (L239; team/p21 A): that
  /// limit's evidence, read again, as a resumed session's transcript holds
  /// it.
  bool isEarlierLimit(int chatId, {required DateTime at, String? line}) {
    final limits = [
      for (final each in _switches[chatId] ?? const <ChatSwitch>[])
        if (each.ranOut) each,
    ];
    if (limits.isEmpty) return false;
    return limits
        .take(limits.length - 1)
        .any(
          (each) =>
              each.at.isAtSameMomentAs(at) ||
              (line != null && each.line == line),
        );
  }

  /// Corrects chat [chatId]'s latest limit line with what a later line of
  /// the same limit tells (S219; server-reviewer's point 1): which [window]
  /// ran out, [model]'s own week for a window of `model` (S502), when it
  /// [resetsAt], and the transcript's [line] it takes the place of, when it
  /// has one. Tells its watchers its line; adds none: a
  /// line whose id changed with it, as the transcript's line takes the
  /// place of its question's, tells them its old one went. Its other
  /// refusals say the same of it (S855).
  Future<void> limitCorrected(
    int chatId, {
    required UsageWindowKind? window,
    required DateTime? resetsAt,
    String? line,
    String? model,
  }) async {
    final latest = _switches[chatId]?.where((each) => each.ranOut).lastOrNull;
    if (latest == null) return;
    await _correct(chatId, 'limit', (each) {
      if (!each.ranOut || each.limitId != latest.limitId) return each;
      final now = _limitNow(
        each,
        window: window,
        resetsAt: resetsAt,
        model: window == UsageWindowKind.model ? model : null,
      );
      return line == null || each.id != latest.id || each.line == line
          ? now
          : now.copyWith(line: line);
    });
  }

  /// Has chat [chatId]'s latest usage limit's refusals say it [resetsAt] now,
  /// as its window reads later than it named (S855). Tells its watchers its
  /// line; adds none.
  Future<void> limitResetMoves(int chatId, {required DateTime resetsAt}) async {
    final latest = _switches[chatId]?.where((each) => each.ranOut).lastOrNull;
    await _correct(
      chatId,
      'limit',
      (each) => each.ranOut && each.limitId == latest?.limitId
          ? _limitNow(
              each,
              window: each.window,
              resetsAt: resetsAt,
              model: each.model,
            )
          : each,
    );
  }

  /// [refusal] with what's known of its limit now, itself where it says so
  /// already.
  static ChatSwitch _limitNow(
    ChatSwitch refusal, {
    required UsageWindowKind? window,
    required DateTime? resetsAt,
    required String? model,
  }) {
    final reset = resetsAt?.toUtc();
    return refusal.window == window &&
            refusal.resetsAt == reset &&
            refusal.model == model
        ? refusal
        : refusal.copyWith(window: window, resetsAt: reset, model: model);
  }

  /// Keeps each of chat [chatId]'s switch lines that [corrects] gives back
  /// changed, its [name] line, and tells its watchers those of them drawn,
  /// and the old one gone of one whose id changed.
  Future<void> _correct(
    int chatId,
    String name,
    ChatSwitch Function(ChatSwitch line) corrects,
  ) async {
    final kept = _switches[chatId] ?? const <ChatSwitch>[];
    final corrected = {
      for (final line in kept)
        if (corrects(line) case final now when !identical(now, line))
          line.id: now,
    };
    if (corrected.isEmpty) return;
    try {
      await withSession(
        (db) => ChatSwitch.db.update(db, [...corrected.values]),
      );
    } on Object catch (error) {
      _log('could not correct chat $chatId\'s $name line: $error');
      return;
    }
    _tellSwitches(chatId, () {
      for (final (index, line) in kept.indexed) {
        if (corrected[line.id] case final now?) kept[index] = now;
      }
    });
  }

  /// Records that Ruddr answered [chatId]'s agent's limit question for you
  /// at [at] with [answer], the option's words as its screen showed them
  /// (S182; agents.md, Auto resume), on the subscription its row names:
  /// its line in the agent's run, "Answered for you: Wait here, then
  /// continue automatically when the limit resets". Tells its watchers its
  /// line.
  Future<void> limitAnswered(
    int chatId, {
    required DateTime at,
    required String answer,
  }) => _keepSwitch(
    ChatSwitch(
      chatId: chatId,
      at: at.toUtc(),
      ranOut: false,
      subscription: switch (_chats[chatId]) {
        final chat? => _subscriptionName(chat.agentKind, chat.subscriptionId),
        null => Subscriptions.main,
      },
      answer: answer,
    ),
  );

  /// Has [chatId]'s chat run on subscription [id] from its next launch on
  /// (S204, the switch at a limit), Main's for null: its row keeps it, as
  /// a resume and a relaunch read it.
  Future<void> switchSubscription(int chatId, int? id) async {
    await _writeRow(
      chatId,
      (chat) => chat.copyWith(subscriptionId: id),
      (t) => [t.subscriptionId],
    );
    _log(
      'chat $chatId goes on with '
      '${subscriptions?.byId(id)?.name ?? Subscriptions.main}',
    );
  }

  /// The chats you picked a model for, as each is picked, its pick
  /// waiting for its rest or its resume (S85, S506): one that waits on a
  /// model its plan doesn't include goes on, on it (AutoResume).
  Stream<int> get picksMade => _picksMade.stream;
  final _picksMade = TellsInOrder<int>();

  /// The chats whose subscription was picked, as each is (S221): a usage
  /// limit that holds one moves it there at once (AutoResume).
  Stream<int> get subscriptionPicks => _subscriptionPicks.stream;
  final _subscriptionPicks = TellsInOrder<int>();

  /// The chats whose pin changed, as each does (S221): a usage limit that
  /// holds one is decided again (AutoResume).
  Stream<int> get pins => _pins.stream;
  final _pins = TellsInOrder<int>();

  /// The subscription picked for chat [chatId] that waits for the launch
  /// that takes it (S221; Chat.subscriptionPickedAt): its row's, from the
  /// pick until its new process runs there, its relaunch between its
  /// terminals included; null for none, as for a move a limit's rules
  /// make, and for an agent that takes no subscription.
  ({int? id, String name})? subscriptionPickWaiting(int chatId) {
    final chat = _chats[chatId];
    if (chat == null ||
        chat.subscriptionPickedAt == null ||
        !LaunchRecipe.takesCredential(chat.agentKind)) {
      return null;
    }
    final picked = chat.subscriptionId;
    // One that went meanwhile, with none that stands for it, launches on
    // Main (S779): it's what the pick waits for from then on.
    final id = subscriptions?.goneOf(chat.agentKind, picked) != null
        ? null
        : _roomOf(chat.agentKind)?.keptOf(picked) ?? picked;
    return (id: id, name: _subscriptionName(chat.agentKind, id));
  }

  /// The name of the subscription chat [chatId]'s process runs on, as its
  /// row shows it (S221; ChatListRow.subscription), whatever its agent
  /// (S383, S572): Claude's, Codex's or Grok's; null for an agent that
  /// takes none ([takesSubscriptions]), as Antigravity.
  String? subscriptionNameOf(int chatId) {
    final chat = _chats[chatId];
    if (chat == null || !takesSubscriptions(chat.agentKind)) return null;
    return _runningName(chat);
  }

  /// The name of the subscription picked for chat [chatId] that waits, as
  /// its row shows it (S221; ChatListRow.subscriptionPick); null for none,
  /// and for an agent that takes none ([takesSubscriptions]).
  String? subscriptionPickOf(int chatId) => switch (_chats[chatId]) {
    final chat? when takesSubscriptions(chat.agentKind) =>
      subscriptionPickWaiting(chatId)?.name,
    _ => null,
  };

  /// The name of the subscription [chat]'s process runs on, Main's for
  /// none.
  String _runningName(Chat chat) =>
      _subscriptionName(chat.agentKind, subscriptionRunning(chat.id!));

  /// Subscription [id]'s name, as the one that stands for it names it
  /// (S391), Main's for null.
  String _subscriptionName(AgentKind kind, int? id) =>
      _roomOf(kind)?.nameOf(id) ??
      subscriptions?.standingFor(kind, id)?.name ??
      Subscriptions.main;

  /// Records what chat [chatId]'s usage limit's hold waits for, as its
  /// rules decided it now (S221; the limits page's `#desk`): [waitsFor],
  /// the subscription it names, [waitsOn], none for room, the [window] it
  /// waits for there, none for room or while not known, [model]'s own week
  /// for a window of `model` (S502), and the minute its agent resumes at,
  /// [resumesAt]. Its line stays in its run once it goes on or moves: "Waits
  /// for `Second`'s 5 hours · resumes at 11:01". Tells its watchers its line.
  ///
  /// The wait that stands for the limit already is no line of its own: one
  /// whose minute moved, as its question was answered, you resumed it, or its
  /// reset did, says it on its line (L619, S855).
  Future<void> limitWaits(
    int chatId, {
    required LimitWait waitsFor,
    required String? waitsOn,
    required DateTime? resumesAt,
    required UsageWindowKind? window,
    String? model,
  }) async {
    final subscription =
        waitsOn ??
        switch (_chats[chatId]) {
          final chat? => _runningName(chat),
          null => Subscriptions.main,
        };
    final own = window == UsageWindowKind.model ? model : null;
    final goesOnAt = resumesAt?.toUtc();
    final standing = standingWait(_switches[chatId] ?? const []);
    if (standing != null &&
        standing.waitsFor == waitsFor &&
        standing.subscription == subscription &&
        standing.window == window &&
        standing.model == own) {
      return limitWaitMoves(chatId, resumesAt: resumesAt);
    }
    await _keepSwitch(
      ChatSwitch(
        chatId: chatId,
        at: _now().toUtc(),
        ranOut: false,
        subscription: subscription,
        window: window,
        model: own,
        waitsFor: waitsFor,
        goesOnAt: goesOnAt,
      ),
    );
  }

  /// Has the line of the wait that stands for chat [chatId]'s usage limit say
  /// the minute its agent resumes at now, [resumesAt], as that alone moved
  /// (L619, S855): its question was answered, you resumed it, its reset
  /// moved, or there's room again where it runs. Tells its watchers its line;
  /// adds none, and does nothing with no such wait, or no minute known.
  Future<void> limitWaitMoves(
    int chatId, {
    required DateTime? resumesAt,
  }) async {
    final standing = standingWait(_switches[chatId] ?? const []);
    final goesOnAt = resumesAt?.toUtc();
    if (standing == null || goesOnAt == null) return;
    await _correct(
      chatId,
      'wait',
      (each) => each.id == standing.id && each.goesOnAt != goesOnAt
          ? each.copyWith(goesOnAt: goesOnAt)
          : each,
    );
  }

  /// Has chat [chatId]'s agent move to subscription [id], Main's for null,
  /// at its next rest (S221; subscriptions.md, Pin a subscription), its
  /// session, model and effort as they ran: its row names it for its next
  /// launch, as a pick that waits ([subscriptionPickWaiting]) until its
  /// new process runs there, and its record relaunches it at its next rest
  /// through the same launch a limit's switch restarts it with (S204). One
  /// a usage limit holds moves at once, its hold ended as a limit's switch
  /// ends it ([subscriptionPicks]); one paused moves as it resumes. No rule
  /// decides it again: you chose it, and a pin holds it on its new one. A
  /// pick of the one it runs on takes away the one waiting; the same pick
  /// again changes nothing. [by] names who picked
  /// it, `coordinator` for its member's; null for you. Its line says it:
  /// "Moves to `Main` subscription at its next rest · by you, 11:12".
  ///
  /// With [pin], it's pinned there too (S777), from now, its move still to
  /// come included, as [pinSubscription] pins it; one there already is
  /// only pinned. The pick and the pin are one write, so no limit decides
  /// it between them.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have, or a subscription it doesn't keep; `invalid` for an agent that
  /// takes no subscription, and for a subscription with no week left, or
  /// month for Grok's (S319), its windows read first where none are known
  /// yet, with when it resets, and for a coordinator's pick or pin against
  /// your own choice ([_keepYourPin], [_keepYourUnpin]); `stopped` for a
  /// chat that ended.
  Future<void> pickSubscription(
    int chatId,
    int? id, {
    String? by,
    bool pin = false,
  }) async {
    await loaded;
    final chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    if (!LaunchRecipe.takesCredential(chat.agentKind)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: '${programNameOf(chat.agentKind)} takes no subscription',
      );
    }
    if (_stateOf(chatId).endedAt != null) {
      throw refusal(
        AgentErrorKind.stopped,
        'chat $chatId ended: it runs on nothing now',
        says: 'This chat has ended, so no agent runs in it now.',
      );
    }
    if (id != null && subscriptions?.ofAgent(chat.agentKind, id) == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no subscription $id',
      );
    }
    void keepYours() {
      if (_goesOnWith(chatId).id != id) _keepYourPin(chatId, by);
      if (pin) _keepYourUnpin(chatId, by);
    }

    keepYours();
    final name = _subscriptionName(chat.agentKind, id);
    final waiting = subscriptionPickWaiting(chatId);
    // The same pick again, its move under way already maybe, or one of
    // where it runs with none waiting: it moves nothing.
    if (_goesOnWith(chatId).id == id) {
      if (pin) await pinSubscription(chatId, pinned: true, by: by);
      return;
    }
    if (waiting != null && id == subscriptionRunning(chatId)) {
      // Back to where it runs: the one waiting goes, and so does its
      // relaunch. A pin holds it here from now, and its line says so where
      // the last named the one that waited, as whose pin it is, whoever
      // picked: your unpin of it is read by that line ([_keepYourUnpin]).
      await _subscriptionChoices.run(chatId, () async {
        keepYours();
        await _chooseSubscription(
          chatId,
          id: id,
          pickedAt: null,
          pin: pin,
          by: by,
        );
        if (_chats[chatId] case Chat(
          pinnedAt: _?,
          :final pinnedBy,
        ) when !pin && _pinSaidOf(chatId) != name) {
          await _keepPinLine(
            chatId,
            pinned: true,
            at: _now().toUtc(),
            by: pinnedBy,
          );
        }
      });
      if (_chats[chatId] case final now?) _announce(now);
      await _moves.ask(chatId, const m.DropRelaunch());
      _log('chat $chatId\'s subscription pick taken away: it runs on $name');
      if (pin && !_pins.isClosed) _pins.add(chatId);
      return;
    }
    // Its room as its agent's windows read it, read first where none are
    // known yet, as a new chat's start reads them (S319).
    await _refuseNoWeek(chat.agentKind, id);
    final at = _now().toUtc();
    await _subscriptionChoices.run(chatId, () async {
      keepYours();
      await _keepSwitch(
        ChatSwitch(
          chatId: chatId,
          at: at,
          ranOut: false,
          subscription: name,
          picked: true,
          by: by,
        ),
      );
      await _chooseSubscription(
        chatId,
        id: id,
        pickedAt: at,
        pin: pin,
        by: by,
      );
    });
    if (_chats[chatId] case final now?) _announce(now);
    _log(
      'chat $chatId moves to $name at its next rest, as picked'
      '${pin ? ', pinned there' : ''}',
    );
    // At its next rest its record relaunches it on its session, which
    // takes the row's subscription; one paused or held takes it otherwise.
    await _moves.ask(chatId, const m.Relaunch(m.RelaunchCause.subscription));
    if (!_subscriptionPicks.isClosed) _subscriptionPicks.add(chatId);
  }

  /// Writes chat [chatId]'s subscription, [id] picked at [pickedAt], null
  /// for one taken back, in one write with its pin there by [by] when
  /// [pin] (S777), the pin's line after it. One of [_subscriptionChoices].
  Future<void> _chooseSubscription(
    int chatId, {
    required int? id,
    required DateTime? pickedAt,
    required bool pin,
    required String? by,
  }) async {
    final at = pickedAt ?? _now().toUtc();
    await _writeRow(
      chatId,
      (row) => row.copyWith(
        subscriptionId: id,
        subscriptionPickedAt: pickedAt,
        pinnedAt: pin ? at : row.pinnedAt,
        pinnedBy: pin ? by : row.pinnedBy,
      ),
      (t) => [
        t.subscriptionId,
        t.subscriptionPickedAt,
        if (pin) ...[t.pinnedAt, t.pinnedBy],
      ],
    );
    if (pin) await _keepPinLine(chatId, pinned: true, at: at, by: by);
  }

  /// What is chosen of a chat's subscription, its picks and its pins, as
  /// each is written, one after another for each chat (S777): a
  /// coordinator's never goes over yours that came first.
  final _subscriptionChoices = KeyedSerial<int>('subscription choices');

  /// The subscription chat [chatId] goes on with, null its id for Main's:
  /// the one picked for it while that waits, else the one it runs on. A pin
  /// holds it there.
  ({int? id, String name}) _goesOnWith(int chatId) =>
      subscriptionPickWaiting(chatId) ??
      (
        id: subscriptionRunning(chatId),
        name: switch (_chats[chatId]) {
          final chat? => _runningName(chat),
          null => Subscriptions.main,
        },
      );

  /// Refuses what [by], its coordinator, does to chat [chatId]'s pin where
  /// it's your own (S777; subscriptions.md, Pin a subscription): you alone
  /// move it elsewhere or unpin it. Your own, null, is never refused.
  void _keepYourPin(int chatId, String? by) {
    final chat = _chats[chatId];
    if (by == null || chat?.pinnedAt == null || chat?.pinnedBy != null) return;
    throw AgentException(
      kind: AgentErrorKind.invalid,
      message:
          'the owner pinned ${nameTold(chatId)} to '
          '${_goesOnWith(chatId).name}: only they move or unpin it',
    );
  }

  /// Refuses a pin of [by]'s, its coordinator, on chat [chatId] where you
  /// unpinned the last one a coordinator made (S777): yours stands until
  /// you pin it yourself. Your unpin of your own pin releases it alone.
  void _keepYourUnpin(int chatId, String? by) {
    if (by == null) return;
    final pins = [
      for (final each in _switches[chatId] ?? const <ChatSwitch>[])
        if (each.pinned != null) each,
    ];
    if (pins.length < 2) return;
    final [taken, last] = pins.sublist(pins.length - 2);
    if (last.pinned! || last.by != null || taken.by == null) return;
    throw AgentException(
      kind: AgentErrorKind.invalid,
      message: 'the owner unpinned ${nameTold(chatId)}: only they pin it now',
    );
  }

  /// The subscription chat [chatId]'s last line of a pin named; null for a
  /// chat never pinned.
  String? _pinSaidOf(int chatId) => (_switches[chatId] ?? const <ChatSwitch>[])
      .where((each) => each.pinned ?? false)
      .lastOrNull
      ?.subscription;

  /// Chat [chatId] as words for an agent name it: as the rail does
  /// ([nameShown]).
  String nameTold(int chatId) => chatNameOf(title: nameShown(chatId));

  /// Keeps chat [chatId]'s line of its pin, or, with [pinned] false, of its
  /// unpin, at [at] by [by], naming the subscription it holds it on, one
  /// picked for it that waits included.
  Future<void> _keepPinLine(
    int chatId, {
    required bool pinned,
    required DateTime at,
    required String? by,
  }) => _keepSwitch(
    ChatSwitch(
      chatId: chatId,
      at: at,
      ranOut: false,
      subscription: _goesOnWith(chatId).name,
      pinned: pinned,
      by: by,
    ),
  );

  /// Pins chat [chatId] to the subscription its process runs on, or, with
  /// [pinned] false, unpins it (S221; subscriptions.md, Pin a
  /// subscription): the pin holds it there through every limit, each
  /// waiting for its reset, and no rule moves it; an unpin lets the rules
  /// decide again at once ([pins]). Its row keeps when and by whom; its
  /// line says it: "Pinned to `Second` subscription · by you, 11:12",
  /// "Unpinned from `Second` subscription · by you, 11:14". A pin of a
  /// pinned chat, or an unpin of an unpinned one, changes nothing, but
  /// yours of one its coordinator pinned, which makes the pin yours.
  ///
  /// [by] names who, `coordinator` for its member's (S777); null for you.
  /// Yours always wins over a coordinator's: it neither unpins your pin
  /// ([_keepYourPin]) nor pins again what you unpinned ([_keepYourUnpin]).
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have; `invalid` for an agent that takes no subscription, and for a
  /// coordinator's against yours.
  Future<void> pinSubscription(
    int chatId, {
    required bool pinned,
    String? by,
  }) async {
    await loaded;
    final chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    if (!LaunchRecipe.takesCredential(chat.agentKind)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: '${programNameOf(chat.agentKind)} takes no subscription',
      );
    }
    final changed = await _subscriptionChoices.run(chatId, () async {
      final now = _chats[chatId];
      if (now == null) return false;
      final held = now.pinnedAt != null;
      if (!pinned) {
        if (!held) return false;
        _keepYourPin(chatId, by);
      } else {
        if (held && (now.pinnedBy == null || now.pinnedBy == by)) return false;
        _keepYourUnpin(chatId, by);
      }
      final at = _now().toUtc();
      await _writeRow(
        chatId,
        (row) => row.copyWith(
          pinnedAt: pinned ? at : null,
          pinnedBy: pinned ? by : null,
        ),
        (t) => [t.pinnedAt, t.pinnedBy],
      );
      if (_chats[chatId] case final now?) _announce(now);
      await _keepPinLine(chatId, pinned: pinned, at: at, by: by);
      return true;
    });
    if (!changed) return;
    _log(
      pinned
          ? 'chat $chatId pinned to ${_goesOnWith(chatId).name}'
          : 'chat $chatId unpinned',
    );
    if (!_pins.isClosed) _pins.add(chatId);
  }

  /// Has each chat whose subscription went, with none that stands for it
  /// (S779; Subscriptions.goneOf), say so in one line, once: the one picked
  /// for it while that waits, which its pin holds it on, else the one its
  /// process runs on. A pin there goes with it ([pins]), and its line comes
  /// with that: "The subscription `Second` was removed. This chat runs on
  /// Main from its next start." A pin made since stays: it holds the chat on
  /// Main. One whose login refused its token tells each chat on it, pinned
  /// or not: "Claude refused `Second`'s token. …". A chat a usage limit
  /// holds is told the first of the two sentences alone, as its limit's
  /// rules move it now, or have it wait, in a line of their own.
  /// Called as the subscriptions change, and as the server starts, for one
  /// that went before its chats were told.
  Future<void> leaveGoneSubscriptions() async {
    await loaded;
    for (final chatId in _chats.keys.toList()) {
      final chat = _chats[chatId];
      if (chat == null || !LaunchRecipe.takesCredential(chat.agentKind)) {
        continue;
      }
      final gone = subscriptions?.goneOf(
        chat.agentKind,
        chat.subscriptionPickedAt != null
            ? chat.subscriptionId
            : subscriptionRunning(chatId),
      );
      if (gone == null) continue;
      final (:name, at: goneAt, :refused) = gone;
      final pinnedAt = chat.pinnedAt;
      final pinGoes = pinnedAt != null && !pinnedAt.isAfter(goneAt);
      if (!pinGoes && !refused) continue;
      final told = (_switches[chatId] ?? const <ChatSwitch>[]).any(
        (each) =>
            (each.removed ?? false) &&
            each.subscription == name &&
            !each.at.isBefore(goneAt),
      );
      if (told && !pinGoes) continue;
      // A pin's line comes before the pin goes, which waits for it: a server
      // stopped in between, or that couldn't keep the line, lets go of the
      // pin the next time, with its one line.
      if (!told) {
        final held =
            _moves.recordOf(chatId)?.interruption?.cause ==
            InterruptionCause.usageLimit;
        final kept = await _keepSwitch(
          ChatSwitch(
            chatId: chatId,
            at: _now().toUtc(),
            ranOut: false,
            subscription: name,
            pinned: pinGoes ? false : null,
            removed: true,
            refused: refused ? true : null,
            goesOnWith: held ? null : Subscriptions.main,
          ),
        );
        if (!kept) continue;
      }
      if (pinGoes) {
        await _writeRow(
          chatId,
          (row) => row.copyWith(pinnedAt: null, pinnedBy: null),
          (t) => [t.pinnedAt, t.pinnedBy],
        );
        if (_chats[chatId] case final now?) _announce(now);
      }
      _log(
        'chat $chatId\'s subscription $name is gone'
        '${pinGoes ? ', and its pin with it' : ''}',
      );
      if (pinGoes && !_pins.isClosed) _pins.add(chatId);
    }
  }

  /// Keeps what Claude's own queue holds for [chatId]'s agent as its
  /// process ends for its restart on another subscription (S204), where its
  /// limit's question held it: yours, another agent's and the server's
  /// notes, as each was sent, wait on the server again, ahead of what waits
  /// there, which came after them, in their order, never shown, as a
  /// message hc refused waits ([typeBack]). They go in once its note did,
  /// on its new process; its tails let go of their queued marks
  /// ([_outOfQueue]).
  ///
  /// Each names the ask that typed it, so its terminal's end holds none again
  /// ([_holdUntaken]): the enqueue of a routine's run, or of a resume, tells its
  /// ask nothing.
  Future<void> _takeQueueAlong(int chatId, String terminal) async {
    final asked = {
      for (final ask in _moves.ahead(chatId)?.liveAsks ?? const <m.AskRec>[])
        ask.id: ask.at,
    };
    final queued = [
      for (final (:text, yours: _, :ask) in _outOfQueue(chatId, terminal))
        (text: text, typedAt: asked[ask]),
    ];
    if (queued.isEmpty) return;
    _log(
      'chat $chatId keeps what its queue held, ${queued.length}, for its '
      'new process',
    );
    try {
      await _keepFirst(chatId, queued);
    } on Object catch (error) {
      _log.couldNot('keep chat $chatId\'s queue for its restart', error);
    }
  }

  /// What Claude's own queue holds for chat [chatId]'s agent as [terminal] is to
  /// end, whichever way the chat goes on (S878, S881): each message as it goes in
  /// again, oldest first, and whether it's yours, its tails letting go of it. A
  /// background task's notice goes with its process, and so does one Ruddr
  /// didn't type, as Claude's own `/rate-limit-options` (S220).
  ///
  /// Each is known by its ask, as its line reads ([_queuedAs]), so it goes in as
  /// it was typed, its images' paths with it, which Claude's record of it leaves
  /// out (S919). One with no ask, as a server from before typed it, goes by that
  /// record.
  ///
  /// None whose row stands still, as another agent's held one does until its own
  /// line (S752): it waits again by that row alone, once that terminal ended
  /// ([_backToWaiting]).
  List<({String text, bool yours, int? ask})> _outOfQueue(
    int chatId,
    String terminal,
  ) => [
    for (final (message: _, :text, typed: _, :yours, :ask, :row) in _inQueue(
      chatId,
      terminal,
      letQueueGo?.call(chatId) ?? const <QueuedMessage>[],
    ))
      if (row == null) (text: text, yours: yours, ask: ask?.id),
  ];

  /// Each message of [queue], what Claude's own queue holds for chat [chatId]'s
  /// agent in [terminal], as it goes in again, its picks with it ([_outOfQueue]),
  /// oldest first: whether it's yours, its ask, and its row where that stands
  /// still.
  List<_InQueue> _inQueue(
    int chatId,
    String terminal,
    List<QueuedMessage> queue,
  ) {
    final asks = [
      for (final ask in _moves.ahead(chatId)?.liveAsks ?? const <m.AskRec>[])
        if (ask.terminal == terminal && ask.isTurn && ask.takenAt == null) ask,
    ];
    // Each ask answers for one message, one its line shows queued first.
    m.AskRec? askOf(String words) {
      final (:form, :before) = _formsOf(words);
      final own = asks.where((it) => it.form == form || it.form == before);
      final ask = own.where((it) => it.waiting).firstOrNull ?? own.firstOrNull;
      asks.remove(ask);
      return ask;
    }

    final out = <_InQueue>[];
    void goes(
      QueuedMessage message,
      String words, {
      required String recorded,
      required bool yours,
    }) {
      final ask = askOf(words);
      final typed = ask == null ? null : _typedBy(chatId, ask);
      out.add((
        message: message,
        text: switch (typed) {
          null => recorded,
          (:final text, :final caller, chips: _, sendId: _, pulledBack: _) =>
            caller == null ? text : _wrappedAs(recorded, text),
        },
        typed: typed,
        yours: yours,
        ask: ask,
        row: _heldRow(chatId, ask?.held),
      ));
    }

    for (final message in queue) {
      if (!message.typedAgain) continue;
      for (final other in message.others) {
        if (other == message.ask?.note) continue;
        goes(
          message,
          _queuedAs(chatId, other),
          recorded: other,
          yours: false,
        );
      }
      if (message.item case final item?) {
        goes(
          message,
          takenWords(item) ?? message.text,
          recorded: _sentAgain(chatId, message, item),
          yours: true,
        );
      }
    }
    return out;
  }

  /// [text], another agent's message or one of the server's in Claude's queue,
  /// in the words its ask is known by, as its line proves it ([noteTaken],
  /// [transcriptTakes]).
  String _queuedAs(int chatId, String text) => isTypedNote(text)
      ? _typedText(chatId, text)
      : takenWords(messageItem(id: 'queued', at: _now().toUtc(), text: text)) ??
            text;

  /// Another agent's message [text] in hc's wrapper, as [recorded] has it.
  static String _wrappedAs(String recorded, String text) =>
      switch (hcMessageIn(recorded)) {
        final mail? => recorded.replaceFirst(mail.text, text),
        null => recorded,
      };

  /// Holds what chat [chatId]'s agent in [terminal] was typed and didn't
  /// take before its pause ends that terminal (S699), as it waited: what its
  /// own queue holds, in that order, then what no line of its transcript
  /// shows yet. It waits ahead of what waits already, wakes none, and goes
  /// in as its agent is back. Yours and another agent's show as what waits
  /// does; Ruddr's own never do, as in Claude's queue ([_outOfQueue]).
  Future<void> _takeUntakenAlong(int chatId, String terminal) async {
    // One that was held has its row still, and waits again where it stood
    // once that terminal ended ([_backToWaiting]).
    for (final message in [...?_held[chatId]]) {
      if (message.state != HeldState.typed) continue;
      if (message.wakes) _setWakes(message, false);
    }
    // Those sent straight, oldest first: in its queue, or no line of them shown
    // yet.
    final record = _moves.ahead(chatId);
    final typed = {
      for (final ask in record?.liveAsks ?? const <m.AskRec>[])
        if (ask.terminal == terminal &&
            ask.what == m.Typing.message &&
            ask.held == null &&
            ask.takenAt == null)
          ask.id: ?_typedBy(chatId, ask),
    };
    // Theirs from here, whenever that terminal ends ([_holdUntaken]).
    _takenAlong[chatId] = {...typed.keys};
    final left = [
      for (final MapEntry(key: ask, value: typed) in typed.entries)
        (ask: ask as int?, typed: typed),
    ];
    final line = <({int? ask, _TypedIn typed})>[];
    for (final (:text, :yours, :ask) in _outOfQueue(chatId, terminal)) {
      final known = typed[ask];
      left.removeWhere((it) => it.ask == ask);
      line.add((
        ask: known == null ? null : ask,
        typed: (
          text: known?.text ?? text,
          chips: known?.chips ?? const [],
          caller: known?.caller,
          // Its enqueue proved the app's send typed: none waits for a fate.
          sendId: null,
          pulledBack: known?.pulledBack ?? !yours,
        ),
      ));
    }
    line.addAll(left);
    // Each takes its place at once, the last first: nothing goes past them.
    final places = [
      for (final (:ask, :typed) in line.reversed)
        (
          _takePlace(
            chatId,
            typed.text,
            chips: typed.chips,
            caller: typed.caller,
            sendId: typed.sendId,
            wakes: false,
            pulledBack: typed.pulledBack,
            first: true,
            typedAt: record?.asks.where((it) => it.id == ask).firstOrNull?.at,
          ),
          ask: ask,
          shows: !typed.pulledBack,
        ),
    ].reversed.toList();
    final asks = {for (final (_, :ask, shows: _) in places) ?ask};
    _holdingAsks.addAll({for (final ask in asks) (chatId, ask): null});
    final kept = <int, HeldMessage>{};
    for (final (place, :ask, :shows) in places) {
      try {
        final row = shows
            ? await _holdShown(chatId, place.text, place: place)
            : await _hold(chatId, place.text, place: place);
        if (ask != null) kept[ask] = row;
      } on Object catch (error) {
        _log('could not hold chat $chatId\'s message for its resume: $error');
        // Its ask has it still, one Claude's own queue holds too: its terminal's
        // end holds it ([_holdUntaken]).
        _takenAlong[chatId]?.remove(ask);
      }
    }
    // Those its agent took as their rows were written are in: they wait no more.
    final gone = [
      for (final MapEntry(key: ask, value: line) in _tookMeanwhile(
        chatId,
        asks,
      ).entries)
        if (kept.remove(ask) case final row?) _takenBy(row, line),
    ];
    // On disk with its row, each goes from its ask, which had its words, or its
    // send, for a server after this one: no line takes it from there too.
    for (final it in [...?_moves.recordOf(chatId)?.liveAsks]) {
      if (kept.containsKey(it.id) && (it.said != null || it.queuedAt == null)) {
        _report(chatId, m.WaitsAgain(terminal, ask: it.id));
      }
    }
    await Future.wait(gone);
  }

  /// The asks of each chat whose words its pause took along
  /// ([_takeUntakenAlong]), until its terminal ends: they wait in rows of their
  /// own, so that end holds none of them again ([_holdUntaken]).
  final _takenAlong = <int, Set<int>>{};

  /// Holds each message typed straight into chat [chatId]'s agent whose
  /// terminal ended as its record moved from [before] to [after], and that no
  /// line shows its agent took (S853): from here it goes as any held one does
  /// whose agent ended. Its line, written as it ended, still lets it go; else
  /// it's Not sent where the agent ended for good ([_leaveNotSent]), and waits,
  /// ahead of what came after it, for one that comes back ([_backToWaiting]).
  ///
  /// None whose lane hc hasn't answered yet, which its sender is told of, nor
  /// one held already, as its pause took it along ([_takenAlong]), nor yours its
  /// box was seen to hold, which is Not sent by that ([_leftIn]). One held
  /// already waits again as they do.
  void _holdUntaken(int chatId, m.AgentRecord before, m.AgentRecord after) {
    final live = before.liveTerminal;
    if (live == null ||
        after.liveTerminal?.address == live.address ||
        after.deleted ||
        !_chats.containsKey(chatId)) {
      return;
    }
    final along = _takenAlong.remove(chatId) ?? const {};
    // Those whose line was read as this end was being stored: that waits behind
    // it to be told ([AgentMoves.ahead]).
    final read = {
      for (final ask in _moves.ahead(chatId)?.asks ?? const <m.AskRec>[])
        if (ask.takenAt != null) ask.id,
    };
    final held = _held[chatId] ?? const <HeldMessage>[];
    final untaken = [
      for (final ask in before.liveAsks)
        if (ask.what == m.Typing.message &&
            !along.contains(ask.id) &&
            ask.takenAt == null &&
            !read.contains(ask.id) &&
            ask.queuedAt == null &&
            (ask.phase == m.AskPhase.typed ||
                !_unanswered.containsKey(live.address)) &&
            _heldAgainAs(chatId, ask) == null &&
            !held.any(
              (it) =>
                  it.id == ask.held ||
                  it.sendId != null && it.sendId == ask.send,
            ))
          if (_typedBy(chatId, ask) case final typed?
              when !_isLeftIn(chatId, typed))
            (ask: ask, typed: typed),
    ];
    // Its next terminal is on its way, as on a fresh start or a try on another
    // subscription: neither its end nor a pause has what it held wait again.
    final goesOn = after.stand is! m.Ended && after.stand is! m.Paused;
    if (untaken.isEmpty) {
      if (goesOn && held.any((it) => it.state != HeldState.waiting)) {
        untilReadsOver(_backToWaiting(chatId));
      }
      return;
    }
    // Each takes its place at once, the last first: nothing goes past them.
    final places = [
      for (final (:ask, :typed) in untaken.reversed)
        (
          ask: ask,
          place: _takePlace(
            chatId,
            typed.text,
            chips: typed.chips,
            caller: typed.caller,
            sendId: typed.sendId,
            pulledBack: typed.pulledBack,
            first: true,
            at: ask.at,
          ),
        ),
    ].reversed.toList();
    for (final (:ask, place: _) in places) {
      _holdingAsks[(chatId, ask.id)] = null;
    }
    final ended = after.stand is m.Ended;
    Future<void> holds() async {
      for (final (:ask, :place) in places) {
        try {
          final message = await _hold(
            chatId,
            place.text,
            place: place,
            counted: ended,
            typed: (
              state: HeldState.typed,
              since: _sinceAsked(live, ask),
            ),
          );
          // Its line was read as its row was written: it went in.
          if (_tookMeanwhile(chatId, [ask.id])[ask.id] case final line?) {
            await _takenBy(message, line);
            continue;
          }
          _showHeld(message);
          _report(
            chatId,
            m.HeldAs(live.address, ask: ask.id, held: message.id!),
          );
        } on Object catch (error) {
          _holdingAsks.remove((chatId, ask.id));
          _log('could not hold chat $chatId\'s message as it ended: $error');
        }
      }
    }

    // Waited for as the server stops.
    final holding = _holdingUntaken[chatId] = _write(holds());
    unawaited(
      holding.whenComplete(() {
        if (identical(_holdingUntaken[chatId], holding)) {
          _holdingUntaken.remove(chatId);
        }
      }),
    );
    if (goesOn) untilReadsOver(_backToWaiting(chatId));
  }

  /// When and where [ask] was typed into [live], for the row that has its words
  /// from here.
  _Since _sinceAsked(m.TerminalRec live, m.AskRec ask) => (
    at: ask.at ?? _now(),
    after: live.placeAt(ask.from ?? m.Place.start) ?? TranscriptPlace.start,
    reports: ask.reportsAt,
    midTurn: live.placeAt(ask.midTurnAt),
  );

  /// Each chat's messages being held as their agent's terminal ended
  /// ([_holdUntaken]), which what its end does with all it held waits for.
  final _holdingUntaken = <int, Future<void>>{};

  /// The asks whose messages, in their agent or on their way there, are being
  /// written down, by chat, from before that write begins until it's over and each
  /// row names its ask ([m.HeldAs]): with the line that shows its agent took it, or
  /// till then has it in its queue, once that's read meanwhile ([_wentInBy]). No
  /// row names them till then, so
  /// whoever writes one down looks here after ([_tookMeanwhile]), and before,
  /// whether it's in already ([_hasCome]): as its terminal ended ([_holdUntaken]), as
  /// hc's answer to it was lost ([_keepGoing]), for ↑ ([keepRest]), for a pause
  /// ([_takeUntakenAlong]), and as it goes in again ([_goesAgain]; S1002).
  final _holdingAsks = <(int, int), ({String line, bool queued})?>{};

  /// Ends the writing down of what chat [chatId]'s [asks] typed ([_holdingAsks]):
  /// those its agent took meanwhile, each with its line; [orQueued], those its
  /// queue has too, which no row is to have go in again.
  Map<int, String> _tookMeanwhile(
    int chatId,
    Iterable<int> asks, {
    bool orQueued = false,
  }) => {
    for (final ask in asks)
      if (_holdingAsks.remove((chatId, ask)) case (
        :final line,
        :final queued,
      ) when orQueued || !queued)
        ask: line,
  };

  /// Whether a line of its transcript shows what chat [chatId]'s [ask] typed in its
  /// agent, taken or in its queue, one its record is only now writing among them
  /// ([AgentMoves.ahead]).
  bool _hasCome(int chatId, int? ask) =>
      _moves
          .ahead(chatId)
          ?.asks
          .any(
            (it) => it.id == ask && (it.queuedAt != null || it.takenAt != null),
          ) ??
      false;

  /// Whether [typed] is yours that chat [chatId]'s agent's box still held as the
  /// server stopped watching it go in ([_leftIn]).
  bool _isLeftIn(int chatId, _TypedIn typed) => switch (_leftIn[chatId]) {
    final left? =>
      typed.whose == Whose.yours &&
          left.send == typed.sendId &&
          left.form == _lineOf(chatId, typed.text),
    null => false,
  };

  /// What chat [chatId]'s [ask] typed, sent straight, as it was kept before hc
  /// typed it (S853, S857), whichever server did: another agent's or Ruddr's own
  /// words with it, and yours with no id; yours with their send. Null for a held
  /// one's, which its row has.
  _TypedIn? _typedBy(int chatId, m.AskRec ask) {
    if (ask.held != null) return null;
    if (ask.said case final said?) {
      return (
        text: said.text,
        chips: said.chips,
        caller: said.caller,
        sendId: ask.send,
        pulledBack: said.caller == null && !said.yours,
      );
    }
    return switch (sendOnce.givenOf(ask.send)) {
      final given? => switch (_givenTo(chatId, given)) {
        (:final text, :final chips) => (
          text: text,
          chips: chips,
          caller: null,
          sendId: ask.send,
          pulledBack: false,
        ),
      },
      null => null,
    };
  }

  /// [message], yours, of Claude's queue, its queued [item], as
  /// [_takeQueueAlong] keeps it for [chatId]'s new process: as it was sent,
  /// but one whose images [item] names (S72), which is its words and their
  /// paths, as it was sent first ([ChatImages.messageWith]), its
  /// placeholders, Claude's own, and a goal's or a loop's paths by their
  /// places (S790) left out; and one Claude's box joined to
  /// another's (L103), yours alone, as Up gives it back, the others kept
  /// before it. An ask of yours goes whole, what went with it after it, as its
  /// new process has none of it ([QueuedMessage.ask]; S900).
  String _sentAgain(int chatId, QueuedMessage message, ChatItem item) {
    if (message.ask case (:final whole, note: _)) return whole;
    final ids = item.images ?? const <String>[];
    if (ids.isEmpty && message.joined.isEmpty) return message.text;
    final String words;
    final store = images;
    if (message.joined.isNotEmpty) {
      words = item.text ?? '';
    } else {
      final sent = withoutImageMarks(message.text, _programOf(chatId)).words;
      words = store?.readBack(chatId, sent).text ?? sent;
    }
    if (ids.isEmpty || store == null) return words;
    return ChatImages.messageWith(words, [
      for (final id in ids) store.pathOf(chatId, id),
    ]);
  }

  /// Records that [chatId]'s agent came back at [at] on the subscription its
  /// row names, on what it runs on (S204): the switch's line. A pick that
  /// waited for it is taken then (S221).
  Future<void> _recordSwitch(int chatId, {required DateTime at}) async {
    final chat = _chats[chatId];
    if (chat == null) return;
    final runsOn = runsOnOf(chatId);
    await _keepSwitch(
      ChatSwitch(
        chatId: chatId,
        at: at,
        ranOut: false,
        subscription: _subscriptionName(chat.agentKind, chat.subscriptionId),
        model: runsOn?.model,
        effort: runsOn?.effort,
      ),
    );
    if (_chats[chatId]?.subscriptionPickedAt == null) return;
    await _writeRow(
      chatId,
      (row) => row.copyWith(subscriptionPickedAt: null),
      (t) => [t.subscriptionPickedAt],
    );
    if (_chats[chatId] case final now?) _announce(now);
  }

  /// Keeps [record], one of its chat's switch lines, and tells its
  /// watchers its line. One met in a turn a message of yours in one of the
  /// chat's threads started is that thread's too ([_threadOf]; S549), and a
  /// usage limit's first refusal names itself as that limit's
  /// ([ChatSwitch.limitId]; S855). Whether it was kept: a failure is logged.
  Future<bool> _keepSwitch(ChatSwitch record) async {
    final ChatSwitch kept;
    try {
      kept = await withSession((db) async {
        final row = await ChatSwitch.db.insertRow(
          db,
          record.copyWith(threadId: _threadOf(record)),
        );
        return row.ranOut && row.limitId == null
            ? ChatSwitch.db.updateRow(db, row.copyWith(limitId: row.id))
            : row;
      });
    } on Object catch (error) {
      _log('could not record chat ${record.chatId}\'s switch line: $error');
      return false;
    }
    final lines = _switches[record.chatId] ??= [];
    _tellSwitches(record.chatId, () => lines.add(kept));
    return true;
  }

  /// The chat's thread whose turn [record] was met in, about to be kept
  /// (S549; [ChatSwitch.threadId]): a limit's, the thread its chat's rail's
  /// tail routes the turn it read the limit in to ([threadRunning]); a
  /// wait's, an answer's or a switch's, its chat's latest limit's, while
  /// the turn that limit stopped goes on there: its thread's run begun by
  /// then still open ([ThreadIndex.spansOf]), as Claude's goes on across
  /// its new process before that process's tail reads it; or cut short
  /// by a failure's end, waiting for Ruddr's resume to go on with it, as
  /// its tail routes it ([threadRunning]), as Codex's failed task ends it.
  /// None for one met in a turn of the chat's, nor for a pin, a pick or a
  /// removal, which came from outside its turns.
  int? _threadOf(ChatSwitch record) {
    final chatId = record.chatId;
    if (_besideTurns(record)) return null;
    final running = threadRunning?.call(chatId);
    if (record.ranOut) return running;
    final limit = _switches[chatId]?.where((each) => each.ranOut).lastOrNull;
    final threadId = limit?.threadId;
    if (limit == null || threadId == null) return null;
    final open = (threads?.spansOf(chatId) ?? const <ThreadSpan>[]).any(
      (span) =>
          span.threadId == threadId &&
          span.kind == ThreadSpanKind.turn &&
          span.end == null &&
          !span.at.isAfter(limit.at),
    );
    return open || running == threadId ? threadId : null;
  }

  /// Whether [record] came from outside its chat's turns: a pin or a pick,
  /// which you made, or its subscription's going (S779).
  static bool _besideTurns(ChatSwitch record) =>
      record.pinned != null || record.picked != null || record.removed != null;

  /// Has [change] change chat [chatId]'s switch lines, and tells its watchers
  /// what it changed of those drawn ([_drawnSwitches]): each line that is new
  /// or says something else, and its thread's copy, marked with it, for one
  /// met in a thread's turn (S549); and each that's drawn nowhere now. A
  /// limit told again tells none (L689).
  void _tellSwitches(int chatId, void Function() change) {
    final wasIn = _drawnEverywhere(chatId);
    change();
    final isIn = _drawnEverywhere(chatId);
    if (!_liveLines.isClosed) {
      for (final (:line, :threadId) in isIn) {
        if (wasIn.any(
          (was) => identical(was.line, line) && was.threadId == threadId,
        )) {
          continue;
        }
        final drawn = _switchLine(line);
        _liveLines.add((
          chatId: chatId,
          line: threadId == null ? drawn : drawn.copyWith(threadId: threadId),
        ));
      }
    }
    if (_linesGone.isClosed) return;
    final ids = {for (final each in isIn) _switchLine(each.line).id};
    final gone = {for (final each in wasIn) _switchLine(each.line).id};
    for (final id in gone.difference(ids)) {
      _linesGone.add((chatId: chatId, id: id));
    }
  }

  /// Chat [chatId]'s switch lines where each is drawn, oldest first: in the
  /// chat, and in the thread it was met in after it (S549).
  List<({ChatSwitch line, int? threadId})> _drawnEverywhere(int chatId) {
    final inChat = _drawnSwitches(chatId).toSet();
    final inThreads = {
      for (final each in _switches[chatId] ?? const <ChatSwitch>[])
        ?each.threadId,
    }.expand((threadId) => _drawnSwitches(chatId, threadId: threadId)).toSet();
    return [
      for (final each in _switches[chatId] ?? const <ChatSwitch>[]) ...[
        if (inChat.contains(each)) (line: each, threadId: null),
        if (inThreads.contains(each)) (line: each, threadId: each.threadId),
      ],
    ];
  }

  /// Chat [chatId]'s switch lines that are drawn, oldest first, or, with
  /// [threadId], those met in that thread's turns: each usage limit once
  /// ([limitsOnce]; L689).
  List<ChatSwitch> _drawnSwitches(int chatId, {int? threadId}) => limitsOnce([
    for (final each in _switches[chatId] ?? const <ChatSwitch>[])
      if (threadId == null || each.threadId == threadId) each,
  ]);

  /// [record]'s line in its chat (S204): a limit's, under the id of the
  /// transcript's line it takes the place of, else `limit:<id>`; a
  /// switch's, `switch:<id>`; an answer's (S182), Ruddr's information line
  /// in the agent's run, `answer:<id>`.
  static ChatItem _switchLine(ChatSwitch record) => switch (record.answer) {
    final answer? => ChatItem(
      id: 'answer:${record.id}',
      kind: ChatItemKind.notice,
      text: answeredLine(answer),
      truncated: false,
      running: false,
      queued: false,
      at: record.at,
    ),
    null => _limitOrSwitchLine(record),
  };

  static ChatItem _limitOrSwitchLine(ChatSwitch record) => ChatItem(
    id: record.ranOut
        ? record.line ?? 'limit:${record.id}'
        : 'switch:${record.id}',
    kind: record.ranOut
        ? ChatItemKind.limitReached
        : record.waitsFor != null
        ? ChatItemKind.limitWait
        : record.pinned != null ||
              (record.picked ?? false) ||
              (record.removed ?? false)
        ? ChatItemKind.subscriptionChoice
        : ChatItemKind.switchedSubscription,
    subscriptionLine: SubscriptionLine(
      subscription: record.subscription,
      window: record.window,
      resetsAt: record.resetsAt,
      runsOn: switch ((record.model, record.effort)) {
        (final model?, final effort?) => RunsOn(model: model, effort: effort),
        _ => null,
      },
      pinned: record.pinned,
      picked: record.picked,
      removed: record.removed,
      refused: record.refused,
      goesOnWith: record.goesOnWith,
      by: record.by,
      waitsFor: record.waitsFor,
      goesOnAt: record.goesOnAt,
      // A limit's or a wait's, on a model's own week (S502).
      model: record.window == UsageWindowKind.model ? record.model : null,
    ),
    truncated: false,
    running: false,
    queued: false,
    at: record.at,
  );

  /// The lines of [chatId]'s switches at a limit (S204), oldest first, each
  /// limit once (L689).
  List<ChatItem> switchLinesOf(int chatId) => [
    for (final each in _drawnSwitches(chatId)) _switchLine(each),
  ];

  /// The lines of [chatId]'s switches at a limit met in the turns its
  /// thread [threadId] ran (S549; [ChatSwitch.threadId]), oldest first,
  /// each marked with it: the thread's copies of those its chat shows too,
  /// a limit's in place of the agent's own line of it, as the chat's, and
  /// once there (L689).
  List<ChatItem> switchLinesIn(int chatId, int threadId) => [
    for (final each in _drawnSwitches(chatId, threadId: threadId))
      _switchLine(each).copyWith(threadId: threadId),
  ];

  /// Chat [chatId]'s usage limits that no thread was recorded for (S549;
  /// [ChatSwitch.threadId]), oldest first, as one kept before a limit's
  /// thread was, or met while its rail's tail was down: each limit's line,
  /// and the lines of its wait, its switch and its answer after it, up to
  /// the chat's next limit, none recorded for a thread either. A thread's
  /// page takes each whose transcript line it holds, in that line's place,
  /// with those of the lines after it that came before its agent's words
  /// went on with its turn. One from outside its turns is none
  /// ([_besideTurns]).
  List<({ChatItem limit, List<ChatItem> after})> unplacedLimitsOf(
    int chatId,
  ) {
    final limits = <({ChatItem limit, List<ChatItem> after})>[];
    List<ChatItem>? after;
    for (final each in _switches[chatId] ?? const <ChatSwitch>[]) {
      if (each.ranOut) {
        after = null;
        if (each.line != null && each.threadId == null) {
          limits.add((limit: _switchLine(each), after: after = []));
        }
      } else if (each.threadId == null && !_besideTurns(each)) {
        after?.add(_switchLine(each));
      }
    }
    return limits;
  }

  /// The ids of the lines of chat [chatId]'s transcripts its usage limits'
  /// lines take the place of (S204), the agent's own words of each limit:
  /// a notice its agent wrote after one of them, as Claude's informational
  /// line, draws nothing (S549; TranscriptService.limitLines).
  Set<String> limitLinesOf(int chatId) => {
    for (final each in _switches[chatId] ?? const <ChatSwitch>[])
      if (each.ranOut) ?each.line,
  };

  /// Keeps a line of your housekeeping (S358): what [kind] changed for chat
  /// [chatId]'s agent's call, now, once it succeeded, its line told to its
  /// watchers as a switch's is. [toName] is the name the chat or project
  /// showed just before, a made project's folder, null for its own chat;
  /// [toChatId] the chat it changed; [text] the new name, the colour or
  /// the note's title. One
  /// the database refuses is logged, and the change stands without it.
  Future<void> keepHouseLine(
    int chatId,
    ChatItemKind kind, {
    String? toName,
    int? toChatId,
    String? text,
  }) async {
    // A chat deleted keeps none (§19, Delete).
    if (!_chats.containsKey(chatId)) return;
    final HouseLine kept;
    try {
      kept = await withSession(
        (db) => HouseLine.db.insertRow(
          db,
          HouseLine(
            chatId: chatId,
            at: _now().toUtc(),
            kind: kind,
            toName: toName,
            toChatId: toChatId,
            text: text,
          ),
        ),
      );
    } on Object catch (error) {
      _log('could not record chat $chatId\'s housekeeping line: $error');
      return;
    }
    // A chat deleted meanwhile keeps none.
    if (!_chats.containsKey(chatId)) {
      await withSession((db) => HouseLine.db.deleteRow(db, kept));
      return;
    }
    (_houseLines[chatId] ??= []).add(kept);
    if (!_liveLines.isClosed) {
      _liveLines.add((chatId: chatId, line: _houseLine(kept)));
    }
  }

  /// [record]'s line in its chat (S358), `house:<id>`.
  static ChatItem _houseLine(HouseLine record) => ChatItem(
    id: 'house:${record.id}',
    kind: record.kind,
    toName: record.toName,
    toChatId: record.toChatId,
    text: record.text,
    truncated: false,
    running: false,
    queued: false,
    at: record.at,
  );

  /// The lines of your housekeeping [chatId]'s agent did on your ask
  /// (S358), oldest first.
  List<ChatItem> houseLinesOf(int chatId) => [
    for (final each in _houseLines[chatId] ?? const <HouseLine>[])
      _houseLine(each),
  ];

  /// The lines of [chatId]'s runs of tries of a lost connection or
  /// capacity (S244; agents.md, Auto resume, In the chat, once), oldest
  /// first: one each, where its turn stopped.
  List<ChatItem> lostConnectionLinesOf(int chatId) => [
    for (final run in _lostConnections[chatId] ?? const <ChatLostConnection>[])
      lostConnectionLine(run),
  ];

  /// Chat [chatId]'s latest run of tries of a lost connection or capacity
  /// (S244), going on or ended; null for none.
  ChatLostConnection? latestLostConnectionOf(int chatId) =>
      _lostConnections[chatId]?.lastOrNull;

  /// Chat [chatId]'s run of tries of a lost connection or capacity that
  /// Ruddr still tries (S244); null for none.
  ChatLostConnection? lostConnectionOf(int chatId) =>
      switch (_lostConnections[chatId]?.lastOrNull) {
        final run? when run.endedAt == null => run,
        _ => null,
      };

  /// Keeps [run], one of its chat's runs of tries (S244), as it is now: a
  /// new one added, the one that stopped at its time replaced. Its line
  /// goes to its watchers at once, in place of what it said before; its
  /// write follows the chat's writes before it, and completes the future.
  Future<void> keepLostConnection(ChatLostConnection run) {
    final chatId = run.chatId;
    // A chat deleted keeps none.
    if (_chats[chatId] == null) return Future<void>.value();
    final runs = _lostConnections[chatId] ??= [];
    final index = runs.indexWhere((each) => each.since == run.since);
    final kept = index < 0 ? run : run.copyWith(id: run.id ?? runs[index].id);
    if (index < 0) {
      runs.add(kept);
    } else {
      runs[index] = kept;
    }
    if (!_liveLines.isClosed) {
      _liveLines.add((chatId: chatId, line: lostConnectionLine(kept)));
    }
    final before = _lostConnectionWrites[chatId] ?? Future<void>.value();
    final write = before.then(
      (_) => _writeLostConnection(chatId, since: kept.since),
    );
    _lostConnectionWrites[chatId] = write;
    return write;
  }

  /// Writes chat [chatId]'s run of tries that stopped at [since] as it is
  /// by now (S244): added the first time, its id kept on it from then.
  Future<void> _writeLostConnection(
    int chatId, {
    required DateTime since,
  }) async {
    int indexIn(List<ChatLostConnection>? runs) =>
        runs?.indexWhere((each) => each.since == since) ?? -1;
    final runs = _lostConnections[chatId];
    final index = indexIn(runs);
    if (runs == null || index < 0) return;
    final run = runs[index];
    try {
      if (run.id != null) {
        await withSession((db) => ChatLostConnection.db.updateRow(db, run));
        return;
      }
      final added = await withSession(
        (db) => ChatLostConnection.db.insertRow(db, run),
      );
      // What changed meanwhile stays, for the next write: the id is its.
      final now = _lostConnections[chatId];
      final at = indexIn(now);
      if (now != null && at >= 0) now[at] = now[at].copyWith(id: added.id);
    } on Object catch (error) {
      _log('could not record chat $chatId\'s lost connection: $error');
    }
  }

  /// Ends chat [chatId]'s run of tries that stopped at [run], its id, for
  /// [why], at [at], else now (S244): at once, so what's read or asked
  /// after finds it ended; nothing when that run ended already, whatever
  /// run goes on now. One that got through [onTry], a try's turn, says
  /// when that try went in and which it was; one that got through on a
  /// turn of yours names no try. Its write follows ([keepLostConnection]).
  Future<void> endLostConnection(
    int chatId,
    LostConnectionEnd why, {
    required DateTime run,
    DateTime? at,
    bool onTry = false,
  }) {
    final open = lostConnectionOf(chatId);
    if (open == null || open.since != run) return Future<void>.value();
    _turnsInRun.remove(chatId);
    final back = why == LostConnectionEnd.back && onTry;
    return keepLostConnection(
      open.copyWith(
        endedAt: (at ?? _now()).toUtc(),
        endedFor: why,
        backAt: back ? open.lastTryAt : null,
        backOn: back ? open.tries : null,
      ),
    );
  }

  /// A turn began in chat [chatId], as its transcript tells it, in its
  /// order (S244; AutoResume): begun while a run of tries goes on, it's
  /// that run's, a turn of yours until Ruddr's resume is read in it
  /// ([turnInRunIsTry]); begun with none, it has none, whatever begins
  /// after it.
  void turnBeganInRun(int chatId) {
    if (lostConnectionOf(chatId) case final run?) {
      _turnsInRun[chatId] = (run: run.since, isTry: false);
    } else {
      _turnsInRun.remove(chatId);
    }
  }

  /// Chat [chatId]'s turn under way in its run of tries is Ruddr's try:
  /// its resume began it (S244).
  void turnInRunIsTry(int chatId) {
    if (turnInRunOf(chatId) case (:final run, isTry: false)) {
      _turnsInRun[chatId] = (run: run, isTry: true);
    }
  }

  /// Chat [chatId]'s turn under way ended, failed (S244): its run goes on.
  void turnEndedInRun(int chatId) => _turnsInRun.remove(chatId);

  /// The turn under way in chat [chatId]'s run of tries that goes on
  /// (S244): whether it's a try; null for none, as between tries, or one
  /// whose run ended.
  ({DateTime run, bool isTry})? turnInRunOf(int chatId) {
    final turn = _turnsInRun[chatId];
    final run = lostConnectionOf(chatId);
    return turn != null && run != null && turn.run == run.since ? turn : null;
  }

  /// Ends chat [chatId]'s run of tries as Ruddr's stop key goes, before it
  /// does (S244; rule 1): the stop button's, interrupted, while a turn is
  /// under way in it, a try's or yours: the run that turn began in, by its
  /// id. Between tries it stops nothing: the run goes on, as its interruption
  /// does.
  void _stopEndsRun(int chatId) {
    if (turnInRunOf(chatId) case (:final run, isTry: _)) {
      unawaited(
        endLostConnection(chatId, LostConnectionEnd.interrupted, run: run),
      );
    }
  }

  /// Ends chat [chatId]'s run of tries under the name of [move], an action
  /// that drops its interruption, as it's stored and before its effects
  /// run (S244; rule 1): any pause, paused, or archived for an archive's;
  /// Archive; your Start fresh, fresh; Stop, ended: the run that goes on
  /// as it's asked, by its id. The role's Start fresh, and a routine's,
  /// waits for a rest, which its interruption's drop ends it at.
  void _moveEndsRun(int chatId, m.AgentMove move) {
    final why = switch (move) {
      m.Pause(why: m.PauseCause.archive) ||
      m.Archive() => LostConnectionEnd.archived,
      m.Pause() => LostConnectionEnd.paused,
      m.StartFresh(byRole: false, forRoutine: false) => LostConnectionEnd.fresh,
      m.Stop() => LostConnectionEnd.ended,
      _ => null,
    };
    if (why == null) return;
    if (lostConnectionOf(chatId) case final run?) {
      unawaited(endLostConnection(chatId, why, run: run.since));
    }
  }

  /// [run]'s line in its chat (S244): Ruddr's, at its turn's stop, with id
  /// `lost:<its stop's milliseconds>`, which it has before it's written.
  static ChatItem lostConnectionLine(ChatLostConnection run) => ChatItem(
    id: 'lost:${run.since.millisecondsSinceEpoch}',
    kind: ChatItemKind.lostConnection,
    lostConnection: LostConnectionLine(
      cause: run.cause,
      since: run.since,
      tries: run.tries,
      words: run.words,
      wordsAt: run.wordsAt,
      backAt: run.backAt,
      backOn: run.backOn,
      endedAt: run.endedAt,
      endedFor: run.endedFor,
    ),
    truncated: false,
    running: false,
    queued: false,
    at: run.since,
  );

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
      _log.couldNot('read chat $chatId\'s launch from its transcript', error);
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
  /// handover, once its turn has ended, and once hc lost it. Its model and
  /// effort are the newest word of them, whoever says it (S989): Claude's
  /// status line's, its terminal's labels, which name what you picked or
  /// typed at its rest and which hc keeps on a terminal it lost, but there its
  /// transcript's latest reply where that came after them, as one made while
  /// the server was away ([_lastLabelled]); the others' transcripts hold a
  /// pick as well as a turn, so theirs is their newest line. The permission
  /// mode is its transcript's. One that follows a tab leaves it as its session
  /// does ([_leavesTab]). A choice no source names stays as kept.
  /// A failed read is logged, and what was read is kept. What a session
  /// started with its model or its effort unnamed first names is its
  /// agent's own (S98). Each read follows the one before it, and a launch
  /// of the chat waits for it, as does all that goes by what it ran on
  /// ([ranOnRead]), and nothing of any other chat (S987): its row takes what
  /// it says as it's read.
  Future<void> _keepChoices(int chatId) {
    // As its terminal's labels stand now: hc is asked to take one it lost
    // away while this read waits (S104).
    final labelled = _lastLabelled(chatId);
    return _choiceReads.run(chatId, () => _readChoices(chatId, labelled));
  }

  /// What the labels of chat [chatId]'s terminal name its agent runs on, its
  /// live one's or its last one's while hc keeps it (S989; [_Labelled]); null
  /// for an agent whose hooks label nothing ([AgentProgram.labelsRunsOn]), and
  /// for one never labelled.
  _Labelled? _lastLabelled(int chatId) {
    final chat = _chats[chatId];
    final record = _moves.recordOf(chatId);
    final last = (record?.liveTerminal ?? record?.latestTerminal)?.address;
    final terminal = gateway.terminals[last];
    if (chat == null ||
        terminal == null ||
        chatIdOf(terminal) != chatId ||
        !(programOf(chat.agentKind)?.labelsRunsOn ?? false)) {
      return null;
    }
    return switch (_labelledRunsOn(terminal.labels)) {
      (:final model, :final effort) => (
        model: model,
        effort: effort,
        at: switch (terminal.labels[LaunchRecipe.modelAtLabel]) {
          final at? => DateTime.tryParse(at),
          null => null,
        },
        leads: _stateOf(chatId).hcAddress == terminal.address,
      ),
      null => null,
    };
  }

  /// Done once what chat [chatId]'s agent last ran on is known (S987): once
  /// the reads of it under way are in ([_keepChoices]), as after the PC
  /// restarts, till when its row says what it last kept. What goes by its
  /// model or its effort, as a pick that may change nothing, or whether its
  /// plan or its model's own week has room, waits for this, as its launch
  /// does, and for no other chat's.
  Future<void> ranOnRead(int chatId) => _choiceReads.idleOf(chatId);

  /// Whether what chat [chatId]'s agent last ran on is still being read
  /// ([ranOnRead]).
  bool ranOnUnread(int chatId) => !_choiceReads.isIdleOf(chatId);

  /// The chats' reads of the choices their agents last ran with
  /// ([_keepChoices]), one after another for each: a launch builds on what
  /// they keep (S216).
  final _choiceReads = KeyedSerial<int>('choice reads');

  /// The writes of what the chats run on ([_writeRunsOn]), one after
  /// another for each chat (S216).
  final _runsOnWrites = KeyedSerial<int>('runs on');

  /// The writes of the chats' rows not awaited where they're made, and those
  /// of their rules and their tokens' files ([_writeRules], [_credentialOf]),
  /// which [close] waits for (S216, S957): the next start reads what this one
  /// kept, and nothing is written behind it.
  final _writes = <Future<void>>{};

  /// Keeps [write] among [_writes] until it's done, a failure going to
  /// [onError]; done with it, with no error.
  Future<void> _write(
    Future<Object?> write, {
    void Function(Object error)? onError,
  }) {
    final done = write.then<void>(
      (_) {},
      onError: (Object error) => onError?.call(error),
    );
    _writes.add(done);
    unawaited(done.whenComplete(() => _writes.remove(done)));
    return done;
  }

  /// Writes on [chatId]'s row what it runs on, its model, effort and
  /// permission mode and that its launch kept them, once the write of them
  /// before it for the chat ended, as memory holds them as the write goes
  /// (S216): a write that waited, for its session or its turn, writes what
  /// came meanwhile, a launch's pick among it, so it never takes back a
  /// newer one, and the row ends on what memory holds last. [failure] is
  /// logged with a failed write's error. Done once written, or failed,
  /// among [_writes].
  Future<void> _writeRunsOn(int chatId, {required String failure}) => _write(
    _runsOnWrites.run<void>(chatId, () async {
      if (_chats[chatId] == null) return;
      await withSession<Chat?>((db) async {
        final chat = _chats[chatId];
        if (chat == null) return null;
        return Chat.db.updateRow(
          db,
          chat,
          columns: (t) => [
            t.model,
            t.effort,
            t.permissionMode,
            t.launchKept,
            t.followsTab,
            t.followsKept,
          ],
        );
      });
    }),
    onError: (error) => _log('$failure: $error'),
  );

  /// The read and the keep [_keepChoices] runs, its terminal's labels naming
  /// [labelled] as it was asked.
  Future<void> _readChoices(int chatId, _Labelled? labelled) async {
    final chat = _chats[chatId];
    if (chat == null) return;
    LaunchChoices read = (model: null, effort: null, permissionMode: null);
    if (launchInTranscript case final named?) {
      try {
        // From where its launch resumed its session's transcript (L274).
        final record = _moves.recordOf(chatId);
        read = await named(
          chatId,
          after: (record?.liveTerminal ?? record?.latestTerminal)?.resumedAt,
          since: labelled?.at,
        );
      } on Object catch (error) {
        _log(
          'could not read chat $chatId\'s choices from its transcript: '
          '$error',
        );
      }
    }
    // The newer of the two (S989). A reply that names its model alone runs at
    // the effort its labels name for that model, never at another's.
    final byLabels = labelled != null && (labelled.leads || read.model == null);
    final model = byLabels ? labelled.model : read.model;
    final sameModel =
        labelled != null &&
        model != null &&
        _modelId(chat.agentKind, model) ==
            _modelId(chat.agentKind, labelled.model);
    final effort = byLabels
        ? labelled.effort
        : read.effort ?? (sameModel ? labelled.effort : null);
    final before = _chats[chatId];
    if (before != null) _toldOwn(before, model: model, effort: effort);
    // Known for its newest: by its time beside its labels', or as the last
    // line of a transcript that holds every one.
    final newest = labelled == null
        ? !(programOf(chat.agentKind)?.labelsRunsOn ?? false)
        : labelled.at != null;
    final keeping = _keepChosen(
      chatId,
      model: model,
      effort: effort,
      permissionMode: read.permissionMode,
      leavesTab:
          newest &&
          before != null &&
          model != null &&
          _leavesTab(before, model),
    );
    // In memory by now: its row says it, where it said another (S987).
    if (_chats[chatId] case final now?
        when now.model != before?.model || now.effort != before?.effort) {
      _announce(now);
    }
    await keeping;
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
    final read = await readToSettle<LaunchChoices>(
      () => launchNamedIn(chat.agentKind, path),
      failed: (error) {
        _log('could not read the choices of chat $chatId\'s session: $error');
        return (model: null, effort: null, permissionMode: null);
      },
    );
    final now = _chats[chatId];
    if (now == null) return;
    await _keepChosen(
      chatId,
      model: now.model ?? read.model,
      effort: now.effort ?? read.effort ?? commandLine?.effort,
      permissionMode: now.permissionMode ?? read.permissionMode,
    );
  }

  /// The choices the command line of process [pid], a [kind] agent running
  /// outside the app, names (LaunchRecipe.choicesIn), as the system's
  /// reader reads it (S271); null when it can't be read, as once it ended.
  LaunchChoices? _commandLineOf(AgentKind kind, int pid) =>
      switch (outside?.commandOf(pid)) {
        final command? => LaunchRecipe.choicesIn(kind, command),
        null => null,
      };

  /// Keeps [model], [effort] and [permissionMode] on [chatId]'s row, each
  /// one that is null staying as kept, and following no tab from here where it
  /// [leavesTab]: in memory now, then on disk, the write awaited, and a failed
  /// one logged.
  Future<void> _keepChosen(
    int chatId, {
    required String? model,
    required String? effort,
    required String? permissionMode,
    bool leavesTab = false,
  }) async {
    final chat = _chats[chatId];
    if (chat == null) return;
    final kept = chat.copyWith(
      model: model ?? chat.model,
      effort: effort ?? chat.effort,
      permissionMode: permissionMode ?? chat.permissionMode,
      launchKept: true,
      followsTab: leavesTab ? null : chat.followsTab,
      followsKept: leavesTab ? true : chat.followsKept,
    );
    if (chat.launchKept &&
        kept.model == chat.model &&
        kept.effort == chat.effort &&
        kept.permissionMode == chat.permissionMode) {
      return;
    }
    _chats[chatId] = kept;
    await _writeRunsOn(
      chatId,
      failure: 'could not keep chat $chatId\'s choices',
    );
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

  /// Keeps what [chatId]'s live agent runs on as its terminal's labels
  /// name it, for an agent whose hooks label it, as Claude's status line
  /// does (S48; AgentProgram.labelsRunsOn), at once as they change (S85): a
  /// launch that named none, and a pick or a `/model` typed into its
  /// session alike ([runsOnRead]).
  void _keepLabelled(HcTerminal terminal, int chatId) {
    final chat = _chats[chatId];
    if (chat == null ||
        !(programOf(chat.agentKind)?.labelsRunsOn ?? false) ||
        !terminal.live ||
        !_isTheChats(terminal)) {
      return;
    }
    if (_labelledRunsOn(terminal.labels) case (:final model, :final effort)) {
      runsOnRead(chatId, model: model, effort: effort);
    }
  }

  /// What [labels], a terminal's, name its agent runs on, as Claude's
  /// status line labels them (S48; StatusLines): its model, and its
  /// effort, or none ([noEffort]) where they name its model alone, as the
  /// line does for a model that takes none, its empty effort's label gone
  /// (S324); null for labels that name no model. The line's own word
  /// alone, not the model lists: a `/model` you type reaches the row while
  /// Claude's list is unread too.
  static ({String model, String effort})? _labelledRunsOn(
    Map<String, String> labels,
  ) => switch (labels[LaunchRecipe.modelLabel]) {
    final model? => (
      model: model,
      effort: labels[LaunchRecipe.effortLabel] ?? noEffort,
    ),
    null => null,
  };

  /// Keeps on chat [chatId]'s row the session its launch names (S218;
  /// §8.6, a resume comes back as the session ran): its record's latest
  /// terminal's `ruddr.session`, live or finished while hc keeps it, as
  /// after WSL restarts, and labelled with the chat, at once as it names
  /// one, and again as it names another, as a `/clear` does, as
  /// [_keepLabelled] keeps what it runs on.
  /// That's the one each launch of the chat but a fresh one resumes
  /// ([_runLaunch]): a pause's resume, a relaunch, a move onto a newer
  /// version, a switch to another subscription, a restart. Nothing from
  /// the terminal a Start fresh or its Undo ends, which name the session
  /// they go to themselves ([undoFresh]), nor from one ended before it;
  /// nor for a second agent on a session another chat had first (§8.5).
  /// In memory now, then on its row, each write after the one before; a
  /// failed one is logged, and its record's next store writes it
  /// ([_sessionOwed]).
  void _keepNamed(int chatId) {
    final record = _moves.recordOf(chatId);
    final latest = record?.latestTerminal;
    if (latest == null) return;
    if (record!.openMove case m.MoveRec(
      kind: m.MoveKind.fresh || m.MoveKind.undo,
      :final stops,
    ) when stops == latest.address || !latest.live) {
      return;
    }
    // At that address, hc's terminal labelled with this chat, which a core
    // started since may give another's.
    final terminal = gateway.terminals[latest.address];
    final session = terminal?.labels['ruddr.session'];
    if (session == null ||
        chatIdOf(terminal!) != chatId ||
        _sessionsNamed[latest.address] == session ||
        _secondFor(terminal) != null) {
      return;
    }
    _sessionsNamed[latest.address] = session;
    final chat = _chats[chatId];
    if (chat == null || chat.sessionId == session) return;
    _chats[chatId] = chat.copyWith(sessionId: session);
    _log('chat $chatId runs session $session');
    final write = (_namedWrites[chatId] ?? Future<void>.value()).then((
      _,
    ) async {
      // As the row holds it in memory then, and again while memory moved
      // on as it went: a write of the row's own that went in meanwhile,
      // as Undo's, never lies under this one's.
      String? written;
      for (;;) {
        final now = _chats[chatId];
        if (now == null || now.sessionId == written) return;
        try {
          await withSession(
            (db) => Chat.db.updateRow(db, now, columns: (t) => [t.sessionId]),
          );
          written = now.sessionId;
          _sessionOwed.remove(chatId);
        } on Object catch (error) {
          // Its record's next store writes it, as memory holds it then.
          _sessionOwed.add(chatId);
          _log('could not keep chat $chatId\'s session $session: $error');
          return;
        }
      }
    });
    _namedWrites[chatId] = write;
    unawaited(
      write.whenComplete(() {
        if (identical(_namedWrites[chatId], write)) {
          _namedWrites.remove(chatId);
        }
      }),
    );
  }

  /// Keeps [model], [effort] and [permissionMode] as [chatId]'s launch's:
  /// in memory now, then on its row.
  void _keepLaunch(
    int chatId, {
    required String? model,
    required String? effort,
    required String? permissionMode,
  }) {
    _chats[chatId] = _chats[chatId]!.copyWith(
      model: model,
      effort: effort,
      permissionMode: permissionMode,
      launchKept: true,
    );
    unawaited(
      _writeRunsOn(chatId, failure: 'could not keep chat $chatId\'s launch'),
    );
  }

  /// Resumes chat [chatId]'s agent (§21), for [why]: its record asks it,
  /// and its launch runs ([_runLaunch]) with the §8 recipe and its session,
  /// in its folder, with its role's instructions (§19), a member as a child
  /// of its coordinator's terminal while that runs. Returns its agent once
  /// hc answered; readiness follows on the fleet, and what the chat held
  /// goes in once it is ready. A second resume while one runs shares it; a
  /// chat whose agent is live returns that agent; one pausing resumes once
  /// paused (rule 4). One of Ruddr's own while Pause all stands leaves it
  /// paused, held for Resume all (S696), and one that answers a [pull] of
  /// it brings nobody back once a later one was made (S776). When hc's
  /// answer is lost, the chat waits for hc to report its terminal, as a
  /// launch's does (§12.3).
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `stopped` for one that ended, is archived, or has no
  /// session to resume; `running` while a rename holds its project; and
  /// what hc refuses.
  Future<AgentView> resume(
    int chatId, {
    m.ResumeCause why = m.ResumeCause.you,
    int? pull,
  }) async {
    await _readBoth();
    if (!_chats.containsKey(chatId)) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final asked = await _moves.ask(chatId, m.Resume(why: why, pull: pull));
    switch (asked) {
      case m.Refused(:final reason, kind: m.Refusal.shares):
        if (_liveAgentOf(chatId) case final agent? when reason == 'it runs') {
          return agent;
        }
      case m.Refused(:final reason, :final says):
        throw refusal(
          reason == m.AgentMachine.heldByRename
              ? AgentErrorKind.running
              : AgentErrorKind.stopped,
          'chat $chatId: $reason',
          says: says,
        );
      case m.Moved():
        break;
    }
    // A session coming in, held while it waited (S696), waits again where
    // it runs: it's shown coming in, and joins once it can.
    if (_moves.recordOf(chatId)?.stand is m.Starting) {
      if (_chats[chatId] case final chat?) return _notLive(chat);
    }
    return _untilBack(chatId);
  }

  /// Chat [chatId]'s agent once its record's move, or its pause before it,
  /// has hc's answer to its launch, as [resume] returns it: for what moved
  /// it, as Reopen does (S168). Throws as [resume] throws.
  Future<AgentView> untilBack(int chatId) => _untilBack(chatId);

  /// Chat [chatId]'s agent once its record's move, or its pause before it,
  /// has hc's answer to its launch: its live agent then. Throws what its
  /// launch threw, or why it stands where it does.
  Future<AgentView> _untilBack(int chatId) async {
    final yours = _moves.recordOf(chatId)?.cause.who == Asker.you;
    final found = await _moves.until(chatId, (record) {
      if (record.stand is m.Pausing) return false;
      final move = record.openMove;
      if (move == null) return true;
      // Its terminal's end first, a mute one's it launched too (S763).
      if (move.step == m.MoveStep.stopping) return false;
      return record.launchOf(move.attempt)?.phase != m.LaunchPhase.sent;
    });
    // What hc told meanwhile, a late first launch's end among it: only
    // its kept agent runs once it's back, as before; and what its being
    // back records, its resume's or its fresh start's line, is in.
    await _moves.idleOf(chatId);
    try {
      await _strayEnds.remove(chatId);
    } on Object catch (_) {
      // Logged as its effect's failure.
    }
    await _backing.remove(chatId);
    final record = _moves.recordOf(chatId) ?? found;
    if (_liveAgentOf(chatId) case final agent?) {
      _launchErrors.remove(chatId);
      return agent;
    }
    if (_launchErrors.remove(chatId) case final error?) throw error;
    // Its new process ended before it was ready: the chat ended on it, or
    // your resume of it stands stopped there (S770), its row naming it, and
    // that agent is what came back, as before.
    if (record?.stand is m.Ended ||
        (yours && (record?.endedComingBack ?? false))) {
      final address = record?.latestTerminal?.address;
      final agent = address == null ? null : agents[address];
      if (agent != null) return agent;
    }
    throw refusal(
      AgentErrorKind.stopped,
      'chat $chatId didn\'t come back: ${record?.cause.why}',
      says: 'Its agent didn\'t come back. Try again.',
    );
  }

  /// Whether chat [chatId]'s agent couldn't come back
  /// ([m.AgentRecord.endedComingBack]; S770).
  bool endedComingBack(int chatId) =>
      _moves.recordOf(chatId)?.endedComingBack ?? false;

  /// The latest failure of each chat's launch, for the resume that waits
  /// on it ([_untilBack]).
  final _launchErrors = <int, Object>{};

  /// Whether [session], [chat]'s, holds something to go back to (S770): one
  /// with nothing in it is begun again, a new one, never resumed, as its
  /// agent has nothing of it, and what a Start fresh left stays left (S218).
  ///
  /// An agent whose transcript the server writes (AgentProgram.mirror) tells
  /// it alone (TranscriptMirror.read), as Grok, which keeps a session's
  /// folder from its start, its first message or not; launched logged out,
  /// it stays on its sign-in and makes none, and a resume of one it never
  /// made opens its own list of sessions (S318's probe).
  ///
  /// Any other's holds nothing only where its chat's record knows it
  /// ([m.AgentRecord.holdsNothing]) and its agent's store says so too
  /// ([OutsideSessions.holds]). One [launch] goes back to, Undo's or that of
  /// an agent the chat had, isn't the one its record knows. What can't be
  /// told counts as holding something, so that no bad read costs a
  /// conversation.
  Future<bool> _sessionHolds(
    Chat chat,
    String session, {
    m.LaunchKind? launch,
  }) async {
    final kind = chat.agentKind;
    final home = homes[kind];
    if (programOf(kind)?.mirror case final mirror?) {
      return home == null || (await mirror.read(home, session)).isNotEmpty;
    }
    if (launch == m.LaunchKind.undo || launch == m.LaunchKind.handover) {
      return true;
    }
    final record = _moves.recordOf(chat.id!);
    if (record == null || !record.holdsNothing) return true;
    return await _storeHolds(chat, session) ?? true;
  }

  /// Whether [session], [chat]'s, holds something, as its agent's store
  /// tells ([OutsideSessions.holds]); null when it can't be told.
  Future<bool?> _storeHolds(Chat chat, String session) async {
    final rows =
        await chatTranscripts?.call(chat.id!) ?? const <ChatTranscript>[];
    final path = rows
        .where((row) => row.sessionId == session)
        .firstOrNull
        ?.path;
    return outside?.holds(
      chat.agentKind,
      chat.cwd,
      session,
      path: path == null || path.isEmpty ? null : path,
    );
  }

  /// Why chat [chatId]'s agent couldn't come back
  /// ([m.AgentRecord.endedComingBack]; S770), as `ruddr agent ls` and its
  /// coordinator's line say it: `couldn't resume: it ended as it started,
  /// code 1`; and how much waits for it still, where something brings it
  /// back, as Resume all ([_endedForGood]): `; 1 message waits for it`. Null
  /// for one that didn't try, or did.
  Future<String?> whyNotBack(int chatId) async {
    final chat = _chats[chatId];
    final record = _moves.recordOf(chatId);
    if (chat == null || record == null || !record.endedComingBack) return null;
    final session = chat.sessionId;
    final gone =
        session != null &&
        record.hasSession &&
        !record.holdsNothing &&
        programOf(chat.agentKind)?.mirror == null &&
        await _storeHolds(chat, session) == false;
    final code = record.latestTerminal?.exitCode;
    final why = gone
        ? 'its session\'s file is missing'
        : 'it ended as it started${code == null ? '' : ', code $code'}';
    final waits = switch (record.held) {
      _ when _endedForGood(record) => '',
      0 => '',
      1 => '; 1 message waits for it',
      final held => '; $held messages wait for it',
    };
    return 'couldn\'t resume: $why$waits';
  }

  /// Runs chat [chatId]'s [launch] (S168): a resume on its session, a
  /// fresh start or its Undo, with the pick and role it takes; hc's answer
  /// is its record's move. Its terminal is labelled with its attempt.
  Future<void> _runLaunch(int chatId, m.Launch launch) async {
    final attempt = launch.attempt;
    // The agent a failed move left resumes as its row has it, put back
    // first (S738): its wake is asked with that.
    try {
      await _puttingBack[chatId];
    } on Object {
      // Logged where it ran ([_runLogged]).
    }
    // On the choices its session ran with, as a read under way keeps them
    // (S216): a pause of a terminal hc lost reads them as it begins, and no
    // other chat's launch waits for them (S987).
    await ranOnRead(chatId);
    // Your pick that its session named as the last word of what it ran on,
    // nobody hearing it, as hc went or the server did, is one it took (S989;
    // [_typePick]): it comes back on it as it ran, so on its tab's latest where
    // that moved since.
    final taken = switch (launch.pick) {
      final pick? =>
        launch.next == null &&
            runsOnPick(chatId, (model: pick.model, effort: pick.effort)),
      null => false,
    };
    if (taken) _followPicked(chatId, launch.pick!.tab);
    // A session at rest till now runs as it ran before (S944), whatever a
    // stop left to be read of it.
    if (_moves.recordOf(chatId)?.yetToRunHere ?? false) {
      await takesHistory(chatId);
    }
    final standing = _chats[chatId]?.agentKind;
    if (standing == null) return;
    // A server that stopped before it put the row back left it the agent's
    // its move went to (S746).
    final has = switch (_moves.recordOf(chatId)) {
      final record? when launch.next == null => record.kind,
      final record? => record.stillMoving?.left,
      null => null,
    };
    if (has != null && standing != has && standing != launch.next?.kind) {
      await _rowBack(chatId, standing, why: _calledOff, tells: false);
    }
    // As its record holds it now, with the launch it ran (S147).
    final launchLabels = _launchLabels(chatId, attempt);
    await _keepLaunchOf(chatId);
    // No agent starts in a folder that's gone (S831): hc would refuse it in
    // words that blame its program. Nor does one whose program is gone (S864),
    // whose terminal would end at once, saying nothing of it.
    // Nor on a session that's open where it was brought in from (S944).
    final gone =
        await _startGone(_chats[chatId]!, next: launch.next?.kind) ??
        await _openedElsewhere(chatId, attempt);
    if (gone != null) {
      await _launchNotRun(chatId, launch, _chats[chatId]!, gone, byHc: false);
      return;
    }
    // A move to another agent (S650): its row is that agent's from here,
    // what the one it leaves ran kept for going back.
    if (launch.kind == m.LaunchKind.handover &&
        !await _switchTo(chatId, launch)) {
      await _launchNotRun(
        chatId,
        launch,
        _chats[chatId]!,
        AgentException(
          kind: AgentErrorKind.unavailable,
          message: 'its move couldn\'t be written',
        ),
        byHc: false,
      );
      return;
    }
    // Its role as its file holds it now, which the row keeps from here
    // (S101; agents.md, A role), and what it leaves out (S121): the one
    // it was given since it was made, when it was (S133), no role's
    // instructions none.
    final taking = launch.role;
    final now = await _roleNow(
      taking == null
          ? _chats[chatId]!
          : _chats[chatId]!.copyWith(role: taking.role, roleBody: null),
    );
    final role = now.role;
    // A session that came in at rest goes on from its own context as it first
    // starts here, as any brought in does (S54, S944): its role's words come
    // with the launch after.
    final firstHere = switch (_moves.recordOf(chatId)) {
      final record? =>
        record.cameAtRest &&
            !record.hadTerminal &&
            launch.kind == m.LaunchKind.resume,
      null => false,
    };
    final body = firstHere && taking == null
        ? _chats[chatId]!.roleBody
        : now.body;
    final leaving = await _leavingOut(_chats[chatId]!.agentKind, role);
    final chat = _chats[chatId]!;
    // A move's next agent starts fresh but on the session it had when the
    // chat goes back to it (S650).
    final fresh =
        launch.kind == m.LaunchKind.fresh ||
        (launch.kind == m.LaunchKind.handover &&
            (launch.begins || chat.sessionId == null));
    // The session its live launch named last, as its row keeps it
    // ([_keepNamed]); Undo's is the earlier one, its row's again
    // ([undoFresh]). One that holds nothing is begun again, a new one, its
    // role and skills its own ([_sessionHolds]): under its name for an agent
    // whose launch names it, else with none, as its agent names it. A launch
    // that begins its own has none (S763; [m.Launch.begins]).
    final kept = fresh || launch.begins ? null : chat.sessionId;
    final begun =
        kept == null || await _sessionHolds(chat, kept, launch: launch.kind);
    final picks = programOf(chat.agentKind)?.picksSession ?? false;
    final named = begun || picks ? kept : null;
    final made = named == null || begun;
    final session = made ? named : null;
    final skills = _skillsFor(chat.agentKind, chat.coordinatorChatId);
    // A token of its own, made with the secret the row keeps (§20).
    final token = newToken(_secure, chat.tokenSecret!);
    final coordinator = chat.coordinatorChatId;
    final parent = coordinator == null ? null : agentOf(coordinator);
    // Your pick that waits is what it comes back on (S85; picker.md, When a
    // pick applies), and what its session runs from then. A move's next
    // agent is named its model, its effort or both (A526).
    final (model: pickedModel, effort: pickedEffort) = switch (launch.next) {
      final next? => (model: next.model, effort: next.effort),
      null when taken => (model: null, effort: null),
      null => (model: launch.pick?.model, effort: launch.pick?.effort),
    };
    final picked = pickedModel != null || pickedEffort != null;
    // Else, for a chat that follows a tab, the tab's latest (S568;
    // other-agents.md, *Models from the agent*): one that moved since it
    // last ran comes back on it, at the effort nearest its own, and its
    // line says so once it's in. A `/compact`'s comes back as it ran (S785).
    final followed = picked || launch.asItRan ? null : _followedOf(chat);
    final moved = switch ((followed, chat.model)) {
      (final latest?, final was?) => _modelId(chat.agentKind, was) != latest,
      _ => false,
    };
    final model = pickedModel ?? followed ?? chat.model;
    final effort =
        pickedEffort ??
        switch ((moved, chat.effort)) {
          (true, final was?) => models!.effortNear(
            chat.agentKind,
            followed!,
            was,
          ),
          _ => chat.effort,
        };
    // One the next start runs writes nothing for its agent now (S957).
    if (_leftToNextStart(chatId)) return;
    // Its rules as its role's file holds it now, and the subscription it ran
    // on (S203): a resume as it ran (§8.6).
    final String? rulesFolder;
    final _Credential? credential;
    try {
      (:rulesFolder, :credential) = await _readies(chat, body: body);
    } on Object catch (error) {
      // A stop that overtook it there refuses nothing: its move stays open.
      if (_leftToNextStart(chatId)) return;
      // Its rules or its token's file couldn't be written: hc runs
      // nothing, and its move fails as one hc refused does, a relaunch's
      // too, which waits for no return of hc's; the next launch, as its
      // Resume's, writes them again (S385).
      await _launchNotRun(chatId, launch, chat, error, byHc: false);
      return;
    }
    _tellUnknownFeatures(chatId, attempt, leaving.leftOut);
    final recipe = LaunchRecipe.forAgent(
      kind: chat.agentKind,
      chatId: chatId,
      hooksDirectory: hooksDirectory,
      credential: credential?.given,
      mainHome: homes[chat.agentKind],
      loginFlags: credential?.flags ?? const [],
      paths: launchPaths,
      model: model,
      effort: effort,
      permissionMode: chat.permissionMode,
      // A move onto its tab's latest names it as a pick does, for an agent
      // whose resume names none otherwise, Grok's (S568).
      picked: picked || moved,
      session: session,
      newSession: made ? null : named,
      cwd: chat.cwd,
      instructions: body,
      token: token,
      quiet: chat.coordinatorChatId == null,
      // Which a resumed Codex session doesn't take: it holds its first
      // instructions, and is typed the skills it lacks once ready. A fresh
      // one takes them, as a new chat's does.
      skillsText: skills,
      leftOut: leaving.leftOut,
      settings: leaving.settings,
      rulesFolder: rulesFolder,
      cliVersion: installedVersion?.call(chat.agentKind),
    );
    // Bringing a session in still, its agent before it ended with it never
    // loaded (S693), its chat has no transcript of its own to ask: where the
    // session's ends, as its first launch noted it.
    final record = _moves.recordOf(chatId);
    if (record?.launchOf(attempt) case final it?
        when session != null && record!.bringsIn(it)) {
      await _startsAfter(chatId, attempt, chat.agentKind, chat.cwd, session);
    } else if (named != null && programOf(chat.agentKind)?.mirror != null) {
      // Its transcript, which the server writes, has what was said elsewhere
      // since its agent here ended first (S737).
      await mirrorComingIn?.call(chat.agentKind, named);
    }
    // Where its session's transcript ends before its agent writes a line:
    // what it runs on is read from there on (L274), and a stop before it is
    // an earlier process's (S701), a session's its agent never made too,
    // whose name, and so whose transcript, the new one takes. One that
    // begins its own waits for no read of the transcript it leaves.
    final resumedAt = named == null ? null : await transcriptEnd?.call(chatId);
    // Going back to an agent the chat had, its session goes on after the
    // other agents' (S656): from where it ends now, its next stretch.
    if (launch.kind == m.LaunchKind.handover && session != null) {
      await _goesOn(chatId, session);
    }
    if (_leftToNextStart(chatId)) return;
    _log(
      fresh
          ? 'starting chat $chatId fresh'
          : named == null
          ? 'starting chat $chatId'
                '${kept == null ? '' : ' anew: its session holds nothing'}'
          : made
          ? 'resuming chat $chatId\'s session $session'
          : 'starting chat $chatId\'s session $named, which its agent never '
                'made',
    );
    // Started fresh, a session of an agent that takes its role as text is
    // given it as its first message, ahead of all its line holds
    // (other-agents/p8 B); an Antigravity one's are in its rules (S337). What
    // a mute start's was held waits still (S763).
    final held = fresh && !launch.begins
        ? _heldAtStart(chat.agentKind, body: body, skills: skills)
        : null;
    if (held != null) {
      final note = held.note;
      await _hold(chatId, note, place: _takePlace(chatId, note, first: true));
      if (_leftToNextStart(chatId)) return;
    }
    // The title it stands under, read before its new session gives one: its
    // own name from here, where it has none (L553); a chat that moves to
    // another agent's too, one back on a session it had among them, whose
    // titles would rename it (S656; other-agents.md, *The chat stays
    // itself*).
    final keepsName = fresh || launch.kind == m.LaunchKind.handover;
    final title = keepsName && chat.memberName == null
        ? titleOf?.call(chatId)
        : null;
    final left = chat.sessionId;
    // What it runs on and as from here, in its terminal's own write: on
    // your pick, kept as its launch's (S85); started fresh, a Codex
    // session holds its skills (S101), an Antigravity one its role, held; what
    // it left out (S121, S124); a role it was given since it was made is
    // its own (S133).
    _launchRows[(chatId, attempt)] = (
      row: (chat) => chat.copyWith(
        // The session a Start fresh left is its own no more, whenever its
        // agent names the new one, as Codex only in its first turn: nothing
        // that launches it goes back there (S218, S770).
        sessionId: fresh && chat.sessionId == left ? null : chat.sessionId,
        model: model,
        effort: effort,
        launchKept: picked || moved || chat.launchKept,
        // On your pick, the tab it stood for as you made it, and none for
        // any other model (S568; [_followPicked]).
        followsTab: picked ? launch.pick?.tab : chat.followsTab,
        followsKept: picked ? true : chat.followsKept,
        roleBody: body,
        tokenHash: tokenHashOf(token),
        skillsHash: session == null
            ? _hashAtStart(chat.agentKind, body: body, skills: skills)
            : chat.skillsHash,
        leftOutHash: leaving.leftOut.hash,
        role: taking == null ? chat.role : taking.role,
        name: chat.name ?? title,
        freshName: title != null && chat.name == null ? title : chat.freshName,
      ),
      columns: (t) => [
        if (fresh) t.sessionId,
        t.model,
        t.effort,
        t.launchKept,
        t.followsTab,
        t.followsKept,
        t.roleBody,
        t.tokenHash,
        t.skillsHash,
        t.leftOutHash,
        t.role,
        if (title != null) ...[t.name, t.freshName],
      ],
    );
    // Ruddr's line once it's in on its tab's latest (S568), as hc's answer
    // or, that lost, its report of the terminal brings it ([_joinedAs]).
    if (chat.followsTab case final tab? when moved) {
      _ontoLatest[(chatId, attempt)] = ModelLists.withVersion(tab, followed!);
    }
    // hc may tell of its terminal before it answers, and its agent's lines
    // be read by then: where it starts goes with whichever comes first.
    if (resumedAt != null) _startsAt[(chatId, attempt)] = resumedAt;
    final HcTerminal terminal;
    try {
      terminal = await gateway.run(
        argv: recipe.argv,
        cwd: chat.cwd,
        env: recipe.env,
        labels: {...recipe.labels, ...launchLabels},
        parent: parent != null && parent.live ? parent.id : null,
        outliveParent: coordinator != null,
        noNotify: coordinator != null,
        timeout: runTimeout,
      );
    } on Object catch (error) {
      if (_refused(error)) {
        await _dropCredential(chatId);
        _launchRows.remove((chatId, attempt));
        _ontoLatest.remove((chatId, attempt));
        _startsAt.remove((chatId, attempt));
        _comesInAt.remove((chatId, attempt));
        await _launchNotRun(chatId, launch, chat, error, byHc: true);
        return;
      }
      // Its token holds whichever launch hc ran (§20).
      await _keepToken(chatId, token);
      try {
        await _lost(chatId, error, attempt: attempt);
      } on Object catch (lost) {
        _launchErrors[chatId] = lost;
      }
      return;
    }
    Future<void> picksLine() async {
      if (launch.pick case final pick?) {
        await _recordPick(chatId, (model: pick.model, effort: pick.effort));
      }
    }

    // One it took before is said ahead of its tab's newest, which it's on now.
    if (taken) await picksLine();
    await _joinedAs(chatId, attempt, terminal);
    // It runs on your pick from here (S85); a move's line names what its
    // next agent runs on (S650).
    if (!taken) await picksLine();
  }

  /// The id of the latest of the tab [chat] follows (S568; [Chat.followsTab],
  /// [ModelLists.latestOf]), as its launch passes it; null for a chat that
  /// follows none, and while its lists name no such tab.
  String? _followedOf(Chat chat) => switch (chat.followsTab) {
    final tab? => models?.latestOf(chat.agentKind, tab),
    null => null,
  };

  /// Whether [chatId]'s live agent runs on another model than the latest of
  /// the tab its chat follows (S568; other-agents.md, *Models from the
  /// agent*), as once Opus's moved to `claude-opus-5-6`: it moves onto it
  /// at its next rest, by a relaunch (Relaunches), never by a `/model`,
  /// which would save your default for new sessions. Not while a pick of
  /// yours waits or goes in: what it follows is that pick's once its agent
  /// takes it ([_followPicked]).
  bool offItsTab(int chatId) {
    final chat = _chats[chatId];
    final model = chat?.model;
    final latest = chat == null ? null : _followedOf(chat);
    return chat != null &&
        model != null &&
        latest != null &&
        _liveAgentOf(chatId) != null &&
        !picking(chatId) &&
        _waitingOf(chatId) == null &&
        _modelId(chat.agentKind, model) != latest;
  }

  /// The launches under way that no call waits for.
  final _launching = <Future<void>>{};

  /// [launch], among those a stop waits for ([launchesAnswered]).
  Future<T> _launches<T>(Future<T> launch) {
    final done = launch.then<void>((_) {}, onError: (Object _) {});
    _launching.add(done);
    unawaited(done.whenComplete(() => _launching.remove(done)));
    return launch;
  }

  /// Done once each launch under way has hc's answer, and its record has it
  /// (S983): what its chat's row takes with it, as where its transcript stood
  /// before its agent wrote, stands in memory till then, and the next start,
  /// which finds the terminal alone, can't tell it.
  Future<void> get launchesAnswered async {
    while (_launching.isNotEmpty) {
      await Future.wait([..._launching]);
    }
  }

  /// Whether chat [chatId]'s launch is left to the next start, as the
  /// server stops (S662): a closing server runs no launch, its connection
  /// to hc stopping or stopped, which hc would refuse as not connected. Nor
  /// does one asked to end ([ReadsOver.stands]; S983), which waits only for
  /// hc's answer to those it has ([launchesAnswered]). Its move stays open,
  /// as a server that dies there leaves it, and the next start's recovery
  /// runs it ([_runReplay]). Read with nothing awaited before the run.
  bool _leftToNextStart(int chatId) {
    if (!_closed && !ReadsOver.stands) return false;
    _log(
      'chat $chatId\'s launch waits for the next start: the server is '
      'stopping',
    );
    return true;
  }

  /// Why no agent starts in [chat] now, as its folder is gone (S831), such as
  /// a worktree removed since: `its folder is gone: ~/code/atlas-fix-login`;
  /// or its agent's own program is, [next]'s for a chat that moves to that one
  /// (S864): `its agent is gone: Codex isn't installed`. Null while both are
  /// there.
  Future<_StartGone?> _startGone(Chat chat, {AgentKind? next}) async {
    final kind = next ?? chat.agentKind;
    final why = !await Directory(chat.cwd).exists()
        ? 'its folder is gone: ${Repositories.fromHome(chat.cwd, home)}'
        : await here?.gone?.call(kind) ?? false
        ? 'its agent is gone: ${programNameOf(kind)} isn\'t installed'
        : null;
    return why == null
        ? null
        : _StartGone(
            AgentException(kind: AgentErrorKind.invalid, message: why),
          );
  }

  /// Why chat [chatId]'s launch of [attempt] can't bring its session in, at
  /// rest till now (S944): it was opened again where it ran before, and no
  /// two agents run one session (§8.5). Null for one that's free, and for a
  /// chat whose agent had its session in here.
  Future<_StartGone?> _openedElsewhere(int chatId, int attempt) async {
    final record = _moves.recordOf(chatId);
    final launch = record?.launchOf(attempt);
    final chat = _chats[chatId];
    final session = chat?.sessionId;
    if (outside == null ||
        session == null ||
        launch == null ||
        launch.kind != m.LaunchKind.resume ||
        !record!.bringsIn(launch)) {
      return null;
    }
    final kind = chat!.agentKind;
    try {
      final (:run, :open) = await _runsNow(kind, session);
      if (run == null && !open) return null;
      return _StartGone(
        _heldElsewhere(
          kind,
          session,
          run == null ? outside!.holdersOf(kind, session) : [?run.pid],
        ),
      );
    } on AgentException catch (error) {
      return _StartGone(error);
    }
  }

  /// Chat [chatId]'s [launch], of [chat], ran nothing, as [error] tells:
  /// hc refused it, [byHc], or Ruddr couldn't run it, its folder gone (S831)
  /// or its agent's program (S864), its session open elsewhere (S944), its
  /// rules or its token's file not written
  /// (S203, S385). It stands where its record's failure takes it, and a pick
  /// waits for its next launch.
  ///
  /// With one of the first three, nothing brings it back by itself: what waits
  /// for it is left Not sent, yours to send again once it's back.
  Future<void> _launchNotRun(
    int chatId,
    m.Launch launch,
    Chat chat,
    Object error, {
    required bool byHc,
  }) async {
    _launchErrors[chatId] = _agentError(error) ?? error;
    // Said as a resume that didn't go said it (S39), one a message woke
    // naming it, as before.
    if (launch.kind != m.LaunchKind.fresh) {
      final why = _moves.recordOf(chatId)?.cause.why;
      final forMessage =
          why == const m.YourMessage().cause.why ||
          why == const m.TheirMessage().cause.why;
      _log(
        'could not resume chat $chatId'
        '${forMessage ? ' for its message' : ''}: $error',
      );
    }
    await _moves.ask(
      chatId,
      byHc
          ? m.LaunchRefused(launch.attempt, '$error')
          : m.LaunchNotRun(launch.attempt, '$error'),
    );
    for (final message in [...?_held[chatId]]) {
      if (message.state != HeldState.waiting) continue;
      // What you sent again by hand goes only so (S766). With its folder or
      // its agent gone, so does all that waits, but what Ruddr owes its agent
      // itself, as its role, which waits for its next launch.
      final owed =
          message.whose == Whose.ruddrs && !message.asksAlone ||
          message.goesAsTaken;
      if (_byHand.contains(message.sendId) || (error is _StartGone && !owed)) {
        await _leftNotSent(message, _agentError(error) ?? error);
      }
    }
    _heldWent(chatId);
  }

  /// Runs chat [chatId]'s [attempt] again, as its record asks once a
  /// resume or a restart finds it launching (S156, Moving's steps): hc's
  /// terminal of that attempt joins it, else its launch runs again.
  Future<void> _runReplay(int chatId, int attempt) async {
    final record = _moves.recordOf(chatId);
    final move = record?.openMove;
    if (record == null || move == null || move.attempt != attempt) return;
    if (_reportedOf(chatId, attempt) case final terminal?) {
      await _joinedAs(chatId, attempt, terminal);
      return;
    }
    // Another agent was picked while hc's answer was lost: this one isn't
    // run again (S746).
    if (record.pickedMeanwhile != null) {
      await _moves.ask(
        chatId,
        m.LaunchNotRun(attempt, 'another agent was picked'),
      );
      return;
    }
    // A process its records name may still run its session, as Claude's:
    // never twice.
    final session = _chats[chatId]?.sessionId;
    if (move.launchKind != m.LaunchKind.fresh &&
        !move.anew &&
        session != null &&
        (programOf(record.kind)?.recordsRuns ?? false) &&
        outside != null) {
      final run = (await outside!.runsOf(record.kind)).of(session);
      if (run.state != SessionState.notRunning) {
        final error = refusal(
          AgentErrorKind.running,
          'session $session may still run: not resuming it again',
          says:
              'Its session may still be running, so Ruddr didn\'t resume it a second time.',
        );
        _launchErrors[chatId] = error;
        // Said as a resume that didn't go said it, as before.
        _log('could not resume chat $chatId: ${error.message}');
        return;
      }
    }
    // Read again with nothing awaited before the run.
    if (_reportedOf(chatId, attempt) case final terminal?) {
      await _joinedAs(chatId, attempt, terminal);
      return;
    }
    _log('chat $chatId\'s resume had no terminal in hc: running it again');
    final kind = move.launchKind;
    // The next agent's own, or a mute one's again on its session (S763).
    final next = kind == m.LaunchKind.handover ? move.next : null;
    await _runLaunch(
      chatId,
      m.Launch(
        attempt,
        kind,
        pick: next == null ? move.pick : null,
        role: next == null ? move.role : m.RoleChoice(next.role),
        next: next,
        begins: move.anew,
        asItRan: move.asItRan,
      ),
    );
  }

  /// Records that [chatId]'s agent came back [at], on its latest pause,
  /// and tells its watchers (§21).
  Future<void> _resumedNow(int chatId, {required DateTime at}) async {
    // The pause it resumes from is recorded first; its resume is dated as
    // it came back, never as late as that record took (S233), so what its
    // agent was given since reads after it.
    await _pausesKept.remove(chatId);
    // One taken at rest has no line, and none of its return (S783).
    final pause = _pauses[chatId]?.lastOrNull;
    if (pause != null && pause.resumedAt == null) {
      final resumed = pause.copyWith(resumedAt: at);
      try {
        await withSession(
          (db) => ChatPause.db.updateRow(
            db,
            resumed,
            columns: (t) => [t.resumedAt],
          ),
        );
      } on Object catch (error) {
        _log('could not record chat $chatId\'s resume: $error');
      }
      final pauses = _pauses[chatId]!;
      pauses[pauses.indexWhere((each) => each.id == pause.id)] = resumed;
      _tellPause(chatId, resumed, resumed: true);
    }
    // Ready already, as it reported before its resume's record was in:
    // told ready again, and what waited for it in other chats goes in, as
    // before (§21).
    if (_readyIn(_moves.recordOf(chatId))) {
      _tellReady(chatId);
      _typeWaitingOn(chatId);
    }
  }

  /// Gives [text] to [chatId]'s agent (§9.6, §21): typed in at once, whatever
  /// it's doing (D11; [_typeYours]), while its agent is live and nothing waits
  /// for it; else kept on disk until its agent takes it, after what waits
  /// already, and a paused agent, or one marked pausing once paused, resumes
  /// for it. [caller] is the terminal it comes from, another agent's (§20):
  /// sent to one of a pausing coordinator's team marked pausing or paused, or
  /// to one Pause all holds (S95), it waits for that one's next resume, and
  /// resumes nobody. Yours naming a paused member of the chat's team with an @
  /// resumes that one, and waits until it is ready (§21). Yours wakes an ended
  /// chat, and an ended member it names, as a paused one, on the session it
  /// ran last ([_holdWaking]). Returns whether it waits. Yours, once taken,
  /// typed or kept, clears the chat's draft (§6), unless it [keepsDraft], as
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
  /// take it; `invalid` for an image refused, a chip that doesn't fit its
  /// text, yours starting with a command its terminal keeps (S230), or
  /// another agent's to a chat that would start in a folder that's gone, or
  /// on an agent that is (S864), where yours is left Not sent (S831); and
  /// hc's reason for one it refused to type ([_typeYours]).
  ///
  /// With your [sendId], the app's id for it, it's typed once (S301;
  /// [SendOnce]): a send of an id sent before types nothing, and answers
  /// whether the first waits. A send of another's, as a thread's write,
  /// tells its [attempt] whether the message may have been typed.
  ///
  /// [before] goes to the agent right ahead of [text], and [after] right
  /// after it, before its images' paths: what the server puts around your
  /// words, as a thread's tag ahead of them, and the lines a note on a
  /// file is on or the words a thread is on after them (S409). Neither is
  /// your words: an @ in them names no member, and wakes none. Your
  /// [chips] fall in [text] alone.
  ///
  /// One that [stopsLoop], the strip's Stop of its chat's loop (S531), is
  /// marked so in its send's record, with its [sendId]: its own line draws
  /// as the loop's stop, by you, never as your message.
  Future<bool> sendToChat(
    int chatId,
    String text, {
    String before = '',
    String after = '',
    String? caller,
    List<ChatImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    SendAttempt? attempt,
    bool stopsLoop = false,
  }) => sendOnce.send(
    sendId,
    chatId,
    stopsLoop: stopsLoop,
    // Its id's record keeps each refusal, a server that can't take it yet
    // or a chat it doesn't have alike (S307).
    (own) async {
      await _readBoth();
      if (_chats[chatId] == null) {
        throw AgentException(
          kind: AgentErrorKind.notFound,
          message: 'no chat $chatId',
        );
      }
      return _give(
        chatId,
        text,
        before: before,
        after: after,
        caller: caller,
        images: images,
        keepsDraft: keepsDraft,
        chips: chips,
        attempt: attempt ?? own,
      );
    },
    again: (sent) => sent.waits ?? false,
    waitsOf: (waits) => waits,
  );

  /// What a box in chat [chatId] lists for its agent (S230; shortcuts.md):
  /// its skills and commands in its folder, with what its role leaves out
  /// off, as [shortcutLists] asks and keeps them, for its session; the kept
  /// answer at once, then a fresh one when its session's wasn't asked; and
  /// so again each time its row moves in what they're asked by
  /// ([_listsBy]), as the chat starts a new session or takes another role
  /// on its own. It stays open until its watcher leaves, telling nothing
  /// between, as every watch an app follows: an app opens a watch that
  /// ends again, as after a drop, and hears the server back in it (A376).
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `unavailable` for a server that asks no agent, or an agent
  /// that gave no lists and has none kept.
  Stream<ChatShortcuts> watchShortcuts(int chatId) async* {
    await _readBoth();
    final chat = _chats[chatId];
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    yield* _listedOf(chatId, chat).asyncExpand((chat) async* {
      final (body: _, :role) = await _roleNow(chat);
      yield* _listsOf(
        chat.agentKind,
        chat.cwd,
        LeftOut.of(role, chat.agentKind),
        session: chat.sessionId,
        version: _moves.recordOf(chatId)?.liveTerminal?.version,
      );
    });
  }

  /// Chat [chatId]'s row [now], then its row each time it's written moved
  /// in what its box's lists are asked by ([_listsBy]) from the row told
  /// last, while it's listened to: it never ends.
  Stream<Chat> _listedOf(int chatId, Chat now) => Stream.multi((listener) {
    var told = _listsBy(now);
    final writes = _chats.written.listen((written) {
      final chat = _chats[chatId];
      if (written != chatId || chat == null || _listsBy(chat) == told) return;
      told = _listsBy(chat);
      listener.add(chat);
    });
    listener
      ..add(now)
      ..onCancel = writes.cancel;
  });

  /// What a box's lists of [chat] are asked by: its agent, its folder and
  /// its session, and its role, by its name, the body it took, what its
  /// launch left out of it, as an edit of the role its agent relaunched on
  /// turns a skill off with no other change (SPEC §19), the project whose
  /// roles hold it, and the version its agent runs (S775).
  Object _listsBy(Chat chat) => (
    chat.agentKind,
    chat.cwd,
    chat.sessionId,
    chat.role,
    chat.roleBody,
    chat.leftOutHash,
    chat.projectId,
    _moves.recordOf(chat.id!)?.liveTerminal?.version,
  );

  /// What a new chat's box lists for its agent before it starts (S230;
  /// shortcuts.md, A new chat's lists follow its Agent row): [kind]'s in
  /// [folder], in [role], project [projectId]'s own when it has one, as
  /// [watchShortcuts] gives a chat's. A role's file that can't be read
  /// lists as no role, logged. It stays open until its watcher leaves, as
  /// [watchShortcuts] does, with no session to follow: the box of the chat
  /// it starts watches that chat's.
  Stream<ChatShortcuts> watchShortcutsFor(
    AgentKind kind,
    String folder, {
    String? role,
    int? projectId,
  }) async* {
    RoleFile? file;
    try {
      file = await _roleFileOf(role, projectId);
    } on Object catch (error) {
      _log('the lists for role $role leave out nothing: $error');
    }
    yield* _listsOf(kind, folder, LeftOut.of(file?.role, kind));
    yield* Stream<ChatShortcuts>.multi((_) {});
  }

  Stream<ChatShortcuts> _listsOf(
    AgentKind kind,
    String folder,
    LeftOut leftOut, {
    String? session,
    String? version,
  }) => switch (shortcutLists) {
    final lists? => lists.watch(
      kind,
      _folderOf(folder),
      leftOut,
      session: session,
      version: version,
    ),
    null => Stream.error(
      AgentException(
        kind: AgentErrorKind.unavailable,
        message: 'this server asks no agent for its lists',
      ),
    ),
  };

  /// Saves [images] in chat [chatId]'s folder, at once, and returns their
  /// paths ([ChatImages.save]).
  ///
  /// Throws [AgentException] `invalid` for one refused, or with no
  /// [images] store.
  List<String> _saveImages(
    int chatId,
    List<ChatImage> images,
  ) => switch (this.images) {
    final store? => store.save(chatId, images),
    null => throw AgentException(
      kind: AgentErrorKind.invalid,
      message: 'this server keeps no images',
    ),
  };

  /// Notes the images that [typed], going into [agentId] now, names, for
  /// Claude's lines of it, which name none ([ChatImages.typed]): yours are those
  /// among your own words of [text], the message in it, never an ask's notes' nor
  /// a routine's (S918), and none from another agent ([theirs]).
  void _noteImages(
    String agentId,
    String typed, {
    required String text,
    required bool theirs,
  }) {
    final chatId = _views[agentId]?.chatId;
    final store = images;
    final program = chatId == null ? null : _programOf(chatId);
    if (chatId == null || store == null || program == null) return;
    if (!(program.lostEnter?.marksImages ?? false)) return;
    final sent = sentWords(text);
    store.typed(
      chatId,
      typed,
      yours: theirs || isTypedWhole(sent) ? null : askIn(sent)?.words ?? sent,
      attaches: _keepsImagesOut(chatId, text)
          ? null
          : program.lostEnter?.attaches,
      command: switch (theirs ? null : MessageChips.commandOf(text, program)) {
        final name? => '${program.commandMark}$name',
        null => '',
      },
    );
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

  /// Deletes [chat]'s row, a chat that never came in, and its images and
  /// its folder of rules with it: a chat's images stay while it does (S72),
  /// and so do its rules (S337).
  Future<void> _deleteChat(Chat chat) async {
    await withSession((db) => Chat.db.deleteRow(db, chat));
    sendOnce.forget(chat.id!);
    try {
      await images?.forget(chat.id!);
    } on FileSystemException catch (error) {
      _log("could not remove chat ${chat.id}'s images: $error");
    }
    await _dropRules(chat.id!);
  }

  /// Your @ before a team name: `@reviewer`, `@coordinator`.
  static final _mention = RegExp(
    r'(?<![A-Za-z0-9_@-])@([a-z0-9_-]{1,32})(?![A-Za-z0-9_-])',
  );

  /// The chats of the members of [chatId]'s team that [text] names with
  /// an @ and are paused or pausing (§21), in the order it names them.
  List<int> _namedAsleep(int chatId, String text) => [
    for (final named in _named(chatId, text))
      if (switch (_moves.recordOf(named.id!)) {
        final record? => switch (record.stand) {
          m.Paused() || m.Pausing() => true,
          // An ended one yours wakes (S111), not archived, on a session.
          m.Ended() => !record.archived && record.hasSession,
          _ => false,
        },
        null => false,
      })
        named.id!,
  ];

  /// Keeps [text] for [chatId]'s agent, on disk, after what waits already,
  /// and tells its watchers (§21): typed once its record's held ones go in
  /// ([_typeHeld]). Unless [counted] by its record's move, its record is
  /// told it waits ([m.Held]), and whether it moves the chat to the agent
  /// picked for it, [handsOver], as asked as it came (S650). One [typed]
  /// into its agent already stands as that left it: in its box
  /// ([HeldState.inBox]), or going in, hc's answer lost (S750).
  Future<HeldMessage> _holdShown(
    int chatId,
    String text, {
    List<MessageChip> chips = const [],
    String? caller,
    int? forChatId,
    bool counted = false,
    bool wakes = true,
    HeldMessage? place,
    String? sendId,
    DateTime? at,
    _TypedAs? typed,
    bool handsOver = false,
  }) async {
    final message = await _hold(
      chatId,
      text,
      chips: chips,
      caller: caller,
      wakes: wakes,
      forChatId: forChatId,
      counted: counted,
      place: place,
      sendId: sendId,
      at: at,
      typed: typed,
      handsOver: handsOver,
    );
    _showHeld(message);
    return message;
  }

  /// Tells its chat's watchers of held [message], as it waits.
  void _showHeld(HeldMessage message) {
    if (_liveLines.isClosed) return;
    final id = heldId(message);
    final line = heldOf(
      message.chatId,
    ).where((item) => item.id == id).lastOrNull;
    if (line == null) return;
    _liveLines.add((chatId: message.chatId, line: line));
  }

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
      final state = _stateOf(chat.id);
      if (state.endedAt != null && state.pausedAt == null) {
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

  /// Whether what waits on [chatId] may go in (§21): its agent is ready,
  /// or it ended, so nothing comes to wait for.
  bool _namedReady(int chatId) => _readyNamed(_moves.recordOf(chatId));

  /// Whether what waits for [record]'s chat by its @ goes on: none, ended,
  /// couldn't come back ([_endedForGood]), or at rest.
  static bool _readyNamed(m.AgentRecord? record) {
    if (record == null) return true;
    return switch (record.stand) {
      m.Ended() => true,
      m.Running() => record.phase == m.AgentPhase.resting,
      _ => _endedForGood(record),
    };
  }

  /// Types into each chat what waited for [chatId] to be ready (§21), as
  /// its record's next held typing does ([_typeHeldOf]): each its own turn
  /// ask, never past a compaction that holds it (S296, R1, R2).
  void _typeWaitingOn(int chatId) {
    for (final MapEntry(key: waiting, value: held) in _held.entries.toList()) {
      if (!held.any((m) => m.forChatId == chatId)) continue;
      final agent = agentOf(waiting);
      if (agent == null || !agent.live) continue;
      _typeHeldOf(waiting);
    }
  }

  /// Resumes [chatId], its failure logged.
  void _resumeLogged(
    int chatId, {
    m.ResumeCause why = m.ResumeCause.you,
    int? pull,
  }) {
    unawaited(
      resume(chatId, why: why, pull: pull).then<void>(
        (_) {},
        onError: (Object error) {
          _log('could not resume chat $chatId for its message: $error');
        },
      ),
    );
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
    _BehindLeft(:final why) || _StartGone(:final why) => why,
    _ => agentErrorOf(error),
  };

  void _onChange(HcChange change) {
    switch (change) {
      case HcResync(:final terminals):
        // Back: what was left going settles from here (§21).
        _cameBackAt = _now();
        _hcStops = false;
        _forgetUnlisted(terminals);
        _views.clear();
        // hc tells each again: the records hear it from the snapshot.
        _words.clear();
        for (final terminal in terminals.values) {
          if (_joinsLater(terminal)) continue;
          final view = _viewOf(terminal);
          if (view == null) continue;
          _views[terminal.address] = view;
          if (view.live && turnEnded(view.status?.state)) {
            _tellReady(view.chatId);
          }
        }
        // Each record squares with what hc runs now (S168): an end while
        // the server was away first, then the snapshot. One let go of, still
        // joining as hc lost it while no server ran, is told it by its
        // restart, which launches it again (S700).
        _reportEach(start: !_recoveredOnce, {
          for (final MapEntry(key: chatId, value: record)
              in _moves.records.entries)
            if (record.liveTerminal case final live?)
              if (terminals[live.address] case final terminal?
                  when !terminal.live &&
                      !(terminal.lost &&
                          !_recoveredOnce &&
                          _restored.contains(chatId) &&
                          record.joinsLetGo))
                chatId: terminal.lost
                    ? m.TerminalLost(live.address)
                    : m.ProcessEnded(
                        live.address,
                        exitCode: terminal.exitCode,
                        killed: terminal.reason == 'killed',
                      ),
        });
        _squaring++;
        final recovering = _recover(terminals).then(
          (_) => _moves.idle,
          onError: (Object error) => _log.couldNot('recover', error),
        );
        unawaited(
          recovering.whenComplete(() {
            _squaring--;
            if (!_resynced.isClosed) _resynced.add(null);
            // What an end cut short left in hc, a server's before too.
            _moves.records.keys.toList().forEach(_removeOthersOf);
            // What a server before left in its agent's box, its Enter to come
            // (S661).
            _held.keys.toList().forEach(_enterInBox);
          }),
        );
        // The first makes the server's state whole once its running agents'
        // rules are written as it reads them now (S337), whatever the reads of
        // what hc's lost agents ran on take (S987).
        if (!_ready.isCompleted) {
          unawaited(
            recovering.whenComplete(_writeLiveRules).whenComplete(_whole),
          );
        }
        _fleet.add(_snapshot());
        terminals.values.forEach(_lookAtTrust);
        for (final terminal in terminals.values) {
          _lookAtGoal(terminal, asStarting: true);
        }
        for (final chatId in _chats.keys.toList()) {
          _settleGoing(chatId);
        }
        // A session that was coming in waits again where it runs (S100),
        // and comes in once it can, behind those that load already.
        _countLoads(terminals);
        for (final MapEntry(key: chatId, value: record)
            in _moves.records.entries) {
          if (record.stand case m.Starting(comingIn: _?)
              when record.liveTerminal == null &&
                  !terminals.values.any((it) => chatIdOf(it) == chatId)) {
            unawaited(_takeUpComing(chatId));
          }
        }
      case HcAdded(:final terminal):
        _update(terminal);
        _keepWorked(terminal);
        _lookAtTrust(terminal);
        _lookAtGoal(terminal);
        _reportTerminal(terminal);
      case HcChanged(:final before, :final terminal, :final type):
        _tellMoved(before, terminal);
        // Its end as it comes: a label of one that ended before says nothing
        // of hc now.
        if (before.live && !terminal.live && terminal.reason == hcStopReason) {
          _hcStops = true;
        }
        // Its chat's no more, and ended since: hc lets it go (S753).
        if (chatIdOf(terminal) case final chatId? when !terminal.live) {
          _removeOthersOf(chatId);
        }
        _update(terminal);
        _keepWorked(terminal);
        _lookAtTrust(terminal);
        _lookAtGoal(terminal);
        _reportTerminal(terminal, status: type == 'status');
      case HcRemoved(:final terminal):
        if (chatIdOf(terminal) case final chatId?
            when !terminal.live && _chats.containsKey(chatId)) {
          _letGo[chatId] = terminal;
        }
        _drop(terminal.address);
        _trustLooked.remove(terminal.address);
        _goalLooked.remove(terminal.address);
        _sessionSeen.remove(terminal.address);
        _sessionsNamed.remove(terminal.address);
        _stoppingSeconds.remove(terminal.address);
        _strays.remove(terminal.address);
        _ownEnds.remove(terminal.address);
        _reportTerminal(terminal, removed: true);
        _endsItsOwn.remove(terminal.address);
    }
  }

  /// Tells [terminal]'s record each of its sessions whose transcript is in
  /// another file than its label named [before] (S778; SessionStarts), ahead
  /// of any line read there.
  void _tellMoved(HcTerminal before, HcTerminal terminal) {
    if (identical(before.labels, terminal.labels)) return;
    final was = {
      for (final session in labelledSessions(before.labels))
        session.sessionId: session.path,
    };
    for (final (:sessionId, :path, source: _, at: _) in labelledSessions(
      terminal.labels,
    )) {
      if (was[sessionId] case final from? when from != path) {
        _report(
          chatIdOf(terminal),
          m.TranscriptMoved(terminal.address, from: from, to: path),
        );
      }
    }
  }

  /// Tells [terminal]'s record that its agent rests, as hc says, with its
  /// session's transcript nowhere to be read (S778; SessionStarts.unread):
  /// hc's word ends its turns ([m.RestedUnread]), once its record is square
  /// with hc after a snapshot.
  Future<void> restsUnread(HcTerminal terminal) async {
    if (resyncing) {
      try {
        await resynced.first;
      } on StateError {
        return;
      }
    }
    _report(
      chatIdOf(terminal),
      m.RestedUnread(
        terminal.address,
        at: statusSince(terminal) ?? _now().toUtc(),
      ),
    );
  }

  /// hc's words on each terminal while its turn last worked, as its agent
  /// told them (S359; [workedWordsOf]).
  final _worked = <String, String?>{};

  void _keepWorked(HcTerminal terminal) {
    if (_views.containsKey(terminal.address) &&
        terminal.live &&
        terminal.status?.state == 'working') {
      _worked[terminal.address] = terminal.status?.msg;
    }
  }

  /// hc's words on terminal [address] while its turn last worked, as its
  /// agent told them (S359; AgentProgram.stopAtError): what Grok says as it
  /// tries a request again, "Rate limited | Retrying (1/15)", before the
  /// words of its error. Null for none, or once the terminal left the
  /// fleet; kept while the server runs.
  String? workedWordsOf(String address) => _worked[address];

  /// hc's word on each terminal its chat's record has, as last told it:
  /// its status, whether something asks you, whether its turn's
  /// background shells still run ([shellsRunning]), whether it's blocked
  /// on what no Allow? answers ([blockedOnItsOwn]), and what it's blocked
  /// on, hc's block's kind, so a block that turns from its own question to
  /// its sign-in is told, which its chat's list reads as its login's stop
  /// (S384), and what it waits on you to allow ([_waitsFor]). Only a change
  /// is told, but each idle or done hc reports, a ready of its own (A5).
  final _words =
      <String, (AgentState, bool, bool, bool, String?, m.WaitedFor?)>{};

  /// What [terminal]'s agent waits on you to allow (S744): its oldest
  /// pending approval's, [asked], or, once your answer to that one is told,
  /// the one its record last had, while hc keeps that answer: denied as you
  /// denied it, and none as you allowed it. Else a permission it's blocked on
  /// with no card, by its words where they name it. Null for none.
  m.WaitedFor? _waitsFor(HcTerminal terminal, List<ApprovalRequest> asked) {
    final labels = terminal.labels;
    if (!terminal.live) return null;
    if (asked.firstOrNull case final it?) {
      final id = it.askId ?? it.id;
      final waited = m.WaitedFor(
        id,
        tool: it.tool == '?' ? '' : it.tool,
        summary: summaryLine(it.summary, whatLength),
        description: summaryLine(
          askDescription(labels['$askPrefix$id']) ?? '',
          whatLength,
        ),
      );
      return switch ((dialogOf(id), answerIn(labels, id))) {
        (_, 'deny') => waited.asDenied,
        // Its key goes in right after the answer's label.
        (_?, 'allow') => null,
        _ => waited,
      };
    }
    final chatId = chatIdOf(terminal);
    final before = chatId == null
        ? null
        : _moves.recordOf(chatId)?.terminalAt(terminal.address)?.waitsFor;
    if (before != null &&
        (labels['$ackPrefix${before.id}'] ??
                (dialogOf(before.id) == null
                    ? null
                    : answerIn(labels, before.id))) ==
            'deny') {
      return before.asDenied;
    }
    final answered =
        labels.containsKey('$dialogPrefix${terminal.turn}') ||
        labels.entries.any(
          (it) => it.key.startsWith(ackPrefix) && it.value != 'expired',
        );
    if (_blockOf(terminal) != 'permission' || answered) return null;
    final named = programLabelled(
      labels,
    )?.dialogAskIn(terminal.status?.msg ?? '');
    return m.WaitedFor(
      dialogId(terminal.address, terminal.turn),
      tool: named?.tool ?? '',
      summary: summaryLine(named?.summary ?? '', whatLength),
    );
  }

  /// What hc says [terminal] is blocked on, its block's kind, as `auth`;
  /// null while it isn't blocked.
  static String? _blockOf(HcTerminal terminal) => switch (terminal.word) {
    HcStatus(state: 'blocked', :final kind) => kind,
    _ => null,
  };

  /// Whether hc's status message [msg] says a turn's background shells
  /// still run, as Claude's "2 shells still running" beside working: its
  /// turn ended with them, rest for a `/compact` (compaction-path/p1 A).
  static bool shellsRunning(String? msg) => shellsIn(msg) > 0;

  /// How many of a turn's background shells hc's status message [msg]
  /// says still run, as Claude's "2 shells still running"; 0 for none.
  static int shellsIn(String? msg) =>
      switch (msg == null ? null : _shellsRunning.firstMatch(msg)) {
        final said? => int.parse(said[1]!),
        null => 0,
      };

  static final _shellsRunning = RegExp(r'\b(\d+) shells? still running\b');

  /// The live terminals of a chat its record didn't have, told it once
  /// each ([_reportTerminal]).
  final _strays = <String>{};

  /// The latest stray's end by chat, while it runs.
  final _strayEnds = <int, Future<void>>{};

  /// The server's own ends of terminals ([_endTerminal]) by address, each
  /// to whether it removed its terminal from hc: from its start, until hc's
  /// word of the removal, or its failure. [_removeEnded] leaves a terminal
  /// whose end removes it (L495).
  final _ownEnds = <String, Completer<bool>>{};

  /// The latest end of a move's terminal by chat ([relaunch]).
  final _moveEnds = <int, Future<void>>{};

  /// What each chat's move's being back records ([_backNow]), while it
  /// does, for its caller to return after it ([_untilBack]).
  final _backing = <int, Future<void>>{};

  /// Each chat's latest pause being recorded ([_pausedNow]), for its
  /// resume's line to follow it.
  final _pausesKept = <int, Future<void>>{};

  /// Tells [terminal]'s chat's record what hc says of it (S168): its
  /// status, its session, its end or its loss, as moves of its own; for a
  /// terminal of a launch hc hasn't answered yet, its end, by its
  /// `ruddr.attempt` label. Any other terminal is none of its record's.
  void _reportTerminal(
    HcTerminal terminal, {
    bool removed = false,
    bool status = false,
  }) {
    terminal = _heard(terminal);
    final chatId = chatIdOf(terminal);
    final record = chatId == null ? null : _moves.recordOf(chatId);
    if (record == null) return;
    final address = terminal.address;
    final live = record.liveTerminal;
    if (live?.address != address) {
      final attempt = int.tryParse(terminal.labels['ruddr.attempt'] ?? '');
      if ((removed || !terminal.live) &&
          attempt != null &&
          live?.label != attempt) {
        _report(
          chatId,
          m.AttemptEnded(
            attempt,
            terminal: address,
            launch: int.tryParse(terminal.labels[tryLabel] ?? ''),
            exitCode: terminal.exitCode,
            killed: removed || terminal.reason == 'killed',
          ),
        );
      } else if (terminal.live &&
          !removed &&
          // A second beside its chat's own, or its session's, is stopped
          // as before ([_keep]).
          _secondFor(terminal) == null &&
          _strays.add(address)) {
        // Live, and not its record's: hc's answer to the launch of its
        // attempt, or, for none it awaits, as a late first launch, ended,
        // as a chat runs one agent (A2's exception; S168, as before). Its
        // record tells, in its turn, after what hc told before: one of a
        // chat that runs nothing stays, for a bring-in to take in.
        _report(
          chatId,
          _launchedOn(chatId, attempt, address),
        );
      }
      return;
    }
    if (removed || !terminal.live) {
      _words.remove(address);
      _report(
        chatId,
        terminal.lost && !removed
            ? m.TerminalLost(address)
            // Someone's end, hc's kill or its removal, is no stop of its
            // own (S213).
            : m.ProcessEnded(
                address,
                exitCode: terminal.exitCode,
                killed:
                    removed ||
                    (terminal.reason == 'killed' &&
                        !_endsItsOwn.contains(address)),
              ),
      );
      return;
    }
    final on = transcriptsIn(terminal.labels);
    if (!live!.named && terminal.labels['ruddr.session'] != null ||
        on.lastOrNull != null && on.last != live.transcripts.lastOrNull) {
      _report(chatId, m.SessionKnown(address, transcripts: on));
    }
    _keepNamed(chatId!);
    // The version it launched on, by its label, until its transcript names
    // its own (S147).
    if (live.version == null) {
      if (terminal.labels[LaunchRecipe.cliLabel] case final version?) {
        _report(chatId, m.VersionRead(address, version, launched: true));
      }
    }
    final view = _views[address] ?? _viewFor(terminal, chatId);
    final word = (
      view.status?.state ?? AgentState.unknown,
      view.pendingApprovals.isNotEmpty,
      shellsRunning(terminal.status?.msg),
      blockedOnItsOwn(terminal),
      _blockOf(terminal),
      _waitsFor(terminal, view.pendingApprovals),
    );
    if (_words[address] == word && !(status && turnEnded(word.$1))) return;
    _words[address] = word;
    _report(
      chatId,
      m.Reported(
        address,
        word.$1,
        asks: word.$2,
        shells: word.$3,
        ownBlock: word.$4,
        since: statusSince(terminal),
        waitsFor: word.$6,
      ),
    );
  }

  /// [terminal] as the machine reads hc's snapshot of it.
  m.HcTerminal _snapshotOf(HcTerminal terminal) {
    terminal = _heard(terminal);
    final view = _views[terminal.address];
    return m.HcTerminal(
      terminal.address,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        terminal.createdMs,
        isUtc: true,
      ),
      attempt: int.tryParse(terminal.labels[attemptLabel] ?? ''),
      launch: int.tryParse(terminal.labels[tryLabel] ?? ''),
      version: terminal.labels[LaunchRecipe.cliLabel],
      exitCode: terminal.live ? null : terminal.exitCode,
      killed: !terminal.live && terminal.reason == 'killed',
      ownBlock: terminal.live && blockedOnItsOwn(terminal),
      since: terminal.live ? statusSince(terminal) : null,
      status: terminal.live
          ? AgentState.fromJson(terminal.word?.state ?? 'unknown')
          : AgentState.unknown,
      asks: view?.pendingApprovals.isNotEmpty ?? false,
      waitsFor: _waitsFor(terminal, view?.pendingApprovals ?? const []),
      shells: terminal.live && shellsRunning(terminal.status?.msg),
      named: terminal.labels['ruddr.session'] != null,
    );
  }

  /// Squares each chat's record with hc's snapshot [terminals] (S168;
  /// After a restart): its live terminal found, or lost with hc; a launch
  /// still waiting found by its label. Those whose session may run elsewhere
  /// still are looked up first and go after the others, which don't wait for
  /// it ([_reportEach]), squared with what hc runs by then.
  Future<void> _recover(Map<String, HcTerminal> terminals) async {
    // The first is the server's start's; a later one, hc's coming back
    // while it runs, keeps what the records held meanwhile.
    final restart = !_recoveredOnce;
    _recoveredOnce = true;
    if (restart) untilReadsOver(_leaveEndedBefore());
    final now = <int, m.AgentMove>{};
    final looksUp = <({int chatId, m.AgentRecord record, bool restarts})>[];
    for (final chatId in _moves.records.keys.toList()) {
      // A record made since the start is as it was made: only those it
      // restored restart.
      final restarts = restart && _restored.remove(chatId);
      final record = _moves.recordOf(chatId);
      if (record == null || record.deleted) continue;
      // A Claude process may hold its session still, as one a lost
      // launch ran.
      if (record.openMove != null &&
          _chats[chatId]?.sessionId != null &&
          (programOf(record.kind)?.recordsRuns ?? false) &&
          outside != null) {
        looksUp.add((chatId: chatId, record: record, restarts: restarts));
      } else {
        now[chatId] = _squared(chatId, record, terminals, restarts: restarts);
      }
    }
    _reportEach(now, start: restart);
    final holds = <int>{};
    for (final (:chatId, :record, restarts: _) in looksUp) {
      final session = _chats[chatId]?.sessionId;
      if (session == null) continue;
      try {
        final runs = await outside!.runsOf(record.kind);
        if (runs.of(session).state != SessionState.notRunning) {
          holds.add(chatId);
        }
      } on Object catch (error) {
        _log.couldNot('tell whether session $session runs', error);
        holds.add(chatId);
      }
    }
    // Squared with hc as it stands once the last look-up is over, all in one
    // turn: what hc said of one meanwhile is in its record already, and the
    // snapshot from before it would take it back.
    final latest = gateway.terminals;
    final then = <int, m.AgentMove>{};
    for (final (:chatId, :record, :restarts) in looksUp) {
      final held = holds.contains(chatId);
      // Its resume waits for its terminal, never run twice: said as a
      // resume that didn't go said it, as before.
      if (held &&
          !latest.values.any((it) => chatIdOf(it) == chatId && it.live)) {
        _log(
          'could not resume chat $chatId: session ${_chats[chatId]?.sessionId} '
          'may still run: not resuming it again',
        );
      }
      then[chatId] = _squared(
        chatId,
        record,
        latest,
        restarts: restarts,
        held: held,
      );
    }
    _reportEach(then, start: restart);
    _restored.clear();
  }

  /// What squares chat [chatId]'s [record] with hc's snapshot [terminals]
  /// ([_recover]): its terminals there, which hc's next words are told
  /// against ([_words]), its session [held] elsewhere or not, and, as it
  /// [restarts], what it holds that its record doesn't count.
  m.Recovered _squared(
    int chatId,
    m.AgentRecord record,
    Map<String, HcTerminal> terminals, {
    required bool restarts,
    bool held = false,
  }) {
    final own = [
      for (final terminal in terminals.values)
        if (chatIdOf(terminal) == chatId && terminal.live)
          _snapshotOf(terminal),
    ];
    // Its finished ones too, whole (S147): one a waiting launch ran is
    // that launch's end.
    final finished = [
      for (final terminal in terminals.values)
        if (chatIdOf(terminal) == chatId && !terminal.live)
          _snapshotOf(terminal),
    ];
    for (final terminal in own) {
      _words[terminal.address] = (
        terminal.status,
        terminal.asks,
        terminal.shells,
        terminal.ownBlock,
        switch (gateway.terminals[terminal.address]) {
          final live? => _blockOf(live),
          null => null,
        },
        terminal.waitsFor,
      );
    }
    // What it holds that its record counts in no open batch, as a server
    // before S168 held it, on disk alone: held anew (S168).
    final uncounted = restarts && !record.batches.any((it) => it.open)
        ? _waitingHeld(chatId)
        : const <HeldMessage>[];
    for (final message in uncounted) {
      if (message.id case final id?) (_countedHeld[chatId] ??= {}).add(id);
    }
    return m.Recovered(
      own,
      finished: finished,
      sessionHeld: held,
      restart: restarts,
      held: uncounted.length,
    );
  }

  /// A `/compact` handed to hc as the server stopped: one hc took ends on
  /// a compaction line its transcript's newest page holds since, written
  /// while the server was down and never read by its tail, else on its
  /// evidence to come; one whose answer went with the server settles as an
  /// answer hc lost, that page read then too (S165).
  void _settleHanded(int chatId, m.AgentRecord record) {
    final live = record.liveTerminal;
    if (live == null) return;
    for (final it in record.compactions) {
      final ask = it.ask;
      if (!it.handed || it.terminal != live.address || it.typedAt == null) {
        continue;
      }
      if (it.phase == m.CompactionPhase.typed) {
        untilReadsOver(_compactedSince(chatId, live.address, it));
      } else if (it.phase == m.CompactionPhase.asked &&
          ask != null &&
          record.asks.any((each) => each.id == ask && each.open)) {
        _settleAsk(chatId, live.address, ask);
      }
    }
  }

  /// Whether the server's start squared its records with hc already.
  var _recoveredOnce = false;

  /// The chats whose records the start restored, till their first
  /// squaring with hc.
  final _restored = <int>{};

  /// Drops what the server kept for each terminal a resync's snapshot
  /// doesn't list, as its removal would: gone while hc was away, it is never
  /// reported removed.
  void _forgetUnlisted(Map<String, HcTerminal> terminals) {
    bool unlisted(String address) => !terminals.containsKey(address);
    _stoppingSeconds.removeWhere(unlisted);
    _sessionSeen.removeWhere((address, _) => unlisted(address));
    _sessionsNamed.removeWhere((address, _) => unlisted(address));
    _strangers.removeWhere(unlisted);
    _trustLooked.removeWhere(unlisted);
    _goalLooked.removeWhere(unlisted);
    _ownEnds.removeWhere((address, _) => unlisted(address));
    _endsItsOwn.removeWhere(unlisted);
    _approvals.removeWhere((address, _) => unlisted(address));
    _answered.removeWhere((address, _) => unlisted(address));
    for (final address in _dialogs.keys.where(unlisted).toList()) {
      _dialogs.remove(address)?.timer.cancel();
    }
  }

  /// Whether [terminal] is its chat's agent, or may be: the chat's row
  /// names it, or no terminal yet. A second one ending ends nothing.
  bool _isTheChats(HcTerminal terminal) {
    final chatId = chatIdOf(terminal);
    return chatId == null || isAgentOf(chatId, terminal.address);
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
    final own = _stateOf(chatIdOf(terminal)).hcAddress;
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
        at: serverNow().millisecondsSinceEpoch,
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
      if (_views[_stateOf(keeper).hcAddress] case final view?) {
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
        // A second on a session is its own chat's agent: that chat ends,
        // its terminal kept as an ended agent's is. One on a chat is no
        // chat's own, and goes.
        if (chatId != keeper) {
          await gateway.kill(address);
        } else {
          await gateway.endTerminal(
            address,
            within: stopWait,
            leftovers: leftovers,
          );
        }
      } on Object catch (error) {
        _log('could not stop $address, a second agent: $error');
        // Its next change tries again.
        _stoppingSeconds.remove(address);
      }
    }());
  }

  /// Puts [terminal]'s view in the fleet, telling the apps if it changed.
  void _update(HcTerminal terminal) {
    // Closed, it takes nothing in: what hc answers after its close began,
    // such as a launch's terminal, adds no event and arms no watch (L292).
    if (_closed) return;
    if (_joinsLater(terminal)) return;
    final view = _viewOf(terminal);
    if (view == null) {
      // No longer one of ours, as when its ruddr.chat names no chat here.
      _drop(terminal.address);
      return;
    }
    final before = _views[terminal.address];
    _views[terminal.address] = view;
    // Ready once its record has hc's word too: before, its record's own
    // turn to ready tells it ([_onMoved]), so one ready is told once.
    if (view.live &&
        turnEnded(view.status?.state) &&
        _readyIn(_moves.recordOf(view.chatId))) {
      _tellReady(view.chatId);
    }
    // Its turn ended again: what waited for it to be ready goes in.
    if (turnEnded(view.status?.state) && !turnEnded(before?.status?.state)) {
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
  /// to the fleet as it is: the live agent a relaunch's resume runs, which
  /// joins once its chat's row has it back (§8.6), while the row still marks
  /// the relaunch: its chat paused, or Pause all waiting to stop it as it's
  /// up (S696), relaunching, with its resume under way.
  bool _joinsLater(HcTerminal terminal) {
    if (_views.containsKey(terminal.address)) return false;
    final chatId = chatIdOf(terminal);
    if (!terminal.live) return false;
    final state = _stateOf(chatId);
    return _chats[chatId] != null &&
        state.relaunching &&
        (state.pausedAt != null || state.inPauseAll) &&
        _launchingNow(chatId!);
  }

  /// Types what [terminal]'s chat holds for its agent, in the order it
  /// came, as its record's held typing asks, its ask [ask] (S156, A5: at
  /// work or at rest, never while it moves, pauses past its mark or
  /// picks): what waited for a member an @ named, once that one is ready,
  /// too (§21). Its record's ask types the next one alone, its own turn
  /// ask, proven by its own line, and the rest wait for its next held
  /// typing (S296, R1). Each is marked going
  /// before hc types it and typed once hc answers; a typed one holds
  /// nothing back, and goes once the transcript holds it
  /// ([_wentInBy]). A refusal puts it back to waiting, typed again at
  /// the agent's next readiness; while hc says the launch is still
  /// starting, it tries again every [firstTaskRetry], for up to
  /// [attentionAfter]. A lost answer leaves it going until it is settled
  /// ([settleAfter]), and nothing after it goes in meanwhile. A new chat's
  /// first message goes alike.
  ///
  /// Here alone what you wrote takes its order, your messages and your notes in
  /// one line, whatever the agent was doing meanwhile (S967): a note goes in
  /// ahead of the first message that waits where you wrote it before
  /// ([_typeYoursAhead]), and after it where you didn't, once none is held
  /// ([takesTyping]).
  ///
  /// None goes in while your PC's disk takes no writes (S749): that it went in
  /// couldn't be kept, and it would go in again. It waits, in its order, until the
  /// disk takes them ([disk]).
  void _typeHeld(HcTerminal terminal, {required int ask}) {
    final chatId = chatIdOf(terminal);
    final address = terminal.address;
    // Its record's held typing finds nothing to type: the held ones wait
    // for its next ready (S156, A5), or none waits, and they went.
    void untyped() {
      _report(chatId, m.NotTyped(address, ask: ask));
      if (chatId != null) _heldWent(chatId);
    }

    // A place ahead whose insert hasn't landed: its record's typing waits
    // for it, and goes on once it's stored or leaves (§22, as before).
    if (chatId != null &&
        !_typingHeld.contains(chatId) &&
        _isAgentOf(address, chatId) &&
        terminal.live &&
        _placeAhead(chatId)) {
      _typingAfterPlace[chatId] = (address, ask);
      return;
    }
    if (chatId == null ||
        _typingHeld.contains(chatId) ||
        !_isAgentOf(address, chatId) ||
        !terminal.live ||
        (_nextHeld(chatId) == null && _yoursAhead(chatId) == null)) {
      if (_typingHeld.contains(chatId)) _askedMeanwhile.add(chatId!);
      untyped();
      return;
    }
    _typingHeld.add(chatId);
    final waited = Stopwatch()..start();
    var typed = 0;
    // Whether what answers its ask has it: the lane it goes in by, or a place
    // ahead. However else this ends, it's answered that nothing went in: its
    // record asks for no other until then, so all that's held would wait for
    // good.
    var answered = false;
    unawaited(() async {
      try {
        while (true) {
          if (_disk?.stop != null) return;
          // What you wrote before the first that waits goes in ahead of it, by
          // an ask of its own (S967): that one is its record's next held typing.
          final (:went, :why) = await _typeYoursAhead(chatId, address);
          if (went != null) {
            if (went) {
              typed++;
            } else if (why != null &&
                _notSettled(why) &&
                waited.elapsed < attentionAfter) {
              await Future<void>.delayed(firstTaskRetry);
              if ((gateway.terminals[address]?.live ?? false) &&
                  _isAgentOf(address, chatId)) {
                continue;
              }
            }
            answered = true;
            _report(
              chatId,
              m.NotTyped(
                address,
                ask: ask,
                blocked: why == null
                    ? _moves.recordOf(chatId)?.waitsOnYou ?? false
                    : _asksYou(why),
              ),
            );
            return;
          }
          // One took its place ahead meanwhile, as before this typing began.
          if (_placeAhead(chatId)) {
            answered = true;
            _typingAfterPlace[chatId] = (address, ask);
            return;
          }
          var next = _nextHeld(chatId);
          // What goes in is known by the agent it goes into now, whatever it
          // was sent to or stood behind (S804): a command this one keeps is
          // Not sent, and any other goes behind the note its move is owed.
          while (next != null) {
            if (_keptFrom(chatId, next) case final why?) {
              await _leftNotSent(next, why);
            } else if (!await _holdMoveNote(
              chatId,
              next.text,
              theirs: next.caller != null,
            )) {
              break;
            }
            next = _nextHeld(chatId);
          }
          if (next == null) return;
          final message = await _setHeld(
            next,
            HeldState.going,
            since: _sinceNow(chatId),
          );
          if (message == null) {
            // The server stops, and let go of it. Refused by the disk, it waits
            // still. One you cancelled as it was marked is gone, and the next
            // goes in its place.
            if (_closed) return;
            if (_held[chatId]?.any((it) => it.id == next!.id) ?? false) return;
            continue;
          }
          // Yours is watched going in (L103, S335): one with a send, left
          // in its box, lets go, and says Not sent. So is Ruddr's own note,
          // which yours comes after: left there, its Enter goes at its
          // agent's rest ([_settleUnread]; S853).
          final going = message.whose == Whose.agents
              ? null
              : _goingInFor(
                  address,
                  chatId,
                  message.text,
                  send: message.sendId,
                  leftInBox: message.whose == Whose.yours
                      ? () => _heldLeftInBox(message, address, ask: ask)
                      : null,
                );
          // Its own words left in the box before, when it's their Send again,
          // held as its agent asked you something (S755).
          _GoingIn? itsLeft;
          answered = true;
          try {
            await _inLane<Object>(
              address,
              () async {
                if (_yourAnswers[address] case final answer?) await answer;
                // Yours goes behind none left in the box (S335), but for its
                // own: while the box still holds that, it takes Enter alone,
                // as any Send again does (S653).
                if (going != null) {
                  if (_leftIn[chatId] case final left?
                      when left.send != null && left.send == message.sendId) {
                    itsLeft = left;
                  }
                  await _notBehindLeft(address, chatId, send: itsLeft?.send);
                  if (itsLeft != null && await _stillInBox(address, going)) {
                    return _enterAlone(address);
                  }
                }
                return _send(
                  address,
                  message.text,
                  sender: _senderHeld(message),
                  going: going,
                  inBox: () => _setHeld(message, HeldState.inBox),
                );
              },
              going: going,
              ask: ask,
              form: formDigest(_heldForm(chatId, message)),
              held: message.id,
              moveNote: isMoveNote(message.text),
            );
          } on _BehindLeft catch (behind) {
            // Behind one left in its box, it lets go refused, its words
            // back in their box, and so does each of yours waiting after
            // it, behind the same one: none waits for a ready that may not
            // come (S335).
            await _refuseBehindLeft(chatId, message, behind.why.message);
            return;
          } on Object catch (error) {
            // Nothing went in: its box holds what it held.
            if ((_refused(error), itsLeft) case (true, final left?)) {
              _leftIn.putIfAbsent(chatId, () => left);
            }
            if (_notSettled(error) && waited.elapsed < attentionAfter) {
              // Tried again, by the lane or not at all.
              answered = false;
              if (await _setHeld(message, HeldState.waiting) == null) return;
              await Future<void>.delayed(firstTaskRetry);
              if (!(gateway.terminals[address]?.live ?? false) ||
                  !_isAgentOf(address, chatId)) {
                return;
              }
              continue;
            }
            if (error is HcException) {
              _log('hc refused chat $chatId\'s held message: $error');
              // Again at its next readiness, or once you answered.
              await _setHeld(message, HeldState.waiting);
              return;
            }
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
            } else if (_held[chatId]?.any((it) => it.id == message.id) ??
                false) {
              // hc may have typed it: the transcript tells, or it settles.
              _lostAt[chatId] = _now();
              _settleGoing(chatId);
            } else {
              // Its line came before hc's answer was lost: it went in.
              typed++;
            }
            return;
          }
          typed++;
          // Its fate waits for its watch, which hc's answer started.
          if ((going, message.sendId) case (final going?, final sendId?)) {
            sendOnce.watching(sendId, going.watched);
          }
          // One Up pulled back goes once hc takes it: no line of yours
          // holds it (S57).
          if (message.goesAsTaken) {
            await _unhold(message);
          } else {
            await _setHeld(message, HeldState.typed);
          }
          // Its record's ask is this one's alone: what waits after it goes
          // in at its record's next held typing, an ask of its own.
          return;
        }
      } finally {
        // Left open as the server stops: it may be marked as going in on disk,
        // and by that ask the next start knows it never did ([_untypedOf]; S938).
        if (!answered && !_closed) {
          _report(chatId, m.NotTyped(address, ask: ask));
        }
        _typingHeld.remove(chatId);
        // Its record's batches went once one went in; what still waits is
        // held again, for its next held typing, and so is what one refused
        // leaves when its next came before this one was over.
        // What waited behind it all is told ready as its record has the last
        // of it gone ([_onMoved]), never here, before it does.
        final asked = _askedMeanwhile.remove(chatId);
        _heldWent(chatId, again: typed > 0 || asked);
      }
    }());
  }

  /// What you wrote chat [chatId]'s agent beside your messages ([yoursOwed])
  /// that goes in ahead of the first its line holds still to go in (S967): what
  /// you wrote before that was sent, or, with no `before`, all of it, once yours
  /// go ahead of what others sent (S916; [m.AgentRecord.yoursFirst]). It goes by
  /// where that one stands alone, whatever holds it. Null where nothing is owed,
  /// while one is going in, and ahead of Ruddr's own and what Up pulled back,
  /// which stand ahead of yours.
  ({DateTime? before})? _yoursAhead(int chatId) {
    if (!(yoursOwed?.owesYours(chatId) ?? false)) return null;
    final record = _moves.recordOf(chatId);
    for (final message in _inLine(chatId)) {
      switch (message.state) {
        case HeldState.typed:
          continue;
        case HeldState.going || HeldState.inBox:
          return null;
        case HeldState.waiting:
          if ((record?.holdsTheirs ?? false) && !_entersPausing(message)) {
            continue;
          }
          if (message.pulledBack) return null;
          return switch (message.whose) {
            Whose.yours => (before: message.at),
            Whose.agents => (
              before: (record?.yoursFirst ?? false) ? null : message.at,
            ),
            // An ask of yours with no words of yours is yours still (S900).
            Whose.ruddrs => message.asksAlone ? (before: message.at) : null,
          };
      }
    }
    return null;
  }

  /// Types what goes in ahead of the first chat [chatId]'s line holds
  /// ([_yoursAhead]) into [address], its live agent. Returns whether it `went` in,
  /// and `why` hc refused it, none where its record did; null for nothing to go,
  /// or what couldn't be read, which holds nothing back.
  Future<({bool? went, Object? why})> _typeYoursAhead(
    int chatId,
    String address,
  ) async {
    const nothing = (went: null, why: null);
    final ahead = _yoursAhead(chatId);
    if (ahead == null) return nothing;
    Object? why;
    try {
      final went = await yoursOwed!.typeBefore(
        chatId,
        before: ahead.before,
        type: (text, gives) async {
          if (_yourAnswers[address] case final answer?) await answer;
          if (_closed || _liveAgentOf(chatId)?.id != address) return false;
          // As [takesTyping]'s, whose place this takes past what's held (S749).
          if (_disk?.stop != null) return false;
          try {
            return await _typeNote(
              chatId,
              text,
              yours: true,
              gives: gives,
              ahead: true,
            );
          } on Object catch (error) {
            _log('chat $chatId\'s agent didn\'t take your notes: $error');
            why = error;
            return false;
          }
        },
      );
      return (went: went, why: why);
    } on Object catch (error) {
      _log.couldNot('read what you wrote chat $chatId\'s agent', error);
      return nothing;
    }
  }

  /// Follows [message], in its agent's box, until its Enter went, as
  /// [entered] tells (S661): typed then, as any held one hc answered, and
  /// what stood behind it goes in. Once its agent's terminal ended, its box
  /// with it, it waits as before it was typed. An Enter whose answer was
  /// lost may have gone: the transcript tells, or it settles.
  Future<void> _afterBox(HeldMessage message, Future<Object?> entered) async {
    final chatId = message.chatId;
    try {
      await entered;
      await _setHeld(message, HeldState.typed);
      _heldWent(chatId, again: true);
    } on HcException catch (error) {
      _log('chat $chatId\'s message went with its agent\'s box: $error');
      await _setHeld(message, HeldState.waiting);
    } on Object catch (error) {
      _log('chat $chatId\'s message is still in its agent\'s box: $error');
      // The server stopped as it waited: the next start's to press. Else its
      // Enter may have gone: its box, looked at again, tells (S750).
      if (!_closed) await _setHeld(message, HeldState.going);
      _lostAt[chatId] = _now();
      _settleGoing(chatId);
    }
  }

  /// The chats whose message in their agent's box this server presses Enter
  /// for ([_enterInBox]).
  final _enteringBox = <int>{};

  /// Presses the Enter of chat [chatId]'s message that waits in its agent's
  /// box, when it has one that no typing of this server's sees to, as one a
  /// server before typed and stopped by (S661): once no question of its
  /// agent's would take it, as [WordsIn] looks.
  void _enterInBox(int chatId) {
    final message = _held[chatId]
        ?.where((each) => each.state == HeldState.inBox)
        .firstOrNull;
    final agent = _liveAgentOf(chatId);
    if (message == null || agent == null || _closed) return;
    // Left as it is for the version that can read its record (S888).
    if (_moves.isUnread(chatId)) return;
    if ((_unanswered[agent.id] ?? 0) > 0 || !_enteringBox.add(chatId)) return;
    final entered = _wordsIn.enterWaiting(agent.id).then((_) {
      for (final it in [...?_moves.recordOf(chatId)?.liveAsks]) {
        if (it.isTurn && it.phase == m.AskPhase.asked) {
          _report(chatId, m.LaneAnswered(it.terminal, ask: it.id));
        }
      }
    });
    unawaited(
      _afterBox(message, entered).whenComplete(
        () => _enteringBox.remove(chatId),
      ),
    );
  }

  /// The held messages of each chat its record counts, by their ids (S168):
  /// each is told it once ([m.Held]), or counted by the move that held it.
  final _countedHeld = <int, Set<int>>{};

  /// What chat [chatId] holds for its agent, waiting or going in.
  List<HeldMessage> _waitingHeld(int chatId) => [
    for (final message in _inLine(chatId))
      if (message.state != HeldState.typed) message,
  ];

  /// What chat [chatId] holds in the order it goes in (§21): as it came, but
  /// yours ahead of what others sent once any of theirs waited for your answer
  /// (S916; [m.AgentRecord.yoursFirst]). What's going in already, or did, stays
  /// ahead of what waits.
  List<HeldMessage> _inLine(int chatId) {
    final held = _held[chatId] ?? const <HeldMessage>[];
    if (!(_moves.recordOf(chatId)?.yoursFirst ?? false)) return held;
    bool ahead(HeldMessage message) =>
        message.state != HeldState.waiting || _goesWithYours(message);
    return [
      ...held.where(ahead),
      ...held.where((message) => !ahead(message)),
    ];
  }

  /// Squares chat [chatId]'s record's held batches with what it holds
  /// (S168): none waiting or going, its open batches go. With [again],
  /// after a typing that took some or once what held them back let go,
  /// they all go, and each still waiting is held anew, for its record's
  /// next held typing.
  void _heldWent(int chatId, {bool again = false}) {
    final record = _moves.recordOf(chatId);
    if (record == null) return;
    final waiting = _waitingHeld(chatId);
    final open = [
      for (final batch in record.batches)
        if (batch.open) batch.id,
    ];
    if (waiting.isEmpty) {
      _countedHeld.remove(chatId);
      for (final batch in open) {
        _report(chatId, m.HeldGone(batch));
      }
    } else if (again) {
      _countedHeld[chatId] = {for (final message in waiting) ?message.id};
      _report(
        chatId,
        m.HeldAnew(
          gone: open,
          yours: [for (final message in waiting) _entersPausing(message)],
          asItStands: {
            for (final (index, message) in waiting.indexed)
              if (message.whose == Whose.yours &&
                  _beginsNoWork(chatId, message.text))
                index,
          },
        ),
      );
    }
  }

  /// Whether [message] goes in with yours: yours itself, or a note Ruddr has go
  /// in ahead of yours, as its role's; none of another agent's, nor what Up
  /// pulled back ([HeldMessage.pulledBack]).
  static bool _goesWithYours(HeldMessage message) =>
      message.whose != Whose.agents && !message.pulledBack;

  /// Whether a pausing agent still takes [message] (S685): yours, but one
  /// that waits for a member its @ named, once its agent or that member was
  /// pulled to pause after it ([_heldWaits]).
  static bool _entersPausing(HeldMessage message) =>
      _goesWithYours(message) && (message.forChatId == null || message.wakes);

  /// Whether [message], next in [chatId]'s line, is a command of yours that its
  /// agent refuses as it works (AgentProgram.takesAtWork), and it works now, as
  /// on the note of the move that brought it in (S791): it waits until its
  /// record has its agent at rest ([_atRestIn]).
  bool _waitsForRest(int chatId, HeldMessage message) =>
      _isCommandForRest(chatId, message) && !_atRestIn(_moves.recordOf(chatId));

  /// Whether [message] is a command of yours that chat [chatId]'s agent takes
  /// at rest alone.
  bool _isCommandForRest(int chatId, HeldMessage message) {
    final name = _commandIn(
      chatId,
      message.text,
      theirs: message.caller != null,
    );
    final program = _programOf(chatId);
    return name != null &&
        program != null &&
        !program.takesAtWork(name, _versionOf(chatId, program));
  }

  /// The command [text] is to chat [chatId]'s agent, by its name
  /// ([MessageChips.commandOf]); null for a plain message, and for another
  /// agent's, [theirs], which goes in as its mail, never as a command.
  String? _commandIn(int chatId, String text, {required bool theirs}) =>
      switch (_programOf(chatId)) {
        final program? when !theirs => MessageChips.commandOf(text, program),
        _ => null,
      };

  /// Why held [message] can't go into chat [chatId]'s agent (S804): it's a
  /// command of yours that this agent keeps for its terminal, held for another
  /// that the chat left meanwhile ([MessageChips.keptIn]). Null when it can.
  String? _keptFrom(int chatId, HeldMessage message) =>
      switch (_programOf(chatId)) {
        final program? when message.whose == Whose.yours => MessageChips.keptIn(
          message.text,
          program,
          _versionOf(chatId, program),
        ),
        _ => null,
      };

  /// Whether [record]'s agent is at rest, or its turn failed, whatever is held
  /// for it, as that is about to be typed too.
  static bool _atRestIn(m.AgentRecord? record) =>
      record?.settledWith(held: 0, failed: true, typing: true) ?? false;

  /// The message [chatId]'s agent takes next (§21): the oldest waiting
  /// one, unless one going is ahead of it, its chat is marked pausing,
  /// after which nothing is typed, or it waits for the member its @ named
  /// to be ready. Pausing, it takes the oldest of yours alone, the rest
  /// waiting until it's back ([_entersPausing]; S685), and so it does while a
  /// usage limit holds it, the rest waiting until it goes on (S818). The
  /// oldest is the first in its line ([_inLine]). Null for none.
  HeldMessage? _nextHeld(int chatId) {
    if (!_chats.containsKey(chatId)) return null;
    final yoursAlone = _moves.recordOf(chatId)?.holdsTheirs ?? false;
    for (final message in _inLine(chatId)) {
      // Its insert hasn't landed: nothing goes past it.
      if (message.id == null) return null;
      switch (message.state) {
        case HeldState.typed:
          continue;
        case HeldState.going || HeldState.inBox:
          return null;
        case HeldState.waiting:
          if (yoursAlone && !_entersPausing(message)) continue;
          // It and what came after it wait for the member its @ named.
          if (message.forChatId case final named? when !_namedReady(named)) {
            return null;
          }
          if (_waitsForRest(chatId, message)) return null;
          return message;
      }
    }
    return null;
  }

  /// Chat [chatId] is pulled to pause (S685; §21). What was held before the
  /// pull waits until its agent is back, and wakes nobody meanwhile, a
  /// restart's look included ([wakingHeld]): what others sent it, what of
  /// yours waits for a member its @ named, and what of yours another chat
  /// holds for it by its @. No pause waits for one with an @ from then on.
  void _heldWaits(int chatId) {
    final counted = <int>{};
    for (final MapEntry(key: holder, value: held) in _held.entries) {
      for (final message in held.toList()) {
        if (!message.wakes || message.id == null) continue;
        final waits = holder == chatId
            ? !_goesWithYours(message) || message.forChatId != null
            : message.forChatId == chatId;
        if (!waits) continue;
        _setWakes(message, false);
        if (_goesWithYours(message)) counted.add(holder);
      }
    }
    for (final holder in counted) {
      if (_moves.recordOf(holder)?.openPause?.holdsTheirs ?? false) {
        _heldWent(holder, again: true);
      }
    }
  }

  /// Chat [chatId]'s agent is back from its pause, or its pause was called
  /// off: what it holds for a member your @ named goes on as any such
  /// message does (§21; S685). It brings that member back, whoever paused
  /// it, and goes in once that one is ready.
  void _heldGoesOn(int chatId) {
    for (final message in [...?_held[chatId]]) {
      if (message.forChatId == null || message.wakes) continue;
      _setWakes(message, true);
      for (final each in _namedAsleep(chatId, message.text)) {
        if (_moves.recordOf(each)?.stand is m.Ended) continue;
        // Not your word of now: a pull its chat is yet to hear holds both.
        _resumeLogged(each, pull: _pullRead);
      }
    }
  }

  /// Whether [message] wakes its paused agent, and the one its @ named, is
  /// [wakes] now ([wakingHeld]): in memory at once, then on disk.
  void _setWakes(HeldMessage message, bool wakes) {
    final held = _held[message.chatId];
    final at = held?.indexWhere((each) => each.id == message.id) ?? -1;
    if (at < 0) return;
    held![at] = held[at].copyWith(wakes: wakes);
    unawaited(
      _heldWrites
          .run(
            message.id!,
            () => withSession(
              (db) => HeldMessage.db.updateWhere(
                db,
                where: (t) => t.id.equals(message.id),
                columnValues: (t) => [t.wakes(wakes)],
              ),
            ),
          )
          .then<void>(
            (_) {},
            onError: (Object error) {
              _log(
                'could not move chat ${message.chatId}\'s held message: '
                '$error',
              );
            },
          ),
    );
  }

  /// [_setWakes]'s and [_writeAgain]'s writes, one after the other for each
  /// message.
  final _heldWrites = KeyedSerial<int>('held messages');

  /// The program of the agent what chat [chatId] holds goes to
  /// ([m.AgentRecord.heldFor]; S804); null for one the server doesn't know.
  AgentProgram? _heldProgramOf(int chatId) =>
      switch (_moves.recordOf(chatId)?.heldFor) {
        final kind? => programOf(kind),
        null => _programOf(chatId),
      };

  /// [text], with your picks where [chips] has them in it, as chat [chatId]
  /// holds it (S804): in the form of the agent it goes to ([_heldProgramOf];
  /// S757), so what shows, what's typed and what decides its way read one text;
  /// as it stands with none picked, or for an agent that can't take one of
  /// them.
  ({String text, List<MessageChip>? chips}) _writtenHeld(
    int chatId,
    String text,
    List<MessageChip>? chips,
  ) {
    if (chips == null || chips.isEmpty) return (text: text, chips: null);
    if (_heldProgramOf(chatId) case final program?) {
      try {
        return MessageChips.written(text, chips, program);
      } on AgentException catch (error) {
        _log('chat $chatId\'s held message keeps its form: ${error.message}');
      }
    }
    return (text: text, chips: chips);
  }

  /// Writes again what chat [chatId] holds that waits, for the agent it goes to
  /// from now ([_writtenHeld]; S804), as with a message that moves its chat to
  /// another, a second pick, or a move that fails: in memory at once, then on
  /// disk, and to its watchers. What's on its way in stays as it was typed,
  /// written again should it wait once more ([_setHeld]).
  void _writeHeldAgain(int chatId) {
    for (final message in [...?_held[chatId]]) {
      if (message.id == null || message.state != HeldState.waiting) continue;
      final same = identical(_writeAgain(message), message);
      // It shows as a goal only where that agent keeps it ([_goalHeld]).
      if (same && typedGoalOf(message.text, ownWords: const {}) != null) {
        _showHeld(message);
      }
    }
  }

  /// [_writeHeldAgain], of [message] alone; the message as it's held now.
  HeldMessage _writeAgain(HeldMessage message) {
    final chatId = message.chatId;
    final held = _held[chatId];
    final at = held?.indexWhere((each) => each.id == message.id) ?? -1;
    if (at < 0 || message.state != HeldState.waiting) return message;
    final (:text, :chips) = _writtenHeld(chatId, message.text, message.chips);
    if (text == message.text) return message;
    final written = held![at] = message.copyWith(text: text, chips: chips);
    _showHeld(written);
    unawaited(
      _heldWrites
          .run(
            message.id!,
            () => withSession(
              (db) => HeldMessage.db.updateRow(
                db,
                written,
                columns: (t) => [t.text, t.chips],
              ),
            ),
          )
          .then<void>(
            (_) {},
            onError: (Object error) {
              _log('could not write chat $chatId\'s held message: $error');
            },
          ),
    );
    return written;
  }

  /// [message] moved to [state], on disk, then in memory; null when the
  /// write failed, as for one Cancel deleted meanwhile. Waiting again, it's
  /// written for the agent it goes to now ([_writeAgain]).
  Future<HeldMessage?> _setHeld(
    HeldMessage message,
    HeldState state, {
    _Since? since,
  }) async {
    // A null would clear it: a typed one keeps when and where it went.
    HeldMessage movedOf(HeldMessage message) => since == null
        ? message.copyWith(state: state)
        : message.copyWith(
            state: state,
            sentAt: since.at.toUtc(),
            sentAfter: since.after.toString(),
            sentReports: since.reports,
            sentMidTurn: since.midTurn?.toString(),
          );
    try {
      await withSession(
        (db) => HeldMessage.db.updateRow(
          db,
          movedOf(message),
          columns: (t) => [
            t.state,
            t.sentAt,
            t.sentAfter,
            t.sentReports,
            t.sentMidTurn,
          ],
        ),
      );
    } on Object catch (error) {
      _log('could not move chat ${message.chatId}\'s held message: $error');
      return null;
    }
    final held = _held[message.chatId];
    final at = held?.indexWhere((each) => each.id == message.id) ?? -1;
    if (at < 0) return null;
    // A pull may have come meanwhile ([_setWakes]).
    final before = held![at].state;
    final moved = held[at] = movedOf(held[at]);
    if (state != HeldState.waiting) return moved;
    final waits = _writeAgain(moved);
    // Its agent's queue may have shown it until now ([_showsElsewhere]).
    if (before == HeldState.typed) _showHeld(waits);
    return waits;
  }

  /// Has chat [chatId]'s message that [went] in go from where it waited (§21,
  /// §9.4; S857), found by its ask alone: its watch as it goes into its box
  /// (L103, S335), its place in that box, and, once its agent took it, the row
  /// that held it, unless that waits again already ([_showsQueued] for one
  /// queued). One of yours that stood with no line (S752) is drawn by that line
  /// instead. Told as its line is read ([asRead]), and again as its record takes
  /// it, which finds it gone.
  void _wentInBy(int chatId, m.WentIn went, {bool asRead = false}) {
    for (final going in [...?_goingIn[chatId]]) {
      if (going.ask == went.ask) going.cameIn();
    }
    final send = went.send;
    final left = switch (_leftIn[chatId]) {
      final left? =>
        !went.queued &&
            (left.ask == went.ask || send != null && left.send == send),
      null => false,
    };
    if (left) _leftIn.remove(chatId);
    final stood =
        !went.queued &&
        sendOnce.unseenOf(chatId).any((it) => it.sendId == send);
    if (stood) tellLineGone(chatId, SendOnce.unseenItem(send!));
    if (send != null && (left || stood)) {
      sendOnce.lineCame(chatId, send, went.line);
    }
    // Being written down, it has no row to find by its ask yet.
    final holding = (chatId, went.ask);
    if (_holdingAsks.containsKey(holding) &&
        (!went.queued || _holdingAsks[holding] == null)) {
      _holdingAsks[holding] = (line: went.line, queued: went.queued);
    }
    if (_heldRow(chatId, went.held) case final message?) {
      // Its record's ask is in, as when hc's answer to it was lost (S156).
      _report(chatId, m.Typed(went.terminal, ask: went.ask));
      // One in its agent's own queue goes as that shows it ([_showsQueued]).
      if (went.queued) return;
      if (asRead) _tellGoesIn(message);
      unawaited(_takenBy(message, went.line));
    }
  }

  /// Lets go what the server held of the message whose enqueue at [place] chat
  /// [chatId]'s transcript shows waiting in its agent's own queue, as [line], by
  /// its ask ([m.AskRec.queuedIn]; S857). Its row goes here, never by the enqueue
  /// alone: one pulled back since, both read at once after a restart, is in no
  /// queue, and stays held.
  void _showsQueued(int chatId, String line, TranscriptPlace? place) {
    final record = _moves.ahead(chatId);
    if (record == null || place == null) return;
    for (final ask in record.asks) {
      if (ask.held == null || ask.queuedIn == null) continue;
      if (record.terminalAt(ask.terminal)?.placeAt(ask.queuedIn) != place) {
        continue;
      }
      if (_heldRow(chatId, ask.held) case final message?) {
        _tellGoesIn(message);
        unawaited(_takenBy(message, line));
      }
      return;
    }
  }

  /// Told each held message its agent's transcript shows went in, by its chat and
  /// its item, while it's held still: the list's, whose row says its words until
  /// its own line comes (L602). One that its agent's queue shows is given so too,
  /// though [heldOf] has it no more (S934).
  void Function(int chatId, ChatItem item)? goesIn;

  void _tellGoesIn(HeldMessage message) {
    if (!_isDrawn(message)) return;
    goesIn?.call(message.chatId, _heldItem(message.chatId, message));
  }

  /// Chat [chatId]'s held message [id], typed or going in; null for one that
  /// waits, or went, and for no id.
  HeldMessage? _heldRow(int chatId, int? id) => id == null
      ? null
      : _held[chatId]
            ?.where((it) => it.id == id && it.state != HeldState.waiting)
            .firstOrNull;

  /// Where what's done now stands in chat [chatId]'s transcripts, to keep
  /// ([placeOf]); before its tail reads one, past what its record last heard
  /// of it.
  TranscriptPlace placeNow(int chatId) {
    final live = _moves.recordOf(chatId)?.liveTerminal;
    return placeOf?.call(chatId) ??
        live?.placeAt(live.newest) ??
        TranscriptPlace.start;
  }

  /// Whether the line at [place] comes since what the server did [after] it
  /// had read chat [chatId]'s transcripts so far (S674; [comesAfter]); one
  /// with no place is an earlier line's told again.
  /// What a server before S674 kept, with no place, goes by its date,
  /// [done], against the line's, [at].
  bool _isSince(
    int chatId,
    DateTime at,
    TranscriptPlace? place,
    DateTime done,
    TranscriptPlace? after,
  ) => after == null
      ? at.millisecondsSinceEpoch >= done.millisecondsSinceEpoch
      : place != null &&
            !comesAfter(
              chatId,
              (place: after, at: done),
              (
                place: place,
                at: at,
              ),
            );

  /// Whether Ruddr typed into chat [chatId]'s agent the message whose enqueue
  /// recorded [words] at [at] (S220), with as many [images] of yours, or, with
  /// none told, Claude's placeholders for them before those words
  /// ([Enqueued.images]), its line at [place]: an ask of its record's, which is told it there
  /// and then ([_lineTook]). An enqueue names no origin: Claude's own, as its
  /// `/rate-limit-options` or a scheduled task, and words typed into its
  /// terminal are no ask's, so they never show as yours and never bind one.
  ///
  /// Each ask is one enqueue's, the first that reads as it: one Claude queued
  /// again with the same words, as its own `/rate-limit-options` after yours, is
  /// none of Ruddr's. An enqueue read again, as a start's read back reads it, is
  /// still the one it was, known by its time.
  bool typedQueued(
    int chatId,
    String words,
    DateTime at,
    TranscriptPlace place, {
    int? images,
  }) {
    final sent = images == null
        ? withoutImageMarks(words, _programOf(chatId))
        : (words: words, images: images);
    final typed = _typedText(chatId, sent.words, marked: sent.images);
    final (:form, :before) = _formsOf(typed);
    final record = _moves.ahead(chatId);
    if (record == null) return false;
    final ms = at.millisecondsSinceEpoch;
    if (record.liveAsks.any(
      (it) =>
          it.waiting &&
          it.queuedAt?.millisecondsSinceEpoch == ms &&
          (it.form == form || it.form == before),
    )) {
      return true;
    }
    // Read again, once it's taken: told already, it's no other's.
    final live = record.liveTerminal;
    final proven = live?.proven ?? const <String, m.Place?>{};
    if (proven.values.any((it) => it != null && live!.placeAt(it) == place)) {
      return true;
    }
    // Its item's id, past those of the same millisecond told already.
    var n = 0;
    while (proven.containsKey(ChatTail.queuedId(at, n))) {
      n++;
    }
    return _lineTook(
      chatId,
      typed,
      at: at,
      line: ChatTail.queuedId(at, n),
      place: place,
      queued: true,
    );
  }

  /// Tells chat [chatId]'s record each message among [items], its
  /// transcript's lines, that its agent took, at a prompt's start or into
  /// the turn under way, or that waits in Claude's own queue (S207):
  /// yours, another agent's or the server's resume, as its line reads
  /// ([_lineTook]).
  /// [places] tells where the line of each stands, by its id (S674), and
  /// [left] which of them left that queue since ([proveAll]).
  void transcriptTakes(
    int chatId,
    List<ChatItem> items, {
    required Map<String, TranscriptPlace> places,
    Set<String> left = const {},
  }) {
    for (final item in items) {
      if (takenWords(item) case final text?) {
        final place = places[item.id];
        _lineTook(
          chatId,
          text,
          at: item.at,
          line: item.id,
          place: place,
          queued: item.queued,
          whole: _commandWhole(item),
        );
        if (item.queued && !left.contains(item.id)) {
          _showsQueued(chatId, item.id, place);
        }
      }
    }
  }

  /// Tells chat [chatId]'s record that its transcript's [line], written [at],
  /// at [place], holds [text] as its agent took it, or, [queued], as it waits in
  /// Claude's own queue (S207; [m.Took]): the one place a line is matched to
  /// what was typed (S857). Its record finds the turn ask it is, by its words
  /// digested, and proves that ask's turn over by it; a line read again, as a
  /// start's read back reads one, proves nothing twice, known by its id. The
  /// message it shows went in goes from where it waited at once
  /// ([_wentInBy]). Returns whether it's an ask's.
  ///
  /// Told while its live terminal has a turn ask open, and to each with a message
  /// that closed with no line of its transcripts shown yet ([m.AskRec.unread]):
  /// whose wait it ends, where it's another's ([m.Lineless]).
  bool _lineTook(
    int chatId,
    String text, {
    required DateTime at,
    required String line,
    required TranscriptPlace? place,
    bool queued = false,
    bool whole = false,
    bool draws = true,
  }) {
    final record = _moves.recordOf(chatId);
    if (record == null) return false;
    final terminals = {
      if (record.liveAsks.any((it) => it.isTurn)) ?record.liveTerminal?.address,
      for (final it in record.asks)
        if (it.unread) it.terminal,
    };
    if (terminals.isEmpty) return false;
    final (:form, :before) = _formsOf(text);
    for (final terminal in terminals) {
      // Read again: it proves nothing twice.
      if (record.terminalAt(terminal)?.proven.containsKey(line) ?? false) {
        continue;
      }
      final took = m.Took(
        terminal,
        form: form,
        formBefore: before,
        at: at.toUtc(),
        queued: queued,
        line: line,
        whole: whole,
        draws: draws,
        place: place,
      );
      final went = _moves.foresee(chatId, took);
      _report(chatId, took);
      for (final it in went) {
        _wentInBy(chatId, it, asRead: true);
      }
      if (went.isNotEmpty) return true;
    }
    return false;
  }

  /// Whether [item]'s line is all the command it stands for asked (S531;
  /// [m.Took.whole]): a goal paused, resumed or cleared, which begins no
  /// turn of its own.
  static bool _commandWhole(ChatItem item) => switch (item.goalLine) {
    GoalLine(
      typedAs: _?,
      step: GoalStep.paused || GoalStep.resumed || GoalStep.cleared,
    ) =>
      true,
    _ => false,
  };

  /// Tells chat [chatId]'s record that its agent took the server's typed
  /// note [text], as its agent recorded it, at a prompt's start or into
  /// the turn under way, or, [queued], that it waits in Claude's own queue
  /// (S296): its transcript's [line], written [at], draws nothing, and proves
  /// the turn ask that typed it as a drawn message's line proves one
  /// ([_lineTook]). So does a command of yours its agent ran itself, all its
  /// ask asked for ([whole]; S740), which stands as your message from there
  /// (S752).
  void noteTaken(
    int chatId,
    String text, {
    required DateTime at,
    required String line,
    required TranscriptPlace place,
    bool queued = false,
    bool whole = false,
    bool mail = false,
  }) {
    _lineTook(
      chatId,
      _typedText(chatId, text),
      at: at,
      line: line,
      place: place,
      queued: queued,
      whole: whole,
      // A command its agent ran itself draws nothing (S752).
      draws: !whole,
    );
    // Another agent's shows until its own line comes (S752).
    if (queued && !mail) _showsQueued(chatId, line, place);
  }

  /// Tells chat [chatId]'s record that its transcript, read at its start
  /// up to where its tail began, ended a turn at [endedAt], its newest end
  /// there (S296, R4; [m.AsksRead]): each open turn ask asked by then that
  /// no line proved closes unproven, never carried forward.
  void asksRead(
    int chatId, {
    required DateTime endedAt,
    required TranscriptPlace? place,
  }) {
    final record = _moves.recordOf(chatId);
    final live = record?.liveTerminal;
    if (live == null || !record!.liveAsks.any((it) => it.isTurn)) return;
    final open = {for (final it in record.liveAsks) it.id};
    unawaited(
      _moves
          .ask(
            chatId,
            m.AsksRead(live.address, endedAt: endedAt.toUtc(), place: place),
          )
          .then<void>(
            (asked) {
              if (asked is! m.Moved) return;
              final closed = [
                for (final it in asked.record.asks)
                  if (open.contains(it.id) && it.phase == m.AskPhase.unproven)
                    it.id,
              ];
              if (closed.isEmpty) return;
              _log(
                'chat $chatId\'s turn asks ${closed.join(', ')} close '
                'unproven: its transcript ended a turn at '
                '${endedAt.toUtc().toIso8601String()} with no line of them',
              );
            },
            onError: (Object error) {
              _log('chat $chatId\'s asksRead wasn\'t kept: $error');
            },
          ),
    );
  }

  /// Tells chat [chatId]'s record that [message] left Claude's queue
  /// pulled back before its agent took it (S207, S57's Up, [m.Pulled]),
  /// as its transcript's [line] tells: its ask closes on that line's proof,
  /// which it spends once. Yours is known by its queued item, another
  /// agent's, typed back at once, by its text; each is dated by its
  /// enqueue, so no ask asked after it is its own. One the server holds still
  /// only leaves that queue ([m.Pulled.stillHeld]).
  void transcriptPulls(int chatId, QueuedMessage message, {String? line}) {
    final live = _moves.recordOf(chatId)?.liveTerminal;
    if (live == null) return;
    // Each of those Claude's box joined into it is an ask of its own, its
    // proof spent once by its place on that line (S697).
    final taken = [
      if (message.item case final item?) takenWords(item),
      for (final text in message.others)
        // An ask's line draws nothing, and its note proves it (S900).
        isAskNote(text)
            ? text
            : takenWords(
                messageItem(id: 'pulled', at: _now().toUtc(), text: text),
              ),
    ];
    for (final (index, words) in taken.indexed) {
      if (words == null) continue;
      final (:form, :before) = _formsOf(words);
      _report(
        chatId,
        m.Pulled(
          live.address,
          form: form,
          formBefore: before,
          at: message.at?.toUtc(),
          line: line == null || index == 0 ? line : '$line:$index',
          place: message.place,
          stillHeld: {
            for (final it in _held[chatId] ?? const <HeldMessage>[])
              if (it.state != HeldState.waiting) ?it.id,
          },
        ),
      );
    }
  }

  /// What a turn ask that typed [text] is known by in its record (S207):
  /// its line's form digested ([formDigest]), and, for an ask a record kept
  /// from before S340, the form then, its white space within as it was
  /// ([spacedLineForm]).
  static ({String form, String before}) _formsOf(String text) => (
    form: formDigest(lineForm(text)),
    before: formDigest(spacedLineForm(text)),
  );

  /// How far back a start reads chat [chatId]'s transcript to prove the turn
  /// asks its record holds open, as a tail that starts reads none of it
  /// ([transcriptTakes], [transcriptPulls]): from where the oldest was asked
  /// ([askedFrom]), the same proof applied to the same session's transcript
  /// (S207); or a Stop of yours its agent took, in the turn under way then,
  /// which its loop's stop answers (S531). Null for none.
  TranscriptPlace? proofFrom(int chatId) => _askedOn(
    chatId,
    (terminal) => terminal.live,
    (ask) => ask.open && (ask.takenAt == null || sendOnce.awaitsStop(ask.send)),
  )?.place;

  /// Where the oldest turn ask chat [chatId]'s record holds open, not taken
  /// yet, was asked, one from before S207 with no form too. Null for no such
  /// ask.
  PlacedLine? askedFrom(int chatId) => _askedOn(
    chatId,
    (terminal) => terminal.live,
    (ask) => ask.open && ask.takenAt == null,
  );

  /// Where the oldest message typed into chat [chatId]'s agent whose line may
  /// have come with no tail to tell it was typed (S869), its ask open no more:
  /// one its terminal ended with, not taken as far as its record heard; or one
  /// that stands with no line (S752). Null for none.
  PlacedLine? lateFrom(int chatId) =>
      [
        _askedOn(
          chatId,
          (terminal) => !terminal.live,
          (ask) => ask.phase == m.AskPhase.lost && ask.takenAt == null,
        ),
        for (final it in sendOnce.awaitingLine(chatId))
          (place: it.after!, at: it.at),
      ].fold(
        null,
        (oldest, it) => _olderOf(chatId, oldest, it),
      );

  /// Where the oldest turn ask of chat [chatId]'s latest terminal that
  /// [awaits] was asked, that terminal one that [stands] so. One with no place,
  /// as a server before S674 kept it, stands where its terminal's launch found
  /// that transcript ending, or, for a session it started, before its start.
  /// Null for no such ask.
  PlacedLine? _askedOn(
    int chatId,
    bool Function(m.TerminalRec terminal) stands,
    bool Function(m.AskRec ask) awaits,
  ) {
    final record = _moves.recordOf(chatId);
    final terminal = record?.liveTerminal ?? record?.latestTerminal;
    if (record == null || terminal == null || !stands(terminal)) return null;
    // In the order they were asked, the oldest first.
    final oldest = record.asks
        .where((it) => it.isTurn && it.terminal == terminal.address)
        .where(awaits)
        .firstOrNull;
    final place = terminal.placeAt(oldest?.from ?? m.Place.start);
    return oldest == null || place == null
        ? null
        : (place: place, at: oldest.at ?? DateTime.utc(0));
  }

  /// The older of [one] and [other] in chat [chatId]'s transcripts, the only
  /// one when the other is none.
  PlacedLine? _olderOf(int chatId, PlacedLine? one, PlacedLine? other) =>
      one == null || other == null
      ? one ?? other
      : comesAfter(chatId, one, other)
      ? other
      : one;

  /// [message] as its line reads (S72): its words, then `[image]` for each
  /// of the chat's images it names, as its line's are, whether the server
  /// shows them or not. Another agent's that goes in again whole, hc's
  /// wrapper and all ([WhoseHeld.goesAsTaken]), reads as the words in it
  /// (S697).
  String _heldForm(int chatId, HeldMessage message) => message.goesAsTaken
      ? _backForm(chatId, message.text)
      : _lineOf(chatId, message.text);

  /// [text], what Up pulled back, wrapper and all, as its line reads once
  /// it's typed back ([typeBack]): the words in it (S697).
  String _backForm(int chatId, String text) =>
      _lineOf(chatId, hcMessageIn(text)?.text ?? text);

  /// [text], typed into chat [chatId]'s agent as a turn ask, as its line
  /// reads ([_lineOf]), digested ([formDigest], S207).
  String _sentForm(int chatId, String text) =>
      formDigest(_lineOf(chatId, text));

  /// [text], typed into chat [chatId]'s agent, as its line reads (S72):
  /// its words ([typedWords]), then `[image]` for each of the chat's images
  /// it names, as its line's are, whether the server shows them or not.
  String _lineOf(int chatId, String text) => lineForm(_typedText(chatId, text));

  /// [text], typed into chat [chatId]'s agent, before it's read in a
  /// line's form ([_lineOf]); as its agent's queue holds it, without the
  /// marks of its [marked] images ([withoutImageMarks]), a goal's and a
  /// loop's named by their paths still (S790). An image that isn't the chat's,
  /// as one a routine names, goes as its agent takes it out of the message
  /// ([LostEnter.attaches]; S919).
  String _typedText(int chatId, String text, {int marked = 0}) {
    final (text: own, :ids) =
        images?.readBack(chatId, text) ?? (text: text, ids: const <String>[]);
    final attaches = _keepsImagesOut(chatId, text)
        ? null
        : _programOf(chatId)?.lostEnter?.attaches;
    final lines = own.split('\n');
    final kept = [
      for (final line in lines)
        if (!(attaches?.call(line) ?? false)) line,
    ];
    return typedWords(
      kept.join('\n'),
      images: marked + ids.length + lines.length - kept.length,
    );
  }

  /// Lets [message] go, which its chat's transcript's [line] shows went in
  /// ([_wentInBy]). One the app sent with its id is typed, that line its own
  /// (S307), written with the message's delete, both or neither.
  Future<void> _takenBy(HeldMessage message, String line) async {
    final chatId = message.chatId;
    _gone(message);
    try {
      await withSession(
        (db) => db.db.transaction((transaction) async {
          // Gone already, where its record's store came first ([_withHeldGone]).
          await HeldMessage.db.deleteWhere(
            db,
            where: (t) => t.id.equals(message.id),
            transaction: transaction,
          );
          if (message.sendId case final sendId?) {
            await SendOnce.writesOf(
              typed: [(sendId: sendId, item: line)],
            )?.call(db, transaction);
          }
        }),
      );
    } on Object catch (error) {
      _log('could not let chat $chatId\'s held message go: $error');
      return;
    }
    if (message.sendId case final sendId?) {
      sendOnce.typed(chatId, sendId, line);
      _wentAfterAll(chatId, sendId);
    }
  }

  /// The send [sendId] of chat [chatId]'s went after all, as its own line
  /// proves: one Not sent of its id goes (S766).
  void _wentAfterAll(int chatId, String sendId) {
    for (final message in [...?_notSent[chatId]]) {
      if (message.sendId == sendId) unawaited(_unhold(message));
    }
  }

  /// Tells chat [chatId]'s record what its transcripts hold past [after]
  /// ([readSince]; [proveBy]): each message they show went in goes from where it
  /// waited.
  Future<void> readHeldBack(
    int chatId, {
    required TranscriptPlace? after,
  }) async {
    proveAll(
      chatId,
      await readSince?.call(chatId, after: after) ?? const [],
    );
  }

  /// Tells chat [chatId]'s record what [events], a stretch of its transcript read
  /// at once, prove ([proveBy]), each before [then] is told it: the one way lines
  /// from before are told (S857). What left its agent's queue by the stretch's
  /// end is held still, unless its agent took it.
  void proveAll(
    int chatId,
    List<TailEvent> events, {
    void Function(TailEvent event)? then,
  }) {
    final left = {
      for (final event in events)
        if (event case TailItems(:final removedIds)) ...removedIds,
    };
    for (final event in events) {
      _proveBy(chatId, event, left: left);
      then?.call(event);
    }
  }

  /// Tells chat [chatId]'s record what [event], its transcript's, proves of
  /// what was typed into its agent (S207, S296): the messages it took, or that
  /// wait in its queue, the server's typed notes among them, and those pulled
  /// back; and which of your Stops a loop's stop answers. A line read again
  /// proves nothing twice. It's told as its line is written; a stretch read at
  /// once, by [proveAll].
  void proveBy(int chatId, TailEvent event) =>
      _proveBy(chatId, event, left: const {});

  /// [proveBy], of a stretch [left] items of which left its agent's queue by its
  /// end ([proveAll]).
  void _proveBy(int chatId, TailEvent event, {required Set<String> left}) {
    switch (event) {
      case TailItems(:final items, :final places):
        transcriptTakes(chatId, items, places: places, left: left);
      case TailDequeued(pulled: true, :final message, :final line):
        transcriptPulls(chatId, message, line: line);
      case TailNoteIn(
        :final text,
        :final at,
        :final line,
        :final place,
        :final queued,
        :final whole,
        :final mail,
      ):
        noteTaken(
          chatId,
          text,
          at: at,
          line: line,
          place: place,
          queued: queued,
          whole: whole,
          mail: mail,
        );
      // A loop's stop its agent made in the turn a Stop of yours opened is that
      // Stop's, by you (S531).
      case TailLoopStop(:final yours, :final stop):
        sendOnce.loopStopped(yours: yours, stop: stop);
      default:
    }
  }

  /// Settles [chatId]'s messages still going after a lost answer or a
  /// restart (§21): once its agent has been idle for [settleAfter], and as
  /// long has passed since the server or its connection came back, or the
  /// answer was lost, each goes by what its agent shows then ([_wentIn];
  /// S750). One its transcript holds is in. One in its box still gets its
  /// Enter. One its agent shows didn't go in waits again, and is typed
  /// again. One that nothing tells of yet is on its way, and looked for
  /// again after [settleAfter], or as its agent rests next.
  ///
  /// A typed one the transcript held before the server or its connection
  /// came back goes then too, as the live tail never reads it again.
  ///
  /// So is each one hc said it typed that no line proves yet (S752;
  /// [_settleUnread]), once as long has passed since it was typed.
  void _settleGoing(int chatId) {
    // Left as it is for the version that can read its record (S888).
    if (_moves.isUnread(chatId)) return;
    final unread = _unreadAsks(chatId);
    if (!_isGoing(chatId) && unread.isEmpty) return;
    final from = [
      _cameBackAt,
      ?_lostAt[chatId],
      ?_restedAt[chatId],
      ?unread.firstOrNull?.at,
    ].reduce((a, b) => a.isAfter(b) ? a : b);
    _settleIn(chatId, from.add(settleAfter).difference(_now()));
  }

  /// Whether something of chat [chatId]'s is going in, hc's answer to it lost
  /// or a restart since ([_settle]).
  bool _isGoing(int chatId) =>
      _ownUnsure(chatId).isNotEmpty ||
      (_held[chatId]?.any((m) => m.state != HeldState.waiting) ?? false);

  /// The turn asks typed into chat [chatId]'s live agent that no line of its
  /// transcript shows, oldest first (S752): none that waits in its queue, that
  /// its settle looks for by itself ([_settle]), or that its lane still types.
  List<m.AskRec> _unreadAsks(int chatId) {
    final record = _moves.recordOf(chatId);
    if (record == null) return const [];
    final going = {
      for (final it in record.liveAsks)
        if (_isOwnUnsure(it)) it.id,
      for (final message in _held[chatId] ?? const <HeldMessage>[])
        if (message.state != HeldState.typed) ?_askOf(message)?.id,
    };
    return [
      for (final it in record.liveAsks)
        if (it.isTurn &&
            it.takenAt == null &&
            !it.waiting &&
            !going.contains(it.id) &&
            (it.phase == m.AskPhase.typed ||
                it.what == m.Typing.message &&
                    !_unanswered.containsKey(it.terminal)))
          it,
    ];
  }

  /// Settles what [chatId]'s agent is going in ([_settleGoing]) once [wait]
  /// has passed.
  void _settleIn(int chatId, Duration wait) {
    _settles.remove(chatId)?.cancel();
    if (_closed) return;
    _settles[chatId] = Timer(wait, () {
      _settles.remove(chatId);
      if (_closed) return;
      final agent = agentOf(chatId);
      // Again once its box may be read: each move to it looks ([_onMoved]).
      if (agent == null ||
          !agent.live ||
          !(_moves.recordOf(chatId)?.boxMayBeRead ?? false)) {
        return;
      }
      untilReadsOver(_settleAll(chatId, agent));
    });
  }

  /// Listens for the first status of chat [chatId]'s agent, its session in
  /// and none told, as [record] has it (S763; [m.AgentRecord.unheard]): for
  /// an agent that asks its terminal, as it starts, whether it takes one,
  /// and, hc standing still then, tells none for as long as it runs
  /// (AgentProgram.asksToTellStatus). A restart of the server's listens on.
  void _listenTo(int chatId, m.AgentRecord record) {
    final asks = programOf(record.kind)?.asksToTellStatus ?? false;
    final terminal = asks ? record.unheard?.address : null;
    if (_listens[chatId]?.terminal == terminal) return;
    _listens.remove(chatId)?.timer.cancel();
    if (terminal != null) _listenIn(chatId, terminal, stood: false);
  }

  /// Looks at [terminal], chat [chatId]'s, [muteAfter] from now. Its box
  /// standing with no status told at two looks in a row, [stood] at the one
  /// before, none will come: its record starts it again ([m.FoundMute]). A
  /// look hc answers late, or not at all, begins the count over, as it stood
  /// still meanwhile.
  void _listenIn(int chatId, String terminal, {required bool stood}) {
    if (_closed) return;
    _listens[chatId] = (
      terminal: terminal,
      timer: Timer(muteAfter, () async {
        final stands = await _standsUnheard(chatId, terminal);
        final at = _moves.recordOf(chatId);
        if (_closed || at?.unheard?.address != terminal) return;
        if (stood && stands) {
          _log(
            'chat $chatId\'s agent in $terminal tells no status, its session '
            'in: it starts again',
          );
          return _report(chatId, m.FoundMute(terminal));
        }
        _listenIn(chatId, terminal, stood: stands);
      }),
    );
  }

  /// Whether the box of chat [chatId]'s agent stands on [terminal]'s screen
  /// as hc answers with it [lookWithin] now, no status told by then.
  Future<bool> _standsUnheard(int chatId, String terminal) async {
    try {
      final screen = (await gateway.read(terminal).timeout(lookWithin)).text;
      return gateway.terminals[terminal]?.status == null &&
          _programOf(chatId)?.queuePull?.boxOn(screen) != null;
    } on Object catch (error) {
      _log('could not read $terminal\'s box: $error');
      return false;
    }
  }

  /// Settles all that chat [chatId]'s [agent], at rest, was typed and shows
  /// no line of: what's going in ([_settle]), then what went in for sure
  /// ([_settleUnread]), its transcript read to its end once for both
  /// ([_readToEnd]). What nothing tells of yet is looked for again.
  Future<void> _settleAll(int chatId, AgentView agent) async {
    final going = _isGoing(chatId);
    if (going || _unreadAsks(chatId).any(_isDue)) {
      final read = await _readToEnd(chatId);
      if (_closed) return;
      if (!read) return _settleIn(chatId, settleAfter);
    }
    final settled = !going || await _settle(chatId, agent);
    if (_closed) return;
    final proven = await _settleUnread(chatId, agent);
    if (_closed) return;
    if (!settled || !proven) return _settleIn(chatId, settleAfter);
    // One typed since has its own time.
    if (_unreadAsks(chatId).isNotEmpty) _settleGoing(chatId);
  }

  /// Whether ask [it] was typed long enough ago for its look ([settleAfter]).
  bool _isDue(m.AskRec it) =>
      !(it.at?.add(settleAfter).isAfter(_now()) ?? false);

  /// Reads chat [chatId]'s transcript to its end, which its tail may not have
  /// read yet, from where the oldest of what's looked for was typed: what it
  /// held lets go what those lines hold, typed before the server or its
  /// connection came back too, the server's typed notes among it, which draw
  /// nothing (S296), and its record's asks are proven by them. Returns whether
  /// it could.
  Future<bool> _readToEnd(int chatId) async {
    final oldest = _oldestGoing(chatId);
    final sentAfter = TranscriptPlace.parse(oldest?.sentAfter);
    final asked = askedFrom(chatId);
    if (oldest == null && asked == null) return true;
    try {
      await readHeldBack(
        chatId,
        // One a server before S674 held has no place, and reads it all.
        after: oldest == null || sentAfter != null
            ? _olderOf(chatId, asked, switch (sentAfter) {
                final place? => (place: place, at: oldest!.sentAt!),
                null => null,
              })?.place
            : null,
      );
      await _moves.idleOf(chatId);
      return true;
    } on ReadsOver {
      rethrow;
    } on Object catch (error) {
      _log('could not read chat $chatId\'s transcript to settle: $error');
      return false;
    }
  }

  /// Settles each message, note or command typed into [agent], chat [chatId]'s
  /// at rest, that no line of its transcript shows (S752), by the same look as
  /// one hc can't tell of ([_wentIn]), read the other way: hc typed it, so one
  /// its agent's box no longer holds was taken. A command its agent ran
  /// itself, as Codex's `/ps`, may write no line at all, and one Ruddr doesn't
  /// know may too: its chat rests, and what you sent stands in it as your
  /// message ([m.WentInUnseen]).
  ///
  /// One of yours its box still holds, as Codex keeps a command it doesn't
  /// know, was left there: Not sent (S335). One hc never said it typed, or that
  /// was pulled back out of its queue since (S857), that its agent shows didn't
  /// go in, is typed again, as a held one is (S853). Another agent's, or the
  /// server's own, still gets its Enter. Returns whether all of them settled.
  Future<bool> _settleUnread(int chatId, AgentView agent) async {
    final live = _moves.recordOf(chatId)?.liveTerminal;
    if (live == null) return true;
    var settled = true;
    for (final ask in _unreadAsks(chatId).where(_isDue).toList()) {
      if (_closed || _goingIn.containsKey(chatId)) return false;
      final typed = _typedBy(chatId, ask);
      final held = _heldRow(chatId, ask.held);
      final yours = switch (held?.whose ?? typed?.whose) {
        final whose? => whose == Whose.yours,
        null => ask.send != null,
      };
      final words = switch (typed) {
        (:final text, :final caller?, chips: _, sendId: _, pulledBack: _) =>
          _fromSender(
            _senderOf(caller),
            text,
          ),
        (:final text, caller: null, chips: _, sendId: _, pulledBack: _) => text,
        null => held == null ? null : _typedAs(held),
      };
      final sure = ask.phase == m.AskPhase.typed && !ask.unsure;
      final went = await _wentIn(
        agent,
        words,
        sent: ask.at,
        after: live.placeAt(ask.from),
        // hc typed it: work its agent did since, with no turn, was its own.
        // One it can't tell of may be that work, its line still to come.
        reports: sure || ask.what != m.Typing.message ? null : ask.reportsAt,
        midTurn: live.placeAt(ask.midTurnAt),
      );
      if (_closed) return false;
      switch (went) {
        case null:
          settled = false;
        case _Went.inBox when !yours:
          settled = false;
          _pressWaiting(agent.id);
        case _Went.nowhere
            when sure ||
                !yours &&
                    held == null &&
                    (ask.what != m.Typing.message || typed == null):
          _log(
            'chat $chatId\'s ask ${ask.id} went in with no line of it in its '
            'transcript: ${ask.what.name}, form ${ask.form ?? 'none'}',
          );
          _report(
            chatId,
            sure
                ? m.TookUnseen(agent.id, ask: ask.id)
                : m.LeftInBox(agent.id, ask: ask.id),
          );
        case _Went.nowhere when held != null:
          await _waitsAgain(held, agent.id);
          _heldAgain(chatId);
        case _Went.nowhere when typed != null:
          await _goesAgain(chatId, agent.id, ask, typed);
        case _Went.inBox || _Went.nowhere:
          _log('chat $chatId\'s message didn\'t go in: not sent');
          if (words != null && went == _Went.inBox) {
            _keepLeftIn(
              agent,
              words,
              ask: ask.id,
              send: ask.send ?? held?.sendId,
            );
          }
          await (held == null
              ? _leftInBox(chatId, agent.id, ask: ask.id, sendId: ask.send)
              // Its ask names no send: the message holds it (S853).
              : _heldLeftInBox(held, agent.id, ask: ask.id));
      }
    }
    await _moves.idleOf(chatId);
    return settled;
  }

  /// The row that has [ask]'s words to go in again, where chat [chatId]'s has one
  /// (S857): that names it by when it was typed, or that it typed. Its row is
  /// written before its ask is told, so a server killed between the two leaves
  /// both.
  HeldMessage? _heldAgainAs(int chatId, m.AskRec ask) => ask.isMessage
      ? _held[chatId]
            ?.where((it) => it.state == HeldState.waiting)
            .where(
              (it) => ask.held != null
                  ? it.id == ask.held
                  : it.sentAt != null &&
                        it.sentAt!.millisecondsSinceEpoch ==
                            ask.at?.millisecondsSinceEpoch &&
                        formDigest(_heldForm(chatId, it)) == ask.form,
            )
            .firstOrNull
      : null;

  /// Tells chat [chatId]'s [record], as a start recovered it, of each ask whose
  /// words a row has to go in again already ([_heldAgainAs]): the row alone does.
  void _closeHeldAgain(int chatId, m.AgentRecord record) {
    final live = record.liveTerminal?.address;
    if (live == null) return;
    for (final ask in record.liveAsks) {
      if (ask.terminal == live &&
          ask.queuedAt == null &&
          ask.takenAt == null &&
          _heldAgainAs(chatId, ask) != null) {
        _report(chatId, m.LeftInBox(live, ask: ask.id, again: true));
      }
    }
  }

  /// Has [typed], typed straight into [terminal] as chat [chatId]'s [ask], that
  /// its agent shows didn't go in, go in again (S853): it waits as a held one,
  /// ahead of what came after it, for its record's next held typing. Ruddr's own
  /// shows no more than it did.
  Future<void> _goesAgain(
    int chatId,
    String terminal,
    m.AskRec ask,
    _TypedIn typed,
  ) async {
    // Its line came as its box was read.
    if (_hasCome(chatId, ask.id)) return;
    _log('chat $chatId\'s message didn\'t go in: it goes again');
    final place = _takePlace(
      chatId,
      typed.text,
      chips: typed.chips,
      caller: typed.caller,
      sendId: typed.sendId,
      pulledBack: typed.pulledBack,
      first: true,
      typedAt: ask.at,
    );
    _holdingAsks[(chatId, ask.id)] = null;
    final HeldMessage message;
    final String? line;
    try {
      message = typed.pulledBack
          ? await _hold(chatId, place.text, place: place)
          : await _holdShown(chatId, place.text, place: place);
    } finally {
      line = _tookMeanwhile(chatId, [ask.id], orQueued: true)[ask.id];
    }
    // Its line, or its queue's, was read as its row was written: it went in after
    // all.
    if (line != null) return _takenBy(message, line);
    // On disk with its row, it goes from its ask, which had its words for a
    // server after this one.
    _report(chatId, m.LeftInBox(terminal, ask: ask.id, again: true));
  }

  /// The words of chat [chatId]'s held message that [ask] typed, as they were
  /// typed ([_typedAs]); null for none.
  String? _heldAs(int chatId, m.AskRec ask) => switch (_heldRow(
    chatId,
    ask.held,
  )) {
    final message? => _typedAs(message),
    null => null,
  };

  /// What went in with no line that draws it, by its send's id, as its store
  /// wrote it ([_writesOf]), until its chat draws it ([_wentInUnseen]).
  final _unseenDue = <String, UnseenSend>{};

  /// Chat [chatId]'s message went in with no line of its transcript that draws
  /// it (S752): what you sent stands as your message from here
  /// ([sentLinesOf]). One of a stop of its loop draws nothing, and another
  /// agent's, or the server's own, stands nowhere.
  Future<void> _wentInUnseen(int chatId, m.WentInUnseen unseen) async {
    if (unseen.send case final send?) {
      return switch (_unseenDue.remove(send)) {
        final due? => _standUnseen(chatId, due),
        null => sendOnce.typed(chatId, send, SendOnce.unseenItem(send)),
      };
    }
    final held = _heldRow(chatId, unseen.held);
    if (held == null) return;
    final after = _awaitedPast(_moves.recordOf(chatId), unseen.after);
    await _heldUnseen(held, unseen.at, ask: unseen.ask, after: after);
  }

  /// Where in the transcripts of the chat of [record] the line of what went in
  /// with none ([m.WentInUnseen]) may come yet: past [after], as its record
  /// tells it. Null where none can.
  static TranscriptPlace? _awaitedPast(
    m.AgentRecord? record,
    m.Place? after,
  ) => after == null ? null : record?.liveTerminal?.placeAt(after);

  /// Lets held [message], typed, go: it went in [at] with no line that draws
  /// it (S752). Yours stands in its chat from here, in the same write; one
  /// with no send's id takes one of the server's.
  Future<void> _heldUnseen(
    HeldMessage message,
    DateTime at, {
    required int ask,
    required TranscriptPlace? after,
  }) async {
    if (message.whose != Whose.yours ||
        sendOnce.stopsLoop(message.sendId ?? '')) {
      return _unhold(message);
    }
    final chatId = message.chatId;
    final send = (
      sendId: message.sendId ?? SendOnce.newId(),
      at: at.toUtc(),
      text: message.text,
      after: after,
    );
    if (_moves.recordOf(chatId)?.asks.where((it) => it.id == ask).firstOrNull
        case final asked?) {
      _report(
        chatId,
        m.SentAs(asked.terminal, ask: ask, send: send.sendId),
      );
    }
    _standUnseen(chatId, send);
    await _unhold(message, unseen: send);
  }

  /// Draws [send] in chat [chatId], its message from here (S752). Its own line
  /// takes its place should it come all the same ([_wentInBy]).
  void _standUnseen(int chatId, UnseenSend send) {
    sendOnce.wentInUnseen(chatId, send);
    tellLine(chatId, _sentLine(chatId, send));
  }

  /// Whether a message of chat [chatId]'s closed with no line of it told, which
  /// may still come ([m.AskRec.awaits]; S857).
  bool awaitsLine(int chatId) =>
      _moves.recordOf(chatId)?.asks.any((it) => it.awaits) ?? false;

  /// The chats of which it's so ([awaitsLine]).
  List<int> get chatsAwaitingLine => [
    for (final chatId in _moves.records.keys)
      if (awaitsLine(chatId)) chatId,
  ];

  /// Reads chat [chatId]'s transcripts back for the line of each message that
  /// closed with none told ([m.AskRec.unread]; S857), from where the oldest was
  /// typed, whether or not its agent runs: each found went in by it
  /// ([_wentInBy]). It may have come while no tail followed them, as the server
  /// was down, or as its terminal ended. That done, none of one that ended
  /// awaits a line any more ([m.ReadToEnd]).
  Future<void> readLate(int chatId) => _readBack(chatId);

  /// [readLate], and from as far back as the oldest held one typed or going in
  /// ([_oldestGoing]). Returns whether any was held so.
  Future<bool> _readBack(int chatId) async {
    final held = _oldestGoing(chatId);
    final record = _moves.recordOf(chatId);
    final unread = [
      for (final it in record?.asks ?? const <m.AskRec>[])
        if (it.unread) it,
    ];
    if (held == null && unread.isEmpty) return false;
    PlacedLine? oldest;
    for (final ask in unread) {
      final place = record!
          .terminalAt(ask.terminal)
          ?.placeAt(ask.from ?? m.Place.start);
      if (place == null) continue;
      oldest = _olderOf(chatId, oldest, (
        place: place,
        at: ask.at ?? DateTime.utc(0),
      ));
    }
    final sentAfter = TranscriptPlace.parse(held?.sentAfter);
    if (held != null && sentAfter != null) {
      oldest = _olderOf(chatId, oldest, (place: sentAfter, at: held.sentAt!));
    }
    try {
      await readHeldBack(
        chatId,
        // One a server before S674 held has no place, and reads it all.
        after: held != null && sentAfter == null ? null : oldest?.place,
      );
    } on ReadsOver {
      rethrow;
    } on Object catch (error) {
      _log('could not read chat $chatId\'s transcripts back: $error');
      return held != null;
    }
    for (final terminal in {for (final it in unread) it.terminal}) {
      if (record!.terminalAt(terminal)?.live ?? false) continue;
      _report(chatId, m.ReadToEnd(terminal));
    }
    return held != null;
  }

  /// The lines of chat [chatId]'s messages that went in with no line of its
  /// transcript that draws them (S752), oldest first.
  List<ChatItem> sentLinesOf(int chatId) => [
    for (final send in sendOnce.unseenOf(chatId)) _sentLine(chatId, send),
  ];

  /// [send]'s line in chat [chatId], drawn as it was while it was held; an ask
  /// with no words of yours draws nothing, its turn yours all the same (S900).
  ChatItem _sentLine(int chatId, UnseenSend send) =>
      _heldItem(
        chatId,
        HeldMessage(chatId: chatId, text: send.text, at: send.at, seq: 0),
      ).copyWith(
        id: SendOnce.unseenItem(send.sendId),
        kind: isAskNote(send.text)
            ? ChatItemKind.yourAsk
            : ChatItemKind.userText,
        queued: false,
        held: false,
        fromAsk: null,
        sendId: send.sendId,
      );

  /// Settles what goes into [agent], chat [chatId]'s, at rest
  /// ([_settleGoing]).
  /// Returns whether all of it settled.
  Future<bool> _settle(int chatId, AgentView agent) async {
    var onItsWay = false;
    for (final message in [...?_held[chatId]]) {
      if (message.state != HeldState.going) continue;
      final went = await _wentIn(
        agent,
        _typedAs(message),
        sent: message.sentAt,
        after: TranscriptPlace.parse(message.sentAfter),
        reports: message.sentReports,
        midTurn: TranscriptPlace.parse(message.sentMidTurn),
      );
      // Its line came meanwhile, or its agent went.
      if (_closed || !(_held[chatId]?.contains(message) ?? false)) continue;
      switch (went) {
        case null:
          onItsWay = true;
        // Only you press Enter on yours (S335; S853).
        case _Went.inBox
            when message.whose == Whose.yours && message.sendId != null:
          _log('chat $chatId\'s message didn\'t go in: not sent');
          final ask = _askOf(message)?.id;
          _keepLeftIn(
            agent,
            _typedAs(message),
            ask: ask,
            send: message.sendId,
          );
          await _heldLeftInBox(message, agent.id, ask: ask);
        case _Went.inBox:
          await _setHeld(message, HeldState.inBox);
        case _Went.nowhere:
          await _waitsAgain(message, agent.id);
      }
    }
    // The server's own asks alike, each typed again for its ask, whichever
    // server typed it.
    for (final ask in _ownUnsure(chatId)) {
      final live = _moves.recordOf(chatId)?.liveTerminal;
      final words = ask.said!.text;
      final went = await _wentIn(
        agent,
        words,
        sent: ask.at,
        after: live?.placeAt(ask.from),
        reports: ask.reportsAt,
        midTurn: live?.placeAt(ask.midTurnAt),
      );
      if (_closed) return false;
      // Its line came meanwhile, or its agent went.
      if (!_ownUnsure(chatId).any((it) => it.id == ask.id)) continue;
      switch (went) {
        case null:
          onItsWay = true;
        case _Went.inBox:
          onItsWay = true;
          _pressWaiting(agent.id);
        case _Went.nowhere:
          _log(
            'chat $chatId\'s ${_nameTyped(words)} didn\'t go in: it goes again',
          );
          unawaited(
            _typeAsked(chatId, agent.id, words, ask: ask.id, send: ask.send),
          );
      }
    }
    _enterInBox(chatId);
    if (onItsWay) return false;
    // Its record's held typing, whose answer was lost, typed nothing: the
    // one asked before a restart too, its ask kept on its record.
    for (final it in [...?_moves.recordOf(chatId)?.liveAsks]) {
      if (it.what == m.Typing.held && it.phase == m.AskPhase.asked) {
        _report(chatId, m.NotTyped(it.terminal, ask: it.id));
      }
    }
    _lostAt.remove(chatId);
    // What's waiting again goes at its record's next held typing.
    _heldAgain(chatId);
    return true;
  }

  /// Has held [message], typed into [terminal], that its agent shows didn't go
  /// in, wait again: typed again at its record's next held typing.
  Future<void> _waitsAgain(HeldMessage message, String terminal) async {
    _log('chat ${message.chatId}\'s message didn\'t go in: it waits again');
    final ask = _askOf(message);
    await _setHeld(message, HeldState.waiting);
    // It began no turn, whatever hc said of its typing.
    _report(
      message.chatId,
      ask != null && ask.open
          ? m.LeftInBox(terminal, ask: ask.id, again: true)
          : m.TurnEnded(terminal),
    );
  }

  /// Keeps that [words] of yours, sent as [send], stay in [agent]'s box
  /// ([_leftIn]), where Ruddr reads it.
  void _keepLeftIn(
    AgentView agent,
    String words, {
    required int? ask,
    required String? send,
  }) {
    if (_lostEnterOf(agent.id) case final lost?) {
      _leftIn[agent.chatId] = _goingOf(agent.chatId, lost, words, send: send)
        ..ask = ask;
    }
  }

  /// Presses the Enter that the server's own words in [agentId]'s box still
  /// wait for (S750), as no held message stands for them ([_enterInBox]).
  void _pressWaiting(String agentId) => unawaited(
    _wordsIn
        .enterWaiting(agentId)
        .then<void>(
          (_) {},
          onError: (Object error) =>
              _log('could not press Enter in $agentId\'s box: $error'),
        ),
  );

  /// When each chat's agent's box last came to be read, as this server heard it
  /// ([_settleGoing]).
  final _restedAt = <int, DateTime>{};

  /// The turn ask of held [message]'s chat's record that typed it
  /// ([m.AskRec.held]), open, or ended with its terminal and no line of it read
  /// yet; null for none, as one that waits.
  m.AskRec? _askOf(HeldMessage message) => _moves
      .ahead(message.chatId)
      ?.asks
      .where((it) => it.held == message.id && (it.open || it.unread))
      .lastOrNull;

  /// What came of [words], typed into [agent] at [sent], where its chat's
  /// transcript was read to [after], hc's answer to them lost: as that agent
  /// at rest shows it, its transcript read and holding no line of them
  /// (S750). Null while nothing tells, as they're on their way.
  ///
  /// Its transcript may be written late, as on a slow disk, so it tells that
  /// their line would be there by now, and never by an end alone, which the
  /// turn before may write once they were typed (as `_endsTurnOf` has it):
  /// - a turn begun since is over;
  /// - typed with a turn under way, its newest line then at [midTurn], that
  ///   turn ended: their line, or the queue's, comes before its end;
  /// - typed at rest, the agent never worked since, having given [reports]
  ///   status reports by then.
  ///
  /// Then its box tells whether they're in it still, for an agent whose box
  /// Ruddr reads (AgentProgram.lostEnter): a screen with no box tells nothing,
  /// nor does a box that holds any, when the server no longer has the [words].
  Future<_Went?> _wentIn(
    AgentView agent,
    String? words, {
    required DateTime? sent,
    required TranscriptPlace? after,
    required int? reports,
    required TranscriptPlace? midTurn,
  }) async {
    final chatId = agent.chatId;
    final live = _moves.recordOf(chatId)?.liveTerminal;
    if (live == null || live.address != agent.id || sent == null) return null;
    final (begunAt, begunIn) = (live.begunAt, live.placeAt(live.begunIn));
    final (endedAt, endedIn) = (live.endedAt, live.placeAt(live.endedIn));
    // Where each has none, as all a server before S674 kept, their dates.
    bool endedPast(DateTime at, TranscriptPlace? place) => switch (endedIn) {
      final ended? when place != null => comesAfter(
        chatId,
        (place: ended, at: endedAt!),
        (place: place, at: at),
      ),
      _ => endedAt?.isAfter(at) ?? false,
    };
    final tells =
        begunAt != null && _isSince(chatId, begunAt, begunIn, sent, after)
        ? endedPast(begunAt, begunIn)
        : midTurn != null
        ? endedPast(sent, midTurn)
        : reports == null || !live.workedSince(reports);
    if (!tells) return null;
    final lost = _programOf(chatId)?.lostEnter;
    if (lost == null) return _Went.nowhere;
    final String screen;
    try {
      screen = (await gateway.read(agent.id)).text;
    } on Object catch (error) {
      _log('could not read ${agent.id}\'s box: $error');
      return null;
    }
    // Under a panel nothing tells: its box may be drawn there still.
    if (_panels.sees(agent.id, screen)) return null;
    final box = lost.boxOn(screen);
    if (words == null) return box?.isEmpty ?? false ? _Went.nowhere : null;
    if (_goingOf(chatId, lost, words).heldIn(screen)) return _Went.inBox;
    return box == null ? null : _Went.nowhere;
  }

  /// Held [message]'s words as they were typed: another agent's inside its
  /// sender's name ([_send]).
  String _typedAs(HeldMessage message) => switch (_senderHeld(message)) {
    final sender? => _fromSender(sender, message.text),
    null => message.text,
  };

  /// [chatId]'s oldest message typed or going, as they go in in order: as
  /// far back as its settle reads ([readSince]).
  HeldMessage? _oldestGoing(int chatId) => _held[chatId]
      ?.where(
        (message) =>
            message.state != HeldState.waiting && message.sentAt != null,
      )
      .firstOrNull;

  /// Puts back to waiting what [chatId]'s agent was typed and didn't take
  /// before its terminal ended (§21): typed again once its agent is next
  /// ready. What its transcript has by now went in, and is no longer held.
  Future<void> _backToWaiting(int chatId) async {
    await _holdingUntaken[chatId];
    // Those the terminal that ended was typed, never one its next is, as that
    // may be ready while they're read back.
    final went = {
      for (final message in _held[chatId] ?? const <HeldMessage>[])
        if (message.state != HeldState.waiting) message.id,
    };
    await _readBack(chatId);
    var waits = false;
    for (final message in [...?_held[chatId]]) {
      if (message.state != HeldState.waiting && went.contains(message.id)) {
        await _setHeld(message, HeldState.waiting);
        waits = true;
      }
    }
    if (!waits || _closed) return;
    // Its record counted them gone as they were typed: it holds them again, for
    // its next held typing.
    _typingHeld.contains(chatId)
        ? _askedMeanwhile.add(chatId)
        : _heldAgain(chatId);
  }

  /// Deletes chat [chatId]'s waiting message [id] (§21, Cancel): one not
  /// yet marked going.
  ///
  /// Throws [AgentException]: `notFound` for no such message waiting in
  /// that chat; `invalid` for one going in or typed already, one Not sent
  /// that goes again now among them.
  Future<void> cancelHeld(int chatId, String id) async {
    if (!_isLoaded) await loaded;
    AgentException goingIn() => refusal(
      AgentErrorKind.invalid,
      'message $id is going in already',
      says: 'That message is going in already.',
    );
    // One Not sent is taken out so by Edit, and comes back to its box
    // (S766): by one device alone, as the next finds it gone.
    if (_notSentOf(chatId, id) case final message?) {
      if (_goingAgain.contains(message.id)) throw goingIn();
      return _unhold(message, canceled: true);
    }
    final message = _held[chatId]
        ?.where((each) => each.id != null && heldId(each) == id)
        .firstOrNull;
    if (message == null) {
      throw refusal(
        AgentErrorKind.notFound,
        'no message $id waiting in chat $chatId',
        says: 'That message was sent already.',
      );
    }
    // Only the one marked going is past Cancel.
    if (message.state != HeldState.waiting) throw goingIn();
    await _unhold(message, canceled: true);
    // With none left for the agent picked to take it over, the move it
    // asked waits again for a message (S650).
    if ((_moves.recordOf(chatId)?.handsOver ?? false) &&
        _waitingHeld(chatId).isEmpty) {
      await _moves.ask(chatId, const m.HeldCancelled());
    }
  }

  /// Whether a message resumes [chatId]'s paused agent (§21): one it holds
  /// that wakes it, or one in another chat waiting for it, its @ naming it.
  /// While its usage limit holds it, yours alone does: another's waits for
  /// its try, which brings it back (S818).
  bool wakingHeld(int chatId) {
    final yoursAlone = _moves.recordOf(chatId)?.limitHolds ?? false;
    bool wakes(HeldMessage m) => m.wakes && (!yoursAlone || _goesWithYours(m));
    return (_held[chatId]?.any(wakes) ?? false) ||
        _held.values.any(
          (held) => held.any(
            (m) =>
                m.forChatId == chatId &&
                m.state == HeldState.waiting &&
                wakes(m),
          ),
        );
  }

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
    List<MessageChip> chips = const [],
    String? caller,
    bool wakes = true,
    int? forChatId,
    bool pulledBack = false,
    bool counted = false,
    HeldMessage? place,
    String? sendId,
    DateTime? at,
    _TypedAs? typed,
    bool handsOver = false,
  }) async {
    var stands =
        place ??
        _takePlace(
          chatId,
          text,
          chips: chips,
          caller: caller,
          wakes: wakes,
          forChatId: forChatId,
          pulledBack: pulledBack,
          sendId: sendId,
          at: at,
        );
    if (typed != null) {
      // So from its first write: nothing types what went in already.
      final held = _held[chatId]!;
      final at = held.indexWhere((each) => identical(each, stands));
      held[at] = stands = stands.copyWith(
        state: typed.state,
        sentAt: typed.since.at.toUtc(),
        sentAfter: typed.since.after.toString(),
        sentReports: typed.since.reports,
        sentMidTurn: typed.since.midTurn?.toString(),
      );
    }
    final message = await _store(stands);
    // Not sent as it was written ([_store]): its record holds nothing of it.
    if (_heldRowOf(chatId, message.id) == null) return message;
    // Its record holds it with the rest (S168), once, unless its move did.
    final kept = (_countedHeld[chatId] ??= {}).add(message.id!);
    if (kept && !counted) {
      _report(
        chatId,
        m.Held(
          yours: _entersPausing(message),
          handsOver: handsOver,
          asItStands:
              message.whose == Whose.yours &&
              _beginsNoWork(chatId, message.text),
        ),
      );
    }
    return message;
  }

  /// Takes a place for [text] in [chatId]'s line, as the server receives
  /// it (§21): what comes after it goes in after it, and nothing goes past
  /// it until it is stored ([_store]) or leaves ([_leave]). [first] takes
  /// the place ahead of all the line holds, as a compaction's focus does
  /// (S165). A message the app sent with its id carries it ([sendId]),
  /// which its line proves typed (S307). Your picks in it, [chips], stay
  /// with it, and it's written for the agent it goes to ([_writtenHeld]; S804).
  /// It was sent [at], now unless given, by which your notes stand before it or
  /// after it ([_typeYoursAhead]; S967). One that goes in again was as it was
  /// typed, [typedAt], and names the ask that typed it by that ([_heldAgainAs]).
  HeldMessage _takePlace(
    int chatId,
    String text, {
    List<MessageChip> chips = const [],
    String? caller,
    bool wakes = true,
    int? forChatId,
    bool pulledBack = false,
    bool first = false,
    String? sendId,
    DateTime? at,
    DateTime? typedAt,
  }) {
    final held = _held[chatId] ??= [];
    final sender = caller == null ? null : _senderOf(caller);
    final written = _writtenHeld(chatId, text, chips);
    final place = HeldMessage(
      chatId: chatId,
      text: written.text,
      chips: written.chips,
      caller: caller,
      fromChatId: sender?.chatId,
      fromName: sender?.name,
      at: (at ?? typedAt ?? _now()).toUtc(),
      // [first], ahead of all its chat holds, after a restart too (S165).
      seq: first
          ? [for (final each in held) each.seq, _nextSeq].reduce(min) - 1
          : _nextSeq++,
      wakes: wakes,
      forChatId: forChatId,
      pulledBack: pulledBack,
      sendId: sendId,
      sentAt: typedAt?.toUtc(),
    );
    if (first) {
      held.insert(0, place);
    } else {
      held.add(place);
    }
    return place;
  }

  /// Stores [place] on disk, where it stands in its chat's line, and the
  /// send it holds handed on with it (S307; [SendOnce.writesOf]): from
  /// there it goes in as what's held does, or is refused as it's let go. One
  /// left Not sent as it was written is so from here ([_leftAsWritten]).
  Future<HeldMessage> _store(HeldMessage place) async {
    final chatId = place.chatId;
    final sends = SendOnce.writesOf(handed: place.sendId);
    Future<HeldMessage> insert(Session db, [Transaction? tx]) =>
        NumberedRows.insertRow(
          db,
          place,
          numbered: (place, id) => place.copyWith(id: id),
          past: _heldNamed,
          transaction: tx,
        );
    final HeldMessage message;
    try {
      message = await withSession(
        // No transaction for one that no send of the app's waits for, as a
        // member's mail (S811).
        (db) => sends == null
            ? insert(db)
            : db.db.transaction((tx) async {
                final row = await insert(db, tx);
                await sends(db, tx);
                return row;
              }),
      );
    } on Object {
      _leave(place);
      rethrow;
    }
    final held = _held[chatId];
    final at = held?.indexWhere((each) => identical(each, place)) ?? -1;
    if (at < 0) {
      if (_leftAsWritten[place] case final why?) {
        _typeAfterPlace(chatId);
        await _leftNotSent(message, why);
        return message;
      }
      // Dropped while it was written: its chat ended.
      unawaited(_unhold(message));
      throw refusal(
        AgentErrorKind.stopped,
        'chat $chatId ended before its message was kept',
        says: 'This chat ended before your message was kept. Send it again.',
      );
    }
    held![at] = message;
    // The agent it goes to may be another since it was written (S804).
    final written = _writeAgain(message);
    _typeAfterPlace(chatId);
    return written;
  }

  /// Why each place left Not sent while its row was being written was
  /// ([_leftNotSent]), as where its agent's start is refused at once: its row
  /// in, [_store] leaves it so, as had its row come first.
  final _leftAsWritten = Expando<Object>('why a place was left Not sent');

  /// Takes [place], a message whose insert failed, out of its chat's line,
  /// and lets what waited behind it go in.
  void _leave(HeldMessage place) {
    final chatId = place.chatId;
    _held[chatId]?.removeWhere((each) => identical(each, place));
    if (_held[chatId]?.isEmpty ?? false) _held.remove(chatId);
    _heldWent(chatId);
    _typeAfterPlace(chatId);
  }

  /// Whether the first of [chatId]'s line still to go in is a place whose
  /// insert hasn't landed: nothing goes past it ([_nextHeld]).
  bool _placeAhead(int chatId) {
    for (final message in _inLine(chatId)) {
      if (message.state == HeldState.typed) continue;
      return message.id == null;
    }
    return false;
  }

  /// Each chat's record's held typing that waits for a place ahead to be
  /// stored ([_typeHeld]): its terminal and its ask.
  final _typingAfterPlace = <int, (String, int)>{};

  /// Goes on with [chatId]'s record's held typing that waited for a place
  /// ahead, once that one was stored or left.
  void _typeAfterPlace(int chatId) {
    if (_placeAhead(chatId)) return;
    final (address, ask) = _typingAfterPlace.remove(chatId) ?? (null, null);
    if (address == null || ask == null) return;
    if (gateway.terminals[address] case final terminal?) {
      _typeHeld(terminal, ask: ask);
    } else {
      _report(chatId, m.NotTyped(address, ask: ask));
    }
  }

  /// Lets [message] go, once it went in or was dropped; dropped, the send
  /// it held is [refused], with why, in the same write (S307), or
  /// [canceled], as you canceled it (S335); or kept [leftInBox], so its
  /// fate is none (S335). One that went in with no line that draws it is
  /// typed, as [unseen] (S752).
  Future<void> _unhold(
    HeldMessage message, {
    String? refused,
    bool canceled = false,
    bool leftInBox = false,
    UnseenSend? unseen,
  }) async {
    _gone(message);
    final settles = switch ((message.sendId, refused)) {
      _ when unseen != null => SendOnce.writesOf(
        chatId: message.chatId,
        unseen: [unseen],
      ),
      (final sendId?, final why?) => SendOnce.writesOf(
        refused: [(sendId: sendId, why: why)],
      ),
      (final sendId?, null) when canceled => SendOnce.writesOf(
        canceled: sendId,
      ),
      (final sendId?, null) when leftInBox => SendOnce.writesOf(
        leftInBox: sendId,
      ),
      _ => null,
    };
    try {
      await withSession(
        (db) => settles == null
            ? HeldMessage.db.deleteRow(db, message)
            : db.db.transaction((tx) async {
                await HeldMessage.db.deleteRow(db, message, transaction: tx);
                await settles(db, tx);
              }),
      );
    } on Object catch (error) {
      _log('could not delete chat ${message.chatId}\'s held message: $error');
    }
  }

  /// Lets go refused, with [why], chat [chatId]'s held [message], refused
  /// as its agent's box still holds one of yours left there, and each of
  /// yours waiting after it, behind the same one (S335; [_BehindLeft]):
  /// their words come back to their box. One that can't come back, sent
  /// with no id or pulled back by Up, waits on, as a refused one does.
  Future<void> _refuseBehindLeft(
    int chatId,
    HeldMessage message,
    String why,
  ) async {
    bool comesBack(HeldMessage it) =>
        it.whose == Whose.yours && it.sendId != null;
    if (!comesBack(message)) {
      await _setHeld(message, HeldState.waiting);
      return;
    }
    await _unhold(message, refused: why);
    for (final each in _waitingHeld(chatId)) {
      if (each.id != message.id && comesBack(each)) {
        await _unhold(each, refused: why);
      }
    }
  }

  /// Held [message], typed into [terminal] as its record's [ask], left in
  /// its agent's box (S335; [_goIn]): it began no turn, and, sent with an
  /// id, it lets go, its fate none, which the app says as Not sent. One with
  /// no id stays held, as before, for its line to let go.
  Future<void> _heldLeftInBox(
    HeldMessage message,
    String terminal, {
    required int? ask,
  }) async {
    final chatId = message.chatId;
    if (ask != null) await _closeLeft(chatId, terminal, ask);
    final sendId = message.sendId;
    if (sendId == null) return;
    if (ask != null) {
      _report(chatId, m.SentAs(terminal, ask: ask, send: sendId));
    }
    final held = _held[chatId]
        ?.where((each) => each.id == message.id)
        .firstOrNull;
    if (held != null) await _unhold(held, leftInBox: true);
  }

  /// Takes [message] out of memory, and tells its watchers it went. One still
  /// going in, or in its agent's box, lets go what it held back
  /// ([_goesOnPast]), as [_nextHeld] stops at either.
  void _gone(HeldMessage message) {
    final chatId = message.chatId;
    _countedHeld[chatId]?.remove(message.id);
    _comingBack.remove(message.id);
    _wasOf.remove(message.id);
    for (final kept in [_held, _notSent]) {
      kept[chatId]?.removeWhere((held) => held.id == message.id);
      if (kept[chatId]?.isEmpty ?? false) kept.remove(chatId);
    }
    if (!message.pulledBack && !_heldGone.isClosed) {
      _heldGone.add((chatId: chatId, id: heldId(message)));
    }
    if (message.state case HeldState.going || HeldState.inBox) {
      unawaited(_goesOnPast(chatId));
    }
  }

  /// Lets chat [chatId] go on past a message that was going in, hc's answer
  /// to it lost (S750), and went: its record holds anew what still waits,
  /// which goes in now, and takes the server's own again (S856). Its agent
  /// may be at rest already, its line read only then, with no ready to come.
  /// Once its record took each move asked by now, the message's own count
  /// among them; what's being typed counts anew as that ends ([_typeHeld]).
  Future<void> _goesOnPast(int chatId) async {
    await _moves.idleOf(chatId);
    if (!_closed && !_typingHeld.contains(chatId)) _heldAgain(chatId);
  }

  /// Leaves what chat [chatId] held for its agent Not sent, for [why], as
  /// [_leftNotSent] takes one: it ended, or never ran, and doesn't come back
  /// by itself (S766). What its
  /// transcript has by now went in, and is no longer held: a message is in
  /// it or Not sent, never both.
  Future<void> _leaveNotSent(int chatId, Object why) async {
    await _holdingUntaken[chatId];
    final held = [...?_held[chatId]];
    if (held.isEmpty) return;
    _log(
      'chat $chatId\'s agent ended before ${held.length} held message(s) '
      'went in',
    );
    final left = [
      for (final message in held)
        if (message.state == HeldState.waiting) _leftNotSent(message, why),
    ];
    // Its record's held batches go with them.
    _heldWent(chatId);
    try {
      if (await _readBack(chatId)) {
        for (final message in held) {
          final still = _held[chatId]
              ?.where(
                (it) => it.id == message.id && it.sentAt == message.sentAt,
              )
              .firstOrNull;
          if (still != null) left.add(_leftNotSent(still, why));
        }
        _heldWent(chatId);
      }
    } finally {
      await Future.wait(left);
    }
  }

  /// Leaves the messages a start found held for an agent that ended before
  /// it, as its server stopped between the two (S766).
  Future<void> _leaveEndedBefore() async {
    final found = {
      for (final MapEntry(key: chatId, value: held) in _held.entries)
        chatId: {for (final message in held) message.id},
    };
    for (final MapEntry(key: chatId, value: ids) in found.entries) {
      await _moves.idleOf(chatId);
      final record = _moves.recordOf(chatId);
      if (_closed || !(_endedForGood(record) || _archivedAway(record))) {
        continue;
      }
      // Whatever came since the start wakes it, and waits for it.
      if (_held[chatId]?.every((it) => ids.contains(it.id)) ?? false) {
        await _leaveNotSent(
          chatId,
          record!.archived ? 'its chat was archived' : 'its agent ended',
        );
      }
    }
  }

  /// Leaves held [message] Not sent, for [why], a reason that reads well to
  /// anyone or the error that refused it, which says it to you in your words
  /// and to an agent in its own (S839). As S766 has it, yours stands in its
  /// chat so, by the same item, on every device, and goes by your hand
  /// alone ([sendAgain]); another agent's shows no more, and its sender is
  /// told ([notSentOwedTo]), unless that one ended too. What the server
  /// typed itself, and what Up pulled back with no sender to tell
  /// ([WhoseHeld.goesAsTaken]), goes, as nobody waits for it, but
  /// an ask you sent with no words of your own (S900; [HeldAsks.asksAlone]).
  /// One whose insert hasn't landed leaves its line now, and is left so once
  /// it has ([_store]).
  Future<void> _leftNotSent(HeldMessage message, Object why) async {
    final chatId = message.chatId;
    if (message.id == null) {
      _leftAsWritten[message] = why;
      _held[chatId]?.removeWhere((each) => identical(each, message));
      return;
    }
    final yours = message.whose == Whose.yours || message.asksAlone;
    final sender = message.caller == null ? null : message.fromChatId;
    if (message.goesAsTaken || !(yours || _hears(sender))) {
      return _unhold(message);
    }
    if (!yours) {
      _gone(message);
    } else {
      _countedHeld[chatId]?.remove(message.id);
      _held[chatId]?.removeWhere((held) => held.id == message.id);
    }
    if (_held[chatId]?.isEmpty ?? false) _held.remove(chatId);
    await _keepNotSent(
      message,
      yours ? SendOnce.whyOf(why) : SendOnce.agentsWhyOf(why),
    );
    if (!yours && !_notSentOwed.isClosed) _notSentOwed.add(sender!);
  }

  /// Keeps [message] Not sent for [why], in memory, then on disk, and tells
  /// its chat's watchers of yours. Yours has an id from here, its own or a
  /// new one, which Send again goes by ([sendAgain]), so that every device
  /// knows its line by it, never by its words (S307).
  Future<void> _keepNotSent(HeldMessage message, String why) async {
    final chatId = message.chatId;
    final kept = message.copyWith(
      state: HeldState.waiting,
      sentAt: null,
      sentAfter: null,
      sentReports: null,
      sentMidTurn: null,
      forChatId: null,
      sendId:
          message.sendId ??
          (message.caller == null ? 'again-${const Uuid().v4()}' : null),
      notSent: why,
    );
    final all = _notSent[chatId] ??= [];
    all
      ..removeWhere((each) => each.id == kept.id)
      ..add(kept)
      ..sort((a, b) => a.seq.compareTo(b.seq));
    if (kept.caller == null && !_liveLines.isClosed) {
      _liveLines.add((chatId: chatId, line: _heldItem(chatId, kept)));
    }
    await _write(
      withSession(
        (db) => HeldMessage.db.updateRow(
          db,
          kept,
          columns: (t) => [
            t.state,
            t.sentAt,
            t.sentAfter,
            t.sentReports,
            t.sentMidTurn,
            t.forChatId,
            t.sendId,
            t.notSent,
          ],
        ),
      ),
      onError: (error) =>
          _log('could not keep chat $chatId\'s message Not sent: $error'),
    );
  }

  /// Chat [chatId]'s message Not sent whose item is [id]; null for none.
  HeldMessage? _notSentOf(int chatId, String id) => _notSent[chatId]
      ?.where((each) => each.caller == null && heldId(each) == id)
      .firstOrNull;

  /// Chat [chatId]'s message Not sent that the send [sendId] sent; null for
  /// none.
  HeldMessage? _notSentBy(int chatId, String? sendId) => sendId == null
      ? null
      : _notSent[chatId]?.where((each) => each.sendId == sendId).firstOrNull;

  /// Whether chat [chatId]'s agent is there to be told something: it hasn't
  /// ended, and isn't archived or deleted.
  bool _hears(int? chatId) {
    final record = chatId == null ? null : _moves.recordOf(chatId);
    return record != null &&
        !record.deleted &&
        !record.archived &&
        record.stand is! m.Ended;
  }

  /// Sends chat [chatId]'s message Not sent whose item is [id] again, by
  /// your hand (S766), from any device: what the server kept of it, its
  /// images and your picks with it, as your message goes ([sendToChat]), so
  /// it starts an agent that ended. Its item goes once it's taken. One
  /// refused stays Not sent, with the new reason, and so does one whose
  /// answer hc lost, until its own line proves it went in; one that waits
  /// for a start hc then refuses stands so again. Returns whether it waits.
  ///
  /// It goes by its own send's id, which stays taken however this one ends,
  /// so a send of that id from the app types nothing more: an app that lost
  /// its answer sends it again by itself (startup.md).
  ///
  /// Throws [AgentException]: `notFound` for no such message Not sent
  /// there, one going again already among them; `stopped` for an archived
  /// chat; and as [sendToChat].
  Future<bool> sendAgain(int chatId, String id) async {
    await _readBoth();
    final message = _notSentOf(chatId, id);
    if (message == null || !_goingAgain.add(message.id!)) {
      throw refusal(
        AgentErrorKind.notFound,
        'this message can\'t be sent again',
        says: 'This message can\'t be sent again.',
      );
    }
    return _goAgain(message, () {
      if (_moves.recordOf(chatId)?.archived ?? false) {
        throw AgentException(
          kind: AgentErrorKind.stopped,
          message: 'its chat is archived',
        );
      }
      return sendOnce.send(
        message.sendId,
        chatId,
        (attempt) {
          final given =
              attempt.given ??
              SendGiven(text: message.text, chips: message.chips ?? const []);
          return _give(
            chatId,
            given.text,
            before: given.before,
            after: given.after,
            chips: given.chips,
            saved: given.images,
            keepsDraft: true,
            attempt: attempt,
          );
        },
        again: (sent) => sent.waits ?? false,
        waitsOf: (waits) => waits,
        byHand: true,
      );
    });
  }

  /// Has [message], Not sent and marked in [_goingAgain], go again by
  /// [send], as you sent it again: its item goes once it's taken; refused,
  /// it stands Not sent still, with the new reason. Returns whether it
  /// waits.
  Future<bool> _goAgain(
    HeldMessage message,
    FutureOr<bool> Function() send,
  ) async {
    final chatId = message.chatId;
    final id = heldId(message);
    _byHand.add(message.sendId!);
    try {
      final waits = await send();
      if (_notSentOf(chatId, id) != null) await _unhold(message);
      return waits;
    } on Object catch (error) {
      // Its own line proved it in meanwhile ([_wentAfterAll]).
      if (_notSentOf(chatId, id) == null) return false;
      await _keepNotSent(message, SendOnce.whyOf(error));
      rethrow;
    } finally {
      _goingAgain.remove(message.id);
    }
  }

  /// The agents owed a watch line of a message of theirs that never went in
  /// (S766), as it comes.
  Stream<int> get notSentOwed => _notSentOwed.stream;
  final _notSentOwed = TellsInOrder<int>();

  /// The watch's lines chat [chatId]'s agent is owed of its messages that
  /// never went in (S766), oldest first: `your message to reviewer didn't
  /// go in, its agent ended: "Look at the parser."`.
  List<({int id, DateTime at, String line})> notSentOwedTo(int chatId) => [
    for (final MapEntry(key: to, value: messages) in _notSent.entries)
      for (final message in messages)
        if (message.caller != null && message.fromChatId == chatId)
          (
            id: message.id!,
            at: message.at,
            line:
                'your message to ${nameTold(to)} didn\'t go '
                'in, ${message.notSent}: '
                '"${oneLine(message.text, max: 80)}"',
          ),
  ]..sort((a, b) => a.at.compareTo(b.at));

  /// Lets go the messages [ids], whose senders' lines went into their
  /// agents ([notSentOwedTo]).
  Future<void> notSentGiven(Iterable<int> ids) async {
    final given = ids.toSet();
    await Future.wait([
      for (final messages in _notSent.values.toList())
        for (final message in messages.toList())
          if (message.caller != null && given.contains(message.id))
            _unhold(message),
    ]);
  }

  /// Chat [chatId]'s agent ended: nobody is there to be told that its
  /// messages never went in ([notSentOwedTo]).
  Future<void> _untellSender(int chatId) => notSentGiven([
    for (final owed in notSentOwedTo(chatId)) owed.id,
  ]);

  /// The id of [message]'s item while it waits: no other's, before or after
  /// it. Its row goes as it goes in, and a server from before [NumberedRows] gave
  /// that row's number to a later one, which its time tells apart (A525); an
  /// app that took the first as gone took the second for it, and showed neither
  /// its words nor its Cancel.
  static String heldId(HeldMessage message) =>
      'held:${message.id}:${message.at.millisecondsSinceEpoch}';

  /// What [chatId] holds for its agent now, as its chat shows it: queued
  /// items marked held, oldest first (§21), a new chat's first message
  /// among them; one an @ made wait names the member it waits for. Yours
  /// that never went in stand ahead of them, Not sent (S766).
  List<ChatItem> heldOf(int chatId) => [
    for (final message in _notSent[chatId] ?? const <HeldMessage>[])
      if (message.caller == null) _heldItem(chatId, message),
    for (final message in _held[chatId] ?? <HeldMessage>[])
      if (_isDrawn(message) && !_showsElsewhere(message))
        _heldItem(chatId, message),
  ];

  /// Whether held [message] is one its chat draws: once its insert lands, and
  /// never one Up pulled back, as in Claude's queue (S57), nor a move's note,
  /// which is Ruddr's (S791), nor an ask of yours with no words of yours, whose
  /// review's card stands in the chat (S900).
  static bool _isDrawn(HeldMessage message) =>
      message.id != null &&
      !message.pulledBack &&
      !isMoveNote(message.text) &&
      !message.asksAlone;

  /// [message]'s item while it waits for [chatId]'s agent. Yours shows the
  /// chat's images it names as its images, and its words (S72), in its
  /// thread when it is tagged with one (S94). Yours that sets a goal or a
  /// loop its agent keeps, `/goal …` or `/loop …`, shows as its agent's own
  /// copy will once it goes in (S531): its words alone, under its goal's or
  /// its loop's line, so that the copy takes its place as it stands, as a
  /// new chat's first message does as its agent starts (A375). What's
  /// typed stays the command, which its copy's line proves typed. An ask of
  /// yours shows your own words alone, as its line will ([askIn]; S900), and,
  /// Not sent, all that didn't go ([askWhole]).
  ChatItem _heldItem(int chatId, HeldMessage message) {
    final said = message.caller != null
        ? message.text
        : message.notSent != null
        ? askWhole(message.text)
        : askIn(message.text)?.words ?? message.text;
    final read = message.caller == null ? images?.readBack(chatId, said) : null;
    final text = read?.text ?? said;
    final goal = message.caller == null ? _goalHeld(chatId, text) : null;
    final sender = _senderHeld(message);
    final threads = this.threads;
    final item = ChatItem(
      id: heldId(message),
      kind: message.caller == null
          ? ChatItemKind.userText
          : ChatItemKind.fromAgent,
      text: goal?.words ?? text,
      goalLine: goal?.line,
      images: switch (read?.ids) {
        final ids? when ids.isNotEmpty => ids,
        _ => null,
      },
      fromTerminal: sender?.caller,
      fromName: sender?.name,
      // Its sender's chat while the server has it, as its line's will be.
      fromChatId: switch (sender?.chatId) {
        final from? when _chats.containsKey(from) => from,
        _ => null,
      },
      toName: switch (message.forChatId) {
        final named? => nameShown(named),
        null => null,
      },
      toChatId: message.forChatId,
      truncated: false,
      running: false,
      queued: true,
      held: true,
      was: _wasOf[message.id],
      fromAsk:
          message.asksAlone ||
              message.caller == null && askIn(message.text) != null
          ? true
          : null,
      notSent: message.notSent,
      chips: switch (message.chips) {
        final chips? when goal != null && message.caller == null =>
          MessageChips.inTail(text, goal.words, chips),
        final chips when message.caller == null => chips,
        _ => null,
      },
      sendId: message.caller == null ? message.sendId : null,
      at: message.at,
    );
    return threads == null
        ? item
        : markedWithThread(
            item,
            (number) => threads.taggedOf(chatId, number),
          );
  }

  /// [text], held for [chatId]'s agent, as the goal or the loop it sets
  /// ([typedGoalOf]), where its agent sets goals on the account it runs on
  /// ([AgentProgram.setsGoals]; S534) or keeps loops (S531); null for any other.
  /// That agent is the one it goes to ([_heldProgramOf]; S804).
  ({String words, GoalLine line})? _goalHeld(int chatId, String text) {
    final program = _heldProgramOf(chatId);
    final record = _moves.recordOf(chatId);
    final chat = _chats[chatId];
    // Its move carries the next one's until the row is that agent's.
    final next = record == null || record.heldFor == chat?.agentKind
        ? null
        : record.handsOver
        ? record.choices.next
        : record.openMove?.next;
    final typed = typedGoalOf(text, ownWords: program?.goalWords ?? const {});
    return switch (typed?.line.loop) {
      true when program?.keepsLoops ?? false => typed,
      false
          when program?.setsGoals(
                models?.reads?.of(
                  program.kind,
                  subscription: next == null
                      ? chat?.subscriptionId
                      : next.subscription,
                ),
              ) ??
              false =>
        typed,
      _ => null,
    };
  }

  /// Each held message that went, by chat and item id: typed in, or dropped.
  Stream<({int chatId, String id})> get heldGone => _heldGone.stream;

  /// Each line of the server's records that left a chat, by chat and item
  /// id: a Start fresh's that Undo took away (S101).
  Stream<({int chatId, String id})> get linesGone => _linesGone.stream;

  /// Whether [address] is [chatId]'s agent in the fleet: its view names the
  /// chat, and the chat's row names no other terminal.
  bool _isAgentOf(String address, int chatId) =>
      _views[address]?.chatId == chatId && isAgentOf(chatId, address);

  /// Whether [address], a terminal of chat [chatId]'s, is its agent's, or
  /// may be (S753): its row names it, or no terminal yet.
  bool isAgentOf(int chatId, String address) {
    final own = _stateOf(chatId).hcAddress;
    return own == null || own == address;
  }

  /// Takes [address] out of the fleet, telling the apps if it was in it.
  void _drop(String address) {
    _worked.remove(address);
    _dialogs.remove(address)?.timer.cancel();
    _unreadSeen.remove(address);
    _approvals.remove(address);
    _answered.remove(address);
    // Back in its chat, as labelled back to it, hc's word is told again:
    // a ready of its own (A5).
    _words.remove(address);
    if (_views.remove(address) != null) {
      _fleet.add(FleetEvent(kind: FleetEventKind.removed, agentId: address));
    }
  }

  /// Whether [terminal], ended, is still [chatId]'s to show (S104): the one
  /// its row names, so its own exit reads as one; or, with none of its
  /// running, one a launch, a resume or a relaunch of it waits to hear of,
  /// whose answer may be lost or not written yet. Any other, as a paused
  /// chat's from before, or one before the one that runs (S753), is not.
  bool _showsEnded(int chatId, HcTerminal terminal) {
    final state = _stateOf(chatId);
    if (_chats[chatId] == null) return false;
    if (state.hcAddress == terminal.address) return true;
    if (_moves.recordOf(chatId)?.liveTerminal != null) return false;
    return _launchingNow(chatId) ||
        state.launchUnanswered ||
        state.resuming ||
        state.relaunching;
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

  /// Removes from hc each ended terminal of chat [chatId]'s but its own
  /// ([_removeEnded]), while its own runs (S753): one before it, left there
  /// by an end that stopped halfway, a server's before this one's too.
  void _removeOthersOf(int chatId) {
    final live = _moves.recordOf(chatId)?.liveTerminal;
    if (live == null || _closed) return;
    for (final terminal in gateway.terminals.values.toList()) {
      if (terminal.live ||
          terminal.address == live.address ||
          chatIdOf(terminal) != chatId ||
          // A second one's, which its own end removes ([_keep]).
          _stoppingSeconds.contains(terminal.address)) {
        continue;
      }
      unawaited(_removeEnded(terminal.address));
    }
  }

  /// Removes the ended terminal at [address] from hc, as a pause's own end
  /// does (S104): nothing for none, or one that runs. A failed removal is
  /// logged, and tried again after [stopWait], while hc holds it (S753): the
  /// fleet shows it no more anyway. One the server ends itself is that end's
  /// to remove ([_ownEnds]), once, as hc's word of it may come after this
  /// asks (L495): this removes it only once that end has failed to.
  Future<void> _removeEnded(String? address) async {
    if (address == null) return;
    final end = _ownEnds[address];
    if (end != null && await end.future) return;
    final terminal = gateway.terminals[address];
    if (_closed || terminal == null || terminal.live) return;
    try {
      await gateway.removeTerminal(address);
    } on Object catch (error) {
      if (error case HcException(kind: 'not_found')) return;
      _log('could not remove $address: $error');
      _againLater(address, () => unawaited(_removeEnded(address)));
    }
  }

  /// Runs [ask], what hc refused of the terminal at [address], its end
  /// ([_endTerminal]) or its removal ([_removeEnded]), after [stopWait]
  /// (S753): hc tells of nothing that would have it asked again.
  void _againLater(String address, void Function() ask) {
    if (_closed) return;
    _endsAgain[address]?.cancel();
    _endsAgain[address] = Timer(stopWait, () {
      _endsAgain.remove(address);
      if (!_closed) ask();
    });
  }

  /// Each terminal whose end or removal is asked again, by its address
  /// ([_againLater]).
  final _endsAgain = <String, Timer>{};

  AgentView? _viewOf(HcTerminal terminal) {
    terminal = _heard(terminal);
    // A subscription's read with no message (S223, TokenReads), or a new
    // one's sign-in (S351, SignIns): the server's own, of no chat. A
    // terminal of yours a chat started (S378, ChatTerminals): no agent.
    if (terminal.labels[LaunchRecipe.readLabel] != null ||
        terminal.labels[LaunchRecipe.signInLabel] != null ||
        terminal.labels[LaunchRecipe.terminalLabel] != null) {
      return null;
    }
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
    _watchDialog(terminal);
    _readDialog(terminal, chatId);
    _tellUnread(terminal, chatId);
    final view = agentViewOf(
      terminal,
      chatId: chatId,
      now: _now(),
      dialogAfter: dialogAfter,
      movedPastAfter: movedPastAfter,
      approvalsBefore: _approvals[terminal.address] ?? const [],
      answered: _answered[terminal.address],
    );
    _approvals[terminal.address] = view.pendingApprovals;
    return view;
  }

  /// Rechecks [terminal] when its approvals change with time alone: Claude's
  /// own dialog showing, or an ask the agent moved past going (§10).
  void _watchDialog(HcTerminal terminal) {
    if (_closed) return;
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

  /// Reads what [terminal]'s agent's own dialog asks off its screen once
  /// its card falls due ([dialogFrom]), for an agent whose card reads it
  /// there (AgentProgram.dialogAskOn; S430), into its
  /// `ruddr.asked.<turn>` label, which its card waits for: `{}` when its
  /// screen names neither, or can't be read within [dialogReadWait], so
  /// its card reads its words. Nothing once that dialog has gone, its turn
  /// moved on or its block ended while its screen was read. A label hc
  /// refuses is tried again [_askRetryAfter] on, as hc may tell nothing
  /// more of a terminal that stays blocked.
  ///
  /// Whether any reader of its agent's knows that screen, the same read tells
  /// (S848; [AgentProgram.knowsDialogOn]): once a turn, for every agent, with
  /// none of its words.
  void _readDialog(HcTerminal terminal, int chatId) {
    if (_closed) return;
    final program = programLabelled(terminal.labels);
    final from = dialogFrom(terminal, dialogAfter);
    if (program == null || from == null || _now().isBefore(from)) return;
    final turn = terminal.turn;
    final key = '$askedPrefix$turn';
    final address = terminal.address;
    final read = terminal.labels.containsKey(key) ? null : program.dialogAskOn;
    final looks = unreadNames != null && _seenOf(terminal).dialog != turn;
    if (read == null && !looks) return;
    if (!_askReads.add('$address $key')) return;
    unawaited(() async {
      try {
        String? screen;
        try {
          screen = (await gateway.read(address).timeout(dialogReadWait)).text;
        } on Object catch (error) {
          _log('could not read $address\'s dialog: $error');
        }
        final now = gateway.terminals[address];
        if (_closed ||
            now == null ||
            now.turn != turn ||
            dialogFrom(now, dialogAfter) == null) {
          return;
        }
        if (looks && screen != null) {
          final seen = _seenOf(now);
          _unreadSeen[address] = (
            started: seen.started,
            asks: seen.asks,
            dialog: turn,
          );
          if (!program.knowsDialogOn(screen)) {
            metUnread(chatId, program.kind, UnreadIn.dialog, null);
          }
        }
        if (read == null) return;
        final asked = screen == null ? null : read(screen);
        await gateway.label(address, {key: askedLabel(asked)});
      } on Object catch (error) {
        _log(
          'could not label what $address\'s dialog asks: $error; trying '
          'again in ${_askRetryAfter.inSeconds} s',
        );
        if (!_closed) {
          _askRetries.remove(address)?.cancel();
          _askRetries[address] = Timer(_askRetryAfter, () {
            _askRetries.remove(address);
            final now = gateway.terminals[address];
            if (now != null) _update(now);
          });
        }
      } finally {
        _askReads.remove('$address $key');
      }
    }());
  }

  /// The session of [chatId]'s newest transcript, or null for none, or
  /// when it can't be read; [onDisk], of its newest whose file is there
  /// (S111), as one with no path has none. A few are read, the newest
  /// first, then twice as many each time, until one's file is there (S859):
  /// a chat has hundreds in a year, and its newest's nearly always is.
  Future<String?> _newestSession(int chatId, {bool onDisk = false}) async {
    try {
      var read = 0;
      for (var few = onDisk ? 4 : 1; ; few *= 2) {
        final rows = await withSession(
          (db) => ChatTranscript.db.find(
            db,
            where: (t) => t.chatId.equals(chatId),
            orderBy: (t) => t.at.desc(),
            limit: few,
            offset: read,
          ),
        );
        for (final row in rows) {
          if (!onDisk ||
              (row.path.isNotEmpty && await transcriptAt(row.path).exists())) {
            return row.sessionId;
          }
        }
        if (rows.length < few) return null;
        read += few;
      }
    } on Object catch (error) {
      _log('could not read chat $chatId\'s newest session: $error');
      return null;
    }
  }

  /// Tells [chatId]'s watchers of [pause]: its agent paused, or, when
  /// [resumed], came back (§21).
  void _tellPause(int chatId, ChatPause pause, {required bool resumed}) {
    if (_liveLines.isClosed) return;
    if (_pauseLine(pause, resumed: resumed) case final line?) {
      _liveLines.add((chatId: chatId, line: line));
    }
  }

  /// [pause]'s line, or its resume's, in its agent's own chat, the one that
  /// shows it: the team's strip tells a coordinator who's paused (A482).
  /// Null for a resume that hasn't come.
  ChatItem? _pauseLine(ChatPause pause, {required bool resumed}) =>
      switch (resumed ? pause.resumedAt : pause.pausedAt) {
        final at? => ChatItem(
          id: '${resumed ? 'resumed' : 'paused'}:${pause.id}',
          kind: resumed ? ChatItemKind.resumed : ChatItemKind.paused,
          // A restart's: what stopped its terminal (S233).
          pauseWhy: resumed ? null : restartWords(pause.reason, onWsl: onWsl),
          truncated: false,
          running: false,
          queued: false,
          at: at,
        ),
        null => null,
      };

  /// When [chatId]'s agent last came back from a pause, or null.
  DateTime? lastResumedAt(int chatId) => _pauses[chatId]?.lastOrNull?.resumedAt;

  /// The lines of [chatId]'s agent's pauses (§21), oldest first.
  List<ChatItem> pauseLinesOf(int chatId) => [
    for (final pause in _pauses[chatId] ?? const <ChatPause>[]) ...[
      ?_pauseLine(pause, resumed: false),
      ?_pauseLine(pause, resumed: true),
    ],
  ]..sort((a, b) => a.at.compareTo(b.at));

  FleetEvent _snapshot() =>
      FleetEvent(kind: FleetEventKind.snapshot, agents: _views.values.toList());

  static bool _same(AgentView a, AgentView b) =>
      jsonEncode(a.toJson()) == jsonEncode(b.toJson());
}

/// A `/compact` whose second look, in its lane, found it may no longer go
/// in: nothing was sent, and its record took it back to what waits.
final class _NotNow implements Exception {
  const _NotNow();
}

/// When the server took a message to type, and where its chat's transcript
/// was read to then (S674).
typedef _Since = ({
  DateTime at,
  TranscriptPlace after,
  int? reports,
  TranscriptPlace? midTurn,
});

/// What came of a message typed with hc's answer lost (S750;
/// AgentService._wentIn): its agent's box holds it, its Enter to come, or it
/// went nowhere.
enum _Went { inBox, nowhere }

/// How a message kept once it was typed stands in its agent ([HeldState]),
/// and since when (S661, S750).
typedef _TypedAs = ({HeldState state, _Since since});

/// A message of its agent's own queue as it goes in again
/// (AgentService._inQueue): its words, how it was typed where its ask has it,
/// whether it's yours, its ask, and its row where the server holds it still.
typedef _InQueue = ({
  QueuedMessage message,
  String text,
  _TypedIn? typed,
  bool yours,
  m.AskRec? ask,
  HeldMessage? row,
});

/// A message that Up takes out of its agent's queue with yours, and that goes in
/// again, as [text] (S934; AgentService.typeBack): one you queued from another
/// box, another agent's, or the server's own, which it is with no more told.
final class GoesBack {
  GoesBack(String text) : this._(text);

  GoesBack._(
    this.text, {
    this.message,
    this.chips = const [],
    this.caller,
    this.yours = false,
    this.ask,
    this.row,
  });

  final String text;

  /// Its message in the queue Up took it out of.
  final QueuedMessage? message;
  final List<MessageChip> chips;

  /// Who sent it, for another agent's its ask names: told where it never goes in
  /// (S766).
  final String? caller;
  final bool yours;

  /// The ask that typed it, for one its record knows.
  final m.AskRec? ask;

  /// The row that keeps it, by its id, once there's one: a line of its agent's
  /// settles it from then on, whenever it comes.
  int? row;
}

/// One typing of what may start an agent's turn (§22), its own object, so
/// that a refusal takes out only it.
final class _Typing {
  _Typing(this.at);

  final DateTime at;
}

/// The server's refusal of a message of yours typed while its agent's box
/// still holds one left there (S335; AgentService._notBehindLeft), [why]:
/// nothing went.
final class _BehindLeft implements Exception {
  const _BehindLeft(this.why);

  final AgentException why;

  @override
  String toString() => why.message;
}

/// A chat's launch that ran nothing, as its folder is gone (S831), its
/// agent's program (S864; AgentService._startGone), or its session to another
/// process (S944; AgentService._openedElsewhere), as [why] says.
final class _StartGone implements Exception {
  const _StartGone(this.why);

  final AgentException why;

  @override
  String toString() => why.message;
}

/// A message of yours going into chat [chatId]'s agent, one whose Enter
/// it may lose (L103, S335; AgentProgram.lostEnter): [form] as its line or
/// its enqueue reads, its [words] and its [images], how
/// its agent's screen shows it held ([lost]), when it was taken to type
/// ([at]), its [send], and what runs once it's left in its box
/// ([leftInBox]).
final class _GoingIn {
  _GoingIn({
    required this.chatId,
    required this.form,
    required this.words,
    required this.images,
    required this.lost,
    required this.at,
    required this.after,
    this.command,
    this.alone = false,
    this.send,
    this.leftInBox,
  });

  final int chatId;
  final String form;
  final String words;
  final int images;

  /// The start of its words that goes in apart (S786; [commandApart]); null for
  /// one that goes in whole.
  final String? command;

  /// Whether it's a command Ruddr typed by itself, as a pick's (S853): its Enter
  /// goes again only while its agent's box holds it and nothing else.
  final bool alone;
  final LostEnter lost;

  /// When the server took it to type, and where its chat's transcript was
  /// read to by then (S674).
  final DateTime at;
  final TranscriptPlace after;

  /// The send the app gave it, by its id; none for one with no id.
  final String? send;

  /// The turn ask of its chat's record that types it, whose line shows it went in
  /// ([AgentService._wentInBy]); null for a command that begins no turn, which
  /// its box alone tells of.
  int? ask;
  final Future<void> Function()? leftInBox;
  final _in = Completer<void>();
  final _ended = Completer<void>();

  /// Completes once the server stops watching it go in ([ended]).
  Future<void> get watched => _ended.future;

  /// The server stopped watching it go in.
  void ended() {
    if (!_ended.isCompleted) _ended.complete();
  }

  /// What its first Enter waits for, as it's in its box (S661): it completes
  /// once that Enter went, or never will. Null for one that waits for
  /// nothing.
  Future<void>? get entering => _entering;
  Future<void>? _entering;

  /// It waits in its box: its first Enter goes once [entering] completes.
  void waitsFor(Future<void> entering) {
    _entering = entering;
    if (!_inBox.isCompleted) _inBox.complete();
    unawaited(entering.then((_) => onEntering?.call()));
  }

  /// Its watch starts over, from its first Enter.
  void enters() => _entering = null;

  /// Completes once it waits in its box; never for one whose Enter went
  /// right after it.
  Future<void> get inBox => _inBox.future;
  final _inBox = Completer<void>();

  /// What runs as the Enter it waited for went, or never will.
  void Function()? onEntering;

  /// Completes once its chat's transcript holds it.
  Future<void> get inTranscript => _in.future;

  bool get isIn => _in.isCompleted;

  /// Its chat's transcript holds it.
  void cameIn() {
    if (!_in.isCompleted) _in.complete();
  }

  /// Whether its agent's [screen] shows it in its box, its Enter lost.
  bool heldIn(String screen) => alone
      ? lost.holdsAlone(screen, words)
      : lost.heldIn(screen, words, images: images, command: command);
}

/// A member's place in its team (§19, §20): its coordinator's chat, its
/// name there, the coordinator's terminal it runs as a child of, and for a
/// session brought in as one (S54), the role it's recorded in.
/// A new chat's first message, empty for none, in its agent's own form, and
/// your picks where each stands in it (AgentService._firstTask; S757).
typedef _FirstTask = ({String text, List<MessageChip> chips});

/// What a launch leaves out (S121, S386), and the settings it passes
/// merged with it (AgentProgram.leftOutSettingsIn).
typedef _Leaving = ({LeftOut leftOut, Map<String, Object?>? settings});

/// What a chat's agent kept as it left the chat, or runs on, not having left
/// yet: what a move back to it starts on (AgentService._nextChoice).
typedef _Kept = ({
  String? model,
  String? effort,
  int? subscription,
  String? session,
});

/// What a terminal's labels name its agent runs on (S989), and when the line
/// that named it came: null for labels from before it told. They lead while
/// the chat's row names their terminal, where each line its agent draws labels
/// them again: on one hc lost, a reply of its agent's may be newer.
typedef _Labelled = ({
  String model,
  String effort,
  DateTime? at,
  bool leads,
});

/// The credential a launch on a subscription other than Main takes
/// (AgentService._credentialOf): its subscription's id, its token's file
/// or its login file, and the flags its login gave as it was readied
/// (AgentProgram.readyLogin; S572).
typedef _Credential = ({int subscription, String file, List<String> flags});

extension on _Credential {
  /// What the launch's recipe is given of it (LaunchRecipe.forAgent).
  ({int subscription, String file}) get given =>
      (subscription: subscription, file: file);
}

typedef _Member = ({
  int coordinatorChatId,
  String name,
  // Null for one dropped onto its coordinator (S100): its coordinator's
  // agent's once it's in.
  String? parent,
  String? role,
});

/// What the rules of chat [_chatId]'s record read besides it ([AgentService]
/// `_worldOf`), each as a rule first asks for it: an agent takes many steps a
/// second, few of which ask most of these, and some look through all your
/// chats, your decisions and your pages (S913). A step is taken at once, so
/// each is as it was when the step began.
final class _WorldNow implements m.AgentWorld {
  _WorldNow(this._agents, this._chatId, this.now);

  final AgentService _agents;
  final int _chatId;

  @override
  final DateTime now;

  Chat? get _chat => _agents._chats[_chatId];

  m.AgentRecord? get _record => _agents._moves.recordOf(_chatId);

  late final _goal = _agents._goalHeldNow(_chatId);

  @override
  late final readTo = _agents.placeOf?.call(_chatId);

  @override
  late final transcripts = _agents.transcriptsOn(_chatId);

  @override
  late final bool projectHeld = switch (_chat?.projectId) {
    final project? => _agents.renaming?.call(project) ?? false,
    null => false,
  };

  @override
  late final bool teamPausing = switch (_chat) {
    final chat? => _agents._teamPausing(chat.coordinatorChatId ?? _chatId),
    null => false,
  };

  // A coordinator's own pause waits for its members'.
  @override
  late final bool membersPausing = switch (_chat) {
    Chat(coordinatorChatId: null) => _agents._chats.values.any(
      (member) =>
          member.coordinatorChatId == _chatId &&
          _agents._moves.recordOf(member.id!)?.stand is m.Pausing,
    ),
    _ => false,
  };

  // Read for one with nothing of it up alone, or that pauses, whose start
  // or resume it holds back.
  @override
  late final bool allPaused =
      switch (_record?.stand) {
        m.Paused() || m.Pausing() || m.Ended() => true,
        _ => false,
      } &&
      _agents.pauseAllStands;

  @override
  int get pull => _agents._pullOfAll;

  @override
  Set<int> get marked => _agents._marked[_chatId] ?? const {};

  @override
  late final Set<String> answering = {
    if (_record?.liveTerminal?.address case final live?
        when _agents._unanswered.containsKey(live))
      live,
  };

  @override
  late final bool workWaits = _agents.workWaits?.call(_chatId) ?? false;

  @override
  late final bool hadTurn = _agents.hadTurn?.call(_chatId) ?? false;

  @override
  late final bool turnsRead = _agents.turnsRead?.call(_chatId) ?? true;

  @override
  late final bool compacts = switch (_chat) {
    final chat? => AgentService.compactsOn(chat),
    null => true,
  };

  @override
  bool get compactionOff => _chat?.autoCompact == false;

  @override
  late final bool comesBackLarge =
      _agents.comesBackLarge?.call(_chatId) ?? false;

  @override
  late final bool subscriptionOut = _agents._subscriptionOut(_chatId);

  @override
  late final m.CompactWindows? windows = switch (_chat) {
    final chat? => _agents._windowSettingsOf(chat)?.windows,
    null => null,
  };

  @override
  late final String? model = switch (_chat) {
    final chat? => _agents._windowModelOf(chat),
    null => null,
  };

  @override
  late final bool goalGoing =
      (_agents._programOf(_chatId)?.stopPausesGoal ?? false) &&
      _agents._goalUnderWay(_chatId, held: _goal);

  @override
  late final bool goalOutOfUsage = _goal?.outOfUsage ?? false;

  @override
  m.AgentWaits get waits => _agents._waits;
}

/// What a bring-in of a found session names ([AgentService.beginBringIn]):
/// asked the same again, it's the same bring-in.
typedef _AskedIn = ({
  String session,
  AgentKind kind,
  String cwd,
  int? coordinator,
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
  final SessionRun? run;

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

/// A turn ask's text as its line reads, digested (S207): what its record
/// keeps of it, never the text itself, and what its transcript's line is
/// known by ([m.Took]).
String formDigest(String line) =>
    sha256.convert(utf8.encode(line)).toString().substring(0, 16);
