import 'dart:async';

import '../agents/agent_machine.dart' as m;
import '../agents/agent_moves.dart' show AgentMovedEvent;
import '../agents/agent_service.dart' show AgentService;
import '../decisions/owed_lines.dart';
import '../server_clock.dart';
import 'compactions.dart' show notSeenIn;

/// A member's compaction its coordinator asked (`ruddr agent compact`) that
/// wasn't seen within its limit, told to that coordinator (S483): one line,
/// `review's compaction wasn't seen in 10 minutes`, owed as your notes are
/// ([OwedLines]). One that was seen tells nothing: the verb's own line and
/// its context say so. Kept in memory: a server that restarts before its
/// coordinator took it owes it no more.
final class NotSeenLines implements OwedLines {
  NotSeenLines(this.agents, {DateTime Function()? now})
    : _now = now ?? serverNow;

  /// The agents, whose records' moves end the compactions, and whose chats
  /// name the members and their coordinators.
  final AgentService agents;
  final DateTime Function() _now;

  /// The lines owed, by their ids, each with the coordinator's chat it's
  /// owed to.
  final _lines = <int, ({int chatId, OwedLine line})>{};
  var _next = 0;

  final _owed = StreamController<int>.broadcast(sync: true);
  StreamSubscription<AgentMovedEvent>? _moves;

  @override
  Stream<int> get owed => _owed.stream;

  /// Follows the agents' moves, once the server's state is whole
  /// ([AgentService.followWhole]).
  void follow() {
    _moves ??= agents.followWhole(agents.moved, _moved);
  }

  Future<void> close() async {
    await _moves?.cancel();
    await _owed.close();
  }

  void _moved(AgentMovedEvent event) {
    final member = agents.chat(event.chatId);
    final coordinator = member?.coordinatorChatId;
    if (member == null || coordinator == null) return;
    for (final it in notSeenIn(event)) {
      if (!it.asks.any((ask) => ask.cause == m.CompactionFor.member)) {
        continue;
      }
      final id = _next++;
      _lines[id] = (
        chatId: coordinator,
        line: (
          id: id,
          at: _now().toUtc(),
          line:
              '${member.memberName}\'s compaction wasn\'t seen in '
              '${_words(agents.compactionLimit)}',
        ),
      );
      if (!_owed.isClosed) _owed.add(coordinator);
    }
  }

  /// [limit] in words: its minutes, as `10 minutes`, or its seconds, as
  /// `30 s`, for one shorter than a minute.
  static String _words(Duration limit) => limit.inMinutes > 0
      ? '${limit.inMinutes} minute${limit.inMinutes == 1 ? '' : 's'}'
      : '${limit.inSeconds} s';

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
