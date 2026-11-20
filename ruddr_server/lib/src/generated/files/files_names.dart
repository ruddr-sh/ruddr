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

/// The files of a worktree found by their names (S132; Files' Find).
abstract class FilesNames
    implements _is.SerializableModel, _is.ProtocolSerialization {
  FilesNames._({
    required this.paths,
    required this.more,
  });

  factory FilesNames({
    required List<String> paths,
    required bool more,
  }) = _FilesNamesImpl;

  factory FilesNames.fromJson(Map<String, dynamic> jsonSerialization) {
    return FilesNames(
      paths: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['paths'],
      ),
      more: _is.BoolJsonExtension.fromJson(jsonSerialization['more']),
    );
  }

  /// Each by its path from the worktree's top, the closest first: its
  /// name the words, then starting with them, then holding them.
  List<String> paths;

  /// Whether more were found than these.
  bool more;

  /// Returns a shallow copy of this [FilesNames]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  FilesNames copyWith({
    List<String>? paths,
    bool? more,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FilesNames',
      'paths': paths.toJson(),
      'more': more,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FilesNames',
      'paths': paths.toJson(),
      'more': more,
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _FilesNamesImpl extends FilesNames {
  _FilesNamesImpl({
    required List<String> paths,
    required bool more,
  }) : super._(
         paths: paths,
         more: more,
       );

  /// Returns a shallow copy of this [FilesNames]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  FilesNames copyWith({
    List<String>? paths,
    bool? more,
  }) {
    return FilesNames(
      paths: paths ?? this.paths.map((e0) => e0).toList(),
      more: more ?? this.more,
    );
  }
}
