import 'dart:collection' show UnmodifiableSetView;
import 'dart:typed_data';
import 'dart:ui' show Color, Size;

import 'package:clock/clock.dart' show clock;
import 'package:flutter/foundation.dart' show TargetPlatform;

import 'package:ruddr_client/cli_answer.dart' show cliRefusalOf, worktreePathOf;
import 'package:ruddr_client/refusal_words.dart' show sentenceOf;
import 'package:ruddr_client/resume_minute.dart';
import 'package:ruddr_client/review_moves.dart' show reviewMoveIn;
import 'package:ruddr_client/ruddr_client.dart' as wire;

import '../model/background_opened.dart';
import '../model/background_run.dart';
import '../model/account.dart';
import '../model/agents.dart';
import '../model/awake.dart';
import '../model/answered_thread.dart';
import '../model/box_draft.dart';
import '../model/call.dart';
import '../model/change.dart';
import '../model/check_log.dart';
import '../model/chat.dart';
import '../model/chat_find.dart';
import '../model/chat_map.dart';
import '../model/chat_model.dart';
import '../model/chat_on.dart';
import '../model/chat_thread.dart';
import '../model/decision.dart';
import '../model/files.dart';
import '../model/found.dart';
import '../model/goals.dart';
import '../model/highlight.dart';
import '../model/issues.dart';
import '../model/live_terminal.dart';
import '../model/machine.dart';
import '../model/named_file.dart';
import '../model/note_parts.dart';
import '../model/page.dart';
import '../model/pause_all.dart';
import '../model/phone_pairing.dart';
import '../model/project.dart';
import '../model/pull_request.dart';
import '../model/pull_standing.dart';
import '../model/quoted_words.dart';
import '../model/review.dart';
import '../model/review_arrival.dart';
import '../model/review_tests.dart';
import '../model/routine.dart';
import '../model/role.dart';
import '../model/scroll_stretch.dart';
import '../model/shortcuts.dart';
import '../model/star.dart';
import '../model/state.dart';
import '../model/thread.dart';
import '../model/unposted.dart';
import '../model/work.dart';
import '../shell/system_hours.dart';
import '../shell/time.dart' show inYourDay, tryLabel;

import 'backend.dart' show CheckTold, Refused;

/// The app's own types from the server's envelopes (SPEC §12.1): the window
/// switches over its sealed types, and a kind the server adds later maps to
/// nothing, or to its nearest.

/// [row] as a chat in the rail, with [screen], what its agent's screen showed
/// when its chat's stream last sent it, in [project], the one its row names
/// as the server last listed it: its folder's name and teal while that is
/// unknown. Its agent does what [agents] describes it doing (A147), as an
/// Allow? hook, and with none described, nothing an agent may lack.
Chat chatOf(
  wire.ChatListRow row, {
  String? screen,
  Project? project,
  Agents agents = Agents.none,
}) {
  final agent = agents.of(kindOf(row.agentKind));
  final approvals = [
    for (final request in row.pendingApprovals)
      approvalOf(request, screen: screen),
  ];
  final status = row.status;
  // Its agent's own dialog, and a block no Allow? answers, as a permission
  // of an agent with no Allow? hook, stop the agent until you answer it on
  // its screen.
  final dialog = approvals.any(
    (approval) => approval.kind == ApprovalKind.dialog,
  );
  final blocked = switch (status) {
    wire.AgentStatusView(state: wire.AgentState.blocked, :final blockKind) =>
      blockKind != 'permission' || !agent.can.contains(AgentCan.allowHook),
    _ => false,
  };
  final interruption = interruptionOf(row.interruption);
  // At rest with no process (S783): never from a server before it.
  final asleep = row.asleep ?? false;
  // A usage limit that holds it, in a wait or a move, owns hc's block: its
  // question is the limit's, which Ruddr answers, never a dialog of the
  // agent's (S219; subscriptions.md, *The switch, at the limit*). So does a
  // model its plan leaves out (S506, A348): its screen is the plan's, which
  // its interruption words, and which waits for your pick of another model.
  final ownsBlock = switch (interruption?.cause) {
    InterruptionCause.usageLimit || InterruptionCause.notInPlan => true,
    _ => false,
  };
  // The line its row names at rest, as the server decides it (S380), as
  // its thread has it; none from a server before it.
  final line = switch (row.line) {
    final item? => itemOf(item),
    null => null,
  };
  final stop = switch (row.stopped) {
    final stopped? => agentStopOf(stopped),
    null when dialog || (blocked && !ownsBlock) => AgentStop.ownDialog,
    // Past its 6 hours, its interruption waits for your Resume, as a stop
    // does (S146), and a model its plan leaves out at once, for your pick
    // of another (S506, A348): paused too, as a row keeps one only from a
    // restart's pause, which Ruddr gives up on as on any other (startup.md,
    // *The agents after a restart*; S233).
    null when (interruption?.waitsForYou ?? false) && row.archivedAt == null =>
      AgentStop.interrupted,
    null => null,
  };
  return Chat(
    id: ChatId(row.chatId),
    name: chatNameOf(member: row.memberName, title: row.name),
    titled: row.memberName != null || row.name != null,
    // A row with no project is a chat in no project, which names none, in
    // its greys (S353; agents.md, *Chats with no project*); one in a
    // project the server hasn't listed yet is named after its folder, in
    // teal, until it does.
    project: switch ((row.projectId, project)) {
      (null, _) => '',
      (_, final project?) => project.name,
      (_?, null) => projectOf(row.cwd),
    },
    projectId: switch (row.projectId) {
      final id? => ProjectId(id),
      null => null,
    },
    palette: switch ((row.projectId, project)) {
      (null, _) => ProjectPalette.noProject,
      (_, final project?) => project.palette,
      (_?, null) => ProjectPalette.teal,
    },
    folder: row.cwd,
    seed: row.avatarSeed,
    sendId: row.sendId,
    kind: kindOf(row.agentKind),
    agentId: row.agentId,
    // Whether its chat had a terminal, as the server keeps it (S32), so that
    // a member gone before it wrote anything reads ended on any device.
    hadTerminal: row.hadTerminal ?? false,
    // Blocked never counts as working: its avatar rests until you answer.
    state: switch (status?.state) {
      _ when stop != null => AgentState.stopped,
      wire.AgentState.working => AgentState.working,
      _ => AgentState.idle,
    },
    stop: stop,
    stoppedAt: stop == null ? null : row.stoppedAt,
    word: status?.word,
    status: status?.message,
    since: status?.since,
    step: liveStepOf(row.step),
    approvals: approvals,
    attention: stop == null ? null : screen,
    // A member's stop reaches Needs you once it carries a forward: its
    // coordinator's note, or the server's reason (shell.md, *Needs you is
    // what blocks*).
    stopForward: row.stopForward,
    // Its line's words, where they are words; else, as a server before
    // S380 tells it, the newer of the last bubble and the chat's headline
    // (quiet.md, The row shows the headline).
    latest: switch ((line, row.headline, row.headlineAt, row.latestMessageAt)) {
      (final YourMessage yours, _, _, _) => yours.lineText,
      (AgentMessage(:final text), _, _, _) => text,
      (StateChange(block: 'now', line: final text?), _, _, _) => text,
      (_, final headline?, final at?, final message?)
          when at.isAfter(message) =>
        headline,
      (_, final headline?, _?, null) => headline,
      _ => row.latestMessage,
    },
    // When that came, which a thread's news must pass to hold the row's
    // line (L187): its line's.
    latestWrittenAt: switch ((
      line,
      row.headline,
      row.headlineAt,
      row.latestMessageAt,
    )) {
      (final line?, _, _, _) => line.at,
      (_, _?, final at?, final message?) when at.isAfter(message) => at,
      (_, _?, final at?, null) => at,
      (_, _, _, final message) => message,
    },
    line: line,
    latestAt: row.latestLineAt ?? row.latestMessageAt ?? row.createdAt,
    running: row.runningCommand != null,
    command: row.runningCommand,
    commandSince: row.runningSince,
    // A server before S426 marks none: its line reads it as before.
    commandCode: row.runningCommandCode,
    // All that runs beside its turn (S975): null from a server before it,
    // which tells the newest command alone.
    background: switch (row.background) {
      final runs? => BackgroundRuns(
        List.unmodifiable([for (final run in runs) ?backgroundRunOf(run)]),
      ),
      null => null,
    },
    coordinator: switch (row.coordinatorChatId) {
      final chat? => ChatId(chat),
      null => null,
    },
    memberName: row.memberName,
    members: [
      for (final member in row.members ?? const <wire.TeamMember>[])
        Member(chat: ChatId(member.chatId), name: member.name),
    ],
    // The issues Start gave it, which its head names (S579); a server
    // before S579 sends none.
    issues: List.unmodifiable(row.issues ?? const <int>[]),
    // Its tokens, with their window when there is one: Claude's settings
    // may set none for its model (SPEC §22).
    context: switch (row.contextTokens) {
      final tokens? => AgentContext(tokens: tokens, window: row.contextWindow),
      null => null,
    },
    turnEndedAt: row.lastTurnEndedAt,
    cacheWarmUntil: row.cacheWarmUntil,
    // The server's default, its agent's (SPEC §22; L238): on for Claude,
    // off for Codex.
    autoCompact: row.autoCompact ?? agent.compactsWhenIdle,
    // When the idle rule compacts it, as the server times it: the app keeps
    // no copy of the rule.
    compactsAt: row.compactsAt,
    // Its pause, from the request until it paused, and since, and its
    // resume, from its mark until a terminal joins (SPEC §21). One at rest
    // with no process is no paused one: its row says when it paused for an
    // app from before S783 alone.
    pausedAt: asleep ? null : row.pausedAt,
    asleep: asleep,
    pausing: row.pausing ?? false,
    // A compaction the server typed, from when it went in until it's done,
    // which with pausing tells a pause's steps apart (S50).
    compactingSince: row.compactingSince,
    resuming: row.resuming ?? false,
    // Pause all's hold, and when the session began, for its bar and its
    // sheet (S95).
    inPauseAll: row.inPauseAll ?? false,
    sessionSince: row.sessionSince,
    // A session brought in reads as yours up to when it came in (quiet.md).
    createdAt: row.createdAt,
    // When you last saw it on any device, and when its agent last answered
    // a message of yours, for the list's dot (S82; round 2, rlist 4 and 5).
    seenAt: row.seenAt,
    answeredAt: row.answeredAt,
    // When it last had something for you, which orders the list (S89), and
    // its machine's newest event for you, which the dot reads, and whether
    // its machine stands at work (S211; chat-list/p1 A, p2 A): both null
    // from a server before it, where the dot and hc's word stand as before.
    newsAt: row.newsAt,
    forYouAt: row.forYouAt,
    machineAtWork: row.atWork,
    // Whether its turn is open, as its machine tells it, a pause's too
    // (S379): null from a server before it, where at work or pausing
    // stands for it.
    machineTurnOpen: row.turnOpen,
    // Whether its turn waits on you, as its machine tells it (L603): null
    // from a server before it, where its Allow?s alone say so.
    machineWaitsOnYou: row.waitsOnYou,
    // When its agent went to work on its open turn, as its machine tells
    // it (S404): its live line's count; null from a server before it.
    turnSince: row.turnSince,
    // When its newest turn was over, however it ended (A480): from a server
    // before it, its last turn's own end alone.
    turnOverAt: row.turnOverAt ?? row.lastTurnEndedAt,
    // The unit it has in hand, a member's, and its headline, for its row in
    // its project's Overview (A480): no unit from a server before it.
    unit: switch (row.unit) {
      final unit? => ChatUnit(unit.name, unit.title, reviews: unit.reviews),
      null => null,
    },
    headline: row.headline,
    // Since when it starts, and how long a start that tells nothing is
    // given, for its stop's words (S677): null from a server before it.
    startingSince: row.startingSince,
    startLimit: switch (row.startLimitSeconds) {
      final seconds? => Duration(seconds: seconds),
      null => null,
    },
    // When your last message in it went in, which keeps it in Focus for a
    // while (S292; A217): null from a server before it.
    wroteAt: row.wroteAt,
    // Its role, what its session runs on and what you picked that waits,
    // for its avatar's tip, its card and its ring (S85; picker.md).
    role: row.role,
    runsOn: runsOnOf(row.runsOn),
    pick: runsOnOf(row.pick),
    // The role you gave it that waits for its next launch (L215).
    takesRole: switch (row.takesRole) {
      final taken? => TakenRole(taken.role),
      null => null,
    },
    // Another agent picked to take it over with your next message (S650,
    // S656; A458), all of it as the server filled it in.
    nextAgent: nextAgentOf(row.nextAgent),
    // Whether it moves to another one now, its message come (A525).
    handsOver: row.handsOver ?? false,
    // Where it stands as it applies (S237): compacting, then switching.
    pickStep: switch (row.pickStep) {
      wire.PickPhase.compacting => PickStep.compacting,
      wire.PickPhase.switching => PickStep.switching,
      wire.PickPhase.unknown || null => null,
    },
    // Archived, at the list's foot until Reopen (S101).
    archivedAt: row.archivedAt,
    // Whether its record holds an artifact, for its Pages door with no
    // page (S113): not until the server has read it.
    hasArtifacts: row.hasArtifacts ?? false,
    // Whether it has threads and how many wait on you, for its Threads
    // door until its model brings them (S377): none from a server before.
    hasThreads: row.hasThreads ?? false,
    hasRoutines: row.hasRoutines ?? false,
    threadsWaiting: row.threadsWaiting ?? 0,
    // Brought in, how its session is coming until its agent is in (S100).
    comingIn: comingInOf(row.comingIn),
    // Its turn that ended short, which Ruddr resumes (S146).
    interruption: interruption,
    // Which Claude Code or Codex its agent runs, and the newer one it
    // moves onto at its next rest (S147).
    agentVersion: switch ((row.agentVersion, row.newVersion)) {
      (null, null) => null,
      (final runs, final newer) => AgentVersion(
        runs: runs,
        newer: newer,
        moveFailure: row.moveFailure,
      ),
    },
    // The thread its line names while its agent's message there is one
    // you haven't read (S94; threads.md, *The list's dot*).
    newsThread: switch (row.newsThread) {
      final thread? => chatThreadOf(thread),
      null => null,
    },
    // The threads where its agent answered you, the newest first, which
    // its line names until you read it (S356).
    answeredThreads: answeredThreadsOf(row.answeredThreads),
    // The subscription its process runs on, the one picked for it to move
    // to at its next rest, and its pin, for its card (S221;
    // subscriptions.md, *Pin a subscription*).
    subscription: row.subscription,
    subscriptionPick: row.subscriptionPick,
    pinnedAt: row.pinnedAt,
  );
}

/// [stop], as a row or a stop's line tells it: one this app doesn't know
/// reads as an error.
AgentStop agentStopOf(wire.AgentStop stop) => switch (stop) {
  wire.AgentStop.exited => AgentStop.exited,
  wire.AgentStop.noStatus => AgentStop.noStatus,
  wire.AgentStop.ownDialog => AgentStop.ownDialog,
  wire.AgentStop.error || wire.AgentStop.unknown => AgentStop.error,
};

/// [cause], an interruption's or a lost connection's line's: one this app
/// doesn't know reads as [InterruptionCause.other].
InterruptionCause interruptionCauseOf(wire.InterruptionCause? cause) =>
    switch (cause) {
      wire.InterruptionCause.connection => InterruptionCause.connection,
      wire.InterruptionCause.capacity => InterruptionCause.capacity,
      wire.InterruptionCause.usageLimit => InterruptionCause.usageLimit,
      wire.InterruptionCause.login => InterruptionCause.login,
      wire.InterruptionCause.restart => InterruptionCause.restart,
      wire.InterruptionCause.notInPlan => InterruptionCause.notInPlan,
      wire.InterruptionCause.unknown || null => InterruptionCause.other,
    };

/// [interruption], a row's (S146; agents.md, *Auto resume*), as the window
/// holds it: a cause this app doesn't know reads as [InterruptionCause.other].
Interruption? interruptionOf(wire.Interruption? interruption) =>
    switch (interruption) {
      final interruption? => Interruption(
        cause: interruptionCauseOf(interruption.cause),
        // The time its server's computer slept isn't time it was tried
        // (S866).
        since: interruption.since?.add(
          Duration(milliseconds: interruption.asleepMs ?? 0),
        ),
        attempt: interruption.attempt ?? 0,
        nextTryAt: interruption.nextTryAt,
        resetsAt: interruption.resetsAt,
        waitsForYouSince: interruption.waitsForYouSince,
        switchingTo: interruption.switchingTo,
        answeredAt: interruption.answeredAt,
        // What a usage limit that holds it waits for, and when it goes on
        // (S219), and the window it waits for (S221): a wait this app
        // doesn't know reads as none.
        window: limitWindowOf(interruption.window, model: interruption.model),
        waitsFor: limitWaitOf(interruption.waitsFor),
        waitsOn: interruption.waitsOn,
        waitsWindow: limitWindowOf(
          interruption.waitsWindow,
          model: interruption.model,
        ),
        model: interruption.model,
        // As the server says it (S855). One from before it says none, and
        // the minute is told from the times its lines were (L619).
        resumesAt:
            interruption.resumesAt ??
            resumeMinute(
              until: interruption.goesOnAt ?? interruption.resetsAt,
              nextTryAt: interruption.nextTryAt,
              answeredAt: interruption.answeredAt,
              moves: interruption.waitsFor == wire.LimitWait.moveAt,
            ),
      ),
      null => null,
    };

/// A limit's [window], as its wait and its lines name it (S219, S221): its
/// 5 hours, its week, or a model's own week with [model], the model's name
/// its lines name it by (S502); null for one this app doesn't know, or
/// none, and for a model's own week whose model isn't named, as a server
/// before S502 tells it, so its wait and its lines read as they did then.
UsageWindowKind? limitWindowOf(
  wire.UsageWindowKind? window, {
  required String? model,
}) => switch ((window, model)) {
  (wire.UsageWindowKind.fiveHours, _) => UsageWindowKind.fiveHours,
  (wire.UsageWindowKind.week, _) => UsageWindowKind.week,
  (wire.UsageWindowKind.model, _?) => UsageWindowKind.model,
  _ => null,
};

/// What a usage limit's hold waits for (S219, S221); null for one this app
/// doesn't know, or none.
LimitWait? limitWaitOf(wire.LimitWait? wait) => switch (wait) {
  wire.LimitWait.itsReset => LimitWait.itsReset,
  wire.LimitWait.moveAt => LimitWait.moveAt,
  wire.LimitWait.room => LimitWait.room,
  wire.LimitWait.unknown || null => null,
};

/// What a call did, as its agent's adapter gives it (S424; tool-icons/p1
/// A); null for a kind this app doesn't know, or none, which its line draws
/// as Other.
ToolKind? toolKindOf(wire.ToolKind? kind) => switch (kind) {
  wire.ToolKind.run => ToolKind.run,
  wire.ToolKind.read => ToolKind.read,
  wire.ToolKind.edit => ToolKind.edit,
  wire.ToolKind.search => ToolKind.search,
  wire.ToolKind.web => ToolKind.web,
  wire.ToolKind.agent => ToolKind.agent,
  wire.ToolKind.plan => ToolKind.plan,
  wire.ToolKind.skill => ToolKind.skill,
  wire.ToolKind.other => ToolKind.other,
  wire.ToolKind.unknown || null => null,
};

/// [threads], where a chat's agent answered words of yours and you haven't
/// read its answer (S356), as the window holds them, the newest answer
/// first: a kind this app doesn't know is left out, and so is one with no
/// row of the kind it names.
List<AnsweredThread> answeredThreadsOf(List<wire.AnsweredThread>? threads) =>
    List.unmodifiable([
      for (final thread in threads ?? const <wire.AnsweredThread>[])
        if (switch (thread) {
              wire.AnsweredThread(
                kind: wire.AnsweredThreadKind.review,
                pageId: final page?,
              ) =>
                (AnsweredKind.review, PageId(page), null),
              wire.AnsweredThread(
                kind: wire.AnsweredThreadKind.page,
                pageId: final page?,
              ) =>
                (AnsweredKind.page, PageId(page), null),
              wire.AnsweredThread(
                kind: wire.AnsweredThreadKind.decision,
                decisionId: final decision?,
              ) =>
                (AnsweredKind.decision, null, DecisionId(decision)),
              _ => null,
            }
            case (final kind, final page, final decision))
          AnsweredThread(
            kind: kind,
            title: thread.title,
            at: thread.at,
            note: thread.note,
            page: page,
            decision: decision,
          ),
    ]);

/// [thread] as the window holds a chat's thread (S94): where it stands, as
/// the server reads it from its row each time it sends it.
ChatThread chatThreadOf(wire.ChatThread thread) => ChatThread(
  id: ChatThreadId(thread.id ?? 0),
  chat: ChatId(thread.chatId),
  number: thread.number,
  topic: thread.topic,
  openedAt: thread.openedAt,
  fromItem: thread.fromItem,
  fromAt: thread.fromAt,
  words: quotedOf(thread.words),
  byAgent: thread.byAgent,
  replies: thread.replies,
  lastAt: thread.lastAt,
  lastByAgent: thread.lastByAgent,
  yoursIn: thread.yoursIn,
  agentAt: thread.agentAt,
  readAt: thread.readAt,
  resolvedAt: thread.resolvedAt,
  resolvedByAgent: thread.resolvedByAgent,
  waitsOnYou: thread.waitsOnYou ?? false,
  unread: thread.unread ?? false,
  // A note of Files' on a worktree's file's lines (S132).
  lines: switch (thread) {
    wire.ChatThread(
      :final folder?,
      :final path?,
      firstLine: final first?,
      lastLine: final last?,
    ) =>
      (folder: folder, path: path, first: first, last: last),
    _ => null,
  },
  sendId: thread.sendId,
  resolveSendId: thread.resolveSendId,
);

/// [words], the words a note or a thread is on, as the app has them; null
/// for none (S409).
QuotedWords? quotedOf(wire.QuotedWords? words) => switch (words) {
  wire.QuotedWords(:final text, :final start) => QuotedWords(
    text: text,
    start: start,
  ),
  null => null,
};

/// [words] as the server takes them; null for none (S409).
wire.QuotedWords? wireQuotedOf(QuotedWords? words) => switch (words) {
  QuotedWords(:final text, :final start) => wire.QuotedWords(
    text: text,
    start: start,
  ),
  null => null,
};

/// [next], another agent picked to take a chat over with its next message,
/// as its row tells it (S650, S656; A458): its model, effort, role and
/// subscription as the server filled them in; null for none, as from a
/// server before S650.
NextAgent? nextAgentOf(wire.NextAgent? next) => switch (next) {
  final next? => NextAgent(
    kindOf(next.agentKind),
    runsOn: switch (next) {
      wire.NextAgent(:final runsOn?) => runsOnOf(runsOn),
      wire.NextAgent(model: null, effort: null) => null,
      wire.NextAgent(:final model, :final effort, :final modelId) => StartsOn(
        model: model,
        effort: effort,
        id: modelId,
      ),
    },
    role: next.role,
    subscription: next.subscription,
  ),
  null => null,
};

/// [next], as the server takes it (agents.pickAgent; S650, S656): what it
/// runs on by the model's id its tab showed, where the lists tell one
/// (L428), else by its name, as a pick names it; one of its model and its
/// effort named alone, by itself (A526).
wire.NextAgent wireNextAgentOf(NextAgent next) {
  final model = next.runsOn?.id ?? next.runsOn?.model;
  final effort = next.runsOn?.effort;
  final both = model != null && effort != null;
  return wire.NextAgent(
    agentKind: wireKindOf(next.kind),
    runsOn: both ? wire.RunsOn(model: model, effort: effort) : null,
    model: both ? null : model,
    effort: both ? null : effort,
    role: next.role,
    subscription: next.subscription,
  );
}

/// [runsOn], a model by its name and an effort, and the model's id from
/// a server since L428, as the app has it; null for none (S85).
RunsOn? runsOnOf(wire.RunsOn? runsOn) => switch (runsOn) {
  wire.RunsOn(:final model, :final effort, :final id) => RunsOn(
    model,
    effort,
    id: id,
  ),
  null => null,
};

/// [models], an agent's models and efforts as the server's settings list
/// them (S85's agents.models), every model the agent lists with its own
/// efforts (L274), and its own default, which a new chat in no role, or on
/// another agent than its role's, starts on (S98; picker.md, *A new
/// chat*). The server can name that default's model before it knows its
/// effort.
AgentModels agentModelsOf(wire.AgentModels models) => AgentModels(
  agent: kindOf(models.agent),
  models: List.unmodifiable(models.models),
  efforts: List.unmodifiable(models.efforts),
  ids: switch (models.ids) {
    final ids? => List.unmodifiable(ids),
    null => null,
  },
  listed: switch (models.listed) {
    final listed? => List.unmodifiable([
      for (final model in listed)
        ListedModel(model.name, List.unmodifiable(model.efforts), id: model.id),
    ]),
    null => null,
  },
  own:
      runsOnOf(models.own) ??
      switch ((models.ownModel, models.ownModelId)) {
        (null, null) => null,
        (final model, final id) => StartsOn(model: model, id: id),
      },
);

/// [request] as an Allow? of its chat; Claude's own dialog shows [screen]. A
/// member's reaches Needs you once it carries a forward.
Approval approvalOf(wire.ApprovalRequest request, {String? screen}) {
  final kind = switch (request.kind) {
    wire.ApprovalKind.dialog => ApprovalKind.dialog,
    wire.ApprovalKind.hook || wire.ApprovalKind.unknown => ApprovalKind.hook,
  };
  return Approval(
    id: request.id,
    summary: request.summary,
    requestedAt: request.requestedAt,
    kind: kind,
    tool: request.tool,
    screen: kind == ApprovalKind.dialog ? screen : null,
    forward: request.forward,
  );
}

