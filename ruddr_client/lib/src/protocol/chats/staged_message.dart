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
import '../agents/message_chip.dart' as _ilm8ku4h;
import '../chats/draft_image.dart' as _idf2zsro;

/// A message you staged in a chat (S118; chat.md, Stage a message, send
/// another, bring it back): the box's words, set aside on the chat's
/// staged list until you bring it back or discard it, its pictures and
/// its chips as the draft's were (S748).
abstract class StagedMessage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StagedMessage._({
    required this.id,
    required this.text,
    required this.at,
    this.images,
    this.chips,
    this.extra,
  });

  factory StagedMessage({
    required int id,
    required String text,
    required DateTime at,
    List<_idf2zsro.DraftImage>? images,
    List<_ilm8ku4h.MessageChip>? chips,
    String? extra,
  }) = _StagedMessageImpl;

  factory StagedMessage.fromJson(Map<String, dynamic> jsonSerialization) {
    return StagedMessage(
      id: jsonSerialization['id'] as int,
      text: jsonSerialization['text'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      images: jsonSerialization['images'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_idf2zsro.DraftImage>>(
              jsonSerialization['images'],
            ),
      chips: jsonSerialization['chips'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ilm8ku4h.MessageChip>>(
              jsonSerialization['chips'],
            ),
      extra: jsonSerialization['extra'] as String?,
    );
  }

  /// Its number in its chat: the chat's draftVersion the change that
  /// staged it took, so never another staged message's there.
  int id;

  /// Its words, as the box held them.
  String text;

  /// When the server staged it, by its own clock.
  DateTime at;

  /// Its pictures, its chips and what the app keeps beside them, as
  /// [ChatDraft]'s; null for none, as in one staged before S748.
  List<_idf2zsro.DraftImage>? images;

  List<_ilm8ku4h.MessageChip>? chips;

  String? extra;

  /// Returns a shallow copy of this [StagedMessage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StagedMessage copyWith({
    int? id,
    String? text,
    DateTime? at,
    List<_idf2zsro.DraftImage>? images =
        const _isc.$UndefinedList<_idf2zsro.DraftImage>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    String? extra,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StagedMessage',
      'id': id,
      'text': text,
      'at': at.toJson(),
      if (images != null)
        'images': images?.toJson(valueToJson: (v) => v.toJson()),
      if (chips != null) 'chips': chips?.toJson(valueToJson: (v) => v.toJson()),
      if (extra != null) 'extra': extra,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StagedMessage',
      'id': id,
      'text': text,
      'at': at.toJson(),
      if (images != null)
        'images': images?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (chips != null)
        'chips': chips?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (extra != null) 'extra': extra,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StagedMessageImpl extends StagedMessage {
  _StagedMessageImpl({
    required int id,
    required String text,
    required DateTime at,
    List<_idf2zsro.DraftImage>? images,
    List<_ilm8ku4h.MessageChip>? chips,
    String? extra,
  }) : super._(
         id: id,
         text: text,
         at: at,
         images: images,
         chips: chips,
         extra: extra,
       );

  /// Returns a shallow copy of this [StagedMessage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StagedMessage copyWith({
    int? id,
    String? text,
    DateTime? at,
    List<_idf2zsro.DraftImage>? images =
        const _isc.$UndefinedList<_idf2zsro.DraftImage>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    Object? extra = _Undefined,
  }) {
    return StagedMessage(
      id: id ?? this.id,
      text: text ?? this.text,
      at: at ?? this.at,
      images: images is _isc.UndefinedSentinel
          ? this.images?.map((e0) => e0.copyWith()).toList()
          : images,
      chips: chips is _isc.UndefinedSentinel
          ? this.chips?.map((e0) => e0.copyWith()).toList()
          : chips,
      extra: extra is String? ? extra : this.extra,
    );
  }
}
