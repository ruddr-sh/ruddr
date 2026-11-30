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
import '../reviews/review_side.dart' as _ixl038y9;

/// A comment on lines that a Post review sends (S258; github.md, Post
/// shows what leaves: "Each comment shows its file and line, then its
/// text"): one of your review begun on GitHub, or your draft in Ruddr.
abstract class ReviewPostComment
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewPostComment._({
    this.id,
    this.note,
    required this.path,
    this.line,
    this.startLine,
    required this.side,
    required this.body,
    this.touched,
    this.moved,
  });

  factory ReviewPostComment({
    int? id,
    String? note,
    required String path,
    int? line,
    int? startLine,
    required _ixl038y9.ReviewSide side,
    required String body,
    bool? touched,
    bool? moved,
  }) = _ReviewPostCommentImpl;

  factory ReviewPostComment.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewPostComment(
      id: jsonSerialization['id'] as int?,
      note: jsonSerialization['note'] as String?,
      path: jsonSerialization['path'] as String,
      line: jsonSerialization['line'] as int?,
      startLine: jsonSerialization['startLine'] as int?,
      side: _ixl038y9.ReviewSide.fromJson(
        (jsonSerialization['side'] as String),
      ),
      body: jsonSerialization['body'] as String,
      touched: jsonSerialization['touched'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['touched']),
      moved: jsonSerialization['moved'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['moved']),
    );
  }

  /// One of your review begun on GitHub: its id there; null for a draft
  /// of yours in Ruddr.
  int? id;

  /// A draft in Ruddr: its thread in the review's page, by its note's id,
  /// as `n3`; null for one on GitHub.
  String? note;

  /// Its file, from the repository's top, and its lines there: its last,
  /// and its first when it spans several; null for one on the whole file.
  String path;

  int? line;

  int? startLine;

  _ixl038y9.ReviewSide side;

  /// Its Markdown.
  String body;

  /// On Post's sheet: whether a commit past the one its review lands on
  /// changes its file.
  bool? touched;

  /// On Post's sheet, a draft's: whether its lines changed between the
  /// older commit it was written on and the one its review lands on,
  /// which stops Post until it's written again.
  bool? moved;

  /// Returns a shallow copy of this [ReviewPostComment]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewPostComment copyWith({
    int? id,
    String? note,
    String? path,
    int? line,
    int? startLine,
    _ixl038y9.ReviewSide? side,
    String? body,
    bool? touched,
    bool? moved,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewPostComment',
      if (id != null) 'id': id,
      if (note != null) 'note': note,
      'path': path,
      if (line != null) 'line': line,
      if (startLine != null) 'startLine': startLine,
      'side': side.toJson(),
      'body': body,
      if (touched != null) 'touched': touched,
      if (moved != null) 'moved': moved,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewPostComment',
      if (id != null) 'id': id,
      if (note != null) 'note': note,
      'path': path,
      if (line != null) 'line': line,
      if (startLine != null) 'startLine': startLine,
      'side': side.toJson(),
      'body': body,
      if (touched != null) 'touched': touched,
      if (moved != null) 'moved': moved,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewPostCommentImpl extends ReviewPostComment {
  _ReviewPostCommentImpl({
    int? id,
    String? note,
    required String path,
    int? line,
    int? startLine,
    required _ixl038y9.ReviewSide side,
    required String body,
    bool? touched,
    bool? moved,
  }) : super._(
         id: id,
         note: note,
         path: path,
         line: line,
         startLine: startLine,
         side: side,
         body: body,
         touched: touched,
         moved: moved,
       );

  /// Returns a shallow copy of this [ReviewPostComment]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewPostComment copyWith({
    Object? id = _Undefined,
    Object? note = _Undefined,
    String? path,
    Object? line = _Undefined,
    Object? startLine = _Undefined,
    _ixl038y9.ReviewSide? side,
    String? body,
    Object? touched = _Undefined,
    Object? moved = _Undefined,
  }) {
    return ReviewPostComment(
      id: id is int? ? id : this.id,
      note: note is String? ? note : this.note,
      path: path ?? this.path,
      line: line is int? ? line : this.line,
      startLine: startLine is int? ? startLine : this.startLine,
      side: side ?? this.side,
      body: body ?? this.body,
      touched: touched is bool? ? touched : this.touched,
      moved: moved is bool? ? moved : this.moved,
    );
  }
}
