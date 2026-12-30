import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:yaml/yaml.dart';

/// The wire's models as their own files name them (`*.spy.yaml`), for a test
/// that holds a rule for each of a model's fields: one added later is in it by
/// itself.
abstract final class ModelFiles {
  /// Each model's file, and each enum's, by its name.
  static final Map<String, YamlMap> _files = {
    for (final file in Directory('lib/src').listSync(recursive: true))
      if (file is File && file.path.endsWith('.spy.yaml'))
        if (loadYaml(file.readAsStringSync()) case final YamlMap model)
          if (model['class'] ?? model['enum'] case final String name)
            name: model,
  };

  /// Each field of [model] by its name, and its type, as `List<String>?`.
  static Map<String, String> fieldsOf(String model) => {
    for (final MapEntry(:key, :value)
        in (_files[model]!['fields'] as YamlMap).entries)
      key as String: (value as String).split(',').first,
  };

  /// [model] and each model it holds, down to the last.
  static Set<String> heldBy(String model) {
    final held = {model};
    for (var at = 0; at < held.length; at++) {
      for (final type in fieldsOf(held.elementAt(at)).values) {
        if (_isModel(_bare(type))) held.add(_bare(type));
      }
    }
    return held;
  }

  /// [model] as JSON, its every field set, and those of each model it holds.
  /// [other], each of them holds something else.
  static Map<String, Object?> jsonOf(String model, {bool other = false}) => {
    for (final MapEntry(key: field, value: type) in fieldsOf(model).entries)
      field: valueOf(type, other: other),
  };

  /// What a field of [type] holds in [jsonOf], or in its [other].
  static Object? valueOf(String type, {bool other = false}) {
    final bare = _bare(type);
    if (type.startsWith('List<')) return [if (!other) valueOf(bare)];
    return switch (bare) {
      'String' => other ? 'low' : 'high',
      'int' || 'Duration' => other ? 2 : 1,
      'bool' => !other,
      'DateTime' =>
        other ? '2026-12-28T10:00:00.000Z' : '2026-12-28T09:00:00.000Z',
      _ when _isModel(bare) => jsonOf(bare, other: other),
      _ => _valuesOf(bare)[other ? 1 : 0],
    };
  }

  /// Different values for a field, including edits that leave a list's
  /// length or its set of elements unchanged.
  static Iterable<(Object?, Object?)> changesOf(String type) sync* {
    yield (valueOf(type), valueOf(type, other: true));
    if (type.startsWith('List<')) {
      final first = valueOf(_bare(type));
      final second = valueOf(_bare(type), other: true);
      yield ([first], [second]);
      yield ([first, second], [second, first]);
    }
  }

  /// [model] read of [json], as the server reads it.
  static Object read(String model, Map<String, Object?> json) =>
      Protocol().deserializeByClassName({'className': model, 'data': json})
          as Object;

  static bool _isModel(String name) => _files[name]?['class'] != null;

  /// The first type [type] names: what a list holds, or itself.
  static String _bare(String type) =>
      type.replaceFirst('List<', '').replaceAll(RegExp('[>?]'), '');

  /// The names of the values of the enum [name].
  static List<String> _valuesOf(String name) => [
    for (final value in _files[name]!['values'] as YamlList) '$value',
  ];
}
