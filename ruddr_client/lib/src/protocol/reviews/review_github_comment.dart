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

/// A comment of a GitHub thread on a PR's lines (S258).
abstract class ReviewGitHubComment
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewGitHubComment._({
    required this.id,
    required this.who,
    this.avatarUrl,
    required this.at,
    required this.body,
    this.url,
  });

  factory ReviewGitHubComment({
    required int id,
    required String who,
    String? avatarUrl,
    required DateTime at,
    required String body,
    String? url,
  }) = _ReviewGitHubCommentImpl;

  factory ReviewGitHubComment.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewGitHubComment(
      id: jsonSerialization['id'] as int,
      who: jsonSerialization['who'] as String,
      avatarUrl: jsonSerialization['avatarUrl'] as String?,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      body: jsonSerialization['body'] as String,
      url: jsonSerialization['url'] as String?,
    );
  }

  /// Its id on GitHub.
  int id;

  /// Who wrote it, by their GitHub login, and their face there.
  String who;

  String? avatarUrl;

  /// When it was written, in UTC.
  DateTime at;

  /// Its Markdown.
  String body;

  /// Its page on GitHub.
  String? url;

  /// Returns a shallow copy of this [ReviewGitHubComment]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewGitHubComment copyWith({
    int? id,
    String? who,
    String? avatarUrl,
    DateTime? at,
    String? body,
    String? url,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewGitHubComment',
      'id': id,
      'who': who,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      'at': at.toJson(),
      'body': body,
      if (url != null) 'url': url,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewGitHubComment',
      'id': id,
      'who': who,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      'at': at.toJson(),
      'body': body,
      if (url != null) 'url': url,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewGitHubCommentImpl extends ReviewGitHubComment {
  _ReviewGitHubCommentImpl({
    required int id,
    required String who,
    String? avatarUrl,
    required DateTime at,
    required String body,
    String? url,
  }) : super._(
         id: id,
         who: who,
         avatarUrl: avatarUrl,
         at: at,
         body: body,
         url: url,
       );

  /// Returns a shallow copy of this [ReviewGitHubComment]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewGitHubComment copyWith({
    int? id,
    String? who,
    Object? avatarUrl = _Undefined,
    DateTime? at,
    String? body,
    Object? url = _Undefined,
  }) {
    return ReviewGitHubComment(
      id: id ?? this.id,
      who: who ?? this.who,
      avatarUrl: avatarUrl is String? ? avatarUrl : this.avatarUrl,
      at: at ?? this.at,
      body: body ?? this.body,
      url: url is String? ? url : this.url,
    );
  }
}
