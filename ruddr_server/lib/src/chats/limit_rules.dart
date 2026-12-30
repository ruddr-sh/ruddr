import 'package:ruddr_client/resume_minute.dart';

import '../generated/protocol.dart';
import '../machine/subscription_room.dart';

/// What a chat a usage limit holds does (S219; subscriptions.md, The
/// switch, at the limit; the limits page's `#rules`), as [decideLimit]
/// decides it.
sealed class LimitHold {
  const LimitHold();
}

/// It goes on where it runs: the window that ran out there has room again.
final class GoesOnHere extends LimitHold {
  const GoesOnHere();

  @override
  bool operator ==(Object other) => other is GoesOnHere;

  @override
  int get hashCode => 0;

  @override
  String toString() => 'GoesOnHere()';
}

/// It waits where it runs until [until], when known, for [window] to
/// reset there: the window that holds it out that long, which may be
/// another than the one its limit named (S221); null for none known.
final class WaitsForItsReset extends LimitHold {
  const WaitsForItsReset(this.until, [this.window]);

  final DateTime? until;
  final UsageWindowKind? window;

  @override
  bool operator ==(Object other) =>
      other is WaitsForItsReset &&
      other.until == until &&
      other.window == window;

  @override
  int get hashCode => Object.hash(until, window);

  @override
  String toString() => 'WaitsForItsReset($until, $window)';
}

/// It moves to [to] now.
final class MovesNow extends LimitHold {
  const MovesNow(this.to);

  final Room to;

  @override
  bool operator ==(Object other) => other is MovesNow && other.to.id == to.id;

  @override
  int get hashCode => to.id.hashCode;

  @override
  String toString() => 'MovesNow(${to.name})';
}

/// It moves to [to] as [to]'s five hours reset, [at].
final class MovesAt extends LimitHold {
  const MovesAt(this.to, this.at);

  final Room to;
  final DateTime at;

  @override
  bool operator ==(Object other) =>
      other is MovesAt && other.to.id == to.id && other.at == at;

  @override
  int get hashCode => Object.hash(to.id, at);

  @override
  String toString() => 'MovesAt(${to.name}, $at)';
}

/// No subscription has room: it waits until the first week known to
/// reset, [until], when one is.
final class WaitsForRoom extends LimitHold {
  const WaitsForRoom(this.until);

  final DateTime? until;

  @override
  bool operator ==(Object other) =>
      other is WaitsForRoom && other.until == until;

  @override
  int get hashCode => until.hashCode;

  @override
  String toString() => 'WaitsForRoom($until)';
}

/// What a chat does whose [window] ran out on subscription [on], where its
/// process runs, which resets at [reset] when known, as [rooms] stand now
/// for its model, its own week's included (S500), in the order chats take
/// them, the one whose week resets first first ([resetFirst];
/// SubscriptionRoom.rooms; the limits page's `#rules`, limits/p1 B,
/// limits/p2 A). Y is the first other subscription that takes it:
///
/// - **A subscription [picked] for it that waits** (S221; subscriptions.md,
///   Pin a subscription): it moves there now, as you or its coordinator
///   chose; no rule decides it, nor its pin, and if that one's limit holds
///   it there too, its rules hold it there as for any limit.
/// - **One not confirmed yet** (S779; [Room.confirmed]) takes no chat by
///   these rules, its token good or bad for all they know.
/// - **It has room again where it runs:** it goes on there, as a reset of
///   its own, or yours, gives it.
/// - **[pinned]:** every limit waits for its own reset where it runs, its
///   five hours or its week; no rule moves it (S221; subscriptions.md,
///   Pin a subscription).
/// - **What holds it out where it runs now decides,** its week, then its
///   model's own week, before its five hours, whichever window the limit
///   named: a week that reset leaves five hours still out a limit of their
///   own.
/// - **Its five hours, its week with room:** it moves to the first other
///   one with its week, its five hours, and no five-hour window at all,
///   skipping one that has one: a move pays off only where no five hours
///   stop it again. With none, it waits for its own five hours.
/// - **Where it runs is gone** (S779), removed with none in its place: its
///   windows' resets give it nothing, so it moves to the first other one
///   with room now, whichever of them ran out, known or not, as for a week.
/// - **A wait where it runs** lasts until it has room there again, as its
///   room reads it now: a reading that keeps its window out past the reset
///   its limit named outlasts that reset.
/// - **A window not known yet:** it waits where it runs, until its reset
///   or the hold it was given: a move is decided once its window is known
///   (server-reviewer's point 1), as its line, coming after its question,
///   tells it.
/// - **Its week, or its model's own week (S500):** it moves to the first
///   other one with room now; else to the first with its week left, as
///   that one's five hours reset; else it waits for room, until the first
///   week known to reset, its own or another's. Its model's own week holds
///   out that model's chats alone: the subscription's others keep their
///   room.
LimitHold decideLimit({
  required int? on,
  required UsageWindowKind? window,
  required DateTime? reset,
  required List<Room> rooms,
  bool pinned = false,
  Room? picked,
}) {
  if (picked != null && picked.id != on) return MovesNow(picked);
  final here = rooms.where((room) => room.id == on).firstOrNull;
  if (here != null && here.hasRoom) return const GoesOnHere();
  // A wait where it runs lasts until it has room there again, as its room
  // reads it now, its limit's own reset among what it read: a reading
  // that says its window is out longer outlasts the reset the limit named.
  final back = here?.until ?? reset;
  // The window that holds it out that long: the latest of what its room
  // reads, else its limit's own (S221).
  final backWindow = here?.until == null ? window : here!.untilWindow;
  // A pinned chat waits for its own reset at every limit, its five hours
  // or its week: no rule moves it (S221).
  if (pinned || (window == null && here != null)) {
    return WaitsForItsReset(back, backWindow);
  }
  // Its week as its readings and the limits of a known window keep it: a
  // hold of no known window, as its question gave before its line said
  // it, is this same limit.
  final out = switch (here) {
    Room(weekOutUntil: _?) => UsageWindowKind.week,
    Room(modelOutUntil: _?) => UsageWindowKind.model,
    Room(fiveHoursOutUntil: _?) => UsageWindowKind.fiveHours,
    _ => window,
  };
  final others = [
    for (final room in rooms)
      if (room.id != on && room.confirmed) room,
  ];
  if (out == UsageWindowKind.fiveHours && here != null) {
    for (final room in others) {
      if (room.hasRoom && room.fiveHourWindow == false) return MovesNow(room);
    }
    return WaitsForItsReset(back, backWindow);
  }
  for (final room in others) {
    if (room.hasRoom) return MovesNow(room);
  }
  for (final room in others) {
    final at = room.fiveHoursOutUntil;
    if (room.hasWeek && at != null) return MovesAt(room, at);
  }
  DateTime? first;
  for (final room in rooms) {
    final back = room.weekBack ?? (room.id == on ? reset : null);
    if (back != null && (first == null || back.isBefore(first))) first = back;
  }
  return WaitsForRoom(first);
}

