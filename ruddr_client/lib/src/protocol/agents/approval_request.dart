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
import '../approvals/approval_kind.dart' as _i0hur6u6;

/// A pending approval (SPEC §10).
abstract class ApprovalRequest
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ApprovalRequest._({
    required this.id,
    required this.agentId,
    required this.kind,
    required this.tool,
    required this.summary,
    required this.requestedAt,
  });

  factory ApprovalRequest({
    required String id,
    required String agentId,
    required _i0hur6u6.ApprovalKind kind,
    required String tool,
    required String summary,
    required DateTime requestedAt,
  }) = _ApprovalRequestImpl;

  factory ApprovalRequest.fromJson(Map<String, dynamic> jsonSerialization) {
    return ApprovalRequest(
      id: jsonSerialization['id'] as String,
      agentId: jsonSerialization['agentId'] as String,
      kind: _i0hur6u6.ApprovalKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      tool: jsonSerialization['tool'] as String,
      summary: jsonSerialization['summary'] as String,
      requestedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['requestedAt'],
      ),
    );
  }

  /// The hook's request id, or `dialog:<agent>:<turn>` for Claude's own
  /// dialog, which a new dialog changes.
  String id;

  String agentId;

  _i0hur6u6.ApprovalKind kind;

  String tool;

  String summary;

  DateTime requestedAt;

  /// Returns a shallow copy of this [ApprovalRequest]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ApprovalRequest copyWith({
    String? id,
    String? agentId,
    _i0hur6u6.ApprovalKind? kind,
    String? tool,
    String? summary,
    DateTime? requestedAt,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ApprovalRequest',
      'id': id,
      'agentId': agentId,
      'kind': kind.toJson(),
      'tool': tool,
      'summary': summary,
      'requestedAt': requestedAt.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ApprovalRequest',
      'id': id,
      'agentId': agentId,
      'kind': kind.toJson(),
      'tool': tool,
      'summary': summary,
      'requestedAt': requestedAt.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ApprovalRequestImpl extends ApprovalRequest {
  _ApprovalRequestImpl({
    required String id,
    required String agentId,
    required _i0hur6u6.ApprovalKind kind,
    required String tool,
    required String summary,
    required DateTime requestedAt,
  }) : super._(
         id: id,
         agentId: agentId,
         kind: kind,
         tool: tool,
         summary: summary,
         requestedAt: requestedAt,
       );

  /// Returns a shallow copy of this [ApprovalRequest]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ApprovalRequest copyWith({
    String? id,
    String? agentId,
    _i0hur6u6.ApprovalKind? kind,
    String? tool,
    String? summary,
    DateTime? requestedAt,
  }) {
    return ApprovalRequest(
      id: id ?? this.id,
      agentId: agentId ?? this.agentId,
      kind: kind ?? this.kind,
      tool: tool ?? this.tool,
      summary: summary ?? this.summary,
      requestedAt: requestedAt ?? this.requestedAt,
    );
  }
}
