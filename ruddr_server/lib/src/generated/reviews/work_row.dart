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
import '../github/pull_request_issue.dart' as _im3ldyap;
import '../reviews/review_close.dart' as _ih3kk91s;
import '../reviews/review_group.dart' as _ida7mh3n;
import '../reviews/review_pull.dart' as _i9hlgdri;
import '../reviews/work_folder.dart' as _il8ungrm;
import '../reviews/work_row_kind.dart' as _ir59cfv2;
import '../reviews/work_unit.dart' as _i92dm6tg;
import '../reviews/work_waits.dart' as _i1bp5t7n;

/// A row of a project's work, as Code's Work lists it (S130; review.md,
/// Round 3): a chat's work, a team's, or a PR's review, with its faces, its
/// folders or units, what changed, its time and its group.
abstract class WorkRow
    implements _is.SerializableModel, _is.ProtocolSerialization {
  WorkRow._({
    required this.key,
    required this.kind,
    required this.chatId,
    this.pageId,
    required this.faces,
    required this.folders,
    required this.units,
    this.inFlight,
    this.landedToday,
    this.title,
    required this.files,
    required this.added,
    required this.removed,
    this.at,
    required this.group,
    this.waits,
    this.closed,
    this.heads,
    this.pull,
    this.closes,
    this.memberChatId,
    this.unitRows,
    this.moreUnits,
  });

  factory WorkRow({
    required String key,
    required _ir59cfv2.WorkRowKind kind,
    required int chatId,
    int? pageId,
    required List<int> faces,
    required List<_il8ungrm.WorkFolder> folders,
    required List<String> units,
    int? inFlight,
    int? landedToday,
    String? title,
    required int files,
    required int added,
    required int removed,
    DateTime? at,
    required _ida7mh3n.ReviewGroup group,
    _i1bp5t7n.WorkWaits? waits,
    _ih3kk91s.ReviewClose? closed,
    List<String>? heads,
    _i9hlgdri.ReviewPull? pull,
    List<_im3ldyap.PullRequestIssue>? closes,
    int? memberChatId,
    List<_i92dm6tg.WorkUnit>? unitRows,
    int? moreUnits,
  }) = _WorkRowImpl;

  factory WorkRow.fromJson(Map<String, dynamic> jsonSerialization) {
    return WorkRow(
      key: jsonSerialization['key'] as String,
      kind: _ir59cfv2.WorkRowKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      chatId: jsonSerialization['chatId'] as int,
      pageId: jsonSerialization['pageId'] as int?,
      faces: _i9eg9cwp.Protocol().deserialize<List<int>>(
        jsonSerialization['faces'],
      ),
      folders: _i9eg9cwp.Protocol().deserialize<List<_il8ungrm.WorkFolder>>(
        jsonSerialization['folders'],
      ),
      units: _i9eg9cwp.Protocol().deserialize<List<String>>(
        jsonSerialization['units'],
      ),
      inFlight: jsonSerialization['inFlight'] as int?,
      landedToday: jsonSerialization['landedToday'] as int?,
      title: jsonSerialization['title'] as String?,
      files: jsonSerialization['files'] as int,
      added: jsonSerialization['added'] as int,
      removed: jsonSerialization['removed'] as int,
      at: jsonSerialization['at'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      group: _ida7mh3n.ReviewGroup.fromJson(
        (jsonSerialization['group'] as String),
      ),
      waits: jsonSerialization['waits'] == null
          ? null
          : _i1bp5t7n.WorkWaits.fromJson(
              (jsonSerialization['waits'] as String),
            ),
      closed: jsonSerialization['closed'] == null
          ? null
          : _ih3kk91s.ReviewClose.fromJson(
              (jsonSerialization['closed'] as String),
            ),
      heads: jsonSerialization['heads'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['heads'],
            ),
      pull: jsonSerialization['pull'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_i9hlgdri.ReviewPull>(
              jsonSerialization['pull'],
            ),
      closes: jsonSerialization['closes'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_im3ldyap.PullRequestIssue>>(
              jsonSerialization['closes'],
            ),
      memberChatId: jsonSerialization['memberChatId'] as int?,
      unitRows: jsonSerialization['unitRows'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_i92dm6tg.WorkUnit>>(
              jsonSerialization['unitRows'],
            ),
      moreUnits: jsonSerialization['moreUnits'] as int?,
    );
  }

  /// What keys it in the stream: `chat:<id>`, `team:<coordinator's
  /// chat>`, `pr:<page>` or, a local branch's (S283), `branch:<page>`.
  String key;

  _ir59cfv2.WorkRowKind kind;

  /// The chat whose work it is: the chat's, the team's coordinator's, or
  /// the one holding the PR's or the local branch's review.
  int chatId;

  /// Its review's page, once one is open.
  int? pageId;

  /// The chats whose faces it shows: its chat's, and for a team its
  /// members' after its coordinator's.
  List<int> faces;

  /// The folders it wrote in, the one it started in first; a PR's, its
  /// head branch alone; a local branch's, its repository's folder by its
  /// name and the branch.
  List<_il8ungrm.WorkFolder> folders;

  /// A team's units (S131), by code; none until then.
  List<String> units;

  /// A team's units in flight (S374; review.md, Round 3): started, and
  /// neither landed nor dropped. Null for another row's.
  int? inFlight;

  /// A team's units landed today, by the server's clock in your time
  /// zone (S374), read again as your day turns. Null for another row's.
  int? landedToday;

  /// A PR's title.
  String? title;

  /// How many files it changes, and their lines added and removed: of a review
  /// that closed, those it had as it did (S1022).
  int files;

  int added;

  int removed;

  /// When its agent last wrote what it holds, or asked you to look at
  /// it, the later; null for neither known.
  DateTime? at;

  _ida7mh3n.ReviewGroup group;

  /// Why it waits on you (A115): its agent asked since you last opened
  /// its review, else a note's answer you haven't read; null for a row
  /// that doesn't.
  _i1bp5t7n.WorkWaits? waits;

  /// How its review closed (S291; review.md, A PR's review closes with
  /// its PR): merged or closed, the row standing under Reviewed for your
  /// notes on it; null for one open.
  _ih3kk91s.ReviewClose? closed;

  /// The branches on GitHub that [folders]' may be (S1020; on_github.dart,
  /// `branchesOf`), each as `owner/name:branch`, by which the PR it wrote is known.
  /// Null for a PR's or a local branch's, and for one read before S1020.
  List<String>? heads;

  /// How its review's pull request stands (S1022), as its card in the chat says
  /// it; null for a row of none.
  _i9hlgdri.ReviewPull? pull;

  /// The issues its pull request closes (S1027), as GitHub lists them, as
  /// its row in Pull requests has them: empty for a row of none, and null from a
  /// server before S1027 alone.
  List<_im3ldyap.PullRequestIssue>? closes;

  /// In a coordinator's chat, the member's whose pull request it is (S1027), by
  /// one of its folders being on that branch; null for the chat's own, and for
  /// any other row.
  int? memberChatId;

  /// A team's units with something to read (S1027), three at most, those that
  /// wait on you first, then the one handed in last; and how many more there
  /// are. Null for another row's.
  List<_i92dm6tg.WorkUnit>? unitRows;

  int? moreUnits;

  /// Returns a shallow copy of this [WorkRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  WorkRow copyWith({
    String? key,
    _ir59cfv2.WorkRowKind? kind,
    int? chatId,
    int? pageId,
    List<int>? faces,
    List<_il8ungrm.WorkFolder>? folders,
    List<String>? units,
    int? inFlight,
    int? landedToday,
    String? title,
    int? files,
    int? added,
    int? removed,
    DateTime? at = const _is.$UndefinedDateTime(),
    _ida7mh3n.ReviewGroup? group,
    _i1bp5t7n.WorkWaits? waits,
    _ih3kk91s.ReviewClose? closed,
    List<String>? heads = const _is.$UndefinedList<String>(),
    _i9hlgdri.ReviewPull? pull = const _UndefinedWorkRow$pull(),
    List<_im3ldyap.PullRequestIssue>? closes =
        const _is.$UndefinedList<_im3ldyap.PullRequestIssue>(),
    int? memberChatId,
    List<_i92dm6tg.WorkUnit>? unitRows =
        const _is.$UndefinedList<_i92dm6tg.WorkUnit>(),
    int? moreUnits,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'WorkRow',
      'key': key,
      'kind': kind.toJson(),
      'chatId': chatId,
      if (pageId != null) 'pageId': pageId,
      'faces': faces.toJson(),
      'folders': folders.toJson(valueToJson: (v) => v.toJson()),
      'units': units.toJson(),
      if (inFlight != null) 'inFlight': inFlight,
      if (landedToday != null) 'landedToday': landedToday,
      if (title != null) 'title': title,
      'files': files,
      'added': added,
      'removed': removed,
      if (at != null) 'at': at?.toJson(),
      'group': group.toJson(),
      if (waits != null) 'waits': waits?.toJson(),
      if (closed != null) 'closed': closed?.toJson(),
      if (heads != null) 'heads': heads?.toJson(),
      if (pull != null) 'pull': pull?.toJson(),
      if (closes != null)
        'closes': closes?.toJson(valueToJson: (v) => v.toJson()),
      if (memberChatId != null) 'memberChatId': memberChatId,
      if (unitRows != null)
        'unitRows': unitRows?.toJson(valueToJson: (v) => v.toJson()),
      if (moreUnits != null) 'moreUnits': moreUnits,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'WorkRow',
      'key': key,
      'kind': kind.toJson(),
      'chatId': chatId,
      if (pageId != null) 'pageId': pageId,
      'faces': faces.toJson(),
      'folders': folders.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'units': units.toJson(),
      if (inFlight != null) 'inFlight': inFlight,
      if (landedToday != null) 'landedToday': landedToday,
      if (title != null) 'title': title,
      'files': files,
      'added': added,
      'removed': removed,
      if (at != null) 'at': at?.toJson(),
      'group': group.toJson(),
      if (waits != null) 'waits': waits?.toJson(),
      if (closed != null) 'closed': closed?.toJson(),
      if (pull != null) 'pull': pull?.toJsonForProtocol(),
      if (closes != null)
        'closes': closes?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (memberChatId != null) 'memberChatId': memberChatId,
      if (unitRows != null)
        'unitRows': unitRows?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (moreUnits != null) 'moreUnits': moreUnits,
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedWorkRow$pull extends _is.UndefinedSentinel
    implements _i9hlgdri.ReviewPull {
  const _UndefinedWorkRow$pull();
}

class _WorkRowImpl extends WorkRow {
  _WorkRowImpl({
    required String key,
    required _ir59cfv2.WorkRowKind kind,
    required int chatId,
    int? pageId,
    required List<int> faces,
    required List<_il8ungrm.WorkFolder> folders,
    required List<String> units,
    int? inFlight,
    int? landedToday,
    String? title,
    required int files,
    required int added,
    required int removed,
    DateTime? at,
    required _ida7mh3n.ReviewGroup group,
    _i1bp5t7n.WorkWaits? waits,
    _ih3kk91s.ReviewClose? closed,
    List<String>? heads,
    _i9hlgdri.ReviewPull? pull,
    List<_im3ldyap.PullRequestIssue>? closes,
    int? memberChatId,
    List<_i92dm6tg.WorkUnit>? unitRows,
    int? moreUnits,
  }) : super._(
         key: key,
         kind: kind,
         chatId: chatId,
         pageId: pageId,
         faces: faces,
         folders: folders,
         units: units,
         inFlight: inFlight,
         landedToday: landedToday,
         title: title,
         files: files,
         added: added,
         removed: removed,
         at: at,
         group: group,
         waits: waits,
         closed: closed,
         heads: heads,
         pull: pull,
         closes: closes,
         memberChatId: memberChatId,
         unitRows: unitRows,
         moreUnits: moreUnits,
       );

  /// Returns a shallow copy of this [WorkRow]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  WorkRow copyWith({
    String? key,
    _ir59cfv2.WorkRowKind? kind,
    int? chatId,
    Object? pageId = _Undefined,
    List<int>? faces,
    List<_il8ungrm.WorkFolder>? folders,
    List<String>? units,
    Object? inFlight = _Undefined,
    Object? landedToday = _Undefined,
    Object? title = _Undefined,
    int? files,
    int? added,
    int? removed,
    DateTime? at = const _is.$UndefinedDateTime(),
    _ida7mh3n.ReviewGroup? group,
    Object? waits = _Undefined,
    Object? closed = _Undefined,
    List<String>? heads = const _is.$UndefinedList<String>(),
    _i9hlgdri.ReviewPull? pull = const _UndefinedWorkRow$pull(),
    List<_im3ldyap.PullRequestIssue>? closes =
        const _is.$UndefinedList<_im3ldyap.PullRequestIssue>(),
    Object? memberChatId = _Undefined,
    List<_i92dm6tg.WorkUnit>? unitRows =
        const _is.$UndefinedList<_i92dm6tg.WorkUnit>(),
    Object? moreUnits = _Undefined,
  }) {
    return WorkRow(
      key: key ?? this.key,
      kind: kind ?? this.kind,
      chatId: chatId ?? this.chatId,
      pageId: pageId is int? ? pageId : this.pageId,
      faces: faces ?? this.faces.map((e0) => e0).toList(),
      folders: folders ?? this.folders.map((e0) => e0.copyWith()).toList(),
      units: units ?? this.units.map((e0) => e0).toList(),
      inFlight: inFlight is int? ? inFlight : this.inFlight,
      landedToday: landedToday is int? ? landedToday : this.landedToday,
      title: title is String? ? title : this.title,
      files: files ?? this.files,
      added: added ?? this.added,
      removed: removed ?? this.removed,
      at: at is _is.UndefinedSentinel ? this.at : at,
      group: group ?? this.group,
      waits: waits is _i1bp5t7n.WorkWaits? ? waits : this.waits,
      closed: closed is _ih3kk91s.ReviewClose? ? closed : this.closed,
      heads: heads is _is.UndefinedSentinel
          ? this.heads?.map((e0) => e0).toList()
          : heads,
      pull: pull is _is.UndefinedSentinel ? this.pull?.copyWith() : pull,
      closes: closes is _is.UndefinedSentinel
          ? this.closes?.map((e0) => e0.copyWith()).toList()
          : closes,
      memberChatId: memberChatId is int? ? memberChatId : this.memberChatId,
      unitRows: unitRows is _is.UndefinedSentinel
          ? this.unitRows?.map((e0) => e0.copyWith()).toList()
          : unitRows,
      moreUnits: moreUnits is int? ? moreUnits : this.moreUnits,
    );
  }
}
