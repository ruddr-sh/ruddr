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

/// Where a file that words name is (S741; files.named), as files.file
/// takes it.
abstract class NamedPlace
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  NamedPlace._({
    required this.projectId,
    required this.worktree,
    required this.path,
  });

  factory NamedPlace({
    required int projectId,
    required String worktree,
    required String path,
  }) = _NamedPlaceImpl;

  factory NamedPlace.fromJson(Map<String, dynamic> jsonSerialization) {
    return NamedPlace(
      projectId: jsonSerialization['projectId'] as int,
      worktree: jsonSerialization['worktree'] as String,
      path: jsonSerialization['path'] as String,
    );
  }

  /// Its project: its chat's, or another of yours, whose folder a link or
  /// a full path leads into.
  int projectId;

  /// Its worktree, by its full path, and its path from that one's top.
  String worktree;

  String path;

  /// Returns a shallow copy of this [NamedPlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  NamedPlace copyWith({
    int? projectId,
    String? worktree,
    String? path,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'NamedPlace',
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'NamedPlace',
      'projectId': projectId,
      'worktree': worktree,
      'path': path,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _NamedPlaceImpl extends NamedPlace {
  _NamedPlaceImpl({
    required int projectId,
    required String worktree,
    required String path,
  }) : super._(
         projectId: projectId,
         worktree: worktree,
         path: path,
       );

  /// Returns a shallow copy of this [NamedPlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  NamedPlace copyWith({
    int? projectId,
    String? worktree,
    String? path,
  }) {
    return NamedPlace(
      projectId: projectId ?? this.projectId,
      worktree: worktree ?? this.worktree,
      path: path ?? this.path,
    );
  }
}
