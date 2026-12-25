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
import '../routines/routine.dart' as _ice3xqjp;
import '../routines/routines_event_kind.dart' as _irpp025r;

/// What `routines.watch` streams of a project's routines (S682; SPEC
/// §12.1), and `routines.watchWith` of those that go with a chat (S745):
/// all of them first, then each one that changed.
abstract class RoutinesEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RoutinesEvent._({
    required this.kind,
    this.routines,
    this.routine,
    this.routineId,
  });

  factory RoutinesEvent({
    required _irpp025r.RoutinesEventKind kind,
    List<_ice3xqjp.Routine>? routines,
    _ice3xqjp.Routine? routine,
    int? routineId,
  }) = _RoutinesEventImpl;

  factory RoutinesEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoutinesEvent(
      kind: _irpp025r.RoutinesEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      routines: jsonSerialization['routines'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ice3xqjp.Routine>>(
              jsonSerialization['routines'],
            ),
      routine: jsonSerialization['routine'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ice3xqjp.Routine>(
              jsonSerialization['routine'],
            ),
      routineId: jsonSerialization['routineId'] as int?,
    );
  }

  _irpp025r.RoutinesEventKind kind;

  /// A snapshot's: every routine of the project's chats, in the order they
  /// were set, but those of its archived chats, which stop while they are;
  /// or every one that goes with the chat, an archived one's among them.
  List<_ice3xqjp.Routine>? routines;

  /// A change's: the routine as it is now, a new one and one that's back
  /// included.
  _ice3xqjp.Routine? routine;

  /// A removal's: the routine that went, deleted, or with its chat's
  /// delete, archive or move to another project.
  int? routineId;

  /// Returns a shallow copy of this [RoutinesEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RoutinesEvent copyWith({
    _irpp025r.RoutinesEventKind? kind,
    List<_ice3xqjp.Routine>? routines =
        const _isc.$UndefinedList<_ice3xqjp.Routine>(),
    _ice3xqjp.Routine? routine = const _UndefinedRoutinesEvent$routine(),
    int? routineId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoutinesEvent',
      'kind': kind.toJson(),
      if (routines != null)
        'routines': routines?.toJson(valueToJson: (v) => v.toJson()),
      if (routine != null) 'routine': routine?.toJson(),
      if (routineId != null) 'routineId': routineId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoutinesEvent',
      'kind': kind.toJson(),
      if (routines != null)
        'routines': routines?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (routine != null) 'routine': routine?.toJsonForProtocol(),
      if (routineId != null) 'routineId': routineId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedRoutinesEvent$routine extends _isc.UndefinedSentinel
    implements _ice3xqjp.Routine {
  const _UndefinedRoutinesEvent$routine();
}

class _RoutinesEventImpl extends RoutinesEvent {
  _RoutinesEventImpl({
    required _irpp025r.RoutinesEventKind kind,
    List<_ice3xqjp.Routine>? routines,
    _ice3xqjp.Routine? routine,
    int? routineId,
  }) : super._(
         kind: kind,
         routines: routines,
         routine: routine,
         routineId: routineId,
       );

  /// Returns a shallow copy of this [RoutinesEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoutinesEvent copyWith({
    _irpp025r.RoutinesEventKind? kind,
    List<_ice3xqjp.Routine>? routines =
        const _isc.$UndefinedList<_ice3xqjp.Routine>(),
    _ice3xqjp.Routine? routine = const _UndefinedRoutinesEvent$routine(),
    Object? routineId = _Undefined,
  }) {
    return RoutinesEvent(
      kind: kind ?? this.kind,
      routines: routines is _isc.UndefinedSentinel
          ? this.routines?.map((e0) => e0.copyWith()).toList()
          : routines,
      routine: routine is _isc.UndefinedSentinel
          ? this.routine?.copyWith()
          : routine,
      routineId: routineId is int? ? routineId : this.routineId,
    );
  }
}
