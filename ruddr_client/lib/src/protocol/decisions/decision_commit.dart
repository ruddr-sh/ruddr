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

/// A commit linked to a decision (decisions.md, The agent settles), as
/// its repository, the project's own or another its project's chats work
/// in (S702), has it when the app reads the decision.
abstract class DecisionCommit
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DecisionCommit._({
    required this.sha,
    this.subject,
    this.at,
  });

  factory DecisionCommit({
    required String sha,
    String? subject,
    DateTime? at,
  }) = _DecisionCommitImpl;

  factory DecisionCommit.fromJson(Map<String, dynamic> jsonSerialization) {
    return DecisionCommit(
      sha: jsonSerialization['sha'] as String,
      subject: jsonSerialization['subject'] as String?,
      at: jsonSerialization['at'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  /// As its agent linked it: 7 to 40 hex digits.
  String sha;

  /// Its subject, its message's first line; null when the repository
  /// doesn't hold it.
  String? subject;

  /// When it was written, its author's date, in UTC; null when the
  /// repository doesn't hold it.
  DateTime? at;

  /// Returns a shallow copy of this [DecisionCommit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DecisionCommit copyWith({
    String? sha,
    String? subject,
    DateTime? at = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DecisionCommit',
      'sha': sha,
      if (subject != null) 'subject': subject,
      if (at != null) 'at': at?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DecisionCommit',
      'sha': sha,
      if (subject != null) 'subject': subject,
      if (at != null) 'at': at?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _DecisionCommitImpl extends DecisionCommit {
  _DecisionCommitImpl({
    required String sha,
    String? subject,
    DateTime? at,
  }) : super._(
         sha: sha,
         subject: subject,
         at: at,
       );

  /// Returns a shallow copy of this [DecisionCommit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DecisionCommit copyWith({
    String? sha,
    Object? subject = _Undefined,
    DateTime? at = const _isc.$UndefinedDateTime(),
  }) {
    return DecisionCommit(
      sha: sha ?? this.sha,
      subject: subject is String? ? subject : this.subject,
      at: at is _isc.UndefinedSentinel ? this.at : at,
    );
  }
}
