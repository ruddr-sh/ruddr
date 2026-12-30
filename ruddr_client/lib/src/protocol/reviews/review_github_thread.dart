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
import '../reviews/review_github_comment.dart' as _ixxyzhr9;
import '../reviews/review_side.dart' as _ixl038y9;

/// A thread of GitHub's on a PR's lines (S258; review.md, Round 4:
/// "GitHub in the same thread"): its first comment and its replies, read
/// beside the review's own threads, never written into its page's.
abstract class ReviewGitHubThread
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewGitHubThread._({
    required this.id,
    required this.path,
    this.line,
    this.startLine,
    this.originalLine,
    this.originalStartLine,
    required this.side,
    required this.commit,
    this.text,
    required this.outdated,
    required this.resolved,
    this.resolvedBy,
    this.canMove,
    required this.comments,
  });

  factory ReviewGitHubThread({
    required int id,
    required String path,
    int? line,
    int? startLine,
    int? originalLine,
    int? originalStartLine,
    required _ixl038y9.ReviewSide side,
    required String commit,
    String? text,
    required bool outdated,
    required bool resolved,
    String? resolvedBy,
    bool? canMove,
    required List<_ixxyzhr9.ReviewGitHubComment> comments,
  }) = _ReviewGitHubThreadImpl;

  factory ReviewGitHubThread.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewGitHubThread(
      id: jsonSerialization['id'] as int,
      path: jsonSerialization['path'] as String,
      line: jsonSerialization['line'] as int?,
      startLine: jsonSerialization['startLine'] as int?,
      originalLine: jsonSerialization['originalLine'] as int?,
      originalStartLine: jsonSerialization['originalStartLine'] as int?,
      side: _ixl038y9.ReviewSide.fromJson(
        (jsonSerialization['side'] as String),
      ),
      commit: jsonSerialization['commit'] as String,
      text: jsonSerialization['text'] as String?,
      outdated: _isc.BoolJsonExtension.fromJson(jsonSerialization['outdated']),
      resolved: _isc.BoolJsonExtension.fromJson(jsonSerialization['resolved']),
      resolvedBy: jsonSerialization['resolvedBy'] as String?,
      canMove: jsonSerialization['canMove'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['canMove']),
      comments: _iiuo4gst.Protocol()
          .deserialize<List<_ixxyzhr9.ReviewGitHubComment>>(
            jsonSerialization['comments'],
          ),
    );
  }

  /// Its first comment's id on GitHub, which its replies answer.
  int id;

  /// Its file, from the repository's top.
  String path;

  /// Its lines at the PR's head: its last, and its first when it spans
  /// several; null for one whose lines the head no longer has
  /// ([outdated]), and for one on the whole file.
  int? line;

  int? startLine;

  /// Its lines where it was written, at [commit].
  int? originalLine;

  int? originalStartLine;

  /// The end it's on: the head's lines, or the base's.
  _ixl038y9.ReviewSide side;

  /// The commit its first comment was written on.
  String commit;

  /// Its lines' text where it was written (S323; review.md: an outdated
  /// thread shows its lines as they were): [originalStartLine] to
  /// [originalLine] at [commit] on the head's side; GitHub's own record
  /// of them, its first comment's hunk, on the base's, whose commit
  /// GitHub doesn't name, and on the head's when the review's clone
  /// lacks [commit], as after a force push. Null for one on the whole
  /// file. An app before it reads none, and one after it reads a server
  /// before it as none.
  String? text;

  /// Whether the head no longer has its lines, which piles it at its
  /// file's foot.
  bool outdated;

  /// Whether it's resolved on GitHub, as GitHub's GraphQL reads it.
  /// Ruddr's own Resolve (`reviews.resolveHere`) stays in its page's thread
  /// and never reaches GitHub; `reviews.resolveThread` resolves it there.
  bool resolved;

  /// Who resolved it there, by their login (S1006); null while it isn't, for
  /// an account that's gone, and from a server before S1006.
  String? resolvedBy;

  /// Whether GitHub lets you resolve it, or open it again once it's resolved
  /// (S1006; `reviews.resolveThread`). Where it isn't true, ✓ resolves it here
  /// alone. Null before GitHub said, and from a server before S1006.
  bool? canMove;

  /// Its comments, oldest first.
  List<_ixxyzhr9.ReviewGitHubComment> comments;

  /// Returns a shallow copy of this [ReviewGitHubThread]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewGitHubThread copyWith({
    int? id,
    String? path,
    int? line,
    int? startLine,
    int? originalLine,
    int? originalStartLine,
    _ixl038y9.ReviewSide? side,
    String? commit,
    String? text,
    bool? outdated,
    bool? resolved,
    String? resolvedBy,
    bool? canMove,
    List<_ixxyzhr9.ReviewGitHubComment>? comments,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewGitHubThread',
      'id': id,
      'path': path,
      if (line != null) 'line': line,
      if (startLine != null) 'startLine': startLine,
      if (originalLine != null) 'originalLine': originalLine,
      if (originalStartLine != null) 'originalStartLine': originalStartLine,
      'side': side.toJson(),
      'commit': commit,
      if (text != null) 'text': text,
      'outdated': outdated,
      'resolved': resolved,
      if (resolvedBy != null) 'resolvedBy': resolvedBy,
      if (canMove != null) 'canMove': canMove,
      'comments': comments.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewGitHubThread',
      'id': id,
      'path': path,
      if (line != null) 'line': line,
      if (startLine != null) 'startLine': startLine,
      if (originalLine != null) 'originalLine': originalLine,
      if (originalStartLine != null) 'originalStartLine': originalStartLine,
      'side': side.toJson(),
      'commit': commit,
      if (text != null) 'text': text,
      'outdated': outdated,
      'resolved': resolved,
      if (resolvedBy != null) 'resolvedBy': resolvedBy,
      if (canMove != null) 'canMove': canMove,
      'comments': comments.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewGitHubThreadImpl extends ReviewGitHubThread {
  _ReviewGitHubThreadImpl({
    required int id,
    required String path,
    int? line,
    int? startLine,
    int? originalLine,
    int? originalStartLine,
    required _ixl038y9.ReviewSide side,
    required String commit,
    String? text,
    required bool outdated,
    required bool resolved,
    String? resolvedBy,
    bool? canMove,
    required List<_ixxyzhr9.ReviewGitHubComment> comments,
  }) : super._(
         id: id,
         path: path,
         line: line,
         startLine: startLine,
         originalLine: originalLine,
         originalStartLine: originalStartLine,
         side: side,
         commit: commit,
         text: text,
         outdated: outdated,
         resolved: resolved,
         resolvedBy: resolvedBy,
         canMove: canMove,
         comments: comments,
       );

  /// Returns a shallow copy of this [ReviewGitHubThread]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewGitHubThread copyWith({
    int? id,
    String? path,
    Object? line = _Undefined,
    Object? startLine = _Undefined,
    Object? originalLine = _Undefined,
    Object? originalStartLine = _Undefined,
    _ixl038y9.ReviewSide? side,
    String? commit,
    Object? text = _Undefined,
    bool? outdated,
    bool? resolved,
    Object? resolvedBy = _Undefined,
    Object? canMove = _Undefined,
    List<_ixxyzhr9.ReviewGitHubComment>? comments,
  }) {
    return ReviewGitHubThread(
      id: id ?? this.id,
      path: path ?? this.path,
      line: line is int? ? line : this.line,
      startLine: startLine is int? ? startLine : this.startLine,
      originalLine: originalLine is int? ? originalLine : this.originalLine,
      originalStartLine: originalStartLine is int?
          ? originalStartLine
          : this.originalStartLine,
      side: side ?? this.side,
      commit: commit ?? this.commit,
      text: text is String? ? text : this.text,
      outdated: outdated ?? this.outdated,
      resolved: resolved ?? this.resolved,
      resolvedBy: resolvedBy is String? ? resolvedBy : this.resolvedBy,
      canMove: canMove is bool? ? canMove : this.canMove,
      comments: comments ?? this.comments.map((e0) => e0.copyWith()).toList(),
    );
  }
}
