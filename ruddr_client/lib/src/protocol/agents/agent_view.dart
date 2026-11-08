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
import 'package:command_client/src/protocol/protocol.dart' as _ii6av8z2;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../agents/agent_kind.dart' as _i36msw6e;
import '../agents/agent_status_view.dart' as _ig4x8yqr;
import '../agents/agent_stop.dart' as _idkavrtn;
import '../agents/approval_request.dart' as _icl7p5qt;

/// One agent of the fleet (SPEC §12.2).
abstract class AgentView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AgentView._({
    required this.id,
    required this.chatId,
    required this.kind,
    required this.cwd,
    required this.live,
    this.status,
    required this.pendingApprovals,
    this.stopped,
  });

  factory AgentView({
    required String id,
    required int chatId,
    required _i36msw6e.AgentKind kind,
    required String cwd,
    required bool live,
    _ig4x8yqr.AgentStatusView? status,
    required List<_icl7p5qt.ApprovalRequest> pendingApprovals,
    _idkavrtn.AgentStop? stopped,
  }) = _AgentViewImpl;

  factory AgentView.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentView(
      id: jsonSerialization['id'] as String,
      chatId: jsonSerialization['chatId'] as int,
      kind: _i36msw6e.AgentKind.fromJson((jsonSerialization['kind'] as String)),
      cwd: jsonSerialization['cwd'] as String,
      live: _isc.BoolJsonExtension.fromJson(jsonSerialization['live']),
      status: jsonSerialization['status'] == null
          ? null
          : _ii6av8z2.Protocol().deserialize<_ig4x8yqr.AgentStatusView>(
              jsonSerialization['status'],
            ),
      pendingApprovals: _ii6av8z2.Protocol()
          .deserialize<List<_icl7p5qt.ApprovalRequest>>(
            jsonSerialization['pendingApprovals'],
          ),
      stopped: jsonSerialization['stopped'] == null
          ? null
          : _idkavrtn.AgentStop.fromJson(
              (jsonSerialization['stopped'] as String),
            ),
    );
  }

  /// The hc address, such as t7.
  String id;

  int chatId;

  _i36msw6e.AgentKind kind;

  String cwd;

  bool live;

  _ig4x8yqr.AgentStatusView? status;

  List<_icl7p5qt.ApprovalRequest> pendingApprovals;

  /// Why it stopped; null while it runs.
  _idkavrtn.AgentStop? stopped;

  /// Returns a shallow copy of this [AgentView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentView copyWith({
    String? id,
    int? chatId,
    _i36msw6e.AgentKind? kind,
    String? cwd,
    bool? live,
    _ig4x8yqr.AgentStatusView? status = const _UndefinedAgentView$status(),
    List<_icl7p5qt.ApprovalRequest>? pendingApprovals,
    _idkavrtn.AgentStop? stopped,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentView',
      'id': id,
      'chatId': chatId,
      'kind': kind.toJson(),
      'cwd': cwd,
      'live': live,
      if (status != null) 'status': status?.toJson(),
      'pendingApprovals': pendingApprovals.toJson(
        valueToJson: (v) => v.toJson(),
      ),
      if (stopped != null) 'stopped': stopped?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentView',
      'id': id,
      'chatId': chatId,
      'kind': kind.toJson(),
      'cwd': cwd,
      'live': live,
      if (status != null) 'status': status?.toJsonForProtocol(),
      'pendingApprovals': pendingApprovals.toJson(
        valueToJson: (v) => v.toJsonForProtocol(),
      ),
      if (stopped != null) 'stopped': stopped?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedAgentView$status extends _isc.UndefinedSentinel
    implements _ig4x8yqr.AgentStatusView {
  const _UndefinedAgentView$status();
}

class _AgentViewImpl extends AgentView {
  _AgentViewImpl({
    required String id,
    required int chatId,
    required _i36msw6e.AgentKind kind,
    required String cwd,
    required bool live,
    _ig4x8yqr.AgentStatusView? status,
    required List<_icl7p5qt.ApprovalRequest> pendingApprovals,
    _idkavrtn.AgentStop? stopped,
  }) : super._(
         id: id,
         chatId: chatId,
         kind: kind,
         cwd: cwd,
         live: live,
         status: status,
         pendingApprovals: pendingApprovals,
         stopped: stopped,
       );

  /// Returns a shallow copy of this [AgentView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentView copyWith({
    String? id,
    int? chatId,
    _i36msw6e.AgentKind? kind,
    String? cwd,
    bool? live,
    _ig4x8yqr.AgentStatusView? status = const _UndefinedAgentView$status(),
    List<_icl7p5qt.ApprovalRequest>? pendingApprovals,
    Object? stopped = _Undefined,
  }) {
    return AgentView(
      id: id ?? this.id,
      chatId: chatId ?? this.chatId,
      kind: kind ?? this.kind,
      cwd: cwd ?? this.cwd,
      live: live ?? this.live,
      status: status is _isc.UndefinedSentinel
          ? this.status?.copyWith()
          : status,
      pendingApprovals:
          pendingApprovals ??
          this.pendingApprovals.map((e0) => e0.copyWith()).toList(),
      stopped: stopped is _idkavrtn.AgentStop? ? stopped : this.stopped,
    );
  }
}