/// [view] as the Projects view lists it: in its colour's five shades, or
/// its named palette while it has none (S106), with its rename while one
/// runs (S129), when you archived it, and whether its folder is gone (S837).
Project projectOfView(wire.ProjectView view) => Project(
  id: ProjectId(view.id),
  name: view.name,
  folder: view.folder,
  palette: switch (colourOfHex(view.color)) {
    final colour? => ProjectPalette.of(colour),
    null => paletteOf(view.palette),
  },
  notes: view.notes,
  // Its repository on GitHub, for Post as an issue (S150), and your fork
  // beside its source, the door in its PRs' head (S673).
  gitHub: view.gitHub,
  gitHubFork: switch (view.gitHubFork) {
    final fork? => GitHubFork(
      source: fork.source,
      fork: fork.fork,
      ghDefault: fork.ghDefault,
    ),
    null => null,
  },
  // Whether it's a repository, Files and Work reading it so (S212).
  repository: view.repository,
  // When a note last moved in or out, which its Notes read again on (S501).
  notesMovedAt: view.notesMovedAt,
  // When you archived it, and its folder once it's gone (S837): neither from
  // a server before it.
  archivedAt: view.archivedAt,
  gone: switch (view.gone) {
    final gone? => FolderGone(
      foundAt: gone.foundAt,
      leavesLink: gone.leavesLink,
    ),
    null => null,
  },
  renaming: switch (view.renaming) {
    final renaming? => ProjectRenaming(
      name: renaming.name,
      waiting: renaming.waiting,
      // What it waits for (L199): none from a server before it, or for a
      // kind this build doesn't know.
      waitsFor: switch (renaming.waitsFor) {
        wire.FolderWorkView(kind: wire.FolderWorkKind.land, :final units) =>
          FolderWork(FolderWorkKind.land, units),
        wire.FolderWorkView(kind: wire.FolderWorkKind.review, :final units) =>
          FolderWork(FolderWorkKind.review, units),
        _ => null,
      },
    ),
    null => null,
  },
);

/// The colour [hex] writes, `#rrggbb` in either case; null for none, or
/// one that isn't that.
Color? colourOfHex(String? hex) {
  if (hex == null || !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(hex)) return null;
  return Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));
}

/// [colour] as a project keeps it, `#rrggbb` in lower case.
String hexOfColour(Color colour) =>
    '#${(colour.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// [folder] as New project offers it.
ProjectFolder projectFolderOf(wire.ProjectFolder folder) =>
    ProjectFolder(name: folder.name, folder: folder.folder);

/// The colours [palette] names; one the app doesn't know yet is teal, as
/// kestrel's and any project's the page doesn't name.
ProjectPalette paletteOf(wire.ProjectPalette palette) => switch (palette) {
  wire.ProjectPalette.warm => ProjectPalette.warm,
  wire.ProjectPalette.green => ProjectPalette.green,
  wire.ProjectPalette.purple => ProjectPalette.purple,
  wire.ProjectPalette.blue => ProjectPalette.blue,
  wire.ProjectPalette.teal ||
  wire.ProjectPalette.unknown => ProjectPalette.teal,
};

/// [view] as a note of its project, with the images it names by their ids
/// (L114), each which of its pictures it is, which a server from before A608
/// doesn't say ([NoteParts.placed]). Nor does it say the note's revision, which
/// is then its last save's time.
Note noteOfView(wire.NoteView view) => Note(
  id: view.id,
  project: ProjectId(view.projectId),
  title: view.title,
  text: view.text,
  images: [
    for (final (index, id) in (view.images ?? const <String>[]).indexed)
      NoteImage.kept(id, placement: view.placements?.elementAtOrNull(index)),
  ],
  chips: messageChipsOf(view.chips),
  updatedAt: view.updatedAt,
  rev: view.rev ?? view.updatedAt?.millisecondsSinceEpoch ?? 0,
  // The chat that flagged it, and the unit it came from (S150).
  by: switch (view.by) {
    final by? => NoteBy(ChatId(by.chatId), unit: by.unit),
    null => null,
  },
  titleWrite: _draftWriteOf(view.titleWrite),
  wordsWrite: _draftWriteOf(view.wordsWrite),
);

/// [note] as the server saves it: its time is the server's. Each image it
/// keeps by its id, and an empty one for each new one, whose bytes go with
/// it ([addedImagesOf]). Its picks go even when it has none: the server
/// takes a save that names none for one from an app that knows of no picks,
/// and keeps those the note had (S757).
wire.NoteView viewOfNote(Note note) => wire.NoteView(
  id: note.id,
  projectId: note.project.value,
  title: note.title,
  text: note.text,
  images: note.images.isEmpty
      ? null
      : [for (final image in note.images) image.id ?? ''],
  chips: wireChipsOf(note.chips) ?? const [],
);

/// The images [note] carries that the server doesn't keep yet, in order,
/// which go with its save (L114).
List<YourImage> addedImagesOf(Note note) => [
  for (final image in note.images)
    if (image.id == null) image.image!,
];

/// [row] as the app lists the decision it points at, or null for one it
/// can't: a row with no id, or in a state or of a kind the app doesn't know
/// yet, as one the server adds later. A server before S46 gives no
/// question, recommendation or times beyond its opening, and leaves what it
/// was settled on and its commits unknown.
Decision? decisionOf(wire.Decision row) {
  final id = row.id;
  final state = switch (row.state) {
    wire.DecisionState.waiting => DecisionState.waiting,
    wire.DecisionState.notBlocking => DecisionState.notBlocking,
    wire.DecisionState.settled => DecisionState.settled,
    wire.DecisionState.built => DecisionState.built,
    wire.DecisionState.withdrawn => DecisionState.withdrawn,
    _ => null,
  };
  final kind = switch (row.kind) {
    wire.DecisionKind.one => DecisionKind.one,
    wire.DecisionKind.several => DecisionKind.several,
    wire.DecisionKind.check => DecisionKind.check,
    _ => null,
  };
  if (id == null || state == null || kind == null) return null;
  return Decision(
    id: DecisionId(id),
    project: ProjectId(row.projectId),
    topic: row.topic,
    code: row.code,
    chat: ChatId(row.chatId),
    state: state,
    kind: kind,
    latestVersion: row.latestVersion,
    goesOnWith: row.goesOnWith,
    openedAt: row.openedAt,
    replyUnseen: row.replyUnseen,
    seenVersion: row.seenVersion,
    question: _inYourDay(row.question ?? '', row.day),
    recommended: _titledOf(row.recommended ?? const []),
    goesOnTitle: row.goesOnTitle,
    chosen: switch (row.chosen) {
      final chosen? => _titledOf(chosen),
      null => null,
    },
    commits: row.commits,
    settledAt: row.settledAt,
    linkedAt: row.linkedAt,
    withdrawnAt: row.withdrawnAt,
    withdrawnReason: row.withdrawnReason,
    pageAt: row.pageAt,
    pageOn: row.pageOn,
    fromNote: row.fromNote,
    waitsOn: switch (row.waitsOn) {
      wire.DecisionWaitsOn.you => WaitsOn.you,
      wire.DecisionWaitsOn.agent => WaitsOn.agent,
      wire.DecisionWaitsOn.unknown || null => null,
    },
    waitsSince: row.waitsSince,
    answered: switch (row.answered) {
      final answered? => _titledOf(answered),
      null => null,
    },
    // Done for a check that names none, as one opened before S86, or a
    // word the app doesn't know yet.
    checkAnswer: switch (row.checkAnswer) {
      wire.CheckAnswer.approve => CheckAnswer.approve,
      wire.CheckAnswer.done ||
      wire.CheckAnswer.unknown ||
      null => CheckAnswer.done,
    },
    sentUpTo: row.sentUpTo,
    watchedUpTo: row.watchedUpTo,
  );
}

/// [text], a decision's, with the [day] it names by this device's clock
/// ([inYourDay]); as it is where it names none, or from a server that
/// doesn't say so.
String _inYourDay(String text, wire.SaidDay? day) => switch (day) {
  final day? => inYourDay(text, said: day.said, at: day.at),
  null => text,
};

/// [options], each by its id and title, in their order.
List<TitledOption> _titledOf(List<wire.TitledOption> options) =>
    List.unmodifiable([
      for (final option in options) TitledOption(option.id, option.title),
    ]);

/// [match] as Find shows it: the decision it found, where, and on what
/// line. A place the app doesn't know yet, as one the server adds later,
/// is none.
DecisionMatch decisionMatchOf(wire.DecisionMatch match) => DecisionMatch(
  decision: DecisionId(match.decisionId),
  where: switch (match.where) {
    wire.MatchedIn.code => MatchedIn.code,
    wire.MatchedIn.question => MatchedIn.question,
    wire.MatchedIn.context => MatchedIn.context,
    wire.MatchedIn.option => MatchedIn.option,
    wire.MatchedIn.note => MatchedIn.note,
    wire.MatchedIn.answer => MatchedIn.answer,
    wire.MatchedIn.reply => MatchedIn.reply,
    wire.MatchedIn.unknown => null,
  },
  option: match.option,
  line: match.line,
);

/// [version] as the decision's panel shows it, with [thread], the
/// decision's thread, of which it keeps the entries it knows.
DecisionView decisionViewOf(
  wire.DecisionVersion version,
  List<wire.DecisionEntry> thread,
) => DecisionView(
  version: version.version,
  blocks: [
    for (final block in version.blocks)
      DecisionBlock(
        id: block.id,
        title: block.title,
        text: _inYourDay(block.text, version.day),
        recommended: block.recommended,
        address: block.address,
      ),
  ],
  code: [
    for (final code in version.code ?? const <wire.DecisionCode>[])
      DecisionCode(
        block: code.block,
        reference: code.reference,
        firstLine: code.firstLine,
        lines: List.unmodifiable(code.lines),
      ),
  ],
  captures: List.unmodifiable(version.captures),
  captureSizes: captureSizesOf(version.captureSizes),
  commits: decisionCommitsOf(version.commits),
).gainedAll([for (final entry in thread) ?decisionEntryOf(entry)]);

/// How large each of a decision's captures is, by its name, as [sizes] tells
/// them: none from a server that doesn't.
Map<String, Size> captureSizesOf(List<wire.CaptureSize>? sizes) =>
    Map.unmodifiable({
      for (final wire.CaptureSize(:name, :width, :height)
          in sizes ?? const <wire.CaptureSize>[])
        name: Size(width.toDouble(), height.toDouble()),
    });

/// [commits], linked to a decision, as its panel lists them: none from a
/// server that doesn't carry them.
List<DecisionCommit> decisionCommitsOf(List<wire.DecisionCommit>? commits) =>
    List.unmodifiable([
      for (final commit in commits ?? const <wire.DecisionCommit>[])
        DecisionCommit(commit.sha, subject: commit.subject, at: commit.at),
    ]);

/// [entry] as the decision's thread keeps it, or null for one of a kind the
/// app doesn't know yet, as one the server adds later.
DecisionEntry? decisionEntryOf(wire.DecisionEntry entry) {
  final kind = switch (entry.kind) {
    wire.DecisionEntryKind.note => DecisionEntryKind.note,
    wire.DecisionEntryKind.answer => DecisionEntryKind.answer,
    wire.DecisionEntryKind.reply => DecisionEntryKind.reply,
    wire.DecisionEntryKind.patch => DecisionEntryKind.patch,
    wire.DecisionEntryKind.settle => DecisionEntryKind.settle,
    wire.DecisionEntryKind.link => DecisionEntryKind.link,
    wire.DecisionEntryKind.delete => DecisionEntryKind.delete,
    wire.DecisionEntryKind.send => DecisionEntryKind.send,
    wire.DecisionEntryKind.withdraw => DecisionEntryKind.withdraw,
    wire.DecisionEntryKind.edit => DecisionEntryKind.edit,
    _ => null,
  };
  if (kind == null) return null;
  return DecisionEntry(
    deletes: entry.deletes,
    edits: entry.edits,
    id: entry.id,
    kind: kind,
    at: entry.at,
    pin: entry.pin,
    path: entry.path,
    element: entry.element,
    address: entry.address,
    pageVersion: entry.pageVersion,
    version: entry.version,
    text: entry.text,
    images: List.unmodifiable(entry.images ?? const <String>[]),
    chips: messageChipsOf(entry.chips),
    options: List.unmodifiable(entry.options ?? const <String>[]),
    block: entry.block,
    commits: List.unmodifiable(entry.commits ?? const <String>[]),
    sendId: entry.sendId,
  );
}

/// [row] as the app lists the page it points at, or null for a row with no
/// id.
AgentPage? agentPageOf(wire.Page row) => switch (row.id) {
  final id? => AgentPage(
    id: PageId(id),
    project: ProjectId(row.projectId),
    topic: row.topic,
    // 0 while no chat holds it, a review yours alone (S567): a field on the
    // wire can't become nullable, so the app reads it here, once.
    chat: row.chatId == 0 ? null : ChatId(row.chatId),
    file: row.file,
    latestVersion: row.latestVersion,
    // A kind the app doesn't know yet is a file's, as before S115.
    kind: switch (row.kind) {
      wire.PageKind.review => PageKind.review,
      wire.PageKind.issue => PageKind.issue,
      _ => PageKind.file,
    },
    issue: row.issue,
    repository: row.repository,
    reviewRepository: row.reviewRepository,
    reviewPull: row.reviewPull,
    openedAt: row.openedAt,
    seenVersion: row.seenVersion,
    replyUnseen: row.replyUnseen,
    title: row.title,
    // A word the app doesn't know yet takes them as before S81.
    notes: switch (row.notes) {
      wire.PageNotes.together => PageNotes.together,
      wire.PageNotes.atOnce || wire.PageNotes.unknown => PageNotes.atOnce,
    },
    sentUpTo: row.sentUpTo,
    watchedUpTo: row.watchedUpTo,
    droppedAt: row.droppedAt,
    waitsOnYou: workWaitsOf(row.waits),
    waitsOnYouSince: row.waits == null ? null : row.waitsSince,
    notesLine: row.notesLine,
  ),
  null => null,
};

/// Why a review waits on you, as the server says it (S131, A188): null
/// while nothing waits, and for a reason the app doesn't know yet.
WorkWaits? workWaitsOf(wire.WorkWaits? waits) => switch (waits) {
  wire.WorkWaits.ask => WorkWaits.ask,
  wire.WorkWaits.answer => WorkWaits.answer,
  wire.WorkWaits.unknown || null => null,
};

/// [version] as the page's panel shows it, with [thread], the page's
/// thread, of which it keeps the entries it knows, a delete taking out what
/// it deletes as the stream's does, and [unread], its notes with a reply
/// you haven't read, as the server marks them: a reply the thread brings
/// again marks nothing, since the server read the marks it holds already.
AgentPageView agentPageViewOf(
  wire.PageVersion version,
  List<wire.PageEntry> thread, {
  List<String> unread = const [],
}) => _viewOf(
  AgentPageView(
    page: PageId(version.pageId),
    version: version.version,
    file: version.file,
    missing: List.unmodifiable(version.missing),
  ),
  thread,
  unread: unread,
);

/// Review [page]'s view as its panel shows it (S115): no version and no
/// file, its [thread] and [unread] as a version's ([agentPageViewOf]).
AgentPageView reviewPageViewOf(
  PageId page,
  List<wire.PageEntry> thread, {
  List<String> unread = const [],
}) => _viewOf(
  AgentPageView(page: page, version: 0, file: ''),
  thread,
  unread: unread,
);

/// [bare] with [thread]'s entries it knows and [unread].
AgentPageView _viewOf(
  AgentPageView bare,
  List<wire.PageEntry> thread, {
  required List<String> unread,
}) {
  final view = bare.gainedAll([
    for (final entry in thread) ?pageEntryOf(entry),
  ]);
  return AgentPageView(
    page: view.page,
    version: view.version,
    file: view.file,
    missing: view.missing,
    thread: view.thread,
    unread: Set.unmodifiable(unread),
  );
}

/// [entry] as the page's thread keeps it, or null for one of a kind the app
/// doesn't know yet, as one the server adds later. A note is on itself: the
/// server names the note only of the entries in its thread after it.
PageEntry? pageEntryOf(wire.PageEntry entry) {
  final kind = switch (entry.kind) {
    wire.PageEntryKind.note => PageEntryKind.note,
    wire.PageEntryKind.write => PageEntryKind.write,
    wire.PageEntryKind.reply => PageEntryKind.reply,
    wire.PageEntryKind.resolve => PageEntryKind.resolve,
    wire.PageEntryKind.version => PageEntryKind.version,
    wire.PageEntryKind.read => PageEntryKind.read,
    wire.PageEntryKind.delete => PageEntryKind.delete,
    wire.PageEntryKind.send => PageEntryKind.send,
    wire.PageEntryKind.drop => PageEntryKind.drop,
    wire.PageEntryKind.back => PageEntryKind.back,
    wire.PageEntryKind.move => PageEntryKind.move,
    wire.PageEntryKind.commit => PageEntryKind.commit,
    wire.PageEntryKind.finding => PageEntryKind.finding,
    wire.PageEntryKind.edit => PageEntryKind.edit,
    wire.PageEntryKind.draft => PageEntryKind.draft,
    wire.PageEntryKind.discard => PageEntryKind.discard,
    wire.PageEntryKind.posted => PageEntryKind.posted,
    wire.PageEntryKind.agentNote => PageEntryKind.agentNote,
    wire.PageEntryKind.close => PageEntryKind.close,
    wire.PageEntryKind.reopen => PageEntryKind.reopen,
    _ => null,
  };
  if (kind == null) return null;
  return PageEntry(
    deletes: entry.deletes,
    edits: entry.edits,
    kind: kind,
    at: entry.at,
    id: entry.id,
    note: switch (kind) {
      PageEntryKind.note ||
      PageEntryKind.finding ||
      PageEntryKind.agentNote => entry.note ?? entry.id,
      _ => entry.note,
    },
    words: entry.text,
    images: List.unmodifiable(entry.images ?? const <String>[]),
    chips: messageChipsOf(entry.chips),
    version: entry.version,
    path: entry.path,
    text: entry.element,
    address: entry.address,
    quoted: quotedOf(entry.words),
    answers: List.unmodifiable(entry.answers ?? const <String>[]),
    opened: List.unmodifiable(entry.questions ?? const <String>[]),
    upTo: entry.upTo,
    byYou: entry.yours ?? false,
    by: entry.by,
    round: entry.round,
    byChat: switch (entry.byChatId) {
      final chat? => ChatId(chat),
      null => null,
    },
    asksDraft: entry.draft ?? false,
    github: entry.github,
    url: entry.url,
    sent: entry.sent,
    yourWord: entry.yourWord,
    sendId: entry.sendId,
    movedTo: entry.movedTo,
    goneAt: entry.goneAt,
    fromChat: switch (entry.fromChatId) {
      final chat? => ChatId(chat),
      null => null,
    },
    toChat: switch (entry.toChatId) {
      final chat? => ChatId(chat),
      null => null,
    },
  );
}

/// [chips] as the app keeps them (S230): one of a kind it doesn't know yet
/// left out.
List<MessageChip> messageChipsOf(List<wire.MessageChip>? chips) =>
    List.unmodifiable([
      for (final chip in chips ?? const <wire.MessageChip>[])
        if (switch (chip.kind) {
              wire.MessageChipKind.skill => ChipKind.skill,
              wire.MessageChipKind.command => ChipKind.command,
              wire.MessageChipKind.file => ChipKind.file,
              wire.MessageChipKind.unknown => null,
            }
            case final kind?)
          MessageChip(
            kind: kind,
            start: chip.start,
            end: chip.end,
            value: chip.value,
          ),
    ]);

/// [chips], your words', as the server takes them; none for words without
/// any, which go as they did before them.
List<wire.MessageChip>? wireChipsOf(List<MessageChip> chips) => chips.isEmpty
    ? null
    : [
        for (final chip in chips)
          wire.MessageChip(
            kind: switch (chip.kind) {
              ChipKind.skill => wire.MessageChipKind.skill,
              ChipKind.command => wire.MessageChipKind.command,
              ChipKind.file => wire.MessageChipKind.file,
            },
            start: chip.start,
            end: chip.end,
            value: chip.value,
          ),
      ];

/// [lists], what a box lists for a chat's agent, as the app keeps them
/// (S230): a skill, a command or a source of a kind the app doesn't know
/// yet as one it does, a source as unknown.
ChatShortcuts chatShortcutsOf(wire.ChatShortcuts lists) {
  Shortcut shortcutOf(wire.AgentShortcut shortcut) => Shortcut(
    name: shortcut.name,
    description: shortcut.description,
    hint: shortcut.hint,
    plugin: shortcut.plugin,
    source: switch (shortcut.source) {
      wire.ShortcutSource.agent => ShortcutSource.agent,
      wire.ShortcutSource.user => ShortcutSource.user,
      wire.ShortcutSource.project => ShortcutSource.project,
      wire.ShortcutSource.plugin => ShortcutSource.plugin,
      wire.ShortcutSource.synced => ShortcutSource.synced,
      wire.ShortcutSource.admin => ShortcutSource.admin,
      wire.ShortcutSource.unknown => ShortcutSource.unknown,
    },
  );
  return ChatShortcuts(
    agent: kindOf(lists.agent),
    skills: List.unmodifiable(lists.skills.map(shortcutOf)),
    commands: List.unmodifiable(lists.commands.map(shortcutOf)),
    kept: Set.unmodifiable(lists.kept),
    keptAlone: Set.unmodifiable(lists.keptAlone ?? const <String>[]),
    card: Set.unmodifiable(lists.card),
  );
}

/// [view] of a review as its page draws it (S115), standing where [state]
/// says ([reviewStateOf]): a chat's work's in its folders (S130), a team's
/// by its units (S131). A file of a status, or a line of a kind, the app
/// doesn't know yet reads as a changed file's, or as a line around a
/// change; a source it doesn't know yet, as a chat's work's.
Review reviewOf(wire.ReviewView view, wire.ReviewState state) => Review(
  page: PageId(view.pageId),
  source: _reviewSourceOf(view.source),
  url: view.url,
  title: view.title,
  branch: view.branch,
  baseBranch: view.baseBranch,
  base: view.base,
  head: view.head,
  // Where its code lives, for Open in VS Code (S184; A136).
  path: view.path,
  wslDistro: view.wslDistro,
  folders: _reviewFoldersOf(view.folders ?? const []),
  units: _reviewUnitsOf(view.units ?? const []),
  files: List.unmodifiable([for (final file in view.files) reviewFileOf(file)]),
  commits: List.unmodifiable([
    for (final commit in view.commits) reviewCommitOf(commit),
  ]),
  pushes: _reviewPushesOf(view.pushes ?? const []),
  state: reviewStateOf(state),
);

/// [checks], a PR's, as its review draws them (S698).
ReviewChecks reviewChecksOf(wire.ReviewChecks checks) => ReviewChecks(
  head: checks.head,
  checks: checks.checks,
  runningChecks: checks.runningChecks,
  failedChecks: checks.failedChecks,
  cancelledChecks: checks.cancelledChecks ?? 0,
  failingCheck: checks.failingCheck,
  rows: List.unmodifiable(checks.rows.map(_reviewChecksRowOf)),
);

/// What [move] says moved of a PR's checks (S698).
ReviewChecksMove reviewChecksMoveOf(wire.ReviewChecksMove move) =>
    ReviewChecksMove(
      head: move.head,
      checks: move.checks,
      runningChecks: move.runningChecks,
      failedChecks: move.failedChecks,
      cancelledChecks: move.cancelledChecks ?? 0,
      failingCheck: move.failingCheck,
      moved: List.unmodifiable(move.moved.map(_reviewChecksRowOf)),
      gone: List.unmodifiable(move.gone),
    );

/// One of a PR's checks; one that stands some way the app doesn't know yet
/// says nothing, as a neutral one.
ReviewChecksRow _reviewChecksRowOf(wire.ReviewChecksRow row) => ReviewChecksRow(
  id: row.id,
  name: row.name,
  state: _reviewChecksStateOf(row.state),
  startedAt: row.startedAt,
  endedAt: row.endedAt,
  url: row.url,
  step: row.step,
  waits: row.waits,
);

ReviewChecksState _reviewChecksStateOf(wire.ReviewChecksState state) =>
    switch (state) {
      wire.ReviewChecksState.failed => ReviewChecksState.failed,
      wire.ReviewChecksState.cancelled => ReviewChecksState.cancelled,
      wire.ReviewChecksState.running => ReviewChecksState.running,
      wire.ReviewChecksState.passed => ReviewChecksState.passed,
      wire.ReviewChecksState.skipped => ReviewChecksState.skipped,
      wire.ReviewChecksState.neutral ||
      wire.ReviewChecksState.unknown => ReviewChecksState.neutral,
    };

/// What [event] tells of a check watched (S970); null for one of a kind the
/// app doesn't know yet.
CheckTold? checkToldOf(wire.ReviewCheckEvent event) => switch (event) {
  wire.ReviewCheckEvent(
    kind: wire.ReviewCheckEventKind.check,
    :final check?,
    :final lines,
  ) =>
    (
      check: checkReadOf(check),
      lines: lines == null ? null : checkLogLinesOf(lines),
    ),
  _ => null,
};

/// [check], as its log's view draws it (S970).
CheckRead checkReadOf(wire.ReviewCheck check) => CheckRead(
  id: check.id,
  commit: check.commit,
  steps: List.unmodifiable([
    for (final step in check.steps)
      CheckStep(
        number: step.number,
        name: step.name,
        state: _reviewChecksStateOf(step.state),
        startedAt: step.startedAt,
        endedAt: step.endedAt,
        runs: step.runs,
        firstLine: step.firstLine,
        lastLine: step.lastLine,
      ),
  ]),
  log: CheckLog(
    state: switch (check.log.state) {
      wire.ReviewCheckLogState.kept => CheckLogState.kept,
      wire.ReviewCheckLogState.coming => CheckLogState.coming,
      wire.ReviewCheckLogState.gone => CheckLogState.gone,
      wire.ReviewCheckLogState.none ||
      wire.ReviewCheckLogState.unknown => CheckLogState.none,
    },
    firstLine: check.log.firstLine,
    lastLine: check.log.lastLine,
    missingBytes: check.log.missingBytes ?? 0,
    keptDays: check.log.keptDays,
  ),
  summary: check.summary,
  onBase: switch (check.onBase) {
    wire.ReviewCheckOnBase.passed => CheckOnBase.passed,
    wire.ReviewCheckOnBase.failed => CheckOnBase.failed,
    wire.ReviewCheckOnBase.notThere => CheckOnBase.notThere,
    wire.ReviewCheckOnBase.unknown || null => null,
  },
);

