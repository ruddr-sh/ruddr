import 'package:flutter/foundation.dart';

import 'chat.dart' show ChatId;

/// A routine's id, as the server keeps it (S682).
extension type const RoutineId(int value) {}

/// Something a chat's agent does by itself at a time that comes back
/// (S682; routines.md), as the week's posts every Sunday at 10:00, as the
/// server tells it. It belongs to the chat whose agent set it, [chat], and
/// [name] is its own there: the agent setting that name again changes it.
@immutable
class Routine {
  const Routine({
    required this.id,
    required this.chat,
    required this.name,
    required this.instructions,
    this.runs = '',
    this.times,
    this.clockOffset,
    this.nextAt,
    this.active = true,
    this.startsFresh = false,
  });

  final RoutineId id;
  final ChatId chat;
  final String name;

  /// What its agent is given at each run, whole.
  final String instructions;

  /// When it runs, in Ruddr's words, on this PC's time: "Sundays at 10:00".
  /// Empty for times it has no words for, which say their next run alone.
  final String runs;

  /// The days and the times of day [runs] name, apart, which the app says in
  /// their place, as this device writes the hour; null where they name none,
  /// and from a server before it.
  final RoutineTimes? times;

  /// How far from UTC the PC's clock stands, which the time of day in [runs]
  /// is on; null where they name none, and from a server before it.
  final Duration? clockOffset;

  /// Its next run; none while it's off.
  final DateTime? nextAt;

  /// Whether its switch is on.
  final bool active;

  /// Whether each of its runs starts its chat fresh first, as its agent set
  /// it (L580; schedules/p2 A), rather than going on from the last one.
  final bool startsFresh;

  /// It turned on or off by your switch, before the server says so: its
  /// next run is the server's to work out, so one turned on has none yet.
  Routine turned({required bool active}) => active == this.active
      ? this
      : Routine(
          id: id,
          chat: chat,
          name: name,
          instructions: instructions,
          runs: runs,
          times: times,
          clockOffset: clockOffset,
          active: active,
          startsFresh: startsFresh,
        );

  @override
  bool operator ==(Object other) =>
      other is Routine &&
      other.id == id &&
      other.chat == chat &&
      other.name == name &&
      other.instructions == instructions &&
      other.runs == runs &&
      other.times == times &&
      other.clockOffset == clockOffset &&
      other.nextAt == nextAt &&
      other.active == active &&
      other.startsFresh == startsFresh;

  @override
  int get hashCode => Object.hash(
    id,
    chat,
    name,
    instructions,
    runs,
    times,
    clockOffset,
    nextAt,
    active,
    startsFresh,
  );

  @override
  String toString() => 'Routine($id, $name)';
}

/// The [days] a routine runs on, in Ruddr's words, "Sundays", and its times on
/// them, each in [minutes] after midnight on the PC's clock.
@immutable
class RoutineTimes {
  const RoutineTimes(this.days, this.minutes);

  final String days;
  final List<int> minutes;

  @override
  bool operator ==(Object other) =>
      other is RoutineTimes &&
      other.days == days &&
      listEquals(other.minutes, minutes);

  @override
  int get hashCode => Object.hash(days, Object.hashAll(minutes));
}

/// What happened to a routine, as its line in the thread says it
/// (routines.md, *Setting one*).
enum RoutineStep {
  /// Its agent set it.
  set,

  /// Its agent set the same name again, with other times or instructions.
  changed,

  /// Its switch went off.
  off,

  /// Its switch went on again.
  on,

  /// It was deleted.
  deleted,
}
