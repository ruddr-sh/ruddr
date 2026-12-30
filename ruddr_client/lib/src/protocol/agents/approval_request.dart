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
@_isc.immutable
abstract class ApprovalRequest
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const ApprovalRequest._({
    required this.id,
    required this.agentId,
    required this.kind,
    required this.tool,
    required this.summary,
    required this.requestedAt,
    this.forward,
  });

  const factory ApprovalRequest({
    required String id,
    required String agentId,
    required _i0hur6u6.ApprovalKind kind,
    required String tool,
    required String summary,
    required DateTime requestedAt,
    String? forward,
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
      forward: jsonSerialization['forward'] as String?,
    );
  }

  /// What it's known by from its card's coming until it went: the hook's
  /// request id, or `dialog:<agent>:<turn>` for one that came as the
  /// agent's own dialog, which a new dialog changes.
  final String id;

  final String agentId;

  final _i0hur6u6.ApprovalKind kind;

  final String tool;

  final String summary;

  final DateTime requestedAt;

  /// A member's Allow? as you have it (S55): its coordinator's note when it
  /// forwarded it, or the server's reason when its coordinator isn't
  /// running; null while it's its coordinator's, and for a chat that's no
  /// member's.
  final String? forward;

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
    String? forward,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is ApprovalRequest &&
            (identical(
                  other.id,
                  id,
                ) ||
                other.id == id) &&
            (identical(
                  other.agentId,
                  agentId,
                ) ||
                other.agentId == agentId) &&
            (identical(
                  other.kind,
                  kind,
                ) ||
                other.kind == kind) &&
            (identical(
                  other.tool,
                  tool,
                ) ||
                other.tool == tool) &&
            (identical(
                  other.summary,
                  summary,
                ) ||
                other.summary == summary) &&
            (identical(
                  other.requestedAt,
                  requestedAt,
                ) ||
                other.requestedAt == requestedAt) &&
            (identical(
                  other.forward,
                  forward,
                ) ||
                other.forward == forward);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      id,
      agentId,
      kind,
      tool,
      summary,
      requestedAt,
      forward,
    );
  }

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
      if (forward != null) 'forward': forward,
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
      if (forward != null) 'forward': forward,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ApprovalRequestImpl extends ApprovalRequest {
  const _ApprovalRequestImpl({
    required String id,
    required String agentId,
    required _i0hur6u6.ApprovalKind kind,
    required String tool,
    required String summary,
    required DateTime requestedAt,
    String? forward,
  }) : super._(
         id: id,
         agentId: agentId,
         kind: kind,
         tool: tool,
         summary: summary,
         requestedAt: requestedAt,
         forward: forward,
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
    Object? forward = _Undefined,
  }) {
    return ApprovalRequest(
      id: id ?? this.id,
      agentId: agentId ?? this.agentId,
      kind: kind ?? this.kind,
      tool: tool ?? this.tool,
      summary: summary ?? this.summary,
      requestedAt: requestedAt ?? this.requestedAt,
      forward: forward is String? ? forward : this.forward,
    );
  }
}
