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
import '../files/files_file_event_kind.dart' as _i7t8gib5;

/// What the stream of a file a screen has open tells of it (A625).
abstract class FilesFileEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FilesFileEvent._({
    required this.kind,
    this.hash,
  });

  factory FilesFileEvent({
    required _i7t8gib5.FilesFileEventKind kind,
    String? hash,
  }) = _FilesFileEventImpl;

  factory FilesFileEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return FilesFileEvent(
      kind: _i7t8gib5.FilesFileEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      hash: jsonSerialization['hash'] as String?,
    );
  }

  _i7t8gib5.FilesFileEventKind kind;

  /// Its text's hash as it stands ([FilesFile.hash]), for
  /// [FilesFileEventKind.text]; none for a binary file or a big one, which
  /// has no text.
  String? hash;

  /// Returns a shallow copy of this [FilesFileEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FilesFileEvent copyWith({
    _i7t8gib5.FilesFileEventKind? kind,
    String? hash,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FilesFileEvent',
      'kind': kind.toJson(),
      if (hash != null) 'hash': hash,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FilesFileEvent',
      'kind': kind.toJson(),
      if (hash != null) 'hash': hash,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _FilesFileEventImpl extends FilesFileEvent {
  _FilesFileEventImpl({
    required _i7t8gib5.FilesFileEventKind kind,
    String? hash,
  }) : super._(
         kind: kind,
         hash: hash,
       );

  /// Returns a shallow copy of this [FilesFileEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FilesFileEvent copyWith({
    _i7t8gib5.FilesFileEventKind? kind,
    Object? hash = _Undefined,
  }) {
    return FilesFileEvent(
      kind: kind ?? this.kind,
      hash: hash is String? ? hash : this.hash,
    );
  }
}
