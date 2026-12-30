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
import '../chats/chat_step_kind.dart' as _isyx6ofp;
import '../transcripts/chat_item.dart' as _icynvqfu;

/// What names a chat's live line while its agent works on a turn (S336;
/// chat.md, *One machine decides it*), as the server's one machine decides
/// it from the agent's lines in order, live, after a restart and from any
/// page alike.
@_isc.immutable
abstract class ChatStep
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const ChatStep._({
    required this.kind,
    this.text,
    this.item,
    this.threadId,
    this.since,
    this.runId,
  });

  const factory ChatStep({
    required _isyx6ofp.ChatStepKind kind,
    String? text,
    _icynvqfu.ChatItem? item,
    int? threadId,
    DateTime? since,
    String? runId,
  }) = _ChatStepImpl;

  factory ChatStep.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatStep(
      kind: _isyx6ofp.ChatStepKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      text: jsonSerialization['text'] as String?,
      item: jsonSerialization['item'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_icynvqfu.ChatItem>(
              jsonSerialization['item'],
            ),
      threadId: jsonSerialization['threadId'] as int?,
      since: jsonSerialization['since'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['since']),
      runId: jsonSerialization['runId'] as String?,
    );
  }

  final _isyx6ofp.ChatStepKind kind;

  /// Its words, for [ChatStepKind.words]; the command a poll waits on, for
  /// [ChatStepKind.waits]; a call's command, its file or its tool's
  /// argument, for [ChatStepKind.call]. Null for the others.
  final String? text;

  /// For [ChatStepKind.call], the item as the thread draws it, with no
  /// output, so the line draws it as the run does; for
  /// [ChatStepKind.waits], the poll. Null for the others.
  final _icynvqfu.ChatItem? item;

  /// The thread whose turn it is (S94): null for the chat's own, else the
  /// side thread whose run it is, whose view draws the line.
  final int? threadId;

  /// When its agent began this step (S699), in UTC: its call's own start,
  /// its compaction's, or when it went to work, or wrote what it says. Null
  /// from a server before it.
  final DateTime? since;

  /// Which of what runs under its agent it is, by its [BackgroundRun.id] in its
  /// chat's row, so it's said once, in the step or in that list: for
  /// [ChatStepKind.waits], the command it waits on; for [ChatStepKind.call],
  /// the subagent that call started. Null where that list doesn't have it, for
  /// any other step, and from a server before it.
  final String? runId;

  /// Returns a shallow copy of this [ChatStep]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatStep copyWith({
    _isyx6ofp.ChatStepKind? kind,
    String? text,
    _icynvqfu.ChatItem? item = const _UndefinedChatStep$item(),
    int? threadId,
    DateTime? since = const _isc.$UndefinedDateTime(),
    String? runId,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is ChatStep &&
            (identical(
                  other.kind,
                  kind,
                ) ||
                other.kind == kind) &&
            (identical(
                  other.text,
                  text,
                ) ||
                other.text == text) &&
            (identical(
                  other.item,
                  item,
                ) ||
                other.item == item) &&
            (identical(
                  other.threadId,
                  threadId,
                ) ||
                other.threadId == threadId) &&
            (identical(
                  other.since,
                  since,
                ) ||
                other.since == since) &&
            (identical(
                  other.runId,
                  runId,
                ) ||
                other.runId == runId);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      kind,
      text,
      item,
      threadId,
      since,
      runId,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatStep',
      'kind': kind.toJson(),
      if (text != null) 'text': text,
      if (item != null) 'item': item?.toJson(),
      if (threadId != null) 'threadId': threadId,
      if (since != null) 'since': since?.toJson(),
      if (runId != null) 'runId': runId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatStep',
      'kind': kind.toJson(),
      if (text != null) 'text': text,
      if (item != null) 'item': item?.toJsonForProtocol(),
      if (threadId != null) 'threadId': threadId,
      if (since != null) 'since': since?.toJson(),
      if (runId != null) 'runId': runId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatStep$item extends _isc.UndefinedSentinel
    implements _icynvqfu.ChatItem {
  const _UndefinedChatStep$item();
}

class _ChatStepImpl extends ChatStep {
  const _ChatStepImpl({
    required _isyx6ofp.ChatStepKind kind,
    String? text,
    _icynvqfu.ChatItem? item,
    int? threadId,
    DateTime? since,
    String? runId,
  }) : super._(
         kind: kind,
         text: text,
         item: item,
         threadId: threadId,
         since: since,
         runId: runId,
       );

  /// Returns a shallow copy of this [ChatStep]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatStep copyWith({
    _isyx6ofp.ChatStepKind? kind,
    Object? text = _Undefined,
    _icynvqfu.ChatItem? item = const _UndefinedChatStep$item(),
    Object? threadId = _Undefined,
    DateTime? since = const _isc.$UndefinedDateTime(),
    Object? runId = _Undefined,
  }) {
    return ChatStep(
      kind: kind ?? this.kind,
      text: text is String? ? text : this.text,
      item: item is _isc.UndefinedSentinel ? this.item?.copyWith() : item,
      threadId: threadId is int? ? threadId : this.threadId,
      since: since is _isc.UndefinedSentinel ? this.since : since,
      runId: runId is String? ? runId : this.runId,
    );
  }
}
