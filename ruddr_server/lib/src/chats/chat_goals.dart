import 'dart:async';
import 'dart:convert';

import '../transcripts/chat_tail.dart' show TailEvent, TailWrote;
import '../transcripts/goal_book.dart';

/// Each chat's goal and its loop as they stand (S531; goals.md, It stands
/// on the box's head), as its model carries them: read from what its agent
/// writes, its transcripts' lines ([read]), and read again each time its
/// transcript's tail reads on ([follow]), a read at a time for each chat,
/// one asked meanwhile read once it's done. Each change is told on
/// [moved].
final class ChatGoals {
  ChatGoals({required this.read, void Function(String message)? log})
    : _log = log ?? ((_) {});

  /// Chat [chatId]'s goal and loop as its transcripts tell them
  /// (TranscriptService.goals).
  final Future<GoalStand> Function(int chatId) read;

  final void Function(String message) _log;

  final _stands = <int, GoalStand>{};
  final _reads = <int, Future<void>>{};
  final _again = <int>{};
  final _moved = StreamController<int>.broadcast(sync: true);
  StreamSubscription<({int chatId, TailEvent event})>? _following;
  var _closed = false;

  /// The chats whose goal or loop changed, by their ids, each as its read
  /// tells it: [standOf] gives it from then on.
  Stream<int> get moved => _moved.stream;

  /// Chat [chatId]'s goal and loop as its last read left them; null before
  /// its first.
  GoalStand? standOf(int chatId) => _stands[chatId];

  /// Reads chat [chatId]'s goal and loop again, at each line its tail
  /// reads, as [events] tell them.
  void follow(Stream<({int chatId, TailEvent event})> events) {
    _following ??= events.listen((told) {
      if (told.event is TailWrote) unawaited(readNow(told.chatId));
    });
  }

  /// Reads chat [chatId]'s goal and loop now, done once the read is, or
  /// once the one under way and one more after it are: what its lines tell
  /// since its last.
  Future<void> readNow(int chatId) {
    if (_reads[chatId] case final reading?) {
      _again.add(chatId);
      return reading;
    }
    final reading = () async {
      try {
        do {
          _again.remove(chatId);
          _take(chatId, await read(chatId));
        } while (_again.contains(chatId) && !_closed);
      } on Object catch (error) {
        _log('could not read chat $chatId\'s goal: $error');
      } finally {
        _reads.remove(chatId)?.ignore();
      }
    }();
    _reads[chatId] = reading;
    return reading;
  }

  void _take(int chatId, GoalStand stand) {
    if (_closed) return;
    final before = _stands[chatId];
    _stands[chatId] = stand;
    if (_same(before, stand)) return;
    _moved.add(chatId);
  }

  static bool _same(GoalStand? a, GoalStand b) =>
      jsonEncode(a?.goal?.toJson()) == jsonEncode(b.goal?.toJson()) &&
      jsonEncode(a?.loop?.toJson()) == jsonEncode(b.loop?.toJson());

  Future<void> close() async {
    _closed = true;
    await _following?.cancel();
    await Future.wait([..._reads.values]);
    await _moved.close();
  }
}
