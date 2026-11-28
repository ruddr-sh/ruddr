import 'dart:async';

import 'package:serverpod/serverpod.dart' show Session, Transaction;

import '../agents/agent_service.dart' show AgentService, WithSession;
import '../decisions/owed_lines.dart';
import '../generated/protocol.dart';
import '../team/team_service.dart';
import 'units.dart';

/// The agents' asks to be woken (S157; protocol/p1 A): no agent holds a
/// call to wait, it asks the server, which keeps the ask in its database
/// and fires it once. `ruddr wake land <unit>` waits for a land of that
/// unit of its team to end, landed or failed; `ruddr wake rest <name>` for
/// that agent's turn to end and it to rest.
///
/// A land's ask fires in the transaction of the unit's step that ends its
/// land ([Units]): its landed step, or the coordinator's wake of a land
/// that committed nothing. A rest's fires once its agent rests, as the
/// units tell it ([Units.rests]). Either one's line is owed as a unit's
/// is ([OwedLines]): typed in once, as a line of a `<ruddr-watch>`
/// message, after a pause or a restart too, and never resuming its agent.
/// One fired while the units gather its chat's wakes goes with them, in
/// the same message.
///
/// Every write goes under the units' lock ([Units.locked]), so an ask
/// never comes between a land's check of its asks and its step.
final class Wakes implements OwedLines {
  Wakes({
    required this.withSession,
    required this.team,
    required this.units,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  final WithSession withSession;

  /// Who calls, and the names of the caller's team.
  final TeamService team;

  /// The units, whose lands fire the asks, and whose rests the rest asks
  /// wait for.
  final Units units;

  final DateTime Function() _now;
  final void Function(String message) _log;

  AgentService get agents => team.agents;

  /// The asks that wait, and those fired whose line is still owed, by
  /// their rows' ids.
  final _asks = <int, WakeAsk>{};

  /// The chat a rest ask is being written for, under the units' lock, one
  /// at a time, and whether it was seen resting meanwhile, before its ask
  /// was among [_asks]: that rest fires it once it's kept.
  final _restsAsked = <int, bool>{};

  /// The asks whose agent was seen resting, as it rested, each fired once
  /// the units' lock lets it be written, whatever its agent does by then,
  /// and kept here until it is.
  final _restsSeen = <int>{};

  /// Whether the last write of [_restsSeen] failed, logged once.
  var _firesFail = false;

  final _owed = StreamController<int>.broadcast(sync: true);
  final _subscriptions = <StreamSubscription<Object?>>[];
  var _closed = false;

  @override
  Stream<int> get owed => _owed.stream;

  /// Reads the asks that wait and the lines still owed.
  Future<void> start() async {
    final rows = await withSession(
      (session) => WakeAsk.db.find(
        session,
        where: (t) => t.toldAt.equals(null),
        orderBy: (t) => t.id,
      ),
    );
    _asks
      ..clear()
      ..addAll({for (final row in rows) row.id!: row});
  }

  /// Follows the agents as they rest, for the rest asks, and owes what a
  /// stop left owed, once the server's state is whole
  /// ([AgentService.ready], S216): an agent's rest is its record's as hc
  /// runs it.
  Future<void> follow() async {
    if (_closed) return;
    void moved(int? chatId) {
      if (chatId != null) _restMoved(chatId);
    }

    void follow<T>(Stream<T> events, void Function(T event) onEvent) =>
        _subscriptions.add(agents.followWhole<T>(events, onEvent));
    follow(agents.chatChanges, (change) => moved(change.chat.id));
    follow(agents.watchFleet(), (event) => moved(event.agent?.chatId));
    follow(
      agents.lanesAnswered,
      (agentId) => moved(agents.chatIdOfAgent(agentId)),
    );
    // Its record's moves, as the units follow them: whether it rests is
    // its record's (S168), which can settle after the rest have shown.
    follow(agents.moved, (event) => moved(event.chatId));
    if (units.compactor case final compactor?) {
      follow(compactor.list.changes, (event) => moved(event.row?.chatId));
    }
    try {
      await agents.ready;
    } on Object {
      return;
    }
    if (_closed) return;
    for (final ask in _asks.values.toList()) {
      if (ask.firedAt == null && ask.restChatId != null) {
        _restMoved(ask.restChatId!);
      }
    }
    for (final chatId in {
      for (final ask in _asks.values)
        if (ask.line != null) ask.chatId,
    }) {
      if (owes(chatId) && !_owed.isClosed) _owed.add(chatId);
    }
  }

  Future<void> close() async {
    _closed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    await _owed.close();
  }

  /// Forgets the asks [chatIds] made, deleted (S101; agents.md, Delete),
  /// whose rows went with their chats'.
  Future<void> forgetChats(Iterable<int> chatIds) {
    final ids = chatIds.toSet();
    return units.locked(() async {
      _asks.removeWhere((_, ask) => ids.contains(ask.chatId));
    });
  }

  // The asks.

  /// Asks the server to wake the caller once a land of its team's unit
  /// [name] ends, landed or failed, as `ruddr wake land` does. Returns the
  /// CLI's line, `w3 · wakes you once S154's land ends`. For a unit landed
  /// already, `S154 landed already as f79b83e`, one whose last land failed
  /// and was not called again, `S154's land ended already: not landed: …`,
  /// or one dropped, which no land ends, it says so and keeps nothing.
  ///
  /// Throws [AgentException]: `unauthorized` for a [token] of no live
  /// chat; `notFound` for a unit the caller's team hasn't.
  Future<String> land(String token, String name) async {
    final caller = await team.callerOf(token);
    final teamId = caller.coordinatorChatId ?? caller.id!;
    return units.locked(() async {
      final unit = units.unitNamed(teamId, name);
      switch (unit.status) {
        case UnitStatus.landed:
          final commit = units.landedAs(unit);
          return '${unit.name} landed already'
              '${commit == null ? '' : ' as $commit'}';
        case UnitStatus.dropped:
          return '${unit.name} was dropped, so no land of it ends';
        default:
          if (units.landFailed(unit) case final words?) {
            return '${unit.name}\'s land ended already: $words';
          }
          final ask = await _insert(
            WakeAsk(
              chatId: caller.id!,
              kind: WakeKind.land,
              unitId: unit.id,
              target: unit.name,
              at: _now().toUtc(),
            ),
          );
          return '${_codeOf(ask)} · wakes you once ${_awaited(ask)}';
      }
    });
  }

  /// Asks the server to wake the caller once the agent [name] names, of
  /// its team or any chat as `chat:12`, as `agent send` finds it, ends its
  /// turn and rests, as `ruddr wake rest` does. Returns the CLI's line,
  /// `w4 · wakes you once reviewer rests`; for one resting now,
  /// `reviewer rests now`, keeping nothing.
  ///
  /// Throws [AgentException]: `unauthorized` as [land]; `notFound` for a
  /// name no one in the team has, or a number no chat has; `invalid` for
  /// the caller's own; `stopped` for one whose agent has ended.
  Future<String> rest(String token, String name) async {
    final caller = await team.callerOf(token);
    final target = team.chatReached(caller, name);
    final agent = agents.agentOf(target.id!);
    final row = agents.rowOf(target.id!);
    if (row?.pausedAt == null &&
        (row?.endedAt != null || agent == null || !agent.live)) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: '$name has ended, so it rests no more',
      );
    }
    final targetId = target.id!;
    return units.locked(() async {
      if (units.rests(targetId)) return '$name rests now';
      // A rest seen while it's written fires it once it's kept.
      _restsAsked[targetId] = false;
      try {
        final ask = await _insert(
          WakeAsk(
            chatId: caller.id!,
            kind: WakeKind.rest,
            restChatId: targetId,
            target: name,
            at: _now().toUtc(),
          ),
        );
        if (_restsAsked[targetId] ?? false) {
          _restsSeen.add(ask.id!);
          try {
            await _fireRestsSeen();
          } on Object catch (error) {
            _log('could not fire ${_codeOf(ask)} on $name\'s rest: $error');
            _firesFail = true;
          }
        }
        return '${_codeOf(ask)} · wakes you once ${_awaited(ask)}';
      } finally {
        _restsAsked.remove(targetId);
      }
    });
  }

