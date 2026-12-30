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
import '../pages/draft_given.dart' as _iz4ph9l4;
import '../pages/page_kind.dart' as _intqx8ga;
import '../pages/page_notes.dart' as _ia2yxasw;
import '../reviews/work_waits.dart' as _i1bp5t7n;

/// A page's pointer row (SPEC §6, §25; decisions.md, A page in the app):
/// the agent's own file in its folder's repository, or in its folder in
/// none (S355), put on its chat by `ruddr page open`. Its versions and its thread are its folder in the
/// server's data directory; this row points at it, and follows it, never
/// ahead of it. One page per topic of a place ([projectId]).
abstract class Page implements _is.TableRow<int?>, _is.ProtocolSerialization {
  Page._({
    this.id,
    required this.projectId,
    required this.topic,
    required this.chatId,
    _intqx8ga.PageKind? kind,
    required this.file,
    this.fileRoot,
    required this.folder,
    required this.latestVersion,
    required this.openedAt,
    required this.heldSince,
    int? seenVersion,
    bool? replyUnseen,
    this.notesReadUpTo,
    int? watchedUpTo,
    _ia2yxasw.PageNotes? notes,
    int? sentUpTo,
    this.droppedAt,
    this.issue,
    this.repository,
    this.notesLineKept,
    this.draftsGiven,
    this.notesLine,
    this.title,
    this.reviewRepository,
    this.reviewPull,
    this.waits,
    this.waitsSince,
  }) : kind = kind ?? _intqx8ga.PageKind.file,
       seenVersion = seenVersion ?? 0,
       replyUnseen = replyUnseen ?? false,
       watchedUpTo = watchedUpTo ?? 0,
       notes = notes ?? _ia2yxasw.PageNotes.atOnce,
       sentUpTo = sentUpTo ?? 0;

  factory Page({
    int? id,
    required int projectId,
    required String topic,
    required int chatId,
    _intqx8ga.PageKind? kind,
    required String file,
    String? fileRoot,
    required String folder,
    required int latestVersion,
    required DateTime openedAt,
    required DateTime heldSince,
    int? seenVersion,
    bool? replyUnseen,
    int? notesReadUpTo,
    int? watchedUpTo,
    _ia2yxasw.PageNotes? notes,
    int? sentUpTo,
    DateTime? droppedAt,
    int? issue,
    String? repository,
    String? notesLineKept,
    List<_iz4ph9l4.DraftGiven>? draftsGiven,
    String? notesLine,
    String? title,
    String? reviewRepository,
    int? reviewPull,
    _i1bp5t7n.WorkWaits? waits,
    DateTime? waitsSince,
  }) = _PageImpl;

  factory Page.fromJson(Map<String, dynamic> jsonSerialization) {
    return Page(
      id: jsonSerialization['id'] as int?,
      projectId: jsonSerialization['projectId'] as int,
      topic: jsonSerialization['topic'] as String,
      chatId: jsonSerialization['chatId'] as int,
      kind: jsonSerialization['kind'] == null
          ? null
          : _intqx8ga.PageKind.fromJson((jsonSerialization['kind'] as String)),
      file: jsonSerialization['file'] as String,
      fileRoot: jsonSerialization['fileRoot'] as String?,
      folder: jsonSerialization['folder'] as String,
      latestVersion: jsonSerialization['latestVersion'] as int,
      openedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['openedAt'],
      ),
      heldSince: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['heldSince'],
      ),
      seenVersion: jsonSerialization['seenVersion'] as int?,
      replyUnseen: jsonSerialization['replyUnseen'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['replyUnseen']),
      notesReadUpTo: jsonSerialization['notesReadUpTo'] as int?,
      watchedUpTo: jsonSerialization['watchedUpTo'] as int?,
      notes: jsonSerialization['notes'] == null
          ? null
          : _ia2yxasw.PageNotes.fromJson(
              (jsonSerialization['notes'] as String),
            ),
      sentUpTo: jsonSerialization['sentUpTo'] as int?,
      droppedAt: jsonSerialization['droppedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['droppedAt']),
      issue: jsonSerialization['issue'] as int?,
      repository: jsonSerialization['repository'] as String?,
      notesLineKept: jsonSerialization['notesLineKept'] as String?,
      draftsGiven: jsonSerialization['draftsGiven'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_iz4ph9l4.DraftGiven>>(
              jsonSerialization['draftsGiven'],
            ),
      notesLine: jsonSerialization['notesLine'] as String?,
      title: jsonSerialization['title'] as String?,
      reviewRepository: jsonSerialization['reviewRepository'] as String?,
      reviewPull: jsonSerialization['reviewPull'] as int?,
      waits: jsonSerialization['waits'] == null
          ? null
          : _i1bp5t7n.WorkWaits.fromJson(
              (jsonSerialization['waits'] as String),
            ),
      waitsSince: jsonSerialization['waitsSince'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['waitsSince']),
    );
  }

