import 'dart:convert';
import 'dart:io';

import '../agents/model_part.dart';
import '../agents/shortcut_part.dart' show objectsIn, textIn;
import '../machine/provider_accounts.dart';

/// Grok's models (S318; other-agents.md, *Models from the agent*; probed
/// on 2.0.9): `grok models` prints the models your login offers, each on a
/// line of its own under `Available models:`, `  - <id>`, its default's
/// `  * <id> (default)`; it fetches them afresh, and writes them, each
/// with its settings, to its model cache in its home,
/// `agent-host/models_cache.json` ([cache]). Each model's efforts are
/// the values of its effort setting there ([effortsOf]), its name its
/// `clientDisplayName`.
///
/// Logged out, it lists `default` alone, after "You are not
/// authenticated.", and writes no cache: the read fails, and the list kept
/// stays.
final class GrokModels extends ModelPart {
  const GrokModels();

  @override
  List<String> get flags => const ['models'];

  @override
  bool get speaksJson => false;

  /// A model's line, its id, its default's marked.
  static final _line = RegExp(r'^  [-*] (\S+)(?: \(default\))?$');

  /// What it says first, logged out.
  static const loggedOut = 'You are not authenticated.';

  /// Its cache, by its path in its home.
  static const cache = 'agent-host/models_cache.json';

  @override
  List<String> get readsInHome => const [cache];

  @override
  Future<List<ReadModel>> read(AccountTalk talk, {String? home}) async {
    final printed = await talk.printedWhole();
    if (printed.any((line) => line.trim() == loggedOut)) {
      throw const AccountException('Grok isn\'t logged in: $loggedOut');
    }
    final ids = [
      for (final line in printed)
        if (_line.firstMatch(line) case final match?) match[1]!,
    ];
    if (ids.isEmpty) {
      throw const AccountException('Grok\'s grok models listed no model');
    }
    final cached = _cachedIn(home);
    return eachModelOnce([
      for (final id in ids)
        (
          id: id,
          name: textIn(cached[id]?['clientDisplayName']) ?? id,
          efforts: effortsOf(cached[id]),
        ),
    ]);
  }

  /// The settings named in effort, of those [model], a model of the cache,
  /// takes: each value of its `effort`, `reasoning_effort` or `reasoning`
  /// setting, in their order, as each model names its own (2.0.9's cache);
  /// none for a model that takes none, or none the cache names.
  static List<String> effortsOf(Map<String, Object?>? model) {
    for (final setting in objectsIn(model?['parameterDefinitions'])) {
      if (!_efforts.contains(setting['id'])) continue;
      if (setting['parameterType'] case {
        'enumParameter': {'values': final Object? values},
      }) {
        return [
          for (final value in objectsIn(values)) ?textIn(value['value']),
        ];
      }
    }
    return const [];
  }

  /// The settings a model names its effort by.
  static const _efforts = {'effort', 'reasoning_effort', 'reasoning'};

  /// Each model the cache in [home] holds, by its id, its `name`.
  ///
  /// Throws [AccountException] when there's no home, or its cache can't be
  /// read.
  static Map<String, Map<String, Object?>> _cachedIn(String? home) {
    if (home == null) {
      throw const AccountException('Grok has no home to read its models in');
    }
    final path = '$home/$cache';
    final Object? json;
    try {
      json = jsonDecode(File(path).readAsStringSync());
    } on FileSystemException catch (error) {
      throw AccountException('Grok\'s model cache: ${error.message}, $path');
    } on FormatException {
      throw AccountException('Grok\'s model cache isn\'t JSON: $path');
    }
    final models = switch (json) {
      {'models': final Map<String, Object?> models} => models.values,
      _ => throw AccountException('Grok\'s model cache holds no models: $path'),
    };
    return {
      for (final model in objectsIn(models.toList()))
        ?textIn(model['name']): model,
    };
  }
}
