import 'dart:async';
import 'dart:collection';

import '../generated/protocol.dart';

/// The chats' rows by id, as [AgentService] keeps them, which tell each
/// chat whose row was written ([written]): every write goes through it, so
/// none is missed, as a box's lists, asked again as the chat starts a new
/// session or takes another role, follow it (S230; shortcuts.md, Ruddr asks
/// for a folder's list; A376).
final class ChatRows extends MapBase<int, Chat> {
  final _rows = <int, Chat>{};
  final _written = StreamController<int>.broadcast();

  /// Each chat whose row was written, by its id, told after the write; one
  /// written for the first time too.
  Stream<int> get written => _written.stream;

  @override
  Chat? operator [](Object? key) => _rows[key];

  @override
  void operator []=(int key, Chat value) {
    _rows[key] = value;
    if (!_written.isClosed) _written.add(key);
  }

  @override
  Chat? remove(Object? key) => _rows.remove(key);

  @override
  void clear() => _rows.clear();

  @override
  Iterable<int> get keys => _rows.keys;

  @override
  Iterable<Chat> get values => _rows.values;

  @override
  bool containsKey(Object? key) => _rows.containsKey(key);

  @override
  int get length => _rows.length;

  /// Tells no more writes, as the server stops.
  Future<void> close() => _written.close();
}
