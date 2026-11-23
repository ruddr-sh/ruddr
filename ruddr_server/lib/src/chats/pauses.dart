import 'dart:async';

import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import '../team/team_service.dart';
import 'chat_list.dart';
import 'compactions.dart';

/// Pauses one agent (SPEC §21): its terminal ends, its session stays on its
/// chat, and resuming relaunches it with that session. A coordinator's
/// pause takes its members. After a week without a turn, a chat's agents
/// pause on their own, unless one is blocked on you.
///
/// A pause, for each agent:
///
/// 1. waits for its turn's end and nothing to wait (Compactor.settled); a
///    pause now interrupts the turn instead, as does Pause now joining a
///    pause that waits; before the agent reports a session, no longer than
///    the session's time;
/// 2. compacts it when its context is over the idle rule's threshold, so
///    resuming doesn't cache it all again;
/// 3. marks it pausing, with its session, in its lane, as `/compact` would
///    go in (AgentService.markPausing): a message typed before the mark
///    sends the pause back to 1, and from the mark on nothing is typed;
/// 4. ends its terminal, and its end pauses the chat.
///
/// Before the agent reports a session, the pause waits for one until
/// [sessionWithin] after its terminal started; an agent with none by then
/// stops as Stop does.
///
/// Pause all (S95; shell.md, A handbrake, not a button) pauses every
/// running agent so, all at once, and Resume all, or its Cancel, brings
/// back what it stopped.
final class Pauses {
  Pauses({
    required this.agents,
    required this.list,
    required this.compactor,
    required this.team,
    this.sessionWithin = const Duration(minutes: 1),
    this.compactWait = const Duration(minutes: 5),
    this.autoAfter = const Duration(days: 7),
    this.autoEvery = const Duration(hours: 1),
    DateTime Function()? now,
    void Function(String message)? logLine,
  }) : _now = now ?? DateTime.now,
       _logLine = logLine ?? ((_) {});

  final AgentService agents;
  final ChatList list;
  final Compactor compactor;
  final TeamService team;

  /// How long after its terminal started an agent may report its session.
  final Duration sessionWithin;

  /// How long a pause waits for the compaction it sent to end.
  final Duration compactWait;

  /// How long without a turn before a chat's agents pause on their own.
  final Duration autoAfter;

  /// How often the server looks for agents to pause on their own.
  final Duration autoEvery;

  final DateTime Function() _now;
  final void Function(String message) _logLine;

  /// Each chat's pause while it runs: a second one shares it.
  final _going = <int, Future<void>>{};

  /// The chats whose running pause Pause now joined: one waiting for its
  /// turn's end interrupts it instead, and so do its members'.
  final _hurried = <int>{};
  final _hurry = StreamController<int>.broadcast(sync: true);

  /// The agents whose pause's own `/compact` runs: their turn doesn't end
  /// an auto-pause.
  final _compacting = <int>{};
  Timer? _auto;

  /// The Pause all that holds the agents now, until Resume all or Cancel
  /// ends it (S95).
  _PauseAll? _all;

  /// Whether Pause all holds the language servers (S161), as [allMoves]
  /// last told: from its pull until Resume all, or until the last chat it
  /// held leaves it by its own resume; and once the server started again,
  /// while a chat it holds is still held ([start]).
  var _holding = false;

  /// Each move of Pause all's hold on the language servers ([_holding]):
  /// true as it begins, false as it ends. They stop for it, and none
  /// starts until it ends.
  Stream<bool> get allMoves => _allMoves.stream;
  final _allMoves = StreamController<bool>.broadcast(sync: true);

  /// Every change of the chats, a deletion included
  /// ([AgentService.chatChanges]): Pause all's hold is read again from
  /// their marks at each.
  StreamSubscription<ChatChange>? _heldMoves;

  /// Pause all's hold on the language servers is [holds] now, told to
  /// them.
  void _holdIs(bool holds) {
    _holding = holds;
    if (!_allMoves.isClosed) _allMoves.add(holds);
  }

  /// Reads Pause all's hold from the chats' marks (S161, rule B): it holds
  /// while any chat is held by it (Chat.inPauseAll), and is told when that
  /// moves. Nothing else is kept that a change could miss.
  void _readHold() {
    final holds = agents.chats.values.any((chat) => chat.inPauseAll);
    if (holds != _holding) _holdIs(holds);
  }

  /// Tells the waits of the pauses that a call-off ended.
  final _calledOff = StreamController<void>.broadcast(sync: true);

