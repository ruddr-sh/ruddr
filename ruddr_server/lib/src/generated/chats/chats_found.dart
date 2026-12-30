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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
import '../chats/chat_said.dart' as _i4iyeu46;

/// What a Find through every chat found since it last said (S836): the first
/// chats at once, the rest as they're found.
abstract class ChatsFound
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ChatsFound._({
    required this.chats,
    this.lookedBackTo,
    required this.done,
  });

  factory ChatsFound({
    required List<_i4iyeu46.ChatSaid> chats,
    DateTime? lookedBackTo,
    required bool done,
  }) = _ChatsFoundImpl;

  factory ChatsFound.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatsFound(
      chats: _i9eg9cwp.Protocol().deserialize<List<_i4iyeu46.ChatSaid>>(
        jsonSerialization['chats'],
      ),
      lookedBackTo: jsonSerialization['lookedBackTo'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['lookedBackTo'],
            ),
      done: _is.BoolJsonExtension.fromJson(jsonSerialization['done']),
    );
  }

  /// The chats, the latest first, each told once: one with much of it not kept
  /// yet is read after the others, and comes after them.
  List<_i4iyeu46.ChatSaid> chats;

  /// How far back it has looked, by when a chat was last written in: each chat
  /// written in since is looked through whole. Null before it can say.
  DateTime? lookedBackTo;

  /// Whether it's the last: it looked through every chat.
  bool done;

  /// Returns a shallow copy of this [ChatsFound]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatsFound copyWith({
    List<_i4iyeu46.ChatSaid>? chats,
    DateTime? lookedBackTo = const _is.$UndefinedDateTime(),
    bool? done,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatsFound',
      'chats': chats.toJson(valueToJson: (v) => v.toJson()),
      if (lookedBackTo != null) 'lookedBackTo': lookedBackTo?.toJson(),
      'done': done,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatsFound',
      'chats': chats.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (lookedBackTo != null) 'lookedBackTo': lookedBackTo?.toJson(),
      'done': done,
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _ChatsFoundImpl extends ChatsFound {
  _ChatsFoundImpl({
    required List<_i4iyeu46.ChatSaid> chats,
    DateTime? lookedBackTo,
    required bool done,
  }) : super._(
         chats: chats,
         lookedBackTo: lookedBackTo,
         done: done,
       );

  /// Returns a shallow copy of this [ChatsFound]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatsFound copyWith({
    List<_i4iyeu46.ChatSaid>? chats,
    DateTime? lookedBackTo = const _is.$UndefinedDateTime(),
    bool? done,
  }) {
    return ChatsFound(
      chats: chats ?? this.chats.map((e0) => e0.copyWith()).toList(),
      lookedBackTo: lookedBackTo is _is.UndefinedSentinel
          ? this.lookedBackTo
          : lookedBackTo,
      done: done ?? this.done,
    );
  }
}
