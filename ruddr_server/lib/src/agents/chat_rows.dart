import 'dart:async';
import 'dart:collection';

import '../generated/protocol.dart';

/// The chats' rows by id, as [AgentService] keeps them, which tell each
/// chat whose row was written ([written]): every write goes through it, so
/// none is missed, as a box's lists, asked again as the chat starts a new
/// session or takes another role, follow it (S230; shortcuts.md, Ruddr asks
/// for a folder's list; A376).
///
/// They keep each team's members beside them (S711), by its coordinator's
/// chat and by their names in it, as a write moves them: a member is looked
/// for by its name at each move of its row, among its team's of that name
/// alone, however many chats there are.
final class ChatRows extends MapBase<int, Chat> {
  final _rows = <int, Chat>{};

  /// Each chat's place among the rows, in the order they came.
  final _places = <int, int>{};
  var _next = 0;

  /// Each team's members, by its coordinator's chat; and those of a name in
  /// it. Each by its place, in the rows' order.
  final _byTeam = <int, SplayTreeMap<int, int>>{};
  final _byName = <(int, String?), SplayTreeMap<int, int>>{};
  final _written = StreamController<int>.broadcast();

  /// Each chat whose row was written, by its id, told after the write; one
  /// written for the first time too.
  Stream<int> get written => _written.stream;

  /// The members of the team chat [coordinatorChatId] coordinates, in the
  /// rows' order.
  List<Chat> membersOf(int coordinatorChatId) => _of(
    _byTeam[coordinatorChatId],
  );

  /// Those of [membersOf] named [name].
  List<Chat> membersNamed(int coordinatorChatId, String name) => _of(
    _byName[(coordinatorChatId, name)],
  );

  List<Chat> _of(SplayTreeMap<int, int>? ids) => [
    for (final id in ids?.values ?? const <int>[]) _rows[id]!,
  ];

  /// Keeps chat [id] in its team, [before] as its row was, null for a new
  /// one, and [now] as it is, null for one removed.
  void _placed(int id, Chat? before, Chat? now) {
    if (before != null &&
        now != null &&
        before.coordinatorChatId == now.coordinatorChatId &&
        before.memberName == now.memberName) {
      return;
    }
    final place = _places[id] ??= _next++;
    if (before?.coordinatorChatId case final team?) {
      _left(_byTeam, team, place);
      _left(_byName, (team, before!.memberName), place);
    }
    if (now?.coordinatorChatId case final team?) {
      (_byTeam[team] ??= SplayTreeMap())[place] = id;
      (_byName[(team, now!.memberName)] ??= SplayTreeMap())[place] = id;
    }
    if (now == null) _places.remove(id);
  }

  static void _left<K>(Map<K, SplayTreeMap<int, int>> ids, K key, int place) {
    final left = ids[key]?..remove(place);
    if (left != null && left.isEmpty) ids.remove(key);
  }

  @override
  Chat? operator [](Object? key) => _rows[key];

  @override
  void operator []=(int key, Chat value) {
    final before = _rows[key];
    _rows[key] = value;
    _placed(key, before, value);
    if (!_written.isClosed) _written.add(key);
  }

  @override
  Chat? remove(Object? key) {
    final before = _rows.remove(key);
    if (before != null) _placed(key! as int, before, null);
    return before;
  }

  @override
  void clear() {
    _rows.clear();
    _places.clear();
    _byTeam.clear();
    _byName.clear();
  }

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