  /// Finishes each pause a restart cut short, Pause all's included,
  /// resumes each paused chat that holds a message that wakes it, and
  /// looks for agents to pause on their own now and every [autoEvery].
  ///
  /// It recovers only the steps the chats' marks still owe (S161, rule B;
  /// Chat.pauseMarkOwed), in order: each pause cut short at its mark
  /// finishes first; a Pause all's owed pause goes on for each chat still
  /// running; and each owed resume, Resume all's or a chat's own, comes
  /// back once its pause has ended, a coordinator before its members. A
  /// pause owed but never under way, cut short before its mark, ends there,
  /// as it always did. Pause all's hold is read from the marks.
  Future<void> start() async {
    _auto = Timer.periodic(autoEvery, (_) => _autoPause());
    _heldMoves = agents.chatChanges.listen((_) => _readHold());
    try {
      await agents.untilRead();
    } on AgentException catch (error) {
      _logLine('could not look at the paused chats: ${error.message}');
      return;
    }
    final resumes = <int, String>{};
    for (final chat in agents.chats.values) {
      final chatId = chat.id!;
      final by = chat.pauseMarkOwed ? chat.pauseMarkBy : null;
      if (by != null && AgentService.isResumeOperation(by)) {
        resumes[chatId] = by;
      }
      // A relaunch's agent ends again each time hc is back instead (§8.6).
      if (chat.pausing &&
          !chat.relaunching &&
          (agents.agentOf(chatId)?.live ?? false)) {
        // Marked before the restart: nothing more is typed, it ends, a
        // pause under way, which an owed resume lets end before it looks.
        final ended = _once(chatId, () => agents.endForPause(chatId));
        unawaited(
          _logged(
            chatId,
            by == null || resumes.containsKey(chatId)
                ? ended
                : ended.whenComplete(() => agents.retirePauseMark(chatId, by)),
          ),
        );
      } else if (by != null && !resumes.containsKey(chatId)) {
        // A Pause all's pause goes on for a chat still running; any other
        // pause owed ends here: its chat is paused, or its pause was never
        // under way.
        if (by.startsWith('pause-all:') && _isLive(chatId)) {
          _takeForAll(_all ??= _PauseAll(this), chatId, by: by, now: false);
        } else {
          unawaited(_logged(chatId, agents.retirePauseMark(chatId, by)));
        }
      } else if (chat.pausedAt != null &&
          agents.wakingHeld(chatId) &&
          !chat.resuming &&
          !resumes.containsKey(chatId)) {
        unawaited(_logged(chatId, agents.resume(chatId)));
      }
    }
    if (resumes.isNotEmpty) unawaited(_resumeOwed(resumes));
    // A Pause all holding chats as the server stopped holds still: no
    // language server starts until they leave it (S161).
    _readHold();
    _autoPause();
  }

  Future<void> close() async {
    _auto?.cancel();
    await _heldMoves?.cancel();
    await _hurry.close();
    await _calledOff.close();
    await _allMoves.close();
  }

  /// Pause all (S95; §21; shell.md, A handbrake, not a button), as [begin]
  /// does for one chat: completes once every running agent's pause is
  /// under way, each as [pause] pauses one, all at once, a coordinator
  /// beside its members rather than after them. With [now], each
  /// interrupts its turn, and a Pause all that waits joins in. Each chat it
  /// takes is marked held by it (Chat.inPauseAll), for its row and for a
  /// restart, which pauses those still running.
  ///
  /// Throws [AgentException] `blocked` while any running agent is blocked,
  /// on an Allow?, a member's with its coordinator too, or on its own
  /// dialog, naming each: nothing pauses.
  Future<void> pauseAll({bool now = false}) async {
    await agents.untilRead();
    final running = [
      for (final chat in agents.chats.values)
        if (_isLive(chat.id!)) chat.id!,
    ];
    final blocks = [for (final chatId in running) ?blockOf(chatId)];
    if (blocks.isNotEmpty) {
      throw AgentException(
        kind: AgentErrorKind.blocked,
        message:
            'nothing paused: answer ${blocks.length > 1 ? 'them' : 'it'} '
            'first · ${blocks.join(' · ')}',
      );
    }
    final all = _all ??= _PauseAll(this);
    // An operation of its own, which takes each running chat's mark, held
    // (S161, rule B): the hold is read from them.
    final by = agents.newPauseOperation('pause-all');
    await agents.takePauseMarks(running, by: by, held: true);
    for (final chatId in running) {
      _takeForAll(all, chatId, by: by, now: now);
    }
  }

