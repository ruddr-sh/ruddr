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
import '../chats/chat_found_kind.dart' as _ij4mzpke;
import '../chats/chat_found_mark.dart' as _it3qfp6d;

/// Something in a chat that holds the words a Find looks for (S758): one
/// of its items, as its pages have it, and the words round the first match.
abstract class ChatFoundItem
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatFoundItem._({
    required this.itemId,
    required this.kind,
    required this.at,
    this.by,
    this.bySeed,
    this.code,
    required this.text,
    required this.marks,
  });

  factory ChatFoundItem({
    required String itemId,
    required _ij4mzpke.ChatFoundKind kind,
    required DateTime at,
    String? by,
    String? bySeed,
    String? code,
    required String text,
    required List<_it3qfp6d.ChatFoundMark> marks,
  }) = _ChatFoundItemImpl;

  factory ChatFoundItem.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatFoundItem(
      itemId: jsonSerialization['itemId'] as String,
      kind: _ij4mzpke.ChatFoundKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      by: jsonSerialization['by'] as String?,
      bySeed: jsonSerialization['bySeed'] as String?,
      code: jsonSerialization['code'] as String?,
      text: jsonSerialization['text'] as String,
      marks: _iiuo4gst.Protocol().deserialize<List<_it3qfp6d.ChatFoundMark>>(
        jsonSerialization['marks'],
      ),
    );
  }

  /// The item's id and time, as the chat's pages give them ([ChatItem]): a
  /// decision's, a page's or a thread's is its card's or its line's.
  String itemId;

  _ij4mzpke.ChatFoundKind kind;

  DateTime at;

  /// mailIn, mailOut: the other agent's name, as its message's line has it,
  /// and the seed of its chat's face; null where it's no chat of Ruddr's.
  String? by;

  String? bySeed;

  /// decision: its code, as [Decision.code], `p4`; thread: its own, `t3`.
  String? code;

  /// The words round its first match as they're read, on one line, none of
  /// their Markdown's signs: at most 160 characters, cut at a word, with …
  /// where they're cut.
  String text;

  /// Each match in [text], in its order; none for what's found by its code.
  List<_it3qfp6d.ChatFoundMark> marks;

  /// Returns a shallow copy of this [ChatFoundItem]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatFoundItem copyWith({
    String? itemId,
    _ij4mzpke.ChatFoundKind? kind,
    DateTime? at,
    String? by,
    String? bySeed,
    String? code,
    String? text,
    List<_it3qfp6d.ChatFoundMark>? marks,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatFoundItem',
      'itemId': itemId,
      'kind': kind.toJson(),
      'at': at.toJson(),
      if (by != null) 'by': by,
      if (bySeed != null) 'bySeed': bySeed,
      if (code != null) 'code': code,
      'text': text,
      'marks': marks.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatFoundItem',
      'itemId': itemId,
      'kind': kind.toJson(),
      'at': at.toJson(),
      if (by != null) 'by': by,
      if (bySeed != null) 'bySeed': bySeed,
      if (code != null) 'code': code,
      'text': text,
      'marks': marks.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatFoundItemImpl extends ChatFoundItem {
  _ChatFoundItemImpl({
    required String itemId,
    required _ij4mzpke.ChatFoundKind kind,
    required DateTime at,
    String? by,
    String? bySeed,
    String? code,
    required String text,
    required List<_it3qfp6d.ChatFoundMark> marks,
  }) : super._(
         itemId: itemId,
         kind: kind,
         at: at,
         by: by,
         bySeed: bySeed,
         code: code,
         text: text,
         marks: marks,
       );

  /// Returns a shallow copy of this [ChatFoundItem]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatFoundItem copyWith({
    String? itemId,
    _ij4mzpke.ChatFoundKind? kind,
    DateTime? at,
    Object? by = _Undefined,
    Object? bySeed = _Undefined,
    Object? code = _Undefined,
    String? text,
    List<_it3qfp6d.ChatFoundMark>? marks,
  }) {
    return ChatFoundItem(
      itemId: itemId ?? this.itemId,
      kind: kind ?? this.kind,
      at: at ?? this.at,
      by: by is String? ? by : this.by,
      bySeed: bySeed is String? ? bySeed : this.bySeed,
      code: code is String? ? code : this.code,
      text: text ?? this.text,
      marks: marks ?? this.marks.map((e0) => e0.copyWith()).toList(),
    );
  }
}
