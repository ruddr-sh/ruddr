import 'dart:async';
import 'dart:convert';

import '../generated/protocol.dart' show ChatGoal, ChatGoalState;
import '../reads_aside.dart' show ReadsOver;
import '../tells_in_order.dart';
import '../transcripts/chat_tail.dart' show TailEvent, TailWrote;
import '../transcripts/goal_book.dart';
import 'met_goals.dart';

/// Each chat's goal and its loop as they stand (S531; goals.md, It stands
/// on the box's head), as its model carries them: read from what its agent
/// writes, its transcripts' lines ([read]), and read again each time its
/// transcript's tail reads on ([follow]), a read at a time for each chat,
/// one asked meanwhile read once it's done. Each change is told on
/// [moved].
///
/// A goal its agent's own store tells changes there with no line to say so
/// (S534), as Codex's at its budget: while one goes on, it's read again as that
/// store changes it ([heldAt], one look at them all each [every]).
final class ChatGoals {
  ChatGoals({
    required this.read,
    this.heldAt,
    this.met,
    this.every = const Duration(seconds: 2),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// Chat [chatId]'s goal and loop as its transcripts tell them
  /// (TranscriptService.goals).
  final Future<GoalStand> Function(int chatId) read;

  /// When each of [chatIds]' goals last changed in its agent's own store, by
  /// its chat (AgentService.goalsHeldAt); none for one that stands there no
  /// more.
  final Future<Map<int, DateTime>> Function(Iterable<int> chatIds)? heldAt;

  /// Takes each goal met that no line of its chat's says so of; none without
  /// it.
  final MetGoals? met;

  /// How often the goals that go on in their agents' own stores are looked at.
  final Duration every;

  /// The chats whose goal goes on in their agent's own store, each with when
  /// that store last changed it, as read.
  final _goesOn = <int, DateTime>{};
  Timer? _looks;

  /// Whether a look at them is under way ([_lookAgain]).
  var _looking = false;

  final void Function(String message) _log;

  final _stands = <int, GoalStand>{};
  final _reads = <int, Future<void>>{};
  final _again = <int>{};
  final _moved = TellsInOrder<int>();
  StreamSubscription<({int chatId, TailEvent event})>? _following;
  var _closed = false;

  /// The chats whose goal or loop changed, by their ids, each as its read
  /// tells it: [standOf] gives it from then on.
  Stream<int> get moved => _moved.stream;

  /// Chat [chatId]'s goal and loop as its last read left them; null before
  /// its first.
  GoalStand? standOf(int chatId) => _stands[chatId];

  /// Whether a read of chat [chatId]'s goal and loop is under way: what
  /// [standOf] gives may be older than its lines.
  bool reading(int chatId) => _reads.containsKey(chatId);

  /// Reads chat [chatId]'s goal and loop again, at each line its tail
  /// reads, as [events] tell them; and once as its tail first tells anything,
  /// as a turn under way since before this server started (S787).
  void follow(Stream<({int chatId, TailEvent event})> events) {
    _following ??= events.listen((told) {
      if (told.event is TailWrote || standOf(told.chatId) == null) {
        unawaited(readNow(told.chatId));
      }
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
          final stand = await read(chatId);
          _take(chatId, stand);
          if (stand.met case final unsaid? when !_closed) {
            await met?.take(chatId, unsaid);
          }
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
    _look(chatId, stand);
    if (_same(before, stand)) return;
    _moved.add(chatId);
  }

  /// Has chat [chatId]'s goal looked at in its agent's own store from here on
  /// while it goes on there, as [stand] has it.
  void _look(int chatId, GoalStand stand) {
    if (stand case (
      goal: ChatGoal(state: ChatGoalState.working),
      heldAt: final at?,
      loop: _,
      met: _,
    ) when heldAt != null) {
      _goesOn[chatId] = at;
      _looks ??= Timer.periodic(every, (_) => unawaited(_lookAgain()));
    } else if (_goesOn.remove(chatId) != null && _goesOn.isEmpty) {
      _looks?.cancel();
      _looks = null;
    }
  }

  /// Reads again each goal its agent's own store changed since it was read, as
  /// one look at them all tells: none while the one before is under way, nor
  /// of one read again meanwhile.
  Future<void> _lookAgain() async {
    if (_looking) return;
    _looking = true;
    try {
      final looked = {..._goesOn};
      final held = await heldAt!(looked.keys);
      if (_closed) return;
      for (final MapEntry(key: chatId, value: at) in looked.entries) {
        if (_goesOn[chatId] == at && held[chatId] != at) {
          unawaited(readNow(chatId));
        }
      }
    } on ReadsOver {
      // The server stops.
    } on Object catch (error) {
      _log('could not look at the goals that go on: $error');
    } finally {
      _looking = false;
    }
  }

  static bool _same(GoalStand? a, GoalStand b) =>
      jsonEncode(a?.goal?.toJson()) == jsonEncode(b.goal?.toJson()) &&
      jsonEncode(a?.loop?.toJson()) == jsonEncode(b.loop?.toJson());

  Future<void> close() async {
    _closed = true;
    _looks?.cancel();
    await _following?.cancel();
    await Future.wait([..._reads.values]);
    await _moved.close();
  }
}
