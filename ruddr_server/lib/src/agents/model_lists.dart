import 'dart:io';

import 'package:ruddr_client/efforts.dart';
import 'package:yaml/yaml.dart';

import '../decisions/ref_follow.dart';
import '../generated/protocol.dart';
import '../roles/roles.dart';
import 'agent_programs.dart';
import 'model_part.dart';
import 'model_reads.dart';
import 'no_effort.dart';
import 'own_defaults.dart';
import 'versioned_commands.dart';

/// One model of an agent's list: the name its card shows, and the id its
/// launch passes.
typedef ListedModel = ({String name, String id});

/// One agent's list, as the settings give it: its main models, the
/// models it hides by their ids, and the efforts its main models take
/// while its agent's own list was never read.
typedef AgentList = ({
  List<ListedModel> models,
  List<String> efforts,
  Set<String> hide,
});

/// What an agent starts on with nothing named, as its card marks it: its
/// model by its name and its id, and its effort there, null while nothing
/// says it (S743).
typedef StartsOn = ({String model, String id, String? effort});

/// The models and efforts a chat's card lists to pick (S85; picker.md, The
/// lists; L274, other-agents.md, *Models from the agent*). Each agent lists
/// its own models, each with its own efforts ([reads]); the server's
/// settings, [path] (config/models.yaml), only name its main models, the
/// card's tabs, in their order, each `<name>: <id>`, and hide the models it
/// lists that you never pick, by their ids. A tab named with no number
/// follows its family's latest, and names its family alone, as
/// [_modelVersionOf] writes it, so nothing in the file goes out of date
/// (L521):
///
/// ```yaml
/// claude:
///   models:
///     Opus: claude-opus-*
///   hide: [claude-opus-4-6]
/// ```
///
/// A main model its agent no longer lists drops out of the tabs, once its
/// list was read. An agent's `efforts` there are what its main models take
/// while its list was never read and none is kept, as a test's settings
/// give them; the server's own name none.
///
/// Read again whenever the file changed, so an edit counts with no restart:
/// told so once it's followed ([start]), else looked at as it's asked for.
/// A file that is missing or isn't the lists gives none, logged. After an
/// agent's own, any model a role's file names ([roles]) that none of them
/// is, by its id. Each agent's list says its own default ([startsOnOf],
/// S98).
final class ModelLists {
  ModelLists({
    required this.path,
    this.roles,
    this.own,
    this.reads,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// The settings' file.
  final String path;

  /// Each agent's models as it lists them (L274); models.yaml's alone
  /// without.
  final ModelReads? reads;

  /// The roles, whose models the lists take too; none without.
  final Roles? roles;

  /// What each agent runs on when nothing names it (S98), as its settings
  /// and its sessions say; as its own list alone says without (S743).
  final OwnDefaults? own;

  /// The models an agent's plan is known to leave out (S506), by the names
  /// the agent gives them, which no card marks as its default (S743): those
  /// its chats stand refused on, once the agents' service tells them
  /// (AgentService); none until then.
  Set<String> Function(AgentKind agent) notInPlan = (_) => const {};

  final void Function(String message) _log;

  Map<AgentKind, AgentList> _lists = const {};

  /// What the file was when it was read: its modification time and size.
  String? _readAt;

  /// Follows the file from [start], and whether it may have changed since
  /// it was last looked at: always, until it's followed.
  RefFollow? _follow;
  var _moved = true;

  /// How often the file is looked at where no watch can start on it.
  static const _every = Duration(seconds: 5);

  /// Follows the file (S808): it's looked at as it changes, and no more at
  /// each name of a model that's asked of it, 58 of them for one card.
  Future<void> start() async {
    _follow = await RefFollow.file(
      path: path,
      every: _every,
      moved: () => _moved = true,
      failed: (error) => _log(
        'could not watch $path (${error.runtimeType}): it is looked at every '
        '${_every.inSeconds} s',
      ),
    );
  }

  /// Follows the file no more.
  Future<void> close() async {
    final follow = _follow;
    _follow = null;
    _moved = true;
    await follow?.stop();
  }

  /// Each agent's list as the file holds it now.
  Map<AgentKind, AgentList> get current {
    if (!_moved) return _lists;
    _moved = _follow == null;
    final stat = FileStat.statSync(path);
    final missing = stat.type == FileSystemEntityType.notFound;
    final now = missing
        ? 'missing'
        : '${stat.modified.microsecondsSinceEpoch}:${stat.size}';
    if (now == _readAt) return _lists;
    _readAt = now;
    if (missing) {
      _log('no model lists: $path is missing');
      return _lists = const {};
    }
    try {
      _lists = parseModelLists(File(path).readAsStringSync());
    } on Object catch (error) {
      _log('no model lists: $path: ${_reason(error)}');
      _lists = const {};
    }
    return _lists;
  }

  /// Each agent's models and efforts, for its card: its main models
  /// ([mainOf]), then each model a role names that none of them is; the
  /// efforts its main models take, together, in the order they come; every
  /// model its agent lists, models.yaml's names on them, with its own
  /// efforts, those it hides left out ([listedOf]); and its own default,
  /// its model by its name.
  Future<List<AgentModels>> lists() async {
    final lists = current;
    final named = await _roleModels();
    return [
      for (final AgentProgram(kind: agent) in agentPrograms)
        if (lists[agent] != null ||
            reads?.of(agent) != null ||
            (named[agent]?.isNotEmpty ?? false))
          AgentModels(
            agent: agent,
            models: [
              for (final model in mainOf(agent)) model.name,
              ...?named[agent],
            ],
            // A model is its id (L428): a role's model none of them is
            // goes by the id its agent lists it by, as a role that names
            // GPT-6.2-Astra has gpt-6.2-astra; by itself where its agent
            // lists none ([modelIdOf]; A350).
            ids: [
              for (final model in mainOf(agent)) model.id,
              for (final model in named[agent] ?? const <String>[])
                modelIdOf(agent, model),
            ],
            efforts: {
              for (final model in mainOf(agent))
                ...effortsOf(agent, model.name),
            }.toList(),
            listed: switch (listedOf(agent)) {
              final listed? => [
                for (final model in listed)
                  ListedAgentModel(
                    name: model.name,
                    efforts: model.efforts,
                    id: model.id,
                  ),
              ],
              null => null,
            },
            own: ownOf(agent),
            ownModel: startsOnOf(agent)?.model,
            ownModelId: startsOnOf(agent)?.id,
          ),
    ];
  }

  /// [agent]'s main models, the card's tabs: models.yaml's, in its order,
  /// each named with no version on its family's latest ([_tabsOf]), each
  /// by the id its agent lists it by ([_listedIdOf]), those it no longer
  /// lists left out once its list was read. A tab of a model at a context
  /// stays where the list names that model bare, as one kept from before
  /// S499 names Grok 4.7 `grok-4.7` until Grok's next read: a model at a
  /// context is that model.
  List<ListedModel> mainOf(AgentKind agent) {
    final read = reads?.of(agent);
    final main = _tabsOf(agent, read);
    if (read == null) return main;
    final ids = {for (final model in read) model.id};
    return [
      for (final model in main)
        if (_listedIdOf(agent, model.id) case final id
            when ids.contains(id) || ids.contains(id.split('[').first))
          (name: model.name, id: id),
    ];
  }

  /// The id [agent]'s list holds for [id], a model models.yaml or a chat
  /// names: [id] itself, or, for the bare id of a model it lists by its
  /// contexts, as a tab or a chat from before S499 keeps `grok-4.7`, its
  /// default context's, the first it lists, `grok-4.7[context=256k]`
  /// (GrokModels; other-agents.md, *Models from the agent*). [id] itself
  /// while its list was never read, and for a model it doesn't list.
  String _listedIdOf(AgentKind agent, String id) {
    final read = reads?.of(agent) ?? const <ReadModel>[];
    if (read.any((model) => model.id == id)) return id;
    for (final model in read) {
      if (model.id.startsWith('$id[context=')) return model.id;
    }
    return id;
  }

  /// Whether [agent]'s list, read, names the model [bare] at its contexts,
  /// `grok-4.7[context=256k]` and the others, as GrokModels lists each.
  bool _listsContextsOf(AgentKind agent, String bare) =>
      reads?.of(agent)?.any((model) => model.id.startsWith('$bare[context=')) ??
      false;

  /// Whether models.yaml's hide of [id] hides [listed], a model its agent
  /// lists: [listed] itself, or each of its contexts for the bare id of a
  /// model listed by them, as a hide from before S499 keeps `gpt-6-luna`.
  static bool _hides(String id, String listed) =>
      listed == id || listed.startsWith('$id[context=');

  /// models.yaml's main models for [agent], in its order, each whose name
  /// has no version on its family's latest that [read] lists and models.yaml
  /// doesn't hide (other-agents.md, *Models from the agent*): astra is
  /// gpt-6.3-astra once Codex lists it, whichever astra models.yaml names,
  /// and moves on to the next with no change there. A name with a version,
  /// as Grok 4.6, keeps its id, as each does while its agent's list was
  /// never read.
  ///
  /// A tab that names its family alone ([_isFamily]; L521) is its family's
  /// latest whatever its name, and while its agent's list was never read,
  /// the name its agent takes for that latest by itself, as Claude's
  /// `opus` ([ModelPart.latestNameOf]), else its family still, which no
  /// launch passes ([settled]).
  List<ListedModel> _tabsOf(AgentKind agent, List<ReadModel>? read) {
    final list = current[agent];
    final main = list?.models ?? const <ListedModel>[];
    if (read == null) {
      final part = programOf(agent)?.models;
      return [
        for (final model in main)
          if (_isFamily(model.id))
            (name: model.name, id: part?.latestNameOf(model.id) ?? model.id)
          else
            model,
      ];
    }
    final hidden = list?.hide ?? const <String>{};
    return [
      for (final model in main)
        if (model.name.contains(_digit) && !_isFamily(model.id))
          model
        else
          (name: model.name, id: _latestOf(model.id, read, hidden)),
    ];
  }

  static final _digit = RegExp('[0-9]');

  /// Whether [id], a tab's in models.yaml, names a family alone, as
  /// `claude-opus-*` (L521), and no model.
  static bool _isFamily(String id) => id.contains('*');

  /// [id], a tab's as [_tabsOf] gives it, as a launch passes it: null for
  /// a family no list has made a model yet (L521).
  static String? _launchable(String id) => _isFamily(id) ? null : id;

  /// Waits, before [agent]'s launch, for its list's first read (L521;
  /// [ModelReads.listed]), when it was never read and one of its tabs
  /// names a family its agent takes no name of its own for, as Codex's
  /// astra: such a tab's latest is known only from its list. At once
  /// otherwise, as for Claude, whose `opus` is its latest by itself.
  Future<void> settled(AgentKind agent) async {
    final reads = this.reads;
    if (reads == null || reads.of(agent) != null) return;
    if (!_tabsOf(agent, null).any((tab) => _isFamily(tab.id))) return;
    await reads.listed(agent);
  }

  /// The id of [read]'s latest model of [id]'s family ([_modelVersionOf]),
  /// of those [hidden] doesn't hide, as you never pick those: the one whose
  /// version is highest ([VersionedCommands.compareVersions]), the first
  /// listed of equals; [id] while it lists none of them.
  static String _latestOf(
    String id,
    List<ReadModel> read,
    Set<String> hidden,
  ) {
    final family = _modelVersionOf(id).family;
    var latest = id;
    String? highest;
    for (final model in read) {
      if (hidden.any((hide) => _hides(hide, model.id))) continue;
      final (family: of, :version) = _modelVersionOf(model.id);
      if (of != family) continue;
      if (highest == null ||
          VersionedCommands.compareVersions(version, highest) > 0) {
        latest = model.id;
        highest = version;
      }
    }
    return latest;
  }

  /// Every model [agent] lists, as it last listed them (L274), each by
  /// models.yaml's name for it where it names one, else the agent's, with
  /// its own efforts, those models.yaml hides left out; null while its
  /// list was never read.
  List<ReadModel>? listedOf(AgentKind agent) {
    final named = _namedOf(agent);
    if (named == null) return null;
    final hidden = current[agent]?.hide ?? const <String>{};
    return [
      for (final model in named)
        if (!hidden.any((id) => _hides(id, model.id))) model,
    ];
  }

  /// Every model [agent] lists, as [listedOf] names them, those models.yaml
  /// hides too: a hide keeps a model from the picker, and it is still the
  /// model it is, by its id (A350). Null while its list was never read.
  List<ReadModel>? _namedOf(AgentKind agent) {
    final read = reads?.of(agent);
    if (read == null) return null;
    final names = {
      for (final model in _tabsOf(agent, read))
        _listedIdOf(agent, model.id): model.name,
    };
    return [
      for (final model in read)
        (
          id: model.id,
          name: names[model.id] ?? model.name,
          efforts: model.efforts,
        ),
    ];
  }

  /// The efforts [agent]'s model [name] takes, as its card names it: those
  /// its agent lists for it, none where it lists none; for a model it
  /// doesn't list, or while its list was never read, models.yaml's.
  List<String> effortsOf(AgentKind agent, String name) {
    for (final model in listedOf(agent) ?? const <ReadModel>[]) {
      if (model.name == name) return model.efforts;
    }
    return current[agent]?.efforts ?? const [];
  }

  /// Whether [agent]'s model [name] takes no effort (S324; picker.md,
  /// *Effort*): its agent lists it with none, as Claude lists Haiku 4.5.
  /// False for a model it doesn't list, and while its list was never read,
  /// whose efforts are models.yaml's, empty or not ([effortsOf]): those
  /// aren't known to be none.
  bool takesNoEffort(AgentKind agent, String name) =>
      listedOf(agent)?.any(
        (model) => model.name == name && model.efforts.isEmpty,
      ) ??
      false;

  /// [agent]'s own default, its model by its name; null while its model or
  /// its effort is unknown ([startsOnOf]).
  RunsOn? ownOf(AgentKind agent) => switch (startsOnOf(agent)) {
    (:final model, :final id, effort: final effort?) => RunsOn(
      model: model,
      effort: effort,
      id: id,
    ),
    _ => null,
  };

  /// What [agent] starts on with nothing named, as far as it's known, as
  /// its card marks it (S743; picker.md, *A new chat*): its own default's
  /// model and its effort there ([_ownOf]), none ([noEffort]) for a model
  /// that takes none. Null while its model is unknown, and for one its card
  /// never marks: one models.yaml hides, or one its plan is known to leave
  /// out ([notInPlan]).
  StartsOn? startsOnOf(AgentKind agent) {
    final (:model, :effort) = _ownOf(agent);
    if (model == null) return null;
    final id = modelIdOf(agent, model);
    final hidden = current[agent]?.hide ?? const <String>{};
    if (hidden.any((hide) => _hides(hide, id))) return null;
    if (notInPlan(agent).any((name) => _isNamed(agent, name, id))) return null;
    final name = nameOf(agent, model);
    return (
      model: name,
      id: id,
      effort: effort ?? (takesNoEffort(agent, name) ? noEffort : null),
    );
  }

  /// Whether [name], a model as [agent] says it in its refusal, is the one
  /// with [id]: by the name its own list gives it, else, for one it doesn't
  /// list, by its id's words, as "GPT-6 Luna" is `gpt-6-luna`.
  bool _isNamed(AgentKind agent, String name, String id) {
    final listed = reads?.of(agent)?.where((each) => each.id == id).firstOrNull;
    return name == listed?.name ||
        name.toLowerCase().replaceAll(' ', '-') ==
            id.toLowerCase().split('[').first;
  }

  /// What [agent] runs on when nothing names it, each of the two as far as
  /// it's known: as its settings, else its sessions, else its own list say
  /// ([OwnDefaults.of]).
  OwnDefault _ownOf(AgentKind agent) => (own ?? _listsAlone).of(
    agent,
    idOf: (model) => modelIdOf(agent, model),
    listed: reads?.defaultsOf(agent) ?? noDefaults,
  );

  /// The own defaults of lists given none ([own]): no settings, no sessions.
  static final _listsAlone = OwnDefaults(settings: const {});

  /// Whether [model], by its id or its name, is the one [agent] starts on
  /// with none named, whatever its effort there (S716), as its settings or
  /// its sessions say ([OwnDefaults.of]). Never as its list alone does
  /// (S743): a launch that names the list's default would keep it as the
  /// agent's own once the list names another.
  bool isOwnModel(AgentKind agent, String model) {
    final own = (this.own ?? _listsAlone)
        .of(agent, idOf: (model) => modelIdOf(agent, model))
        .model;
    return own != null && modelIdOf(agent, own) == modelIdOf(agent, model);
  }

  /// [role] as the app gets it (S98): its model by its name as a chat's
  /// card shows it ([nameOf]), so the app keeps no copy of that rule.
  AgentRole named(AgentRole role) => switch (role.model) {
    final model? => role.copyWith(model: nameOf(role.agent, model)),
    null => role,
  };

  /// The name [id], a model of [agent]'s as a launch, a role or a session
  /// names it, goes by: its listed model's, by its id, its name, or a word
  /// of it that is a listed model's name, as `claude-opus-5-5` is Opus's;
  /// else [id] itself. Another version of a model's family
  /// ([_modelVersionOf]) never takes its name: a tab named with no version
  /// is its family's latest, and the ones before go by their own (the
  /// owner, 2026-12-16; L428), as gpt-6.1-astra does once astra is
  /// gpt-6.2-astra. A bare id of a model its agent lists by its contexts,
  /// as a chat from before S499 keeps `grok-4.7`, goes by its default
  /// context's ([_listedIdOf]), and a tab that names it bare is that
  /// context's: a model at another context never takes that tab's name,
  /// hidden or not. Where its list tells no contexts of a model apart,
  /// never read, or kept from before S499, a model at a context, as Grok's
  /// session names it, `gpt-6-luna[context=272k]`, goes by that model's
  /// name.
  String nameOf(AgentKind agent, String id) {
    // A family, as a card's tab showed it while its list was never read,
    // goes by that tab's name (L521).
    if (_isFamily(id)) {
      for (final model in current[agent]?.models ?? const <ListedModel>[]) {
        if (model.id == id) return model.name;
      }
    }
    final models = _tabsOf(agent, reads?.of(agent));
    final lower = id.toLowerCase();
    final all = [...models, ...?listedOf(agent)?.map(_listed)];
    for (final model in all) {
      if (model.id.toLowerCase() == lower ||
          model.name.toLowerCase() == lower) {
        return model.name;
      }
    }
    if (_listedIdOf(agent, id) case final listed when listed != id) {
      return nameOf(agent, listed);
    }
    // Where its list tells no contexts of its model apart, never read, or
    // kept from before S499 naming it bare, a model at a context is that
    // model.
    final bare = id.split('[').first;
    if (bare != id && !_listsContextsOf(agent, bare)) {
      return nameOf(agent, bare);
    }
    final words = lower.split(RegExp('[^a-z0-9]+')).toSet();
    final version = _modelVersionOf(lower);
    for (final model in models) {
      if (!words.contains(model.name.toLowerCase())) continue;
      final of = _modelVersionOf(model.id.toLowerCase());
      if (of.family == version.family &&
          VersionedCommands.compareVersions(of.version, version.version) != 0) {
        continue;
      }
      return model.name;
    }
    return id;
  }

  /// The name models.yaml gives [model], a model of [agent]'s by its id or
  /// its name, as a chat keeps it: its main model's ([mainOf]), as Fable
  /// for `claude-fable-5-2`; null for one models.yaml names none of. A
  /// model's own week goes by that name, its chats' alone (S500;
  /// subscriptions.md, *A model's own week counts for that model's
  /// chats*): [nameOf]'s other names, the agent's own and an older
  /// version's, never take one.
  String? mainNameOf(AgentKind agent, String model) {
    final lower = model.toLowerCase();
    final listed = _listedIdOf(agent, model).toLowerCase();
    for (final main in mainOf(agent)) {
      if (main.id.toLowerCase() == lower ||
          main.id.toLowerCase() == listed ||
          main.name.toLowerCase() == lower) {
        return main.name;
      }
    }
    return null;
  }

  /// [model], by its name or its id, and [effort], as [agent]'s lists write
  /// them, for a command that names them in another case (L702), as a role's
  /// file does: `opus` is Opus. Each stays as it's given where a list has it
  /// so, and where none has it in any case, to be refused by its own words.
  Future<({String? model, String? effort})> asWritten(
    AgentKind agent, {
    String? model,
    String? effort,
  }) async {
    final its = (await lists())
        .where((each) => each.agent == agent)
        .firstOrNull;
    if (its == null) return (model: model, effort: effort);
    final listed = its.listed ?? const <ListedAgentModel>[];
    String? written(String? given, Iterable<String?> all) {
      if (given == null || all.contains(given)) return given;
      final lower = given.toLowerCase();
      for (final each in all) {
        if (each?.toLowerCase() == lower) return each;
      }
      return given;
    }

    return (
      model: written(model, [
        ...its.models,
        for (final each in listed) each.name,
        ...?its.ids,
        for (final each in listed) each.id,
      ]),
      effort: written(effort, [
        ...its.efforts,
        for (final each in listed) ...each.efforts,
      ]),
    );
  }

  /// The id [agent]'s launch passes for the model its card names [name]:
  /// a listed model's, by the id its agent lists it by ([_listedIdOf]), or
  /// a role's model's, by its name or by the id its tab gives
  /// ([modelIdOf]; A350), as a role's GPT-6.2-Astra that models.yaml hides
  /// is gpt-6.2-astra; null for one neither is. A listed model's id is
  /// taken as it is, as a card's pick carries the id its tab showed
  /// (L428): a list read meanwhile never points it at another model.
  ///
  /// A tab's family, as the card showed it while its list was never read,
  /// is that tab's (L521): null while no list has made it a model.
  Future<String?> idOf(AgentKind agent, String asked) async {
    final name = _isFamily(asked) ? nameOf(agent, asked) : asked;
    final models = [
      ..._tabsOf(agent, reads?.of(agent)),
      ...?listedOf(agent)?.map(_listed),
    ];
    for (final model in models) {
      if (_listedIdOf(agent, model.id) == name) return _launchable(name);
    }
    for (final model in models) {
      if (model.name == name) {
        return _launchable(_listedIdOf(agent, model.id));
      }
    }
    for (final model in (await _roleModels())[agent] ?? const <String>[]) {
      final id = modelIdOf(agent, model);
      if (model == name || id == name) return id;
    }
    return null;
  }

  /// The id of the model [model] stands for in [agent]'s lists as they
  /// stand, whether a session, a launch, a role or a card names it, by its
  /// id or its name: a model is its id (L428). It is the id of the model
  /// [nameOf] names, its tab's or its listed one's ([_listedIdOf]), as
  /// `claude-opus-5-5` and `opus` are Opus's and astra gpt-6.2-astra once
  /// Codex lists it, one models.yaml hides too (A350); else [model]'s own,
  /// as gpt-6.1-astra's is once astra is gpt-6.2-astra, and a bare id's
  /// default context's (S499).
  String modelIdOf(AgentKind agent, String model) {
    final name = nameOf(agent, model);
    for (final each in [
      ..._tabsOf(agent, reads?.of(agent)),
      ...?listedOf(agent)?.map(_listed),
      // One models.yaml hides, after those it doesn't, as a role's tab
      // has it (A350).
      ...?_namedOf(agent)?.map(_listed),
    ]) {
      if (each.name == name) return _listedIdOf(agent, each.id);
    }
    return _listedIdOf(agent, model);
  }

  /// The tab [model] stands for (S568; other-agents.md, *Models from the
  /// agent*, picker/p10 A): the main model named with no version whose
  /// latest [model] is ([modelIdOf]), by its id or by that tab's name, as
  /// `claude-opus-5-6` and `opus` are Opus once Claude lists Opus 5.6, by
  /// its name in models.yaml; null for a model no such tab's latest is, as
  /// an older version, one under ⋯, and a tab that names its version, as
  /// Grok's 4.7 256k.
  String? tabOf(AgentKind agent, String model) {
    final id = modelIdOf(agent, model);
    for (final tab in mainOf(agent)) {
      if (!tab.name.contains(_digit) && tab.id == id) return tab.name;
    }
    return null;
  }

  /// The tab [agent]'s own default stands for as its card shows it
  /// (S568; [tabOf]): none while its model or its effort is unknown
  /// ([ownOf]). A chat started then names neither, so its session tells what
  /// its agent starts on by itself, both of them (S98), for those after it.
  String? ownTabOf(AgentKind agent) => switch (ownOf(agent)) {
    final own? => tabOf(agent, own.id ?? own.model),
    null => null,
  };

  /// The tab [name] is the short name of, as a role's file names it,
  /// `opus` for Opus (S568): a main model named with no version, by its
  /// name in models.yaml whatever its case; null for any other, an id
  /// with its version among them, as `gpt-6.1-terra`, which a role holds
  /// to.
  String? tabNamed(AgentKind agent, String name) {
    final lower = name.toLowerCase();
    for (final tab in mainOf(agent)) {
      if (!tab.name.contains(_digit) && tab.name.toLowerCase() == lower) {
        return tab.name;
      }
    }
    return null;
  }

  /// The id of tab [tab]'s latest, the main model named so with no version
  /// ([mainOf]), as a chat that follows it launches (S568); null once no
  /// main model goes by that name, and while it names a family no list
  /// has made a model yet (L521).
  String? latestOf(AgentKind agent, String tab) {
    for (final main in mainOf(agent)) {
      if (!main.name.contains(_digit) && main.name == tab) {
        return _launchable(main.id);
      }
    }
    return null;
  }

  /// The tab named with no version whose family [model], a model's id, is
  /// in ([_modelVersionOf]), as `claude-opus-5-5` is Opus's whatever
  /// Opus's latest is (S568): the tab a chat from before S568, which kept
  /// only an id, follows, as each id of a family was that tab's latest
  /// once; null for one of no such tab's family.
  String? familyTabOf(AgentKind agent, String model) {
    final family = _modelVersionOf(_bareOf(model)).family;
    // Each tab's family by models.yaml's id, as a tab's own, while its
    // list was never read, may be its agent's name for it, as `opus`.
    final named = {
      for (final tab in current[agent]?.models ?? const <ListedModel>[])
        tab.name: tab.id,
    };
    for (final tab in mainOf(agent)) {
      if (!tab.name.contains(_digit) &&
          _modelVersionOf(_bareOf(named[tab.name] ?? tab.id)).family ==
              family) {
        return tab.name;
      }
    }
    return null;
  }

  /// The name of [tab]'s model [id] with its version, as a chat's line
  /// says it once it moved onto it (S568): `Opus 5.6`, `astra 6.3`; [tab]
  /// alone for an id with no version.
  static String withVersion(String tab, String id) {
    final version = _modelVersionOf(_bareOf(id)).version;
    return version.isEmpty ? tab : '$tab $version';
  }

  /// [id] without its context, as `grok-4.7` for `grok-4.7[context=256k]`.
  static String _bareOf(String id) => id.split('[').first;

  /// The effort [model], a model of [agent]'s by its id, takes for
  /// [effort], as a chat that moves onto it keeps it (S568): the rule a
  /// card's pick follows ([nearestEffort]; picker.md, *Effort*; A191),
  /// the efforts ranked as its models list them ([_levelsOf]); none
  /// ([noEffort]) for one that takes none; [effort] itself while its
  /// efforts aren't known.
  String effortNear(AgentKind agent, String model, String effort) {
    final name = nameOf(agent, model);
    if (takesNoEffort(agent, name)) return noEffort;
    final takes = effortsOf(agent, name);
    if (takes.isEmpty) return effort;
    return nearestEffort(takes, effort, _levelsOf(agent));
  }

  /// The model, by its id, and the effort [agent] starts on where [model],
  /// by its id or its name, or [effort] is named, each as far as it's known
  /// (A526): what neither names is [unsaid]'s, what the agent kept or its
  /// role's, else its own default's ([startsOnOf]), an effort as [model]
  /// takes it ([effortNear]). None known, it stays null, and the agent
  /// starts on its own; but one whose launch names both in one word
  /// (AgentProgram.namesBothInOne) starts on neither alone: a model goes at
  /// its lowest effort, as a pick with no effort to compare does (picker.md,
  /// *Effort*), and an effort with the first main model that takes it. All
  /// null, all stay so.
  ({String? model, String? effort}) filledIn(
    AgentKind agent, {
    String? model,
    String? effort,
    ({String? model, String? effort}) unsaid = (model: null, effort: null),
  }) {
    final at = model ?? unsaid.model;
    final to = effort ?? unsaid.effort;
    if (at == null && to == null) return (model: null, effort: null);
    final own = startsOnOf(agent);
    final both = programOf(agent)?.namesBothInOne ?? false;
    if (at == null) {
      return (
        model:
            own?.id ??
            (both
                ? mainOf(agent)
                      .where((tab) => effortsOf(agent, tab.name).contains(to))
                      .firstOrNull
                      ?.id
                : null),
        effort: to,
      );
    }
    if (effort != null) return (model: at, effort: effort);
    final near = to ?? own?.effort ?? (both ? noEffort : null);
    return (
      model: at,
      effort: near == null ? null : effortNear(agent, at, near),
    );
  }

  /// Every effort [agent]'s models take, lowest first ([effortLevels],
  /// L274), as the app ranks them: its main models' together, models.yaml's
  /// while its list was never read, settle only what no model's own list
  /// does.
  List<String> _levelsOf(AgentKind agent) => effortLevels(
    [
      for (final model in listedOf(agent) ?? const <ReadModel>[]) model.efforts,
    ],
    [for (final model in mainOf(agent)) ...effortsOf(agent, model.name)],
  );

  /// The models the roles name that no main model is ([mainOf]), by agent,
  /// each once, by its name ([nameOf]), in the roles' order.
  Future<Map<AgentKind, List<String>>> _roleModels() async {
    final named = <AgentKind, List<String>>{};
    List<AgentRole> listed;
    try {
      listed = await roles?.list() ?? const [];
    } on Object catch (error) {
      _log('could not read the roles\' models: $error');
      listed = const [];
    }
    for (final role in listed) {
      final model = role.model;
      if (model == null) continue;
      final name = nameOf(role.agent, model);
      final known = mainOf(role.agent).any((main) => main.name == name);
      final models = named[role.agent] ??= [];
      if (!known && !models.contains(name)) models.add(name);
    }
    return named;
  }

  /// [model] as a listed one: its name and id.
  static ListedModel _listed(ReadModel model) =>
      (name: model.name, id: model.id);

  static String _reason(Object error) => switch (error) {
    FormatException(:final message) => message,
    FileSystemException(:final message, :final osError) =>
      osError == null ? message : '$message: ${osError.message}',
    _ => '$error',
  };
}

/// [id], a model's id, as its family and its version: each run of its
/// numbers between hyphens, as `6.3` or `5-5`, is its version, a `*` in its
/// family, so that `gpt-6.3-astra` is `gpt-*-astra` at 6.3,
/// `claude-haiku-4-5-20251001` `claude-haiku-*` at 4.5.20251001 and
/// `composer-2.5` `composer-*` at 2.5; an id with no number is its own
/// family, at none.
({String family, String version}) _modelVersionOf(String id) {
  final family = <String>[];
  final version = <String>[];
  for (final part in id.split('-')) {
    if (_number.hasMatch(part)) {
      if (family.lastOrNull != '*') family.add('*');
      version.add(part);
    } else {
      family.add(part);
    }
  }
  return (family: family.join('-'), version: version.join('.'));
}

final _number = RegExp(r'^[0-9]+(\.[0-9]+)*$');

/// The lists in [text], the settings' YAML: per agent, by its program's
/// name, its `models`, a map of name to id in order; what it `hide`s, a list
/// of ids; and its `efforts`, a list, for while its own list was never
/// read. Other keys are ignored.
///
/// Throws [FormatException] for a text that isn't that shape.
Map<AgentKind, AgentList> parseModelLists(String text) {
  final root = loadYaml(text);
  if (root is! Map) {
    throw const FormatException('it isn\'t a map of agents');
  }
  final lists = <AgentKind, AgentList>{};
  for (final MapEntry(:key, :value) in root.entries) {
    final agent = key is String ? programNamed(key)?.kind : null;
    if (agent == null) continue;
    if (value is! Map) throw FormatException('$key isn\'t a map');
    final models = value['models'] ?? const <Object?, Object?>{};
    final efforts = value['efforts'] ?? const <Object?>[];
    final hide = value['hide'] ?? const <Object?>[];
    if (models is! Map || efforts is! List || hide is! List) {
      throw FormatException(
        '$key\'s models are a map, and its efforts and what it hides lists',
      );
    }
    lists[agent] = (
      models: [
        for (final MapEntry(key: name, value: id) in models.entries)
          (name: '$name', id: '$id'),
      ],
      efforts: [for (final effort in efforts) '$effort'],
      hide: {for (final id in hide) '$id'},
    );
  }
  return lists;
}
