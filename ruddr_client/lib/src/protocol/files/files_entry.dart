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

/// What a folder of a worktree holds, as Files' tree lists it (S132): a
/// folder of it, or a file git tracks or doesn't ignore.
abstract class FilesEntry
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FilesEntry._({
    required this.name,
    required this.path,
    required this.folder,
  });

  factory FilesEntry({
    required String name,
    required String path,
    required bool folder,
  }) = _FilesEntryImpl;

  factory FilesEntry.fromJson(Map<String, dynamic> jsonSerialization) {
    return FilesEntry(
      name: jsonSerialization['name'] as String,
      path: jsonSerialization['path'] as String,
      folder: _isc.BoolJsonExtension.fromJson(jsonSerialization['folder']),
    );
  }

  /// Its own name, and its path from the worktree's top.
  String name;

  String path;

  /// Whether it's a folder, which [FilesService.tree] opens.
  bool folder;

  /// Returns a shallow copy of this [FilesEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FilesEntry copyWith({
    String? name,
    String? path,
    bool? folder,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FilesEntry',
      'name': name,
      'path': path,
      'folder': folder,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FilesEntry',
      'name': name,
      'path': path,
      'folder': folder,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _FilesEntryImpl extends FilesEntry {
  _FilesEntryImpl({
    required String name,
    required String path,
    required bool folder,
  }) : super._(
         name: name,
         path: path,
         folder: folder,
       );

  /// Returns a shallow copy of this [FilesEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FilesEntry copyWith({
    String? name,
    String? path,
    bool? folder,
  }) {
    return FilesEntry(
      name: name ?? this.name,
      path: path ?? this.path,
      folder: folder ?? this.folder,
    );
  }
}
