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
    this.weekResetsAt,
    this.fiveHoursOutUntil,
    this.outUntil,
    this.allOutWindow = RoomWindow.week,
    this.fiveHourWindow,
  });

  /// Its id; null for Main.
  final int? id;
  final String name;

  /// Until when its week is out; null while it has room.
  final DateTime? weekOutUntil;

  /// When its week resets, as its reading of its week window reads it,
  /// at whatever share used, while its week has room too
  /// (SubscriptionRoom.windowResetOf): what [resetFirst] orders rooms by.
  /// Null while none is read, and once the one read has passed, as a new
  /// week whose reset isn't known yet.
  final DateTime? weekResetsAt;

  /// Until when its five hours are out; null while they have room.
  final DateTime? fiveHoursOutUntil;

  /// Until when a limit whose window is unknown holds all of it out.
  final DateTime? outUntil;

  /// The window [outUntil] holds out while its week has room, as its
  /// account names one of no kind of its own (AccountPart.roomWindow):
  /// Claude's week, for a limit of no known window; Grok's month.
  final RoomWindow allOutWindow;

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

  /// The window out until [weekBack], as a pick to it is refused naming it
  /// and its chat's card names it, one rule for both (S414, S421): its week
  /// while that's out, else [allOutWindow]; null while its week has room.
  RoomWindow? get weekOutWindow => switch ((weekOutUntil, outUntil)) {
    (_?, _) => RoomWindow.week,
    (null, _?) => allOutWindow,
    (null, null) => null,
  };

  /// The window that holds it out until [until] (S221): its week while
  /// that's the latest, else its five hours while they are; null while it
  /// has room, or while a limit of no known window holds all of it longest.
  UsageWindowKind? get untilWindow => switch (until) {
    null => null,
    final at when at == weekOutUntil => UsageWindowKind.week,
    final at when at == fiveHoursOutUntil => UsageWindowKind.fiveHours,
    _ => null,
  };

  @override
  String toString() =>
      'Room($name, week $weekOutUntil, 5h $fiveHoursOutUntil, '
      'all $outUntil, has 5h $fiveHourWindow)';
}

/// [rooms], given in Providers' order, Main first, then each in the order
/// it was added, in the order chats take them (limits/p2 A;
/// subscriptions.md, The room that resets first goes first): the one whose
/// week resets first first, by each one's [Room.weekResetsAt], as what a
/// week has left at its reset is lost; those whose week's reset isn't read
/// after those read. Providers' order breaks a tie, and orders those not
/// read. New chats start on the first with room (MachineService.startsOn),
/// and a chat a limit moves takes the first other that takes it
/// (decideLimit).
List<Room> resetFirst(List<Room> rooms) {
  final placed = rooms.indexed.toList()
    ..sort((a, b) {
      final (aAt, bAt) = (a.$2.weekResetsAt, b.$2.weekResetsAt);
      final byReset = switch ((aAt, bAt)) {
        (final aAt?, final bAt?) => aAt.compareTo(bAt),
        (_?, null) => -1,
        (null, _?) => 1,
        (null, null) => 0,
      };
      return byReset != 0 ? byReset : a.$1.compareTo(b.$1);
    });
  return [for (final (_, room) in placed) room];
}

/// A chat's report of a usage limit it met ([SubscriptionRoom.ranOut]), by
/// its own row (L239; team/p21 A), from when its limit's first evidence
/// writes it: never by values it shares with other reports, not its chat,
/// not its time. Its limit's interruption keeps it
/// (Interruption.limitReport), so later evidence of that limit corrects
/// it alone. Below 0 for one no store kept, this run's alone.
typedef LimitReport = int;

/// Where a chat a usage limit stopped goes on (S204, S219; subscriptions.md,
/// The switch, at the limit): the room each of an agent's subscriptions
/// has, as the machine reads their windows (MachineService), and what ran
/// out. One rule for the switch and for new chats: a subscription has
/// room while none of its week and five hours is all used before its
/// reset, and while no limit a chat of its met holds it out.
abstract interface class SubscriptionRoom {
  /// The subscription a chat on [id] launches on: [id] while it's kept,
  /// the one added again under its name for one removed (S391), else
  /// Main's null, as a removed one's chat launches on Main.
  int? keptOf(int? id);

  /// The name of subscription [id], as [keptOf]'s names it: Main's for
  /// null.
  String nameOf(int? id);

  /// Keeps chat [chatId]'s report of a usage limit it met at [at] on
  /// subscription [id], which holds its [window] out until [until], all
  /// of it when that's unknown: written with the subscription before it
  /// returns (S219), so a restart reads it back, and no chat moves before
  /// it's kept. Its [report] when the limit has one, as a later line of
  /// it corrects it: that report alone is rewritten (L239; team/p21 A).
  /// Without, the limit's first evidence writes a report of its own.
  /// Gives back the report kept.
  Future<LimitReport> ranOut(
    int? id,
    UsageWindowKind? window,
    DateTime until, {
    required int? chatId,
    required DateTime at,
    LimitReport? report,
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

  /// Each of the agent's subscriptions' room now, in the order chats take
  /// them ([resetFirst]; limits/p2 A): the one whose week resets first
  /// first. Main's account is read first when nothing of it is known, and
  /// so is each login file's not read yet (S319).
  Future<List<Room>> rooms();

  /// Subscription [id]'s room now, as kept and read so far; Main's for
  /// null.
  Room roomOf(int? id);
}

/// Each agent's subscriptions' room (S319): one [SubscriptionRoom] for each
/// agent whose program takes a subscription (AgentProgram.credentialVariable),
/// read by one rule, its agent's windows its own.
abstract interface class SubscriptionRooms {
  /// [kind]'s subscriptions' room; null for an agent that takes none.
  SubscriptionRoom? of(AgentKind kind);

  /// Tells that any agent's room may have changed: a limit kept, a
  /// subscription added or removed, a newer reading, or the order chats
  /// take them in ([SubscriptionRoom.rooms]; limits/p2 A).
  Stream<void> get changes;
}