  static final t = PageTable();

  static const db = PageRepository._();

  @override
  int? id;

  /// The place of the chat that opened it (S355): its project's id, or,
  /// for a chat in no project, that chat's own id negated, which no
  /// project has. Its topic is that place's.
  int projectId;

  /// Its topic: lowercase letters, digits and -, as `decisions`. Its
  /// questions are the topic's decisions pinned to it, and its notes'
  /// ids are `<topic>/n1`, `<topic>/n2`….
  String topic;

  /// The chat that holds it, whose agent its notes go to and answers
  /// them: the one that opened it, or opened it again last, or the one
  /// a review was given to (S567). 0 while no chat holds it: a PR's
  /// review opened from its row (github-prs/p3 A), yours alone until an
  /// agent joins, its notes given to none. It stays an `int`, as the
  /// wire only grows (startup.md; `tool/wire_check.dart`): an app
  /// before S567 reads it as required, and is sent no page with none.
  /// Every read of who holds a page goes through `PageHolder.holder`.
  int chatId;

  /// A file's page, or a review (S115), which has no file and no
  /// versions.
  _intqx8ga.PageKind kind;

  /// Its file, as its path from its chat's repository's root, or from its
  /// chat's folder in none (S355), as
  /// `design/decisions/index.html`: an HTML file, or a Markdown one, as
  /// `docs/features/threads.md`, which the server draws as a page (S93).
  /// Empty for a review (S115).
  String file;

  /// The folder [file]'s path is from, as it was when its agent opened it
  /// (S845): the top of its worktree, or its chat's folder in no repository of
  /// its project's. It stays, whatever that folder, or a chat that takes the
  /// page, stands in since, and moves with its project's folder alone. Null for
  /// one from before whose chat's folder was gone as the server first read it,
  /// and for a page with no file.
  String? fileRoot;

  /// Its folder, from the data directory: `pages/<place>/<topic>`, its
  /// place as [projectId].
  String folder;

  /// Its latest version's number: `v<N>/` in its folder, 1 as opened, one
  /// more each publish; 0 for a review, which has none (S115).
  int latestVersion;

  /// When its agent opened it, in UTC.
  DateTime openedAt;

  /// When the chat that holds it took it, in UTC: its open, or the last
  /// open that moved it. Its card in that chat stands there.
  DateTime heldSince;

  /// The newest of its versions you looked at (pages.seen with a
  /// version), on every device: 0 for none. It never moves back; the app
  /// outlines what changed since it until you press Seen.
  int seenVersion;

  /// Whether its agent replied in one of its notes' threads, or opened a
  /// note of its own (S333), since the app last showed you the page
  /// (pages.seen). Each note's own mark is its
  /// thread's (pages.read).
  bool replyUnseen;

  /// The number of its thread's latest entry when notes began to keep
  /// their own marks for a reply you haven't read (S63), as 12 for n12:
  /// every reply up to it reads as read. 0 for a page opened since; null
  /// for a row from before, which the server's start fills.
  int? notesReadUpTo;

  /// The number of the latest of your notes and writes its agent was
  /// given, as 3 for n3; 0 for none. Each goes once, to the chat that
  /// holds the page when its delivery starts.
  int watchedUpTo;

  /// How your notes on it and its questions reach its agent (S81): a page
  /// opened before S81 takes them at once.
  _ia2yxasw.PageNotes notes;

  /// The number of the latest of your notes and writes on it that may go
  /// to its agent, as 3 for n3, as Send notes (pages.sendNotes) or a change
  /// of [notes] left it: while they go together, each of yours after it
  /// that its agent wasn't given waits. 0 for none.
  int sentUpTo;

  /// When its agent dropped it, opened by mistake (`ruddr page drop`,
  /// S83), in UTC: it left its chat's pages, with a line there saying so,
  /// and takes no notes, publish or replies from then on; its notes and
  /// versions stay in its folder. Null while its chat holds it.
  DateTime? droppedAt;