  /// Pauses the running agents of [chatIds] (S129: a project's rename), all
  /// at once, each as [pause] pauses one, after its turn's end, or with
  /// [now] at once, its turn interrupted as Pause now interrupts it,
  /// and completes once each is paused. Returns each of [chatIds] that's
  /// paused then and wasn't before: those it paused, and a member its
  /// coordinator's pause paused with it, as one whose launch hc answered
  /// only meanwhile. Pause all's mark holds none of them: Resume all
  /// leaves them, and a restart finishes a pause under way and resumes
  /// none.
  ///
  /// Throws [AgentException]: `blocked` while one of them is blocked, as
  /// [pauseAll] names it, nothing paused; `stopped`, naming each, when one
  /// didn't pause, as one that reported no session, or ended, once the
  /// others' pauses ended and those it paused resumed (resumeEach).
  Future<List<int>> pauseEach(
    Iterable<int> chatIds, {
    bool now = false,
  }) async {
    await agents.untilRead();
    final asked = chatIds.toList();
    final pausedBefore = {
      for (final chatId in asked)
        if (agents.chat(chatId)?.pausedAt != null) chatId,
    };
    final running = [
      for (final chatId in asked)
        if (_isLive(chatId)) chatId,
    ];
    final blocks = [for (final chatId in running) ?blockOf(chatId)];
    if (blocks.isNotEmpty) {
      throw AgentException(
        kind: AgentErrorKind.blocked,
        message:
            'nothing paused: answer ${blocks.length > 1 ? 'them' : 'it'} '
            'first · ${blocks.join(' · ')}',
      );
    }
    final errors = <int, String>{};
    await Future.wait([
      for (final chatId in running)
        pause(chatId, now: now).catchError((Object error) {
          errors[chatId] = error is AgentException ? error.message : '$error';
        }),
    ]);
    final paused = [
      for (final chatId in asked)
        if (!pausedBefore.contains(chatId) &&
            agents.chat(chatId)?.pausedAt != null)
          chatId,
    ];
    final failed = [
      for (final chatId in running)
        if (!paused.contains(chatId))
          'chat $chatId didn\'t pause'
              '${errors[chatId] == null ? '' : ': ${errors[chatId]}'}',
    ];
    if (failed.isEmpty) return paused;
    await resumeEach(paused);
    throw AgentException(
      kind: AgentErrorKind.stopped,
      message: failed.join(' · '),
    );
  }

  /// Resumes each of [chatIds] that's paused, as [AgentService.resume]
  /// does, with its session in its folder, a coordinator before its
  /// members (S129). Completes once each resume ended, with each chat
  /// that didn't resume and why: one that can't is logged, and stays
  /// paused.
  Future<Map<int, String>> resumeEach(List<int> chatIds) async {
    final failed = <int, String>{};
    Future<void> back(int chatId) async {
      if (_going[chatId] case final going?) {
        await going.then<void>((_) {}, onError: (Object _) {});
      }
      if (agents.chat(chatId)?.pausedAt == null) return;
      try {
        await agents.resume(chatId);
      } on Object catch (error) {
        _logLine('could not resume chat $chatId: $error');
        failed[chatId] = error is AgentException ? error.message : '$error';
      }
    }

    final leads = [
      for (final chatId in chatIds)
        if (!chatIds.contains(agents.chat(chatId)?.coordinatorChatId)) chatId,
    ];
    await Future.wait([
      for (final lead in leads)
        back(lead).then(
          (_) => Future.wait([
            for (final chatId in chatIds)
              if (agents.chat(chatId)?.coordinatorChatId == lead) back(chatId),
          ]),
        ),
    ]);
    return failed;
  }

  /// What blocks [chatId]'s agent from pausing, as Pause all names it, or
  /// null: an Allow?, whoever has it, or hc's word that it's blocked, on
  /// its own dialog. Either holds its turn, and refuses its keys.
  String? blockOf(int chatId) {
    final agent = agents.agentOf(chatId);
    if (agent == null) return null;
    if (agent.pendingApprovals.firstOrNull case final ask?) {
      return 'chat $chatId\'s Allow?, ${ask.tool}: ${ask.summary}';
    }
    final status = agent.status;
    if (status?.state == AgentState.blocked) {
      final kind = status?.blockKind;
      return 'chat $chatId is blocked on its own dialog'
          '${kind == null ? '' : ' ($kind)'}';
    }
    return null;
  }

  /// Pauses [chatId]'s agent for [all], as its operation [by]'s step,
  /// once while it pauses for it. Pause now joins its pause that waits: it
  /// interrupts the turn.
  void _takeForAll(
    _PauseAll all,
    int chatId, {
    required String by,
    required bool now,
  }) {
    if (now && _going.containsKey(chatId) && _hurried.add(chatId)) {
      _hurry.add(chatId);
    }
    if (!all.taking.add((by, chatId))) return;
    unawaited(
      _pauseForAll(
        all,
        chatId,
        by: by,
        now: now,
      ).whenComplete(() => all.taking.remove((by, chatId))),
    );
  }

