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
import '../agents/message_chip.dart' as _ilm8ku4h;
import '../chats/draft_write.dart' as _itibyyxg;
import '../projects/note_author.dart' as _i0ljf0ms;

/// A note as the app shows and saves it (SPEC §19): its id is a UUID v4
/// the app made for it.
abstract class NoteView
    implements _is.SerializableModel, _is.ProtocolSerialization {
  NoteView._({
    required this.id,
    required this.projectId,
    required this.title,
    required this.text,
    this.images,
    this.chips,
    this.placements,
    this.updatedAt,
    this.rev,
    this.by,
    this.titleWrite,
    this.wordsWrite,
  });

  factory NoteView({
    required String id,
    required int projectId,
    required String title,
    required String text,
    List<String>? images,
    List<_ilm8ku4h.MessageChip>? chips,
    List<String>? placements,
    DateTime? updatedAt,
    int? rev,
    _i0ljf0ms.NoteAuthor? by,
    _itibyyxg.DraftWrite? titleWrite,
    _itibyyxg.DraftWrite? wordsWrite,
  }) = _NoteViewImpl;

  factory NoteView.fromJson(Map<String, dynamic> jsonSerialization) {
    return NoteView(
      id: jsonSerialization['id'] as String,
      projectId: jsonSerialization['projectId'] as int,
      title: jsonSerialization['title'] as String,
      text: jsonSerialization['text'] as String,
      images: jsonSerialization['images'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['images'],
            ),
      chips: jsonSerialization['chips'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_ilm8ku4h.MessageChip>>(
              jsonSerialization['chips'],
            ),
      placements: jsonSerialization['placements'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['placements'],
            ),
      updatedAt: jsonSerialization['updatedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['updatedAt']),
      rev: jsonSerialization['rev'] as int?,
      by: jsonSerialization['by'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_i0ljf0ms.NoteAuthor>(
              jsonSerialization['by'],
            ),
      titleWrite: jsonSerialization['titleWrite'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_itibyyxg.DraftWrite>(
              jsonSerialization['titleWrite'],
            ),
      wordsWrite: jsonSerialization['wordsWrite'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_itibyyxg.DraftWrite>(
              jsonSerialization['wordsWrite'],
            ),
    );
  }

  String id;

  int projectId;

  String title;

  String text;

  /// The ids of the images its text carries (L114), image N's the Nth,
  /// as its `[image N]` marker names it; null for none. A save sends an
  /// empty one for each new image, whose bytes go with it, in order, and
  /// gets each one's id back in its place.
  List<String>? images;

  /// The skills and files you picked in its text (S757), as they fall in
  /// it, for the message it's sent to an agent in; null for none. A save
  /// from an app built before S757 names none: the ones it had stay while
  /// its text does.
  List<_ilm8ku4h.MessageChip>? chips;

  /// Which of its pictures each of [images] is (A608), by the id the app gave
  /// it as you put it in; null for a note with none. What a save sends is
  /// ignored.
  List<String>? placements;

  /// When the server last saved it; what a save sends is ignored.
  DateTime? updatedAt;

  /// Its revision (A608), which only rises, one more with each change: what a
  /// device typed over is the last it knew. What a save sends is ignored.
  int? rev;

  /// The chat that flagged it, for a flag (S150; flags.md); null for a
  /// note you wrote. What a save sends is ignored.
  _i0ljf0ms.NoteAuthor? by;

  /// Which write of which device's its title and its words are (S832;
  /// [ChatDraft.write]); null for one that no device counted. What a save
  /// sends is ignored.
  _itibyyxg.DraftWrite? titleWrite;

  _itibyyxg.DraftWrite? wordsWrite;

  /// Returns a shallow copy of this [NoteView]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  NoteView copyWith({
    String? id,
    int? projectId,
    String? title,
    String? text,
    List<String>? images = const _is.$UndefinedList<String>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    List<String>? placements = const _is.$UndefinedList<String>(),
    DateTime? updatedAt = const _is.$UndefinedDateTime(),
    int? rev,
    _i0ljf0ms.NoteAuthor? by = const _UndefinedNoteView$by(),
    _itibyyxg.DraftWrite? titleWrite = const _UndefinedNoteView$titleWrite(),
    _itibyyxg.DraftWrite? wordsWrite = const _UndefinedNoteView$titleWrite(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'NoteView',
      'id': id,
      'projectId': projectId,
      'title': title,
      'text': text,
      if (images != null) 'images': images?.toJson(),
      if (chips != null) 'chips': chips?.toJson(valueToJson: (v) => v.toJson()),
      if (placements != null) 'placements': placements?.toJson(),
      if (updatedAt != null) 'updatedAt': updatedAt?.toJson(),
      if (rev != null) 'rev': rev,
      if (by != null) 'by': by?.toJson(),
      if (titleWrite != null) 'titleWrite': titleWrite?.toJson(),
      if (wordsWrite != null) 'wordsWrite': wordsWrite?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'NoteView',
      'id': id,
      'projectId': projectId,
      'title': title,
      'text': text,
      if (images != null) 'images': images?.toJson(),
      if (chips != null)
        'chips': chips?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (placements != null) 'placements': placements?.toJson(),
      if (updatedAt != null) 'updatedAt': updatedAt?.toJson(),
      if (rev != null) 'rev': rev,
      if (by != null) 'by': by?.toJsonForProtocol(),
      if (titleWrite != null) 'titleWrite': titleWrite?.toJsonForProtocol(),
      if (wordsWrite != null) 'wordsWrite': wordsWrite?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedNoteView$by extends _is.UndefinedSentinel
    implements _i0ljf0ms.NoteAuthor {
  const _UndefinedNoteView$by();
}

class _UndefinedNoteView$titleWrite extends _is.UndefinedSentinel
    implements _itibyyxg.DraftWrite {
  const _UndefinedNoteView$titleWrite();
}

class _NoteViewImpl extends NoteView {
  _NoteViewImpl({
    required String id,
    required int projectId,
    required String title,
    required String text,
    List<String>? images,
    List<_ilm8ku4h.MessageChip>? chips,
    List<String>? placements,
    DateTime? updatedAt,
    int? rev,
    _i0ljf0ms.NoteAuthor? by,
    _itibyyxg.DraftWrite? titleWrite,
    _itibyyxg.DraftWrite? wordsWrite,
  }) : super._(
         id: id,
         projectId: projectId,
         title: title,
         text: text,
         images: images,
         chips: chips,
         placements: placements,
         updatedAt: updatedAt,
         rev: rev,
         by: by,
         titleWrite: titleWrite,
         wordsWrite: wordsWrite,
       );

  /// Returns a shallow copy of this [NoteView]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  NoteView copyWith({
    String? id,
    int? projectId,
    String? title,
    String? text,
    List<String>? images = const _is.$UndefinedList<String>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    List<String>? placements = const _is.$UndefinedList<String>(),
    DateTime? updatedAt = const _is.$UndefinedDateTime(),
    Object? rev = _Undefined,
    _i0ljf0ms.NoteAuthor? by = const _UndefinedNoteView$by(),
    _itibyyxg.DraftWrite? titleWrite = const _UndefinedNoteView$titleWrite(),
    _itibyyxg.DraftWrite? wordsWrite = const _UndefinedNoteView$titleWrite(),
  }) {
    return NoteView(
      id: id ?? this.id,
      projectId: projectId ?? this.projectId,
      title: title ?? this.title,
      text: text ?? this.text,
      images: images is _is.UndefinedSentinel
          ? this.images?.map((e0) => e0).toList()
          : images,
      chips: chips is _is.UndefinedSentinel
          ? this.chips?.map((e0) => e0.copyWith()).toList()
          : chips,
      placements: placements is _is.UndefinedSentinel
          ? this.placements?.map((e0) => e0).toList()
          : placements,
      updatedAt: updatedAt is _is.UndefinedSentinel
          ? this.updatedAt
          : updatedAt,
      rev: rev is int? ? rev : this.rev,
      by: by is _is.UndefinedSentinel ? this.by?.copyWith() : by,
      titleWrite: titleWrite is _is.UndefinedSentinel
          ? this.titleWrite?.copyWith()
          : titleWrite,
      wordsWrite: wordsWrite is _is.UndefinedSentinel
          ? this.wordsWrite?.copyWith()
          : wordsWrite,
    );
  }
}
