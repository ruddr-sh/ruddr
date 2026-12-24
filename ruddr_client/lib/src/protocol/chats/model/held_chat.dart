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

/// A chat an app holds as it opens `chats.watchModels` again (S643), by the
/// mark the server gave it with what it sent of the chat: the server alone
/// says whether what the app holds still stands.
abstract class HeldChat
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  HeldChat._({
    required this.chatId,
    required this.mark,
  });

  factory HeldChat({
    required int chatId,
    required String mark,
  }) = _HeldChatImpl;

  factory HeldChat.fromJson(Map<String, dynamic> jsonSerialization) {
    return HeldChat(
      chatId: jsonSerialization['chatId'] as int,
      mark: jsonSerialization['mark'] as String,
    );
  }

  int chatId;

  /// The chat's mark as its last event gave it (ChatModelEvent.mark), as
  /// it was given: only the server that made it reads it.
  String mark;

  /// Returns a shallow copy of this [HeldChat]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  HeldChat copyWith({
    int? chatId,
    String? mark,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'HeldChat',
      'chatId': chatId,
      'mark': mark,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'HeldChat',
      'chatId': chatId,
      'mark': mark,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _HeldChatImpl extends HeldChat {
  _HeldChatImpl({
    required int chatId,
    required String mark,
  }) : super._(
         chatId: chatId,
         mark: mark,
       );

  /// Returns a shallow copy of this [HeldChat]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  HeldChat copyWith({
    int? chatId,
    String? mark,
  }) {
    return HeldChat(
      chatId: chatId ?? this.chatId,
      mark: mark ?? this.mark,
    );
  }
}