  /// [chatId]'s pause for [all], operation [by]'s step: its own, which only
  /// Cancel calls off; or the one under way, as an auto-pause's, which a
  /// turn may end first, its own following while [by] still owns the
  /// chat's mark (S161, rule B). Its mark is retired as it ends, paused,
  /// called off or failed, while [by] still owns it.
  Future<void> _pauseForAll(
    _PauseAll all,
    int chatId, {
    required String by,
    required bool now,
  }) async {
    try {
      while (!all.ended && _isLive(chatId) && agents.owesPause(chatId, by)) {
        final going = _going[chatId];
        if (going == null) {
          try {
            await _once(
              chatId,
              () => _pause(chatId, now: now, callOff: all, by: by),
            );
          } on Object catch (error) {
            if (!all.ended) {
              _logLine(
                'chat $chatId\'s pause for Pause all didn\'t end: $error',
              );
            }
          }
          return;
        }
        await going.then<void>((_) {}, onError: (Object _) {});
        // Once that pause has left [_going], which its end does after this.
        await Future<void>.delayed(Duration.zero);
      }
    } finally {
      await agents.retirePauseMark(chatId, by);
    }
  }

  /// Resume all, and Pause all's Cancel (S95; §21): ends the Pause all,
  /// calling off each of its pauses short of its mark, which leaves its
  /// agent running, and resumes each agent it holds that stopped, or stops
  /// at its mark, as [AgentService.resume] does, with its session in its
  /// folder, a coordinator before its members. Each chat leaves Pause all
  /// at once, as it's pulled, and one that can't come back stays paused
  /// (S161, rule B). Returns those chats, as they stood, at once, for the
  /// app to reopen their panels; the resumes go on, each failure logged.
  Future<List<int>> resumeAll() async {
    await agents.untilRead();
    _all?.end();
    _all = null;
    final held = [
      for (final chat in agents.chats.values)
        if (chat.inPauseAll) chat,
    ];
    // An operation of its own, which takes every held chat's mark at once,
    // no longer held: the hold ends as it's pulled (S161, rule B).
    final by = agents.newPauseOperation('resume-all');
    await agents.takePauseMarks(
      [
        for (final chat in held) chat.id!,
      ],
      by: by,
      held: false,
    );
    unawaited(_resumeOwed({for (final chat in held) chat.id!: by}));
    return [
      for (final chat in held)
        if (chat.pausedAt != null || chat.pausing) chat.id!,
    ];
  }

  /// Brings back each chat of [owed], its resume owed by the operation it
  /// names, once its pause has ended: a coordinator, then its members
  /// (S161, rule B). Each step acts only while its operation still owns
  /// and owes the chat's mark, after each wait too: one a later pause took
  /// stays as it is. One whose pause was called off runs on, its step
  /// ended; one that can't come back is logged, and stays paused, no
  /// longer held.
  Future<void> _resumeOwed(Map<int, String> owed) async {
    Future<void> back(int chatId) async {
      final by = owed[chatId]!;
      if (_going[chatId] case final going?) {
        await going.then<void>((_) {}, onError: (Object _) {});
      }
      if (!agents.owesPause(chatId, by)) return;
      final chat = agents.chat(chatId);
      if (chat == null) return;
      try {
        if (chat.pausedAt == null) {
          await agents.retirePauseMark(chatId, by);
        } else {
          await agents.resume(chatId, by: by);
        }
      } on Object catch (error) {
        _logLine('could not bring chat $chatId back for $by: $error');
      }
    }

    final held = owed.keys.toList();
    final leads = [
      for (final chatId in held)
        if (!held.contains(agents.chat(chatId)?.coordinatorChatId)) chatId,
    ];
    await Future.wait([
      for (final lead in leads)
        back(lead).then(
          (_) => Future.wait([
            for (final chatId in held)
              if (agents.chat(chatId)?.coordinatorChatId == lead) back(chatId),
          ]),
        ),
    ]);
  }