/// [lines] of a check's log (S970).
CheckLogLines checkLogLinesOf(wire.ReviewCheckLines lines) => (
  first: lines.first,
  lines: List.unmodifiable([
    for (final line in lines.lines)
      CheckLogLine(
        line.text,
        at: line.at,
        mark: switch (line.mark) {
          wire.ReviewCheckMark.group => CheckLineMark.group,
          wire.ReviewCheckMark.groupEnd => CheckLineMark.groupEnd,
          wire.ReviewCheckMark.action => CheckLineMark.action,
          wire.ReviewCheckMark.actionEnd => CheckLineMark.actionEnd,
          wire.ReviewCheckMark.error => CheckLineMark.error,
          wire.ReviewCheckMark.warning => CheckLineMark.warning,
          wire.ReviewCheckMark.notice => CheckLineMark.notice,
          wire.ReviewCheckMark.debug => CheckLineMark.debug,
          wire.ReviewCheckMark.command => CheckLineMark.command,
          wire.ReviewCheckMark.unknown || null => null,
        },
      ),
  ]),
);

/// [held], a review as the server told it last, at the new head [view] and
/// [state] tell by what moved since (S665): the files and the commits that
/// moved or came, each at its place among those that stay, without those
/// that went; what the view tells always; its folders, its units and its
/// pushes, each where it moved; then its state's move over the rows of what
/// it holds now. It's, field for field, the review [reviewOf] makes of the
/// same head told whole, and what didn't move is the object it was.
Review reviewHeadMoved(
  Review held,
  wire.ReviewViewMove view,
  wire.ReviewStateMove state,
) {
  final files = _reviewPlaced(
    held.files,
    come: [for (final file in view.files) reviewFileOf(file)],
    at: view.filesAt,
    gone: view.filesGone,
    keyOf: (file) => file.path,
  );
  final commits = _reviewPlaced(
    held.commits,
    come: [for (final commit in view.commits) reviewCommitOf(commit)],
    at: view.commitsAt,
    gone: view.commitsGone,
    keyOf: (commit) => commit.key,
  );
  final rows = held.state;
  return Review(
    page: held.page,
    source: _reviewSourceOf(view.source),
    url: view.url,
    title: view.title,
    branch: view.branch,
    baseBranch: view.baseBranch,
    base: view.base,
    head: view.head,
    path: view.path,
    wslDistro: view.wslDistro,
    folders: switch (view.folders) {
      final folders? => _reviewFoldersOf(folders),
      null => held.folders,
    },
    units: switch (view.units) {
      final units? => _reviewUnitsOf(units),
      null => held.units,
    },
    files: files,
    commits: commits,
    pushes: switch (view.pushes) {
      final pushes? => _reviewPushesOf(pushes),
      null => held.pushes,
    },
    state: _reviewStateMoved(
      rows,
      state,
      files: (moved) =>
          view.filesGone.isEmpty && files.length == rows.files.length
          ? rows.files.withRows(moved)
          : rows.files.over(files.map((file) => file.path), moved),
      commits: (moved) =>
          view.commitsGone.isEmpty && commits.length == rows.commits.length
          ? rows.commits.withRows(moved)
          : rows.commits.over(commits.map((commit) => commit.key), moved),
    ),
  );
}

/// [held], a review's files or its commits, with those that moved or came,
/// [come], each at its place in the list they make, [at], ascending, and
/// without those keyed [gone] (S665): one [held] holds, by its key
/// ([keyOf]), in place of what it was, the others around them in the order
/// they had. [held] itself where none moved.
List<T> _reviewPlaced<T>(
  List<T> held, {
  required List<T> come,
  required List<int> at,
  required List<String> gone,
  required String Function(T each) keyOf,
}) {
  if (come.isEmpty && gone.isEmpty) return held;
  final leave = {...gone, for (final each in come) keyOf(each)};
  final now = <T>[];
  var next = 0;
  void placeThoseDue() {
    while (next < come.length && at[next] <= now.length) {
      now.add(come[next++]);
    }
  }

  for (final each in held) {
    if (leave.contains(keyOf(each))) continue;
    placeThoseDue();
    now.add(each);
  }
  return List.unmodifiable(now..addAll(come.skip(next)));
}

/// What a review of [source] reads: a source the app doesn't know yet, as a
/// chat's work's, and a local branch's (S283) too.
ReviewSource _reviewSourceOf(wire.ReviewSource source) => switch (source) {
  wire.ReviewSource.pr => ReviewSource.pr,
  wire.ReviewSource.team => ReviewSource.team,
  _ => ReviewSource.branch,
};

/// The [folders] of a chat's work, or of a team's (S130, S131).
List<ReviewFolder> _reviewFoldersOf(List<wire.ReviewFolderView> folders) =>
    List.unmodifiable([
      for (final folder in folders)
        ReviewFolder(
          key: folder.key,
          name: folder.name,
          branch: folder.branch,
          base: folder.base,
          head: folder.head,
          uncommitted: folder.uncommitted,
          started: folder.started,
          path: folder.path,
        ),
    ]);

/// The [units] of a team's review (S131).
List<ReviewUnit> _reviewUnitsOf(List<wire.ReviewUnitView> units) =>
    List.unmodifiable([
      for (final unit in units)
        ReviewUnit(
          key: unit.key,
          name: unit.name,
          title: unit.title,
          member: unit.member,
          reviewer: unit.reviewer,
          status: unitStatusOf(unit.status),
          goesInWith: unit.goesInWith,
          round: unit.round,
        ),
    ]);

/// The force [pushes] a review's folders took, as History draws them (S200).
List<ReviewPush> _reviewPushesOf(List<wire.ReviewPushView> pushes) =>
    List.unmodifiable([
      for (final push in pushes)
        ReviewPush(
          folderKey: push.folder,
          at: push.at,
          was: push.was,
          head: push.head,
          onto: push.onto,
          replaced: List.unmodifiable([
            for (final commit in push.replaced) reviewCommitOf(commit),
          ]),
        ),
    ]);

/// How far a review's code came (S875): the folder its languages read, and
/// its packages, one step; null for one the app doesn't know yet.
ReviewComing? reviewComingOf(wire.ReviewComing coming) => switch (coming.step) {
  wire.ReviewComingStep.fetch => ReviewComing(
    ReviewComingStep.fetch,
    received: coming.received,
    objects: coming.objects,
  ),
  wire.ReviewComingStep.files => const ReviewComing(ReviewComingStep.files),
  wire.ReviewComingStep.folder ||
  wire.ReviewComingStep.packages => ReviewComing(
    ReviewComingStep.packages,
    prepared: coming.prepared,
    packages: coming.packages,
    failed: List.unmodifiable(coming.failed ?? const <String>[]),
    whyFailed: Map.unmodifiable(coming.whyFailed ?? const <String, String>{}),
  ),
  wire.ReviewComingStep.ready => ReviewComing(
    ReviewComingStep.ready,
    prepared: coming.prepared,
    packages: coming.packages,
    failed: List.unmodifiable(coming.failed ?? const <String>[]),
    whyFailed: Map.unmodifiable(coming.whyFailed ?? const <String, String>{}),
    whyNoFolder: coming.whyNoFolder,
    waitsFor: coming.waitsFor,
  ),
  wire.ReviewComingStep.unknown => null,
};

/// A PR's own parts of its review as the app draws them (S258): an item of
/// its Conversation of a kind the app doesn't know yet left out, as one
/// the server adds later, and a verdict it doesn't know none.
ReviewGitHub reviewGitHubOf(wire.ReviewGitHub github) => ReviewGitHub(
  talk: List.unmodifiable([
    for (final item in github.talk)
      if (switch (item.kind) {
            wire.ReviewTalkKind.description => ReviewTalkKind.description,
            wire.ReviewTalkKind.comment => ReviewTalkKind.comment,
            wire.ReviewTalkKind.review => ReviewTalkKind.review,
            wire.ReviewTalkKind.push => ReviewTalkKind.push,
            wire.ReviewTalkKind.forcePush => ReviewTalkKind.forcePush,
            wire.ReviewTalkKind.unknown => null,
          }
          case final kind?)
        ReviewTalk(
          kind: kind,
          at: item.at,
          who: item.who,
          avatarUrl: item.avatarUrl,
          body: item.body,
          state: _talkStateOf(item.state),
          url: item.url,
          threads: List.unmodifiable(item.threads ?? const <int>[]),
          comments: switch (item.comments) {
            final comments? => List.unmodifiable(comments),
            null => null,
          },
          commits: List.unmodifiable(item.commits ?? const <String>[]),
          replaced: List.unmodifiable([
            for (final commit
                in item.replaced ?? const <wire.ReviewBlameCommit>[])
              commit.sha,
          ]),
        ),
  ]),
  threads: List.unmodifiable([
    for (final thread in github.threads)
      ReviewGitHubThread(
        id: thread.id,
        path: thread.path,
        line: thread.line,
        startLine: thread.startLine,
        originalLine: thread.originalLine,
        originalStartLine: thread.originalStartLine,
        side: codeSideOf(thread.side),
        commit: thread.commit,
        text: thread.text,
        outdated: thread.outdated,
        resolved: thread.resolved,
        resolvedBy: thread.resolvedBy,
        canMove: thread.canMove ?? false,
        comments: List.unmodifiable([
          for (final comment in thread.comments)
            ReviewGitHubComment(
              id: comment.id,
              who: comment.who,
              avatarUrl: comment.avatarUrl,
              at: comment.at,
              body: comment.body,
              url: comment.url,
            ),
        ]),
      ),
  ]),
  pending: switch (github.pending) {
    final pending? => ReviewPending(
      id: pending.id,
      commit: pending.commit,
      body: pending.body,
      comments: List.unmodifiable(pending.comments.map(reviewPostCommentOf)),
    ),
    null => null,
  },
  login: github.login,
);

/// What a review on GitHub said, as the app draws it; null for a word the app
/// doesn't know.
ReviewTalkState? _talkStateOf(wire.ReviewTalkState? state) => switch (state) {
  wire.ReviewTalkState.approved => ReviewTalkState.approved,
  wire.ReviewTalkState.changesRequested => ReviewTalkState.changesRequested,
  wire.ReviewTalkState.commented => ReviewTalkState.commented,
  wire.ReviewTalkState.dismissed => ReviewTalkState.dismissed,
  wire.ReviewTalkState.unknown || null => null,
};

/// [state], a pull request's on GitHub; null for none told, and for one the app
/// doesn't know yet.
PullState? _pullStateOf(wire.PullRequestState? state) => switch (state) {
  wire.PullRequestState.open => PullState.open,
  wire.PullRequestState.draft => PullState.draft,
  wire.PullRequestState.merged => PullState.merged,
  wire.PullRequestState.closed => PullState.closed,
  wire.PullRequestState.unknown || null => null,
};

/// How a PR stands on GitHub (S1006), as its review and its row draw it, what
/// the app doesn't know yet of what you may do passed by; null for none told,
/// or a state it doesn't know.
PullStanding? pullStandingOf(wire.PullRequestStanding? standing) {
  final state = _pullStateOf(standing?.state);
  if (standing == null || state == null) return null;
  return PullStanding(
    state: state,
    may: Set.unmodifiable({
      for (final act in standing.may)
        ?switch (act) {
          wire.PullRequestAct.ready => PullAct.ready,
          wire.PullRequestAct.draft => PullAct.draft,
          wire.PullRequestAct.close => PullAct.close,
          wire.PullRequestAct.reopen => PullAct.reopen,
          wire.PullRequestAct.ask => PullAct.ask,
          wire.PullRequestAct.unknown => null,
        },
    }),
    reviewers: List.unmodifiable([
      for (final reviewer in standing.reviewers)
        PullReviewer(
          name: reviewer.name,
          team: reviewer.team,
          avatarUrl: reviewer.avatarUrl,
          asked: reviewer.asked,
          askedAt: reviewer.askedAt,
          said: _talkStateOf(reviewer.said),
          saidAt: reviewer.saidAt,
        ),
    ]),
    login: standing.login,
  );
}

/// [act] as the server takes it.
wire.PullRequestAct wirePullAct(PullAct act) => switch (act) {
  PullAct.ready => wire.PullRequestAct.ready,
  PullAct.draft => wire.PullRequestAct.draft,
  PullAct.close => wire.PullRequestAct.close,
  PullAct.reopen => wire.PullRequestAct.reopen,
  PullAct.ask => wire.PullRequestAct.ask,
};

/// [place] as the server takes it.
wire.PullRequestPlace wirePullPlace(PullPlace place) => switch (place) {
  PullOfReview(:final page) => wire.PullRequestPlace(pageId: page.value),
  PullOfProject(:final project, :final number) => wire.PullRequestPlace(
    projectId: project.value,
    number: number,
  ),
};

/// [person], whose review of a PR you can ask for, as the app lists it.
PullPerson pullPersonOf(wire.PullRequestPerson person) => PullPerson(
  name: person.name,
  team: person.team,
  called: person.called,
  avatarUrl: person.avatarUrl,
  changedFiles: person.changedFiles,
  commented: person.commented,
);

/// A comment on lines Post review sends, as the app draws it (S258).
ReviewPostComment reviewPostCommentOf(wire.ReviewPostComment comment) =>
    ReviewPostComment(
      id: comment.id,
      note: comment.note,
      draft: comment.draft,
      path: comment.path,
      line: comment.line,
      startLine: comment.startLine,
      side: codeSideOf(comment.side),
      body: comment.body,
      touched: comment.touched ?? false,
      moved: comment.moved ?? false,
      outside: comment.outside ?? false,
      shown: switch ((comment.shownFirst, comment.shownLast)) {
        (final first?, final last?) => (first: first, last: last),
        _ => null,
      },
    );

/// Post's sheet as the app draws it (S258).
ReviewPostSheet reviewPostSheetOf(wire.ReviewPostSheet sheet) =>
    ReviewPostSheet(
      login: sheet.login,
      repository: sheet.repository,
      number: sheet.number,
      notifies: List.unmodifiable(sheet.notifies),
      review: ReviewPostReview(
        pendingId: sheet.review.pendingId,
        commit: sheet.review.commit,
        past: sheet.review.past,
        summary: sheet.review.summary,
        comments: List.unmodifiable(
          sheet.review.comments.map(reviewPostCommentOf),
        ),
      ),
      replies: List.unmodifiable([
        for (final reply in sheet.replies)
          ReviewPostReply(
            note: reply.note,
            draft: reply.draft,
            to: reply.to,
            path: reply.path,
            line: reply.line,
            body: reply.body,
          ),
      ]),
      waiting: sheet.waiting,
      stamp: sheet.stamp,
    );

/// [verdict] as Post review sends it.
wire.ReviewVerdict wireVerdictOf(ReviewVerdict verdict) => switch (verdict) {
  ReviewVerdict.comment => wire.ReviewVerdict.comment,
  ReviewVerdict.approve => wire.ReviewVerdict.approve,
  ReviewVerdict.requestChanges => wire.ReviewVerdict.requestChanges,
};

/// What Post review sent, as the app keeps it (S258).
ReviewPosted reviewPostedOf(wire.ReviewPosted posted) => ReviewPosted(
  url: posted.url,
  comments: posted.comments,
  replies: posted.replies,
);

/// [file] of a review as the app draws it (S115): one of a status the app
/// doesn't know yet reads as a changed file's.
ReviewFile reviewFileOf(wire.ReviewFile file) => ReviewFile(
  path: file.path,
  folderKey: file.folder,
  folderPath: file.folderPath,
  uncommitted: file.uncommitted,
  status: switch (file.status) {
    wire.ReviewFileStatus.added => ReviewFileStatus.added,
    wire.ReviewFileStatus.removed => ReviewFileStatus.removed,
    wire.ReviewFileStatus.renamed => ReviewFileStatus.renamed,
    _ => ReviewFileStatus.changed,
  },
  from: file.from,
  oldBlob: file.oldBlob,
  newBlob: file.newBlob,
  generated: file.generated,
  folded: file.folded,
  binary: file.binary,
  changes: List.unmodifiable([
    for (final change in file.changes) reviewChangeOf(change),
  ]),
  // The server sends its changes' lines as it shows (S224): those of a
  // file it sent with them are in.
  linesIn:
      file.binary || file.changes.every((change) => change.lines.isNotEmpty),
);

/// [commit] of a review as the app draws it (S115), with its parents, its
/// whole message and the units that landed it (S199), as History opens it.
ReviewCommit reviewCommitOf(wire.ReviewCommit commit) => ReviewCommit(
  sha: commit.sha,
  key: commit.key,
  folderKey: commit.folder,
  uncommitted: commit.uncommitted,
  subject: commit.subject,
  author: commit.author,
  at: commit.at,
  files: List.unmodifiable(commit.files),
  // Its lens, null until it's read (S224).
  changes: switch (commit.changes) {
    final changes? => List.unmodifiable(changes),
    null => null,
  },
  parents: List.unmodifiable(commit.parents ?? const <String>[]),
  message: commit.message,
  landed: List.unmodifiable([
    for (final landed in commit.landed ?? const <wire.ReviewLanded>[])
      codeLandedOf(landed),
  ]),
);

/// What [diff]'s commit of a review alone changed, from its first parent
/// (S200), as History opens it.
ReviewCommitDiff reviewCommitDiffOf(wire.ReviewCommitDiff diff) =>
    ReviewCommitDiff(
      key: diff.key,
      sha: diff.sha,
      folderKey: diff.folder,
      parent: diff.parent,
      files: List.unmodifiable([
        for (final file in diff.files) reviewFileOf(file),
      ]),
    );

/// [tokens] of a review's code by their lines' numbers, in their order
/// along each line, as the app highlights them (S116); a kind the app
/// doesn't know yet is drawn plain, so it is left out.
CodeTokens codeTokensOf(List<wire.ReviewToken> tokens) {
  final lines = <int, List<CodeToken>>{};
  for (final token in tokens) {
    final kind = switch (token.kind) {
      wire.ReviewTokenKind.keyword => CodeKind.keyword,
      wire.ReviewTokenKind.type => CodeKind.type,
      wire.ReviewTokenKind.method => CodeKind.method,
      wire.ReviewTokenKind.variable => CodeKind.variable,
      wire.ReviewTokenKind.parameter => CodeKind.parameter,
      wire.ReviewTokenKind.property => CodeKind.property,
      wire.ReviewTokenKind.namespace => CodeKind.namespace,
      wire.ReviewTokenKind.string => CodeKind.string,
      wire.ReviewTokenKind.number => CodeKind.number,
      wire.ReviewTokenKind.comment => CodeKind.comment,
      wire.ReviewTokenKind.annotation => CodeKind.annotation,
      _ => null,
    };
    if (kind == null || token.length <= 0) continue;
    (lines[token.line] ??= []).add(CodeToken(token.start, token.length, kind));
  }
  return Map.unmodifiable({
    for (final MapEntry(:key, :value) in lines.entries)
      key: List<CodeToken>.unmodifiable(
        value..sort((a, b) => a.start.compareTo(b.start)),
      ),
  });
}

/// [code] of a review's file as the app highlights it (S116): its tokens at
/// both ends, its changes' symbols, the symbols it declares at each end and
/// the parts its server lacks (S198).
ReviewFileCode reviewCodeOf(wire.ReviewCode code) => ReviewFileCode(
  base: codeTokensOf(code.oldTokens),
  head: codeTokensOf(code.newTokens),
  symbols: Map.unmodifiable(code.symbols),
  baseSymbols: codeSymbolsOf(code.oldSymbols ?? const []),
  headSymbols: codeSymbolsOf(code.newSymbols ?? const []),
  lacks: codePartsOf(code.lacks ?? const []),
);

/// [symbols] a file declares, as a tree (S198).
List<CodeSymbol> codeSymbolsOf(List<wire.ReviewSymbol> symbols) =>
    List.unmodifiable([
      for (final symbol in symbols)
        CodeSymbol(
          name: symbol.name,
          kind: symbol.kind,
          line: symbol.line,
          start: symbol.start,
          endLine: symbol.endLine,
          end: symbol.end,
          nameLine: symbol.nameLine,
          nameStart: symbol.nameStart,
          nameLength: symbol.nameLength,
          children: codeSymbolsOf(symbol.children),
        ),
    ]);

/// The parts of a file's code its server lacks, those the app knows.
Set<CodePart> codePartsOf(List<wire.ReviewCodePart> parts) => Set.unmodifiable({
  for (final part in parts)
    ?switch (part) {
      wire.ReviewCodePart.symbols => CodePart.symbols,
      wire.ReviewCodePart.places => CodePart.places,
      wire.ReviewCodePart.unknown => null,
    },
});

/// [place] of the symbol at the cursor, as the app boxes it (S198): one
/// whose use the server doesn't tell is read.
CodePlace codePlaceOf(wire.ReviewSymbolPlace place) => (
  line: place.line,
  start: place.start,
  length: place.length,
  write: place.use == wire.ReviewSymbolUse.write,
);

/// [blame], a file's, as the app ends the cursor's line with it (S199;
/// A153).
CodeBlame codeBlameOf(wire.ReviewBlame blame) => CodeBlame(
  path: blame.path,
  head: blame.head,
  commits: List.unmodifiable([
    for (final commit in blame.commits)
      CodeBlameCommit(
        sha: commit.sha,
        uncommitted: commit.uncommitted,
        author: commit.author,
        at: commit.at,
        subject: commit.subject,
        landed: List.unmodifiable([
          for (final landed in commit.landed ?? const <wire.ReviewLanded>[])
            codeLandedOf(landed),
        ]),
        held: commit.held ?? false,
      ),
  ]),
  lines: List.unmodifiable(blame.lines),
);

/// [landed], a unit that landed a commit, as the app names it (S199): its
/// title, whether you landed it (S374) and its team's coordinator (L364),
/// none from a server before them.
CodeLanded codeLandedOf(wire.ReviewLanded landed) => CodeLanded(
  unit: landed.unit,
  member: landed.member,
  round: landed.round,
  title: landed.title,
  byYou: landed.byYou,
  coordinator: switch (landed.coordinatorChatId) {
    final chat? => ChatId(chat),
    null => null,
  },
);

/// The end of a review [side] names, the head for one the app doesn't know
/// yet.
CodeSide codeSideOf(wire.ReviewSide side) =>
    side == wire.ReviewSide.base ? CodeSide.base : CodeSide.head;

/// [side] of a review as the server names it.
wire.ReviewSide wireSideOf(CodeSide side) => switch (side) {
  CodeSide.base => wire.ReviewSide.base,
  CodeSide.head => wire.ReviewSide.head,
};

/// [place] where a review's name is defined (S116).
ReviewDefinition reviewPlaceOf(wire.ReviewPlace place) => (
  path: place.path,
  side: codeSideOf(place.side),
  line: place.line,
  start: place.start,
  length: place.length,
  text: place.text,
);

/// [place], where a name is used or implemented, as S162's asks say it.
CodeUse codeUseOf(wire.ReviewPlace place) => (
  place: reviewPlaceOf(place),
  changed: place.changed,
  generated: place.generated,
);

/// [worktree] as Files' picker lists it (S132): one of a kind the app
/// doesn't know yet stands as one of the repository's, unfolded.
FilesWorktree filesWorktreeOf(wire.FilesWorktree worktree) => FilesWorktree(
  path: worktree.path,
  name: worktree.name,
  branch: worktree.branch,
  main: worktree.main,
  kind: switch (worktree.kind) {
    wire.FilesWorktreeKind.ruddr => FilesWorktreeKind.ruddr,
    wire.FilesWorktreeKind.check => FilesWorktreeKind.check,
    _ => FilesWorktreeKind.worktree,
  },
  within: worktree.within,
  chats: List.unmodifiable([for (final chat in worktree.chats) ChatId(chat)]),
  answers: switch (worktree.answers) {
    final chat? => ChatId(chat),
    null => null,
  },
);

/// [entry] of a worktree's folder, as Files' tree lists it (S132), or of
/// a folder on this machine, with its whole path (S252).
FilesEntry filesEntryOf(wire.FilesEntry entry) => (
  name: entry.name,
  path: entry.path,
  full: entry.full,
  folder: entry.folder,
);

/// [file] of a worktree as Files reads it (S132), and WSL's distro the
/// server runs in, which Open in VS Code reaches it through (S141).
FilesFile filesFileOf(wire.FilesFile file) => FilesFile(
  worktree: file.worktree,
  path: file.path,
  full: file.full,
  size: file.size,
  text: file.text,
  hash: file.hash,
  language: file.language,
  wslDistro: file.wslDistro,
  notes: switch (file.notes) {
    final notes? => {
      for (final each in notes)
        ChatThreadId(each.thread): switch ((each.first, each.last)) {
          (final first?, final last?) => FilesStanding.on((
            first: first,
            last: last,
          )),
          _ => FilesStanding.outdated(each.were ?? const []),
        },
    },
    null => null,
  },
);

/// [named], what words of a text name, as their link opens it (S741).
NamedFile namedFileOf(wire.NamedFile named) => NamedFile(
  [
    for (final place in named.files)
      (
        project: ProjectId(place.projectId),
        worktree: place.worktree,
        path: place.path,
      ),
  ],
  first: named.firstLine,
  last: named.lastLine,
);

/// [state] of a review as its page draws it (S115): a row of a group the app
/// doesn't know yet stands to review.
/// [change], a review's change as the wire tells it: a hunk, or a folded
/// file's one change, with its counts, and its lines and commits once
/// they're read, as its file shows or its fold opens (S160, S202, S224).
ReviewChange reviewChangeOf(wire.ReviewChange change) => ReviewChange(
  id: change.id,
  oldStart: change.oldStart,
  oldCount: change.oldCount,
  newStart: change.newStart,
  newCount: change.newCount,
  commits: List.unmodifiable(change.commits),
  same: change.same,
  added: change.added,
  removed: change.removed,
  lines: List.unmodifiable([
    for (final line in change.lines)
      ReviewLine(
        kind: switch (line.kind) {
          wire.ReviewLineKind.added => ReviewLineKind.added,
          wire.ReviewLineKind.removed => ReviewLineKind.removed,
          _ => ReviewLineKind.context,
        },
        oldLine: line.oldLine,
        newLine: line.newLine,
        text: line.text,
        commit: line.commit,
      ),
  ]),
);

