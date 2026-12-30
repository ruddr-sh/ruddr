/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'package:serverpod_serialization/serverpod_serialization.dart' as _iss;
import '../agents/agent_kind.dart' as _i36msw6e;
import '../agents/agent_status_view.dart' as _ig4x8yqr;
import '../agents/agent_stop.dart' as _idkavrtn;
import '../agents/approval_request.dart' as _icl7p5qt;
import '../agents/coming_in.dart' as _i9s76aw9;
import '../agents/next_agent.dart' as _isjar5um;
import '../agents/runs_on.dart' as _iqoq7scq;
import '../chats/background_run.dart' as _ibmlo1w4;
import '../chats/chat_step.dart' as _ig7xoirr;
import '../chats/chat_unit.dart' as _i6c9t18e;
import '../chats/interruption.dart' as _ihnyul6m;
import '../chats/pick_phase.dart' as _iv0m2jqd;
import '../chats/taken_role.dart' as _ip9uheh9;
import '../decisions/answered_thread.dart' as _iogibpsd;
import '../team/team_member.dart' as _i293g6mk;
import '../threads/chat_thread.dart' as _i9mwe651;
import '../transcripts/chat_item.dart' as _icynvqfu;

/// One row of the rail (SPEC §12.3; shell.md, One list by activity and
/// Quiet marks). Read from the transcript's tail and kept in memory only.
@_isc.immutable
abstract class ChatListRow
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const ChatListRow._({
    required this.chatId,
    this.name,
    required this.avatarSeed,
    required this.cwd,
    required this.agentKind,
    this.agentId,
    this.hadTerminal,
    this.status,
    this.stopped,
    this.stoppedAt,
    required this.pendingApprovals,
    this.stopForward,
    this.latestMessage,
    this.latestMessageAt,
    this.latestLineAt,
    this.runningCommand,
    this.runningSince,
    this.runningCommandCode,
    this.background,
    this.step,
    required this.createdAt,
    this.coordinatorChatId,
    this.memberName,
    this.members,
    this.contextTokens,
    this.contextWindow,
    this.lastTurnEndedAt,
    this.cacheWarmUntil,
    this.autoCompact,
    this.compactsAt,
    this.projectId,
    this.pausedAt,
    this.pausing,
    this.compactingSince,
    this.resuming,
    this.inPauseAll,
    this.asleep,
    this.sessionSince,
    this.headline,
    this.headlineAt,
    this.line,
    this.seenAt,
    this.answeredAt,
    this.newsAt,
    this.wroteAt,
    this.role,
    this.runsOn,
    this.pick,
    this.takesRole,
    this.nextAgent,
    this.handsOver,
    this.newsThread,
    this.answeredThreads,
    this.comingIn,
    this.archivedAt,
    this.hasArtifacts,
    this.hasThreads,
    this.threadsWaiting,
    this.hasRoutines,
    this.interruption,
    this.agentVersion,
    this.newVersion,
    this.moveFailure,
    this.forYouAt,
    this.atWork,
    this.turnOpen,
    this.waitsOnYou,
    this.turnSince,
    this.startingSince,
    this.startLimitSeconds,
    this.subscription,
    this.subscriptionPick,
    this.pinnedAt,
    this.pickStep,
    this.turnOverAt,
    this.unit,
    this.sendId,
    this.issues,
  });

  const factory ChatListRow({
    required int chatId,
    String? name,
    required String avatarSeed,
    required String cwd,
    required _i36msw6e.AgentKind agentKind,
    String? agentId,
    bool? hadTerminal,
    _ig4x8yqr.AgentStatusView? status,
    _idkavrtn.AgentStop? stopped,
    DateTime? stoppedAt,
    required List<_icl7p5qt.ApprovalRequest> pendingApprovals,
    String? stopForward,
    String? latestMessage,
    DateTime? latestMessageAt,
    DateTime? latestLineAt,
    String? runningCommand,
    DateTime? runningSince,
    bool? runningCommandCode,
    List<_ibmlo1w4.BackgroundRun>? background,
    _ig7xoirr.ChatStep? step,
    required DateTime createdAt,
    int? coordinatorChatId,
    String? memberName,
    List<_i293g6mk.TeamMember>? members,
    int? contextTokens,
    int? contextWindow,
    DateTime? lastTurnEndedAt,
    DateTime? cacheWarmUntil,
    bool? autoCompact,
    DateTime? compactsAt,
    int? projectId,
    DateTime? pausedAt,
    bool? pausing,
    DateTime? compactingSince,
    bool? resuming,
    bool? inPauseAll,
    bool? asleep,
    DateTime? sessionSince,
    String? headline,
    DateTime? headlineAt,
    _icynvqfu.ChatItem? line,
    DateTime? seenAt,
    DateTime? answeredAt,
    DateTime? newsAt,
    DateTime? wroteAt,
    String? role,
    _iqoq7scq.RunsOn? runsOn,
    _iqoq7scq.RunsOn? pick,
    _ip9uheh9.TakenRole? takesRole,
    _isjar5um.NextAgent? nextAgent,
    bool? handsOver,
    _i9mwe651.ChatThread? newsThread,
    List<_iogibpsd.AnsweredThread>? answeredThreads,
    _i9s76aw9.ComingIn? comingIn,
    DateTime? archivedAt,
    bool? hasArtifacts,
    bool? hasThreads,
    int? threadsWaiting,
    bool? hasRoutines,
    _ihnyul6m.Interruption? interruption,
    String? agentVersion,
    String? newVersion,
    String? moveFailure,
    DateTime? forYouAt,
    bool? atWork,
    bool? turnOpen,
    bool? waitsOnYou,
    DateTime? turnSince,
    DateTime? startingSince,
    int? startLimitSeconds,
    String? subscription,
    String? subscriptionPick,
    DateTime? pinnedAt,
    _iv0m2jqd.PickPhase? pickStep,
    DateTime? turnOverAt,
    _i6c9t18e.ChatUnit? unit,
    String? sendId,
    List<int>? issues,
  }) = _ChatListRowImpl;

  factory ChatListRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatListRow(
      chatId: jsonSerialization['chatId'] as int,
      name: jsonSerialization['name'] as String?,
      avatarSeed: jsonSerialization['avatarSeed'] as String,
      cwd: jsonSerialization['cwd'] as String,
      agentKind: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agentKind'] as String),
      ),
      agentId: jsonSerialization['agentId'] as String?,
      hadTerminal: jsonSerialization['hadTerminal'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['hadTerminal']),
      status: jsonSerialization['status'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ig4x8yqr.AgentStatusView>(
              jsonSerialization['status'],
            ),
      stopped: jsonSerialization['stopped'] == null
          ? null
          : _idkavrtn.AgentStop.fromJson(
              (jsonSerialization['stopped'] as String),
            ),
      stoppedAt: jsonSerialization['stoppedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['stoppedAt']),
      pendingApprovals: _iiuo4gst.Protocol()
          .deserialize<List<_icl7p5qt.ApprovalRequest>>(
            jsonSerialization['pendingApprovals'],
          ),
      stopForward: jsonSerialization['stopForward'] as String?,
      latestMessage: jsonSerialization['latestMessage'] as String?,
      latestMessageAt: jsonSerialization['latestMessageAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['latestMessageAt'],
            ),
      latestLineAt: jsonSerialization['latestLineAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['latestLineAt'],
            ),
      runningCommand: jsonSerialization['runningCommand'] as String?,
      runningSince: jsonSerialization['runningSince'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['runningSince'],
            ),
      runningCommandCode: jsonSerialization['runningCommandCode'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(
              jsonSerialization['runningCommandCode'],
            ),
      background: jsonSerialization['background'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ibmlo1w4.BackgroundRun>>(
              jsonSerialization['background'],
            ),
      step: jsonSerialization['step'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ig7xoirr.ChatStep>(
              jsonSerialization['step'],
            ),
      createdAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      coordinatorChatId: jsonSerialization['coordinatorChatId'] as int?,
      memberName: jsonSerialization['memberName'] as String?,
      members: jsonSerialization['members'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i293g6mk.TeamMember>>(
              jsonSerialization['members'],
            ),
      contextTokens: jsonSerialization['contextTokens'] as int?,
      contextWindow: jsonSerialization['contextWindow'] as int?,
      lastTurnEndedAt: jsonSerialization['lastTurnEndedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['lastTurnEndedAt'],
            ),
      cacheWarmUntil: jsonSerialization['cacheWarmUntil'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['cacheWarmUntil'],
            ),
      autoCompact: jsonSerialization['autoCompact'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['autoCompact']),
      compactsAt: jsonSerialization['compactsAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['compactsAt'],
            ),
      projectId: jsonSerialization['projectId'] as int?,
      pausedAt: jsonSerialization['pausedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['pausedAt']),
      pausing: jsonSerialization['pausing'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['pausing']),
      compactingSince: jsonSerialization['compactingSince'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['compactingSince'],
            ),
      resuming: jsonSerialization['resuming'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['resuming']),
      inPauseAll: jsonSerialization['inPauseAll'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['inPauseAll']),
      asleep: jsonSerialization['asleep'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['asleep']),
      sessionSince: jsonSerialization['sessionSince'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['sessionSince'],
            ),
      headline: jsonSerialization['headline'] as String?,
      headlineAt: jsonSerialization['headlineAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['headlineAt'],
            ),
      line: jsonSerialization['line'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_icynvqfu.ChatItem>(
              jsonSerialization['line'],
            ),
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
      answeredAt: jsonSerialization['answeredAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['answeredAt'],
            ),
      newsAt: jsonSerialization['newsAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['newsAt']),
      wroteAt: jsonSerialization['wroteAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['wroteAt']),
      role: jsonSerialization['role'] as String?,
      runsOn: jsonSerialization['runsOn'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iqoq7scq.RunsOn>(
              jsonSerialization['runsOn'],
            ),
      pick: jsonSerialization['pick'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iqoq7scq.RunsOn>(
              jsonSerialization['pick'],
            ),
      takesRole: jsonSerialization['takesRole'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ip9uheh9.TakenRole>(
              jsonSerialization['takesRole'],
            ),
      nextAgent: jsonSerialization['nextAgent'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_isjar5um.NextAgent>(
              jsonSerialization['nextAgent'],
            ),
      handsOver: jsonSerialization['handsOver'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['handsOver']),
      newsThread: jsonSerialization['newsThread'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i9mwe651.ChatThread>(
              jsonSerialization['newsThread'],
            ),
      answeredThreads: jsonSerialization['answeredThreads'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_iogibpsd.AnsweredThread>>(
              jsonSerialization['answeredThreads'],
            ),
      comingIn: jsonSerialization['comingIn'] == null
          ? null
          : _i9s76aw9.ComingIn.fromJson(
              (jsonSerialization['comingIn'] as String),
            ),
      archivedAt: jsonSerialization['archivedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['archivedAt'],
            ),
      hasArtifacts: jsonSerialization['hasArtifacts'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['hasArtifacts']),
      hasThreads: jsonSerialization['hasThreads'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['hasThreads']),
      threadsWaiting: jsonSerialization['threadsWaiting'] as int?,
      hasRoutines: jsonSerialization['hasRoutines'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['hasRoutines']),
      interruption: jsonSerialization['interruption'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ihnyul6m.Interruption>(
              jsonSerialization['interruption'],
            ),
      agentVersion: jsonSerialization['agentVersion'] as String?,
      newVersion: jsonSerialization['newVersion'] as String?,
      moveFailure: jsonSerialization['moveFailure'] as String?,
      forYouAt: jsonSerialization['forYouAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['forYouAt']),
      atWork: jsonSerialization['atWork'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['atWork']),
      turnOpen: jsonSerialization['turnOpen'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['turnOpen']),
      waitsOnYou: jsonSerialization['waitsOnYou'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['waitsOnYou']),
      turnSince: jsonSerialization['turnSince'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['turnSince']),
      startingSince: jsonSerialization['startingSince'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['startingSince'],
            ),
      startLimitSeconds: jsonSerialization['startLimitSeconds'] as int?,
      subscription: jsonSerialization['subscription'] as String?,
      subscriptionPick: jsonSerialization['subscriptionPick'] as String?,
      pinnedAt: jsonSerialization['pinnedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['pinnedAt']),
      pickStep: jsonSerialization['pickStep'] == null
          ? null
          : _iv0m2jqd.PickPhase.fromJson(
              (jsonSerialization['pickStep'] as String),
            ),
      turnOverAt: jsonSerialization['turnOverAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['turnOverAt'],
            ),
      unit: jsonSerialization['unit'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i6c9t18e.ChatUnit>(
              jsonSerialization['unit'],
            ),
      sendId: jsonSerialization['sendId'] as String?,
      issues: jsonSerialization['issues'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<int>>(
              jsonSerialization['issues'],
            ),
    );
  }

  final int chatId;

  /// The agent's title for the chat (Claude's latest ai-title).
  final String? name;

  /// The seed its avatar is drawn from (Chat.avatarSeed).
  final String avatarSeed;

  /// The chat's folder.
  final String cwd;

  final _i36msw6e.AgentKind agentKind;

  /// Its agent's hc address while it has one.
  final String? agentId;

  /// Whether its chat has had a terminal (S32), from the chat's persisted
  /// columns: true once hc answered its launch or its terminal joined
  /// (Chat.hcAddress), through its end, and while it's paused; false while
  /// its launch is unanswered and no terminal came. A member whose terminal
  /// went before its transcript had anything reads ended, not just started,
  /// on any device and after a restart.
  final bool? hadTerminal;

  final _ig4x8yqr.AgentStatusView? status;

  /// Why its agent stopped, as its machine has it (S213; AgentMachine.stopOf),
  /// never guessed from hc's word: an error, a start that told nothing for
  /// as long as one is given (startLimitSeconds), an
  /// exit its program made itself, or a block no Allow? answers (ownDialog)
  /// until it goes on. Any other end reads exited while hc lists its terminal:
  /// it has none to watch. Null while it runs, pauses or moves.
  final _idkavrtn.AgentStop? stopped;

  /// When its stop began (S747), an interruption that waits for you among
  /// them for a model its plan leaves out: the time its line in its chat has
  /// once it's over, which the server keeps ([ChatItemKind.stopped]), and at
  /// once for a clean end, by whose id its card gives way to it. Null
  /// with none it keeps, as a lost connection it gave up on, whose own line
  /// says so (S244), and from a server before it.
  final DateTime? stoppedAt;

  final List<_icl7p5qt.ApprovalRequest> pendingApprovals;

  /// A member's stop as you have it (S55), as ApprovalRequest.forward is:
  /// its coordinator's note, or the server's reason; null otherwise.
  final String? stopForward;

  /// Its latest message, yours or the agent's.
  final String? latestMessage;

  final DateTime? latestMessageAt;

  /// When the agent last wrote anything to its transcript.
  final DateTime? latestLineAt;

  /// The tool call running now, as its card names it, and since when:
  /// while a poll of a command its agent left running runs, that command,
  /// as its live line names it (S336).
  final String? runningCommand;

  final DateTime? runningSince;

  /// Whether [runningCommand] is code (S426; other-agents.md, *A call's
  /// name*), as its call's adapter marks its words
  /// ([ChatItem.toolSummaryCode]), or the poll's command, as the call that
  /// left it running marks them ([ChatItem.waitsOnCode]): the live line
  /// sets it as code, else in Geist, as the agent's words. False for a
  /// call named by its tool alone. Null with no [runningCommand], for one
  /// whose mark no reading kept, and from a server before S426.
  final bool? runningCommandCode;

  /// All that runs under its agent now (S975; design page 150), the oldest
  /// first: each command it left running, and each subagent at work, its own
  /// and theirs; never a command its turn waits for, which its live line
  /// names. Empty for none, as while it's paused, stopped or gone: what an
  /// ended process ran ended with it, whatever its transcript says. Sent as
  /// it changes, never as a time goes on. Null from a server before S975,
  /// which names the newest alone (runningCommand).
  final List<_ibmlo1w4.BackgroundRun>? background;

  /// What names its live line while its agent works on a turn (S336;
  /// chat.md, *One machine decides it*): its words, a call, a poll's
  /// command, Thinking or Working, and the thread whose turn it is, as the
  /// server's one machine decides it from its agent's lines in order. Null
  /// while its agent rests, or an Allow? or a question waits, and from a
  /// server before it. status.message carries the words too, for an app
  /// from before.
  final _ig7xoirr.ChatStep? step;

  final DateTime createdAt;

  /// A member's coordinator (Chat.coordinatorChatId), and its name in its
  /// team (Chat.memberName).
  final int? coordinatorChatId;

  final String? memberName;

  /// A coordinator's members, the oldest first, ended ones too; empty for
  /// a chat that started none. Each member has its own row, with its
  /// status.
  final List<_i293g6mk.TeamMember>? members;

  /// The agent's context now, in tokens, and the window it is measured
  /// against (SPEC §22; ChatEvent.contextTokens); null when unknown.
  final int? contextTokens;

  final int? contextWindow;

  /// When the agent's last turn ended, and until when Claude's cache is
  /// warm, an hour after its latest request; null for Codex's.
  final DateTime? lastTurnEndedAt;

  final DateTime? cacheWarmUntil;

  /// Whether the idle rule compacts its agent (Chat.autoCompact, or the
  /// agent's default).
  final bool? autoCompact;

  /// When the idle rule will send its agent `/compact` (SPEC §22): null
  /// whenever it won't, as below its threshold, with the rule off, once
  /// it ran in this idle stretch, or while its agent works.
  final DateTime? compactsAt;

  /// Its project (Chat.projectId): the Overview's tree is its project's
  /// rows, coordinators with their members under them (SPEC §19).
  final int? projectId;

  /// When its agent paused (SPEC §21), its terminal gone and its session
  /// kept; null while it runs, or once it ended.
  final DateTime? pausedAt;

  /// Whether its agent is pausing now (SPEC §21): from the request, through
  /// its turn's end, its compaction and its terminal's end, until it is
  /// paused. A pause that can't finish leaves it as it was.
  final bool? pausing;

  /// When a `/compact` the server typed went in (SPEC §22), whatever its
  /// cause (idle, yours, a pause's), until its compaction line, its
  /// agent's status back to idle or done after it worked on it, its
  /// terminal's end or its pause's; null otherwise, as for one typed in
  /// the terminal. With pausing and its status, it tells a pause's steps
  /// apart (S50): its turn ending, compacting, then stopping.
  final DateTime? compactingSince;

  /// Whether its agent is resuming now (SPEC §21): from Resume's mark until
  /// a terminal joins the chat.
  final bool? resuming;

  /// Whether Pause all holds it (S95; Chat.inPauseAll): pausing with
  /// everything else, or paused so, until its agent is back. Pause all's
  /// bar counts these rows, and its sheet shows their steps.
  final bool? inPauseAll;

  /// Whether its agent is at rest with no process (S783): Pause all or a
  /// restart ended it with nothing under way, so its chat reads as it did
  /// before, at rest, though pausedAt is set, which an app before this reads
  /// as Paused. It starts as work comes for it, or as you resume it. Null
  /// from a server before it.
  final bool? asleep;

  /// When its agent's session began, the first time its newest transcript
  /// tells (S95): how long it has run, on Pause all's sheet; null while
  /// unread.
  final DateTime? sessionSince;

  /// Its headline (quiet.md, The row shows the headline): the latest line
  /// of its state's `now` block, and when that was written, in UTC; null
  /// for none. The app shows it whenever it's newer than latestMessageAt;
  /// it moves no row on the rail.
  final String? headline;

  final DateTime? headlineAt;

  /// The line its row names at rest (S380; shell.md, *Changed by Quiet
  /// chats*), as its thread draws it: the newest of your words and its
  /// agent's, never a failure's ([ChatItem.failureCause]); Ruddr's line
  /// of a usage limit, of its wait and of its switch to another
  /// subscription, and of a lost connection's run, the line its thread
  /// draws in a failure's place; and its headline, as the line of its
  /// state's `now` block (stateUpdated). A line of Ruddr's at the same
  /// time as words is the newer, as its thread draws it after them; the
  /// headline counts only when it's newer than both. A thread's words, a
  /// queued message, another agent's, a progress note and its agent's
  /// calls never count. Null for none, and from a server before it;
  /// latestMessage and headline still carry theirs.
  final _icynvqfu.ChatItem? line;

  /// When you last saw the chat (S82; Chat.seenAt): the server's clock at
  /// the latest `chats.seen`, from any device, as a chat shows and as it
  /// stops showing, in UTC; null for one never seen. Kept across restarts.
  final DateTime? seenAt;

  /// When its agent last answered you (S82): the end of the latest turn a
  /// message of yours started, or that took one while it worked, with the
  /// agent's words after it, or that a note or an answer of yours began and
  /// that ends with words to you (S941; ChatItem.toYou), or that the end of
  /// a job left running in such a turn began, read from the transcripts as
  /// the row's other times are; in UTC. Another agent's mail's turn, another
  /// job's or any other watch line's never sets it, and a message of yours
  /// still unanswered leaves it as it was. Null for none.
  final DateTime? answeredAt;

  /// When it last had something for you (S89, S211; Chat.newsAt), in
  /// UTC, never going back: the time the list orders by. Each event for
  /// you moves it ([forYouAt]); so does your message, typed, queued or
  /// held, once, with no event (L101); it was made or brought in, where
  /// it begins in the order. A line, a status, a headline, a progress
  /// note, a turn none of yours began, your answer or note, a pause, a
  /// resume or a compaction, at rest or in a run, never moves it. A chat
  /// from before it reads answeredAt, else createdAt. A member's row has
  /// its own. Null from a server before it.
  final DateTime? newsAt;

  /// When you last wrote in it (S292; shell.md, Focus's recent chats;
  /// Chat.wroteAt), in UTC: your last message, typed, queued or held, as
  /// the server took it, or your first, that started it. Its agent's
  /// answer, another agent's message, its being made alone or brought in
  /// never set it. Null before your first message, and from a server
  /// before it.
  final DateTime? wroteAt;

  /// The role its agent started in, as `coordinator` (S85; picker.md, its
  /// avatar's tip); null for none.
  final String? role;

  /// What its agent runs on as its session runs (S85; picker.md): what the
  /// server keeps of its launch or its last handover, then what its
  /// session names as it runs (Claude's status line, Codex's thread
  /// settings), the model by its name in the agent's list. Null while the
  /// server knows no model or effort for it.
  final _iqoq7scq.RunsOn? runsOn;

  /// What you picked for it that waits (S85; picker.md, When a pick
  /// applies): for its agent's idle moment, where the server types it in,
  /// or its resume; null with none waiting.
  final _iqoq7scq.RunsOn? pick;

  /// The role you gave it that waits for its agent's next launch (S133;
  /// Chat.takesRole): at its idle moment, or its resume; its role null
  /// for no role. Null with none waiting (L215).
  final _ip9uheh9.TakenRole? takesRole;

  /// Another agent you, or its coordinator, picked to take it over with
  /// its next message (S650; other-agents.md, *A chat moves to another
  /// agent*): its agent, model, effort, role and subscription, the one the
  /// server chose where the pick left it out. It waits until a message
  /// moves it, and goes once its agent is in. Null with none waiting, and
  /// from a server before it.
  final _isjar5um.NextAgent? nextAgent;

  /// Whether it moves to another agent now (S650; A525): from the message
  /// that moves it, while the agent it had ends its turn, until the next
  /// one is in, or its move failed. What's held for it waits for the next
  /// one, and [nextAgent] may have gone, as it does once that one's launch
  /// begins. Null from a server before it.
  final bool? handsOver;

  /// The thread whose news the row's line names until you read it (S94;
  /// threads.md, The list's dot): the latest with a message of its
  /// agent's you haven't read, in a thread you wrote in or one its agent
  /// started; null for none.
  final _i9mwe651.ChatThread? newsThread;

  /// The threads where its agent answered words of yours, and you haven't
  /// read its answer (S356; threads.md, A reply to your note says where it
  /// is): a note's on its review or one of its pages, or a decision's, the
  /// newest answer first, as [newsThread]'s kin. The row's line names the
  /// newest until you read it. Empty for none; null from a server before
  /// it.
  final List<_iogibpsd.AnsweredThread>? answeredThreads;

  /// How its session, brought in, is coming (S100; Chat.comingIn): it
  /// waits where it runs; null once hc runs its agent here, and for every
  /// other chat.
  final _i9s76aw9.ComingIn? comingIn;

  /// When you archived it (S101; Chat.archivedAt): it waits at the list's
  /// foot, the latest archived first; null for every chat not archived.
  final DateTime? archivedAt;

  /// Whether its agent's record holds an artifact (S113; pages.md, its
  /// Pages door with no page): as the server keeps what it read of it for
  /// its Pages (S103, ChatLinks), each chat's record read once after a
  /// start, only what was added since it was last read, then true as its
  /// first artifact goes by in its tail; never false again once true. A
  /// listing reads no record. Null until the server has read it since it
  /// started, and from a server before it.
  final bool? hasArtifacts;

  /// Whether it has a thread, open or resolved, and how many of its
  /// threads wait on you, as its Threads door counts them (S377;
  /// navigation.md, One door per kind; ChatThread.waitsOnYou): what the
  /// door stands on until the chat's own stream brings its threads, as
  /// Pages' stands on [hasArtifacts], so a chat opened on a fresh
  /// connection has it from its first frame. Told again as a thread
  /// starts, its agent's word comes, you read it or it's resolved. Null
  /// from a server before it.
  final bool? hasThreads;

  final int? threadsWaiting;

  /// Whether its agent has a routine set, on or off (S682; routines.md, *In
  /// its chat*): what its Routines door stands on until `routines.watch`
  /// brings them, so a chat opened on a fresh connection has it from its
  /// first frame. False while it's archived, as its routines stop. Null
  /// from a server before it.
  final bool? hasRoutines;

  /// Its agent's turn that ended short and Ruddr resumes (S146;
  /// Chat.interruption): why, since when, how many tries, the next try,
  /// a usage limit's reset, and since when it waits for you, past the 6
  /// hours. The interrupted chats' rows, by cause, are the fleet's view
  /// the status bar's end and the Pause all panel show. While Ruddr
  /// resumes it, its agent's error is no stop that needs you; once it
  /// waits for you, it is one. Null for none, and from a server before it.
  final _ihnyul6m.Interruption? interruption;

  /// The version of Claude Code or Codex its live agent runs (S147;
  /// agents.md, Onto a new Claude Code or Codex): what its transcript's
  /// newest line names, once its terminal wrote one, else what was
  /// installed as its terminal started, else its transcript's. Null with
  /// no live agent, or none known.
  final String? agentVersion;

  /// The newer version installed that its agent moves to at its next rest
  /// (S147), or that it couldn't move to ([moveFailure]); null while it
  /// runs the installed one, or neither is known. The rows with one, by
  /// agentKind, are the fleet's view the Pause all panel shows.
  final String? newVersion;

  /// Why its agent couldn't come back on [newVersion] (S147), paused on
  /// its session since, which your message or Resume brings back; null
  /// otherwise.
  final String? moveFailure;

  /// When its newest event for you came (S211; shell.md, One event for
  /// you), in UTC, as its agent's record keeps it, written once: your
  /// turn ended with its answer, none of its members at work; an Allow?
  /// or a question; a stop that needs you; a decision or a check came to
  /// wait on you, or its agent patched it; a reply to you in a thread or
  /// a note; a page opened, published or brought back. What calls you
  /// writes it as its call is kept, shown or not, so newsAt moves with
  /// it; the app's dot is it after seenAt. Null for none since the chat
  /// was made, as a chat's start is no event, and from a server before
  /// it.
  final DateTime? forYouAt;

  /// Whether its agent is at work (S211; chat-list/p2 A), live and after
  /// a restart alike: Starting and Moving from their stands; Running or
  /// Compacting while its turn is open in its current session's
  /// transcript, from a line that starts one (a message that went in,
  /// yours, a mail, the server's watch line or note, or a background
  /// job's notice) to its own end, interrupt or failure. Shells, running
  /// or not, never decide it (runningCommand names them); a compaction at
  /// rest, a block on you, an interruption, a stop and a pause aren't.
  /// Null from a server before it.
  final bool? atWork;

  /// Whether its agent's turn is open, as its machine knows it (S379; the
  /// coordinator's ruling): at work, and pausing while its pause waits
  /// for that turn's end (PauseStep.turnEnd), as its transcript reads it,
  /// whatever hc says; nothing else sets it. Where a message sent then
  /// goes, the live line and its Stop, the composer and the team strip's
  /// word read it. Null from a server before it.
  final bool? turnOpen;

  /// Whether its agent's turn waits on you, on an Allow?, a question or a
  /// sign-in, as its machine knows it (L603): neither at work nor at rest,
  /// from hc's word that it asks until its word that it works again, or
  /// rests, is kept, in one change with atWork, turnOpen and turnSince. So
  /// right after you answer, while the Allow? is gone and its agent isn't
  /// at work yet, a call of its turn never reads as a command it left
  /// running. Null from a server before it.
  final bool? waitsOnYou;

  /// While its turn is open (turnOpen), when its agent went to work on it,
  /// as its machine knows it (S404; chat.md, Its next step, 4): the turn's
  /// start its transcript read, or its return from an Allow? or a
  /// question, as hc's word dates it, the later, kept through a lost
  /// connection and a restart. The live line's count runs from it; no
  /// other word of hc's moves it, so a turn hc reports idle before its
  /// transcript ends it, as a pause waits on, keeps its count. Null while
  /// no turn is open, and from a server before it.
  final DateTime? turnSince;

  /// Since when its agent starts, whichever launch it's on, a first one, a
  /// resume or a fresh start (S677; SPEC §8.3): until it's in, asks
  /// something, ends, or is called for telling nothing. Null otherwise, as
  /// while a session waits to come in where it runs (comingIn), and from a
  /// server before it.
  final DateTime? startingSince;

  /// How long a start that tells nothing is given before it's called, in
  /// seconds, while it starts (startingSince) and once it stopped so
  /// (stopped, noStatus); null otherwise, and from a server before it,
  /// whose limit was 20 s.
  final int? startLimitSeconds;

  /// The subscription its agent's process runs on, by its name (S221;
  /// subscriptions.md, Pin a subscription): its card's Subscription row.
  /// Null for an agent that takes no subscription, and from a server
  /// before it.
  final String? subscription;

  /// The subscription you, or its coordinator, picked for it to move to
  /// at its next rest, by its name: "Switching session to `Main`
  /// subscription…" while its relaunch runs; null with none waiting.
  final String? subscriptionPick;

  /// When you pinned it to its subscription (Chat.pinnedAt); null while
  /// unpinned.
  final DateTime? pinnedAt;

  /// Where what waits in pick, or takesRole, stands as it applies (S237;
  /// polish.md, A model or effort on its way): compacting while the
  /// compaction its pick asked for runs, then switching while the move
  /// that applies it is open; null while it waits, and with none
  /// waiting. It goes with its move or its compaction: a pick its session
  /// never names is refused, and its move ends with it.
  final _iv0m2jqd.PickPhase? pickStep;

  /// When its newest turn was over, however it ended (A480; shell.md, *A
  /// project's Overview*): at its own end, or, which [lastTurnEndedAt]
  /// leaves out, at an interrupt of yours or a failure, as its machine
  /// knows them. How long it has been at rest counts from it. Null before
  /// its first turn's end, and from a server before it.
  final DateTime? turnOverAt;

  /// The unit it has in hand (A480; shell.md, *A project's Overview*), as
  /// `ruddr agent ls` names it: one it fixes, else one it works on or
  /// reviews. Told again as a step of its unit's changes it, and by no
  /// other. Null for none, for a chat that's no member, and from a server
  /// before it.
  final _i6c9t18e.ChatUnit? unit;

  /// The id the app sent its launch with (S629; agents.launch): by it the
  /// app knows, before the launch answers, the chat it already shows.
  /// Null for one launched with none, and from a server before it.
  final String? sendId;

  /// The numbers of its project's issues started in it (S579; github.md,
  /// *Issues*, Start), oldest first, which its head names: null or empty
  /// for none. Sent again as a link starts or ends.
  final List<int>? issues;

  /// Returns a shallow copy of this [ChatListRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatListRow copyWith({
    int? chatId,
    String? name,
    String? avatarSeed,
    String? cwd,
    _i36msw6e.AgentKind? agentKind,
    String? agentId,
    bool? hadTerminal,
    _ig4x8yqr.AgentStatusView? status = const _UndefinedChatListRow$status(),
    _idkavrtn.AgentStop? stopped,
    DateTime? stoppedAt = const _isc.$UndefinedDateTime(),
    List<_icl7p5qt.ApprovalRequest>? pendingApprovals,
    String? stopForward,
    String? latestMessage,
    DateTime? latestMessageAt = const _isc.$UndefinedDateTime(),
    DateTime? latestLineAt = const _isc.$UndefinedDateTime(),
    String? runningCommand,
    DateTime? runningSince = const _isc.$UndefinedDateTime(),
    bool? runningCommandCode,
    List<_ibmlo1w4.BackgroundRun>? background =
        const _isc.$UndefinedList<_ibmlo1w4.BackgroundRun>(),
    _ig7xoirr.ChatStep? step = const _UndefinedChatListRow$step(),
    DateTime? createdAt,
    int? coordinatorChatId,
    String? memberName,
    List<_i293g6mk.TeamMember>? members =
        const _isc.$UndefinedList<_i293g6mk.TeamMember>(),
    int? contextTokens,
    int? contextWindow,
    DateTime? lastTurnEndedAt = const _isc.$UndefinedDateTime(),
    DateTime? cacheWarmUntil = const _isc.$UndefinedDateTime(),
    bool? autoCompact,
    DateTime? compactsAt = const _isc.$UndefinedDateTime(),
    int? projectId,
    DateTime? pausedAt = const _isc.$UndefinedDateTime(),
    bool? pausing,
    DateTime? compactingSince = const _isc.$UndefinedDateTime(),
    bool? resuming,
    bool? inPauseAll,
    bool? asleep,
    DateTime? sessionSince = const _isc.$UndefinedDateTime(),
    String? headline,
    DateTime? headlineAt = const _isc.$UndefinedDateTime(),
    _icynvqfu.ChatItem? line = const _UndefinedChatListRow$line(),
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    DateTime? answeredAt = const _isc.$UndefinedDateTime(),
    DateTime? newsAt = const _isc.$UndefinedDateTime(),
    DateTime? wroteAt = const _isc.$UndefinedDateTime(),
    String? role,
    _iqoq7scq.RunsOn? runsOn = const _UndefinedChatListRow$runsOn(),
    _iqoq7scq.RunsOn? pick = const _UndefinedChatListRow$runsOn(),
    _ip9uheh9.TakenRole? takesRole = const _UndefinedChatListRow$takesRole(),
    _isjar5um.NextAgent? nextAgent = const _UndefinedChatListRow$nextAgent(),
    bool? handsOver,
    _i9mwe651.ChatThread? newsThread = const _UndefinedChatListRow$newsThread(),
    List<_iogibpsd.AnsweredThread>? answeredThreads =
        const _isc.$UndefinedList<_iogibpsd.AnsweredThread>(),
    _i9s76aw9.ComingIn? comingIn,
    DateTime? archivedAt = const _isc.$UndefinedDateTime(),
    bool? hasArtifacts,
    bool? hasThreads,
    int? threadsWaiting,
    bool? hasRoutines,
    _ihnyul6m.Interruption? interruption =
        const _UndefinedChatListRow$interruption(),
    String? agentVersion,
    String? newVersion,
    String? moveFailure,
    DateTime? forYouAt = const _isc.$UndefinedDateTime(),
    bool? atWork,
    bool? turnOpen,
    bool? waitsOnYou,
    DateTime? turnSince = const _isc.$UndefinedDateTime(),
    DateTime? startingSince = const _isc.$UndefinedDateTime(),
    int? startLimitSeconds,
    String? subscription,
    String? subscriptionPick,
    DateTime? pinnedAt = const _isc.$UndefinedDateTime(),
    _iv0m2jqd.PickPhase? pickStep,
    DateTime? turnOverAt = const _isc.$UndefinedDateTime(),
    _i6c9t18e.ChatUnit? unit = const _UndefinedChatListRow$unit(),
    String? sendId,
    List<int>? issues = const _isc.$UndefinedList<int>(),
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is ChatListRow &&
            (identical(
                  other.chatId,
                  chatId,
                ) ||
                other.chatId == chatId) &&
            (identical(
                  other.name,
                  name,
                ) ||
                other.name == name) &&
            (identical(
                  other.avatarSeed,
                  avatarSeed,
                ) ||
                other.avatarSeed == avatarSeed) &&
            (identical(
                  other.cwd,
                  cwd,
                ) ||
                other.cwd == cwd) &&
            (identical(
                  other.agentKind,
                  agentKind,
                ) ||
                other.agentKind == agentKind) &&
            (identical(
                  other.agentId,
                  agentId,
                ) ||
                other.agentId == agentId) &&
            (identical(
                  other.hadTerminal,
                  hadTerminal,
                ) ||
                other.hadTerminal == hadTerminal) &&
            (identical(
                  other.status,
                  status,
                ) ||
                other.status == status) &&
            (identical(
                  other.stopped,
                  stopped,
                ) ||
                other.stopped == stopped) &&
            (identical(
                  other.stoppedAt,
                  stoppedAt,
                ) ||
                other.stoppedAt == stoppedAt) &&
            const _iss.DeepCollectionEquality().equals(
              other.pendingApprovals,
              pendingApprovals,
            ) &&
            (identical(
                  other.stopForward,
                  stopForward,
                ) ||
                other.stopForward == stopForward) &&
            (identical(
                  other.latestMessage,
                  latestMessage,
                ) ||
                other.latestMessage == latestMessage) &&
            (identical(
                  other.latestMessageAt,
                  latestMessageAt,
                ) ||
                other.latestMessageAt == latestMessageAt) &&
            (identical(
                  other.latestLineAt,
                  latestLineAt,
                ) ||
                other.latestLineAt == latestLineAt) &&
            (identical(
                  other.runningCommand,
                  runningCommand,
                ) ||
                other.runningCommand == runningCommand) &&
            (identical(
                  other.runningSince,
                  runningSince,
                ) ||
                other.runningSince == runningSince) &&
            (identical(
                  other.runningCommandCode,
                  runningCommandCode,
                ) ||
                other.runningCommandCode == runningCommandCode) &&
            const _iss.DeepCollectionEquality().equals(
              other.background,
              background,
            ) &&
            (identical(
                  other.step,
                  step,
                ) ||
                other.step == step) &&
            (identical(
                  other.createdAt,
                  createdAt,
                ) ||
                other.createdAt == createdAt) &&
            (identical(
                  other.coordinatorChatId,
                  coordinatorChatId,
                ) ||
                other.coordinatorChatId == coordinatorChatId) &&
            (identical(
                  other.memberName,
                  memberName,
                ) ||
                other.memberName == memberName) &&
            const _iss.DeepCollectionEquality().equals(
              other.members,
              members,
            ) &&
            (identical(
                  other.contextTokens,
                  contextTokens,
                ) ||
                other.contextTokens == contextTokens) &&
            (identical(
                  other.contextWindow,
                  contextWindow,
                ) ||
                other.contextWindow == contextWindow) &&
            (identical(
                  other.lastTurnEndedAt,
                  lastTurnEndedAt,
                ) ||
                other.lastTurnEndedAt == lastTurnEndedAt) &&
            (identical(
                  other.cacheWarmUntil,
                  cacheWarmUntil,
                ) ||
                other.cacheWarmUntil == cacheWarmUntil) &&
            (identical(
                  other.autoCompact,
                  autoCompact,
                ) ||
                other.autoCompact == autoCompact) &&
            (identical(
                  other.compactsAt,
                  compactsAt,
                ) ||
                other.compactsAt == compactsAt) &&
            (identical(
                  other.projectId,
                  projectId,
                ) ||
                other.projectId == projectId) &&
            (identical(
                  other.pausedAt,
                  pausedAt,
                ) ||
                other.pausedAt == pausedAt) &&
            (identical(
                  other.pausing,
                  pausing,
                ) ||
                other.pausing == pausing) &&
            (identical(
                  other.compactingSince,
                  compactingSince,
                ) ||
                other.compactingSince == compactingSince) &&
            (identical(
                  other.resuming,
                  resuming,
                ) ||
                other.resuming == resuming) &&
            (identical(
                  other.inPauseAll,
                  inPauseAll,
                ) ||
                other.inPauseAll == inPauseAll) &&
            (identical(
                  other.asleep,
                  asleep,
                ) ||
                other.asleep == asleep) &&
            (identical(
                  other.sessionSince,
                  sessionSince,
                ) ||
                other.sessionSince == sessionSince) &&
            (identical(
                  other.headline,
                  headline,
                ) ||
                other.headline == headline) &&
            (identical(
                  other.headlineAt,
                  headlineAt,
                ) ||
                other.headlineAt == headlineAt) &&
            (identical(
                  other.line,
                  line,
                ) ||
                other.line == line) &&
            (identical(
                  other.seenAt,
                  seenAt,
                ) ||
                other.seenAt == seenAt) &&
            (identical(
                  other.answeredAt,
                  answeredAt,
                ) ||
                other.answeredAt == answeredAt) &&
            (identical(
                  other.newsAt,
                  newsAt,
                ) ||
                other.newsAt == newsAt) &&
            (identical(
                  other.wroteAt,
                  wroteAt,
                ) ||
                other.wroteAt == wroteAt) &&
            (identical(
                  other.role,
                  role,
                ) ||
                other.role == role) &&
            (identical(
                  other.runsOn,
                  runsOn,
                ) ||
                other.runsOn == runsOn) &&
            (identical(
                  other.pick,
                  pick,
                ) ||
                other.pick == pick) &&
            (identical(
                  other.takesRole,
                  takesRole,
                ) ||
                other.takesRole == takesRole) &&
            (identical(
                  other.nextAgent,
                  nextAgent,
                ) ||
                other.nextAgent == nextAgent) &&
            (identical(
                  other.handsOver,
                  handsOver,
                ) ||
                other.handsOver == handsOver) &&
            (identical(
                  other.newsThread,
                  newsThread,
                ) ||
                other.newsThread == newsThread) &&
            const _iss.DeepCollectionEquality().equals(
              other.answeredThreads,
              answeredThreads,
            ) &&
            (identical(
                  other.comingIn,
                  comingIn,
                ) ||
                other.comingIn == comingIn) &&
            (identical(
                  other.archivedAt,
                  archivedAt,
                ) ||
                other.archivedAt == archivedAt) &&
            (identical(
                  other.hasArtifacts,
                  hasArtifacts,
                ) ||
                other.hasArtifacts == hasArtifacts) &&
            (identical(
                  other.hasThreads,
                  hasThreads,
                ) ||
                other.hasThreads == hasThreads) &&
            (identical(
                  other.threadsWaiting,
                  threadsWaiting,
                ) ||
                other.threadsWaiting == threadsWaiting) &&
            (identical(
                  other.hasRoutines,
                  hasRoutines,
                ) ||
                other.hasRoutines == hasRoutines) &&
            (identical(
                  other.interruption,
                  interruption,
                ) ||
                other.interruption == interruption) &&
            (identical(
                  other.agentVersion,
                  agentVersion,
                ) ||
                other.agentVersion == agentVersion) &&
            (identical(
                  other.newVersion,
                  newVersion,
                ) ||
                other.newVersion == newVersion) &&
            (identical(
                  other.moveFailure,
                  moveFailure,
                ) ||
                other.moveFailure == moveFailure) &&
            (identical(
                  other.forYouAt,
                  forYouAt,
                ) ||
                other.forYouAt == forYouAt) &&
            (identical(
                  other.atWork,
                  atWork,
                ) ||
                other.atWork == atWork) &&
            (identical(
                  other.turnOpen,
                  turnOpen,
                ) ||
                other.turnOpen == turnOpen) &&
            (identical(
                  other.waitsOnYou,
                  waitsOnYou,
                ) ||
                other.waitsOnYou == waitsOnYou) &&
            (identical(
                  other.turnSince,
                  turnSince,
                ) ||
                other.turnSince == turnSince) &&
            (identical(
                  other.startingSince,
                  startingSince,
                ) ||
                other.startingSince == startingSince) &&
            (identical(
                  other.startLimitSeconds,
                  startLimitSeconds,
                ) ||
                other.startLimitSeconds == startLimitSeconds) &&
            (identical(
                  other.subscription,
                  subscription,
                ) ||
                other.subscription == subscription) &&
            (identical(
                  other.subscriptionPick,
                  subscriptionPick,
                ) ||
                other.subscriptionPick == subscriptionPick) &&
            (identical(
                  other.pinnedAt,
                  pinnedAt,
                ) ||
                other.pinnedAt == pinnedAt) &&
            (identical(
                  other.pickStep,
                  pickStep,
                ) ||
                other.pickStep == pickStep) &&
            (identical(
                  other.turnOverAt,
                  turnOverAt,
                ) ||
                other.turnOverAt == turnOverAt) &&
            (identical(
                  other.unit,
                  unit,
                ) ||
                other.unit == unit) &&
            (identical(
                  other.sendId,
                  sendId,
                ) ||
                other.sendId == sendId) &&
            const _iss.DeepCollectionEquality().equals(
              other.issues,
              issues,
            );
  }

  @override
  int get hashCode {
    return Object.hashAll([
      runtimeType,
      chatId,
      name,
      avatarSeed,
      cwd,
      agentKind,
      agentId,
      hadTerminal,
      status,
      stopped,
      stoppedAt,
      const _iss.DeepCollectionEquality().hash(pendingApprovals),
      stopForward,
      latestMessage,
      latestMessageAt,
      latestLineAt,
      runningCommand,
      runningSince,
      runningCommandCode,
      const _iss.DeepCollectionEquality().hash(background),
      step,
      createdAt,
      coordinatorChatId,
      memberName,
      const _iss.DeepCollectionEquality().hash(members),
      contextTokens,
      contextWindow,
      lastTurnEndedAt,
      cacheWarmUntil,
      autoCompact,
      compactsAt,
      projectId,
      pausedAt,
      pausing,
      compactingSince,
      resuming,
      inPauseAll,
      asleep,
      sessionSince,
      headline,
      headlineAt,
      line,
      seenAt,
      answeredAt,
      newsAt,
      wroteAt,
      role,
      runsOn,
      pick,
      takesRole,
      nextAgent,
      handsOver,
      newsThread,
      const _iss.DeepCollectionEquality().hash(answeredThreads),
      comingIn,
      archivedAt,
      hasArtifacts,
      hasThreads,
      threadsWaiting,
      hasRoutines,
      interruption,
      agentVersion,
      newVersion,
      moveFailure,
      forYouAt,
      atWork,
      turnOpen,
      waitsOnYou,
      turnSince,
      startingSince,
      startLimitSeconds,
      subscription,
      subscriptionPick,
      pinnedAt,
      pickStep,
      turnOverAt,
      unit,
      sendId,
      const _iss.DeepCollectionEquality().hash(issues),
    ]);
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatListRow',
      'chatId': chatId,
      if (name != null) 'name': name,
      'avatarSeed': avatarSeed,
      'cwd': cwd,
      'agentKind': agentKind.toJson(),
      if (agentId != null) 'agentId': agentId,
      if (hadTerminal != null) 'hadTerminal': hadTerminal,
      if (status != null) 'status': status?.toJson(),
      if (stopped != null) 'stopped': stopped?.toJson(),
      if (stoppedAt != null) 'stoppedAt': stoppedAt?.toJson(),
      'pendingApprovals': pendingApprovals.toJson(
        valueToJson: (v) => v.toJson(),
      ),
      if (stopForward != null) 'stopForward': stopForward,
      if (latestMessage != null) 'latestMessage': latestMessage,
      if (latestMessageAt != null) 'latestMessageAt': latestMessageAt?.toJson(),
      if (latestLineAt != null) 'latestLineAt': latestLineAt?.toJson(),
      if (runningCommand != null) 'runningCommand': runningCommand,
      if (runningSince != null) 'runningSince': runningSince?.toJson(),
      if (runningCommandCode != null) 'runningCommandCode': runningCommandCode,
      if (background != null)
        'background': background?.toJson(valueToJson: (v) => v.toJson()),
      if (step != null) 'step': step?.toJson(),
      'createdAt': createdAt.toJson(),
      if (coordinatorChatId != null) 'coordinatorChatId': coordinatorChatId,
      if (memberName != null) 'memberName': memberName,
      if (members != null)
        'members': members?.toJson(valueToJson: (v) => v.toJson()),
      if (contextTokens != null) 'contextTokens': contextTokens,
      if (contextWindow != null) 'contextWindow': contextWindow,
      if (lastTurnEndedAt != null) 'lastTurnEndedAt': lastTurnEndedAt?.toJson(),
      if (cacheWarmUntil != null) 'cacheWarmUntil': cacheWarmUntil?.toJson(),
      if (autoCompact != null) 'autoCompact': autoCompact,
      if (compactsAt != null) 'compactsAt': compactsAt?.toJson(),
      if (projectId != null) 'projectId': projectId,
      if (pausedAt != null) 'pausedAt': pausedAt?.toJson(),
      if (pausing != null) 'pausing': pausing,
      if (compactingSince != null) 'compactingSince': compactingSince?.toJson(),
      if (resuming != null) 'resuming': resuming,
      if (inPauseAll != null) 'inPauseAll': inPauseAll,
      if (asleep != null) 'asleep': asleep,
      if (sessionSince != null) 'sessionSince': sessionSince?.toJson(),
      if (headline != null) 'headline': headline,
      if (headlineAt != null) 'headlineAt': headlineAt?.toJson(),
      if (line != null) 'line': line?.toJson(),
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (answeredAt != null) 'answeredAt': answeredAt?.toJson(),
      if (newsAt != null) 'newsAt': newsAt?.toJson(),
      if (wroteAt != null) 'wroteAt': wroteAt?.toJson(),
      if (role != null) 'role': role,
      if (runsOn != null) 'runsOn': runsOn?.toJson(),
      if (pick != null) 'pick': pick?.toJson(),
      if (takesRole != null) 'takesRole': takesRole?.toJson(),
      if (nextAgent != null) 'nextAgent': nextAgent?.toJson(),
      if (handsOver != null) 'handsOver': handsOver,
      if (newsThread != null) 'newsThread': newsThread?.toJson(),
      if (answeredThreads != null)
        'answeredThreads': answeredThreads?.toJson(
          valueToJson: (v) => v.toJson(),
        ),
      if (comingIn != null) 'comingIn': comingIn?.toJson(),
      if (archivedAt != null) 'archivedAt': archivedAt?.toJson(),
      if (hasArtifacts != null) 'hasArtifacts': hasArtifacts,
      if (hasThreads != null) 'hasThreads': hasThreads,
      if (threadsWaiting != null) 'threadsWaiting': threadsWaiting,
      if (hasRoutines != null) 'hasRoutines': hasRoutines,
      if (interruption != null) 'interruption': interruption?.toJson(),
      if (agentVersion != null) 'agentVersion': agentVersion,
      if (newVersion != null) 'newVersion': newVersion,
      if (moveFailure != null) 'moveFailure': moveFailure,
      if (forYouAt != null) 'forYouAt': forYouAt?.toJson(),
      if (atWork != null) 'atWork': atWork,
      if (turnOpen != null) 'turnOpen': turnOpen,
      if (waitsOnYou != null) 'waitsOnYou': waitsOnYou,
      if (turnSince != null) 'turnSince': turnSince?.toJson(),
      if (startingSince != null) 'startingSince': startingSince?.toJson(),
      if (startLimitSeconds != null) 'startLimitSeconds': startLimitSeconds,
      if (subscription != null) 'subscription': subscription,
      if (subscriptionPick != null) 'subscriptionPick': subscriptionPick,
      if (pinnedAt != null) 'pinnedAt': pinnedAt?.toJson(),
      if (pickStep != null) 'pickStep': pickStep?.toJson(),
      if (turnOverAt != null) 'turnOverAt': turnOverAt?.toJson(),
      if (unit != null) 'unit': unit?.toJson(),
      if (sendId != null) 'sendId': sendId,
      if (issues != null) 'issues': issues?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatListRow',
      'chatId': chatId,
      if (name != null) 'name': name,
      'avatarSeed': avatarSeed,
      'cwd': cwd,
      'agentKind': agentKind.toJson(),
      if (agentId != null) 'agentId': agentId,
      if (hadTerminal != null) 'hadTerminal': hadTerminal,
      if (status != null) 'status': status?.toJsonForProtocol(),
      if (stopped != null) 'stopped': stopped?.toJson(),
      if (stoppedAt != null) 'stoppedAt': stoppedAt?.toJson(),
      'pendingApprovals': pendingApprovals.toJson(
        valueToJson: (v) => v.toJsonForProtocol(),
      ),
      if (stopForward != null) 'stopForward': stopForward,
      if (latestMessage != null) 'latestMessage': latestMessage,
      if (latestMessageAt != null) 'latestMessageAt': latestMessageAt?.toJson(),
      if (latestLineAt != null) 'latestLineAt': latestLineAt?.toJson(),
      if (runningCommand != null) 'runningCommand': runningCommand,
      if (runningSince != null) 'runningSince': runningSince?.toJson(),
      if (runningCommandCode != null) 'runningCommandCode': runningCommandCode,
      if (background != null)
        'background': background?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (step != null) 'step': step?.toJsonForProtocol(),
      'createdAt': createdAt.toJson(),
      if (coordinatorChatId != null) 'coordinatorChatId': coordinatorChatId,
      if (memberName != null) 'memberName': memberName,
      if (members != null)
        'members': members?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (contextTokens != null) 'contextTokens': contextTokens,
      if (contextWindow != null) 'contextWindow': contextWindow,
      if (lastTurnEndedAt != null) 'lastTurnEndedAt': lastTurnEndedAt?.toJson(),
      if (cacheWarmUntil != null) 'cacheWarmUntil': cacheWarmUntil?.toJson(),
      if (autoCompact != null) 'autoCompact': autoCompact,
      if (compactsAt != null) 'compactsAt': compactsAt?.toJson(),
      if (projectId != null) 'projectId': projectId,
      if (pausedAt != null) 'pausedAt': pausedAt?.toJson(),
      if (pausing != null) 'pausing': pausing,
      if (compactingSince != null) 'compactingSince': compactingSince?.toJson(),
      if (resuming != null) 'resuming': resuming,
      if (inPauseAll != null) 'inPauseAll': inPauseAll,
      if (asleep != null) 'asleep': asleep,
      if (sessionSince != null) 'sessionSince': sessionSince?.toJson(),
      if (headline != null) 'headline': headline,
      if (headlineAt != null) 'headlineAt': headlineAt?.toJson(),
      if (line != null) 'line': line?.toJsonForProtocol(),
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (answeredAt != null) 'answeredAt': answeredAt?.toJson(),
      if (newsAt != null) 'newsAt': newsAt?.toJson(),
      if (wroteAt != null) 'wroteAt': wroteAt?.toJson(),
      if (role != null) 'role': role,
      if (runsOn != null) 'runsOn': runsOn?.toJsonForProtocol(),
      if (pick != null) 'pick': pick?.toJsonForProtocol(),
      if (takesRole != null) 'takesRole': takesRole?.toJsonForProtocol(),
      if (nextAgent != null) 'nextAgent': nextAgent?.toJsonForProtocol(),
      if (handsOver != null) 'handsOver': handsOver,
      if (newsThread != null) 'newsThread': newsThread?.toJsonForProtocol(),
      if (answeredThreads != null)
        'answeredThreads': answeredThreads?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (comingIn != null) 'comingIn': comingIn?.toJson(),
      if (archivedAt != null) 'archivedAt': archivedAt?.toJson(),
      if (hasArtifacts != null) 'hasArtifacts': hasArtifacts,
      if (hasThreads != null) 'hasThreads': hasThreads,
      if (threadsWaiting != null) 'threadsWaiting': threadsWaiting,
      if (hasRoutines != null) 'hasRoutines': hasRoutines,
      if (interruption != null)
        'interruption': interruption?.toJsonForProtocol(),
      if (agentVersion != null) 'agentVersion': agentVersion,
      if (newVersion != null) 'newVersion': newVersion,
      if (moveFailure != null) 'moveFailure': moveFailure,
      if (forYouAt != null) 'forYouAt': forYouAt?.toJson(),
      if (atWork != null) 'atWork': atWork,
      if (turnOpen != null) 'turnOpen': turnOpen,
      if (waitsOnYou != null) 'waitsOnYou': waitsOnYou,
      if (turnSince != null) 'turnSince': turnSince?.toJson(),
      if (startingSince != null) 'startingSince': startingSince?.toJson(),
      if (startLimitSeconds != null) 'startLimitSeconds': startLimitSeconds,
      if (subscription != null) 'subscription': subscription,
      if (subscriptionPick != null) 'subscriptionPick': subscriptionPick,
      if (pinnedAt != null) 'pinnedAt': pinnedAt?.toJson(),
      if (pickStep != null) 'pickStep': pickStep?.toJson(),
      if (turnOverAt != null) 'turnOverAt': turnOverAt?.toJson(),
      if (unit != null) 'unit': unit?.toJsonForProtocol(),
      if (sendId != null) 'sendId': sendId,
      if (issues != null) 'issues': issues?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatListRow$status extends _isc.UndefinedSentinel
    implements _ig4x8yqr.AgentStatusView {
  const _UndefinedChatListRow$status();
}

class _UndefinedChatListRow$step extends _isc.UndefinedSentinel
    implements _ig7xoirr.ChatStep {
  const _UndefinedChatListRow$step();
}

class _UndefinedChatListRow$line extends _isc.UndefinedSentinel
    implements _icynvqfu.ChatItem {
  const _UndefinedChatListRow$line();
}

class _UndefinedChatListRow$runsOn extends _isc.UndefinedSentinel
    implements _iqoq7scq.RunsOn {
  const _UndefinedChatListRow$runsOn();
}

class _UndefinedChatListRow$takesRole extends _isc.UndefinedSentinel
    implements _ip9uheh9.TakenRole {
  const _UndefinedChatListRow$takesRole();
}

class _UndefinedChatListRow$nextAgent extends _isc.UndefinedSentinel
    implements _isjar5um.NextAgent {
  const _UndefinedChatListRow$nextAgent();
}

class _UndefinedChatListRow$newsThread extends _isc.UndefinedSentinel
    implements _i9mwe651.ChatThread {
  const _UndefinedChatListRow$newsThread();
}

class _UndefinedChatListRow$interruption extends _isc.UndefinedSentinel
    implements _ihnyul6m.Interruption {
  const _UndefinedChatListRow$interruption();
}

class _UndefinedChatListRow$unit extends _isc.UndefinedSentinel
    implements _i6c9t18e.ChatUnit {
  const _UndefinedChatListRow$unit();
}

class _ChatListRowImpl extends ChatListRow {
  const _ChatListRowImpl({
    required int chatId,
    String? name,
    required String avatarSeed,
    required String cwd,
    required _i36msw6e.AgentKind agentKind,
    String? agentId,
    bool? hadTerminal,
    _ig4x8yqr.AgentStatusView? status,
    _idkavrtn.AgentStop? stopped,
    DateTime? stoppedAt,
    required List<_icl7p5qt.ApprovalRequest> pendingApprovals,
    String? stopForward,
    String? latestMessage,
    DateTime? latestMessageAt,
    DateTime? latestLineAt,
    String? runningCommand,
    DateTime? runningSince,
    bool? runningCommandCode,
    List<_ibmlo1w4.BackgroundRun>? background,
    _ig7xoirr.ChatStep? step,
    required DateTime createdAt,
    int? coordinatorChatId,
    String? memberName,
    List<_i293g6mk.TeamMember>? members,
    int? contextTokens,
    int? contextWindow,
    DateTime? lastTurnEndedAt,
    DateTime? cacheWarmUntil,
    bool? autoCompact,
    DateTime? compactsAt,
    int? projectId,
    DateTime? pausedAt,
    bool? pausing,
    DateTime? compactingSince,
    bool? resuming,
    bool? inPauseAll,
    bool? asleep,
    DateTime? sessionSince,
    String? headline,
    DateTime? headlineAt,
    _icynvqfu.ChatItem? line,
    DateTime? seenAt,
    DateTime? answeredAt,
    DateTime? newsAt,
    DateTime? wroteAt,
    String? role,
    _iqoq7scq.RunsOn? runsOn,
    _iqoq7scq.RunsOn? pick,
    _ip9uheh9.TakenRole? takesRole,
    _isjar5um.NextAgent? nextAgent,
    bool? handsOver,
    _i9mwe651.ChatThread? newsThread,
    List<_iogibpsd.AnsweredThread>? answeredThreads,
    _i9s76aw9.ComingIn? comingIn,
    DateTime? archivedAt,
    bool? hasArtifacts,
    bool? hasThreads,
    int? threadsWaiting,
    bool? hasRoutines,
    _ihnyul6m.Interruption? interruption,
    String? agentVersion,
    String? newVersion,
    String? moveFailure,
    DateTime? forYouAt,
    bool? atWork,
    bool? turnOpen,
    bool? waitsOnYou,
    DateTime? turnSince,
    DateTime? startingSince,
    int? startLimitSeconds,
    String? subscription,
    String? subscriptionPick,
    DateTime? pinnedAt,
    _iv0m2jqd.PickPhase? pickStep,
    DateTime? turnOverAt,
    _i6c9t18e.ChatUnit? unit,
    String? sendId,
    List<int>? issues,
  }) : super._(
         chatId: chatId,
         name: name,
         avatarSeed: avatarSeed,
         cwd: cwd,
         agentKind: agentKind,
         agentId: agentId,
         hadTerminal: hadTerminal,
         status: status,
         stopped: stopped,
         stoppedAt: stoppedAt,
         pendingApprovals: pendingApprovals,
         stopForward: stopForward,
         latestMessage: latestMessage,
         latestMessageAt: latestMessageAt,
         latestLineAt: latestLineAt,
         runningCommand: runningCommand,
         runningSince: runningSince,
         runningCommandCode: runningCommandCode,
         background: background,
         step: step,
         createdAt: createdAt,
         coordinatorChatId: coordinatorChatId,
         memberName: memberName,
         members: members,
         contextTokens: contextTokens,
         contextWindow: contextWindow,
         lastTurnEndedAt: lastTurnEndedAt,
         cacheWarmUntil: cacheWarmUntil,
         autoCompact: autoCompact,
         compactsAt: compactsAt,
         projectId: projectId,
         pausedAt: pausedAt,
         pausing: pausing,
         compactingSince: compactingSince,
         resuming: resuming,
         inPauseAll: inPauseAll,
         asleep: asleep,
         sessionSince: sessionSince,
         headline: headline,
         headlineAt: headlineAt,
         line: line,
         seenAt: seenAt,
         answeredAt: answeredAt,
         newsAt: newsAt,
         wroteAt: wroteAt,
         role: role,
         runsOn: runsOn,
         pick: pick,
         takesRole: takesRole,
         nextAgent: nextAgent,
         handsOver: handsOver,
         newsThread: newsThread,
         answeredThreads: answeredThreads,
         comingIn: comingIn,
         archivedAt: archivedAt,
         hasArtifacts: hasArtifacts,
         hasThreads: hasThreads,
         threadsWaiting: threadsWaiting,
         hasRoutines: hasRoutines,
         interruption: interruption,
         agentVersion: agentVersion,
         newVersion: newVersion,
         moveFailure: moveFailure,
         forYouAt: forYouAt,
         atWork: atWork,
         turnOpen: turnOpen,
         waitsOnYou: waitsOnYou,
         turnSince: turnSince,
         startingSince: startingSince,
         startLimitSeconds: startLimitSeconds,
         subscription: subscription,
         subscriptionPick: subscriptionPick,
         pinnedAt: pinnedAt,
         pickStep: pickStep,
         turnOverAt: turnOverAt,
         unit: unit,
         sendId: sendId,
         issues: issues,
       );

  /// Returns a shallow copy of this [ChatListRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatListRow copyWith({
    int? chatId,
    Object? name = _Undefined,
    String? avatarSeed,
    String? cwd,
    _i36msw6e.AgentKind? agentKind,
    Object? agentId = _Undefined,
    Object? hadTerminal = _Undefined,
    _ig4x8yqr.AgentStatusView? status = const _UndefinedChatListRow$status(),
    Object? stopped = _Undefined,
    DateTime? stoppedAt = const _isc.$UndefinedDateTime(),
    List<_icl7p5qt.ApprovalRequest>? pendingApprovals,
    Object? stopForward = _Undefined,
    Object? latestMessage = _Undefined,
    DateTime? latestMessageAt = const _isc.$UndefinedDateTime(),
    DateTime? latestLineAt = const _isc.$UndefinedDateTime(),
    Object? runningCommand = _Undefined,
    DateTime? runningSince = const _isc.$UndefinedDateTime(),
    Object? runningCommandCode = _Undefined,
    List<_ibmlo1w4.BackgroundRun>? background =
        const _isc.$UndefinedList<_ibmlo1w4.BackgroundRun>(),
    _ig7xoirr.ChatStep? step = const _UndefinedChatListRow$step(),
    DateTime? createdAt,
    Object? coordinatorChatId = _Undefined,
    Object? memberName = _Undefined,
    List<_i293g6mk.TeamMember>? members =
        const _isc.$UndefinedList<_i293g6mk.TeamMember>(),
    Object? contextTokens = _Undefined,
    Object? contextWindow = _Undefined,
    DateTime? lastTurnEndedAt = const _isc.$UndefinedDateTime(),
    DateTime? cacheWarmUntil = const _isc.$UndefinedDateTime(),
    Object? autoCompact = _Undefined,
    DateTime? compactsAt = const _isc.$UndefinedDateTime(),
    Object? projectId = _Undefined,
    DateTime? pausedAt = const _isc.$UndefinedDateTime(),
    Object? pausing = _Undefined,
    DateTime? compactingSince = const _isc.$UndefinedDateTime(),
    Object? resuming = _Undefined,
    Object? inPauseAll = _Undefined,
    Object? asleep = _Undefined,
    DateTime? sessionSince = const _isc.$UndefinedDateTime(),
    Object? headline = _Undefined,
    DateTime? headlineAt = const _isc.$UndefinedDateTime(),
    _icynvqfu.ChatItem? line = const _UndefinedChatListRow$line(),
    DateTime? seenAt = const _isc.$UndefinedDateTime(),
    DateTime? answeredAt = const _isc.$UndefinedDateTime(),
    DateTime? newsAt = const _isc.$UndefinedDateTime(),
    DateTime? wroteAt = const _isc.$UndefinedDateTime(),
    Object? role = _Undefined,
    _iqoq7scq.RunsOn? runsOn = const _UndefinedChatListRow$runsOn(),
    _iqoq7scq.RunsOn? pick = const _UndefinedChatListRow$runsOn(),
    _ip9uheh9.TakenRole? takesRole = const _UndefinedChatListRow$takesRole(),
    _isjar5um.NextAgent? nextAgent = const _UndefinedChatListRow$nextAgent(),
    Object? handsOver = _Undefined,
    _i9mwe651.ChatThread? newsThread = const _UndefinedChatListRow$newsThread(),
    List<_iogibpsd.AnsweredThread>? answeredThreads =
        const _isc.$UndefinedList<_iogibpsd.AnsweredThread>(),
    Object? comingIn = _Undefined,
    DateTime? archivedAt = const _isc.$UndefinedDateTime(),
    Object? hasArtifacts = _Undefined,
    Object? hasThreads = _Undefined,
    Object? threadsWaiting = _Undefined,
    Object? hasRoutines = _Undefined,
    _ihnyul6m.Interruption? interruption =
        const _UndefinedChatListRow$interruption(),
    Object? agentVersion = _Undefined,
    Object? newVersion = _Undefined,
    Object? moveFailure = _Undefined,
    DateTime? forYouAt = const _isc.$UndefinedDateTime(),
    Object? atWork = _Undefined,
    Object? turnOpen = _Undefined,
    Object? waitsOnYou = _Undefined,
    DateTime? turnSince = const _isc.$UndefinedDateTime(),
    DateTime? startingSince = const _isc.$UndefinedDateTime(),
    Object? startLimitSeconds = _Undefined,
    Object? subscription = _Undefined,
    Object? subscriptionPick = _Undefined,
    DateTime? pinnedAt = const _isc.$UndefinedDateTime(),
    Object? pickStep = _Undefined,
    DateTime? turnOverAt = const _isc.$UndefinedDateTime(),
    _i6c9t18e.ChatUnit? unit = const _UndefinedChatListRow$unit(),
    Object? sendId = _Undefined,
    List<int>? issues = const _isc.$UndefinedList<int>(),
  }) {
    return ChatListRow(
      chatId: chatId ?? this.chatId,
      name: name is String? ? name : this.name,
      avatarSeed: avatarSeed ?? this.avatarSeed,
      cwd: cwd ?? this.cwd,
      agentKind: agentKind ?? this.agentKind,
      agentId: agentId is String? ? agentId : this.agentId,
      hadTerminal: hadTerminal is bool? ? hadTerminal : this.hadTerminal,
      status: status is _isc.UndefinedSentinel
          ? this.status?.copyWith()
          : status,
      stopped: stopped is _idkavrtn.AgentStop? ? stopped : this.stopped,
      stoppedAt: stoppedAt is _isc.UndefinedSentinel
          ? this.stoppedAt
          : stoppedAt,
      pendingApprovals:
          pendingApprovals ??
          this.pendingApprovals.map((e0) => e0.copyWith()).toList(),
      stopForward: stopForward is String? ? stopForward : this.stopForward,
      latestMessage: latestMessage is String?
          ? latestMessage
          : this.latestMessage,
      latestMessageAt: latestMessageAt is _isc.UndefinedSentinel
          ? this.latestMessageAt
          : latestMessageAt,
      latestLineAt: latestLineAt is _isc.UndefinedSentinel
          ? this.latestLineAt
          : latestLineAt,
      runningCommand: runningCommand is String?
          ? runningCommand
          : this.runningCommand,
      runningSince: runningSince is _isc.UndefinedSentinel
          ? this.runningSince
          : runningSince,
      runningCommandCode: runningCommandCode is bool?
          ? runningCommandCode
          : this.runningCommandCode,
      background: background is _isc.UndefinedSentinel
          ? this.background?.map((e0) => e0.copyWith()).toList()
          : background,
      step: step is _isc.UndefinedSentinel ? this.step?.copyWith() : step,
      createdAt: createdAt ?? this.createdAt,
      coordinatorChatId: coordinatorChatId is int?
          ? coordinatorChatId
          : this.coordinatorChatId,
      memberName: memberName is String? ? memberName : this.memberName,
      members: members is _isc.UndefinedSentinel
          ? this.members?.map((e0) => e0.copyWith()).toList()
          : members,
      contextTokens: contextTokens is int? ? contextTokens : this.contextTokens,
      contextWindow: contextWindow is int? ? contextWindow : this.contextWindow,
      lastTurnEndedAt: lastTurnEndedAt is _isc.UndefinedSentinel
          ? this.lastTurnEndedAt
          : lastTurnEndedAt,
      cacheWarmUntil: cacheWarmUntil is _isc.UndefinedSentinel
          ? this.cacheWarmUntil
          : cacheWarmUntil,
      autoCompact: autoCompact is bool? ? autoCompact : this.autoCompact,
      compactsAt: compactsAt is _isc.UndefinedSentinel
          ? this.compactsAt
          : compactsAt,
      projectId: projectId is int? ? projectId : this.projectId,
      pausedAt: pausedAt is _isc.UndefinedSentinel ? this.pausedAt : pausedAt,
      pausing: pausing is bool? ? pausing : this.pausing,
      compactingSince: compactingSince is _isc.UndefinedSentinel
          ? this.compactingSince
          : compactingSince,
      resuming: resuming is bool? ? resuming : this.resuming,
      inPauseAll: inPauseAll is bool? ? inPauseAll : this.inPauseAll,
      asleep: asleep is bool? ? asleep : this.asleep,
      sessionSince: sessionSince is _isc.UndefinedSentinel
          ? this.sessionSince
          : sessionSince,
      headline: headline is String? ? headline : this.headline,
      headlineAt: headlineAt is _isc.UndefinedSentinel
          ? this.headlineAt
          : headlineAt,
      line: line is _isc.UndefinedSentinel ? this.line?.copyWith() : line,
      seenAt: seenAt is _isc.UndefinedSentinel ? this.seenAt : seenAt,
      answeredAt: answeredAt is _isc.UndefinedSentinel
          ? this.answeredAt
          : answeredAt,
      newsAt: newsAt is _isc.UndefinedSentinel ? this.newsAt : newsAt,
      wroteAt: wroteAt is _isc.UndefinedSentinel ? this.wroteAt : wroteAt,
      role: role is String? ? role : this.role,
      runsOn: runsOn is _isc.UndefinedSentinel
          ? this.runsOn?.copyWith()
          : runsOn,
      pick: pick is _isc.UndefinedSentinel ? this.pick?.copyWith() : pick,
      takesRole: takesRole is _isc.UndefinedSentinel
          ? this.takesRole?.copyWith()
          : takesRole,
      nextAgent: nextAgent is _isc.UndefinedSentinel
          ? this.nextAgent?.copyWith()
          : nextAgent,
      handsOver: handsOver is bool? ? handsOver : this.handsOver,
      newsThread: newsThread is _isc.UndefinedSentinel
          ? this.newsThread?.copyWith()
          : newsThread,
      answeredThreads: answeredThreads is _isc.UndefinedSentinel
          ? this.answeredThreads?.map((e0) => e0.copyWith()).toList()
          : answeredThreads,
      comingIn: comingIn is _i9s76aw9.ComingIn? ? comingIn : this.comingIn,
      archivedAt: archivedAt is _isc.UndefinedSentinel
          ? this.archivedAt
          : archivedAt,
      hasArtifacts: hasArtifacts is bool? ? hasArtifacts : this.hasArtifacts,
      hasThreads: hasThreads is bool? ? hasThreads : this.hasThreads,
      threadsWaiting: threadsWaiting is int?
          ? threadsWaiting
          : this.threadsWaiting,
      hasRoutines: hasRoutines is bool? ? hasRoutines : this.hasRoutines,
      interruption: interruption is _isc.UndefinedSentinel
          ? this.interruption?.copyWith()
          : interruption,
      agentVersion: agentVersion is String? ? agentVersion : this.agentVersion,
      newVersion: newVersion is String? ? newVersion : this.newVersion,
      moveFailure: moveFailure is String? ? moveFailure : this.moveFailure,
      forYouAt: forYouAt is _isc.UndefinedSentinel ? this.forYouAt : forYouAt,
      atWork: atWork is bool? ? atWork : this.atWork,
      turnOpen: turnOpen is bool? ? turnOpen : this.turnOpen,
      waitsOnYou: waitsOnYou is bool? ? waitsOnYou : this.waitsOnYou,
      turnSince: turnSince is _isc.UndefinedSentinel
          ? this.turnSince
          : turnSince,
      startingSince: startingSince is _isc.UndefinedSentinel
          ? this.startingSince
          : startingSince,
      startLimitSeconds: startLimitSeconds is int?
          ? startLimitSeconds
          : this.startLimitSeconds,
      subscription: subscription is String? ? subscription : this.subscription,
      subscriptionPick: subscriptionPick is String?
          ? subscriptionPick
          : this.subscriptionPick,
      pinnedAt: pinnedAt is _isc.UndefinedSentinel ? this.pinnedAt : pinnedAt,
      pickStep: pickStep is _iv0m2jqd.PickPhase? ? pickStep : this.pickStep,
      turnOverAt: turnOverAt is _isc.UndefinedSentinel
          ? this.turnOverAt
          : turnOverAt,
      unit: unit is _isc.UndefinedSentinel ? this.unit?.copyWith() : unit,
      sendId: sendId is String? ? sendId : this.sendId,
      issues: issues is _isc.UndefinedSentinel
          ? this.issues?.map((e0) => e0).toList()
          : issues,
    );
  }
}
