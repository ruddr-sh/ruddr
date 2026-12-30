import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/decisions/topic_rows.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

/// The decisions' rows, or the pages', which note each one looked at
/// (S859), by its name: one found by its row's id, by its project, its
/// topic or its chat, and each of those a walk goes over.
final class LookedRows<R> extends TopicRows<R> {
  LookedRows(
    this._nameOf, {
    required super.topicOf,
    required super.chatOf,
  });

  /// The decisions', each named as `shell/p1`.
  static LookedRows<Decision> decisions() => LookedRows(
    (row) => '${row.topic}/${row.code}',
    topicOf: (row) => (row.projectId, row.topic),
    chatOf: (row) => row.chatId,
  );

  /// The pages', each named by its topic.
  static LookedRows<Page> pages() => LookedRows(
    (row) => row.topic,
    topicOf: (row) => (row.projectId, row.topic),
    chatOf: (row) => row.holder,
  );

  final String Function(R row) _nameOf;

  /// The rows looked at since it was last cleared.
  final looked = <String>{};

  R _look(R row) {
    looked.add(_nameOf(row));
    return row;
  }

  @override
  R? operator [](Object? key) => switch (super[key]) {
    final row? => _look(row),
    null => null,
  };

  @override
  List<R> inProject(int projectId) => [
    ...super.inProject(projectId).map(_look),
  ];

  @override
  List<R> on(int projectId, String topic) => [
    ...super.on(projectId, topic).map(_look),
  ];

  @override
  List<R> inChat(int chatId) => [...super.inChat(chatId).map(_look)];

  @override
  Iterable<R> get values => super.values.map(_look);
}
