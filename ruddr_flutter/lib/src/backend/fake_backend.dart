import 'dart:async';

import '../model/chat.dart';
import 'backend.dart';

/// A backend held in memory, whose chats are whatever was last set.
class FakeBackend implements Backend {
  FakeBackend({List<Chat> chats = const []})
    : _chats = List.unmodifiable(chats);

  /// A copy of what was set, as the server sends a list of its own each time:
  /// the caller's list can change later without changing this one.
  List<Chat> _chats;
  final _changes = StreamController<List<Chat>>.broadcast();

  @override
  Stream<List<Chat>> watchChats() {
    return Stream.multi((listener) {
      listener.add(_chats);
      final changes = _changes.stream.listen(listener.add);
      listener.onCancel = changes.cancel;
    });
  }

  /// Replaces the chats, as the server reports a change.
  set chats(List<Chat> chats) {
    _chats = List.unmodifiable(chats);
    _changes.add(_chats);
  }
}
