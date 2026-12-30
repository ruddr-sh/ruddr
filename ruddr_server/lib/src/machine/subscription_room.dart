import '../generated/protocol.dart';

/// One subscription's room as of a moment (S219; subscriptions.md, The
/// switch, at the limit): until when each of its windows is out, by its
/// windows' readings at 100% and the limits its chats met, and whether its
/// readings carry a five-hour window at all. For a chat of a [model] whose
/// account gives it a week of its own, as Fable's, that week too (S500;
/// subscriptions.md, *A model's own week counts for that model's chats*):
/// another model's own week never holds it out.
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
    this.model,
    this.modelOutUntil,
    this.confirmed = true,
  });

  /// Its id; null for Main.
  final int? id;
  final String name;

  /// Whether its login took its token (S779): until it did, Ruddr starts no
  /// chat on it and moves none there, whatever room it has, as a wrong
  /// token would stop them. Your own pick of it goes there.
  final bool confirmed;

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

  /// The model whose chats it's the room of, by the name its own week goes
  /// by, as Fable (S500); null for the subscription's room alone, as
  /// Providers reads it.
  final String? model;

  /// Until when [model]'s own week is out; null while it has room, and
  /// without a [model].
  final DateTime? modelOutUntil;

  /// Whether its week has room: neither its week, an unknown window, nor
  /// its [model]'s own week out.
  bool get hasWeek =>
      weekOutUntil == null && outUntil == null && modelOutUntil == null;

  /// Whether it has room now: its week and its five hours.
  bool get hasRoom => hasWeek && fiveHoursOutUntil == null;

  /// Until when it has no room: the latest of what holds it out, as
  /// Providers and new chats read it; null while it has room.
  DateTime? get until => _latest([
    weekOutUntil,
    fiveHoursOutUntil,
    outUntil,
    modelOutUntil,
  ]);

  /// Until when its own [window] is out, whatever else holds it; null while
  /// that one has room.
  DateTime? outUntilOf(UsageWindowKind window) => switch (window) {
    UsageWindowKind.week => weekOutUntil,
    UsageWindowKind.fiveHours => fiveHoursOutUntil,
    UsageWindowKind.model => modelOutUntil,
    UsageWindowKind.unknown => outUntil,
  };

  /// The reset of its week it knows: its week's, else an unknown window's;
  /// with its [model]'s own week out, the later of that and its week's.
  DateTime? get weekBack => _latest([weekOutUntil ?? outUntil, modelOutUntil]);

  /// The window out until its own week's reset, as a pick to it is refused
  /// naming it and its chat's card names it, one rule for both (S414,
  /// S421): its week while that's out, else [allOutWindow]; null while its
  /// week has room, a model's own week apart, as those read the
  /// subscription's room alone.
  RoomWindow? get weekOutWindow => switch ((weekOutUntil, outUntil)) {
    (_?, _) => RoomWindow.week,
    (null, _?) => allOutWindow,
    (null, null) => null,
  };

  /// The window that holds it out until [until] (S221): its week while
  /// that's the latest, else its five hours while they are, else its
  /// [model]'s own week while that is (S500); null while it has room, or
  /// while a limit of no known window holds all of it longest.
  UsageWindowKind? get untilWindow => switch (until) {
    null => null,
    final at when at == weekOutUntil => UsageWindowKind.week,
    final at when at == fiveHoursOutUntil => UsageWindowKind.fiveHours,
    final at when at == modelOutUntil => UsageWindowKind.model,
    _ => null,
  };

  /// The latest of [times]; null for none.
  static DateTime? _latest(List<DateTime?> times) =>
      times.nonNulls.fold<DateTime?>(
        null,
        (latest, at) => latest == null || at.isAfter(latest) ? at : latest,
      );

  @override
  String toString() =>
      'Room($name, week $weekOutUntil, 5h $fiveHoursOutUntil, '
      'all $outUntil, has 5h $fiveHourWindow'
      '${confirmed ? '' : ', not confirmed'}'
      '${model == null ? '' : ', $model\'s week $modelOutUntil'})';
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
  /// of it when that's unknown, and its [model]'s chats alone for a
  /// model's own week (S500), [model] its name: written with the
  /// subscription before it returns (S219), so a restart reads it back,
  /// and no chat moves before it's kept. Its [report] when the limit has
  /// one, as a later line of it corrects it: that report alone is
  /// rewritten (L239; team/p21 A). Without, the limit's first evidence
  /// writes a report of its own. Gives back the report kept.
  Future<LimitReport> ranOut(
    int? id,
    UsageWindowKind? window,
    DateTime until, {
    required int? chatId,
    required DateTime at,
    LimitReport? report,
    String? model,
  });

  /// When subscription [id]'s usage comes back for a chat of [model], as
  /// its own windows read it, Main's for null: the latest reset ahead of
  /// its week and five hours all used, and of [model]'s own week (S500),
  /// by the one rule room has, another model's own week apart; null when
  /// none is, or none is known.
  DateTime? resetOf(int? id, {String? model});

  /// Until when subscription [id] holds a chat of [model] out (S640): the
  /// latest of [resetOf] and of what the limits its chats met keep, by the
  /// one rule room has, those of [guesses] aside: a limit that named no
  /// reset is held until Ruddr's own guess, which is that limit's chat's
  /// alone. Null while none holds it.
  DateTime? heldUntil(
    int? id, {
    String? model,
    Set<LimitReport> guesses = const {},
  });

  /// The reset of subscription [id]'s [window] as its windows read it, at
  /// whatever share used; null for none read.
  DateTime? windowResetOf(int? id, UsageWindowKind window);

  /// Which of subscription [id]'s windows resets at [resetsAt], as its
  /// windows read them, at whatever share used: its week or its five hours,
  /// else [model]'s own week (S500; the coordinator's answer to S500's
  /// question), the week when both do; null for none.
  UsageWindowKind? windowOf(int? id, DateTime? resetsAt, {String? model});

  /// Each of the agent's subscriptions' room now for a chat of [model],
  /// its own week's name, as Fable (S500), in the order chats take them
  /// ([resetFirst]; limits/p2 A): the one whose week resets first first.
  /// Main's account is read first when nothing of it is known, and so is
  /// each login file's not read yet (S319).
  Future<List<Room>> rooms({String? model});

  /// Subscription [id]'s room now for a chat of [model] (S500), as kept
  /// and read so far; Main's for null.
  Room roomOf(int? id, {String? model});

  /// Whether subscription [id], Main's for null, has room again for a
  /// chat of [model] since a usage limit at [since] on its [window] by
  /// Ruddr's own read of its account after it (S539, round 6's rule; S640:
  /// every agent's): each of its windows that counts below 100%, its week
  /// and its five hours, or one that holds all of it out, as Grok's, and
  /// [model]'s own week too where that read gives one (S500). A limit on
  /// [model]'s own week ends only on a read that gives that week: a read
  /// without it, as a status line of Claude's, says nothing of it. It ends
  /// a limit's wait before its forecast, whatever a chat's status line or a
  /// session file shows after that read: neither ever ends one, nor holds
  /// one out once that read has. False while no such read holds one of
  /// them.
  bool roomAgain(
    int? id, {
    required UsageWindowKind? window,
    required DateTime since,
    String? model,
  });
}

/// Each agent's subscriptions' room (S319): one [SubscriptionRoom] for each
/// agent whose windows the machine reads (AgentProgram.account), read by
/// one rule, its agent's windows its own. An agent that takes no
/// subscription, as Antigravity, is one with Main alone (S640;
/// other-agents.md, *The contract*): its limits go as Claude's do.
abstract interface class SubscriptionRooms {
  /// [kind]'s subscriptions' room, Main's alone for an agent that takes
  /// none (S640); null for an agent whose windows the machine reads none
  /// of.
  SubscriptionRoom? of(AgentKind kind);

  /// Tells that any agent's room may have changed: a limit kept, a
  /// subscription added or removed, a newer reading, or the order chats
  /// take them in ([SubscriptionRoom.rooms]; limits/p2 A); and each of
  /// Ruddr's own reads of an account, which changes what
  /// [SubscriptionRoom.roomAgain] reads (S539).
  Stream<void> get changes;
}