  /// Archive (S101; agents.md, A chat's menu, Archived chats): chat
  /// [chatId] is marked archived, a coordinator's members with it, then
  /// its agent pauses as [begin] pauses it, a coordinator's members first,
  /// and a member that runs under a coordinator that doesn't pauses alone.
  /// One paused already stays so. Completes once the marks are kept and
  /// the pauses are under way.
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's.
  Future<void> archive(int chatId) async {
    final team = await _teamOf(chatId);
    await agents.markArchived(team, at: _now());
    final lead = _isLive(chatId);
    for (final each in team) {
      // A coordinator's pause takes its members.
      if (!_isLive(each) || (lead && each != chatId)) continue;
      unawaited(
        pause(each).then<void>(
          (_) {},
          onError: (Object error) {
            _logLine(
              'chat $each\'s pause for its archive didn\'t finish: '
              '$error',
            );
          },
        ),
      );
    }
  }

  /// Reopen (S101; agents.md, Archived chats, Reopen at its foot): chat
  /// [chatId]'s mark goes, a coordinator's members' with it, and each one
  /// paused resumes with its session, as [AgentService.resume] does, the
  /// coordinator before its members; one whose pause is still under way,
  /// as one waiting for its turn's end, once it's paused. Completes once
  /// each is back; one that can't come back is logged, and stays paused,
  /// reopened.
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's.
  Future<void> reopen(int chatId) async {
    final team = await _teamOf(chatId);
    await agents.markArchived(team, at: null);
    Future<void> back(int each) async {
      if (_going[each] case final going?) {
        await going.then<void>((_) {}, onError: (Object _) {});
      }
      if (agents.chat(each)?.pausedAt == null) return;
      try {
        await agents.resume(each);
      } on Object catch (error) {
        _logLine('could not resume chat $each as it reopened: $error');
      }
    }

    await back(chatId);
    await Future.wait([
      for (final each in team)
        if (each != chatId) back(each),
    ]);
  }

  /// Chat [chatId], then its members for a coordinator's.
  ///
  /// Throws [AgentException] `notFound` for a chat that isn't this
  /// server's.
  Future<List<int>> _teamOf(int chatId) async {
    await agents.untilRead();
    final chat = agents.chat(chatId);
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    return [
      chatId,
      if (chat.coordinatorChatId == null)
        for (final member in agents.chats.values)
          if (member.coordinatorChatId == chatId) member.id!,
    ];
  }

  /// Starts pausing chat [chatId]'s agent (§21, The calls answer at once),
  /// as [pause] does, and completes once its pause is under way: the chat
  /// is this server's and its agent live; at once for one paused already.
  /// Its row says pausing until the agent is paused; a pause that can't
  /// finish leaves it as it was, the log saying why.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `stopped` for one with no live agent.
  Future<void> begin(int chatId, {bool now = false}) async {
    await agents.untilRead();
    final chat = agents.chat(chatId);
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    if (chat.pausedAt != null) return;
    _live(chatId);
    unawaited(
      pause(chatId, now: now).then<void>(
        (_) {},
        onError: (Object error) {
          _logLine('chat $chatId\'s pause didn\'t finish: $error');
        },
      ),
    );
  }

  /// Pauses chat [chatId]'s agent (§21), and completes once it is paused;
  /// at once for one paused already. With [now], it interrupts the turn
  /// instead of waiting for its end. A coordinator first refuses new
  /// starts, lets those it accepted end, pauses its members, then itself.
  /// A second pause while one runs shares it; Pause now joins one that
  /// waits for its turn's end, which then interrupts it.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `stopped` for one with no live agent, or whose agent ended
  /// while it waited.
  ///
  /// It's an operation on the chat's pause mark of its own (S161, rule B;
  /// Chat.pauseMarkBy), which takes it, superseding any step a Pause all
  /// or Resume all owes there, and retires it as it ends.
  Future<void> pause(int chatId, {bool now = false}) async {
    if (now && _going.containsKey(chatId) && _hurried.add(chatId)) {
      _hurry.add(chatId);
    }
    final by = agents.newPauseOperation('pause');
    final taken = agents.takePauseMarks([chatId], by: by);
    final paused = _once(
      chatId,
      () => _pause(chatId, now: now, callOff: null, by: by),
    );
    try {
      await taken;
      await paused;
    } finally {
      await agents.retirePauseMark(chatId, by);
    }
  }