  /// An issue's page's issue (S591): its number in [repository]; null for
  /// any other page.
  int? issue;

  /// An issue's page's repository on GitHub (S591), as `owner/name` in
  /// lower case: a project that reads another one from then on has a page
  /// of its own for that one's issue of the same number. Null for any
  /// other page.
  String? repository;

  /// What you left in the place of the line that goes after your notes on it
  /// as they go with an ask, a review's or an issue's (A675; github.md, *The
  /// box holds the ask*): empty once you emptied it, and null while it's the
  /// server's own.
  String? notesLineKept;

  /// The drafts for GitHub on it that its chat's agent has as you left them
  /// (S979): one goes in with your words only while it isn't among them.
  /// Null for none.
  List<_iz4ph9l4.DraftGiven>? draftsGiven;

  /// That line as it goes now, worked out each time the row is sent, never
  /// kept in its table (A675): what you left there, empty where none goes, or
  /// the server's own. Null for a file's page, whose notes go with no ask, and
  /// from a server before A675, which takes none of yours.
  String? notesLine;

  /// Its latest version's `<title>`, read from its folder each time the
  /// row is sent, never kept in its table: null for none.
  String? title;

  /// A review's repository, by its own name, as `rocket-sled`, and its PR's
  /// number, which name it beside others (L752): worked out from the
  /// review each time the row is sent, never kept in its table. A local
  /// branch's has no number; a chat's work's and a team's, which read
  /// several folders, neither. Null for any other page, and from a server
  /// before it.
  String? reviewRepository;

  int? reviewPull;

  /// A review's (S115): why it waits on you, as its row in Code's Work
  /// says it, worked out each time the row is sent, never kept in its
  /// table (A188): its agent asked you to look since you last opened
  /// it, or a note's answer is one you haven't read. Null while nothing
  /// waits, and for a file's page.
  _i1bp5t7n.WorkWaits? waits;

