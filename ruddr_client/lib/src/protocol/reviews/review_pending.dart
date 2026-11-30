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
import '../reviews/review_post_comment.dart' as _i6gdsmgx;

/// Your review of a PR begun on GitHub and not submitted (S258;
/// github.md, What Post sends), which GitHub shows only to you: Post
/// review submits it, with your summary and verdict.
abstract class ReviewPending
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewPending._({
    required this.id,
    required this.commit,
    this.body,
    required this.comments,
  });

  factory ReviewPending({
    required int id,
    required String commit,
    String? body,
    required List<_i6gdsmgx.ReviewPostComment> comments,
  }) = _ReviewPendingImpl;

  factory ReviewPending.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewPending(
      id: jsonSerialization['id'] as int,
      commit: jsonSerialization['commit'] as String,
      body: jsonSerialization['body'] as String?,
      comments: _iiuo4gst.Protocol()
          .deserialize<List<_i6gdsmgx.ReviewPostComment>>(
            jsonSerialization['comments'],
          ),
    );
  }

  /// Its id on GitHub.
  int id;

  /// The commit it was begun on, where it lands.
  String commit;

  /// Its words so far on GitHub; null for none.
  String? body;

  /// Its comments, by file and line, as GitHub keeps them.
  List<_i6gdsmgx.ReviewPostComment> comments;

  /// Returns a shallow copy of this [ReviewPending]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewPending copyWith({
    int? id,
    String? commit,
    String? body,
    List<_i6gdsmgx.ReviewPostComment>? comments,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewPending',
      'id': id,
      'commit': commit,
      if (body != null) 'body': body,
      'comments': comments.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewPending',
      'id': id,
      'commit': commit,
      if (body != null) 'body': body,
      'comments': comments.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewPendingImpl extends ReviewPending {
  _ReviewPendingImpl({
    required int id,
    required String commit,
    String? body,
    required List<_i6gdsmgx.ReviewPostComment> comments,
  }) : super._(
         id: id,
         commit: commit,
         body: body,
         comments: comments,
       );

  /// Returns a shallow copy of this [ReviewPending]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewPending copyWith({
    int? id,
    String? commit,
    Object? body = _Undefined,
    List<_i6gdsmgx.ReviewPostComment>? comments,
  }) {
    return ReviewPending(
      id: id ?? this.id,
      commit: commit ?? this.commit,
      body: body is String? ? body : this.body,
      comments: comments ?? this.comments.map((e0) => e0.copyWith()).toList(),
    );
  }
}
