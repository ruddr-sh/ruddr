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
import '../reviews/review_blame_commit.dart' as _ic8nu88s;
import '../reviews/review_talk_kind.dart' as _ivzpebqm;
import '../reviews/review_talk_state.dart' as _ied1ri9e;

/// One item of a PR's Conversation (S258; review.md, Round 4:
/// "Conversation is the PR's own, as GitHub keeps it: its description,
/// its people's comments and reviews, and its pushes, each comment on
/// lines linking to its thread").
abstract class ReviewTalk
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewTalk._({
    required this.kind,
    this.who,
    this.avatarUrl,
    required this.at,
    this.body,
    this.state,
    this.stateWord,
    this.url,
    this.threads,
    this.comments,
    this.commits,
    this.replaced,
  });

  factory ReviewTalk({
    required _ivzpebqm.ReviewTalkKind kind,
    String? who,
    String? avatarUrl,
    required DateTime at,
    String? body,
    _ied1ri9e.ReviewTalkState? state,
    String? stateWord,
    String? url,
    List<int>? threads,
    List<int>? comments,
    List<String>? commits,
    List<_ic8nu88s.ReviewBlameCommit>? replaced,
  }) = _ReviewTalkImpl;

  factory ReviewTalk.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewTalk(
      kind: _ivzpebqm.ReviewTalkKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      who: jsonSerialization['who'] as String?,
      avatarUrl: jsonSerialization['avatarUrl'] as String?,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      body: jsonSerialization['body'] as String?,
      state: jsonSerialization['state'] == null
          ? null
          : _ied1ri9e.ReviewTalkState.fromJson(
              (jsonSerialization['state'] as String),
            ),
      stateWord: jsonSerialization['stateWord'] as String?,
      url: jsonSerialization['url'] as String?,
      threads: jsonSerialization['threads'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<int>>(
              jsonSerialization['threads'],
            ),
      comments: jsonSerialization['comments'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<int>>(
              jsonSerialization['comments'],
            ),
      commits: jsonSerialization['commits'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['commits'],
            ),
      replaced: jsonSerialization['replaced'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ic8nu88s.ReviewBlameCommit>>(
              jsonSerialization['replaced'],
            ),
    );
  }

  _ivzpebqm.ReviewTalkKind kind;

  /// Who: the PR's author for its description, a comment's or a
  /// review's author, a force push's actor, by their GitHub login; a
  /// push's, its first commit's author as git names it, as a commit
  /// carries no login.
  String? who;

  /// Their face on GitHub; null for a push.
  String? avatarUrl;

  /// When, in UTC: a push's, its first commit's committer date.
  DateTime at;

  /// Its Markdown: the description's, a comment's or a review's; null
  /// for a push, and for a review with no words.
  String? body;

  /// A review's verdict, and the word GitHub gives it, as
  /// `changes_requested`; null for anything else.
  _ied1ri9e.ReviewTalkState? state;

  String? stateWord;

  /// Its page on GitHub; null for a push.
  String? url;

  /// A review's threads on lines, by their first comment's id
  /// ([ReviewGitHubThread.id]), in the order GitHub lists them: those
  /// holding one of its comments. Null for anything else.
  List<int>? threads;

  /// A review's own comments on lines (A749), by their ids
  /// ([ReviewGitHubComment.id]), in the order GitHub lists them: what it
  /// says in each of [threads], whose first comment may be another's. GitHub
  /// keeps an answer written by itself as a review of its own, with no words
  /// and one of these. Null for anything else, and from a server before it.
  List<int>? comments;

  /// A push's commits, oldest first, by sha; a force push's, the head it
  /// pushed. Null for anything else.
  List<String>? commits;

  /// A force push's commits it replaced (S374; review.md, Commits): those
  /// its branch held before it that its new head doesn't, oldest first,
  /// each with its subject, its author and the units that landed it, as
  /// GitHub's compare of its new head with its old one reads them. Null
  /// for anything else, and for a force push whose old head GitHub no
  /// longer holds, or that GitHub couldn't be read for yet.
  List<_ic8nu88s.ReviewBlameCommit>? replaced;

  /// Returns a shallow copy of this [ReviewTalk]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewTalk copyWith({
    _ivzpebqm.ReviewTalkKind? kind,
    String? who,
    String? avatarUrl,
    DateTime? at,
    String? body,
    _ied1ri9e.ReviewTalkState? state,
    String? stateWord,
    String? url,
    List<int>? threads = const _isc.$UndefinedList<int>(),
    List<int>? comments = const _isc.$UndefinedList<int>(),
    List<String>? commits = const _isc.$UndefinedList<String>(),
    List<_ic8nu88s.ReviewBlameCommit>? replaced =
        const _isc.$UndefinedList<_ic8nu88s.ReviewBlameCommit>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewTalk',
      'kind': kind.toJson(),
      if (who != null) 'who': who,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      'at': at.toJson(),
      if (body != null) 'body': body,
      if (state != null) 'state': state?.toJson(),
      if (stateWord != null) 'stateWord': stateWord,
      if (url != null) 'url': url,
      if (threads != null) 'threads': threads?.toJson(),
      if (comments != null) 'comments': comments?.toJson(),
      if (commits != null) 'commits': commits?.toJson(),
      if (replaced != null)
        'replaced': replaced?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewTalk',
      'kind': kind.toJson(),
      if (who != null) 'who': who,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      'at': at.toJson(),
      if (body != null) 'body': body,
      if (state != null) 'state': state?.toJson(),
      if (stateWord != null) 'stateWord': stateWord,
      if (url != null) 'url': url,
      if (threads != null) 'threads': threads?.toJson(),
      if (comments != null) 'comments': comments?.toJson(),
      if (commits != null) 'commits': commits?.toJson(),
      if (replaced != null)
        'replaced': replaced?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewTalkImpl extends ReviewTalk {
  _ReviewTalkImpl({
    required _ivzpebqm.ReviewTalkKind kind,
    String? who,
    String? avatarUrl,
    required DateTime at,
    String? body,
    _ied1ri9e.ReviewTalkState? state,
    String? stateWord,
    String? url,
    List<int>? threads,
    List<int>? comments,
    List<String>? commits,
    List<_ic8nu88s.ReviewBlameCommit>? replaced,
  }) : super._(
         kind: kind,
         who: who,
         avatarUrl: avatarUrl,
         at: at,
         body: body,
         state: state,
         stateWord: stateWord,
         url: url,
         threads: threads,
         comments: comments,
         commits: commits,
         replaced: replaced,
       );

  /// Returns a shallow copy of this [ReviewTalk]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewTalk copyWith({
    _ivzpebqm.ReviewTalkKind? kind,
    Object? who = _Undefined,
    Object? avatarUrl = _Undefined,
    DateTime? at,
    Object? body = _Undefined,
    Object? state = _Undefined,
    Object? stateWord = _Undefined,
    Object? url = _Undefined,
    List<int>? threads = const _isc.$UndefinedList<int>(),
    List<int>? comments = const _isc.$UndefinedList<int>(),
    List<String>? commits = const _isc.$UndefinedList<String>(),
    List<_ic8nu88s.ReviewBlameCommit>? replaced =
        const _isc.$UndefinedList<_ic8nu88s.ReviewBlameCommit>(),
  }) {
    return ReviewTalk(
      kind: kind ?? this.kind,
      who: who is String? ? who : this.who,
      avatarUrl: avatarUrl is String? ? avatarUrl : this.avatarUrl,
      at: at ?? this.at,
      body: body is String? ? body : this.body,
      state: state is _ied1ri9e.ReviewTalkState? ? state : this.state,
      stateWord: stateWord is String? ? stateWord : this.stateWord,
      url: url is String? ? url : this.url,
      threads: threads is _isc.UndefinedSentinel
          ? this.threads?.map((e0) => e0).toList()
          : threads,
      comments: comments is _isc.UndefinedSentinel
          ? this.comments?.map((e0) => e0).toList()
          : comments,
      commits: commits is _isc.UndefinedSentinel
          ? this.commits?.map((e0) => e0).toList()
          : commits,
      replaced: replaced is _isc.UndefinedSentinel
          ? this.replaced?.map((e0) => e0.copyWith()).toList()
          : replaced,
    );
  }
}
