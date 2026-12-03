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
import '../reviews/review_github_thread.dart' as _ixny7e7i;
import '../reviews/review_pending.dart' as _i0il9jft;
import '../reviews/review_talk.dart' as _i72o365c;

/// A PR's own parts of its review (S258; review.md, Round 4: "A PR only
/// adds its own parts: Conversation, GitHub's threads and Post review"),
/// as gh reads them while a device follows the review: its Conversation
/// as GitHub keeps it, GitHub's threads on its lines, and your review
/// begun on GitHub and not submitted.
abstract class ReviewGitHub
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewGitHub._({
    required this.talk,
    required this.threads,
    this.pending,
    this.login,
  });

  factory ReviewGitHub({
    required List<_i72o365c.ReviewTalk> talk,
    required List<_ixny7e7i.ReviewGitHubThread> threads,
    _i0il9jft.ReviewPending? pending,
    String? login,
  }) = _ReviewGitHubImpl;

  factory ReviewGitHub.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewGitHub(
      talk: _iiuo4gst.Protocol().deserialize<List<_i72o365c.ReviewTalk>>(
        jsonSerialization['talk'],
      ),
      threads: _iiuo4gst.Protocol()
          .deserialize<List<_ixny7e7i.ReviewGitHubThread>>(
            jsonSerialization['threads'],
          ),
      pending: jsonSerialization['pending'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i0il9jft.ReviewPending>(
              jsonSerialization['pending'],
            ),
      login: jsonSerialization['login'] as String?,
    );
  }

  /// Conversation, oldest first: its description, then its people's
  /// comments and reviews and its pushes, in the order GitHub's timeline
  /// holds them.
  List<_i72o365c.ReviewTalk> talk;

  /// GitHub's threads on its lines, each its first comment with its
  /// replies, in the order GitHub lists their first comments. Your
  /// review's comments that wait on GitHub are [pending]'s, never here.
  List<_ixny7e7i.ReviewGitHubThread> threads;

  /// Your review begun on GitHub and not submitted, which GitHub shows
  /// only to you; null for none.
  _i0il9jft.ReviewPending? pending;

  /// Your login on GitHub, as Post's sheet reads it (S304), which tells
  /// your comments in [talk] and [threads] from everyone else's; null
  /// from a server before it.
  String? login;

  /// Returns a shallow copy of this [ReviewGitHub]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewGitHub copyWith({
    List<_i72o365c.ReviewTalk>? talk,
    List<_ixny7e7i.ReviewGitHubThread>? threads,
    _i0il9jft.ReviewPending? pending = const _UndefinedReviewGitHub$pending(),
    String? login,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewGitHub',
      'talk': talk.toJson(valueToJson: (v) => v.toJson()),
      'threads': threads.toJson(valueToJson: (v) => v.toJson()),
      if (pending != null) 'pending': pending?.toJson(),
      if (login != null) 'login': login,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewGitHub',
      'talk': talk.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'threads': threads.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (pending != null) 'pending': pending?.toJsonForProtocol(),
      if (login != null) 'login': login,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedReviewGitHub$pending extends _isc.UndefinedSentinel
    implements _i0il9jft.ReviewPending {
  const _UndefinedReviewGitHub$pending();
}

class _ReviewGitHubImpl extends ReviewGitHub {
  _ReviewGitHubImpl({
    required List<_i72o365c.ReviewTalk> talk,
    required List<_ixny7e7i.ReviewGitHubThread> threads,
    _i0il9jft.ReviewPending? pending,
    String? login,
  }) : super._(
         talk: talk,
         threads: threads,
         pending: pending,
         login: login,
       );

  /// Returns a shallow copy of this [ReviewGitHub]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewGitHub copyWith({
    List<_i72o365c.ReviewTalk>? talk,
    List<_ixny7e7i.ReviewGitHubThread>? threads,
    _i0il9jft.ReviewPending? pending = const _UndefinedReviewGitHub$pending(),
    Object? login = _Undefined,
  }) {
    return ReviewGitHub(
      talk: talk ?? this.talk.map((e0) => e0.copyWith()).toList(),
      threads: threads ?? this.threads.map((e0) => e0.copyWith()).toList(),
      pending: pending is _isc.UndefinedSentinel
          ? this.pending?.copyWith()
          : pending,
      login: login is String? ? login : this.login,
    );
  }
}
