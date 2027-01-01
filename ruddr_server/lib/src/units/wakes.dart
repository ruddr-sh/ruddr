import 'dart:async';

import 'package:serverpod/serverpod.dart' show Session, Transaction;

import '../agents/agent_service.dart' show AgentService, WithSession;
import '../decisions/owed_lines.dart';
import '../generated/protocol.dart';
import '../said_time.dart';
import '../server_clock.dart';
import '../sleeps.dart';
import '../team/team_service.dart';
import '../tells_in_order.dart';
import 'tries.dart' show Tries;
import 'unit_rows.dart';
import 'units.dart';

/// The agents' asks to be woken (S157; protocol/p1 A): no agent holds a
/// call to wait, it asks the server, which keeps the ask in its database
/// and fires it once. `ruddr wake land <unit>` waits for a land of that
/// unit of its team to end, landed or failed; `ruddr wake rest <name>` for
/// that agent's turn to end and it to rest; `ruddr wake at <time>` for a
/// set time, such as a limit's reset (S297). `ruddr unit try` asks one too,
/// for its tests on GitHub to end (S679; [Tries]).
///
/// A land's ask fires in the transaction of the unit's step that ends its
/// land ([Units]): its landed step, or the coordinator's wake of a land
/// that committed nothing. A rest's fires once its agent rests, as the
/// units tell it ([Units.rests]); a time's, once its time came, by its
/// timer, or as the server starts past it. Each one's line is owed as a
/// unit's is ([OwedLines]): typed in once, as a line of a `<ruddr-watch>`
/// message, after a pause or a restart too, and never resuming its agent.
/// One fired while the units gather its chat's wakes goes with them, in
/// the same message. Until its line went in, it holds its agent's stall
/// ([waitsFor]; S297).
///
/// Every write goes under the units' lock ([Units.locked]), so an ask
/// never comes between a land's check of its asks and its step.
///
/// The server writes one of its own (S712): that the code of a review an
/// agent holds can't be read ([unread]).
final class Wakes implements UnreadReviews {
  Wakes({
    required this.withSession,
    required this.team,
    required this.units,
    DateTime Function()? now,
    Timer Function(Duration duration, void Function() callback)? timer,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _timer = timer ?? serverTimer,
       _log = log ?? ((_) {});

  final WithSession withSession;

  /// Who calls, and the names of the caller's team.
  final TeamService team;

  /// The units, whose lands fire the asks, and whose rests the rest asks
  /// wait for.
  final Units units;

  final DateTime Function() _now;

  /// Makes the timer of the asks for a time: [serverTimer]'s unless given.
  final Timer Function(Duration duration, void Function() callback) _timer;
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

  /// What fires the soonest ask for a time that waits (S297).
  Timer? _times;

  /// Whether the last fire of the asks for a time failed, logged once:
  /// they're fired again with the agents' next move ([_restMoved]).
  var _timesFail = false;

  /// Told each try ([askTests]), as its asks name it, that nobody waits for
  /// any more, its last asker gone with its chat, or having dropped that wake
  /// by itself (S721): the tries stop it.
  void Function(String target)? testsLeft;

  /// Told each time the asks for a time moved ([timeOf]; S892).
  void Function()? onTimes;

  /// When chat [chatId]'s agent first asked to be woken at (S297), of the
  /// asks that wait; null for none.
  DateTime? timeOf(int chatId) {
    DateTime? soonest;
    for (final ask in _asks.values) {
      final at = ask.wakesAt;
      if (ask.chatId != chatId || ask.firedAt != null || at == null) continue;
      if (soonest == null || at.isBefore(soonest)) soonest = at;
    }
    return soonest;
  }

  final _owed = TellsInOrder<int>();
  final _subscriptions = <StreamSubscription<Object?>>[];
  var _closed = false;

  @override
  Stream<int> get owed => _owed.stream;

  /// Reads the asks that wait and the lines still owed.
  Future<void> start() async {
    final rows = await withSession(
      (session) => WakeAsk.db.find(
        session,
        where: (t) => t.toldAt.equals(null) & t.droppedAt.equals(null),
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
  /// runs it. None of it before [after], when given, as the units' members
  /// ([Units.follow]).
  Future<void> follow({Future<void>? after}) async {
    if (after != null) await after;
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
    // The asks for a time: one whose time passed while the server was
    // down fires now.
    _armTimes();
  }

  Future<void> close() async {
    _closed = true;
    _times?.cancel();
    _times = null;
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
      final gone = [
        for (final ask in _asks.values)
          if (ids.contains(ask.chatId)) ask,
      ];
      for (final ask in gone) {
        _asks.remove(ask.id);
      }
      _armTimes();
      _leftTests(gone);
    });
  }

  // The asks.

  /// Asks the server to wake the caller once a land of its team's unit
  /// [name] ends, landed or failed, as `ruddr wake land` does. Returns the
  /// CLI's line, `w3 · wakes you once S154's land ends`. For a unit landed
  /// already, `S154 landed already as f79b83e`, one whose result is a
  /// report that passed, `S154 reported already` (S794), one whose last
  /// land failed and was not called again, `S154's land ended already: not
  /// landed: …`, or one dropped, which no land ends, it says so and keeps
  /// nothing.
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
          return UnitRows.isReport(unit)
              ? '${unit.name} reported already'
              : '${unit.name} landed already'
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
          return '${_codeOf(ask)} · wakes you ${_awaited(ask)}';
      }
    });
  }

  /// Asks the server to wake the caller once the agent [name] names, of
  /// its team or any chat as `chat:12`, as `agent send` finds it, ends its
  /// turn and rests, or is left at rest with no process ([Units.rests]), as
  /// `ruddr wake rest` does. Returns the CLI's line,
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
    if (!agents.asleep(target.id!) &&
        row?.pausedAt == null &&
        !(row?.inPauseAll ?? false) &&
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
        return '${_codeOf(ask)} · wakes you ${_awaited(ask)}';
      } finally {
        _restsAsked.remove(targetId);
      }
    });
  }

  /// Asks the server to wake the caller at [time], as `ruddr wake at`
  /// does (S297), such as at a limit's reset: a time of day, `11:00`, its
  /// next one, today's or tomorrow's, or a date and time,
  /// `2026-12-02T11:00`, by the server's clock unless it names its zone.
  /// Returns the CLI's line, `w5 · wakes you at 11:00`, its date before
  /// its time when it's another day's; its line comes as `wake w5 · it's
  /// 11:00`.
  ///
  /// Throws [AgentException]: `unauthorized` as [land]; `invalid` for a
  /// time it can't read, or one passed.
  Future<String> at(String token, String time) async {
    final caller = await team.callerOf(token);
    return units.locked(() async {
      final now = _now();
      final when = _timeOf(time, now);
      final ask = await _insert(
        WakeAsk(
          chatId: caller.id!,
          kind: WakeKind.time,
          target: timeNamed(when, now),
          wakesAt: when.toUtc(),
          at: now.toUtc(),
        ),
      );
      _armTimes();
      return '${_codeOf(ask)} · wakes you ${_awaited(ask)}';
    });
  }

  /// Asks the server to wake chat [chatId] once [target], a try of its
  /// tests on GitHub, as `try 12`, ends (S679), with what [write] writes
  /// for that ask, in one transaction, so neither is kept alone: an ask no
  /// try ends would hold its agent's stall for good. The chat's asks for the
  /// tries [write] returns, whose place this one takes, are dropped with it
  /// (L595).
  ///
  /// With [joins], it's one others asked for (S721): each is woken by its own
  /// ask. Returns whether the chat waits for it: false for one of those that
  /// nobody waits for any more, as it ended or was taken back meanwhile. A
  /// chat that waits for it already asks once.
  Future<bool> askTests(
    int chatId,
    String target,
    Future<Iterable<String>> Function(
      Session session,
      Transaction transaction,
      int askId,
    )
    write, {
    bool joins = false,
  }) => units.locked(() async {
    final waiting = _testsAsks(target);
    if (joins && waiting.any((ask) => ask.chatId == chatId)) return true;
    if (joins && waiting.isEmpty) return false;
    var dropped = const <WakeAsk>[];
    final saved = await withSession(
      (session) => session.db.transaction((transaction) async {
        final ask = await WakeAsk.db.insertRow(
          session,
          WakeAsk(
            chatId: chatId,
            kind: WakeKind.tests,
            target: target,
            at: _now().toUtc(),
          ),
          transaction: transaction,
        );
        dropped = [
          for (final left in await write(session, transaction, ask.id!))
            for (final each in _testsAsks(left))
              if (each.chatId == chatId) each,
        ];
        await _writeDropped(session, transaction, dropped);
        return ask;
      }),
    );
    for (final ask in dropped) {
      _asks.remove(ask.id);
    }
    _asks[saved.id!] = saved;
    // A wait of its: its stall waits too (S297).
    units.wakesMoved([chatId]);
    return true;
  });

  /// The tries chat [chatId] waits for ([askTests]), as its asks name them.
  Set<String> testsOf(int chatId) => {
    for (final ask in _asks.values)
      if (ask.chatId == chatId && _waitsForTests(ask)) ask.target,
  };

  /// The chats that wait for each try ([askTests]), by its name as their
  /// asks have it, the first asked first (S722).
  Map<String, List<int>> get testsAwaited {
    final found = <String, List<int>>{};
    for (final ask in _asks.values) {
      if (_waitsForTests(ask)) (found[ask.target] ??= []).add(ask.chatId);
    }
    return found;
  }

  /// Whether another chat than [chatId] waits for try [target] ([askTests]).
  bool testsAwaitedBeside(int chatId, String target) =>
      _testsAsks(target).any((ask) => ask.chatId != chatId);

  /// The asks that wait for try [target], one of each chat that asked.
  List<WakeAsk> _testsAsks(String target) => [
    for (final ask in _asks.values)
      if (_waitsForTests(ask) && ask.target == target) ask,
  ];

  static bool _waitsForTests(WakeAsk ask) =>
      ask.kind == WakeKind.tests && ask.firedAt == null;

  /// Tells [testsLeft] each try of [gone], asks that wait no more, that
  /// nobody else waits for.
  void _leftTests(Iterable<WakeAsk> gone) {
    final left = {
      for (final ask in gone)
        if (_waitsForTests(ask) && _testsAsks(ask.target).isEmpty) ask.target,
    };
    for (final target in left) {
      testsLeft?.call(target);
    }
  }

  /// Fires each ask that waits for try [target] ([askTests]) with [words],
  /// what it came to, and what [write] writes, in one transaction (S679).
  /// One dropped, or gone with its chat, tells no one; what [write] writes
  /// is kept.
  Future<void> fireTests(
    String target,
    String words,
    Future<void> Function(Session session, Transaction transaction) write,
  ) => units.locked(() async {
    final at = _now().toUtc();
    final woken = [
      for (final ask in _testsAsks(target))
        ask.copyWith(
          line: 'wake ${_codeOf(ask)} · ${ask.target} $words',
          firedAt: at,
        ),
    ];
    await withSession(
      (session) => session.db.transaction((transaction) async {
        // In one batch, none read back (S599).
        await WakeAsk.db.update(
          session,
          woken,
          transaction: transaction,
          noReturn: true,
        );
        await write(session, transaction);
      }),
    );
    fired(woken);
  });

  /// Drops chat [chatId]'s ask for try [target], which it took back
  /// ([askTests]; L595), as [drop] does: it tells that chat nothing. With
  /// nobody else waiting for it, what [write] writes is written with it, in
  /// one transaction (S721). Returns whether so; null for a chat that waits
  /// for it no more, as one told, which leaves all as it is.
  Future<bool?> dropTests(
    int chatId,
    String target,
    Future<void> Function(Session session, Transaction transaction) write,
  ) => _leaveTests(
    chatId,
    target,
    write,
    (session, transaction, ask) => _writeDropped(session, transaction, [ask]),
  );

  /// Forgets chat [chatId]'s ask for try [target], whose call refused it
  /// after all ([askTests]; S679), with what [write] writes, as [dropTests]
  /// drops one.
  Future<bool?> unaskTests(
    int chatId,
    String target,
    Future<void> Function(Session session, Transaction transaction) write,
  ) => _leaveTests(
    chatId,
    target,
    write,
    (session, transaction, ask) =>
        WakeAsk.db.deleteRow(session, ask, transaction: transaction),
  );

  /// Takes chat [chatId]'s ask for try [target] away, as [leave] writes it,
  /// and [write] once nobody else waits for it ([dropTests]).
  Future<bool?> _leaveTests(
    int chatId,
    String target,
    Future<void> Function(Session session, Transaction transaction) write,
    Future<void> Function(Session session, Transaction transaction, WakeAsk ask)
    leave,
  ) => units.locked(() async {
    final waiting = _testsAsks(target);
    final own = waiting.where((ask) => ask.chatId == chatId).firstOrNull;
    if (own == null) return null;
    final last = waiting.length == 1;
    await withSession(
      (session) => session.db.transaction((transaction) async {
        if (last) await write(session, transaction);
        await leave(session, transaction, own);
      }),
    );
    _asks.remove(own.id);
    units.wakesMoved([chatId]);
    return last;
  });

  /// Writes [asks], which wait still, as dropped, their rows kept as [drop]
  /// keeps one's.
  Future<void> _writeDropped(
    Session session,
    Transaction transaction,
    List<WakeAsk> asks,
  ) async {
    for (final ask in asks) {
      await WakeAsk.db.updateRow(
        session,
        ask.copyWith(droppedAt: _now().toUtc()),
        columns: (t) => [t.droppedAt],
        transaction: transaction,
      );
    }
  }

  @override
  Future<void> unread(
    int chatId,
    String topic,
    String why, {
    required UnreadCause cause,
    DateTime? since,
  }) {
    // One line of its message, whatever git said over several.
    final line = 'review $topic can\'t be read: $why'
        .split(RegExp(r'\s+'))
        .join(' ');
    return units.locked(() async {
      final told = await withSession(
        (session) => WakeAsk.db.count(
          session,
          where: (t) {
            final its =
                t.chatId.equals(chatId) &
                t.kind.equals(WakeKind.review) &
                t.target.equals(topic) &
                t.cause.equals(cause);
            return since == null ? its : its & (t.at >= since);
          },
        ),
      );
      if (told > 0) return;
      final at = _now().toUtc();
      fired([
        await _insert(
          WakeAsk(
            chatId: chatId,
            kind: WakeKind.review,
            target: topic,
            cause: cause,
            at: at,
            line: line,
            firedAt: at,
          ),
        ),
      ]);
    });
  }

  /// A time of day, `11:00` or `9:05`.
  static final _clock = RegExp(r'^([01]?[0-9]|2[0-3]):([0-5][0-9])$');

  /// A date and time, `2026-12-02T11:00` or with a space, its seconds
  /// and its zone, `Z` or `+01:00`, if it names them.
  static final _dateTime = RegExp(
    r'^([0-9]{4})-([0-9]{2})-([0-9]{2})[t ]([0-9]{2}):([0-9]{2})'
    r'(?::([0-9]{2}))?(z|([+-])([0-9]{2}):?([0-9]{2}))?$',
    caseSensitive: false,
  );

  /// [time], as `ruddr wake at` names it, in [now]'s zone: a time of day's
  /// next one after [now], or a date and time, which must come after it.
  ///
  /// Throws [AgentException] `invalid` for a time it can't read, or one
  /// passed.
  static DateTime _timeOf(String time, DateTime now) {
    final text = time.trim();
    DateTime made(int year, int month, int day, int hour, int minute) =>
        now.isUtc
        ? DateTime.utc(year, month, day, hour, minute)
        : DateTime(year, month, day, hour, minute);
    if (_clock.firstMatch(text) case final match?) {
      final (hour, minute) = (int.parse(match[1]!), int.parse(match[2]!));
      final today = made(now.year, now.month, now.day, hour, minute);
      return today.isAfter(now)
          ? today
          : made(now.year, now.month, now.day + 1, hour, minute);
    }
    final at = dateTimeOf(text, now);
    if (at == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message:
            'no time $time: name a time of day, as 11:00, or a date and '
            'time, as 2026-12-02T11:00',
      );
    }
    if (!at.isAfter(now)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: '$time has passed',
      );
    }
    return at;
  }

  /// [text] as a date and time ([_dateTime]), in the zone it names, else
  /// in [now]'s; null for one it can't read, or whose date or time doesn't
  /// exist, as `2026-12-02T25:00` or `2026-02-30T11:00`, never another
  /// time it rolls over to.
  static DateTime? dateTimeOf(String text, DateTime now) {
    final match = _dateTime.firstMatch(text);
    if (match == null) return null;
    int part(int group) => int.parse(match[group] ?? '0');
    final (year, month, day) = (part(1), part(2), part(3));
    final (hour, minute, second) = (part(4), part(5), part(6));
    final named = DateTime.utc(year, month, day, hour, minute, second);
    if (named.year != year ||
        named.month != month ||
        named.day != day ||
        named.hour != hour ||
        named.minute != minute ||
        named.second != second) {
      return null;
    }
    final zone = match[7];
    if (zone == null) {
      return now.isUtc
          ? named
          : DateTime(year, month, day, hour, minute, second);
    }
    if (zone.toLowerCase() == 'z') return named;
    final (hours, minutes) = (part(9), part(10));
    if (hours > 23 || minutes > 59) return null;
    final offset = Duration(hours: hours, minutes: minutes);
    return match[8] == '+' ? named.subtract(offset) : named.add(offset);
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
          '${_codeOf(ask)} · wakes you ${_awaited(ask)}',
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
      // Kept, dropped, as the wait a stall may name (S297).
      await withSession(
        (session) => WakeAsk.db.updateRow(
          session,
          ask.copyWith(droppedAt: _now().toUtc()),
          columns: (t) => [t.droppedAt],
        ),
      );
      _asks.remove(ask.id);
      _armTimes();
      _leftTests([ask]);
      // Its wait ends: its stall counts from now, if it waits on no other
      // (S297).
      units.wakesMoved([ask.chatId]);
      return '$code · dropped';
    });
  }

  /// [ask] written, and kept as one that waits, its chat's stall with it
  /// (S297).
  Future<WakeAsk> _insert(WakeAsk ask) async {
    final saved = await withSession(
      (session) => WakeAsk.db.insertRow(session, ask),
    );
    _asks[saved.id!] = saved;
    units.wakesMoved([saved.chatId]);
    return saved;
  }

  /// An ask's name, `w` and its row's id.
  static final _code = RegExp(r'^w[1-9][0-9]*$');

  static String _codeOf(WakeAsk ask) => 'w${ask.id}';

  /// When [ask] wakes its agent, as its line says it: `once S154's land
  /// ends`, `once reviewer rests`, `at 11:00`, `once try 12 ends`.
  static String _awaited(WakeAsk ask) => switch (ask.kind) {
    WakeKind.land => 'once ${ask.target}\'s land ends',
    WakeKind.time => 'at ${ask.target}',
    WakeKind.tests => 'once ${ask.target} ends',
    _ => 'once ${ask.target} rests',
  };

  /// What [ask] waited on, as a stall names it (S297): `S154's land`,
  /// `reviewer's rest`, `11:00`, `try 12`; a review's waited on nothing
  /// (S712).
  static String waitedOn(WakeAsk ask) => switch (ask.kind) {
    WakeKind.land => '${ask.target}\'s land',
    WakeKind.time || WakeKind.tests => ask.target,
    _ => '${ask.target}\'s rest',
  };

  /// Whether one of chat [chatId]'s asks holds its stall (S297): one that
  /// waits, or fired with its line still owed to it.
  bool waitsFor(int chatId) => _asks.values.any((ask) => ask.chatId == chatId);

  /// When chat [chatId]'s oldest ask was made, of those that wait or whose line is
  /// still owed to it (S966); null for none.
  DateTime? askedSince(int chatId) {
    DateTime? oldest;
    for (final ask in _asks.values) {
      if (ask.chatId != chatId) continue;
      if (oldest == null || ask.at.isBefore(oldest)) oldest = ask.at;
    }
    return oldest;
  }

  // The fires.

  /// Fires, in [transaction], the asks that wait for a land of the units
  /// [unitIds], which ended as [words] say: `landed as f79b83e`, `reported`
  /// (S794), or the words of the land that failed. Called by the units, under
  /// their lock, in the transaction of the step that ends it; [fired] keeps
  /// them once it's committed.
  Future<List<WakeAsk>> firingLand(
    Session session,
    Transaction transaction,
    Iterable<int> unitIds,
    String Function(WakeAsk ask) words,
  ) async {
    final ids = unitIds.toSet();
    final at = _now().toUtc();
    final fired = [
      for (final ask in _asks.values.toList())
        if (ask.firedAt == null && ids.contains(ask.unitId))
          ask.copyWith(
            line: 'wake ${_codeOf(ask)} · ${ask.target} ${words(ask)}',
            firedAt: at,
          ),
    ];
    // In one batch, none read back (S599).
    await WakeAsk.db.update(
      session,
      fired,
      transaction: transaction,
      noReturn: true,
    );
    return fired;
  }

  /// Writes [asks] as fired, in one batch in a transaction of their own,
  /// none read back (S599).
  Future<void> _fire(List<WakeAsk> asks) => withSession(
    (session) => session.db.transaction(
      (transaction) => WakeAsk.db.update(
        session,
        asks,
        transaction: transaction,
        noReturn: true,
      ),
    ),
  );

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
    if (_timesFail) _armTimes();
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
    final woken = [
      for (final ask in asks)
        ask.copyWith(
          line: 'wake ${_codeOf(ask)} · ${ask.target} rests',
          firedAt: at,
        ),
    ];
    await _fire(woken);
    _restsSeen.removeAll([for (final ask in woken) ask.id]);
    _firesFail = false;
    fired(woken);
  }

  /// Times the soonest ask for a time that waits (S297); one whose time
  /// came fires at once.
  void _armTimes() {
    _times?.cancel();
    _times = null;
    onTimes?.call();
    if (_closed) return;
    DateTime? soonest;
    for (final ask in _asks.values) {
      final at = ask.wakesAt;
      if (ask.firedAt != null || at == null) continue;
      if (soonest == null || at.isBefore(soonest)) soonest = at;
    }
    if (soonest == null) return;
    final wait = soonest.difference(_now());
    _times = _timer(wait.isNegative ? Duration.zero : wait, () {
      _times = null;
      unawaited(
        units
            .locked(_fireTimes)
            .then(
              (_) {
                _timesFail = false;
                _armTimes();
              },
              onError: (Object error) {
                // Once, until a fire goes through again.
                if (!_timesFail) {
                  _log('could not fire the wakes at a time: $error');
                }
                _timesFail = true;
              },
            ),
      );
    });
  }

  /// What [ask]'s line says at [now], once its time came: "it's 11:00"; one
  /// that comes past [saysDuePast], as the computer slept over it or the server was
  /// stopped, when it was due too: "it was due at 00:25, it's 08:02 now".
  static String _cameAt(WakeAsk ask, DateTime now) =>
      now.difference(ask.wakesAt!) > saysDuePast
      ? 'it was due at ${timeNamed(ask.wakesAt!, now)}, '
            'it\'s ${timeNamed(now, now)} now'
      : 'it\'s ${ask.target}';

  /// Fires the asks for a time whose time came, in one transaction. Called
  /// under the units' lock.
  Future<void> _fireTimes() async {
    final now = _now();
    final due = [
      for (final ask in _asks.values)
        if (ask.firedAt == null && ask.wakesAt != null)
          if (!ask.wakesAt!.isAfter(now)) ask,
    ];
    if (due.isEmpty) return;
    final at = now.toUtc();
    final woken = [
      for (final ask in due)
        ask.copyWith(
          line: 'wake ${_codeOf(ask)} · ${_cameAt(ask, now)}',
          firedAt: at,
        ),
    ];
    await _fire(woken);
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
    final told = <int>{};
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
      told.add(ask.chatId);
    }
    // Their waits ended: each one's stall counts from now (S297).
    units.wakesMoved(told);
  });
}