/// [read], a file's changes with their lines and commits, as S224's
/// `reviews.changes` reads them as it shows.
ReviewChangesRead reviewChangesReadOf(wire.ReviewChanges read) => (
  base: read.base,
  head: read.head,
  path: read.path,
  changes: List.unmodifiable([
    for (final change in read.changes) reviewChangeOf(change),
  ]),
);

/// [read], the commits that wrote the lines of a file's changes, as
/// S517's `reviews.changeCommits` reads them once its lines came bare.
ReviewCommitsRead reviewCommitsReadOf(wire.ReviewChangeCommits read) => (
  base: read.base,
  head: read.head,
  path: read.path,
  changes: List.unmodifiable([
    for (final change in read.changes)
      (id: change.id, lines: List<String?>.unmodifiable(change.lines)),
  ]),
);

/// [read], a commit's lens, as S224's `reviews.commitChanges` reads it as
/// it's asked.
ReviewLensRead reviewLensOf(wire.ReviewCommitChanges read) => (
  commit: read.commit,
  base: read.base,
  head: read.head,
  changes: List.unmodifiable(read.changes),
);

/// [tests], a review's tests as sentences as S518's `reviews.tests` reads
/// them: a call of a kind or a status the app doesn't know yet is left
/// out, with the calls it holds.
ReviewTests reviewTestsOf(wire.ReviewTests tests) => ReviewTests(
  head: tests.head,
  files: List.unmodifiable([
    for (final file in tests.files) reviewTestFileOf(file),
  ]),
);

/// [file], a review's test file as S518 reads it.
ReviewTestFile reviewTestFileOf(wire.ReviewTestFile file) {
  ReviewTestKind? kindOf(wire.ReviewTestKind kind) => switch (kind) {
    wire.ReviewTestKind.test => ReviewTestKind.test,
    wire.ReviewTestKind.group => ReviewTestKind.group,
    wire.ReviewTestKind.label => ReviewTestKind.label,
    wire.ReviewTestKind.unknown => null,
  };
  ReviewTestStatus? statusOf(wire.ReviewTestStatus status) => switch (status) {
    wire.ReviewTestStatus.added => ReviewTestStatus.added,
    wire.ReviewTestStatus.reworded => ReviewTestStatus.reworded,
    wire.ReviewTestStatus.regrouped => ReviewTestStatus.regrouped,
    wire.ReviewTestStatus.renamed => ReviewTestStatus.renamed,
    wire.ReviewTestStatus.unchanged => ReviewTestStatus.unchanged,
    wire.ReviewTestStatus.removed => ReviewTestStatus.removed,
    wire.ReviewTestStatus.unknown => null,
  };
  ReviewTestWordChange changeOf(wire.ReviewTestWordChange change) =>
      switch (change) {
        wire.ReviewTestWordChange.added => ReviewTestWordChange.added,
        wire.ReviewTestWordChange.removed => ReviewTestWordChange.removed,
        _ => ReviewTestWordChange.kept,
      };
  // Each call's index among those kept, a call left out taking those it
  // holds with it.
  final kept = <int, int>{};
  final calls = <ReviewTestCall>[];
  for (final (at, call) in file.calls.indexed) {
    final kind = kindOf(call.kind);
    final status = statusOf(call.status);
    final parent = call.parent;
    if (kind == null ||
        status == null ||
        (parent != null && !kept.containsKey(parent))) {
      continue;
    }
    kept[at] = calls.length;
    calls.add(
      ReviewTestCall(
        key: call.key,
        parent: parent == null ? null : kept[parent],
        kind: kind,
        status: status,
        title: call.title,
        sentence: call.sentence,
        was: call.was,
        words: switch (call.words) {
          final words? => List.unmodifiable([
            for (final word in words)
              (word: word.word, change: changeOf(word.change)),
          ]),
          null => null,
        },
        leaves: switch (call.leaves) {
          final leaves? => List.unmodifiable(leaves),
          null => null,
        },
        expects: call.expects,
        setsUp: call.setsUp,
        line: call.line,
        end: call.end,
        oldLine: call.oldLine,
        oldEnd: call.oldEnd,
        added: call.added,
        removed: call.removed,
        ownAdded: call.ownAdded,
        ownRemoved: call.ownRemoved,
        parts: List.unmodifiable(call.parts),
      ),
    );
  }
  return ReviewTestFile(
    path: file.path,
    added: file.added,
    reworded: file.reworded,
    regrouped: file.regrouped,
    removed: file.removed,
    calls: List.unmodifiable(calls),
    outside: List.unmodifiable(file.outside),
  );
}

ReviewState reviewStateOf(wire.ReviewState state) => ReviewState(
  head: state.head,
  seenHead: state.seenHead,
  seenAt: state.seenAt,
  // Where your last review stood on each folder's line (S200).
  seen: _reviewSeenOf(state.seen ?? const []),
  marked: Set.unmodifiable(state.marked),
  // The parts marked through a test's mark (S518): none from a server
  // before it.
  parts: Set.unmodifiable(state.parts ?? const <String>[]),
  since: List.unmodifiable(state.since),
  // What GitHub lacks (S793): none from a server before it.
  notOnGitHub: Set.unmodifiable(state.notOnGitHub ?? const <String>[]),
  files: state.files.map(_reviewRowOf),
  commits: state.commits.map(_reviewRowOf),
  changed: Set.unmodifiable(state.changed),
  // Where each note on lines stands now (S284): none from a server
  // before it, each then on its lines as written.
  places: _reviewPlacesOf(state.lines ?? const []),
  resolvedBases: Set.unmodifiable(state.resolvedBases ?? const <String>[]),
  box: _reviewBoxOf(state.box),
  // Ask an agent's box (S567): none from a server before it.
  ask: state.ask,
  // What of GitHub's comments you've seen (A763): null from a server before
  // it, which tells none as new.
  gitHubSeenAt: state.gitHubSeenAt,
);

/// [held], where a review stands, as [move] moves it (S626): the changes and
/// parts it marks or takes back, by their ids; each row that moved, in its
/// key's place; and each list it tells whole. What it doesn't tell is
/// [held]'s own, its rows, marks and lists the objects they were, so that
/// what reads them by identity builds nothing again.
ReviewState reviewStateMoved(ReviewState held, wire.ReviewStateMove move) =>
    _reviewStateMoved(
      held,
      move,
      files: held.files.withRows,
      commits: held.commits.withRows,
    );

/// [held] as [move] moves it ([reviewStateMoved]), its rows with those that
/// moved as [files] and [commits] place them: in their keys' places, or over
/// a new head's (S665).
ReviewState _reviewStateMoved(
  ReviewState held,
  wire.ReviewStateMove move, {
  required ReviewRows Function(Iterable<ReviewRow> moved) files,
  required ReviewRows Function(Iterable<ReviewRow> moved) commits,
}) => ReviewState(
  head: move.head,
  seenHead: move.seenHead,
  seenAt: move.seenAt,
  seen: switch (move.seen) {
    final seen? => _reviewSeenOf(seen),
    null => held.seen,
  },
  marked: _reviewIdsMoved(held.marked, move.marked, move.unmarked),
  parts: _reviewIdsMoved(held.parts, move.parts, move.partsGone),
  since: switch (move.since) {
    final since? => List.unmodifiable(since),
    null => held.since,
  },
  notOnGitHub: switch (move.notOnGitHub) {
    final lacked? => Set.unmodifiable(lacked),
    null => held.notOnGitHub,
  },
  files: files(move.files.map(_reviewRowOf)),
  commits: commits(move.commits.map(_reviewRowOf)),
  changed: switch (move.changed) {
    final changed? => Set.unmodifiable(changed),
    null => held.changed,
  },
  places: switch (move.lines) {
    final lines? => _reviewPlacesOf(lines),
    null => held.places,
  },
  resolvedBases: switch (move.resolvedBases) {
    final bases? => Set.unmodifiable(bases),
    null => held.resolvedBases,
  },
  box: _reviewBoxOf(move.box),
  ask: move.ask,
  gitHubSeenAt: move.gitHubSeenAt,
);

/// [held] with [come] and without [gone], ids of changes or of parts: itself
/// when neither names any.
Set<String> _reviewIdsMoved(
  Set<String> held,
  List<String> come,
  List<String> gone,
) => come.isEmpty && gone.isEmpty
    ? held
    : UnmodifiableSetView(
        {...held}
          ..addAll(come)
          ..removeAll(gone),
      );

/// [row] of a review's files or commits as its list draws it: one of a group
/// the app doesn't know yet stands to review.
ReviewRow _reviewRowOf(wire.ReviewRow row) => ReviewRow(
  key: row.key,
  group: switch (row.group) {
    wire.ReviewGroup.waitingOnYou => ReviewGroup.waitingOnYou,
    wire.ReviewGroup.reviewed => ReviewGroup.reviewed,
    wire.ReviewGroup.generated => ReviewGroup.generated,
    _ => ReviewGroup.toReview,
  },
  changes: row.changes,
  marked: row.marked,
);

/// Where your last review stood on each folder's line (S200), of [seen].
List<ReviewSeen> _reviewSeenOf(List<wire.ReviewSeen> seen) =>
    List.unmodifiable([
      for (final each in seen)
        ReviewSeen(
          folderKey: each.folder,
          head: each.head,
          after: each.after,
          at: each.at,
        ),
    ]);

/// Where each note on lines stands now (S284), by its id, of [lines].
Map<String, ReviewNotePlace> _reviewPlacesOf(
  List<wire.ReviewNoteLines> lines,
) => Map.unmodifiable({
  for (final each in lines)
    each.note: (path: each.path, side: codeSideOf(each.side)),
});

/// Your last choice for a review's GitHub threads' boxes (S492): Note from a
/// server before it, and for a kind the app doesn't know yet.
ReviewBox _reviewBoxOf(wire.ReviewBox? box) => switch (box) {
  wire.ReviewBox.comment => ReviewBox.comment,
  _ => ReviewBox.note,
};

/// What you haven't posted on one PR or one issue, as its project's Unposted
/// lists it (S709); null for a kind the app doesn't know. One whose state
/// nothing has read since stands as an open one does, with nothing said of it.
Unposted? unpostedOf(wire.UnpostedRow row) {
  final kind = switch (row.kind) {
    wire.UnpostedKind.review => UnpostedKind.review,
    wire.UnpostedKind.reply => UnpostedKind.reply,
    wire.UnpostedKind.unknown => null,
  };
  if (kind == null) return null;
  return Unposted(
    key: row.key,
    kind: kind,
    repository: row.repository,
    number: row.number,
    title: row.title,
    author: row.author,
    avatarUrl: row.avatarUrl,
    byYou: row.byYou,
    state: switch (row.state) {
      wire.UnpostedState.merged => UnpostedState.merged,
      wire.UnpostedState.closed => UnpostedState.closed,
      wire.UnpostedState.open ||
      wire.UnpostedState.unknown => UnpostedState.open,
    },
    posts: row.posts,
    page: switch (row.pageId) {
      final page? => PageId(page),
      null => null,
    },
    comments: row.comments,
    replies: row.replies,
    summary: row.summary,
    begun: row.begun,
    begunComments: row.begunComments,
    words: row.words,
    writtenAt: row.writtenAt,
    byChat: switch (row.byChatId) {
      final chat? => ChatId(chat),
      null => null,
    },
    by: row.by,
    inBox: row.inBox,
    comment: row.comment ?? false,
  );
}

/// [row] of a project's work as its Code lists it (S130): null for a kind
/// the app doesn't know yet; one of a group it doesn't know stands to
/// review. Why it waits comes with S131, as a review's page says it too
/// ([workWaitsOf]; A188).
WorkRow? workRowOf(wire.WorkRow row) {
  final kind = switch (row.kind) {
    wire.WorkRowKind.chat => WorkKind.chat,
    wire.WorkRowKind.team => WorkKind.team,
    wire.WorkRowKind.pr => WorkKind.pr,
    wire.WorkRowKind.branch => WorkKind.branch,
    _ => null,
  };
  if (kind == null) return null;
  return WorkRow(
    key: row.key,
    kind: kind,
    chat: ChatId(row.chatId),
    page: switch (row.pageId) {
      final page? => PageId(page),
      null => null,
    },
    faces: List.unmodifiable([for (final face in row.faces) ChatId(face)]),
    folders: List.unmodifiable([
      for (final folder in row.folders)
        WorkFolder(
          name: folder.name,
          branch: folder.branch,
          uncommitted: folder.uncommitted,
        ),
    ]),
    units: List.unmodifiable(row.units),
    inFlight: row.inFlight,
    landedToday: row.landedToday,
    title: row.title,
    files: row.files,
    added: row.added,
    removed: row.removed,
    at: row.at,
    group: _workGroupOf(row.group) ?? ReviewGroup.toReview,
    waits: workWaitsOf(row.waits),
    // A close the app doesn't know yet leaves it open, as before S291.
    closed: switch (row.closed) {
      wire.ReviewClose.merged => ReviewClose.merged,
      wire.ReviewClose.closed => ReviewClose.closed,
      wire.ReviewClose.unknown || null => null,
    },
    pull: reviewPullOf(row.pull),
    closes: switch (row.closes) {
      final closes? => List.unmodifiable([
        for (final issue in closes)
          WorkIssue(
            repository: issue.repository,
            number: issue.number,
            title: issue.title,
            open: issue.open,
          ),
      ]),
      null => null,
    },
    member: switch (row.memberChatId) {
      final member? => ChatId(member),
      null => null,
    },
    unitRows: List.unmodifiable([
      for (final unit in row.unitRows ?? const <wire.WorkUnit>[])
        WorkUnit(
          name: unit.name,
          title: unit.title,
          member: switch (unit.memberChatId) {
            final member? => ChatId(member),
            null => null,
          },
          status: unitStatusOf(unit.status),
          checks: switch (unit.checks) {
            final checks? => PullChecks(
              checks: checks,
              runningChecks: unit.runningChecks ?? 0,
            ),
            null => null,
          },
          waits: workWaitsOf(unit.waits),
        ),
    ]),
    moreUnits: row.moreUnits ?? 0,
  );
}

/// [group], of a project's work; null for none told, and for one the app
/// doesn't know yet.
ReviewGroup? _workGroupOf(wire.ReviewGroup? group) => switch (group) {
  wire.ReviewGroup.waitingOnYou => ReviewGroup.waitingOnYou,
  wire.ReviewGroup.toReview => ReviewGroup.toReview,
  wire.ReviewGroup.reviewed => ReviewGroup.reviewed,
  _ => null,
};

/// [pull], a review's pull request as its card in the chat and its row in Work
/// say it (S1022): its checks once they're known; null for none told, and for
/// one in a state the app doesn't know yet.
ReviewPull? reviewPullOf(wire.ReviewPull? pull) {
  final state = _pullStateOf(pull?.state);
  if (pull == null || state == null) return null;
  return ReviewPull(
    state: state,
    checks: switch (pull.checks) {
      final checks? => PullChecks(
        checks: checks,
        runningChecks: pull.runningChecks ?? 0,
        failedChecks: pull.failedChecks ?? 0,
        cancelledChecks: pull.cancelledChecks ?? 0,
        failingCheck: pull.failingCheck,
      ),
      null => null,
    },
    move: pull.move,
    yourMove: pull.onYou,
    approved: pull.approved,
  );
}

/// [status] of a unit as the window knows it, one it doesn't know yet as
/// other: a state's unit's (S102) and a team's review's (S131).
UnitStatus unitStatusOf(wire.UnitStatus status) =>
    UnitStatus.values.where((each) => each.name == status.name).firstOrNull ??
    UnitStatus.other;

/// [unit] of a coordinator's team as its state draws it (S102), a status or
/// a step the window doesn't know yet as other, a move of its review with
/// the reviewers its text names (S395).
StateUnit stateUnitOf(wire.StateUnit unit) => StateUnit(
  name: unit.name,
  title: unit.title,
  kind: switch (unit.kind) {
    wire.StateItemKind.feature => StateKind.feature,
    wire.StateItemKind.fix => StateKind.fix,
    _ => StateKind.other,
  },
  member: unit.member,
  reviewer: unit.reviewer,
  status: unitStatusOf(unit.status),
  afterLand: unit.afterLand,
  heldUntil: unit.heldUntil,
  goesInWith: unit.goesInWith,
  reports: unit.reports ?? false,
  place: unit.place,
  turn: unit.turn,
  item: unit.item,
  steps: List.unmodifiable([
    for (final step in unit.steps)
      UnitStep(
        at: step.at,
        kind:
            UnitStepKind.values
                .where((kind) => kind.name == step.kind.name)
                .firstOrNull ??
            UnitStepKind.other,
        by: step.by,
        round: step.round,
        reviewMove: step.kind == wire.UnitStepKind.moved
            ? reviewMoveIn(step.text)
            : null,
      ),
  ]),
);

/// [land] of a coordinator's land queue as its state draws it (S367), a
/// kind the window doesn't know yet as other.
StateLand stateLandOf(wire.StateLand land) => StateLand(
  key: land.key,
  units: List.unmodifiable([
    for (final unit in land.units)
      StateLandUnit(
        name: unit.name,
        title: unit.title,
        kind: switch (unit.kind) {
          wire.StateItemKind.feature => StateKind.feature,
          wire.StateItemKind.fix => StateKind.fix,
          _ => StateKind.other,
        },
      ),
  ]),
  checking: land.checking,
  checkingAt: land.checkingAt,
  quietSince: land.quietSince,
  queuedAt: land.queuedAt,
);

/// [lands], a coordinator's land queue as the server sends it, in its
/// order; none from a server before S367.
List<StateLand> stateLandsOf(List<wire.StateLand>? lands) => List.unmodifiable([
  for (final land in lands ?? const []) stateLandOf(land),
]);

/// [block] of a chat's state as the window shows it, its members by their
/// chats, and each entry of its thread the window knows the kind of.
StateBlock stateBlockOf(wire.StateBlockView block) => StateBlock(
  id: block.block,
  title: block.title,
  members: List.unmodifiable([
    for (final member in block.members)
      Member(chat: ChatId(member.chatId), name: member.name),
  ]),
  lines: List.unmodifiable([
    for (final line in block.lines)
      StateLine(
        version: line.version,
        text: line.text,
        at: line.at,
        unit: line.unit,
      ),
  ]),
  changedAt: block.changedAt,
  droppedAt: block.droppedAt,
  thread: List.unmodifiable([
    for (final entry in block.thread) ?stateEntryOf(entry),
  ]),
  kind: switch (block.kind) {
    wire.StateItemKind.feature => StateKind.feature,
    wire.StateItemKind.fix => StateKind.fix,
    wire.StateItemKind.fact => StateKind.fact,
    wire.StateItemKind.flag => StateKind.flag,
    _ => StateKind.other,
  },
  upNext: block.upNext,
  waits: switch (block.waits) {
    final waits? => StateWait(
      decision: DecisionId(waits.decisionId),
      question: waits.question,
    ),
    null => null,
  },
  version: block.version,
  news: switch (block.news) {
    final news? => StateNews(
      finished: news.finished,
      lines: List.unmodifiable([
        for (final line in news.lines)
          StateLine(
            version: line.version,
            text: line.text,
            at: line.at,
            unit: line.unit,
          ),
      ]),
    ),
    null => null,
  },
);

/// [entry] of a block's thread; null for a kind the app doesn't know yet.
StateEntry? stateEntryOf(wire.StateEntry entry) {
  final kind = switch (entry.kind) {
    wire.StateEntryKind.question => StateEntryKind.question,
    wire.StateEntryKind.answer => StateEntryKind.answer,
    _ => null,
  };
  if (kind == null) return null;
  return StateEntry(
    id: entry.id,
    kind: kind,
    question: entry.question,
    text: entry.text,
    images: List.unmodifiable(entry.images ?? const <String>[]),
    chips: messageChipsOf(entry.chips),
    at: entry.at,
    sendId: entry.sendId,
  );
}

/// [account] as the window reads where the machine stands with its Ruddr
/// account (S418): its link and when that ends while signing in; the plan
/// its account holds, as the server words it, its email and when that
/// ends, while signed in, with that plan as the R reads it
/// ([heldPlanOf]; S419). A stage the app doesn't know, or signing
/// in with no link, reads as [AccountUnknown]: no reading (SPEC §12.1).
Account accountOf(wire.RuddrAccount account) => switch (account) {
  wire.RuddrAccount(stage: wire.RuddrAccountStage.signedOut) =>
    const SignedOut(),
  wire.RuddrAccount(
    stage: wire.RuddrAccountStage.signingIn,
    :final link?,
    :final linkEndsAt?,
  ) =>
    SigningIn(link: link, endsAt: linkEndsAt),
  wire.RuddrAccount(stage: wire.RuddrAccountStage.signedIn) => SignedIn(
    id: account.account?.uuid,
    plan: account.plan,
    email: account.email,
    until: account.until,
    held: switch (account.planHeld) {
      final held? => heldPlanOf(held),
      null => null,
    },
    looksForPlan: account.looksForPlan,
  ),
  _ => const AccountUnknown(),
};

/// [told] as the app keeps it, a [wire.PauseAllTold.returning] chat by its
/// id; its switch null from a server that has S699 and not S700, whether it
/// compacts first from one before S708, and whom it holds and would take from
/// one before S771.
PauseAllTold pauseAllToldOf(wire.PauseAllTold told) => PauseAllTold(
  holds: told.holds?.map(ChatId.new).toList(),
  takes: told.takes?.map(ChatId.new).toList(),
  stopsBy: told.stopsBy,
  returning: [for (final chat in told.returning) ChatId(chat)],
  restartedAt: told.restartedAt,
  resumesAfterRestart: told.resumesAfterRestart,
  compactFirst: told.compactFirst,
);

/// [ask], whether the server asks you for a star (S642), as the card and
/// the R read it.
StarAsk starAskOf(wire.StarAsk ask) =>
    StarAsk(login: ask.login, asks: ask.asks, starred: ask.starred);

/// [outcome], what came of a star you gave (S642). A word the app doesn't
/// know reads as refused, which opens Ruddr's page on GitHub.
StarOutcome starOutcomeOf(wire.StarOutcome outcome) => switch (outcome) {
  wire.StarOutcome.starred => StarOutcome.starred,
  wire.StarOutcome.noLogin => StarOutcome.noLogin,
  wire.StarOutcome.refused || wire.StarOutcome.unknown => StarOutcome.refused,
};

/// [plan], the plan an account holds as Ruddr's cloud gives it (S419), as
/// the R reads it. A plan, a way of holding it or a status the app doesn't
/// know, which a later cloud adds, reads as no known plan: none (SPEC
/// §12.1). A cycle it doesn't know reads as none.
HeldPlan? heldPlanOf(wire.MachinePlan plan) {
  final name = switch (plan.plan) {
    wire.MachinePlanName.anywhere => PlanName.anywhere,
    wire.MachinePlanName.unknown => null,
  };
  final through = switch (plan.through) {
    wire.MachinePlanHolding.subscription => PlanHolding.subscription,
    wire.MachinePlanHolding.grant => PlanHolding.grant,
    wire.MachinePlanHolding.admin => PlanHolding.admin,
    wire.MachinePlanHolding.unknown => null,
  };
  final status = switch (plan.status) {
    wire.MachinePlanStatus.trialing => PlanStatus.trialing,
    wire.MachinePlanStatus.active => PlanStatus.active,
    wire.MachinePlanStatus.pastDue => PlanStatus.pastDue,
    wire.MachinePlanStatus.cancelAhead => PlanStatus.cancelAhead,
    wire.MachinePlanStatus.ended => PlanStatus.ended,
    wire.MachinePlanStatus.unknown => null,
  };
  if (name == null || through == null || status == null) return null;
  return HeldPlan(
    plan: name,
    cycle: switch (plan.cycle) {
      wire.MachinePlanCycle.monthly => PlanCycle.monthly,
      wire.MachinePlanCycle.yearly => PlanCycle.yearly,
      wire.MachinePlanCycle.unknown || null => null,
    },
    through: through,
    status: status,
    until: plan.until,
    trialEndsAt: plan.trialEndsAt,
    nextCharge: switch (plan.nextCharge) {
      final charge? => (
        at: charge.at,
        amount: charge.total.amount,
        currency: charge.total.currency,
      ),
      null => null,
    },
    declinedAt: plan.declinedAt,
  );
}

/// [trouble] as the foot and Machine say it (S749), or null for none, or
/// for a kind the app doesn't know.
DiskTrouble? diskTroubleOf(wire.DiskTrouble? trouble) {
  final kind = switch (trouble?.kind) {
    wire.DiskTroubleKind.low => DiskTroubleKind.low,
    wire.DiskTroubleKind.full => DiskTroubleKind.full,
    wire.DiskTroubleKind.refuses => DiskTroubleKind.refuses,
    wire.DiskTroubleKind.unknown || null => null,
  };
  if (trouble == null || kind == null) return null;
  return DiskTrouble(
    kind: kind,
    since: trouble.since,
    drive: trouble.drive,
    left: trouble.left,
    growsHere: trouble.growsHere ?? false,
  );
}

/// [awake] as Machine says it (S892), or null from a server before it. A pick
/// the app doesn't know, a later one's, reads as where it starts.
MachineAwake? machineAwakeOf(wire.MachineAwake? awake) => awake == null
    ? null
    : MachineAwake(
        pick: switch (awake.pick) {
          wire.AwakePick.working || wire.AwakePick.unknown => AwakePick.working,
          wire.AwakePick.always => AwakePick.always,
          wire.AwakePick.never => AwakePick.never,
        },
        wanted: awake.wanted,
        held: awake.held,
        onBattery: awake.onBattery,
        working: awake.working,
        waiting: awake.waiting,
        resuming: awake.resuming,
        resumesAt: awake.resumesAt,
        awakeSince: awake.awakeSince,
      );

/// [pick] as `machine.setAwakePick` takes it.
wire.AwakePick wireAwakePickOf(AwakePick pick) => switch (pick) {
  AwakePick.working => wire.AwakePick.working,
  AwakePick.always => wire.AwakePick.always,
  AwakePick.never => wire.AwakePick.never,
};

/// [held] as `machine.awakeHeld` takes it.
wire.AwakeHeld wireAwakeHeldOf(AwakeHeld held) =>
    wire.AwakeHeld(held: held.held, onBattery: held.onBattery);

