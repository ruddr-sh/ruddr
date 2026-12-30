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
import '../machine/machine.dart' as _iwwwcd60;
import '../machine/machine_event_kind.dart' as _i5xxxigb;

/// The machine's stream's one envelope (SPEC §12.1; machine.watch): the
/// whole Machine as it is now, first, then at each change.
abstract class MachineEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  MachineEvent._({
    required this.kind,
    this.machine,
    this.sleepsAt,
  });

  factory MachineEvent({
    required _i5xxxigb.MachineEventKind kind,
    _iwwwcd60.Machine? machine,
    DateTime? sleepsAt,
  }) = _MachineEventImpl;

  factory MachineEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return MachineEvent(
      kind: _i5xxxigb.MachineEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      machine: jsonSerialization['machine'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iwwwcd60.Machine>(
              jsonSerialization['machine'],
            ),
      sleepsAt: jsonSerialization['sleepsAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['sleepsAt']),
    );
  }

  _i5xxxigb.MachineEventKind kind;

  _iwwwcd60.Machine? machine;

  /// When the computer goes to sleep, by the server's clock, on `sleeping`
  /// alone (S892).
  DateTime? sleepsAt;

  /// Returns a shallow copy of this [MachineEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  MachineEvent copyWith({
    _i5xxxigb.MachineEventKind? kind,
    _iwwwcd60.Machine? machine = const _UndefinedMachineEvent$machine(),
    DateTime? sleepsAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'MachineEvent',
      'kind': kind.toJson(),
      if (machine != null) 'machine': machine?.toJson(),
      if (sleepsAt != null) 'sleepsAt': sleepsAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'MachineEvent',
      'kind': kind.toJson(),
      if (machine != null) 'machine': machine?.toJsonForProtocol(),
      if (sleepsAt != null) 'sleepsAt': sleepsAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedMachineEvent$machine extends _isc.UndefinedSentinel
    implements _iwwwcd60.Machine {
  const _UndefinedMachineEvent$machine();
}

class _MachineEventImpl extends MachineEvent {
  _MachineEventImpl({
    required _i5xxxigb.MachineEventKind kind,
    _iwwwcd60.Machine? machine,
    DateTime? sleepsAt,
  }) : super._(
         kind: kind,
         machine: machine,
         sleepsAt: sleepsAt,
       );

  /// Returns a shallow copy of this [MachineEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  MachineEvent copyWith({
    _i5xxxigb.MachineEventKind? kind,
    _iwwwcd60.Machine? machine = const _UndefinedMachineEvent$machine(),
    DateTime? sleepsAt = const _isc.$UndefinedDateTime(),
  }) {
    return MachineEvent(
      kind: kind ?? this.kind,
      machine: machine is _isc.UndefinedSentinel
          ? this.machine?.copyWith()
          : machine,
      sleepsAt: sleepsAt is _isc.UndefinedSentinel ? this.sleepsAt : sleepsAt,
    );
  }
}
