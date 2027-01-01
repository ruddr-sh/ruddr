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
import '../github/issue_found_in.dart' as _i2beef1g;

/// Where Find matched an issue, which its row may say.
abstract class IssueFound
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  IssueFound._({
    required this.number,
    required this.where,
    this.comment,
    this.login,
    this.pull,
    this.chatId,
  });

  factory IssueFound({
    required int number,
    required _i2beef1g.IssueFoundIn where,
    int? comment,
    String? login,
    int? pull,
    int? chatId,
  }) = _IssueFoundImpl;

  factory IssueFound.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueFound(
      number: jsonSerialization['number'] as int,
      where: _i2beef1g.IssueFoundIn.fromJson(
        (jsonSerialization['where'] as String),
      ),
      comment: jsonSerialization['comment'] as int?,
      login: jsonSerialization['login'] as String?,
      pull: jsonSerialization['pull'] as int?,
      chatId: jsonSerialization['chatId'] as int?,
    );
  }

  int number;

  _i2beef1g.IssueFoundIn where;

  /// The comment it matched in, by GitHub's id; the last of who [answered], by
  /// their login; null elsewhere.
  int? comment;

  /// Whose it is, as GitHub writes their login (S1020): the comment's author,
  /// who answered, or who it's assigned to. Null elsewhere, and from a server
  /// before S1020.
  String? login;

  /// The open pull request whose number matched (S1020); null elsewhere, and
  /// from a server before S1020.
  int? pull;

  /// The chat whose name matched (S1020); beside [shown], the newest on it, whose
  /// name a narrow row leaves out. Null elsewhere, and from a server before S1020.
  int? chatId;

  /// Returns a shallow copy of this [IssueFound]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  IssueFound copyWith({
    int? number,
    _i2beef1g.IssueFoundIn? where,
    int? comment,
    String? login,
    int? pull,
    int? chatId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueFound',
      'number': number,
      'where': where.toJson(),
      if (comment != null) 'comment': comment,
      if (login != null) 'login': login,
      if (pull != null) 'pull': pull,
      if (chatId != null) 'chatId': chatId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IssueFound',
      'number': number,
      'where': where.toJson(),
      if (comment != null) 'comment': comment,
      if (login != null) 'login': login,
      if (pull != null) 'pull': pull,
      if (chatId != null) 'chatId': chatId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _IssueFoundImpl extends IssueFound {
  _IssueFoundImpl({
    required int number,
    required _i2beef1g.IssueFoundIn where,
    int? comment,
    String? login,
    int? pull,
    int? chatId,
  }) : super._(
         number: number,
         where: where,
         comment: comment,
         login: login,
         pull: pull,
         chatId: chatId,
       );

  /// Returns a shallow copy of this [IssueFound]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  IssueFound copyWith({
    int? number,
    _i2beef1g.IssueFoundIn? where,
    Object? comment = _Undefined,
    Object? login = _Undefined,
    Object? pull = _Undefined,
    Object? chatId = _Undefined,
  }) {
    return IssueFound(
      number: number ?? this.number,
      where: where ?? this.where,
      comment: comment is int? ? comment : this.comment,
      login: login is String? ? login : this.login,
      pull: pull is int? ? pull : this.pull,
      chatId: chatId is int? ? chatId : this.chatId,
    );
  }
}
