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
import '../chats/draft_write.dart' as _itibyyxg;

/// What's yours in an issue of a project's repository, on every device
/// (S591; github.md, *An issue, opened*): how far you read it, and the
/// words you left in its box. By project, repository and issue, as your
/// reply to it is ([IssueReplyDraft]).
abstract class IssueYours
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  IssueYours._({
    this.id,
    required this.projectId,
    required this.repository,
    required this.number,
    this.seenUpTo,
    this.seenAt,
    this.draft,
    this.draftAt,
    int? draftVersion,
    bool? draftNote,
    this.title,
    this.author,
    this.avatarUrl,
    this.closed,
    this.draftImages,
    this.draftChips,
    this.draftExtra,
    this.draftWrite,
    this.undone,
    this.repliedAt,
    this.repliedUrl,
    this.repliedWords,
    this.repliedComment,
  }) : draftVersion = draftVersion ?? 0,
       draftNote = draftNote ?? false;

  factory IssueYours({
    int? id,
    required int projectId,
    required String repository,
    required int number,
    int? seenUpTo,
    DateTime? seenAt,
    String? draft,
    DateTime? draftAt,
    int? draftVersion,
    bool? draftNote,
    String? title,
    String? author,
    String? avatarUrl,
    bool? closed,
    List<_idf2zsro.DraftImage>? draftImages,
    List<_ilm8ku4h.MessageChip>? draftChips,
    String? draftExtra,
    _itibyyxg.DraftWrite? draftWrite,
    List<String>? undone,
    DateTime? repliedAt,
    String? repliedUrl,
    String? repliedWords,
    int? repliedComment,
  }) = _IssueYoursImpl;

  factory IssueYours.fromJson(Map<String, dynamic> jsonSerialization) {
    return IssueYours(
      id: jsonSerialization['id'] as int?,
      projectId: jsonSerialization['projectId'] as int,
      repository: jsonSerialization['repository'] as String,
      number: jsonSerialization['number'] as int,
      seenUpTo: jsonSerialization['seenUpTo'] as int?,
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
      draft: jsonSerialization['draft'] as String?,
      draftAt: jsonSerialization['draftAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['draftAt']),
      draftVersion: jsonSerialization['draftVersion'] as int?,
      draftNote: jsonSerialization['draftNote'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['draftNote']),
      title: jsonSerialization['title'] as String?,
      author: jsonSerialization['author'] as String?,
      avatarUrl: jsonSerialization['avatarUrl'] as String?,
      closed: jsonSerialization['closed'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['closed']),
      draftImages: jsonSerialization['draftImages'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_idf2zsro.DraftImage>>(
              jsonSerialization['draftImages'],
            ),
      draftChips: jsonSerialization['draftChips'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_ilm8ku4h.MessageChip>>(
              jsonSerialization['draftChips'],
            ),
      draftExtra: jsonSerialization['draftExtra'] as String?,
      draftWrite: jsonSerialization['draftWrite'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_itibyyxg.DraftWrite>(
              jsonSerialization['draftWrite'],
            ),
      undone: jsonSerialization['undone'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['undone'],
            ),
      repliedAt: jsonSerialization['repliedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['repliedAt']),
      repliedUrl: jsonSerialization['repliedUrl'] as String?,
      repliedWords: jsonSerialization['repliedWords'] as String?,
      repliedComment: jsonSerialization['repliedComment'] as int?,
    );
  }

  static final t = IssueYoursTable();

  static const db = IssueYoursRepository._();

  @override
  int? id;

  int projectId;

  /// The issue's repository on GitHub, as `owner/name` in lower case.
  String repository;

  /// The issue's number in it.
  int number;

  /// The last of its words you've seen, by GitHub's id: its post's, the
  /// issue's own, else a comment's. It moves on only. Null for none yet.
  int? seenUpTo;

  /// When those words were written, which places them once they're gone.
  DateTime? seenAt;

  /// The words in its box, as a chat's draft is kept (`Chat.draft`); null
  /// for none.
  String? draft;

  /// When the server stored the last write or clear of [draft], by its own
  /// clock; null for one never written to.
  DateTime? draftAt;

  /// How many times [draft] was written or cleared: a write's number.
  int draftVersion;

  /// Whether [draft]'s words were written on the box's Note side, to your
  /// agent, else on its Comment side.
  bool draftNote;

  /// Its title, its author's login and the address of their avatar, as
  /// GitHub last gave them (S709): a reply waiting here names its issue by
  /// them once it closed, and with GitHub out of reach. Null before a read
  /// gave them.
  String? title;

  String? author;

  String? avatarUrl;

  /// Whether it was closed as GitHub last gave it (S709); null as [title].
  bool? closed;

  /// The pictures of [draft] in their places, the chips you picked in it
  /// and what the app keeps beside it (S748; ChatDraft), written with it;
  /// null for none.
  List<_idf2zsro.DraftImage>? draftImages;

  List<_ilm8ku4h.MessageChip>? draftChips;

  String? draftExtra;

  /// Which write of which device's [draft] is ([ChatDraft.write]).
  _itibyyxg.DraftWrite? draftWrite;

  /// The Undos of a Delete here that were taken (A670), each by the id its
  /// Delete gave it, kept with what it brought back: one asked again, as
  /// after its answer was lost, brings back nothing, even once you deleted
  /// that again. Null for none.
  List<String>? undone;

  /// When your last Post reply here went to GitHub, its address and its
  /// comment's id there, and its words (S979), which your agent reads in its
  /// note's thread. Null for none, and the address and the id for one GitHub
  /// gave none of. Last, as a migration adds its column.
  DateTime? repliedAt;

  String? repliedUrl;

  String? repliedWords;

  int? repliedComment;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [IssueYours]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  IssueYours copyWith({
    int? id,
    int? projectId,
    String? repository,
    int? number,
    int? seenUpTo,
    DateTime? seenAt = const _is.$UndefinedDateTime(),
    String? draft,
    DateTime? draftAt = const _is.$UndefinedDateTime(),
    int? draftVersion,
    bool? draftNote,
    String? title,
    String? author,
    String? avatarUrl,
    bool? closed,
    List<_idf2zsro.DraftImage>? draftImages =
        const _is.$UndefinedList<_idf2zsro.DraftImage>(),
    List<_ilm8ku4h.MessageChip>? draftChips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    String? draftExtra,
    _itibyyxg.DraftWrite? draftWrite = const _UndefinedIssueYours$draftWrite(),
    List<String>? undone = const _is.$UndefinedList<String>(),
    DateTime? repliedAt = const _is.$UndefinedDateTime(),
    String? repliedUrl,
    String? repliedWords,
    int? repliedComment,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'IssueYours',
      if (id != null) 'id': id,
      'projectId': projectId,
      'repository': repository,
      'number': number,
      if (seenUpTo != null) 'seenUpTo': seenUpTo,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (draft != null) 'draft': draft,
      if (draftAt != null) 'draftAt': draftAt?.toJson(),
      'draftVersion': draftVersion,
      'draftNote': draftNote,
      if (title != null) 'title': title,
      if (author != null) 'author': author,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      if (closed != null) 'closed': closed,
      if (draftImages != null)
        'draftImages': draftImages?.toJson(valueToJson: (v) => v.toJson()),
      if (draftChips != null)
        'draftChips': draftChips?.toJson(valueToJson: (v) => v.toJson()),
      if (draftExtra != null) 'draftExtra': draftExtra,
      if (draftWrite != null) 'draftWrite': draftWrite?.toJson(),
      if (undone != null) 'undone': undone?.toJson(),
      if (repliedAt != null) 'repliedAt': repliedAt?.toJson(),
      if (repliedUrl != null) 'repliedUrl': repliedUrl,
      if (repliedWords != null) 'repliedWords': repliedWords,
      if (repliedComment != null) 'repliedComment': repliedComment,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static IssueYoursInclude include() {
    return IssueYoursInclude._();
  }

  static IssueYoursIncludeList includeList({
    _is.WhereExpressionBuilder<IssueYoursTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueYoursTable>? orderBy,
    _is.OrderByListBuilder<IssueYoursTable>? orderByList,
    IssueYoursInclude? include,
  }) {
    return IssueYoursIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(IssueYours.t),
      orderByList: orderByList?.call(IssueYours.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedIssueYours$draftWrite extends _is.UndefinedSentinel
    implements _itibyyxg.DraftWrite {
  const _UndefinedIssueYours$draftWrite();
}

class _IssueYoursImpl extends IssueYours {
  _IssueYoursImpl({
    int? id,
    required int projectId,
    required String repository,
    required int number,
    int? seenUpTo,
    DateTime? seenAt,
    String? draft,
    DateTime? draftAt,
    int? draftVersion,
    bool? draftNote,
    String? title,
    String? author,
    String? avatarUrl,
    bool? closed,
    List<_idf2zsro.DraftImage>? draftImages,
    List<_ilm8ku4h.MessageChip>? draftChips,
    String? draftExtra,
    _itibyyxg.DraftWrite? draftWrite,
    List<String>? undone,
    DateTime? repliedAt,
    String? repliedUrl,
    String? repliedWords,
    int? repliedComment,
  }) : super._(
         id: id,
         projectId: projectId,
         repository: repository,
         number: number,
         seenUpTo: seenUpTo,
         seenAt: seenAt,
         draft: draft,
         draftAt: draftAt,
         draftVersion: draftVersion,
         draftNote: draftNote,
         title: title,
         author: author,
         avatarUrl: avatarUrl,
         closed: closed,
         draftImages: draftImages,
         draftChips: draftChips,
         draftExtra: draftExtra,
         draftWrite: draftWrite,
         undone: undone,
         repliedAt: repliedAt,
         repliedUrl: repliedUrl,
         repliedWords: repliedWords,
         repliedComment: repliedComment,
       );

  /// Returns a shallow copy of this [IssueYours]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  IssueYours copyWith({
    Object? id = _Undefined,
    int? projectId,
    String? repository,
    int? number,
    Object? seenUpTo = _Undefined,
    DateTime? seenAt = const _is.$UndefinedDateTime(),
    Object? draft = _Undefined,
    DateTime? draftAt = const _is.$UndefinedDateTime(),
    int? draftVersion,
    bool? draftNote,
    Object? title = _Undefined,
    Object? author = _Undefined,
    Object? avatarUrl = _Undefined,
    Object? closed = _Undefined,
    List<_idf2zsro.DraftImage>? draftImages =
        const _is.$UndefinedList<_idf2zsro.DraftImage>(),
    List<_ilm8ku4h.MessageChip>? draftChips =
        const _is.$UndefinedList<_ilm8ku4h.MessageChip>(),
    Object? draftExtra = _Undefined,
    _itibyyxg.DraftWrite? draftWrite = const _UndefinedIssueYours$draftWrite(),
    List<String>? undone = const _is.$UndefinedList<String>(),
    DateTime? repliedAt = const _is.$UndefinedDateTime(),
    Object? repliedUrl = _Undefined,
    Object? repliedWords = _Undefined,
    Object? repliedComment = _Undefined,
  }) {
    return IssueYours(
      id: id is int? ? id : this.id,
      projectId: projectId ?? this.projectId,
      repository: repository ?? this.repository,
      number: number ?? this.number,
      seenUpTo: seenUpTo is int? ? seenUpTo : this.seenUpTo,
      seenAt: seenAt is _is.UndefinedSentinel ? this.seenAt : seenAt,
      draft: draft is String? ? draft : this.draft,
      draftAt: draftAt is _is.UndefinedSentinel ? this.draftAt : draftAt,
      draftVersion: draftVersion ?? this.draftVersion,
      draftNote: draftNote ?? this.draftNote,
      title: title is String? ? title : this.title,
      author: author is String? ? author : this.author,
      avatarUrl: avatarUrl is String? ? avatarUrl : this.avatarUrl,
      closed: closed is bool? ? closed : this.closed,
      draftImages: draftImages is _is.UndefinedSentinel
          ? this.draftImages?.map((e0) => e0.copyWith()).toList()
          : draftImages,
      draftChips: draftChips is _is.UndefinedSentinel
          ? this.draftChips?.map((e0) => e0.copyWith()).toList()
          : draftChips,
      draftExtra: draftExtra is String? ? draftExtra : this.draftExtra,
      draftWrite: draftWrite is _is.UndefinedSentinel
          ? this.draftWrite?.copyWith()
          : draftWrite,
      undone: undone is _is.UndefinedSentinel
          ? this.undone?.map((e0) => e0).toList()
          : undone,
      repliedAt: repliedAt is _is.UndefinedSentinel
          ? this.repliedAt
          : repliedAt,
      repliedUrl: repliedUrl is String? ? repliedUrl : this.repliedUrl,
      repliedWords: repliedWords is String? ? repliedWords : this.repliedWords,
      repliedComment: repliedComment is int?
          ? repliedComment
          : this.repliedComment,
    );
  }
}

class IssueYoursUpdateTable extends _is.UpdateTable<IssueYoursTable> {
  IssueYoursUpdateTable(super.table);

  _is.ColumnValue<int, int> projectId(int value) => _is.ColumnValue(
    table.projectId,
    value,
  );

  _is.ColumnValue<String, String> repository(String value) => _is.ColumnValue(
    table.repository,
    value,
  );

  _is.ColumnValue<int, int> number(int value) => _is.ColumnValue(
    table.number,
    value,
  );

  _is.ColumnValue<int, int> seenUpTo(int? value) => _is.ColumnValue(
    table.seenUpTo,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> seenAt(DateTime? value) =>
      _is.ColumnValue(
        table.seenAt,
        value,
      );

  _is.ColumnValue<String, String> draft(String? value) => _is.ColumnValue(
    table.draft,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> draftAt(DateTime? value) =>
      _is.ColumnValue(
        table.draftAt,
        value,
      );

  _is.ColumnValue<int, int> draftVersion(int value) => _is.ColumnValue(
    table.draftVersion,
    value,
  );

  _is.ColumnValue<bool, bool> draftNote(bool value) => _is.ColumnValue(
    table.draftNote,
    value,
  );

  _is.ColumnValue<String, String> title(String? value) => _is.ColumnValue(
    table.title,
    value,
  );

  _is.ColumnValue<String, String> author(String? value) => _is.ColumnValue(
    table.author,
    value,
  );

  _is.ColumnValue<String, String> avatarUrl(String? value) => _is.ColumnValue(
    table.avatarUrl,
    value,
  );

  _is.ColumnValue<bool, bool> closed(bool? value) => _is.ColumnValue(
    table.closed,
    value,
  );

  _is.ColumnValue<List<_idf2zsro.DraftImage>, List<_idf2zsro.DraftImage>>
  draftImages(List<_idf2zsro.DraftImage>? value) => _is.ColumnValue(
    table.draftImages,
    value,
  );

  _is.ColumnValue<List<_ilm8ku4h.MessageChip>, List<_ilm8ku4h.MessageChip>>
  draftChips(List<_ilm8ku4h.MessageChip>? value) => _is.ColumnValue(
    table.draftChips,
    value,
  );

  _is.ColumnValue<String, String> draftExtra(String? value) => _is.ColumnValue(
    table.draftExtra,
    value,
  );

  _is.ColumnValue<_itibyyxg.DraftWrite, _itibyyxg.DraftWrite> draftWrite(
    _itibyyxg.DraftWrite? value,
  ) => _is.ColumnValue(
    table.draftWrite,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> undone(List<String>? value) =>
      _is.ColumnValue(
        table.undone,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> repliedAt(DateTime? value) =>
      _is.ColumnValue(
        table.repliedAt,
        value,
      );

  _is.ColumnValue<String, String> repliedUrl(String? value) => _is.ColumnValue(
    table.repliedUrl,
    value,
  );

  _is.ColumnValue<String, String> repliedWords(String? value) =>
      _is.ColumnValue(
        table.repliedWords,
        value,
      );

  _is.ColumnValue<int, int> repliedComment(int? value) => _is.ColumnValue(
    table.repliedComment,
    value,
  );
}

class IssueYoursTable extends _is.Table<int?> {
  IssueYoursTable({super.tableRelation}) : super(tableName: 'issue_yours') {
    updateTable = IssueYoursUpdateTable(this);
    projectId = _is.ColumnInt(
      'projectId',
      this,
    );
    repository = _is.ColumnString(
      'repository',
      this,
    );
    number = _is.ColumnInt(
      'number',
      this,
    );
    seenUpTo = _is.ColumnInt(
      'seenUpTo',
      this,
    );
    seenAt = _is.ColumnDateTime(
      'seenAt',
      this,
    );
    draft = _is.ColumnString(
      'draft',
      this,
    );
    draftAt = _is.ColumnDateTime(
      'draftAt',
      this,
    );
    draftVersion = _is.ColumnInt(
      'draftVersion',
      this,
      hasDefault: true,
    );
    draftNote = _is.ColumnBool(
      'draftNote',
      this,
      hasDefault: true,
    );
    title = _is.ColumnString(
      'title',
      this,
    );
    author = _is.ColumnString(
      'author',
      this,
    );
    avatarUrl = _is.ColumnString(
      'avatarUrl',
      this,
    );
    closed = _is.ColumnBool(
      'closed',
      this,
    );
    draftImages = _is.ColumnSerializable<List<_idf2zsro.DraftImage>>(
      'draftImages',
      this,
    );
    draftChips = _is.ColumnSerializable<List<_ilm8ku4h.MessageChip>>(
      'draftChips',
      this,
    );
    draftExtra = _is.ColumnString(
      'draftExtra',
      this,
    );
    draftWrite = _is.ColumnSerializable<_itibyyxg.DraftWrite>(
      'draftWrite',
      this,
    );
    undone = _is.ColumnSerializable<List<String>>(
      'undone',
      this,
    );
    repliedAt = _is.ColumnDateTime(
      'repliedAt',
      this,
    );
    repliedUrl = _is.ColumnString(
      'repliedUrl',
      this,
    );
    repliedWords = _is.ColumnString(
      'repliedWords',
      this,
    );
    repliedComment = _is.ColumnInt(
      'repliedComment',
      this,
    );
  }

  late final IssueYoursUpdateTable updateTable;

  late final _is.ColumnInt projectId;

  /// The issue's repository on GitHub, as `owner/name` in lower case.
  late final _is.ColumnString repository;

  /// The issue's number in it.
  late final _is.ColumnInt number;

  /// The last of its words you've seen, by GitHub's id: its post's, the
  /// issue's own, else a comment's. It moves on only. Null for none yet.
  late final _is.ColumnInt seenUpTo;

  /// When those words were written, which places them once they're gone.
  late final _is.ColumnDateTime seenAt;

  /// The words in its box, as a chat's draft is kept (`Chat.draft`); null
  /// for none.
  late final _is.ColumnString draft;

  /// When the server stored the last write or clear of [draft], by its own
  /// clock; null for one never written to.
  late final _is.ColumnDateTime draftAt;

  /// How many times [draft] was written or cleared: a write's number.
  late final _is.ColumnInt draftVersion;

  /// Whether [draft]'s words were written on the box's Note side, to your
  /// agent, else on its Comment side.
  late final _is.ColumnBool draftNote;

  /// Its title, its author's login and the address of their avatar, as
  /// GitHub last gave them (S709): a reply waiting here names its issue by
  /// them once it closed, and with GitHub out of reach. Null before a read
  /// gave them.
  late final _is.ColumnString title;

  late final _is.ColumnString author;

  late final _is.ColumnString avatarUrl;

  /// Whether it was closed as GitHub last gave it (S709); null as [title].
  late final _is.ColumnBool closed;

  /// The pictures of [draft] in their places, the chips you picked in it
  /// and what the app keeps beside it (S748; ChatDraft), written with it;
  /// null for none.
  late final _is.ColumnSerializable<List<_idf2zsro.DraftImage>> draftImages;

  late final _is.ColumnSerializable<List<_ilm8ku4h.MessageChip>> draftChips;

  late final _is.ColumnString draftExtra;

  /// Which write of which device's [draft] is ([ChatDraft.write]).
  late final _is.ColumnSerializable<_itibyyxg.DraftWrite> draftWrite;

  /// The Undos of a Delete here that were taken (A670), each by the id its
  /// Delete gave it, kept with what it brought back: one asked again, as
  /// after its answer was lost, brings back nothing, even once you deleted
  /// that again. Null for none.
  late final _is.ColumnSerializable<List<String>> undone;

  /// When your last Post reply here went to GitHub, its address and its
  /// comment's id there, and its words (S979), which your agent reads in its
  /// note's thread. Null for none, and the address and the id for one GitHub
  /// gave none of. Last, as a migration adds its column.
  late final _is.ColumnDateTime repliedAt;

  late final _is.ColumnString repliedUrl;

  late final _is.ColumnString repliedWords;

  late final _is.ColumnInt repliedComment;

  @override
  List<_is.Column> get columns => [
    id,
    projectId,
    repository,
    number,
    seenUpTo,
    seenAt,
    draft,
    draftAt,
    draftVersion,
    draftNote,
    title,
    author,
    avatarUrl,
    closed,
    draftImages,
    draftChips,
    draftExtra,
    draftWrite,
    undone,
    repliedAt,
    repliedUrl,
    repliedWords,
    repliedComment,
  ];
}

class IssueYoursInclude extends _is.IncludeObject {
  IssueYoursInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => IssueYours.t;
}

class IssueYoursIncludeList extends _is.IncludeList {
  IssueYoursIncludeList._({
    _is.WhereExpressionBuilder<IssueYoursTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(IssueYours.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => IssueYours.t;
}

class IssueYoursRepository {
  const IssueYoursRepository._();

  /// Returns a list of [IssueYours]s matching the given query parameters.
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
  Future<List<IssueYours>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueYoursTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueYoursTable>? orderBy,
    _is.OrderByListBuilder<IssueYoursTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<IssueYours>(
      where: where?.call(IssueYours.t),
      orderBy: orderBy?.call(IssueYours.t),
      orderByList: orderByList?.call(IssueYours.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [IssueYours]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `IssueYours.t`.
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
  _ida.Stream<List<IssueYours>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueYoursTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueYoursTable>? orderBy,
    _is.OrderByListBuilder<IssueYoursTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<IssueYours>(
      where: where?.call(IssueYours.t),
      orderBy: orderBy?.call(IssueYours.t),
      orderByList: orderByList?.call(IssueYours.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [IssueYours] matching the given query parameters.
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
  Future<IssueYours?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueYoursTable>? where,
    int? offset,
    _is.OrderByBuilder<IssueYoursTable>? orderBy,
    _is.OrderByListBuilder<IssueYoursTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<IssueYours>(
      where: where?.call(IssueYours.t),
      orderBy: orderBy?.call(IssueYours.t),
      orderByList: orderByList?.call(IssueYours.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [IssueYours] by its [id] or null if no such row exists.
  Future<IssueYours?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<IssueYours>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [IssueYours]s in the list and returns the inserted rows.
  ///
  /// The returned [IssueYours]s will have their `id` fields set.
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
  Future<List<IssueYours>> insert(
    _is.DatabaseSession session,
    List<IssueYours> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<IssueYours>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [IssueYours] and returns the inserted row.
  ///
  /// The returned [IssueYours] will have its `id` field set.
  Future<IssueYours> insertRow(
    _is.DatabaseSession session,
    IssueYours row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<IssueYours>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [IssueYours]s in the list and returns the resulting rows.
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
  /// The returned [IssueYours]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueYours>> upsert(
    _is.DatabaseSession session,
    List<IssueYours> rows, {
    required _is.ColumnSelections<IssueYoursTable> conflictColumns,
    _is.ColumnSelections<IssueYoursTable>? updateColumns,
    _is.WhereExpressionBuilder<IssueYoursTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<IssueYours>(
      rows,
      conflictColumns: conflictColumns(IssueYours.t),
      updateColumns: updateColumns?.call(IssueYours.t),
      updateWhere: updateWhere?.call(IssueYours.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [IssueYours] and returns the resulting row.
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
  /// The returned [IssueYours] will have its `id` field set.
  Future<IssueYours?> upsertRow(
    _is.DatabaseSession session,
    IssueYours row, {
    required _is.ColumnSelections<IssueYoursTable> conflictColumns,
    _is.ColumnSelections<IssueYoursTable>? updateColumns,
    _is.WhereExpressionBuilder<IssueYoursTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<IssueYours>(
      row,
      conflictColumns: conflictColumns(IssueYours.t),
      updateColumns: updateColumns?.call(IssueYours.t),
      updateWhere: updateWhere?.call(IssueYours.t),
      transaction: transaction,
    );
  }

  /// Updates all [IssueYours]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueYours>> update(
    _is.DatabaseSession session,
    List<IssueYours> rows, {
    _is.ColumnSelections<IssueYoursTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<IssueYours>(
      rows,
      columns: columns?.call(IssueYours.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [IssueYours]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<IssueYours> updateRow(
    _is.DatabaseSession session,
    IssueYours row, {
    _is.ColumnSelections<IssueYoursTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<IssueYours>(
      row,
      columns: columns?.call(IssueYours.t),
      transaction: transaction,
    );
  }

  /// Updates a single [IssueYours] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<IssueYours?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<IssueYoursUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<IssueYours>(
      id,
      columnValues: columnValues(IssueYours.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [IssueYours]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<IssueYours>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<IssueYoursUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<IssueYoursTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<IssueYoursTable>? orderBy,
    _is.OrderByListBuilder<IssueYoursTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<IssueYours>(
      columnValues: columnValues(IssueYours.t.updateTable),
      where: where(IssueYours.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(IssueYours.t),
      orderByList: orderByList?.call(IssueYours.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [IssueYours]s in the list and returns the deleted rows.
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
  Future<List<IssueYours>> delete(
    _is.DatabaseSession session,
    List<IssueYours> rows, {
    _is.OrderByBuilder<IssueYoursTable>? orderBy,
    _is.OrderByListBuilder<IssueYoursTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<IssueYours>(
      rows,
      orderBy: orderBy?.call(IssueYours.t),
      orderByList: orderByList?.call(IssueYours.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [IssueYours].
  Future<IssueYours> deleteRow(
    _is.DatabaseSession session,
    IssueYours row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<IssueYours>(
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
  Future<List<IssueYours>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<IssueYoursTable> where,
    _is.OrderByBuilder<IssueYoursTable>? orderBy,
    _is.OrderByListBuilder<IssueYoursTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<IssueYours>(
      where: where(IssueYours.t),
      orderBy: orderBy?.call(IssueYours.t),
      orderByList: orderByList?.call(IssueYours.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<IssueYoursTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<IssueYours>(
      where: where?.call(IssueYours.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [IssueYours] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<IssueYoursTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<IssueYours>(
      where: where(IssueYours.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
