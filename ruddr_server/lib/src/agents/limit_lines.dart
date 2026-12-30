import '../generated/protocol.dart';

// What a chat's switch lines ([ChatSwitch]), as the server keeps them, oldest
// first, say of its usage limits (S855; subscriptions.md, The switch, at the
// limit). A limit an agent meets is one, from its first refusal to its reset,
// a switch or your word, and [ChatSwitch.limitId] names it on each of its
// refusals. What its chat draws of it is read here alone, as it comes and as
// the chat is opened again.

/// A chat's switch [lines] as its thread draws them: each usage limit once
/// (L689). What came to an agent its limit held started a turn that the same
/// limit refused again: that refusal, and its question's answer, are left
/// out, as the first one's line and its wait's say it already. Of some of the
/// lines alone, as those of a thread's turns, the first refusal among them.
List<ChatSwitch> limitsOnce(Iterable<ChatSwitch> lines) {
  final drawn = <ChatSwitch>[];
  final limits = <int?>{};
  var again = false;
  for (final line in lines) {
    if (line.ranOut) {
      again = !limits.add(line.limitId);
      if (again) continue;
    } else if (line.answer != null && again) {
      continue;
    }
    drawn.add(line);
  }
  return drawn;
}

/// The usage limit of a chat's switch [lines] that a refusal at [at], by
/// [window] of [subscription], [model]'s own week for a window of `model`, is
/// of again, by its latest refusal: the latest by that window since [since],
/// when what holds its chat began, since the last switch, and since the last
/// that refused what you asked ([ChatSwitch.answersYou]). Two windows out at
/// once are two limits, whichever refuses next. One that named no window is
/// any's.
///
/// Null for a limit of its own: with none such, or once the reset it named
/// has passed, and the time the wait that stands goes on at. One that named
/// no reset holds until its agent goes on, however often Ruddr tries it
/// meanwhile.
ChatSwitch? sameLimit(
  List<ChatSwitch> lines, {
  required DateTime at,
  required DateTime? since,
  required String subscription,
  required UsageWindowKind? window,
  required String? model,
}) {
  bool named(ChatSwitch refusal) =>
      window == null ||
      refusal.window == null ||
      (refusal.window == window && refusal.model == model);
  final held = _standing(lines)
      .where((line) => since == null || !line.at.isBefore(since))
      .where((line) => line.subscription == subscription && named(line))
      .firstOrNull;
  if (held == null) return null;
  final reset = held.resetsAt;
  // A reset that isn't after the limit is an earlier one's, so none it named.
  if (reset == null || !reset.isAfter(held.at) || reset.isAfter(at)) {
    return held;
  }
  // Its window outlasts it, as its wait has read since.
  final wait = standingWait(lines);
  return wait != null &&
          wait.waitsFor == LimitWait.itsReset &&
          wait.window == held.window &&
          (wait.goesOnAt?.isAfter(at) ?? false)
      ? held
      : null;
}

/// The refusals of a chat's switch [lines] whose limits may stand still, the
/// latest first: those since its agent's last switch, back to the last that
/// refused what you asked, that one included.
Iterable<ChatSwitch> _standing(List<ChatSwitch> lines) sync* {
  for (final line in lines.reversed) {
    if (_switched(line)) return;
    if (!line.ranOut) continue;
    yield line;
    if (line.answersYou ?? false) return;
  }
}

/// The wait that stands for the usage limit a chat's switch [lines] tell
/// last: the latest since that limit's first refusal, another limit's met
/// meanwhile too, as the two are waited for together. Null for none, or once
/// its agent switched.
ChatSwitch? standingWait(List<ChatSwitch> lines) {
  final limitId = lines.where((line) => line.ranOut).lastOrNull?.limitId;
  for (final line in lines.reversed) {
    if (line.waitsFor != null) return line;
    if (_switched(line) || (line.ranOut && line.id == limitId)) return null;
  }
  return null;
}

/// Whether a chat's switch [lines] stand for its agent's own error of a usage
/// limit, the transcript's line [id] of [at]: the refusal it tells is one
/// they keep, drawn or not; or it came while a limit they keep held the chat,
/// as one met while the server was away, before that limit's reset, else the
/// time its wait goes on at, with no switch between.
bool limitsStandFor(
  List<ChatSwitch> lines, {
  required String id,
  required DateTime at,
}) {
  if (lines.any(
    (line) => line.ranOut && (line.line == id || line.at.isAtSameMomentAs(at)),
  )) {
    return true;
  }
  final before = [
    for (final line in lines)
      if (!line.at.isAfter(at)) line,
  ];
  final held = _standing(before);
  return held.any((line) => line.resetsAt?.isAfter(at) ?? false) ||
      held.isNotEmpty && (standingWait(before)?.goesOnAt?.isAfter(at) ?? false);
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

/// A chat's switch [lines] with the limit each refusal is of, where one kept
/// before S855 names none: read from the lines around it, as L689 read them. A
/// refusal was the limit's before it while that one's reset was ahead, by the
/// same window, with no switch between. Its agent went on between the two
/// where a wait of its own follows it, the same as the one before it, which a
/// hold that stands never wrote twice.
List<ChatSwitch> limitsNamed(List<ChatSwitch> lines) {
  final named = <ChatSwitch>[];
  ChatSwitch? limit;
  ChatSwitch? wait;
  for (final (index, line) in lines.indexed) {
    var each = line;
    if (line.ranOut) {
      if (line.limitId == null) {
        final again =
            limit != null &&
            _sameWindow(limit, line) &&
            ((limit.resetsAt ?? wait?.goesOnAt)?.isAfter(line.at) ?? false) &&
            !_holdsAnew(lines.skip(index + 1), wait);
        each = line.copyWith(limitId: again ? limit.limitId : line.id);
      }
      if (each.limitId != limit?.limitId) {
        limit = each;
        wait = null;
      }
    } else if (_switched(line)) {
      limit = wait = null;
    } else if (line.waitsFor != null) {
      wait = line;
    }
    named.add(each);
  }
  return named;
}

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
