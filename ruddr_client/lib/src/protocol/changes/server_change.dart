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

/// A change of the server's, as its install baked it (S90; the changelog,
/// design/changelog/index.html): an entry of `changelog.d` that landed
/// with the server or the client, as `tool/changelog.dart bake --for
/// server` gives it.
abstract class ServerChange
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ServerChange._({
    required this.file,
    required this.unit,
    required this.type,
    required this.text,
    this.commit,
    this.at,
    this.only,
    this.version,
  });

  factory ServerChange({
    required String file,
    required String unit,
    required String type,
    required String text,
    String? commit,
    DateTime? at,
    String? only,
    String? version,
  }) = _ServerChangeImpl;

  factory ServerChange.fromJson(Map<String, dynamic> jsonSerialization) {
    return ServerChange(
      file: jsonSerialization['file'] as String,
      unit: jsonSerialization['unit'] as String,
      type: jsonSerialization['type'] as String,
      text: jsonSerialization['text'] as String,
      commit: jsonSerialization['commit'] as String?,
      at: jsonSerialization['at'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      only: jsonSerialization['only'] as String?,
      version: jsonSerialization['version'] as String?,
    );
  }

  /// Its entry file in `changelog.d`, as `20261112192552-S88.md`.
  String file;

  /// The unit its file names, as `S88`.
  String unit;

  /// Its type, as the entry writes it: `feat`, `fix`, `perf`,
  /// `refactor`, `docs` or `chore`.
  String type;

  /// Its words, one sentence.
  String text;

  /// The commit that added its file, and when, in UTC; null for a file
  /// the install found not committed yet.
  String? commit;

  DateTime? at;

  /// Where its entry says it shows alone (S593): `phone`, `desktop`,
  /// `windows`, `macOS` or `linux`. Null for one that shows everywhere, and
  /// from a server from before it said.
  String? only;

  /// The version of `CHANGELOG.md` that holds it; null while its file is
  /// pending (L282).
  String? version;

  /// Returns a shallow copy of this [ServerChange]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ServerChange copyWith({
    String? file,
    String? unit,
    String? type,
    String? text,
    String? commit,
    DateTime? at = const _isc.$UndefinedDateTime(),
    String? only,
    String? version,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ServerChange',
      'file': file,
      'unit': unit,
      'type': type,
      'text': text,
      if (commit != null) 'commit': commit,
      if (at != null) 'at': at?.toJson(),
      if (only != null) 'only': only,
      if (version != null) 'version': version,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ServerChange',
      'file': file,
      'unit': unit,
      'type': type,
      'text': text,
      if (commit != null) 'commit': commit,
      if (at != null) 'at': at?.toJson(),
      if (only != null) 'only': only,
      if (version != null) 'version': version,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ServerChangeImpl extends ServerChange {
  _ServerChangeImpl({
    required String file,
    required String unit,
    required String type,
    required String text,
    String? commit,
    DateTime? at,
    String? only,
    String? version,
  }) : super._(
         file: file,
         unit: unit,
         type: type,
         text: text,
         commit: commit,
         at: at,
         only: only,
         version: version,
       );

  /// Returns a shallow copy of this [ServerChange]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ServerChange copyWith({
    String? file,
    String? unit,
    String? type,
    String? text,
    Object? commit = _Undefined,
    DateTime? at = const _isc.$UndefinedDateTime(),
    Object? only = _Undefined,
    Object? version = _Undefined,
  }) {
    return ServerChange(
      file: file ?? this.file,
      unit: unit ?? this.unit,
      type: type ?? this.type,
      text: text ?? this.text,
      commit: commit is String? ? commit : this.commit,
      at: at is _isc.UndefinedSentinel ? this.at : at,
      only: only is String? ? only : this.only,
      version: version is String? ? version : this.version,
    );
  }
}
