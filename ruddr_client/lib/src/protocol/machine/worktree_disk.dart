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

/// One of a project's worktrees on the disk (S144).
abstract class WorktreeDisk
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  WorktreeDisk._({
    required this.path,
    this.branch,
    this.size,
  });

  factory WorktreeDisk({
    required String path,
    String? branch,
    int? size,
  }) = _WorktreeDiskImpl;

  factory WorktreeDisk.fromJson(Map<String, dynamic> jsonSerialization) {
    return WorktreeDisk(
      path: jsonSerialization['path'] as String,
      branch: jsonSerialization['branch'] as String?,
      size: jsonSerialization['size'] as int?,
    );
  }

  /// Its folder, absolute.
  String path;

  /// Its branch, such as `cloud`; null for one detached.
  String? branch;

  /// What it holds, less any worktree or checkout inside it, in bytes;
  /// null when it couldn't be measured.
  int? size;

  /// Returns a shallow copy of this [WorktreeDisk]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  WorktreeDisk copyWith({
    String? path,
    String? branch,
    int? size,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorktreeDisk',
      'path': path,
      if (branch != null) 'branch': branch,
      if (size != null) 'size': size,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WorktreeDisk',
      'path': path,
      if (branch != null) 'branch': branch,
      if (size != null) 'size': size,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _WorktreeDiskImpl extends WorktreeDisk {
  _WorktreeDiskImpl({
    required String path,
    String? branch,
    int? size,
  }) : super._(
         path: path,
         branch: branch,
         size: size,
       );

  /// Returns a shallow copy of this [WorktreeDisk]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  WorktreeDisk copyWith({
    String? path,
    Object? branch = _Undefined,
    Object? size = _Undefined,
  }) {
    return WorktreeDisk(
      path: path ?? this.path,
      branch: branch is String? ? branch : this.branch,
      size: size is int? ? size : this.size,
    );
  }
}