  /// Since when a review has waited on you ([waits]): its agent's ask, or
  /// the oldest answer you haven't read. Null while nothing waits.
  DateTime? waitsSince;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Page]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Page copyWith({
    int? id,
    int? projectId,
    String? topic,
    int? chatId,
    _intqx8ga.PageKind? kind,
    String? file,
    String? fileRoot,
    String? folder,
    int? latestVersion,
    DateTime? openedAt,
    DateTime? heldSince,
    int? seenVersion,
    bool? replyUnseen,
    int? notesReadUpTo,
    int? watchedUpTo,
    _ia2yxasw.PageNotes? notes,
    int? sentUpTo,
    DateTime? droppedAt = const _is.$UndefinedDateTime(),
    int? issue,
    String? repository,
    String? notesLineKept,
    List<_iz4ph9l4.DraftGiven>? draftsGiven =
        const _is.$UndefinedList<_iz4ph9l4.DraftGiven>(),
    String? notesLine,
    String? title,
    String? reviewRepository,
    int? reviewPull,
    _i1bp5t7n.WorkWaits? waits,
    DateTime? waitsSince = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Page',
      if (id != null) 'id': id,
      'projectId': projectId,
      'topic': topic,
      'chatId': chatId,
      'kind': kind.toJson(),
      'file': file,
      if (fileRoot != null) 'fileRoot': fileRoot,
      'folder': folder,
      'latestVersion': latestVersion,
      'openedAt': openedAt.toJson(),
      'heldSince': heldSince.toJson(),
      'seenVersion': seenVersion,
      'replyUnseen': replyUnseen,
      if (notesReadUpTo != null) 'notesReadUpTo': notesReadUpTo,
      'watchedUpTo': watchedUpTo,
      'notes': notes.toJson(),
      'sentUpTo': sentUpTo,
      if (droppedAt != null) 'droppedAt': droppedAt?.toJson(),
      if (issue != null) 'issue': issue,
      if (repository != null) 'repository': repository,
      if (notesLineKept != null) 'notesLineKept': notesLineKept,
      if (draftsGiven != null)
        'draftsGiven': draftsGiven?.toJson(valueToJson: (v) => v.toJson()),
      if (notesLine != null) 'notesLine': notesLine,
      if (title != null) 'title': title,
      if (reviewRepository != null) 'reviewRepository': reviewRepository,
      if (reviewPull != null) 'reviewPull': reviewPull,
      if (waits != null) 'waits': waits?.toJson(),
      if (waitsSince != null) 'waitsSince': waitsSince?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Page',
      if (id != null) 'id': id,
      'projectId': projectId,
      'topic': topic,
      'chatId': chatId,
      'kind': kind.toJson(),
      'file': file,
      'folder': folder,
      'latestVersion': latestVersion,
      'openedAt': openedAt.toJson(),
      'heldSince': heldSince.toJson(),
      'seenVersion': seenVersion,
      'replyUnseen': replyUnseen,
      'watchedUpTo': watchedUpTo,
      'notes': notes.toJson(),
      'sentUpTo': sentUpTo,
      if (droppedAt != null) 'droppedAt': droppedAt?.toJson(),
      if (issue != null) 'issue': issue,
      if (repository != null) 'repository': repository,
      if (notesLine != null) 'notesLine': notesLine,
      if (title != null) 'title': title,
      if (reviewRepository != null) 'reviewRepository': reviewRepository,
      if (reviewPull != null) 'reviewPull': reviewPull,
      if (waits != null) 'waits': waits?.toJson(),
      if (waitsSince != null) 'waitsSince': waitsSince?.toJson(),
    };
  }

  static PageInclude include() {
    return PageInclude._();
  }

  static PageIncludeList includeList({
    _is.WhereExpressionBuilder<PageTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PageTable>? orderBy,
    _is.OrderByListBuilder<PageTable>? orderByList,
    PageInclude? include,
  }) {
    return PageIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Page.t),
      orderByList: orderByList?.call(Page.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _PageImpl extends Page {
  _PageImpl({
    int? id,
    required int projectId,
    required String topic,
    required int chatId,
    _intqx8ga.PageKind? kind,
    required String file,
    String? fileRoot,
    required String folder,
    required int latestVersion,
    required DateTime openedAt,
    required DateTime heldSince,
    int? seenVersion,
    bool? replyUnseen,
    int? notesReadUpTo,
    int? watchedUpTo,
    _ia2yxasw.PageNotes? notes,
    int? sentUpTo,
    DateTime? droppedAt,
    int? issue,
    String? repository,
    String? notesLineKept,
    List<_iz4ph9l4.DraftGiven>? draftsGiven,
    String? notesLine,
    String? title,
    String? reviewRepository,
    int? reviewPull,
    _i1bp5t7n.WorkWaits? waits,
    DateTime? waitsSince,
  }) : super._(
         id: id,
         projectId: projectId,
         topic: topic,
         chatId: chatId,
         kind: kind,
         file: file,
         fileRoot: fileRoot,
         folder: folder,
         latestVersion: latestVersion,
         openedAt: openedAt,
         heldSince: heldSince,
         seenVersion: seenVersion,
         replyUnseen: replyUnseen,
         notesReadUpTo: notesReadUpTo,
         watchedUpTo: watchedUpTo,
         notes: notes,
         sentUpTo: sentUpTo,
         droppedAt: droppedAt,
         issue: issue,
         repository: repository,
         notesLineKept: notesLineKept,
         draftsGiven: draftsGiven,
         notesLine: notesLine,
         title: title,
         reviewRepository: reviewRepository,
         reviewPull: reviewPull,
         waits: waits,
         waitsSince: waitsSince,
       );

  /// Returns a shallow copy of this [Page]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  Page copyWith({
    Object? id = _Undefined,
    int? projectId,
    String? topic,
    int? chatId,
    _intqx8ga.PageKind? kind,
    String? file,
    Object? fileRoot = _Undefined,
    String? folder,
    int? latestVersion,
    DateTime? openedAt,
    DateTime? heldSince,
    int? seenVersion,
    bool? replyUnseen,
    Object? notesReadUpTo = _Undefined,
    int? watchedUpTo,
    _ia2yxasw.PageNotes? notes,
    int? sentUpTo,
    DateTime? droppedAt = const _is.$UndefinedDateTime(),
    Object? issue = _Undefined,
    Object? repository = _Undefined,
    Object? notesLineKept = _Undefined,
    List<_iz4ph9l4.DraftGiven>? draftsGiven =
        const _is.$UndefinedList<_iz4ph9l4.DraftGiven>(),
    Object? notesLine = _Undefined,
    Object? title = _Undefined,
    Object? reviewRepository = _Undefined,
    Object? reviewPull = _Undefined,
    Object? waits = _Undefined,
    DateTime? waitsSince = const _is.$UndefinedDateTime(),
  }) {
    return Page(
      id: id is int? ? id : this.id,
      projectId: projectId ?? this.projectId,
      topic: topic ?? this.topic,
      chatId: chatId ?? this.chatId,
      kind: kind ?? this.kind,
      file: file ?? this.file,
      fileRoot: fileRoot is String? ? fileRoot : this.fileRoot,
      folder: folder ?? this.folder,
      latestVersion: latestVersion ?? this.latestVersion,
      openedAt: openedAt ?? this.openedAt,
      heldSince: heldSince ?? this.heldSince,
      seenVersion: seenVersion ?? this.seenVersion,
      replyUnseen: replyUnseen ?? this.replyUnseen,
      notesReadUpTo: notesReadUpTo is int? ? notesReadUpTo : this.notesReadUpTo,
      watchedUpTo: watchedUpTo ?? this.watchedUpTo,
      notes: notes ?? this.notes,
      sentUpTo: sentUpTo ?? this.sentUpTo,
      droppedAt: droppedAt is _is.UndefinedSentinel
          ? this.droppedAt
          : droppedAt,
      issue: issue is int? ? issue : this.issue,
      repository: repository is String? ? repository : this.repository,
      notesLineKept: notesLineKept is String?
          ? notesLineKept
          : this.notesLineKept,
      draftsGiven: draftsGiven is _is.UndefinedSentinel
          ? this.draftsGiven?.map((e0) => e0.copyWith()).toList()
          : draftsGiven,
      notesLine: notesLine is String? ? notesLine : this.notesLine,
      title: title is String? ? title : this.title,
      reviewRepository: reviewRepository is String?
          ? reviewRepository
          : this.reviewRepository,
      reviewPull: reviewPull is int? ? reviewPull : this.reviewPull,
      waits: waits is _i1bp5t7n.WorkWaits? ? waits : this.waits,
      waitsSince: waitsSince is _is.UndefinedSentinel
          ? this.waitsSince
          : waitsSince,
    );
  }
}

