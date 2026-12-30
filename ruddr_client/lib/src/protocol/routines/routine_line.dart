/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import 'package:serverpod_serialization/serverpod_serialization.dart' as _iss;
import '../routines/routine_step.dart' as _ifi82znp;
import '../transcripts/goal_actor.dart' as _igggh86p;

/// A routine's line in its chat's thread (S682; routines.md): one set,
/// changed, turned off or on, or deleted ([ChatItemKind.routine]), or a
/// run of it, which opens its turn ([ChatItemKind.routineRun]). Every
/// field but its name is nullable (SPEC §12.1).
@_isc.immutable
abstract class RoutineLine
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const RoutineLine._({
    required this.name,
    this.step,
    this.by,
    this.runs,
    this.days,
    this.times,
    this.dueAt,
  });

  const factory RoutineLine({
    required String name,
    _ifi82znp.RoutineStep? step,
    _igggh86p.GoalActor? by,
    String? runs,
    String? days,
    List<int>? times,
    DateTime? dueAt,
  }) = _RoutineLineImpl;

  factory RoutineLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoutineLine(
      name: jsonSerialization['name'] as String,
      step: jsonSerialization['step'] == null
          ? null
          : _ifi82znp.RoutineStep.fromJson(
              (jsonSerialization['step'] as String),
            ),
      by: jsonSerialization['by'] == null
          ? null
          : _igggh86p.GoalActor.fromJson((jsonSerialization['by'] as String)),
      runs: jsonSerialization['runs'] as String?,
      days: jsonSerialization['days'] as String?,
      times: jsonSerialization['times'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<int>>(
              jsonSerialization['times'],
            ),
      dueAt: jsonSerialization['dueAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['dueAt']),
    );
  }

  /// Its routine's name, which is one routine's in its chat and never
  /// changes: a click opens the one so named, or nothing once it's gone.
  final String name;

  /// What became of it; null for a run's line.
  final _ifi82znp.RoutineStep? step;

  /// Who did it, its agent or you; null for a run's line.
  final _igggh86p.GoalActor? by;

  /// When it runs, in words, as it was then; null for a cron with no
  /// words, and for a run's line.
  final String? runs;

  /// The days those words name, and each time of day, in minutes after
  /// midnight on the PC's clock, as a routine has them ([Routine.days]);
  /// null where they name none.
  final String? days;

  final List<int>? times;

  /// A run's: when it was due, in UTC, for one that ran at another moment,
  /// as after your PC was off or your pause; null for one on its time.
  final DateTime? dueAt;

  /// Returns a shallow copy of this [RoutineLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RoutineLine copyWith({
    String? name,
    _ifi82znp.RoutineStep? step,
    _igggh86p.GoalActor? by,
    String? runs,
    String? days,
    List<int>? times = const _isc.$UndefinedList<int>(),
    DateTime? dueAt = const _isc.$UndefinedDateTime(),
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is RoutineLine &&
            (identical(
                  other.name,
                  name,
                ) ||
                other.name == name) &&
            (identical(
                  other.step,
                  step,
                ) ||
                other.step == step) &&
            (identical(
                  other.by,
                  by,
                ) ||
                other.by == by) &&
            (identical(
                  other.runs,
                  runs,
                ) ||
                other.runs == runs) &&
            (identical(
                  other.days,
                  days,
                ) ||
                other.days == days) &&
            const _iss.DeepCollectionEquality().equals(
              other.times,
              times,
            ) &&
            (identical(
                  other.dueAt,
                  dueAt,
                ) ||
                other.dueAt == dueAt);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      name,
      step,
      by,
      runs,
      days,
      const _iss.DeepCollectionEquality().hash(times),
      dueAt,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoutineLine',
      'name': name,
      if (step != null) 'step': step?.toJson(),
      if (by != null) 'by': by?.toJson(),
      if (runs != null) 'runs': runs,
      if (days != null) 'days': days,
      if (times != null) 'times': times?.toJson(),
      if (dueAt != null) 'dueAt': dueAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoutineLine',
      'name': name,
      if (step != null) 'step': step?.toJson(),
      if (by != null) 'by': by?.toJson(),
      if (runs != null) 'runs': runs,
      if (days != null) 'days': days,
      if (times != null) 'times': times?.toJson(),
      if (dueAt != null) 'dueAt': dueAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _RoutineLineImpl extends RoutineLine {
  const _RoutineLineImpl({
    required String name,
    _ifi82znp.RoutineStep? step,
    _igggh86p.GoalActor? by,
    String? runs,
    String? days,
    List<int>? times,
    DateTime? dueAt,
  }) : super._(
         name: name,
         step: step,
         by: by,
         runs: runs,
         days: days,
         times: times,
         dueAt: dueAt,
       );

  /// Returns a shallow copy of this [RoutineLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoutineLine copyWith({
    String? name,
    Object? step = _Undefined,
    Object? by = _Undefined,
    Object? runs = _Undefined,
    Object? days = _Undefined,
    List<int>? times = const _isc.$UndefinedList<int>(),
    DateTime? dueAt = const _isc.$UndefinedDateTime(),
  }) {
    return RoutineLine(
      name: name ?? this.name,
      step: step is _ifi82znp.RoutineStep? ? step : this.step,
      by: by is _igggh86p.GoalActor? ? by : this.by,
      runs: runs is String? ? runs : this.runs,
      days: days is String? ? days : this.days,
      times: times is _isc.UndefinedSentinel
          ? this.times?.map((e0) => e0).toList()
          : times,
      dueAt: dueAt is _isc.UndefinedSentinel ? this.dueAt : dueAt,
    );
  }
}