/// [machine] as the status bar and its panels show it (SPEC §23), each of
/// its windows as [usageWindowOf] reads it, what the server heard of each
/// agent (S145), the subscriptions of each that takes them (S383), why
/// Windows' figures stopped (S270), its proxy's port (S375), and the name
/// a phone calls it (S448).
Machine machineOf(wire.Machine machine) => Machine(
  cpu: machine.cpu,
  ramTotal: machine.ramTotal,
  ramUsed: machine.ramUsed,
  wslHolds: machine.wslHolds,
  diskTotal: machine.diskTotal,
  diskFree: machine.diskFree,
  diskName: machine.diskName,
  wslDiskHolds: machine.wslDiskHolds,
  diskUnread: machine.diskUnread,
  windowsDrive: switch (machine.windowsDrive) {
    final drive? => MachineDrive(
      name: drive.name,
      total: drive.total,
      free: drive.free,
    ),
    null => null,
  },
  diskTrouble: diskTroubleOf(machine.diskTrouble),
  fileWatchers: switch (machine.fileWatchers) {
    wire.AccountWatchers(:final held, :final most) => AccountWatchers(
      held: held,
      most: most,
    ),
    null => null,
  },
  awake: machineAwakeOf(machine.awake),
  remaining: List.unmodifiable([
    for (final window in machine.remaining ?? const <wire.UsageWindow>[])
      ?usageWindowOf(window),
  ]),
  providers: List.unmodifiable([
    for (final reading in machine.providers ?? const <wire.ProviderReading>[])
      ?providerReadingOf(reading),
  ]),
  subscriptions: List.unmodifiable([
    for (final reading in machine.providers ?? const <wire.ProviderReading>[])
      if (reading.vendor case final vendor?) ...[
        for (final subscription
            in reading.subscriptions ?? const <wire.ProviderSubscription>[])
          ?subscriptionOf(subscription, vendor: kindOf(vendor)),
        for (final subscription
            in reading.loginSubscriptions ??
                const <wire.ProviderSubscription>[])
          ?subscriptionOf(
            subscription,
            vendor: kindOf(vendor),
            readApart: subscription.id != null,
          ),
      ],
  ]),
  host: machine.host,
  name: machine.name,
  os: machine.os,
  vm: machine.vm,
  holders: switch (machine.holders) {
    final holders? => List.unmodifiable([
      for (final holder in holders) ?machineHolderOf(holder),
    ]),
    null => null,
  },
  wslDistro: machine.wslDistro,
  coreAnswers: machine.coreAnswers,
  coreFailure: machine.coreFailure,
  windowsStopped: machine.windowsStopped,
  proxyPort: machine.proxyPort,
  // Each gap's agent, what Ruddr adds, the agents' logins and the kinds of
  // account they sign in with (S580; A459): a server before S580 tells
  // none, and its first start goes on as before them.
  missing: List.unmodifiable([
    for (final gap in machine.missing ?? const <wire.MachineGap>[])
      MachineGap(
        what: gap.what,
        words: gap.words,
        agent: switch (gap.agent) {
          final agent? => kindOf(agent),
          null => null,
        },
      ),
  ]),
  adding: switch (machine.adding) {
    final adding? => MachineAdding(
      adding.what,
      failed: adding.failed,
      attempt: adding.attempt,
    ),
    null => null,
  },
  // Its agents' own answers; a server from before S864 has [signedOut] alone.
  signedOut: switch (machine.signIns) {
    final answers? => List.unmodifiable([
      for (final each in answers)
        if (each.signedIn == false) kindOf(each.agent),
    ]),
    null => switch (machine.signedOut) {
      final out? => List.unmodifiable([for (final kind in out) kindOf(kind)]),
      null => null,
    },
  },
  signInUnread: List.unmodifiable([
    for (final each in machine.signIns ?? const <wire.AgentSignIn>[])
      if (each.signedIn == null)
        AgentSignInUnread(kindOf(each.agent), why: each.why),
  ]),
  signingIn: switch (machine.signingIn) {
    final kind? => kindOf(kind),
    null => null,
  },
  signInWays: List.unmodifiable([
    for (final way in machine.signInWays ?? const <wire.AgentSignInWay>[])
      AgentSignInWay(agent: kindOf(way.agent), id: way.id, name: way.name),
  ]),
);

/// [event] as Pair a phone shows it (S448; phone.md, *On your own Wi-Fi*):
/// a code, its letters alone as you type them, with when it ends and its
/// QR's port, key, the server's EndpointId (S477; A331), none from a
/// server that holds none, and the pairing ticket ruddr.sh took (S480;
/// A332), none while it took none; or the phone that paired, on the system
/// its claim named. Null for a kind the app doesn't know (SPEC §12.1), and
/// for a code that comes without the listener's port or key, which no QR
/// shows (the coordinator on A308, 1).
PhonePairing? phonePairingOf(wire.PhonePairingEvent event) => switch (event) {
  wire.PhonePairingEvent(
    kind: wire.PhonePairingEventKind.code,
    code: wire.PairingQr(
      :final code,
      :final endsAt,
      :final port?,
      :final key?,
      :final endpointId,
      :final ticket,
    )?,
  ) =>
    PairingOffer(
      code: code.replaceAll('-', ''),
      endsAt: endsAt,
      port: port,
      key: key,
      endpointId: endpointId,
      ticket: ticket,
    ),
  wire.PhonePairingEvent(kind: wire.PhonePairingEventKind.paired) =>
    PhonePaired(
      system: switch (event.platform) {
        wire.DevicePlatform.android => 'Android',
        wire.DevicePlatform.iOS => 'iOS',
        _ => null,
      },
    ),
  _ => null,
};

/// The phones [event] tells, for Pair a phone's panel, each by its model, or
/// by its kind of phone until its app told it (S574); null for a kind the app
/// doesn't know (SPEC §12.1).
List<PairedPhone>? pairedPhonesOf(wire.PairedPhonesEvent event) =>
    switch (event) {
      wire.PairedPhonesEvent(
        kind: wire.PairedPhonesEventKind.phones,
        :final phones?,
      ) =>
        [
          for (final phone in phones)
            PairedPhone(
              id: phone.id,
              name:
                  phone.model ??
                  switch (phone.platform) {
                    wire.DevicePlatform.iOS => 'iPhone',
                    _ => 'Android phone',
                  },
              here: phone.here,
              lastHere: phone.lastHereAt,
            ),
        ],
      _ => null,
    };

/// [holder] as the Machine panel shows it, or null for one of a group or a
/// kind the app doesn't know, or an agent with no chat (SPEC §12.1).
MachineHolder? machineHolderOf(wire.MachineHolder holder) {
  final group = switch (holder.group) {
    wire.MachineGroup.work => MachineGroup.work,
    wire.MachineGroup.ruddr => MachineGroup.ruddr,
    wire.MachineGroup.other => MachineGroup.other,
    wire.MachineGroup.held => MachineGroup.held,
    wire.MachineGroup.unknown => null,
  };
  final kind = switch (holder.kind) {
    wire.MachineHolderKind.agent when holder.chatId != null => HolderKind.agent,
    wire.MachineHolderKind.app => HolderKind.app,
    wire.MachineHolderKind.pages => HolderKind.pages,
    wire.MachineHolderKind.server => HolderKind.server,
    wire.MachineHolderKind.other => HolderKind.other,
    wire.MachineHolderKind.cache => HolderKind.cache,
    _ => null,
  };
  if (group == null || kind == null) return null;
  return MachineHolder(
    group: group,
    kind: kind,
    inVm: holder.inVm,
    chat: switch (holder.chatId) {
      final id? => ChatId(id),
      null => null,
    },
    memory: holder.memory,
    cpu: holder.cpu,
    processes: holder.processes,
    parts: List.unmodifiable([
      for (final part in holder.parts ?? const <wire.MachinePart>[])
        ?machinePartOf(part),
    ]),
  );
}

/// [part] as its holder's row opens to it (S163), or null for one of a
/// kind the app doesn't know (SPEC §12.1).
MachinePart? machinePartOf(wire.MachinePart part) {
  final kind = switch (part.kind) {
    wire.MachinePartKind.agent => MachinePartKind.agent,
    wire.MachinePartKind.tests => MachinePartKind.tests,
    wire.MachinePartKind.builds => MachinePartKind.builds,
    wire.MachinePartKind.languageServers => MachinePartKind.languageServers,
    wire.MachinePartKind.tools => MachinePartKind.tools,
    wire.MachinePartKind.landChecks => MachinePartKind.landChecks,
    wire.MachinePartKind.server => MachinePartKind.server,
    wire.MachinePartKind.hc => MachinePartKind.hc,
    wire.MachinePartKind.other => MachinePartKind.other,
    wire.MachinePartKind.unknown => null,
  };
  if (kind == null) return null;
  return MachinePart(
    kind: kind,
    memory: part.memory,
    cpu: part.cpu,
    processes: part.processes,
    commands: List.unmodifiable(part.commands),
    units: List.unmodifiable(part.units),
    reviews: List.unmodifiable(part.reviews),
    folders: List.unmodifiable(part.folders),
  );
}

/// [parts] as a worktree's row opens to them (S163), those of a kind the
/// app doesn't know left out (SPEC §12.1); null when it couldn't be split.
List<DiskPart>? diskPartsOf(List<wire.DiskPart>? parts) => switch (parts) {
  final parts? => List.unmodifiable([
    for (final part in parts)
      if (switch (part.kind) {
            wire.DiskPartKind.scratch => DiskPartKind.scratch,
            wire.DiskPartKind.buildOutputs => DiskPartKind.buildOutputs,
            wire.DiskPartKind.toolCaches => DiskPartKind.toolCaches,
            wire.DiskPartKind.source => DiskPartKind.source,
            wire.DiskPartKind.untracked => DiskPartKind.untracked,
            wire.DiskPartKind.otherIgnored => DiskPartKind.otherIgnored,
            wire.DiskPartKind.gitHistory => DiskPartKind.gitHistory,
            wire.DiskPartKind.unknown => null,
          }
          case final kind?)
        DiskPart(
          kind: kind,
          size: part.size,
          names: List.unmodifiable(part.names),
          count: part.count,
        ),
  ]),
  null => null,
};

/// [disk] as the Machine panel's Disk shows it (S144).
DiskReading diskReadingOf(wire.DiskReading disk) => DiskReading(
  at: disk.at,
  diskName: disk.diskName,
  projects: List.unmodifiable([
    for (final project in disk.projects)
      ProjectDisk(
        project: ProjectId(project.projectId),
        folder: project.folder,
        folderParts: diskPartsOf(project.folderParts),
        folderUsedAt: project.folderUsedAt,
        worktrees: List.unmodifiable([
          for (final worktree in project.worktrees)
            WorktreeDisk(
              path: worktree.path,
              branch: worktree.branch,
              size: worktree.size,
              parts: diskPartsOf(worktree.parts),
              usedAt: worktree.usedAt,
            ),
        ]),
        checkouts: project.checkouts,
        checkoutCount: project.checkoutCount,
        scratchpads: project.scratchpads,
        scratchpadFolders: project.scratchpadFolders,
        // Each agent's, as the server names them for any agent (S180),
        // else Claude's and Codex's as it named them before.
        sessions: switch (project.agentSessions) {
          final each? => sumOf([for (final agent in each) agent.bytes]),
          null => sumOf([project.claudeSessions, project.codexSessions]),
        },
      ),
  ]),
  ruddr: disk.ruddr,
  vmOther: disk.wslOther,
  hostOther: disk.windowsOther,
  vmFree: disk.wslFree,
  other: disk.other,
);

/// [reading] as Providers shows it, whatever its agent (other-agents.md,
/// *Usage, read alike*), how its usage stands with it (S285, S286), or null
/// for one that names none. A state the app doesn't know reads as none, as
/// not read yet (SPEC §12.1).
ProviderReading? providerReadingOf(wire.ProviderReading reading) =>
    switch (reading.vendor) {
      final vendor? => ProviderReading(
        vendor: kindOf(vendor),
        readAt: reading.readAt,
        resetsLeft: reading.resetsLeft,
        firstResetExpires: reading.firstResetExpiresAt,
        state: switch (reading.state) {
          wire.ProviderReadState.read => ProviderReadState.read,
          wire.ProviderReadState.failed => ProviderReadState.failed,
          wire.ProviderReadState.notHere => ProviderReadState.notHere,
          wire.ProviderReadState.unknown || null => null,
        },
        failure: reading.failure,
        failedAt: reading.failedAt,
        refused: List.unmodifiable([
          for (final each
              in reading.refusedSubscriptions ??
                  const <wire.ProviderSubscription>[])
            if ((each.id, each.name) case (final id?, final name?))
              (
                id: id,
                name: name,
                plan: planOf(each.plan),
                status: each.refusedWith,
              ),
        ]),
      ),
      null => null,
    };

/// [vendor]'s [subscription] as Providers shows it (S203, S383), or null
/// for one with no name: Main, the stored login, the one with no id; its
/// windows as [usageWindowOf] reads them; [readApart] for one read under
/// its own login file, apart from its agent's account (S319); the window
/// out of it as the server names it (S421), and until when each model's
/// own week holds it out (A378).
Subscription? subscriptionOf(
  wire.ProviderSubscription subscription, {
  required AgentKind vendor,
  bool readApart = false,
}) {
  final name = subscription.name;
  if (name == null) return null;
  return Subscription(
    vendor: vendor,
    name: name,
    id: subscription.id,
    login: subscription.id == null,
    readApart: readApart,
    windows: List.unmodifiable([
      for (final window in subscription.windows ?? const <wire.UsageWindow>[])
        ?usageWindowOf(window),
    ]),
    readAt: subscription.readAt,
    chats: subscription.chats ?? 0,
    tokenEnds: subscription.tokenEndsAt,
    outUntil: subscription.outUntil,
    weekOutUntil: subscription.weekOutUntil,
    weekOutWindow: switch (subscription.weekOutWindow) {
      wire.RoomWindow.month => RoomWindow.month,
      // Its week, by its kind or a limit of no known window's; and the
      // week from a server before S421, whose cards named Claude's alone,
      // or one a newer server names.
      wire.RoomWindow.week ||
      wire.RoomWindow.unknown ||
      null => RoomWindow.week,
    },
    // None from a server before A378.
    modelsOutUntil: Map.unmodifiable(subscription.modelsOutUntil ?? const {}),
    startsNew: subscription.startsNew ?? false,
    plan: planOf(subscription.plan),
    lookingSince: subscription.lookingSince,
    lookedAt: subscription.lookedAt,
    unconfirmedSince: subscription.unconfirmedSince,
    broughtAt: subscription.broughtAt,
  );
}

/// Claude's [plan] as the wire carries it (S222): none unset, or for one a
/// newer server names.
SubscriptionPlan? planOf(wire.SubscriptionPlan? plan) => switch (plan) {
  wire.SubscriptionPlan.pro => SubscriptionPlan.pro,
  wire.SubscriptionPlan.max => SubscriptionPlan.max,
  wire.SubscriptionPlan.ultra => SubscriptionPlan.ultra,
  wire.SubscriptionPlan.unknown || null => null,
};

/// [plan] as the server takes it (S222): Claude's, set on a token's row;
/// Grok's and Codex's, read as its tier and never set (S411, A449), as one
/// it doesn't know.
wire.SubscriptionPlan wirePlanOf(SubscriptionPlan plan) => switch (plan) {
  SubscriptionPlan.pro => wire.SubscriptionPlan.pro,
  SubscriptionPlan.max => wire.SubscriptionPlan.max,
  SubscriptionPlan.ultra => wire.SubscriptionPlan.ultra,
  SubscriptionPlan.grokPlus ||
  SubscriptionPlan.grokPremium ||
  SubscriptionPlan.grokSuper ||
  SubscriptionPlan.grokUltra ||
  SubscriptionPlan.codexPlus ||
  SubscriptionPlan.codexBusiness ||
  SubscriptionPlan.codexEnterprise ||
  SubscriptionPlan.codexEdu => wire.SubscriptionPlan.unknown,
};

/// [window] as the window shows it, whatever its agent (other-agents.md,
/// *Usage, read alike*), its kind read from its length: one of its own name
/// is a model's or a pool's; one with none, its agent's five hours, its
/// week, or another of its length; one whose length the server didn't
/// give, of the kind it says. Null for one it can't show: with no agent,
/// no share, or neither a name nor a length.
UsageWindow? usageWindowOf(wire.UsageWindow window) {
  final kind = switch ((window.name, window.minutes, window.kind)) {
    (_?, _, _) => UsageWindowKind.model,
    (null, WindowLength.fiveHours, _) ||
    (null, null, wire.UsageWindowKind.fiveHours) => UsageWindowKind.fiveHours,
    (null, WindowLength.week, _) ||
    (null, null, wire.UsageWindowKind.week) => UsageWindowKind.week,
    (null, _?, _) => UsageWindowKind.other,
    (null, null, _) => null,
  };
  final (vendor, used) = (window.vendor, window.usedPercent);
  if (vendor == null || kind == null || used == null) return null;
  return UsageWindow(
    vendor: kindOf(vendor),
    kind: kind,
    usedPercent: used,
    name: window.name,
    resetsAt: window.resetsAt,
    restartedAt: window.restartedAt,
    minutes: window.minutes,
    readAt: window.readAt,
    plan: window.plan,
    subscription: window.subscriptionId,
  );
}

/// The program [kind] names, by the server's name for it (A147): one the
/// app doesn't know yet keeps its own, which no descriptor describes.
AgentKind kindOf(wire.AgentKind kind) => AgentKind(kind.name);

/// The server's name for [kind].
wire.AgentKind wireKindOf(AgentKind kind) => wire.AgentKind.fromJson(kind.name);

/// [descriptors], the server's registry (S180's agents.descriptors, with
/// L238's program and idle rule), as the app reads each agent (A147): what
/// it can do that the app doesn't know yet is left out, and so is an agent
/// whose kind this app can't read, which it can't tell from another such:
/// a chat of one reads as an agent the registry doesn't describe.
Agents agentsOf(List<wire.AgentDescriptor> descriptors) => Agents(
  List.unmodifiable([
    for (final descriptor in descriptors)
      if (descriptor.kind != wire.AgentKind.unknown)
        AgentDescriptor(
          kind: kindOf(descriptor.kind),
          name: descriptor.name,
          program: descriptor.program,
          mark: descriptor.mark,
          can: Set.unmodifiable({
            for (final can in descriptor.can) ?agentCanOf(can),
          }),
          goalsOn: switch (descriptor.goalsOn) {
            final accounts? => Set.unmodifiable(accounts),
            null => null,
          },
          compactsWhenIdle: descriptor.compactsWhenIdle,
          skillMark: descriptor.skillMark,
          commandMark: descriptor.commandMark,
          fileMark: descriptor.fileMark,
          here: descriptor.here ?? true,
          signedIn: descriptor.signedIn ?? true,
        ),
  ]),
);

/// What [can] says an agent can do, or null for what the app doesn't know
/// or doesn't read: its permission hook's asks while it works (S385), which
/// reach it as Allow?'s cards already, and what a role leaves out on it
/// (S386), until a page draws a role's exclusions. That it keeps a goal
/// and a loop (S531) the box's ◎ offers by (A368), and that its sign-in
/// asks how first Providers' Add says (A449).
AgentCan? agentCanOf(wire.AgentCan can) => switch (can) {
  wire.AgentCan.allowHook => AgentCan.allowHook,
  wire.AgentCan.permissionHook => null,
  wire.AgentCan.questions => AgentCan.questions,
  wire.AgentCan.limitQuestion => AgentCan.limitQuestion,
  wire.AgentCan.subscriptions => AgentCan.subscriptions,
  wire.AgentCan.resets => AgentCan.resets,
  wire.AgentCan.warmCache => AgentCan.warmCache,
  wire.AgentCan.historyExpiry => AgentCan.historyExpiry,
  wire.AgentCan.queuePull => AgentCan.queuePull,
  wire.AgentCan.lists => AgentCan.lists,
  wire.AgentCan.loginSubscriptions => AgentCan.loginSubscriptions,
  wire.AgentCan.switchSavesDefault => AgentCan.switchSavesDefault,
  wire.AgentCan.launchSavesDefault => AgentCan.launchSavesDefault,
  wire.AgentCan.goals => AgentCan.goals,
  wire.AgentCan.loops => AgentCan.loops,
  wire.AgentCan.signInMenu => AgentCan.signInMenu,
  wire.AgentCan.skillsOff ||
  wire.AgentCan.toolsOff ||
  wire.AgentCan.connectorsOff ||
  wire.AgentCan.featuresOff ||
  wire.AgentCan.unknown => null,
  // It takes a chat over from another agent, and gives one up (S650,
  // S656): the card's Agent row offers it (A458).
  wire.AgentCan.takesOver => AgentCan.takesOver,
};

/// How a session brought in is coming, as the window tells it: one the
/// server can't name yet loads.
ComingIn? comingInOf(wire.ComingIn? coming) => switch (coming) {
  null => null,
  wire.ComingIn.stopping => ComingIn.stopping,
  wire.ComingIn.afterTurn => ComingIn.afterTurn,
  wire.ComingIn.onceClosed => ComingIn.onceClosed,
  wire.ComingIn.afterCoordinator => ComingIn.afterCoordinator,
  wire.ComingIn.loading || wire.ComingIn.unknown => ComingIn.loading,
};

/// [repository], one of Bring in's (S100), as the window lists it.
FoundRepository foundRepositoryOf(wire.FoundRepository repository) =>
    FoundRepository(
      name: repository.name,
      folder: repository.folder,
      projectId: switch (repository.projectId) {
        final id? => ProjectId(id),
        null => null,
      },
      agents: List.unmodifiable(repository.agents.map(foundAgentOf)),
    );

/// [agent], a session Bring in found, as the window lists it: a place the
/// server can't name is none, and a state it can't tell, not running.
FoundAgent foundAgentOf(wire.FoundAgent agent) => FoundAgent(
  kind: kindOf(agent.kind),
  session: agent.session,
  folder: agent.folder,
  via: switch (agent.via) {
    wire.FoundVia.worktree => FoundVia.worktree,
    wire.FoundVia.clone => FoundVia.clone,
    wire.FoundVia.folder => FoundVia.folder,
    wire.FoundVia.main || wire.FoundVia.unknown => FoundVia.main,
  },
  title: agent.title,
  lastActivityAt: agent.lastActivityAt,
  state: switch (agent.state) {
    wire.SessionState.runningIdle => FoundState.idle,
    wire.SessionState.runningBusy => FoundState.busy,
    wire.SessionState.open => FoundState.open,
    wire.SessionState.notRunning ||
    wire.SessionState.unknown => FoundState.notRunning,
  },
  // Where it runs as the server names it for any agent (S180), else as
  // `place` named it before: Codex Desktop by its own value there, and
  // an agent's own app by `where` alone.
  place: switch (agent.where ?? agent.place) {
    wire.FoundPlace.herdr => FoundPlace.herdr,
    wire.FoundPlace.orca => FoundPlace.orca,
    wire.FoundPlace.codexDesktop => FoundPlace.desktop,
    wire.FoundPlace.desktop when agent.where != null => FoundPlace.desktop,
    wire.FoundPlace.terminal => FoundPlace.terminal,
    wire.FoundPlace.desktop || wire.FoundPlace.unknown || null => null,
  },
  placeName: agent.placeName,
  seed: agent.avatarSeed,
);

/// The request that brings [agent] in, the app's way (S100): in its folder,
/// with the face it was listed with, named [name] when you gave it one, and
/// with [coordinator] as that chat's member.
wire.LaunchRequest bringInRequestOf(
  FoundAgent agent, {
  String? name,
  ChatId? coordinator,
}) => wire.LaunchRequest(
  kind: wireKindOf(agent.kind),
  cwd: agent.folder,
  session: agent.session,
  avatarSeed: agent.seed,
  name: name,
  coordinatorChatId: coordinator?.value,
);

/// [role] as New chat's role chip offers it: its name, and the agent its file
/// names; and as Roles and teams lists it, where it lives and whether the
/// project's own replaces it (S101).
Role roleOf(wire.AgentRole role) => Role(
  name: role.name,
  agent: kindOf(role.agent),
  // The model and effort its file names, each alone, as a new chat's third
  // chip shows them and its agent is launched with them (picker.md, *A new
  // chat*).
  model: role.model,
  effort: role.effort,
  place: placeOf(role.place),
  path: role.path,
  replaced: role.replaced,
  // What its agents leave out (S121, S124), carried untouched into what
  // the app writes of it, a duplicate included.
  skillsOff: role.skillsOff,
  toolsOff: role.toolsOff,
  connectorsOff: role.connectorsOff,
  featuresOff: role.featuresOff,
  // When its agents start fresh (S125), carried so too.
  startsFresh: startsFreshOf(role.startsFresh),
  // Its members' lane and reviewer (agents-cli/p1 2), carried so too.
  lane: role.lane,
  reviewer: role.reviewer,
);

/// [role] as the server writes it.
wire.AgentRole wireRoleOf(Role role) => wire.AgentRole(
  name: role.name,
  agent: wireKindOf(role.agent),
  model: role.model,
  effort: role.effort,
  place: wirePlaceOf(role.placed),
  path: role.path,
  replaced: role.replaced,
  skillsOff: role.skillsOff,
  toolsOff: role.toolsOff,
  connectorsOff: role.connectorsOff,
  featuresOff: role.featuresOff,
  startsFresh: switch (role.startsFresh) {
    StartsFresh.never => wire.StartsFresh.never,
    StartsFresh.onSkillsChange => wire.StartsFresh.onSkillsChange,
    StartsFresh.betweenUnits => wire.StartsFresh.betweenUnits,
    null => null,
  },
  lane: role.lane,
  reviewer: role.reviewer,
);

/// When a role's agents start fresh, as the server says it (S125); null
/// where it doesn't, or says what this app can't read, which the server
/// then keeps as its file has it.
StartsFresh? startsFreshOf(wire.StartsFresh? fresh) => switch (fresh) {
  wire.StartsFresh.never => StartsFresh.never,
  wire.StartsFresh.onSkillsChange => StartsFresh.onSkillsChange,
  wire.StartsFresh.betweenUnits => StartsFresh.betweenUnits,
  wire.StartsFresh.unknown || null => null,
};

/// Where a template lives, as the server says it; null where it doesn't.
TemplatePlace? placeOf(wire.TemplatePlace? place) => switch (place) {
  wire.TemplatePlace.project => TemplatePlace.project,
  wire.TemplatePlace.yours => TemplatePlace.yours,
  wire.TemplatePlace.unknown || null => null,
};

