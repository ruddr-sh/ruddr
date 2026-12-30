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

/// Where a link in a Markdown file of a worktree leads as it stands now
/// (A731), as `files.linked` finds it.
abstract class FilesLinked
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FilesLinked._({
    required this.path,
    this.heading,
  });

  factory FilesLinked({
    required String path,
    String? heading,
  }) = _FilesLinkedImpl;

  factory FilesLinked.fromJson(Map<String, dynamic> jsonSerialization) {
    return FilesLinked(
      path: jsonSerialization['path'] as String,
      heading: jsonSerialization['heading'] as String?,
    );
  }

  /// The file's path from the worktree's top.
  String path;

  /// The heading it names, as its anchor is written; null for none.
  String? heading;

  /// Returns a shallow copy of this [FilesLinked]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FilesLinked copyWith({
    String? path,
    String? heading,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FilesLinked',
      'path': path,
      if (heading != null) 'heading': heading,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FilesLinked',
      'path': path,
      if (heading != null) 'heading': heading,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _FilesLinkedImpl extends FilesLinked {
  _FilesLinkedImpl({
    required String path,
    String? heading,
  }) : super._(
         path: path,
         heading: heading,
       );

  /// Returns a shallow copy of this [FilesLinked]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FilesLinked copyWith({
    String? path,
    Object? heading = _Undefined,
  }) {
    return FilesLinked(
      path: path ?? this.path,
      heading: heading is String? ? heading : this.heading,
    );
  }
}
