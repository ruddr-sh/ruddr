import 'dart:collection';

import '../generated/protocol.dart';

/// The fleet's agents by their terminals, as [AgentService] shows them,
/// each chat's kept beside them (S789), as [ChatRows] keeps a team's: a
/// chat's agent is asked for at every line any agent writes, and is looked
/// for among its chat's alone, however many run.
final class FleetViews extends MapBase<String, AgentView> {
  final _views = <String, AgentView>{};

  /// Each terminal's place among them, in the order they came.
  final _places = <String, int>{};
  var _next = 0;

  /// Each chat's terminals, by their places.
  final _byChat = <int, SplayTreeMap<int, String>>{};

  /// Those of chat [chatId], in the order they came.
  Iterable<AgentView> ofChat(int chatId) =>
      _byChat[chatId]?.values.map((address) => _views[address]!) ?? const [];

  @override
  Iterable<String> get keys => _views.keys;

  @override
  Iterable<AgentView> get values => _views.values;

  @override
  bool containsKey(Object? key) => _views.containsKey(key);

  @override
  int get length => _views.length;

  @override
  AgentView? operator [](Object? key) => _views[key];

  @override
  void operator []=(String key, AgentView value) {
    final place = _places[key] ??= _next++;
    final before = _views[key];
    _views[key] = value;
    if (before?.chatId == value.chatId) return;
    if (before != null) _left(before.chatId, place);
    (_byChat[value.chatId] ??= SplayTreeMap())[place] = key;
  }

  @override
  AgentView? remove(Object? key) {
    final before = _views.remove(key);
    if (before != null) _left(before.chatId, _places.remove(key)!);
    return before;
  }

  @override
  void clear() {
    _views.clear();
    _places.clear();
    _byChat.clear();
  }

  void _left(int chatId, int place) {
    final left = _byChat[chatId]!..remove(place);
    if (left.isEmpty) _byChat.remove(chatId);
  }
}
