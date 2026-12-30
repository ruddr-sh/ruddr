import 'dart:convert';

import 'package:ruddr_server/src/agents/unread_names.dart';
import 'package:ruddr_server/src/generated/protocol.dart' show AgentKind;
import 'package:ruddr_server/src/machine/status_lines.dart';

/// The server's [StatusLines] on terminals whose labels it keeps as hc
/// does, an empty value removing one, each label call kept, and refused
/// while [refuses] says so; its clock the second each line is taken at;
/// each agent's last answer as [answeredAt] tells it, none known without it
/// (mechanics only).
final class StatusLineWorld {
  StatusLineWorld({this.answeredAt});

  /// What the log says of the names its lines hold that no reader knows
  /// (S848), Claude at 9.9.1.
  final unread = <String>[];
  late final _names = UnreadNames(log: unread.add);

  final Future<DateTime?> Function(String terminal, String? transcript)?
  answeredAt;

  /// Each terminal's labels, as hc keeps them.
  final labels = <String, Map<String, String>>{};

  /// Whether hc refuses each label from now on, as one unavailable does.
  bool refuses = false;

  var _second = 0;
  final _calls = <(String, Map<String, String>)>[];

  late final lines = StatusLines(
    labelsOf: (terminal) => labels[terminal],
    label: _label,
    answeredAt: answeredAt,
    unreadOn: (terminal) =>
        (reader, name) =>
            _names.met(AgentKind.claude, reader, name, version: '9.9.1'),
    now: () => DateTime.fromMillisecondsSinceEpoch(_second * 1000, isUtc: true),
  );

  Future<void> _label(String terminal, Map<String, String> given) async {
    _calls.add((terminal, given));
    if (refuses) throw StateError('hc refused');
    final now = labels[terminal] ??= {};
    for (final MapEntry(:key, :value) in given.entries) {
      if (value.isEmpty) {
        now.remove(key);
      } else {
        now[key] = value;
      }
    }
  }

  /// Takes [input], as JSON, as the line terminal [terminal] drew at second
  /// [at], of a terminal hc started at [started]; returns the label calls
  /// it made, each `[terminal, labels]`.
  Future<List<List<Object>>> take(
    Object? input, {
    required int at,
    required String terminal,
    int started = 1,
  }) async {
    _second = at;
    final before = _calls.length;
    await lines.take(
      terminal,
      input is String ? input : jsonEncode(input),
      started: started,
    );
    return [
      for (final (terminal, labels) in _calls.sublist(before))
        [terminal, labels],
    ];
  }
}

/// The `ruddr.limits` labels of [calls], each `[terminal, its value
/// decoded]`.
List<List<Object?>> limitsOf(List<List<Object>> calls) => [
  for (final [terminal, labels as Map<String, String>] in calls)
    if (labels['ruddr.limits'] case final limits?)
      [terminal, jsonDecode(limits)],
];
