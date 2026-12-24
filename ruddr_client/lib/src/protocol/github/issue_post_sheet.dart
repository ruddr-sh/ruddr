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

/// Post's sheet for your reply to an issue (github.md, *Post shows what
/// leaves*: "Its sheet lists what it sends, in order, who it's sent as
/// and who GitHub notifies"), read again as it opens: the comment it
/// sends, as whom, to which repository, and whom GitHub notifies.
abstract class IssuePostSheet
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  IssuePostSheet._({
    required this.login,
    required this.repository,
    required this.notifies,
    required this.words,
  });

  factory IssuePostSheet({
    required String login,
    required String repository,
    required List<String> notifies,
    required String words,
  }) = _IssuePostSheetImpl;

  factory IssuePostSheet.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssuePostSheet(
      login: jsonSerialization['login'] as String,
      repository: jsonSerialization['repository'] as String,
      notifies: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['notifies'],
      ),
      words: jsonSerialization['words'] as String,
    );
  }

  /// The gh login's, which it posts as.
  String login;

  /// The repository, as `owner/name`.
  String repository;

  /// The logins GitHub notifies of it.
  List<String> notifies;

  /// Your reply's words, as it sends them.
  String words;

  /// Returns a shallow copy of this [IssuePostSheet]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  IssuePostSheet copyWith({
    String? login,
    String? repository,
    List<String>? notifies,
    String? words,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssuePostSheet',
      'login': login,
      'repository': repository,
      'notifies': notifies.toJson(),
      'words': words,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IssuePostSheet',
      'login': login,
      'repository': repository,
      'notifies': notifies.toJson(),
      'words': words,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _IssuePostSheetImpl extends IssuePostSheet {
  _IssuePostSheetImpl({
    required String login,
    required String repository,
    required List<String> notifies,
    required String words,
  }) : super._(
         login: login,
         repository: repository,
         notifies: notifies,
         words: words,
       );

  /// Returns a shallow copy of this [IssuePostSheet]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  IssuePostSheet copyWith({
    String? login,
    String? repository,
    List<String>? notifies,
    String? words,
  }) {
    return IssuePostSheet(
      login: login ?? this.login,
      repository: repository ?? this.repository,
      notifies: notifies ?? this.notifies.map((e0) => e0).toList(),
      words: words ?? this.words,
    );
  }
}
