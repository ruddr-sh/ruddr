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

/// One of your picks of what a chat's agent runs on, where its session
/// took it (S85; picker.md, When a pick applies): its agent took the
/// commands the server typed for it, or its resume came back on it. Its
/// chat's line, "Opus · high from here", comes from it. The model by the
/// name its card showed then.
abstract class ChatPick
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatPick._({
    this.id,
    required this.chatId,
    required this.at,
    required this.model,
    required this.effort,
  });

  factory ChatPick({
    int? id,
    required int chatId,
    required DateTime at,
    required String model,
    required String effort,
  }) = _ChatPickImpl;

  factory ChatPick.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatPick(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      model: jsonSerialization['model'] as String,
      effort: jsonSerialization['effort'] as String,
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  int chatId;

  DateTime at;

  String model;

  String effort;

  /// Returns a shallow copy of this [ChatPick]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatPick copyWith({
    int? id,
    int? chatId,
    DateTime? at,
    String? model,
    String? effort,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatPick',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      'model': model,
      'effort': effort,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatPick',
      if (id != null) 'id': id,
      'chatId': chatId,
      'at': at.toJson(),
      'model': model,
      'effort': effort,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatPickImpl extends ChatPick {
  _ChatPickImpl({
    int? id,
    required int chatId,
    required DateTime at,
    required String model,
    required String effort,
  }) : super._(
         id: id,
         chatId: chatId,
         at: at,
         model: model,
         effort: effort,
       );

  /// Returns a shallow copy of this [ChatPick]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatPick copyWith({
    Object? id = _Undefined,
    int? chatId,
    DateTime? at,
    String? model,
    String? effort,
  }) {
    return ChatPick(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      at: at ?? this.at,
      model: model ?? this.model,
      effort: effort ?? this.effort,
    );
  }
}
