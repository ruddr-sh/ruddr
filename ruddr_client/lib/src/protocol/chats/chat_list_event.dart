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
import '../chats/chat_list_event_kind.dart' as _iy8x36s4;
import '../chats/chat_list_row.dart' as _ir2wytmm;

/// The rail's stream's one envelope (SPEC §12.1, §12.3): a snapshot first,
/// then changes.
abstract class ChatListEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatListEvent._({
    required this.kind,
    this.rows,
    this.row,
    this.chatId,
  });

  factory ChatListEvent({
    required _iy8x36s4.ChatListEventKind kind,
    List<_ir2wytmm.ChatListRow>? rows,
    _ir2wytmm.ChatListRow? row,
    int? chatId,
  }) = _ChatListEventImpl;

  factory ChatListEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatListEvent(
      kind: _iy8x36s4.ChatListEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      rows: jsonSerialization['rows'] == null
          ? null
          : _ii6av8z2.Protocol().deserialize<List<_ir2wytmm.ChatListRow>>(
              jsonSerialization['rows'],
            ),
      row: jsonSerialization['row'] == null
          ? null
          : _ii6av8z2.Protocol().deserialize<_ir2wytmm.ChatListRow>(
              jsonSerialization['row'],
            ),
      chatId: jsonSerialization['chatId'] as int?,
    );
  }

  _iy8x36s4.ChatListEventKind kind;

  /// snapshot: every chat, the most recently active first.
  List<_ir2wytmm.ChatListRow>? rows;

  /// added and changed: the row as it is now.
  _ir2wytmm.ChatListRow? row;

  /// removed: the chat that left.
  int? chatId;

  /// Returns a shallow copy of this [ChatListEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatListEvent copyWith({
    _iy8x36s4.ChatListEventKind? kind,
    List<_ir2wytmm.ChatListRow>? rows =
        const _isc.$UndefinedList<_ir2wytmm.ChatListRow>(),
    _ir2wytmm.ChatListRow? row = const _UndefinedChatListEvent$row(),
    int? chatId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatListEvent',
      'kind': kind.toJson(),
      if (rows != null) 'rows': rows?.toJson(valueToJson: (v) => v.toJson()),
      if (row != null) 'row': row?.toJson(),
      if (chatId != null) 'chatId': chatId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatListEvent',
      'kind': kind.toJson(),
      if (rows != null)
        'rows': rows?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (row != null) 'row': row?.toJsonForProtocol(),
      if (chatId != null) 'chatId': chatId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatListEvent$row extends _isc.UndefinedSentinel
    implements _ir2wytmm.ChatListRow {
  const _UndefinedChatListEvent$row();
}

class _ChatListEventImpl extends ChatListEvent {
  _ChatListEventImpl({
    required _iy8x36s4.ChatListEventKind kind,
    List<_ir2wytmm.ChatListRow>? rows,
    _ir2wytmm.ChatListRow? row,
    int? chatId,
  }) : super._(
         kind: kind,
         rows: rows,
         row: row,
         chatId: chatId,
       );

  /// Returns a shallow copy of this [ChatListEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatListEvent copyWith({
    _iy8x36s4.ChatListEventKind? kind,
    List<_ir2wytmm.ChatListRow>? rows =
        const _isc.$UndefinedList<_ir2wytmm.ChatListRow>(),
    _ir2wytmm.ChatListRow? row = const _UndefinedChatListEvent$row(),
    Object? chatId = _Undefined,
  }) {
    return ChatListEvent(
      kind: kind ?? this.kind,
      rows: rows is _isc.UndefinedSentinel
          ? this.rows?.map((e0) => e0.copyWith()).toList()
          : rows,
      row: row is _isc.UndefinedSentinel ? this.row?.copyWith() : row,
      chatId: chatId is int? ? chatId : this.chatId,
    );
  }
}