/// [place] as the server takes it.
wire.TemplatePlace wirePlaceOf(TemplatePlace place) => switch (place) {
  TemplatePlace.project => wire.TemplatePlace.project,
  TemplatePlace.yours => wire.TemplatePlace.yours,
};

/// [file] as Roles and teams edits it.
RoleFile roleFileOf(wire.RoleTemplate file) => RoleFile(
  role: roleOf(file.role),
  body: file.body,
  version: file.version,
  changedAt: file.changedAt,
);

/// [file] as the server writes it.
wire.RoleTemplate wireRoleFileOf(RoleFile file) => wire.RoleTemplate(
  role: wireRoleOf(file.role),
  body: file.body,
  version: file.version,
);

/// [team] as New team and Roles and teams show it.
TeamTemplate teamTemplateOf(wire.TeamTemplate team) => TeamTemplate(
  name: team.name,
  coordinator: _teamAgentOf(team.coordinator),
  members: List.unmodifiable([
    for (final member in team.members) _teamAgentOf(member),
  ]),
  about: team.about,
  place: placeOf(team.place),
  path: team.path,
  replaced: team.replaced,
  version: team.version,
  changedAt: team.changedAt,
);

TeamAgent _teamAgentOf(wire.TeamTemplateAgent agent) => TeamAgent(
  name: agent.name,
  role: agent.role,
  agent: switch (agent.agent) {
    final kind? => kindOf(kind),
    null => null,
  },
  model: agent.model,
  effort: agent.effort,
);

/// [team] as the server writes it and starts it, each agent with the face
/// New team showed it with, which the server starts its chat with and
/// never writes into a template's file (S108).
wire.TeamTemplate wireTeamOf(TeamTemplate team) => wire.TeamTemplate(
  name: team.name,
  coordinator: _wireTeamAgentOf(team.coordinator),
  members: [for (final member in team.members) _wireTeamAgentOf(member)],
  about: team.about,
  place: wirePlaceOf(team.placed),
  path: team.path,
  replaced: team.replaced,
  version: team.version,
);

wire.TeamTemplateAgent _wireTeamAgentOf(TeamAgent agent) =>
    wire.TeamTemplateAgent(
      name: agent.name,
      role: agent.role,
      agent: switch (agent.agent) {
        final kind? => wireKindOf(kind),
        null => null,
      },
      model: agent.model,
      effort: agent.effort,
      avatarSeed: agent.seed,
    );

/// [server]'s build and its changes, each the server's, as `changes.list`
/// gives them (S90).
ServerChanges serverChangesOf(wire.ServerChanges server) => ServerChanges(
  build: server.build,
  buildNumber: server.buildNumber,
  version: server.version,
  changes: List.unmodifiable([
    for (final change in server.changes)
      Change(
        file: change.file,
        kind: ChangeKind.of(change.type),
        text: change.text,
        commit: change.commit,
        at: change.at,
        only: ChangeOnly.of(change.only),
        server: true,
        version: change.version,
      ),
  ]),
);

/// [pulled], what Up took back from a chat's queue: its words, and the
/// images they carried, by their ids, in order (S72).
PulledMessages pulledMessagesOf(wire.PulledMessages pulled) =>
    PulledMessages(text: pulled.text, images: List.unmodifiable(pulled.images));

/// [pulled], one message that Up took back from the queue of its box (S934).
PulledMessage pulledMessageOf(wire.PulledMessage pulled) => PulledMessage(
  id: pulled.id,
  was: List.unmodifiable(pulled.was),
  text: pulled.text,
  images: List.unmodifiable(pulled.images),
);

/// [step], what names a chat's live line as the server's one machine
/// decides it (S336; chat.md, *One machine decides it*, 3), as the line
/// draws it, in the side thread it names (S94); null for none, as a server
/// before S336 sends, and for one the app can't draw: a kind it doesn't
/// know, from a newer server, words or a poll's command with no text, or a
/// call whose item it doesn't draw. The line then reads the thread, as
/// from a server that sends none (startup.md, *The wire only grows*).
LiveStep? liveStepOf(wire.ChatStep? step) {
  if (step == null) return null;
  final thread = switch (step.threadId) {
    final id? => ChatThreadId(id),
    null => null,
  };
  final since = step.since;
  return switch ((step.kind, step.text, step.item)) {
    (wire.ChatStepKind.words, final text?, _) => StepWords(
      text,
      thread: thread,
      since: since,
    ),
    (wire.ChatStepKind.call, _, final item?) => switch (itemOf(item)) {
      final call? => StepCall(
        call,
        run: step.runId,
        thread: thread,
        since: since,
      ),
      null => null,
    },
    (wire.ChatStepKind.waits, final command?, final poll) => StepWaits(
      command,
      code: poll?.waitsOnCode,
      run: step.runId,
      thread: thread,
      since: since,
    ),
    (wire.ChatStepKind.thinking, _, _) => StepThinking(
      thread: thread,
      since: since,
    ),
    (wire.ChatStepKind.working, _, _) => StepWorking(
      thread: thread,
      since: since,
    ),
    _ => null,
  };
}

/// [item] as the thread draws it, or null for what it doesn't: a call's
/// result, which ends the call it names, a line of the chat's state, which
/// the thread doesn't draw yet, the line of a key you pressed on the agent's
/// screen, which leaves none (shell.md, *Information lines pass by*), and a
/// kind the app doesn't know, a decision's line for an entry of such a kind
/// too.
ThreadItem? itemOf(wire.ChatItem item) {
  final wire.ChatItem(:id, :at, :text) = item;
  // Each carries its place in its run, as the server stamps it from the
  // agent's transcript (S238; A174), whatever its kind: what Ruddr adds to
  // a chat carries none, but a line under a transcript line's id, which
  // takes that line's.
  return switch (item.kind) {
    // One the server keeps until its agent is ready is marked held, and
    // names the paused member its @ woke, which it waits for (SPEC §21).
    // Its images are the chat's own it carried, by their ids (S72), and
    // the id it was sent with, its line typed, the send it takes the place
    // of (S307).
    wire.ChatItemKind.userText => YourMessage(
      id: id,
      at: at,
      runId: item.runId,
      runAt: item.runAt,
      text: text ?? '',
      images: List.unmodifiable(item.images ?? const <String>[]),
      queued: item.queued,
      held: item.held,
      heldFor: switch (item.toChatId) {
        final chat? when item.held => ChatId(chat),
        _ => null,
      },
      // Why one it kept never went in, and what you picked in it (S766),
      // none from a server before it.
      notSent: switch (item.notSent) {
        final why? => sentenceOf(why),
        null => null,
      },
      chips: messageChipsOf(item.chips),
      sendId: item.sendId,
      was: item.was,
      fromAsk: item.fromAsk ?? false,
      // The goal or the loop it set (S531), none from a server before it.
      goal: goalLineOf(item.goalLine),
    ),
    wire.ChatItemKind.assistantText => AgentMessage(
      id: id,
      at: at,
      runId: item.runId,
      runAt: item.runAt,
      text: text ?? '',
      messageId: item.messageId,
      fromMemory: item.fromMemory ?? false,
      toYou: item.toYou ?? false,
    ),
    // The agent's words between its steps, as it labels them (L220;
    // other-agents.md, part 3): a line of the run, never its reply.
    wire.ChatItemKind.progressNote => AgentMessage(
      id: id,
      at: at,
      runId: item.runId,
      runAt: item.runAt,
      text: text ?? '',
      progress: true,
    ),
    wire.ChatItemKind.thinking => Thinking(
      id: id,
      at: at,
      runId: item.runId,
      runAt: item.runAt,
      text: text ?? '',
      wholeAt: item.wholeAt,
    ),
    // Running until its result comes, by its call's id (SPEC §9.4), or, for
    // a Codex call's line, until it goes (§9.5).
    wire.ChatItemKind.toolCall => ToolCall(
      id: id,
      at: at,
      runId: item.runId,
      runAt: item.runAt,
      wholeAt: item.wholeAt,
      name: item.toolName ?? '',
      kind: toolKindOf(item.toolKind),
      asCalled: item.toolAsCalled,
      summary: item.toolSummary,
      // A server before S426 marks none: its line reads it as before.
      summaryCode: item.toolSummaryCode,
      files: item.toolFiles,
      callId: item.toolCallId,
      running: item.running,
      noStep: item.noStep ?? false,
      waitsOn: item.waitsOn,
      waitsOnCode: item.waitsOnCode,
      // None from a server before S976, nor until its result names it.
      starts: callRunOf(item.ran),
    ),
    wire.ChatItemKind.artifact => Artifact(
      id: id,
      at: at,
      runId: item.runId,
      runAt: item.runAt,
      title: item.artifactTitle ?? item.artifactUrl ?? '',
      url: webAddressOf(item.artifactUrl),
    ),
    // A server before S66 tells a key you pressed as a line, `live:key:…`.
    wire.ChatItemKind.notice when id.startsWith('live:key:') => null,
    // Only the live tail brings an item whose id starts with `live:` (SPEC
    // §12.3), such as the line of a session that waits to come in,
    // `live:bring:…`, or of a second agent the server stopped,
    // `live:second:…`. A finished job's notice names the call that left the
    // job running (S69).
    wire.ChatItemKind.notice => Notice(
      id: id,
      at: at,
      runId: item.runId,
      runAt: item.runAt,
      wholeAt: item.wholeAt,
      text: text ?? '',
      live: id.startsWith('live:'),
      callId: item.toolCallId,
      // Ruddr's resume, as the server labels it (S146; A165).
      resume: item.ruddrResume ?? false,
      // A goal's or a loop's step, as the server labels it (S531), with the
      // id of the send whose command its line is (S534).
      goal: goalLineOf(item.goalLine),
      sendId: item.sendId,
    ),
    wire.ChatItemKind.tooLarge => TooLarge(
      id: id,
      at: at,
      runId: item.runId,
      runAt: item.runAt,
    ),
    // A run's rest (A170): the lines a chat's model or its fill doesn't
    // hold, read as its run shows them all.
    wire.ChatItemKind.runRest => RunRest(
      id: id,
      at: at,
      runId: item.runId,
      runAt: item.runAt,
      count: item.wholeLength ?? 0,
      firstId: id.startsWith(runRestPrefix)
          ? id.substring(runRestPrefix.length)
          : id,
      wholeAt: item.wholeAt,
      lead: pageLeadOf(item.lead),
    ),
    // hc names the terminal of each message it wraps (SPEC §9.4).
    wire.ChatItemKind.fromAgent => FromAgent(
      id: id,
      at: at,
      wholeAt: item.wholeAt,
      runId: item.runId,
      runAt: item.runAt,
      text: text ?? '',
      terminal: item.fromTerminal ?? '',
      name: item.fromName,
      chat: switch (item.fromChatId) {
        final chat? => ChatId(chat),
        null => null,
      },
      held: item.held,
      encrypted: item.encrypted ?? false,
    ),
    wire.ChatItemKind.compaction => Compaction(
      id: id,
      at: at,
      runId: item.runId,
      runAt: item.runAt,
      // Why it ran, as the server tells it (SPEC §22), or as Claude's
      // trigger says it when the server doesn't.
      cause: switch (item.compactionCause) {
        wire.CompactionCause.idle => CompactionCause.idle,
        wire.CompactionCause.you => CompactionCause.you,
        wire.CompactionCause.pause => CompactionCause.pause,
        wire.CompactionCause.agent => CompactionCause.agent,
        wire.CompactionCause.fullWindow => CompactionCause.fullWindow,
        wire.CompactionCause.unit => CompactionCause.unit,
        wire.CompactionCause.pick => CompactionCause.pick,
        wire.CompactionCause.role => CompactionCause.role,
        wire.CompactionCause.resume => CompactionCause.resume,
        wire.CompactionCause.unknown => null,
        null => switch (text) {
          'manual' => CompactionCause.you,
          'auto' => CompactionCause.fullWindow,
          _ => null,
        },
      },
      unit: item.compactionUnit,
      focus: item.compactionFocus,
      seen: item.compactionSeen ?? true,
      before: item.contextBefore,
      after: item.contextAfter,
    ),
    // An agent's pause and resume, from the server's records, in its own
    // chat (SPEC §21). A server before A482 names a member's in its
    // coordinator's too, which shows none.
    wire.ChatItemKind.paused ||
    wire.ChatItemKind.resumed when item.toName != null => null,
    wire.ChatItemKind.paused || wire.ChatItemKind.resumed => Pause(
      id: id,
      at: at,
      runId: item.runId,
      runAt: item.runAt,
      resumed: item.kind == wire.ChatItemKind.resumed,
      why: item.pauseWhy,
    ),
    // Where the agent started fresh, from the server's records (S101;
    // agents.md, Start fresh): its line across its own chat alone, as its
    // coordinator's shows the call that started it (S178).
    wire.ChatItemKind.startedFresh => Pause(
      id: id,
      at: at,
      runId: item.runId,
      runAt: item.runAt,
      resumed: true,
      fresh: true,
    ),
    // Where the chat moved to another agent, from the server's records
    // (S650, S656; A458): "Switched from Claude to Codex · sol, high", the
    // one above it having written what's above, the other what's below.
    wire.ChatItemKind.switchedAgent => switch (item.agentSwitch) {
      final change? => AgentSwitch(
        id: id,
        at: at,
        runId: item.runId,
        runAt: item.runAt,
        from: kindOf(change.from),
        to: kindOf(change.to),
        runsOn: runsOnOf(change.runsOn),
      ),
      null => null,
    },
    // Where the agent came to run on what you picked, from the server's
    // records (S85; picker.md, *When a pick applies*): `Opus · high from
    // here`. A pick the agent refused leaves its own words, and no line.
    wire.ChatItemKind.runsOn => switch (runsOnOf(item.runsOn)) {
      final runsOn? => RunsOnChange(
        id: id,
        at: at,
        runId: item.runId,
        runAt: item.runAt,
        runsOn: runsOn,
      ),
      null => null,
    },
    // The agent's switch at a limit, from the server's records (S204;
    // subscriptions.md, *The switch, at the limit*): which subscription ran
    // out, in place of the agent's own words of it, and where it went on.
    wire.ChatItemKind.limitReached ||
    wire.ChatItemKind.switchedSubscription => switch (item.subscriptionLine) {
      wire.SubscriptionLine(:final subscription?) && final line =>
        SubscriptionChange(
          id: id,
          at: at,
          runId: item.runId,
          runAt: item.runAt,
          ranOut: item.kind == wire.ChatItemKind.limitReached,
          subscription: subscription,
          window: limitWindowOf(line.window, model: line.model),
          model: line.model,
          resetsAt: line.resetsAt,
          runsOn: runsOnOf(line.runsOn),
        ),
      _ => null,
    },
    // Where you pinned the chat to its subscription, or unpinned it, or
    // picked another for it to move to at its next rest, and who did, from
    // the server's records (S221; subscriptions.md, *Pin a subscription*);
    // one that says neither is none.
    wire.ChatItemKind.subscriptionChoice => switch (item.subscriptionLine) {
      // Its subscription went from under it (S779), a pin there with it.
      wire.SubscriptionLine(
        :final subscription?,
        removed: true,
        :final refused,
        :final goesOnWith,
      ) =>
        SubscriptionChange(
          id: id,
          at: at,
          runId: item.runId,
          runAt: item.runAt,
          ranOut: false,
          subscription: subscription,
          went: refused ?? false
              ? SubscriptionWent.refused
              : SubscriptionWent.removed,
          runsNextOn: goesOnWith,
        ),
      wire.SubscriptionLine(:final subscription?, :final pinned, :final by)
          when pinned != null =>
        SubscriptionChange(
          id: id,
          at: at,
          runId: item.runId,
          runAt: item.runAt,
          ranOut: false,
          subscription: subscription,
          pinned: pinned,
          by: by,
        ),
      wire.SubscriptionLine(:final subscription?, picked: true, :final by) =>
        SubscriptionChange(
          id: id,
          at: at,
          runId: item.runId,
          runAt: item.runAt,
          ranOut: false,
          subscription: subscription,
          picked: true,
          by: by,
        ),
      _ => null,
    },
    // What a usage limit's hold waits for, each time its rules decide it,
    // from the server's records (S221; the limits page's `#desk`): it stays
    // once the chat goes on or moves. A wait this app doesn't know is none.
    wire.ChatItemKind.limitWait => switch (item.subscriptionLine) {
      wire.SubscriptionLine(:final subscription?) && final line =>
        switch (limitWaitOf(line.waitsFor)) {
          final waitsFor? => SubscriptionChange(
            id: id,
            at: at,
            runId: item.runId,
            runAt: item.runAt,
            ranOut: false,
            subscription: subscription,
            window: limitWindowOf(line.window, model: line.model),
            model: line.model,
            waitsFor: waitsFor,
            goesOnAt: line.goesOnAt,
          ),
          null => null,
        },
      _ => null,
    },
    // Where the agent moved onto a newer Claude Code or Codex, from the
    // server's records (S147; agents.md, Onto a new Claude Code or Codex):
    // Ruddr's line, `Now on Claude Code 2.1.330`, or why it couldn't.
    wire.ChatItemKind.newVersion => switch (text) {
      final onto? when onto.isNotEmpty => NewVersion(
        id: id,
        at: at,
        runId: item.runId,
        runAt: item.runAt,
        onto: onto,
        failure: item.failure,
      ),
      _ => null,
    },
    // A lost connection's or capacity's run of Ruddr's tries, its one line
    // where the turn stopped, told again in place as each try fails, from
    // the server's records (S244; agents.md, *Auto resume*, *In the chat,
    // once*). One with no run is none.
    wire.ChatItemKind.lostConnection => switch (item.lostConnection) {
      final line? => LostConnection(
        id: id,
        at: at,
        cause: interruptionCauseOf(line.cause),
        since: line.since,
        tries: line.tries ?? 0,
        words: line.words,
        wordsAt: line.wordsAt,
        backAt: line.backAt,
        backOn: line.backOn,
        endedAt: line.endedAt,
        endedFor: switch (line.endedFor) {
          wire.LostConnectionEnd.back => LostConnectionEnd.back,
          wire.LostConnectionEnd.paused => LostConnectionEnd.paused,
          wire.LostConnectionEnd.archived => LostConnectionEnd.archived,
          wire.LostConnectionEnd.fresh => LostConnectionEnd.fresh,
          wire.LostConnectionEnd.ended => LostConnectionEnd.ended,
          wire.LostConnectionEnd.interrupted => LostConnectionEnd.interrupted,
          wire.LostConnectionEnd.usageLimit => LostConnectionEnd.usageLimit,
          wire.LostConnectionEnd.login => LostConnectionEnd.login,
          wire.LostConnectionEnd.failed => LostConnectionEnd.failed,
          wire.LostConnectionEnd.gaveUp => LostConnectionEnd.gaveUp,
          wire.LostConnectionEnd.unknown => LostConnectionEnd.unknown,
          null => null,
        },
      ),
      null => null,
    },
    // The agent's own calls of the agents' CLI (SPEC §20), each one line in
    // place of its tool call; what the CLI printed comes with Codex's.
    wire.ChatItemKind.startedAgent ||
    wire.ChatItemKind.toAgent ||
    wire.ChatItemKind.madeWorktree ||
    wire.ChatItemKind.freshAgent =>
      TeamCall(
        id: id,
        at: at,
        wholeAt: item.wholeAt,
        runId: item.runId,
        runAt: item.runAt,
        kind: switch (item.kind) {
          wire.ChatItemKind.startedAgent => TeamCallKind.started,
          wire.ChatItemKind.toAgent => TeamCallKind.sent,
          wire.ChatItemKind.freshAgent => TeamCallKind.fresh,
          _ => TeamCallKind.worktree,
        },
        text: text ?? '',
        callId: item.toolCallId,
        toName: item.toName,
        toChat: switch (item.toChatId) {
          final chat? => ChatId(chat),
          null => null,
        },
      ).answered(
        refusal: switch (item.result) {
          final result? => cliRefusalOf(result),
          null => null,
        },
        path: switch (item.result) {
          final result? => worktreePathOf(result),
          null => null,
        },
      ),
    // A decision's card, which the window keeps current from the decision,
    // and the lines for your notes and answers and for its patches, from the
    // decision's records.
    wire.ChatItemKind.decisionCard => switch (item.decisionId) {
      final decision? => DecisionCard(
        id: id,
        at: at,
        runId: item.runId,
        runAt: item.runAt,
        decision: DecisionId(decision),
      ),
      null => null,
    },
    wire.ChatItemKind.decisionLine => switch ((
      item.decisionId,
      switch (item.entry) {
        final entry? => decisionEntryOf(entry),
        null => null,
      },
    )) {
      (
        final decision?,
        final entry? &&
            DecisionEntry(
              kind: DecisionEntryKind.note ||
                  DecisionEntryKind.answer ||
                  DecisionEntryKind.patch,
            ),
      ) =>
        DecisionLine(
          id: id,
          at: at,
          runId: item.runId,
          runAt: item.runAt,
          decision: DecisionId(decision),
          entry: entry,
        ),
      _ => null,
    },
    // A page's card, which the window keeps current from the page, and the
    // lines for your notes and writes, for its versions, for its drop and
    // its coming back (S83), for its move from one chat to another (S114),
    // and for a review's commit (S115) and its close (S291), from the
    // page's thread.
    wire.ChatItemKind.pageCard => switch (item.pageId) {
      final page? => PageCard(
        id: id,
        at: at,
        runId: item.runId,
        runAt: item.runAt,
        page: PageId(page),
      ),
      null => null,
    },
    // An issue Start gave the chat, by what the server kept of it (A688).
    wire.ChatItemKind.issueCard => switch (item.issue) {
      final issue? => IssueCard(
        id: id,
        at: at,
        runId: item.runId,
        runAt: item.runAt,
        project: ProjectId(issue.projectId),
        repository: issue.repository,
        number: issue.number,
        title: issue.title,
      ),
      null => null,
    },
    wire.ChatItemKind.pageLine => switch ((
      item.pageId,
      switch (item.pageEntry) {
        final entry? => pageEntryOf(entry),
        null => null,
      },
    )) {
      (
        final page?,
        final entry? &&
            PageEntry(
              kind: PageEntryKind.note ||
                  PageEntryKind.write ||
                  PageEntryKind.version ||
                  PageEntryKind.drop ||
                  PageEntryKind.back ||
                  PageEntryKind.move ||
                  PageEntryKind.commit ||
                  PageEntryKind.close,
            ),
      ) =>
        PageLine(
          id: id,
          at: at,
          runId: item.runId,
          runAt: item.runAt,
          page: PageId(page),
          entry: entry,
        ),
      _ => null,
    },
    // The agent's changes to its chat's state, each one line in place of
    // its call of the agents' CLI (quiet.md).
    wire.ChatItemKind.stateUpdated ||
    wire.ChatItemKind.stateDropped => switch (item.stateBlock) {
      final block? => StateChange(
        id: id,
        at: at,
        runId: item.runId,
        runAt: item.runAt,
        block: block,
        line: text,
        dropped: item.kind == wire.ChatItemKind.stateDropped,
      ),
      null => null,
    },
    // An Allow? that went, from the server's records (S31): its card's
    // words, and what became of it.
    wire.ChatItemKind.approval => switch (item.approval) {
      final request? => ApprovalLine(
        id: id,
        at: at,
        runId: item.runId,
        runAt: item.runAt,
        approval: approvalOf(request),
        end: approvalEndOf(item.approvalEnd),
      ),
      null => null,
    },
    // A stop that's over, from the server's records (S747): its card's words,
    // of the agent that stopped, under the card's id.
    wire.ChatItemKind.stopped => switch (item.stop) {
      final line? => Stopped(
        id: id,
        at: at,
        runId: item.runId,
        runAt: item.runAt,
        kept: true,
        went: true,
        agent: switch (line.agentKind) {
          final kind? => kindOf(kind),
          null => null,
        },
        stop: switch ((line.kind, line.cause)) {
          (final kind?, _) => agentStopOf(kind),
          (null, _?) => AgentStop.interrupted,
          (null, null) => AgentStop.error,
        },
        interruption: switch (line.cause) {
          final cause? => Interruption(
            cause: interruptionCauseOf(cause),
            waitsForYouSince: at,
            model: line.model,
          ),
          null => null,
        },
        startLimit: switch (line.startLimitSeconds) {
          final seconds? => Duration(seconds: seconds),
          null => null,
        },
      ),
      null => null,
    },
    // A thread of the chat, from the server's records (S94): its line,
    // which the window keeps current from the thread.
    wire.ChatItemKind.threadLine => switch (item.threadId) {
      final thread? => ThreadLine(
        id: id,
        at: at,
        runId: item.runId,
        runAt: item.runAt,
        thread: ChatThreadId(thread),
      ),
      null => null,
    },
    // Your housekeeping an agent did on your ask, from the server's records
    // of what it changed (S358; SPEC §20).
    wire.ChatItemKind.renamedChat => houseChangeOf(item, HouseKind.renamedChat),
    wire.ChatItemKind.archivedChat => houseChangeOf(
      item,
      HouseKind.archivedChat,
    ),
    wire.ChatItemKind.deletedChat => houseChangeOf(item, HouseKind.deletedChat),
    wire.ChatItemKind.madeProject => houseChangeOf(item, HouseKind.madeProject),
    wire.ChatItemKind.renamedProject => houseChangeOf(
      item,
      HouseKind.renamedProject,
    ),
    wire.ChatItemKind.recolouredProject => houseChangeOf(
      item,
      HouseKind.recolouredProject,
    ),
    wire.ChatItemKind.archivedProject => houseChangeOf(
      item,
      HouseKind.archivedProject,
    ),
    wire.ChatItemKind.reopenedProject => houseChangeOf(
      item,
      HouseKind.reopenedProject,
    ),
    wire.ChatItemKind.deletedProject => houseChangeOf(
      item,
      HouseKind.deletedProject,
    ),
    wire.ChatItemKind.wroteNote => houseChangeOf(item, HouseKind.wroteNote),
    wire.ChatItemKind.routine => routineLineOf(item),
    wire.ChatItemKind.routineRun => routineRunOf(item),
    wire.ChatItemKind.yourAsk => YourAsk(id: id, at: at),
    wire.ChatItemKind.quietEnd => QuietEnd(id: id, at: at),
    wire.ChatItemKind.quietStart => QuietStart(id: id, at: at),
    // What your PC's disk cost the chat while it took no writes (S749).
    wire.ChatItemKind.diskOutage => DiskOutage(
      id: id,
      at: at,
      since: item.disk?.since,
      until: item.disk?.until,
      words: text,
    ),
    wire.ChatItemKind.toolResult || wire.ChatItemKind.unknown => null,
  };
}

