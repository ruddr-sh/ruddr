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
/// A token is checked as it's added ([check]), and kept in the database
/// alone: never sent, logged or put in a mail. Its windows come from status
/// lines alone (S223): its chats', or the machine's read with no message
/// (TokenReads), never its check's turn.
///
/// Add answers within [answersWithin], whatever its agent does (S779): with
/// no answer of its login's by then, the token is kept unconfirmed
/// (AgentSubscription.unconfirmedSince), and its login is asked on, then
/// again ([askAgain]), until it takes it or its first windows come
/// ([keepWindows]). One refused then goes, its token forgotten and its row
/// kept as [refusedOf] tells it, until you remove that too or add one again
/// under its name.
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
    Timer Function(Duration after, void Function() then)? timer,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  /// Runs an action with a database session, as the agents' does.
  final Future<T> Function<T>(Future<T> Function(Session session) action)
  withSession;

  /// Checks a token as it's added, and one kept unconfirmed again: whether
  /// Claude's login took it, the status it refused it with, or that it
  /// didn't tell ([ProviderAccounts.checkClaudeToken]); none takes every
  /// token.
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
  final Timer Function(Duration after, void Function() then) _timer;
  final void Function(String message) _log;

  /// The name of [kind]'s agent, as its program gives it.
  static String _nameOf(AgentKind kind) => programOf(kind)?.name ?? kind.name;

  /// Main's name: the stored login's.
  static const main = 'Main';

  /// How long a token from `claude setup-token` lasts.
  static const tokenLasts = Duration(days: 365);

  /// How long [add] waits for its agent's login to answer its token's check
  /// (S779): less than an app's call waits for the server, 20 s, with room
  /// for its way there and back, so the app always hears what became of it.
  static const answersWithin = Duration(seconds: 15);

  /// The subscriptions other than Main kept now, every agent's, by id, as
  /// the database holds them.
  final _rows = <int, AgentSubscription>{};

  /// Those its login refused after they were kept unconfirmed (S779), by
  /// id, their tokens forgotten ([refusedOf]).
  final _refused = <int, AgentSubscription>{};

  /// Each token being added, by its name, case aside, until its [add]
  /// answered: the same one asked twice is added once.
  final _adding =
      <
        String,
        ({
          String token,
          SubscriptionPlan? plan,
          Future<AgentSubscription> added,
        })
      >{};

  /// Each unconfirmed token's check under way, by its subscription's id,
  /// until what it told is kept.
  final _asking = <int, Future<void>>{};

  /// Each removal under way, by its subscription's id, its sign-out among
  /// it.
  final _removing = <int, Future<void>>{};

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

  /// [kind]'s subscriptions whose token its login refused after they were
  /// kept unconfirmed (S779), in the order they were added: none is kept,
  /// their tokens forgotten, until you remove each ([remove]) or add one
  /// again under its name.
  List<AgentSubscription> refusedOf(AgentKind kind) => [
    for (final id in _refused.keys.toList()..sort())
      if (_refused[id] case final row? when row.agentKind == kind) row,
  ];

  /// What a chat of [kind]'s on subscription [id] is told as that one went,
  /// with none that stands for it (S779; [standingFor]): its name, when it
  /// went, and whether its login refused its token, rather than you removing
  /// it. Null for Main's null, one kept or taken up, and an id never kept.
  ({String name, DateTime at, bool refused})? goneOf(AgentKind kind, int? id) {
    final gone = id == null ? null : _removed[id];
    if (gone == null || standingFor(kind, id) != null) return null;
    return (name: gone.name, at: gone.at, refused: _refused.containsKey(id));
  }

  /// A change: one added, removed, confirmed, refused, or given its plan.
  Stream<void> get changes => _changes.stream;

  /// Whether [start] read the subscriptions the database keeps.
  bool get read => _read;
  var _read = false;

  /// Reads the subscriptions the database keeps, each agent's Main record
  /// among them. In turn with what adds, removes or changes one, as the
  /// server answers calls while it still starts: one added as this read has
  /// its answer comes after it, never dropped by it (L576).
  Future<void> start() => _serial.run(() async {
    final (kept, gone, mains) = await withSession(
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
    final rows = [...kept.map(_here)];
    final removed = [...gone.map(_here)];
    _rows
      ..clear()
      ..addAll({for (final row in rows) row.id!: row});
    _removed
      ..clear()
      ..addAll({
        for (final row in removed)
          row.id!: (
            kind: row.agentKind,
            name: row.name,
            at: row.removedAt!,
          ),
      });
    _refused
      ..clear()
      ..addAll({
        for (final row in removed)
          if (row.refusedAt != null) row.id!: row,
      });
    _mains
      ..clear()
      ..addAll({for (final main in mains) main.agentKind: main});
    _read = true;
    // One a stop cut between its row and its file (S802).
    for (final row in removed) {
      if (row.loginFile != null) await _dropLogin(row);
    }
  });

  /// [row] with its login file where the data folder is now
  /// ([LoginFolders.here]; S802).
  AgentSubscription _here(AgentSubscription row) =>
      switch ((logins, row.loginFile)) {
        (final folders?, final file?) => row.copyWith(
          loginFile: folders.here(row.agentKind, file),
        ),
        _ => row,
      };

  /// Each removed subscription's agent, name and when it went, by its id: a
  /// process
  /// launched on one still runs on it until it changes (S371), its login's
  /// check names it, and one of its agent's added again under its name
  /// takes up its chats ([standingFor]; S391).
  final _removed = <int, ({AgentKind kind, String name, DateTime at})>{};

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
  /// chats, a re-added Second being the same subscription to you, once its
  /// login confirmed its token (S779): no chat goes on one unconfirmed but
  /// by your own pick of it. Null for Main's null, one removed that none
  /// took up, whose chats launch on Main, another agent's, and an id never
  /// kept.
  AgentSubscription? standingFor(AgentKind kind, int? id) {
    if (ofAgent(kind, id) case final row?) return row;
    final removed = id == null ? null : _removed[id];
    if (removed == null || removed.kind != kind) return null;
    final again = _keptNamed(kind, removed.name);
    return again?.unconfirmedSince == null ? again : null;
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

  /// The account's windows kept apart from the readings shown in Providers.
  List<UsageWindow>? accountWindowsOf(AgentKind kind, int? id) => id == null
      ? _mains[kind]?.accountWindows
      : ofAgent(kind, id)?.accountWindows;

  /// Keeps [reading] as [kind]'s subscription [id]'s windows, its Main's
  /// for null (S315, S381) with its account's resets, with its record,
  /// unless the kept ones were read later: nothing older wins. A Main's
  /// windows and its resets are told apart, each by its own time, as its
  /// windows may come from an older source than its account's read of its
  /// resets, as a resumed chat's rollout: each is kept unless the kept one
  /// was read later, and its windows when none are kept. Nothing for one
  /// removed meanwhile. An unconfirmed token's are its login's word that it
  /// took it (S779). [accountWindows], when supplied, is the account's
  /// history at the time of this write, apart from the newest figures shown.
  Future<void> keepWindows(
    AgentKind kind,
    int? id,
    UsageReading reading, {
    List<UsageWindow>? accountWindows,
  }) => _serial.run(() async {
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
      if (!windows && !resets && accountWindows == null) return;
      final main = MainReading(
        id: kept?.id,
        agentKind: kind,
        windows: windows ? reading.windows : kept.windows,
        readAt: windows ? reading.at.toUtc() : kept.readAt,
        accountWindows: accountWindows ?? kept?.accountWindows,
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
    final row = ofAgent(kind, id);
    if (row == null) return;
    final windows =
        row.windows == null || !(row.readAt?.isAfter(reading.at) ?? false);
    if (!windows && accountWindows == null) return;
    final confirms = windows && row.unconfirmedSince != null;
    final read = row.copyWith(
      windows: windows ? reading.windows : row.windows,
      readAt: windows ? reading.at.toUtc() : row.readAt,
      accountWindows: accountWindows ?? row.accountWindows,
      unconfirmedSince: windows ? null : row.unconfirmedSince,
    );
    await withSession(
      (session) => AgentSubscription.db.updateRow(
        session,
        read,
        columns: (t) => [
          t.windows,
          t.readAt,
          t.accountWindows,
          t.unconfirmedSince,
        ],
      ),
    );
    _rows[id] = read;
    if (confirms) _confirmed(read);
  });

  Future<void> close() => _changes.close();

  /// Adds [tokenAgent]'s subscription [name] of [token], once [check]
  /// took the token, its end a year from now ([tokenLasts]), on [plan]
  /// (S222): none leaves it unset, as an app from before S222 adds one, and
  /// the server asks it at its first reading (PlanQuestions). Add guesses
  /// nothing, and one it doesn't know ([SubscriptionPlan.unknown]) is none.
  /// With no answer to its check within [answersWithin], it's kept
  /// unconfirmed (S779), its check going on. The same one added again
  /// meanwhile, as a second press does, is the first's, with its answer.
  ///
  /// Throws [AgentException] `invalid` for no name, Main's or one kept, one
  /// of that name being added with another token or plan, no token, or one
  /// Claude's login refused, with the status it answered: never Claude's
  /// words, which can hold the token.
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
    final on = plan == SubscriptionPlan.unknown ? null : plan;
    final key = named.toLowerCase();
    if (_adding[key] case final under?) {
      if (under.token == given && under.plan == on) return under.added;
      throw _invalid('$named is being added already');
    }
    final added = _add(kind, named, given, on);
    _adding[key] = (token: given, plan: on, added: added);
    try {
      return await added;
    } finally {
      _adding.remove(key);
    }
  }

  /// [add]'s, its check asked outside the store's turns, which nothing else
  /// waits for while Claude is slow (S779).
  Future<AgentSubscription> _add(
    AgentKind kind,
    String named,
    String given,
    SubscriptionPlan? plan,
  ) async {
    await _serial.run(() async => _refuseTaken(kind, named));
    final asked = _ask(given);
    final checked = await _within(asked);
    if (checked.refused case final refused?) {
      _log('a token for $named was refused ($refused)');
      throw _invalid("${_nameOf(kind)} didn't accept the token ($refused)");
    }
    final row = await _serial.run(() async {
      // Taken meanwhile, as its check ran.
      _refuseTaken(kind, named);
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
            plan: plan,
            unconfirmedSince: checked.told ? null : at,
          ),
        ),
      );
      _rows[row.id!] = row;
      await _dropRefused(kind, named);
      _log(
        'subscription $named added, its token ending ${row.tokenEndsAt}'
        '${checked.told ? '' : ', not confirmed yet'}',
      );
      _changed();
      return row;
    });
    // Its check goes on, for what its login says after all.
    if (!checked.told) unawaited(_follow(row, asked));
    return row;
  }

  /// Throws [AgentException] `invalid` while [named] is [taken].
  void _refuseTaken(AgentKind kind, String named) {
    if (!taken(kind, named)) return;
    throw _invalid('there is a subscription named $named already');
  }

  /// What its login says of [token] ([check]); a check that failed tells
  /// nothing. Never throws.
  Future<TokenCheck> _ask(String token) async {
    final check = this.check;
    if (check == null) return const TokenCheck();
    try {
      return await check(token);
    } on Object catch (error) {
      // Its type alone: its words may hold the token.
      _log('a token couldn\'t be checked (${error.runtimeType})');
      return const TokenCheck.untold();
    }
  }

  /// What [asked] came to within [answersWithin]; untold once that passed.
  Future<TokenCheck> _within(Future<TokenCheck> asked) {
    final answer = Completer<TokenCheck>();
    final timer = _timer(answersWithin, () {
      if (!answer.isCompleted) answer.complete(const TokenCheck.untold());
    });
    unawaited(
      asked.then((checked) {
        timer.cancel();
        if (!answer.isCompleted) answer.complete(checked);
      }),
    );
    return answer.future;
  }

  /// Asks its login again of each token it hasn't confirmed yet (S779), as
  /// the machine reads the accounts: one whose check is under way isn't
  /// asked twice. Completes once each was answered, or couldn't be.
  Future<void> askAgain() => Future.wait([
    for (final row in all)
      if (row.unconfirmedSince != null)
        _asking[row.id!] ?? _follow(row, _ask(row.token)),
  ]);

  /// Keeps what [asked] tells of the unconfirmed [row]'s token: its login
  /// took it, and it's confirmed, or refused it, and it goes; anything else
  /// leaves it unconfirmed, however often it comes. Never throws.
  Future<void> _follow(AgentSubscription row, Future<TokenCheck> asked) {
    final id = row.id!;
    return _asking[id] = asked
        .then((checked) => _serial.run(() => _keepAnswer(id, checked)))
        .catchError((Object error) {
          _log('what ${row.name}\'s login said couldn\'t be kept: $error');
        })
        .whenComplete(() {
          _asking.remove(id);
        });
  }

  /// [_follow]'s, in the store's turn: nothing for one removed or confirmed
  /// meanwhile.
  Future<void> _keepAnswer(int id, TokenCheck checked) async {
    final row = _rows[id];
    if (row == null || row.unconfirmedSince == null || !checked.told) return;
    if (checked.refused case final refused?) {
      _log('${row.name}\'s token was refused ($refused)');
      _refused[id] = await _forget(
        row.copyWith(refusedAt: _now().toUtc(), refusedWith: refused),
      );
      _changed();
      return;
    }
    final kept = row.copyWith(unconfirmedSince: null);
    await withSession(
      (session) => AgentSubscription.db.updateRow(
        session,
        kept,
        columns: (t) => [t.unconfirmedSince],
      ),
    );
    _rows[id] = kept;
    _confirmed(kept);
  }

  /// Tells that [row]'s token is confirmed, once it's kept so.
  void _confirmed(AgentSubscription row) {
    _log('${row.name}\'s token is confirmed');
    _changed();
  }

  /// Lets go of [kind]'s refused subscriptions named [name], case aside,
  /// one added again under it taking their place.
  Future<void> _dropRefused(AgentKind kind, String name) async {
    final lower = name.toLowerCase();
    for (final row in refusedOf(kind)) {
      if (row.name.toLowerCase() == lower) await _dismiss(row);
    }
  }

  /// Lets go of what a refused subscription's row still tells.
  Future<void> _dismiss(AgentSubscription row) async {
    await withSession(
      (session) => AgentSubscription.db.updateRow(
        session,
        row.copyWith(refusedAt: null, refusedWith: null),
        columns: (t) => [t.refusedAt, t.refusedWith],
      ),
    );
    _refused.remove(row.id);
  }

  /// Marks [row] removed, in the store and here, its token forgotten: it
  /// stays for its id and its name alone, and for its login file until that's
  /// gone ([_dropLogin]). Returns it as it's kept.
  Future<AgentSubscription> _forget(AgentSubscription row) async {
    final id = row.id!;
    final at = _now().toUtc();
    final gone = row.copyWith(token: '', removedAt: at);
    await withSession(
      (session) => AgentSubscription.db.updateRow(
        session,
        gone,
        columns: (t) => [
          t.token,
          t.removedAt,
          t.refusedAt,
          t.refusedWith,
        ],
      ),
    );
    _rows.remove(id);
    _removed[id] = (kind: row.agentKind, name: row.name, at: at);
    return gone;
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
      throw _invalid('${_nameOf(kind)}\'s subscriptions aren\'t sign-in files');
    }
    final named = name.trim();
    if (named.isEmpty) throw _invalid('a subscription needs a name');
    if (loginFile.trim().isEmpty) {
      throw _invalid('a subscription needs its sign-in file');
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

  /// Removes the subscription [id]: it leaves the list first, its row
  /// staying, marked removed, so its id is never another's; then its
  /// credential goes, its token with its row, or its login file with its login
  /// (S319), signed out first by its agent's program ([signOut]; S411), then
  /// the whole folder Ruddr signed it in in ([logins]; S351). So one the disk
  /// refuses keeps both, and one cut in between leaves a file its row still
  /// names, which goes at the next [start] (S802). A sign-out that fails is
  /// logged, and its file goes all the same. The chats on it launch on Main from their next launch,
  /// and those running keep their process, until one is added again under
  /// its name, which takes them up ([standingFor]; S391). One its login
  /// refused is gone already, and only what its row still tells goes
  /// (S779; [refusedOf]).
  ///
  /// Its sign-out, which its agent's service may be slow to answer, holds
  /// none of the store's turns, so that an [add] meanwhile is answered in
  /// its time (S779); a second remove of it is the first's.
  ///
  /// Throws [AgentException] `notFound` for no such subscription kept.
  Future<void> remove(int id) => _removing[id] ??= _remove(id).whenComplete(() {
    _removing.remove(id);
  });

  Future<void> _remove(int id) async {
    // In the store's turn, as one asked while the server starts comes
    // before what it keeps is read.
    final gone = await _serial.run(() => _unlist(id));
    if (gone case AgentSubscription(
      :final agentKind,
      :final name,
      loginFile: final file?,
    )) {
      try {
        await signOut?.call(agentKind, file);
      } on AccountException catch (error) {
        _log('$name couldn\'t be signed out: ${error.message}');
      } finally {
        await _dropLogin(gone);
      }
    }
  }

  /// Takes subscription [id] off the list, in the store's turn. Returns its
  /// row as it's kept, which names its login file still; null for one its
  /// login refused, gone already.
  Future<AgentSubscription?> _unlist(int id) async {
    if (_refused[id] case final refused?) {
      await _dismiss(refused);
      _changed();
      return null;
    }
    final gone = await _forget(_rows[id] ?? (throw _notFound(id)));
    _log('subscription ${gone.name} removed');
    _changed();
    return gone;
  }

  /// Removes the login file of [gone], a removed subscription's, then its
  /// name in its row. What fails is logged, and left for the next [start].
  Future<void> _dropLogin(AgentSubscription gone) async {
    final file = gone.loginFile!;
    try {
      if (logins?.holding(gone.agentKind, file) case final folder?) {
        await logins!.drop(folder);
      } else {
        await File(file).delete();
      }
    } on PathNotFoundException {
      // Gone already.
    } on FileSystemException catch (error) {
      _log('${gone.name}\'s login file couldn\'t be removed: ${error.message}');
      return;
    }
    try {
      await withSession(
        (session) => AgentSubscription.db.updateRow(
          session,
          gone.copyWith(loginFile: null),
          columns: (t) => [t.loginFile],
        ),
      );
    } on Object catch (error) {
      _log('${gone.name}\'s login file is gone, its name kept: $error');
    }
  }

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
