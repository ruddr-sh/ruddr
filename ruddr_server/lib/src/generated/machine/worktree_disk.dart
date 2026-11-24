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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
import '../machine/disk_part.dart' as _iorbifm5;

/// One of a project's worktrees on the disk (S144).
abstract class WorktreeDisk
    implements _is.SerializableModel, _is.ProtocolSerialization {
  WorktreeDisk._({
    required this.path,
    this.branch,
    this.size,
    this.parts,
    this.usedAt,
  });

  factory WorktreeDisk({
    required String path,
    String? branch,
    int? size,
    List<_iorbifm5.DiskPart>? parts,
    DateTime? usedAt,
  }) = _WorktreeDiskImpl;

  factory WorktreeDisk.fromJson(Map<String, dynamic> jsonSerialization) {
    return WorktreeDisk(
      path: jsonSerialization['path'] as String,
      branch: jsonSerialization['branch'] as String?,
      size: jsonSerialization['size'] as int?,
      parts: jsonSerialization['parts'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_iorbifm5.DiskPart>>(
              jsonSerialization['parts'],
            ),
      usedAt: jsonSerialization['usedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['usedAt']),
    );
  }

  /// Its folder, absolute.
  String path;

  /// Its branch, such as `cloud`; null for one detached.
  String? branch;

  /// What it holds, less any worktree or checkout inside it, in bytes;
  /// null when it couldn't be measured.
  int? size;

  /// What it holds, by kind (S163): its scratch, build outputs, tool
  /// caches, source and the rest git ignores, each without what's inside
  /// of another worktree or checkout; null when it couldn't be split, as
  /// for a folder git can't read.
  List<_iorbifm5.DiskPart>? parts;

  /// When it was last used (S163): the newest change of its files and
  /// folders, as the walk read it, or of its HEAD, as its reflog says,
  /// whichever came last; null when neither could be read.
  DateTime? usedAt;

  /// Returns a shallow copy of this [WorktreeDisk]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  WorktreeDisk copyWith({
    String? path,
    String? branch,
    int? size,
    List<_iorbifm5.DiskPart>? parts =
        const _is.$UndefinedList<_iorbifm5.DiskPart>(),
    DateTime? usedAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorktreeDisk',
      'path': path,
      if (branch != null) 'branch': branch,
      if (size != null) 'size': size,
      if (parts != null) 'parts': parts?.toJson(valueToJson: (v) => v.toJson()),
      if (usedAt != null) 'usedAt': usedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WorktreeDisk',
      'path': path,
      if (branch != null) 'branch': branch,
      if (size != null) 'size': size,
      if (parts != null)
        'parts': parts?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (usedAt != null) 'usedAt': usedAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _WorktreeDiskImpl extends WorktreeDisk {
  _WorktreeDiskImpl({
    required String path,
    String? branch,
    int? size,
    List<_iorbifm5.DiskPart>? parts,
    DateTime? usedAt,
  }) : super._(
         path: path,
         branch: branch,
         size: size,
         parts: parts,
         usedAt: usedAt,
       );

  /// Returns a shallow copy of this [WorktreeDisk]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  WorktreeDisk copyWith({
    String? path,
    Object? branch = _Undefined,
    Object? size = _Undefined,
    List<_iorbifm5.DiskPart>? parts =
        const _is.$UndefinedList<_iorbifm5.DiskPart>(),
    DateTime? usedAt = const _is.$UndefinedDateTime(),
  }) {
    return WorktreeDisk(
      path: path ?? this.path,
      branch: branch is String? ? branch : this.branch,
      size: size is int? ? size : this.size,
      parts: parts is _is.UndefinedSentinel
          ? this.parts?.map((e0) => e0.copyWith()).toList()
          : parts,
      usedAt: usedAt is _is.UndefinedSentinel ? this.usedAt : usedAt,
    );
  }
}
