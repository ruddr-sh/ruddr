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
import 'dart:async' as _ida;
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
import '../agents/message_chip.dart' as _ilm8ku4h;
import '../chats/draft_write.dart' as _itibyyxg;

/// A note of yours on a project (SPEC §6; shell.md, Notes stay plain): a
/// title and some text. Its id is a UUID the app made, never used again:
/// a deleted note keeps its row, emptied, so a later save of it is
/// refused as gone.
abstract class Note implements _is.TableRow<int?>, _is.ProtocolSerialization {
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
      updatedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['updatedAt'],
      ),
      rev: jsonSerialization['rev'] as int?,
      titleRev: jsonSerialization['titleRev'] as int?,
      titleAt: jsonSerialization['titleAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['titleAt']),
      wordsRev: jsonSerialization['wordsRev'] as int?,
      wordsAt: jsonSerialization['wordsAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['wordsAt']),
      deletedAt: jsonSerialization['deletedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['deletedAt']),
      byChatId: jsonSerialization['byChatId'] as int?,
      byBlock: jsonSerialization['byBlock'] as String?,
      byUnit: jsonSerialization['byUnit'] as String?,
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

  static final t = NoteTable();

  static const db = NoteRepository._();

  @override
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

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Note]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Note copyWith({
    int? id,
    String? uuid,
    int? projectId,
    String? title,
    String? text,
    List<String>? images = const _is.$UndefinedList<String>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    List<String>? placements = const _is.$UndefinedList<String>(),
    DateTime? updatedAt,
    int? rev,
    int? titleRev,
    DateTime? titleAt = const _is.$UndefinedDateTime(),
    int? wordsRev,
    DateTime? wordsAt = const _is.$UndefinedDateTime(),
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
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

  static NoteInclude include() {
    return NoteInclude._();
  }

  static NoteIncludeList includeList({
    _is.WhereExpressionBuilder<NoteTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<NoteTable>? orderBy,
    _is.OrderByListBuilder<NoteTable>? orderByList,
    NoteInclude? include,
  }) {
    return NoteIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Note.t),
      orderByList: orderByList?.call(Note.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedNote$titleWrite extends _is.UndefinedSentinel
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
  @_is.useResult
  @override
  Note copyWith({
    Object? id = _Undefined,
    String? uuid,
    int? projectId,
    String? title,
    String? text,
    List<String>? images = const _is.$UndefinedList<String>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    List<String>? placements = const _is.$UndefinedList<String>(),
    DateTime? updatedAt,
    Object? rev = _Undefined,
    Object? titleRev = _Undefined,
    DateTime? titleAt = const _is.$UndefinedDateTime(),
    Object? wordsRev = _Undefined,
    DateTime? wordsAt = const _is.$UndefinedDateTime(),
    DateTime? deletedAt = const _is.$UndefinedDateTime(),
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
      images: images is _is.UndefinedSentinel
          ? this.images?.map((e0) => e0).toList()
          : images,
      chips: chips is _is.UndefinedSentinel
          ? this.chips?.map((e0) => e0.copyWith()).toList()
          : chips,
      placements: placements is _is.UndefinedSentinel
          ? this.placements?.map((e0) => e0).toList()
          : placements,
      updatedAt: updatedAt ?? this.updatedAt,
      rev: rev is int? ? rev : this.rev,
      titleRev: titleRev is int? ? titleRev : this.titleRev,
      titleAt: titleAt is _is.UndefinedSentinel ? this.titleAt : titleAt,
      wordsRev: wordsRev is int? ? wordsRev : this.wordsRev,
      wordsAt: wordsAt is _is.UndefinedSentinel ? this.wordsAt : wordsAt,
      deletedAt: deletedAt is _is.UndefinedSentinel
          ? this.deletedAt
          : deletedAt,
      byChatId: byChatId is int? ? byChatId : this.byChatId,
      byBlock: byBlock is String? ? byBlock : this.byBlock,
      byUnit: byUnit is String? ? byUnit : this.byUnit,
      titleWrite: titleWrite is _is.UndefinedSentinel
          ? this.titleWrite?.copyWith()
          : titleWrite,
      wordsWrite: wordsWrite is _is.UndefinedSentinel
          ? this.wordsWrite?.copyWith()
          : wordsWrite,
    );
  }
}

class NoteUpdateTable extends _is.UpdateTable<NoteTable> {
  NoteUpdateTable(super.table);

  _is.ColumnValue<String, String> uuid(String value) => _is.ColumnValue(
    table.uuid,
    value,
  );

  _is.ColumnValue<int, int> projectId(int value) => _is.ColumnValue(
    table.projectId,
    value,
  );

  _is.ColumnValue<String, String> title(String value) => _is.ColumnValue(
    table.title,
    value,
  );

  _is.ColumnValue<String, String> text(String value) => _is.ColumnValue(
    table.text,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> images(List<String>? value) =>
      _is.ColumnValue(
        table.images,
        value,
      );

  _is.ColumnValue<List<_ilm8ku4h.MessageChip>, List<_ilm8ku4h.MessageChip>>
  chips(List<_ilm8ku4h.MessageChip>? value) => _is.ColumnValue(
    table.chips,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> placements(List<String>? value) =>
      _is.ColumnValue(
        table.placements,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> updatedAt(DateTime value) =>
      _is.ColumnValue(
        table.updatedAt,
        value,
      );

  _is.ColumnValue<int, int> rev(int? value) => _is.ColumnValue(
    table.rev,
    value,
  );

  _is.ColumnValue<int, int> titleRev(int? value) => _is.ColumnValue(
    table.titleRev,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> titleAt(DateTime? value) =>
      _is.ColumnValue(
        table.titleAt,
        value,
      );

  _is.ColumnValue<int, int> wordsRev(int? value) => _is.ColumnValue(
    table.wordsRev,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> wordsAt(DateTime? value) =>
      _is.ColumnValue(
        table.wordsAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> deletedAt(DateTime? value) =>
      _is.ColumnValue(
        table.deletedAt,
        value,
      );

  _is.ColumnValue<int, int> byChatId(int? value) => _is.ColumnValue(
    table.byChatId,
    value,
  );

  _is.ColumnValue<String, String> byBlock(String? value) => _is.ColumnValue(
    table.byBlock,
    value,
  );

  _is.ColumnValue<String, String> byUnit(String? value) => _is.ColumnValue(
    table.byUnit,
    value,
  );

  _is.ColumnValue<_itibyyxg.DraftWrite, _itibyyxg.DraftWrite> titleWrite(
    _itibyyxg.DraftWrite? value,
  ) => _is.ColumnValue(
    table.titleWrite,
    value,
  );

  _is.ColumnValue<_itibyyxg.DraftWrite, _itibyyxg.DraftWrite> wordsWrite(
    _itibyyxg.DraftWrite? value,
  ) => _is.ColumnValue(
    table.wordsWrite,
    value,
  );
}

class NoteTable extends _is.Table<int?> {
  NoteTable({super.tableRelation}) : super(tableName: 'note') {
    updateTable = NoteUpdateTable(this);
    uuid = _is.ColumnString(
      'uuid',
      this,
    );
    projectId = _is.ColumnInt(
      'projectId',
      this,
    );
    title = _is.ColumnString(
      'title',
      this,
    );
    text = _is.ColumnString(
      'text',
      this,
    );
    images = _is.ColumnSerializable<List<String>>(
      'images',
      this,
    );
    chips = _is.ColumnSerializable<List<_ilm8ku4h.MessageChip>>(
      'chips',
      this,
    );
    placements = _is.ColumnSerializable<List<String>>(
      'placements',
      this,
    );
    updatedAt = _is.ColumnDateTime(
      'updatedAt',
      this,
    );
    rev = _is.ColumnInt(
      'rev',
      this,
    );
    titleRev = _is.ColumnInt(
      'titleRev',
      this,
    );
    titleAt = _is.ColumnDateTime(
      'titleAt',
      this,
    );
    wordsRev = _is.ColumnInt(
      'wordsRev',
      this,
    );
    wordsAt = _is.ColumnDateTime(
      'wordsAt',
      this,
    );
    deletedAt = _is.ColumnDateTime(
      'deletedAt',
      this,
    );
    byChatId = _is.ColumnInt(
      'byChatId',
      this,
    );
    byBlock = _is.ColumnString(
      'byBlock',
      this,
    );
    byUnit = _is.ColumnString(
      'byUnit',
      this,
    );
    titleWrite = _is.ColumnSerializable<_itibyyxg.DraftWrite>(
      'titleWrite',
      this,
    );
    wordsWrite = _is.ColumnSerializable<_itibyyxg.DraftWrite>(
      'wordsWrite',
      this,
    );
  }

  late final NoteUpdateTable updateTable;

  late final _is.ColumnString uuid;

  late final _is.ColumnInt projectId;

  late final _is.ColumnString title;

  late final _is.ColumnString text;

  /// The ids of the images its text carries (L114), in the order of their
  /// `[image N]` markers, kept in `images/notes/<uuid>/`; null for none.
  late final _is.ColumnSerializable<List<String>> images;

  /// The skills and files you picked in its text (S757), as they fall in
  /// it; null for none.
  late final _is.ColumnSerializable<List<_ilm8ku4h.MessageChip>> chips;

  /// Which of its pictures each of [images] is (A608), by the id the app gave
  /// it as you put it in, so that one picture in it twice is two; null for a
  /// note that no app has changed since.
  late final _is.ColumnSerializable<List<String>> placements;

  /// When it was last saved, as the server's clock read it.
  late final _is.ColumnDateTime updatedAt;

  /// Its revision (A608), which only rises: the milliseconds of its first
  /// save, and one more with each change. [titleRev] and [wordsRev] are what it
  /// was as each was last written, 0 for one never written, and [titleAt] and
  /// [wordsAt] when each was typed: of two devices' words the last typed
  /// stand. Null for a note no app has changed since, which reads them off
  /// [updatedAt].
  late final _is.ColumnInt rev;

  late final _is.ColumnInt titleRev;

  late final _is.ColumnDateTime titleAt;

  late final _is.ColumnInt wordsRev;

  late final _is.ColumnDateTime wordsAt;

  /// When it was deleted; null for a note that stands.
  late final _is.ColumnDateTime deletedAt;

  /// The chat that flagged it (S150; flags.md, A flag is a note an agent
  /// left), with `ruddr state flag`; null for a note you wrote. Its flag
  /// is that chat's state item [byBlock]: taking either out takes out
  /// both.
  late final _is.ColumnInt byChatId;

  /// Its flag's id in that chat's state, as `l179`; null for yours.
  late final _is.ColumnString byBlock;

  /// The unit it came from, as `L179`: the first part of [byBlock] that
  /// is a letter and digits; null for none.
  late final _is.ColumnString byUnit;

  /// Which write of which device's its title and its words are
  /// ([ChatDraft.write]). Last, as a migration adds its columns.
  late final _is.ColumnSerializable<_itibyyxg.DraftWrite> titleWrite;

  late final _is.ColumnSerializable<_itibyyxg.DraftWrite> wordsWrite;

  @override
  List<_is.Column> get columns => [
    id,
    uuid,
    projectId,
    title,
    text,
    images,
    chips,
    placements,
    updatedAt,
    rev,
    titleRev,
    titleAt,
    wordsRev,
    wordsAt,
    deletedAt,
    byChatId,
    byBlock,
    byUnit,
    titleWrite,
    wordsWrite,
  ];
}

class NoteInclude extends _is.IncludeObject {
  NoteInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => Note.t;
}

class NoteIncludeList extends _is.IncludeList {
  NoteIncludeList._({
    _is.WhereExpressionBuilder<NoteTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Note.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Note.t;
}

class NoteRepository {
  const NoteRepository._();

  /// Returns a list of [Note]s matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// ```dart
  /// var persons = await Persons.db.find(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// );
  /// ```
  Future<List<Note>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<NoteTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<NoteTable>? orderBy,
    _is.OrderByListBuilder<NoteTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Note>(
      where: where?.call(Note.t),
      orderBy: orderBy?.call(Note.t),
      orderByList: orderByList?.call(Note.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [Note]s matching the given query parameters every time the
  /// source tables are modified.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order of the items use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// The maximum number of items can be set by [limit]. If no limit is set,
  /// all items matching the query will be returned.
  ///
  /// [offset] defines how many items to skip, after which [limit] (or all)
  /// items are read from the database.
  ///
  /// Use [throttle] to specify the minimum interval between queries. It can
  /// also be set to `null`, in which case the stream will only be throttled
  /// when its subscription is paused.
  ///
  /// Source tables are collected from the queried table, [where], [orderBy],
  /// [orderByList], and the [include] graph. [alsoTriggerOnTables] is added
  /// to that set. Pass [Table] instances such as `Note.t`.
  ///
  /// Raw [Expression] SQL is not inspected. Tables referenced only in raw
  /// SQL must be passed via [alsoTriggerOnTables].
  ///
  /// The stream always reads committed state and never joins an ambient
  /// [Transaction]. Emissions for a write fire after that write commits.
  ///
  /// Currently only supported on SQLite. Calling this method on PostgreSQL
  /// throws an [UnsupportedError].
  ///
  /// ```dart
  /// var subscription = Persons.db.watch(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.firstName,
  ///   limit: 100,
  /// ).listen((persons) {
  ///   // Handle the latest matching rows.
  /// });
  /// ```
  _ida.Stream<List<Note>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<NoteTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<NoteTable>? orderBy,
    _is.OrderByListBuilder<NoteTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<Note>(
      where: where?.call(Note.t),
      orderBy: orderBy?.call(Note.t),
      orderByList: orderByList?.call(Note.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [Note] matching the given query parameters.
  ///
  /// Use [where] to specify which items to include in the return value.
  /// If none is specified, all items will be returned.
  ///
  /// To specify the order use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// [offset] defines how many items to skip, after which the next one will be picked.
  ///
  /// ```dart
  /// var youngestPerson = await Persons.db.findFirstRow(
  ///   session,
  ///   where: (t) => t.lastName.equals('Jones'),
  ///   orderBy: (t) => t.age,
  /// );
  /// ```
  Future<Note?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<NoteTable>? where,
    int? offset,
    _is.OrderByBuilder<NoteTable>? orderBy,
    _is.OrderByListBuilder<NoteTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Note>(
      where: where?.call(Note.t),
      orderBy: orderBy?.call(Note.t),
      orderByList: orderByList?.call(Note.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Note] by its [id] or null if no such row exists.
  Future<Note?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Note>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Note]s in the list and returns the inserted rows.
  ///
  /// The returned [Note]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// insert, none of the rows will be inserted.
  ///
  /// If [ignoreConflicts] is set to `true`, rows that conflict with existing
  /// rows are silently skipped, and only the successfully inserted rows are
  /// returned.
  ///
  /// If [noReturn] is set to `true`, the inserted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Note>> insert(
    _is.DatabaseSession session,
    List<Note> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Note>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Note] and returns the inserted row.
  ///
  /// The returned [Note] will have its `id` field set.
  Future<Note> insertRow(
    _is.DatabaseSession session,
    Note row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Note>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Note]s in the list and returns the resulting rows.
  ///
  /// If a row conflicts on the given [conflictColumns], the existing row is
  /// updated with the new values. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies to rows matching the
  /// given expression. Conflicting rows that don't match are skipped and not
  /// returned, so the resulting list may be shorter than [rows].
  ///
  /// The returned [Note]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Note>> upsert(
    _is.DatabaseSession session,
    List<Note> rows, {
    required _is.ColumnSelections<NoteTable> conflictColumns,
    _is.ColumnSelections<NoteTable>? updateColumns,
    _is.WhereExpressionBuilder<NoteTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Note>(
      rows,
      conflictColumns: conflictColumns(Note.t),
      updateColumns: updateColumns?.call(Note.t),
      updateWhere: updateWhere?.call(Note.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Note] and returns the resulting row.
  ///
  /// If the row conflicts on the given [conflictColumns], the existing row is
  /// updated. Otherwise, a new row is inserted.
  ///
  /// If [updateColumns] is provided, only those columns will be updated on
  /// conflict. If null, all non-conflict, non-id columns are updated.
  ///
  /// If [updateWhere] is provided, the update only applies when the existing
  /// row matches the expression. Returns `null` if no row was affected — for
  /// example when [updateWhere] does not match the conflicting row.
  ///
  /// The returned [Note] will have its `id` field set.
  Future<Note?> upsertRow(
    _is.DatabaseSession session,
    Note row, {
    required _is.ColumnSelections<NoteTable> conflictColumns,
    _is.ColumnSelections<NoteTable>? updateColumns,
    _is.WhereExpressionBuilder<NoteTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Note>(
      row,
      conflictColumns: conflictColumns(Note.t),
      updateColumns: updateColumns?.call(Note.t),
      updateWhere: updateWhere?.call(Note.t),
      transaction: transaction,
    );
  }

  /// Updates all [Note]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Note>> update(
    _is.DatabaseSession session,
    List<Note> rows, {
    _is.ColumnSelections<NoteTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Note>(
      rows,
      columns: columns?.call(Note.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Note]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Note> updateRow(
    _is.DatabaseSession session,
    Note row, {
    _is.ColumnSelections<NoteTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Note>(
      row,
      columns: columns?.call(Note.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Note] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Note?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<NoteUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Note>(
      id,
      columnValues: columnValues(Note.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Note]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Note>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<NoteUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<NoteTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<NoteTable>? orderBy,
    _is.OrderByListBuilder<NoteTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Note>(
      columnValues: columnValues(Note.t.updateTable),
      where: where(Note.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Note.t),
      orderByList: orderByList?.call(Note.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Note]s in the list and returns the deleted rows.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// This is an atomic operation, meaning that if one of the rows fail to
  /// be deleted, none of the rows will be deleted.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Note>> delete(
    _is.DatabaseSession session,
    List<Note> rows, {
    _is.OrderByBuilder<NoteTable>? orderBy,
    _is.OrderByListBuilder<NoteTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Note>(
      rows,
      orderBy: orderBy?.call(Note.t),
      orderByList: orderByList?.call(Note.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Note].
  Future<Note> deleteRow(
    _is.DatabaseSession session,
    Note row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Note>(
      row,
      transaction: transaction,
    );
  }

  /// Deletes all rows matching the [where] expression.
  ///
  /// To specify the order of the returned rows use [orderBy] or [orderByList]
  /// when sorting by multiple columns.
  ///
  /// If [noReturn] is set to `true`, the deleted rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Note>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<NoteTable> where,
    _is.OrderByBuilder<NoteTable>? orderBy,
    _is.OrderByListBuilder<NoteTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Note>(
      where: where(Note.t),
      orderBy: orderBy?.call(Note.t),
      orderByList: orderByList?.call(Note.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<NoteTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Note>(
      where: where?.call(Note.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Note] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<NoteTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Note>(
      where: where(Note.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
