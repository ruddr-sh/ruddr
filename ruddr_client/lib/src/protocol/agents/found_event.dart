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
import '../agents/found_event_kind.dart' as _ir8ysy1x;
import '../agents/found_repository.dart' as _idsqtz9e;

/// What `agents.watchFound` streams of Bring in's list (S174; SPEC
/// §12.1): all of it as the server keeps it first, as last read, then all
/// of it again each time it changes: a newer read finds it otherwise, or a
/// session that starts coming in leaves it; and once the read the watch
/// started ended, that it did.
abstract class FoundEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FoundEvent._({
    required this.kind,
    this.repositories,
  });

  factory FoundEvent({
    required _ir8ysy1x.FoundEventKind kind,
    List<_idsqtz9e.FoundRepository>? repositories,
  }) = _FoundEventImpl;

  factory FoundEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return FoundEvent(
      kind: _ir8ysy1x.FoundEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      repositories: jsonSerialization['repositories'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_idsqtz9e.FoundRepository>>(
              jsonSerialization['repositories'],
            ),
    );
  }

  _ir8ysy1x.FoundEventKind kind;

  /// A snapshot's and a change's: every repository and its sessions no
  /// chat holds, as `agents.found` answers them.
  List<_idsqtz9e.FoundRepository>? repositories;

  /// Returns a shallow copy of this [FoundEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FoundEvent copyWith({
    _ir8ysy1x.FoundEventKind? kind,
    List<_idsqtz9e.FoundRepository>? repositories =
        const _isc.$UndefinedList<_idsqtz9e.FoundRepository>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FoundEvent',
      'kind': kind.toJson(),
      if (repositories != null)
        'repositories': repositories?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FoundEvent',
      'kind': kind.toJson(),
      if (repositories != null)
        'repositories': repositories?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _FoundEventImpl extends FoundEvent {
  _FoundEventImpl({
    required _ir8ysy1x.FoundEventKind kind,
    List<_idsqtz9e.FoundRepository>? repositories,
  }) : super._(
         kind: kind,
         repositories: repositories,
       );

  /// Returns a shallow copy of this [FoundEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FoundEvent copyWith({
    _ir8ysy1x.FoundEventKind? kind,
    List<_idsqtz9e.FoundRepository>? repositories =
        const _isc.$UndefinedList<_idsqtz9e.FoundRepository>(),
  }) {
    return FoundEvent(
      kind: kind ?? this.kind,
      repositories: repositories is _isc.UndefinedSentinel
          ? this.repositories?.map((e0) => e0.copyWith()).toList()
          : repositories,
    );
  }
}
