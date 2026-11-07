import 'dart:async';
import 'dart:math' as math;

import '../model/chat.dart';
import '../model/thread.dart';
import 'backend.dart';

/// A backend held in memory, whose chats are whatever was last set and whose
/// threads hold whatever was written to them.
class FakeBackend implements Backend {
  FakeBackend({
    List<Chat> chats = const [],
    Map<ChatId, List<ThreadItem>> threads = const {},
    this.pageSize = 50,
  }) : _chats = List.unmodifiable(chats),
       _threads = {
         for (final MapEntry(:key, :value) in threads.entries) key: [...value],
       };

  /// A copy of what was set, as the server sends a list of its own each time:
  /// the caller's list can change later without changing this one.
  List<Chat> _chats;
  final _changes = StreamController<List<Chat>>.broadcast();

  /// Each chat's thread, the oldest item first.
  final Map<ChatId, List<ThreadItem>> _threads;
  final _writes = StreamController<(ChatId, List<ThreadItem>)>.broadcast();

  /// How many items a page holds.
  final int pageSize;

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

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    final items = _threads[chat] ?? const [];
    final end = before == null ? items.length : int.parse(before);
    final start = math.max(0, end - pageSize);
    return ThreadPage(
      items: List.unmodifiable(items.sublist(start, end)),
      before: start == 0 ? null : '$start',
    );
  }

  @override
  Stream<List<ThreadItem>> watchThread(ChatId chat) => _writes.stream
      .where((write) => write.$1 == chat)
      .map((write) => write.$2);

  /// Writes [items] to [chat]'s thread, as its agent's transcript grows: each
  /// replaces the item with its id, or follows the rest.
  void write(ChatId chat, List<ThreadItem> items) {
    final thread = _threads.putIfAbsent(chat, () => []);
    for (final item in items) {
      final at = thread.indexWhere((old) => old.id == item.id);
      if (at < 0) {
        thread.add(item);
      } else {
        thread[at] = item;
      }
    }
    _writes.add((chat, List.unmodifiable(items)));
  }
}
