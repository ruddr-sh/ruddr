import 'dart:async';

import '../decisions/owed_lines.dart';
import '../server_clock.dart';
import '../tells_in_order.dart';

/// A member of a team New team started that couldn't start, as hc refused
/// its launch, told to its coordinator (L698): one line each, `reviewer
/// didn't start: hc couldn't start a terminal · ruddr agent start reviewer`,
/// which one, why, and how it starts it, owed as your notes are
/// ([OwedLines]). Its chat went with its launch, so nothing else of it can
/// say so. Kept in memory: a server that restarts before its coordinator took
/// it owes it no more.
final class NotStartedLines implements OwedLines {
  NotStartedLines({DateTime Function()? now}) : _now = now ?? serverNow;

  final DateTime Function() _now;

  /// The lines owed, by their ids, each with the coordinator's chat it's
  /// owed to.
  final _lines = <int, ({int chatId, OwedLine line})>{};
  var _next = 0;

  /// What makes a refusal's words more than a line.
  static final _breaks = RegExp(r'\s+');

  final _owed = TellsInOrder<int>();

  @override
  Stream<int> get owed => _owed.stream;

  /// Owes coordinator [chatId]'s agent that its member [name], in [role],
  /// didn't start, and [why].
  void tell(
    int chatId, {
    required String name,
    required String role,
    required String why,
  }) {
    final id = _next++;
    final start = [
      'ruddr agent start $role',
      if (name != role) '--name $name',
    ].join(' ');
    _lines[id] = (
      chatId: chatId,
      line: (
        id: id,
        at: _now().toUtc(),
        line:
            '$name didn\'t start: ${why.trim().replaceAll(_breaks, ' ')} · $start',
      ),
    );
    _owed.add(chatId);
  }

  @override
  bool owes(int chatId) => _lines.values.any((it) => it.chatId == chatId);

  @override
  List<OwedLine> owedTo(int chatId) => [
    for (final it in _lines.values)
      if (it.chatId == chatId) it.line,
  ];

  @override
  Future<void> given(Iterable<int> ids) async {
    ids.forEach(_lines.remove);
  }
}