/// [routine], a chat's as the server tells it (S682); null for one with no
/// id, which the server never sends.
Routine? routineOf(wire.Routine routine) => switch (routine.id) {
  final id? => Routine(
    id: RoutineId(id),
    chat: ChatId(routine.chatId),
    name: routine.name,
    instructions: routine.instructions,
    runs: routine.runs ?? '',
    times: _routineTimesOf(routine.days, routine.times),
    clockOffset: switch (routine.clockOffset) {
      final minutes? => Duration(minutes: minutes),
      null => null,
    },
    nextAt: routine.nextAt,
    active: routine.active,
    // A server from before it says nothing of it.
    startsFresh: routine.startsFresh ?? false,
  ),
  null => null,
};

/// The [days] and the [times] of day a routine's words name; null from a
/// server that tells its words alone, or for words that name none.
RoutineTimes? _routineTimesOf(String? days, List<int>? times) => switch ((
  days,
  times,
)) {
  (final days?, final times?) => RoutineTimes(days, List.unmodifiable(times)),
  _ => null,
};

/// [item], a step of a chat's routine (S682), as its line draws it; null for
/// a step this app doesn't know, from a later server.
RoutineLine? routineLineOf(wire.ChatItem item) {
  final line = item.routine;
  final step = switch (line?.step) {
    wire.RoutineStep.wasSet => RoutineStep.set,
    wire.RoutineStep.changed => RoutineStep.changed,
    wire.RoutineStep.turnedOff => RoutineStep.off,
    wire.RoutineStep.turnedOn => RoutineStep.on,
    wire.RoutineStep.deleted => RoutineStep.deleted,
    wire.RoutineStep.unknown || null => null,
  };
  if (line == null || step == null) return null;
  return RoutineLine(
    id: item.id,
    at: item.at,
    runId: item.runId,
    runAt: item.runAt,
    step: step,
    name: line.name,
    runs: line.runs ?? '',
    times: _routineTimesOf(line.days, line.times),
    yours: line.by == wire.GoalActor.you,
  );
}

/// [item], a run of a chat's routine (S682), as its line draws it.
RoutineRun? routineRunOf(wire.ChatItem item) => switch (item.routine) {
  final run? => RoutineRun(
    id: item.id,
    at: item.at,
    runId: item.runId,
    runAt: item.runAt,
    name: run.name,
    dueAt: run.dueAt,
  ),
  null => null,
};

/// [item], a change of [kind] an agent made on your ask, as its line draws
/// it: the chat or project it names, and the name, colour or title it gave.
HouseChange houseChangeOf(wire.ChatItem item, HouseKind kind) => HouseChange(
  id: item.id,
  at: item.at,
  runId: item.runId,
  runAt: item.runAt,
  kind: kind,
  text: item.text ?? '',
  toName: item.toName,
  toChat: switch (item.toChatId) {
    final chat? => ChatId(chat),
    null => null,
  },
);

/// What [end] says became of an Allow?: an end the app doesn't know, or
/// none, reads No answer.
ApprovalEnd approvalEndOf(wire.ApprovalEnd? end) => switch (end) {
  wire.ApprovalEnd.allowed => ApprovalEnd.allowed,
  wire.ApprovalEnd.denied => ApprovalEnd.denied,
  wire.ApprovalEnd.noAnswer ||
  wire.ApprovalEnd.unknown ||
  null => ApprovalEnd.noAnswer,
};

/// What [item], a result of Claude's, answers the call it is the result of
/// with: that the call ended; for a call of the agents' CLI, what refused it,
/// or where the worktree is that it made; and the subagent it started, once
/// Claude names it. Null for another item.
CliAnswer? answerOf(wire.ChatItem item) {
  if (item.kind != wire.ChatItemKind.toolResult) return null;
  final output = item.text ?? '';
  return (
    refusal: cliRefusalOf(output),
    path: worktreePathOf(output),
    ran: callRunOf(item.ran),
  );
}

/// [items] as the thread draws them, in their order, each call with what
/// its result among [items] answered it, and those answers, by their call's
/// id, for calls that come elsewhere: on another page, or from the stream.
({List<ThreadItem> items, Map<String, CliAnswer> answers}) drawnOf(
  List<wire.ChatItem>? items,
) {
  final answers = <String, CliAnswer>{
    for (final item in items ?? const <wire.ChatItem>[])
      if ((item.toolCallId, answerOf(item)) case (final callId?, final answer?))
        callId: answer,
  };
  return (
    items: [for (final item in itemsOf(items)) answeredBy(item, answers)],
    answers: answers,
  );
}

/// [items] as the chat's live tail brings them, apart (S94): the chat's
/// own, a thread's line among them, and those of each of its threads, by
/// the thread, each in their order: your messages tagged with one, the
/// turns they started and its agent's replies there, which the chat
/// leaves out and the thread holds.
({List<wire.ChatItem> chat, Map<ChatThreadId, List<wire.ChatItem>> threads})
byThreadOf(List<wire.ChatItem>? items) {
  final chat = <wire.ChatItem>[];
  final threads = <ChatThreadId, List<wire.ChatItem>>{};
  for (final item in items ?? const <wire.ChatItem>[]) {
    if (item.threadId case final thread?
        when item.kind != wire.ChatItemKind.threadLine) {
      (threads[ChatThreadId(thread)] ??= []).add(item);
    } else {
      chat.add(item);
    }
  }
  return (chat: chat, threads: threads);
}

/// [items] as the thread draws them, in their order.
List<ThreadItem> itemsOf(List<wire.ChatItem>? items) => [
  for (final item in items ?? const <wire.ChatItem>[]) ?itemOf(item),
];

/// What [turn] holds of its chat's threads that no page of them does, by the
/// thread ([ChatModel.live]): the replies you queued there.
Map<ChatThreadId, List<ThreadItem>> _liveInThreads(wire.ChatTurn turn) =>
    Map.unmodifiable({
      for (final MapEntry(key: thread, value: items) in byThreadOf(
        turn.items,
      ).threads.entries)
        if (itemsOf(items).where(isLiveOnly).toList() case final live
            when live.isNotEmpty)
          thread: List<ThreadItem>.unmodifiable(live),
    });

/// [model], a chat as the server keeps it for the window (S154), as the
/// window holds it: its turn, the chat's own, of which its threads'
/// items leave; the decisions and pages it holds, each one the app can
/// draw; its draft, its map, its state, its threads and its history's
/// expiry.
ChatModel chatModelOf(wire.ChatModel model) => ChatModel(
  chat: ChatId(model.chatId),
  turn: chatTurnOf(model.turn),
  decisions: {
    for (final held in [
      for (final decision in model.decisions) ?chatDecisionOf(decision),
    ])
      held.decision.id: held,
  },
  pages: {
    for (final held in [for (final page in model.pages) ?chatPageStateOf(page)])
      held.page.id: held,
  },
  draft: draftOf(model.draft),
  map: chatMapOf(model.map),
  state: chatStateOf(model.state),
  threads: List.unmodifiable([
    for (final thread in model.threads) chatThreadOf(thread),
  ]),
  live: _liveInThreads(model.turn),
  answered: answeredThreadsOf(model.answeredThreads),
  expiry: HistoryExpiry(model.historyExpiresAt),
  fillKey: model.turn.fillKey,
  caughtUp: model.caughtUp ?? true,
  goal: chatGoalOf(model.goal),
  loop: chatLoopOf(model.loop),
  follows: modelPartsOf(model.follows),
  answerKey: model.answerKey,
);

/// [goal], a chat's goal as the server reads it from its agent (S531), as
/// the app holds it: none for none, as from a server before S531; a state
/// or an action this app doesn't know, from a later server, left out.
ChatGoal? chatGoalOf(wire.ChatGoal? goal) => switch (goal) {
  null => null,
  final goal => ChatGoal(
    objective: goal.objective,
    state: switch (goal.state) {
      wire.ChatGoalState.unchecked => GoalState.unchecked,
      wire.ChatGoalState.checking => GoalState.checking,
      wire.ChatGoalState.waiting => GoalState.waiting,
      wire.ChatGoalState.working => GoalState.working,
      wire.ChatGoalState.paused => GoalState.paused,
      wire.ChatGoalState.blocked => GoalState.blocked,
      wire.ChatGoalState.overBudget => GoalState.overBudget,
      wire.ChatGoalState.unknown => null,
    },
    since: goal.since,
    checks: goal.checks,
    reason: goal.reason,
    pausedBy: goalActorOf(goal.pausedBy),
    workedMs: goal.workedMs,
    tokens: goal.tokens,
    budget: goal.budget,
    actions: List.unmodifiable([
      for (final action in goal.actions ?? const <wire.GoalAction>[])
        ?switch (action) {
          wire.GoalAction.pause => GoalAction.pause,
          wire.GoalAction.resume => GoalAction.resume,
          wire.GoalAction.clear => GoalAction.clear,
          wire.GoalAction.unknown => null,
        },
    ]),
  ),
};

/// [loop], a chat's loop as the server reads it from its agent (S531), as
/// the app holds it: none for none, as from a server before S531.
ChatLoop? chatLoopOf(wire.ChatLoop? loop) => switch (loop) {
  null => null,
  final loop => ChatLoop(
    prompt: loop.prompt,
    since: loop.since,
    everySeconds: loop.everySeconds,
    schedule: loop.schedule,
    nextAt: loop.nextAt,
    taskId: loop.taskId,
  ),
};

/// Who [actor] says took a goal's or a loop's step (S531); null for none,
/// or one this app doesn't know.
GoalActor? goalActorOf(wire.GoalActor? actor) => switch (actor) {
  wire.GoalActor.you => GoalActor.you,
  wire.GoalActor.agent => GoalActor.agent,
  wire.GoalActor.program => GoalActor.program,
  wire.GoalActor.unknown || null => null,
};

/// [line], a goal's or a loop's step on a chat's item (S531), as the
/// thread draws it: none for none, as from a server before S531; a step
/// this app doesn't know, from a later server, as [GoalStep.other], whose
/// line reads its notice's own words in a goal's line's form.
GoalLine? goalLineOf(wire.GoalLine? line) {
  if (line == null) return null;
  final step = switch (line.step) {
    wire.GoalStep.started => GoalStep.started,
    wire.GoalStep.notMet => GoalStep.notMet,
    wire.GoalStep.goalTurn => GoalStep.goalTurn,
    wire.GoalStep.fired => GoalStep.fired,
    wire.GoalStep.paused => GoalStep.paused,
    wire.GoalStep.resumed => GoalStep.resumed,
    wire.GoalStep.cleared => GoalStep.cleared,
    wire.GoalStep.stopped => GoalStep.stopped,
    wire.GoalStep.setAgain => GoalStep.setAgain,
    wire.GoalStep.met => GoalStep.met,
    wire.GoalStep.unknown => GoalStep.other,
  };
  return GoalLine(
    step: step,
    loop: line.loop,
    by: goalActorOf(line.by),
    everySeconds: line.everySeconds,
    reason: line.reason,
    checks: line.checks,
    durationMs: line.durationMs,
    tokens: line.tokens,
  );
}

/// [parts], those of a chat's model or of a page of its history still on
/// their way (S511; chat-open/p1 A), as the app reads them: one of a kind
/// this app doesn't know left out, none from a server before S511.
Set<ModelPart> modelPartsOf(List<wire.ChatModelPart>? parts) => {
  for (final part in parts ?? const <wire.ChatModelPart>[])
    ?switch (part) {
      wire.ChatModelPart.records => ModelPart.records,
      wire.ChatModelPart.map => ModelPart.map,
      wire.ChatModelPart.state => ModelPart.state,
      wire.ChatModelPart.threads => ModelPart.threads,
      wire.ChatModelPart.screen => ModelPart.screen,
      wire.ChatModelPart.historyExpiry => ModelPart.historyExpiry,
      wire.ChatModelPart.unknown => null,
    },
};

/// What a run's rest's id starts with, before its first line's id (A170).
const runRestPrefix = 'rest:';

/// [view], a device's largest view of a chat (A170), as the server takes
/// it.
wire.ChatView wireChatViewOf(LargestChatView view) => wire.ChatView(
  form: view.form,
  height: view.height,
  textWidth: view.textWidth,
  lineHeight: view.lineHeight,
  glyphWidth: view.glyphWidth,
  bubbleExtra: view.bubbleExtra,
  rowHeight: view.rowHeight,
  cardHeight: view.cardHeight,
);

/// [turn], a chat's foot, as a page of its thread: the chat's own items,
/// its threads' left out (S94), with what its results answered their
/// calls with, where its turns stand as it begins and where the page above
/// it ends.
ThreadPage chatTurnOf(wire.ChatTurn turn) {
  final drawn = drawnOf(byThreadOf(turn.items).chat);
  return ThreadPage(
    items: drawn.items,
    before: turn.before,
    answers: drawn.answers,
    lead: pageLeadOf(turn.lead),
  );
}

/// [lead], where the turns stand as a page begins (S74), as the thread
/// draws by it; null from a server that can't tell.
PageLead? pageLeadOf(wire.ChatPageLead? lead) => switch (lead) {
  final lead? => PageLead(
    yours: lead.yours,
    turnEnded: lead.turnEnded,
    yourCalls: {...lead.yourCalls},
  ),
  null => null,
};

/// [held], a decision a chat's turn or its history holds, as its card and
/// its lines draw it; null for one the app can't draw.
ChatDecision? chatDecisionOf(wire.ChatDecision held) =>
    switch (decisionOf(held.decision)) {
      final decision? => ChatDecision(
        decision,
        decisionViewOf(held.version, held.thread),
      ),
      null => null,
    };

/// [held], a page a chat's turn or its history holds, as its card draws
/// it: a review's with its head, which has no version; a card's (S527;
/// chat-open/p2 A) with none either, its thread as its card reads it, as a
/// review's; null for one the app can't draw.
ChatPageState? chatPageStateOf(wire.ChatPageState held) {
  final page = agentPageOf(held.page);
  if (page == null) return null;
  return ChatPageState(
    page,
    view: switch (held.version) {
      final version? => agentPageViewOf(
        version,
        held.thread,
        unread: held.unread,
      ),
      null => reviewPageViewOf(page.id, held.thread, unread: held.unread),
    },
    questions: List.unmodifiable([
      for (final question in held.questions) DecisionId(question),
    ]),
    review: switch (held.review) {
      final review? => chatReviewOf(review),
      null => null,
    },
  );
}

/// [review], a review page's card as a chat's model holds it, as its card
/// draws it.
ChatReview chatReviewOf(wire.ChatReview review) => ChatReview(
  source: switch (review.source) {
    wire.ReviewSource.pr => ReviewSource.pr,
    wire.ReviewSource.team => ReviewSource.team,
    // A local branch's (S283) reads as a chat's work's.
    wire.ReviewSource.local => ReviewSource.branch,
    _ => ReviewSource.branch,
  },
  title: review.title,
  branch: review.branch,
  baseBranch: review.baseBranch,
  head: review.head,
  folderCount: review.folders,
  fileCount: review.files,
  unitCount: review.units,
  commitCount: review.commits,
  size: switch (review.size) {
    final size? => (
      files: size.files,
      added: size.added,
      removed: size.removed,
    ),
    null => null,
  },
  group: _workGroupOf(review.group),
  pull: reviewPullOf(review.pull),
);

/// [move], what moved of a decision a card-taking stream holds (S527;
/// chat-open/p2 A), as a chat's model applies it ([ChatDecision.moved]): a
/// row the app can't draw moves nothing of it, and an entry of a kind it
/// doesn't know is left out, as a decision's own view leaves it.
DecisionMove decisionMoveOf(wire.ChatDecisionMove move) => DecisionMove(
  DecisionId(move.decisionId),
  decision: switch (move.decision) {
    final row? => decisionOf(row),
    null => null,
  },
  version: switch (move.version) {
    final version? => decisionViewOf(version, const []),
    null => null,
  },
  entries: List.unmodifiable([
    for (final entry in move.entries ?? const <wire.DecisionEntry>[])
      ?decisionEntryOf(entry),
  ]),
);

/// [move], what moved of a page a card-taking stream holds, as
/// [decisionMoveOf] of a decision's ([ChatPageState.moved]).
PageMove pageMoveOf(wire.ChatPageMove move) => PageMove(
  PageId(move.pageId),
  page: switch (move.page) {
    final row? => agentPageOf(row),
    null => null,
  },
  entries: List.unmodifiable([
    for (final entry in move.entries ?? const <wire.PageEntry>[])
      ?pageEntryOf(entry),
  ]),
  questions: switch (move.questions) {
    final questions? => List.unmodifiable([
      for (final question in questions) DecisionId(question),
    ]),
    null => null,
  },
  review: switch (move.review) {
    final review? => chatReviewOf(review),
    null => null,
  },
);

/// [state], a chat's state as its model holds it: each block with its
/// newest line, the mark, its team's units, what it left out of the week's,
/// its land queue, and when you last closed its panel.
StateView chatStateOf(wire.ChatState state) => StateView(
  blocks: List.unmodifiable([
    for (final block in state.blocks) stateBlockOf(block),
  ]),
  seenAt: state.seenAt,
  units: List.unmodifiable([for (final unit in state.units) stateUnitOf(unit)]),
  closedAt: state.closedAt,
  lands: stateLandsOf(state.lands),
  earlier: earlierUnitsOf(state.earlierUnits),
);

/// What a state says of the units it left out, [earlier] (S924); null for
/// none.
EarlierUnits? earlierUnitsOf(wire.EarlierUnits? earlier) => earlier == null
    ? null
    : EarlierUnits(
        mark: earlier.mark,
        since: earlier.since,
        items: {...earlier.items},
      );

/// [view] after [event], a change of a chat's state as its model's stream
/// tells it: a snapshot whole; a block or a unit whole, in its place
/// or last when it's new; a block gone; the mark moved; the panel closed;
/// the land queue whole. Null for an event that changes nothing, as one of a
/// kind the app doesn't know.
StateView? stateAfter(StateView view, wire.StateEvent event) {
  switch (event.kind) {
    case wire.StateEventKind.snapshot:
      return StateView(
        blocks: List.unmodifiable([
          for (final block in event.blocks ?? const <wire.StateBlockView>[])
            stateBlockOf(block),
        ]),
        seenAt: event.seenAt,
        units: List.unmodifiable([
          for (final unit in event.units ?? const <wire.StateUnit>[])
            stateUnitOf(unit),
        ]),
        closedAt: event.closedAt,
        lands: stateLandsOf(event.lands),
        earlier: earlierUnitsOf(event.earlierUnits),
      );
    // A unit stepped or moved.
    case wire.StateEventKind.unit:
      final unit = event.unit;
      if (unit == null) return null;
      final changed = stateUnitOf(unit);
      final known = view.units.any((each) => each.name == changed.name);
      return view.copyWith(
        units: List.unmodifiable([
          for (final each in view.units)
            each.name == changed.name ? changed : each,
          if (!known) changed,
        ]),
      );
    // A block written, a question or an answer on it, or its drop.
    case wire.StateEventKind.changed:
      final block = event.block;
      if (block == null) return null;
      final changed = stateBlockOf(block);
      final known = view.blocks.any((each) => each.id == changed.id);
      return view.copyWith(
        blocks: List.unmodifiable([
          for (final each in view.blocks)
            each.id == changed.id ? changed : each,
          if (!known) changed,
        ]),
      );
    case wire.StateEventKind.gone:
      final gone = event.gone;
      if (gone == null) return null;
      return view.copyWith(
        blocks: List.unmodifiable([
          for (final each in view.blocks)
            if (each.id != gone) each,
        ]),
      );
    case wire.StateEventKind.seen:
      return view.copyWith(seenAt: event.seenAt);
    // Its panel closed, on either device (S367).
    case wire.StateEventKind.closed:
      return view.copyWith(closedAt: event.closedAt);
    // The land queue changed: a land queued, started, ended, split or
    // moved (S367).
    case wire.StateEventKind.lands:
      return view.copyWith(lands: stateLandsOf(event.lands));
    default:
      return null;
  }
}

/// [history], a page of a chat's history as a scroll reads it (S154),
/// with the decisions and pages its items hold.
ChatHistory chatHistoryOf(wire.ChatHistory history) {
  final drawn = drawnOf(byThreadOf(history.items).chat);
  return ChatHistory(
    ThreadPage(
      items: drawn.items,
      before: history.before,
      answers: drawn.answers,
      lead: pageLeadOf(history.lead),
    ),
    decisions: {
      for (final held in [
        for (final decision in history.decisions) ?chatDecisionOf(decision),
      ])
        held.decision.id: held,
    },
    pages: {
      for (final held in [
        for (final page in history.pages) ?chatPageStateOf(page),
      ])
        held.page.id: held,
    },
    fillKey: history.fillKey,
    follows: modelPartsOf(history.follows),
  );
}

/// [page] as a page of the thread, with what its results answered their
/// calls with: each page answers what its own results do, whatever another
/// page did. Where the turns stand as it begins comes as the server says it
/// (S74), or not at all from one that can't tell.
ThreadPage pageOf(wire.ChatPage page) {
  final drawn = drawnOf(page.items);
  return ThreadPage(
    items: drawn.items,
    before: page.before,
    answers: drawn.answers,
    lead: switch (page.lead) {
      final lead? => PageLead(
        yours: lead.yours,
        turnEnded: lead.turnEnded,
        yourCalls: {...lead.yourCalls},
      ),
      null => null,
    },
  );
}

/// [run], one of what a chat's agent runs beside its turn, as its row lists it
/// (S975); null for one of a kind this app doesn't know, from a newer server.
BackgroundRun? backgroundRunOf(wire.BackgroundRun run) => switch (run.kind) {
  wire.BackgroundRunKind.command => BackgroundCommand(
    id: run.id,
    words: run.words,
    code: run.code,
    since: run.since,
    startedBy: run.startedBy,
  ),
  wire.BackgroundRunKind.subagent => Subagent(
    id: run.id,
    words: run.words,
    type: run.agentType,
    model: run.model,
    since: run.since,
    startedBy: run.startedBy,
  ),
  wire.BackgroundRunKind.unknown => null,
};

/// [run], the subagent a call started or wrote to, as its line has it (S976);
/// null for a call of none.
CallRun? callRunOf(wire.CallRun? run) => run == null
    ? null
    : CallRun(
        run.id,
        type: run.agentType,
        end: runEndOf(run.end),
        tokens: run.tokens,
        took: run.took,
      );

/// [end], of what an agent ran beside its turn; null while it runs. One that
/// ended in a way this app doesn't know ended, no more told.
RunEnd? runEndOf(wire.RunEnd? end) => end == null
    ? null
    : RunEnd(
        switch (end.how) {
          wire.RunEnding.done => RunEnding.done,
          wire.RunEnding.failed => RunEnding.failed,
          wire.RunEnding.stopped => RunEnding.stopped,
          wire.RunEnding.restart => RunEnding.restart,
          wire.RunEnding.unknown => RunEnding.ended,
        },
        at: end.at,
        why: end.why,
        exitCode: end.exitCode,
      );

/// [record], what can be read of what one of them wrote or printed: one this app
/// doesn't know is one it can't read.
RunRecord runRecordOf(wire.RunRecord record) => switch (record) {
  wire.RunRecord.live => RunRecord.live,
  wire.RunRecord.atItsEnd => RunRecord.atItsEnd,
  wire.RunRecord.gone => RunRecord.gone,
  wire.RunRecord.unread || wire.RunRecord.unknown => RunRecord.unread,
};

/// [now], where a chat's subagents are: those that run and whose agent tells any
/// of it, by their ids, and those that ended, by the calls that started them.
SubagentsNow subagentsNowOf(wire.SubagentsNow now) => (
  at: {
    for (final wire.SubagentAt(:id, :step, :tokens, :end) in now.subagents)
      if (end == null && (step != null || tokens != null))
        id: (step: liveStepOf(step), tokens: tokens),
  },
  ended: {
    for (final wire.SubagentAt(:id, :call, :tokens, :end, :took)
        in now.subagents)
      if ((call, end) case (final call?, final end?))
        call: CallRun(id, end: runEndOf(end), tokens: tokens, took: took),
  },
);

/// [on], what a chat is on, on GitHub (S1027).
ChatOn chatOnOf(wire.ChatOn on) => ChatOn(
  pulls: List.unmodifiable(on.pulls.map(chatPullOf)),
  issues: List.unmodifiable(on.issues.map(chatIssueOf)),
);

/// [pull], a pull request a chat is on; how it stands as its review's card says
/// it ([reviewPullOf]).
ChatPull chatPullOf(wire.ChatPull pull) => ChatPull(
  repository: pull.repository,
  number: pull.number,
  title: pull.title,
  page: switch (pull.pageId) {
    final page? => PageId(page),
    null => null,
  },
  pull: reviewPullOf(pull.pull),
  waitsOnYou: pull.waitsOnYou,
  leads: pull.leads,
  member: switch (pull.memberChatId) {
    final member? => ChatId(member),
    null => null,
  },
  linked: pull.linked,
  issues: List.unmodifiable(pull.issues.map(chatIssueOf)),
  at: pull.at,
  endedAt: pull.endedAt,
);

/// [issue], an issue a chat is on, by itself or as one that a pull request of its
/// closes.
ChatIssue chatIssueOf(wire.ChatIssue issue) => ChatIssue(
  repository: issue.repository,
  number: issue.number,
  title: issue.title,
  open: issue.open,
  onIt: switch (issue.onChatId) {
    final chat? => ChatId(chat),
    null => null,
  },
  openedHere: issue.openedHere,
  linked: issue.linked,
  at: issue.at,
  endedAt: issue.endedAt,
);

