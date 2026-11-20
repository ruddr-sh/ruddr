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

/// A line of a worktree's file holding the words Files' Find looked for
/// (S132), as `git grep` found it.
abstract class FilesMatch
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FilesMatch._({
    required this.path,
    required this.line,
    required this.text,
  });

  factory FilesMatch({
    required String path,
    required int line,
    required String text,
  }) = _FilesMatchImpl;

  factory FilesMatch.fromJson(Map<String, dynamic> jsonSerialization) {
    return FilesMatch(
      path: jsonSerialization['path'] as String,
      line: jsonSerialization['line'] as int,
      text: jsonSerialization['text'] as String,
    );
  }

  /// Its file, from the worktree's top, and its number there, from 1.
  String path;

  int line;

  /// Its text, cut at 500 characters.
  String text;

  /// Returns a shallow copy of this [FilesMatch]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FilesMatch copyWith({
    String? path,
    int? line,
    String? text,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FilesMatch',
      'path': path,
      'line': line,
      'text': text,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FilesMatch',
      'path': path,
      'line': line,
      'text': text,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _FilesMatchImpl extends FilesMatch {
  _FilesMatchImpl({
    required String path,
    required int line,
    required String text,
  }) : super._(
         path: path,
         line: line,
         text: text,
       );

  /// Returns a shallow copy of this [FilesMatch]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FilesMatch copyWith({
    String? path,
    int? line,
    String? text,
  }) {
    return FilesMatch(
      path: path ?? this.path,
      line: line ?? this.line,
      text: text ?? this.text,
    );
  }
}
