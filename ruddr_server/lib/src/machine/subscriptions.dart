import 'dart:async';
import 'dart:io';

import 'package:serverpod/serverpod.dart';

import '../agents/agent_programs.dart';
import '../generated/protocol.dart';
import '../serial.dart';
import '../server_clock.dart';
import 'login_folders.dart';
import 'provider_accounts.dart'
    show AccountException, ProviderAccounts, TokenCheck;
import 'usage_reading.dart';

/// The agents' subscriptions (S203, S319; subscriptions.md, One setup):
/// each agent's Main, its stored login, which has no row, and each other
/// one added with its name and its credential, each row its agent's: one
/// of Claude's ([tokenAgent]) with the token `claude setup-token`
/// gave as it signed in as that account ([add]), and its plan, unset until
/// given (S222); one of Grok's or Codex's with the login file its own
/// login wrote ([addLogin]; S319, S572). Every agent reads its one home whichever it runs on, as
/// Claude's `~/.claude`: a subscription is a credential per process, and
/// nothing else.
///
/// A token is checked once, as it's added ([check]), and kept in the
/// database alone: never sent, logged or put in a mail. Its windows come
/// from status lines alone (S223): its chats', or the machine's read with
/// no message (TokenReads), never its check's turn.
///
/// Each subscription's newest windows are kept with its record (S315;
/// [keepWindows]), so a restart reads them back: another's on its row
/// (AgentSubscription.windows), each agent's Main on its own one
/// (MainReading; S381), as every agent's last reading is kept.
/// Each is held in memory from [start] on, for the launches to read with
/// nothing awaited.
/// One removed keeps its row, its token gone, so its id is never
/// another's (AgentSubscription.removedAt).
final class Subscriptions {
  Subscriptions({
    required this.withSession,
    this.check,
    this.logins,
    this.signOut,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  /// Runs an action with a database session, as the agents' does.
  final Future<T> Function<T>(Future<T> Function(Session session) action)
  withSession;

  /// Checks a token as it's added: the status Claude's login refused it
  /// with, none when it's taken ([ProviderAccounts.checkClaudeToken]);
  /// none takes every token.
  final Future<TokenCheck> Function(String token)? check;

  /// The folders the login files Ruddr signs in are kept in (S351): a
  /// subscription's goes whole as it's removed, its locks and its sign-in
  /// page with its file. None keeps none.
  final LoginFolders? logins;

  /// Signs a subscription's login file out as it's removed, as its
  /// agent's program does (S411; ProviderAccounts.signOut), as `grok
  /// logout` under `GROK_AUTH_PATH`; none signs none out.
  final Future<void> Function(AgentKind kind, String file)? signOut;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// The name of [kind]'s agent, as its program gives it.
  static String _nameOf(AgentKind kind) => programOf(kind)?.name ?? kind.name;

  /// Main's name: the stored login's.
  static const main = 'Main';

  /// How long a token from `claude setup-token` lasts.
  static const tokenLasts = Duration(days: 365);

  /// The subscriptions other than Main kept now, every agent's, by id, as
  /// the database holds them.
  final _rows = <int, AgentSubscription>{};

  /// Each agent's Main record (S315, S381), by its agent: its windows as
  /// last kept; none for an agent with none kept.
  final _mains = <AgentKind, MainReading>{};

  final _changes = StreamController<void>.broadcast();
  final _serial = Serial('subscriptions');

  /// The subscriptions other than Main, every agent's, in the order they
  /// were added.
  List<AgentSubscription> get all => [
    for (final id in _rows.keys.toList()..sort()) _rows[id]!,
  ];

  /// [kind]'s subscriptions other than Main, in the order they were added.
  List<AgentSubscription> of(AgentKind kind) => [
    for (final row in all)
      if (row.agentKind == kind) row,
  ];

  /// The subscription with [id]; null for none, as Main's null, or one
  /// removed.
  AgentSubscription? byId(int? id) => id == null ? null : _rows[id];

  /// [kind]'s subscription with [id]; null for none of its, as Main's
  /// null, one removed, or another agent's.
  AgentSubscription? ofAgent(AgentKind kind, int? id) => switch (byId(id)) {
    final row? when row.agentKind == kind => row,
    _ => null,
  };

  /// A change: one added, removed, or given its plan.
  Stream<void> get changes => _changes.stream;

  /// Whether [start] read the subscriptions the database keeps.
  bool get read => _read;
  var _read = false;

  /// Reads the subscriptions the database keeps, each agent's Main record
  /// among them. In turn with what adds, removes or changes one, as the
  /// server answers calls while it still starts: one added as this read has
  /// its answer comes after it, never dropped by it (L576).
  Future<void> start() => _serial.run(() async {
    final (rows, removed, mains) = await withSession(
      (session) async => (
        await AgentSubscription.db.find(
          session,
          where: (t) => t.removedAt.equals(null),
        ),
        await AgentSubscription.db.find(
          session,
          where: (t) => t.removedAt.notEquals(null),
        ),
        await MainReading.db.find(session),
      ),
    );
    _rows
      ..clear()
      ..addAll({for (final row in rows) row.id!: row});
    _removed
      ..clear()
      ..addAll({
        for (final row in removed)
          row.id!: (kind: row.agentKind, name: row.name),
      });
    _mains
      ..clear()
      ..addAll({for (final main in mains) main.agentKind: main});
    _read = true;
  });

  /// Each removed subscription's agent and name, by its id: a process
  /// launched on one still runs on it until it changes (S371), its login's
  /// check names it, and one of its agent's added again under its name
  /// takes up its chats ([standingFor]; S391).
  final _removed = <int, ({AgentKind kind, String name})>{};

  /// The name of subscription [id], one removed included (S371): null for
  /// Main's null, and an id never kept.
  String? nameOf(int? id) =>
      id == null ? null : _rows[id]?.name ?? _removed[id]?.name;

  /// Whether [kind] has, or has had, a subscription besides Main (S572),
  /// one removed included: a session of its chats may have been made on
  /// another account than the one it goes on with.
  bool hadBesidesMain(AgentKind kind) =>
      _rows.values.any((row) => row.agentKind == kind) ||
      _removed.values.any((removed) => removed.kind == kind);

  /// [kind]'s subscription that stands for [id] now (S391): [id]'s own
  /// while it's kept; for one removed, the one of [kind]'s added again
  /// under its name, case aside as [taken] reads it, which takes up its
  /// chats, a re-added Second being the same subscription to you. Null for
  /// Main's null, one removed that none took up, whose chats launch on
  /// Main, another agent's, and an id never kept.
  AgentSubscription? standingFor(AgentKind kind, int? id) {
    if (ofAgent(kind, id) case final row?) return row;
    final removed = id == null ? null : _removed[id];
    return removed == null || removed.kind != kind
        ? null
        : _keptNamed(kind, removed.name);
  }

  /// What a read of [kind]'s login on subscription [id] is given, as its
  /// launch passes it (S371; ProviderAccounts.loginStatus): the login file,
  /// or the token, of the one that stands for it ([standingFor]); neither
  /// for Main's null. Null for one removed that none took up, which keeps
  /// no credential to read its login with. A token is a secret: never
  /// logged or sent.
  ({String? file, String? token})? loginOf(AgentKind kind, int? id) {
    if (id == null) return (file: null, token: null);
    final row = standingFor(kind, id);
    final file = row?.loginFile;
    if (file != null) return (file: file, token: null);
    final token = row?.token ?? '';
    return token.isEmpty ? null : (file: null, token: token);
  }

  /// [kind]'s subscription [id]'s windows as kept (S315), its Main's for
  /// null (S381) with its account's resets as last read, and when they
  /// were read; null for none kept, or a subscription not kept.
  UsageReading? windowsOf(AgentKind kind, int? id) {
    if (id == null) {
      final main = _mains[kind];
      return main == null
          ? null
          : UsageReading(
              main.readAt,
              main.windows,
              resetsLeft: main.resetsLeft,
              firstResetExpiresAt: main.firstResetExpiresAt,
              resetsReadAt: main.resetsReadAt,
            );
    }
    final row = ofAgent(kind, id);
    final (windows, readAt) = (row?.windows, row?.readAt);
    return windows == null || readAt == null
        ? null
        : UsageReading(readAt, windows);
  }

  /// Keeps [reading] as [kind]'s subscription [id]'s windows, its Main's
  /// for null (S315, S381) with its account's resets, with its record,
  /// unless the kept ones were read later: nothing older wins. A Main's
  /// windows and its resets are told apart, each by its own time, as its
  /// windows may come from an older source than its account's read of its
  /// resets, as a resumed chat's rollout: each is kept unless the kept one
  /// was read later, and its windows when none are kept. Nothing for one
  /// removed meanwhile.
  Future<void> keepWindows(AgentKind kind, int? id, UsageReading reading) =>
      _serial.run(() async {
        if (id == null) {
          final kept = _mains[kind];
          final windows =
              kept == null ||
              kept.windows.isEmpty ||
              (reading.windows.isNotEmpty && !kept.readAt.isAfter(reading.at));
          final resetsRead = kept?.resetsReadAt;
          final resets =
              reading.resetsLeft != null &&
              (resetsRead == null || !resetsRead.isAfter(reading.resetsReadAt));
          if (!windows && !resets) return;
          final main = MainReading(
            id: kept?.id,
            agentKind: kind,
            windows: windows ? reading.windows : kept.windows,
            readAt: windows ? reading.at.toUtc() : kept.readAt,
            resetsLeft: resets ? reading.resetsLeft : kept?.resetsLeft,
            firstResetExpiresAt: resets
                ? reading.firstResetExpiresAt?.toUtc()
                : kept?.firstResetExpiresAt,
            resetsReadAt: resets
                ? reading.resetsReadAt.toUtc()
                : kept?.resetsReadAt,
          );
          _mains[kind] = await withSession(
            (session) => main.id == null
                ? MainReading.db.insertRow(session, main)
                : MainReading.db.updateRow(session, main),
          );
          return;
        }
        if (windowsOf(kind, id) case final kept?
            when kept.at.isAfter(reading.at)) {
          return;
        }
        final at = reading.at.toUtc();
        final row = ofAgent(kind, id);
        if (row == null) return;
        final read = row.copyWith(windows: reading.windows, readAt: at);
        await withSession(
          (session) => AgentSubscription.db.updateRow(
            session,
            read,
            columns: (t) => [t.windows, t.readAt],
          ),
        );
        _rows[id] = read;
      });

  Future<void> close() => _changes.close();

  /// Adds [tokenAgent]'s subscription [name] of [token], once [check]
  /// took the token, its end a year from now ([tokenLasts]), on [plan]
  /// (S222): none leaves it unset, as an app from before S222 adds one, and
  /// the server asks it at its first reading (PlanQuestions). Add guesses
  /// nothing, and one it doesn't know ([SubscriptionPlan.unknown]) is none.
  ///
  /// Throws [AgentException] `invalid` for no name, Main's or one kept,
  /// no token, or one Claude's login refused, with the status it answered:
  /// never Claude's words, which can hold the token.
  Future<AgentSubscription> add(
    String name,
    String token, {
    SubscriptionPlan? plan,
  }) async {
    const kind = tokenAgent;
    final named = name.trim();
    final given = token.trim();
    if (named.isEmpty) throw _invalid('a subscription needs a name');
    if (given.isEmpty) throw _invalid('a subscription needs its token');
    return _serial.run(() async {
      if (taken(kind, named)) {
        throw _invalid('there is a subscription named $named already');
      }
      final checked = await check?.call(given);
      if (checked?.refused case final refused?) {
        _log('a token for $named was refused ($refused)');
        throw _invalid('${_nameOf(kind)} refused the token ($refused)');
      }
      // Taken meanwhile, as its check ran.
      if (taken(kind, named)) {
        throw _invalid('there is a subscription named $named already');
      }
      final at = _now().toUtc();
      final row = await withSession(
        (session) => AgentSubscription.db.insertRow(
          session,
          AgentSubscription(
            agentKind: kind,
            name: named,
            token: given,
            addedAt: at,
            tokenEndsAt: at.add(tokenLasts),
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

  /// Adds [kind]'s subscription [name], whose credential is the login file
  /// at [loginFile] its own login wrote (S319), on [plan], where its agent
  /// names one: for an agent whose subscriptions are login files
  /// (AgentProgram.credentialIsFile), as Grok's and Codex's. Its file is
  /// its from here,
  /// and goes with it ([remove]).
  ///
  /// Throws [AgentException] `invalid` for an agent whose subscriptions
  /// aren't login files, no name, Main's or one of its agent's kept, or no
  /// file.
  Future<AgentSubscription> addLogin(
    AgentKind kind,
    String name,
    String loginFile, {
    SubscriptionPlan? plan,
  }) async {
    final program = programOf(kind);
    if (program == null || !program.credentialIsFile) {
      throw _invalid('${_nameOf(kind)}\'s subscriptions aren\'t login files');
    }
    final named = name.trim();
    if (named.isEmpty) throw _invalid('a subscription needs a name');
    if (loginFile.trim().isEmpty) {
      throw _invalid('a subscription needs its login file');
    }
    return _serial.run(() async {
      if (taken(kind, named)) {
        throw _invalid('there is a subscription named $named already');
      }
      final row = await withSession(
        (session) => AgentSubscription.db.insertRow(
          session,
          AgentSubscription(
            agentKind: kind,
            name: named,
            token: '',
            loginFile: loginFile,
            addedAt: _now().toUtc(),
            plan: plan == SubscriptionPlan.unknown ? null : plan,
          ),
        ),
      );
      _rows[row.id!] = row;
      _log('${program.name}\'s subscription $named added');
      _changed();
      return row;
    });
  }

  /// Removes the subscription [id]: its credential goes, its token, or its
  /// login file with its login (S319), signed out first by its agent's
  /// program ([signOut]; S411), then the whole folder Ruddr signed it in
  /// in ([logins]; S351), and its row stays, marked removed, so its id is
  /// never another's. A sign-out that fails is logged, and its file goes
  /// all the same. The chats on it launch on Main from their next launch,
  /// and those running keep their process, until one is added again under
  /// its name, which takes them up ([standingFor]; S391).
  ///
  /// Throws [AgentException] `notFound` for no such subscription kept.
  Future<void> remove(int id) => _serial.run(() async {
    final row = _rows[id] ?? (throw _notFound(id));
    // Its file first, so no login outlives the row that names it: one that
    // stops in between keeps it, its file gone, for a remove again.
    if (row.loginFile case final file?) {
      try {
        await signOut?.call(row.agentKind, file);
      } on AccountException catch (error) {
        _log('${row.name} couldn\'t be signed out: ${error.message}');
      }
      try {
        if (logins?.holding(row.agentKind, file) case final folder?) {
          await logins!.drop(folder);
        } else {
          await File(file).delete();
        }
      } on PathNotFoundException {
        // Gone already.
      } on FileSystemException catch (error) {
        _log(
          '${row.name}\'s login file couldn\'t be removed: ${error.message}',
        );
      }
    }
    await withSession(
      (session) => AgentSubscription.db.updateRow(
        session,
        row.copyWith(token: '', loginFile: null, removedAt: _now().toUtc()),
        columns: (t) => [t.token, t.loginFile, t.removedAt],
      ),
    );
    _rows.remove(id);
    _removed[id] = (kind: row.agentKind, name: row.name);
    _log('subscription ${row.name} removed');
    _changed();
  });

  /// Sets subscription [id]'s plan to [plan] (S222), as its row changes
  /// it or your answer to the server's question does. The question stays
  /// its ([AgentSubscription.planQuestionId]), so that your answer after a
  /// note reopened it sets the plan again (A383). Returns the question, for
  /// its asker to withdraw while it's open.
  ///
  /// Throws [AgentException] `notFound` for no such subscription kept, and
  /// `invalid` for a plan it doesn't know ([SubscriptionPlan.unknown]).
  Future<int?> setPlan(int id, SubscriptionPlan plan) => _serial.run(() async {
    final row = _rows[id] ?? (throw _notFound(id));
    if (plan == SubscriptionPlan.unknown) {
      throw _invalid('no plan of that name is known');
    }
    final set = row.copyWith(plan: plan);
    await withSession(
      (session) => AgentSubscription.db.updateRow(
        session,
        set,
        columns: (t) => [t.plan],
      ),
    );
    _rows[id] = set;
    _log('subscription ${row.name} is on ${plan.name}');
    _changed();
    return row.planQuestionId;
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
          (session) => AgentSubscription.db.updateRow(
            session,
            kept,
            columns: (t) => [t.planAskedAt, t.planQuestionId],
          ),
        );
        _rows[id] = kept;
      });

  /// Keeps decision [questionId] as subscription [id]'s plan question
  /// again (A383), as PlanQuestions finds it after an upgrade from a server
  /// whose answer, or row, dropped it. Nothing for one removed meanwhile.
  Future<void> linkQuestion(int id, int questionId) => _serial.run(() async {
    final row = _rows[id];
    if (row == null) return;
    final kept = row.copyWith(planQuestionId: questionId);
    await withSession(
      (session) => AgentSubscription.db.updateRow(
        session,
        kept,
        columns: (t) => [t.planQuestionId],
      ),
    );
    _rows[id] = kept;
  });

  /// Whether [name] is Main's or another of [kind]'s kept, case aside.
  bool taken(AgentKind kind, String name) =>
      name.toLowerCase() == main.toLowerCase() ||
      _keptNamed(kind, name) != null;

  /// [kind]'s subscription kept under [name], case aside; null for none.
  AgentSubscription? _keptNamed(AgentKind kind, String name) {
    final lower = name.toLowerCase();
    return _rows.values
        .where(
          (row) => row.agentKind == kind && row.name.toLowerCase() == lower,
        )
        .firstOrNull;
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
