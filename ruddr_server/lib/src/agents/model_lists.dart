import 'dart:io';

import 'package:yaml/yaml.dart';

import '../generated/protocol.dart';
import '../roles/roles.dart';
import 'own_defaults.dart';

/// One model of an agent's list: the name its card shows, and the id its
/// launch passes.
typedef ListedModel = ({String name, String id});

/// One agent's list, as the settings give it.
typedef AgentList = ({List<ListedModel> models, List<String> efforts});

/// The models and efforts a chat's card lists to pick (S85; picker.md, The
/// lists): the server's settings, [path] (config/models.yaml), per agent its
/// models in the card's order, each `<name>: <id>`, then its efforts:
///
/// ```yaml
/// claude:
///   models:
///     Opus: opus
///   efforts: [low, medium, high, xhigh, max]
/// ```
///
/// Read again whenever the file changed, so an edit counts with no restart.
/// A file that is missing or isn't the lists gives none, logged. After an
/// agent's own, any model a role's file names ([roles]) that none of them
/// is, by its id. Each agent's list says its own default ([own], S98).
final class ModelLists {
  ModelLists({
    required this.path,
    this.roles,
    this.own,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// The settings' file.
  final String path;

  /// The roles, whose models the lists take too; none without.
  final Roles? roles;

  /// What each agent runs on when nothing names it (S98); none known
  /// without.
  final OwnDefaults? own;
  final void Function(String message) _log;

  Map<AgentKind, AgentList> _lists = const {};

  /// What the file was when it was read: its modification time and size.
  String? _readAt;

  /// Each agent's list as the file holds it now.
  Map<AgentKind, AgentList> get current {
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

  /// Each agent's models and efforts, for its card: the settings', then
  /// each model a role names that none of them is; and its own default,
  /// its model by its name.
  Future<List<AgentModels>> lists() async {
    final lists = current;
    final named = await _roleModels();
    return [
      for (final agent in const [AgentKind.claude, AgentKind.codex])
        if (lists[agent] != null || (named[agent]?.isNotEmpty ?? false))
          AgentModels(
            agent: agent,
            models: [
              for (final model in lists[agent]?.models ?? const <ListedModel>[])
                model.name,
              ...?named[agent],
            ],
            efforts: [...?lists[agent]?.efforts],
            own: _ownOf(agent),
          ),
    ];
  }

  /// [agent]'s own default ([own]), its model by its name; null while its
  /// model or its effort is unknown.
  RunsOn? _ownOf(AgentKind agent) => switch (own?.of(agent)) {
    (model: final model?, effort: final effort?) => RunsOn(
      model: nameOf(agent, model),
      effort: effort,
    ),
    _ => null,
  };

  /// [role] as the app gets it (S98): its model by its name as a chat's
  /// card shows it ([nameOf]), so the app keeps no copy of that rule.
  AgentRole named(AgentRole role) => switch (role.model) {
    final model? => role.copyWith(model: nameOf(role.agent, model)),
    null => role,
  };

  /// The name [id], a model of [agent]'s as a launch, a role or a session
  /// names it, goes by: its listed model's, by its id, its name, or a word
  /// of it that is a listed model's name, as `claude-opus-5-5` is Opus's
  /// and `gpt-6-luna` luna's, an older version taking its model's name;
  /// else [id] itself.
  String nameOf(AgentKind agent, String id) {
    final models = current[agent]?.models ?? const <ListedModel>[];
    final lower = id.toLowerCase();
    for (final model in models) {
      if (model.id.toLowerCase() == lower ||
          model.name.toLowerCase() == lower) {
        return model.name;
      }
    }
    final words = lower.split(RegExp('[^a-z0-9]+')).toSet();
    for (final model in models) {
      if (words.contains(model.name.toLowerCase())) return model.name;
    }
    return id;
  }

  /// The id [agent]'s launch passes for the model its card names [name]:
  /// a listed model's, or a role's model's own; null for one neither is.
  Future<String?> idOf(AgentKind agent, String name) async {
    for (final model in current[agent]?.models ?? const <ListedModel>[]) {
      if (model.name == name) return model.id;
    }
    return (await _roleModels())[agent]?.contains(name) ?? false ? name : null;
  }

  /// The models the roles name that no listed model is, by agent, each
  /// once, in the roles' order.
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
      final known = current[role.agent]?.models.any(
        (listed) => listed.name == nameOf(role.agent, model),
      );
      final models = named[role.agent] ??= [];
      if (!(known ?? false) && !models.contains(model)) models.add(model);
    }
    return named;
  }

  static String _reason(Object error) => switch (error) {
    FormatException(:final message) => message,
    FileSystemException(:final message, :final osError) =>
      osError == null ? message : '$message: ${osError.message}',
    _ => '$error',
  };
}

/// The lists in [text], the settings' YAML: per agent, `claude` or
/// `codex`, its `models`, a map of name to id in order, and its
/// `efforts`, a list. Other keys are ignored.
///
/// Throws [FormatException] for a text that isn't that shape.
Map<AgentKind, AgentList> parseModelLists(String text) {
  final root = loadYaml(text);
  if (root is! Map) {
    throw const FormatException('it isn\'t a map of agents');
  }
  final lists = <AgentKind, AgentList>{};
  for (final MapEntry(:key, :value) in root.entries) {
    final agent = switch (key) {
      'claude' => AgentKind.claude,
      'codex' => AgentKind.codex,
      _ => null,
    };
    if (agent == null) continue;
    if (value is! Map) throw FormatException('$key isn\'t a map');
    final models = value['models'];
    final efforts = value['efforts'];
    if (models is! Map || efforts is! List) {
      throw FormatException('$key needs its models and its efforts');
    }
    lists[agent] = (
      models: [
        for (final MapEntry(key: name, value: id) in models.entries)
          (name: '$name', id: '$id'),
      ],
      efforts: [for (final effort in efforts) '$effort'],
    );
  }
  return lists;
}
