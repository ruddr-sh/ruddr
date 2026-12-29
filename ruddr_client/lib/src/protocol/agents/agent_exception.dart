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
import '../agents/agent_error_kind.dart' as _ij0rwqty;

/// An agents call that failed, and why, for its two readers (S839;
/// `lib/src/refusals.dart`).
abstract class AgentException
    implements
        _isc.SerializableException,
        _isc.SerializableModel,
        _isc.ProtocolSerialization {
  AgentException._({
    required this.kind,
    required this.message,
    this.says,
    this.at,
    this.issue,
  });

  factory AgentException({
    required _ij0rwqty.AgentErrorKind kind,
    required String message,
    String? says,
    DateTime? at,
    String? issue,
  }) = _AgentExceptionImpl;

  factory AgentException.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentException(
      kind: _ij0rwqty.AgentErrorKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      message: jsonSerialization['message'] as String,
      says: jsonSerialization['says'] as String?,
      at: jsonSerialization['at'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      issue: jsonSerialization['issue'] as String?,
    );
  }

  _ij0rwqty.AgentErrorKind kind;

  /// For an agent, `ruddr` and the log: names the chat, the state and the
  /// cause as they are.
  String message;

  /// For a person, as the app shows it, where [message] isn't fit for one: it
  /// names a chat or a project by number, a path of Ruddr's, a state's inner
  /// name, or another program's words. What happened, then what to do, in a
  /// sentence or two. None where [message] serves both, and from a server
  /// before S839: the app shows [message] then, as a sentence.
  String? says;

  /// The time that [says] holds a place for, as `{at}`: the app writes it
  /// there by the reader's own clock.
  DateTime? at;

  /// For `gone`, the page of the issue its note went to GitHub as (A635);
  /// null for one that was deleted.
  String? issue;

  /// Returns a shallow copy of this [AgentException]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentException copyWith({
    _ij0rwqty.AgentErrorKind? kind,
    String? message,
    String? says,
    DateTime? at = const _isc.$UndefinedDateTime(),
    String? issue,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentException',
      'kind': kind.toJson(),
      'message': message,
      if (says != null) 'says': says,
      if (at != null) 'at': at?.toJson(),
      if (issue != null) 'issue': issue,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentException',
      'kind': kind.toJson(),
      'message': message,
      if (says != null) 'says': says,
      if (at != null) 'at': at?.toJson(),
      if (issue != null) 'issue': issue,
    };
  }

  @override
  String toString() {
    return 'AgentException(kind: $kind, message: $message, says: $says, at: $at, issue: $issue)';
  }
}

class _Undefined {}

class _AgentExceptionImpl extends AgentException {
  _AgentExceptionImpl({
    required _ij0rwqty.AgentErrorKind kind,
    required String message,
    String? says,
    DateTime? at,
    String? issue,
  }) : super._(
         kind: kind,
         message: message,
         says: says,
         at: at,
         issue: issue,
       );

  /// Returns a shallow copy of this [AgentException]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentException copyWith({
    _ij0rwqty.AgentErrorKind? kind,
    String? message,
    Object? says = _Undefined,
    DateTime? at = const _isc.$UndefinedDateTime(),
    Object? issue = _Undefined,
  }) {
    return AgentException(
      kind: kind ?? this.kind,
      message: message ?? this.message,
      says: says is String? ? says : this.says,
      at: at is _isc.UndefinedSentinel ? this.at : at,
      issue: issue is String? ? issue : this.issue,
    );
  }
}
