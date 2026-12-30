import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import 'chat_world.dart';

/// A chat's thread as an app that has it open holds it: the newest page as it
/// opened, then what the chat's stream brings and takes away, by each line's
/// id: the page's in its order, each as the stream last brought it, and none it
/// took away meanwhile, then those the page doesn't hold. As the stream ends,
/// its agent gone and another live, it's watched again and the newest page read
/// again, as the app does; as its server stops, it holds what it held. Let go
/// after the test or group that opened it.
final class WatchedThread {
  WatchedThread._(this._chats, this._chatId);

  /// Opens chat [chatId] of [chats], once its stream is under way.
  static Future<WatchedThread> open(ChatWorld chats, int chatId) async {
    final thread = WatchedThread._(chats, chatId);
    addTearDown(() {
      thread._left = true;
      return thread._watching?.cancel();
    });
    await thread._watch();
    return thread;
  }

  final ChatWorld _chats;
  final int _chatId;
  StreamSubscription<ChatEvent>? _watching;
  var _left = false;

  /// What it holds, by each line's id: the watch before it, until this one
  /// read its newest page.
  var _items = <String, ChatItem>{};

  Future<void> _watch() async {
    final items = <String, ChatItem>{};
    final gone = <String>{};
    final agent = _live;
    var under = false;
    var ended = false;
    _watching = _chats.streams
        .watch(_chatId)
        .listen(
          (event) {
            if (event.kind == ChatEventKind.resync) under = true;
            for (final id in event.removedIds ?? const <String>[]) {
              items.remove(id);
              gone.add(id);
            }
            for (final item in event.items ?? const <ChatItem>[]) {
              items[item.id] = item;
              gone.remove(item.id);
            }
          },
          onDone: () {
            ended = true;
            if (_left || _live == null || _live == agent) return;
            unawaited(_watch());
          },
        );
    await until(() => under || ended || _left, what: 'the chat\'s stream');
    if (!under || _left) return;
    final page = (await _chats.transcripts.page(_chatId)).items;
    final came = {...items};
    items
      ..clear()
      ..addAll({
        for (final item in page)
          if (!gone.contains(item.id)) item.id: came[item.id] ?? item,
      })
      ..addAll(came);
    _items = items;
  }

  /// The chat's agent that runs now, by its id, as what ends its stream reads
  /// it; null for none.
  String? get _live => _chats.agents.agents.values
      .where((agent) => agent.chatId == _chatId && agent.live)
      .firstOrNull
      ?.id;

  /// What it draws of the chat now, oldest first.
  List<ChatItem> get lines {
    final placed = _items.values.where((item) => item.threadId == null);
    return [
      for (final (_, item)
          in placed.indexed.toList()..sort((a, b) {
            final at = a.$2.at.compareTo(b.$2.at);
            return at != 0 ? at : a.$1.compareTo(b.$1);
          }))
        item,
    ];
  }
}