  /// The caller's asks that wait, oldest first, a line each as its ask
  /// printed it, as `ruddr wake list` lists them; `no wakes asked` for
  /// none.
  ///
  /// Throws [AgentException] `unauthorized` as [land].
  Future<String> list(String token) async {
    final caller = await team.callerOf(token);
    final waiting = [
      for (final ask in _asks.values)
        if (ask.chatId == caller.id && ask.firedAt == null)
          '${_codeOf(ask)} · wakes you once ${_awaited(ask)}',
    ];
    return waiting.isEmpty ? 'no wakes asked' : waiting.join('\n');
  }

  /// Drops the caller's ask [code], as `w3`, that waits, as `ruddr wake
  /// drop` does: it fires no more. Returns `w3 · dropped`.
  ///
  /// Throws [AgentException]: `unauthorized` as [land]; `notFound` for no
  /// ask of the caller's so named; `invalid` for one that fired already.
  Future<String> drop(String token, String code) async {
    final caller = await team.callerOf(token);
    final id = _code.hasMatch(code) ? int.parse(code.substring(1)) : null;
    return units.locked(() async {
      final ask = id == null ? null : _asks[id];
      if (ask == null || ask.chatId != caller.id) {
        throw AgentException(
          kind: AgentErrorKind.notFound,
          message: _code.hasMatch(code)
              ? 'you have no wake $code waiting'
              : 'no wake $code: a wake is named as w3',
        );
      }
      if (ask.line case final line?) {
        throw AgentException(
          kind: AgentErrorKind.invalid,
          message: '$code fired already: $line',
        );
      }
      await withSession((session) => WakeAsk.db.deleteRow(session, ask));
      _asks.remove(ask.id);
      return '$code · dropped';
    });
  }

