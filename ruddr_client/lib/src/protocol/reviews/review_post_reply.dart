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

/// A reply on a GitHub thread that a Post review sends after its review
/// (S258; github.md, What Post sends): your draft in that thread.
abstract class ReviewPostReply
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewPostReply._({
    required this.note,
    this.draft,
    required this.to,
    required this.path,
    this.line,
    required this.body,
  });

  factory ReviewPostReply({
    required String note,
    String? draft,
    required int to,
    required String path,
    int? line,
    required String body,
  }) = _ReviewPostReplyImpl;

  factory ReviewPostReply.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewPostReply(
      note: jsonSerialization['note'] as String,
      draft: jsonSerialization['draft'] as String?,
      to: jsonSerialization['to'] as int,
      path: jsonSerialization['path'] as String,
      line: jsonSerialization['line'] as int?,
      body: jsonSerialization['body'] as String,
    );
  }

  /// Its thread in the review's page, by its note's id, as `n3`.
  String note;

  /// Its draft's own entry in that thread, by its id, as `n5`, whose words
  /// [body] are (A724).
  String? draft;

  /// The GitHub thread it answers, by its first comment's id.
  int to;

  /// The thread's file and its last line at the PR's head; null for one
  /// outdated or on the whole file.
  String path;

  int? line;

  /// Its Markdown.
  String body;

  /// Returns a shallow copy of this [ReviewPostReply]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewPostReply copyWith({
    String? note,
    String? draft,
    int? to,
    String? path,
    int? line,
    String? body,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewPostReply',
      'note': note,
      if (draft != null) 'draft': draft,
      'to': to,
      'path': path,
      if (line != null) 'line': line,
      'body': body,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewPostReply',
      'note': note,
      if (draft != null) 'draft': draft,
      'to': to,
      'path': path,
      if (line != null) 'line': line,
      'body': body,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewPostReplyImpl extends ReviewPostReply {
  _ReviewPostReplyImpl({
    required String note,
    String? draft,
    required int to,
    required String path,
    int? line,
    required String body,
  }) : super._(
         note: note,
         draft: draft,
         to: to,
         path: path,
         line: line,
         body: body,
       );

  /// Returns a shallow copy of this [ReviewPostReply]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewPostReply copyWith({
    String? note,
    Object? draft = _Undefined,
    int? to,
    String? path,
    Object? line = _Undefined,
    String? body,
  }) {
    return ReviewPostReply(
      note: note ?? this.note,
      draft: draft is String? ? draft : this.draft,
      to: to ?? this.to,
      path: path ?? this.path,
      line: line is int? ? line : this.line,
      body: body ?? this.body,
    );
  }
}
