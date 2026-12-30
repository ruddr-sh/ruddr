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
import '../chats/draft_image.dart' as _idf2zsro;
import '../chats/draft_place_kind.dart' as _i3u17hti;
import '../chats/draft_write.dart' as _itibyyxg;
import '../chats/new_chat_draft.dart' as _i2jrvjvs;

/// What you're writing in a box that has no row of its own to keep it in
/// (S748; chat.md, Your draft follows you), as a chat's and an issue's
/// have ([Chat.draft], [IssueYours.draft]): a note on a decision or a
/// page, a reply, a new thread, a new chat not started yet. One row a
/// place ([DraftPlace]), which stays, empty, once it holds nothing: the
/// rows' highest number is the last given ([ChatDraft.version]), and it
/// never falls.
abstract class BoxDraft
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  BoxDraft._({
    this.id,
    required this.kind,
    required this.placeId,
    required this.key,
    this.chatId,
    required this.text,
    this.title,
    this.images,
    this.chips,
    this.newChat,
    this.extra,
    required this.at,
    required this.version,
    this.sentAs,
    this.leaving,
    this.write,
  });

  factory BoxDraft({
    int? id,
    required _i3u17hti.DraftPlaceKind kind,
    required int placeId,
    required String key,
    int? chatId,
    required String text,
    String? title,
    List<_idf2zsro.DraftImage>? images,
    List<_ilm8ku4h.MessageChip>? chips,
    _i2jrvjvs.NewChatDraft? newChat,
    String? extra,
    required DateTime at,
    required int version,
    List<String>? sentAs,
    String? leaving,
    _itibyyxg.DraftWrite? write,
  }) = _BoxDraftImpl;

  factory BoxDraft.fromJson(Map<String, dynamic> jsonSerialization) {
    return BoxDraft(
      id: jsonSerialization['id'] as int?,
      kind: _i3u17hti.DraftPlaceKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      placeId: jsonSerialization['placeId'] as int,
      key: jsonSerialization['key'] as String,
      chatId: jsonSerialization['chatId'] as int?,
      text: jsonSerialization['text'] as String,
      title: jsonSerialization['title'] as String?,
      images: jsonSerialization['images'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_idf2zsro.DraftImage>>(
              jsonSerialization['images'],
            ),
      chips: jsonSerialization['chips'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_ilm8ku4h.MessageChip>>(
              jsonSerialization['chips'],
            ),
      newChat: jsonSerialization['newChat'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_i2jrvjvs.NewChatDraft>(
              jsonSerialization['newChat'],
            ),
      extra: jsonSerialization['extra'] as String?,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      version: jsonSerialization['version'] as int,
      sentAs: jsonSerialization['sentAs'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['sentAs'],
            ),
      leaving: jsonSerialization['leaving'] as String?,
      write: jsonSerialization['write'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_itibyyxg.DraftWrite>(
              jsonSerialization['write'],
            ),
    );
  }

  static final t = BoxDraftTable();

  static const db = BoxDraftRepository._();

  @override
  int? id;

  /// Its place ([DraftPlace.kind], [DraftPlace.id], [DraftPlace.key]).
  _i3u17hti.DraftPlaceKind kind;

  int placeId;

  String key;

  /// The chat it's emptied with once that's deleted (S101): a thread's, or
  /// the chat it stands on; null for any other.
  int? chatId;

  /// Its draft, as [ChatDraft] has it.
  String text;

  String? title;

  List<_idf2zsro.DraftImage>? images;

  List<_ilm8ku4h.MessageChip>? chips;

  _i2jrvjvs.NewChatDraft? newChat;

  String? extra;

  DateTime at;

  int version;

  /// The messages that emptied it last, the newest at the end, so that one
  /// sent again, its answer lost, takes nothing you wrote since: each by the
  /// app's id for it, and a new chat's first by a hash of its words.
  List<String>? sentAs;

  /// The message its words are going in, as JSON, from just before that's
  /// kept until the box is emptied (S802; BoxSend): the app's id for it, and
  /// the thread's file it's kept in, or the project's note and when it was
  /// saved. Null while none is on its way.
  String? leaving;

  /// Which write of which device's its draft is ([ChatDraft.write]). Last, as
  /// a migration adds its column.
  _itibyyxg.DraftWrite? write;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [BoxDraft]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  BoxDraft copyWith({
    int? id,
    _i3u17hti.DraftPlaceKind? kind,
    int? placeId,
    String? key,
    int? chatId,
    String? text,
    String? title,
    List<_idf2zsro.DraftImage>? images =
        const _is.$UndefinedList<_idf2zsro.DraftImage>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    _i2jrvjvs.NewChatDraft? newChat = const _UndefinedBoxDraft$newChat(),
    String? extra,
    DateTime? at,
    int? version,
    List<String>? sentAs = const _is.$UndefinedList<String>(),
    String? leaving,
    _itibyyxg.DraftWrite? write = const _UndefinedBoxDraft$write(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'BoxDraft',
      if (id != null) 'id': id,
      'kind': kind.toJson(),
      'placeId': placeId,
      'key': key,
      if (chatId != null) 'chatId': chatId,
      'text': text,
      if (title != null) 'title': title,
      if (images != null)
        'images': images?.toJson(valueToJson: (v) => v.toJson()),
      if (chips != null) 'chips': chips?.toJson(valueToJson: (v) => v.toJson()),
      if (newChat != null) 'newChat': newChat?.toJson(),
      if (extra != null) 'extra': extra,
      'at': at.toJson(),
      'version': version,
      if (sentAs != null) 'sentAs': sentAs?.toJson(),
      if (leaving != null) 'leaving': leaving,
      if (write != null) 'write': write?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static BoxDraftInclude include() {
    return BoxDraftInclude._();
  }

  static BoxDraftIncludeList includeList({
    _is.WhereExpressionBuilder<BoxDraftTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<BoxDraftTable>? orderBy,
    _is.OrderByListBuilder<BoxDraftTable>? orderByList,
    BoxDraftInclude? include,
  }) {
    return BoxDraftIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(BoxDraft.t),
      orderByList: orderByList?.call(BoxDraft.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedBoxDraft$newChat extends _is.UndefinedSentinel
    implements _i2jrvjvs.NewChatDraft {
  const _UndefinedBoxDraft$newChat();
}

class _UndefinedBoxDraft$write extends _is.UndefinedSentinel
    implements _itibyyxg.DraftWrite {
  const _UndefinedBoxDraft$write();
}

class _BoxDraftImpl extends BoxDraft {
  _BoxDraftImpl({
    int? id,
    required _i3u17hti.DraftPlaceKind kind,
    required int placeId,
    required String key,
    int? chatId,
    required String text,
    String? title,
    List<_idf2zsro.DraftImage>? images,
    List<_ilm8ku4h.MessageChip>? chips,
    _i2jrvjvs.NewChatDraft? newChat,
    String? extra,
    required DateTime at,
    required int version,
    List<String>? sentAs,
    String? leaving,
    _itibyyxg.DraftWrite? write,
  }) : super._(
         id: id,
         kind: kind,
         placeId: placeId,
         key: key,
         chatId: chatId,
         text: text,
         title: title,
         images: images,
         chips: chips,
         newChat: newChat,
         extra: extra,
         at: at,
         version: version,
         sentAs: sentAs,
         leaving: leaving,
         write: write,
       );

  /// Returns a shallow copy of this [BoxDraft]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  BoxDraft copyWith({
    Object? id = _Undefined,
    _i3u17hti.DraftPlaceKind? kind,
    int? placeId,
    String? key,
    Object? chatId = _Undefined,
    String? text,
    Object? title = _Undefined,
    List<_idf2zsro.DraftImage>? images =
        const _is.$UndefinedList<_idf2zsro.DraftImage>(),
    List<_ilm8ku4h.MessageChip>? chips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    _i2jrvjvs.NewChatDraft? newChat = const _UndefinedBoxDraft$newChat(),
    Object? extra = _Undefined,
    DateTime? at,
    int? version,
    List<String>? sentAs = const _is.$UndefinedList<String>(),
    Object? leaving = _Undefined,
    _itibyyxg.DraftWrite? write = const _UndefinedBoxDraft$write(),
  }) {
    return BoxDraft(
      id: id is int? ? id : this.id,
      kind: kind ?? this.kind,
      placeId: placeId ?? this.placeId,
      key: key ?? this.key,
      chatId: chatId is int? ? chatId : this.chatId,
      text: text ?? this.text,
      title: title is String? ? title : this.title,
      images: images is _is.UndefinedSentinel
          ? this.images?.map((e0) => e0.copyWith()).toList()
          : images,
      chips: chips is _is.UndefinedSentinel
          ? this.chips?.map((e0) => e0.copyWith()).toList()
          : chips,
      newChat: newChat is _is.UndefinedSentinel
          ? this.newChat?.copyWith()
          : newChat,
      extra: extra is String? ? extra : this.extra,
      at: at ?? this.at,
      version: version ?? this.version,
      sentAs: sentAs is _is.UndefinedSentinel
          ? this.sentAs?.map((e0) => e0).toList()
          : sentAs,
      leaving: leaving is String? ? leaving : this.leaving,
      write: write is _is.UndefinedSentinel ? this.write?.copyWith() : write,
    );
  }
}

class BoxDraftUpdateTable extends _is.UpdateTable<BoxDraftTable> {
  BoxDraftUpdateTable(super.table);

  _is.ColumnValue<_i3u17hti.DraftPlaceKind, _i3u17hti.DraftPlaceKind> kind(
    _i3u17hti.DraftPlaceKind value,
  ) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<int, int> placeId(int value) => _is.ColumnValue(
    table.placeId,
    value,
  );

  _is.ColumnValue<String, String> key(String value) => _is.ColumnValue(
    table.key,
    value,
  );

  _is.ColumnValue<int, int> chatId(int? value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<String, String> text(String value) => _is.ColumnValue(
    table.text,
    value,
  );

  _is.ColumnValue<String, String> title(String? value) => _is.ColumnValue(
    table.title,
    value,
  );

  _is.ColumnValue<List<_idf2zsro.DraftImage>, List<_idf2zsro.DraftImage>>
  images(List<_idf2zsro.DraftImage>? value) => _is.ColumnValue(
    table.images,
    value,
  );

  _is.ColumnValue<List<_ilm8ku4h.MessageChip>, List<_ilm8ku4h.MessageChip>>
  chips(List<_ilm8ku4h.MessageChip>? value) => _is.ColumnValue(
    table.chips,
    value,
  );

  _is.ColumnValue<_i2jrvjvs.NewChatDraft, _i2jrvjvs.NewChatDraft> newChat(
    _i2jrvjvs.NewChatDraft? value,
  ) => _is.ColumnValue(
    table.newChat,
    value,
  );

  _is.ColumnValue<String, String> extra(String? value) => _is.ColumnValue(
    table.extra,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );

  _is.ColumnValue<int, int> version(int value) => _is.ColumnValue(
    table.version,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> sentAs(List<String>? value) =>
      _is.ColumnValue(
        table.sentAs,
        value,
      );

  _is.ColumnValue<String, String> leaving(String? value) => _is.ColumnValue(
    table.leaving,
    value,
  );

  _is.ColumnValue<_itibyyxg.DraftWrite, _itibyyxg.DraftWrite> write(
    _itibyyxg.DraftWrite? value,
  ) => _is.ColumnValue(
    table.write,
    value,
  );
}

class BoxDraftTable extends _is.Table<int?> {
  BoxDraftTable({super.tableRelation}) : super(tableName: 'box_draft') {
    updateTable = BoxDraftUpdateTable(this);
    kind = _is.ColumnEnum(
      'kind',
      this,
      _is.EnumSerialization.byName,
    );
    placeId = _is.ColumnInt(
      'placeId',
      this,
    );
    key = _is.ColumnString(
      'key',
      this,
    );
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    text = _is.ColumnString(
      'text',
      this,
    );
    title = _is.ColumnString(
      'title',
      this,
    );
    images = _is.ColumnSerializable<List<_idf2zsro.DraftImage>>(
      'images',
      this,
    );
    chips = _is.ColumnSerializable<List<_ilm8ku4h.MessageChip>>(
      'chips',
      this,
    );
    newChat = _is.ColumnSerializable<_i2jrvjvs.NewChatDraft>(
      'newChat',
      this,
    );
    extra = _is.ColumnString(
      'extra',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
    version = _is.ColumnInt(
      'version',
      this,
    );
    sentAs = _is.ColumnSerializable<List<String>>(
      'sentAs',
      this,
    );
    leaving = _is.ColumnString(
      'leaving',
      this,
    );
    write = _is.ColumnSerializable<_itibyyxg.DraftWrite>(
      'write',
      this,
    );
  }

  late final BoxDraftUpdateTable updateTable;

  /// Its place ([DraftPlace.kind], [DraftPlace.id], [DraftPlace.key]).
  late final _is.ColumnEnum<_i3u17hti.DraftPlaceKind> kind;

  late final _is.ColumnInt placeId;

  late final _is.ColumnString key;

  /// The chat it's emptied with once that's deleted (S101): a thread's, or
  /// the chat it stands on; null for any other.
  late final _is.ColumnInt chatId;

  /// Its draft, as [ChatDraft] has it.
  late final _is.ColumnString text;

  late final _is.ColumnString title;

  late final _is.ColumnSerializable<List<_idf2zsro.DraftImage>> images;

  late final _is.ColumnSerializable<List<_ilm8ku4h.MessageChip>> chips;

  late final _is.ColumnSerializable<_i2jrvjvs.NewChatDraft> newChat;

  late final _is.ColumnString extra;

  late final _is.ColumnDateTime at;

  late final _is.ColumnInt version;

  /// The messages that emptied it last, the newest at the end, so that one
  /// sent again, its answer lost, takes nothing you wrote since: each by the
  /// app's id for it, and a new chat's first by a hash of its words.
  late final _is.ColumnSerializable<List<String>> sentAs;

  /// The message its words are going in, as JSON, from just before that's
  /// kept until the box is emptied (S802; BoxSend): the app's id for it, and
  /// the thread's file it's kept in, or the project's note and when it was
  /// saved. Null while none is on its way.
  late final _is.ColumnString leaving;

  /// Which write of which device's its draft is ([ChatDraft.write]). Last, as
  /// a migration adds its column.
  late final _is.ColumnSerializable<_itibyyxg.DraftWrite> write;

  @override
  List<_is.Column> get columns => [
    id,
    kind,
    placeId,
    key,
    chatId,
    text,
    title,
    images,
    chips,
    newChat,
    extra,
    at,
    version,
    sentAs,
    leaving,
    write,
  ];
}

class BoxDraftInclude extends _is.IncludeObject {
  BoxDraftInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => BoxDraft.t;
}

class BoxDraftIncludeList extends _is.IncludeList {
  BoxDraftIncludeList._({
    _is.WhereExpressionBuilder<BoxDraftTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(BoxDraft.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => BoxDraft.t;
}

class BoxDraftRepository {
  const BoxDraftRepository._();

  /// Returns a list of [BoxDraft]s matching the given query parameters.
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
  Future<List<BoxDraft>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<BoxDraftTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<BoxDraftTable>? orderBy,
    _is.OrderByListBuilder<BoxDraftTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<BoxDraft>(
      where: where?.call(BoxDraft.t),
      orderBy: orderBy?.call(BoxDraft.t),
      orderByList: orderByList?.call(BoxDraft.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [BoxDraft]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `BoxDraft.t`.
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
  _ida.Stream<List<BoxDraft>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<BoxDraftTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<BoxDraftTable>? orderBy,
    _is.OrderByListBuilder<BoxDraftTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<BoxDraft>(
      where: where?.call(BoxDraft.t),
      orderBy: orderBy?.call(BoxDraft.t),
      orderByList: orderByList?.call(BoxDraft.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [BoxDraft] matching the given query parameters.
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
  Future<BoxDraft?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<BoxDraftTable>? where,
    int? offset,
    _is.OrderByBuilder<BoxDraftTable>? orderBy,
    _is.OrderByListBuilder<BoxDraftTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<BoxDraft>(
      where: where?.call(BoxDraft.t),
      orderBy: orderBy?.call(BoxDraft.t),
      orderByList: orderByList?.call(BoxDraft.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [BoxDraft] by its [id] or null if no such row exists.
  Future<BoxDraft?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<BoxDraft>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [BoxDraft]s in the list and returns the inserted rows.
  ///
  /// The returned [BoxDraft]s will have their `id` fields set.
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
  Future<List<BoxDraft>> insert(
    _is.DatabaseSession session,
    List<BoxDraft> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<BoxDraft>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [BoxDraft] and returns the inserted row.
  ///
  /// The returned [BoxDraft] will have its `id` field set.
  Future<BoxDraft> insertRow(
    _is.DatabaseSession session,
    BoxDraft row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<BoxDraft>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [BoxDraft]s in the list and returns the resulting rows.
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
  /// The returned [BoxDraft]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<BoxDraft>> upsert(
    _is.DatabaseSession session,
    List<BoxDraft> rows, {
    required _is.ColumnSelections<BoxDraftTable> conflictColumns,
    _is.ColumnSelections<BoxDraftTable>? updateColumns,
    _is.WhereExpressionBuilder<BoxDraftTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<BoxDraft>(
      rows,
      conflictColumns: conflictColumns(BoxDraft.t),
      updateColumns: updateColumns?.call(BoxDraft.t),
      updateWhere: updateWhere?.call(BoxDraft.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [BoxDraft] and returns the resulting row.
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
  /// The returned [BoxDraft] will have its `id` field set.
  Future<BoxDraft?> upsertRow(
    _is.DatabaseSession session,
    BoxDraft row, {
    required _is.ColumnSelections<BoxDraftTable> conflictColumns,
    _is.ColumnSelections<BoxDraftTable>? updateColumns,
    _is.WhereExpressionBuilder<BoxDraftTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<BoxDraft>(
      row,
      conflictColumns: conflictColumns(BoxDraft.t),
      updateColumns: updateColumns?.call(BoxDraft.t),
      updateWhere: updateWhere?.call(BoxDraft.t),
      transaction: transaction,
    );
  }

  /// Updates all [BoxDraft]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<BoxDraft>> update(
    _is.DatabaseSession session,
    List<BoxDraft> rows, {
    _is.ColumnSelections<BoxDraftTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<BoxDraft>(
      rows,
      columns: columns?.call(BoxDraft.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [BoxDraft]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<BoxDraft> updateRow(
    _is.DatabaseSession session,
    BoxDraft row, {
    _is.ColumnSelections<BoxDraftTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<BoxDraft>(
      row,
      columns: columns?.call(BoxDraft.t),
      transaction: transaction,
    );
  }

  /// Updates a single [BoxDraft] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<BoxDraft?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<BoxDraftUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<BoxDraft>(
      id,
      columnValues: columnValues(BoxDraft.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [BoxDraft]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<BoxDraft>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<BoxDraftUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<BoxDraftTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<BoxDraftTable>? orderBy,
    _is.OrderByListBuilder<BoxDraftTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<BoxDraft>(
      columnValues: columnValues(BoxDraft.t.updateTable),
      where: where(BoxDraft.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(BoxDraft.t),
      orderByList: orderByList?.call(BoxDraft.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [BoxDraft]s in the list and returns the deleted rows.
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
  Future<List<BoxDraft>> delete(
    _is.DatabaseSession session,
    List<BoxDraft> rows, {
    _is.OrderByBuilder<BoxDraftTable>? orderBy,
    _is.OrderByListBuilder<BoxDraftTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<BoxDraft>(
      rows,
      orderBy: orderBy?.call(BoxDraft.t),
      orderByList: orderByList?.call(BoxDraft.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [BoxDraft].
  Future<BoxDraft> deleteRow(
    _is.DatabaseSession session,
    BoxDraft row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<BoxDraft>(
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
  Future<List<BoxDraft>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<BoxDraftTable> where,
    _is.OrderByBuilder<BoxDraftTable>? orderBy,
    _is.OrderByListBuilder<BoxDraftTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<BoxDraft>(
      where: where(BoxDraft.t),
      orderBy: orderBy?.call(BoxDraft.t),
      orderByList: orderByList?.call(BoxDraft.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<BoxDraftTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<BoxDraft>(
      where: where?.call(BoxDraft.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [BoxDraft] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<BoxDraftTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<BoxDraft>(
      where: where(BoxDraft.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
