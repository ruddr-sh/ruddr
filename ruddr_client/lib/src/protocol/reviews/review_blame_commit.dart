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
import '../reviews/review_landed.dart' as _i9eun06a;

/// A commit a file's blame names (S199; review.md, Round 4, Blame on the
/// cursor's line), or one a force push replaced (S374; ReviewTalk
/// .replaced): who wrote it, when, and its message's first line; its
/// lines not committed yet none of these.
abstract class ReviewBlameCommit
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewBlameCommit._({
    required this.sha,
    bool? uncommitted,
    this.author,
    this.at,
    this.subject,
    this.landed,
  }) : uncommitted = uncommitted ?? false;

  factory ReviewBlameCommit({
    required String sha,
    bool? uncommitted,
    String? author,
    DateTime? at,
    String? subject,
    List<_i9eun06a.ReviewLanded>? landed,
  }) = _ReviewBlameCommitImpl;

  factory ReviewBlameCommit.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewBlameCommit(
      sha: jsonSerialization['sha'] as String,
      uncommitted: jsonSerialization['uncommitted'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['uncommitted']),
      author: jsonSerialization['author'] as String?,
      at: jsonSerialization['at'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      subject: jsonSerialization['subject'] as String?,
      landed: jsonSerialization['landed'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i9eun06a.ReviewLanded>>(
              jsonSerialization['landed'],
            ),
    );
  }

  String sha;

  /// Whether it stands for what isn't committed yet: the file's text as
  /// it stands, or a chat's folder's that its review reads as one commit
  /// over its head (ReviewCommit.uncommitted).
  bool uncommitted;

  /// Who wrote it, and when, in UTC; null for one not committed yet.
  String? author;

  DateTime? at;

  /// Its message's first line; null for one not committed yet.
  String? subject;

  /// The units of Ruddr's team that landed its lines here: a land's one;
  /// of a land of several, the one whose patch wrote them, else those
  /// whose patches changed this file, else all its land's; null for a
  /// commit no land of the team made.
  List<_i9eun06a.ReviewLanded>? landed;

  /// Returns a shallow copy of this [ReviewBlameCommit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewBlameCommit copyWith({
    String? sha,
    bool? uncommitted,
    String? author,
    DateTime? at = const _isc.$UndefinedDateTime(),
    String? subject,
    List<_i9eun06a.ReviewLanded>? landed =
        const _isc.$UndefinedList<_i9eun06a.ReviewLanded>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewBlameCommit',
      'sha': sha,
      'uncommitted': uncommitted,
      if (author != null) 'author': author,
      if (at != null) 'at': at?.toJson(),
      if (subject != null) 'subject': subject,
      if (landed != null)
        'landed': landed?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewBlameCommit',
      'sha': sha,
      'uncommitted': uncommitted,
      if (author != null) 'author': author,
      if (at != null) 'at': at?.toJson(),
      if (subject != null) 'subject': subject,
      if (landed != null)
        'landed': landed?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewBlameCommitImpl extends ReviewBlameCommit {
  _ReviewBlameCommitImpl({
    required String sha,
    bool? uncommitted,
    String? author,
    DateTime? at,
    String? subject,
    List<_i9eun06a.ReviewLanded>? landed,
  }) : super._(
         sha: sha,
         uncommitted: uncommitted,
         author: author,
         at: at,
         subject: subject,
         landed: landed,
       );

  /// Returns a shallow copy of this [ReviewBlameCommit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewBlameCommit copyWith({
    String? sha,
    bool? uncommitted,
    Object? author = _Undefined,
    DateTime? at = const _isc.$UndefinedDateTime(),
    Object? subject = _Undefined,
    List<_i9eun06a.ReviewLanded>? landed =
        const _isc.$UndefinedList<_i9eun06a.ReviewLanded>(),
  }) {
    return ReviewBlameCommit(
      sha: sha ?? this.sha,
      uncommitted: uncommitted ?? this.uncommitted,
      author: author is String? ? author : this.author,
      at: at is _isc.UndefinedSentinel ? this.at : at,
      subject: subject is String? ? subject : this.subject,
      landed: landed is _isc.UndefinedSentinel
          ? this.landed?.map((e0) => e0.copyWith()).toList()
          : landed,
    );
  }
}
