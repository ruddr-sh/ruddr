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

/// A folder of a row of a project's work (S130), as its row names it.
abstract class WorkFolder
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  WorkFolder._({
    required this.name,
    required this.branch,
    required this.uncommitted,
  });

  factory WorkFolder({
    required String name,
    required String branch,
    required bool uncommitted,
  }) = _WorkFolderImpl;

  factory WorkFolder.fromJson(Map<String, dynamic> jsonSerialization) {
    return WorkFolder(
      name: jsonSerialization['name'] as String,
      branch: jsonSerialization['branch'] as String,
      uncommitted: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['uncommitted'],
      ),
    );
  }

  /// Its own name, as `kestrel-optimizer`, and its branch.
  String name;

  String branch;

  /// Whether it holds changes not committed yet.
  bool uncommitted;

  /// Returns a shallow copy of this [WorkFolder]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  WorkFolder copyWith({
    String? name,
    String? branch,
    bool? uncommitted,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorkFolder',
      'name': name,
      'branch': branch,
      'uncommitted': uncommitted,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WorkFolder',
      'name': name,
      'branch': branch,
      'uncommitted': uncommitted,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _WorkFolderImpl extends WorkFolder {
  _WorkFolderImpl({
    required String name,
    required String branch,
    required bool uncommitted,
  }) : super._(
         name: name,
         branch: branch,
         uncommitted: uncommitted,
       );

  /// Returns a shallow copy of this [WorkFolder]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  WorkFolder copyWith({
    String? name,
    String? branch,
    bool? uncommitted,
  }) {
    return WorkFolder(
      name: name ?? this.name,
      branch: branch ?? this.branch,
      uncommitted: uncommitted ?? this.uncommitted,
    );
  }
}