/// The window a usage limit on subscription [on] names (S219; the
/// coordinator's ruling 3): the agent's own label, [labelled], when its
/// line carries one; else the window of [on]'s readings that resets at
/// [reset] ([SubscriptionRoom.windowOf]), its chat's [model]'s own week
/// among them, by the name it goes by (S500; the coordinator's answer to
/// S500's question); else, by the reset's distance from [at], its five
/// hours when it resets within their length, its week otherwise; null
/// with no reset known.
UsageWindowKind? limitWindow({
  required UsageWindowKind? labelled,
  required SubscriptionRoom room,
  required int? on,
  required DateTime? reset,
  required DateTime at,
  String? model,
}) {
  if (labelled != null) return labelled;
  if (reset == null) return null;
  return room.windowOf(on, reset, model: model) ??
      (reset.difference(at) <= fiveHours
          ? UsageWindowKind.fiveHours
          : UsageWindowKind.week);
}

/// The five-hour window's length.
const fiveHours = Duration(hours: 5);

/// When the agent that [held] stopped resumes, as every place says it (S855;
/// L619; [Interruption.resumesAt]): its wait's line, its row, and whoever
/// writes to it. At Ruddr's next try, or by itself at the reset its limit
/// waits for ([resumeMinute]); while its limit's try goes in, the minute that
/// one went in at. Null while it waits for you or your login, or for none
/// known.
DateTime? resumesAtOf(Interruption held) => switch (held) {
  Interruption(waitsForYouSince: _?) => null,
  Interruption(nextTryAt: null, cause: InterruptionCause.usageLimit) =>
    held.resumesAt ?? held.goesOnAt ?? held.resetsAt,
  Interruption(nextTryAt: null) => null,
  _ => resumeMinute(
    until: held.goesOnAt ?? held.resetsAt,
    nextTryAt: held.nextTryAt,
    answeredAt: held.answeredAt,
    moves: held.waitsFor == LimitWait.moveAt || held.switchingTo != null,
  ),
};

/// Whether the usage limit [held] has let its agent go by [now], where it
/// runs (S818): its reset is past, the one its wait goes by, else the one it
/// named; or its room was read again before that, which brings its try
/// before its reset (S539). One that moves is let go by its move, never by
/// the reset of the subscription it moves to.
bool limitLetGo(Interruption held, DateTime now) {
  if (held.switchingTo != null) return false;
  final met = held.lastAt ?? held.since;
  // A reset not after the limit itself is an earlier one's, which it has
  // outlasted.
  DateTime? ahead(DateTime? at) =>
      at != null && (met == null || at.isAfter(met)) ? at : null;
  final named = ahead(held.resetsAt);
  final waitsUntil = ahead(held.goesOnAt) ?? named;
  final next = held.nextTryAt;
  if (next != null && waitsUntil != null && next.isBefore(waitsUntil)) {
    return true;
  }
  final reset = switch (held.waitsFor) {
    LimitWait.moveAt || LimitWait.room => named,
    _ => waitsUntil ?? next,
  };
  return reset != null && !now.isBefore(reset);
}