/// [event], of a subagent's run while it's open, as its thread takes it, in the
/// order it stands: what the run says of itself, its newest page, and what came in
/// it. A turn's end is told by what the run says.
List<SubagentRunChange> subagentRunChangesOf(wire.SubagentEvent event) => [
  if (event.run case final run?) SubagentRunTold(subagentRunOf(run)),
  if (event.page case final page?) SubagentRunPage(pageOf(page)),
  if (event.event case wire.ChatEvent(
    kind: wire.ChatEventKind.items,
    :final items?,
  ))
    if (drawnOf(items) case (
      :final items,
      :final answers,
    ) when items.isNotEmpty || answers.isNotEmpty)
      SubagentRunMoved(ThreadChange(items: items, answers: answers)),
];

/// [run], what a subagent's run says of itself.
SubagentRun subagentRunOf(wire.SubagentRun run) => SubagentRun(
  Subagent(
    id: run.id,
    words: run.words,
    type: run.agentType,
    model: run.model,
    since: run.since,
    startedBy: run.startedBy,
  ),
  at: (step: liveStepOf(run.step), tokens: run.tokens),
  end: runEndOf(run.end),
  record: runRecordOf(run.record),
);

/// [told], a command an agent left running, with the end of what it printed.
CommandRun commandRunOf(wire.CommandPrinted told) => CommandRun(
  BackgroundCommand(
    id: told.id,
    words: told.words,
    code: told.code,
    since: told.since,
    startedBy: told.startedBy,
  ),
  command: told.command,
  printed: told.printed,
  from: told.from,
  end: runEndOf(told.end),
  record: runRecordOf(told.record),
);

/// [told], what a Find in a chat found since it last said (S758), less what
/// is of a kind the app doesn't know.
ChatFound chatFoundOf(wire.ChatFound told) => ChatFound(
  items: [for (final item in told.items) ?_foundItemOf(item)],
  readBackTo: told.readBackTo,
  done: told.done,
  more: told.more,
);

/// [told], what a Find among your chats found in their messages since it last
/// said (S836), less what is of a kind the app doesn't know.
MessagesFound messagesFoundOf(wire.ChatsFound told) => MessagesFound(
  chats: [
    for (final said in told.chats)
      if ((_foundItemOf(said.newest), _foundKindOf(said.said)) case (
        final newest?,
        final by?,
      ))
        MessagesIn(
          chat: ChatId(said.chatId),
          newest: newest,
          at: said.at,
          by: by,
          count: said.count,
        ),
  ],
  done: told.done,
);

/// [item] as Find lists it: another agent's by its name, and a decision by
/// its code, as P4. Its marks stay behind: the app lights the words by the
/// same reading of them wherever it draws them ([FindWords]).
FoundItem? _foundItemOf(wire.ChatFoundItem item) {
  final kind = _foundKindOf(item.kind);
  if (kind == null) return null;
  return FoundItem(
    itemId: item.itemId,
    kind: kind,
    at: item.at,
    name: item.by ?? item.code?.toUpperCase(),
    seed: item.bySeed,
    text: item.text,
  );
}

/// [kind] as Find has it; null for one the app doesn't know.
FoundKind? _foundKindOf(wire.ChatFoundKind kind) => switch (kind) {
  wire.ChatFoundKind.yours => FoundKind.yours,
  wire.ChatFoundKind.agent => FoundKind.agent,
  wire.ChatFoundKind.mailIn => FoundKind.mailIn,
  wire.ChatFoundKind.mailOut => FoundKind.mailOut,
  wire.ChatFoundKind.decision => FoundKind.decision,
  wire.ChatFoundKind.page => FoundKind.page,
  wire.ChatFoundKind.issue => FoundKind.issue,
  wire.ChatFoundKind.thread => FoundKind.thread,
  wire.ChatFoundKind.attached => FoundKind.attached,
  wire.ChatFoundKind.unknown => null,
};

/// [map] as the thread's scrollbar measures the chat by it (S119).
ChatMap chatMapOf(wire.ChatMap map) => ChatMap(
  stretches: List.unmodifiable([
    for (final stretch in map.stretches)
      MapStretch(
        cursor: stretch.cursor,
        from: stretch.from,
        to: stretch.to,
        messages: stretch.messages,
        runs: stretch.runs,
        lines: stretch.lines,
      ),
  ]),
  days: List.unmodifiable([
    for (final day in map.days)
      MapDay(
        day: day.day,
        stretch: day.stretch,
        itemId: day.itemId,
        at: day.at,
      ),
  ]),
);

/// [draft] as its box takes it: what it holds, its number and when it was
/// written, with the chat's staged messages (S118, S748).
ChatDraft draftOf(wire.ChatDraft draft) => ChatDraft(
  text: draft.text,
  version: draft.version,
  at: draft.at.toLocal(),
  images: _draftImagesOf(draft.images),
  chips: messageChipsOf(draft.chips),
  title: draft.title ?? '',
  newChat: switch (draft.newChat) {
    final newChat? => _newChatDraftOf(newChat),
    null => null,
  },
  extra: draft.extra,
  write: _draftWriteOf(draft.write),
  staged: [
    for (final staged in draft.staged ?? const <wire.StagedMessage>[])
      StagedMessage(
        id: staged.id,
        text: staged.text,
        at: staged.at,
        images: _draftImagesOf(staged.images),
        chips: messageChipsOf(staged.chips),
        extra: staged.extra,
      ),
  ],
);

DraftWrite? _draftWriteOf(wire.DraftWrite? write) =>
    write == null ? null : DraftWrite(write.device, write.count);

/// [write], a device's of a box, as the server takes it; null for none.
wire.DraftWrite? wireDraftWriteOf(DraftWrite? write) => write == null
    ? null
    : wire.DraftWrite(device: write.device, count: write.count);

List<DraftImage> _draftImagesOf(List<wire.DraftImage>? images) =>
    List.unmodifiable([
      for (final image in images ?? const <wire.DraftImage>[])
        DraftImage(id: image.id, name: image.name, at: image.at),
    ]);

/// [images], a draft's pictures, as the server takes them.
List<wire.DraftImage> wireDraftImagesOf(List<DraftImage> images) => [
  for (final image in images)
    wire.DraftImage(id: image.id, name: image.name, at: image.at),
];

NewChatDraft _newChatDraftOf(wire.NewChatDraft draft) => NewChatDraft(
  project: switch (draft.projectId) {
    final project? => ProjectId(project),
    null => null,
  },
  folder: draft.cwd,
  // One a later server knows and this app doesn't reads as none picked.
  kind: switch (draft.kind) {
    null || wire.AgentKind.unknown => null,
    final kind => kindOf(kind),
  },
  kindChosen: draft.kindChosen ?? false,
  role: draft.role,
  roleChosen: draft.roleChosen ?? false,
  model: draft.model,
  effort: draft.effort,
  seed: draft.avatarSeed,
  name: draft.name,
);

/// [draft], what a new chat is set to, as the server takes it.
wire.NewChatDraft wireNewChatDraftOf(NewChatDraft draft) => wire.NewChatDraft(
  projectId: draft.project?.value,
  cwd: draft.folder,
  kind: switch (draft.kind) {
    final kind? => wireKindOf(kind),
    null => null,
  },
  kindChosen: draft.kindChosen,
  role: draft.role,
  roleChosen: draft.roleChosen,
  model: draft.model,
  effort: draft.effort,
  avatarSeed: draft.seed,
  name: draft.name,
);

/// [place], where a box stands, as the server names it; null for a kind the
/// app doesn't know, from a later server.
DraftPlace? draftPlaceOf(wire.DraftPlace place) => switch (switch (place.kind) {
  wire.DraftPlaceKind.decision => DraftPlaceKind.decision,
  wire.DraftPlaceKind.page => DraftPlaceKind.page,
  wire.DraftPlaceKind.thread => DraftPlaceKind.thread,
  wire.DraftPlaceKind.chat => DraftPlaceKind.chat,
  wire.DraftPlaceKind.project => DraftPlaceKind.project,
  wire.DraftPlaceKind.app => DraftPlaceKind.app,
  wire.DraftPlaceKind.newChat => DraftPlaceKind.newChat,
  wire.DraftPlaceKind.unknown => null,
}) {
  final kind? => DraftPlace(kind, place.id, place.key),
  null => null,
};

/// [place] as the server takes it.
wire.DraftPlace wireDraftPlaceOf(DraftPlace place) => wire.DraftPlace(
  kind: switch (place.kind) {
    DraftPlaceKind.decision => wire.DraftPlaceKind.decision,
    DraftPlaceKind.page => wire.DraftPlaceKind.page,
    DraftPlaceKind.thread => wire.DraftPlaceKind.thread,
    DraftPlaceKind.chat => wire.DraftPlaceKind.chat,
    DraftPlaceKind.project => wire.DraftPlaceKind.project,
    DraftPlaceKind.app => wire.DraftPlaceKind.app,
    DraftPlaceKind.newChat => wire.DraftPlaceKind.newChat,
  },
  id: place.id,
  key: place.key,
  draft: place.draft,
);

/// [event] of your boxes' stream as the app takes it; null for a kind it
/// doesn't know.
DraftsTold? draftsToldOf(wire.DraftsEvent event) => switch (event) {
  wire.DraftsEvent(kind: wire.DraftsEventKind.snapshot) => DraftsTold([
    for (final each in event.drafts ?? const <wire.PlaceDraft>[])
      if (draftPlaceOf(each.place) case final place?)
        (place, draftOf(each.draft)),
  ], whole: event.version ?? 0),
  wire.DraftsEvent(kind: wire.DraftsEventKind.changed, :final draft?) =>
    switch (draftPlaceOf(draft.place)) {
      final place? => DraftsTold([(place, draftOf(draft.draft))]),
      null => null,
    },
  _ => null,
};

/// The server's refusal of a call or a stream, as everything in the app gets
/// it: its client makes each one here ([asRefused]), whatever was asked, so
/// that a call says why it was refused with nothing of its own (A684). It's in
/// the server's words for you ([saidOf]), and passes when the server can't
/// reach hc now, which trying again may change (loading.md). What a [kind]
/// means to one call alone, as a role's file that changed, that call says over
/// it.
final class RefusedByServer extends Refused {
  RefusedByServer(this.answer)
    : super(
        saidOf(answer),
        passes: answer.kind == wire.AgentErrorKind.unavailable,
      );

  final wire.AgentException answer;

  wire.AgentErrorKind get kind => answer.kind;
}

/// [error], what a call or a stream failed with, the server's refusal as the
/// app takes it ([RefusedByServer]).
Object asRefused(Object error) =>
    error is wire.AgentException ? RefusedByServer(error) : error;

/// What [error], the server's refusal, says to you (S839): its words for a
/// person, the time they tell by your own clock, with its day when that isn't
/// today ([tryLabel]; S846); else its one text, as a sentence, which is all a
/// server from before has.
String saidOf(wire.AgentException error) => switch (error) {
  wire.AgentException(:final says?, :final at) =>
    at == null
        ? says
        : says.replaceAll('{at}', tryLabel(at, clock.now(), SystemHours.now)),
  _ => sentenceOf(error.message),
};

/// [view] as the app shows it: null for a kind of call the app doesn't
/// know, which shows nothing (calls.md, *A42's answers*), and no way to
/// show it for one the app doesn't know either.
Call? callOf(wire.CallView view) {
  final type = callTypeOf(view.type);
  if (type == null) return null;
  return Call(
    id: view.id,
    item: CallItem(
      type,
      ChatId(view.chatId),
      decision: switch (view.decisionId) {
        final id? => DecisionId(id),
        null => null,
      },
      approval: view.approvalId,
      thread: switch (view.threadId) {
        final id? => ChatThreadId(id),
        null => null,
      },
      also: [
        for (final each in view.also ?? const <wire.CallNamed>[])
          if (callTypeOf(each.type) case final type?)
            CallItem(
              type,
              ChatId(view.chatId),
              decision: DecisionId(each.decisionId),
            ),
      ],
    ),
    at: view.at,
    showAs: switch (view.showAs) {
      wire.CallShow.toast => CallShow.toast,
      wire.CallShow.notification => CallShow.notification,
      _ => null,
    },
    chatName: view.chatName,
    avatarSeed: view.avatarSeed,
    project: view.projectName,
    decisionKind: switch (view.decisionKind) {
      wire.DecisionKind.one => DecisionKind.one,
      wire.DecisionKind.several => DecisionKind.several,
      wire.DecisionKind.check => DecisionKind.check,
      _ => null,
    },
    title: switch (view.title) {
      final title? => _inYourDay(title, view.titleDay),
      null => null,
    },
  );
}

/// [type] as the app knows it, or null for one it doesn't.
CallType? callTypeOf(wire.CallType type) => switch (type) {
  wire.CallType.decision => CallType.decision,
  wire.CallType.finished => CallType.finished,
  wire.CallType.approval => CallType.approval,
  wire.CallType.stopped => CallType.stopped,
  wire.CallType.reply => CallType.reply,
  wire.CallType.review => CallType.review,
  wire.CallType.github => CallType.github,
  _ => null,
};

/// [place] as the server takes it, with the calls it showed you, or nobody
/// (S838), where the server [hearsShown] (S834), and those it asks about,
/// where the server says which have gone ([tellsGone]; A643).
wire.AppPlace appPlaceOf(
  AppPlace place, {
  bool hearsShown = false,
  bool tellsGone = false,
}) => wire.AppPlace(
  platform: devicePlatformOf(place.platform),
  front: place.front,
  chatId: place.chat?.value,
  reads: place.reads,
  shown: hearsShown ? place.shown : null,
  unseen: hearsShown ? place.unseen : null,
  asks: tellsGone ? place.asks : null,
);

/// [platform], what the app runs on, as the server names it (S272).
wire.DevicePlatform devicePlatformOf(TargetPlatform platform) =>
    switch (platform) {
      TargetPlatform.windows => wire.DevicePlatform.windows,
      TargetPlatform.macOS => wire.DevicePlatform.macOS,
      TargetPlatform.linux => wire.DevicePlatform.linux,
      TargetPlatform.android => wire.DevicePlatform.android,
      TargetPlatform.iOS => wire.DevicePlatform.iOS,
      TargetPlatform.fuchsia => wire.DevicePlatform.unknown,
    };

/// [stretch], a scroll of yours, as the server takes it (S965).
wire.ScrollStretch scrollStretchFrom(ScrollStretch stretch) =>
    wire.ScrollStretch(
      view: switch (stretch.view) {
        ScrolledView.chat => wire.ScrolledView.chat,
        ScrolledView.thread => wire.ScrolledView.thread,
        ScrolledView.decision => wire.ScrolledView.decision,
        ScrolledView.page => wire.ScrolledView.page,
        ScrolledView.sheet => wire.ScrolledView.sheet,
        ScrolledView.reviewCode => wire.ScrolledView.reviewCode,
        ScrolledView.reviewList => wire.ScrolledView.reviewList,
        ScrolledView.files => wire.ScrolledView.files,
        ScrolledView.home => wire.ScrolledView.home,
        ScrolledView.projectList => wire.ScrolledView.projectList,
        ScrolledView.state => wire.ScrolledView.state,
        ScrolledView.swipeBack => wire.ScrolledView.swipeBack,
        ScrolledView.other => wire.ScrolledView.other,
      },
      sheet: switch (stretch.sheet) {
        SheetOver.over => wire.SheetOver.over,
        SheetOver.under => wire.SheetOver.under,
        null => null,
      },
      refreshRate: stretch.refreshRate,
      frames: stretch.frames,
      late: stretch.late,
      longestBuildMs: _millisOf(stretch.longestBuild),
      longestRasterMs: _millisOf(stretch.longestRaster),
      longestFrameMs: _millisOf(stretch.longestFrame),
      took: stretch.took,
    );

/// [duration] in milliseconds and their parts, which a duration on the wire
/// loses; null for none.
double? _millisOf(Duration? duration) =>
    duration == null ? null : duration.inMicroseconds / 1000;

/// [event], the live terminal's envelope (S142), as the app's own: null for
/// a kind the app doesn't know, or one missing what its kind tells.
/// [event], what a view of a live terminal tells, as the server's
/// `agents.sizedTerminal` takes it (S228).
wire.TerminalView terminalViewOf(TerminalViewEvent event) => switch (event) {
  TerminalViewSized(:final cols, :final rows) => wire.TerminalView(
    kind: wire.TerminalViewKind.size,
    cols: cols,
    rows: rows,
  ),
  TerminalDrawn(:final count) => wire.TerminalView(
    kind: wire.TerminalViewKind.drawn,
    drawn: count,
  ),
  TerminalTyped(:final bytes) => wire.TerminalView(
    kind: wire.TerminalViewKind.input,
    bytes: ByteData.sublistView(bytes),
  ),
};

TerminalEvent? terminalEventOf(wire.TerminalEvent event) => switch (event) {
  wire.TerminalEvent(
    kind: wire.TerminalEventKind.size,
    :final cols?,
    :final rows?,
    :final narrow,
  ) =>
    TerminalSized(cols: cols, rows: rows, narrow: narrow ?? false),
  wire.TerminalEvent(kind: wire.TerminalEventKind.output, :final bytes?) =>
    TerminalOutput(Uint8List.sublistView(bytes)),
  wire.TerminalEvent(
    kind: wire.TerminalEventKind.ended,
    :final reason,
    :final endedAt,
  ) =>
    TerminalEnded(at: endedAt, restarted: _restartReasons.contains(reason)),
  _ => null,
};

/// hc's reasons for a terminal its PC's restart ended: one that ran no more
/// once hc started again, and one the PC took with it as it shut down. Any
/// other is its program's, yours, or hc's own.
const _restartReasons = {'stopped_by_restart', 'host_shutdown'};

/// [terminal], a terminal of yours as the server lists it (S378), as the
/// app's own.
ChatTerminal chatTerminalOf(wire.ChatTerminal terminal) => ChatTerminal(
  address: terminal.address,
  chat: ChatId(terminal.chatId),
  name: terminal.name,
  running: terminal.running,
  startedAt: terminal.startedAt,
  endedAt: terminal.endedAt,
  printing: terminal.printing ?? false,
  printedAt: terminal.printedAt,
  unseen: terminal.unseen ?? false,
);

/// The issues a PR [closes], as the server reads them for its row and for its
/// review (S980): its own repository's, then those [elsewhere], each with its
/// repository, none from a server before S1027.
List<PullRequestIssue> pullClosesOf(
  List<wire.PullRequestIssue> closes, {
  List<wire.PullRequestIssue>? elsewhere,
}) => [
  for (final issue in closes.followedBy(elsewhere ?? const []))
    PullRequestIssue(
      repository: issue.repository,
      number: issue.number,
      title: issue.title,
      open: issue.open,
      comments: issue.comments,
      labels: List.unmodifiable(issue.labels),
      openedAt: issue.openedAt,
    ),
];

/// [row], an open PR of a project's PRs view as the server reads it from
/// GitHub (S556), as its row draws it: null for a lane the app doesn't
/// know yet.
PullRequest? pullRequestOf(wire.PullRequestRow row) {
  final lane = switch (row.lane) {
    wire.PullRequestLane.collaborators => PullRequestLane.collaborators,
    wire.PullRequestLane.community => PullRequestLane.community,
    wire.PullRequestLane.unknown => null,
  };
  if (lane == null) return null;
  return PullRequest(
    number: row.number,
    title: row.title,
    author: row.author,
    avatarUrl: row.avatarUrl,
    byYou: row.byYou,
    closes: pullClosesOf(row.closes, elsewhere: row.closesElsewhere),
    lane: lane,
    draft: row.draft,
    dependabot: row.dependabot,
    move: row.move,
    onYou: row.onYou,
    requestedAgain: row.requestedAgain,
    lines: row.lines,
    files: row.files,
    generatedLines: row.generatedLines,
    uncounted: row.uncounted,
    checks: row.checks,
    runningChecks: row.runningChecks,
    failedChecks: row.failedChecks,
    cancelledChecks: row.cancelledChecks ?? 0,
    failingCheck: row.failingCheck,
    openedAt: row.openedAt,
    pin: row.pin,
    ignored: row.ignored,
    reviewPending: row.reviewPending,
    standing: pullStandingOf(row.standing),
  );
}

/// [collaborator], a login of a project's Collaborators list as the server
/// tells it (S556), as the list's sheet draws it: null for a place the app
/// doesn't know yet.
Collaborator? collaboratorOf(wire.Collaborator collaborator) {
  final place = switch (collaborator.place) {
    wire.CollaboratorPlace.fromGitHub => CollaboratorPlace.fromGitHub,
    wire.CollaboratorPlace.added => CollaboratorPlace.added,
    _ => null,
  };
  if (place == null) return null;
  return Collaborator(
    login: collaborator.login,
    avatarUrl: collaborator.avatarUrl,
    you: collaborator.you,
    place: place,
  );
}

/// [issue], an issue a PR closes as the server reads it from GitHub, with
/// your reply waiting for Post (S569), as A397's glance draws it, standing as
/// it is [outOfReachSince] then, null while GitHub is reached (S986).
IssueGlance issueGlanceOf(
  wire.IssueGlance issue, {
  DateTime? outOfReachSince,
}) => IssueGlance(
  number: issue.number,
  title: issue.title,
  open: issue.open,
  labels: List.unmodifiable(issue.labels),
  url: issue.url,
  post: issueCommentOf(issue.post),
  comments: List.unmodifiable(issue.comments.map(issueCommentOf)),
  reply: switch (issue.reply) {
    final reply? => IssueReply(
      words: reply.words,
      at: reply.at,
      byChat: switch (reply.byChatId) {
        final by? => ChatId(by),
        null => null,
      },
    ),
    null => null,
  },
  login: issue.login,
  chat: switch (issue.chatId) {
    final chat? => ChatId(chat),
    null => null,
  },
  seenUpTo: issue.seenUpTo,
  seenAt: issue.seenAt,
  draft: switch (issue.draft) {
    final draft? => draftOf(draft),
    null => null,
  },
  draftNote: issue.draftNote,
  outOfReachSince: outOfReachSince,
);

/// [comment], an issue's opening post or one of its comments, as the
/// server read it (S569), as the glance's thread draws it.
IssueComment issueCommentOf(wire.IssueComment comment) => IssueComment(
  id: comment.id,
  login: comment.login,
  avatarUrl: comment.avatarUrl,
  association: comment.association,
  at: comment.at,
  body: comment.body,
);

/// [sheet], Post's sheet for your reply to an issue as the server read it
/// (S569).
IssuePostSheet issuePostSheetOf(wire.IssuePostSheet sheet) => IssuePostSheet(
  login: sheet.login,
  repository: sheet.repository,
  notifies: List.unmodifiable(sheet.notifies),
  words: sheet.words,
);

/// [row], an open issue of a project's Issues view as the server reads it
/// from its copy of the repository's issues (S579), as its row draws it:
/// null for a group the app doesn't know yet.
ProjectIssue? projectIssueOf(wire.IssueRow row) {
  final group = switch (row.group) {
    wire.IssueGroup.collaborators => PullRequestLane.collaborators,
    wire.IssueGroup.community => PullRequestLane.community,
    wire.IssueGroup.unknown => null,
  };
  if (group == null) return null;
  return ProjectIssue(
    number: row.number,
    title: row.title,
    author: row.author,
    avatarUrl: row.avatarUrl,
    byYou: row.byYou,
    yours: row.yours,
    group: group,
    labels: List.unmodifiable(row.labels),
    openedAt: row.openedAt,
    lastWord: switch (row.lastWord) {
      final word? => IssueWord(
        login: word.login,
        avatarUrl: word.avatarUrl,
        at: word.at,
        byYou: word.byYou,
      ),
      null => null,
    },
    othersAt: row.othersAt,
    // One of the chats on it, where the server says those: the row names an
    // archived one still, for an app from before S1020, though it's on none.
    chat: switch (row) {
      wire.IssueRow(:final agents?) => switch (agents
          .where((agent) => agent.how == wire.IssueAgentHow.started)
          .firstOrNull) {
        final agent? => ChatId(agent.chatId),
        null => null,
      },
      wire.IssueRow(:final chatId?) => ChatId(chatId),
      _ => null,
    },
    pulls: List.unmodifiable(row.pulls),
    agents: switch (row.agents) {
      final agents? => List.unmodifiable([
        for (final agent in agents) ChatId(agent.chatId),
      ]),
      null => null,
    },
  );
}

/// [looks], your last look at each tab of a project's Issues view as the
/// server keeps it (S579).
IssueLooks issueLooksOf(wire.IssueLooks looks) => IssueLooks(
  yours: looks.yours,
  collaborators: looks.collaborators,
  community: looks.community,
);

/// [tab], a tab of a project's Issues view, as the server names it (S579).
wire.IssueTab wireIssueTabOf(IssueTab tab) => switch (tab) {
  IssueTab.yours => wire.IssueTab.yours,
  IssueTab.collaborators => wire.IssueTab.collaborators,
  IssueTab.community => wire.IssueTab.community,
};

/// [found], an issue Find matched as the server tells it (S579): null for
/// a place the app doesn't know yet.
IssueFound? issueFoundOf(wire.IssueFound found) {
  final where = switch (found.where) {
    wire.IssueFoundIn.number => IssueFoundIn.number,
    wire.IssueFoundIn.title => IssueFoundIn.title,
    wire.IssueFoundIn.author => IssueFoundIn.author,
    wire.IssueFoundIn.label => IssueFoundIn.label,
    wire.IssueFoundIn.post => IssueFoundIn.post,
    wire.IssueFoundIn.comment => IssueFoundIn.comment,
    wire.IssueFoundIn.answered => IssueFoundIn.answered,
    wire.IssueFoundIn.assignee => IssueFoundIn.assignee,
    wire.IssueFoundIn.pull => IssueFoundIn.pull,
    wire.IssueFoundIn.chat => IssueFoundIn.chat,
    wire.IssueFoundIn.shown => IssueFoundIn.shown,
    wire.IssueFoundIn.unknown => null,
  };
  if (where == null) return null;
  return IssueFound(
    found.number,
    where,
    comment: found.comment,
    login: found.login,
    pull: found.pull,
    chat: switch (found.chatId) {
      final chat? => ChatId(chat),
      null => null,
    },
  );
}

/// [found], what Find matched as the server tells it (S1020), each place the app
/// doesn't know yet passed by.
IssuesFound issuesFoundOf(wire.IssuesFound found) => IssuesFound(
  List.unmodifiable([for (final one in found.found) ?issueFoundOf(one)]),
  elsewhere: Set.unmodifiable(found.elsewhere),
);
