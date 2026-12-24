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

/// An issue's opening post or one of its comments, as the issue's glance
/// draws it in a thread of the app's (github-prs/p4 A; design page 98's
/// `.gl-msg`): who wrote it, their face, how they stand in the repository
/// and when, and its words.
abstract class IssueComment
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  IssueComment._({
    required this.id,
    required this.login,
    required this.avatarUrl,
    required this.association,
    required this.at,
    required this.body,
  });

  factory IssueComment({
    required int id,
    required String login,
    required String avatarUrl,
    required String association,
    required DateTime at,
    required String body,
  }) = _IssueCommentImpl;

  factory IssueComment.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueComment(
      id: jsonSerialization['id'] as int,
      login: jsonSerialization['login'] as String,
      avatarUrl: jsonSerialization['avatarUrl'] as String,
      association: jsonSerialization['association'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      body: jsonSerialization['body'] as String,
    );
  }

  /// GitHub's id: the issue's own for its opening post, else the
  /// comment's.
  int id;

  String login;

  /// The address of their avatar on GitHub.
  String avatarUrl;

  /// Their `author_association`, as GitHub gives it: MEMBER, OWNER,
  /// COLLABORATOR, CONTRIBUTOR or NONE, among others. The glance tags
  /// the first three, in lower case, after the login.
  String association;

  DateTime at;

  /// Its words, GitHub's Markdown.
  String body;

  /// Returns a shallow copy of this [IssueComment]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  IssueComment copyWith({
    int? id,
    String? login,
    String? avatarUrl,
    String? association,
    DateTime? at,
    String? body,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueComment',
      'id': id,
      'login': login,
      'avatarUrl': avatarUrl,
      'association': association,
      'at': at.toJson(),
      'body': body,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IssueComment',
      'id': id,
      'login': login,
      'avatarUrl': avatarUrl,
      'association': association,
      'at': at.toJson(),
      'body': body,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _IssueCommentImpl extends IssueComment {
  _IssueCommentImpl({
    required int id,
    required String login,
    required String avatarUrl,
    required String association,
    required DateTime at,
    required String body,
  }) : super._(
         id: id,
         login: login,
         avatarUrl: avatarUrl,
         association: association,
         at: at,
         body: body,
       );

  /// Returns a shallow copy of this [IssueComment]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  IssueComment copyWith({
    int? id,
    String? login,
    String? avatarUrl,
    String? association,
    DateTime? at,
    String? body,
  }) {
    return IssueComment(
      id: id ?? this.id,
      login: login ?? this.login,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      association: association ?? this.association,
      at: at ?? this.at,
      body: body ?? this.body,
    );
  }
}
