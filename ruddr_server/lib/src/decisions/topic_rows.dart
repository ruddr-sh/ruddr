import 'dart:collection';

import '../ids_by.dart';

/// Rows of the decisions, or of the pages, by their ids, and beside each
/// other by its project, by the topic it's on and by the chat it's in: a
/// page's questions, a topic's page and what a project or a chat holds are
/// found among their own, however many decisions and pages there have been.
///
/// Every write of a row goes through here, so none can come apart from
/// the rows ([IdsBy]).
class TopicRows<R> extends MapBase<int, R> {
  TopicRows({required this._topicOf, required this._chatOf});

  /// The project a row is in, and its topic.
  final (int, String) Function(R row) _topicOf;

  /// The chat a row is in; null for one in none, as a review no chat holds.
  final int? Function(R row) _chatOf;

  final _rows = <int, R>{};
  final _byProject = IdsBy<int>();
  final _byTopic = IdsBy<(int, String)>();
  final _byChat = IdsBy<int>();

  /// The rows of project [projectId], in the order they were opened.
  List<R> inProject(int projectId) => [
    for (final id in _byProject.of(projectId)) _rows[id] as R,
  ];

  /// The rows of project [projectId] on [topic], in the order they were
  /// opened.
  List<R> on(int projectId, String topic) => [
    for (final id in _byTopic.of((projectId, topic))) _rows[id] as R,
  ];

  /// The rows in chat [chatId], in the order they were opened.
  List<R> inChat(int chatId) => [
    for (final id in _byChat.of(chatId)) _rows[id] as R,
  ];

  void _moved(int id, R? before, R? now) {
    _byProject.moved(
      id,
      before == null ? const {} : {_topicOf(before).$1},
      now == null ? const {} : {_topicOf(now).$1},
    );
    _byTopic.moved(
      id,
      before == null ? const {} : {_topicOf(before)},
      now == null ? const {} : {_topicOf(now)},
    );
    _byChat.moved(
      id,
      before == null ? const {} : {?_chatOf(before)},
      now == null ? const {} : {?_chatOf(now)},
    );
  }

  @override
  R? operator [](Object? key) => _rows[key];

  @override
  void operator []=(int key, R value) {
    final before = _rows[key];
    _rows[key] = value;
    _moved(key, before, value);
  }

  @override
  R? remove(Object? key) {
    final before = _rows.remove(key);
    if (before != null) _moved(key! as int, before, null);
    return before;
  }

  @override
  void clear() {
    _rows.clear();
    _byProject.clear();
    _byTopic.clear();
    _byChat.clear();
  }

  @override
  Iterable<int> get keys => _rows.keys;

  @override
  Iterable<R> get values => _rows.values;

  @override
  bool containsKey(Object? key) => _rows.containsKey(key);

  @override
  int get length => _rows.length;
}
