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
import '../changes/server_change.dart' as _i43113yz;

/// The server's build and its changes, as its install baked them into
/// its bundle (S90; `changes.list`).
abstract class ServerChanges
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ServerChanges._({
    required this.build,
    this.buildNumber,
    this.version,
    required this.changes,
    this.mark,
    bool? asHeld,
  }) : asHeld = asHeld ?? false;

  factory ServerChanges({
    required String build,
    int? buildNumber,
    String? version,
    required List<_i43113yz.ServerChange> changes,
    String? mark,
    bool? asHeld,
  }) = _ServerChangesImpl;

  factory ServerChanges.fromJson(Map<String, dynamic> jsonSerialization) {
    return ServerChanges(
      build: jsonSerialization['build'] as String,
      buildNumber: jsonSerialization['buildNumber'] as int?,
      version: jsonSerialization['version'] as String?,
      changes: _iiuo4gst.Protocol().deserialize<List<_i43113yz.ServerChange>>(
        jsonSerialization['changes'],
      ),
      mark: jsonSerialization['mark'] as String?,
      asHeld: jsonSerialization['asHeld'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['asHeld']),
    );
  }

  /// The commit the server was installed from; empty for a bundle built
  /// without git.
  String build;

  /// The build's number: the commits in its history, `git rev-list
  /// --count`, as an install's build number counts them, so a later build
  /// has a larger one (S282). Null for a bundle from before it was baked,
  /// or built without git.
  int? buildNumber;

  /// Its version, the newest of `CHANGELOG.md` its changes carry (S590):
  /// a release's, or an install's, as `1.1.0-14`. Null with none, and from
  /// a server from before it said.
  String? version;

  /// Its changes, the newest landing first, one not committed yet before
  /// them all; none for an app that holds them ([asHeld]).
  List<_i43113yz.ServerChange> changes;

  /// Their mark (A461), which the app keeps with them and gives back as it
  /// asks again: only the server that made it reads it, since it started.
  /// Null from a server from before it gave one.
  String? mark;

  /// Whether they stand as the app that asked holds them, as the mark it
  /// gave says: they don't come again, and the app keeps its own.
  bool asHeld;

  /// Returns a shallow copy of this [ServerChanges]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ServerChanges copyWith({
    String? build,
    int? buildNumber,
    String? version,
    List<_i43113yz.ServerChange>? changes,
    String? mark,
    bool? asHeld,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ServerChanges',
      'build': build,
      if (buildNumber != null) 'buildNumber': buildNumber,
      if (version != null) 'version': version,
      'changes': changes.toJson(valueToJson: (v) => v.toJson()),
      if (mark != null) 'mark': mark,
      'asHeld': asHeld,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ServerChanges',
      'build': build,
      if (buildNumber != null) 'buildNumber': buildNumber,
      if (version != null) 'version': version,
      'changes': changes.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (mark != null) 'mark': mark,
      'asHeld': asHeld,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ServerChangesImpl extends ServerChanges {
  _ServerChangesImpl({
    required String build,
    int? buildNumber,
    String? version,
    required List<_i43113yz.ServerChange> changes,
    String? mark,
    bool? asHeld,
  }) : super._(
         build: build,
         buildNumber: buildNumber,
         version: version,
         changes: changes,
         mark: mark,
         asHeld: asHeld,
       );

  /// Returns a shallow copy of this [ServerChanges]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ServerChanges copyWith({
    String? build,
    Object? buildNumber = _Undefined,
    Object? version = _Undefined,
    List<_i43113yz.ServerChange>? changes,
    Object? mark = _Undefined,
    bool? asHeld,
  }) {
    return ServerChanges(
      build: build ?? this.build,
      buildNumber: buildNumber is int? ? buildNumber : this.buildNumber,
      version: version is String? ? version : this.version,
      changes: changes ?? this.changes.map((e0) => e0.copyWith()).toList(),
      mark: mark is String? ? mark : this.mark,
      asHeld: asHeld ?? this.asHeld,
    );
  }
}
