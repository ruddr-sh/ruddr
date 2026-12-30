import 'dart:async';

import '../agents/agent_machine.dart' as m;
import '../agents/agent_moves.dart' show AgentMovedEvent;
import '../agents/agent_service.dart'
    show AgentService, ChatChange, WithSession;
import '../cron.dart';
import '../decisions/decision_service.dart' show DecisionService;
import '../decisions/owed_lines.dart';
import '../generated/protocol.dart';
import '../machine/disk_writes.dart';
import '../said_time.dart';
import '../serial.dart';
import '../server_clock.dart';
import '../team/team_service.dart';
import '../tells_in_order.dart';
import '../transcripts/adapter.dart' show routineNote;
import 'routine_words.dart';

/// What keeps the routines' times: Serverpod's Future Calls, as the server
/// runs them (RoutineFutureCalls).
abstract interface class RoutineTimes {
  /// Asks to be told as routine [routineId]'s time [at] comes
  /// ([Routines.timeCame]), in place of any asked for it before.
  Future<void> ask(int routineId, DateTime at);

  /// Asks no more for routine [routineId].
  Future<void> cancel(int routineId);
}

/// The routines (S682; routines.md): what agents do by themselves at a time
/// that comes back. An agent sets one for its own chat with `ruddr routine
/// set`, and Ruddr keeps its time, on the PC's clock, and gives the agent
/// its instructions as each one comes.
///
/// - **Its time** is one call of [RoutineTimes], for its next run, asked
///   again as each comes ([timeCame]). The next is counted from the one
///   that came, never from the clock, so a clock that steps back brings no
///   time twice.
/// - **A run is owed** ([Routine.dueAt]) from its time until its agent took
///   it, in the database, so a restart keeps it: once, however many of its
///   times came meanwhile, the latest of them. It goes as every line an
///   agent is owed ([OwedLines]), in a message of its own, once its agent
///   rests: a chat at work takes it at its turn's end.
/// - **One that starts fresh** ([Routine.startsFresh]; S705) starts its
///   chat fresh first, by Start fresh's own path ([textOf]), once for the
///   run it owes ([Routine.startedFresh]), and goes into the new session.
///   Where that would end what its agent left running, which may never end
///   itself, the run goes on in the conversation, and says why
///   ([notFreshWords]).
/// - **Ruddr's own pause ends for it,** the weekly one's and a restart's;
///   yours, a limit's and a rename's hold it until the chat goes on
///   ([m.ResumeCause.routine]).
/// - **An archived chat's stop,** and count on from its Reopen; a deleted
///   chat's go with it.
///
/// In the thread, a run's line is its message's in its agent's transcript,
/// which opens its turn ([ChatItemKind.routineRun]); one set, changed,
/// turned off or on, or deleted has a line from the server's records
/// ([linesOf]).
final class Routines implements OwedRuns {
  Routines({
    required this.withSession,
    required this.team,
    required this.times,
    this.offsetAt = localOffsetAt,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  final WithSession withSession;

  /// Who calls.
  final TeamService team;

  final RoutineTimes times;

  /// The PC's offset from UTC, on whose clock each cron is read.
  final Duration Function(DateTime at) offsetAt;

  final DateTime Function() _now;
  final void Function(String message) _log;

  AgentService get agents => team.agents;

  /// Every routine, by its row's id, the deleted ones kept for Undo among
  /// them, each with its words.
  final _rows = <int, Routine>{};

  /// Each chat's lines, oldest first.
  final _lines = <int, List<RoutineMove>>{};

  /// The runs a chat resumed for, each once: a run whose resume failed
  /// waits for the chat to go on.
  final _woke = <(int, DateTime)>{};

  /// Every write, one after another.
  final _lock = Serial('routines');

  final _owed = TellsInOrder<int>();

  /// Each chat whose routines moved, or that moved with some.
  Stream<int> get moved => _moved.stream;

  /// Each move of a routine, or of a chat that has one, as [watch] reads
  /// them again.
  final _moved = TellsInOrder<int>();
  final _subscriptions = <StreamSubscription<Object?>>[];

  /// Whether the rows are read.
  final _read = Completer<void>()..future.ignore();

  /// Whether what came while no server ran is settled ([follow]).
  var _follows = false;
  var _closed = false;

  /// How long after its time a run still counts as on it: its line names
  /// when it was due past that.
  static const late = saysDuePast;

  /// How long a deleted one is kept for its Undo.
  static const _keptDeleted = Duration(days: 1);

  /// The most characters of a name.
  static const _longestName = 80;

  @override
  Stream<int> get owed => _owed.stream;

  /// Reads the routines and their lines.
  Future<void> start() async {
    final (rows, lines) = await withSession((session) async {
      await DiskWrites.atStart(
        () => Routine.db.deleteWhere(
          session,
          where: (t) => t.deletedAt < _now().toUtc().subtract(_keptDeleted),
        ),
      );
      return (
        await Routine.db.find(session, orderBy: (t) => t.id),
        await RoutineMove.db.find(session, orderBy: (t) => t.id),
      );
    });
    rows.forEach(_keep);
    for (final line in lines) {
      (_lines[line.chatId] ??= []).add(line);
    }
    if (!_read.isCompleted) _read.complete();
  }

  /// Follows the agents once the server's state is whole
  /// ([AgentService.ready]), settling first what came while no server ran:
  /// a time that passed is due now, once; each next one is asked for again.
  Future<void> follow() async {
    if (_closed) return;
    _subscriptions
      ..add(
        agents.followWhole<AgentMovedEvent>(
          agents.moved,
          (it) => _chatMoved(it.chatId),
        ),
      )
      ..add(
        agents.followWhole<ChatChange>(
          agents.chatChanges,
          (it) => _chatMoved(it.chat.id!),
        ),
      )
      // A run that came while Pause all stood wakes its chat once the last
      // agent is let go (S696).
      ..add(
        agents.followWhole<bool>(agents.pauseAllMoves, (holds) {
          if (holds) return;
          _rows.values.map((row) => row.chatId).toSet().forEach(_wake);
        }),
      );
    try {
      await agents.ready;
    } on Object {
      return;
    }
    await _lock.run(() async {
      if (_closed) return;
      _follows = true;
      for (final row in _rows.values.toList()) {
        if (row.deletedAt == null) await _logged(row, () => _settle(row));
      }
    });
    _rows.values.map((row) => row.chatId).toSet().forEach(_owes);
  }

  Future<void> close() async {
    _closed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    if (!_read.isCompleted) {
      _read.completeError(StateError('the routines are closed'));
    }
    await _owed.close();
    await _moved.close();
  }

  // The app's.

  /// Project [projectId]'s routines, those of the chats in no project for
  /// null: all of them first, in the order they were set, then each that
  /// changed, or went, until it's no longer listened to. An archived chat's
  /// are none of them.
  Stream<RoutinesEvent> watch(int? projectId) => _followed(
    () =>
        (row) =>
            _stands(row) && agents.chat(row.chatId)?.projectId == projectId,
  );

  /// The routines that go with chat [chatId] as it's deleted, as Delete's
  /// question names them (S745): its own and, a coordinator's, its members'
  /// ([AgentService.goingWith]), an archived chat's among them, though they
  /// stopped with it. Told as [watch]'s; none for a chat this server
  /// doesn't have.
  Stream<RoutinesEvent> watchWith(int chatId) => _followed(() {
    final going = agents.goingWith(chatId).toSet();
    return (row) => row.deletedAt == null && going.contains(row.chatId);
  });

  /// The routines [among] has as it's asked, which it is each time one
  /// moves: all of them first, then each that changed, or went.
  Stream<RoutinesEvent> _followed(
    bool Function(Routine row) Function() among,
  ) async* {
    await _read.future;
    await agents.untilRead();
    yield* Stream.multi((watcher) {
      Map<int, Routine> now() {
        final has = among();
        return {
          for (final row in _rows.values)
            if (has(row)) row.id!: row,
        };
      }

      var told = now();
      watcher.add(
        RoutinesEvent(
          kind: RoutinesEventKind.snapshot,
          routines: told.values.toList(),
        ),
      );
      final moves = _moved.stream.listen((_) {
        final before = told;
        told = now();
        for (final id in before.keys) {
          if (told.containsKey(id)) continue;
          watcher.add(
            RoutinesEvent(kind: RoutinesEventKind.removed, routineId: id),
          );
        }
        for (final MapEntry(key: id, value: row) in told.entries) {
          if (before[id] case final was? when _reads(was) == _reads(row)) {
            continue;
          }
          watcher.add(
            RoutinesEvent(kind: RoutinesEventKind.changed, routine: row),
          );
        }
      }, onDone: watcher.close);
      watcher.onCancel = moves.cancel;
    });
  }

  /// What the app reads of [row].
  static Object _reads(Routine row) => (
    row.name,
    row.instructions,
    row.runs,
    row.nextAt,
    row.active,
    row.startsFresh ?? false,
  );

  /// Your switch: turns routine [id] on, from its next time on, or off, a
  /// run it's owed with it.
  ///
  /// Throws [AgentException] `notFound` for none that stands.
  Future<void> setActive(int id, bool active) => _lock.run(
    () => _turned(_standing(id), active, by: GoalActor.you),
  );

  /// Your Delete: takes routine [id] away at once, kept a while for
  /// [undelete].
  ///
  /// Throws [AgentException] `notFound` as [setActive].
  Future<void> delete(int id) =>
      _lock.run(() => _deleted(_standing(id), by: GoalActor.you));

  /// Undo of Delete: routine [id] as it was, its run owed among it, and its
  /// line in the thread gone. One of its times that came meanwhile is due.
  /// One that stands stays as it is.
  ///
  /// Throws [AgentException]: `notFound` for none kept; `invalid` once its
  /// chat has another of its name.
  Future<void> undelete(int id) => _lock.run(() async {
    final row = _rows[id];
    if (row == null) throw _notFound('no routine $id to bring back');
    if (row.deletedAt == null) return;
    if (_named(row.chatId, row.name) != null) {
      throw _invalid('this chat has another routine named "${row.name}" now');
    }
    final line = _lines[row.chatId]
        ?.where(
          (it) => it.step == RoutineStep.deleted && it.name == row.name,
        )
        .lastOrNull;
    final back = await _write(
      row.copyWith(deletedAt: null),
      without: line,
    );
    if (line != null) {
      _lines[row.chatId]!.remove(line);
      agents.tellLineGone(row.chatId, _itemOf(line).id);
    }
    await _settle(back);
  });

  // The agents' CLI.

  /// `ruddr routine set <name> --cron "<cron>"`: sets the caller's routine
  /// [name] to run at [cron] with [instructions], each run starting the
  /// chat fresh first with [startsFresh], its `--fresh` (S705), or changes
  /// the one so named, off as it was if it was. Returns the CLI's line,
  /// what Ruddr understood: `The week's posts · Sundays at 10:00, next on
  /// 27 December`, with ` · starts fresh` after it for one that does.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live chat;
  /// `invalid` for a member's, whose coordinator sets it, a blank name or
  /// blank instructions, a cron it can't read or that never comes, or one
  /// with less than an hour between two runs.
  Future<String> set(
    String token,
    String name,
    String cron,
    String instructions, {
    bool startsFresh = false,
  }) async {
    final caller = await team.callerOf(token);
    if (caller.coordinatorChatId != null) {
      throw _invalid(
        'a member sets no routine: ask your coordinator, which sets it in '
        'its own chat',
      );
    }
    final called = name.trim();
    if (called.isEmpty) throw _invalid('set needs the routine\'s name');
    if (called.contains('\n') || called.length > _longestName) {
      throw _invalid(
        'a routine\'s name is one line of up to $_longestName characters',
      );
    }
    final text = DecisionService.trimmedMarkdown(instructions);
    if (text.isEmpty) {
      throw _invalid(
        'give its instructions: routine set "$called" --cron "$cron" '
        "<<'MD'",
      );
    }
    final fields = cron.trim().split(RegExp(r'\s+')).join(' ');
    final read = Cron.parse(fields);
    if (read == null) {
      throw _invalid(
        'no cron "$cron": five fields, the minute, the hour, the day of the '
        'month, the month and the day of the week from 0, Sunday, as '
        '"0 10 * * 0" for Sundays at 10:00',
      );
    }
    if (read.minutes.length > 1) {
      throw _invalid(
        '"$cron" runs again within the hour: a routine\'s runs are an hour '
        'apart or more, and a loop is for minutes',
      );
    }
    if (read.next(after: _now(), offsetAt: offsetAt) == null) {
      throw _invalid('"$cron" never comes');
    }
    return _lock.run(() async {
      final was = _named(caller.id!, called);
      if (was == null) {
        final made = await _write(
          Routine(
            chatId: caller.id!,
            name: called,
            instructions: text,
            active: true,
            startsFresh: startsFresh,
            cron: fields,
          ),
        );
        await _tellLine(made, RoutineStep.wasSet, by: GoalActor.agent);
        await _settle(made);
      } else if (was.cron != fields ||
          was.instructions != text ||
          (was.startsFresh ?? false) != startsFresh) {
        // Its times changed: what it's owed at the ones before goes.
        final now = was.copyWith(instructions: text, startsFresh: startsFresh);
        final changed = await _write(
          was.cron == fields
              ? now
              : now.copyWith(cron: fields, nextAt: null, dueAt: null),
        );
        await _tellLine(changed, RoutineStep.changed, by: GoalActor.agent);
        await _settle(changed);
      }
      return _sayOf(_named(caller.id!, called)!);
    });
  }

  /// `ruddr routine ls`: the caller's routines, a line each as [set] says
  /// it, in the order they were set; `no routines set` for none.
  ///
  /// Throws [AgentException] `unauthorized` as [set].
  Future<String> list(String token) async {
    final caller = await team.callerOf(token);
    final lines = [
      for (final row in _rows.values)
        if (row.chatId == caller.id && row.deletedAt == null) _sayOf(row),
    ];
    return lines.isEmpty ? 'no routines set' : lines.join('\n');
  }

  /// `ruddr routine on <name>` and `off <name>`: turns the caller's routine
  /// [name] on, from its next time on, or off. Returns its line, as [set].
  ///
  /// Throws [AgentException]: `unauthorized` as [set]; `notFound` for no
  /// routine of the caller's so named.
  Future<String> turn(String token, String name, {required bool on}) async {
    final caller = await team.callerOf(token);
    return _lock.run(() async {
      final row = _calledBy(caller, name);
      await _turned(row, on, by: GoalActor.agent);
      return _sayOf(_rows[row.id]!);
    });
  }

  /// `ruddr routine drop <name>`: deletes the caller's routine [name].
  /// Returns `The week's posts · dropped`.
  ///
  /// Throws [AgentException] as [turn].
  Future<String> drop(String token, String name) async {
    final caller = await team.callerOf(token);
    return _lock.run(() async {
      final row = _calledBy(caller, name);
      await _deleted(row, by: GoalActor.agent);
      return '${row.name} · dropped';
    });
  }

  // Its times.

  /// Routine [routineId]'s time [at] came, as [RoutineTimes] was asked to
  /// tell: its run is owed, and its next asked for. One whose time has
  /// moved past [at] since is asked for as it stands; one deleted, off or
  /// in an archived chat does nothing; and before [follow], which settles
  /// every one itself, so does each.
  Future<void> timeCame(int routineId, DateTime at) => _lock.run(() async {
    final row = _rows[routineId];
    if (!_follows || row == null || !_runs(row)) return;
    if (row.nextAt case final next? when !next.isAfter(at)) {
      await _due(row, came: at);
    } else {
      await _settle(row);
    }
  });

  /// Whether [row] is one its chat shows: neither deleted nor an archived
  /// or deleted chat's.
  bool _stands(Routine row) =>
      row.deletedAt == null &&
      agents.chat(row.chatId) != null &&
      agents.rowOf(row.chatId)?.archivedAt == null;

  /// Whether [row]'s times come.
  bool _runs(Routine row) => row.active && _stands(row);

  /// Squares [row] with its chat and the clock: one that doesn't run has no
  /// next time and owes no run; one that does has its next, due where that
  /// passed, else asked for.
  Future<void> _settle(Routine row) async {
    if (!_runs(row)) {
      if (row.nextAt != null || row.dueAt != null) {
        await _write(row.copyWith(nextAt: null, dueAt: null));
      }
      await times.cancel(row.id!);
      return;
    }
    final now = _now().toUtc();
    if (row.nextAt case final next? when !next.isAfter(now)) {
      return _due(row, came: now);
    }
    // The one it has stands, unless the PC's zone moved since, so a clock
    // that stepped back never brings a time that came again.
    final next = switch (row.nextAt) {
      final next? when _isIts(row, next) => next,
      _ => _nextOf(row, after: now),
    };
    if (next != row.nextAt) await _write(row.copyWith(nextAt: next));
    if (next != null) await times.ask(row.id!, next);
    // One it still owes as the server starts wakes its chat too.
    _wake(row.chatId);
    _owes(row.chatId);
  }

  /// [row]'s time came by [came], or by now: it owes its run, due at the
  /// latest of its times that did, and asks for the next.
  Future<void> _due(Routine row, {required DateTime came}) async {
    final now = _now().toUtc();
    final by = now.isAfter(came) ? now : came;
    var due = row.nextAt!;
    var next = _nextOf(row, after: due);
    while (next != null && !next.isAfter(by)) {
      due = next;
      next = _nextOf(row, after: due);
    }
    await _write(row.copyWith(dueAt: due, nextAt: next));
    if (next != null) await times.ask(row.id!, next);
    _wake(row.chatId);
    _owes(row.chatId);
  }

  /// Whether [at] is one of [row]'s times on the PC's clock as it is now.
  bool _isIts(Routine row, DateTime at) =>
      _nextOf(row, after: at.subtract(const Duration(minutes: 1))) == at;

  DateTime? _nextOf(Routine row, {required DateTime after}) =>
      Cron.parse(row.cron ?? '')?.next(after: after, offsetAt: offsetAt);

  /// Chat [chatId]'s record or its row moved: its routines stop with its
  /// archive and count on from its Reopen, a run they owe wakes it or goes
  /// in, and what the app shows of them follows.
  void _chatMoved(int? chatId) {
    if (chatId == null || _closed) return;
    final rows = [
      for (final row in _rows.values)
        if (row.chatId == chatId && row.deletedAt == null) row,
    ];
    if (rows.isEmpty) return;
    bool stale(Routine row) =>
        _runs(row) ? row.nextAt == null : row.nextAt != null;
    if (rows.any(stale)) {
      unawaited(
        _lock.run(() async {
          for (final row in _rows.values.toList()) {
            if (row.chatId == chatId && row.deletedAt == null && stale(row)) {
              await _logged(row, () => _settle(row));
            }
          }
        }),
      );
    }
    _tellMoved(chatId);
    _wake(chatId);
    _owes(chatId);
  }

  /// Wakes chat [chatId]'s agent for a run it's owed, once for each, where
  /// it stands paused: its record says whose pause ends for it
  /// ([m.ResumeCause.routine]).
  void _wake(int chatId) {
    const wakes = m.Resume(why: m.ResumeCause.routine);
    if (agents.recordOf(chatId)?.stand is! m.Paused) return;
    if (agents.refusalOf(chatId, wakes) != null) return;
    final owed = [
      for (final row in _rows.values)
        if (row.chatId == chatId && _runs(row) && row.dueAt != null)
          (row.id!, row.dueAt!),
    ];
    // Each marked, though the first alone wakes it.
    if (!owed.map(_woke.add).toList().contains(true)) return;
    unawaited(
      agents
          .ask(chatId, wakes)
          .then<void>(
            (_) {},
            onError: (Object error) =>
                _log('could not wake chat $chatId for its routine: $error'),
          ),
    );
  }

  // Its runs, as the lines an agent is owed.

  /// Tells chat [chatId] owed, while it is.
  void _owes(int chatId) {
    if (owes(chatId) && !_owed.isClosed) _owed.add(chatId);
  }

  /// Whether chat [chatId]'s agent rests: its last turn ended and nothing
  /// waits on it, a command it left running aside, which may never end; one
  /// a limit or a lost connection cut short rests once it went on.
  bool _rests(int chatId) => switch (agents.recordOf(chatId)) {
    final record? =>
      record.stand is m.Running &&
          record.settledWith(held: record.held, shells: true),
    null => false,
  };

  /// Whether [row]'s chat starts fresh before the run it owes: its routine
  /// says so, and it hasn't yet. One whose agent named no session has said
  /// nothing there: it's fresh as it stands.
  bool _freshFirst(Routine row) =>
      (row.startsFresh ?? false) &&
      !(row.startedFresh ?? false) &&
      (agents.recordOf(row.chatId)?.hasSession ?? false);

  @override
  bool owes(int chatId) => owedTo(chatId).isNotEmpty;

  /// The runs chat [chatId]'s agent is owed now, the first due first, each
  /// a message of its own ([routineNote]): none while it works.
  @override
  List<OwedLine> owedTo(int chatId) {
    if (!_rests(chatId)) return const [];
    return [
      for (final row in _rows.values)
        if (row.chatId == chatId && _runs(row))
          if (row.dueAt case final due?)
            (
              id: row.id!,
              at: due,
              line: _noteOf(row),
            ),
    ]..sort((a, b) => a.at.compareTo(b.at));
  }

  /// [row]'s run as its agent gets it, saying when it was due where it
  /// comes late, and why it doesn't start fresh, [notFresh], where its
  /// routine does.
  String _noteOf(Routine row, {String? notFresh}) => routineNote(
    name: row.name,
    instructions: row.instructions,
    due: switch (row.dueAt) {
      final due? when _now().toUtc().difference(due) > late => due,
      _ => null,
    },
    notFresh: notFresh,
    offsetAt: offsetAt,
  );

  /// Run [id] as it goes in. One that starts its chat fresh first
  /// ([_freshFirst]) does, as its role's between units
  /// ([AgentService.startFreshForRoutine]), and that it did is kept, so a
  /// restart starts it fresh no second time. What its agent left running is
  /// read first, as before any launch at its rest (Relaunches): where a
  /// fresh start would end it, the run goes in as it stands, with why.
  @override
  Future<String?> textOf(int id) async {
    final row = _rows[id];
    if (row == null || !_freshFirst(row)) {
      return row == null ? null : _noteOf(row);
    }
    final chatId = row.chatId;
    await agents.readBackground(chatId);
    if (await agents.startFreshForRoutine(chatId)) {
      await _lock.run(() async {
        final now = _rows[id];
        if (now?.dueAt == null) return;
        await _write(now!.copyWith(startedFresh: true));
      });
      return null;
    }
    // At work since, or held by a rename: it waits for its rest.
    final live = agents.recordOf(chatId)?.liveTerminal;
    if (!_rests(chatId) || live == null || !(live.holdsLaunch || live.shells)) {
      return null;
    }
    return _noteOf(
      row,
      notFresh: notFreshWords(
        agents.backgroundRunning(chatId),
        wakes: live.wakes.isNotEmpty,
      ),
    );
  }

  @override
  Future<void> given(Iterable<int> ids, {DateTime? due}) => _lock.run(() async {
    for (final id in ids) {
      final row = _rows[id];
      if (row?.dueAt == null) continue;
      if (due != null && !row!.dueAt!.isAtSameMomentAs(due)) continue;
      _woke.removeWhere((it) => it.$1 == id);
      await _write(row!.copyWith(dueAt: null));
    }
  });

  /// Forgets the routines of chats [ids], deleted (S101; agents.md,
  /// Delete), whose rows went with the chats' own ([AgentService.forget]).
  Future<void> forgetChats(Iterable<int> ids) => _lock.run(() async {
    final gone = [
      for (final row in _rows.values)
        if (ids.contains(row.chatId)) row.id!,
    ];
    gone.forEach(_rows.remove);
    ids.forEach(_lines.remove);
    ids.forEach(_tellMoved);
    for (final id in gone) {
      await times.cancel(id);
    }
  });

  // Its lines in the thread.

  /// Chat [chatId]'s lines of its routines, oldest first.
  List<ChatItem> linesOf(int chatId) => [
    for (final line in _lines[chatId] ?? const <RoutineMove>[]) _itemOf(line),
  ];

  static ChatItem _itemOf(RoutineMove line) => ChatItem(
    id: 'routine:${line.id}',
    kind: ChatItemKind.routine,
    truncated: false,
    running: false,
    queued: false,
    at: line.at,
    routine: RoutineLine(
      name: line.name,
      step: line.step,
      by: line.by,
      runs: line.runs,
    ),
  );

  /// Keeps [row]'s [step], done [by] its agent or you, now, and shows it in
  /// its chat's thread. One the database refuses is logged, and the change
  /// stands without it.
  Future<void> _tellLine(
    Routine row,
    RoutineStep step, {
    required GoalActor by,
  }) async {
    final RoutineMove line;
    try {
      line = await withSession(
        (session) => RoutineMove.db.insertRow(
          session,
          RoutineMove(
            chatId: row.chatId,
            at: _now().toUtc(),
            step: step,
            by: by,
            name: row.name,
            runs: row.runs,
          ),
        ),
      );
    } on Object catch (error) {
      _log('could not record chat ${row.chatId}\'s routine line: $error');
      return;
    }
    (_lines[row.chatId] ??= []).add(line);
    agents.tellLine(row.chatId, _itemOf(line));
  }

  // The changes, under the lock.

  /// Turns [row] on, from its next time on, or off; nothing for one that
  /// is already.
  Future<void> _turned(
    Routine row,
    bool active, {
    required GoalActor by,
  }) async {
    if (row.active == active) return;
    final turned = await _write(
      row.copyWith(active: active, nextAt: null, dueAt: null),
    );
    await _tellLine(
      turned,
      active ? RoutineStep.turnedOn : RoutineStep.turnedOff,
      by: by,
    );
    await _settle(turned);
  }

  /// Takes [row] away, as it stands, kept for its Undo.
  Future<void> _deleted(Routine row, {required GoalActor by}) async {
    await _write(row.copyWith(deletedAt: _now().toUtc()));
    await _tellLine(row, RoutineStep.deleted, by: by);
    await times.cancel(row.id!);
  }

  /// Writes [changed], a new one with no id, and tells what the app shows
  /// of it; with [without], the line its Undo takes back, in one
  /// transaction. One that owes no run has started fresh for none.
  Future<Routine> _write(Routine changed, {RoutineMove? without}) async {
    final row = changed.dueAt == null
        ? changed.copyWith(startedFresh: null)
        : changed;
    final written = await withSession(
      (session) => session.db.transaction((transaction) async {
        if (without != null) {
          await RoutineMove.db.deleteRow(
            session,
            without,
            transaction: transaction,
          );
        }
        return row.id == null
            ? Routine.db.insertRow(session, row, transaction: transaction)
            : Routine.db.updateRow(session, row, transaction: transaction);
      }),
    );
    final kept = _keep(written);
    _tellMoved(kept.chatId);
    return kept;
  }

  /// Keeps [row] with its words and whose clock they're on, which its row
  /// doesn't hold.
  Routine _keep(Routine row) {
    final cron = Cron.parse(row.cron ?? '');
    return _rows[row.id!] = row.copyWith(
      runs: cron == null ? null : wordsOfCron(cron),
      clockOffset: cron != null && namesTimesOfDay(cron)
          ? offsetAt(row.nextAt ?? _now()).inMinutes
          : null,
    );
  }

  void _tellMoved(int chatId) {
    if (!_moved.isClosed) _moved.add(chatId);
  }

  /// Whether chat [chatId] has a routine to show, on or off, as its row's
  /// door asks (ChatList.hasRoutines).
  bool any(int chatId) =>
      _rows.values.any((row) => row.chatId == chatId && _stands(row));

  /// [change] of [row], its failure logged: the others go on.
  Future<void> _logged(Routine row, Future<void> Function() change) async {
    try {
      await change();
    } on Object catch (error) {
      _log('routine ${row.id}: $error');
    }
  }

  // The names.

  /// Chat [chatId]'s routine named [name], its case aside; none for one
  /// deleted.
  Routine? _named(int chatId, String name) {
    final called = name.trim().toLowerCase();
    return _rows.values
        .where(
          (row) =>
              row.chatId == chatId &&
              row.deletedAt == null &&
              row.name.toLowerCase() == called,
        )
        .firstOrNull;
  }

  Routine _calledBy(Chat caller, String name) =>
      _named(caller.id!, name) ??
      (throw _notFound('you have no routine "${name.trim()}"'));

  Routine _standing(int id) => switch (_rows[id]) {
    final row? when row.deletedAt == null => row,
    _ => throw _notFound('no routine $id'),
  };

  /// [row] as the CLI says it: its name, its words, its next run or that
  /// it's off, and that it starts fresh, where it does.
  String _sayOf(Routine row) => [
    row.name,
    [
      ?row.runs,
      if (row.nextAt case final next?)
        nextWords(next, words: row.runs, now: _now(), offsetAt: offsetAt)
      else
        'off',
    ].join(', '),
    if (row.startsFresh ?? false) 'starts fresh',
  ].join(' · ');

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  static AgentException _notFound(String message) =>
      AgentException(kind: AgentErrorKind.notFound, message: message);
}
