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
import '../chats/draft_write.dart' as _itibyyxg;

/// A note of yours on a project (SPEC §6; shell.md, Notes stay plain): a
/// title and some text. Its id is a UUID the app made, never used again:
/// a deleted note keeps its row, emptied, so a later save of it is
/// refused as gone.
abstract class Note
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Note._({
    this.id,
    required this.uuid,
    required this.projectId,
    required this.title,
    required this.text,
    this.images,
    this.chips,
    this.placements,
    required this.updatedAt,
    this.rev,
    this.titleRev,
    this.titleAt,
    this.wordsRev,
    this.wordsAt,
    this.deletedAt,
    this.byChatId,
    this.byBlock,
    this.byUnit,
    this.titleWrite,
    this.wordsWrite,
  });

  factory Note({
    int? id,
    required String uuid,
    required int projectId,
    required String title,
    required String text,
    List<String>? images,
    List<_ilm8ku4h.MessageChip>? chips,
    List<String>? placements,
    required DateTime updatedAt,
    int? rev,
    int? titleRev,
    DateTime? titleAt,
    int? wordsRev,
    DateTime? wordsAt,
    DateTime? deletedAt,
    int? byChatId,
    String? byBlock,
    String? byUnit,
    _itibyyxg.DraftWrite? titleWrite,
    _itibyyxg.DraftWrite? wordsWrite,
  }) = _NoteImpl;

  factory Note.fromJson(Map<String, dynamic> jsonSerialization) {
    return Note(
      id: jsonSerialization['id'] as int?,
      uuid: jsonSerialization['uuid'] as String,
      projectId: jsonSerialization['projectId'] as int,
      title: jsonSerialization['title'] as String,
      text: jsonSerialization['text'] as String,
      images: jsonSerialization['images'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['images'],
            ),
      chips: jsonSerialization['chips'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ilm8ku4h.MessageChip>>(
              jsonSerialization['chips'],
            ),
      placements: jsonSerialization['placements'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['placements'],
            ),
      updatedAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['updatedAt'],
      ),
      rev: jsonSerialization['rev'] as int?,
      titleRev: jsonSerialization['titleRev'] as int?,
      titleAt: jsonSerialization['titleAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['titleAt']),
      wordsRev: jsonSerialization['wordsRev'] as int?,
      wordsAt: jsonSerialization['wordsAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['wordsAt']),
      deletedAt: jsonSerialization['deletedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['deletedAt']),
      byChatId: jsonSerialization['byChatId'] as int?,
      byBlock: jsonSerialization['byBlock'] as String?,
      byUnit: jsonSerialization['byUnit'] as String?,
      titleWrite: jsonSerialization['titleWrite'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_itibyyxg.DraftWrite>(
              jsonSerialization['titleWrite'],
            ),
      wordsWrite: jsonSerialization['wordsWrite'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_itibyyxg.DraftWrite>(
              jsonSerialization['wordsWrite'],
            ),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  String uuid;

  int projectId;

  String title;

  String text;

  /// The ids of the images its text carries (L114), in the order of their
  /// `[image N]` markers, kept in `images/notes/<uuid>/`; null for none.
  List<String>? images;

  /// The skills and files you picked in its text (S757), as they fall in
  /// it; null for none.
  List<_ilm8ku4h.MessageChip>? chips;

  /// Which of its pictures each of [images] is (A608), by the id the app gave
  /// it as you put it in, so that one picture in it twice is two; null for a
  /// note that no app has changed since.
  List<String>? placements;

  /// When it was last saved, as the server's clock read it.
  DateTime updatedAt;

  /// Its revision (A608), which only rises: the milliseconds of its first
  /// save, and one more with each change. [titleRev] and [wordsRev] are what it
  /// was as each was last written, 0 for one never written, and [titleAt] and
  /// [wordsAt] when each was typed: of two devices' words the last typed
  /// stand. Null for a note no app has changed since, which reads them off
  /// [updatedAt].
  int? rev;

  int? titleRev;

  DateTime? titleAt;

  int? wordsRev;

  DateTime? wordsAt;

  /// When it was deleted; null for a note that stands.
  DateTime? deletedAt;

  /// The chat that flagged it (S150; flags.md, A flag is a note an agent
  /// left), with `ruddr state flag`; null for a note you wrote. Its flag
  /// is that chat's state item [byBlock]: taking either out takes out
  /// both.
  int? byChatId;

  /// Its flag's id in that chat's state, as `l179`; null for yours.
  String? byBlock;

  /// The unit it came from, as `L179`: the first part of [byBlock] that
  /// is a letter and digits; null for none.
  String? byUnit;

  /// Which write of which device's its title and its words are
  /// ([ChatDraft.write]). Last, as a migration adds its columns.
  _itibyyxg.DraftWrite? titleWrite;

  _itibyyxg.DraftWrite? wordsWrite;

  /// Returns a shallow copy of this [Note]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Note copyWith({
    int? id,
    String? uuid,
    int? projectId,
    String? title,
    String? text,
    List<String>? images = const _isc.$UndefinedList<String>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    List<String>? placements = const _isc.$UndefinedList<String>(),
    DateTime? updatedAt,
    int? rev,
    int? titleRev,
    DateTime? titleAt = const _isc.$UndefinedDateTime(),
    int? wordsRev,
    DateTime? wordsAt = const _isc.$UndefinedDateTime(),
    DateTime? deletedAt = const _isc.$UndefinedDateTime(),
    int? byChatId,
    String? byBlock,
    String? byUnit,
    _itibyyxg.DraftWrite? titleWrite = const _UndefinedNote$titleWrite(),
    _itibyyxg.DraftWrite? wordsWrite = const _UndefinedNote$titleWrite(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Note',
      if (id != null) 'id': id,
      'uuid': uuid,
      'projectId': projectId,
      'title': title,
      'text': text,
      if (images != null) 'images': images?.toJson(),
      if (chips != null) 'chips': chips?.toJson(valueToJson: (v) => v.toJson()),
      if (placements != null) 'placements': placements?.toJson(),
      'updatedAt': updatedAt.toJson(),
      if (rev != null) 'rev': rev,
      if (titleRev != null) 'titleRev': titleRev,
      if (titleAt != null) 'titleAt': titleAt?.toJson(),
      if (wordsRev != null) 'wordsRev': wordsRev,
      if (wordsAt != null) 'wordsAt': wordsAt?.toJson(),
      if (deletedAt != null) 'deletedAt': deletedAt?.toJson(),
      if (byChatId != null) 'byChatId': byChatId,
      if (byBlock != null) 'byBlock': byBlock,
      if (byUnit != null) 'byUnit': byUnit,
      if (titleWrite != null) 'titleWrite': titleWrite?.toJson(),
      if (wordsWrite != null) 'wordsWrite': wordsWrite?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Note',
      if (id != null) 'id': id,
      'uuid': uuid,
      'projectId': projectId,
      'title': title,
      'text': text,
      if (images != null) 'images': images?.toJson(),
      if (chips != null)
        'chips': chips?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (placements != null) 'placements': placements?.toJson(),
      'updatedAt': updatedAt.toJson(),
      if (rev != null) 'rev': rev,
      if (titleRev != null) 'titleRev': titleRev,
      if (titleAt != null) 'titleAt': titleAt?.toJson(),
      if (wordsRev != null) 'wordsRev': wordsRev,
      if (wordsAt != null) 'wordsAt': wordsAt?.toJson(),
      if (deletedAt != null) 'deletedAt': deletedAt?.toJson(),
      if (byChatId != null) 'byChatId': byChatId,
      if (byBlock != null) 'byBlock': byBlock,
      if (byUnit != null) 'byUnit': byUnit,
      if (titleWrite != null) 'titleWrite': titleWrite?.toJsonForProtocol(),
      if (wordsWrite != null) 'wordsWrite': wordsWrite?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedNote$titleWrite extends _isc.UndefinedSentinel
    implements _itibyyxg.DraftWrite {
  const _UndefinedNote$titleWrite();
}

class _NoteImpl extends Note {
  _NoteImpl({
    int? id,
    required String uuid,
    required int projectId,
    required String title,
    required String text,
    List<String>? images,
    List<_ilm8ku4h.MessageChip>? chips,
    List<String>? placements,
    required DateTime updatedAt,
    int? rev,
    int? titleRev,
    DateTime? titleAt,
    int? wordsRev,
    DateTime? wordsAt,
    DateTime? deletedAt,
    int? byChatId,
    String? byBlock,
    String? byUnit,
    _itibyyxg.DraftWrite? titleWrite,
    _itibyyxg.DraftWrite? wordsWrite,
  }) : super._(
         id: id,
         uuid: uuid,
         projectId: projectId,
         title: title,
         text: text,
         images: images,
         chips: chips,
         placements: placements,
         updatedAt: updatedAt,
         rev: rev,
         titleRev: titleRev,
         titleAt: titleAt,
         wordsRev: wordsRev,
         wordsAt: wordsAt,
         deletedAt: deletedAt,
         byChatId: byChatId,
         byBlock: byBlock,
         byUnit: byUnit,
         titleWrite: titleWrite,
         wordsWrite: wordsWrite,
       );

  /// Returns a shallow copy of this [Note]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Note copyWith({
    Object? id = _Undefined,
    String? uuid,
    int? projectId,
    String? title,
    String? text,
    List<String>? images = const _isc.$UndefinedList<String>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _isc.$UndefinedList<_ilm8ku4h.MessageChip>(),
    List<String>? placements = const _isc.$UndefinedList<String>(),
    DateTime? updatedAt,
    Object? rev = _Undefined,
    Object? titleRev = _Undefined,
    DateTime? titleAt = const _isc.$UndefinedDateTime(),
    Object? wordsRev = _Undefined,
    DateTime? wordsAt = const _isc.$UndefinedDateTime(),
    DateTime? deletedAt = const _isc.$UndefinedDateTime(),
    Object? byChatId = _Undefined,
    Object? byBlock = _Undefined,
    Object? byUnit = _Undefined,
    _itibyyxg.DraftWrite? titleWrite = const _UndefinedNote$titleWrite(),
    _itibyyxg.DraftWrite? wordsWrite = const _UndefinedNote$titleWrite(),
  }) {
    return Note(
      id: id is int? ? id : this.id,
      uuid: uuid ?? this.uuid,
      projectId: projectId ?? this.projectId,
      title: title ?? this.title,
      text: text ?? this.text,
      images: images is _isc.UndefinedSentinel
          ? this.images?.map((e0) => e0).toList()
          : images,
      chips: chips is _isc.UndefinedSentinel
          ? this.chips?.map((e0) => e0.copyWith()).toList()
          : chips,
      placements: placements is _isc.UndefinedSentinel
          ? this.placements?.map((e0) => e0).toList()
          : placements,
      updatedAt: updatedAt ?? this.updatedAt,
      rev: rev is int? ? rev : this.rev,
      titleRev: titleRev is int? ? titleRev : this.titleRev,
      titleAt: titleAt is _isc.UndefinedSentinel ? this.titleAt : titleAt,
      wordsRev: wordsRev is int? ? wordsRev : this.wordsRev,
      wordsAt: wordsAt is _isc.UndefinedSentinel ? this.wordsAt : wordsAt,
      deletedAt: deletedAt is _isc.UndefinedSentinel
          ? this.deletedAt
          : deletedAt,
      byChatId: byChatId is int? ? byChatId : this.byChatId,
      byBlock: byBlock is String? ? byBlock : this.byBlock,
      byUnit: byUnit is String? ? byUnit : this.byUnit,
      titleWrite: titleWrite is _isc.UndefinedSentinel
          ? this.titleWrite?.copyWith()
          : titleWrite,
      wordsWrite: wordsWrite is _isc.UndefinedSentinel
          ? this.wordsWrite?.copyWith()
          : wordsWrite,
    );
  }
}
