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

/// Your reply to an issue, written in its glance's box and kept as its
/// one draft until Post sends it (github-prs/p4 A; github.md, *Drafts
/// and Post*): nothing reaches GitHub before.
abstract class IssueReply
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  IssueReply._({
    required this.words,
    required this.at,
  });

  factory IssueReply({
    required String words,
    required DateTime at,
  }) = _IssueReplyImpl;

  factory IssueReply.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueReply(
      words: jsonSerialization['words'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  /// Its words, Markdown.
  String words;

  /// When you last wrote it.
  DateTime at;

  /// Returns a shallow copy of this [IssueReply]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  IssueReply copyWith({
    String? words,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueReply',
      'words': words,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'IssueReply',
      'words': words,
      'at': at.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _IssueReplyImpl extends IssueReply {
  _IssueReplyImpl({
    required String words,
    required DateTime at,
  }) : super._(
         words: words,
         at: at,
       );

  /// Returns a shallow copy of this [IssueReply]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  IssueReply copyWith({
    String? words,
    DateTime? at,
  }) {
    return IssueReply(
      words: words ?? this.words,
      at: at ?? this.at,
    );
  }
}
