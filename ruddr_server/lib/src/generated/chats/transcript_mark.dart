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
import 'package:serverpod/serverpod.dart' as _is;

/// One of a chat's transcripts as its row's reads found it (S301;
/// ChatRowRead): its path, its size then, which tells whether it was
/// written anew since, and the offset of the first line they didn't
/// reach, where the next read starts.
abstract class TranscriptMark
    implements _is.SerializableModel, _is.ProtocolSerialization {
  TranscriptMark._({
    required this.path,
    required this.size,
    required this.readTo,
  });

  factory TranscriptMark({
    required String path,
    required int size,
    required int readTo,
  }) = _TranscriptMarkImpl;

  factory TranscriptMark.fromJson(Map<String, dynamic> jsonSerialization) {
    return TranscriptMark(
      path: jsonSerialization['path'] as String,
      size: jsonSerialization['size'] as int,
      readTo: jsonSerialization['readTo'] as int,
    );
  }

  String path;

  int size;

  int readTo;

  /// Returns a shallow copy of this [TranscriptMark]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  TranscriptMark copyWith({
    String? path,
    int? size,
    int? readTo,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TranscriptMark',
      'path': path,
      'size': size,
      'readTo': readTo,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _TranscriptMarkImpl extends TranscriptMark {
  _TranscriptMarkImpl({
    required String path,
    required int size,
    required int readTo,
  }) : super._(
         path: path,
         size: size,
         readTo: readTo,
       );

  /// Returns a shallow copy of this [TranscriptMark]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  TranscriptMark copyWith({
    String? path,
    int? size,
    int? readTo,
  }) {
    return TranscriptMark(
      path: path ?? this.path,
      size: size ?? this.size,
      readTo: readTo ?? this.readTo,
    );
  }
}