  /// [ask] written, and kept as one that waits.
  Future<WakeAsk> _insert(WakeAsk ask) async {
    final saved = await withSession(
      (session) => WakeAsk.db.insertRow(session, ask),
    );
    _asks[saved.id!] = saved;
    return saved;
  }

  /// An ask's name, `w` and its row's id.
  static final _code = RegExp(r'^w[1-9][0-9]*$');

  static String _codeOf(WakeAsk ask) => 'w${ask.id}';

  /// What [ask] waits for, as its line says it.
  static String _awaited(WakeAsk ask) => switch (ask.kind) {
    WakeKind.land => '${ask.target}\'s land ends',
    _ => '${ask.target} rests',
  };

  // The fires.

  /// Fires, in [transaction], the asks that wait for a land of the units
  /// [unitIds], which ended as [words] say: `landed as f79b83e`, or the
  /// words of the land that failed. Called by the units, under their lock,
  /// in the transaction of the step that ends it; [fired] keeps them once
  /// it's committed.
  Future<List<WakeAsk>> firingLand(
    Session session,
    Transaction transaction,
    Iterable<int> unitIds,
    String Function(WakeAsk ask) words,
  ) async {
    final ids = unitIds.toSet();
    final at = _now().toUtc();
    return [
      for (final ask in _asks.values.toList())
        if (ask.firedAt == null && ids.contains(ask.unitId))
          await WakeAsk.db.updateRow(
            session,
            ask.copyWith(
              line: 'wake ${_codeOf(ask)} · ${ask.target} ${words(ask)}',
              firedAt: at,
            ),
            transaction: transaction,
          ),
    ];
  }

  /// Keeps [asks], fired in a transaction now committed, owed to their
  /// chats.
  void fired(List<WakeAsk> asks) {
    for (final ask in asks) {
      _asks[ask.id!] = ask;
    }
    for (final chatId in {for (final ask in asks) ask.chatId}) {
      if (!_owed.isClosed) _owed.add(chatId);
    }
  }

  /// Chat [chatId]'s agent moved, and may rest now: if it does, the asks
  /// that wait for it are seen resting, as it rests, and fire once the
  /// units' lock lets them be written, though it works again by then; one
  /// being written fires once it's kept ([rest]). Whatever was seen and
  /// not yet written goes with any agent's move, so a rest whose write
  /// failed is written once the database takes it again.
  void _restMoved(int chatId) {
    if (_closed) return;
    if (units.rests(chatId)) {
      if (_restsAsked.containsKey(chatId)) _restsAsked[chatId] = true;
      _restsSeen.addAll([
        for (final ask in _asks.values)
          if (ask.firedAt == null && ask.restChatId == chatId) ask.id!,
      ]);
    }
    if (_restsSeen.isEmpty) return;
    unawaited(
      units.locked(_fireRestsSeen).catchError((Object error) {
        // Once, until a write goes through again.
        if (!_firesFail) {
          _log('could not fire the wakes on chat $chatId\'s rest: $error');
        }
        _firesFail = true;
      }),
    );
  }

  /// Fires the asks seen resting ([_restsSeen]) that still wait, in one
  /// transaction, each kept among them until it's written: one whose
  /// write failed goes again with the agents' next move ([_restMoved]).
  /// Called under the units' lock.
  Future<void> _fireRestsSeen() async {
    _restsSeen.removeWhere(
      (id) => switch (_asks[id]) {
        final ask? => ask.firedAt != null,
        null => true,
      },
    );
    final asks = [for (final id in _restsSeen) _asks[id]!];
    if (asks.isEmpty) return;
    final at = _now().toUtc();
    final woken = await withSession(
      (session) => session.db.transaction(
        (transaction) async => [
          for (final ask in asks)
            await WakeAsk.db.updateRow(
              session,
              ask.copyWith(
                line: 'wake ${_codeOf(ask)} · ${ask.target} rests',
                firedAt: at,
              ),
              transaction: transaction,
            ),
        ],
      ),
    );
    _restsSeen.removeAll([for (final ask in woken) ask.id]);
    _firesFail = false;
    fired(woken);
  }

  // The lines.

  /// Chat [chatId]'s lines fired and not told, oldest first; none while
  /// the units gather its wakes, which they go with.
  List<WakeAsk> _dueFor(int chatId) {
    if (units.gathering(chatId)) return const [];
    return [
      for (final ask in _asks.values)
        if (ask.chatId == chatId && ask.line != null) ask,
    ];
  }

  @override
  bool owes(int chatId) => _dueFor(chatId).isNotEmpty;

  @override
  List<OwedLine> owedTo(int chatId) => [
    for (final ask in _dueFor(chatId))
      (id: ask.id!, at: ask.firedAt!, line: ask.line!),
  ];

  @override
  Future<void> given(Iterable<int> ids) => units.locked(() async {
    final now = _now().toUtc();
    for (final id in ids) {
      final ask = _asks[id];
      if (ask == null || ask.line == null) continue;
      await withSession(
        (session) => WakeAsk.db.updateRow(
          session,
          ask.copyWith(toldAt: now),
          columns: (t) => [t.toldAt],
        ),
      );
      _asks.remove(id);
    }
  });
}
