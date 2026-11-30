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

/// The review a Post review sends (S258): your review begun on GitHub,
/// or the one drafted in Ruddr, on its commit.
abstract class ReviewPostReview
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewPostReview._({
    this.pendingId,
    required this.commit,
    required this.past,
    this.summary,
    required this.comments,
  });

  factory ReviewPostReview({
    int? pendingId,
    required String commit,
    required int past,
    String? summary,
    required List<_i6gdsmgx.ReviewPostComment> comments,
  }) = _ReviewPostReviewImpl;

  factory ReviewPostReview.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewPostReview(
      pendingId: jsonSerialization['pendingId'] as int?,
      commit: jsonSerialization['commit'] as String,
      past: jsonSerialization['past'] as int,
      summary: jsonSerialization['summary'] as String?,
      comments: _iiuo4gst.Protocol()
          .deserialize<List<_i6gdsmgx.ReviewPostComment>>(
            jsonSerialization['comments'],
          ),
    );
  }

  /// Your review begun on GitHub, by its id; null for the one drafted in
  /// Ruddr.
  int? pendingId;

  /// The commit it lands on: the one a review begun on GitHub was begun
  /// on; the newest a draft of the one drafted in Ruddr was written on,
  /// else the PR's head.
  String commit;

  /// How many commits the PR's head is past it.
  int past;

  /// Your summary as drafted in Ruddr, else a review begun on GitHub's
  /// words there; null for none yet.
  String? summary;

  /// Its comments on lines, by file and line.
  List<_i6gdsmgx.ReviewPostComment> comments;

  /// Returns a shallow copy of this [ReviewPostReview]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewPostReview copyWith({
    int? pendingId,
    String? commit,
    int? past,
    String? summary,
    List<_i6gdsmgx.ReviewPostComment>? comments,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewPostReview',
      if (pendingId != null) 'pendingId': pendingId,
      'commit': commit,
      'past': past,
      if (summary != null) 'summary': summary,
      'comments': comments.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewPostReview',
      if (pendingId != null) 'pendingId': pendingId,
      'commit': commit,
      'past': past,
      if (summary != null) 'summary': summary,
      'comments': comments.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewPostReviewImpl extends ReviewPostReview {
  _ReviewPostReviewImpl({
    int? pendingId,
    required String commit,
    required int past,
    String? summary,
    required List<_i6gdsmgx.ReviewPostComment> comments,
  }) : super._(
         pendingId: pendingId,
         commit: commit,
         past: past,
         summary: summary,
         comments: comments,
       );

  /// Returns a shallow copy of this [ReviewPostReview]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewPostReview copyWith({
    Object? pendingId = _Undefined,
    String? commit,
    int? past,
    Object? summary = _Undefined,
    List<_i6gdsmgx.ReviewPostComment>? comments,
  }) {
    return ReviewPostReview(
      pendingId: pendingId is int? ? pendingId : this.pendingId,
      commit: commit ?? this.commit,
      past: past ?? this.past,
      summary: summary is String? ? summary : this.summary,
      comments: comments ?? this.comments.map((e0) => e0.copyWith()).toList(),
    );
  }
}
