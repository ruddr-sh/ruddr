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
import '../github/collaborator.dart' as _i68jrqj1;
import '../github/collaborators_event_kind.dart' as _i4k802s0;

/// What `pullRequests.collaborators` streams of a project's Collaborators
/// list (S556; SPEC §12.1; A385's sheet): the list whole at once, then
/// again each time a login comes, goes or moves.
abstract class CollaboratorsEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  CollaboratorsEvent._({
    required this.kind,
    this.collaborators,
  });

  factory CollaboratorsEvent({
    required _i4k802s0.CollaboratorsEventKind kind,
    List<_i68jrqj1.Collaborator>? collaborators,
  }) = _CollaboratorsEventImpl;

  factory CollaboratorsEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return CollaboratorsEvent(
      kind: _i4k802s0.CollaboratorsEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      collaborators: jsonSerialization['collaborators'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i68jrqj1.Collaborator>>(
              jsonSerialization['collaborators'],
            ),
    );
  }

  _i4k802s0.CollaboratorsEventKind kind;

  /// A list's: under From GitHub first, by their logins, then under Added
  /// by you, in the order you added them.
  List<_i68jrqj1.Collaborator>? collaborators;

  /// Returns a shallow copy of this [CollaboratorsEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  CollaboratorsEvent copyWith({
    _i4k802s0.CollaboratorsEventKind? kind,
    List<_i68jrqj1.Collaborator>? collaborators =
        const _isc.$UndefinedList<_i68jrqj1.Collaborator>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'CollaboratorsEvent',
      'kind': kind.toJson(),
      if (collaborators != null)
        'collaborators': collaborators?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'CollaboratorsEvent',
      'kind': kind.toJson(),
      if (collaborators != null)
        'collaborators': collaborators?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _CollaboratorsEventImpl extends CollaboratorsEvent {
  _CollaboratorsEventImpl({
    required _i4k802s0.CollaboratorsEventKind kind,
    List<_i68jrqj1.Collaborator>? collaborators,
  }) : super._(
         kind: kind,
         collaborators: collaborators,
       );

  /// Returns a shallow copy of this [CollaboratorsEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  CollaboratorsEvent copyWith({
    _i4k802s0.CollaboratorsEventKind? kind,
    List<_i68jrqj1.Collaborator>? collaborators =
        const _isc.$UndefinedList<_i68jrqj1.Collaborator>(),
  }) {
    return CollaboratorsEvent(
      kind: kind ?? this.kind,
      collaborators: collaborators is _isc.UndefinedSentinel
          ? this.collaborators?.map((e0) => e0.copyWith()).toList()
          : collaborators,
    );
  }
}
