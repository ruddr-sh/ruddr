import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import '../machine/disk_writes.dart';
import '../machine/provider_accounts.dart';
import '../machine/subscriptions.dart';
import '../serial.dart';
import '../tells_in_order.dart';
import 'agent_programs.dart';
import 'agent_versions.dart';
import 'model_part.dart';

/// Each agent's models as the agent itself lists them (L274;
/// other-agents.md, *Models from the agent*): asked headless through its
/// program's part ([AgentProgram.models]), at the server's start and again
/// when its installed version moves (AgentVersions.whenFound), each model
/// with its own efforts.
///
/// The last list each agent gave is kept in [keptAt], a file in the
/// server's folder, so a start with the agent unreachable has it: a read
/// that fails keeps it, and is logged. A talk is the agent's program run
/// once for its answer, failed once [wait] has passed, then told to end and
/// stopped if it doesn't ([talkWith]).
///
/// That list is its Main's. An agent whose goal its account's models may take
/// (AgentProgram.goalsByModels; S534) has its other accounts' lists read too,
/// each on its own login ([followAccounts]).
final class ModelReads {
  /// Asks each agent through [programs], the command line of its CLI, as
  /// the machine runs it, before its part's flags; its own folder in
  /// [homes], for a part that reads what it keeps there (ModelPart.read).
  ModelReads({
    this.programs = const {},
    this.homes = const {},
    this.keptAt,
    this.wait = const Duration(seconds: 30),
    Directory? under,
    void Function(String message)? log,
  }) : under = under ?? Directory.systemTemp,
       _log = log ?? ((_) {});

  /// Each agent's CLI's command line, by its kind; none asks none.
  final Map<AgentKind, List<String>> programs;

  /// Each agent's own folder, by its kind, as the machine finds it.
  final Map<AgentKind, String> homes;

  /// Where the last list each agent gave is kept; none kept without.
  final String? keptAt;

  /// How long an agent may take to answer.
  final Duration wait;

  /// Where the reads' own folder is made, for what a talk writes of its
  /// own.
  final Directory under;

  final void Function(String message) _log;

  /// Each agent's last list, by its kind, read from [keptAt] at first use.
  Map<AgentKind, ReadList>? _lists;

  /// Each read under way, by its agent.
  final _reading = <AgentKind, Future<List<ReadModel>?>>{};

  /// Each read asked for while one of its agent's was under way, by its
  /// agent: it starts once that one ends.
  final _next = <AgentKind, Future<List<ReadModel>?>>{};

  /// The accounts besides each agent's Main, once followed
  /// ([followAccounts]), and how one's models are asked on its login file.
  ({Subscriptions subscriptions, ReadOnLogin read})? _accounts;

  /// The last list of each account besides its agent's Main, by its agent and
  /// its subscription's id.
  Map<(AgentKind, int), List<ReadModel>> get _onAccounts =>
      _accountLists ??= _loadAccounts();
  Map<(AgentKind, int), List<ReadModel>>? _accountLists;

  /// The accounts besides Main asked since their agent's version last moved.
  final _asked = <(AgentKind, int)>{};

  /// The writes of [keptAt], one at a time.
  final _keeping = Serial('models kept');

  Future<Directory>? _folder;
  var _closed = false;

  /// [kind]'s models as its agent last listed them on [subscription], by its
  /// id, null for its Main; null while it never did.
  List<ReadModel>? of(AgentKind kind, {int? subscription}) =>
      switch (subscription) {
        null => _kept[kind]?.models,
        final id => _onAccounts[(kind, id)],
      };

  /// The names of the accounts whose chats' `/goal` sets [program]'s agent a
  /// goal, as each one's models have it (S534; AgentProgram.setsGoals), its
  /// Main first; null for an agent whose goal none of them takes.
  List<String>? goalsOn(AgentProgram program) => program.goalsByModels
      ? [
          if (program.setsGoals(of(program.kind))) Subscriptions.main,
          for (final account
              in _accounts?.subscriptions.of(program.kind) ??
                  const <AgentSubscription>[])
            if (program.setsGoals(of(program.kind, subscription: account.id)))
              account.name,
        ]
      : null;

  /// What [kind]'s list, as its agent last gave it, says it starts on with
  /// nothing named (S743); [noDefaults] while it never gave one, and for a
  /// list kept from before S743, until its next read.
  ListedDefaults defaultsOf(AgentKind kind) =>
      _kept[kind]?.defaults ?? noDefaults;

  /// Each agent whose list a read changed, its models or its defaults, as
  /// it keeps it, told before the read returns: what names a model against
  /// its list, as a chat's row its label, names it again (L428).
  Stream<AgentKind> get changes => _changes.stream;
  final _changes = TellsInOrder<AgentKind>();

