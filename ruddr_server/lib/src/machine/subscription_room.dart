import '../generated/protocol.dart';

/// One subscription's room as of a moment (S219; subscriptions.md, The
/// switch, at the limit): until when each of its windows is out, by its
/// windows' readings at 100% and the limits its chats met, and whether its
/// readings carry a five-hour window at all.
final class Room {
  const Room({
    required this.id,
    required this.name,
    this.weekOutUntil,
    this.fiveHoursOutUntil,
    this.outUntil,
    this.fiveHourWindow,
  });

  /// Its id; null for Main.
  final int? id;
  final String name;

  /// Until when its week is out; null while it has room.
  final DateTime? weekOutUntil;

  /// Until when its five hours are out; null while they have room.
  final DateTime? fiveHoursOutUntil;

  /// Until when a limit whose window is unknown holds all of it out.
  final DateTime? outUntil;

  /// Whether its readings carry a five-hour window: false when each of
  /// them leaves it out, as Main's account reads; null while nothing was
  /// read of it, which counts as having one.
  final bool? fiveHourWindow;

  /// Whether its week has room: neither its week nor an unknown window out.
  bool get hasWeek => weekOutUntil == null && outUntil == null;

  /// Whether it has room now: its week and its five hours.
  bool get hasRoom => hasWeek && fiveHoursOutUntil == null;

  /// Until when it has no room: the latest of what holds it out, as
  /// Providers and new chats read it; null while it has room.
  DateTime? get until =>
      [weekOutUntil, fiveHoursOutUntil, outUntil].nonNulls.fold<DateTime?>(
        null,
        (latest, at) => latest == null || at.isAfter(latest) ? at : latest,
      );

  /// The reset of its week it knows: its week's, else an unknown window's.
  DateTime? get weekBack => weekOutUntil ?? outUntil;

  @override
  String toString() =>
      'Room($name, week $weekOutUntil, 5h $fiveHoursOutUntil, '
      'all $outUntil, has 5h $fiveHourWindow)';
}

/// A chat's report of a usage limit it met ([SubscriptionRoom.ranOut]),
/// by its identity, set by the limit's first evidence and kept: the chat,
/// and the limit's own time, as its interruption keeps it (its line's, or
/// when its question showed for a command's limit). A later turn's or
/// command's limit is a report of its own.
typedef LimitReport = ({int? chatId, DateTime at});

/// Where a chat a usage limit stopped goes on (S204, S219; subscriptions.md,
/// The switch, at the limit): the room each of an agent's subscriptions
/// has, as the machine reads their windows (MachineService), and what ran
/// out. One rule for the switch and for new chats: a subscription has
/// room while none of its week and five hours is all used before its
/// reset, and while no limit a chat of its met holds it out.
abstract interface class SubscriptionRoom {
  /// The subscription a chat on [id] launches on: [id] while it's kept,
  /// else Main's null, as a removed one's chat launches on Main.
  int? keptOf(int? id);

  /// The name of subscription [id]: Main's for null.
  String nameOf(int? id);

  /// Keeps [report], a chat's usage limit on subscription [id], which
  /// holds its [window] out until [until], all of it when that's unknown:
  /// written with the subscription before it returns (S219), so a restart
  /// reads it back, and no chat moves before it's kept. A report is found
  /// by its own identity alone, its chat and the limit's own time, never
  /// by what other reports share (the coordinator's ruling on round 3):
  /// the same report kept again, as a later line of its limit corrects
  /// it, rewrites it alone, and another chat's report of that window
  /// stands.
  Future<void> ranOut(
    int? id,
    UsageWindowKind? window,
    DateTime until, {
    required LimitReport report,
  });

  /// When subscription [id]'s usage comes back, as its own windows read
  /// it, Main's for null: the latest reset ahead of its week and five hours
  /// all used, by the one rule room has, a model's own week apart; null
  /// when none is, or none is known.
  DateTime? resetOf(int? id);

  /// The reset of subscription [id]'s [window] as its windows read it, at
  /// whatever share used; null for none read.
  DateTime? windowResetOf(int? id, UsageWindowKind window);

  /// Which of subscription [id]'s windows resets at [resetsAt], as its
  /// windows read them, at whatever share used: its week or its five hours,
  /// the week when both do; null for none.
  UsageWindowKind? windowOf(int? id, DateTime? resetsAt);

  /// Each of the agent's subscriptions' room now, in Providers' order: Main
  /// first, then each in the order it was added. Main's account is read
  /// first when nothing of it is known.
  Future<List<Room>> rooms();

  /// Subscription [id]'s room now, as kept and read so far; Main's for
  /// null.
  Room roomOf(int? id);

  /// Tells that room may have changed: a limit kept, a subscription added
  /// or removed, a newer reading.
  Stream<void> get changes;
}