  Future<void> _once(int chatId, Future<void> Function() pause) {
    if (_going[chatId] case final going?) return going;
    final paused = pause();
    _going[chatId] = paused;
    unawaited(
      paused.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
        if (identical(_going[chatId], paused)) {
          _going.remove(chatId);
          _hurried.remove(chatId);
        }
      }),
    );
    return paused;
  }

  /// Whether [chatId]'s pause goes now: asked so, or joined by Pause now,
  /// its own or its coordinator's.
  bool _isNow(int chatId, bool now) {
    if (now || _hurried.contains(chatId)) return true;
    final coordinator = agents.chat(chatId)?.coordinatorChatId;
    return coordinator != null && _hurried.contains(coordinator);
  }

  /// A pause that [callOff] may call off before its mark: an auto-pause's
  /// or Pause all's. Pause all's pauses a coordinator beside its members.
  ///
  /// It's operation [by]'s, whose mark a coordinator's members take. A
  /// resume taking the chat's mark meanwhile stops it before its next
  /// effect (S161, rule B).
  Future<void> _pause(
    int chatId, {
    required bool now,
    required _CallOff? callOff,
    required String by,
  }) async {
    await agents.untilRead();
    final chat = agents.chat(chatId);
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    if (chat.pausedAt != null) return;
    final since = chat.pauseMarkBy;
    _live(chatId);
    final coordinator = chat.coordinatorChatId == null;
    final together = callOff is _PauseAll;
    if (coordinator) agents.teamPausing(chatId, on: true);
    // Its row says pausing from here until its agent is paused (§21).
    list.pauseUnderWay(chatId, on: true);
    try {
      if (coordinator) {
        // No new member, those it started ended or in, then each of them.
        await team.closeStarts(chatId);
        final members = [
          for (final member in agents.chats.values)
            if (member.coordinatorChatId == chatId &&
                (agents.agentOf(member.id!)?.live ?? false))
              member.id!,
        ];
        // Each is its pause's too, while it still pauses its coordinator;
        // one it started as Pause all began is Pause all's, held.
        agents.checkPauseMark(chatId, since, resuming: false);
        await agents.takePauseMarks(
          members,
          by: by,
          held: together ? true : null,
        );
        final paused = Future.wait([
          for (final member in members)
            _once(
                  member,
                  () => _pause(member, now: now, callOff: callOff, by: by),
                )
                .catchError((Object error) {
                  if (!(callOff?.ended ?? false)) {
                    _logLine('could not pause chat $member: $error');
                  }
                })
                .whenComplete(() => agents.retirePauseMark(member, by)),
        ]);
        if (together) {
          await Future.wait([
            paused,
            _pauseOne(chatId, now: now, callOff: callOff, since: since),
          ]);
        } else {
          await paused;
          await _pauseOne(chatId, now: now, callOff: callOff, since: since);
        }
      } else {
        await _pauseOne(chatId, now: now, callOff: callOff, since: since);
      }
    } finally {
      list.pauseUnderWay(chatId, on: false);
      if (coordinator) {
        team.openStarts(chatId);
        agents.teamPausing(chatId, on: false);
      }
    }
  }

  /// Steps 1 to 4 for [chatId]'s agent; [callOff], once ended, stops them
  /// before its mark, as a resume taking the chat's mark since it stood at
  /// [since] does (S161, rule B).
  Future<void> _pauseOne(
    int chatId, {
    required bool now,
    required _CallOff? callOff,
    required String? since,
  }) async {
    bool calledOff() =>
        (callOff?.ended ?? false) ||
        agents.pauseMarkTurned(chatId, since, resuming: false);
    void check() {
      callOff?.check();
      agents.checkPauseMark(chatId, since, resuming: false);
    }

    while (true) {
      // 1. Its turn's end, or a pause now's interruption; Pause now
      // joining while it waits interrupts the turn it waits for.
      var hurried = _isNow(chatId, now);
      var interrupted = false;
      while (true) {
        check();
        if (hurried &&
            !interrupted &&
            !compactor.settled(chatId, byTurn: false)) {
          interrupted = true;
          await agents.interrupt(_live(chatId).id);
        }
        final waited = hurried;
        final ready = await _untilReady(
          chatId,
          () =>
              compactor.settled(chatId, byTurn: !waited) ||
              (!waited && _isNow(chatId, now)) ||
              calledOff(),
        );
        _live(chatId);
        check();
        if (!ready) {
          // Its session's time ran out while it waited (§21).
          _logLine('chat $chatId reported no session to resume: stopping it');
          await agents.stop(_live(chatId).id);
          return;
        }
        hurried = _isNow(chatId, now);
        if (waited || !hurried || compactor.settled(chatId)) break;
      }
      check();
      // 2. Its compaction, when its context is over the threshold.
      if ((list.rowOf(chatId)?.contextTokens ?? 0) > compactor.threshold) {
        _compacting.add(chatId);
        try {
          // After Pause now's interruption as after a turn's end.
          if (await compactor.compactFor(
            chatId,
            CompactionCause.pause,
            byTurn: !hurried,
          )) {
            final compacted = await _until(
              () =>
                  ((list.rowOf(chatId)?.contextTokens ?? 0) <=
                          compactor.threshold &&
                      compactor.settled(chatId, byTurn: false)) ||
                  !_isLive(chatId) ||
                  calledOff(),
              timeout: compactWait,
            );
            if (!compacted) {
              _logLine(
                'chat $chatId\'s compaction didn\'t end in time: pausing',
              );
            }
          }
        } finally {
          _compacting.remove(chatId);
          callOff?.rebase(chatId);
        }
        _live(chatId);
      }
      // 3. The session, then the mark in its lane.
      final session = await _sessionOf(chatId);
      if (session == null) {
        _logLine('chat $chatId reported no session to resume: stopping it');
        await agents.stop(_live(chatId).id);
        return;
      }
      check();
      final marked = await agents.markPausing(
        chatId,
        session,
        ready: () =>
            compactor.settled(chatId, byTurn: !hurried) && !calledOff(),
      );
      if (marked) break;
      // A message went in before the mark: its turn first.
      check();
    }
    // 4. Its terminal's end.
    await agents.endForPause(chatId);
  }

  /// Waits until [ready], or [chatId]'s agent ends; while it reports no
  /// session, only until [sessionWithin] after its terminal started
  /// (§21, Pause needs the session). False when that time ran out first.
  Future<bool> _untilReady(int chatId, bool Function() ready) async {
    bool done() => ready() || !_isLive(chatId);
    while (true) {
      if (done()) return true;
      if (agents.sessionOf(chatId) != null) return _until(done);
      final left = _sessionLeft(chatId);
      if (left.isNegative) return false;
      final reached = await _until(
        () => done() || agents.sessionOf(chatId) != null,
        timeout: left,
      );
      if (!reached) return false;
    }
  }

  /// How long [chatId]'s agent has left to report its session.
  Duration _sessionLeft(int chatId) {
    final started = agents.startedAt(chatId) ?? _now();
    return started.add(sessionWithin).difference(_now());
  }

  /// The session [chatId]'s agent reports, waiting for it until
  /// [sessionWithin] after its terminal started; null when none came.
  Future<String?> _sessionOf(int chatId) async {
    if (agents.sessionOf(chatId) case final session?) return session;
    final left = _sessionLeft(chatId);
    if (!left.isNegative) {
      await _until(
        () => agents.sessionOf(chatId) != null || !_isLive(chatId),
        timeout: left,
      );
    }
    _live(chatId);
    return agents.sessionOf(chatId);
  }

  bool _isLive(int chatId) => agents.agentOf(chatId)?.live ?? false;

  /// [chatId]'s live agent. Throws [AgentException] `stopped` when it has
  /// none.
  AgentView _live(int chatId) {
    final agent = agents.agentOf(chatId);
    if (agent == null || !agent.live) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: 'chat $chatId has no agent running to pause',
      );
    }
    return agent;
  }

  /// Waits until [done], as the chats, the fleet, hc's answers and the held
  /// messages move; false when [timeout] passed first.
  Future<bool> _until(bool Function() done, {Duration? timeout}) async {
    if (done()) return true;
    final reached = Completer<bool>();
    void check(Object? _) {
      if (!reached.isCompleted && done()) reached.complete(true);
    }

    final subscriptions = [
      list.changes.listen(check),
      agents.watchFleet().listen(check),
      agents.lanesAnswered.listen(check),
      agents.chatChanges.listen(check),
      agents.heldGone.listen(check),
      _hurry.stream.listen(check),
      _calledOff.stream.listen(check),
    ];
    final timer = timeout == null
        ? null
        : Timer(timeout, () {
            if (!reached.isCompleted) reached.complete(false);
          });
    try {
      return await reached.future;
    } finally {
      timer?.cancel();
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    }
  }

  /// Pauses the agents of each chat that had no turn for [autoAfter],
  /// unless one of them, a coordinator's members included, is in a turn,
  /// as one blocked on you is (§21). A turn in any of them, but the pause's
  /// own `/compact`, ends it: an agent already marked still pauses, the
  /// rest stay live.
  void _autoPause() {
    final due = _now().subtract(autoAfter);
    for (final chat in agents.chats.values.toList()) {
      final chatId = chat.id!;
      // A member's team pauses with its coordinator.
      if (chat.coordinatorChatId case final coordinator?
          when agents.agentOf(coordinator)?.live ?? false) {
        continue;
      }
      final agent = agents.agentOf(chatId);
      if (agent == null ||
          !agent.live ||
          chat.pausing ||
          _going.containsKey(chatId)) {
        continue;
      }
      final team = [
        chatId,
        for (final member in agents.chats.values)
          if (member.coordinatorChatId == chatId &&
              (agents.agentOf(member.id!)?.live ?? false))
            member.id!,
      ];
      if (!team.every((each) => _lastTurn(each).isBefore(due))) continue;
      if (team.any((each) => !_resting(each))) continue;
      _logLine('chat $chatId had no turn for $autoAfter: pausing it');
      final auto = _AutoPause(this, team)..watch();
      // An operation of its own on the chat's mark (S161, rule B).
      final by = agents.newPauseOperation('pause');
      final taken = agents.takePauseMarks([chatId], by: by);
      final paused = _once(
        chatId,
        () => _pause(chatId, now: false, callOff: auto, by: by),
      );
      unawaited(
        taken
            .then((_) => paused)
            .then<void>(
              (_) {},
              onError: (Object error) {
                _logLine('chat $chatId\'s auto-pause stopped: $error');
              },
            )
            .whenComplete(
              () => Future.wait([
                auto.close(),
                agents.retirePauseMark(chatId, by),
              ]),
            ),
      );
    }
  }

  /// Whether [chatId]'s agent is out of any turn: idle or done.
  bool _resting(int chatId) {
    final state = agents.agentOf(chatId)?.status?.state;
    return state == AgentState.idle || state == AgentState.done;
  }

  /// When [chatId]'s agent last had a turn, or began, or came back.
  DateTime _lastTurn(int chatId) => [
    agents.chat(chatId)!.createdAt,
    ?list.rowOf(chatId)?.lastTurnEndedAt,
    ?agents.lastResumedAt(chatId),
  ].reduce((a, b) => a.isAfter(b) ? a : b);

  Future<void> _logged(int chatId, Future<Object?> step) => step.then<void>(
    (_) {},
    onError: (Object error) {
      _logLine('could not finish chat $chatId\'s pause or resume: $error');
    },
  );
}

