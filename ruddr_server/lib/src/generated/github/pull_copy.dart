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
import '../github/pull_request_issue.dart' as _im3ldyap;
import '../github/pull_request_standing.dart' as _iu80udo2;

/// An open pull request of a repository as the server's copy keeps it
/// (S672; github.md, *Reads and refresh*): what its row draws of GitHub's
/// list and of each part read apart, so that a project's PRs open at once
/// after a restart, and with GitHub out of reach. By repository, as
/// `owner/name` in lower case, beside its issues ([IssueCopy]), so two
/// projects on one repository share it. Gone once a read of the list finds
/// it closed.
abstract class PullCopy
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  PullCopy._({
    this.id,
    required this.repository,
    required this.number,
    required this.title,
    required this.author,
    required this.avatarUrl,
    this.association,
    required this.draft,
    required this.closing,
    required this.closes,
    required this.openedAt,
    this.updatedAt,
    required this.head,
    required this.move,
    required this.onYou,
    required this.requestedAgain,
    this.backAt,
    this.teamsAsked,
    this.standing,
    required this.lines,
    required this.files,
    required this.generatedLines,
    required this.uncounted,
    required this.countedByGit,
    required this.checks,
    required this.doneChecks,
    required this.failedChecks,
    this.cancelledChecks,
    this.failingCheck,
    required this.reviewPending,
    this.pendingComments,
    required this.whole,
    this.readAs,
    required this.rules,
    this.headBranch,
    this.closingElsewhere,
    this.closesElsewhere,
  });

  factory PullCopy({
    int? id,
    required String repository,
    required int number,
    required String title,
    required String author,
    required String avatarUrl,
    String? association,
    required bool draft,
    required List<int> closing,
    required List<_im3ldyap.PullRequestIssue> closes,
    required DateTime openedAt,
    String? updatedAt,
    required String head,
    required String move,
    required bool onYou,
    required bool requestedAgain,
    DateTime? backAt,
    Map<String, DateTime>? teamsAsked,
    _iu80udo2.PullRequestStanding? standing,
    required int lines,
    required int files,
    required int generatedLines,
    required bool uncounted,
    required bool countedByGit,
    required int checks,
    required int doneChecks,
    required int failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    required bool reviewPending,
    int? pendingComments,
    required bool whole,
    String? readAs,
    required int rules,
    String? headBranch,
    List<String>? closingElsewhere,
    List<_im3ldyap.PullRequestIssue>? closesElsewhere,
  }) = _PullCopyImpl;

  factory PullCopy.fromJson(Map<String, dynamic> jsonSerialization) {
    return PullCopy(
      id: jsonSerialization['id'] as int?,
      repository: jsonSerialization['repository'] as String,
      number: jsonSerialization['number'] as int,
      title: jsonSerialization['title'] as String,
      author: jsonSerialization['author'] as String,
      avatarUrl: jsonSerialization['avatarUrl'] as String,
      association: jsonSerialization['association'] as String?,
      draft: _is.BoolJsonExtension.fromJson(jsonSerialization['draft']),
      closing: _i9eg9cwp.Protocol().deserialize<List<int>>(
        jsonSerialization['closing'],
      ),
      closes: _i9eg9cwp.Protocol()
          .deserialize<List<_im3ldyap.PullRequestIssue>>(
            jsonSerialization['closes'],
          ),
      openedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['openedAt'],
      ),
      updatedAt: jsonSerialization['updatedAt'] as String?,
      head: jsonSerialization['head'] as String,
      move: jsonSerialization['move'] as String,
      onYou: _is.BoolJsonExtension.fromJson(jsonSerialization['onYou']),
      requestedAgain: _is.BoolJsonExtension.fromJson(
        jsonSerialization['requestedAgain'],
      ),
      backAt: jsonSerialization['backAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['backAt']),
      teamsAsked: jsonSerialization['teamsAsked'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<Map<String, DateTime>>(
              jsonSerialization['teamsAsked'],
            ),
      standing: jsonSerialization['standing'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_iu80udo2.PullRequestStanding>(
              jsonSerialization['standing'],
            ),
      lines: jsonSerialization['lines'] as int,
      files: jsonSerialization['files'] as int,
      generatedLines: jsonSerialization['generatedLines'] as int,
      uncounted: _is.BoolJsonExtension.fromJson(jsonSerialization['uncounted']),
      countedByGit: _is.BoolJsonExtension.fromJson(
        jsonSerialization['countedByGit'],
      ),
      checks: jsonSerialization['checks'] as int,
      doneChecks: jsonSerialization['doneChecks'] as int,
      failedChecks: jsonSerialization['failedChecks'] as int,
      cancelledChecks: jsonSerialization['cancelledChecks'] as int?,
      failingCheck: jsonSerialization['failingCheck'] as String?,
      reviewPending: _is.BoolJsonExtension.fromJson(
        jsonSerialization['reviewPending'],
      ),
      pendingComments: jsonSerialization['pendingComments'] as int?,
      whole: _is.BoolJsonExtension.fromJson(jsonSerialization['whole']),
      readAs: jsonSerialization['readAs'] as String?,
      rules: jsonSerialization['rules'] as int,
      headBranch: jsonSerialization['headBranch'] as String?,
      closingElsewhere: jsonSerialization['closingElsewhere'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['closingElsewhere'],
            ),
      closesElsewhere: jsonSerialization['closesElsewhere'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_im3ldyap.PullRequestIssue>>(
              jsonSerialization['closesElsewhere'],
            ),
    );
  }

  static final t = PullCopyTable();

  static const db = PullCopyRepository._();

  @override
  int? id;

  String repository;

  int number;

  String title;

  /// Its author's login, `ghost` for an account that's gone, the address
  /// of their avatar, none for none, and how they stand in the repository,
  /// GitHub's `author_association`.
  String author;

  String avatarUrl;

  String? association;

  bool draft;

  /// The issues of its repository that it closes, by number, as GitHub lists
  /// them; as its body names them in one last read before S1027.
  List<int> closing;

  /// Those issues' cards, as last read, a PR among them with none.
  List<_im3ldyap.PullRequestIssue> closes;

  DateTime openedAt;

  /// GitHub's `updated_at`, as it wrote it, and its head commit: while
  /// both stand, what's read of it stands too.
  String? updatedAt;

  String head;

  /// Its tag's words, whether it's your move, and whether it's Review
  /// requested again (github.md, *Whose move*).
  String move;

  bool onYou;

  bool requestedAgain;

  /// What brings back one you ignored ([PullRequestIgnore]; S876), each by
  /// GitHub's own time of it: when your review was last asked for by your
  /// login, or the PR opened again, whichever came last, null for neither;
  /// and when each team's was, by its slug, which counts for those you're
  /// in. Both null as a server before S876 read it.
  DateTime? backAt;

  Map<String, DateTime>? teamsAsked;

  /// How it stands, who's in its review and what GitHub lets you do to it
  /// (S1006); null as a server before S1006 read it.
  _iu80udo2.PullRequestStanding? standing;

  /// Its review load, as its row counts it ([PullRequestRow]).
  int lines;

  int files;

  int generatedLines;

  bool uncounted;

  /// Whether git counted its load: false as its head wasn't fetched, so
  /// the next read counts it again.
  bool countedByGit;

  /// Its head's CI: how many checks it has, how many are done, how many
  /// failed, how many were cancelled (S897), null as one kept before it
  /// was counted, and the first that failed, else the first cancelled.
  int checks;

  int doneChecks;

  int failedChecks;

  int? cancelledChecks;

  String? failingCheck;

  /// Whether your review begun on GitHub waits there unsubmitted.
  bool reviewPending;

  /// How many comments that review holds, as a read of its own told (S709);
  /// null where none did.
  int? pendingComments;

  /// Whether each part read well: false as one stands as last read, as
  /// GitHub failed to give it, so the next read reads it again.
  bool whole;

  /// The login it was read as, whose move and whose review pending it
  /// says; null as GitHub hadn't told yours.
  String? readAs;

  /// The rules its parts were read by, counted: one read by others than
  /// the server's now is read again.
  int rules;

  /// Its head's branch with the repository it's in (S1020), a fork's or this one,
  /// as `owner/name:branch`, by which the chat that wrote it is known (work.dart,
  /// `writersOf`); null for one named as the branch it goes into, or as its
  /// repository's default one, which tells no work apart, for one whose fork went,
  /// and for one last read before S1020.
  String? headBranch;

  /// The issues of other repositories that it closes (S1034), each as
  /// `owner/name#5`, as GitHub lists them beside [closing]'s; null as a server
  /// before S1034 kept it, until it's read again or shows elsewhere.
  List<String>? closingElsewhere;

  /// Those issues' cards, each with its repository, as last known: none of one
  /// whose card GitHub didn't give yet. Null as [closingElsewhere] is. Last, as a
  /// migration adds its column.
  List<_im3ldyap.PullRequestIssue>? closesElsewhere;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [PullCopy]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  PullCopy copyWith({
    int? id,
    String? repository,
    int? number,
    String? title,
    String? author,
    String? avatarUrl,
    String? association,
    bool? draft,
    List<int>? closing,
    List<_im3ldyap.PullRequestIssue>? closes,
    DateTime? openedAt,
    String? updatedAt,
    String? head,
    String? move,
    bool? onYou,
    bool? requestedAgain,
    DateTime? backAt = const _is.$UndefinedDateTime(),
    Map<String, DateTime>? teamsAsked =
        const _is.$UndefinedMap<String, DateTime>(),
    _iu80udo2.PullRequestStanding? standing =
        const _UndefinedPullCopy$standing(),
    int? lines,
    int? files,
    int? generatedLines,
    bool? uncounted,
    bool? countedByGit,
    int? checks,
    int? doneChecks,
    int? failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    bool? reviewPending,
    int? pendingComments,
    bool? whole,
    String? readAs,
    int? rules,
    String? headBranch,
    List<String>? closingElsewhere = const _is.$UndefinedList<String>(),
    List<_im3ldyap.PullRequestIssue>? closesElsewhere =
        const _is.$UndefinedList<_im3ldyap.PullRequestIssue>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PullCopy',
      if (id != null) 'id': id,
      'repository': repository,
      'number': number,
      'title': title,
      'author': author,
      'avatarUrl': avatarUrl,
      if (association != null) 'association': association,
      'draft': draft,
      'closing': closing.toJson(),
      'closes': closes.toJson(valueToJson: (v) => v.toJson()),
      'openedAt': openedAt.toJson(),
      if (updatedAt != null) 'updatedAt': updatedAt,
      'head': head,
      'move': move,
      'onYou': onYou,
      'requestedAgain': requestedAgain,
      if (backAt != null) 'backAt': backAt?.toJson(),
      if (teamsAsked != null)
        'teamsAsked': teamsAsked?.toJson(valueToJson: (v) => v.toJson()),
      if (standing != null) 'standing': standing?.toJson(),
      'lines': lines,
      'files': files,
      'generatedLines': generatedLines,
      'uncounted': uncounted,
      'countedByGit': countedByGit,
      'checks': checks,
      'doneChecks': doneChecks,
      'failedChecks': failedChecks,
      if (cancelledChecks != null) 'cancelledChecks': cancelledChecks,
      if (failingCheck != null) 'failingCheck': failingCheck,
      'reviewPending': reviewPending,
      if (pendingComments != null) 'pendingComments': pendingComments,
      'whole': whole,
      if (readAs != null) 'readAs': readAs,
      'rules': rules,
      if (headBranch != null) 'headBranch': headBranch,
      if (closingElsewhere != null)
        'closingElsewhere': closingElsewhere?.toJson(),
      if (closesElsewhere != null)
        'closesElsewhere': closesElsewhere?.toJson(
          valueToJson: (v) => v.toJson(),
        ),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  static PullCopyInclude include() {
    return PullCopyInclude._();
  }

  static PullCopyIncludeList includeList({
    _is.WhereExpressionBuilder<PullCopyTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PullCopyTable>? orderBy,
    _is.OrderByListBuilder<PullCopyTable>? orderByList,
    PullCopyInclude? include,
  }) {
    return PullCopyIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PullCopy.t),
      orderByList: orderByList?.call(PullCopy.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedPullCopy$standing extends _is.UndefinedSentinel
    implements _iu80udo2.PullRequestStanding {
  const _UndefinedPullCopy$standing();
}

class _PullCopyImpl extends PullCopy {
  _PullCopyImpl({
    int? id,
    required String repository,
    required int number,
    required String title,
    required String author,
    required String avatarUrl,
    String? association,
    required bool draft,
    required List<int> closing,
    required List<_im3ldyap.PullRequestIssue> closes,
    required DateTime openedAt,
    String? updatedAt,
    required String head,
    required String move,
    required bool onYou,
    required bool requestedAgain,
    DateTime? backAt,
    Map<String, DateTime>? teamsAsked,
    _iu80udo2.PullRequestStanding? standing,
    required int lines,
    required int files,
    required int generatedLines,
    required bool uncounted,
    required bool countedByGit,
    required int checks,
    required int doneChecks,
    required int failedChecks,
    int? cancelledChecks,
    String? failingCheck,
    required bool reviewPending,
    int? pendingComments,
    required bool whole,
    String? readAs,
    required int rules,
    String? headBranch,
    List<String>? closingElsewhere,
    List<_im3ldyap.PullRequestIssue>? closesElsewhere,
  }) : super._(
         id: id,
         repository: repository,
         number: number,
         title: title,
         author: author,
         avatarUrl: avatarUrl,
         association: association,
         draft: draft,
         closing: closing,
         closes: closes,
         openedAt: openedAt,
         updatedAt: updatedAt,
         head: head,
         move: move,
         onYou: onYou,
         requestedAgain: requestedAgain,
         backAt: backAt,
         teamsAsked: teamsAsked,
         standing: standing,
         lines: lines,
         files: files,
         generatedLines: generatedLines,
         uncounted: uncounted,
         countedByGit: countedByGit,
         checks: checks,
         doneChecks: doneChecks,
         failedChecks: failedChecks,
         cancelledChecks: cancelledChecks,
         failingCheck: failingCheck,
         reviewPending: reviewPending,
         pendingComments: pendingComments,
         whole: whole,
         readAs: readAs,
         rules: rules,
         headBranch: headBranch,
         closingElsewhere: closingElsewhere,
         closesElsewhere: closesElsewhere,
       );

  /// Returns a shallow copy of this [PullCopy]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  PullCopy copyWith({
    Object? id = _Undefined,
    String? repository,
    int? number,
    String? title,
    String? author,
    String? avatarUrl,
    Object? association = _Undefined,
    bool? draft,
    List<int>? closing,
    List<_im3ldyap.PullRequestIssue>? closes,
    DateTime? openedAt,
    Object? updatedAt = _Undefined,
    String? head,
    String? move,
    bool? onYou,
    bool? requestedAgain,
    DateTime? backAt = const _is.$UndefinedDateTime(),
    Map<String, DateTime>? teamsAsked =
        const _is.$UndefinedMap<String, DateTime>(),
    _iu80udo2.PullRequestStanding? standing =
        const _UndefinedPullCopy$standing(),
    int? lines,
    int? files,
    int? generatedLines,
    bool? uncounted,
    bool? countedByGit,
    int? checks,
    int? doneChecks,
    int? failedChecks,
    Object? cancelledChecks = _Undefined,
    Object? failingCheck = _Undefined,
    bool? reviewPending,
    Object? pendingComments = _Undefined,
    bool? whole,
    Object? readAs = _Undefined,
    int? rules,
    Object? headBranch = _Undefined,
    List<String>? closingElsewhere = const _is.$UndefinedList<String>(),
    List<_im3ldyap.PullRequestIssue>? closesElsewhere =
        const _is.$UndefinedList<_im3ldyap.PullRequestIssue>(),
  }) {
    return PullCopy(
      id: id is int? ? id : this.id,
      repository: repository ?? this.repository,
      number: number ?? this.number,
      title: title ?? this.title,
      author: author ?? this.author,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      association: association is String? ? association : this.association,
      draft: draft ?? this.draft,
      closing: closing ?? this.closing.map((e0) => e0).toList(),
      closes: closes ?? this.closes.map((e0) => e0.copyWith()).toList(),
      openedAt: openedAt ?? this.openedAt,
      updatedAt: updatedAt is String? ? updatedAt : this.updatedAt,
      head: head ?? this.head,
      move: move ?? this.move,
      onYou: onYou ?? this.onYou,
      requestedAgain: requestedAgain ?? this.requestedAgain,
      backAt: backAt is _is.UndefinedSentinel ? this.backAt : backAt,
      teamsAsked: teamsAsked is _is.UndefinedSentinel
          ? this.teamsAsked?.map(
              (
                key0,
                value0,
              ) => MapEntry(
                key0,
                value0,
              ),
            )
          : teamsAsked,
      standing: standing is _is.UndefinedSentinel
          ? this.standing?.copyWith()
          : standing,
      lines: lines ?? this.lines,
      files: files ?? this.files,
      generatedLines: generatedLines ?? this.generatedLines,
      uncounted: uncounted ?? this.uncounted,
      countedByGit: countedByGit ?? this.countedByGit,
      checks: checks ?? this.checks,
      doneChecks: doneChecks ?? this.doneChecks,
      failedChecks: failedChecks ?? this.failedChecks,
      cancelledChecks: cancelledChecks is int?
          ? cancelledChecks
          : this.cancelledChecks,
      failingCheck: failingCheck is String? ? failingCheck : this.failingCheck,
      reviewPending: reviewPending ?? this.reviewPending,
      pendingComments: pendingComments is int?
          ? pendingComments
          : this.pendingComments,
      whole: whole ?? this.whole,
      readAs: readAs is String? ? readAs : this.readAs,
      rules: rules ?? this.rules,
      headBranch: headBranch is String? ? headBranch : this.headBranch,
      closingElsewhere: closingElsewhere is _is.UndefinedSentinel
          ? this.closingElsewhere?.map((e0) => e0).toList()
          : closingElsewhere,
      closesElsewhere: closesElsewhere is _is.UndefinedSentinel
          ? this.closesElsewhere?.map((e0) => e0.copyWith()).toList()
          : closesElsewhere,
    );
  }
}

class PullCopyUpdateTable extends _is.UpdateTable<PullCopyTable> {
  PullCopyUpdateTable(super.table);

  _is.ColumnValue<String, String> repository(String value) => _is.ColumnValue(
    table.repository,
    value,
  );

  _is.ColumnValue<int, int> number(int value) => _is.ColumnValue(
    table.number,
    value,
  );

  _is.ColumnValue<String, String> title(String value) => _is.ColumnValue(
    table.title,
    value,
  );

  _is.ColumnValue<String, String> author(String value) => _is.ColumnValue(
    table.author,
    value,
  );

  _is.ColumnValue<String, String> avatarUrl(String value) => _is.ColumnValue(
    table.avatarUrl,
    value,
  );

  _is.ColumnValue<String, String> association(String? value) => _is.ColumnValue(
    table.association,
    value,
  );

  _is.ColumnValue<bool, bool> draft(bool value) => _is.ColumnValue(
    table.draft,
    value,
  );

  _is.ColumnValue<List<int>, List<int>> closing(List<int> value) =>
      _is.ColumnValue(
        table.closing,
        value,
      );

  _is.ColumnValue<
    List<_im3ldyap.PullRequestIssue>,
    List<_im3ldyap.PullRequestIssue>
  >
  closes(List<_im3ldyap.PullRequestIssue> value) => _is.ColumnValue(
    table.closes,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> openedAt(DateTime value) =>
      _is.ColumnValue(
        table.openedAt,
        value,
      );

  _is.ColumnValue<String, String> updatedAt(String? value) => _is.ColumnValue(
    table.updatedAt,
    value,
  );

  _is.ColumnValue<String, String> head(String value) => _is.ColumnValue(
    table.head,
    value,
  );

  _is.ColumnValue<String, String> move(String value) => _is.ColumnValue(
    table.move,
    value,
  );

  _is.ColumnValue<bool, bool> onYou(bool value) => _is.ColumnValue(
    table.onYou,
    value,
  );

  _is.ColumnValue<bool, bool> requestedAgain(bool value) => _is.ColumnValue(
    table.requestedAgain,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> backAt(DateTime? value) =>
      _is.ColumnValue(
        table.backAt,
        value,
      );

  _is.ColumnValue<Map<String, DateTime>, Map<String, DateTime>> teamsAsked(
    Map<String, DateTime>? value,
  ) => _is.ColumnValue(
    table.teamsAsked,
    value,
  );

  _is.ColumnValue<_iu80udo2.PullRequestStanding, _iu80udo2.PullRequestStanding>
  standing(_iu80udo2.PullRequestStanding? value) => _is.ColumnValue(
    table.standing,
    value,
  );

  _is.ColumnValue<int, int> lines(int value) => _is.ColumnValue(
    table.lines,
    value,
  );

  _is.ColumnValue<int, int> files(int value) => _is.ColumnValue(
    table.files,
    value,
  );

  _is.ColumnValue<int, int> generatedLines(int value) => _is.ColumnValue(
    table.generatedLines,
    value,
  );

  _is.ColumnValue<bool, bool> uncounted(bool value) => _is.ColumnValue(
    table.uncounted,
    value,
  );

  _is.ColumnValue<bool, bool> countedByGit(bool value) => _is.ColumnValue(
    table.countedByGit,
    value,
  );

  _is.ColumnValue<int, int> checks(int value) => _is.ColumnValue(
    table.checks,
    value,
  );

  _is.ColumnValue<int, int> doneChecks(int value) => _is.ColumnValue(
    table.doneChecks,
    value,
  );

  _is.ColumnValue<int, int> failedChecks(int value) => _is.ColumnValue(
    table.failedChecks,
    value,
  );

  _is.ColumnValue<int, int> cancelledChecks(int? value) => _is.ColumnValue(
    table.cancelledChecks,
    value,
  );

  _is.ColumnValue<String, String> failingCheck(String? value) =>
      _is.ColumnValue(
        table.failingCheck,
        value,
      );

  _is.ColumnValue<bool, bool> reviewPending(bool value) => _is.ColumnValue(
    table.reviewPending,
    value,
  );

  _is.ColumnValue<int, int> pendingComments(int? value) => _is.ColumnValue(
    table.pendingComments,
    value,
  );

  _is.ColumnValue<bool, bool> whole(bool value) => _is.ColumnValue(
    table.whole,
    value,
  );

  _is.ColumnValue<String, String> readAs(String? value) => _is.ColumnValue(
    table.readAs,
    value,
  );

  _is.ColumnValue<int, int> rules(int value) => _is.ColumnValue(
    table.rules,
    value,
  );

  _is.ColumnValue<String, String> headBranch(String? value) => _is.ColumnValue(
    table.headBranch,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> closingElsewhere(
    List<String>? value,
  ) => _is.ColumnValue(
    table.closingElsewhere,
    value,
  );

  _is.ColumnValue<
    List<_im3ldyap.PullRequestIssue>,
    List<_im3ldyap.PullRequestIssue>
  >
  closesElsewhere(List<_im3ldyap.PullRequestIssue>? value) => _is.ColumnValue(
    table.closesElsewhere,
    value,
  );
}

class PullCopyTable extends _is.Table<int?> {
  PullCopyTable({super.tableRelation}) : super(tableName: 'pull_copy') {
    updateTable = PullCopyUpdateTable(this);
    repository = _is.ColumnString(
      'repository',
      this,
    );
    number = _is.ColumnInt(
      'number',
      this,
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
    association = _is.ColumnString(
      'association',
      this,
    );
    draft = _is.ColumnBool(
      'draft',
      this,
    );
    closing = _is.ColumnSerializable<List<int>>(
      'closing',
      this,
    );
    closes = _is.ColumnSerializable<List<_im3ldyap.PullRequestIssue>>(
      'closes',
      this,
    );
    openedAt = _is.ColumnDateTime(
      'openedAt',
      this,
    );
    updatedAt = _is.ColumnString(
      'updatedAt',
      this,
    );
    head = _is.ColumnString(
      'head',
      this,
    );
    move = _is.ColumnString(
      'move',
      this,
    );
    onYou = _is.ColumnBool(
      'onYou',
      this,
    );
    requestedAgain = _is.ColumnBool(
      'requestedAgain',
      this,
    );
    backAt = _is.ColumnDateTime(
      'backAt',
      this,
    );
    teamsAsked = _is.ColumnSerializable<Map<String, DateTime>>(
      'teamsAsked',
      this,
    );
    standing = _is.ColumnSerializable<_iu80udo2.PullRequestStanding>(
      'standing',
      this,
    );
    lines = _is.ColumnInt(
      'lines',
      this,
    );
    files = _is.ColumnInt(
      'files',
      this,
    );
    generatedLines = _is.ColumnInt(
      'generatedLines',
      this,
    );
    uncounted = _is.ColumnBool(
      'uncounted',
      this,
    );
    countedByGit = _is.ColumnBool(
      'countedByGit',
      this,
    );
    checks = _is.ColumnInt(
      'checks',
      this,
    );
    doneChecks = _is.ColumnInt(
      'doneChecks',
      this,
    );
    failedChecks = _is.ColumnInt(
      'failedChecks',
      this,
    );
    cancelledChecks = _is.ColumnInt(
      'cancelledChecks',
      this,
    );
    failingCheck = _is.ColumnString(
      'failingCheck',
      this,
    );
    reviewPending = _is.ColumnBool(
      'reviewPending',
      this,
    );
    pendingComments = _is.ColumnInt(
      'pendingComments',
      this,
    );
    whole = _is.ColumnBool(
      'whole',
      this,
    );
    readAs = _is.ColumnString(
      'readAs',
      this,
    );
    rules = _is.ColumnInt(
      'rules',
      this,
    );
    headBranch = _is.ColumnString(
      'headBranch',
      this,
    );
    closingElsewhere = _is.ColumnSerializable<List<String>>(
      'closingElsewhere',
      this,
    );
    closesElsewhere = _is.ColumnSerializable<List<_im3ldyap.PullRequestIssue>>(
      'closesElsewhere',
      this,
    );
  }

  late final PullCopyUpdateTable updateTable;

  late final _is.ColumnString repository;

  late final _is.ColumnInt number;

  late final _is.ColumnString title;

  /// Its author's login, `ghost` for an account that's gone, the address
  /// of their avatar, none for none, and how they stand in the repository,
  /// GitHub's `author_association`.
  late final _is.ColumnString author;

  late final _is.ColumnString avatarUrl;

  late final _is.ColumnString association;

  late final _is.ColumnBool draft;

  /// The issues of its repository that it closes, by number, as GitHub lists
  /// them; as its body names them in one last read before S1027.
  late final _is.ColumnSerializable<List<int>> closing;

  /// Those issues' cards, as last read, a PR among them with none.
  late final _is.ColumnSerializable<List<_im3ldyap.PullRequestIssue>> closes;

  late final _is.ColumnDateTime openedAt;

  /// GitHub's `updated_at`, as it wrote it, and its head commit: while
  /// both stand, what's read of it stands too.
  late final _is.ColumnString updatedAt;

  late final _is.ColumnString head;

  /// Its tag's words, whether it's your move, and whether it's Review
  /// requested again (github.md, *Whose move*).
  late final _is.ColumnString move;

  late final _is.ColumnBool onYou;

  late final _is.ColumnBool requestedAgain;

  /// What brings back one you ignored ([PullRequestIgnore]; S876), each by
  /// GitHub's own time of it: when your review was last asked for by your
  /// login, or the PR opened again, whichever came last, null for neither;
  /// and when each team's was, by its slug, which counts for those you're
  /// in. Both null as a server before S876 read it.
  late final _is.ColumnDateTime backAt;

  late final _is.ColumnSerializable<Map<String, DateTime>> teamsAsked;

  /// How it stands, who's in its review and what GitHub lets you do to it
  /// (S1006); null as a server before S1006 read it.
  late final _is.ColumnSerializable<_iu80udo2.PullRequestStanding> standing;

  /// Its review load, as its row counts it ([PullRequestRow]).
  late final _is.ColumnInt lines;

  late final _is.ColumnInt files;

  late final _is.ColumnInt generatedLines;

  late final _is.ColumnBool uncounted;

  /// Whether git counted its load: false as its head wasn't fetched, so
  /// the next read counts it again.
  late final _is.ColumnBool countedByGit;

  /// Its head's CI: how many checks it has, how many are done, how many
  /// failed, how many were cancelled (S897), null as one kept before it
  /// was counted, and the first that failed, else the first cancelled.
  late final _is.ColumnInt checks;

  late final _is.ColumnInt doneChecks;

  late final _is.ColumnInt failedChecks;

  late final _is.ColumnInt cancelledChecks;

  late final _is.ColumnString failingCheck;

  /// Whether your review begun on GitHub waits there unsubmitted.
  late final _is.ColumnBool reviewPending;

  /// How many comments that review holds, as a read of its own told (S709);
  /// null where none did.
  late final _is.ColumnInt pendingComments;

  /// Whether each part read well: false as one stands as last read, as
  /// GitHub failed to give it, so the next read reads it again.
  late final _is.ColumnBool whole;

  /// The login it was read as, whose move and whose review pending it
  /// says; null as GitHub hadn't told yours.
  late final _is.ColumnString readAs;

  /// The rules its parts were read by, counted: one read by others than
  /// the server's now is read again.
  late final _is.ColumnInt rules;

  /// Its head's branch with the repository it's in (S1020), a fork's or this one,
  /// as `owner/name:branch`, by which the chat that wrote it is known (work.dart,
  /// `writersOf`); null for one named as the branch it goes into, or as its
  /// repository's default one, which tells no work apart, for one whose fork went,
  /// and for one last read before S1020.
  late final _is.ColumnString headBranch;

  /// The issues of other repositories that it closes (S1034), each as
  /// `owner/name#5`, as GitHub lists them beside [closing]'s; null as a server
  /// before S1034 kept it, until it's read again or shows elsewhere.
  late final _is.ColumnSerializable<List<String>> closingElsewhere;

  /// Those issues' cards, each with its repository, as last known: none of one
  /// whose card GitHub didn't give yet. Null as [closingElsewhere] is. Last, as a
  /// migration adds its column.
  late final _is.ColumnSerializable<List<_im3ldyap.PullRequestIssue>>
  closesElsewhere;

  @override
  List<_is.Column> get columns => [
    id,
    repository,
    number,
    title,
    author,
    avatarUrl,
    association,
    draft,
    closing,
    closes,
    openedAt,
    updatedAt,
    head,
    move,
    onYou,
    requestedAgain,
    backAt,
    teamsAsked,
    standing,
    lines,
    files,
    generatedLines,
    uncounted,
    countedByGit,
    checks,
    doneChecks,
    failedChecks,
    cancelledChecks,
    failingCheck,
    reviewPending,
    pendingComments,
    whole,
    readAs,
    rules,
    headBranch,
    closingElsewhere,
    closesElsewhere,
  ];
}

class PullCopyInclude extends _is.IncludeObject {
  PullCopyInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => PullCopy.t;
}

class PullCopyIncludeList extends _is.IncludeList {
  PullCopyIncludeList._({
    _is.WhereExpressionBuilder<PullCopyTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(PullCopy.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => PullCopy.t;
}

class PullCopyRepository {
  const PullCopyRepository._();

  /// Returns a list of [PullCopy]s matching the given query parameters.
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
  Future<List<PullCopy>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PullCopyTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PullCopyTable>? orderBy,
    _is.OrderByListBuilder<PullCopyTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<PullCopy>(
      where: where?.call(PullCopy.t),
      orderBy: orderBy?.call(PullCopy.t),
      orderByList: orderByList?.call(PullCopy.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [PullCopy]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `PullCopy.t`.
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
  _ida.Stream<List<PullCopy>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PullCopyTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PullCopyTable>? orderBy,
    _is.OrderByListBuilder<PullCopyTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<PullCopy>(
      where: where?.call(PullCopy.t),
      orderBy: orderBy?.call(PullCopy.t),
      orderByList: orderByList?.call(PullCopy.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [PullCopy] matching the given query parameters.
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
  Future<PullCopy?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PullCopyTable>? where,
    int? offset,
    _is.OrderByBuilder<PullCopyTable>? orderBy,
    _is.OrderByListBuilder<PullCopyTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<PullCopy>(
      where: where?.call(PullCopy.t),
      orderBy: orderBy?.call(PullCopy.t),
      orderByList: orderByList?.call(PullCopy.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [PullCopy] by its [id] or null if no such row exists.
  Future<PullCopy?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<PullCopy>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [PullCopy]s in the list and returns the inserted rows.
  ///
  /// The returned [PullCopy]s will have their `id` fields set.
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
  Future<List<PullCopy>> insert(
    _is.DatabaseSession session,
    List<PullCopy> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<PullCopy>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [PullCopy] and returns the inserted row.
  ///
  /// The returned [PullCopy] will have its `id` field set.
  Future<PullCopy> insertRow(
    _is.DatabaseSession session,
    PullCopy row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<PullCopy>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [PullCopy]s in the list and returns the resulting rows.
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
  /// The returned [PullCopy]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PullCopy>> upsert(
    _is.DatabaseSession session,
    List<PullCopy> rows, {
    required _is.ColumnSelections<PullCopyTable> conflictColumns,
    _is.ColumnSelections<PullCopyTable>? updateColumns,
    _is.WhereExpressionBuilder<PullCopyTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<PullCopy>(
      rows,
      conflictColumns: conflictColumns(PullCopy.t),
      updateColumns: updateColumns?.call(PullCopy.t),
      updateWhere: updateWhere?.call(PullCopy.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [PullCopy] and returns the resulting row.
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
  /// The returned [PullCopy] will have its `id` field set.
  Future<PullCopy?> upsertRow(
    _is.DatabaseSession session,
    PullCopy row, {
    required _is.ColumnSelections<PullCopyTable> conflictColumns,
    _is.ColumnSelections<PullCopyTable>? updateColumns,
    _is.WhereExpressionBuilder<PullCopyTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<PullCopy>(
      row,
      conflictColumns: conflictColumns(PullCopy.t),
      updateColumns: updateColumns?.call(PullCopy.t),
      updateWhere: updateWhere?.call(PullCopy.t),
      transaction: transaction,
    );
  }

  /// Updates all [PullCopy]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PullCopy>> update(
    _is.DatabaseSession session,
    List<PullCopy> rows, {
    _is.ColumnSelections<PullCopyTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<PullCopy>(
      rows,
      columns: columns?.call(PullCopy.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [PullCopy]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<PullCopy> updateRow(
    _is.DatabaseSession session,
    PullCopy row, {
    _is.ColumnSelections<PullCopyTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<PullCopy>(
      row,
      columns: columns?.call(PullCopy.t),
      transaction: transaction,
    );
  }

  /// Updates a single [PullCopy] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<PullCopy?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<PullCopyUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<PullCopy>(
      id,
      columnValues: columnValues(PullCopy.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [PullCopy]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<PullCopy>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<PullCopyUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<PullCopyTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<PullCopyTable>? orderBy,
    _is.OrderByListBuilder<PullCopyTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<PullCopy>(
      columnValues: columnValues(PullCopy.t.updateTable),
      where: where(PullCopy.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(PullCopy.t),
      orderByList: orderByList?.call(PullCopy.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [PullCopy]s in the list and returns the deleted rows.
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
  Future<List<PullCopy>> delete(
    _is.DatabaseSession session,
    List<PullCopy> rows, {
    _is.OrderByBuilder<PullCopyTable>? orderBy,
    _is.OrderByListBuilder<PullCopyTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<PullCopy>(
      rows,
      orderBy: orderBy?.call(PullCopy.t),
      orderByList: orderByList?.call(PullCopy.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [PullCopy].
  Future<PullCopy> deleteRow(
    _is.DatabaseSession session,
    PullCopy row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<PullCopy>(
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
  Future<List<PullCopy>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PullCopyTable> where,
    _is.OrderByBuilder<PullCopyTable>? orderBy,
    _is.OrderByListBuilder<PullCopyTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<PullCopy>(
      where: where(PullCopy.t),
      orderBy: orderBy?.call(PullCopy.t),
      orderByList: orderByList?.call(PullCopy.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<PullCopyTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<PullCopy>(
      where: where?.call(PullCopy.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [PullCopy] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<PullCopyTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<PullCopy>(
      where: where(PullCopy.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
