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
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../github/unposted_kind.dart' as _i8gvwspb;
import '../github/unposted_state.dart' as _iby7pgxx;

/// A PR or an issue that holds something of yours to post on GitHub
/// (S709; github.md, *What you haven't posted*): one row for each, whatever
/// waits there.
abstract class UnpostedRow
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  UnpostedRow._({
    required this.key,
    required this.kind,
    this.projectId,
    required this.repository,
    required this.number,
    required this.title,
    required this.author,
    required this.avatarUrl,
    required this.byYou,
    required this.state,
    required this.posts,
    this.pageId,
    required this.comments,
    required this.replies,
    required this.summary,
    required this.begun,
    this.begunComments,
    required this.words,
    this.writtenAt,
    this.byChatId,
    this.by,
    required this.inBox,
    this.comment,
  });

  factory UnpostedRow({
    required String key,
    required _i8gvwspb.UnpostedKind kind,
    int? projectId,
    required String repository,
    required int number,
    required String title,
    required String author,
    required String avatarUrl,
    required bool byYou,
    required _iby7pgxx.UnpostedState state,
    required bool posts,
    int? pageId,
    required int comments,
    required int replies,
    required bool summary,
    required bool begun,
    int? begunComments,
    required String words,
    DateTime? writtenAt,
    int? byChatId,
    String? by,
    required bool inBox,
    bool? comment,
  }) = _UnpostedRowImpl;

  factory UnpostedRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return UnpostedRow(
      key: jsonSerialization['key'] as String,
      kind: _i8gvwspb.UnpostedKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      projectId: jsonSerialization['projectId'] as int?,
      repository: jsonSerialization['repository'] as String,
      number: jsonSerialization['number'] as int,
      title: jsonSerialization['title'] as String,
      author: jsonSerialization['author'] as String,
      avatarUrl: jsonSerialization['avatarUrl'] as String,
      byYou: _isc.BoolJsonExtension.fromJson(jsonSerialization['byYou']),
      state: _iby7pgxx.UnpostedState.fromJson(
        (jsonSerialization['state'] as String),
      ),
      posts: _isc.BoolJsonExtension.fromJson(jsonSerialization['posts']),
      pageId: jsonSerialization['pageId'] as int?,
      comments: jsonSerialization['comments'] as int,
      replies: jsonSerialization['replies'] as int,
      summary: _isc.BoolJsonExtension.fromJson(jsonSerialization['summary']),
      begun: _isc.BoolJsonExtension.fromJson(jsonSerialization['begun']),
      begunComments: jsonSerialization['begunComments'] as int?,
      words: jsonSerialization['words'] as String,
      writtenAt: jsonSerialization['writtenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['writtenAt']),
      byChatId: jsonSerialization['byChatId'] as int?,
      by: jsonSerialization['by'] as String?,
      inBox: _isc.BoolJsonExtension.fromJson(jsonSerialization['inBox']),
      comment: jsonSerialization['comment'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['comment']),
    );
  }

  /// Its own, the same for as long as something waits there; two projects
  /// on one repository have one each. Never read into: it's what
  /// `unposted.drop` takes.
  String key;

  _i8gvwspb.UnpostedKind kind;

  /// Its project. Null for a chat's in no project, which can open neither a
  /// review nor an issue today (S355).
  int? projectId;

  /// The repository it was written for, `owner/name`, whichever its project
  /// reads now (S673): compared in lower case, as GitHub does.
  String repository;

  /// The PR's or the issue's number in it.
  int number;

  /// GitHub's title, its Markdown code spans kept, and its author's login
  /// and the address of their avatar; blank where nothing kept has them, as
  /// for a reply kept before S709 to an issue closed since.
  String title;

  String author;

  String avatarUrl;

  /// Whether you opened it.
  bool byYou;

  _iby7pgxx.UnpostedState state;

  /// Whether Post would take it now: false for a review that closed with its
  /// PR; true for a reply to a closed issue, and for a [comment], which
  /// GitHub takes.
  bool posts;

  /// The review's page, which holds what's kept here; null for a review
  /// begun on GitHub alone, one whose agent dropped it, and for a reply.
  int? pageId;

  /// What's kept here of a review: its comments on lines, its replies in
  /// GitHub's threads, and whether it has a summary. None of a reply's.
  int comments;

  int replies;

  bool summary;

  /// Whether a review of yours is begun there on GitHub, unsubmitted, as
  /// the project's PRs were last read.
  bool begun;

  /// How many comments that one holds, where a read told it; null else.
  int? begunComments;

  /// The newest words kept here, at most their first 200 characters,
  /// Markdown as written; blank for a review begun on GitHub alone.
  String words;

  /// When those were written; null for a review begun on GitHub alone.
  DateTime? writtenAt;

  /// The chat whose agent drafted all that waits there, and its name; null
  /// once any of it is yours, or another chat's. The name is null too once
  /// the chat is deleted.
  int? byChatId;

  String? by;

  /// Whether the reply, or the [comment], is still in the issue's box, or the
  /// PR's, on its Reply side: newer than the one kept, or alone.
  /// `issues.replyFromBox` keeps it as the reply, for Post.
  bool inBox;

  /// Whether your comment in the PR's Conversation waits (A784), with the
  /// review or alone: `issues.post` sends it, by the PR's number, and never
  /// Post review. Null from a server before A784.
  bool? comment;

  /// Returns a shallow copy of this [UnpostedRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  UnpostedRow copyWith({
    String? key,
    _i8gvwspb.UnpostedKind? kind,
    int? projectId,
    String? repository,
    int? number,
    String? title,
    String? author,
    String? avatarUrl,
    bool? byYou,
    _iby7pgxx.UnpostedState? state,
    bool? posts,
    int? pageId,
    int? comments,
    int? replies,
    bool? summary,
    bool? begun,
    int? begunComments,
    String? words,
    DateTime? writtenAt = const _isc.$UndefinedDateTime(),
    int? byChatId,
    String? by,
    bool? inBox,
    bool? comment,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'UnpostedRow',
      'key': key,
      'kind': kind.toJson(),
      if (projectId != null) 'projectId': projectId,
      'repository': repository,
      'number': number,
      'title': title,
      'author': author,
      'avatarUrl': avatarUrl,
      'byYou': byYou,
      'state': state.toJson(),
      'posts': posts,
      if (pageId != null) 'pageId': pageId,
      'comments': comments,
      'replies': replies,
      'summary': summary,
      'begun': begun,
      if (begunComments != null) 'begunComments': begunComments,
      'words': words,
      if (writtenAt != null) 'writtenAt': writtenAt?.toJson(),
      if (byChatId != null) 'byChatId': byChatId,
      if (by != null) 'by': by,
      'inBox': inBox,
      if (comment != null) 'comment': comment,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'UnpostedRow',
      'key': key,
      'kind': kind.toJson(),
      if (projectId != null) 'projectId': projectId,
      'repository': repository,
      'number': number,
      'title': title,
      'author': author,
      'avatarUrl': avatarUrl,
      'byYou': byYou,
      'state': state.toJson(),
      'posts': posts,
      if (pageId != null) 'pageId': pageId,
      'comments': comments,
      'replies': replies,
      'summary': summary,
      'begun': begun,
      if (begunComments != null) 'begunComments': begunComments,
      'words': words,
      if (writtenAt != null) 'writtenAt': writtenAt?.toJson(),
      if (byChatId != null) 'byChatId': byChatId,
      if (by != null) 'by': by,
      'inBox': inBox,
      if (comment != null) 'comment': comment,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UnpostedRowImpl extends UnpostedRow {
  _UnpostedRowImpl({
    required String key,
    required _i8gvwspb.UnpostedKind kind,
    int? projectId,
    required String repository,
    required int number,
    required String title,
    required String author,
    required String avatarUrl,
    required bool byYou,
    required _iby7pgxx.UnpostedState state,
    required bool posts,
    int? pageId,
    required int comments,
    required int replies,
    required bool summary,
    required bool begun,
    int? begunComments,
    required String words,
    DateTime? writtenAt,
    int? byChatId,
    String? by,
    required bool inBox,
    bool? comment,
  }) : super._(
         key: key,
         kind: kind,
         projectId: projectId,
         repository: repository,
         number: number,
         title: title,
         author: author,
         avatarUrl: avatarUrl,
         byYou: byYou,
         state: state,
         posts: posts,
         pageId: pageId,
         comments: comments,
         replies: replies,
         summary: summary,
         begun: begun,
         begunComments: begunComments,
         words: words,
         writtenAt: writtenAt,
         byChatId: byChatId,
         by: by,
         inBox: inBox,
         comment: comment,
       );

  /// Returns a shallow copy of this [UnpostedRow]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  UnpostedRow copyWith({
    String? key,
    _i8gvwspb.UnpostedKind? kind,
    Object? projectId = _Undefined,
    String? repository,
    int? number,
    String? title,
    String? author,
    String? avatarUrl,
    bool? byYou,
    _iby7pgxx.UnpostedState? state,
    bool? posts,
    Object? pageId = _Undefined,
    int? comments,
    int? replies,
    bool? summary,
    bool? begun,
    Object? begunComments = _Undefined,
    String? words,
    DateTime? writtenAt = const _isc.$UndefinedDateTime(),
    Object? byChatId = _Undefined,
    Object? by = _Undefined,
    bool? inBox,
    Object? comment = _Undefined,
  }) {
    return UnpostedRow(
      key: key ?? this.key,
      kind: kind ?? this.kind,
      projectId: projectId is int? ? projectId : this.projectId,
      repository: repository ?? this.repository,
      number: number ?? this.number,
      title: title ?? this.title,
      author: author ?? this.author,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      byYou: byYou ?? this.byYou,
      state: state ?? this.state,
      posts: posts ?? this.posts,
      pageId: pageId is int? ? pageId : this.pageId,
      comments: comments ?? this.comments,
      replies: replies ?? this.replies,
      summary: summary ?? this.summary,
      begun: begun ?? this.begun,
      begunComments: begunComments is int? ? begunComments : this.begunComments,
      words: words ?? this.words,
      writtenAt: writtenAt is _isc.UndefinedSentinel
          ? this.writtenAt
          : writtenAt,
      byChatId: byChatId is int? ? byChatId : this.byChatId,
      by: by is String? ? by : this.by,
      inBox: inBox ?? this.inBox,
      comment: comment is bool? ? comment : this.comment,
    );
  }
}
