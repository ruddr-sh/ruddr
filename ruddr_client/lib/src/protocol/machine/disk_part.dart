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
import '../machine/disk_part_kind.dart' as _itndgo11;

/// One part of a worktree on the disk, by kind (S163; machine.md, A
/// worktree's parts), in bytes. Only a part with something in it is sent.
abstract class DiskPart
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DiskPart._({
    required this.kind,
    required this.size,
    required this.names,
    required this.count,
  });

  factory DiskPart({
    required _itndgo11.DiskPartKind kind,
    required int size,
    required List<String> names,
    required int count,
  }) = _DiskPartImpl;

  factory DiskPart.fromJson(Map<String, dynamic> jsonSerialization) {
    return DiskPart(
      kind: _itndgo11.DiskPartKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      size: jsonSerialization['size'] as int,
      names: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['names'],
      ),
      count: jsonSerialization['count'] as int,
    );
  }

  _itndgo11.DiskPartKind kind;

  /// What it holds, in bytes.
  int size;

  /// The folders and files found of it, by name, the biggest first, as
  /// `node_modules` and `.venv`, or `.fidelity` for the scratch, `.git`
  /// for the git history; none for the source.
  List<String> names;

  /// How many were found of them: for the scratch, the folders in it.
  int count;

  /// Returns a shallow copy of this [DiskPart]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DiskPart copyWith({
    _itndgo11.DiskPartKind? kind,
    int? size,
    List<String>? names,
    int? count,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DiskPart',
      'kind': kind.toJson(),
      'size': size,
      'names': names.toJson(),
      'count': count,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DiskPart',
      'kind': kind.toJson(),
      'size': size,
      'names': names.toJson(),
      'count': count,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _DiskPartImpl extends DiskPart {
  _DiskPartImpl({
    required _itndgo11.DiskPartKind kind,
    required int size,
    required List<String> names,
    required int count,
  }) : super._(
         kind: kind,
         size: size,
         names: names,
         count: count,
       );

  /// Returns a shallow copy of this [DiskPart]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DiskPart copyWith({
    _itndgo11.DiskPartKind? kind,
    int? size,
    List<String>? names,
    int? count,
  }) {
    return DiskPart(
      kind: kind ?? this.kind,
      size: size ?? this.size,
      names: names ?? this.names.map((e0) => e0).toList(),
      count: count ?? this.count,
    );
  }
}