  /// Asks [kind]'s agent for its models now, and keeps its answer; the
  /// list it keeps then, the last one when this read fails, null for none.
  /// Asked while a read of it is under way, as its version moves during
  /// one, it reads again once that one ends, every ask meanwhile sharing
  /// that next read.
  Future<List<ReadModel>?> read(AgentKind kind) {
    if (_reading[kind] case final under?) {
      return _next[kind] ??= under.then((_) {
        _next.remove(kind);
        return read(kind);
      });
    }
    return _reading[kind] = _read(kind).whenComplete(() {
      _reading.remove(kind);
    });
  }

  /// [kind]'s models once its agent listed them (L521): the list kept,
  /// else the read under way's, else a read's now; null while it never
  /// listed them.
  Future<List<ReadModel>?> listed(AgentKind kind) async =>
      of(kind) ?? await (_reading[kind] ?? read(kind));

  /// Reads each agent's models as [versions] first finds its installed
  /// version, at the server's start, and again each time it moves, in the
  /// background: the versions' reads go on. Returns how to stop.
  void Function() follow(AgentVersions versions) =>
      versions.whenFound((kind) async {
        unawaited(read(kind));
        _asked.removeWhere((asked) => asked.$1 == kind);
        unawaited(_readAccounts(kind));
      });

  /// Reads the models of each account of [subscriptions] whose agent's goal
  /// they may take, through [read], as its agent's version moves ([follow]),
  /// and of each one added since as it's added (S534). Returns how to stop.
  Future<void> Function() followAccounts(
    Subscriptions subscriptions, {
    required ReadOnLogin read,
  }) {
    _accounts = (subscriptions: subscriptions, read: read);
    return subscriptions.changes.listen((_) {
      for (final program in agentPrograms) {
        unawaited(_readAccounts(program.kind));
      }
    }).cancel;
  }

  /// Asks each account of [kind]'s besides its Main that wasn't asked yet for
  /// its models, one after another. One that fails keeps its last list, and is
  /// asked again as its version moves.
  Future<void> _readAccounts(AgentKind kind) async {
    final accounts = _accounts;
    if (accounts == null || !(programOf(kind)?.goalsByModels ?? false)) return;
    for (final account in accounts.subscriptions.of(kind)) {
      final id = account.id!;
      final login = account.loginFile;
      if (login == null || _closed || !_asked.add((kind, id))) continue;
      try {
        final models = await accounts.read(kind, login);
        final was = _onAccounts[(kind, id)];
        final changed =
            was == null ||
            !_same(
              (models: was, defaults: noDefaults),
              (models: models, defaults: noDefaults),
            );
        _onAccounts[(kind, id)] = models;
        await _keepThenTell(kind, changed: changed);
      } on AccountException catch (error) {
        _log('an account\'s models: ${error.message}');
      } on FileSystemException catch (error) {
        _log('an account\'s models: ${error.message}');
      }
    }
  }

  /// Ends the reads under way, their lists on disk, and removes the reads'
  /// folder; a read after it reads nothing.
  Future<void> close() async {
    _closed = true;
    await Future.wait([..._reading.values, ..._next.values]);
    await _keeping.idle;
    await _changes.close();
    final made = _folder;
    _folder = null;
    if (made == null) return;
    try {
      final folder = await made;
      if (await folder.exists()) await folder.delete(recursive: true);
    } on FileSystemException catch (error) {
      _log('the models\' folder: ${error.message}');
    }
  }

  Future<List<ReadModel>?> _read(AgentKind kind) async {
    final program = programOf(kind);
    final part = program?.models;
    final command = programs[kind];
    if (program == null || part == null || command == null || _closed) {
      return of(kind);
    }
    try {
      final folder = await (_folder ??= under.createTemp('ruddr-models.'));
      final read = await talkWith(
        [...command, ...part.flags],
        program.name,
        (talk) => part.read(talk, home: homes[kind]),
        folder: folder.path,
        wait: wait,
      );
      final changed = !_same(_kept[kind], read);
      _kept[kind] = read;
      await _keepThenTell(kind, changed: changed);
      return read.models;
    } on AccountException catch (error) {
      _log('${program.name}\'s models: ${error.message}');
    } on FileSystemException catch (error) {
      DiskWrites.heard(error);
      _log('${program.name}\'s models: ${error.message}');
    }
    return of(kind);
  }

  /// Whether [kept] and [read] list the same models, each with the same
  /// name and efforts, in the same order, and the same defaults: whether
  /// they are kept alike.
  static bool _same(ReadList? kept, ReadList read) =>
      kept != null &&
      jsonEncode(_modelsKept(kept.models, kept.defaults)) ==
          jsonEncode(_modelsKept(read.models, read.defaults));

  /// The lists kept, read from [keptAt] at first use: a file that is
  /// missing or isn't the lists gives none, logged.
  Map<AgentKind, ReadList> get _kept => _lists ??= _load();

  Map<AgentKind, ReadList> _load() {
    final path = keptAt;
    if (path == null) return {};
    final file = File(path);
    if (!file.existsSync()) return {};
    try {
      return keptModelsOf(file.readAsStringSync());
    } on Object catch (error) {
      _log('no models kept: $path: $error');
      return {};
    }
  }

