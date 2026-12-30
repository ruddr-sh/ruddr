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
import '../chats/model/chat_review.dart' as _iuqrv5tz;
import '../reviews/review_box.dart' as _iag1cq9h;
import '../reviews/review_close.dart' as _ih3kk91s;
import '../reviews/review_source.dart' as _ip9be2jv;

/// A review's row (S115; SPEC §27; review.md, Built in Ruddr), beside its
/// page, a page of the review kind: what it reads and where, the commits
/// its changes run between, and the head you last looked at. Its files,
/// commits and changes are read from git each time its head moves, never
/// kept; its marks are its `review_mark` rows. A chat's work reads its
/// folders, its `review_folder` rows (S130), from the first of which
/// this row's branch, base and heads were taken.
abstract class Review implements _is.TableRow<int?>, _is.ProtocolSerialization {
  Review._({
    this.id,
    required this.pageId,
    required this.source,
    required this.folder,
    required this.branch,
    required this.baseBranch,
    this.repository,
    this.baseRef,
    this.uncommitted,
    this.url,
    this.title,
    this.worktree,
    required this.base,
    required this.head,
    this.seenHead,
    this.seenAt,
    this.askedAt,
    this.openedAt,
    this.closed,
    this.pullClosedAt,
    _iag1cq9h.ReviewBox? box,
    this.card,
    this.ask,
    this.reviewerChatId,
    this.givenBefore,
    this.cardEnds,
    this.author,
    this.avatarUrl,
    this.association,
    this.byYou,
    this.gitHubSeenAt,
  }) : box = box ?? _iag1cq9h.ReviewBox.note;

  factory Review({
    int? id,
    required int pageId,
    required _ip9be2jv.ReviewSource source,
    required String folder,
    required String branch,
    required String baseBranch,
    String? repository,
    String? baseRef,
    String? uncommitted,
    String? url,
    String? title,
    String? worktree,
    required String base,
    required String head,
    String? seenHead,
    DateTime? seenAt,
    DateTime? askedAt,
    DateTime? openedAt,
    _ih3kk91s.ReviewClose? closed,
    DateTime? pullClosedAt,
    _iag1cq9h.ReviewBox? box,
    _iuqrv5tz.ChatReview? card,
    String? ask,
    int? reviewerChatId,
    int? givenBefore,
    String? cardEnds,
    String? author,
    String? avatarUrl,
    String? association,
    bool? byYou,
    DateTime? gitHubSeenAt,
  }) = _ReviewImpl;

