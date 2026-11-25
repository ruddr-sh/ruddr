import '../generated/protocol.dart';

/// Where a Claude chat a usage limit stopped goes on (S204; subscriptions.md,
/// The switch, at the limit): the room each of Claude's subscriptions has,
/// as the machine reads their windows (MachineService), and what ran out.
/// One rule for the switch and for new chats: a subscription has room while
/// none of its week and five hours is all used before its reset, and while
/// no limit a chat of its met holds it out.
abstract interface class SubscriptionRoom {
  /// The subscription a chat on [id] launches on: [id] while it's kept,
  /// else Main's null, as a removed one's chat launches on Main.
  int? keptOf(int? id);

  /// The name of subscription [id]: Main's for null.
  String nameOf(int? id);

  /// Says a chat's turn on subscription [id] stopped on its usage limit,
  /// which holds it out until [until], at once, for the switch and for new
  /// chats alike, whatever its windows read meanwhile.
  void ranOut(int? id, DateTime until);

  /// When subscription [id]'s usage comes back, as its own windows read
  /// it, Main's for null: the latest reset ahead of its week and five hours
  /// all used, by the one rule room has, a model's own week apart; null
  /// when none is, or none is known.
  DateTime? resetOf(int? id);

  /// Which of subscription [id]'s windows ran out with the reset
  /// [resetsAt]: its week or its five hours, as its windows read them all
  /// used, the one whose reset is [resetsAt]; null when none is, a usage
  /// limit alone.
  UsageWindowKind? windowOf(int? id, DateTime? resetsAt);

  /// The first of Claude's subscriptions besides [id] that has room, in
  /// order, Main first and then each in the order it was added, its id and
  /// name; null when none has. Main's room is read first when nothing of
  /// it is known.
  Future<({int? id, String name})?> roomBesides(int? id);
}
