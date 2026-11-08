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
import '../agents/agent_status_view.dart' as _ig4x8yqr;
import '../agents/approval_request.dart' as _icl7p5qt;
import '../chats/chat_event_kind.dart' as _il2tfifu;
import '../transcripts/chat_item.dart' as _icynvqfu;

/// The chat stream's one envelope (SPEC §12.1): `resync` first, then live
/// items, status and approvals. The app dedupes items by id against the
/// pages it loads (§12.4).
abstract class ChatEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatEvent._({
    required this.kind,
    this.items,
    this.removedIds,
    this.status,
    this.approvals,
    this.approval,
    this.approvalId,
    this.screenText,
    this.duration,
    this.historyExpiresAt,
  });

  factory ChatEvent({
    required _il2tfifu.ChatEventKind kind,
    List<_icynvqfu.ChatItem>? items,
    List<String>? removedIds,
    _ig4x8yqr.AgentStatusView? status,
    List<_icl7p5qt.ApprovalRequest>? approvals,
    _icl7p5qt.ApprovalRequest? approval,
    String? approvalId,
    String? screenText,
    Duration? duration,
    DateTime? historyExpiresAt,
  }) = _ChatEventImpl;

  factory ChatEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatEvent(
      kind: _il2tfifu.ChatEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      items: jsonSerialization['items'] == null
          ? null
          : _ii6av8z2.Protocol().deserialize<List<_icynvqfu.ChatItem>>(
              jsonSerialization['items'],
            ),
      removedIds: jsonSerialization['removedIds'] == null
          ? null
          : _ii6av8z2.Protocol().deserialize<List<String>>(
              jsonSerialization['removedIds'],
            ),
      status: jsonSerialization['status'] == null
          ? null
          : _ii6av8z2.Protocol().deserialize<_ig4x8yqr.AgentStatusView>(
              jsonSerialization['status'],
            ),
      approvals: jsonSerialization['approvals'] == null
          ? null
          : _ii6av8z2.Protocol().deserialize<List<_icl7p5qt.ApprovalRequest>>(
              jsonSerialization['approvals'],
            ),
      approval: jsonSerialization['approval'] == null
          ? null
          : _ii6av8z2.Protocol().deserialize<_icl7p5qt.ApprovalRequest>(
              jsonSerialization['approval'],
            ),
      approvalId: jsonSerialization['approvalId'] as String?,
      screenText: jsonSerialization['screenText'] as String?,
      duration: jsonSerialization['duration'] == null
          ? null
          : _isc.DurationJsonExtension.fromJson(jsonSerialization['duration']),
      historyExpiresAt: jsonSerialization['historyExpiresAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['historyExpiresAt'],
            ),
    );
  }

  _il2tfifu.ChatEventKind kind;

  /// items: new items, oldest first. resync: the messages queued now.
  List<_icynvqfu.ChatItem>? items;

  /// items: the ids of items that went, such as a queued message the agent
  /// took, or a Codex call that ended.
  List<String>? removedIds;

  /// resync and status: the agent's status; null when it has none, or no
  /// live agent.
  _ig4x8yqr.AgentStatusView? status;

  /// resync: the approvals pending.
  List<_icl7p5qt.ApprovalRequest>? approvals;

  /// approval: the new one.
  _icl7p5qt.ApprovalRequest? approval;

  /// approvalResolved: the one that went: answered, expired, or no longer
  /// shown.
  String? approvalId;

  /// What the agent's screen shows (`terminal.read`): in needsAttention,
  /// for a block other than a permission; in approval, for Claude's own
  /// dialog; in resync, for either, while it lasts.
  String? screenText;

  /// turnFinished: how long the turn took, when the transcript says.
  Duration? duration;

  /// resync and historyExpiry: when Claude starts deleting this chat's
  /// transcripts, the soonest of their last writes plus cleanupPeriodDays
  /// (SPEC §9.1); null for a Codex chat, or one with no transcript left.
  DateTime? historyExpiresAt;

  /// Returns a shallow copy of this [ChatEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatEvent copyWith({
    _il2tfifu.ChatEventKind? kind,
    List<_icynvqfu.ChatItem>? items =
        const _isc.$UndefinedList<_icynvqfu.ChatItem>(),
    List<String>? removedIds = const _isc.$UndefinedList<String>(),
    _ig4x8yqr.AgentStatusView? status = const _UndefinedChatEvent$status(),
    List<_icl7p5qt.ApprovalRequest>? approvals =
        const _isc.$UndefinedList<_icl7p5qt.ApprovalRequest>(),
    _icl7p5qt.ApprovalRequest? approval = const _UndefinedChatEvent$approval(),
    String? approvalId,
    String? screenText,
    Duration? duration = const _isc.$UndefinedDuration(),
    DateTime? historyExpiresAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatEvent',
      'kind': kind.toJson(),
      if (items != null) 'items': items?.toJson(valueToJson: (v) => v.toJson()),
      if (removedIds != null) 'removedIds': removedIds?.toJson(),
      if (status != null) 'status': status?.toJson(),
      if (approvals != null)
        'approvals': approvals?.toJson(valueToJson: (v) => v.toJson()),
      if (approval != null) 'approval': approval?.toJson(),
      if (approvalId != null) 'approvalId': approvalId,
      if (screenText != null) 'screenText': screenText,
      if (duration != null) 'duration': duration?.toJson(),
      if (historyExpiresAt != null)
        'historyExpiresAt': historyExpiresAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatEvent',
      'kind': kind.toJson(),
      if (items != null)
        'items': items?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (removedIds != null) 'removedIds': removedIds?.toJson(),
      if (status != null) 'status': status?.toJsonForProtocol(),
      if (approvals != null)
        'approvals': approvals?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (approval != null) 'approval': approval?.toJsonForProtocol(),
      if (approvalId != null) 'approvalId': approvalId,
      if (screenText != null) 'screenText': screenText,
      if (duration != null) 'duration': duration?.toJson(),
      if (historyExpiresAt != null)
        'historyExpiresAt': historyExpiresAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatEvent$status extends _isc.UndefinedSentinel
    implements _ig4x8yqr.AgentStatusView {
  const _UndefinedChatEvent$status();
}