class PageUpdateTable extends _is.UpdateTable<PageTable> {
  PageUpdateTable(super.table);

  _is.ColumnValue<int, int> projectId(int value) => _is.ColumnValue(
    table.projectId,
    value,
  );

  _is.ColumnValue<String, String> topic(String value) => _is.ColumnValue(
    table.topic,
    value,
  );

  _is.ColumnValue<int, int> chatId(int value) => _is.ColumnValue(
    table.chatId,
    value,
  );

  _is.ColumnValue<_intqx8ga.PageKind, _intqx8ga.PageKind> kind(
    _intqx8ga.PageKind value,
  ) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<String, String> file(String value) => _is.ColumnValue(
    table.file,
    value,
  );

  _is.ColumnValue<String, String> fileRoot(String? value) => _is.ColumnValue(
    table.fileRoot,
    value,
  );

  _is.ColumnValue<String, String> folder(String value) => _is.ColumnValue(
    table.folder,
    value,
  );

  _is.ColumnValue<int, int> latestVersion(int value) => _is.ColumnValue(
    table.latestVersion,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> openedAt(DateTime value) =>
      _is.ColumnValue(
        table.openedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> heldSince(DateTime value) =>
      _is.ColumnValue(
        table.heldSince,
        value,
      );

  _is.ColumnValue<int, int> seenVersion(int value) => _is.ColumnValue(
    table.seenVersion,
    value,
  );

  _is.ColumnValue<bool, bool> replyUnseen(bool value) => _is.ColumnValue(
    table.replyUnseen,
    value,
  );

  _is.ColumnValue<int, int> notesReadUpTo(int? value) => _is.ColumnValue(
    table.notesReadUpTo,
    value,
  );

  _is.ColumnValue<int, int> watchedUpTo(int value) => _is.ColumnValue(
    table.watchedUpTo,
    value,
  );

  _is.ColumnValue<_ia2yxasw.PageNotes, _ia2yxasw.PageNotes> notes(
    _ia2yxasw.PageNotes value,
  ) => _is.ColumnValue(
    table.notes,
    value,
  );

  _is.ColumnValue<int, int> sentUpTo(int value) => _is.ColumnValue(
    table.sentUpTo,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> droppedAt(DateTime? value) =>
      _is.ColumnValue(
        table.droppedAt,
        value,
      );

  _is.ColumnValue<int, int> issue(int? value) => _is.ColumnValue(
    table.issue,
    value,
  );

  _is.ColumnValue<String, String> repository(String? value) => _is.ColumnValue(
    table.repository,
    value,
  );

  _is.ColumnValue<String, String> notesLineKept(String? value) =>
      _is.ColumnValue(
        table.notesLineKept,
        value,
      );

  _is.ColumnValue<List<_iz4ph9l4.DraftGiven>, List<_iz4ph9l4.DraftGiven>>
  draftsGiven(List<_iz4ph9l4.DraftGiven>? value) => _is.ColumnValue(
    table.draftsGiven,
    value,
  );
}

class PageTable extends _is.Table<int?> {
  PageTable({super.tableRelation}) : super(tableName: 'page') {
    updateTable = PageUpdateTable(this);
    projectId = _is.ColumnInt(
      'projectId',
      this,
    );
    topic = _is.ColumnString(
      'topic',
      this,
    );
    chatId = _is.ColumnInt(
      'chatId',
      this,
    );
    kind = _is.ColumnEnum(
      'kind',
      this,
      _is.EnumSerialization.byName,
      hasDefault: true,
    );
    file = _is.ColumnString(
      'file',
      this,
    );
    fileRoot = _is.ColumnString(
      'fileRoot',
      this,
    );
    folder = _is.ColumnString(
      'folder',
      this,
    );
    latestVersion = _is.ColumnInt(
      'latestVersion',
      this,
    );
    openedAt = _is.ColumnDateTime(
      'openedAt',
      this,
    );
    heldSince = _is.ColumnDateTime(
      'heldSince',
      this,
    );
    seenVersion = _is.ColumnInt(
      'seenVersion',
      this,
      hasDefault: true,
    );
    replyUnseen = _is.ColumnBool(
      'replyUnseen',
      this,
      hasDefault: true,
    );
    notesReadUpTo = _is.ColumnInt(
      'notesReadUpTo',
      this,
    );
    watchedUpTo = _is.ColumnInt(
      'watchedUpTo',
      this,
      hasDefault: true,
    );
    notes = _is.ColumnEnum(
      'notes',
      this,
      _is.EnumSerialization.byName,
      hasDefault: true,
    );
    sentUpTo = _is.ColumnInt(
      'sentUpTo',
      this,
      hasDefault: true,
    );
    droppedAt = _is.ColumnDateTime(
      'droppedAt',
      this,
    );
    issue = _is.ColumnInt(
      'issue',
      this,
    );
    repository = _is.ColumnString(
      'repository',
      this,
    );
    notesLineKept = _is.ColumnString(
      'notesLineKept',
      this,
    );
    draftsGiven = _is.ColumnSerializable<List<_iz4ph9l4.DraftGiven>>(
      'draftsGiven',
      this,
    );
  }

  late final PageUpdateTable updateTable;

  /// The place of the chat that opened it (S355): its project's id, or,
  /// for a chat in no project, that chat's own id negated, which no
  /// project has. Its topic is that place's.
  late final _is.ColumnInt projectId;

  /// Its topic: lowercase letters, digits and -, as `decisions`. Its
  /// questions are the topic's decisions pinned to it, and its notes'
  /// ids are `<topic>/n1`, `<topic>/n2`….
  late final _is.ColumnString topic;

  /// The chat that holds it, whose agent its notes go to and answers
  /// them: the one that opened it, or opened it again last, or the one
  /// a review was given to (S567). 0 while no chat holds it: a PR's
  /// review opened from its row (github-prs/p3 A), yours alone until an
  /// agent joins, its notes given to none. It stays an `int`, as the
  /// wire only grows (startup.md; `tool/wire_check.dart`): an app
  /// before S567 reads it as required, and is sent no page with none.
  /// Every read of who holds a page goes through `PageHolder.holder`.
  late final _is.ColumnInt chatId;

  /// A file's page, or a review (S115), which has no file and no
  /// versions.
  late final _is.ColumnEnum<_intqx8ga.PageKind> kind;

  /// Its file, as its path from its chat's repository's root, or from its
  /// chat's folder in none (S355), as
  /// `design/decisions/index.html`: an HTML file, or a Markdown one, as
  /// `docs/features/threads.md`, which the server draws as a page (S93).
  /// Empty for a review (S115).
  late final _is.ColumnString file;

  /// The folder [file]'s path is from, as it was when its agent opened it
  /// (S845): the top of its worktree, or its chat's folder in no repository of
  /// its project's. It stays, whatever that folder, or a chat that takes the
  /// page, stands in since, and moves with its project's folder alone. Null for
  /// one from before whose chat's folder was gone as the server first read it,
  /// and for a page with no file.
  late final _is.ColumnString fileRoot;

  /// Its folder, from the data directory: `pages/<place>/<topic>`, its
  /// place as [projectId].
  late final _is.ColumnString folder;

  /// Its latest version's number: `v<N>/` in its folder, 1 as opened, one
  /// more each publish; 0 for a review, which has none (S115).
  late final _is.ColumnInt latestVersion;

  /// When its agent opened it, in UTC.
  late final _is.ColumnDateTime openedAt;

  /// When the chat that holds it took it, in UTC: its open, or the last
  /// open that moved it. Its card in that chat stands there.
  late final _is.ColumnDateTime heldSince;

  /// The newest of its versions you looked at (pages.seen with a
  /// version), on every device: 0 for none. It never moves back; the app
  /// outlines what changed since it until you press Seen.
  late final _is.ColumnInt seenVersion;

  /// Whether its agent replied in one of its notes' threads, or opened a
  /// note of its own (S333), since the app last showed you the page
  /// (pages.seen). Each note's own mark is its
  /// thread's (pages.read).
  late final _is.ColumnBool replyUnseen;

  /// The number of its thread's latest entry when notes began to keep
  /// their own marks for a reply you haven't read (S63), as 12 for n12:
  /// every reply up to it reads as read. 0 for a page opened since; null
  /// for a row from before, which the server's start fills.
  late final _is.ColumnInt notesReadUpTo;

  /// The number of the latest of your notes and writes its agent was
  /// given, as 3 for n3; 0 for none. Each goes once, to the chat that
  /// holds the page when its delivery starts.
  late final _is.ColumnInt watchedUpTo;

  /// How your notes on it and its questions reach its agent (S81): a page
  /// opened before S81 takes them at once.
  late final _is.ColumnEnum<_ia2yxasw.PageNotes> notes;

  /// The number of the latest of your notes and writes on it that may go
  /// to its agent, as 3 for n3, as Send notes (pages.sendNotes) or a change
  /// of [notes] left it: while they go together, each of yours after it
  /// that its agent wasn't given waits. 0 for none.
  late final _is.ColumnInt sentUpTo;

  /// When its agent dropped it, opened by mistake (`ruddr page drop`,
  /// S83), in UTC: it left its chat's pages, with a line there saying so,
  /// and takes no notes, publish or replies from then on; its notes and
  /// versions stay in its folder. Null while its chat holds it.
  late final _is.ColumnDateTime droppedAt;

  /// An issue's page's issue (S591): its number in [repository]; null for
  /// any other page.
  late final _is.ColumnInt issue;

  /// An issue's page's repository on GitHub (S591), as `owner/name` in
  /// lower case: a project that reads another one from then on has a page
  /// of its own for that one's issue of the same number. Null for any
  /// other page.
  late final _is.ColumnString repository;

  /// What you left in the place of the line that goes after your notes on it
  /// as they go with an ask, a review's or an issue's (A675; github.md, *The
  /// box holds the ask*): empty once you emptied it, and null while it's the
  /// server's own.
  late final _is.ColumnString notesLineKept;

  /// The drafts for GitHub on it that its chat's agent has as you left them
  /// (S979): one goes in with your words only while it isn't among them.
  /// Null for none.
  late final _is.ColumnSerializable<List<_iz4ph9l4.DraftGiven>> draftsGiven;

  @override
  List<_is.Column> get columns => [
    id,
    projectId,
    topic,
    chatId,
    kind,
    file,
    fileRoot,
    folder,
    latestVersion,
    openedAt,
    heldSince,
    seenVersion,
    replyUnseen,
    notesReadUpTo,
    watchedUpTo,
    notes,
    sentUpTo,
    droppedAt,
    issue,
    repository,
    notesLineKept,
    draftsGiven,
  ];
}

class PageInclude extends _is.IncludeObject {
  PageInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => Page.t;
}

class PageIncludeList extends _is.IncludeList {
  PageIncludeList._({
    _is.WhereExpressionBuilder<PageTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Page.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Page.t;
}

class PageRepository {
  const PageRepository._();

  /// Returns a list of [Page]s matching the given query parameters.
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
  Future<List<Page>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PageTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PageTable>? orderBy,
    _is.OrderByListBuilder<PageTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Page>(
      where: where?.call(Page.t),
      orderBy: orderBy?.call(Page.t),
      orderByList: orderByList?.call(Page.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [Page]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `Page.t`.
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
  _ida.Stream<List<Page>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PageTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PageTable>? orderBy,
    _is.OrderByListBuilder<PageTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<Page>(
      where: where?.call(Page.t),
      orderBy: orderBy?.call(Page.t),
      orderByList: orderByList?.call(Page.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [Page] matching the given query parameters.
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
  Future<Page?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PageTable>? where,
    int? offset,
    _is.OrderByBuilder<PageTable>? orderBy,
    _is.OrderByListBuilder<PageTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Page>(
      where: where?.call(Page.t),
      orderBy: orderBy?.call(Page.t),
      orderByList: orderByList?.call(Page.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Page] by its [id] or null if no such row exists.
  Future<Page?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Page>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Page]s in the list and returns the inserted rows.
  ///
  /// The returned [Page]s will have their `id` fields set.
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
  Future<List<Page>> insert(
    _is.DatabaseSession session,
    List<Page> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Page>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Page] and returns the inserted row.
  ///
  /// The returned [Page] will have its `id` field set.
  Future<Page> insertRow(
    _is.DatabaseSession session,
    Page row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Page>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Page]s in the list and returns the resulting rows.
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
  /// The returned [Page]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Page>> upsert(
    _is.DatabaseSession session,
    List<Page> rows, {
    required _is.ColumnSelections<PageTable> conflictColumns,
    _is.ColumnSelections<PageTable>? updateColumns,
    _is.WhereExpressionBuilder<PageTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Page>(
      rows,
      conflictColumns: conflictColumns(Page.t),
      updateColumns: updateColumns?.call(Page.t),
      updateWhere: updateWhere?.call(Page.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Page] and returns the resulting row.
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
  /// The returned [Page] will have its `id` field set.
  Future<Page?> upsertRow(
    _is.DatabaseSession session,
    Page row, {
    required _is.ColumnSelections<PageTable> conflictColumns,
    _is.ColumnSelections<PageTable>? updateColumns,
    _is.WhereExpressionBuilder<PageTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Page>(
      row,
      conflictColumns: conflictColumns(Page.t),
      updateColumns: updateColumns?.call(Page.t),
      updateWhere: updateWhere?.call(Page.t),
      transaction: transaction,
    );
  }

  /// Updates all [Page]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Page>> update(
    _is.DatabaseSession session,
    List<Page> rows, {
    _is.ColumnSelections<PageTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Page>(
      rows,
      columns: columns?.call(Page.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Page]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Page> updateRow(
    _is.DatabaseSession session,
    Page row, {
    _is.ColumnSelections<PageTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Page>(
      row,
      columns: columns?.call(Page.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Page] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Page?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<PageUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Page>(
      id,
      columnValues: columnValues(Page.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Page]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Page>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<PageUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<PageTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PageTable>? orderBy,
    _is.OrderByListBuilder<PageTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Page>(
      columnValues: columnValues(Page.t.updateTable),
      where: where(Page.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Page.t),
      orderByList: orderByList?.call(Page.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Page]s in the list and returns the deleted rows.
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
  Future<List<Page>> delete(
    _is.DatabaseSession session,
    List<Page> rows, {
    _is.OrderByBuilder<PageTable>? orderBy,
    _is.OrderByListBuilder<PageTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Page>(
      rows,
      orderBy: orderBy?.call(Page.t),
      orderByList: orderByList?.call(Page.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Page].
  Future<Page> deleteRow(
    _is.DatabaseSession session,
    Page row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Page>(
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
  Future<List<Page>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PageTable> where,
    _is.OrderByBuilder<PageTable>? orderBy,
    _is.OrderByListBuilder<PageTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Page>(
      where: where(Page.t),
      orderBy: orderBy?.call(Page.t),
      orderByList: orderByList?.call(Page.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PageTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Page>(
      where: where?.call(Page.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Page] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PageTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Page>(
      where: where(Page.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
