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

/// An agents call that failed, and why.
abstract class AgentException
    implements
        _isc.SerializableException,
        _isc.SerializableModel,
        _isc.ProtocolSerialization {
  AgentException._({
    required this.kind,
    required this.message,
  });

  factory AgentException({
    required _ij0rwqty.AgentErrorKind kind,
    required String message,
  }) = _AgentExceptionImpl;

  factory AgentException.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentException(
      kind: _ij0rwqty.AgentErrorKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      message: jsonSerialization['message'] as String,
    );
  }

  _ij0rwqty.AgentErrorKind kind;

  String message;

  /// Returns a shallow copy of this [AgentException]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentException copyWith({
    _ij0rwqty.AgentErrorKind? kind,
    String? message,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentException',
      'kind': kind.toJson(),
      'message': message,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentException',
      'kind': kind.toJson(),
      'message': message,
    };
  }

  @override
  String toString() {
    return 'AgentException(kind: $kind, message: $message)';
  }
}

class _AgentExceptionImpl extends AgentException {
  _AgentExceptionImpl({
    required _ij0rwqty.AgentErrorKind kind,
    required String message,
  }) : super._(
         kind: kind,
         message: message,
       );

  /// Returns a shallow copy of this [AgentException]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentException copyWith({
    _ij0rwqty.AgentErrorKind? kind,
    String? message,
  }) {
    return AgentException(
      kind: kind ?? this.kind,
      message: message ?? this.message,
    );
  }
}
