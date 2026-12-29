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

/// What a Find in a chat found since it last said (S758; design page 129,
/// *Find in a chat*), as the server reads the chat's transcripts back:
/// the first within half a second, then at least one a second.
abstract class ChatFound
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatFound._({
    required this.items,
    this.readBackTo,
    required this.done,
    required this.more,
  });

  factory ChatFound({
    required List<_ick5qdbd.ChatFoundItem> items,
    DateTime? readBackTo,
    required bool done,
    required bool more,
  }) = _ChatFoundImpl;

  factory ChatFound.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatFound(
      items: _iiuo4gst.Protocol().deserialize<List<_ick5qdbd.ChatFoundItem>>(
        jsonSerialization['items'],
      ),
      readBackTo: jsonSerialization['readBackTo'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['readBackTo'],
            ),
      done: _isc.BoolJsonExtension.fromJson(jsonSerialization['done']),
      more: _isc.BoolJsonExtension.fromJson(jsonSerialization['more']),
    );
  }

  /// What holds the words, the newest first, each older than those of the
  /// event before, and each item of the chat's once.
  List<_ick5qdbd.ChatFoundItem> items;

  /// The time it has read back to: all the chat holds since is told. Null
  /// before it read a line with a time.
  DateTime? readBackTo;

  /// Whether it's the last: it read the whole chat, or found as many as it
  /// tells.
  bool done;

  /// The last alone: whether it stopped at as many as it tells, some of the
  /// chat not looked through.
  bool more;

  /// Returns a shallow copy of this [ChatFound]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatFound copyWith({
    List<_ick5qdbd.ChatFoundItem>? items,
    DateTime? readBackTo = const _isc.$UndefinedDateTime(),
    bool? done,
    bool? more,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatFound',
      'items': items.toJson(valueToJson: (v) => v.toJson()),
      if (readBackTo != null) 'readBackTo': readBackTo?.toJson(),
      'done': done,
      'more': more,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatFound',
      'items': items.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (readBackTo != null) 'readBackTo': readBackTo?.toJson(),
      'done': done,
      'more': more,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ChatFoundImpl extends ChatFound {
  _ChatFoundImpl({
    required List<_ick5qdbd.ChatFoundItem> items,
    DateTime? readBackTo,
    required bool done,
    required bool more,
  }) : super._(
         items: items,
         readBackTo: readBackTo,
         done: done,
         more: more,
       );

  /// Returns a shallow copy of this [ChatFound]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatFound copyWith({
    List<_ick5qdbd.ChatFoundItem>? items,
    DateTime? readBackTo = const _isc.$UndefinedDateTime(),
    bool? done,
    bool? more,
  }) {
    return ChatFound(
      items: items ?? this.items.map((e0) => e0.copyWith()).toList(),
      readBackTo: readBackTo is _isc.UndefinedSentinel
          ? this.readBackTo
          : readBackTo,
      done: done ?? this.done,
      more: more ?? this.more,
    );
  }
}
