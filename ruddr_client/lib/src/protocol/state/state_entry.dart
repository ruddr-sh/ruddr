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
import '../state/state_entry_kind.dart' as _iybxcmq9;

/// An entry of a block's thread (quiet.md, Questions on a block),
/// `thread.jsonl` in its folder: your question on the block, or its
/// agent's answer, written whole, once, in the order the server took it.
abstract class StateEntry
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateEntry._({
    required this.id,
    required this.kind,
    this.question,
    required this.text,
    this.chips,
    this.images,
    required this.at,
    this.sendId,
  });

  factory StateEntry({
    required String id,
    required _iybxcmq9.StateEntryKind kind,
    String? question,
    required String text,
    List<_ilm8ku4h.MessageChip>? chips,
    List<String>? images,
    required DateTime at,
    String? sendId,
  }) = _StateEntryImpl;

  factory StateEntry.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateEntry(
      id: jsonSerialization['id'] as String,
      kind: _iybxcmq9.StateEntryKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      question: jsonSerialization['question'] as String?,
      text: jsonSerialization['text'] as String,
      chips: jsonSerialization['chips'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ilm8ku4h.MessageChip>>(
              jsonSerialization['chips'],
            ),
      images: jsonSerialization['images'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['images'],
            ),
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      sendId: jsonSerialization['sendId'] as String?,
    );
  }

  /// Its id in its block's thread, `q1`, `q2`…, questions and answers
  /// counted together, in the order they came.
  String id;

  _iybxcmq9.StateEntryKind kind;

  /// An answer's question, by its id; null for a question.
  String? question;

  /// Its Markdown, as written: a question's holds `[image 1]` where each
  /// of its [images] stood.
  String text;

  /// The skills and files you picked in your question (S757), as they
  /// fall in its [text], as a page's note's: its agent gets each in its
  /// own form as it's typed. Null for none, and for an answer.
  List<_ilm8ku4h.MessageChip>? chips;

  /// The images your question carried (S192), kept with its chat's: their
  /// ids, in order, the names `chat.image` serves them by. Its agent got
  /// each one's path after the words. Null for none, and for an answer.
  List<String>? images;

  /// When the server took it, in UTC.
  DateTime at;

  /// Your question's, sent with the app's id for it (S497): that id, so
  /// the app knows the entry its send took. A send of an id taken before
  /// writes nothing and is answered with it, as a note's is (S491). Null
  /// for any other entry.
  String? sendId;

  /// Returns a shallow copy of this [StateEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateEntry copyWith({
    String? id,
    _iybxcmq9.StateEntryKind? kind,
    String? question,
    String? text,
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    List<String>? images = const _isc.$UndefinedList<String>(),
    DateTime? at,
    String? sendId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateEntry',
      'id': id,
      'kind': kind.toJson(),
      if (question != null) 'question': question,
      'text': text,
      if (chips != null) 'chips': chips?.toJson(valueToJson: (v) => v.toJson()),
      if (images != null) 'images': images?.toJson(),
      'at': at.toJson(),
      if (sendId != null) 'sendId': sendId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateEntry',
      'id': id,
      'kind': kind.toJson(),
      if (question != null) 'question': question,
      'text': text,
      if (chips != null)
        'chips': chips?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (images != null) 'images': images?.toJson(),
      'at': at.toJson(),
      if (sendId != null) 'sendId': sendId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateEntryImpl extends StateEntry {
  _StateEntryImpl({
    required String id,
    required _iybxcmq9.StateEntryKind kind,
    String? question,
    required String text,
    List<_ilm8ku4h.MessageChip>? chips,
    List<String>? images,
    required DateTime at,
    String? sendId,
  }) : super._(
         id: id,
         kind: kind,
         question: question,
         text: text,
         chips: chips,
         images: images,
         at: at,
         sendId: sendId,
       );

  /// Returns a shallow copy of this [StateEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateEntry copyWith({
    String? id,
    _iybxcmq9.StateEntryKind? kind,
    Object? question = _Undefined,
    String? text,
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    List<String>? images = const _isc.$UndefinedList<String>(),
    DateTime? at,
    Object? sendId = _Undefined,
  }) {
    return StateEntry(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      question: question is String? ? question : this.question,
      text: text ?? this.text,
      chips: chips is _isc.UndefinedSentinel
          ? this.chips?.map((e0) => e0.copyWith()).toList()
          : chips,
      images: images is _isc.UndefinedSentinel
          ? this.images?.map((e0) => e0).toList()
          : images,
      at: at ?? this.at,
      sendId: sendId is String? ? sendId : this.sendId,
    );
  }
}
