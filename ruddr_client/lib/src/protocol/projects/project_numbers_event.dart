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
import '../projects/project_numbers.dart' as _iv5tjz40;
import '../projects/project_numbers_event_kind.dart' as _i5sq1rba;

/// What `projects.watchNumbers` streams of a project's numbers in the rail
/// (S621; SPEC §12.1): all of them first, as the server holds them, then
/// all of them again each time one changes.
abstract class ProjectNumbersEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ProjectNumbersEvent._({
    required this.kind,
    this.numbers,
  });

  factory ProjectNumbersEvent({
    required _i5sq1rba.ProjectNumbersEventKind kind,
    _iv5tjz40.ProjectNumbers? numbers,
  }) = _ProjectNumbersEventImpl;

  factory ProjectNumbersEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return ProjectNumbersEvent(
      kind: _i5sq1rba.ProjectNumbersEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      numbers: jsonSerialization['numbers'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iv5tjz40.ProjectNumbers>(
              jsonSerialization['numbers'],
            ),
    );
  }

  _i5sq1rba.ProjectNumbersEventKind kind;

  /// A snapshot's and a change's: the numbers as they are now.
  _iv5tjz40.ProjectNumbers? numbers;

  /// Returns a shallow copy of this [ProjectNumbersEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ProjectNumbersEvent copyWith({
    _i5sq1rba.ProjectNumbersEventKind? kind,
    _iv5tjz40.ProjectNumbers? numbers =
        const _UndefinedProjectNumbersEvent$numbers(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProjectNumbersEvent',
      'kind': kind.toJson(),
      if (numbers != null) 'numbers': numbers?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProjectNumbersEvent',
      'kind': kind.toJson(),
      if (numbers != null) 'numbers': numbers?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedProjectNumbersEvent$numbers extends _isc.UndefinedSentinel
    implements _iv5tjz40.ProjectNumbers {
  const _UndefinedProjectNumbersEvent$numbers();
}

class _ProjectNumbersEventImpl extends ProjectNumbersEvent {
  _ProjectNumbersEventImpl({
    required _i5sq1rba.ProjectNumbersEventKind kind,
    _iv5tjz40.ProjectNumbers? numbers,
  }) : super._(
         kind: kind,
         numbers: numbers,
       );

  /// Returns a shallow copy of this [ProjectNumbersEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ProjectNumbersEvent copyWith({
    _i5sq1rba.ProjectNumbersEventKind? kind,
    _iv5tjz40.ProjectNumbers? numbers =
        const _UndefinedProjectNumbersEvent$numbers(),
  }) {
    return ProjectNumbersEvent(
      kind: kind ?? this.kind,
      numbers: numbers is _isc.UndefinedSentinel
          ? this.numbers?.copyWith()
          : numbers,
    );
  }
}
