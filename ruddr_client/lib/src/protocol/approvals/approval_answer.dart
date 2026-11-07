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
import '../approvals/approval_outcome.dart' as _i481l8us;

/// The reply to `approvals.answer` (SPEC §10, §12.3).
abstract class ApprovalAnswer
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ApprovalAnswer._({
    required this.outcome,
    this.allow,
  });

  factory ApprovalAnswer({
    required _i481l8us.ApprovalOutcome outcome,
    bool? allow,
  }) = _ApprovalAnswerImpl;

  factory ApprovalAnswer.fromJson(Map<String, dynamic> jsonSerialization) {
    return ApprovalAnswer(
      outcome: _i481l8us.ApprovalOutcome.fromJson(
        (jsonSerialization['outcome'] as String),
      ),
      allow: jsonSerialization['allow'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['allow']),
    );
  }

  _i481l8us.ApprovalOutcome outcome;

  /// The answer that counts: yours, or the first one when another came
  /// first. Null when it expired before any.
  bool? allow;

  /// Returns a shallow copy of this [ApprovalAnswer]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ApprovalAnswer copyWith({
    _i481l8us.ApprovalOutcome? outcome,
    bool? allow,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ApprovalAnswer',
      'outcome': outcome.toJson(),
      if (allow != null) 'allow': allow,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ApprovalAnswer',
      'outcome': outcome.toJson(),
      if (allow != null) 'allow': allow,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ApprovalAnswerImpl extends ApprovalAnswer {
  _ApprovalAnswerImpl({
    required _i481l8us.ApprovalOutcome outcome,
    bool? allow,
  }) : super._(
         outcome: outcome,
         allow: allow,
       );

  /// Returns a shallow copy of this [ApprovalAnswer]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ApprovalAnswer copyWith({
    _i481l8us.ApprovalOutcome? outcome,
    Object? allow = _Undefined,
  }) {
    return ApprovalAnswer(
      outcome: outcome ?? this.outcome,
      allow: allow is bool? ? allow : this.allow,
    );
  }
}
