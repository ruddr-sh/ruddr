import 'package:flutter/foundation.dart';

// Whether the computer Ruddr's server runs on stays awake (S892; machine.md,
// *Awake while your agents work*).

/// When Ruddr holds the computer awake, as you pick it for that computer.
enum AwakePick {
  /// While an agent works, or waits for you: where it starts.
  working,

  /// While Ruddr runs.
  always,

  /// Never: it sleeps as its system is set.
  never,
}

/// How the computer stays awake, as the server told it last. The server alone
/// works out whether it should be, the gaps in the agents' work settled: no
/// app waits or smooths anything of it.
@immutable
class MachineAwake {
  const MachineAwake({
    this.pick = AwakePick.working,
    this.wanted = true,
    this.held = true,
    this.onBattery = false,
    this.working = 0,
    this.waiting = 0,
    this.resuming = 0,
    this.resumesAt,
    this.awakeSince,
  });

  final AwakePick pick;

  /// Whether it should be held awake now, by the [pick] and the work. The
  /// battery isn't in it: whoever holds it lets go there.
  final bool wanted;

  /// Whether something holds it now: false only once the server is sure that
  /// nothing does, so that it stands as it was for seconds after its start, or
  /// after the app that held it was cut.
  final bool held;

  /// Whether it runs on its battery; false while nobody said.
  final bool onBattery;

  /// How many agents are at work, each counted once; how many others wait for
  /// you; and how many others go on by themselves, the first at [resumesAt].
  final int working;
  final int waiting;
  final int resuming;
  final DateTime? resumesAt;

  /// Since when it's known to be awake, by the server's clock: its last wake,
  /// or the server's start. A word of its sleep from before that is over. The
  /// server always says it.
  final DateTime? awakeSince;

  /// It with each as given; [resumesAt] and [awakeSince] null when given so.
  MachineAwake copyWith({
    AwakePick? pick,
    bool? wanted,
    bool? held,
    bool? onBattery,
    int? working,
    int? waiting,
    int? resuming,
    Object? resumesAt = _same,
    Object? awakeSince = _same,
  }) => MachineAwake(
    pick: pick ?? this.pick,
    wanted: wanted ?? this.wanted,
    held: held ?? this.held,
    onBattery: onBattery ?? this.onBattery,
    working: working ?? this.working,
    waiting: waiting ?? this.waiting,
    resuming: resuming ?? this.resuming,
    resumesAt: resumesAt == _same ? this.resumesAt : resumesAt as DateTime?,
    awakeSince: awakeSince == _same ? this.awakeSince : awakeSince as DateTime?,
  );

  /// What [copyWith] keeps as it was, of what it can set to none.
  static const _same = Object();

  @override
  bool operator ==(Object other) =>
      other is MachineAwake &&
      other.pick == pick &&
      other.wanted == wanted &&
      other.held == held &&
      other.onBattery == onBattery &&
      other.working == working &&
      other.waiting == waiting &&
      other.resuming == resuming &&
      other.resumesAt == resumesAt &&
      other.awakeSince == awakeSince;

  @override
  int get hashCode => Object.hash(
    pick,
    wanted,
    held,
    onBattery,
    working,
    waiting,
    resuming,
    resumesAt,
    awakeSince,
  );
}

/// What Windows' app says of the computer it runs on: whether it holds it
/// awake now, and whether it runs on its battery.
typedef AwakeHeld = ({bool held, bool onBattery});
