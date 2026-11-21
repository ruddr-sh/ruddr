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
import '../agents/agent_status_view.dart' as _ig4x8yqr;
import '../agents/approval_request.dart' as _icl7p5qt;
import '../chats/chat_draft.dart' as _io2m7w68;
import '../chats/chat_event_kind.dart' as _il2tfifu;
import '../transcripts/chat_item.dart' as _icynvqfu;
import '../transcripts/chat_map.dart' as _in5r03v7;

/// The chat stream's one envelope (SPEC §12.1): `resync` first, then live
/// items, status and approvals. The app dedupes items by id against the
/// pages it loads (§12.4).
abstract class ChatEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatEvent._({
    required this.kind,
    this.items,
    this.removedIds,
    this.pulledIds,
    this.status,
    this.approvals,
    this.approvalLines,
    this.approval,
    this.approvalId,
    this.screenText,
    this.duration,
    this.historyExpiresAt,
    this.contextTokens,
    this.contextWindow,
    this.lastTurnEndedAt,
    this.cacheWarmUntil,
    this.draft,
    this.map,
  });

  factory ChatEvent({
    required _il2tfifu.ChatEventKind kind,
    List<_icynvqfu.ChatItem>? items,
    List<String>? removedIds,
    List<String>? pulledIds,
    _ig4x8yqr.AgentStatusView? status,
    List<_icl7p5qt.ApprovalRequest>? approvals,
    List<_icynvqfu.ChatItem>? approvalLines,
    _icl7p5qt.ApprovalRequest? approval,
    String? approvalId,
    String? screenText,
    Duration? duration,
    DateTime? historyExpiresAt,
    int? contextTokens,
    int? contextWindow,
    DateTime? lastTurnEndedAt,
    DateTime? cacheWarmUntil,
    _io2m7w68.ChatDraft? draft,
    _in5r03v7.ChatMap? map,
  }) = _ChatEventImpl;

  factory ChatEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatEvent(
      kind: _il2tfifu.ChatEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      items: jsonSerialization['items'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_icynvqfu.ChatItem>>(
              jsonSerialization['items'],
            ),
      removedIds: jsonSerialization['removedIds'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['removedIds'],
            ),
      pulledIds: jsonSerialization['pulledIds'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['pulledIds'],
            ),
      status: jsonSerialization['status'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ig4x8yqr.AgentStatusView>(
              jsonSerialization['status'],
            ),
      approvals: jsonSerialization['approvals'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_icl7p5qt.ApprovalRequest>>(
              jsonSerialization['approvals'],
            ),
      approvalLines: jsonSerialization['approvalLines'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_icynvqfu.ChatItem>>(
              jsonSerialization['approvalLines'],
            ),
      approval: jsonSerialization['approval'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_icl7p5qt.ApprovalRequest>(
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
      contextTokens: jsonSerialization['contextTokens'] as int?,
      contextWindow: jsonSerialization['contextWindow'] as int?,
      lastTurnEndedAt: jsonSerialization['lastTurnEndedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['lastTurnEndedAt'],
            ),
      cacheWarmUntil: jsonSerialization['cacheWarmUntil'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['cacheWarmUntil'],
            ),
      draft: jsonSerialization['draft'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_io2m7w68.ChatDraft>(
              jsonSerialization['draft'],
            ),
      map: jsonSerialization['map'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_in5r03v7.ChatMap>(
              jsonSerialization['map'],
            ),
    );
  }

  _il2tfifu.ChatEventKind kind;

  /// items: new items, oldest first. resync: the messages queued now.
  /// approvalResolved: the line of the Allow? that went (S31).
  List<_icynvqfu.ChatItem>? items;

  /// items: the ids of items that went, such as a queued message the agent
  /// took, or a Codex call that ended.
  List<String>? removedIds;

  /// items: the ids of queued messages a `popAll` pulled back into
  /// Claude's input to edit (S57), Up pressed in the app or in its TUI,
  /// for the app to fold at once. removedIds holds them too, for an app
  /// from before them, which folds each once its line is late.
  List<String>? pulledIds;

  /// resync and status: the agent's status; null when it has none, or no
  /// live agent.
  _ig4x8yqr.AgentStatusView? status;

  /// resync: the approvals pending.
  List<_icl7p5qt.ApprovalRequest>? approvals;

  /// resync: the lines of the chat's Allow?s that went (S31), its newest
  /// 200, oldest first, for the app to place into the pages it holds by
  /// their `at`: one that went while the app was away comes back where
  /// its card was.
  List<_icynvqfu.ChatItem>? approvalLines;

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

  /// resync and context: the agent's context now, in tokens, and the
  /// window it is measured against (SPEC §22): Claude's auto-compact window
  /// for its model, as its settings set it, or Codex's model window; null
  /// when unknown.
  int? contextTokens;

  int? contextWindow;

  /// resync and context: when the agent's last turn ended, and until when
  /// Claude's cache is warm, an hour after its latest request; null for
  /// Codex's.
  DateTime? lastTurnEndedAt;

  DateTime? cacheWarmUntil;

  /// resync and draft: the chat's draft (SPEC §6), its text empty when
  /// there's none, always numbered, with its staged messages (S118).
  _io2m7w68.ChatDraft? draft;

  /// map: what changed in the chat's map (S119), from its first stretch
  /// that changed on.
  _in5r03v7.ChatMap? map;

  /// Returns a shallow copy of this [ChatEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatEvent copyWith({
    _il2tfifu.ChatEventKind? kind,
    List<_icynvqfu.ChatItem>? items =
        const _isc.$UndefinedList<_icynvqfu.ChatItem>(),
    List<String>? removedIds = const _isc.$UndefinedList<String>(),
    List<String>? pulledIds = const _isc.$UndefinedList<String>(),
    _ig4x8yqr.AgentStatusView? status = const _UndefinedChatEvent$status(),
    List<_icl7p5qt.ApprovalRequest>? approvals =
        const _isc.$UndefinedList<_icl7p5qt.ApprovalRequest>(),
    List<_icynvqfu.ChatItem>? approvalLines =
        const _isc.$UndefinedList<_icynvqfu.ChatItem>(),
    _icl7p5qt.ApprovalRequest? approval = const _UndefinedChatEvent$approval(),
    String? approvalId,
    String? screenText,
    Duration? duration = const _isc.$UndefinedDuration(),
    DateTime? historyExpiresAt = const _isc.$UndefinedDateTime(),
    int? contextTokens,
    int? contextWindow,
    DateTime? lastTurnEndedAt = const _isc.$UndefinedDateTime(),
    DateTime? cacheWarmUntil = const _isc.$UndefinedDateTime(),
    _io2m7w68.ChatDraft? draft = const _UndefinedChatEvent$draft(),
    _in5r03v7.ChatMap? map = const _UndefinedChatEvent$map(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatEvent',
      'kind': kind.toJson(),
      if (items != null) 'items': items?.toJson(valueToJson: (v) => v.toJson()),
      if (removedIds != null) 'removedIds': removedIds?.toJson(),
      if (pulledIds != null) 'pulledIds': pulledIds?.toJson(),
      if (status != null) 'status': status?.toJson(),
      if (approvals != null)
        'approvals': approvals?.toJson(valueToJson: (v) => v.toJson()),
      if (approvalLines != null)
        'approvalLines': approvalLines?.toJson(valueToJson: (v) => v.toJson()),
      if (approval != null) 'approval': approval?.toJson(),
      if (approvalId != null) 'approvalId': approvalId,
      if (screenText != null) 'screenText': screenText,
      if (duration != null) 'duration': duration?.toJson(),
      if (historyExpiresAt != null)
        'historyExpiresAt': historyExpiresAt?.toJson(),
      if (contextTokens != null) 'contextTokens': contextTokens,
      if (contextWindow != null) 'contextWindow': contextWindow,
      if (lastTurnEndedAt != null) 'lastTurnEndedAt': lastTurnEndedAt?.toJson(),
      if (cacheWarmUntil != null) 'cacheWarmUntil': cacheWarmUntil?.toJson(),
      if (draft != null) 'draft': draft?.toJson(),
      if (map != null) 'map': map?.toJson(),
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
      if (pulledIds != null) 'pulledIds': pulledIds?.toJson(),
      if (status != null) 'status': status?.toJsonForProtocol(),
      if (approvals != null)
        'approvals': approvals?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (approvalLines != null)
        'approvalLines': approvalLines?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (approval != null) 'approval': approval?.toJsonForProtocol(),
      if (approvalId != null) 'approvalId': approvalId,
      if (screenText != null) 'screenText': screenText,
      if (duration != null) 'duration': duration?.toJson(),
      if (historyExpiresAt != null)
        'historyExpiresAt': historyExpiresAt?.toJson(),
      if (contextTokens != null) 'contextTokens': contextTokens,
      if (contextWindow != null) 'contextWindow': contextWindow,
      if (lastTurnEndedAt != null) 'lastTurnEndedAt': lastTurnEndedAt?.toJson(),
      if (cacheWarmUntil != null) 'cacheWarmUntil': cacheWarmUntil?.toJson(),
      if (draft != null) 'draft': draft?.toJsonForProtocol(),
      if (map != null) 'map': map?.toJsonForProtocol(),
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

class _UndefinedChatEvent$draft extends _isc.UndefinedSentinel
    implements _io2m7w68.ChatDraft {
  const _UndefinedChatEvent$draft();
}

class _UndefinedChatEvent$map extends _isc.UndefinedSentinel
    implements _in5r03v7.ChatMap {
  const _UndefinedChatEvent$map();
}

class _ChatEventImpl extends ChatEvent {
  _ChatEventImpl({
    required _il2tfifu.ChatEventKind kind,
    List<_icynvqfu.ChatItem>? items,
    List<String>? removedIds,
    List<String>? pulledIds,
    _ig4x8yqr.AgentStatusView? status,
    List<_icl7p5qt.ApprovalRequest>? approvals,
    List<_icynvqfu.ChatItem>? approvalLines,
    _icl7p5qt.ApprovalRequest? approval,
    String? approvalId,
    String? screenText,
    Duration? duration,
    DateTime? historyExpiresAt,
    int? contextTokens,
    int? contextWindow,
    DateTime? lastTurnEndedAt,
    DateTime? cacheWarmUntil,
    _io2m7w68.ChatDraft? draft,
    _in5r03v7.ChatMap? map,
  }) : super._(
         kind: kind,
         items: items,
         removedIds: removedIds,
         pulledIds: pulledIds,
         status: status,
         approvals: approvals,
         approvalLines: approvalLines,
         approval: approval,
         approvalId: approvalId,
         screenText: screenText,
         duration: duration,
         historyExpiresAt: historyExpiresAt,
         contextTokens: contextTokens,
         contextWindow: contextWindow,
         lastTurnEndedAt: lastTurnEndedAt,
         cacheWarmUntil: cacheWarmUntil,
         draft: draft,
         map: map,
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
    List<String>? pulledIds = const _isc.$UndefinedList<String>(),
    _ig4x8yqr.AgentStatusView? status = const _UndefinedChatEvent$status(),
    List<_icl7p5qt.ApprovalRequest>? approvals =
        const _isc.$UndefinedList<_icl7p5qt.ApprovalRequest>(),
    List<_icynvqfu.ChatItem>? approvalLines =
        const _isc.$UndefinedList<_icynvqfu.ChatItem>(),
    _icl7p5qt.ApprovalRequest? approval = const _UndefinedChatEvent$approval(),
    Object? approvalId = _Undefined,
    Object? screenText = _Undefined,
    Duration? duration = const _isc.$UndefinedDuration(),
    DateTime? historyExpiresAt = const _isc.$UndefinedDateTime(),
    Object? contextTokens = _Undefined,
    Object? contextWindow = _Undefined,
    DateTime? lastTurnEndedAt = const _isc.$UndefinedDateTime(),
    DateTime? cacheWarmUntil = const _isc.$UndefinedDateTime(),
    _io2m7w68.ChatDraft? draft = const _UndefinedChatEvent$draft(),
    _in5r03v7.ChatMap? map = const _UndefinedChatEvent$map(),
  }) {
    return ChatEvent(
      kind: kind ?? this.kind,
      items: items is _isc.UndefinedSentinel
          ? this.items?.map((e0) => e0.copyWith()).toList()
          : items,
      removedIds: removedIds is _isc.UndefinedSentinel
          ? this.removedIds?.map((e0) => e0).toList()
          : removedIds,
      pulledIds: pulledIds is _isc.UndefinedSentinel
          ? this.pulledIds?.map((e0) => e0).toList()
          : pulledIds,
      status: status is _isc.UndefinedSentinel
          ? this.status?.copyWith()
          : status,
      approvals: approvals is _isc.UndefinedSentinel
          ? this.approvals?.map((e0) => e0.copyWith()).toList()
          : approvals,
      approvalLines: approvalLines is _isc.UndefinedSentinel
          ? this.approvalLines?.map((e0) => e0.copyWith()).toList()
          : approvalLines,
      approval: approval is _isc.UndefinedSentinel
          ? this.approval?.copyWith()
          : approval,
      approvalId: approvalId is String? ? approvalId : this.approvalId,
      screenText: screenText is String? ? screenText : this.screenText,
      duration: duration is _isc.UndefinedSentinel ? this.duration : duration,
      historyExpiresAt: historyExpiresAt is _isc.UndefinedSentinel
          ? this.historyExpiresAt
          : historyExpiresAt,
      contextTokens: contextTokens is int? ? contextTokens : this.contextTokens,
      contextWindow: contextWindow is int? ? contextWindow : this.contextWindow,
      lastTurnEndedAt: lastTurnEndedAt is _isc.UndefinedSentinel
          ? this.lastTurnEndedAt
          : lastTurnEndedAt,
      cacheWarmUntil: cacheWarmUntil is _isc.UndefinedSentinel
          ? this.cacheWarmUntil
          : cacheWarmUntil,
      draft: draft is _isc.UndefinedSentinel ? this.draft?.copyWith() : draft,
      map: map is _isc.UndefinedSentinel ? this.map?.copyWith() : map,
    );
  }
}