  /// The other accounts' lists [keptAt] keeps, as [_load] reads the Mains'.
  Map<(AgentKind, int), List<ReadModel>> _loadAccounts() {
    final path = keptAt;
    if (path == null) return {};
    final file = File(path);
    if (!file.existsSync()) return {};
    try {
      return keptAccountModelsOf(file.readAsStringSync());
    } on Object catch (error) {
      _log('no accounts\' models kept: $path: $error');
      return {};
    }
  }

  /// Keeps the lists ([_keep]), then tells of [kind]'s where it [changed]:
  /// who acts on the word finds it on disk too. One that couldn't be written
  /// is told all the same, as it's the list from here on.
  Future<void> _keepThenTell(AgentKind kind, {required bool changed}) async {
    try {
      await _keep();
    } finally {
      if (changed && !_changes.isClosed) _changes.add(kind);
    }
  }

  /// Writes the lists kept to [keptAt], whole, through a file beside it,
  /// so a read of it never finds half.
  Future<void> _keep() => _keeping.run(() async {
    final path = keptAt;
    if (path == null) return;
    final beside = File('$path.new');
    await beside.parent.create(recursive: true);
    await beside.writeAsString(
      keptModelsText(
        {
          for (final MapEntry(key: kind, value: list) in _kept.entries)
            kind: list.models,
        },
        defaults: {
          for (final MapEntry(key: kind, value: list) in _kept.entries)
            kind: list.defaults,
        },
        onAccounts: _onAccounts,
      ),
    );
    await beside.rename(path);
  });
}

/// Asks [kind]'s agent for its models on the account of [login], its login file
/// (ProviderAccounts.modelsOn).
typedef ReadOnLogin =
    Future<List<ReadModel>> Function(AgentKind kind, String login);

/// [lists] as [ModelReads.keptAt] keeps them, with what each says of its
/// [defaults]: JSON, per agent by its name, each model's id, name and
/// efforts, in order, the one it marks its default marked so, and the
/// effort a model starts at beside its efforts; and those [onAccounts], each
/// by its agent's name and its subscription's id, `codex@3`, which a server
/// from before S534 leaves.
String keptModelsText(
  Map<AgentKind, List<ReadModel>> lists, {
  Map<AgentKind, ListedDefaults> defaults = const {},
  Map<(AgentKind, int), List<ReadModel>> onAccounts = const {},
}) => const JsonEncoder.withIndent('  ').convert({
  for (final MapEntry(key: kind, value: models) in lists.entries)
    kind.name: _modelsKept(models, defaults[kind] ?? noDefaults),
  for (final MapEntry(key: (kind, id), value: models) in onAccounts.entries)
    '${kind.name}@$id': _modelsKept(models, noDefaults),
});

/// [models] and their [defaults] as [keptModelsText] keeps them.
List<Map<String, Object>> _modelsKept(
  List<ReadModel> models,
  ListedDefaults defaults,
) => [
  for (final (:id, :name, :efforts) in models)
    {
      'id': id,
      'name': name,
      'efforts': efforts,
      if (id == defaults.model) 'default': true,
      'defaultEffort': ?defaults.efforts[id],
    },
];

/// The lists [text] keeps ([keptModelsText]); an agent or a model it can't
/// read left out. One kept from before S743 says no defaults.
///
/// Throws [FormatException] for a text that isn't JSON.
Map<AgentKind, ReadList> keptModelsOf(String text) => {
  if (jsonDecode(text) case final Map<String, Object?> kept)
    for (final MapEntry(:key, :value) in kept.entries)
      if (programNamed(key)?.kind case final kind?)
        if (value is List) kind: _listKept(value),
};

/// The lists of the accounts besides each agent's Main [text] keeps
/// ([keptModelsText]), by their agent and their subscription's id.
///
/// Throws [FormatException] for a text that isn't JSON.
Map<(AgentKind, int), List<ReadModel>> keptAccountModelsOf(String text) => {
  if (jsonDecode(text) case final Map<String, Object?> kept)
    for (final MapEntry(:key, :value) in kept.entries)
      if (key.split('@') case [final name, final account])
        if ((programNamed(name)?.kind, int.tryParse(account)) case (
          final kind?,
          final id?,
        ))
          if (value is List) (kind, id): _listKept(value).models,
};

/// One agent's list as [_modelsKept] keeps it, [kept].
ReadList _listKept(List<Object?> kept) {
  final models = <ReadModel>[];
  final efforts = <String, String>{};
  String? byDefault;
  for (final model in kept) {
    if (model case {
      'id': final String id,
      'name': final String name,
      'efforts': final List<Object?> takes,
    }) {
      models.add((
        id: id,
        name: name,
        efforts: takes.whereType<String>().toList(),
      ));
      if (model['default'] == true) byDefault ??= id;
      if (model['defaultEffort'] case final String effort) {
        efforts[id] = effort;
      }
    }
  }
  return (models: models, defaults: (model: byDefault, efforts: efforts));
}