/// What calls pauses off before their agents' marks (§21): a turn, for an
/// auto-pause; Cancel, for Pause all.
sealed class _CallOff {
  /// Whether it called them off.
  bool get ended;

  /// Throws once it called them off.
  void check();

  /// [chatId]'s turn as it is after its pause's own `/compact`.
  void rebase(int chatId) {}
}

/// One pull of Pause all (S95): every running agent's pause, which Resume
/// all, as its Cancel, calls off before its mark.
final class _PauseAll extends _CallOff {
  _PauseAll(this.pauses);

  final Pauses pauses;

  /// The chats it pauses now, each once for each of its operations.
  final taking = <(String, int)>{};

  @override
  bool ended = false;

  /// Calls its pauses off, and tells those that wait.
  void end() {
    ended = true;
    if (!pauses._calledOff.isClosed) pauses._calledOff.add(null);
  }

  @override
  void check() {
    if (ended) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: 'Resume all called Pause all off',
      );
    }
  }
}

/// One auto-pause of a chat's [team] (§21), which a turn in any of them
/// ends, but the pause's own `/compact`.
final class _AutoPause extends _CallOff {
  _AutoPause(this.pauses, this.team);

  final Pauses pauses;
  final List<int> team;

  /// Whether a turn ended it.
  @override
  bool ended = false;

