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
/// A model that offers more than one context, its `context` setting's
/// values, lists each as a model of its own (S499; other-agents.md,
/// *Models from the agent*), by its id with that context,
/// `grok-4.7[context=500k]`, as its launch and its `/model` take it
/// ([contextsOf]): its first, its default, by its name, Grok 4.7, each
/// larger one by its name and its size, Grok 4.7 500k. A bare id keeps a
/// session's context when a session takes it, so neither goes by one.
///
/// Its default's line marks the model it starts on with none named, at its
/// first context. Its cache marks each model's default configuration too,
/// with an effort, which nothing shows a launch that names none starts at,
/// so it isn't read (S743).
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
  static final _line = RegExp(r'^  [-*] (\S+)( \(default\))?$');

  /// What it says first, logged out.
  static const loggedOut = 'You are not authenticated.';

  /// Its cache, by its path in its home.
  static const cache = 'agent-host/models_cache.json';

  @override
  List<String> get readsInHome => const [cache];

  @override
  Future<ReadList> read(AccountTalk talk, {String? home}) async {
    final printed = await talk.printedWhole();
    if (printed.any((line) => line.trim() == loggedOut)) {
      throw const AccountException('Grok isn\'t logged in: $loggedOut');
    }
    final lines = [for (final line in printed) ?_line.firstMatch(line)];
    if (lines.isEmpty) {
      throw const AccountException('Grok\'s grok models listed no model');
    }
    final cached = _cachedIn(home);
    final byDefault = lines.where((line) => line[2] != null).firstOrNull?[1];
    return (
      models: eachModelOnce([
        for (final line in lines) ..._listed(line[1]!, cached[line[1]]),
      ]),
      defaults: (
        model: byDefault == null
            ? null
            : _listed(byDefault, cached[byDefault]).first.id,
        efforts: const <String, String>{},
      ),
    );
  }

  /// The model Grok prints as [id], its settings in the cache [cached], as
  /// its list has it: one, or, for one that offers more than one context,
  /// one for each, its default's first.
  static List<ReadModel> _listed(String id, Map<String, Object?>? cached) =>
      switch ((
        textIn(cached?['clientDisplayName']) ?? id,
        effortsOf(cached),
        contextsOf(cached),
      )) {
        (final name, final efforts, [_, _, ...] && final contexts) => [
          for (final (index, context) in contexts.indexed)
            (
              id: '$id[context=$context]',
              name: index == 0 ? name : '$name $context',
              efforts: efforts,
            ),
        ],
        (final name, final efforts, _) => [
          (id: id, name: name, efforts: efforts),
        ],
      };

  /// The contexts [model], a model of the cache, offers: the values of its
  /// `context` setting, in their order, its default first, as Grok 4.7
  /// gives `256k`, then its max mode's `500k` (S499's probe of 2.0.21: its
  /// variants at 256k aren't max mode, those at 500k are); none for a model
  /// that names no such setting, as Composer 2.5.
  static List<String> contextsOf(Map<String, Object?>? model) {
    for (final setting in objectsIn(model?['parameterDefinitions'])) {
      if (setting['id'] != 'context') continue;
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

  /// [model], a model as Grok names one with its settings, as its
  /// config's default does, `grok-4.7[context=500k,fast=false]`, by the id
  /// its list names it by: its id with the context it names ([contextIn]),
  /// `grok-4.7[context=500k]`, else its id alone, `gpt-6-luna` for
  /// `gpt-6-luna[fast=false]`.
  static String listedIdOf(String model) =>
      switch ((idIn(model), contextIn(model))) {
        (final id, final context?) => '$id[context=$context]',
        (final id, null) => id,
      };

  /// The id of [model], as Grok names one with its settings: what comes
  /// before them, `grok-4.7` for `grok-4.7[context=500k,fast=false]`.
  static String idIn(String model) => model.split('[').first.trim();

  /// The context [model], as Grok names one with its settings, names: its
  /// `context` setting's value, `500k` for
  /// `grok-4.7[context=500k,fast=false]`; null where it names none, as a
  /// bare id does, or its settings are cut short, as in `grok-4.7[`.
  static String? contextIn(String model) {
    final text = model.trim();
    final open = text.indexOf('[');
    if (open < 0 || !text.endsWith(']')) return null;
    for (final setting
        in text
            .substring(open + 1, text.length - 1)
            .split(
              ',',
            )) {
      final at = setting.indexOf('=');
      if (at > 0 && setting.substring(0, at).trim() == 'context') {
        return textIn(setting.substring(at + 1).trim());
      }
    }
    return null;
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
