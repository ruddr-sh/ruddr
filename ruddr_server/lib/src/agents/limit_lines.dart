import '../generated/protocol.dart';

/// A chat's switch [lines] ([ChatSwitch]), oldest first, as its thread draws
/// them: each usage limit once while the wait for its reset stands (L689;
/// subscriptions.md, The switch, at the limit). A message that comes to an
/// agent its limit holds starts a turn, which the same window of the same
/// subscription refuses again: that refusal's line, and its question's
/// answer, are left out, as the first limit's line and its wait's say it
/// already.
///
/// A refusal is a limit of its own once that reset is past, by another window
/// or on another subscription, after a switch, and when its agent went on
/// since: a wait of its own follows it then, the same as the one before it,
/// which a hold that stands never writes twice.
List<ChatSwitch> limitsOnce(List<ChatSwitch> lines) {
  final drawn = <ChatSwitch>[];
  // The limit whose wait stands, and that wait.
  ChatSwitch? limit;
  ChatSwitch? wait;
  var again = false;
  for (final (index, line) in lines.indexed) {
    if (line.ranOut) {
      again =
          limit != null &&
          _sameWindow(limit, line) &&
          _waits(limit, wait, at: line.at) &&
          !_holdsAnew(lines.skip(index + 1), wait);
      if (again) continue;
      limit = line;
      wait = null;
    } else if (line.answer != null) {
      if (again) continue;
    } else if (line.waitsFor != null) {
      wait = line;
    } else if (_switched(line)) {
      limit = wait = null;
      again = false;
    }
    drawn.add(line);
  }
  return drawn;
}

/// Whether [limit]'s reset is still to come [at] then: its own, else the
/// time its [wait] goes on at, for one that named none.
bool _waits(ChatSwitch limit, ChatSwitch? wait, {required DateTime at}) =>
    (limit.resetsAt ?? wait?.goesOnAt)?.isAfter(at) ?? false;

bool _sameWindow(ChatSwitch a, ChatSwitch b) =>
    a.subscription == b.subscription &&
    a.window == b.window &&
    a.model == b.model;

/// Whether the lines [after] a refusal, up to the next one, hold a wait the
/// same as [wait], which stood before it.
bool _holdsAnew(Iterable<ChatSwitch> after, ChatSwitch? wait) {
  final own = after
      .takeWhile((line) => !line.ranOut && !_switched(line))
      .where((line) => line.waitsFor != null)
      .firstOrNull;
  return own != null &&
      own.waitsFor == wait?.waitsFor &&
      _sameWindow(own, wait!);
}

/// Whether [line] is a switch's, its chat's process back on another
/// subscription.
bool _switched(ChatSwitch line) =>
    !line.ranOut &&
    line.answer == null &&
    line.waitsFor == null &&
    line.pinned == null &&
    line.picked == null &&
    line.removed == null;