class _UndefinedChatEvent$approval extends _isc.UndefinedSentinel
    implements _icl7p5qt.ApprovalRequest {
  const _UndefinedChatEvent$approval();
}

class _ChatEventImpl extends ChatEvent {
  _ChatEventImpl({
    required _il2tfifu.ChatEventKind kind,
    List<_icynvqfu.ChatItem>? items,
    List<String>? removedIds,
    _ig4x8yqr.AgentStatusView? status,
    List<_icl7p5qt.ApprovalRequest>? approvals,
    _icl7p5qt.ApprovalRequest? approval,
    String? approvalId,
    String? screenText,
    Duration? duration,
    DateTime? historyExpiresAt,
  }) : super._(
         kind: kind,
         items: items,
         removedIds: removedIds,
         status: status,
         approvals: approvals,
         approval: approval,
         approvalId: approvalId,
         screenText: screenText,
         duration: duration,
         historyExpiresAt: historyExpiresAt,
       );

  /// Returns a shallow copy of this [ChatEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatEvent copyWith({
    _il2tfifu.ChatEventKind? kind,
    List<_icynvqfu.ChatItem>? items =
        const _isc.$UndefinedList<_icynvqfu.ChatItem>(),
    List<String>? removedIds = const _isc.$UndefinedList<String>(),
    _ig4x8yqr.AgentStatusView? status = const _UndefinedChatEvent$status(),
    List<_icl7p5qt.ApprovalRequest>? approvals =
        const _isc.$UndefinedList<_icl7p5qt.ApprovalRequest>(),
    _icl7p5qt.ApprovalRequest? approval = const _UndefinedChatEvent$approval(),
    Object? approvalId = _Undefined,
    Object? screenText = _Undefined,
    Duration? duration = const _isc.$UndefinedDuration(),
    DateTime? historyExpiresAt = const _isc.$UndefinedDateTime(),
  }) {
    return ChatEvent(
      kind: kind ?? this.kind,
      items: items is _isc.UndefinedSentinel
          ? this.items?.map((e0) => e0.copyWith()).toList()
          : items,
      removedIds: removedIds is _isc.UndefinedSentinel
          ? this.removedIds?.map((e0) => e0).toList()
          : removedIds,
      status: status is _isc.UndefinedSentinel
          ? this.status?.copyWith()
          : status,
      approvals: approvals is _isc.UndefinedSentinel
          ? this.approvals?.map((e0) => e0.copyWith()).toList()
          : approvals,
      approval: approval is _isc.UndefinedSentinel
          ? this.approval?.copyWith()
          : approval,
      approvalId: approvalId is String? ? approvalId : this.approvalId,
      screenText: screenText is String? ? screenText : this.screenText,
      duration: duration is _isc.UndefinedSentinel ? this.duration : duration,
      historyExpiresAt: historyExpiresAt is _isc.UndefinedSentinel
          ? this.historyExpiresAt
          : historyExpiresAt,
    );
  }
}
