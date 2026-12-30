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
import '../chats/draft_write.dart' as _itibyyxg;
import '../chats/new_chat_draft.dart' as _i2jrvjvs;
import '../chats/staged_message.dart' as _ib7n3y56;

/// What you're writing in a box, as the server last stored it, from any
/// device: a chat's composer (SPEC §6, §12.2), with the messages you staged
/// beside it (S118), an issue's (S591), or any other's by its place (S748;
/// [PlaceDraft]).
abstract class ChatDraft
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatDraft._({
    required this.text,
    required this.at,
    required this.version,
    this.staged,
    this.images,
    this.chips,
    this.title,
    this.newChat,
    this.extra,
    this.write,
  });

  factory ChatDraft({
    required String text,
    required DateTime at,
    required int version,
    List<_ib7n3y56.StagedMessage>? staged,
    List<_idf2zsro.DraftImage>? images,
    List<_ilm8ku4h.MessageChip>? chips,
    String? title,
    _i2jrvjvs.NewChatDraft? newChat,
    String? extra,
    _itibyyxg.DraftWrite? write,
  }) = _ChatDraftImpl;

  factory ChatDraft.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatDraft(
      text: jsonSerialization['text'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      version: jsonSerialization['version'] as int,
      staged: jsonSerialization['staged'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ib7n3y56.StagedMessage>>(
              jsonSerialization['staged'],
            ),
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
      title: jsonSerialization['title'] as String?,
      newChat: jsonSerialization['newChat'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i2jrvjvs.NewChatDraft>(
              jsonSerialization['newChat'],
            ),
      extra: jsonSerialization['extra'] as String?,
      write: jsonSerialization['write'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_itibyyxg.DraftWrite>(
              jsonSerialization['write'],
            ),
    );
  }

  /// Its text; empty when there's none.
  String text;

  /// When you last typed or cleared what it holds, by the server's own
  /// clock (the chat's draftAt): as the server stored it, sent, staged or
  /// brought back too, but for words a device held while it couldn't reach
  /// the server, whose time is when you typed them. A staged message
  /// discarded leaves it. For a chat never written to, when the chat was
  /// created.
  DateTime at;

  /// Its number: one more each write or clear of the box, and each stage,
  /// bring back or discard, 0 for one never written to. A chat's is its
  /// draftVersion; the boxes of drafts.watch count as one, so that each
  /// one's number only rises.
  int version;

  /// The chat's staged messages at [version], the newest first (S118):
  /// the server always sends them, empty for none.
  List<_ib7n3y56.StagedMessage>? staged;

  /// The pictures you pasted into it, in their places (S748), and the
  /// skills, commands, files and names you picked in it, as a message's
  /// are. The server always sends both, empty for none.
  List<_idf2zsro.DraftImage>? images;

  List<_ilm8ku4h.MessageChip>? chips;

  /// The title you gave a thread you're starting (S748); null for none.
  String? title;

  /// What a new chat you haven't started is set to (S748); null for any
  /// other box.
  _i2jrvjvs.NewChatDraft? newChat;

  /// What the app keeps beside the words, as what the box's ◎ set, in a form
  /// of its own that the server never reads (S748); null for none.
  String? extra;

  /// Which write of which device's it is (S832); null for what no device
  /// wrote, as a send's clear, a stage or a bring back, and for one from an app
  /// that doesn't count its writes.
  _itibyyxg.DraftWrite? write;

  /// Returns a shallow copy of this [ChatDraft]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatDraft copyWith({
    String? text,
    DateTime? at,
    int? version,
    List<_ib7n3y56.StagedMessage>? staged =
        const _isc.$UndefinedList<_ib7n3y56.StagedMessage>(),
    List<_idf2zsro.DraftImage>? images =
        const _isc.$UndefinedList<_idf2zsro.DraftImage>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    String? title,
    _i2jrvjvs.NewChatDraft? newChat = const _UndefinedChatDraft$newChat(),
    String? extra,
    _itibyyxg.DraftWrite? write = const _UndefinedChatDraft$write(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatDraft',
      'text': text,
      'at': at.toJson(),
      'version': version,
      if (staged != null)
        'staged': staged?.toJson(valueToJson: (v) => v.toJson()),
      if (images != null)
        'images': images?.toJson(valueToJson: (v) => v.toJson()),
      if (chips != null) 'chips': chips?.toJson(valueToJson: (v) => v.toJson()),
      if (title != null) 'title': title,
      if (newChat != null) 'newChat': newChat?.toJson(),
      if (extra != null) 'extra': extra,
      if (write != null) 'write': write?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatDraft',
      'text': text,
      'at': at.toJson(),
      'version': version,
      if (staged != null)
        'staged': staged?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (images != null)
        'images': images?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (chips != null)
        'chips': chips?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (title != null) 'title': title,
      if (newChat != null) 'newChat': newChat?.toJsonForProtocol(),
      if (extra != null) 'extra': extra,
      if (write != null) 'write': write?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatDraft$newChat extends _isc.UndefinedSentinel
    implements _i2jrvjvs.NewChatDraft {
  const _UndefinedChatDraft$newChat();
}

class _UndefinedChatDraft$write extends _isc.UndefinedSentinel
    implements _itibyyxg.DraftWrite {
  const _UndefinedChatDraft$write();
}

class _ChatDraftImpl extends ChatDraft {
  _ChatDraftImpl({
    required String text,
    required DateTime at,
    required int version,
    List<_ib7n3y56.StagedMessage>? staged,
    List<_idf2zsro.DraftImage>? images,
    List<_ilm8ku4h.MessageChip>? chips,
    String? title,
    _i2jrvjvs.NewChatDraft? newChat,
    String? extra,
    _itibyyxg.DraftWrite? write,
  }) : super._(
         text: text,
         at: at,
         version: version,
         staged: staged,
         images: images,
         chips: chips,
         title: title,
         newChat: newChat,
         extra: extra,
         write: write,
       );

  /// Returns a shallow copy of this [ChatDraft]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatDraft copyWith({
    String? text,
    DateTime? at,
    int? version,
    List<_ib7n3y56.StagedMessage>? staged =
        const _isc.$UndefinedList<_ib7n3y56.StagedMessage>(),
    List<_idf2zsro.DraftImage>? images =
        const _isc.$UndefinedList<_idf2zsro.DraftImage>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    Object? title = _Undefined,
    _i2jrvjvs.NewChatDraft? newChat = const _UndefinedChatDraft$newChat(),
    Object? extra = _Undefined,
    _itibyyxg.DraftWrite? write = const _UndefinedChatDraft$write(),
  }) {
    return ChatDraft(
      text: text ?? this.text,
      at: at ?? this.at,
      version: version ?? this.version,
      staged: staged is _isc.UndefinedSentinel
          ? this.staged?.map((e0) => e0.copyWith()).toList()
          : staged,
      images: images is _isc.UndefinedSentinel
          ? this.images?.map((e0) => e0.copyWith()).toList()
          : images,
      chips: chips is _isc.UndefinedSentinel
          ? this.chips?.map((e0) => e0.copyWith()).toList()
          : chips,
      title: title is String? ? title : this.title,
      newChat: newChat is _isc.UndefinedSentinel
          ? this.newChat?.copyWith()
          : newChat,
      extra: extra is String? ? extra : this.extra,
      write: write is _isc.UndefinedSentinel ? this.write?.copyWith() : write,
    );
  }
}
