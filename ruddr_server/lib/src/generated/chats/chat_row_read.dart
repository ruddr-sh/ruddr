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
import '../chats/transcript_mark.dart' as _ikqeld68;
import '../transcripts/chat_item.dart' as _icynvqfu;

/// What a chat's row last read of its transcripts (S301; startup.md, The
/// server keeps each chat row's last read): its line, its times, its
/// context, its title and what it runs, kept as they change, so a start
/// serves the row at once and reads only what its transcripts gained
/// since [readFrom].
abstract class ChatRowRead
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  ChatRowRead._({
    this.id,
    required this.chatId,
    required this.readFrom,
    this.latestMessage,
    this.latestMessageAt,
    this.latestWords,
    this.latestLineAt,
    this.title,
    this.contextTokens,
    this.contextAt,
    this.contextModel,
    this.contextWindow,
    this.lastTurnEndedAt,
    this.lineAt,
    this.lastTurnEndedIn,
    this.lastTurnFailedIn,
    this.lineIn,
    this.lastTurnFailedAt,
    this.atRest,
    this.restOf,
    this.running,
    this.sessionSince,
    this.sinceOf,
    this.hasArtifacts,
    required this.at,
  });

  factory ChatRowRead({
    int? id,
    required int chatId,
    required List<_ikqeld68.TranscriptMark> readFrom,
    String? latestMessage,
    DateTime? latestMessageAt,
    _icynvqfu.ChatItem? latestWords,
    DateTime? latestLineAt,
    String? title,
    int? contextTokens,
    DateTime? contextAt,
    String? contextModel,
    int? contextWindow,
    DateTime? lastTurnEndedAt,
    DateTime? lineAt,
    String? lastTurnEndedIn,
    String? lastTurnFailedIn,
    String? lineIn,
    DateTime? lastTurnFailedAt,
    bool? atRest,
    String? restOf,
    List<_icynvqfu.ChatItem>? running,
    DateTime? sessionSince,
    String? sinceOf,
    bool? hasArtifacts,
    required DateTime at,
  }) = _ChatRowReadImpl;

  factory ChatRowRead.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatRowRead(
      id: jsonSerialization['id'] as int?,
      chatId: jsonSerialization['chatId'] as int,
      readFrom: _i9eg9cwp.Protocol()
          .deserialize<List<_ikqeld68.TranscriptMark>>(
            jsonSerialization['readFrom'],
          ),
      latestMessage: jsonSerialization['latestMessage'] as String?,
      latestMessageAt: jsonSerialization['latestMessageAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['latestMessageAt'],
            ),
      latestWords: jsonSerialization['latestWords'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_icynvqfu.ChatItem>(
              jsonSerialization['latestWords'],
            ),
      latestLineAt: jsonSerialization['latestLineAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['latestLineAt'],
            ),
      title: jsonSerialization['title'] as String?,
      contextTokens: jsonSerialization['contextTokens'] as int?,
      contextAt: jsonSerialization['contextAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['contextAt']),
      contextModel: jsonSerialization['contextModel'] as String?,
      contextWindow: jsonSerialization['contextWindow'] as int?,
      lastTurnEndedAt: jsonSerialization['lastTurnEndedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['lastTurnEndedAt'],
            ),
      lineAt: jsonSerialization['lineAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['lineAt']),
      lastTurnEndedIn: jsonSerialization['lastTurnEndedIn'] as String?,
      lastTurnFailedIn: jsonSerialization['lastTurnFailedIn'] as String?,
      lineIn: jsonSerialization['lineIn'] as String?,
      lastTurnFailedAt: jsonSerialization['lastTurnFailedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['lastTurnFailedAt'],
            ),
      atRest: jsonSerialization['atRest'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['atRest']),
      restOf: jsonSerialization['restOf'] as String?,
      running: jsonSerialization['running'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_icynvqfu.ChatItem>>(
              jsonSerialization['running'],
            ),
      sessionSince: jsonSerialization['sessionSince'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['sessionSince'],
            ),
      sinceOf: jsonSerialization['sinceOf'] as String?,
      hasArtifacts: jsonSerialization['hasArtifacts'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['hasArtifacts']),
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  static final t = ChatRowReadTable();

  static const db = ChatRowReadRepository._();

  @override
  int? id;

  int chatId;

  /// Its transcripts as its last read of them found them, newest last:
  /// what a start reads past, each from where that read reached.
  List<_ikqeld68.TranscriptMark> readFrom;

  /// Its latest message, yours or its agent's, and when it was written.
  String? latestMessage;

  DateTime? latestMessageAt;

  /// Its newest words, yours or its agent's, never a failure's (S380):
  /// what its row's line names unless a newer line of Ruddr's or its
  /// headline does. Null for none, and for a read kept before it, whose
  /// start read its transcripts whole again (its migration).
  _icynvqfu.ChatItem? latestWords;

  /// When its newest transcript was last written.
  DateTime? latestLineAt;

  /// Its agent's latest title, which its row shows while you gave it no
  /// name of yours.
  String? title;

  /// Its agent's context (SPEC §22): the newest reading's tokens and when,
  /// the model it names and the window it gives; when its newest turn
  /// ended, and when the newest line was written, an item's or a
  /// reading's.
  int? contextTokens;

  DateTime? contextAt;

  String? contextModel;

  int? contextWindow;

  DateTime? lastTurnEndedAt;

  DateTime? lineAt;

  /// Where that end and that line stand, and the newest that ended a turn
  /// short (S674; TranscriptPlace), as `<offset>:<path>`; what else it holds
  /// stands before where its last read reached, [readFrom]. None in a read
  /// kept before S674, whose start reads its transcripts whole again.
  String? lastTurnEndedIn;

  String? lastTurnFailedIn;

  String? lineIn;

  /// When its newest turn ended short, as its failure's line says.
  DateTime? lastTurnFailedAt;

  /// Whether its session's transcript ends at rest (S233), for the
  /// session [restOf] names; null when its read didn't tell.
  bool? atRest;

  String? restOf;

  /// The calls its agent runs that haven't ended, as its tail or its read
  /// last told them.
  List<_icynvqfu.ChatItem>? running;

  /// When its agent's session began (S95), as the transcript [sinceOf]
  /// names it.
  DateTime? sessionSince;

  String? sinceOf;

  /// Whether its record holds an artifact (S113).
  bool? hasArtifacts;

  /// When it was last kept, in UTC.
  DateTime at;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [ChatRowRead]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ChatRowRead copyWith({
    int? id,
    int? chatId,
    List<_ikqeld68.TranscriptMark>? readFrom,
    String? latestMessage,
    DateTime? latestMessageAt = const _is.$UndefinedDateTime(),
    _icynvqfu.ChatItem? latestWords = const _UndefinedChatRowRead$latestWords(),
    DateTime? latestLineAt = const _is.$UndefinedDateTime(),
    String? title,
    int? contextTokens,
    DateTime? contextAt = const _is.$UndefinedDateTime(),
    String? contextModel,
    int? contextWindow,
    DateTime? lastTurnEndedAt = const _is.$UndefinedDateTime(),
    DateTime? lineAt = const _is.$UndefinedDateTime(),
    String? lastTurnEndedIn,
    String? lastTurnFailedIn,
    String? lineIn,
    DateTime? lastTurnFailedAt = const _is.$UndefinedDateTime(),
    bool? atRest,
    String? restOf,
    List<_icynvqfu.ChatItem>? running =
        const _is.$UndefinedList<_icynvqfu.ChatItem>(),
    DateTime? sessionSince = const _is.$UndefinedDateTime(),
    String? sinceOf,
    bool? hasArtifacts,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatRowRead',
      if (id != null) 'id': id,
      'chatId': chatId,
      'readFrom': readFrom.toJson(valueToJson: (v) => v.toJson()),
      if (latestMessage != null) 'latestMessage': latestMessage,
      if (latestMessageAt != null) 'latestMessageAt': latestMessageAt?.toJson(),
      if (latestWords != null) 'latestWords': latestWords?.toJson(),
      if (latestLineAt != null) 'latestLineAt': latestLineAt?.toJson(),
      if (title != null) 'title': title,
      if (contextTokens != null) 'contextTokens': contextTokens,
      if (contextAt != null) 'contextAt': contextAt?.toJson(),
      if (contextModel != null) 'contextModel': contextModel,
      if (contextWindow != null) 'contextWindow': contextWindow,
      if (lastTurnEndedAt != null) 'lastTurnEndedAt': lastTurnEndedAt?.toJson(),
      if (lineAt != null) 'lineAt': lineAt?.toJson(),
      if (lastTurnEndedIn != null) 'lastTurnEndedIn': lastTurnEndedIn,
      if (lastTurnFailedIn != null) 'lastTurnFailedIn': lastTurnFailedIn,
      if (lineIn != null) 'lineIn': lineIn,
      if (lastTurnFailedAt != null)
        'lastTurnFailedAt': lastTurnFailedAt?.toJson(),
      if (atRest != null) 'atRest': atRest,
      if (restOf != null) 'restOf': restOf,
      if (running != null)
        'running': running?.toJson(valueToJson: (v) => v.toJson()),
      if (sessionSince != null) 'sessionSince': sessionSince?.toJson(),
      if (sinceOf != null) 'sinceOf': sinceOf,
      if (hasArtifacts != null) 'hasArtifacts': hasArtifacts,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ChatRowReadInclude include() {
    return ChatRowReadInclude._();
  }

  static ChatRowReadIncludeList includeList({
    _is.WhereExpressionBuilder<ChatRowReadTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatRowReadTable>? orderBy,
    _is.OrderByListBuilder<ChatRowReadTable>? orderByList,
    ChatRowReadInclude? include,
  }) {
    return ChatRowReadIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatRowRead.t),
      orderByList: orderByList?.call(ChatRowRead.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatRowRead$latestWords extends _is.UndefinedSentinel
    implements _icynvqfu.ChatItem {
  const _UndefinedChatRowRead$latestWords();
}

class _ChatRowReadImpl extends ChatRowRead {
  _ChatRowReadImpl({
    int? id,
    required int chatId,
    required List<_ikqeld68.TranscriptMark> readFrom,
    String? latestMessage,
    DateTime? latestMessageAt,
    _icynvqfu.ChatItem? latestWords,
    DateTime? latestLineAt,
    String? title,
    int? contextTokens,
    DateTime? contextAt,
    String? contextModel,
    int? contextWindow,
    DateTime? lastTurnEndedAt,
    DateTime? lineAt,
    String? lastTurnEndedIn,
    String? lastTurnFailedIn,
    String? lineIn,
    DateTime? lastTurnFailedAt,
    bool? atRest,
    String? restOf,
    List<_icynvqfu.ChatItem>? running,
    DateTime? sessionSince,
    String? sinceOf,
    bool? hasArtifacts,
    required DateTime at,
  }) : super._(
         id: id,
         chatId: chatId,
         readFrom: readFrom,
         latestMessage: latestMessage,
         latestMessageAt: latestMessageAt,
         latestWords: latestWords,
         latestLineAt: latestLineAt,
         title: title,
         contextTokens: contextTokens,
         contextAt: contextAt,
         contextModel: contextModel,
         contextWindow: contextWindow,
         lastTurnEndedAt: lastTurnEndedAt,
         lineAt: lineAt,
         lastTurnEndedIn: lastTurnEndedIn,
         lastTurnFailedIn: lastTurnFailedIn,
         lineIn: lineIn,
         lastTurnFailedAt: lastTurnFailedAt,
         atRest: atRest,
         restOf: restOf,
         running: running,
         sessionSince: sessionSince,
         sinceOf: sinceOf,
         hasArtifacts: hasArtifacts,
         at: at,
       );

  /// Returns a shallow copy of this [ChatRowRead]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ChatRowRead copyWith({
    Object? id = _Undefined,
    int? chatId,
    List<_ikqeld68.TranscriptMark>? readFrom,
    Object? latestMessage = _Undefined,
    DateTime? latestMessageAt = const _is.$UndefinedDateTime(),
    _icynvqfu.ChatItem? latestWords = const _UndefinedChatRowRead$latestWords(),
    DateTime? latestLineAt = const _is.$UndefinedDateTime(),
    Object? title = _Undefined,
    Object? contextTokens = _Undefined,
    DateTime? contextAt = const _is.$UndefinedDateTime(),
    Object? contextModel = _Undefined,
    Object? contextWindow = _Undefined,
    DateTime? lastTurnEndedAt = const _is.$UndefinedDateTime(),
    DateTime? lineAt = const _is.$UndefinedDateTime(),
    Object? lastTurnEndedIn = _Undefined,
    Object? lastTurnFailedIn = _Undefined,
    Object? lineIn = _Undefined,
    DateTime? lastTurnFailedAt = const _is.$UndefinedDateTime(),
    Object? atRest = _Undefined,
    Object? restOf = _Undefined,
    List<_icynvqfu.ChatItem>? running =
        const _is.$UndefinedList<_icynvqfu.ChatItem>(),
    DateTime? sessionSince = const _is.$UndefinedDateTime(),
    Object? sinceOf = _Undefined,
    Object? hasArtifacts = _Undefined,
    DateTime? at,
  }) {
    return ChatRowRead(
      id: id is int? ? id : this.id,
      chatId: chatId ?? this.chatId,
      readFrom: readFrom ?? this.readFrom.map((e0) => e0.copyWith()).toList(),
      latestMessage: latestMessage is String?
          ? latestMessage
          : this.latestMessage,
      latestMessageAt: latestMessageAt is _is.UndefinedSentinel
          ? this.latestMessageAt
          : latestMessageAt,
      latestWords: latestWords is _is.UndefinedSentinel
          ? this.latestWords?.copyWith()
          : latestWords,
      latestLineAt: latestLineAt is _is.UndefinedSentinel
          ? this.latestLineAt
          : latestLineAt,
      title: title is String? ? title : this.title,
      contextTokens: contextTokens is int? ? contextTokens : this.contextTokens,
      contextAt: contextAt is _is.UndefinedSentinel
          ? this.contextAt
          : contextAt,
      contextModel: contextModel is String? ? contextModel : this.contextModel,
      contextWindow: contextWindow is int? ? contextWindow : this.contextWindow,
      lastTurnEndedAt: lastTurnEndedAt is _is.UndefinedSentinel
          ? this.lastTurnEndedAt
          : lastTurnEndedAt,
      lineAt: lineAt is _is.UndefinedSentinel ? this.lineAt : lineAt,
      lastTurnEndedIn: lastTurnEndedIn is String?
          ? lastTurnEndedIn
          : this.lastTurnEndedIn,
      lastTurnFailedIn: lastTurnFailedIn is String?
          ? lastTurnFailedIn
          : this.lastTurnFailedIn,
      lineIn: lineIn is String? ? lineIn : this.lineIn,
      lastTurnFailedAt: lastTurnFailedAt is _is.UndefinedSentinel
          ? this.lastTurnFailedAt
          : lastTurnFailedAt,
      atRest: atRest is bool? ? atRest : this.atRest,
      restOf: restOf is String? ? restOf : this.restOf,
      running: running is _is.UndefinedSentinel
          ? this.running?.map((e0) => e0.copyWith()).toList()
          : running,
      sessionSince: sessionSince is _is.UndefinedSentinel
          ? this.sessionSince
          : sessionSince,
      sinceOf: sinceOf is String? ? sinceOf : this.sinceOf,
      hasArtifacts: hasArtifacts is bool? ? hasArtifacts : this.hasArtifacts,
      at: at ?? this.at,
    );
  }
}

class ChatRowReadUpdateTable extends _is.UpdateTable<ChatRowReadTable> {
  ChatRowReadUpdateTable(super.table);

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<
    List<_ikqeld68.TranscriptMark>,
    List<_ikqeld68.TranscriptMark>
  >
  readFrom(List<_ikqeld68.TranscriptMark> value) => _is.ColumnValue(
    table.readFrom,
    value,
  );

  _is.ColumnValue<String, String> latestMessage(String? value) =>
      _is.ColumnValue(
        table.latestMessage,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> latestMessageAt(DateTime? value) =>
      _is.ColumnValue(
        table.latestMessageAt,
        value,
      );

  _is.ColumnValue<_icynvqfu.ChatItem, _icynvqfu.ChatItem> latestWords(
    _icynvqfu.ChatItem? value,
  ) => _is.ColumnValue(
    table.latestWords,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> latestLineAt(DateTime? value) =>
      _is.ColumnValue(
        table.latestLineAt,
        value,
      );

  _is.ColumnValue<String, String> title(String? value) => _is.ColumnValue(
    table.title,
    value,
  );

  _is.ColumnValue<int, int> contextTokens(int? value) => _is.ColumnValue(
    table.contextTokens,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> contextAt(DateTime? value) =>
      _is.ColumnValue(
        table.contextAt,
        value,
      );

  _is.ColumnValue<String, String> contextModel(String? value) =>
      _is.ColumnValue(
        table.contextModel,
        value,
      );

  _is.ColumnValue<int, int> contextWindow(int? value) => _is.ColumnValue(
    table.contextWindow,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> lastTurnEndedAt(DateTime? value) =>
      _is.ColumnValue(
        table.lastTurnEndedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> lineAt(DateTime? value) =>
      _is.ColumnValue(
        table.lineAt,
        value,
      );

  _is.ColumnValue<String, String> lastTurnEndedIn(String? value) =>
      _is.ColumnValue(
        table.lastTurnEndedIn,
        value,
      );

  _is.ColumnValue<String, String> lastTurnFailedIn(String? value) =>
      _is.ColumnValue(
        table.lastTurnFailedIn,
        value,
      );

  _is.ColumnValue<String, String> lineIn(String? value) => _is.ColumnValue(
    table.lineIn,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> lastTurnFailedAt(DateTime? value) =>
      _is.ColumnValue(
        table.lastTurnFailedAt,
        value,
      );

  _is.ColumnValue<bool, bool> atRest(bool? value) => _is.ColumnValue(
    table.atRest,
    value,
  );

  _is.ColumnValue<String, String> restOf(String? value) => _is.ColumnValue(
    table.restOf,
    value,
  );

  _is.ColumnValue<List<_icynvqfu.ChatItem>, List<_icynvqfu.ChatItem>> running(
    List<_icynvqfu.ChatItem>? value,
  ) => _is.ColumnValue(
    table.running,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> sessionSince(DateTime? value) =>
      _is.ColumnValue(
        table.sessionSince,
        value,
      );

  _is.ColumnValue<String, String> sinceOf(String? value) => _is.ColumnValue(
    table.sinceOf,
    value,
  );

  _is.ColumnValue<bool, bool> hasArtifacts(bool? value) => _is.ColumnValue(
    table.hasArtifacts,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> at(DateTime value) => _is.ColumnValue(
    table.at,
    value,
  );
}

class ChatRowReadTable extends _is.Table<int?> {
  ChatRowReadTable({super.tableRelation}) : super(tableName: 'chat_row_read') {
    updateTable = ChatRowReadUpdateTable(this);
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    readFrom = _is.ColumnSerializable<List<_ikqeld68.TranscriptMark>>(
      'readFrom',
      this,
    );
    latestMessage = _is.ColumnString(
      'latestMessage',
      this,
    );
    latestMessageAt = _is.ColumnDateTime(
      'latestMessageAt',
      this,
    );
    latestWords = _is.ColumnSerializable<_icynvqfu.ChatItem>(
      'latestWords',
      this,
    );
    latestLineAt = _is.ColumnDateTime(
      'latestLineAt',
      this,
    );
    title = _is.ColumnString(
      'title',
      this,
    );
    contextTokens = _is.ColumnInt(
      'contextTokens',
      this,
    );
    contextAt = _is.ColumnDateTime(
      'contextAt',
      this,
    );
    contextModel = _is.ColumnString(
      'contextModel',
      this,
    );
    contextWindow = _is.ColumnInt(
      'contextWindow',
      this,
    );
    lastTurnEndedAt = _is.ColumnDateTime(
      'lastTurnEndedAt',
      this,
    );
    lineAt = _is.ColumnDateTime(
      'lineAt',
      this,
    );
    lastTurnEndedIn = _is.ColumnString(
      'lastTurnEndedIn',
      this,
    );
    lastTurnFailedIn = _is.ColumnString(
      'lastTurnFailedIn',
      this,
    );
    lineIn = _is.ColumnString(
      'lineIn',
      this,
    );
    lastTurnFailedAt = _is.ColumnDateTime(
      'lastTurnFailedAt',
      this,
    );
    atRest = _is.ColumnBool(
      'atRest',
      this,
    );
    restOf = _is.ColumnString(
      'restOf',
      this,
    );
    running = _is.ColumnSerializable<List<_icynvqfu.ChatItem>>(
      'running',
      this,
    );
    sessionSince = _is.ColumnDateTime(
      'sessionSince',
      this,
    );
    sinceOf = _is.ColumnString(
      'sinceOf',
      this,
    );
    hasArtifacts = _is.ColumnBool(
      'hasArtifacts',
      this,
    );
    at = _is.ColumnDateTime(
      'at',
      this,
    );
  }

  late final ChatRowReadUpdateTable updateTable;

  late final _is.ColumnInt chatId;

  /// Its transcripts as its last read of them found them, newest last:
  /// what a start reads past, each from where that read reached.
  late final _is.ColumnSerializable<List<_ikqeld68.TranscriptMark>> readFrom;

  /// Its latest message, yours or its agent's, and when it was written.
  late final _is.ColumnString latestMessage;

  late final _is.ColumnDateTime latestMessageAt;

  /// Its newest words, yours or its agent's, never a failure's (S380):
  /// what its row's line names unless a newer line of Ruddr's or its
  /// headline does. Null for none, and for a read kept before it, whose
  /// start read its transcripts whole again (its migration).
  late final _is.ColumnSerializable<_icynvqfu.ChatItem> latestWords;

  /// When its newest transcript was last written.
  late final _is.ColumnDateTime latestLineAt;

  /// Its agent's latest title, which its row shows while you gave it no
  /// name of yours.
  late final _is.ColumnString title;

  /// Its agent's context (SPEC §22): the newest reading's tokens and when,
  /// the model it names and the window it gives; when its newest turn
  /// ended, and when the newest line was written, an item's or a
  /// reading's.
  late final _is.ColumnInt contextTokens;

  late final _is.ColumnDateTime contextAt;

  late final _is.ColumnString contextModel;

  late final _is.ColumnInt contextWindow;

  late final _is.ColumnDateTime lastTurnEndedAt;

  late final _is.ColumnDateTime lineAt;

  /// Where that end and that line stand, and the newest that ended a turn
  /// short (S674; TranscriptPlace), as `<offset>:<path>`; what else it holds
  /// stands before where its last read reached, [readFrom]. None in a read
  /// kept before S674, whose start reads its transcripts whole again.
  late final _is.ColumnString lastTurnEndedIn;

  late final _is.ColumnString lastTurnFailedIn;

  late final _is.ColumnString lineIn;

  /// When its newest turn ended short, as its failure's line says.
  late final _is.ColumnDateTime lastTurnFailedAt;

  /// Whether its session's transcript ends at rest (S233), for the
  /// session [restOf] names; null when its read didn't tell.
  late final _is.ColumnBool atRest;

  late final _is.ColumnString restOf;

  /// The calls its agent runs that haven't ended, as its tail or its read
  /// last told them.
  late final _is.ColumnSerializable<List<_icynvqfu.ChatItem>> running;

  /// When its agent's session began (S95), as the transcript [sinceOf]
  /// names it.
  late final _is.ColumnDateTime sessionSince;

  late final _is.ColumnString sinceOf;

  /// Whether its record holds an artifact (S113).
  late final _is.ColumnBool hasArtifacts;

  /// When it was last kept, in UTC.
  late final _is.ColumnDateTime at;

  @override
  List<_is.Column> get columns => [
    id,
    chatId,
    readFrom,
    latestMessage,
    latestMessageAt,
    latestWords,
    latestLineAt,
    title,
    contextTokens,
    contextAt,
    contextModel,
    contextWindow,
    lastTurnEndedAt,
    lineAt,
    lastTurnEndedIn,
    lastTurnFailedIn,
    lineIn,
    lastTurnFailedAt,
    atRest,
    restOf,
    running,
    sessionSince,
    sinceOf,
    hasArtifacts,
    at,
  ];
}

class ChatRowReadInclude extends _is.IncludeObject {
  ChatRowReadInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => ChatRowRead.t;
}

class ChatRowReadIncludeList extends _is.IncludeList {
  ChatRowReadIncludeList._({
    _is.WhereExpressionBuilder<ChatRowReadTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(ChatRowRead.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => ChatRowRead.t;
}

class ChatRowReadRepository {
  const ChatRowReadRepository._();

  /// Returns a list of [ChatRowRead]s matching the given query parameters.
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
  Future<List<ChatRowRead>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatRowReadTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatRowReadTable>? orderBy,
    _is.OrderByListBuilder<ChatRowReadTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<ChatRowRead>(
      where: where?.call(ChatRowRead.t),
      orderBy: orderBy?.call(ChatRowRead.t),
      orderByList: orderByList?.call(ChatRowRead.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [ChatRowRead]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `ChatRowRead.t`.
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
  _ida.Stream<List<ChatRowRead>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatRowReadTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatRowReadTable>? orderBy,
    _is.OrderByListBuilder<ChatRowReadTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<ChatRowRead>(
      where: where?.call(ChatRowRead.t),
      orderBy: orderBy?.call(ChatRowRead.t),
      orderByList: orderByList?.call(ChatRowRead.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [ChatRowRead] matching the given query parameters.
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
  Future<ChatRowRead?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatRowReadTable>? where,
    int? offset,
    _is.OrderByBuilder<ChatRowReadTable>? orderBy,
    _is.OrderByListBuilder<ChatRowReadTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<ChatRowRead>(
      where: where?.call(ChatRowRead.t),
      orderBy: orderBy?.call(ChatRowRead.t),
      orderByList: orderByList?.call(ChatRowRead.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [ChatRowRead] by its [id] or null if no such row exists.
  Future<ChatRowRead?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<ChatRowRead>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [ChatRowRead]s in the list and returns the inserted rows.
  ///
  /// The returned [ChatRowRead]s will have their `id` fields set.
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
  Future<List<ChatRowRead>> insert(
    _is.DatabaseSession session,
    List<ChatRowRead> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<ChatRowRead>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [ChatRowRead] and returns the inserted row.
  ///
  /// The returned [ChatRowRead] will have its `id` field set.
  Future<ChatRowRead> insertRow(
    _is.DatabaseSession session,
    ChatRowRead row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<ChatRowRead>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [ChatRowRead]s in the list and returns the resulting rows.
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
  /// The returned [ChatRowRead]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatRowRead>> upsert(
    _is.DatabaseSession session,
    List<ChatRowRead> rows, {
    required _is.ColumnSelections<ChatRowReadTable> conflictColumns,
    _is.ColumnSelections<ChatRowReadTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatRowReadTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<ChatRowRead>(
      rows,
      conflictColumns: conflictColumns(ChatRowRead.t),
      updateColumns: updateColumns?.call(ChatRowRead.t),
      updateWhere: updateWhere?.call(ChatRowRead.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [ChatRowRead] and returns the resulting row.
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
  /// The returned [ChatRowRead] will have its `id` field set.
  Future<ChatRowRead?> upsertRow(
    _is.DatabaseSession session,
    ChatRowRead row, {
    required _is.ColumnSelections<ChatRowReadTable> conflictColumns,
    _is.ColumnSelections<ChatRowReadTable>? updateColumns,
    _is.WhereExpressionBuilder<ChatRowReadTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<ChatRowRead>(
      row,
      conflictColumns: conflictColumns(ChatRowRead.t),
      updateColumns: updateColumns?.call(ChatRowRead.t),
      updateWhere: updateWhere?.call(ChatRowRead.t),
      transaction: transaction,
    );
  }

  /// Updates all [ChatRowRead]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatRowRead>> update(
    _is.DatabaseSession session,
    List<ChatRowRead> rows, {
    _is.ColumnSelections<ChatRowReadTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<ChatRowRead>(
      rows,
      columns: columns?.call(ChatRowRead.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [ChatRowRead]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<ChatRowRead> updateRow(
    _is.DatabaseSession session,
    ChatRowRead row, {
    _is.ColumnSelections<ChatRowReadTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<ChatRowRead>(
      row,
      columns: columns?.call(ChatRowRead.t),
      transaction: transaction,
    );
  }

  /// Updates a single [ChatRowRead] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<ChatRowRead?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ChatRowReadUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<ChatRowRead>(
      id,
      columnValues: columnValues(ChatRowRead.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [ChatRowRead]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<ChatRowRead>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ChatRowReadUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ChatRowReadTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ChatRowReadTable>? orderBy,
    _is.OrderByListBuilder<ChatRowReadTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<ChatRowRead>(
      columnValues: columnValues(ChatRowRead.t.updateTable),
      where: where(ChatRowRead.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(ChatRowRead.t),
      orderByList: orderByList?.call(ChatRowRead.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [ChatRowRead]s in the list and returns the deleted rows.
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
  Future<List<ChatRowRead>> delete(
    _is.DatabaseSession session,
    List<ChatRowRead> rows, {
    _is.OrderByBuilder<ChatRowReadTable>? orderBy,
    _is.OrderByListBuilder<ChatRowReadTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<ChatRowRead>(
      rows,
      orderBy: orderBy?.call(ChatRowRead.t),
      orderByList: orderByList?.call(ChatRowRead.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [ChatRowRead].
  Future<ChatRowRead> deleteRow(
    _is.DatabaseSession session,
    ChatRowRead row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<ChatRowRead>(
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
  Future<List<ChatRowRead>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatRowReadTable> where,
    _is.OrderByBuilder<ChatRowReadTable>? orderBy,
    _is.OrderByListBuilder<ChatRowReadTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<ChatRowRead>(
      where: where(ChatRowRead.t),
      orderBy: orderBy?.call(ChatRowRead.t),
      orderByList: orderByList?.call(ChatRowRead.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ChatRowReadTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<ChatRowRead>(
      where: where?.call(ChatRowRead.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [ChatRowRead] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ChatRowReadTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<ChatRowRead>(
      where: where(ChatRowRead.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
