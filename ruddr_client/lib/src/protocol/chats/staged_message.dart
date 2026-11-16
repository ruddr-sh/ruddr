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

/// A message you staged in a chat (S118; chat.md, Stage a message, send
/// another, bring it back): the box's words, set aside on the chat's
/// staged list until you bring it back or discard it. Its images stay on
/// the device that staged it, as the draft's do (A66).
abstract class StagedMessage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StagedMessage._({
    required this.id,
    required this.text,
    required this.at,
  });

  factory StagedMessage({
    required int id,
    required String text,
    required DateTime at,
  }) = _StagedMessageImpl;

  factory StagedMessage.fromJson(Map<String, dynamic> jsonSerialization) {
    return StagedMessage(
      id: jsonSerialization['id'] as int,
      text: jsonSerialization['text'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  /// Its number in its chat: the chat's draftVersion the change that
  /// staged it took, so never another staged message's there.
  int id;

  /// Its words, as the box held them.
  String text;

  /// When the server staged it, by its own clock.
  DateTime at;

  /// Returns a shallow copy of this [StagedMessage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StagedMessage copyWith({
    int? id,
    String? text,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StagedMessage',
      'id': id,
      'text': text,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StagedMessage',
      'id': id,
      'text': text,
      'at': at.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _StagedMessageImpl extends StagedMessage {
  _StagedMessageImpl({
    required int id,
    required String text,
    required DateTime at,
  }) : super._(
         id: id,
         text: text,
         at: at,
       );

  /// Returns a shallow copy of this [StagedMessage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StagedMessage copyWith({
    int? id,
    String? text,
    DateTime? at,
  }) {
    return StagedMessage(
      id: id ?? this.id,
      text: text ?? this.text,
      at: at ?? this.at,
    );
  }
}
