import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/chat_map.dart';

/// Each open chat's map (S119; scroll.md, *It measures the whole chat*), as
/// the server keeps it: read as its thread opens, and again as its stream
/// starts anew, and changed as the stream tells what the chat gained. Null
/// until it comes, while it holds nothing, as a new chat's, and for a chat
/// the server has no map of, as from a server before S119: its thread's
/// scrollbar then measures what's read alone.
final chatMapProvider = NotifierProvider.autoDispose
    .family<ChatMapNotifier, ChatMap?, ChatId>(ChatMapNotifier.new);

class ChatMapNotifier extends Notifier<ChatMap?> {
  ChatMapNotifier(this.chat);

  final ChatId chat;

  /// The map as it stands, an empty one included, once a read of it came.
  ChatMap? _map;

  /// How many reads of the map have gone out: a later one drops an earlier
  /// one's answer.
  var _reads = 0;

  /// What the stream told while the newest read waited for its answer,
  /// in order: kept on top of that answer, which may be older than they
  /// are.
  final _heardWhileRead = <ChatMapChange>[];

  /// Whether a read waits for its answer.
  var _reading = false;

  @override
  ChatMap? build() {
    _read();
    return null;
  }

  /// Reads the chat's map again, as after its stream started anew: what
  /// the new stream tells meanwhile is kept on top of its answer.
  void readAgain() => _read();

  /// [change], what the chat's stream says changed in its map: kept on the
  /// map as it stands, and on the answer of a read that waits.
  void heard(ChatMapChange change) {
    if (_reading) _heardWhileRead.add(change);
    if (_map case final map?) _set(map.changedFrom(change.first, change.map));
  }

  void _set(ChatMap map) {
    _map = map;
    state = map.stretches.isEmpty ? null : map;
  }

  Future<void> _read() async {
    final read = ++_reads;
    _reading = true;
    _heardWhileRead.clear();
    try {
      final map = await ref.read(backendProvider).chatMap(chat);
      if (!ref.mounted || read != _reads) return;
      _set(
        _heardWhileRead.fold(
          map,
          (map, change) => map.changedFrom(change.first, change.map),
        ),
      );
    } catch (_) {
      // A server with no map for it, or none at all: the thread's
      // scrollbar measures what's read, as before S119, or the map as it
      // stood.
    } finally {
      if (ref.mounted && read == _reads) {
        _reading = false;
        _heardWhileRead.clear();
      }
    }
  }
}
