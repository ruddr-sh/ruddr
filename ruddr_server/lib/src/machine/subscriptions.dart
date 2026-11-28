import 'dart:async';

import 'package:serverpod/serverpod.dart';

import '../agents/agent_programs.dart';
import '../generated/protocol.dart';
import '../serial.dart';
import 'provider_accounts.dart' show ProviderAccounts, TokenCheck;
import 'usage_reading.dart';

/// Claude's subscriptions (S203; subscriptions.md, One setup): Main, the
/// stored login, which has no row, and each other one added with its
/// name and the token `claude setup-token` gave as it signed in as that
/// account, and its plan, unset until given (S222). Every agent reads the one `~/.claude` whichever it runs on: a
/// subscription is a credential per process, and nothing else.
///
/// A token is checked once, as it's added ([check]), and kept in the
/// database alone: never sent, logged or put in a mail. Each is held in
/// memory from [start] on, for the launches to read with nothing awaited.
/// One removed keeps its row, its token gone, so its id is never
/// another's (ClaudeSubscription.removedAt).
final class Subscriptions {
  Subscriptions({
    required this.withSession,
    this.check,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? DateTime.now,
       _log = log ?? ((_) {});

  /// Runs an action with a database session, as the agents' does.
  final Future<T> Function<T>(Future<T> Function(Session session) action)
  withSession;

  /// Checks a token as it's added: the status Claude's login refused it
  /// with, none when it's taken, and the account's windows its turn
  /// reported ([ProviderAccounts.checkClaudeToken]); none takes every
  /// token, and reads no windows.
  final Future<TokenCheck> Function(String token)? check;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// The name of the agent whose subscriptions these are
  /// ([subscribedAgent]), as its program gives it.
  static String get _agentName => programOf(subscribedAgent)!.name;

  /// Main's name: the stored login's.
  static const main = 'Main';

  /// How long a token from `claude setup-token` lasts.
  static const tokenLasts = Duration(days: 365);

  /// The subscriptions other than Main kept now, by id, as the database
  /// holds them.
  final _rows = <int, ClaudeSubscription>{};
  final _changes = StreamController<void>.broadcast();
  final _serial = Serial();

  /// The subscriptions other than Main, in the order they were added.
  List<ClaudeSubscription> get all => [
    for (final id in _rows.keys.toList()..sort()) _rows[id]!,
  ];

  /// The subscription with [id]; null for none, as Main's null, or one
  /// removed.
  ClaudeSubscription? byId(int? id) => id == null ? null : _rows[id];

  /// The windows subscription [id]'s check read as it was added (L222),
  /// kept with it; null for none, as for one added before them, or one
  /// whose turn reported none.
  UsageReading? addedReading(int id) => switch (_rows[id]) {
    ClaudeSubscription(:final windows?, :final readAt?) => UsageReading(
      readAt,
      windows,
    ),
    _ => null,
  };

  /// A change: one added, removed, or given its read ([readUnread]).
  Stream<void> get changes => _changes.stream;

  /// Reads the subscriptions the database keeps.
  Future<void> start() async {
    final rows = await withSession(
      (session) => ClaudeSubscription.db.find(
        session,
        where: (t) => t.removedAt.equals(null),
      ),
    );
    _rows
      ..clear()
      ..addAll({for (final row in rows) row.id!: row});
  }

  /// Gives each subscription kept that never had its add's read, as one
  /// added before L222, that read once (L226): [check]'s turn under its
  /// token, its windows kept as [add] keeps them, and [ClaudeSubscription.
  /// readAt] set even when the turn reported none, or refused the token,
  /// logged with its status alone, so no later start reads it again. A
  /// chat on it reads newer ones through its status line, as for any.
  /// Runs after the server is up, its start never waiting on it, so a
  /// failure is logged, by its type alone, never thrown; none without
  /// [check].
  Future<void> readUnread() async {
    final check = this.check;
    if (check == null) return;
    for (final id in [
      for (final row in all)
        if (row.readAt == null) row.id!,
    ]) {
      await _serial.run(() async {
        // Removed, or read, meanwhile.
        final row = _rows[id];
        if (row == null || row.readAt != null) return;
        try {
          await _readOnce(row, check);
        } on Object catch (error) {
          // Its type alone: an error's words can hold the token.
          _log(
            'subscription ${row.name} couldn\'t be read '
            '(${error.runtimeType})',
          );
        }
      });
    }
  }

  /// [readUnread]'s read of [row], under [_serial].
  Future<void> _readOnce(
    ClaudeSubscription row,
    Future<TokenCheck> Function(String token) check,
  ) async {
    final checked = await check(row.token);
    if (checked.refused case final refused?) {
      _log('subscription ${row.name}\'s token was refused ($refused)');
    }
    final reading = checked.refused == null ? checked.reading : null;
    final read = row.copyWith(
      windows: reading?.windows,
      readAt: reading?.at ?? _now().toUtc(),
    );
    await withSession(
      (session) => ClaudeSubscription.db.updateRow(
        session,
        read,
        columns: (t) => [t.windows, t.readAt],
      ),
    );
    _rows[row.id!] = read;
    _changed();
  }

  Future<void> close() => _changes.close();

  /// Adds the subscription [name] of [token], once [check] took the token,
  /// its end a year from now ([tokenLasts]), on [plan] (S222): none leaves
  /// it unset, as an app from before S222 adds one, and the server asks it
  /// at its first reading (PlanQuestions). Add guesses nothing, and one it
  /// doesn't know ([SubscriptionPlan.unknown]) is none.
  ///
  /// Throws [AgentException] `invalid` for no name, Main's or one kept,
  /// no token, or one Claude's login refused, with the status it answered:
  /// never Claude's words, which can hold the token.
  Future<ClaudeSubscription> add(
    String name,
    String token, {
    SubscriptionPlan? plan,
  }) async {
    final named = name.trim();
    final given = token.trim();
    if (named.isEmpty) throw _invalid('a subscription needs a name');
    if (given.isEmpty) throw _invalid('a subscription needs its token');
    return _serial.run(() async {
      if (_taken(named)) {
        throw _invalid('there is a subscription named $named already');
      }
      final checked = await check?.call(given);
      if (checked?.refused case final refused?) {
        _log('a token for $named was refused ($refused)');
        throw _invalid('$_agentName refused the token ($refused)');
      }
      // Taken meanwhile, as its check ran.
      if (_taken(named)) {
        throw _invalid('there is a subscription named $named already');
      }
      final at = _now().toUtc();
      // Its check's windows, its first reading, kept with it: no other
      // read runs, and the first chat on it reads newer ones (L222).
      final reading = checked?.reading;
      final row = await withSession(
        (session) => ClaudeSubscription.db.insertRow(
          session,
          ClaudeSubscription(
            name: named,
            token: given,
            addedAt: at,
            tokenEndsAt: at.add(tokenLasts),
            windows: reading?.windows,
            readAt: reading?.at,
            plan: plan == SubscriptionPlan.unknown ? null : plan,
          ),
        ),
      );
      _rows[row.id!] = row;
      _log('subscription $named added, its token ending ${row.tokenEndsAt}');
      _changed();
      return row;
    });
  }

  /// Removes the subscription [id]: its token goes, and its row stays,
  /// marked removed, so its id is never another's. The chats on it launch
  /// on Main from their next launch, and those running keep their process.
  ///
  /// Throws [AgentException] `notFound` for no such subscription kept.
  Future<void> remove(int id) => _serial.run(() async {
    final row = _rows[id] ?? (throw _notFound(id));
    await withSession(
      (session) => ClaudeSubscription.db.updateRow(
        session,
        row.copyWith(token: '', removedAt: _now().toUtc()),
        columns: (t) => [t.token, t.removedAt],
      ),
    );
    _rows.remove(id);
    _log('subscription ${row.name} removed');
    _changed();
  });

  /// Sets subscription [id]'s plan to [plan] (S222), as its row changes
  /// it or your answer to the server's question does: the question, if
  /// one is open, is no longer its ([ClaudeSubscription.planQuestionId]).
  /// Returns the question that was open, for its asker to settle.
  ///
  /// Throws [AgentException] `notFound` for no such subscription kept, and
  /// `invalid` for a plan it doesn't know ([SubscriptionPlan.unknown]).
  Future<int?> setPlan(int id, SubscriptionPlan plan) => _serial.run(() async {
    final row = _rows[id] ?? (throw _notFound(id));
    if (plan == SubscriptionPlan.unknown) {
      throw _invalid('no plan of that name is known');
    }
    final open = row.planQuestionId;
    final set = row.copyWith(plan: plan, planQuestionId: null);
    await withSession(
      (session) => ClaudeSubscription.db.updateRow(
        session,
        set,
        columns: (t) => [t.plan, t.planQuestionId],
      ),
    );
    _rows[id] = set;
    _log('subscription ${row.name} is on ${plan.name}');
    _changed();
    return open;
  });

  /// Keeps that the server asked subscription [id]'s plan for the reading
  /// of [at] (S222), by its decision [questionId], so a restart never asks
  /// it again. Nothing for one removed meanwhile.
  Future<void> asked(int id, {required DateTime at, int? questionId}) =>
      _serial.run(() async {
        final row = _rows[id];
        if (row == null) return;
        final kept = row.copyWith(planAskedAt: at, planQuestionId: questionId);
        await withSession(
          (session) => ClaudeSubscription.db.updateRow(
            session,
            kept,
            columns: (t) => [t.planAskedAt, t.planQuestionId],
          ),
        );
        _rows[id] = kept;
      });

  /// Whether [name] is Main's or another's kept, case aside.
  bool _taken(String name) {
    final lower = name.toLowerCase();
    return lower == main.toLowerCase() ||
        _rows.values.any((row) => row.name.toLowerCase() == lower);
  }

  void _changed() {
    if (!_changes.isClosed) _changes.add(null);
  }

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  static AgentException _notFound(int id) => AgentException(
    kind: AgentErrorKind.notFound,
    message: 'no subscription $id',
  );
}