  factory Review.fromJson(Map<String, dynamic> jsonSerialization) {
    return Review(
      id: jsonSerialization['id'] as int?,
      pageId: jsonSerialization['pageId'] as int,
      source: _ip9be2jv.ReviewSource.fromJson(
        (jsonSerialization['source'] as String),
      ),
      folder: jsonSerialization['folder'] as String,
      branch: jsonSerialization['branch'] as String,
      baseBranch: jsonSerialization['baseBranch'] as String,
      repository: jsonSerialization['repository'] as String?,
      baseRef: jsonSerialization['baseRef'] as String?,
      uncommitted: jsonSerialization['uncommitted'] as String?,
      url: jsonSerialization['url'] as String?,
      title: jsonSerialization['title'] as String?,
      worktree: jsonSerialization['worktree'] as String?,
      base: jsonSerialization['base'] as String,
      head: jsonSerialization['head'] as String,
      seenHead: jsonSerialization['seenHead'] as String?,
      seenAt: jsonSerialization['seenAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['seenAt']),
      askedAt: jsonSerialization['askedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['askedAt']),
      openedAt: jsonSerialization['openedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['openedAt']),
      closed: jsonSerialization['closed'] == null
          ? null
          : _ih3kk91s.ReviewClose.fromJson(
              (jsonSerialization['closed'] as String),
            ),
      pullClosedAt: jsonSerialization['pullClosedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['pullClosedAt'],
            ),
      box: jsonSerialization['box'] == null
          ? null
          : _iag1cq9h.ReviewBox.fromJson((jsonSerialization['box'] as String)),
      card: jsonSerialization['card'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_iuqrv5tz.ChatReview>(
              jsonSerialization['card'],
            ),
      ask: jsonSerialization['ask'] as String?,
      reviewerChatId: jsonSerialization['reviewerChatId'] as int?,
      givenBefore: jsonSerialization['givenBefore'] as int?,
      cardEnds: jsonSerialization['cardEnds'] as String?,
      author: jsonSerialization['author'] as String?,
      avatarUrl: jsonSerialization['avatarUrl'] as String?,
      association: jsonSerialization['association'] as String?,
      byYou: jsonSerialization['byYou'] == null
          ? null
          : _is.BoolJsonExtension.fromJson(jsonSerialization['byYou']),
      gitHubSeenAt: jsonSerialization['gitHubSeenAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(
              jsonSerialization['gitHubSeenAt'],
            ),
    );
  }

  static final t = ReviewTable();

  static const db = ReviewRepository._();

  @override
  int? id;

  /// Its page's row.
  int pageId;

  _ip9be2jv.ReviewSource source;

  /// The repository's folder it's read in: for a chat's work, the top
  /// of the folder the chat started in, which its folders' paths run
  /// from (S130), where nothing is written; for a PR, the server's
  /// clone of its repository, `reviews/<host>/<owner>/<repository>` in
  /// the data directory; for a local branch (S283), the worktree it's
  /// checked out in, else the server's clone of its repository,
  /// `reviews/local/<key>/<repository>`, which borrows its objects.
  String folder;

  /// The branch it follows: the chat's, the PR's head branch, or the
  /// local one named.
  String branch;

  /// The branch it's against: the repository's default branch, or the
  /// PR's base branch; a local branch's `--base`, as given.
  String baseBranch;

  /// A local branch's repository (S283): its common git folder, which
  /// every worktree of it shares, and which keys it with [branch].
  String? repository;

  /// A local branch's base as `--base` named it, as `upstream/main`,
  /// read again at each read; null for its repository's default
  /// branch, as a chat's work's base is found (L240).
  String? baseRef;

  /// What isn't committed where a local branch is checked out, one
  /// commit over [head] in the server's own store, as a chat's folder's
  /// ([ReviewFolder.uncommitted]); null for nothing, or a branch checked
  /// out nowhere.
  String? uncommitted;

  /// A PR's URL, as `https://github.com/acme/rocket-sled/pull/7`.
  String? url;

  /// A PR's title, as GitHub gives it; a team's, The team's work (S131).
  String? title;

  /// A PR's worktree at its head, in the server's clone's `.ruddr/`,
  /// null until its code came in, which its first read brings (S712); a
  /// local branch's there, while it's checked out nowhere (S283).
  String? worktree;

  /// Where its changes start: the commit where its branch left the one
  /// it's against (their merge base), as GitHub diffs a PR; a PR's head
  /// until its code came in (S712).
  String base;

  /// The commit its branch is at, as last read.
  String head;

  /// The head you last looked at (Seen); null before your first Seen,
  /// while nothing is since your review.
  String? seenHead;

  /// When your Seen last moved a head you looked at (S200): a whole
  /// Seen, or one of its own line alone (S459), a PR's, a local
  /// branch's or what landed on a team's branch. History's flag's time
  /// on that line, and on a folder's or a unit's last seen before S459,
  /// which keep their own since ([ReviewFolder.seenAt],
  /// [ReviewUnit.seenAt]). Null before your first Seen, and for one
  /// before S200.
  DateTime? seenAt;

  /// When its agent last asked you to look at it, with `ruddr review
  /// open` (S130); null for never.
  DateTime? askedAt;

  /// When you last opened it (`reviews.get`), or had it open as its
  /// agent asked (S130); null for never.
  DateTime? openedAt;

  /// How it closed (S291; review.md, A PR's review closes with its PR):
  /// its PR merged or closed, as gh's read found it, or its agent closed
  /// it (`ruddr review close`); null while open. Its head is followed no
  /// more; with your notes on it, Work's row of it stands under Reviewed,
  /// marked so, else its page was dropped. An open brings it back.
  _ih3kk91s.ReviewClose? closed;

  /// When its PR closed, merged or not, as GitHub has it (`closed_at`),
  /// the last close it took (S291): as that close closed it, or as an
  /// open brought it back, or opened it, with its PR closed already. A
  /// read that finds its PR closed at that time closes it no more. Null
  /// for none.
  DateTime? pullClosedAt;

  /// What its GitHub threads' boxes write, Note or Comment, as you last
  /// chose (S492; gh-reply/p1 A): each device's next box starts there. A
  /// new review, and one from before S492, writes notes.
  _iag1cq9h.ReviewBox box;

  /// What its card draws of it (chat-open/p1 A), worked out as each push is
  /// read and kept here, so a chat that points at it reads it with no git,
  /// even the first after a restart; a PR's as it's opened, by what
  /// GitHub says of it (S712). Null until its first read.
  _iuqrv5tz.ChatReview? card;

  /// The ask its box holds (S567; github.md, *Pull requests,
  /// Collaborators*: "The box holds the ask"), as you last wrote it, set
  /// or given with it: its next box starts there, on every device. Null
  /// for none written, and the app's box starts from its own words.
  String? ask;

  /// The chat New reviewer started for it (S567), while that chat holds
  /// it: Undo stops it and deletes it, as it gives the review back to
  /// you. Null for one given to a chat of the project's, or held by none.
  int? reviewerChatId;

  /// Where your notes on it given to an agent stood before its last give
  /// (S567; [Page.watchedUpTo]), as 3 for n3: Undo puts them back there,
  /// so the next give takes those after it again. Null while no give
  /// waits for an Undo.
  int? givenBefore;

  /// What [card] was read of, each of its sources' names and ends on a
  /// line: one that isn't what they are now, as its push's read failed or
  /// was cut by the server's stop, is read again at its head's next check.
  /// Null with no card.
  String? cardEnds;

  /// A PR's author's login and the address of their avatar, as GitHub last
  /// gave them (S709): what you haven't posted on it names them after a
  /// restart, its PR closed or not. Null for one read last before S709.
  String? author;

  String? avatarUrl;

  /// What a PR's author is to its repository, as GitHub last gave it, such as
  /// MEMBER: whether its code is prepared by itself goes by it (S961). Null
  /// for one GitHub gives none of, and for one read last before S961.
  String? association;

  /// Whether you wrote the PR, by your login on GitHub as it was last read: an
  /// agent of yours too, which writes there by it (S961). Null before one was,
  /// and for a PR read last before S961.
  bool? byYou;

  /// When the newest of GitHub's comments on its PR's lines that you've had in
  /// front of you came, on any device (A763; threads.md, *A long thread, at a
  /// glance*): one that came since is new to you. It moves on only. Null before
  /// your first open since A763, which stands at your last open before it
  /// ([openedAt]), and for a review of no PR. Last, as a migration adds its
  /// column.
  DateTime? gitHubSeenAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [Review]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  Review copyWith({
    int? id,
    int? pageId,
    _ip9be2jv.ReviewSource? source,
    String? folder,
    String? branch,
    String? baseBranch,
    String? repository,
    String? baseRef,
    String? uncommitted,
    String? url,
    String? title,
    String? worktree,
    String? base,
    String? head,
    String? seenHead,
    DateTime? seenAt = const _is.$UndefinedDateTime(),
    DateTime? askedAt = const _is.$UndefinedDateTime(),
    DateTime? openedAt = const _is.$UndefinedDateTime(),
    _ih3kk91s.ReviewClose? closed,
    DateTime? pullClosedAt = const _is.$UndefinedDateTime(),
    _iag1cq9h.ReviewBox? box,
    _iuqrv5tz.ChatReview? card = const _UndefinedReview$card(),
    String? ask,
    int? reviewerChatId,
    int? givenBefore,
    String? cardEnds,
    String? author,
    String? avatarUrl,
    String? association,
    bool? byYou,
    DateTime? gitHubSeenAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Review',
      if (id != null) 'id': id,
      'pageId': pageId,
      'source': source.toJson(),
      'folder': folder,
      'branch': branch,
      'baseBranch': baseBranch,
      if (repository != null) 'repository': repository,
      if (baseRef != null) 'baseRef': baseRef,
      if (uncommitted != null) 'uncommitted': uncommitted,
      if (url != null) 'url': url,
      if (title != null) 'title': title,
      if (worktree != null) 'worktree': worktree,
      'base': base,
      'head': head,
      if (seenHead != null) 'seenHead': seenHead,
      if (seenAt != null) 'seenAt': seenAt?.toJson(),
      if (askedAt != null) 'askedAt': askedAt?.toJson(),
      if (openedAt != null) 'openedAt': openedAt?.toJson(),
      if (closed != null) 'closed': closed?.toJson(),
      if (pullClosedAt != null) 'pullClosedAt': pullClosedAt?.toJson(),
      'box': box.toJson(),
      if (card != null) 'card': card?.toJson(),
      if (ask != null) 'ask': ask,
      if (reviewerChatId != null) 'reviewerChatId': reviewerChatId,
      if (givenBefore != null) 'givenBefore': givenBefore,
      if (cardEnds != null) 'cardEnds': cardEnds,
      if (author != null) 'author': author,
      if (avatarUrl != null) 'avatarUrl': avatarUrl,
      if (association != null) 'association': association,
      if (byYou != null) 'byYou': byYou,
      if (gitHubSeenAt != null) 'gitHubSeenAt': gitHubSeenAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static ReviewInclude include() {
    return ReviewInclude._();
  }

  static ReviewIncludeList includeList({
    _is.WhereExpressionBuilder<ReviewTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewTable>? orderBy,
    _is.OrderByListBuilder<ReviewTable>? orderByList,
    ReviewInclude? include,
  }) {
    return ReviewIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Review.t),
      orderByList: orderByList?.call(Review.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedReview$card extends _is.UndefinedSentinel
    implements _iuqrv5tz.ChatReview {
  const _UndefinedReview$card();
}

class _ReviewImpl extends Review {
  _ReviewImpl({
    int? id,
    required int pageId,
    required _ip9be2jv.ReviewSource source,
    required String folder,
    required String branch,
    required String baseBranch,
    String? repository,
    String? baseRef,
    String? uncommitted,
    String? url,
    String? title,
    String? worktree,
    required String base,
    required String head,
    String? seenHead,
    DateTime? seenAt,
    DateTime? askedAt,
    DateTime? openedAt,
    _ih3kk91s.ReviewClose? closed,
    DateTime? pullClosedAt,
    _iag1cq9h.ReviewBox? box,
    _iuqrv5tz.ChatReview? card,
    String? ask,
    int? reviewerChatId,
    int? givenBefore,
    String? cardEnds,
    String? author,
    String? avatarUrl,
    String? association,
    bool? byYou,
    DateTime? gitHubSeenAt,
  }) : super._(
         id: id,
         pageId: pageId,
         source: source,
         folder: folder,
         branch: branch,
         baseBranch: baseBranch,
         repository: repository,
         baseRef: baseRef,
         uncommitted: uncommitted,
         url: url,
         title: title,
         worktree: worktree,
         base: base,
         head: head,
         seenHead: seenHead,
         seenAt: seenAt,
         askedAt: askedAt,
         openedAt: openedAt,
         closed: closed,
         pullClosedAt: pullClosedAt,
         box: box,
         card: card,
         ask: ask,
         reviewerChatId: reviewerChatId,
         givenBefore: givenBefore,
         cardEnds: cardEnds,
         author: author,
         avatarUrl: avatarUrl,
         association: association,
         byYou: byYou,
         gitHubSeenAt: gitHubSeenAt,
       );

  /// Returns a shallow copy of this [Review]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  Review copyWith({
    Object? id = _Undefined,
    int? pageId,
    _ip9be2jv.ReviewSource? source,
    String? folder,
    String? branch,
    String? baseBranch,
    Object? repository = _Undefined,
    Object? baseRef = _Undefined,
    Object? uncommitted = _Undefined,
    Object? url = _Undefined,
    Object? title = _Undefined,
    Object? worktree = _Undefined,
    String? base,
    String? head,
    Object? seenHead = _Undefined,
    DateTime? seenAt = const _is.$UndefinedDateTime(),
    DateTime? askedAt = const _is.$UndefinedDateTime(),
    DateTime? openedAt = const _is.$UndefinedDateTime(),
    Object? closed = _Undefined,
    DateTime? pullClosedAt = const _is.$UndefinedDateTime(),
    _iag1cq9h.ReviewBox? box,
    _iuqrv5tz.ChatReview? card = const _UndefinedReview$card(),
    Object? ask = _Undefined,
    Object? reviewerChatId = _Undefined,
    Object? givenBefore = _Undefined,
    Object? cardEnds = _Undefined,
    Object? author = _Undefined,
    Object? avatarUrl = _Undefined,
    Object? association = _Undefined,
    Object? byYou = _Undefined,
    DateTime? gitHubSeenAt = const _is.$UndefinedDateTime(),
  }) {
    return Review(
      id: id is int? ? id : this.id,
      pageId: pageId ?? this.pageId,
      source: source ?? this.source,
      folder: folder ?? this.folder,
      branch: branch ?? this.branch,
      baseBranch: baseBranch ?? this.baseBranch,
      repository: repository is String? ? repository : this.repository,
      baseRef: baseRef is String? ? baseRef : this.baseRef,
      uncommitted: uncommitted is String? ? uncommitted : this.uncommitted,
      url: url is String? ? url : this.url,
      title: title is String? ? title : this.title,
      worktree: worktree is String? ? worktree : this.worktree,
      base: base ?? this.base,
      head: head ?? this.head,
      seenHead: seenHead is String? ? seenHead : this.seenHead,
      seenAt: seenAt is _is.UndefinedSentinel ? this.seenAt : seenAt,
      askedAt: askedAt is _is.UndefinedSentinel ? this.askedAt : askedAt,
      openedAt: openedAt is _is.UndefinedSentinel ? this.openedAt : openedAt,
      closed: closed is _ih3kk91s.ReviewClose? ? closed : this.closed,
      pullClosedAt: pullClosedAt is _is.UndefinedSentinel
          ? this.pullClosedAt
          : pullClosedAt,
      box: box ?? this.box,
      card: card is _is.UndefinedSentinel ? this.card?.copyWith() : card,
      ask: ask is String? ? ask : this.ask,
      reviewerChatId: reviewerChatId is int?
          ? reviewerChatId
          : this.reviewerChatId,
      givenBefore: givenBefore is int? ? givenBefore : this.givenBefore,
      cardEnds: cardEnds is String? ? cardEnds : this.cardEnds,
      author: author is String? ? author : this.author,
      avatarUrl: avatarUrl is String? ? avatarUrl : this.avatarUrl,
      association: association is String? ? association : this.association,
      byYou: byYou is bool? ? byYou : this.byYou,
      gitHubSeenAt: gitHubSeenAt is _is.UndefinedSentinel
          ? this.gitHubSeenAt
          : gitHubSeenAt,
    );
  }
}

class ReviewUpdateTable extends _is.UpdateTable<ReviewTable> {
  ReviewUpdateTable(super.table);

  _is.ColumnValue<int, int> pageId(int value) => _is.ColumnValue(
    table.pageId,
    value,
  );

  _is.ColumnValue<_ip9be2jv.ReviewSource, _ip9be2jv.ReviewSource> source(
    _ip9be2jv.ReviewSource value,
  ) => _is.ColumnValue(
    table.source,
    value,
  );

  _is.ColumnValue<String, String> folder(String value) => _is.ColumnValue(
    table.folder,
    value,
  );

  _is.ColumnValue<String, String> branch(String value) => _is.ColumnValue(
    table.branch,
    value,
  );

  _is.ColumnValue<String, String> baseBranch(String value) => _is.ColumnValue(
    table.baseBranch,
    value,
  );

  _is.ColumnValue<String, String> repository(String? value) => _is.ColumnValue(
    table.repository,
    value,
  );

  _is.ColumnValue<String, String> baseRef(String? value) => _is.ColumnValue(
    table.baseRef,
    value,
  );

  _is.ColumnValue<String, String> uncommitted(String? value) => _is.ColumnValue(
    table.uncommitted,
    value,
  );

  _is.ColumnValue<String, String> url(String? value) => _is.ColumnValue(
    table.url,
    value,
  );

  _is.ColumnValue<String, String> title(String? value) => _is.ColumnValue(
    table.title,
    value,
  );

  _is.ColumnValue<String, String> worktree(String? value) => _is.ColumnValue(
    table.worktree,
    value,
  );

  _is.ColumnValue<String, String> base(String value) => _is.ColumnValue(
    table.base,
    value,
  );

  _is.ColumnValue<String, String> head(String value) => _is.ColumnValue(
    table.head,
    value,
  );

  _is.ColumnValue<String, String> seenHead(String? value) => _is.ColumnValue(
    table.seenHead,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> seenAt(DateTime? value) =>
      _is.ColumnValue(
        table.seenAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> askedAt(DateTime? value) =>
      _is.ColumnValue(
        table.askedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> openedAt(DateTime? value) =>
      _is.ColumnValue(
        table.openedAt,
        value,
      );

  _is.ColumnValue<_ih3kk91s.ReviewClose, _ih3kk91s.ReviewClose> closed(
    _ih3kk91s.ReviewClose? value,
  ) => _is.ColumnValue(
    table.closed,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> pullClosedAt(DateTime? value) =>
      _is.ColumnValue(
        table.pullClosedAt,
        value,
      );

  _is.ColumnValue<_iag1cq9h.ReviewBox, _iag1cq9h.ReviewBox> box(
    _iag1cq9h.ReviewBox value,
  ) => _is.ColumnValue(
    table.box,
    value,
  );

  _is.ColumnValue<_iuqrv5tz.ChatReview, _iuqrv5tz.ChatReview> card(
    _iuqrv5tz.ChatReview? value,
  ) => _is.ColumnValue(
    table.card,
    value,
  );

  _is.ColumnValue<String, String> ask(String? value) => _is.ColumnValue(
    table.ask,
    value,
  );

  _is.ColumnValue<int, int> reviewerChatId(int? value) => _is.ColumnValue(
    table.reviewerChatId,
    value,
  );

  _is.ColumnValue<int, int> givenBefore(int? value) => _is.ColumnValue(
    table.givenBefore,
    value,
  );

  _is.ColumnValue<String, String> cardEnds(String? value) => _is.ColumnValue(
    table.cardEnds,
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

  _is.ColumnValue<String, String> association(String? value) => _is.ColumnValue(
    table.association,
    value,
  );

  _is.ColumnValue<bool, bool> byYou(bool? value) => _is.ColumnValue(
    table.byYou,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> gitHubSeenAt(DateTime? value) =>
      _is.ColumnValue(
        table.gitHubSeenAt,
        value,
      );
}

class ReviewTable extends _is.Table<int?> {
  ReviewTable({super.tableRelation}) : super(tableName: 'review') {
    updateTable = ReviewUpdateTable(this);
    pageId = _is.ColumnInt(
      'pageId',
      this,
    );
    source = _is.ColumnEnum(
      'source',
      this,
      _is.EnumSerialization.byName,
    );
    folder = _is.ColumnString(
      'folder',
      this,
    );
    branch = _is.ColumnString(
      'branch',
      this,
    );
    baseBranch = _is.ColumnString(
      'baseBranch',
      this,
    );
    repository = _is.ColumnString(
      'repository',
      this,
    );
    baseRef = _is.ColumnString(
      'baseRef',
      this,
    );
    uncommitted = _is.ColumnString(
      'uncommitted',
      this,
    );
    url = _is.ColumnString(
      'url',
      this,
    );
    title = _is.ColumnString(
      'title',
      this,
    );
    worktree = _is.ColumnString(
      'worktree',
      this,
    );
    base = _is.ColumnString(
      'base',
      this,
    );
    head = _is.ColumnString(
      'head',
      this,
    );
    seenHead = _is.ColumnString(
      'seenHead',
      this,
    );
    seenAt = _is.ColumnDateTime(
      'seenAt',
      this,
    );
    askedAt = _is.ColumnDateTime(
      'askedAt',
      this,
    );
    openedAt = _is.ColumnDateTime(
      'openedAt',
      this,
    );
    closed = _is.ColumnEnum(
      'closed',
      this,
      _is.EnumSerialization.byName,
    );
    pullClosedAt = _is.ColumnDateTime(
      'pullClosedAt',
      this,
    );
    box = _is.ColumnEnum(
      'box',
      this,
      _is.EnumSerialization.byName,
      hasDefault: true,
    );
    card = _is.ColumnSerializable<_iuqrv5tz.ChatReview>(
      'card',
      this,
    );
    ask = _is.ColumnString(
      'ask',
      this,
    );
    reviewerChatId = _is.ColumnInt(
      'reviewerChatId',
      this,
    );
    givenBefore = _is.ColumnInt(
      'givenBefore',
      this,
    );
    cardEnds = _is.ColumnString(
      'cardEnds',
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
    association = _is.ColumnString(
      'association',
      this,
    );
    byYou = _is.ColumnBool(
      'byYou',
      this,
    );
    gitHubSeenAt = _is.ColumnDateTime(
      'gitHubSeenAt',
      this,
    );
  }

  late final ReviewUpdateTable updateTable;

  /// Its page's row.
  late final _is.ColumnInt pageId;

  late final _is.ColumnEnum<_ip9be2jv.ReviewSource> source;

  /// The repository's folder it's read in: for a chat's work, the top
  /// of the folder the chat started in, which its folders' paths run
  /// from (S130), where nothing is written; for a PR, the server's
  /// clone of its repository, `reviews/<host>/<owner>/<repository>` in
  /// the data directory; for a local branch (S283), the worktree it's
  /// checked out in, else the server's clone of its repository,
  /// `reviews/local/<key>/<repository>`, which borrows its objects.
  late final _is.ColumnString folder;

  /// The branch it follows: the chat's, the PR's head branch, or the
  /// local one named.
  late final _is.ColumnString branch;

  /// The branch it's against: the repository's default branch, or the
  /// PR's base branch; a local branch's `--base`, as given.
  late final _is.ColumnString baseBranch;

  /// A local branch's repository (S283): its common git folder, which
  /// every worktree of it shares, and which keys it with [branch].
  late final _is.ColumnString repository;

  /// A local branch's base as `--base` named it, as `upstream/main`,
  /// read again at each read; null for its repository's default
  /// branch, as a chat's work's base is found (L240).
  late final _is.ColumnString baseRef;

  /// What isn't committed where a local branch is checked out, one
  /// commit over [head] in the server's own store, as a chat's folder's
  /// ([ReviewFolder.uncommitted]); null for nothing, or a branch checked
  /// out nowhere.
  late final _is.ColumnString uncommitted;

  /// A PR's URL, as `https://github.com/acme/rocket-sled/pull/7`.
  late final _is.ColumnString url;

  /// A PR's title, as GitHub gives it; a team's, The team's work (S131).
  late final _is.ColumnString title;

  /// A PR's worktree at its head, in the server's clone's `.ruddr/`,
  /// null until its code came in, which its first read brings (S712); a
  /// local branch's there, while it's checked out nowhere (S283).
  late final _is.ColumnString worktree;

  /// Where its changes start: the commit where its branch left the one
  /// it's against (their merge base), as GitHub diffs a PR; a PR's head
  /// until its code came in (S712).
  late final _is.ColumnString base;

  /// The commit its branch is at, as last read.
  late final _is.ColumnString head;

  /// The head you last looked at (Seen); null before your first Seen,
  /// while nothing is since your review.
  late final _is.ColumnString seenHead;

  /// When your Seen last moved a head you looked at (S200): a whole
  /// Seen, or one of its own line alone (S459), a PR's, a local
  /// branch's or what landed on a team's branch. History's flag's time
  /// on that line, and on a folder's or a unit's last seen before S459,
  /// which keep their own since ([ReviewFolder.seenAt],
  /// [ReviewUnit.seenAt]). Null before your first Seen, and for one
  /// before S200.
  late final _is.ColumnDateTime seenAt;

  /// When its agent last asked you to look at it, with `ruddr review
  /// open` (S130); null for never.
  late final _is.ColumnDateTime askedAt;

  /// When you last opened it (`reviews.get`), or had it open as its
  /// agent asked (S130); null for never.
  late final _is.ColumnDateTime openedAt;

  /// How it closed (S291; review.md, A PR's review closes with its PR):
  /// its PR merged or closed, as gh's read found it, or its agent closed
  /// it (`ruddr review close`); null while open. Its head is followed no
  /// more; with your notes on it, Work's row of it stands under Reviewed,
  /// marked so, else its page was dropped. An open brings it back.
  late final _is.ColumnEnum<_ih3kk91s.ReviewClose> closed;

  /// When its PR closed, merged or not, as GitHub has it (`closed_at`),
  /// the last close it took (S291): as that close closed it, or as an
  /// open brought it back, or opened it, with its PR closed already. A
  /// read that finds its PR closed at that time closes it no more. Null
  /// for none.
  late final _is.ColumnDateTime pullClosedAt;

  /// What its GitHub threads' boxes write, Note or Comment, as you last
  /// chose (S492; gh-reply/p1 A): each device's next box starts there. A
  /// new review, and one from before S492, writes notes.
  late final _is.ColumnEnum<_iag1cq9h.ReviewBox> box;

  /// What its card draws of it (chat-open/p1 A), worked out as each push is
  /// read and kept here, so a chat that points at it reads it with no git,
  /// even the first after a restart; a PR's as it's opened, by what
  /// GitHub says of it (S712). Null until its first read.
  late final _is.ColumnSerializable<_iuqrv5tz.ChatReview> card;

  /// The ask its box holds (S567; github.md, *Pull requests,
  /// Collaborators*: "The box holds the ask"), as you last wrote it, set
  /// or given with it: its next box starts there, on every device. Null
  /// for none written, and the app's box starts from its own words.
  late final _is.ColumnString ask;

  /// The chat New reviewer started for it (S567), while that chat holds
  /// it: Undo stops it and deletes it, as it gives the review back to
  /// you. Null for one given to a chat of the project's, or held by none.
  late final _is.ColumnInt reviewerChatId;

  /// Where your notes on it given to an agent stood before its last give
  /// (S567; [Page.watchedUpTo]), as 3 for n3: Undo puts them back there,
  /// so the next give takes those after it again. Null while no give
  /// waits for an Undo.
  late final _is.ColumnInt givenBefore;

  /// What [card] was read of, each of its sources' names and ends on a
  /// line: one that isn't what they are now, as its push's read failed or
  /// was cut by the server's stop, is read again at its head's next check.
  /// Null with no card.
  late final _is.ColumnString cardEnds;

  /// A PR's author's login and the address of their avatar, as GitHub last
  /// gave them (S709): what you haven't posted on it names them after a
  /// restart, its PR closed or not. Null for one read last before S709.
  late final _is.ColumnString author;

  late final _is.ColumnString avatarUrl;

  /// What a PR's author is to its repository, as GitHub last gave it, such as
  /// MEMBER: whether its code is prepared by itself goes by it (S961). Null
  /// for one GitHub gives none of, and for one read last before S961.
  late final _is.ColumnString association;

  /// Whether you wrote the PR, by your login on GitHub as it was last read: an
  /// agent of yours too, which writes there by it (S961). Null before one was,
  /// and for a PR read last before S961.
  late final _is.ColumnBool byYou;

  /// When the newest of GitHub's comments on its PR's lines that you've had in
  /// front of you came, on any device (A763; threads.md, *A long thread, at a
  /// glance*): one that came since is new to you. It moves on only. Null before
  /// your first open since A763, which stands at your last open before it
  /// ([openedAt]), and for a review of no PR. Last, as a migration adds its
  /// column.
  late final _is.ColumnDateTime gitHubSeenAt;

  @override
  List<_is.Column> get columns => [
    id,
    pageId,
    source,
    folder,
    branch,
    baseBranch,
    repository,
    baseRef,
    uncommitted,
    url,
    title,
    worktree,
    base,
    head,
    seenHead,
    seenAt,
    askedAt,
    openedAt,
    closed,
    pullClosedAt,
    box,
    card,
    ask,
    reviewerChatId,
    givenBefore,
    cardEnds,
    author,
    avatarUrl,
    association,
    byYou,
    gitHubSeenAt,
  ];
}

class ReviewInclude extends _is.IncludeObject {
  ReviewInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => Review.t;
}

class ReviewIncludeList extends _is.IncludeList {
  ReviewIncludeList._({
    _is.WhereExpressionBuilder<ReviewTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(Review.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => Review.t;
}

class ReviewRepository {
  const ReviewRepository._();

  /// Returns a list of [Review]s matching the given query parameters.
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
  Future<List<Review>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewTable>? orderBy,
    _is.OrderByListBuilder<ReviewTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<Review>(
      where: where?.call(Review.t),
      orderBy: orderBy?.call(Review.t),
      orderByList: orderByList?.call(Review.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [Review]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `Review.t`.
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
  _ida.Stream<List<Review>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewTable>? orderBy,
    _is.OrderByListBuilder<ReviewTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<Review>(
      where: where?.call(Review.t),
      orderBy: orderBy?.call(Review.t),
      orderByList: orderByList?.call(Review.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [Review] matching the given query parameters.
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
  Future<Review?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewTable>? where,
    int? offset,
    _is.OrderByBuilder<ReviewTable>? orderBy,
    _is.OrderByListBuilder<ReviewTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<Review>(
      where: where?.call(Review.t),
      orderBy: orderBy?.call(Review.t),
      orderByList: orderByList?.call(Review.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [Review] by its [id] or null if no such row exists.
  Future<Review?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<Review>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [Review]s in the list and returns the inserted rows.
  ///
  /// The returned [Review]s will have their `id` fields set.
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
  Future<List<Review>> insert(
    _is.DatabaseSession session,
    List<Review> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<Review>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [Review] and returns the inserted row.
  ///
  /// The returned [Review] will have its `id` field set.
  Future<Review> insertRow(
    _is.DatabaseSession session,
    Review row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<Review>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [Review]s in the list and returns the resulting rows.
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
  /// The returned [Review]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Review>> upsert(
    _is.DatabaseSession session,
    List<Review> rows, {
    required _is.ColumnSelections<ReviewTable> conflictColumns,
    _is.ColumnSelections<ReviewTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<Review>(
      rows,
      conflictColumns: conflictColumns(Review.t),
      updateColumns: updateColumns?.call(Review.t),
      updateWhere: updateWhere?.call(Review.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [Review] and returns the resulting row.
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
  /// The returned [Review] will have its `id` field set.
  Future<Review?> upsertRow(
    _is.DatabaseSession session,
    Review row, {
    required _is.ColumnSelections<ReviewTable> conflictColumns,
    _is.ColumnSelections<ReviewTable>? updateColumns,
    _is.WhereExpressionBuilder<ReviewTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<Review>(
      row,
      conflictColumns: conflictColumns(Review.t),
      updateColumns: updateColumns?.call(Review.t),
      updateWhere: updateWhere?.call(Review.t),
      transaction: transaction,
    );
  }

  /// Updates all [Review]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Review>> update(
    _is.DatabaseSession session,
    List<Review> rows, {
    _is.ColumnSelections<ReviewTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<Review>(
      rows,
      columns: columns?.call(Review.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [Review]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<Review> updateRow(
    _is.DatabaseSession session,
    Review row, {
    _is.ColumnSelections<ReviewTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<Review>(
      row,
      columns: columns?.call(Review.t),
      transaction: transaction,
    );
  }

  /// Updates a single [Review] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<Review?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<ReviewUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<Review>(
      id,
      columnValues: columnValues(Review.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [Review]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<Review>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<ReviewUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<ReviewTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<ReviewTable>? orderBy,
    _is.OrderByListBuilder<ReviewTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<Review>(
      columnValues: columnValues(Review.t.updateTable),
      where: where(Review.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(Review.t),
      orderByList: orderByList?.call(Review.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [Review]s in the list and returns the deleted rows.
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
  Future<List<Review>> delete(
    _is.DatabaseSession session,
    List<Review> rows, {
    _is.OrderByBuilder<ReviewTable>? orderBy,
    _is.OrderByListBuilder<ReviewTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<Review>(
      rows,
      orderBy: orderBy?.call(Review.t),
      orderByList: orderByList?.call(Review.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [Review].
  Future<Review> deleteRow(
    _is.DatabaseSession session,
    Review row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<Review>(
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
  Future<List<Review>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewTable> where,
    _is.OrderByBuilder<ReviewTable>? orderBy,
    _is.OrderByListBuilder<ReviewTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<Review>(
      where: where(Review.t),
      orderBy: orderBy?.call(Review.t),
      orderByList: orderByList?.call(Review.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<ReviewTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<Review>(
      where: where?.call(Review.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [Review] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<ReviewTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<Review>(
      where: where(Review.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
