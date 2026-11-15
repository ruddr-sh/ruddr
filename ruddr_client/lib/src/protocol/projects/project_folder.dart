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

/// A folder New project offers (S106; agents.md, A project of your own): a
/// repository on this machine with no project yet, as Bring in finds it.
abstract class ProjectFolder
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ProjectFolder._({
    required this.name,
    required this.folder,
  });

  factory ProjectFolder({
    required String name,
    required String folder,
  }) = _ProjectFolderImpl;

  factory ProjectFolder.fromJson(Map<String, dynamic> jsonSerialization) {
    return ProjectFolder(
      name: jsonSerialization['name'] as String,
      folder: jsonSerialization['folder'] as String,
    );
  }

  /// Its folder's name.
  String name;

  /// Its folder, absolute: its main worktree's top.
  String folder;

  /// Returns a shallow copy of this [ProjectFolder]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ProjectFolder copyWith({
    String? name,
    String? folder,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProjectFolder',
      'name': name,
      'folder': folder,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProjectFolder',
      'name': name,
      'folder': folder,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ProjectFolderImpl extends ProjectFolder {
  _ProjectFolderImpl({
    required String name,
    required String folder,
  }) : super._(
         name: name,
         folder: folder,
       );

  /// Returns a shallow copy of this [ProjectFolder]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ProjectFolder copyWith({
    String? name,
    String? folder,
  }) {
    return ProjectFolder(
      name: name ?? this.name,
      folder: folder ?? this.folder,
    );
  }
}
