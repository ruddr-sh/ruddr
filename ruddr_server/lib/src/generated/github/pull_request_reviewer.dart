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
import '../reviews/review_talk_state.dart' as _ied1ri9e;

/// Someone in a pull request's review (S1006; review.md, *Its reviewers stand
/// at the Conversation's head*): a person, a bot or a team whose review is
/// asked for, or who reviewed it, its author aside.
abstract class PullRequestReviewer
    implements _is.SerializableModel, _is.ProtocolSerialization {
  PullRequestReviewer._({
    required this.name,
    required this.team,
    this.avatarUrl,
    required this.asked,
    this.askedAt,
    this.said,
    this.saidAt,
  });

  factory PullRequestReviewer({
    required String name,
    required bool team,
    String? avatarUrl,
    required bool asked,
    DateTime? askedAt,
    _ied1ri9e.ReviewTalkState? said,
    DateTime? saidAt,
  }) = _PullRequestReviewerImpl;

  factory PullRequestReviewer.fromJson(Map<String, dynamic> jsonSerialization) {
    return PullRequestReviewer(
      name: jsonSerialization['name'] as String,
      team: _is.BoolJsonExtension.fromJson(jsonSerialization['team']),
      avatarUrl: jsonSerialization['avatarUrl'] as String?,
      asked: _is.BoolJsonExtension.fromJson(jsonSerialization['asked']),
      askedAt: jsonSerialization['askedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['askedAt']),
      said: jsonSerialization['said'] == null
          ? null
          : _ied1ri9e.ReviewTalkState.fromJson(
              (jsonSerialization['said'] as String),
            ),
      saidAt: jsonSerialization['saidAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['saidAt']),
    );
  }

  /// Their GitHub login, or a team's slug.
  String name;

  bool team;

  /// Their face on GitHub; null for none given.
  String? avatarUrl;

  /// Whether their review is asked for now, which they haven't given yet: a
  /// ring, whatever they [said] before it.
  bool asked;

  /// When it was asked, in UTC; null while it isn't, and where GitHub doesn't
  /// say.
  DateTime? askedAt;

  /// What they last said, and when, in UTC; null before their first review.
  /// An approval, or changes requested, stands over a comment of theirs after
  /// it, as on GitHub.
  _ied1ri9e.ReviewTalkState? said;

  DateTime? saidAt;

  /// Returns a shallow copy of this [PullRequestReviewer]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  PullRequestReviewer copyWith({
    String? name,
    bool? team,
    String? avatarUrl,
    bool? asked,
    DateTime? askedAt = const _is.$UndefinedDateTime(),
    _ied1ri9e.ReviewTalkState? said,
    DateTime? saidAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PullRequestReviewer',
      'name': name,
      'team': team,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      'asked': asked,
      if (askedAt != null) 'askedAt': askedAt?.toJson(),
      if (said != null) 'said': said?.toJson(),
      if (saidAt != null) 'saidAt': saidAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PullRequestReviewer',
      'name': name,
      'team': team,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      'asked': asked,
      if (askedAt != null) 'askedAt': askedAt?.toJson(),
      if (said != null) 'said': said?.toJson(),
      if (saidAt != null) 'saidAt': saidAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PullRequestReviewerImpl extends PullRequestReviewer {
  _PullRequestReviewerImpl({
    required String name,
    required bool team,
    String? avatarUrl,
    required bool asked,
    DateTime? askedAt,
    _ied1ri9e.ReviewTalkState? said,
    DateTime? saidAt,
  }) : super._(
         name: name,
         team: team,
         avatarUrl: avatarUrl,
         asked: asked,
         askedAt: askedAt,
         said: said,
         saidAt: saidAt,
       );

  /// Returns a shallow copy of this [PullRequestReviewer]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  PullRequestReviewer copyWith({
    String? name,
    bool? team,
    Object? avatarUrl = _Undefined,
    bool? asked,
    DateTime? askedAt = const _is.$UndefinedDateTime(),
    Object? said = _Undefined,
    DateTime? saidAt = const _is.$UndefinedDateTime(),
  }) {
    return PullRequestReviewer(
      name: name ?? this.name,
      team: team ?? this.team,
      avatarUrl: avatarUrl is String? ? avatarUrl : this.avatarUrl,
      asked: asked ?? this.asked,
      askedAt: askedAt is _is.UndefinedSentinel ? this.askedAt : askedAt,
      said: said is _ied1ri9e.ReviewTalkState? ? said : this.said,
      saidAt: saidAt is _is.UndefinedSentinel ? this.saidAt : saidAt,
    );
  }
}
