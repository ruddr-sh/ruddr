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
import '../chats/chat_found_item.dart' as _ick5qdbd;
import '../chats/chat_found_kind.dart' as _ij4mzpke;

/// A chat where the words a Find looks for were said (S836; design page 133,
/// *Find*): once, with the newest that holds them, and how many there are.
/// It's told once, looked through whole.
abstract class ChatSaid
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatSaid._({
    required this.chatId,
    required this.newest,
    required this.at,
    required this.said,
    required this.count,
  });

  factory ChatSaid({
    required int chatId,
    required _ick5qdbd.ChatFoundItem newest,
    required DateTime at,
    required _ij4mzpke.ChatFoundKind said,
    required int count,
  }) = _ChatSaidImpl;

  factory ChatSaid.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatSaid(
      chatId: jsonSerialization['chatId'] as int,
      newest: _iiuo4gst.Protocol().deserialize<_ick5qdbd.ChatFoundItem>(
        jsonSerialization['newest'],
      ),
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      said: _ij4mzpke.ChatFoundKind.fromJson(
        (jsonSerialization['said'] as String),
      ),
      count: jsonSerialization['count'] as int,
    );
  }

  int chatId;

  /// The newest thing said there that holds them, as a Find in the chat finds
  /// it too, by the same item: what was said in a side thread is the thread's
  /// line in the chat, of kind `thread`, with that message's words.
  _ick5qdbd.ChatFoundItem newest;

  /// When it was said, and as what: yours, its agent's, or a mail in or out,
  /// a side thread's too; `attached` for an image of yours by its name.
  DateTime at;

  _ij4mzpke.ChatFoundKind said;

  /// How many things said there hold them.
  int count;

  /// Returns a shallow copy of this [ChatSaid]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatSaid copyWith({
    int? chatId,
    _ick5qdbd.ChatFoundItem? newest,
    DateTime? at,
    _ij4mzpke.ChatFoundKind? said,
    int? count,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatSaid',
      'chatId': chatId,
      'newest': newest.toJson(),
      'at': at.toJson(),
      'said': said.toJson(),
      'count': count,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatSaid',
      'chatId': chatId,
      'newest': newest.toJsonForProtocol(),
      'at': at.toJson(),
      'said': said.toJson(),
      'count': count,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ChatSaidImpl extends ChatSaid {
  _ChatSaidImpl({
    required int chatId,
    required _ick5qdbd.ChatFoundItem newest,
    required DateTime at,
    required _ij4mzpke.ChatFoundKind said,
    required int count,
  }) : super._(
         chatId: chatId,
         newest: newest,
         at: at,
         said: said,
         count: count,
       );

  /// Returns a shallow copy of this [ChatSaid]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatSaid copyWith({
    int? chatId,
    _ick5qdbd.ChatFoundItem? newest,
    DateTime? at,
    _ij4mzpke.ChatFoundKind? said,
    int? count,
  }) {
    return ChatSaid(
      chatId: chatId ?? this.chatId,
      newest: newest ?? this.newest.copyWith(),
      at: at ?? this.at,
      said: said ?? this.said,
      count: count ?? this.count,
    );
  }
}
