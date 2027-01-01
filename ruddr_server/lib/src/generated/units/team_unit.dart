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
import '../state/state_item_kind.dart' as _id0ql02t;
import '../units/unit_pull_request.dart' as _itu1ttjt;
import '../units/unit_status.dart' as _ix36hgqv;

/// A unit of a coordinator's team (S79; design page 10, The team through
/// Ruddr): who builds it and who reviews it, its place in its member's
/// queue, where it stands, its rounds and its patch. Its brief is a file in
/// the server's folder, units/<chat>/<name>.md, which the coordinator may
/// edit; its place and status are this row's alone.
abstract class TeamUnit
    implements _is.TableRow<int?>, _is.ProtocolSerialization {
  TeamUnit._({
    this.id,
    required this.coordinatorChatId,
    required this.name,
    required this.title,
    required this.member,
    this.reviewer,
    required this.lane,
    _id0ql02t.StateItemKind? kind,
    required this.status,
    this.heldFrom,
    this.heldUntil,
    this.goesInWith,
    required this.place,
    this.overUnit,
    this.afterLand,
    this.item,
    required this.round,
    this.patchSha,
    this.reportSha,
    required this.addedAt,
    this.startedAt,
    this.doneAt,
    this.passedAt,
    this.landedAt,
    this.landFailed,
    this.landsBefore,
    this.pullRequest,
    this.handedAt,
    required this.steppedAt,
    this.stalledAt,
    this.wokeAt,
  }) : kind = kind ?? _id0ql02t.StateItemKind.feature;

  factory TeamUnit({
    int? id,
    required int coordinatorChatId,
    required String name,
    required String title,
    required String member,
    String? reviewer,
    required String lane,
    _id0ql02t.StateItemKind? kind,
    required _ix36hgqv.UnitStatus status,
    _ix36hgqv.UnitStatus? heldFrom,
    String? heldUntil,
    String? goesInWith,
    required int place,
    String? overUnit,
    String? afterLand,
    String? item,
    required int round,
    String? patchSha,
    String? reportSha,
    required DateTime addedAt,
    DateTime? startedAt,
    DateTime? doneAt,
    DateTime? passedAt,
    DateTime? landedAt,
    String? landFailed,
    List<String>? landsBefore,
    _itu1ttjt.UnitPullRequest? pullRequest,
    DateTime? handedAt,
    required DateTime steppedAt,
    DateTime? stalledAt,
    DateTime? wokeAt,
  }) = _TeamUnitImpl;

  factory TeamUnit.fromJson(Map<String, dynamic> jsonSerialization) {
    return TeamUnit(
      id: jsonSerialization['id'] as int?,
      coordinatorChatId: jsonSerialization['coordinatorChatId'] as int,
      name: jsonSerialization['name'] as String,
      title: jsonSerialization['title'] as String,
      member: jsonSerialization['member'] as String,
      reviewer: jsonSerialization['reviewer'] as String?,
      lane: jsonSerialization['lane'] as String,
      kind: jsonSerialization['kind'] == null
          ? null
          : _id0ql02t.StateItemKind.fromJson(
              (jsonSerialization['kind'] as String),
            ),
      status: _ix36hgqv.UnitStatus.fromJson(
        (jsonSerialization['status'] as String),
      ),
      heldFrom: jsonSerialization['heldFrom'] == null
          ? null
          : _ix36hgqv.UnitStatus.fromJson(
              (jsonSerialization['heldFrom'] as String),
            ),
      heldUntil: jsonSerialization['heldUntil'] as String?,
      goesInWith: jsonSerialization['goesInWith'] as String?,
      place: jsonSerialization['place'] as int,
      overUnit: jsonSerialization['overUnit'] as String?,
      afterLand: jsonSerialization['afterLand'] as String?,
      item: jsonSerialization['item'] as String?,
      round: jsonSerialization['round'] as int,
      patchSha: jsonSerialization['patchSha'] as String?,
      reportSha: jsonSerialization['reportSha'] as String?,
      addedAt: _is.DateTimeJsonExtension.fromJson(jsonSerialization['addedAt']),
      startedAt: jsonSerialization['startedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['startedAt']),
      doneAt: jsonSerialization['doneAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['doneAt']),
      passedAt: jsonSerialization['passedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['passedAt']),
      landedAt: jsonSerialization['landedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['landedAt']),
      landFailed: jsonSerialization['landFailed'] as String?,
      landsBefore: jsonSerialization['landsBefore'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<String>>(
              jsonSerialization['landsBefore'],
            ),
      pullRequest: jsonSerialization['pullRequest'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_itu1ttjt.UnitPullRequest>(
              jsonSerialization['pullRequest'],
            ),
      handedAt: jsonSerialization['handedAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['handedAt']),
      steppedAt: _is.DateTimeJsonExtension.fromJson(
        jsonSerialization['steppedAt'],
      ),
      stalledAt: jsonSerialization['stalledAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['stalledAt']),
      wokeAt: jsonSerialization['wokeAt'] == null
          ? null
          : _is.DateTimeJsonExtension.fromJson(jsonSerialization['wokeAt']),
    );
  }

  static final t = TeamUnitTable();

  static const db = TeamUnitRepository._();

  @override
  int? id;

  /// The coordinator's chat, whose team it is.
  int coordinatorChatId;

  /// Its name, as its brief's first line gives it, as `S79`.
  String name;

  /// The rest of that line.
  String title;

  /// The member who builds it, by its name in the team.
  String member;

  /// The member who reviews it; null for a light unit, which the
  /// coordinator's gate takes.
  String? reviewer;

  /// Its lane in the team's settings: light, standard or shared.
  String lane;

  /// What it is (S102; state.md, Markers): a fix, added with `--fix`, or a
  /// feature without it, its marker's circle or diamond.
  _id0ql02t.StateItemKind kind;

  _ix36hgqv.UnitStatus status;

  /// What it was before it was held, which its release brings back.
  _ix36hgqv.UnitStatus? heldFrom;

  /// The unit whose land ends its hold, as `unit hold --until-land`
  /// names it (S428): that land hands it on as `unit release` does, and
  /// a release clears it. Null for a plain hold, which stays through any
  /// land, or for a unit not held.
  String? heldUntil;

  /// What it goes in with, as `the seventh part`, once `unit pass --in`
  /// passed it (S1031): read by mail and joined into a line of units, it
  /// waits to land there, with the others of that line, and no land of its
  /// own takes it. A hold keeps it; findings, a release, a land and a drop
  /// clear it. Null for one that lands by itself.
  String? goesInWith;

  /// Its place in its member's queue: the lower first.
  int place;

  /// The unit not landed yet it's built over, whose patch its review
  /// applies first.
  String? overUnit;

  /// The unit whose land it waits for before it starts.
  String? afterLand;

  /// The coordinator's state item that shows it.
  String? item;

  /// Its reviews so far: the round its last done began.
  int round;

  /// The sha256 of its last done's patch, as the server copied it; null
  /// for one that handed in a report alone (S794).
  String? patchSha;

  /// The sha256 of its last done's report, a Markdown file, as the server
  /// copied it (S794); null for a done with none. One with a report and no
  /// patch lands nothing: it's done as it passes, its status landed, and
  /// reads as reported.
  String? reportSha;

  DateTime addedAt;

  DateTime? startedAt;

  DateTime? doneAt;

  DateTime? passedAt;

  DateTime? landedAt;

  /// The words of its last land when that land committed nothing, as its
  /// coordinator's wake says them (S157): what `ruddr wake land` answers
  /// until a land of it is called again; null for none, or once landed.
  String? landFailed;

  /// Where its land stood in its branch's queue when it went back from
  /// it, its patch no longer applying or its check failed (S443): the
  /// keys of the lands before it, the nearest last. Its next land goes
  /// after the nearest of them still waiting, else next; null for none,
  /// or once a land of it was queued again.
  List<String>? landsBefore;

  /// Its pull request on GitHub, once a land of it by pull request opened
  /// it (S425).
  _itu1ttjt.UnitPullRequest? pullRequest;

  /// When the one who holds it now was handed it: its member, its
  /// reviewer at a review, once its line was owed; null while it waits in
  /// a queue, or for the coordinator.
  DateTime? handedAt;

  /// Its last step's time, from which a stall counts.
  DateTime steppedAt;

  /// When its stall woke the coordinator, in its holder's hand or waiting
  /// for it (S360); cleared by its next step, or its hand.
  DateTime? stalledAt;

  /// When it asked its holder, paused while it waited for it, to wake
  /// (S344): once a wait, whatever came of it, a restart's look too
  /// (S370); cleared by its next step, or its hand. The epoch for one a
  /// server before S370 may have asked, till the start settles it.
  DateTime? wokeAt;

  @override
  _is.Table<int?> get table => t;

  /// Returns a shallow copy of this [TeamUnit]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  TeamUnit copyWith({
    int? id,
    int? coordinatorChatId,
    String? name,
    String? title,
    String? member,
    String? reviewer,
    String? lane,
    _id0ql02t.StateItemKind? kind,
    _ix36hgqv.UnitStatus? status,
    _ix36hgqv.UnitStatus? heldFrom,
    String? heldUntil,
    String? goesInWith,
    int? place,
    String? overUnit,
    String? afterLand,
    String? item,
    int? round,
    String? patchSha,
    String? reportSha,
    DateTime? addedAt,
    DateTime? startedAt = const _is.$UndefinedDateTime(),
    DateTime? doneAt = const _is.$UndefinedDateTime(),
    DateTime? passedAt = const _is.$UndefinedDateTime(),
    DateTime? landedAt = const _is.$UndefinedDateTime(),
    String? landFailed,
    List<String>? landsBefore = const _is.$UndefinedList<String>(),
    _itu1ttjt.UnitPullRequest? pullRequest =
        const _UndefinedTeamUnit$pullRequest(),
    DateTime? handedAt = const _is.$UndefinedDateTime(),
    DateTime? steppedAt,
    DateTime? stalledAt = const _is.$UndefinedDateTime(),
    DateTime? wokeAt = const _is.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TeamUnit',
      if (id != null) 'id': id,
      'coordinatorChatId': coordinatorChatId,
      'name': name,
      'title': title,
      'member': member,
      if (reviewer != null) 'reviewer': reviewer,
      'lane': lane,
      'kind': kind.toJson(),
      'status': status.toJson(),
      if (heldFrom != null) 'heldFrom': heldFrom?.toJson(),
      if (heldUntil != null) 'heldUntil': heldUntil,
      if (goesInWith != null) 'goesInWith': goesInWith,
      'place': place,
      if (overUnit != null) 'overUnit': overUnit,
      if (afterLand != null) 'afterLand': afterLand,
      if (item != null) 'item': item,
      'round': round,
      if (patchSha != null) 'patchSha': patchSha,
      if (reportSha != null) 'reportSha': reportSha,
      'addedAt': addedAt.toJson(),
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (doneAt != null) 'doneAt': doneAt?.toJson(),
      if (passedAt != null) 'passedAt': passedAt?.toJson(),
      if (landedAt != null) 'landedAt': landedAt?.toJson(),
      if (landFailed != null) 'landFailed': landFailed,
      if (landsBefore != null) 'landsBefore': landsBefore?.toJson(),
      if (pullRequest != null) 'pullRequest': pullRequest?.toJson(),
      if (handedAt != null) 'handedAt': handedAt?.toJson(),
      'steppedAt': steppedAt.toJson(),
      if (stalledAt != null) 'stalledAt': stalledAt?.toJson(),
      if (wokeAt != null) 'wokeAt': wokeAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'TeamUnit',
      if (id != null) 'id': id,
      'coordinatorChatId': coordinatorChatId,
      'name': name,
      'title': title,
      'member': member,
      if (reviewer != null) 'reviewer': reviewer,
      'lane': lane,
      'kind': kind.toJson(),
      'status': status.toJson(),
      if (heldFrom != null) 'heldFrom': heldFrom?.toJson(),
      if (heldUntil != null) 'heldUntil': heldUntil,
      if (goesInWith != null) 'goesInWith': goesInWith,
      'place': place,
      if (overUnit != null) 'overUnit': overUnit,
      if (afterLand != null) 'afterLand': afterLand,
      if (item != null) 'item': item,
      'round': round,
      if (patchSha != null) 'patchSha': patchSha,
      'addedAt': addedAt.toJson(),
      if (startedAt != null) 'startedAt': startedAt?.toJson(),
      if (doneAt != null) 'doneAt': doneAt?.toJson(),
      if (passedAt != null) 'passedAt': passedAt?.toJson(),
      if (landedAt != null) 'landedAt': landedAt?.toJson(),
      if (handedAt != null) 'handedAt': handedAt?.toJson(),
      'steppedAt': steppedAt.toJson(),
      if (stalledAt != null) 'stalledAt': stalledAt?.toJson(),
    };
  }

  static TeamUnitInclude include() {
    return TeamUnitInclude._();
  }

  static TeamUnitIncludeList includeList({
    _is.WhereExpressionBuilder<TeamUnitTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TeamUnitTable>? orderBy,
    _is.OrderByListBuilder<TeamUnitTable>? orderByList,
    TeamUnitInclude? include,
  }) {
    return TeamUnitIncludeList._(
      where: where,
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(TeamUnit.t),
      orderByList: orderByList?.call(TeamUnit.t),
      include: include,
    );
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedTeamUnit$pullRequest extends _is.UndefinedSentinel
    implements _itu1ttjt.UnitPullRequest {
  const _UndefinedTeamUnit$pullRequest();
}

class _TeamUnitImpl extends TeamUnit {
  _TeamUnitImpl({
    int? id,
    required int coordinatorChatId,
    required String name,
    required String title,
    required String member,
    String? reviewer,
    required String lane,
    _id0ql02t.StateItemKind? kind,
    required _ix36hgqv.UnitStatus status,
    _ix36hgqv.UnitStatus? heldFrom,
    String? heldUntil,
    String? goesInWith,
    required int place,
    String? overUnit,
    String? afterLand,
    String? item,
    required int round,
    String? patchSha,
    String? reportSha,
    required DateTime addedAt,
    DateTime? startedAt,
    DateTime? doneAt,
    DateTime? passedAt,
    DateTime? landedAt,
    String? landFailed,
    List<String>? landsBefore,
    _itu1ttjt.UnitPullRequest? pullRequest,
    DateTime? handedAt,
    required DateTime steppedAt,
    DateTime? stalledAt,
    DateTime? wokeAt,
  }) : super._(
         id: id,
         coordinatorChatId: coordinatorChatId,
         name: name,
         title: title,
         member: member,
         reviewer: reviewer,
         lane: lane,
         kind: kind,
         status: status,
         heldFrom: heldFrom,
         heldUntil: heldUntil,
         goesInWith: goesInWith,
         place: place,
         overUnit: overUnit,
         afterLand: afterLand,
         item: item,
         round: round,
         patchSha: patchSha,
         reportSha: reportSha,
         addedAt: addedAt,
         startedAt: startedAt,
         doneAt: doneAt,
         passedAt: passedAt,
         landedAt: landedAt,
         landFailed: landFailed,
         landsBefore: landsBefore,
         pullRequest: pullRequest,
         handedAt: handedAt,
         steppedAt: steppedAt,
         stalledAt: stalledAt,
         wokeAt: wokeAt,
       );

  /// Returns a shallow copy of this [TeamUnit]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  TeamUnit copyWith({
    Object? id = _Undefined,
    int? coordinatorChatId,
    String? name,
    String? title,
    String? member,
    Object? reviewer = _Undefined,
    String? lane,
    _id0ql02t.StateItemKind? kind,
    _ix36hgqv.UnitStatus? status,
    Object? heldFrom = _Undefined,
    Object? heldUntil = _Undefined,
    Object? goesInWith = _Undefined,
    int? place,
    Object? overUnit = _Undefined,
    Object? afterLand = _Undefined,
    Object? item = _Undefined,
    int? round,
    Object? patchSha = _Undefined,
    Object? reportSha = _Undefined,
    DateTime? addedAt,
    DateTime? startedAt = const _is.$UndefinedDateTime(),
    DateTime? doneAt = const _is.$UndefinedDateTime(),
    DateTime? passedAt = const _is.$UndefinedDateTime(),
    DateTime? landedAt = const _is.$UndefinedDateTime(),
    Object? landFailed = _Undefined,
    List<String>? landsBefore = const _is.$UndefinedList<String>(),
    _itu1ttjt.UnitPullRequest? pullRequest =
        const _UndefinedTeamUnit$pullRequest(),
    DateTime? handedAt = const _is.$UndefinedDateTime(),
    DateTime? steppedAt,
    DateTime? stalledAt = const _is.$UndefinedDateTime(),
    DateTime? wokeAt = const _is.$UndefinedDateTime(),
  }) {
    return TeamUnit(
      id: id is int? ? id : this.id,
      coordinatorChatId: coordinatorChatId ?? this.coordinatorChatId,
      name: name ?? this.name,
      title: title ?? this.title,
      member: member ?? this.member,
      reviewer: reviewer is String? ? reviewer : this.reviewer,
      lane: lane ?? this.lane,
      kind: kind ?? this.kind,
      status: status ?? this.status,
      heldFrom: heldFrom is _ix36hgqv.UnitStatus? ? heldFrom : this.heldFrom,
      heldUntil: heldUntil is String? ? heldUntil : this.heldUntil,
      goesInWith: goesInWith is String? ? goesInWith : this.goesInWith,
      place: place ?? this.place,
      overUnit: overUnit is String? ? overUnit : this.overUnit,
      afterLand: afterLand is String? ? afterLand : this.afterLand,
      item: item is String? ? item : this.item,
      round: round ?? this.round,
      patchSha: patchSha is String? ? patchSha : this.patchSha,
      reportSha: reportSha is String? ? reportSha : this.reportSha,
      addedAt: addedAt ?? this.addedAt,
      startedAt: startedAt is _is.UndefinedSentinel
          ? this.startedAt
          : startedAt,
      doneAt: doneAt is _is.UndefinedSentinel ? this.doneAt : doneAt,
      passedAt: passedAt is _is.UndefinedSentinel ? this.passedAt : passedAt,
      landedAt: landedAt is _is.UndefinedSentinel ? this.landedAt : landedAt,
      landFailed: landFailed is String? ? landFailed : this.landFailed,
      landsBefore: landsBefore is _is.UndefinedSentinel
          ? this.landsBefore?.map((e0) => e0).toList()
          : landsBefore,
      pullRequest: pullRequest is _is.UndefinedSentinel
          ? this.pullRequest?.copyWith()
          : pullRequest,
      handedAt: handedAt is _is.UndefinedSentinel ? this.handedAt : handedAt,
      steppedAt: steppedAt ?? this.steppedAt,
      stalledAt: stalledAt is _is.UndefinedSentinel
          ? this.stalledAt
          : stalledAt,
      wokeAt: wokeAt is _is.UndefinedSentinel ? this.wokeAt : wokeAt,
    );
  }
}

class TeamUnitUpdateTable extends _is.UpdateTable<TeamUnitTable> {
  TeamUnitUpdateTable(super.table);

  _is.ColumnValue<int, int> coordinatorChatId(int value) => _is.ColumnValue(
    table.coordinatorChatId,
    value,
  );

  _is.ColumnValue<String, String> name(String value) => _is.ColumnValue(
    table.name,
    value,
  );

  _is.ColumnValue<String, String> title(String value) => _is.ColumnValue(
    table.title,
    value,
  );

  _is.ColumnValue<String, String> member(String value) => _is.ColumnValue(
    table.member,
    value,
  );

  _is.ColumnValue<String, String> reviewer(String? value) => _is.ColumnValue(
    table.reviewer,
    value,
  );

  _is.ColumnValue<String, String> lane(String value) => _is.ColumnValue(
    table.lane,
    value,
  );

  _is.ColumnValue<_id0ql02t.StateItemKind, _id0ql02t.StateItemKind> kind(
    _id0ql02t.StateItemKind value,
  ) => _is.ColumnValue(
    table.kind,
    value,
  );

  _is.ColumnValue<_ix36hgqv.UnitStatus, _ix36hgqv.UnitStatus> status(
    _ix36hgqv.UnitStatus value,
  ) => _is.ColumnValue(
    table.status,
    value,
  );

  _is.ColumnValue<_ix36hgqv.UnitStatus, _ix36hgqv.UnitStatus> heldFrom(
    _ix36hgqv.UnitStatus? value,
  ) => _is.ColumnValue(
    table.heldFrom,
    value,
  );

  _is.ColumnValue<String, String> heldUntil(String? value) => _is.ColumnValue(
    table.heldUntil,
    value,
  );

  _is.ColumnValue<String, String> goesInWith(String? value) => _is.ColumnValue(
    table.goesInWith,
    value,
  );

  _is.ColumnValue<int, int> place(int value) => _is.ColumnValue(
    table.place,
    value,
  );

  _is.ColumnValue<String, String> overUnit(String? value) => _is.ColumnValue(
    table.overUnit,
    value,
  );

  _is.ColumnValue<String, String> afterLand(String? value) => _is.ColumnValue(
    table.afterLand,
    value,
  );

  _is.ColumnValue<String, String> item(String? value) => _is.ColumnValue(
    table.item,
    value,
  );

  _is.ColumnValue<int, int> round(int value) => _is.ColumnValue(
    table.round,
    value,
  );

  _is.ColumnValue<String, String> patchSha(String? value) => _is.ColumnValue(
    table.patchSha,
    value,
  );

  _is.ColumnValue<String, String> reportSha(String? value) => _is.ColumnValue(
    table.reportSha,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> addedAt(DateTime value) =>
      _is.ColumnValue(
        table.addedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> startedAt(DateTime? value) =>
      _is.ColumnValue(
        table.startedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> doneAt(DateTime? value) =>
      _is.ColumnValue(
        table.doneAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> passedAt(DateTime? value) =>
      _is.ColumnValue(
        table.passedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> landedAt(DateTime? value) =>
      _is.ColumnValue(
        table.landedAt,
        value,
      );

  _is.ColumnValue<String, String> landFailed(String? value) => _is.ColumnValue(
    table.landFailed,
    value,
  );

  _is.ColumnValue<List<String>, List<String>> landsBefore(
    List<String>? value,
  ) => _is.ColumnValue(
    table.landsBefore,
    value,
  );

  _is.ColumnValue<_itu1ttjt.UnitPullRequest, _itu1ttjt.UnitPullRequest>
  pullRequest(_itu1ttjt.UnitPullRequest? value) => _is.ColumnValue(
    table.pullRequest,
    value,
  );

  _is.ColumnValue<DateTime, DateTime> handedAt(DateTime? value) =>
      _is.ColumnValue(
        table.handedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> steppedAt(DateTime value) =>
      _is.ColumnValue(
        table.steppedAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> stalledAt(DateTime? value) =>
      _is.ColumnValue(
        table.stalledAt,
        value,
      );

  _is.ColumnValue<DateTime, DateTime> wokeAt(DateTime? value) =>
      _is.ColumnValue(
        table.wokeAt,
        value,
      );
}

class TeamUnitTable extends _is.Table<int?> {
  TeamUnitTable({super.tableRelation}) : super(tableName: 'team_unit') {
    updateTable = TeamUnitUpdateTable(this);
    coordinatorChatId = _is.ColumnInt(
      'coordinatorChatId',
      this,
    );
    name = _is.ColumnString(
      'name',
      this,
    );
    title = _is.ColumnString(
      'title',
      this,
    );
    member = _is.ColumnString(
      'member',
      this,
    );
    reviewer = _is.ColumnString(
      'reviewer',
      this,
    );
    lane = _is.ColumnString(
      'lane',
      this,
    );
    kind = _is.ColumnEnum(
      'kind',
      this,
      _is.EnumSerialization.byName,
      hasDefault: true,
    );
    status = _is.ColumnEnum(
      'status',
      this,
      _is.EnumSerialization.byName,
    );
    heldFrom = _is.ColumnEnum(
      'heldFrom',
      this,
      _is.EnumSerialization.byName,
    );
    heldUntil = _is.ColumnString(
      'heldUntil',
      this,
    );
    goesInWith = _is.ColumnString(
      'goesInWith',
      this,
    );
    place = _is.ColumnInt(
      'place',
      this,
    );
    overUnit = _is.ColumnString(
      'overUnit',
      this,
    );
    afterLand = _is.ColumnString(
      'afterLand',
      this,
    );
    item = _is.ColumnString(
      'item',
      this,
    );
    round = _is.ColumnInt(
      'round',
      this,
    );
    patchSha = _is.ColumnString(
      'patchSha',
      this,
    );
    reportSha = _is.ColumnString(
      'reportSha',
      this,
    );
    addedAt = _is.ColumnDateTime(
      'addedAt',
      this,
    );
    startedAt = _is.ColumnDateTime(
      'startedAt',
      this,
    );
    doneAt = _is.ColumnDateTime(
      'doneAt',
      this,
    );
    passedAt = _is.ColumnDateTime(
      'passedAt',
      this,
    );
    landedAt = _is.ColumnDateTime(
      'landedAt',
      this,
    );
    landFailed = _is.ColumnString(
      'landFailed',
      this,
    );
    landsBefore = _is.ColumnSerializable<List<String>>(
      'landsBefore',
      this,
    );
    pullRequest = _is.ColumnSerializable<_itu1ttjt.UnitPullRequest>(
      'pullRequest',
      this,
    );
    handedAt = _is.ColumnDateTime(
      'handedAt',
      this,
    );
    steppedAt = _is.ColumnDateTime(
      'steppedAt',
      this,
    );
    stalledAt = _is.ColumnDateTime(
      'stalledAt',
      this,
    );
    wokeAt = _is.ColumnDateTime(
      'wokeAt',
      this,
    );
  }

  late final TeamUnitUpdateTable updateTable;

  /// The coordinator's chat, whose team it is.
  late final _is.ColumnInt coordinatorChatId;

  /// Its name, as its brief's first line gives it, as `S79`.
  late final _is.ColumnString name;

  /// The rest of that line.
  late final _is.ColumnString title;

  /// The member who builds it, by its name in the team.
  late final _is.ColumnString member;

  /// The member who reviews it; null for a light unit, which the
  /// coordinator's gate takes.
  late final _is.ColumnString reviewer;

  /// Its lane in the team's settings: light, standard or shared.
  late final _is.ColumnString lane;

  /// What it is (S102; state.md, Markers): a fix, added with `--fix`, or a
  /// feature without it, its marker's circle or diamond.
  late final _is.ColumnEnum<_id0ql02t.StateItemKind> kind;

  late final _is.ColumnEnum<_ix36hgqv.UnitStatus> status;

  /// What it was before it was held, which its release brings back.
  late final _is.ColumnEnum<_ix36hgqv.UnitStatus> heldFrom;

  /// The unit whose land ends its hold, as `unit hold --until-land`
  /// names it (S428): that land hands it on as `unit release` does, and
  /// a release clears it. Null for a plain hold, which stays through any
  /// land, or for a unit not held.
  late final _is.ColumnString heldUntil;

  /// What it goes in with, as `the seventh part`, once `unit pass --in`
  /// passed it (S1031): read by mail and joined into a line of units, it
  /// waits to land there, with the others of that line, and no land of its
  /// own takes it. A hold keeps it; findings, a release, a land and a drop
  /// clear it. Null for one that lands by itself.
  late final _is.ColumnString goesInWith;

  /// Its place in its member's queue: the lower first.
  late final _is.ColumnInt place;

  /// The unit not landed yet it's built over, whose patch its review
  /// applies first.
  late final _is.ColumnString overUnit;

  /// The unit whose land it waits for before it starts.
  late final _is.ColumnString afterLand;

  /// The coordinator's state item that shows it.
  late final _is.ColumnString item;

  /// Its reviews so far: the round its last done began.
  late final _is.ColumnInt round;

  /// The sha256 of its last done's patch, as the server copied it; null
  /// for one that handed in a report alone (S794).
  late final _is.ColumnString patchSha;

  /// The sha256 of its last done's report, a Markdown file, as the server
  /// copied it (S794); null for a done with none. One with a report and no
  /// patch lands nothing: it's done as it passes, its status landed, and
  /// reads as reported.
  late final _is.ColumnString reportSha;

  late final _is.ColumnDateTime addedAt;

  late final _is.ColumnDateTime startedAt;

  late final _is.ColumnDateTime doneAt;

  late final _is.ColumnDateTime passedAt;

  late final _is.ColumnDateTime landedAt;

  /// The words of its last land when that land committed nothing, as its
  /// coordinator's wake says them (S157): what `ruddr wake land` answers
  /// until a land of it is called again; null for none, or once landed.
  late final _is.ColumnString landFailed;

  /// Where its land stood in its branch's queue when it went back from
  /// it, its patch no longer applying or its check failed (S443): the
  /// keys of the lands before it, the nearest last. Its next land goes
  /// after the nearest of them still waiting, else next; null for none,
  /// or once a land of it was queued again.
  late final _is.ColumnSerializable<List<String>> landsBefore;

  /// Its pull request on GitHub, once a land of it by pull request opened
  /// it (S425).
  late final _is.ColumnSerializable<_itu1ttjt.UnitPullRequest> pullRequest;

  /// When the one who holds it now was handed it: its member, its
  /// reviewer at a review, once its line was owed; null while it waits in
  /// a queue, or for the coordinator.
  late final _is.ColumnDateTime handedAt;

  /// Its last step's time, from which a stall counts.
  late final _is.ColumnDateTime steppedAt;

  /// When its stall woke the coordinator, in its holder's hand or waiting
  /// for it (S360); cleared by its next step, or its hand.
  late final _is.ColumnDateTime stalledAt;

  /// When it asked its holder, paused while it waited for it, to wake
  /// (S344): once a wait, whatever came of it, a restart's look too
  /// (S370); cleared by its next step, or its hand. The epoch for one a
  /// server before S370 may have asked, till the start settles it.
  late final _is.ColumnDateTime wokeAt;

  @override
  List<_is.Column> get columns => [
    id,
    coordinatorChatId,
    name,
    title,
    member,
    reviewer,
    lane,
    kind,
    status,
    heldFrom,
    heldUntil,
    goesInWith,
    place,
    overUnit,
    afterLand,
    item,
    round,
    patchSha,
    reportSha,
    addedAt,
    startedAt,
    doneAt,
    passedAt,
    landedAt,
    landFailed,
    landsBefore,
    pullRequest,
    handedAt,
    steppedAt,
    stalledAt,
    wokeAt,
  ];
}

class TeamUnitInclude extends _is.IncludeObject {
  TeamUnitInclude._();

  @override
  Map<String, _is.Include?> get includes => {};

  @override
  _is.Table<int?> get table => TeamUnit.t;
}

class TeamUnitIncludeList extends _is.IncludeList {
  TeamUnitIncludeList._({
    _is.WhereExpressionBuilder<TeamUnitTable>? where,
    super.limit,
    super.offset,
    super.orderBy,
    super.orderByList,
    super.include,
  }) {
    super.where = where?.call(TeamUnit.t);
  }

  @override
  Map<String, _is.Include?> get includes => include?.includes ?? {};

  @override
  _is.Table<int?> get table => TeamUnit.t;
}

class TeamUnitRepository {
  const TeamUnitRepository._();

  /// Returns a list of [TeamUnit]s matching the given query parameters.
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
  Future<List<TeamUnit>> find(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TeamUnitTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TeamUnitTable>? orderBy,
    _is.OrderByListBuilder<TeamUnitTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.find<TeamUnit>(
      where: where?.call(TeamUnit.t),
      orderBy: orderBy?.call(TeamUnit.t),
      orderByList: orderByList?.call(TeamUnit.t),
      limit: limit,
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Emits [TeamUnit]s matching the given query parameters every time the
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
  /// to that set. Pass [Table] instances such as `TeamUnit.t`.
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
  _ida.Stream<List<TeamUnit>> watch(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TeamUnitTable>? where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TeamUnitTable>? orderBy,
    _is.OrderByListBuilder<TeamUnitTable>? orderByList,
    Duration? throttle = const Duration(milliseconds: 30),
    Iterable<_is.Table>? alsoTriggerOnTables,
  }) {
    return session.db.watch<TeamUnit>(
      where: where?.call(TeamUnit.t),
      orderBy: orderBy?.call(TeamUnit.t),
      orderByList: orderByList?.call(TeamUnit.t),
      limit: limit,
      offset: offset,
      throttle: throttle,
      alsoTriggerOnTables: alsoTriggerOnTables,
    );
  }

  /// Returns the first matching [TeamUnit] matching the given query parameters.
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
  Future<TeamUnit?> findFirstRow(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TeamUnitTable>? where,
    int? offset,
    _is.OrderByBuilder<TeamUnitTable>? orderBy,
    _is.OrderByListBuilder<TeamUnitTable>? orderByList,
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findFirstRow<TeamUnit>(
      where: where?.call(TeamUnit.t),
      orderBy: orderBy?.call(TeamUnit.t),
      orderByList: orderByList?.call(TeamUnit.t),
      offset: offset,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Finds a single [TeamUnit] by its [id] or null if no such row exists.
  Future<TeamUnit?> findById(
    _is.DatabaseSession session,
    int id, {
    _is.Transaction? transaction,
    _is.LockMode? lockMode,
    _is.LockBehavior? lockBehavior,
  }) async {
    return session.db.findById<TeamUnit>(
      id,
      transaction: transaction,
      lockMode: lockMode,
      lockBehavior: lockBehavior,
    );
  }

  /// Inserts all [TeamUnit]s in the list and returns the inserted rows.
  ///
  /// The returned [TeamUnit]s will have their `id` fields set.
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
  Future<List<TeamUnit>> insert(
    _is.DatabaseSession session,
    List<TeamUnit> rows, {
    _is.Transaction? transaction,
    bool ignoreConflicts = false,
    bool noReturn = false,
  }) async {
    return session.db.insert<TeamUnit>(
      rows,
      transaction: transaction,
      ignoreConflicts: ignoreConflicts,
      noReturn: noReturn,
    );
  }

  /// Inserts a single [TeamUnit] and returns the inserted row.
  ///
  /// The returned [TeamUnit] will have its `id` field set.
  Future<TeamUnit> insertRow(
    _is.DatabaseSession session,
    TeamUnit row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.insertRow<TeamUnit>(
      row,
      transaction: transaction,
    );
  }

  /// Upserts all [TeamUnit]s in the list and returns the resulting rows.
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
  /// The returned [TeamUnit]s will have their `id` fields set.
  ///
  /// This is an atomic operation, meaning that if one of the rows fails,
  /// none of the rows will be affected.
  ///
  /// If [noReturn] is set to `true`, the resulting rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<TeamUnit>> upsert(
    _is.DatabaseSession session,
    List<TeamUnit> rows, {
    required _is.ColumnSelections<TeamUnitTable> conflictColumns,
    _is.ColumnSelections<TeamUnitTable>? updateColumns,
    _is.WhereExpressionBuilder<TeamUnitTable>? updateWhere,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.upsert<TeamUnit>(
      rows,
      conflictColumns: conflictColumns(TeamUnit.t),
      updateColumns: updateColumns?.call(TeamUnit.t),
      updateWhere: updateWhere?.call(TeamUnit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Upserts a single [TeamUnit] and returns the resulting row.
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
  /// The returned [TeamUnit] will have its `id` field set.
  Future<TeamUnit?> upsertRow(
    _is.DatabaseSession session,
    TeamUnit row, {
    required _is.ColumnSelections<TeamUnitTable> conflictColumns,
    _is.ColumnSelections<TeamUnitTable>? updateColumns,
    _is.WhereExpressionBuilder<TeamUnitTable>? updateWhere,
    _is.Transaction? transaction,
  }) async {
    return session.db.upsertRow<TeamUnit>(
      row,
      conflictColumns: conflictColumns(TeamUnit.t),
      updateColumns: updateColumns?.call(TeamUnit.t),
      updateWhere: updateWhere?.call(TeamUnit.t),
      transaction: transaction,
    );
  }

  /// Updates all [TeamUnit]s in the list and returns the updated rows. If
  /// [columns] is provided, only those columns will be updated. Defaults to
  /// all columns.
  /// This is an atomic operation, meaning that if one of the rows fails to
  /// update, none of the rows will be updated.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<TeamUnit>> update(
    _is.DatabaseSession session,
    List<TeamUnit> rows, {
    _is.ColumnSelections<TeamUnitTable>? columns,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.update<TeamUnit>(
      rows,
      columns: columns?.call(TeamUnit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Updates a single [TeamUnit]. The row needs to have its id set.
  /// Optionally, a list of [columns] can be provided to only update those
  /// columns. Defaults to all columns.
  Future<TeamUnit> updateRow(
    _is.DatabaseSession session,
    TeamUnit row, {
    _is.ColumnSelections<TeamUnitTable>? columns,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateRow<TeamUnit>(
      row,
      columns: columns?.call(TeamUnit.t),
      transaction: transaction,
    );
  }

  /// Updates a single [TeamUnit] by its [id] with the specified [columnValues].
  /// Returns the updated row or null if no row with the given id exists.
  Future<TeamUnit?> updateById(
    _is.DatabaseSession session,
    int id, {
    required _is.ColumnValueListBuilder<TeamUnitUpdateTable> columnValues,
    _is.Transaction? transaction,
  }) async {
    return session.db.updateById<TeamUnit>(
      id,
      columnValues: columnValues(TeamUnit.t.updateTable),
      transaction: transaction,
    );
  }

  /// Updates all [TeamUnit]s matching the [where] expression with the specified [columnValues].
  /// Returns the list of updated rows.
  ///
  /// If [noReturn] is set to `true`, the updated rows are not read back from
  /// the database and an empty list is returned. This avoids the overhead of
  /// transferring and deserializing the rows when the result is not needed.
  Future<List<TeamUnit>> updateWhere(
    _is.DatabaseSession session, {
    required _is.ColumnValueListBuilder<TeamUnitUpdateTable> columnValues,
    required _is.WhereExpressionBuilder<TeamUnitTable> where,
    int? limit,
    int? offset,
    _is.OrderByBuilder<TeamUnitTable>? orderBy,
    _is.OrderByListBuilder<TeamUnitTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.updateWhere<TeamUnit>(
      columnValues: columnValues(TeamUnit.t.updateTable),
      where: where(TeamUnit.t),
      limit: limit,
      offset: offset,
      orderBy: orderBy?.call(TeamUnit.t),
      orderByList: orderByList?.call(TeamUnit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes all [TeamUnit]s in the list and returns the deleted rows.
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
  Future<List<TeamUnit>> delete(
    _is.DatabaseSession session,
    List<TeamUnit> rows, {
    _is.OrderByBuilder<TeamUnitTable>? orderBy,
    _is.OrderByListBuilder<TeamUnitTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.delete<TeamUnit>(
      rows,
      orderBy: orderBy?.call(TeamUnit.t),
      orderByList: orderByList?.call(TeamUnit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Deletes a single [TeamUnit].
  Future<TeamUnit> deleteRow(
    _is.DatabaseSession session,
    TeamUnit row, {
    _is.Transaction? transaction,
  }) async {
    return session.db.deleteRow<TeamUnit>(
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
  Future<List<TeamUnit>> deleteWhere(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<TeamUnitTable> where,
    _is.OrderByBuilder<TeamUnitTable>? orderBy,
    _is.OrderByListBuilder<TeamUnitTable>? orderByList,
    _is.Transaction? transaction,
    bool noReturn = false,
  }) async {
    return session.db.deleteWhere<TeamUnit>(
      where: where(TeamUnit.t),
      orderBy: orderBy?.call(TeamUnit.t),
      orderByList: orderByList?.call(TeamUnit.t),
      transaction: transaction,
      noReturn: noReturn,
    );
  }

  /// Counts the number of rows matching the [where] expression. If omitted,
  /// will return the count of all rows in the table.
  Future<int> count(
    _is.DatabaseSession session, {
    _is.WhereExpressionBuilder<TeamUnitTable>? where,
    int? limit,
    _is.Transaction? transaction,
  }) async {
    return session.db.count<TeamUnit>(
      where: where?.call(TeamUnit.t),
      limit: limit,
      transaction: transaction,
    );
  }

  /// Acquires row-level locks on [TeamUnit] rows matching the [where] expression.
  Future<void> lockRows(
    _is.DatabaseSession session, {
    required _is.WhereExpressionBuilder<TeamUnitTable> where,
    required _is.LockMode lockMode,
    required _is.Transaction transaction,
    _is.LockBehavior lockBehavior = _is.LockBehavior.wait,
  }) async {
    return session.db.lockRows<TeamUnit>(
      where: where(TeamUnit.t),
      lockMode: lockMode,
      lockBehavior: lockBehavior,
      transaction: transaction,
    );
  }
}
