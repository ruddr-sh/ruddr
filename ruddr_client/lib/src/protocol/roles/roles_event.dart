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
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../roles/roles_event_kind.dart' as _ie6bvaqc;

/// What `roles.watch` streams of the roles and the team templates' files
/// (A569; SPEC §12.1): that they may have changed, at first, then each time
/// one was written, came or went. The app reads again what it shows.
abstract class RolesEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RolesEvent._({required this.kind});

  factory RolesEvent({required _ie6bvaqc.RolesEventKind kind}) =
      _RolesEventImpl;

  factory RolesEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return RolesEvent(
      kind: _ie6bvaqc.RolesEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
    );
  }

  _ie6bvaqc.RolesEventKind kind;

  /// Returns a shallow copy of this [RolesEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RolesEvent copyWith({_ie6bvaqc.RolesEventKind? kind});
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RolesEvent',
      'kind': kind.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RolesEvent',
      'kind': kind.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _RolesEventImpl extends RolesEvent {
  _RolesEventImpl({required _ie6bvaqc.RolesEventKind kind})
    : super._(kind: kind);

  /// Returns a shallow copy of this [RolesEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RolesEvent copyWith({_ie6bvaqc.RolesEventKind? kind}) {
    return RolesEvent(kind: kind ?? this.kind);
  }
}