  final _turns = <int, DateTime?>{};
  final _subscriptions = <StreamSubscription<Object?>>[];

  void watch() {
    for (final chatId in team) {
      _turns[chatId] = pauses.list.rowOf(chatId)?.lastTurnEndedAt;
    }
    _subscriptions
      ..add(pauses.list.changes.listen((_) => _look()))
      ..add(pauses.agents.watchFleet().listen((_) => _look()));
  }

  void _look() {
    if (ended) return;
    for (final chatId in team) {
      if (pauses._compacting.contains(chatId)) continue;
      // A paused one, its terminal gone, is out of the watch.
      if (pauses.agents.agentOf(chatId) == null) continue;
      if (!pauses._resting(chatId) ||
          pauses.list.rowOf(chatId)?.lastTurnEndedAt != _turns[chatId]) {
        ended = true;
        pauses._logLine('chat $chatId had a turn: its auto-pause ends');
        return;
      }
    }
  }

  /// [chatId]'s turn as it is after its pause's own `/compact`.
  @override
  void rebase(int chatId) =>
      _turns[chatId] = pauses.list.rowOf(chatId)?.lastTurnEndedAt;

  /// Throws once a turn ended it, before an agent's mark.
  @override
  void check() {
    _look();
    if (ended) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: 'a turn ended the auto-pause',
      );
    }
  }

  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }
}
