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
import '../reviews/review_post_reply.dart' as _iuylbs0t;
import '../reviews/review_post_review.dart' as _igumohz7;

/// Post's sheet for a PR's review (S258; github.md, Post shows what
/// leaves: "Its sheet lists what it sends, in order, who it's sent as and
/// who GitHub notifies"): read again from GitHub as it opens.
abstract class ReviewPostSheet
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewPostSheet._({
    required this.login,
    required this.repository,
    required this.number,
    required this.notifies,
    required this.review,
    required this.replies,
    required this.waiting,
    required this.stamp,
  });

  factory ReviewPostSheet({
    required String login,
    required String repository,
    required int number,
    required List<String> notifies,
    required _igumohz7.ReviewPostReview review,
    required List<_iuylbs0t.ReviewPostReply> replies,
    required int waiting,
    required String stamp,
  }) = _ReviewPostSheetImpl;

  factory ReviewPostSheet.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewPostSheet(
      login: jsonSerialization['login'] as String,
      repository: jsonSerialization['repository'] as String,
      number: jsonSerialization['number'] as int,
      notifies: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['notifies'],
      ),
      review: _iiuo4gst.Protocol().deserialize<_igumohz7.ReviewPostReview>(
        jsonSerialization['review'],
      ),
      replies: _iiuo4gst.Protocol()
          .deserialize<List<_iuylbs0t.ReviewPostReply>>(
            jsonSerialization['replies'],
          ),
      waiting: jsonSerialization['waiting'] as int,
      stamp: jsonSerialization['stamp'] as String,
    );
  }

  /// Who it's sent as: your gh login.
  String login;

  /// The PR's repository, as `acme/rocket-sled`, and its number.
  String repository;

  int number;

  /// Who GitHub notifies: the PR's author, then those in the threads it
  /// replies in, by login, you aside.
  List<String> notifies;

  /// The review it sends first.
  _igumohz7.ReviewPostReview review;

  /// The replies it sends after it, by file and line.
  List<_iuylbs0t.ReviewPostReply> replies;

  /// Your drafts on lines in Ruddr that wait for your next Post review,
  /// as your review begun on GitHub goes first.
  int waiting;

  /// What it was read at, which Post sends back: Post stops, sending
  /// nothing, once what it reads differs.
  String stamp;

  /// Returns a shallow copy of this [ReviewPostSheet]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewPostSheet copyWith({
    String? login,
    String? repository,
    int? number,
    List<String>? notifies,
    _igumohz7.ReviewPostReview? review,
    List<_iuylbs0t.ReviewPostReply>? replies,
    int? waiting,
    String? stamp,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewPostSheet',
      'login': login,
      'repository': repository,
      'number': number,
      'notifies': notifies.toJson(),
      'review': review.toJson(),
      'replies': replies.toJson(valueToJson: (v) => v.toJson()),
      'waiting': waiting,
      'stamp': stamp,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewPostSheet',
      'login': login,
      'repository': repository,
      'number': number,
      'notifies': notifies.toJson(),
      'review': review.toJsonForProtocol(),
      'replies': replies.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'waiting': waiting,
      'stamp': stamp,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewPostSheetImpl extends ReviewPostSheet {
  _ReviewPostSheetImpl({
    required String login,
    required String repository,
    required int number,
    required List<String> notifies,
    required _igumohz7.ReviewPostReview review,
    required List<_iuylbs0t.ReviewPostReply> replies,
    required int waiting,
    required String stamp,
  }) : super._(
         login: login,
         repository: repository,
         number: number,
         notifies: notifies,
         review: review,
         replies: replies,
         waiting: waiting,
         stamp: stamp,
       );

  /// Returns a shallow copy of this [ReviewPostSheet]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewPostSheet copyWith({
    String? login,
    String? repository,
    int? number,
    List<String>? notifies,
    _igumohz7.ReviewPostReview? review,
    List<_iuylbs0t.ReviewPostReply>? replies,
    int? waiting,
    String? stamp,
  }) {
    return ReviewPostSheet(
      login: login ?? this.login,
      repository: repository ?? this.repository,
      number: number ?? this.number,
      notifies: notifies ?? this.notifies.map((e0) => e0).toList(),
      review: review ?? this.review.copyWith(),
      replies: replies ?? this.replies.map((e0) => e0.copyWith()).toList(),
      waiting: waiting ?? this.waiting,
      stamp: stamp ?? this.stamp,
    );
  }
}
