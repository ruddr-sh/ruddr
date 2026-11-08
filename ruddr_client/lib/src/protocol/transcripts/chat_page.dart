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
import '../transcripts/chat_item.dart' as _icynvqfu;

/// A page of a chat's history, newest first (SPEC §9.2).
abstract class ChatPage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatPage._({
    required this.items,
    this.before,
  });

  factory ChatPage({
    required List<_icynvqfu.ChatItem> items,
    String? before,
  }) = _ChatPageImpl;

  factory ChatPage.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatPage(
      items: _ii6av8z2.Protocol().deserialize<List<_icynvqfu.ChatItem>>(
        jsonSerialization['items'],
      ),
      before: jsonSerialization['before'] as String?,
    );
  }

  /// Oldest to newest.
  List<_icynvqfu.ChatItem> items;

  /// The cursor for the next older page; null at the chat's start.
  String? before;

  /// Returns a shallow copy of this [ChatPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatPage copyWith({
    List<_icynvqfu.ChatItem>? items,
    String? before,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatPage',
      'items': items.toJson(valueToJson: (v) => v.toJson()),
      if (before != null) 'before': before,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatPage',
      'items': items.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (before != null) 'before': before,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatPageImpl extends ChatPage {
  _ChatPageImpl({
    required List<_icynvqfu.ChatItem> items,
    String? before,
  }) : super._(
         items: items,
         before: before,
       );

  /// Returns a shallow copy of this [ChatPage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatPage copyWith({
    List<_icynvqfu.ChatItem>? items,
    Object? before = _Undefined,
  }) {
    return ChatPage(
      items: items ?? this.items.map((e0) => e0.copyWith()).toList(),
      before: before is String? ? before : this.before,
    );
  }
}
